import Foundation

// Beat view, text side (Phase D; DECISIONS 2026-12-03: the writer picks the meter; 2026-12-04: with no pick, the app
// suggests one only when detection is sure, see BeatSuggest.swift).
// Which lines go to `MeterScanner.scanPassage`, which poem (section) they belong to, and how the writer's choice is
// stored. No dictionary in here.

/// The lines the beat view scans: the stanza the cursor is in, or the lines a selection touches.
public struct BeatPassage: Sendable, Equatable {
  public enum Scope: Sendable, Equatable { case stanza, selection }

  public let scope: Scope
  /// The lines as handed to the scanner, in order. Markdown and HTML markup is taken off (line-break marks, block-quote
  /// marks, tags, comments, character references, links, Obsidian block IDs). A line that ends a stanza (blank, a
  /// heading, `---`, a code fence) is "". Comments are left out altogether: they neither count as lines nor end the
  /// stanza. A line broken with `<br>` gives one entry per part, all with the same line number.
  public let lines: [String]
  /// The document line (0-based) each entry of `lines` comes from.
  public let lineNumbers: [Int]
  /// Index in `lines` of the line the cursor is on, if it's one of them.
  public let caretLine: Int?
  /// The passage was cut to `maxLines` lines around the cursor (or from the selection's start).
  public let truncated: Bool
  /// The poem the passage belongs to (the writer's meter choice is kept per section).
  public let section: BeatSection
  /// Verse lines in the whole stanza (or the whole selection) before any cut.
  public let totalLines: Int
  /// Per entry of `lines`: how many verse lines above it in the document have exactly its text (0 for the first, and
  /// for a stanza break). With the text, it tells two copies of one line apart (`id(ofLine:)`).
  public let copies: [Int]
  /// Per entry of `lines`: the nearest verse line above it and below it in the document, as the scanner sees them (""
  /// at the top or bottom of the document, and for a stanza break). Kept with the writer's stress marks
  /// (`anchor(ofLine:)`), so the marks find their own copy of a repeated line again.
  public let above: [String]
  public let below: [String]
  /// Per entry of `lines`: which part of its document line it is (0, or 1, 2… after a `<br>`; 0 for a stanza break).
  /// With the line's place in the text, it names the line the writer's stress marks are kept with (`BeatLineRef`).
  public let parts: [Int]

  /// research/25 bar (g) times `scanPassage` on 40 lines; the view never asks for more.
  public static let maxLines = 40

  public init(scope: Scope, lines: [String], lineNumbers: [Int], caretLine: Int?, truncated: Bool, section: BeatSection,
              totalLines: Int, copies: [Int]? = nil, above: [String]? = nil, below: [String]? = nil, parts: [Int]? = nil) {
    self.scope = scope; self.lines = lines; self.lineNumbers = lineNumbers; self.caretLine = caretLine
    self.truncated = truncated; self.section = section; self.totalLines = totalLines
    self.copies = copies ?? [Int](repeating: 0, count: lines.count)
    self.above = above ?? [String](repeating: "", count: lines.count)
    self.below = below ?? [String](repeating: "", count: lines.count)
    self.parts = parts ?? [Int](repeating: 0, count: lines.count)
  }

  /// Which line of the document `lines[k]` is, in the document as it is now (`BeatLineID`).
  public func id(ofLine k: Int) -> BeatLineID { BeatLineID(text: lines[k], copy: copies.indices.contains(k) ? copies[k] : 0) }

  /// `lines[k]` as the writer's stress marks are stored with it (`BeatLineAnchor`): its text, its neighbours, its copy.
  public func anchor(ofLine k: Int) -> BeatLineAnchor {
    BeatLineAnchor(text: lines[k], above: above.indices.contains(k) ? above[k] : "",
                   below: below.indices.contains(k) ? below[k] : "", copy: copies.indices.contains(k) ? copies[k] : 0)
  }

  /// 0-based document line of `lines[0]`.
  public var firstLine: Int { lineNumbers.first ?? 0 }

  /// Verse lines on show (stanza breaks not counted).
  public var shownLines: Int { lines.filter { !$0.isEmpty }.count }

  /// The footer's count, in plain words: "12 lines", or "showing 39 of 41 lines" after a cut.
  public var countText: String {
    let n = shownLines
    return truncated ? "showing \(n) of \(totalLines) lines" : "\(n) line\(n == 1 ? "" : "s")"
  }

  /// Shorthand for `BeatDocument(text).passage(selection:commonMetre:)`.
  public static func at(_ text: String, selection: NSRange, commonMetre: Bool = false) -> BeatPassage? {
    BeatDocument(text).passage(selection: selection, commonMetre: commonMetre)
  }
}

/// One verse line of the document as it is now: its exact text (as the scanner sees it), and which copy of that text it
/// is, counting from the top of the document (0 for the first line with this text). Two lines with the same words (a
/// refrain) are different lines. The number holds only for this text: adding, deleting or changing a copy above a line
/// changes it.
///
/// How the writer's stress marks keep to their line (reviews 5 and 6, 2026-12-04). The rule: a mark may be lost, but it
/// must never show on a line the writer did not set it on.
/// - While the document is open, marks follow the editor's own edits, never a match of the text (`BeatMarkedLines`).
///   A line whose characters an edit touches loses its marks; a line deleted takes its marks with it; a line added has
///   none; every other line keeps its marks at its new place. A mark shows only while its line reads as it did when it
///   was set, starting in the same comment (`BeatDocument.key(at:)`): a comment opened above can hide marks, and they
///   show again when it is closed. So while the document is open, a mark never shows on another line. (If an edit
///   ever reaches the marks without its report, or with one that doesn't fit the text, they are read again from the
///   database, as when the document is opened.)
/// - In the database, each marked line is stored with its text, the verse line above and below it, its copy number,
///   the layout of the document then (`BeatDocument.layoutKey`) and how many lines had its text then
///   (`AppDatabase.StressLine`). When the document is opened, `BeatDocument.placeStored` puts each back only on a line
///   with the same text, the same verse lines just above and below it, and the same copy number; and, unless the verse
///   lines are exactly as stored, only if the number of lines with that text is unchanged and no other line with that
///   text has those neighbours.
/// What can be lost:
/// - marks on a line an edit touches, even when it is typed back as it was, or brought back by undo;
/// - marks on lines a multi-line paste, Replace All or a cut covers;
/// - marks on a line hidden by a comment when the document is closed;
/// - after the text changed in another program (or in the second before the app was stopped without quitting, before
///   it stored the marks' lines): every mark on a line whose verse line above or below changed, or that moved among the
///   lines with its words; and every mark on a text whose number of lines changed (a chorus added or removed anywhere,
///   a third copy beside a pair), or with two lines that have the same words and the same neighbours.
/// Where a mark can land that the writer didn't set it on: only when the marks are read from the database, and only
/// on a line with the same words, the same verse lines just above and below it, and the same place among the lines
/// with its words, as the marked line had when its marks were stored. That happens when the marked line was deleted
/// (in another program, or just before the app was stopped) and the same words were written again in its place. The
/// file alone can't tell that line from the one marked.
public struct BeatLineID: Sendable, Hashable {
  public let text: String
  public let copy: Int
  public init(text: String, copy: Int = 0) { self.text = text; self.copy = copy }
}

