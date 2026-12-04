import CryptoKit
import Darwin
import Foundation
import LocalAuthentication
import Security

// Locked folders (docs/FOLDER-LOCK.md, DECISIONS 2026-12-04): a folder kept in a macOS encrypted disk image
// (AES-256, made by /usr/bin/hdiutil), its password random and kept in the login keychain, read only after
// Touch ID or the Mac password. Every outside effect sits behind a protocol so the self-test can use stand-ins:
//   DiskImageTool  — HdiutilTool (the real one, safe to test on scratch images)
//   SecretStore    — KeychainSecretStore (login keychain, never run by the self-test) / InMemorySecretStore
//   Authenticator  — LocalAuthenticator (LAContext, never run by the self-test) / FakeAuthenticator

// MARK: - Errors

public enum FolderLockError: Error, LocalizedError, Equatable {
  case wrongPassword
  case busy
  case tool(String)
  case timedOut(String)
  case notAuthorized
  case noSavedKey
  case keychain(Int32)
  case badLockName(String)
  case openPlaceNotEmpty(String)
  case imageExists(String)
  case notAFolder(String)
  case copyFailed([String])
  case changedSinceCheck([String])
  case badRecoveryKey
  case noRandom

  public var errorDescription: String? {
    switch self {
    case .wrongPassword: return "That password or recovery key doesn't open this locked folder."
    case .busy: return "Another app is still using files in this folder, so it couldn't be locked."
    case .tool(let m): return "The disk image tool reported a problem: \(m)"
    case .timedOut(let v): return "The disk image tool took too long (\(v)) and was stopped."
    case .notAuthorized: return "Touch ID or your Mac password wasn't confirmed, so nothing was opened."
    case .noSavedKey: return "The key for this locked folder isn't in your keychain. You can open it with your recovery key."
    case .keychain(let s): return "The keychain refused the request (code \(s))."
    case .badLockName(let n): return "\"\(n)\" can't be used as a lock name. Use letters, digits and spaces, up to 60 characters."
    case .openPlaceNotEmpty(let p): return "The folder \(p) already has files in it, so the locked folder won't open on top of them. Move them somewhere else first."
    case .imageExists(let p): return "There is already a file at \(p)."
    case .notAFolder(let p): return "\(p) isn't a folder."
    case .copyFailed(let d): return "The copy didn't match the original, so nothing was moved. First differences: " + d.prefix(5).joined(separator: "; ")
    case .changedSinceCheck(let d): return "Some files changed after they were checked, so the original stays where it is: " + d.prefix(5).joined(separator: "; ")
    case .badRecoveryKey: return "That isn't a recovery key: it should be 30 letters and digits, in 6 groups of 5."
    case .noRandom: return "The Mac's secure random source didn't answer, so no key was made."
    }
  }
}

// MARK: - Secret bytes

/// A password held as bytes so it can be overwritten when done. Swift can't promise no other copy exists in
/// memory (docs/FOLDER-LOCK.md §4.6), so this is a best effort.
public final class Secret: @unchecked Sendable {
  public private(set) var bytes: [UInt8]
  public init(_ s: String) { bytes = Array(s.utf8) }
  public init(bytes: [UInt8]) { self.bytes = bytes }
  public var string: String { String(decoding: bytes, as: UTF8.self) }
  public func wipe() {
    for i in bytes.indices { bytes[i] = 0 }
    bytes.removeAll()
  }
  deinit { wipe() }
}

// MARK: - Recovery key

/// The image's password, shown once for paper (§3.2, §7): 30 characters from Crockford's base 32
/// (no I, L, O or U), in 6 groups of 5 = 150 random bits.
public enum RecoveryKey {
  public static let alphabet: [Character] = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
  public static let groups = 6, groupSize = 5
  public static var length: Int { groups * groupSize }

  /// The Mac's secure random source.
  public static func secureRandom(_ n: Int) -> [UInt8]? {
    var b = [UInt8](repeating: 0, count: n)
    return SecRandomCopyBytes(kSecRandomDefault, n, &b) == errSecSuccess ? b : nil
  }

  /// A new key. 256 is a multiple of 32, so `byte & 31` picks every character with the same chance.
  public static func make(random: (Int) -> [UInt8]? = RecoveryKey.secureRandom) throws -> String {
    guard var raw = random(length), raw.count == length else { throw FolderLockError.noRandom }
    defer { for i in raw.indices { raw[i] = 0 } }
    return format(raw.map { alphabet[Int($0 & 31)] })
  }

