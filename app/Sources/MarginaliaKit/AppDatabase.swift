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
    // All in one transaction: a database is changed in full or not at all.
    try transaction {
      // The stress_mark table has never been in a build that ran on a writer's Mac: it only existed on the beat-view
      // branch while it was being built. So there is nothing to carry over (no migration). A table of any older shape
      // (test databases only; the last one had no `copies` column) is dropped and made again, empty, as is the copy an
      // earlier test build left behind (stress_mark_v1).
      let marks = try columns("stress_mark")
      if !marks.isEmpty && Set(marks) != AppDatabase.stressMarkColumns { try exec("DROP TABLE stress_mark") }
      try exec("DROP TABLE IF EXISTS stress_mark_v1")
      try exec("""
        CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE IF NOT EXISTS thesis(doc TEXT PRIMARY KEY, thesis TEXT NOT NULL, updated REAL NOT NULL);
        CREATE TABLE IF NOT EXISTS review_cache(key TEXT PRIMARY KEY, doc TEXT NOT NULL, result TEXT NOT NULL, created REAL NOT NULL);
        CREATE TABLE IF NOT EXISTS rejections(id INTEGER PRIMARY KEY, ts REAL NOT NULL, doc TEXT NOT NULL, paragraph TEXT NOT NULL, reason TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS dismissals(doc TEXT NOT NULL, flag TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, flag));
        CREATE TABLE IF NOT EXISTS muted(type TEXT PRIMARY KEY, ts REAL NOT NULL);
        CREATE TABLE IF NOT EXISTS metrics(id INTEGER PRIMARY KEY, ts REAL NOT NULL, doc TEXT, name TEXT NOT NULL, value REAL, detail TEXT);
        CREATE TABLE IF NOT EXISTS embeddings(key TEXT PRIMARY KEY, vec BLOB NOT NULL);
        CREATE TABLE IF NOT EXISTS beat_choice(doc TEXT NOT NULL, section TEXT NOT NULL, choice TEXT NOT NULL, ts REAL NOT NULL, opening TEXT NOT NULL DEFAULT '', poems TEXT NOT NULL DEFAULT '', PRIMARY KEY(doc, section));
        CREATE TABLE IF NOT EXISTS beat_file(doc TEXT PRIMARY KEY, created REAL NOT NULL, opening TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, above TEXT NOT NULL, below TEXT NOT NULL, copy INTEGER NOT NULL, word INTEGER NOT NULL, part INTEGER NOT NULL, syllables INTEGER NOT NULL, mark TEXT NOT NULL, ts REAL NOT NULL, layout TEXT NOT NULL DEFAULT '', copies INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(doc, line, above, below, copy, word, part, syllables));
        INSERT OR IGNORE INTO meta VALUES('schema', '1');
        """)
      // A meter choice keeps the first verse line of its poem (`BeatChosenPoems(placing:in:)`). Choices made before
      // that have none yet ("").
      if try !columns("beat_choice").contains("opening") {
        try exec("ALTER TABLE beat_choice ADD COLUMN opening TEXT NOT NULL DEFAULT ''")
      }
      // And (review 5) how the poems of its name were laid out (`BeatDocument.poemsKey`); "" for choices made before.
      if try !columns("beat_choice").contains("poems") {
        try exec("ALTER TABLE beat_choice ADD COLUMN poems TEXT NOT NULL DEFAULT ''")
      }
    }
  }

  static let stressMarkColumns: Set<String> = ["doc", "line", "above", "below", "copy", "word", "part", "syllables", "mark", "ts", "layout", "copies"]

  /// Runs `body` in one transaction: all of its changes are kept, or (on an error) none.
  private func transaction(_ body: () throws -> Void) throws {
    try exec("BEGIN IMMEDIATE")
    do { try body(); try exec("COMMIT") } catch { try? exec("ROLLBACK"); throw error }
  }

  /// A table's column names (none if there's no such table).
  private func columns(_ table: String) throws -> [String] {
    try query("PRAGMA table_info(\(table))", []).compactMap { $0[1] as? String }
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

  // MARK: Beat view meter choices (Phase D: the meter the writer picks, per section of a document; a meter the app
  // suggests is never stored here, or anywhere)

  /// The writer's meter choices for a document, by section (a heading's text, or "" for a document with none),
  /// as `BeatChoice.storageKey` strings.
  public func beatChoices(doc: String) -> [String: String] { beatChoiceRows(doc: doc).mapValues(\.choice) }

  /// One stored meter choice; the first verse line of its poem when it was stored (`BeatDocument.opening(ofSection:)`;
  /// "" if not known, or another poem of its name had the same first line); and how the poems of its name were laid out
  /// then (`BeatDocument.poemsKey`; "" if not known; a key in review 5's shorter form is never matched, so that choice
  /// goes by its first line or is dropped). `BeatChosenPoems(placing:in:)` uses them to put it back on its poem when
  /// the document is opened.
  public struct BeatChoiceRow: Sendable, Hashable {
    public let choice: String
    public let opening: String
    public let poems: String
    public init(choice: String, opening: String = "", poems: String = "") { self.choice = choice; self.opening = opening; self.poems = poems }
  }

  /// The writer's meter choices for a document, by section, each with its poem's first line.
  public func beatChoiceRows(doc: String) -> [String: BeatChoiceRow] {
    var out: [String: BeatChoiceRow] = [:]
    for row in (try? query("SELECT section, choice, opening, poems FROM beat_choice WHERE doc=?", [doc])) ?? [] {
      if let s = row[0] as? String, let c = row[1] as? String {
        out[s] = BeatChoiceRow(choice: c, opening: row[2] as? String ?? "", poems: row[3] as? String ?? "")
      }
    }
    return out
  }

  /// Stores (or, with nil, forgets) the choice for one section of a document, with its poem's first verse line.
  public func setBeatChoice(_ choice: String?, doc: String, section: String, opening: String = "") {
    if let choice {
      try? run("INSERT OR REPLACE INTO beat_choice(doc, section, choice, ts, opening, poems) VALUES(?,?,?,?,?,'')",
               [doc, section, choice, Date().timeIntervalSince1970, opening])
    } else {
      try? run("DELETE FROM beat_choice WHERE doc=? AND section=?", [doc, section])
    }
  }

  /// Keeps exactly `rows` as a document's meter choices (by section key now).
  public func setBeatChoices(_ rows: [String: BeatChoiceRow], doc: String) {
    let now = beatChoiceRows(doc: doc)
    guard rows != now else { return }
    replaceBeatChoices(rows, doc: doc, ifStill: now)
  }

  /// Stores `rows` as a document's meter choices, but only if what is stored now is still `expected` (what the caller
  /// last read or wrote). Returns whether it did. So choices brought up to date while the writer types (their poems'
  /// first lines) are never written over a change made elsewhere, and never under a path the file has since left (a
  /// rename moves the choices away from it). One transaction.
  @discardableResult
  public func replaceBeatChoices(_ rows: [String: BeatChoiceRow], doc: String, ifStill expected: [String: BeatChoiceRow]) -> Bool {
    var done = false
    try? transaction {
      guard beatChoiceRows(doc: doc) == expected else { return }
      try run("DELETE FROM beat_choice WHERE doc=?", [doc])
      let ts = Date().timeIntervalSince1970
      for (s, r) in rows {
        try run("INSERT OR REPLACE INTO beat_choice(doc, section, choice, ts, opening, poems) VALUES(?,?,?,?,?,?)",
                [doc, s, r.choice, ts, r.opening, r.poems])
      }
      done = true
    }
    return done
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

  /// One stored line's marks, in the order set; the document layout its stored form was worked out in
  /// (`BeatDocument.layoutKey`; "" when not known); and how many verse lines had its text in that layout (review 5:
  /// when the document is opened after a change, a text whose number of lines changed loses its marks).
  public struct StressLine: Sendable, Equatable {
    public var marks: [WriterStress]
    public var layout: String
    public var copies: Int
    public init(marks: [WriterStress], layout: String = "", copies: Int = 0) { self.marks = marks; self.layout = layout; self.copies = copies }
  }

  /// Every mark the writer set in a document: by line (`BeatLineAnchor`: its exact text as the beat view scans it, its
  /// neighbours, and which copy of that text it was), each line's marks in the order they were set, with the layout
  /// that line was stored in. Each mark says which syllable of which word it is on (`WriterStress.word`, `part`, `of`),
  /// never a syllable's place in the line, which another meter can move. Which line of the document a stored line is,
  /// when the document is opened, is worked out by `BeatDocument.placeStored`.
  public func stressLines(doc: String) -> [BeatLineAnchor: StressLine] {
    var out: [BeatLineAnchor: StressLine] = [:]
    let rows = (try? query("SELECT line, above, below, copy, word, part, syllables, mark, layout, copies FROM stress_mark WHERE doc=? ORDER BY ts, rowid",
                           [doc])) ?? []
    for row in rows {
      guard let line = row[0] as? String, let above = row[1] as? String, let below = row[2] as? String,
            let copy = row[3] as? Int, let w = row[4] as? Int, let p = row[5] as? Int,
            let m = (row[7] as? String)?.first else { continue }
      let of = (row[6] as? Int).flatMap { $0 > 0 ? $0 : nil }
      guard let mark = WriterStress(mark: m, word: w, part: p, of: of) else { continue }
      let a = BeatLineAnchor(text: line, above: above, below: below, copy: copy)
      out[a, default: StressLine(marks: [], layout: row[8] as? String ?? "", copies: row[9] as? Int ?? 0)].marks.append(mark)
    }
    return out
  }

  /// `stressLines`, the marks only.
  public func stressMarks(doc: String) -> [BeatLineAnchor: [WriterStress]] { stressLines(doc: doc).mapValues(\.marks) }

  /// Keeps exactly `marks` as the writer's marks on one stored line of `doc` (none: the line has no marks). Each needs
  /// a word and part (`LineScan.writerStress(_:atSyllable:)`); one without is skipped.
  public func setStressMarks(_ marks: [WriterStress], doc: String, line: BeatLineAnchor, layout: String = "", copies: Int = 0) {
    try? transaction { try writeStressMarks(marks, doc: doc, line: line, layout: layout, copies: copies) }
  }

  private func deleteStressMarks(doc: String, line: BeatLineAnchor) throws {
    try run("DELETE FROM stress_mark WHERE doc=? AND line=? AND above=? AND below=? AND copy=?",
            [doc, line.text, line.above, line.below, line.copy])
  }

  private func writeStressMarks(_ marks: [WriterStress], doc: String, line: BeatLineAnchor, layout: String, copies: Int) throws {
    try deleteStressMarks(doc: doc, line: line)
    let ts = Date().timeIntervalSince1970
    for (k, m) in marks.enumerated() {
      guard let w = m.word, let p = m.part else { continue }
      try run("INSERT OR REPLACE INTO stress_mark(doc, line, above, below, copy, word, part, syllables, mark, ts, layout, copies) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
              [doc, line.text, line.above, line.below, line.copy, w, p, m.of ?? 0, String(m.mark), ts + Double(k) * 1e-6, layout, copies])
    }
  }

  /// Forgets the writer's marks in a document: on the stored lines given, or on every line (nil).
  public func clearStressMarks(doc: String, lines: Set<BeatLineAnchor>? = nil) {
    guard let lines else { try? run("DELETE FROM stress_mark WHERE doc=?", [doc]); return }
    try? transaction { for l in lines { try deleteStressMarks(doc: doc, line: l) } }
  }

  /// Forgets the marks on stored lines not in `keep`.
  public func pruneStressMarks(doc: String, keep: Set<BeatLineAnchor>) {
    let gone = Set(stressMarks(doc: doc).keys).subtracting(keep)
    if !gone.isEmpty { clearStressMarks(doc: doc, lines: gone) }
  }

  /// Stores `lines` as all of a document's marks, in one transaction. With `expected`, only if what is stored now is
  /// still that (what the caller last read or wrote), so marks brought up to date in the background are never written
  /// over a change made elsewhere, nor under a path the file has since left (a rename moves the marks away from it).
  /// Returns whether it stored them.
  @discardableResult
  public func replaceStressLines(_ lines: [BeatLineAnchor: StressLine], doc: String, ifStill expected: [BeatLineAnchor: StressLine]?) -> Bool {
    var done = false
    try? transaction {
      if let expected, stressLines(doc: doc) != expected { return }
      try run("DELETE FROM stress_mark WHERE doc=?", [doc])
      for (line, s) in lines { try writeStressMarks(s.marks, doc: doc, line: line, layout: s.layout, copies: s.copies) }
      done = true
    }
    return done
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
