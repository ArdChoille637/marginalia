import Foundation

// The writer's stress marks while a document is open (DECISIONS 2026-12-04, "This line only"; review-4 follow-up,
// 2026-12-04). Marks are kept per line and follow the editor's own edits, not a guess from the text: a line the writer
// changes loses its marks at once, a line deleted takes its marks with it, a line added has none, and every other line
// keeps its own marks however far the text around it moves. Nothing is matched while the document is open. The database
// side (how marks are stored, and put back when the document is opened) is `BeatLineAnchor` and
// `BeatDocument.placeStored`.

/// A line of the open document by its place in the text: where it starts and how long it is (UTF-16, without its line
/// break, as `NSTextView` counts), and which part of it (0, or 1, 2… after a `<br>`).
public struct BeatLineRef: Sendable, Hashable {
  public let start: Int
  public let length: Int
  public let part: Int
  public init(start: Int, length: Int, part: Int = 0) { self.start = start; self.length = length; self.part = part }
}

/// The writer's marks on the lines of the open document, each line kept by its place in the text (`BeatLineRef`) and
/// moved by the editor's edits (`edit`).
public struct BeatMarkedLines: Sendable, Equatable {
  /// One marked line (one part of a line broken with `<br>`).
  public struct Row: Sendable, Equatable {
    /// The line as the scanner saw it when it was marked. Its marks show only while it still reads so (a comment opened
    /// above it, say, hides it for a moment; its marks come back when the comment is closed).
    public var text: String
    /// How the marks are stored in the database: the line's text, neighbours and copy number, and the document layout
    /// they were worked out in (`BeatDocument.layoutKey`; "" when the line couldn't be found in the last layout).
    public var anchor: BeatLineAnchor
    public var layout: String
    /// The writer's marks, in the order set.
    public var marks: [WriterStress]
    public init(text: String, anchor: BeatLineAnchor, layout: String, marks: [WriterStress]) {
      self.text = text; self.anchor = anchor; self.layout = layout; self.marks = marks
    }
  }
  /// A document line with marks.
  public struct Line: Sendable, Equatable {
    public var start: Int
    public var length: Int
    /// By part.
    public var rows: [Int: Row]
  }

  /// In the order of the text.
  public private(set) var lines: [Line] = []

  public init() {}

  /// The marks stored for a document (`AppDatabase.stressLines`), put back on its lines as it is now
  /// (`BeatDocument.placeStored`). Stored lines that can't be placed for certain are left out.
  public init(placing stored: [BeatLineAnchor: AppDatabase.StressLine], in doc: BeatDocument) {
    let key = doc.layoutKey
    for (a, r) in doc.placeStored(stored.mapValues(\.layout)) {
      guard let s = stored[a], !s.marks.isEmpty else { continue }
      set(s.marks, at: doc.ref(ofRow: r), text: doc.rowText(r), anchor: doc.rowAnchor(r), layout: key)
    }
  }

  public var isEmpty: Bool { lines.isEmpty }

  /// How many marks in all.
  public var markCount: Int { lines.reduce(0) { $0 + $1.rows.values.reduce(0) { $0 + $1.marks.count } } }

  private func index(of start: Int) -> Int? {
    var lo = 0, hi = lines.count - 1
    while lo <= hi {
      let mid = (lo + hi) / 2
      if lines[mid].start == start { return mid }
      if lines[mid].start < start { lo = mid + 1 } else { hi = mid - 1 }
    }
    return nil
  }

  /// The row at `ref`, if the line there is the one marked (same place and length).
  public func row(at ref: BeatLineRef) -> Row? {
    guard let i = index(of: ref.start), lines[i].length == ref.length else { return nil }
    return lines[i].rows[ref.part]
  }

  /// The writer's marks on the line at `ref`, while it reads `text` (nil: none, or the line reads differently now).
  public func marks(at ref: BeatLineRef, text: String) -> [WriterStress]? {
    guard let r = row(at: ref), r.text == text else { return nil }
    return r.marks
  }