  static func format(_ chars: [Character]) -> String {
    stride(from: 0, to: chars.count, by: groupSize).map { String(chars[$0..<min($0 + groupSize, chars.count)]) }
      .joined(separator: "-")
  }

  /// Puts a typed key back into its exact form: case, spaces and dashes don't matter; O→0 and I/L→1.
  /// nil if it can't be a key.
  public static func normalize(_ typed: String) -> String? {
    let chars = cleaned(typed)
    guard chars.count == length else { return nil }
    return format(chars)
  }

  /// Does `typed` match the key's last group (the "have you written it down" check)?
  public static func matchesLastGroup(_ typed: String, key: String) -> Bool {
    let last = cleaned(key).suffix(groupSize)
    let t = cleaned(typed)
    return last.count == groupSize && t == Array(last)
  }

  public static func lastGroup(_ key: String) -> String { String(cleaned(key).suffix(groupSize)) }

  private static func cleaned(_ typed: String) -> [Character] {
    var out: [Character] = []
    for c in typed.uppercased() {
      if c == "-" || c.isWhitespace { continue }
      let fixed: Character = c == "O" ? "0" : (c == "I" || c == "L") ? "1" : c
      guard alphabet.contains(fixed) else { return [] }
      out.append(fixed)
    }
    return out
  }
}

// MARK: - Disk images

/// An open disk image and where its volume is.
public struct MountedImage: Sendable, Equatable {
  public let imagePath: String
  public let mountPoint: URL
  public init(imagePath: String, mountPoint: URL) {
    self.imagePath = imagePath
    self.mountPoint = mountPoint
  }
}

public protocol DiskImageTool: Sendable {
  /// A new encrypted sparse bundle (AES-256, APFS) that can grow to `maxMegabytes`.
  func create(image: URL, volumeName: String, maxMegabytes: Int, password: Secret) throws
  /// Opens the image. `mountPoint` nil = the usual place under /Volumes.
  func attach(image: URL, at mountPoint: URL?, password: Secret) throws -> MountedImage
  /// Closes it. Throws `.busy` if another app holds a file open and `force` is false.
  func detach(_ mountPoint: URL, force: Bool) throws
  /// Replaces the image's one password (§7).
  func changePassword(image: URL, from old: Secret, to new: Secret) throws
  /// Every disk image open right now.
  func mounted() throws -> [MountedImage]
}

/// The real tool: `/usr/bin/hdiutil`, built into macOS. Passwords go in through a stdin pipe
/// (`-stdinpass`), ending in a zero byte, never in the command line, an environment variable or a file.
public struct HdiutilTool: DiskImageTool {
  public static let path = "/usr/bin/hdiutil"
  public var timeout: TimeInterval

  public init(timeout: TimeInterval = 180) { self.timeout = timeout }

  struct Output {
    let code: Int32
    let out: Data
    let err: String
  }

  private final class Box: @unchecked Sendable { var data = Data() }

  /// Runs hdiutil. stdin always gets a pipe (closed after `input`), so hdiutil can never stop to ask a question.
  func run(_ args: [String], input: [UInt8] = []) throws -> Output {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: Self.path)
    p.arguments = args
    let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
    p.standardInput = inPipe
    p.standardOutput = outPipe
    p.standardError = errPipe
    try p.run()
    let fd = inPipe.fileHandleForWriting.fileDescriptor
    _ = fcntl(fd, F_SETNOSIGPIPE, 1)   // if hdiutil quits early, a write error, not a crash
    var payload = input
    payload.withUnsafeBytes { buf in
      var off = 0
      while off < buf.count {
        let n = Darwin.write(fd, buf.baseAddress! + off, buf.count - off)
        if n <= 0 { break }
        off += n
      }
    }
    for i in payload.indices { payload[i] = 0 }
    try? inPipe.fileHandleForWriting.close()

