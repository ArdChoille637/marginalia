import AppKit
import MarginaliaKit
import SwiftUI

/// Folder, binder, current document, autosave, and the folder's database (`.marginalia/app.sqlite`).
@MainActor final class AppModel: ObservableObject {
  @Published private(set) var workspace: Workspace?
  @Published private(set) var files: [DocFile] = []
  @Published private(set) var selected: DocFile?
  /// Text handed to the editor when a document is (re)loaded. The editor owns the text while you type.
  @Published private(set) var loadedText = ""
  /// Changes every time a document is (re)loaded, so the editor knows to replace its contents.
  @Published private(set) var loadToken = UUID()
  /// One quiet line at the bottom of the window. Never praise, never stats (SPEC §2).
  @Published var status = ""
  @Published var errorMessage: String?
  /// The file being renamed (drives the Rename alert) and the name being typed.
  @Published var renaming: DocFile?
  @Published var newName = ""

  private var currentText = ""
  private(set) var dirty = false
  private var diskDate: Date?
  private var saveTask: Task<Void, Never>?
  private let defaults = UserDefaults.standard
  private var watcher: FolderWatcher?
  private var savedWords = 0
  /// The folder's database. nil if it couldn't be opened (the app still works as a plain editor).
  private(set) var db: AppDatabase?
  /// Review listens to these.
  var onTextChange: ((String) -> Void)?
  var onDocumentChange: (() -> Void)?

  /// The document as it is now, including unsaved typing.
  var text: String { currentText }

  var hasFolder: Bool { workspace != nil }
  var folderName: String { workspace?.root.lastPathComponent ?? "" }

  init() {
    if let path = defaults.string(forKey: "folderPath"), FileManager.default.fileExists(atPath: path) {
      open(folder: URL(fileURLWithPath: path, isDirectory: true), restoreLastFile: true)
    }
  }

  // MARK: Folder

  func chooseFolder() {
    let p = NSOpenPanel()
    p.canChooseDirectories = true
    p.canChooseFiles = false
    p.canCreateDirectories = true
    p.prompt = "Open"
    p.message = "Choose the folder that holds your Markdown files."
    if p.runModal() == .OK, let url = p.url { open(folder: url, restoreLastFile: false) }
  }

  func open(folder: URL, restoreLastFile: Bool) {
    saveNow()
    let ws = Workspace(root: folder)
    workspace = ws
    do { db = try AppDatabase(url: try ws.dataFolder().appendingPathComponent("app.sqlite")) } catch { db = nil; show(error) }
    watcher = FolderWatcher(url: ws.root) { [weak self] paths in
      MainActor.assumeIsolated { self?.folderChanged(paths) }
    }
    defaults.set(ws.root.path, forKey: "folderPath")
    reloadList()
    let last = restoreLastFile ? defaults.string(forKey: "lastFile") : nil
    select(files.first { $0.relativePath == last } ?? files.first)
  }

  func reloadList() {
    guard let ws = workspace else { files = []; return }
    do { files = try ws.list() } catch { show(error) }
    if let s = selected, !files.contains(s) {
      // The open file was moved or deleted outside Marginalia. Keep the text; it saves to a new file.
      status = "\(s.title) is no longer in the folder."
    }
  }

  // MARK: Documents

  func select(_ f: DocFile?) {
    guard f != selected || f == nil else { return }
    saveNow()
    guard let f, let ws = workspace else {
      selected = nil; currentText = ""; loadedText = ""; loadToken = UUID(); onDocumentChange?(); return
    }
    do {
      let (text, date) = try ws.read(f)
      selected = f
      currentText = text; loadedText = text; diskDate = date; dirty = false
      savedWords = Self.words(text)
      loadToken = UUID()
      onDocumentChange?()
      defaults.set(f.relativePath, forKey: "lastFile")
      status = ""
    } catch { show(error) }
  }

