import Foundation

// Beat view, text side (Phase D; DECISIONS 2026-12-03: the writer picks the meter, the app never names one).
// Which lines go to `MeterScanner.scanPassage`, which poem (section) they belong to, and how the writer's choice is
// stored. No dictionary in here.

/// The lines the beat view scans: the stanza the cursor is in, or the lines a selection touches.
public struct BeatPassage: Sendable, Equatable {
  public enum Scope: Sendable, Equatable { case stanza, selection }

  public let scope: Scope
  /// The lines as handed to the scanner, in order. Markdown and HTML markup is taken off (line-break marks, block-quote
  /// marks, tags, comments, character references). A line that ends a stanza (blank, a heading, `---`, a code fence)
  /// is "". Comment lines are left out altogether: they neither count as lines nor end the stanza.
  public let lines: [String]
  /// The document line (0-based) each entry of `lines` comes from.
  public let lineNumbers: [Int]
  /// Index in `lines` of the line the cursor is on, if it's one of them.
  public let caretLine: Int?
  /// The passage was cut to `maxLines` lines around the cursor (or from the selection's start).
  public let truncated: Bool
  /// The poem the passage belongs to: the text of the nearest heading above the cursor, or "" when there is none
  /// (the whole document is one section). The writer's meter choice is kept per section.
  public let section: String

  /// research/25 bar (g) times `scanPassage` on 40 lines; the view never asks for more.
  public static let maxLines = 40

  public init(scope: Scope, lines: [String], lineNumbers: [Int], caretLine: Int?, truncated: Bool, section: String) {
    self.scope = scope; self.lines = lines; self.lineNumbers = lineNumbers; self.caretLine = caretLine
    self.truncated = truncated; self.section = section
  }

  /// 0-based document line of `lines[0]`.
  public var firstLine: Int { lineNumbers.first ?? 0 }

  /// Shorthand for `BeatDocument(text).passage(selection:commonMetre:)`.
  public static func at(_ text: String, selection: NSRange, commonMetre: Bool = false) -> BeatPassage? {
    BeatDocument(text).passage(selection: selection, commonMetre: commonMetre)
  }
}

/// A document read for the beat view: its lines, which of them hold verse, and which poem each belongs to.
public struct BeatDocument: Sendable {
  let doc: DocumentLines

  public init(_ text: String) { doc = DocumentLines(text) }

  /// The section (nearest heading's text, or "") of the line holding UTF-16 offset `offset`.
  public func section(at offset: Int) -> String { doc.section[doc.index(ofOffset: offset)] }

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
    let caret = doc.index(ofOffset: selection.location)
    let section = doc.section[caret]
    if selection.length > 0 {
      var first = caret
      let last = doc.index(ofOffset: max(selection.location, NSMaxRange(selection) - 1))
      if commonMetre && kinds[first] != .break {
        let start = doc.stanzaStart(first)
        let before = (start..<first).filter { kinds[$0] == .verse }
        let inSelection = (first...max(first, last)).filter { kinds[$0] != .hidden }.count
        if before.count + inSelection <= BeatPassage.maxLines { first = start }
        else if before.count % 2 == 1, let back = before.last { first = back }
      }
      // Verse lines, with each run of stanza-ending lines folded into one "" (none at either end).
      var lines: [String] = [], numbers: [Int] = []
      for i in first...max(first, last) {
        switch kinds[i] {
        case .hidden: continue
        case .break:
          if let l = lines.last, !l.isEmpty { lines.append(""); numbers.append(i) }
        case .verse:
          lines.append(doc.cleaned(i)); numbers.append(i)
        }
      }
      while lines.last == "" { lines.removeLast(); numbers.removeLast() }
      guard !lines.isEmpty else { return nil }
      let truncated = lines.count > BeatPassage.maxLines
      if truncated { lines = Array(lines.prefix(BeatPassage.maxLines)); numbers = Array(numbers.prefix(BeatPassage.maxLines)) }
      return BeatPassage(scope: .selection, lines: lines, lineNumbers: numbers, caretLine: numbers.firstIndex(of: caret),
                         truncated: truncated, section: section)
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
    let numbers = Array(verse[lo...hi])
    return BeatPassage(scope: .stanza, lines: numbers.map(doc.cleaned), lineNumbers: numbers,
                       caretLine: numbers.firstIndex(of: caret), truncated: truncated, section: section)
  }
}