    let out = Box(), err = Box()
    let g = DispatchGroup()
    g.enter()
    DispatchQueue.global().async { out.data = outPipe.fileHandleForReading.readDataToEndOfFile(); g.leave() }
    g.enter()
    DispatchQueue.global().async { err.data = errPipe.fileHandleForReading.readDataToEndOfFile(); g.leave() }
    if g.wait(timeout: .now() + timeout) == .timedOut {
      p.terminate()
      _ = g.wait(timeout: .now() + 5)
      throw FolderLockError.timedOut(args.first ?? "hdiutil")
    }
    p.waitUntilExit()
    return Output(code: p.terminationStatus, out: out.data, err: String(decoding: err.data, as: UTF8.self))
  }

  /// The error worth showing: hdiutil's own message without its "deprecated" notices (seen 2026-12-04).
  static func failure(_ verb: String, _ o: Output) -> FolderLockError {
    let lines = o.err.split(separator: "\n").map(String.init)
      .filter { !$0.contains("WARNING:") && !$0.contains("deprecated") && !$0.trimmingCharacters(in: .whitespaces).isEmpty }
      .map { $0.hasPrefix("hdiutil: ") ? String($0.dropFirst(9)) : $0 }
    let msg = lines.joined(separator: " ")
    if msg.contains("Authentication error") { return .wrongPassword }
    if o.code == 16 || msg.contains("Resource busy") { return .busy }
    return .tool(msg.isEmpty ? "\(verb) ended with code \(o.code)" : msg)
  }

  static func plist(_ d: Data) -> Any? { try? PropertyListSerialization.propertyList(from: d, options: [], format: nil) }

  public func create(image: URL, volumeName: String, maxMegabytes: Int, password: Secret) throws {
    if FileManager.default.fileExists(atPath: image.path) { throw FolderLockError.imageExists(image.path) }
    let o = try run(["create", "-type", "SPARSEBUNDLE", "-fs", "APFS", "-encryption", "AES-256", "-stdinpass",
                     "-size", "\(maxMegabytes)m", "-volname", volumeName, "-plist", image.path],
                    input: password.bytes + [0])
    guard o.code == 0 else { throw Self.failure("create", o) }
  }

  public func attach(image: URL, at mountPoint: URL?, password: Secret) throws -> MountedImage {
    var args = ["attach", "-stdinpass", "-nobrowse", "-noautoopen", "-plist"]
    if let mp = mountPoint { args += ["-mountpoint", mp.path] }
    args.append(image.path)
    let o = try run(args, input: password.bytes + [0])
    guard o.code == 0 else { throw Self.failure("attach", o) }
    let entities = (Self.plist(o.out) as? [String: Any])?["system-entities"] as? [[String: Any]] ?? []
    guard let mp = entities.compactMap({ $0["mount-point"] as? String }).first else {
      throw FolderLockError.tool("the image opened but no volume appeared")
    }
    return MountedImage(imagePath: image.standardizedFileURL.path, mountPoint: URL(fileURLWithPath: mp, isDirectory: true))
  }

  public func detach(_ mountPoint: URL, force: Bool) throws {
    let o = try run(["detach", mountPoint.path] + (force ? ["-force"] : []))
    guard o.code == 0 else { throw Self.failure("detach", o) }
  }

  public func changePassword(image: URL, from old: Secret, to new: Secret) throws {
    let o = try run(["chpass", "-oldstdinpass", "-newstdinpass", image.path], input: old.bytes + [0] + new.bytes + [0])
    guard o.code == 0 else { throw Self.failure("chpass", o) }
  }

  public func mounted() throws -> [MountedImage] {
    let o = try run(["info", "-plist"])
    guard o.code == 0 else { throw Self.failure("info", o) }
    let images = (Self.plist(o.out) as? [String: Any])?["images"] as? [[String: Any]] ?? []
    var out: [MountedImage] = []
    for img in images {
      guard let path = img["image-path"] as? String else { continue }
      let entities = img["system-entities"] as? [[String: Any]] ?? []
      for mp in entities.compactMap({ $0["mount-point"] as? String }) {
        out.append(MountedImage(imagePath: URL(fileURLWithPath: path).standardizedFileURL.path,
                                mountPoint: URL(fileURLWithPath: mp, isDirectory: true)))
      }
    }
    return out
  }
}

// MARK: - Where the password lives

public protocol SecretStore: Sendable {
  func save(_ secret: Secret, for lockID: UUID) throws
  /// nil if there's no item for this lock.
  func read(_ lockID: UUID) throws -> Secret?
  func delete(_ lockID: UUID) throws
}

/// The login keychain (§6): a generic password, service "Marginalia Folder Lock", account = the lock ID.
/// No folder, file or lock names: anyone can browse these labels in Keychain Access.
/// Never run by the self-test (it would touch Michael's keychain); checked by compiling and reading only.
public struct KeychainSecretStore: SecretStore {
  public static let service = "Marginalia Folder Lock"
  public static let label = "Marginalia locked folder"

  public init() {}

