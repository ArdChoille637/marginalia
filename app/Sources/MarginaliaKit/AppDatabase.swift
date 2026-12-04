import CryptoKit
import Foundation
import SQLite3

/// `.marginalia/app.sqlite` beside your files (SPEC §5), through macOS's built-in SQLite (no dependency).
/// Holds: thesis per document, cached review results, the rejection log, dismissals, muted kinds, metrics,
/// and sentence vectors for the same-topic view (so each sentence is embedded once).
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

  /// Keeps thesis, dismissals, cached reviews and beat-view meter choices with a file when it is renamed.
  public func renameDoc(from old: String, to new: String) {
    for t in ["thesis", "review_cache", "dismissals", "rejections", "metrics", "beat_choice"] {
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

  /// Forgets every choice for a document path (a new file there must start with none).
  public func clearBeatChoices(doc: String) { try? run("DELETE FROM beat_choice WHERE doc=?", [doc]) }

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