/// A verse line as the writer's stress marks are stored with it in the database: its exact text (as the scanner sees
/// it), the nearest verse line above it and below it in the document, read the same way ("" when there is none, at the
/// top or bottom of the document), and which copy of its text it was, counting from the top. Used only when the
/// document is opened (`BeatDocument.placeStored`); while it is open, marks follow the editor's edits instead.
public struct BeatLineAnchor: Sendable, Hashable {
  public let text: String
  public let above: String
  public let below: String
  public let copy: Int
  public init(text: String, above: String = "", below: String = "", copy: Int = 0) {
    self.text = text; self.above = above; self.below = below; self.copy = copy
  }
  /// The line it names, in the document it was stored from.
  public var id: BeatLineID { BeatLineID(text: text, copy: copy) }
}

/// One poem in a document: the lines under a heading, or the lines before the first heading.
public struct BeatSection: Sendable, Hashable {
  /// How the writer's choice for it is stored. "" = before the first heading (or a document with none); otherwise the
  /// heading's name, with "\u{1F}2", "\u{1F}3"… added for a second, third… heading of the same name (an empty heading is
  /// always numbered, so it never shares "" with the lines above every heading).
  public let key: String
  /// The heading's text with its markup taken off ("" before the first heading).
  public let name: String
  /// 0 before the first heading; otherwise which heading of this name it is (1, 2, …).
  public let ordinal: Int
  /// How many headings in the document have this name.
  public let sameName: Int
  /// The document has at least one heading.
  public let documentHasHeadings: Bool

  public init(key: String, name: String, ordinal: Int, sameName: Int, documentHasHeadings: Bool) {
    self.key = key; self.name = name; self.ordinal = ordinal; self.sameName = sameName
    self.documentHasHeadings = documentHasHeadings
  }

  /// The lines before any heading, in a document with or without headings.
  public static func top(documentHasHeadings: Bool) -> BeatSection {
    BeatSection(key: "", name: "", ordinal: 0, sameName: 0, documentHasHeadings: documentHasHeadings)
  }

  static func key(name: String, ordinal: Int) -> String {
    if ordinal == 0 { return "" }
    return ordinal == 1 && !name.isEmpty ? name : "\(name)\u{1F}\(ordinal)"
  }

  /// Whose meter the picker sets, in plain words.
  public var label: String {
    if ordinal == 0 {
      return documentHasHeadings ? "Meter for the lines above the first heading" : "Meter for this document"
    }
    let which = sameName > 1 ? " (the \(BeatSection.ordinalWord(ordinal)) heading with this name)" : ""
    if name.isEmpty { return "Meter for the poem under the empty heading" + (sameName > 1 ? " (the \(BeatSection.ordinalWord(ordinal)) one)" : "") }
    return "Meter for “\(name)”" + which
  }

  static func ordinalWord(_ n: Int) -> String {
    let words = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
    return words.indices.contains(n - 1) ? words[n - 1] : "number \(n)"
  }
}

/// A document read for the beat view: its lines, which of them hold verse, and which poem each belongs to.
public struct BeatDocument: Sendable {
  let doc: DocumentLines

  public init(_ text: String) { doc = DocumentLines(text) }

  /// The section of the line holding UTF-16 offset `offset`.
  public func section(at offset: Int) -> BeatSection { section(for: NSRange(location: offset, length: 0)) }

  /// The section a cursor or selection belongs to. A selection belongs to the poem of the first verse line it holds
  /// (a selection started on a blank line, a heading's underline or front matter takes the poem below); a bare cursor,
  /// or a selection with no verse, to the poem of the line it starts on.
  public func section(for selection: NSRange) -> BeatSection {
    let caret = doc.firstRow[doc.lineIndex(ofOffset: selection.location)]
    if selection.length > 0 {
      let last = doc.lastRow(ofLine: doc.lineIndex(ofOffset: max(selection.location, NSMaxRange(selection) - 1)))
      if let v = (caret...max(caret, last)).first(where: { doc.kinds[$0] == .verse }) { return doc.sections[doc.rowSection[v]] }
    }
    return doc.sections[doc.rowSection[caret]]
  }

  /// Every section key in use: each heading's, and "" when there is verse above the first heading. A stored choice
  /// for any other key belongs to a heading that has been renamed or removed.
  public var sectionKeys: Set<String> {
    var keys = Set(doc.sections.dropFirst().map(\.key))
    if doc.rowSection.indices.contains(where: { doc.rowSection[$0] == 0 && doc.kinds[$0] == .verse }) { keys.insert("") }
    return keys
  }

  /// Every verse line as the scanner sees it (`BeatPassage.lines`): the lines the writer's stress marks can belong to.
  /// Marks kept for any other line belong to text that has been changed or deleted.
  public var verseLines: Set<String> { Set(doc.kinds.indices.filter { doc.kinds[$0] == .verse }.map { doc.rowText[$0] }) }

  /// Every verse line by its text and which copy of that text it is (`BeatLineID`).
  public var verseLineIDs: Set<BeatLineID> {
    Set(doc.kinds.indices.filter { doc.kinds[$0] == .verse }.map { BeatLineID(text: doc.rowText[$0], copy: doc.rowCopy[$0]) })
  }

  /// The document's first verse line, lower-cased, letters, digits and single spaces only (at most 80 characters).
  /// Kept with the writer's choices, to recognise the same poem after another program saves it as a new file.
  public var opening: String {
    guard let v = doc.kinds.firstIndex(of: .verse) else { return "" }
    return BeatDocument.plain(doc.rowText[v])
  }

  static func plain(_ line: String) -> String {
    let s = line.lowercased().map { $0.isLetter || $0.isNumber ? $0 : " " }
    return String(String(s).split(separator: " ").joined(separator: " ").prefix(80))
  }

  /// The first verse line of the poem with key `key` (`BeatSection.key`), as `opening` gives it ("" when the poem has
  /// no verse yet, or there's no such poem).
  public func opening(ofSection key: String) -> String {
    guard let si = doc.sections.firstIndex(where: { $0.key == key }) else { return "" }
    return sectionOpenings[si]
  }

  static func split(_ key: String) -> (name: String, ordinal: Int) {
    guard let cut = key.firstIndex(of: "\u{1F}") else { return (key, 1) }
    return (String(key[..<cut]), Int(key[key.index(after: cut)...]) ?? 1)
  }

  /// Per section (as `doc.sections`): its first verse line, as `opening(ofSection:)` gives it.
  var sectionOpenings: [String] { sectionFirstRows.map { $0.map { BeatDocument.plain(doc.rowText[$0]) } ?? "" } }

  /// Per section: the row of its first verse line (nil: it has none yet).
  var sectionFirstRows: [Int?] {
    var out = [Int?](repeating: nil, count: doc.sections.count)
    for r in doc.kinds.indices where doc.kinds[r] == .verse && out[doc.rowSection[r]] == nil { out[doc.rowSection[r]] = r }
    return out
  }

  // MARK: Where a meter choice's poem is (review 5)

  /// How many sections (poems) the document has, the lines above the first heading counted as section 0.
  var sectionCount: Int { doc.sections.count }

  func section(_ si: Int) -> BeatSection { doc.sections[si] }

  /// The section with key `key` (`BeatSection.key`), if the document has it.
  public func section(key: String) -> BeatSection? { sectionIndex(key: key).map { doc.sections[$0] } }

  /// Section `key`'s index, if the document has it.
  func sectionIndex(key: String) -> Int? { doc.sections.firstIndex { $0.key == key } }

