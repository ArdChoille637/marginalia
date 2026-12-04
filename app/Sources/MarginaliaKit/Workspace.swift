import Foundation

/// One Markdown file in the writing folder.
public struct DocFile: Identifiable, Hashable, Sendable {
  public let url: URL
  /// Path inside the folder, e.g. "Part 1/01-arrival.md". Stable id for the binder.
  public let relativePath: String
  public var id: String { relativePath }
  public var title: String { url.deletingPathExtension().lastPathComponent }
  /// Sub-folder inside the writing folder ("" for the top level).
  public var folder: String { (relativePath as NSString).deletingLastPathComponent }

  public init(url: URL, relativePath: String) {
    self.url = url
    self.relativePath = relativePath
  }
}

public enum WorkspaceError: Error, LocalizedError, Equatable {
  case notUTF8(String)
  case badName(String)
  case exists(String)

  public var errorDescription: String? {
    switch self {
    case .notUTF8(let n): return "\(n) isn't plain UTF-8 text, so Marginalia won't open it (saving could damage it)."
    case .badName(let n): return "\"\(n)\" can't be used as a file name."
    case .exists(let n): return "There is already a file called \"\(n)\"."
    }
  }
}

/// A folder of Markdown files (SPEC §5): plain files, Obsidian-compatible, app data in a hidden `.marginalia/`.
public struct Workspace: Sendable {
  public let root: URL
  public static let extensions: Set<String> = ["md", "markdown"]
  /// Folders never shown in the binder: app data, Obsidian's settings, git, trash.
  public static let skippedFolders: Set<String> = [".marginalia", ".obsidian", ".git", ".trash", "node_modules"]

  public init(root: URL) { self.root = root.standardizedFileURL }

  /// Every Markdown file under the folder, in natural order ("2" before "10").
  public func list() throws -> [DocFile] {
    let fm = FileManager.default
    let keys: [URLResourceKey] = [.isDirectoryKey, .isHiddenKey, .nameKey]
    guard let e = fm.enumerator(at: root, includingPropertiesForKeys: keys, options: [.skipsPackageDescendants]) else { return [] }
    var out: [DocFile] = []
    let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
    for case let url as URL in e {
      let v = try? url.resourceValues(forKeys: Set(keys))
      let name = v?.name ?? url.lastPathComponent
      if v?.isDirectory == true {
        if Self.skippedFolders.contains(name) || name.hasPrefix(".") { e.skipDescendants() }
        continue
      }
      guard !name.hasPrefix("."), Self.extensions.contains(url.pathExtension.lowercased()) else { continue }
      let full = url.standardizedFileURL.path
      let rel = full.hasPrefix(rootPath) ? String(full.dropFirst(rootPath.count)) : name
      out.append(DocFile(url: url.standardizedFileURL, relativePath: rel))
    }
    return out.sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending }
  }

  public func read(_ f: DocFile) throws -> (text: String, modified: Date) {
    let data = try Data(contentsOf: f.url)
    guard let s = String(data: data, encoding: .utf8) else { throw WorkspaceError.notUTF8(f.url.lastPathComponent) }
    return (s, modified(f) ?? Date())
  }

  /// Atomic write; returns the file's new modification date. The file keeps its creation date (an atomic write
  /// makes a new file, so it is put back): that date is how Marginalia tells a file from a new one at the same path.
  @discardableResult
  public func write(_ text: String, to f: DocFile) throws -> Date {
    let created = self.created(f)
    try Data(text.utf8).write(to: f.url, options: .atomic)
    if let created { try? FileManager.default.setAttributes([.creationDate: created], ofItemAtPath: f.url.path) }
    return modified(f) ?? Date()
  }

  /// When the file was made (nil if it can't be read). Read fresh each time, never from a cache.
  public func created(_ f: DocFile) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: f.url.path))?[.creationDate] as? Date
  }

  /// The same, for a path inside the folder.
  public func created(relativePath: String) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: root.appendingPathComponent(relativePath).path))?[.creationDate] as? Date
  }

  public func modified(_ f: DocFile) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: f.url.path))?[.modificationDate] as? Date
  }

  /// A new empty file, "Untitled.md", "Untitled 2.md", … in `subfolder`.
  public func create(named base: String = "Untitled", in subfolder: String = "") throws -> DocFile {
    let clean = try Self.validName(base)
    let dir = subfolder.isEmpty ? root : root.appendingPathComponent(subfolder, isDirectory: true)
    var n = 1
    while true {
      let name = n == 1 ? "\(clean).md" : "\(clean) \(n).md"
      let url = dir.appendingPathComponent(name)
      if !FileManager.default.fileExists(atPath: url.path) {
        try Data().write(to: url, options: .withoutOverwriting)
        let rel = subfolder.isEmpty ? name : "\(subfolder)/\(name)"
        return DocFile(url: url.standardizedFileURL, relativePath: rel)
      }
      n += 1
    }
  }

  /// Renames the file (keeps its extension and folder). Never overwrites another file.
  public func rename(_ f: DocFile, to newTitle: String) throws -> DocFile {
    let clean = try Self.validName(newTitle)
    let ext = f.url.pathExtension.isEmpty ? "md" : f.url.pathExtension
    let newName = "\(clean).\(ext)"
    let dest = f.url.deletingLastPathComponent().appendingPathComponent(newName)
    if dest.standardizedFileURL == f.url { return f }
    // Case-only renames ("notes" → "Notes") are fine on a case-insensitive disk.
    let caseOnly = dest.path.lowercased() == f.url.path.lowercased()
    if !caseOnly && FileManager.default.fileExists(atPath: dest.path) { throw WorkspaceError.exists(newName) }
    try FileManager.default.moveItem(at: f.url, to: dest)
    let rel = f.folder.isEmpty ? newName : "\(f.folder)/\(newName)"
    return DocFile(url: dest.standardizedFileURL, relativePath: rel)
  }

  /// `.marginalia/` beside your files (SPEC §5), created on first use.
  public func dataFolder() throws -> URL {
    let d = root.appendingPathComponent(".marginalia", isDirectory: true)
    try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    return d
  }

  static func validName(_ raw: String) throws -> String {
    let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty || s.hasPrefix(".") || s.contains("/") || s.contains(":") || s.count > 200 { throw WorkspaceError.badName(raw) }
    return s
  }
}

/// Paragraph under the caret, for focus mode. Paragraphs are separated by line breaks, as in Markdown source.
public func paragraphRange(in text: NSString, at location: Int) -> NSRange {
  let loc = min(max(0, location), text.length)
  return text.paragraphRange(for: NSRange(location: loc, length: 0))
}