  private func query(_ id: UUID) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword,
     kSecAttrService as String: Self.service,
     kSecAttrAccount as String: id.uuidString,
     kSecUseDataProtectionKeychain as String: false]   // the login keychain: no team ID needed
  }

  public func save(_ secret: Secret, for lockID: UUID) throws {
    try delete(lockID)
    let data = NSMutableData(bytes: secret.bytes, length: secret.bytes.count)
    defer { data.resetBytes(in: NSRange(location: 0, length: data.length)) }
    var q = query(lockID)
    q[kSecValueData as String] = data
    q[kSecAttrLabel as String] = Self.label
    let s = SecItemAdd(q as CFDictionary, nil)
    guard s == errSecSuccess else { throw FolderLockError.keychain(s) }
  }

  public func read(_ lockID: UUID) throws -> Secret? {
    var q = query(lockID)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    let s = SecItemCopyMatching(q as CFDictionary, &out)
    if s == errSecItemNotFound { return nil }
    guard s == errSecSuccess, let data = out as? Data else { throw FolderLockError.keychain(s) }
    return Secret(bytes: [UInt8](data))
  }

  public func delete(_ lockID: UUID) throws {
    let s = SecItemDelete(query(lockID) as CFDictionary)
    guard s == errSecSuccess || s == errSecItemNotFound else { throw FolderLockError.keychain(s) }
  }
}

/// Stand-in for tests: a dictionary, plus counts so a test can see whether anything was read.
public final class InMemorySecretStore: SecretStore, @unchecked Sendable {
  private var items: [UUID: [UInt8]] = [:]
  private let lock = NSLock()
  public private(set) var reads = 0, saves = 0, deletes = 0
  public var failSave = false

  public init() {}

  public func save(_ secret: Secret, for lockID: UUID) throws {
    lock.lock(); defer { lock.unlock() }
    if failSave { throw FolderLockError.keychain(-25300) }
    saves += 1
    items[lockID] = secret.bytes
  }

  public func read(_ lockID: UUID) throws -> Secret? {
    lock.lock(); defer { lock.unlock() }
    reads += 1
    return items[lockID].map { Secret(bytes: $0) }
  }

  public func delete(_ lockID: UUID) throws {
    lock.lock(); defer { lock.unlock() }
    deletes += 1
    items[lockID] = nil
  }

  public var count: Int { lock.lock(); defer { lock.unlock() }; return items.count }
}

// MARK: - Touch ID or the Mac password

public protocol Authenticator: Sendable {
  /// true only if the person at the Mac confirmed with Touch ID or the Mac password.
  func confirmOwner(reason: String) async -> Bool
}

/// The real check: `.deviceOwnerAuthentication` shows Touch ID, or the Mac password if there's no finger reader.
/// Never run by the self-test (it would put up a prompt only Michael can answer).
public struct LocalAuthenticator: Authenticator {
  public init() {}
  public func confirmOwner(reason: String) async -> Bool {
    let ctx = LAContext()
    var err: NSError?
    guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { return false }
    do { return try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) } catch { return false }
  }
}

/// Stand-in for tests: says yes or no as told, and counts how often it was asked.
public final class FakeAuthenticator: Authenticator, @unchecked Sendable {
  public var answer: Bool
  public private(set) var asked = 0
  public private(set) var reasons: [String] = []
  public init(answer: Bool) { self.answer = answer }
  public func confirmOwner(reason: String) async -> Bool {
    asked += 1
    reasons.append(reason)
    return answer
  }
}

// MARK: - Copying and checking every byte (§3.4)

public enum FolderCopy {
  /// Entries a volume makes for itself at its top; they don't count as "extra" in the copy.
  public static let volumeEntries: Set<String> = [".Spotlight-V100", ".fseventsd", ".metadata_never_index", ".Trashes",
                                                  ".TemporaryItems", ".DocumentRevisions-V100"]

  public enum Kind: String, Sendable { case file, folder, shortcut, other }

  public struct Entry: Equatable, Sendable {
    public let kind: Kind
    public let size: Int64
    public let modified: Date?
    public let linkTarget: String?
  }

  /// What the check found. `stamps` = each original file's size and modified date when it passed.
  public struct Report: Sendable {
    public let differences: [String]
    public let fileCount: Int
    public let bytes: Int64
    public let stamps: [String: Entry]
    public var passed: Bool { differences.isEmpty }
  }

