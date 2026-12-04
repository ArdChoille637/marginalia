import Foundation

// The writer's stress marks and meter choices while a document is open (DECISIONS 2026-12-04, "This line only";
// reviews 4 to 6, 2026-12-04). Both follow the editor's own edits, not a guess from the text. A line the writer
// changes loses its marks at once, a line deleted takes its marks with it, a line added has none, and every other line
// keeps its own marks however far the text around it moves. A meter choice for a poem under a heading stays with the
// heading line and the poem's first verse line: changing or deleting the heading line drops the choice; typing inside
// the first line keeps it; any other edit to the first line drops it. If a poem is put in between the two, the choice
// follows the first line, but only while that is still the first line of a poem whose heading has the same name. The
// choice for the lines above the first heading (or a document with no headings) stays with their first verse line in
// the same way (review 6). All of this happens with the panel open or closed. Nothing is matched while the document is
// open. The database side (how marks and choices are stored, and put back when the document is opened, which is the
// only time one can land where the writer didn't set it, as `BeatLineID` and `BeatChosenPoems(placing:in:)` say) is
// `BeatLineAnchor`, `BeatDocument.placeStored` and `BeatChosenPoems(placing:in:)`.

/// A line of the open document by its place in the text: where it starts and how long it is (UTF-16, without its line
/// break, as `NSTextView` counts), and which part of it (0, or 1, 2… after a `<br>`).
public struct BeatLineRef: Sendable, Hashable {
  public let start: Int
  public let length: Int
  public let part: Int
  public init(start: Int, length: Int, part: Int = 0) { self.start = start; self.length = length; self.part = part }
}

/// One edit made in the editor, as `NSTextStorage` reports it, and where a line is after it.
struct BeatEdit {
  let text: NSString
  /// The edit replaced old `a..<b` with new `a..<a + newLength`.
  let a: Int, b: Int, newLength: Int, delta: Int, n: Int

  /// `editedRange` is the new text's range that replaced the old, `delta` how much longer the text got; `text` is the
  /// text after the edit. Nil when the edit doesn't fit the text.
  init?(_ text: NSString, editedRange: NSRange, changeInLength delta: Int) {
    let a = editedRange.location, b = a + editedRange.length - delta, n = text.length
    guard a >= 0, editedRange.length >= 0, b >= a, NSMaxRange(editedRange) <= n else { return nil }
    self.text = text; self.a = a; self.b = b; self.newLength = editedRange.length; self.delta = delta; self.n = n
  }

  func isBreak(_ i: Int) -> Bool { [0x0A, 0x0D, 0x2028, 0x2029, 0x85].contains(text.character(at: i)) }

  /// Where the line that started at `start` and was `length` long starts now; nil if the edit touched its characters
  /// (changed, deleted, or joined it to another line). Text added right before or after a line, on the same line,
  /// changes that line too.
  func moved(start s: Int, length: Int) -> Int? {
    let e = s + length
    if e <= a { return e < n && !isBreak(e) ? nil : s }   // before the edit (which may start right at its end)
    if s >= b {   // after the edit (which may end right at its start): moved, kept if it still starts a line
      let t = s + delta
      return t > 0 && (t > n || !isBreak(t - 1)) ? nil : t
    }
    return nil
  }

  /// The edit was made inside the line at `start`, `length` long, and added or removed no line break: the line is still
  /// one line, at the same start, `length + delta` long (typing in a line, or replacing words in it).
  func withinLine(start s: Int, length: Int) -> Bool {
    guard a >= s, b <= s + length else { return false }
    for i in a..<(a + newLength) where isBreak(i) { return false }
    return true
  }
}

