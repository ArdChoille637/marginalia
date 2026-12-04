import Foundation

// Beat view, text side (Phase D; DECISIONS 2026-12-03: the writer picks the meter, the app never names one).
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
/// How the writer's stress marks keep to their line (review-4 follow-up, 2026-12-04):
/// - While the document is open, by the editor's own edits, never by matching text (`BeatMarkedLines`, `BeatLineRef`).
///   A line the writer changes loses its marks at once; a line deleted takes its marks with it; a line added has none;
///   every other line keeps its own marks however much the text around it moves. Two copies of a line can't trade marks.
/// - In the database, each marked line is stored with its text, its neighbours and its copy number (`BeatLineAnchor`),
///   and with the layout of the document it was stored from (`BeatDocument.layoutKey`). On opening, if the verse lines
///   are the ones they were stored from, each mark goes back to its own copy. If they changed (in another program, or
///   just after the last save), a mark goes back only to the one line with its text and both its neighbours, which no
///   other stored line could claim; anything less certain is dropped (`BeatDocument.placeStored`).
/// What this can still lose (never put on another line): marks inside a multi-line paste, Replace All or undo (the edit
/// covers them); and, after changes made in another program, marks on a line whose neighbour changed, or on copies the
/// lines around them can't tell apart (a whole stanza repeated, or a third identical line right beside a pair).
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

/// The first verse line of every poem under a heading, by heading name, in order (`BeatDocument.sectionLayout`).
public struct BeatSectionLayout: Sendable, Equatable {
  public let openings: [String: [String]]
  public init(openings: [String: [String]]) { self.openings = openings }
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
  /// no verse yet, or there's no such poem). Kept with the poem's meter choice, so the choice stays with its poem when
  /// another poem of the same name is added or removed above it (`matchSections`).
  public func opening(ofSection key: String) -> String {
    guard let si = doc.sections.firstIndex(where: { $0.key == key }),
          let v = doc.kinds.indices.first(where: { doc.rowSection[$0] == si && doc.kinds[$0] == .verse }) else { return "" }
    return BeatDocument.plain(doc.rowText[v])
  }

  /// Stored meter choices (by the section key they were stored under, each with the opening line of its poem then),
  /// matched to this document's poems, by the poems' keys now. Poems with the same heading name are numbered by their
  /// place ("Untitled", "Untitled\u{1F}2"…), so adding or removing one shifts the numbers of those below it: within
  /// each heading name, a choice goes first to the poem whose first verse line is the one stored with it, then, for
  /// a poem whose first line has changed, to the poem with its old key. A renamed heading is another name, so its
  /// choice is not carried over (DECISIONS 2026-12-03). Choices for poems the document no longer has are left out.
  public func matchSections<T>(_ stored: [String: T], opening: (T) -> String) -> [String: T] {
    matchSectionKeys(stored.mapValues(opening)).mapValues { stored[$0.was]! }
  }

  /// `matchSections`, by key: for each poem's key now, the key its choice was stored under, and whether it was matched
  /// by its first line (false: by its place, because its first line has changed).
  func matchSectionKeys(_ stored: [String: String]) -> [String: (was: String, byOpening: Bool)] {
    var out: [String: (was: String, byOpening: Bool)] = [:]
    // The lines above the first heading are a poem while they have verse; in a document with no headings, the whole
    // document is the poem (its choice stays while the writer clears the text to start again).
    if stored[""] != nil, doc.sections.count == 1 || sectionKeys.contains("") { out[""] = ("", true) }
    var storedByName: [String: [String]] = [:]
    for k in stored.keys where !k.isEmpty { storedByName[BeatDocument.split(k).name, default: []].append(k) }
    guard !storedByName.isEmpty else { return out }
    let openings = sectionOpenings
    var sectionsByName: [String: [Int]] = [:]
    for i in doc.sections.indices.dropFirst() { sectionsByName[doc.sections[i].name, default: []].append(i) }
    for (name, sections) in sectionsByName {
      guard let keys = storedByName[name]?.sorted(by: { BeatDocument.split($0).ordinal < BeatDocument.split($1).ordinal })
      else { continue }
      var taken = Set<String>()
      for i in sections {
        let o = openings[i], key = doc.sections[i].key
        guard !o.isEmpty else { continue }
        let same = keys.filter { !taken.contains($0) && stored[$0] == o }
        if let k = same.first(where: { $0 == key }) ?? same.first { out[key] = (k, true); taken.insert(k) }
      }
      for i in sections {
        let key = doc.sections[i].key
        if out[key] == nil && stored[key] != nil && !taken.contains(key) { out[key] = (key, false); taken.insert(key) }
      }
    }
    return out
  }