  /// The document line at `ref` (it must start there and have that length; the part is not looked at).
  func line(at ref: BeatLineRef) -> Int? {
    guard ref.start >= 0, !doc.starts.isEmpty else { return nil }
    let l = doc.lineIndex(ofOffset: ref.start)
    return doc.starts[l] == ref.start && doc.lengths[l] == ref.length ? l : nil
  }

  func ref(ofLine l: Int) -> BeatLineRef { BeatLineRef(start: doc.starts[l], length: doc.lengths[l]) }

  /// Where section `si`'s heading is in the text (the title line of an underlined heading); nil for section 0.
  func headingRef(ofSection si: Int) -> BeatLineRef? { si > 0 ? ref(ofLine: doc.headingLine[si]) : nil }

  /// The section whose heading is on the line at `ref`, if there is one.
  func section(ofHeadingAt ref: BeatLineRef) -> Int? {
    guard let l = line(at: ref) else { return nil }
    return doc.headingLine.indices.dropFirst().first { doc.headingLine[$0] == l }
  }

  /// The section the line at `ref` is in.
  func section(ofLineAt ref: BeatLineRef) -> Int? { line(at: ref).map { doc.rowSection[doc.firstRow[$0]] } }

  /// The line at `ref` is in section `si` and holds verse.
  func isVerse(at ref: BeatLineRef, inSection si: Int) -> Bool {
    guard let l = line(at: ref), doc.rowSection[doc.firstRow[l]] == si else { return false }
    return (doc.firstRow[l]...doc.lastRow(ofLine: l)).contains { doc.kinds[$0] == .verse }
  }

  /// Where section `si`'s first verse line is in the text (nil: none yet).
  func openingRef(ofSection si: Int, firstRows: [Int?]) -> BeatLineRef? { firstRows[si].map { ref(ofLine: doc.rowLine[$0]) } }

  /// Per section: a 64-bit FNV-1a hash of all its verse lines in order (as the scanner sees them), of its first verse
  /// line alone, and of the verse lines after it. Kept with a meter choice (`poemsKey`).
  struct SectionHashes { var all: [UInt64], first: [UInt64], rest: [UInt64] }

  var sectionHashes: SectionHashes {
    let basis: UInt64 = 0xcbf2_9ce4_8422_2325
    func fold(_ h: inout UInt64, _ s: String) {
      for byte in s.utf8 { h = (h ^ UInt64(byte)) &* 0x100_0000_01b3 }
      h = (h ^ 0x1E) &* 0x100_0000_01b3
    }
    let n = doc.sections.count
    var out = SectionHashes(all: [UInt64](repeating: basis, count: n), first: [UInt64](repeating: basis, count: n),
                            rest: [UInt64](repeating: basis, count: n))
    var seen = [Bool](repeating: false, count: n)
    for r in doc.kinds.indices where doc.kinds[r] == .verse {
      let s = doc.rowSection[r]
      fold(&out.all[s], doc.rowText[r])
      if seen[s] { fold(&out.rest[s], doc.rowText[r]) } else { fold(&out.first[s], doc.rowText[r]); seen[s] = true }
    }
    return out
  }

  /// The poems named like section `si`, as stored with its meter choice (review 6): how many there are; a hash of the
  /// other ones' verse, whole, in order (its own left out, so it can be revised); and hashes of its own first line and
  /// of its other lines. "n:others:first:rest". The same count and others' hash when the document is opened again
  /// means no poem of that name was added, removed, moved or changed in any line, apart from this one.
  func poemsKey(ofSection si: Int, hashes: SectionHashes) -> String {
    let name = doc.sections[si].name
    var h: UInt64 = 0xcbf2_9ce4_8422_2325, n = 0
    for i in doc.sections.indices.dropFirst() where doc.sections[i].name == name {
      if i != si { for k in 0..<8 { h = (h ^ ((hashes.all[i] >> (8 * UInt64(k))) & 0xFF)) &* 0x100_0000_01b3 } }
      h = (h ^ 0x1E) &* 0x100_0000_01b3
      n += 1
    }
    return "\(n):" + String(h, radix: 16) + ":" + String(hashes.first[si], radix: 16) + ":" + String(hashes.rest[si], radix: 16)
  }

  /// Section `si`'s verse lines (as the scanner sees them).
  func verseTexts(ofSection si: Int) -> Set<String> {
    Set(doc.kinds.indices.filter { doc.kinds[$0] == .verse && doc.rowSection[$0] == si }.map { doc.rowText[$0] })
  }

  // MARK: The writer's stress marks

  /// Every verse line, in order, as the writer's stress marks are stored with it (`BeatLineAnchor`).
  public var verseLineAnchors: [BeatLineAnchor] {
    doc.kinds.indices.filter { doc.kinds[$0] == .verse }.map(rowAnchor)
  }

  /// Every verse line, in order: its text, its place in the text (`BeatLineRef`) and its stored form.
  public var verseLineRefs: [(text: String, ref: BeatLineRef, anchor: BeatLineAnchor)] {
    doc.kinds.indices.filter { doc.kinds[$0] == .verse }.map { (doc.rowText[$0], ref(ofRow: $0), rowAnchor($0)) }
  }

  func rowAnchor(_ r: Int) -> BeatLineAnchor {
    BeatLineAnchor(text: doc.rowText[r], above: doc.rowAbove[r], below: doc.rowBelow[r], copy: doc.rowCopy[r])
  }

  /// How many verse lines have exactly the text `text` (as the scanner sees it).
  public func copies(ofText text: String) -> Int { doc.textCounts[text] ?? 0 }

  /// Row `r` as the writer's marks are kept with it while the document is open (`BeatMarkedLines.Row.text`): its text,
  /// and for a line that starts inside a comment, which comment. A line's characters and the comment open where it
  /// starts decide which of its parts show, so marks kept this way never show on another part of the line when a
  /// comment opened or closed above changes which parts show (review 5): they show again when it changes back.
  func rowKey(_ r: Int) -> String {
    let s = doc.lineState[doc.rowLine[r]]
    return s == 0 ? doc.rowText[r] : doc.rowText[r] + "\u{1F}c\(s)"
  }

  /// The verse line at `ref` as the writer's marks are kept with it (`rowKey`); nil if no verse line is there.
  public func key(at ref: BeatLineRef) -> String? { row(of: ref).map(rowKey) }

  /// Entry `k` of a passage of this document as the writer's marks are kept with it; nil for a stanza break.
  public func key(of p: BeatPassage, entry k: Int) -> String? { ref(of: p, entry: k).flatMap { key(at: $0) } }

  /// How many verse lines have exactly entry `k`'s text (0 for a stanza break).
  public func copies(of p: BeatPassage, entry k: Int) -> Int { p.lines.indices.contains(k) && !p.lines[k].isEmpty ? copies(ofText: p.lines[k]) : 0 }

  /// Which verse lines the document has, in order, as one short key: their number and a 64-bit FNV-1a hash of their
  /// text (as the scanner sees it). Stored with the writer's marks: the same key when the document is opened again means
  /// the same verse lines in the same order, so each mark's line is the one with its text and copy number.
  public var layoutKey: String {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325, n = 0
    for r in doc.kinds.indices where doc.kinds[r] == .verse {
      for byte in doc.rowText[r].utf8 { h = (h ^ UInt64(byte)) &* 0x100_0000_01b3 }
      h = (h ^ 0x1E) &* 0x100_0000_01b3
      n += 1
    }
    return "\(n):" + String(h, radix: 16)
  }