  /// Every entry under `root`, by path inside it. Never follows shortcuts.
  public static func inventory(_ root: URL, ignoringTop: Set<String> = []) throws -> [String: Entry] {
    let fm = FileManager.default
    var out: [String: Entry] = [:]
    func walk(_ dir: String, _ rel: String) throws {
      for name in try fm.contentsOfDirectory(atPath: dir) {
        if rel.isEmpty && ignoringTop.contains(name) { continue }
        let path = (dir as NSString).appendingPathComponent(name)
        let r = rel.isEmpty ? name : "\(rel)/\(name)"
        let a = try fm.attributesOfItem(atPath: path)   // lstat: a shortcut's own attributes
        let type = a[.type] as? FileAttributeType
        let kind: Kind = type == .typeRegular ? .file : type == .typeDirectory ? .folder : type == .typeSymbolicLink ? .shortcut : .other
        let target = kind == .shortcut ? (try? fm.destinationOfSymbolicLink(atPath: path)) : nil
        out[r] = Entry(kind: kind, size: kind == .file ? ((a[.size] as? NSNumber)?.int64Value ?? 0) : 0,
                       modified: a[.modificationDate] as? Date, linkTarget: target)
        if kind == .folder { try walk(path, r) }
      }
    }
    try walk(root.path, "")
    return out
  }

  /// Files and bytes, for the first sheet.
  public static func summary(_ root: URL) throws -> (files: Int, bytes: Int64) {
    let inv = try inventory(root)
    let files = inv.values.filter { $0.kind == .file }
    return (files.count, files.reduce(0) { $0 + $1.size })
  }

  /// Shortcuts whose target is outside the folder: copied as shortcuts, but what they point to stays unlocked.
  public static func outsideShortcuts(_ root: URL) throws -> [String] {
    let base = root.standardizedFileURL.resolvingSymlinksInPath().path
    return try inventory(root).filter { $0.value.kind == .shortcut }.compactMap { rel, e in
      guard let t = e.linkTarget else { return rel }
      let from = root.appendingPathComponent(rel).deletingLastPathComponent()
      let dest = t.hasPrefix("/") ? URL(fileURLWithPath: t) : from.appendingPathComponent(t)
      let p = dest.standardizedFileURL.path
      return p == base || p.hasPrefix(base + "/") ? nil : rel
    }.sorted()
  }

  /// SHA-256 of a file, read in 1 MB chunks.
  public static func sha256(_ url: URL) throws -> SHA256.Digest {
    let h = try FileHandle(forReadingFrom: url)
    defer { try? h.close() }
    var hasher = SHA256()
    while let chunk = try h.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
    return hasher.finalize()
  }

  /// Copies everything in `src` (hidden files included) into `dst`. Shortcuts are copied as shortcuts.
  public static func copyContents(of src: URL, into dst: URL) throws {
    let fm = FileManager.default
    for name in try fm.contentsOfDirectory(atPath: src.path) {
      try fm.copyItem(at: src.appendingPathComponent(name), to: dst.appendingPathComponent(name))
    }
  }

  /// Same list of files and folders, same sizes, same SHA-256 for every file, same shortcut targets.
  public static func verify(original: URL, copy: URL) throws -> Report {
    let a = try inventory(original)
    let b = try inventory(copy, ignoringTop: volumeEntries)
    var diffs: [String] = []
    for rel in a.keys.sorted() {
      let x = a[rel]!
      guard let y = b[rel] else { diffs.append("missing from the locked copy: \(rel)"); continue }
      if x.kind != y.kind { diffs.append("not the same kind of item: \(rel)"); continue }
      switch x.kind {
      case .file:
        if x.size != y.size { diffs.append("different size: \(rel)"); continue }
        if try sha256(original.appendingPathComponent(rel)) != sha256(copy.appendingPathComponent(rel)) {
          diffs.append("different content: \(rel)")
        }
      case .shortcut:
        if x.linkTarget != y.linkTarget { diffs.append("shortcut points somewhere else: \(rel)") }
      case .other:
        diffs.append("can't be checked (not a file, folder or shortcut): \(rel)")
      case .folder: break
      }
    }
    for rel in b.keys.sorted() where a[rel] == nil { diffs.append("extra in the locked copy: \(rel)") }
    let files = a.filter { $0.value.kind == .file }
    return Report(differences: diffs, fileCount: files.count, bytes: files.values.reduce(0) { $0 + $1.size },
                  stamps: files)
  }

  /// Just before the original goes to the Trash (§3.5): any file whose size or date changed since its check
  /// is compared again; new files count too. Empty = still identical.
  public static func recheck(original: URL, copy: URL, report: Report) throws -> [String] {
    let now = try inventory(original).filter { $0.value.kind == .file }
    var problems: [String] = []
    for (rel, e) in now.sorted(by: { $0.key < $1.key }) {
      guard let old = report.stamps[rel] else { problems.append("new since the check: \(rel)"); continue }
      if old.size == e.size && old.modified == e.modified { continue }
      let c = copy.appendingPathComponent(rel)
      let same = FileManager.default.fileExists(atPath: c.path)
        && (try? sha256(original.appendingPathComponent(rel))) == (try? sha256(c))
      if !same { problems.append("changed after its check: \(rel)") }
    }
    for rel in report.stamps.keys.sorted() where now[rel] == nil { problems.append("gone since the check: \(rel)") }
    return problems
  }
}