/// A document split into lines, each marked as verse, as ending a stanza, or as hidden (a comment).
struct DocumentLines: Sendable {
  enum Kind: Sendable, Equatable {
    /// A line to scan.
    case verse
    /// Ends a stanza: blank (after markup is taken off), a Markdown heading (`#` or underlined), a thematic break,
    /// YAML front matter, a code fence or anything inside one.
    case `break`
    /// An HTML (`<!-- -->`) or Obsidian (`%% %%`) comment: left out, and doesn't end the stanza.
    case hidden
  }

  /// Each line's text without its line ending.
  let lines: [String]
  /// UTF-16 offset where each line starts.
  let starts: [Int]
  let kinds: [Kind]
  /// The section each line belongs to: the text of the nearest heading at or above it, or "".
  let section: [String]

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

    // YAML front matter: `---` on the first line up to the next `---` or `...`.
    var from = 0
    if lines.first?.trimmingCharacters(in: .whitespaces) == "---",
       let close = lines.indices.dropFirst().first(where: { ["---", "..."].contains(lines[$0].trimmingCharacters(in: .whitespaces)) }) {
      for i in 0...close { kinds[i] = .break }
      from = close + 1
    }
    var fence: (char: Character, count: Int)? = nil
    var inHTMLComment = false, inObsidianComment = false
    var i = from
    while i < n {
      let raw = lines[i]
      let t = raw.trimmingCharacters(in: .whitespaces)
      if let f = fence {   // inside a code fence: only a matching closing fence ends it
        kinds[i] = .break
        if Self.closesFence(raw, f) { fence = nil }
        i += 1; continue
      }
      if inHTMLComment {
        kinds[i] = .hidden
        if t.contains("-->") { inHTMLComment = false }
        i += 1; continue
      }
      if inObsidianComment {
        kinds[i] = .hidden
        if t.contains("%%") { inObsidianComment = false }
        i += 1; continue
      }
      if let f = Self.opensFence(raw) { fence = f; kinds[i] = .break; i += 1; continue }
      if t.hasPrefix("<!--") && !Self.hasText(Self.stripComments(t)) {
        kinds[i] = .hidden
        if !t.dropFirst(4).contains("-->") { inHTMLComment = true }
        i += 1; continue
      }
      if t.hasPrefix("%%") && !Self.hasText(Self.stripComments(t)) {
        kinds[i] = .hidden
        if !t.dropFirst(2).contains("%%") { inObsidianComment = true }
        i += 1; continue
      }
      if let h = Self.atxHeading(raw) { kinds[i] = .break; headings[i] = h; i += 1; continue }
      if Self.isSetextUnderline(raw), i > 0, kinds[i - 1] == .verse, i - 1 == from || kinds[i - 2] != .verse {
        // A one-line title above === or --- is a heading (a longer paragraph above stays verse).
        kinds[i - 1] = .break; kinds[i] = .break
        headings[i - 1] = Self.clean(lines[i - 1]).trimmingCharacters(in: .whitespaces)
        i += 1; continue
      }
      if Self.isThematicBreak(t) || t.allSatisfy({ $0 == "=" }) || !Self.hasText(Self.clean(raw)) {
        kinds[i] = .break; i += 1; continue
      }
      i += 1
    }
    var section = [String](repeating: "", count: n)
    var current = ""
    for k in 0..<n {
      if let h = headings[k] { current = h }
      section[k] = current
    }
    self.lines = lines; self.starts = starts; self.kinds = kinds; self.section = section
  }

  /// The line holding UTF-16 offset `offset` (past the end: the last line).
  func index(ofOffset offset: Int) -> Int {
    var lo = 0, hi = starts.count - 1
    while lo < hi {
      let mid = (lo + hi + 1) / 2
      if starts[mid] <= offset { lo = mid } else { hi = mid - 1 }
    }
    return lo
  }

  /// The first line of the stanza line `i` is in (line `i` itself if it ends a stanza).
  func stanzaStart(_ i: Int) -> Int {
    guard kinds[i] != .break else { return i }
    var s = i
    while s > 0 && kinds[s - 1] != .break { s -= 1 }
    return s
  }

  /// Line `i` as the scanner should see it.
  func cleaned(_ i: Int) -> String { Self.clean(lines[i]) }

  // MARK: Markup

  /// Takes off what Markdown and HTML add around a verse line: block-quote marks, comments, tags (`<br>`, `<i>`…),
  /// character references (`&nbsp;` as a space, `&mdash;` as a dash, `&amp;` as &), then a trailing backslash or
  /// spaces (Markdown's line breaks). A `<` not starting a tag ("a < b") stays.
  static func clean(_ line: String) -> String {
    var s = Substring(line)
    while s.first == " " || s.first == "\t" { s = s.dropFirst() }
    while s.first == ">" { s = s.dropFirst(); while s.first == " " { s = s.dropFirst() } }
    var t = stripComments(String(s))
    t = t.replacingOccurrences(of: #"</?[A-Za-z][A-Za-z0-9-]*(\s[^<>]*)?/?>"#, with: "", options: .regularExpression)
    for (ref, char) in entities { t = t.replacingOccurrences(of: ref, with: char, options: .caseInsensitive) }
    t = t.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)   // what was taken out leaves one space
    var out = Substring(t)
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    if out.last == "\\" { out = out.dropLast() }
    while let c = out.last, c == " " || c == "\t" { out = out.dropLast() }
    while out.first == " " { out = out.dropFirst() }
    return String(out)
  }

  /// `<!-- … -->` and `%% … %%` spans on one line taken out (an unclosed one runs to the end of the line).
  static func stripComments(_ s: String) -> String {
    var t = s.replacingOccurrences(of: #"<!--.*?(-->|$)"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"%%.*?(%%|$)"#, with: "", options: .regularExpression)
    return t
  }

  static let entities: [(String, String)] = [
    ("&nbsp;", " "), ("&#160;", " "), ("&#xa0;", " "), ("&ensp;", " "), ("&emsp;", " "), ("&thinsp;", " "),
    ("&mdash;", "—"), ("&#8212;", "—"), ("&ndash;", "–"), ("&#8211;", "–"),
    ("&lsquo;", "‘"), ("&rsquo;", "’"), ("&#8217;", "’"), ("&ldquo;", "“"), ("&rdquo;", "”"),
    ("&quot;", "\""), ("&apos;", "'"), ("&#39;", "'"), ("&amp;", "&"),
  ]

  static func hasText(_ s: String) -> Bool { s.contains { $0.isLetter || $0.isNumber } }

  /// ATX heading (`#` to `######`, then a space or the end, up to 3 spaces in): its text, closing #s taken off.
  static func atxHeading(_ line: String) -> String? {
    let lead = line.prefix { $0 == " " }.count
    guard lead <= 3 else { return nil }
    let t = line.dropFirst(lead)
    let hashes = t.prefix { $0 == "#" }.count
    guard (1...6).contains(hashes), t.count == hashes || t.dropFirst(hashes).first == " " || t.dropFirst(hashes).first == "\t"
    else { return nil }
    var text = t.dropFirst(hashes).trimmingCharacters(in: .whitespaces)
    if let r = text.range(of: #"(^|\s)#+$"#, options: .regularExpression) { text = String(text[..<r.lowerBound]) }
    return clean(text).trimmingCharacters(in: .whitespaces)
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