  static func split(_ key: String) -> (name: String, ordinal: Int) {
    guard let cut = key.firstIndex(of: "\u{1F}") else { return (key, 1) }
    return (String(key[..<cut]), Int(key[key.index(after: cut)...]) ?? 1)
  }

  /// Per section (as `doc.sections`): its first verse line, as `opening(ofSection:)` gives it.
  var sectionOpenings: [String] {
    var out = [String](repeating: "", count: doc.sections.count)
    var done = [Bool](repeating: false, count: doc.sections.count)
    for r in doc.kinds.indices where doc.kinds[r] == .verse && !done[doc.rowSection[r]] {
      out[doc.rowSection[r]] = BeatDocument.plain(doc.rowText[r]); done[doc.rowSection[r]] = true
    }
    return out
  }

  /// The first verse line of every poem under a heading, by heading name, in order (`opening(ofSection:)`). What
  /// `keepChoices` compares the poems now against.
  public var sectionLayout: BeatSectionLayout {
    let openings = sectionOpenings
    var out: [String: [String]] = [:]
    for i in doc.sections.indices.dropFirst() { out[doc.sections[i].name, default: []].append(openings[i]) }
    return BeatSectionLayout(openings: out)
  }

  /// The meter choices kept while the writer types (review-4 follow-up, 2026-12-04). `stored`: the choices as they
  /// were brought up to date last time, under the poems' keys then, each with its poem's first line then; `layout`: this
  /// document's `sectionLayout` then. Gives each choice that still has its poem, under the poem's key now and with its
  /// first line now (`reopened`). Each choice is judged on its own:
  /// - kept, by its first line, when that line is the first line of exactly one poem of its name now and was of exactly
  ///   one then;
  /// - else kept by its place, when the poems of its name can only have changed one way since `layout`: none added or
  ///   removed and no other first line changed (its own may have), or exactly one poem added or removed, its own first
  ///   line the same, and every possible reading of that putting this poem at the same place;
  /// - dropped otherwise (DECISIONS 2026-12-03 and 2026-12-04: when unsure, a choice goes rather than land on another
  ///   poem). Also dropped: a choice whose poem is gone (its heading renamed or its poem deleted; a renamed heading
  ///   doesn't carry its choice), and two choices that would land on one poem.
  /// Without a `layout` only the first rule applies (and the lines above the first heading, which are one poem).
  public func keepChoices<T>(_ stored: [String: T], opening: (T) -> String, since layout: BeatSectionLayout?,
                             reopened: (T, String) -> T) -> [String: T] {
    var out: [String: T] = [:]
    if let v = stored[""], doc.sections.count == 1 || sectionKeys.contains("") { out[""] = reopened(v, self.opening(ofSection: "")) }
    let named = stored.keys.filter { !$0.isEmpty }
    guard !named.isEmpty else { return out }
    let openings = sectionOpenings, now = sectionLayout
    var sectionsByName: [String: [Int]] = [:]
    for i in doc.sections.indices.dropFirst() { sectionsByName[doc.sections[i].name, default: []].append(i) }
    var target: [String: Int] = [:]   // stored key -> section now
    for key in named {
      let (name, ordinal) = BeatDocument.split(key)
      guard let sections = sectionsByName[name] else { continue }
      let list = now.openings[name] ?? [], was = layout?.openings[name], o = opening(stored[key]!)
      if !o.isEmpty, list.filter({ $0 == o }).count == 1, (was?.filter { $0 == o }.count ?? 0) <= 1 {
        target[key] = sections[list.firstIndex(of: o)!]
      } else if let was, was.indices.contains(ordinal - 1), let d = BeatDocument.samePlace(ordinal - 1, was: was, now: list) {
        target[key] = sections[d]
      }
    }
    var claims: [Int: Int] = [:]
    for s in target.values { claims[s, default: 0] += 1 }
    for (key, s) in target where claims[s] == 1 { out[doc.sections[s].key] = reopened(stored[key]!, openings[s]) }
    return out
  }