  /// The writer's stored lines (`AppDatabase.stressLines`: each `BeatLineAnchor` with the `layoutKey` it was stored
  /// with and how many lines had its text then) put back on this document's verse lines when it is opened. Gives the
  /// row each one goes to; the rest are dropped, never guessed (review 5, made stricter in review 6). The stored lines
  /// are taken text by text:
  /// - stored with this document's layout (nothing changed since): each goes to the line with its text and copy number,
  ///   if that line still has both its neighbours;
  /// - some stored with this layout and some not: only the first kind is placed;
  /// - otherwise (the text changed in another program, or after the marks were last stored), all must have been stored
  ///   in one layout, and the number of lines with this text must be what it was then. Each stored line then goes to
  ///   the line with its text that has the same copy number (its place among the lines with this text, from the top)
  ///   and both its old neighbours (no line above or below, at the top or bottom of the document, counts as a
  ///   neighbour); that must be the only line with this text and these neighbours, and no two may want the same line.
  ///   This holds for a text on one line too (review 6: "a text on one line keeps its marks" let a mark land on another
  ///   line with the same words, such as an old version uncommented in another program).
  ///   If any of that fails, every stored line with this text is dropped: losing a mark is better than showing it on a
  ///   line the writer didn't mark.
  /// What this can't tell apart: a line deleted in another program and the same words written again in the same place,
  /// with the same lines just above and below it. Then the new line gets the old one's marks.
  public func placeStored(_ stored: [BeatLineAnchor: AppDatabase.StressLine]) -> [BeatLineAnchor: Int] {
    guard !stored.isEmpty else { return [:] }
    let key = layoutKey
    var byText: [String: [(anchor: BeatLineAnchor, line: AppDatabase.StressLine)]] = [:]
    for (a, s) in stored { byText[a.text, default: []].append((a, s)) }
    var rowsByText: [String: [Int]] = [:]
    for r in doc.kinds.indices where doc.kinds[r] == .verse && byText[doc.rowText[r]] != nil {
      rowsByText[doc.rowText[r], default: []].append(r)
    }
    var out: [BeatLineAnchor: Int] = [:]
    for (text, group) in byText {
      let now = rowsByText[text] ?? []
      let exact = group.filter { $0.line.layout == key }
      if !exact.isEmpty {
        var taken = Set<Int>()
        for (a, _) in exact where now.indices.contains(a.copy) {
          let r = now[a.copy]
          if doc.rowAbove[r] == a.above, doc.rowBelow[r] == a.below, taken.insert(r).inserted { out[a] = r }
        }
        continue
      }
      let layouts = Set(group.map(\.line.layout)), counts = Set(group.map(\.line.copies))
      guard layouts.count == 1, layouts.first?.isEmpty == false, counts == [now.count], !now.isEmpty else { continue }
      var placed: [BeatLineAnchor: Int] = [:], used = Set<Int>(), sure = true
      for (a, _) in group {
        let fits = now.filter { doc.rowAbove[$0] == a.above && doc.rowBelow[$0] == a.below }
        guard fits.count == 1, now.indices.contains(a.copy), now[a.copy] == fits[0], used.insert(fits[0]).inserted else { sure = false; break }
        placed[a] = fits[0]
      }
      if sure { for (a, r) in placed { out[a] = r } }
    }
    return out
  }

  /// Where row `r`'s line is in the text, and which part of it `r` is (`BeatLineRef`).
  func ref(ofRow r: Int) -> BeatLineRef {
    let l = doc.rowLine[r]
    return BeatLineRef(start: doc.starts[l], length: doc.lengths[l], part: r - doc.firstRow[l])
  }

  /// Where entry `k` of a passage of this document is in the text (`BeatLineRef`); nil for a stanza break.
  public func ref(of p: BeatPassage, entry k: Int) -> BeatLineRef? {
    guard p.lines.indices.contains(k), !p.lines[k].isEmpty, p.lineNumbers[k] < doc.starts.count else { return nil }
    let l = p.lineNumbers[k]
    return BeatLineRef(start: doc.starts[l], length: doc.lengths[l], part: p.parts.indices.contains(k) ? p.parts[k] : 0)
  }

  /// The verse row `ref` names in this document: its line must start there and have that length, and that part of it
  /// must be verse. Nil otherwise.
  func row(of ref: BeatLineRef) -> Int? {
    guard ref.start >= 0, !doc.starts.isEmpty else { return nil }
    let l = doc.lineIndex(ofOffset: ref.start)
    guard doc.starts[l] == ref.start, doc.lengths[l] == ref.length else { return nil }
    let r = doc.firstRow[l] + ref.part
    guard ref.part >= 0, r <= doc.lastRow(ofLine: l), doc.kinds[r] == .verse else { return nil }
    return r
  }

  /// Row `r`'s text as the scanner sees it.
  func rowText(_ r: Int) -> String { doc.rowText[r] }

  /// The passage for a cursor or selection (UTF-16 offsets, as `NSTextView` gives them).
  /// - With a selection: every verse line it touches; a run of stanza-ending lines inside it becomes one "". A
  ///   selection that ends at the very start of a line doesn't take that line.
  /// - With a bare cursor: its stanza (the verse lines between blank lines, headings and the like). Nil when the
  ///   cursor is on a line that ends a stanza, or the stanza has no verse.
  /// - `commonMetre`: common metre counts lines within a stanza (odd 4 beats, even 3), so the passage always starts an
  ///   even number of verse lines into its stanza: a selection is widened back to the stanza's first line when the
  ///   whole thing fits in `maxLines`, else by one line when needed; a cut keeps the same parity and the cursor's line.
  public func passage(selection: NSRange, commonMetre: Bool) -> BeatPassage? {
    let kinds = doc.kinds, n = kinds.count
    let caretLine = doc.lineIndex(ofOffset: selection.location)
    let caret = doc.firstRow[caretLine]
    let sec = section(for: selection)
    if selection.length > 0 {
      var first = caret
      let last = doc.lastRow(ofLine: doc.lineIndex(ofOffset: max(selection.location, NSMaxRange(selection) - 1)))
      if commonMetre && kinds[first] != .break {
        let start = doc.stanzaStart(first)
        let before = (start..<first).filter { kinds[$0] == .verse }
        let inSelection = (first...max(first, last)).filter { kinds[$0] != .hidden }.count
        if before.count + inSelection <= BeatPassage.maxLines { first = start }
        else if before.count % 2 == 1, let back = before.last { first = back }
      }
      // Verse lines, with each run of stanza-ending lines folded into one "" (none at either end).
      var lines: [String] = [], numbers: [Int] = [], copies: [Int] = [], above: [String] = [], below: [String] = []
      var parts: [Int] = []
      for i in first...max(first, last) {
        switch kinds[i] {
        case .hidden: continue
        case .break:
          if let l = lines.last, !l.isEmpty {
            lines.append(""); numbers.append(doc.rowLine[i]); copies.append(0); above.append(""); below.append("")
            parts.append(0)
          }
        case .verse:
          lines.append(doc.rowText[i]); numbers.append(doc.rowLine[i]); copies.append(doc.rowCopy[i])
          above.append(doc.rowAbove[i]); below.append(doc.rowBelow[i]); parts.append(i - doc.firstRow[doc.rowLine[i]])
        }
      }
      while lines.last == "" {
        lines.removeLast(); numbers.removeLast(); copies.removeLast(); above.removeLast(); below.removeLast(); parts.removeLast()
      }
      guard !lines.isEmpty else { return nil }
      let total = lines.filter { !$0.isEmpty }.count
      let truncated = lines.count > BeatPassage.maxLines
      if truncated {
        lines = Array(lines.prefix(BeatPassage.maxLines)); numbers = Array(numbers.prefix(BeatPassage.maxLines))
        copies = Array(copies.prefix(BeatPassage.maxLines)); above = Array(above.prefix(BeatPassage.maxLines))
        below = Array(below.prefix(BeatPassage.maxLines)); parts = Array(parts.prefix(BeatPassage.maxLines))
      }
      return BeatPassage(scope: .selection, lines: lines, lineNumbers: numbers, caretLine: numbers.firstIndex(of: caretLine),
                         truncated: truncated, section: sec, totalLines: total, copies: copies, above: above, below: below,
                         parts: parts)
    }
    guard kinds[caret] != .break else { return nil }
    var s = caret, e = caret
    while s > 0 && kinds[s - 1] != .break { s -= 1 }
    while e + 1 < n && kinds[e + 1] != .break { e += 1 }
    let verse = (s...e).filter { kinds[$0] == .verse }
    guard !verse.isEmpty else { return nil }
    var lo = 0, hi = verse.count - 1
    let truncated = verse.count > BeatPassage.maxLines
    if truncated {
      // A window around the cursor (or the first verse line after it, on a comment line), kept inside the stanza.
      let anchor = verse.firstIndex { $0 >= caret } ?? verse.count - 1
      var start = max(0, min(anchor - BeatPassage.maxLines / 2, verse.count - BeatPassage.maxLines))
      if commonMetre && start % 2 == 1 {
        // Step back a line, unless that would push the cursor's line out of the window: then step forward.
        if anchor <= start - 1 + BeatPassage.maxLines - 1 { start -= 1 } else { start += 1 }
      }
      lo = start; hi = min(verse.count - 1, start + BeatPassage.maxLines - 1)
    }
    let rows = Array(verse[lo...hi])
    let numbers = rows.map { doc.rowLine[$0] }
    return BeatPassage(scope: .stanza, lines: rows.map { doc.rowText[$0] }, lineNumbers: numbers,
                       caretLine: numbers.firstIndex(of: caretLine), truncated: truncated, section: sec,
                       totalLines: verse.count, copies: rows.map { doc.rowCopy[$0] },
                       above: rows.map { doc.rowAbove[$0] }, below: rows.map { doc.rowBelow[$0] },
                       parts: rows.map { $0 - doc.firstRow[doc.rowLine[$0]] })
  }
}