  /// Keeps exactly `marks` on the line at `ref` (none: the line has no marks), as reading `text`, stored as `anchor`
  /// in `layout`.
  public mutating func set(_ marks: [WriterStress], at ref: BeatLineRef, text: String, anchor: BeatLineAnchor, layout: String) {
    let row = Row(text: text, anchor: anchor, layout: layout, marks: marks)
    if let i = index(of: ref.start) {
      if lines[i].length != ref.length { lines[i].rows = [:]; lines[i].length = ref.length }
      lines[i].rows[ref.part] = marks.isEmpty ? nil : row
      if lines[i].rows.isEmpty { lines.remove(at: i) }
    } else if !marks.isEmpty {
      let at = lines.firstIndex { $0.start > ref.start } ?? lines.count
      lines.insert(Line(start: ref.start, length: ref.length, rows: [ref.part: row]), at: at)
    }
  }

  /// Forgets the marks on the line at `ref` (that part of it). Returns whether it had any.
  @discardableResult public mutating func remove(at ref: BeatLineRef) -> Bool {
    guard let i = index(of: ref.start), lines[i].length == ref.length, lines[i].rows[ref.part] != nil else { return false }
    lines[i].rows[ref.part] = nil
    if lines[i].rows.isEmpty { lines.remove(at: i) }
    return true
  }

  /// One edit made in the editor, as `NSTextStorage` reports it: `editedRange` is the new text's range that replaced
  /// the old, `changeInLength` how much longer the text got; `text` is the text after the edit. A marked line whose
  /// characters the edit touched (changed, deleted, or joined to another line) loses its marks. One the edit only moved
  /// keeps them at its new place. Text added right before or after a line, on the same line, changes that line too.
  /// Returns false when the edit doesn't fit the text (then nothing is kept: the caller reads the marks again from the
  /// database).
  @discardableResult
  public mutating func edit(in text: NSString, editedRange: NSRange, changeInLength delta: Int) -> Bool {
    let a = editedRange.location, b = a + editedRange.length - delta, n = text.length
    guard a >= 0, editedRange.length >= 0, b >= a, NSMaxRange(editedRange) <= n else { lines = []; return false }
    guard !lines.isEmpty else { return true }
    func isBreak(_ i: Int) -> Bool { [0x0A, 0x0D, 0x2028, 0x2029, 0x85].contains(text.character(at: i)) }
    var out: [Line] = []
    out.reserveCapacity(lines.count)
    for var l in lines {
      let s = l.start, e = l.start + l.length
      if e <= a {
        // Before the edit (which may start right at its end): kept if it still ends there.
        if e < n && !isBreak(e) { continue }
        out.append(l)
      } else if s >= b {
        // After the edit (which may end right at its start): moved, kept if it still starts a line.
        l.start = s + delta
        if l.start > 0 && (l.start > n || !isBreak(l.start - 1)) { continue }
        out.append(l)
      }
      // Otherwise the edit touched the line: its marks go.
    }
    lines = out
    return true
  }

  /// Brings each row's stored form up to date with `doc` (the text as it is now): its neighbours and copy number now,
  /// and `doc`'s layout key. A row that doesn't read the same in `doc` keeps its old stored form, with no layout (so it
  /// is put back only with certainty when the document is opened again).
  public mutating func reanchor(_ doc: BeatDocument) {
    let key = doc.layoutKey
    for i in lines.indices {
      for (part, var row) in lines[i].rows {
        if let r = doc.row(of: BeatLineRef(start: lines[i].start, length: lines[i].length, part: part)), doc.rowText(r) == row.text {
          row.anchor = doc.rowAnchor(r); row.layout = key
        } else {
          row.layout = ""
        }
        lines[i].rows[part] = row
      }
    }
  }

  /// What the database keeps (`AppDatabase.replaceStressLines`): each marked row by its stored form. Two rows with the
  /// same stored form (one of them out of date) can't both be kept: the one found in the last layout is, or neither.
  public var stored: [BeatLineAnchor: AppDatabase.StressLine] {
    var by: [BeatLineAnchor: [Row]] = [:]
    for l in lines { for part in l.rows.keys.sorted() { let r = l.rows[part]!; if !r.marks.isEmpty { by[r.anchor, default: []].append(r) } } }
    var out: [BeatLineAnchor: AppDatabase.StressLine] = [:]
    for (a, rows) in by {
      let placed = rows.filter { !$0.layout.isEmpty }
      if let r = rows.count == 1 ? rows[0] : (placed.count == 1 ? placed[0] : nil) {
        out[a] = AppDatabase.StressLine(marks: r.marks, layout: r.layout)
      }
    }
    return out
  }
}