  /// Where poem `k` of `was` (the first lines of the poems of one name, in order) is in `now`, if the change can only
  /// be read one way; nil if it can't be told, or the poem is gone. Poem `k`'s own first line may differ only when no
  /// poem was added or removed (a first line revised and a poem added in one go can't be told apart).
  static func samePlace(_ k: Int, was: [String], now: [String]) -> Int? {
    func fits(_ i: Int, _ s: String) -> Bool { (i == k && was.count == now.count) || was[i] == s }
    if was.count == now.count { return was.indices.allSatisfy { fits($0, now[$0]) } ? k : nil }
    var outcomes = Set<Int>(), gone = false
    if now.count == was.count + 1 {   // one poem added, at j
      for j in 0...was.count where was.indices.allSatisfy({ fits($0, now[$0 < j ? $0 : $0 + 1]) }) {
        outcomes.insert(k < j ? k : k + 1)
      }
    } else if now.count + 1 == was.count {   // one poem removed, at j
      for j in was.indices where was.indices.allSatisfy({ $0 == j || fits($0, now[$0 < j ? $0 : $0 - 1]) }) {
        if j == k { gone = true } else { outcomes.insert(k < j ? k : k - 1) }
      }
    }
    return outcomes.count == 1 && !gone ? outcomes.first : nil
  }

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

  /// The writer's stored lines (`BeatLineAnchor`, each with the `layoutKey` it was stored with) put back on this
  /// document's verse lines when it is opened. Gives the row each one goes to; the rest are dropped, never guessed:
  /// - stored with this document's layout (nothing changed since): each goes to the line with its text and copy number;
  /// - otherwise (the text changed in another program, or after the marks were last stored): a stored line goes to a
  ///   line only when that is the one line with its text and both its neighbours, and no other stored line has that line
  ///   as its one choice or could go there. No line above or below (the top or bottom of the document) is a neighbour
  ///   like any other, and a neighbour that differs rules a line out. A tie, or a line with only one neighbour the same,
  ///   drops the stored line: losing a mark is better than showing it on a line the writer didn't mark.
  public func placeStored(_ stored: [BeatLineAnchor: String]) -> [BeatLineAnchor: Int] {
    guard !stored.isEmpty else { return [:] }
    let key = layoutKey, wanted = Set(stored.keys.map(\.text))
    struct Context: Hashable { let text: String, above: String, below: String }
    var byID: [BeatLineID: Int] = [:], byContext: [Context: [Int]] = [:]
    for r in doc.kinds.indices where doc.kinds[r] == .verse && wanted.contains(doc.rowText[r]) {
      byID[BeatLineID(text: doc.rowText[r], copy: doc.rowCopy[r])] = r
      byContext[Context(text: doc.rowText[r], above: doc.rowAbove[r], below: doc.rowBelow[r]), default: []].append(r)
    }
    var out: [BeatLineAnchor: Int] = [:], taken = Set<Int>()
    for (a, layout) in stored where layout == key {
      if let r = byID[a.id], doc.rowAbove[r] == a.above, doc.rowBelow[r] == a.below, !taken.contains(r) { out[a] = r; taken.insert(r) }
    }
    var candidates: [BeatLineAnchor: [Int]] = [:], claims: [Int: Int] = [:]
    for a in stored.keys where out[a] == nil {
      let c = (byContext[Context(text: a.text, above: a.above, below: a.below)] ?? []).filter { !taken.contains($0) }
      candidates[a] = c
      for r in c { claims[r, default: 0] += 1 }
    }
    for (a, c) in candidates where c.count == 1 && claims[c[0]] == 1 { out[a] = c[0] }
    return out
  }

  /// Where row `r`'s line is in the text, and which part of it `r` is (`BeatLineRef`).
  func ref(ofRow r: Int) -> BeatLineRef {
    let l = doc.rowLine[r]
    return BeatLineRef(start: doc.starts[l], length: doc.lines[l].utf16.count, part: r - doc.firstRow[l])
  }

  /// Where entry `k` of a passage of this document is in the text (`BeatLineRef`); nil for a stanza break.
  public func ref(of p: BeatPassage, entry k: Int) -> BeatLineRef? {
    guard p.lines.indices.contains(k), !p.lines[k].isEmpty, p.lineNumbers[k] < doc.starts.count else { return nil }
    let l = p.lineNumbers[k]
    return BeatLineRef(start: doc.starts[l], length: doc.lines[l].utf16.count, part: p.parts.indices.contains(k) ? p.parts[k] : 0)
  }