/// A document split into lines, each marked as verse, as ending a stanza, or as hidden (a comment). The passage code
/// works on rows: one per line, except that a verse line broken with `<br>` gives one row per part.
struct DocumentLines: Sendable {
  enum Kind: Sendable, Equatable {
    /// A line to scan.
    case verse
    /// Ends a stanza: blank (after markup is taken off), a Markdown heading (`#` or underlined), a thematic break,
    /// YAML front matter, a code fence or anything inside one.
    case `break`
    /// Only an HTML (`<!-- -->`) or Obsidian (`%% %%`) comment, or only an Obsidian block ID: left out, and doesn't end
    /// the stanza.
    case hidden
  }

  /// Each line's text without its line ending.
  let lines: [String]
  /// UTF-16 offset where each line starts, and its length without its line break (UTF-16, as `NSTextView` counts).
  let starts: [Int]
  let lengths: [Int]
  /// Per row: its kind, the line it comes from, its text as the scanner should see it ("" unless verse), its section
  /// (an index into `sections`).
  let kinds: [Kind]
  let rowLine: [Int]
  let rowText: [String]
  let rowSection: [Int]
  /// Per row: how many verse rows above it have exactly its text (0 for the first, and for a row that isn't verse).
  let rowCopy: [Int]
  /// Per row: the text of the nearest verse row above it and below it ("" if none).
  let rowAbove: [String]
  let rowBelow: [String]
  /// Per line: its first row.
  let firstRow: [Int]
  /// Per line: the comment open where it starts (0: none, 1: `<!--`, 2: `%%`). With the line's own characters it
  /// decides which parts of the line show (`rowKey`).
  let lineState: [UInt8]
  /// `sections[0]` is the part above the first heading; then one per heading, in order.
  let sections: [BeatSection]
  /// Per section: the line its heading's name is on (-1 for `sections[0]`). For an underlined heading, the title line.
  let headingLine: [Int]
  /// How many verse rows have each text.
  let textCounts: [String: Int]

  init(_ text: String) {
    let (lines, starts, lengths) = Self.splitLines(text)
    let n = lines.count
    var kinds = [Kind](repeating: .verse, count: n)
    var headings = [String?](repeating: nil, count: n)
    var kept = lines   // each line with comments and block IDs taken out
    var parts = [[String]](repeating: [], count: n)

    // YAML front matter: `---` on the first line up to the next `---` or `...`.
    var from = 0
    if lines.first?.trimmingCharacters(in: .whitespaces) == "---",
       let close = lines.indices.dropFirst().first(where: { ["---", "..."].contains(lines[$0].trimmingCharacters(in: .whitespaces)) }) {
      for i in 0...close { kinds[i] = .break }
      from = close + 1
    }
    var fence: (char: Character, count: Int)? = nil
    var comment: Comment? = nil
    var state = [UInt8](repeating: 0, count: n)
    for i in from..<n {
      let raw = lines[i]
      state[i] = comment == nil ? 0 : (comment == .html ? 1 : 2)
      if comment == nil {
        if let f = fence {   // inside a code fence: only a matching closing fence ends it
          kinds[i] = .break
          if Self.closesFence(raw, f) { fence = nil }
          continue
        }
        if let f = Self.opensFence(raw) { fence = f; kinds[i] = .break; continue }
      }
      // Comments can open and close anywhere on a line and run over several lines.
      let startedInComment = comment != nil
      let (outside, touched, state) = Self.stripComments(raw, from: comment)
      comment = state
      var line = outside, blockID = false
      if line.utf8.contains(0x5E), line.contains("^"), let r = line.range(of: #"(^|[ \t])\^[A-Za-z0-9-]+[ \t]*$"#, options: .regularExpression) {
        line = String(line[..<r.lowerBound]); blockID = true
      }
      kept[i] = line
      let cleanedParts = Self.cleanParts(line)
      let hasText = cleanedParts.contains { Self.hasText($0) }
      if (touched || blockID) && !hasText { kinds[i] = .hidden; continue }
      if startedInComment {   // verse after a comment closes: never a heading
        kinds[i] = .verse; parts[i] = cleanedParts.filter { !$0.isEmpty }; continue
      }
      if let h = Self.atxHeading(line) { kinds[i] = .break; headings[i] = h; continue }
      if Self.isSetextUnderline(line), i > from, kinds[i - 1] == .verse {
        // A one-line title above === or --- is a heading (a longer paragraph above stays verse; comments between
        // its lines don't count).
        var j = i - 2
        while j >= from && kinds[j] == .hidden { j -= 1 }
        if j < from || kinds[j] != .verse {
          kinds[i - 1] = .break; kinds[i] = .break; parts[i - 1] = []
          headings[i - 1] = Self.headingName(kept[i - 1])
          continue
        }
      }
      let t = line.trimmingCharacters(in: .whitespaces)
      if Self.isThematicBreak(t) || (!t.isEmpty && t.allSatisfy({ $0 == "=" })) || !hasText {
        kinds[i] = .break; continue
      }
      parts[i] = cleanedParts.filter { !$0.isEmpty }
    }

    // Sections: a key per heading, numbered when a name repeats.
    let names = headings.compactMap { $0 }
    var totals: [String: Int] = [:]
    for h in names { totals[h, default: 0] += 1 }
    var sections = [BeatSection.top(documentHasHeadings: !names.isEmpty)]
    var headingLine = [-1]
    var seen: [String: Int] = [:]
    var lineSection = [Int](repeating: 0, count: n)
    var current = 0
    for k in 0..<n {
      if let h = headings[k] {
        seen[h, default: 0] += 1
        let o = seen[h]!
        sections.append(BeatSection(key: BeatSection.key(name: h, ordinal: o), name: h, ordinal: o, sameName: totals[h]!,
                                    documentHasHeadings: true))
        headingLine.append(k)
        current = sections.count - 1
      }
      lineSection[k] = current
    }

    // Rows.
    var rk: [Kind] = [], rl: [Int] = [], rt: [String] = [], rs: [Int] = [], first: [Int] = []
    for k in 0..<n {
      first.append(rk.count)
      let ps = kinds[k] == .verse ? parts[k] : []
      if kinds[k] == .verse && !ps.isEmpty {
        for p in ps { rk.append(.verse); rl.append(k); rt.append(p); rs.append(lineSection[k]) }
      } else {
        rk.append(kinds[k] == .verse ? .break : kinds[k]); rl.append(k); rt.append(""); rs.append(lineSection[k])
      }
    }
    self.lines = lines; self.starts = starts; self.lengths = lengths
    var counts: [String: Int] = [:], copies = [Int](repeating: 0, count: rk.count)
    for r in rk.indices where rk[r] == .verse { copies[r] = counts[rt[r], default: 0]; counts[rt[r], default: 0] += 1 }
    self.rowCopy = copies
    self.textCounts = counts
    self.lineState = state
    self.headingLine = headingLine
    var above = [String](repeating: "", count: rk.count), below = above, last = ""
    for r in rk.indices { above[r] = last; if rk[r] == .verse { last = rt[r] } }
    last = ""
    for r in rk.indices.reversed() { below[r] = last; if rk[r] == .verse { last = rt[r] } }
    self.rowAbove = above; self.rowBelow = below
    self.kinds = rk; self.rowLine = rl; self.rowText = rt; self.rowSection = rs; self.firstRow = first
    self.sections = sections
  }