/// The writer's marks on the lines of the open document, each line kept by its place in the text (`BeatLineRef`) and
/// moved by the editor's edits (`edit`).
public struct BeatMarkedLines: Sendable, Equatable {
  /// One marked line (one part of a line broken with `<br>`).
  public struct Row: Sendable, Equatable {
    /// The line as it was when marked: its text as the scanner saw it, and the comment open where it started
    /// (`BeatDocument.key(at:)`). Its marks show only while it still reads so (a comment opened above it, say, hides
    /// it, or shows other parts of it; its marks come back when the comment is closed).
    public var text: String
    /// How the marks are stored in the database: the line's text, neighbours and copy number, the document layout
    /// they were worked out in (`BeatDocument.layoutKey`; "" when the line couldn't be found in the last layout), and
    /// how many verse lines had its text then.
    public var anchor: BeatLineAnchor
    public var layout: String
    public var copies: Int
    /// The writer's marks, in the order set.
    public var marks: [WriterStress]
    public init(text: String, anchor: BeatLineAnchor, layout: String, copies: Int = 0, marks: [WriterStress]) {
      self.text = text; self.anchor = anchor; self.layout = layout; self.copies = copies; self.marks = marks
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
    for (a, r) in doc.placeStored(stored) {
      guard let s = stored[a], !s.marks.isEmpty else { continue }
      set(s.marks, at: doc.ref(ofRow: r), text: doc.rowKey(r), anchor: doc.rowAnchor(r), layout: key,
          copies: doc.copies(ofText: doc.rowText(r)))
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

  /// The writer's marks on the line at `ref`, while it reads `text` (`BeatDocument.key(at:)`; nil: none, or the line
  /// reads differently now).
  public func marks(at ref: BeatLineRef, text: String) -> [WriterStress]? {
    guard let r = row(at: ref), r.text == text else { return nil }
    return r.marks
  }

  /// Keeps exactly `marks` on the line at `ref` (none: the line has no marks), as reading `text`
  /// (`BeatDocument.key(at:)`), stored as `anchor` in `layout`, where `copies` lines had its text.
  public mutating func set(_ marks: [WriterStress], at ref: BeatLineRef, text: String, anchor: BeatLineAnchor, layout: String,
                           copies: Int = 0) {
    let row = Row(text: text, anchor: anchor, layout: layout, copies: copies, marks: marks)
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
    guard let e = BeatEdit(text, editedRange: editedRange, changeInLength: delta) else { lines = []; return false }
    guard !lines.isEmpty else { return true }
    var out: [Line] = []
    out.reserveCapacity(lines.count)
    for var l in lines {
      guard let s = e.moved(start: l.start, length: l.length) else { continue }   // touched: its marks go
      l.start = s
      out.append(l)
    }
    lines = out
    return true
  }

  /// Brings each row's stored form up to date with `doc` (the text as it is now): its neighbours, copy number and
  /// number of copies now, and `doc`'s layout key. A row that doesn't read the same in `doc` keeps its old stored form,
  /// with no layout (so when the document is opened again it is put back only if nothing changed since).
  public mutating func reanchor(_ doc: BeatDocument) {
    let key = doc.layoutKey
    for i in lines.indices {
      for (part, var row) in lines[i].rows {
        if let r = doc.row(of: BeatLineRef(start: lines[i].start, length: lines[i].length, part: part)), doc.rowKey(r) == row.text {
          row.anchor = doc.rowAnchor(r); row.layout = key; row.copies = doc.copies(ofText: doc.rowText(r))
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
        out[a] = AppDatabase.StressLine(marks: r.marks, layout: r.layout, copies: r.copies)
      }
    }
    return out
  }
}

/// The writer's meter choices for the open document (DECISIONS 2026-12-03: the writer picks the meter for each poem;
/// reviews 5 and 6, 2026-12-04). Only the writer's own: the meter Marginalia suggests for a poem with no choice
/// (`BeatSuggestion`) is never kept here. Each choice is kept with lines of its poem, by their places in the text, and moved by
/// the editor's edits (`edit`) whether the beat panel is open or not.
/// A poem under a heading: its choice is kept with the heading's line and the poem's first verse line.
/// - the heading line changed or deleted: the choice is dropped (a renamed heading doesn't carry its choice);
/// - the poem's first verse line revised (typed in, words replaced): the choice stays, and is stored with the new line;
/// - the poem's first verse line broken in two, joined to another line, or covered by an edit with other lines (a paste
///   over it, the line or its stanza deleted): the choice is dropped, since which poem it belongs to can't be told;
/// - a poem of the same name added or removed anywhere: the choice stays on its own heading.
/// If an edit leaves the first line under another heading (a new heading typed between the two), the choice no longer
/// shows, since which poem it belongs to can't be told; it shows again if that is undone. When a stanza is added above
/// the poem's first line, the new first line is looked up a second after typing stops (`settle`).
/// The lines above the first heading (or a document with no headings): the choice is kept with their first verse line
/// (review 6; before, it stayed with whatever lines were above the first heading, so it could show on a new poem typed
/// there). Revising that line keeps the choice; changing it any other way, or deleting it, drops it. While that line is
/// not verse above the first heading (a heading typed above it, say), the choice doesn't show. A choice made for a
/// document with no headings and no verse yet shows on the lines written in it next, while it has no headings.
/// A choice is for a whole poem: lines added to it, or joined to it by deleting the heading below it, show it too.
public struct BeatChosenPoems: Sendable, Equatable {
  /// A choice for a poem under a heading.
  public struct Poem: Sendable, Equatable {
    /// The heading's line by its place (the title line of an underlined heading).
    public var heading: BeatLineRef
    /// The poem's first verse line by its place (nil: the poem had no verse when this was last looked up).
    public var first: BeatLineRef?
    /// The name of the poem's heading when the choice was made or the file opened (`BeatSection.name`).
    public var name: String
    public var choice: BeatChoice
  }
  /// The choice for the lines above the first heading, or the whole document when it has no headings.
  public private(set) var top: BeatChoice?
  /// Their first verse line by its place (nil: there was none when this was last looked up).
  public private(set) var topFirst: BeatLineRef?
  /// In the order of the text.
  public private(set) var poems: [Poem] = []

  public init() {}

  public var isEmpty: Bool { top == nil && poems.isEmpty }

  /// The choices stored for a document (`AppDatabase.beatChoiceRows`: by the poems' section keys then, each with its
  /// poem's first line and its `poemsKey`), put back on its poems as they are now (reviews 5 and 6).
  /// The choice for the lines above the first heading: only if their first verse line is the one stored (the same
  /// words, ignoring case and punctuation: `BeatDocument.opening`).
  /// A poem under a heading, among the poems with its heading's name now:
  /// - to the one at its old place, if the number of poems with that name is the same, every other one of them reads
  ///   exactly as before (all its verse lines, compared by a 64-bit hash), and this one kept either its first line or the
  ///   rest of its lines;
  /// - else to the one whose first line is the one stored, if exactly one has it (a first line is stored only when no
  ///   other poem of that name had it) and no other poem of that name shares a verse line with it (a copy of the poem,
  ///   even with its first line revised, makes it unclear which is the one chosen);
  /// - else it is dropped, as are two choices that would land on one poem.
  /// What the file alone can't tell apart, and so where a choice can land on a poem the writer didn't make it for:
  /// - the lines above the first heading whose first verse line has the stored words (ignoring case and punctuation),
  ///   even if another program deleted the chosen lines and wrote that line again;
  /// - the poem of the same heading name at the old place, when every other poem of that name reads exactly as before
  ///   and this one kept its exact first line or all its other lines: so if another program replaced the poem with one
  ///   that starts the same way or goes on the same way, or replaced the only line of a one-line poem, that poem gets
  ///   the choice;
  /// - the one poem of that name whose first line has the stored words and which shares no line with another poem of
  ///   that name: a one-line poem copied in another program and the original's line revised gives the choice to the
  ///   copy.
  public init(placing stored: [String: AppDatabase.BeatChoiceRow], in doc: BeatDocument) {
    let openings = doc.sectionOpenings, firstRows = doc.sectionFirstRows
    if let r = stored[""], let c = BeatChoice(storageKey: r.choice), r.opening == openings[0],
       doc.sectionCount == 1 || doc.sectionKeys.contains("") {
      top = c; topFirst = doc.openingRef(ofSection: 0, firstRows: firstRows)
    }
    let named = stored.filter { !$0.key.isEmpty }
    guard !named.isEmpty else { return }
    let hashes = doc.sectionHashes
    var byName: [String: [Int]] = [:]
    for si in 1..<doc.sectionCount { byName[doc.section(si).name, default: []].append(si) }
    var target: [Int: [BeatChoice]] = [:]
    for (key, row) in named {
      guard let c = BeatChoice(storageKey: row.choice) else { continue }
      let (name, ordinal) = BeatDocument.split(key)
      guard let secs = byName[name] else { continue }
      // By its place: the same poems of this name around it, and this one still partly as it was.
      let was = row.poems.split(separator: ":", omittingEmptySubsequences: false)
      if was.count == 4, secs.indices.contains(ordinal - 1) {
        let si = secs[ordinal - 1]
        let now = doc.poemsKey(ofSection: si, hashes: hashes).split(separator: ":", omittingEmptySubsequences: false)
        if now[0] == was[0], now[1] == was[1], now[2] == was[2] || now[3] == was[3] {
          target[si, default: []].append(c)
          continue
        }
      }
      // By its first line: on exactly one poem of this name, and no other poem of this name shares a line with it.
      guard !row.opening.isEmpty else { continue }
      let same = secs.filter { openings[$0] == row.opening }
      guard same.count == 1 else { continue }
      let mine = doc.verseTexts(ofSection: same[0])
      if secs.contains(where: { $0 != same[0] && !doc.verseTexts(ofSection: $0).isDisjoint(with: mine) }) { continue }
      target[same[0], default: []].append(c)
    }
    for (si, cs) in target.sorted(by: { $0.key < $1.key }) where cs.count == 1 {
      poems.append(Poem(heading: doc.headingRef(ofSection: si)!, first: doc.openingRef(ofSection: si, firstRows: firstRows), name: doc.section(si).name, choice: cs[0]))
    }
  }

  /// One edit made in the editor (as `BeatMarkedLines.edit`). A heading line the edit touched loses its choice. So
  /// does a first line the edit touched (a poem's, or that of the lines above the first heading), unless the edit was
  /// made inside it with no line break added or removed (a revision: it is still that first line). Returns false when
  /// the edit doesn't fit the text (then no choice is kept: the caller reads them again from the database).
  @discardableResult
  public mutating func edit(in text: NSString, editedRange: NSRange, changeInLength delta: Int) -> Bool {
    guard let e = BeatEdit(text, editedRange: editedRange, changeInLength: delta) else { poems = []; top = nil; topFirst = nil; return false }
    func follow(_ f: BeatLineRef) -> BeatLineRef? {
      if e.withinLine(start: f.start, length: f.length) { return BeatLineRef(start: f.start, length: f.length + delta) }
      return e.moved(start: f.start, length: f.length).map { BeatLineRef(start: $0, length: f.length) }
    }
    if top != nil, let f = topFirst {
      if let g = follow(f) { topFirst = g } else { top = nil; topFirst = nil }
    }
    guard !poems.isEmpty else { return true }
    var out: [Poem] = []
    for var p in poems {
      guard let h = e.moved(start: p.heading.start, length: p.heading.length) else { continue }
      p.heading = BeatLineRef(start: h, length: p.heading.length)
      if let f = p.first {
        guard let g = follow(f) else { continue }
        p.first = g
      }
      out.append(p)
    }
    poems = out
    return true
  }

  /// Each choice on the poem it belongs to in `doc` (the text these choices were kept for): by section index, with
  /// its place in `poems` (nil for `top`). The top choice goes to section 0 while its first line is verse there (or,
  /// if it was made for a document with no verse, while the document has no headings). A poem's choice goes to the
  /// section its heading line heads, if its first line is still in that section. If a poem was put in between the two
  /// (so the heading now heads the new poem), the choice follows the first line instead, but only when that line is still the
  /// first verse line of a poem and that poem's heading has the same name. Otherwise the choice is left out, and so are
  /// two choices that would land on one poem.
  func placed(in doc: BeatDocument) -> [(section: Int, choice: BeatChoice, poem: Int?)] {
    var out: [(section: Int, choice: BeatChoice, poem: Int?)] = []
    if let top {
      if let f = topFirst {
        if doc.isVerse(at: f, inSection: 0) { out.append((0, top, nil)) }
      } else if doc.sectionCount == 1 {
        out.append((0, top, nil))
      }
    }
    var firstRows: [Int?]? = nil
    var found: [(section: Int, choice: BeatChoice, poem: Int?)] = []
    for (i, p) in poems.enumerated() {
      guard var si = doc.section(ofHeadingAt: p.heading) else { continue }
      if let f = p.first, let sf = doc.section(ofLineAt: f), sf != si {
        if firstRows == nil { firstRows = doc.sectionFirstRows }
        guard sf > 0, doc.section(sf).name == p.name, doc.openingRef(ofSection: sf, firstRows: firstRows!) == f else { continue }
        si = sf
      } else if p.first != nil && doc.section(ofLineAt: p.first!) == nil {
        continue
      }
      found.append((si, p.choice, i))
    }
    var count: [Int: Int] = [:]
    for f in found { count[f.section, default: 0] += 1 }
    out += found.filter { count[$0.section] == 1 }
    return out
  }

  /// The choices by the section keys of their poems in `doc`.
  public func choices(in doc: BeatDocument) -> [String: BeatChoice] {
    var out: [String: BeatChoice] = [:]
    for p in placed(in: doc) { out[doc.section(p.section).key] = p.choice }
    return out
  }

  /// What the database keeps for them (`AppDatabase.replaceBeatChoices`): by the section key of each poem in `doc`,
  /// with its first line (for a poem under a heading, only when no other poem of its name has that first line) and,
  /// for a poem under a heading, its `poemsKey`.
  public func rows(in doc: BeatDocument) -> [String: AppDatabase.BeatChoiceRow] {
    let placed = placed(in: doc)
    guard !placed.isEmpty else { return [:] }
    let openings = doc.sectionOpenings
    var hashes: BeatDocument.SectionHashes?
    var out: [String: AppDatabase.BeatChoiceRow] = [:]
    for p in placed {
      let s = doc.section(p.section)
      if p.section == 0 { out[""] = AppDatabase.BeatChoiceRow(choice: p.choice.storageKey, opening: openings[0]); continue }
      let o = openings[p.section]
      let unique = !o.isEmpty && (1..<doc.sectionCount).filter { doc.section($0).name == s.name && openings[$0] == o }.count == 1
      if hashes == nil { hashes = doc.sectionHashes }
      out[s.key] = AppDatabase.BeatChoiceRow(choice: p.choice.storageKey, opening: unique ? o : "",
                                             poems: doc.poemsKey(ofSection: p.section, hashes: hashes!))
    }
    return out
  }

  /// Looks up each poem's heading and first verse line again in `doc` (the text these choices were kept for): a choice
  /// that followed its first line (`placed`) now keeps the heading of the poem it is on; the top choice keeps the first
  /// verse line above the first heading now.
  public mutating func settle(in doc: BeatDocument) {
    let firstRows = doc.sectionFirstRows
    for p in placed(in: doc) {
      guard let i = p.poem else { topFirst = doc.openingRef(ofSection: 0, firstRows: firstRows); continue }
      poems[i].heading = doc.headingRef(ofSection: p.section)!
      poems[i].first = doc.openingRef(ofSection: p.section, firstRows: firstRows)
      poems[i].name = doc.section(p.section).name
    }
  }

  /// Sets (or, with nil, forgets) the choice for `section` of `doc` (the text these choices were kept for).
  public mutating func set(_ c: BeatChoice?, for section: BeatSection, in doc: BeatDocument) {
    guard let si = doc.sectionIndex(key: section.key), si > 0, let h = doc.headingRef(ofSection: si) else {
      if section.key.isEmpty { top = c; topFirst = c == nil ? nil : doc.openingRef(ofSection: 0, firstRows: doc.sectionFirstRows) }
      return
    }
    settle(in: doc)   // a choice that followed its first line under this heading's poem is this poem's choice
    let mine = Set(placed(in: doc).filter { $0.section == si }.compactMap(\.poem))
    poems = poems.indices.filter { !mine.contains($0) && poems[$0].heading != h }.map { poems[$0] }
    guard let c else { return }
    let p = Poem(heading: h, first: doc.openingRef(ofSection: si, firstRows: doc.sectionFirstRows), name: doc.section(si).name, choice: c)
    poems.insert(p, at: poems.firstIndex { $0.heading.start > h.start } ?? poems.count)
  }
}