// MARK: - Lock records (what preferences hold)

/// One locked folder, as stored in preferences (§9.3): lock ID, lock name, image path, open place.
/// No original folder name, no file names, no document titles.
public struct LockRecord: Codable, Equatable, Identifiable, Sendable {
  public let id: UUID
  public var name: String
  public var imagePath: String
  /// Where it opens. nil = hdiutil's usual place, /Volumes/<lock name>.
  public var openPlace: String?

  public init(id: UUID, name: String, imagePath: String, openPlace: String?) {
    self.id = id
    self.name = name
    self.imagePath = imagePath
    self.openPlace = openPlace
  }

  public var image: URL { URL(fileURLWithPath: imagePath) }

  public static func encode(_ list: [LockRecord]) -> Data { (try? JSONEncoder().encode(list)) ?? Data("[]".utf8) }
  public static func decode(_ data: Data?) -> [LockRecord] {
    guard let data else { return [] }
    return (try? JSONDecoder().decode([LockRecord].self, from: data)) ?? []
  }
}

/// Minutes since the last typing, click or file change (§5.1). The app notes activity; a timer asks once a minute.
public final class IdleClock: @unchecked Sendable {
  public private(set) var lastActivity: Date
  public init(now: Date = Date()) { lastActivity = now }
  public func noteActivity(now: Date = Date()) { lastActivity = now }
  public func idleMinutes(now: Date = Date()) -> Double { max(0, now.timeIntervalSince(lastActivity) / 60) }
}

// MARK: - The locker

/// What the first sheet shows before anything is written (§3.1).
public struct LockPlan: Sendable {
  public let folder: URL
  public let name: String
  public let image: URL
  public let openPlace: URL?
  public let fileCount: Int
  public let bytes: Int64
  public let outsideShortcuts: [String]
  public let maxMegabytes: Int
}

/// A lock that was made, copied and checked. The image is open at `mountPoint`.
public struct LockMade: Sendable {
  public let record: LockRecord
  public let mountPoint: URL
  public let report: FolderCopy.Report
}

public enum RelockOutcome: Equatable, Sendable {
  /// The policy said not now.
  case keptOpen
  case locked
  /// Another app is using files; nobody was asked, so nothing was forced (§5.3).
  case busy
  case failed(String)
}

/// Lock, unlock, relock and move a folder into its image, with every outside effect passed in.
public final class FolderLocker: @unchecked Sendable {
  public let tool: DiskImageTool
  public let store: SecretStore
  public let auth: Authenticator
  /// Where locked folders open: `<openRoot>/<lock name>`. nil = hdiutil's usual place under /Volumes.
  public let openRoot: URL?
  /// Asked after each relock event. Defaults to Michael's `FolderLockPolicy.shouldRelock`.
  public let policy: @Sendable (RelockEvent, Double) -> Bool

  /// The reason line Touch ID shows: no folder or file names (§4.1, §9.3).
  public static let unlockReason = "open your locked folder"
  public static let newKeyReason = "make a new recovery key for your locked folder"
  public static let saveKeyReason = "save your recovery key in your keychain"

  /// `~/Locked Folders`. It has to be on the Mac's own disk (§4.5).
  public static var defaultOpenRoot: URL {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Locked Folders", isDirectory: true)
  }

  public init(tool: DiskImageTool, store: SecretStore, auth: Authenticator, openRoot: URL?,
              policy: @escaping @Sendable (RelockEvent, Double) -> Bool = { FolderLockPolicy.shouldRelock(after: $0, idleLimit: $1) }) {
    self.tool = tool
    self.store = store
    self.auth = auth
    self.openRoot = openRoot
    self.policy = policy
  }

  // MARK: Names and places