  /// The text cut into lines as `NSString.getLineStart` cuts it: at LF, CR, CR LF, U+0085, U+2028 and U+2029 (the editor
  /// inserts U+2028 for Control-Return). A text that ends with a line break (or is empty) has one more, empty line,
  /// where the cursor can sit. Each line's start and length are counted in UTF-16, as the editor counts.
  /// Speed (review 6): the text is read once as UTF-8 and each line is made from its bytes, so every line is a plain
  /// Swift string. Cutting it through NSString made every line a bridged string as soon as the text held one character
  /// outside ASCII (’ — é), and everything after that ran about three times slower.
  static func splitLines(_ text: String) -> (lines: [String], starts: [Int], lengths: [Int]) {
    var text = text
    var lines: [String] = [], starts: [Int] = [], lengths: [Int] = []
    text.withUTF8 { b in
      let n = b.count
      var i = 0, u16 = 0, lineStart = 0, lineU16 = 0
      func endLine(at end: Int) {
        lines.append(String(decoding: UnsafeBufferPointer(rebasing: b[lineStart..<end]), as: UTF8.self))
        starts.append(lineU16); lengths.append(u16 - lineU16)
      }
      while i < n {
        let c = b[i]
        var brk = 0, brk16 = 1   // the line break's length in bytes and in UTF-16
        if c == 0x0A { brk = 1 }
        else if c == 0x0D { if i + 1 < n && b[i + 1] == 0x0A { brk = 2; brk16 = 2 } else { brk = 1 } }
        else if c == 0xC2 { if i + 1 < n && b[i + 1] == 0x85 { brk = 2 } }
        else if c == 0xE2 { if i + 2 < n && b[i + 1] == 0x80 && (b[i + 2] == 0xA8 || b[i + 2] == 0xA9) { brk = 3 } }
        if brk > 0 {
          endLine(at: i)
          i += brk; u16 += brk16
          lineStart = i; lineU16 = u16
          continue
        }
        // UTF-16 units: one per character, two for one outside the Basic Multilingual Plane (a 4-byte UTF-8 sequence).
        if c < 0x80 || c >= 0xC0 { u16 += c >= 0xF0 ? 2 : 1 }
        i += 1
      }
      // The last line; or, after a final line break (or in an empty text), the empty line after it.
      endLine(at: n)
    }
    return (lines, starts, lengths)
  }

  /// The line holding UTF-16 offset `offset` (past the end: the last line).
  func lineIndex(ofOffset offset: Int) -> Int {
    var lo = 0, hi = starts.count - 1
    while lo < hi {
      let mid = (lo + hi + 1) / 2
      if starts[mid] <= offset { lo = mid } else { hi = mid - 1 }
    }
    return lo
  }

  /// The last row of line `line`.
  func lastRow(ofLine line: Int) -> Int { (line + 1 < firstRow.count ? firstRow[line + 1] : kinds.count) - 1 }

  /// The first row of the stanza row `i` is in (row `i` itself if it ends a stanza).
  func stanzaStart(_ i: Int) -> Int {
    guard kinds[i] != .break else { return i }
    var s = i
    while s > 0 && kinds[s - 1] != .break { s -= 1 }
    return s
  }

  // MARK: Comments

  enum Comment: Sendable { case html, obsidian }

  /// Takes `<!-- … -->` and `%% … %%` out of a line, wherever they open and close. `state` is the comment still open
  /// from the line before (nil: none). Returns the text outside comments, whether the line had any comment in it, and
  /// the comment still open at the line's end.
  static func stripComments(_ s: String, from state: Comment?) -> (outside: String, touched: Bool, state: Comment?) {
    // Fast path: with no comment open and no `<` or `%` in the line, nothing below can match (the result is the same).
    if state == nil && !s.utf8.contains(where: { $0 == 0x3C || $0 == 0x25 }) { return (s, false, nil) }
    var out = "", rest = Substring(s), state = state, touched = state != nil
    while !rest.isEmpty {
      if let open = state {
        let closer = open == .html ? "-->" : "%%"
        if let r = rest.range(of: closer) { rest = rest[r.upperBound...]; state = nil } else { rest = "" }
        continue
      }
      let h = rest.range(of: "<!--"), o = rest.range(of: "%%")
      let next: (Range<Substring.Index>, Comment)?
      switch (h, o) {
      case let (h?, o?): next = h.lowerBound <= o.lowerBound ? (h, .html) : (o, .obsidian)
      case let (h?, nil): next = (h, .html)
      case let (nil, o?): next = (o, .obsidian)
      case (nil, nil): next = nil
      }
      guard let (r, kind) = next else { out += rest; rest = ""; continue }
      out += rest[..<r.lowerBound]
      rest = rest[r.upperBound...]
      state = kind; touched = true
    }
    return (out, touched, state)
  }

  /// A single line's comments taken out (one left open runs to the end of the line).
  static func stripComments(_ s: String) -> String { stripComments(s, from: nil).outside }

  // MARK: Markup