  /// The verse row `ref` names in this document: its line must start there and have that length, and that part of it
  /// must be verse. Nil otherwise.
  func row(of ref: BeatLineRef) -> Int? {
    guard ref.start >= 0, !doc.starts.isEmpty else { return nil }
    let l = doc.lineIndex(ofOffset: ref.start)
    guard doc.starts[l] == ref.start, doc.lines[l].utf16.count == ref.length else { return nil }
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
  /// UTF-16 offset where each line starts.
  let starts: [Int]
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
  /// `sections[0]` is the part above the first heading; then one per heading, in order.
  let sections: [BeatSection]

  init(_ text: String) {
    let ns = text as NSString
    var lines: [String] = [], starts: [Int] = []
    var at = 0
    while at < ns.length {
      var lineEnd = 0, contentsEnd = 0
      ns.getLineStart(nil, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: at, length: 0))
      lines.append(ns.substring(with: NSRange(location: at, length: contentsEnd - at)))
      starts.append(at)
      at = lineEnd
    }
    // A text that ends with a line break has one more (empty) line, where the cursor can sit. NSString also ends lines
    // at U+2028, U+2029 and U+0085 (the editor inserts U+2028 for Control-Return).
    if ns.length == 0 || [0x0A, 0x0D, 0x2028, 0x2029, 0x85].contains(ns.character(at: ns.length - 1)) {
      lines.append(""); starts.append(ns.length)
    }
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
    for i in from..<n {
      let raw = lines[i]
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
      if line.contains("^"), let r = line.range(of: #"(^|[ \t])\^[A-Za-z0-9-]+[ \t]*$"#, options: .regularExpression) {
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
    var seen: [String: Int] = [:]
    var lineSection = [Int](repeating: 0, count: n)
    var current = 0
    for k in 0..<n {
      if let h = headings[k] {
        seen[h, default: 0] += 1
        let o = seen[h]!
        sections.append(BeatSection(key: BeatSection.key(name: h, ordinal: o), name: h, ordinal: o, sameName: totals[h]!,
                                    documentHasHeadings: true))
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
    self.lines = lines; self.starts = starts
    var counts: [String: Int] = [:], copies = [Int](repeating: 0, count: rk.count)
    for r in rk.indices where rk[r] == .verse { copies[r] = counts[rt[r], default: 0]; counts[rt[r], default: 0] += 1 }
    self.rowCopy = copies
    var above = [String](repeating: "", count: rk.count), below = above, last = ""
    for r in rk.indices { above[r] = last; if rk[r] == .verse { last = rt[r] } }
    last = ""
    for r in rk.indices.reversed() { below[r] = last; if rk[r] == .verse { last = rt[r] } }
    self.rowAbove = above; self.rowBelow = below
    self.kinds = rk; self.rowLine = rl; self.rowText = rt; self.rowSection = rs; self.firstRow = first
    self.sections = sections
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
    guard s.contains("<") else { return [cleanInline(String(s))] }
    let pieces = String(s).replacingOccurrences(of: #"<br\s*/?>"#, with: "\u{0}", options: [.regularExpression, .caseInsensitive])
    return pieces.split(separator: "\u{0}", omittingEmptySubsequences: false).map { cleanInline(String($0)) }
  }

  static func cleanInline(_ part: String) -> String {
    var t = part
    for rule in inlineRules where t.contains(rule.needs) {
      let ns = t as NSString
      t = rule.regex.stringByReplacingMatches(in: t, range: NSRange(location: 0, length: ns.length), withTemplate: rule.template)
    }
    t = decodeEntities(t)
    if t.unicodeScalars.contains(where: { invisible.contains($0.value) || otherSpaces.contains($0.value) }) {
      var u = String.UnicodeScalarView()
      for s in t.unicodeScalars where !invisible.contains(s.value) { u.append(otherSpaces.contains(s.value) ? " " : s) }
      t = String(u)
    }
    if t.contains("  ") || t.contains("\t") {   // what was taken out leaves one space
      t = t.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
    }
    var out = Substring(t)
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    if out.last == "\\" { out = out.dropLast() }
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    while out.first == " " || out.first == "\t" { out = out.dropFirst() }
    return String(out)
  }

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
    guard s.contains("&") else { return s }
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
