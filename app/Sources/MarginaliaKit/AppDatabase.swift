import CryptoKit
import Foundation
import SQLite3

/// `.marginalia/app.sqlite` beside your files (SPEC §5), through macOS's built-in SQLite (no dependency).
/// Holds: thesis per document, cached review results, the rejection log, dismissals, muted kinds, metrics,
/// sentence vectors for the same-topic view (so each sentence is embedded once), and the beat view's meter choices and
/// the writer's stress marks.
public final class AppDatabase: @unchecked Sendable {
  private var db: OpaquePointer?
  public let url: URL
  private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

  public init(url: URL) throws {
    self.url = url
    guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
      throw DBError.open(url.path)
    }
    try exec("PRAGMA journal_mode=WAL")
    try exec("""
      CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
      CREATE TABLE IF NOT EXISTS thesis(doc TEXT PRIMARY KEY, thesis TEXT NOT NULL, updated REAL NOT NULL);
      CREATE TABLE IF NOT EXISTS review_cache(key TEXT PRIMARY KEY, doc TEXT NOT NULL, result TEXT NOT NULL, created REAL NOT NULL);
      CREATE TABLE IF NOT EXISTS rejections(id INTEGER PRIMARY KEY, ts REAL NOT NULL, doc TEXT NOT NULL, paragraph TEXT NOT NULL, reason TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS dismissals(doc TEXT NOT NULL, flag TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, flag));
      CREATE TABLE IF NOT EXISTS muted(type TEXT PRIMARY KEY, ts REAL NOT NULL);
      CREATE TABLE IF NOT EXISTS metrics(id INTEGER PRIMARY KEY, ts REAL NOT NULL, doc TEXT, name TEXT NOT NULL, value REAL, detail TEXT);
      CREATE TABLE IF NOT EXISTS embeddings(key TEXT PRIMARY KEY, vec BLOB NOT NULL);
      CREATE TABLE IF NOT EXISTS beat_choice(doc TEXT NOT NULL, section TEXT NOT NULL, choice TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, section));
      CREATE TABLE IF NOT EXISTS beat_file(doc TEXT PRIMARY KEY, created REAL NOT NULL, opening TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
      INSERT OR IGNORE INTO meta VALUES('schema', '1');
      """)
  }

  deinit { sqlite3_close(db) }

  public enum DBError: Error, LocalizedError {
    case open(String), sql(String)
    public var errorDescription: String? {
      switch self {
      case .open(let p): return "Couldn't open the Marginalia database at \(p)."
      case .sql(let m): return "Database error: \(m)"
      }
    }
  }

  // MARK: Thesis

  public func thesis(doc: String) -> String? {
    (try? query("SELECT thesis FROM thesis WHERE doc=?", [doc]))?.first?[0] as? String
  }

  public func setThesis(_ t: String, doc: String) {
    let clean = t.trimmingCharacters(in: .whitespacesAndNewlines)
    if clean.isEmpty { try? run("DELETE FROM thesis WHERE doc=?", [doc]); return }
    try? run("INSERT INTO thesis VALUES(?,?,?) ON CONFLICT(doc) DO UPDATE SET thesis=excluded.thesis, updated=excluded.updated",
             [doc, clean, Date().timeIntervalSince1970])
  }

  /// Keeps thesis, dismissals, cached reviews, beat-view meter choices and stress marks with a file when it is renamed.
  public func renameDoc(from old: String, to new: String) {
    for t in ["thesis", "review_cache", "dismissals", "rejections", "metrics", "beat_choice", "beat_file", "stress_mark"] {
      try? run("UPDATE OR REPLACE \(t) SET doc=? WHERE doc=?", [new, old])
    }
  }

  // MARK: Beat view meter choices (Phase D: the writer picks the meter, per section of a document)

  /// The writer's meter choices for a document, by section (a heading's text, or "" for a document with none),
  /// as `BeatChoice.storageKey` strings.
  public func beatChoices(doc: String) -> [String: String] {
    var out: [String: String] = [:]
    for row in (try? query("SELECT section, choice FROM beat_choice WHERE doc=?", [doc])) ?? [] {
      if let s = row[0] as? String, let c = row[1] as? String { out[s] = c }
    }
    return out
  }

  /// Stores (or, with nil, forgets) the choice for one section of a document.
  public func setBeatChoice(_ choice: String?, doc: String, section: String) {
    if let choice {
      try? run("INSERT OR REPLACE INTO beat_choice VALUES(?,?,?,?)", [doc, section, choice, Date().timeIntervalSince1970])
    } else {
      try? run("DELETE FROM beat_choice WHERE doc=? AND section=?", [doc, section])
    }
  }

  /// Forgets every meter choice and stress mark for a document path (a new file there must start with none).
  public func clearBeatChoices(doc: String) {
    try? run("DELETE FROM beat_choice WHERE doc=?", [doc])
    try? run("DELETE FROM beat_file WHERE doc=?", [doc])
    clearStressMarks(doc: doc)
  }

  /// Forgets the choices for sections a document no longer has (a heading renamed or removed), so a later heading that
  /// happens to reuse the old name starts with none.
  public func pruneBeatChoices(doc: String, keep: Set<String>) {
    for s in beatChoices(doc: doc).keys where !keep.contains(s) { setBeatChoice(nil, doc: doc, section: s) }
  }

  // MARK: The writer's stress marks (DECISIONS 2026-12-04: "This line only")

  /// Every mark the writer set in a document: by line (its exact text, as the beat view scans it), then by syllable
  /// index (`WriterStress`, for `MeterScanner.scanPassage(_:choice:pinned:)`). A line whose text has changed has no
  /// entry, so its marks are simply gone.
  public func stressMarks(doc: String) -> [String: [Int: WriterStress]] {
    var out: [String: [Int: WriterStress]] = [:]
    for row in (try? query("SELECT line, syllable, mark, word, part FROM stress_mark WHERE doc=?", [doc])) ?? [] {
      guard let line = row[0] as? String, let syl = row[1] as? Int, let m = (row[2] as? String)?.first,
            let w = WriterStress(mark: m, word: row[3] as? Int, part: row[4] as? Int) else { continue }
      out[line, default: [:]][syl] = w
    }
    return out
  }

  /// Sets (or, with nil, removes) the writer's mark on syllable `syllable` of `line` in `doc`. `word` and `part` say
  /// which syllable of which word it is (`WriterStress`); any other mark stored for that same syllable of that word,
  /// under another index (another meter read an earlier word shorter), is replaced.
  public func setStressMark(_ stressed: Bool?, doc: String, line: String, syllable: Int, word: Int? = nil, part: Int? = nil) {
    try? run("DELETE FROM stress_mark WHERE doc=? AND line=? AND syllable=?", [doc, line, syllable])
    if let word, let part {
      try? run("DELETE FROM stress_mark WHERE doc=? AND line=? AND word=? AND part=?", [doc, line, word, part])
    }
    guard let stressed else { return }
    try? run("INSERT OR REPLACE INTO stress_mark VALUES(?,?,?,?,?,?,?)",
             [doc, line, syllable, stressed ? "/" : "x", word, part, Date().timeIntervalSince1970])
  }

  /// Forgets the writer's marks in a document: on the lines given, or on every line (nil).
  public func clearStressMarks(doc: String, lines: Set<String>? = nil) {
    guard let lines else { try? run("DELETE FROM stress_mark WHERE doc=?", [doc]); return }
    for l in lines { try? run("DELETE FROM stress_mark WHERE doc=? AND line=?", [doc, l]) }
  }

  /// Forgets the marks on lines a document no longer has (their text was changed or deleted).
  public func pruneStressMarks(doc: String, keep: Set<String>) {
    let gone = Set(stressMarks(doc: doc).keys).subtracting(keep)
    if !gone.isEmpty { clearStressMarks(doc: doc, lines: gone) }
  }

  /// The document has a meter choice or a stress mark stored: something `reconcileBeatChoices` keeps with its file.
  func hasBeatData(_ doc: String) -> Bool {
    if !beatChoices(doc: doc).isEmpty { return true }
    return ((try? query("SELECT 1 FROM stress_mark WHERE doc=? LIMIT 1", [doc])) ?? []).isEmpty == false
  }

  // MARK: Which file the choices belong to

  /// What `reconcileBeatChoices` found.
  public enum BeatFileCheck: Equatable, Sendable {
    /// No choices stored for this path, and none waiting for this file elsewhere.
    case none
    /// The choices stored here are this file's.
    case same
    /// A program saved the file as a new one (new creation date), but its first line is unchanged: still this poem's.
    case sameText
    /// The file the choices were made for was renamed outside Marginalia; they went with it to this path.
    case movedTo(String)
    /// The file the choices were made for was renamed outside Marginalia; they were waiting at this old path, and now
    /// belong to this file.
    case adopted(from: String)
    /// A different file now sits at this path; the old file's choices are forgotten.
    case dropped
  }

  /// The file (creation date, opening line) the stored choices for `doc` were made for.
  public func beatFile(doc: String) -> (created: Double, opening: String)? {
    guard let r = (try? query("SELECT created, opening FROM beat_file WHERE doc=?", [doc]))?.first,
          let c = r[0] as? Double ?? (r[0] as? Int).map(Double.init), let o = r[1] as? String else { return nil }
    return (c, o)
  }

  /// Notes which file the choices for `doc` belong to: its creation date (seconds since 1970) and its opening line
  /// (`BeatDocument.opening`).
  public func recordBeatFile(doc: String, created: Double, opening: String) {
    try? run("INSERT OR REPLACE INTO beat_file VALUES(?,?,?)", [doc, created, opening])
  }

  private func moveBeatChoices(from old: String, to new: String) {
    for t in ["beat_choice", "beat_file", "stress_mark"] { try? run("UPDATE OR REPLACE \(t) SET doc=? WHERE doc=?", [new, old]) }
  }

  /// Choices are stored by path, so a file renamed, deleted or recreated in Finder or Obsidian could lose its choices
  /// or hand them to a stranger. Called when a document opens: `created` is its creation date, `opening` its first
  /// verse line, `createdOf` gives another path's creation date (nil if no file is there), `folder` lists every
  /// document's path.
  /// - Choices stored here for a file with another creation date are kept only if its first line is the same (another
  ///   program saved it as a new file). Otherwise they move to the file with the old creation date, if it's still in
  ///   the folder under another name, or are forgotten.
  /// - A file with no choices takes those stored at a path where its creation date was recorded and where it no longer
  ///   is (it was renamed outside Marginalia).
  @discardableResult
  public func reconcileBeatChoices(doc: String, created: Double, opening: @autoclosure () -> String, createdOf: (String) -> Double?,
                                   folder: () -> [String]) -> BeatFileCheck {
    func same(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }
    var result = BeatFileCheck.none
    if hasBeatData(doc) {
      guard let stored = beatFile(doc: doc) else {
        // Stored before files were told apart: taken to be this file's from now on.
        recordBeatFile(doc: doc, created: created, opening: opening()); return .same
      }
      if same(stored.created, created) { recordBeatFile(doc: doc, created: created, opening: opening()); return .same }
      if !stored.opening.isEmpty && stored.opening == opening() {
        recordBeatFile(doc: doc, created: created, opening: opening()); return .sameText
      }
      if let other = folder().first(where: { $0 != doc && createdOf($0).map { same($0, stored.created) } == true
                                             && !hasBeatData($0) }) {
        moveBeatChoices(from: doc, to: other); result = .movedTo(other)
      } else {
        clearBeatChoices(doc: doc); result = .dropped
      }
    } else {
      try? run("DELETE FROM beat_file WHERE doc=?", [doc])
    }
    let waiting = (try? query("SELECT doc, created FROM beat_file WHERE doc<>?", [doc])) ?? []
    for row in waiting {
      guard let old = row[0] as? String, let c = row[1] as? Double, same(c, created) else { continue }
      if let there = createdOf(old), same(there, created) { continue }   // that file is still there: a copy, not a rename
      guard hasBeatData(old) else { continue }
      moveBeatChoices(from: old, to: doc)
      recordBeatFile(doc: doc, created: created, opening: opening())
      return .adopted(from: old)
    }
    return result
  }

  // MARK: Review cache (only changed paragraphs are read again)

  public static func cacheKey(thesis: String, paragraph: String) -> String {
    let h = SHA256.hash(data: Data("\(EssayPipeline.version)\u{1F}\(thesis)\u{1F}\(paragraph)".utf8))
    return h.map { String(format: "%02x", $0) }.joined()
  }

  public func cached(_ key: String) -> ParagraphResult? {
    guard let s = (try? query("SELECT result FROM review_cache WHERE key=?", [key]))?.first?[0] as? String else { return nil }
    return try? JSONDecoder().decode(ParagraphResult.self, from: Data(s.utf8))
  }

  public func store(_ r: ParagraphResult, key: String, doc: String) {
    guard let d = try? JSONEncoder().encode(r), let s = String(data: d, encoding: .utf8) else { return }
    try? run("INSERT OR REPLACE INTO review_cache VALUES(?,?,?,?)", [key, doc, s, Date().timeIntervalSince1970])
  }

  // MARK: Sentence vectors (same-topic view)

  public func vector(_ key: String) -> [Float]? {
    guard let d = (try? query("SELECT vec FROM embeddings WHERE key=?", [key]))?.first?[0] as? Data else { return nil }
    return d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
  }

  public func storeVector(_ v: [Float], key: String) {
    let d = v.withUnsafeBufferPointer { Data(buffer: $0) }
    try? run("INSERT OR REPLACE INTO embeddings VALUES(?,?)", [key, d])
  }

  public func vectorCount() -> Int {
    ((try? query("SELECT COUNT(*) FROM embeddings", []))?.first?[0] as? Int) ?? 0
  }

  // MARK: Rejection log (SPEC §2: every rejected suggestion is logged)

  public func logRejections(_ reasons: [String], doc: String, paragraph: String) {
    let ts = Date().timeIntervalSince1970
    for r in reasons { try? run("INSERT INTO rejections(ts,doc,paragraph,reason) VALUES(?,?,?,?)", [ts, doc, paragraph, r]) }
  }

  public func rejectionCount() -> Int {
    ((try? query("SELECT COUNT(*) FROM rejections", []))?.first?[0] as? Int) ?? 0
  }

  // MARK: Dismissals and muted kinds (the habit profile's first two inputs)

  public func dismiss(_ flagID: String, doc: String) {
    try? run("INSERT OR REPLACE INTO dismissals VALUES(?,?,?)", [doc, flagID, Date().timeIntervalSince1970])
  }

  public func dismissed(doc: String) -> Set<String> {
    Set(((try? query("SELECT flag FROM dismissals WHERE doc=?", [doc])) ?? []).compactMap { $0[0] as? String })
  }

  public func mute(_ type: String) { try? run("INSERT OR REPLACE INTO muted VALUES(?,?)", [type, Date().timeIntervalSince1970]) }
  public func unmute(_ type: String) { try? run("DELETE FROM muted WHERE type=?", [type]) }
  public func muted() -> Set<String> {
    Set(((try? query("SELECT type FROM muted", [])) ?? []).compactMap { $0[0] as? String })
  }

  // MARK: Metrics (SPEC §3.5: recorded quietly, never shown in the writing view)

  public func metric(_ name: String, value: Double? = nil, doc: String? = nil, detail: String? = nil) {
    try? run("INSERT INTO metrics(ts,doc,name,value,detail) VALUES(?,?,?,?,?)", [Date().timeIntervalSince1970, doc, name, value, detail])
  }

  public func metricCount(_ name: String) -> Int {
    ((try? query("SELECT COUNT(*) FROM metrics WHERE name=?", [name]))?.first?[0] as? Int) ?? 0
  }

  /// CSV of every metric row (Settings → Data → Export).
  public func metricsCSV() -> String {
    var out = "time,document,name,value,detail\n"
    let iso = ISO8601DateFormatter()
    for row in (try? query("SELECT ts,doc,name,value,detail FROM metrics ORDER BY id", [])) ?? [] {
      func q(_ v: Any?) -> String {
        guard let v else { return "" }
        let s = "\(v)"
        return s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
      }
      let ts = (row[0] as? Double).map { iso.string(from: Date(timeIntervalSince1970: $0)) } ?? ""
      out += [ts, q(row[1]), q(row[2]), q(row[3]), q(row[4])].joined(separator: ",") + "\n"
    }
    return out
  }

  public func wipeMetrics() { try? exec("DELETE FROM metrics") }

  // MARK: SQLite plumbing

  func exec(_ sql: String) throws {
    var err: UnsafeMutablePointer<CChar>?
    if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
      let m = err.map { String(cString: $0) } ?? "unknown"
      sqlite3_free(err)
      throw DBError.sql(m)
    }
  }

  private func prepare(_ sql: String, _ args: [Any?]) throws -> OpaquePointer? {
    var st: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK else { throw DBError.sql(String(cString: sqlite3_errmsg(db))) }
    for (i, a) in args.enumerated() {
      let n = Int32(i + 1)
      switch a {
      case nil: sqlite3_bind_null(st, n)
      case let v as String: sqlite3_bind_text(st, n, v, -1, Self.transient)
      case let v as Int: sqlite3_bind_int64(st, n, Int64(v))
      case let v as Double: sqlite3_bind_double(st, n, v)
      case let v as Bool: sqlite3_bind_int64(st, n, v ? 1 : 0)
      case let v as Data: _ = v.withUnsafeBytes { sqlite3_bind_blob(st, n, $0.baseAddress, Int32(v.count), Self.transient) }
      default: sqlite3_bind_text(st, n, "\(a!)", -1, Self.transient)
      }
    }
    return st
  }

  func run(_ sql: String, _ args: [Any?]) throws {
    let st = try prepare(sql, args)
    defer { sqlite3_finalize(st) }
    guard sqlite3_step(st) == SQLITE_DONE else { throw DBError.sql(String(cString: sqlite3_errmsg(db))) }
  }

  func query(_ sql: String, _ args: [Any?]) throws -> [[Any?]] {
    let st = try prepare(sql, args)
    defer { sqlite3_finalize(st) }
    var rows: [[Any?]] = []
    while sqlite3_step(st) == SQLITE_ROW {
      var row: [Any?] = []
      for c in 0..<sqlite3_column_count(st) {
        switch sqlite3_column_type(st, c) {
        case SQLITE_INTEGER: row.append(Int(sqlite3_column_int64(st, c)))
        case SQLITE_FLOAT: row.append(sqlite3_column_double(st, c))
        case SQLITE_TEXT: row.append(String(cString: sqlite3_column_text(st, c)))
        case SQLITE_BLOB:
          let n = Int(sqlite3_column_bytes(st, c))
          row.append(n == 0 ? Data() : Data(bytes: sqlite3_column_blob(st, c), count: n))
        default: row.append(nil)
        }
      }
      rows.append(row)
    }
    return rows
  }
}