  /// Takes off what Markdown and HTML add around a verse line (comments already out): block-quote marks, then the line
  /// is split at each `<br>`, and each part loses its tags (`<i>`…), links (`[text](url)` and `[[note|text]]` keep
  /// their text; images, embeds and footnote marks go), character references (`&eacute;` as é, `&#8230;` as …), and a
  /// trailing backslash or spaces (Markdown's line breaks). A `<` not starting a tag ("a < b") stays.
  static func cleanParts(_ line: String) -> [String] {
    var s = Substring(line)
    while s.first == " " || s.first == "\t" { s = s.dropFirst() }
    while s.first == ">" { s = s.dropFirst(); while s.first == " " { s = s.dropFirst() } }
    guard s.utf8.contains(0x3C), s.contains("<") else { return [cleanInline(String(s))] }
    // The patterns are made once (review 6): making one for every line was most of the time a heavily marked-up
    // poem took to read.
    let joined = String(s), ns = joined as NSString
    let pieces = brPattern.stringByReplacingMatches(in: joined, range: NSRange(location: 0, length: ns.length), withTemplate: "\u{0}")
    return pieces.split(separator: "\u{0}", omittingEmptySubsequences: false).map { cleanInline(String($0)) }
  }

  static func cleanInline(_ part: String) -> String {
    var t = part
    // Speed (review 5): each rule, `decodeEntities` and the space squeeze below match only literal ASCII characters
    // ([ ] < & tab, two spaces), and the odd spaces only non-ASCII ones, which only `decodeEntities` can add. A step
    // whose characters the part doesn't have would leave it as it is, so it is skipped (the result is the same).
    var hasMarkup = false, hasAmp = false, hasWide = false, hasTab = false, twoSpaces = false, last: UInt8 = 0
    for c in t.utf8 {
      switch c {
      case 0x5B, 0x5D, 0x3C: hasMarkup = true
      case 0x26: hasAmp = true
      case 0x09: hasTab = true
      case 0x20: if last == 0x20 { twoSpaces = true }
      default: if c >= 0x80 { hasWide = true }
      }
      last = c
    }
    if hasMarkup {
      for rule in inlineRules where hasBytes(t, rule.needs) {
        let ns = t as NSString
        t = rule.regex.stringByReplacingMatches(in: t, range: NSRange(location: 0, length: ns.length), withTemplate: rule.template)
      }
    }
    if hasAmp { t = decodeEntities(t) }
    if (hasWide || hasAmp || hasMarkup) && t.unicodeScalars.contains(where: { invisible.contains($0.value) || otherSpaces.contains($0.value) }) {
      var u = String.UnicodeScalarView()
      for s in t.unicodeScalars where !invisible.contains(s.value) { u.append(otherSpaces.contains(s.value) ? " " : s) }
      t = String(u)
    }
    if (twoSpaces || hasTab || hasMarkup || hasAmp || hasWide) && (hasBytes(t, "  ") || hasBytes(t, "\t")) {   // what was taken out leaves one space
      t = spacesPattern.stringByReplacingMatches(in: t, range: NSRange(location: 0, length: (t as NSString).length), withTemplate: " ")
    }
    var out = Substring(t)
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    if out.last == "\\" { out = out.dropLast() }
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    while out.first == " " || out.first == "\t" { out = out.dropFirst() }
    return String(out)
  }