  /// Called by the editor on every edit. Saves one second after you stop typing.
  func textChanged(_ text: String) {
    currentText = text
    dirty = true
    onTextChange?(text)
    saveTask?.cancel()
    saveTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      self?.saveNow()
    }
  }

  func saveNow() {
    saveTask?.cancel()
    guard dirty, let f = selected, let ws = workspace else { return }
    do {
      if !FileManager.default.fileExists(atPath: f.url.deletingLastPathComponent().path) {
        try FileManager.default.createDirectory(at: f.url.deletingLastPathComponent(), withIntermediateDirectories: true)
      }
      diskDate = try ws.write(currentText, to: f)
      dirty = false
      let w = Self.words(currentText)
      if w != savedWords { db?.metric("words", value: Double(w - savedWords), doc: f.relativePath) }   // SPEC §3.5, never shown
      savedWords = w
      if !files.contains(f) { reloadList() }
    } catch { show(error) }
  }

  func newDocument() {
    guard let ws = workspace else { chooseFolder(); return }
    saveNow()
    do {
      let sub = selected?.folder ?? ""
      let f = try ws.create(in: sub)
      db?.clearBeatChoices(doc: f.relativePath)   // a new file never inherits a meter chosen for an old one at this path
      reloadList()
      select(f)
    } catch { show(error) }
  }

  func rename(_ f: DocFile, to title: String) {
    guard let ws = workspace else { return }
    if f == selected { saveNow() }
    do {
      let new = try ws.rename(f, to: title)
      db?.renameDoc(from: f.relativePath, to: new.relativePath)
      let wasSelected = f == selected
      reloadList()
      if wasSelected {
        selected = new
        defaults.set(new.relativePath, forKey: "lastFile")
      }
    } catch { show(error) }
  }

  func revealInFinder(_ f: DocFile) { NSWorkspace.shared.activateFileViewerSelecting([f.url]) }

  /// When you come back to the app: pick up files added in Finder or Obsidian, and reload the open
  /// file if it changed on disk while you had no unsaved edits. Your unsaved edits always win.
  func checkExternalChanges(refreshList: Bool = true) {
    if refreshList { reloadList() }
    guard let f = selected, let ws = workspace, let disk = ws.modified(f) else { return }
    guard let known = diskDate, disk > known.addingTimeInterval(0.5) else { return }
    if dirty {
      status = "\(f.title) also changed outside Marginalia. Your version here is kept and will be saved."
      return
    }
    do {
      let (text, date) = try ws.read(f)
      if text != currentText {
        currentText = text; loadedText = text; loadToken = UUID()
        savedWords = Self.words(text)
        onTextChange?(text)
        status = "Reloaded \(f.title): it changed outside Marginalia."
      }
      diskDate = date
    } catch { show(error) }
  }

  /// FSEvents: something changed in the folder. Ignore app data, editor temp files and Obsidian settings;
  /// our own autosave only touches the open file, which needs no binder refresh.
  func folderChanged(_ paths: [String]) {
    let skip = Workspace.skippedFolders.map { "/\($0)/" }
    let relevant = paths.filter { p in
      let name = (p as NSString).lastPathComponent
      if name.hasPrefix(".") || skip.contains(where: { p.contains($0) }) { return false }
      let ext = (p as NSString).pathExtension.lowercased()
      return ext.isEmpty || Workspace.extensions.contains(ext)
    }
    guard !relevant.isEmpty else { return }
    let current = selected.map { $0.url.resolvingSymlinksInPath().path }
    let onlyCurrent = relevant.allSatisfy { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path == current }
    if !onlyCurrent { reloadList() }
    checkExternalChanges(refreshList: false)
  }

  func startRename() {
    guard let f = selected else { return }
    newName = f.title
    renaming = f
  }

  static func words(_ s: String) -> Int { s.split(whereSeparator: { $0.isWhitespace }).count }

  private func show(_ error: Error) {
    errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
  }
}