  public static func validLockName(_ raw: String) throws -> String {
    let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty || s.count > 60 || s.hasPrefix(".") || s.contains("/") || s.contains(":")
      || s.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) {
      throw FolderLockError.badLockName(raw)
    }
    return s
  }

  /// "Locked folder", "Locked folder 2", … Never the original folder's name: lock names can be seen while locked.
  public static func suggestedName(taken: [String]) -> String {
    let lower = Set(taken.map { $0.lowercased() })
    var n = 1
    while true {
      let name = n == 1 ? "Locked folder" : "Locked folder \(n)"
      if !lower.contains(name.lowercased()) { return name }
      n += 1
    }
  }

  public func openPlace(forName name: String) -> URL? { openRoot?.appendingPathComponent(name, isDirectory: true) }

  /// Where the image is open now, if it is.
  public func mountPoint(of record: LockRecord) -> URL? {
    let path = record.image.standardizedFileURL.path
    return (try? tool.mounted())?.first { $0.imagePath == path }?.mountPoint
  }

  // MARK: Making a lock (§3)

  public func plan(folder: URL, name rawName: String, imageFolder: URL, minMegabytes: Int = 20_000) throws -> LockPlan {
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else {
      throw FolderLockError.notAFolder(folder.path)
    }
    let name = try Self.validLockName(rawName)
    let image = imageFolder.appendingPathComponent("\(name).sparsebundle")
    if FileManager.default.fileExists(atPath: image.path) { throw FolderLockError.imageExists(image.path) }
    let (files, bytes) = try FolderCopy.summary(folder)
    let fourTimes = Int((bytes * 4) / 1_000_000) + 1
    return LockPlan(folder: folder, name: name, image: image, openPlace: openPlace(forName: name),
                    fileCount: files, bytes: bytes, outsideShortcuts: try FolderCopy.outsideShortcuts(folder),
                    maxMegabytes: max(minMegabytes, fourTimes))
  }

  /// §3.3–3.4 in order: save the key, make the image, open it, copy, check every byte.
  /// If a step before the copy fails, the steps before it are undone. If the copy or check fails, the image is
  /// closed and left (with its key) for `discardUnfinished`, and nothing of the original is touched.
  public func makeLock(_ plan: LockPlan, recoveryKey: String) throws -> LockMade {
    guard let key = RecoveryKey.normalize(recoveryKey), key == recoveryKey else { throw FolderLockError.badRecoveryKey }
    let id = UUID()
    let secret = Secret(key)
    defer { secret.wipe() }
    let record = LockRecord(id: id, name: plan.name, imagePath: plan.image.standardizedFileURL.path,
                            openPlace: plan.openPlace?.path)

    try store.save(secret, for: id)
    do {
      try tool.create(image: plan.image, volumeName: plan.name, maxMegabytes: plan.maxMegabytes, password: secret)
    } catch {
      try? store.delete(id)
      throw error
    }
    let mp: URL
    do {
      mp = try attachPrepared(record, secret)
    } catch {
      try? FileManager.default.removeItem(at: plan.image)   // the image made a moment ago; nothing of yours
      try? store.delete(id)
      throw error
    }
    // Spotlight: a second "don't index" signal at the top of the volume (§9.2). Owner-only top folder (§3.3).
    FileManager.default.createFile(atPath: mp.appendingPathComponent(".metadata_never_index").path, contents: Data())
    try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: mp.path)

    let report: FolderCopy.Report
    do {
      try FolderCopy.copyContents(of: plan.folder, into: mp)
      report = try FolderCopy.verify(original: plan.folder, copy: mp)
    } catch {
      closeQuietly(mp, record)
      throw FolderLockError.copyFailed([error.localizedDescription])
    }
    guard report.passed else {
      closeQuietly(mp, record)
      throw FolderLockError.copyFailed(report.differences)
    }
    return LockMade(record: record, mountPoint: mp, report: report)
  }

  /// §3.5: checks the original again, then moves it to the Trash with `trash` (FileManager.trashItem in the app).
  /// Never deletes anything permanently. Refuses if anything changed.
  public func moveOriginalToTrash(_ made: LockMade, original: URL, trash: (URL) throws -> Void) throws {
    let problems = try FolderCopy.recheck(original: original, copy: made.mountPoint, report: made.report)
    guard problems.isEmpty else { throw FolderLockError.changedSinceCheck(problems) }
    try trash(original)
  }

  /// The image from a lock that didn't finish goes to the Trash (by `trash`), and its key is deleted.
  public func discardUnfinished(_ record: LockRecord, trash: (URL) throws -> Void) throws {
    if let mp = mountPoint(of: record) { try tool.detach(mp, force: false) }
    removeOpenPlaceIfEmpty(record)
    try trash(record.image)
    try store.delete(record.id)
  }

  // MARK: Unlocking (§4)

  /// Touch ID first; only then is the keychain read. Already open (say after a crash): just uses it.
  public func unlock(_ record: LockRecord) async throws -> URL {
    guard await auth.confirmOwner(reason: Self.unlockReason) else { throw FolderLockError.notAuthorized }
    if let mp = mountPoint(of: record) { return mp }
    guard let secret = try store.read(record.id) else { throw FolderLockError.noSavedKey }
    defer { secret.wipe() }
    return try attachPrepared(record, secret)
  }

  /// Unlock with the recovery key typed in (§7). Doesn't read the keychain.
  public func unlock(_ record: LockRecord, recoveryKey typed: String) throws -> URL {
    guard let key = RecoveryKey.normalize(typed) else { throw FolderLockError.badRecoveryKey }
    if let mp = mountPoint(of: record) { return mp }
    let secret = Secret(key)
    defer { secret.wipe() }
    return try attachPrepared(record, secret)
  }

  /// After a recovery-key unlock: puts the key back in the keychain, after Touch ID again.
  public func saveRecoveredKey(_ record: LockRecord, recoveryKey typed: String) async throws {
    guard let key = RecoveryKey.normalize(typed) else { throw FolderLockError.badRecoveryKey }
    guard await auth.confirmOwner(reason: Self.saveKeyReason) else { throw FolderLockError.notAuthorized }
    let secret = Secret(key)
    defer { secret.wipe() }
    try store.save(secret, for: record.id)
  }

  /// §7: replaces the image's password with a new recovery key and saves it. Returns the new key, to show once.
  /// If saving fails, the old password is put back so the keychain and the image still agree.
  public func newRecoveryKey(_ record: LockRecord) async throws -> String {
    guard await auth.confirmOwner(reason: Self.newKeyReason) else { throw FolderLockError.notAuthorized }
    guard let old = try store.read(record.id) else { throw FolderLockError.noSavedKey }
    defer { old.wipe() }
    let key = try RecoveryKey.make()
    let new = Secret(key)
    defer { new.wipe() }
    try tool.changePassword(image: record.image, from: old, to: new)
    do {
      try store.save(new, for: record.id)
    } catch {
      try? tool.changePassword(image: record.image, from: new, to: old)
      throw error
    }
    return key
  }

  // MARK: Locking again (§5)

  /// Closes the image. `force` only after the person at the Mac chose Lock Anyway (§5.3).
  public func lock(_ record: LockRecord, force: Bool) throws {
    guard let mp = mountPoint(of: record) else { removeOpenPlaceIfEmpty(record); return }
    try tool.detach(mp, force: force)
    removeOpenPlaceIfEmpty(record)
  }

  public func shouldRelock(after event: RelockEvent, idleLimit: Double) -> Bool { policy(event, idleLimit) }

  /// A relock event with nobody asked: the policy decides; "busy" is never forced.
  public func relock(_ record: LockRecord, after event: RelockEvent, idleLimit: Double) -> RelockOutcome {
    guard policy(event, idleLimit) else { return .keptOpen }
    do {
      try lock(record, force: false)
      return .locked
    } catch FolderLockError.busy {
      return .busy
    } catch {
      return .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
    }
  }

  // MARK: Helpers

  /// Makes the open place if needed (refusing one with files in it), then opens the image there.
  private func attachPrepared(_ record: LockRecord, _ secret: Secret) throws -> URL {
    let fm = FileManager.default
    var made = false
    if let place = record.openPlace.map({ URL(fileURLWithPath: $0, isDirectory: true) }) {
      if fm.fileExists(atPath: place.path) {
        let inside = ((try? fm.contentsOfDirectory(atPath: place.path)) ?? []).filter { $0 != ".DS_Store" }
        if !inside.isEmpty { throw FolderLockError.openPlaceNotEmpty(place.path) }
      } else {
        try fm.createDirectory(at: place, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        made = true
      }
      do {
        return try tool.attach(image: record.image, at: place, password: secret).mountPoint
      } catch {
        if made { try? fm.removeItem(at: place) }
        throw error
      }
    }
    return try tool.attach(image: record.image, at: nil, password: secret).mountPoint
  }

  private func closeQuietly(_ mp: URL, _ record: LockRecord) {
    if (try? tool.detach(mp, force: false)) == nil { try? tool.detach(mp, force: true) }
    removeOpenPlaceIfEmpty(record)
  }

  /// Removes the open place only if it's empty (after the image closed).
  private func removeOpenPlaceIfEmpty(_ record: LockRecord) {
    guard let p = record.openPlace else { return }
    let fm = FileManager.default
    if let inside = try? fm.contentsOfDirectory(atPath: p), inside.isEmpty { try? fm.removeItem(atPath: p) }
  }
}