  /// A `<br>` (any case, with or without a slash or spaces), and a run of two or more spaces or tabs.
  static let brPattern = try! NSRegularExpression(pattern: #"<br\s*/?>"#, options: [.caseInsensitive])
  static let spacesPattern = try! NSRegularExpression(pattern: #"[ \t]{2,}"#)

  /// Inline markup, in the order it is taken off; `needs` is text the line must hold for the rule to be tried.
  static let inlineRules: [(regex: NSRegularExpression, template: String, needs: String)] = [
    (#"!\[\[[^\]]*\]\]"#, "", "![["),                       // Obsidian embed
    (#"\[\[[^\]|]*\|([^\]]*)\]\]"#, "$1", "[["),            // [[note|shown text]]
    (#"\[\[([^\]]*)\]\]"#, "$1", "[["),                     // [[note]]
    (#"\[\^[^\]]+\]"#, "", "[^"),                           // footnote mark
    (#"!\[[^\]]*\]\([^)]*\)"#, "", "]("),                   // image
    (#"\[([^\]]*)\]\([^)]*\)"#, "$1", "]("),                // [text](url)
    (#"\[([^\]]+)\]\[[^\]]*\]"#, "$1", "]["),               // [text][ref]
    (#"</?[A-Za-z][A-Za-z0-9-]*(\s[^<>]*)?/?>"#, "", "<"),  // tags
  ].map { (try! NSRegularExpression(pattern: $0.0), $0.1, $0.2) }

  /// No-break and other fixed-width spaces, read as a plain space; soft hyphens, zero-width spaces and direction marks,
  /// read as nothing. (Zero-width joiners stay: they hold emoji together.)
  static let otherSpaces: Set<UInt32> = [0xA0, 0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, 0x2006, 0x2007, 0x2008,
                                         0x2009, 0x200A, 0x202F, 0x205F, 0x3000]
  static let invisible: Set<UInt32> = [0xAD, 0x200B, 0x200E, 0x200F, 0x2060, 0xFEFF]

  /// `&name;`, `&#N;` and `&#xH;` turned into their characters. An unknown name stays as written.
  static func decodeEntities(_ s: String) -> String {
    guard hasBytes(s, "&") else { return s }
    let ns = s as NSString
    var out = "", last = 0
    for m in entityPattern.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
      let body = ns.substring(with: m.range(at: 1))
      var char: String?
      if body.hasPrefix("#x") || body.hasPrefix("#X") {
        char = UInt32(body.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
      } else if body.hasPrefix("#") {
        char = UInt32(body.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
      } else {
        char = namedEntities[body] ?? namedEntities[body.lowercased()]
      }
      guard let char, char != "\u{0}" else { continue }
      out += ns.substring(with: NSRange(location: last, length: m.range.location - last)) + char
      last = NSMaxRange(m.range)
    }
    return out + ns.substring(from: last)
  }

  static let entityPattern = try! NSRegularExpression(pattern: "&(#[0-9]{1,7}|#[xX][0-9A-Fa-f]{1,6}|[A-Za-z][A-Za-z0-9]{1,31});")

  /// Whether `s` holds the bytes of `needle` (ASCII), one after another. Used only to skip a pattern that needs
  /// those characters, literally, to match: so it gives the same result as trying the pattern (review 6: Foundation's
  /// `contains` took a third of the time a heavily marked-up poem took to read).
  static func hasBytes(_ s: String, _ needle: String) -> Bool {
    let n = Array(needle.utf8)
    guard let first = n.first else { return true }
    var s = s
    return s.withUTF8 { b in
      guard b.count >= n.count else { return false }
      var i = 0
      while i <= b.count - n.count {
        if b[i] == first {
          var k = 1
          while k < n.count && b[i + k] == n[k] { k += 1 }
          if k == n.count { return true }
        }
        i += 1
      }
      return false
    }
  }

  /// HTML's named references for Latin-1 and common punctuation (the ones a poem is likely to hold).
  static let namedEntities: [String: String] = {
    var d: [String: String] = [:]
    let latin1 = "nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml"
    for (k, name) in latin1.split(separator: " ").enumerated() {
      d[String(name)] = String(Character(Unicode.Scalar(UInt32(0xA0 + k))!))
    }
    let more: [String: UInt32] = [
      "quot": 0x22, "amp": 0x26, "apos": 0x27, "lt": 0x3C, "gt": 0x3E,
      "OElig": 0x152, "oelig": 0x153, "Scaron": 0x160, "scaron": 0x161, "Yuml": 0x178, "fnof": 0x192, "circ": 0x2C6,
      "tilde": 0x2DC, "ensp": 0x2002, "emsp": 0x2003, "thinsp": 0x2009, "hairsp": 0x200A, "zwnj": 0x200C, "zwj": 0x200D,
      "lrm": 0x200E, "rlm": 0x200F, "ndash": 0x2013, "mdash": 0x2014, "horbar": 0x2015, "lsquo": 0x2018,
      "rsquo": 0x2019, "sbquo": 0x201A, "ldquo": 0x201C, "rdquo": 0x201D, "bdquo": 0x201E, "dagger": 0x2020,
      "Dagger": 0x2021, "bull": 0x2022, "hellip": 0x2026, "permil": 0x2030, "prime": 0x2032, "Prime": 0x2033,
      "lsaquo": 0x2039, "rsaquo": 0x203A, "oline": 0x203E, "euro": 0x20AC, "trade": 0x2122, "minus": 0x2212,
      "dash": 0x2010, "nbhy": 0x2011, "numsp": 0x2007, "puncsp": 0x2008,
    ]
    for (k, v) in more { d[k] = String(Character(Unicode.Scalar(v)!)) }
    return d
  }()

  static func hasText(_ s: String) -> Bool { s.contains { $0.isLetter || $0.isNumber } }

  /// A heading's name as the panel shows it and the choice is stored under: markup off (tags, links, emphasis, code
  /// marks, character references), spaces squeezed.
  static func headingName(_ text: String) -> String {
    var t = cleanParts(text).filter { !$0.isEmpty }.joined(separator: " ")
    for mark in ["**", "~~", "==", "`", "*"] { t = t.replacingOccurrences(of: mark, with: "") }
    t = t.replacingOccurrences(of: #"(?<![\p{L}\p{N}])_+|_+(?![\p{L}\p{N}])"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
    return t.trimmingCharacters(in: .whitespaces)
  }

  /// ATX heading (`#` to `######`, then a space or the end, up to 3 spaces in): its name, closing #s taken off.
  static func atxHeading(_ line: String) -> String? {
    let lead = line.prefix { $0 == " " }.count
    guard lead <= 3 else { return nil }
    let t = line.dropFirst(lead)
    let hashes = t.prefix { $0 == "#" }.count
    guard (1...6).contains(hashes), t.count == hashes || t.dropFirst(hashes).first == " " || t.dropFirst(hashes).first == "\t"
    else { return nil }
    var text = t.dropFirst(hashes).trimmingCharacters(in: .whitespaces)
    if let r = text.range(of: #"(^|\s)#+$"#, options: .regularExpression) { text = String(text[..<r.lowerBound]) }
    return headingName(text)
  }

  /// A line of only `=` or only `-` (no inner spaces), up to 3 spaces in.
  static func isSetextUnderline(_ line: String) -> Bool {
    let lead = line.prefix { $0 == " " }.count
    guard lead <= 3 else { return false }
    let t = line.dropFirst(lead).trimmingCharacters(in: .whitespaces)
    guard let c = t.first, c == "=" || c == "-" else { return false }
    return t.allSatisfy { $0 == c }
  }

  /// Three or more `-`, `*` or `_`, spaces allowed between them.
  static func isThematicBreak(_ t: String) -> Bool {
    let squeezed = t.filter { $0 != " " && $0 != "\t" }
    guard squeezed.count >= 3, let c = squeezed.first, "-*_".contains(c) else { return false }
    return squeezed.allSatisfy { $0 == c }
  }

  /// CommonMark: up to 3 spaces in, then 3+ backticks or tildes; a backtick fence's info string has no backtick.
  static func opensFence(_ line: String) -> (char: Character, count: Int)? {
    let lead = line.prefix { $0 == " " }.count
    guard lead <= 3 else { return nil }
    let t = line.dropFirst(lead)
    guard let c = t.first, c == "`" || c == "~" else { return nil }
    let count = t.prefix { $0 == c }.count
    guard count >= 3 else { return nil }
    if c == "`" && t.dropFirst(count).contains("`") { return nil }
    return (c, count)
  }

  /// The same character, at least as many, up to 3 spaces in, nothing after but spaces.
  static func closesFence(_ line: String, _ open: (char: Character, count: Int)) -> Bool {
    let lead = line.prefix { $0 == " " }.count
    guard lead <= 3 else { return false }
    let t = line.dropFirst(lead).trimmingCharacters(in: .whitespaces)
    return t.count >= open.count && t.allSatisfy { $0 == open.char }
  }
}

// MARK: - The writer's choice

extension BeatChoice {
  /// How a choice is stored: "plain", "common", or "<family> <feet>" ("iambic 5").
  public var storageKey: String {
    switch self {
    case .plain: return "plain"
    case .commonMetre: return "common"
    case .meter(let m): return "\(m.family.rawValue) \(m.feet.first ?? 0)"
    }
  }

  /// Reads `storageKey`. Nil for anything else, so a damaged setting means "not chosen", never a guess.
  public init?(storageKey: String) {
    switch storageKey {
    case "plain": self = .plain
    case "common": self = .commonMetre
    default:
      let parts = storageKey.split(separator: " ")
      guard parts.count == 2, let family = MeterFamily(rawValue: String(parts[0])), let n = Int(parts[1]),
            BeatChoice.footRange.contains(n) else { return nil }
      self = .meter(Meter(family, feet: n))
    }
  }

  /// Foot counts the picker offers.
  public static let footRange = 1...8

  /// The footer's note when some of the writer's marks on the lines shown have no syllable in this reading (a mark on
  /// the middle of every, under a meter that reads ev'ry). `kept`: the writer's marks on those lines; `shown`: how many
  /// of them the scan shows. Nil when every mark shows. Only for a scan made in this reading.
  public func hiddenMarksNote(kept: Int, shown: Int) -> String? {
    let hidden = kept - shown
    guard hidden > 0 else { return nil }
    let reading = self == .plain ? "plain stress" : "this meter"
    let one = hidden == 1
    let lead: String
    if shown == 0 {
      lead = one ? "Your mark on these lines is on a syllable" : "All your marks on these lines are on syllables"
    } else {
      lead = one ? "One of your marks on these lines is on a syllable" : "Some of your marks on these lines are on syllables"
    }
    let back = self == .plain ? "with a reading that keeps" : "under a meter that keeps"
    return "\(lead) \(reading) leaves out (every said as ev'ry). " + (one ? "It is kept. It shows again \(back) that syllable."
                                                                        : "They are kept. They show again \(back) those syllables.")
  }

  /// The writer's own choice in words, e.g. "Iambic pentameter (5 beats a line)". Only ever the choice made.
  public var label: String {
    switch self {
    case .plain: return "Plain stress (free verse): no beats"
    case .commonMetre: return "Common metre (4 beats, then 3)"
    case .meter(let m):
      let n = m.feet.first ?? 0
      return "\(m.family.rawValue.capitalized) \(BeatChoice.footName(n)) (\(n) beat\(n == 1 ? "" : "s") a line)"
    }
  }

  static let footNames = ["monometer", "dimeter", "trimeter", "tetrameter", "pentameter", "hexameter", "heptameter",
                          "octameter"]

  /// "pentameter" for 5; "9 feet" past the names the picker offers.
  public static func footName(_ n: Int) -> String { footNames.indices.contains(n - 1) ? footNames[n - 1] : "\(n) feet" }
}
