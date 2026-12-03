import Foundation
import NaturalLanguage

// Phase C, P2 (research/22): beat patterns and meter family for a line of verse.
// Rules only, no model: lexical stress from CMUdict (Pronounce.swift), monosyllables classed by a closed word list
// plus Apple's NLTagger (.lexicalClass) for words that can be either, and a cost-based alignment to a meter template
// written from the published theory (Kiparsky & Hanson, "A Parametric Theory of Poetic Meter", Language 1996):
// a stress maximum in a weak position is very costly; inversions at the start of a phrase, feminine endings,
// headless and catalectic lines, and substitutions are allowed at small costs. No GPL code was read or ported.
//
// Output follows research/22's hand-scan conventions 1–8: one group of `/` and `x` per word, the performance scan,
// with promotion and demotion applied. Words CMUdict doesn't have (and no rule below can derive from a word it does
// have) are shown as `?` per estimated syllable: their stress is never guessed, and the line is flagged.
//
// Costs and the detection margins were tuned only on research/probes/scansion-dev/dev-lines.tsv (development lines
// named in research/22), never on the probe's test lines. The review fixes of 2026-12-03 (inversion discount, noun /
// verb pair cost) left dev-lines.tsv's results unchanged and were also checked on scansion-dev/family-dev.tsv: 250 more
// development lines (Sonnets 1–99, Wordsworth) with family labels only.

// MARK: - Meters

public enum MeterFamily: String, CaseIterable, Sendable, Hashable, CustomStringConvertible {
  case iambic, trochaic, anapestic, dactylic
  public var description: String { rawValue }
  /// Rising meters put their off-beats before the beat (iamb, anapest); falling ones after it.
  public var rising: Bool { self == .iambic || self == .anapestic }
  public var binary: Bool { self == .iambic || self == .trochaic }
}

/// A family plus the foot counts allowed (empty: any count from 1 to `MeterScanner.maxFeet`).
public struct Meter: Hashable, Sendable, CustomStringConvertible {
  public let family: MeterFamily
  /// Allowed foot counts, each at least 1 (a count below 1 means none was given: any count).
  public let feet: [Int]
  public init(_ family: MeterFamily, feet: Int) { self.family = family; self.feet = feet >= 1 ? [feet] : [] }
  public init(_ family: MeterFamily, anyOf feet: [Int] = []) { self.family = family; self.feet = feet.filter { $0 >= 1 } }
  public var description: String {
    feet.isEmpty ? family.rawValue : "\(family.rawValue):" + feet.map(String.init).joined(separator: "|")
  }

  static let footNames = ["monometer": 1, "dimeter": 2, "trimeter": 3, "tetrameter": 4, "pentameter": 5,
                          "hexameter": 6, "heptameter": 7, "octameter": 8, "nonameter": 9, "decameter": 10]

  /// Reads "iambic:5", "iambic pentameter", "trochaic octameter", "anapaestic 4", "common metre" (iambic 4 or 3),
  /// "common metre: iambic 4 (odd lines) / 3 (even lines)" (4 or 3). Nil when no family is named.
  public static func parse(_ text: String) -> Meter? {
    let t = text.lowercased()
    let family: MeterFamily
    if t.contains("iamb") || t.contains("common") { family = .iambic }
    else if t.contains("troch") { family = .trochaic }
    else if t.contains("anap") { family = .anapestic }
    else if t.contains("dact") { family = .dactylic }
    else { return nil }
    var feet: [Int] = []
    for piece in t.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
      if let n = Int(piece), (1...MeterScanner.maxFeet).contains(n) { if !feet.contains(n) { feet.append(n) } }
      else if let n = footNames[String(piece)], !feet.contains(n) { feet.append(n) }
    }
    if feet.isEmpty && t.contains("common") { feet = [4, 3] }
    return Meter(family, anyOf: feet)
  }
}

// MARK: - Results

/// What the dictionary (and the word-class rules) say about a syllable before any meter is applied.
public enum SyllableKind: String, Sendable, Hashable {
  /// Primary stress of a word of two or more syllables: always a `/` (convention 2).
  case primary
  /// Secondary stress (or one of two equal stresses): `/` on a beat, `x` off it.
  case secondary
  /// Unstressed syllable of a polysyllable: always `x`.
  case unstressed
  /// Content-word monosyllable (noun, main verb, adjective, adverb): `/`, demoted next to a beat.
  case strongMonosyllable
  /// Function-word monosyllable (article, preposition, conjunction, pronoun, auxiliary, to, of): `x`, promoted
  /// on a beat between two `x`.
  case weakMonosyllable
  /// A syllable of a word CMUdict doesn't have: shown as `?`, never given a stress.
  case unknown
}

/// One syllable as scanned. Everything Phase D's beat view needs.
public struct ScannedSyllable: Sendable, Hashable {
  /// Index into `LineScan.words`.
  public let word: Int
  /// Lexical class before the meter (see `SyllableKind`).
  public let kind: SyllableKind
  /// 0-based position in the line's sequence of template slots (nil in a plain beat display).
  public let position: Int?
  /// 1-based foot (0 = an anacrusis before the first foot; nil in a plain beat display).
  public let foot: Int?
  /// True on a beat (strong position), false on an off-beat; nil in a plain beat display.
  public let beat: Bool?
  /// The performance mark: "/", "x" or "?".
  public let mark: Character
  /// This syllable joins two words (th' + executor): it belongs to `word`, and the next word starts after it.
  public let merged: Bool
  /// The labels of the deviations that touch this syllable ("inversion at foot 1", "promoted: to", …).
  public let deviations: [String]
  /// One of two equal primary stresses CMUdict gives a word (outside, thirteen): kind `secondary`, as either may take
  /// a beat, but lexically a primary.
  public let equalStress: Bool
  /// CMUdict's stress for a syllable of a polysyllable (nil for monosyllables, whose class decides, and unknown words).
  public var lexicalStress: Stress? {
    switch kind {
    case .primary: .primary
    case .secondary: equalStress ? .primary : .secondary
    case .unstressed: .unstressed
    default: nil
    }
  }
}

/// One departure from the template, or one choice made to fit it, for the beat view.
public struct Deviation: Sendable, Hashable, CustomStringConvertible {
  public enum Kind: String, Sendable, Hashable {
    case inversion, offBeatStress, headless, anacrusis, substitution, feminineEnding, catalexis
    case elision, variant, promotion, demotion, unknownWord, feetMismatch
  }
  public let kind: Kind
  /// Human-readable label, e.g. "inversion at foot 1", "elision: heaven: 1 syllable (syncope of -en)".
  public let text: String
  /// Indexes into `LineScan.syllables` this applies to (empty when it is about the whole line).
  public let syllables: [Int]
  public var description: String { text }
}

public struct ScannedWord: Sendable, Hashable {
  /// The word as split from the line (convention 7: edge punctuation and quotation marks stripped), apostrophes
  /// straightened (summer’s as summer's). To find it in the line, use `range`, not a text search.
  public let text: String
  /// Character offsets of the word in `LineScan.line` (the line as given, curly apostrophes and all); see
  /// `LineScan.range(ofWord:)` for a String range.
  public let range: Range<Int>
  /// The dictionary form or reading used ("heaven", "beauty + 's"), or the normalised word when unknown.
  public let reading: String
  /// The word's group of marks, e.g. "x/" (empty only if the word carries no syllable, which never happens here).
  public let marks: String
  public let unknown: Bool
  /// True for a function word (article, preposition, conjunction, pronoun, auxiliary, to, of).
  public let functionWord: Bool
}

public struct LineScan: Sendable {
  public let line: String
  public let words: [ScannedWord]
  public let syllables: [ScannedSyllable]
  /// The meter the line was fitted to (nil: plain beat display, no template).
  public let meter: Meter?
  /// Feet in the chosen fit (nil for a plain display).
  public let feet: Int?
  /// Total cost of the fit (0 = the template with no variation), and per syllable.
  public let cost: Double
  public var normalisedCost: Double { syllables.isEmpty ? 0 : cost / Double(syllables.count) }
  /// Variations and choices, structured (kind, label, syllables touched).
  public let deviationDetails: [Deviation]
  /// Their labels: "inversion at foot 1", "feminine ending", "elision: heaven: 1 syllable (syncope of -en)", …
  public var deviations: [String] { deviationDetails.map(\.text) }
  /// The convention-8 scan: one group per word, separated by single spaces.
  public var scan: String { words.map(\.marks).joined(separator: " ") }
  public var unknownWords: [String] { words.filter(\.unknown).map(\.text) }
  /// A line with an unknown word is flagged: its scan is incomplete by design.
  public var flagged: Bool { words.contains(where: \.unknown) }
  /// The i-th word's range in `line`, for placing its marks over it in the editor.
  public func range(ofWord i: Int) -> Range<String.Index> {
    let r = words[i].range
    let lo = line.index(line.startIndex, offsetBy: r.lowerBound)
    return lo..<line.index(lo, offsetBy: r.count)
  }
}

/// The best fit of one family.
public struct FamilyFit: Sendable, Hashable {
  public let family: MeterFamily
  public let feet: Int
  public let cost: Double
  public let normalisedCost: Double
}

/// The family named for a line (or a window of lines), or unclear.
public struct FamilyCall: Sendable {
  /// Nil when unclear: the best two families fit about equally.
  public let family: MeterFamily?
  public let feet: Int?
  /// Each family's best fit, best first.
  public let fits: [FamilyFit]
  /// Cost of the second-best family minus the best.
  public let margin: Double
  public var unclear: Bool { family == nil }
  public var label: String { family?.rawValue ?? "unclear" }
}

// MARK: - Settings (tuned on research/probes/scansion-dev only)

public struct ScanSettings: Sendable, Hashable {
  // Syllable in an off-beat (weak) position.
  public var primaryOffBeatPhraseStart = 0.5     // inversion at the start of a line or after a pause
  public var primaryOffBeatMaximum = 3.0         // stress maximum (unstressed on both sides, same phrase)
  public var primaryOffBeatPhraseEnd = 1.8       // unstressed before it, pause after
  public var primaryOffBeatNextToStress = 1.0    // next to another stress, so not a maximum
  /// Next to a stress in its own word (sometime, almost, twilight: two stresses, either can take the beat).
  public var primaryOffBeatCompound = 0.4
  public var secondaryOffBeat = 0.25
  public var strongMonoOffBeatPhraseStart = 0.15
  public var strongMonoOffBeatMaximum = 0.8
  public var strongMonoOffBeat = 0.35
  /// Added for a primary or content monosyllable in one of two off-beats in a row (anapest, dactyl), except on the
  /// line's last syllable. Ternary readings of binary lines (and the reverse) usually need one.
  public var doubleOffBeatStress = 0.3
  /// Taken off `strongMonoOffBeat` for a verb (a verb yields to a noun or adjective next to it).
  public var verbMonoOffBeatRelief = 0.1
  // Syllable on a beat (strong position).
  public var unstressedOnBeat = 0.6
  /// An unstressed syllable on an iambic beat right after a phrase-initial stress in the off-beat (the second half of
  /// an inversion; see `sylCost`).
  public var inversionBeat = 0.1
  public var unstressedOnBeatBetweenStresses = 0.3
  public var weakMonoOnBeatBetweenWeak = 0.2     // promotion
  public var weakMonoOnBeat = 0.45
  public var unknownSyllable = 0.05
  // Template variations.
  /// Equal to the trochaic reading of the same syllables (catalexis + headless ≈ the same string), so "Water, water,
  /// every where" (x missing, /x/x/x/) comes out unclear rather than trochaic.
  public var iambicHeadless = 0.4
  public var iambicAnapest = 0.7
  public var feminine = 0.35
  public var doubleFeminine = 1.0
  public var trochaicCatalexis = 0.15
  public var trochaicAnacrusis = 0.9
  public var trochaicDactyl = 0.7
  public var trochaicExtraEnd = 0.5
  public var monosyllabicFoot = 1.5
  public var anapestFirstIamb = 0.15
  public var anapestIamb = 0.5
  public var anapestNoOffBeat = 1.2
  public var anapestFeminine = 0.35
  public var anapestDoubleFeminine = 0.8
  public var dactylTrochee = 0.45
  public var dactylLastTrochee = 0.05
  public var dactylCatalexis = 0.3
  public var dactylAnacrusis = 0.8
  public var dactylAnacrusis2 = 1.2
  /// Given meter, a fit with a different foot count costs this much per foot of difference.
  public var feetMismatch = 1.5
  // Word options.
  public var variantPronunciation = 0.35
  /// A noun / verb stress pair (INcrease / inCREASE) read against the tagger's class. Less than another CMUdict
  /// variant: older verse often stresses such nouns on the second syllable ("From fairest creatures we desire increase").
  public var stressPairAgainstTag = 0.15
  public var unknownCountOffByOne = 0.6
  public var sedSounded = 0.9
  /// Unmarked synaloepha across words (the + vowel): above an anapestic substitution, so a line is scanned as read
  /// unless merging is the only good fit (convention 6), and never cheaper than the text's own th' / t'.
  public var synaloepha = 1.0
  public var procliticUnmerged = 0.8
  /// A hyphenated compound read with its stress on a later part (snow-WHITE) rather than the first (DEATH-bed).
  public var compoundLaterStress = 0.3
  // Family detection (no meter given).
  /// How common each family is in English verse: added once per line to that family's best fit.
  public var familyPrior: [MeterFamily: Double] = [.iambic: 0, .trochaic: 0, .anapestic: 0, .dactylic: 0]
  /// Unusual foot counts for a family, added once per line (detection only; a given meter is never penalised).
  /// Common in English verse: iambic 3–5, trochaic 3, 4 and 8, anapestic 2–4, dactylic 2, 4 and 6.
  public var feetPrior: [MeterFamily: [Int: Double]] = [
    .iambic: [1: 1, 2: 0.3, 6: 0.3, 7: 0.3, 8: 1],
    .trochaic: [1: 1, 2: 0.3, 5: 0.3, 6: 1, 7: 1],
    .anapestic: [1: 1, 5: 0.5, 6: 1, 7: 1, 8: 1],
    .dactylic: [1: 1, 3: 0.3, 5: 0.5, 7: 1, 8: 1],
  ]
  /// Unclear when the second-best family's cost is within this of the best …
  public var unclearMargin = 0.35
  /// … plus this much per syllable the line is shorter than `shortLine` (short lines carry little evidence).
  public var shortLineMargin = 0.1
  public var shortLine = 7.0
  /// The same for a window of lines (summed costs).
  public var windowUnclearMargin = 0.0
  public init() {}
  public static let standard = ScanSettings()

  /// Every numeric setting by name, for calibration runs on the development lines.
  public static let numeric: [String: WritableKeyPath<ScanSettings, Double>] = [
    "primaryOffBeatPhraseStart": \.primaryOffBeatPhraseStart,
    "primaryOffBeatMaximum": \.primaryOffBeatMaximum,
    "primaryOffBeatPhraseEnd": \.primaryOffBeatPhraseEnd,
    "primaryOffBeatNextToStress": \.primaryOffBeatNextToStress,
    "primaryOffBeatCompound": \.primaryOffBeatCompound,
    "secondaryOffBeat": \.secondaryOffBeat,
    "strongMonoOffBeatPhraseStart": \.strongMonoOffBeatPhraseStart,
    "strongMonoOffBeatMaximum": \.strongMonoOffBeatMaximum,
    "strongMonoOffBeat": \.strongMonoOffBeat,
    "doubleOffBeatStress": \.doubleOffBeatStress,
    "verbMonoOffBeatRelief": \.verbMonoOffBeatRelief,
    "unstressedOnBeat": \.unstressedOnBeat,
    "inversionBeat": \.inversionBeat,
    "unstressedOnBeatBetweenStresses": \.unstressedOnBeatBetweenStresses,
    "weakMonoOnBeatBetweenWeak": \.weakMonoOnBeatBetweenWeak,
    "weakMonoOnBeat": \.weakMonoOnBeat,
    "unknownSyllable": \.unknownSyllable,
    "iambicHeadless": \.iambicHeadless,
    "iambicAnapest": \.iambicAnapest,
    "feminine": \.feminine,
    "doubleFeminine": \.doubleFeminine,
    "trochaicCatalexis": \.trochaicCatalexis,
    "trochaicAnacrusis": \.trochaicAnacrusis,
    "trochaicDactyl": \.trochaicDactyl,
    "trochaicExtraEnd": \.trochaicExtraEnd,
    "monosyllabicFoot": \.monosyllabicFoot,
    "anapestFirstIamb": \.anapestFirstIamb,
    "anapestIamb": \.anapestIamb,
    "anapestNoOffBeat": \.anapestNoOffBeat,
    "anapestFeminine": \.anapestFeminine,
    "anapestDoubleFeminine": \.anapestDoubleFeminine,
    "dactylTrochee": \.dactylTrochee,
    "dactylLastTrochee": \.dactylLastTrochee,
    "dactylCatalexis": \.dactylCatalexis,
    "dactylAnacrusis": \.dactylAnacrusis,
    "dactylAnacrusis2": \.dactylAnacrusis2,
    "feetMismatch": \.feetMismatch,
    "variantPronunciation": \.variantPronunciation,
    "stressPairAgainstTag": \.stressPairAgainstTag,
    "unknownCountOffByOne": \.unknownCountOffByOne,
    "sedSounded": \.sedSounded,
    "synaloepha": \.synaloepha,
    "procliticUnmerged": \.procliticUnmerged,
    "compoundLaterStress": \.compoundLaterStress,
    "unclearMargin": \.unclearMargin,
    "shortLineMargin": \.shortLineMargin,
    "shortLine": \.shortLine,
    "windowUnclearMargin": \.windowUnclearMargin,
  ]

  /// Applies "name=value" settings separated by ";" or ",": numeric names above, "family.<family>=v" (family prior)
  /// and "feet.<family>.<n>=v" (feet prior). Returns the pieces it didn't understand.
  @discardableResult
  public mutating func apply(_ spec: String) -> [String] {
    var bad: [String] = []
    for piece in spec.split(whereSeparator: { $0 == ";" || $0 == "," }) {
      let kv = piece.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
      let item = piece.trimmingCharacters(in: .whitespaces)
      guard kv.count == 2, let v = Double(kv[1]) else { bad.append(item); continue }
      let path = kv[0].split(separator: ".").map(String.init)
      if path.count == 1, let kp = ScanSettings.numeric[path[0]] { self[keyPath: kp] = v }
      else if path.count == 2, path[0] == "family", let f = MeterFamily(rawValue: path[1]) { familyPrior[f] = v }
      else if path.count == 3, path[0] == "feet", let f = MeterFamily(rawValue: path[1]), let n = Int(path[2]) { feetPrior[f, default: [:]][n] = v }
      else { bad.append(item) }
    }
    return bad
  }
}

// MARK: - Tokens (convention 7)

/// A word split from a line: edge punctuation and quotation marks stripped, internal apostrophes and hyphens kept.
public struct ScanToken: Sendable, Hashable {
  public let text: String
  /// A phrase break (line start, punctuation, a dash) before / after this word.
  public let breakBefore: Bool
  public let breakAfter: Bool
  /// Character offsets of `text` in the line (straightening apostrophes maps one Character to one, so these are
  /// offsets into the line as given too).
  public let start: Int, end: Int
}

public enum ScanText {
  static let apostrophes: Set<Character> = ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "`", "\u{00B4}"]
  static let dashes: Set<Character> = ["\u{2014}", "\u{2013}", "\u{2015}"]
  static let breakMarks: Set<Character> = [",", ";", ":", ".", "!", "?", ")", "(", "]", "[", "\"", "\u{201C}", "\u{201D}", "'"]

  /// Apostrophe-like marks become "'" (one Character each, so offsets don't move).
  public static func straighten(_ s: String) -> String {
    String(s.map { apostrophes.contains($0) ? "'" : $0 })
  }

  static func isWordChar(_ c: Character) -> Bool { c.isLetter || c.isNumber }

  /// Proclitic and -in' elisions whose trailing apostrophe belongs to the word.
  static func keepsTrailingApostrophe(_ core: [Character]) -> Bool {
    let w = String(core).lowercased()
    return ["th", "t", "i", "o", "an", "wi", "thro", "tho"].contains(w) || (w.count >= 4 && w.hasSuffix("in"))
  }
  /// Trailing elisions that can't be a word followed by a closing quotation mark (th and t aren't words).
  static let alwaysElided: Set<String> = ["th", "t", "wi", "thro", "tho"]
  /// Front elisions: an opening single quotation mark (U+2018) before these letters is an apostrophe, as typeset text
  /// with "smart" quotes often writes ‘tis. Before any other word it is a quotation mark and is stripped (convention 7).
  static let frontElided: Set<String> = ["tis", "twas", "twere", "twill", "twould", "gainst", "neath", "mid", "midst",
                                         "mong", "mongst", "twixt", "tween", "em", "bout", "scape", "cause", "gan",
                                         "gin", "fore", "less", "pon", "round", "til"]

  /// Splits a line into words (convention 7): on whitespace and on em / en dashes (and "--", the plain-text dash).
  /// Single quotation marks are told from apostrophes by position: an opening U+2018 before a word (other than a front
  /// elision such as ‘tis) is a quotation mark, and while one is open, a trailing ’ after I, O, an or an -in word
  /// closes it rather than marking an elision (‘Not I’ is I, not i' = in; ‘the robin’ is robin).
  public static func tokenize(_ line: String) -> [ScanToken] {
    let orig = Array(line)
    let cs = Array(straighten(line))
    var segments: [(Int, Int, Bool)] = []   // start, end (exclusive), dash after
    var i = 0, segStart = 0
    func close(_ end: Int, dash: Bool) {
      if end > segStart { segments.append((segStart, end, dash)) }
      else if dash, let last = segments.popLast() { segments.append((last.0, last.1, true)) }
    }
    while i < cs.count {
      let c = cs[i]
      if c.isWhitespace { close(i, dash: false); i += 1; segStart = i; continue }
      if dashes.contains(c) { close(i, dash: true); i += 1; segStart = i; continue }
      if c == "-", i + 1 < cs.count, cs[i + 1] == "-" {
        close(i, dash: true)
        while i < cs.count && cs[i] == "-" { i += 1 }
        segStart = i; continue
      }
      i += 1
    }
    close(cs.count, dash: false)

    var out: [ScanToken] = []
    var pendingBreak = true   // line start
    var quoteOpen = false     // a single quotation mark (U+2018) is open
    for (s, e, dash) in segments {
      var a = s, b = e
      // Leading: skip until a word character, or an apostrophe directly before one ('tis, 'gainst).
      while a < b && !isWordChar(cs[a]) && !(cs[a] == "'" && a + 1 < b && isWordChar(cs[a + 1])) { a += 1 }
      if cs[s..<a].contains(where: { $0 == "'" }) && orig[s..<a].contains("\u{2018}") { quoteOpen = true }
      if a < b, orig[a] == "\u{2018}" {
        // ‘word: a quotation mark unless the letters after it are a front elision (‘tis).
        let letters = String(cs[(a + 1)..<b].prefix(while: isWordChar)).lowercased()
        if !frontElided.contains(letters) { a += 1; quoteOpen = true }
      }
      // Trailing: back to the last word character; keep a trailing apostrophe only for th' t' i' o' and -in'.
      while b > a && !isWordChar(cs[b - 1]) { b -= 1 }
      if b < e, cs[b] == "'" {
        let core = Array(cs[a..<b].drop(while: { $0 == "'" }))
        if keepsTrailingApostrophe(core) {
          // While a quotation is open, I’ / O’ / an’ / robin’ close it; th’ and t’ are always elisions.
          if quoteOpen && !alwaysElided.contains(String(core).lowercased()) { quoteOpen = false } else { b += 1 }
        } else {
          quoteOpen = false
        }
      } else if quoteOpen && cs[b..<e].contains("'") {
        quoteOpen = false
      }
      let hasWord = cs[a..<b].contains(where: isWordChar)
      let lead = cs[s..<a].contains { breakMarks.contains($0) || dashes.contains($0) || $0 == "-" }
      let trail = cs[b..<e].contains { breakMarks.contains($0) || dashes.contains($0) || $0 == "-" }
      if !hasWord {
        if (lead || trail || dash), let last = out.popLast() {
          out.append(ScanToken(text: last.text, breakBefore: last.breakBefore, breakAfter: true, start: last.start, end: last.end))
        }
        pendingBreak = pendingBreak || lead || trail || dash
        continue
      }
      out.append(ScanToken(text: String(cs[a..<b]), breakBefore: pendingBreak || lead, breakAfter: trail || dash, start: a, end: b))
      pendingBreak = trail || dash
    }
    return out
  }

  /// The words of a line, as the hand scans count them.
  public static func words(_ line: String) -> [String] { tokenize(line).map(\.text) }
}

// MARK: - Word classes (conventions 3 and 4)

enum WordClasses {
  /// Always function words: articles, possessive and demonstrative determiners, pronouns, prepositions,
  /// conjunctions, the copula and modal / tense auxiliaries, to, of, and elided forms of these.
  static let function: Set<String> = [
    "a", "an", "the", "th'", "t'", "i'", "o'", "an'", "of", "to", "and", "or", "nor", "if", "as", "than", "though",
    "tho", "tho'", "thro'", "thro", "through", "from", "with", "at", "for", "unto",
    "i", "me", "my", "mine", "thou", "thee", "thy", "thine", "he", "him", "his", "she", "her", "hers", "it", "its",
    "we", "us", "our", "ours", "you", "your", "yours", "ye", "they", "them", "their", "theirs", "'em",
    "who", "whom", "whose", "which", "what", "that", "this", "these", "those", "whate'er",
    "am", "is", "are", "was", "were", "be", "been", "art", "wast", "wert", "'tis", "'twas", "'twere", "'twill",
    "shall", "shalt", "should", "shouldst", "would", "wouldst", "could", "couldst", "canst", "wilt", "mayst",
    "mightst", "must", "ere", "lest", "whilst", "while", "when", "where", "whence", "whither", "whereof", "o'er",
    "'gainst", "'mid", "'midst", "'mong", "'mongst", "'neath", "'twixt", "'tween", "till", "since", "upon", "into",
    // Interjections: the conventions name neither class; read as light (x off the beat, promoted on it), as in
    // "our God—Oh, my Sire!" and "She shall press, ah, nevermore!" (dev lines).
    "o", "oh", "ah", "lo",
  ]
  static let be: Set<String> = ["is", "are", "was", "were", "be", "been", "am", "art", "wast", "wert", "'tis", "'twas"]
  /// Words that can be either; NLTagger's lexical class decides.
  static let ambiguous: Set<String> = [
    "down", "up", "out", "off", "on", "in", "by", "near", "past", "round", "like", "but", "so", "there", "yet",
    "save", "over", "before", "after", "about", "above", "below", "along", "beyond", "within", "without",
  ]
  static let modals: Set<String> = ["will", "can", "may", "might"]
  static let degree: Set<String> = ["so", "too", "more", "most", "less", "least"]
  /// Adverbs the tagger sometimes misses after a degree word (it tags line-final "well" as an interjection).
  static let degreeHeads: Set<String> = ["well", "much", "long", "far", "soon", "oft", "often", "fast", "late", "near", "high", "low"]
  static let have: Set<String> = ["have", "has", "had", "hath", "hast", "hadst", "having"]
  static let doVerbs: Set<String> = ["do", "does", "did", "doth", "dost", "didst"]
  static let skipForAux: Set<String> = ["not", "never", "ne'er", "so", "all", "ever", "e'er", "then", "now", "but",
                                         "too", "still", "yet", "i", "thou", "he", "she", "we", "you", "ye", "they",
                                         "it", "there", "this", "that", "who"]

  static func functionTag(_ t: NLTag?) -> Bool {
    guard let t else { return false }
    return t == .pronoun || t == .determiner || t == .preposition || t == .conjunction || t == .particle
  }

  /// Is the i-th word a function word? `words` are normalised (lowercase, straight apostrophes); `raw` keeps case.
  static func isFunction(_ i: Int, words: [String], raw: [String], tags: [NLTag?], phraseStart: Bool = false) -> Bool {
    let w = words[i], tag = tags[i]
    if function.contains(w) { return true }
    // Degree words before an adjective or adverb (so well, too late, more lovely) lean on it, like a function word.
    if degree.contains(w), i + 1 < words.count,
       tags[i + 1] == .adjective || tags[i + 1] == .adverb || degreeHeads.contains(words[i + 1]) { return true }
    if ambiguous.contains(w) {
      // Particles and adverbs (up in "girded up", on in "lived on") are content; prepositions are function.
      // At the start of a line or phrase, but / so / yet join clauses (conjunctions); elsewhere the tagger decides.
      if w == "but" || w == "so" || w == "yet" { return phraseStart || tag != .adverb }
      if w == "there" {
        // Existential there (there is, is there) is a pronoun; there of place is an adverb.
        if (i > 0 && be.contains(words[i - 1])) || (i + 1 < words.count && be.contains(words[i + 1])) { return true }
        return tag == .pronoun || tag == .determiner || tag == .particle
      }
      if w == "like" || w == "save" { return tag == .preposition || tag == .conjunction }
      return tag == .preposition || tag == .conjunction || tag == .determiner || tag == .pronoun
    }
    if modals.contains(w) {
      let capitalised = raw[i].first?.isUppercase == true && i > 0
      return !(tag == .noun || capitalised)
    }
    if have.contains(w) || doVerbs.contains(w) {
      // Auxiliary when a verb follows (past participle or base form), past a subject pronoun or "not".
      var j = i + 1
      while j < words.count && j <= i + 3 && skipForAux.contains(words[j]) { j += 1 }
      if j < words.count, tags[j] == .verb { return true }
      return false
    }
    return functionTag(tag) && !["all", "no", "each", "both", "some", "such", "none", "one", "own", "more", "most", "much",
                                 "not", "o", "oh", "lo", "self", "yon"].contains(w)
  }

  /// NLTagger's lexical class for each token (the tag at the token's first letter).
  static func tags(_ straightLine: String, tokens: [ScanToken]) -> [NLTag?] {
    let tagger = NLTagger(tagSchemes: [.lexicalClass])
    tagger.string = straightLine
    let s = straightLine
    // English always: left to guess, the tagger reads short lines as other languages ("Then die, die, die!" as German,
    // where die is an article).
    tagger.setLanguage(.english, range: s.startIndex..<s.endIndex)
    var spans: [(Int, Int, NLTag)] = []
    tagger.enumerateTags(in: s.startIndex..<s.endIndex, unit: .word, scheme: .lexicalClass,
                         options: [.omitWhitespace, .omitPunctuation]) { tag, r in
      if let tag {
        spans.append((s.distance(from: s.startIndex, to: r.lowerBound), s.distance(from: s.startIndex, to: r.upperBound), tag))
      }
      return true
    }
    let cs = Array(s)
    return tokens.map { t in
      var first = t.start
      while first < t.end && !cs[first].isLetter && !cs[first].isNumber { first += 1 }
      return spans.first { $0.0 <= first && first < $0.1 }?.2 ?? spans.first { $0.0 < t.end && $0.1 > t.start }?.2
    }
  }
}

// MARK: - Word options (lexical stress and elision)

/// One syllable of a word option before the meter: stress from CMUdict, or a monosyllable whose class decides.
enum SylSpec: Hashable {
  case primary, secondary, unstressed
  case mono            // the whole word is one syllable: class from word lists and the tagger
  case monoContent, monoFunction   // one-syllable readings whose class is already known
  case unknown
}

struct WordOption: Hashable {
  var specs: [SylSpec]
  var cost: Double
  var note: String?
  /// What kind of choice `note` records (elision, CMUdict variant).
  var noteKind: Deviation.Kind = .elision
  /// th' / t' / i' (and the / to by synaloepha): joins the next word's first syllable.
  var proclitic = false
  var reading: String
}

struct WordLex {
  var options: [WordOption]
  var unknown: Bool
  var reading: String
  /// The word used for the function-word lists (stem of an inflected form: canst → can).
  var base: String
  /// In CMUdict, but with no vowel (hmm, shh): shown as ? like an unknown word.
  var noVowel = false
}

/// A reading derived by rule from a word CMUdict has: its stress patterns (first = main), what it was read as.
struct Derived {
  var reading: String
  var base: String
  var stresses: [[Stress]]
  var note: String
  /// The derived word's phones, where the rule builds them (a possessive), so the syncope rules apply (heaven's).
  var prons: [Pronunciation]? = nil
}

enum Lexicon {
  static let sibilantEnds: Set<String> = ["S", "Z", "SH", "ZH", "CH", "JH"]
  static let vowelLetters: Set<Character> = ["a", "e", "i", "o", "u"]

  /// Stresses → syllable specs. A word with two primary stresses (foregone, CMUdict 1 1) gets two flexible stresses;
  /// a word with no primary takes its first secondary as primary. `keepPrimary`: a polysyllable read in one
  /// syllable (heaven as heav'n) keeps its stress (convention 2) instead of becoming a free monosyllable.
  static func specs(_ st: [Stress], keepPrimary: Bool = false) -> [SylSpec] {
    if st.count == 1 { return keepPrimary && st[0] != .unstressed ? [.primary] : [.mono] }
    let ones = st.filter { $0 == .primary }.count
    let promote = ones == 0 ? st.firstIndex(of: .secondary) : nil
    return st.enumerated().map { i, s in
      switch s {
      case .primary: return ones > 1 ? .secondary : .primary
      case .secondary: return i == promote ? .primary : .secondary
      case .unstressed: return .unstressed
      }
    }
  }

  struct Syncope { let stresses: [Stress]; let cost: Double; let note: String; let keepPrimary: Bool }

  /// Optional shorter readings the meter may use (convention 5), from the phones.
  static func syncopes(_ p: Pronunciation, word: String) -> [Syncope] {
    let ph = p.phones
    var out: [Syncope] = []
    func without(_ k: Int) -> [Stress] {
      var st: [Stress] = []
      for (i, x) in ph.enumerated() where i != k { if let s = x.stress { st.append(s) } }
      return st
    }
    let vowels = ph.indices.filter { ph[$0].isVowel }
    guard vowels.count >= 2 else { return [] }
    let n1 = vowels.count - 1
    let sylls = "\(n1) syllable\(n1 == 1 ? "" : "s")"
    for (n, i) in vowels.enumerated() {
      let v = ph[i]
      let next = i + 1 < ph.count ? ph[i + 1] : nil
      // fire, desire, hour, power, flower: stressed vowel straight into ER0 → one syllable (felt as one: fire, our).
      if v.stress != .unstressed, let nx = next, nx.base == "ER", nx.stress == .unstressed {
        out.append(Syncope(stresses: without(i + 1), cost: 0.15, note: "\(word): \(sylls) (vowel + r merged)", keepPrimary: false))
      }
      // every, glittering, memory, dangerous: ER0 straight into an unstressed vowel → the ER0 is not a syllable.
      if v.base == "ER", v.stress == .unstressed, let nx = next, nx.isVowel, nx.stress == .unstressed {
        out.append(Syncope(stresses: without(i), cost: 0.3, note: "\(word): \(sylls) (syncope)", keepPrimary: true))
      }
      // glorious, various, envious, radiant: IY0 / IH0 gliding into an unstressed vowel.
      if (v.base == "IY" || v.base == "IH"), v.stress == .unstressed, n > 0, let nx = next, nx.isVowel, nx.stress == .unstressed {
        out.append(Syncope(stresses: without(i), cost: 0.35, note: "\(word): \(sylls) (glide)", keepPrimary: true))
      }
      // being, doing, dying: stressed vowel straight into -ing.
      if v.stress != .unstressed, let nx = next, nx.base == "IH", nx.stress == .unstressed, i + 2 == ph.count - 1, ph[i + 2].base == "NG" {
        out.append(Syncope(stresses: without(i + 1), cost: 0.5, note: "\(word): \(sylls) (-ing merged)", keepPrimary: false))
      }
    }
    // heaven, even, given, seven: unstressed vowel + N after V, at the end of the word or before an inflection
    // (heavens, heaven's, heavenly, heavenward).
    if let nk = ph.indices.last(where: { ph[$0].base == "N" }), nk >= 2, ph[nk - 1].isVowel, ph[nk - 1].stress == .unstressed,
       ph[nk - 2].base == "V", enInflections.contains(ph[(nk + 1)...].map(\.symbol)) {
      out.append(Syncope(stresses: without(nk - 1), cost: 0.3, note: "\(word): \(sylls) (syncope of -en)", keepPrimary: true))
    }
    return out
  }
  /// What may follow the -en of heaven for its syncope: nothing, -s / 's / -ed, -ly, -ward(s).
  static let enInflections: Set<[String]> = [[], ["Z"], ["S"], ["D"], ["L", "IY0"], ["W", "ER0", "D"], ["W", "ER0", "D", "Z"]]

  /// Letter names, to recognise CMUdict's spelled-out readings (us(2) Y UW2 EH1 S = "U.S.", am(2) = "A.M.").
  static let letterNames: [Character: [String]] = [
    "a": ["EY"], "b": ["B", "IY"], "c": ["S", "IY"], "d": ["D", "IY"], "e": ["IY"], "f": ["EH", "F"], "g": ["JH", "IY"],
    "h": ["EY", "CH"], "i": ["AY"], "j": ["JH", "EY"], "k": ["K", "EY"], "l": ["EH", "L"], "m": ["EH", "M"], "n": ["EH", "N"],
    "o": ["OW"], "p": ["P", "IY"], "q": ["K", "Y", "UW"], "r": ["AA", "R"], "s": ["EH", "S"], "t": ["T", "IY"],
    "u": ["Y", "UW"], "v": ["V", "IY"], "w": ["D", "AH", "B", "AH", "L", "Y", "UW"], "x": ["EH", "K", "S"],
    "y": ["W", "AY"], "z": ["Z", "IY"],
  ]
  /// Is `p` the word spelled out letter by letter (an initialism's reading, not a way of saying the word)?
  static func spelledOut(_ p: Pronunciation, word: String) -> Bool {
    let letters = Array(word.lowercased().filter(\.isLetter))
    guard letters.count >= 2 else { return false }
    var want: [String] = []
    for c in letters { guard let n = letterNames[c] else { return false }; want += n }
    return p.phones.map(\.base) == want
  }

  /// `p` with phones added at the end (a possessive's Z), for the syncope rules.
  static func appending(_ p: Pronunciation, _ symbols: String) -> Pronunciation {
    Pronunciation(codes: p.codes + (Pronunciation(symbols)?.codes ?? [])) ?? p
  }

  /// Options from CMUdict's pronunciations of `w` (all variants, plus syncopes and a sounded -ed).
  static func fromDictionary(_ w: String, prons: [Pronunciation], reading: String,
                             spelledSounded: Bool, settings s: ScanSettings) -> [WordOption] {
    var out: [WordOption] = []
    let lower = w.lowercased()
    for (k, p) in prons.enumerated() {
      let base = k == 0 ? 0 : s.variantPronunciation
      let st = p.stresses
      if st.isEmpty { continue }
      // A spelled-out variant (us as "U.S.", am as "A.M.") is another word's reading, never a metrical option.
      if k > 0 && spelledOut(p, word: w) { continue }
      out.append(WordOption(specs: specs(st), cost: base, note: k == 0 ? nil : "\(reading): CMUdict variant \(p)",
                            noteKind: .variant, reading: reading))
      for sy in syncopes(p, word: reading) where !sy.stresses.isEmpty {
        out.append(WordOption(specs: specs(sy.stresses, keepPrimary: sy.keepPrimary), cost: base + sy.cost,
                              note: "elision: " + sy.note, reading: reading))
      }
      // A silent -ed may be sounded where the meter needs it (convention 5): cost; required when spelled -èd.
      let ph = p.phones
      if lower.hasSuffix("ed"), ph.count >= 2, let last = ph.last, last.base == "D" || last.base == "T",
         !ph[ph.count - 2].isVowel, !["T", "D"].contains(ph[ph.count - 2].base) {
        out.append(WordOption(specs: specs(st + [.unstressed]), cost: spelledSounded ? base : base + s.sedSounded,
                              note: "-ed sounded: \(reading)", reading: reading))
      }
    }
    if spelledSounded {
      // -èd: only readings that sound it (one more syllable than the shortest reading).
      let minCount = out.map(\.specs.count).min() ?? 0
      let sounded = out.filter { $0.specs.count > minCount }
      if !sounded.isEmpty { out = sounded.map { var o = $0; o.cost = max(0, o.cost - s.sedSounded); return o } }
    }
    return dedupe(out)
  }

  static func dedupe(_ os: [WordOption]) -> [WordOption] {
    var best: [[SylSpec]: WordOption] = [:]
    var order: [[SylSpec]] = []
    for o in os {
      if let b = best[o.specs] { if o.cost < b.cost { best[o.specs] = o } } else { best[o.specs] = o; order.append(o.specs) }
    }
    return order.map { best[$0]! }
  }

  /// Stem candidates for an inflected or elided form: as is, + e, y for i, a doubled consonant undoubled.
  static func stems(_ s: String) -> [String] {
    guard !s.isEmpty else { return [] }
    var out = [s, s + "e"]
    if s.hasSuffix("i") { out.append(String(s.dropLast()) + "y") }
    let cs = Array(s)
    if cs.count >= 3, cs[cs.count - 1] == cs[cs.count - 2], !vowelLetters.contains(cs[cs.count - 1]) { out.append(String(cs.dropLast())) }
    return out
  }

  /// Elided spellings of function words that no rule below reaches.
  static let elidedForms: [String: (reading: String, spec: SylSpec)] = [
    "thro'": ("through", .monoFunction), "thro": ("through", .monoFunction), "thro’": ("through", .monoFunction),
    "tho'": ("though", .monoFunction), "tho": ("though", .monoFunction), "o'": ("of", .monoFunction),
  ]

  /// Every analysis of one token. Never guesses stress: rules only derive a word from one CMUdict has.
  static func analyse(_ token: String, _ d: PronouncingDictionary, _ s: ScanSettings) -> WordLex {
    let w = PronouncingDictionary.normalize(token)
    // Proclitics: th' / t' / i' join the next word's first syllable when it starts with a vowel.
    if ["th'", "t'", "i'"].contains(w) {
      let reading = w == "th'" ? "the" : (w == "t'" ? "to" : "in")
      return WordLex(options: [
        WordOption(specs: [.monoFunction], cost: 0, note: "elision: \(w) joins the next word", proclitic: true, reading: reading),
        WordOption(specs: [.monoFunction], cost: s.procliticUnmerged, note: "\(w) read as its own syllable", reading: reading),
      ], unknown: false, reading: reading, base: w)
    }
    if let e = elidedForms[w] {
      return WordLex(options: [WordOption(specs: [e.spec], cost: 0, note: "elision: \(w) = \(e.reading)", reading: e.reading)],
                     unknown: false, reading: e.reading, base: e.reading)
    }
    let spelledSounded = token.lowercased().hasSuffix("èd")
    if let ps = d.pronunciations(of: token) {
      let reading = d.lookup(token)?.word ?? w
      let opts = fromDictionary(token, prons: ps, reading: reading, spelledSounded: spelledSounded, settings: s)
      // CMUdict has a few words with no vowel (hmm, shh): no syllable to stress, so shown as ? and flagged.
      if opts.isEmpty {
        return WordLex(options: [WordOption(specs: [.unknown], cost: 0, reading: reading)], unknown: true, reading: reading,
                       base: reading, noVowel: true)
      }
      return WordLex(options: opts, unknown: false, reading: reading, base: reading)
    }
    // -èd (convention 5: a sounded -ed): CMUdict's -ed form with the -ed sounded, or the stem plus a syllable.
    // (The dictionary lookup above finds only a variant that already sounds it, as learnèd → learned(2).)
    if spelledSounded, w.count > 3 {
      let stem = String(w.dropLast(2))
      let form = stem + "ed"
      if let ps = d.pronunciations(of: form) {
        let opts = fromDictionary(form, prons: ps, reading: form, spelledSounded: true, settings: s)
        if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: form, base: form) }
      }
      for c in stems(stem) where c.count >= 2 {
        guard let ps = d.pronunciations(of: c) else { continue }
        let opts = ps.enumerated().filter { !$0.element.stresses.isEmpty }.map { k, p in
          WordOption(specs: specs(p.stresses + [.unstressed]), cost: k == 0 ? 0 : s.variantPronunciation,
                     note: "-ed sounded: \(c) + -èd", reading: c + "ed")
        }
        if !opts.isEmpty { return WordLex(options: dedupe(opts), unknown: false, reading: c + "ed", base: c + "ed") }
      }
    }
    // A trailing apostrophe CMUdict doesn't know: an' = and, wi' = with, a dropped g (mornin' = morning), or else a
    // closing quotation mark the tokenizer couldn't tell from an elision (vain’ at the end of a quotation).
    if w.count >= 3, w.hasSuffix("'"), !w.dropLast().contains("'") {
      let bare = String(w.dropLast())
      if let full = ["an": "and", "wi": "with"][bare] {
        return WordLex(options: [WordOption(specs: [.monoFunction], cost: 0, note: "elision: \(w) = \(full)", reading: full)],
                       unknown: false, reading: full, base: full)
      }
      if bare.count >= 4, bare.hasSuffix("in"), let ps = d.pronunciations(of: bare + "g") {
        let opts = fromDictionary(bare + "g", prons: ps, reading: bare + "g", spelledSounded: false, settings: s)
          .map { o -> WordOption in
            var o = o
            if o.note == nil { o.noteKind = .elision }
            o.note = ["elision: \(w) = \(bare)g", o.note].compactMap { $0 }.joined(separator: "; ")
            return o
          }
        if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: bare + "g", base: bare + "g") }
      }
      let lex = analyse(bare, d, s)
      if !lex.unknown { return lex }
    }
    // Hyphenated compound: the joined spelling if CMUdict has it (death-bed → deathbed), else each part.
    if w.contains("-") {
      let joined = w.replacingOccurrences(of: "-", with: "")
      if let ps = d.pronunciations(of: joined) {
        let opts = fromDictionary(joined, prons: ps, reading: joined, spelledSounded: spelledSounded, settings: s)
        if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: joined, base: joined) }
      }
      if let lex = compound(w, d, s) { return lex }
    }
    if let r = derive(w, d, depth: 2) {
      var opts: [WordOption]
      if let ps = r.prons, !ps.isEmpty {
        // Phones built by the rule: the dictionary's options, syncopes included (heaven's as one syllable).
        opts = fromDictionary(w, prons: ps, reading: r.reading, spelledSounded: false, settings: s).map { o in
          var o = o
          if o.note == nil { o.noteKind = .elision }   // the rule's own note, labelled as the rule always was
          o.note = [r.note, o.note].compactMap { $0 }.joined(separator: "; ")
          return o
        }
      } else {
        opts = dedupe(r.stresses.enumerated().filter { !$0.element.isEmpty }.flatMap { k, st -> [WordOption] in
          let base = k == 0 ? 0 : s.variantPronunciation
          return [WordOption(specs: specs(st), cost: base, note: r.note, reading: r.reading)]
        })
      }
      if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: r.reading, base: r.base) }
    }
    // Unknown: '?' per estimated syllable; the count may move by one where the meter needs it.
    let n = max(1, d.syllables(token).count ?? 1)
    var opts = [WordOption(specs: Array(repeating: .unknown, count: n), cost: 0, reading: w)]
    opts.append(WordOption(specs: Array(repeating: .unknown, count: n + 1), cost: s.unknownCountOffByOne, reading: w))
    if n > 1 { opts.append(WordOption(specs: Array(repeating: .unknown, count: n - 1), cost: s.unknownCountOffByOne, reading: w)) }
    return WordLex(options: opts, unknown: true, reading: w, base: w)
  }

  /// A hyphenated compound CMUdict doesn't have joined: each part analysed, with compound stress. Usually the first
  /// part carries the main stress and later parts a secondary one (DEATH-bed, LAMP-light, WA-ter-cour-ses); the
  /// reverse (snow-WHITE) is allowed at a small cost. Nil if any part is unknown (the whole word is then unknown).
  static func compound(_ w: String, _ d: PronouncingDictionary, _ s: ScanSettings) -> WordLex? {
    let parts = w.split(separator: "-").map(String.init).filter { !$0.isEmpty }
    guard parts.count >= 2 else { return nil }
    let lexes = parts.map { analyse($0, d, s) }
    guard !lexes.contains(where: \.unknown) else { return nil }
    // A part's stresses as primary / secondary / unstressed (a monosyllable counts as stressed).
    func level(_ o: WordOption) -> [SylSpec] {
      o.specs.map { sp in
        switch sp {
        case .mono, .monoContent: return .primary
        case .monoFunction: return .unstressed
        default: return sp
        }
      }
    }
    var combos: [WordOption] = [WordOption(specs: [], cost: 0, note: nil, reading: "")]
    var firstPicks: [[WordOption]] = []
    for lx in lexes { firstPicks.append(Array(lx.options.filter { !$0.proclitic }.prefix(3))) }
    // Enumerate part options (each part's few cheapest), recording where each part's syllables land.
    var combosRanges: [[Range<Int>]] = [[]]
    for (pi, opts) in firstPicks.enumerated() {
      var next: [WordOption] = [], nextRanges: [[Range<Int>]] = []
      for (c, r) in zip(combos, combosRanges) {
        for o in opts {
          let note = [c.note, o.note].compactMap { $0 }.joined(separator: "; ")
          let sp = level(o)
          next.append(WordOption(specs: c.specs + sp, cost: c.cost + o.cost, note: note.isEmpty ? nil : note,
                                 reading: c.reading + (pi > 0 ? "-" : "") + lexes[pi].reading))
          nextRanges.append(r + [c.specs.count..<(c.specs.count + sp.count)])
        }
      }
      let order = next.indices.sorted { next[$0].cost < next[$1].cost }.prefix(8)
      combos = order.map { next[$0] }; combosRanges = order.map { nextRanges[$0] }
    }
    var out: [WordOption] = []
    for (c, ranges) in zip(combos, combosRanges) {
      // Main stress on the first part: later parts' primaries become secondary.
      var first = c.specs
      for r in ranges.dropFirst() { for k in r where first[k] == .primary { first[k] = .secondary } }
      out.append(WordOption(specs: first, cost: c.cost, note: c.note, reading: c.reading))
      // Main stress on the last part instead.
      var last = c.specs
      for r in ranges.dropLast() { for k in r where last[k] == .primary { last[k] = .secondary } }
      if last != first {
        out.append(WordOption(specs: last, cost: c.cost + s.compoundLaterStress,
                              note: [c.note, "\(c.reading): stress on the last part"].compactMap { $0 }.joined(separator: "; "),
                              reading: c.reading))
      }
    }
    let reading = lexes.map(\.reading).joined(separator: "-")
    return WordLex(options: dedupe(out), unknown: false, reading: reading, base: reading)
  }

  /// Derivations from a CMUdict word, for a word CMUdict doesn't have: elided forms (o'er, heav'n, 'gainst, dismay'd,
  /// know'st), archaic -t past tenses (dropt), possessives, where/there/here compounds (whereon), unstressed
  /// prefixes (beweep, unbent), -man compounds (herdsman) and inflections (canst, viewest, goeth, Henries, tempter,
  /// stringlessly: suffixes stack up to `depth` deep). Nil if nothing applies.
  static func derive(_ w: String, _ d: PronouncingDictionary, depth: Int) -> Derived? {
    func lookup(_ c: String) -> (String, [[Stress]], String?)? {
      if let p = d.pronunciations(of: c) { return (c, p.map(\.stresses), nil) }
      if depth > 0, let r = derive(c, d, depth: depth - 1) { return (r.reading, r.stresses, r.note) }
      return nil
    }
    func firstKnown(_ cands: [String]) -> (String, [[Stress]], String?)? {
      for c in cands where c.count >= 2 { if let k = lookup(c) { return k } }
      return nil
    }
    func dictOnly(_ cands: [String]) -> (String, [Pronunciation])? {
      for c in cands { if let p = d.pronunciations(of: c) { return (c, p) } }
      return nil
    }
    func chain(_ inner: String?, _ outer: String) -> String { inner.map { "\($0); \(outer)" } ?? outer }
    let cs = Array(w)

    // Possessive 's: the stem, plus a syllable after a sibilant (horse's).
    if w.hasSuffix("'s"), w.count > 2 {
      let stem = String(w.dropLast(2))
      if let ps = d.pronunciations(of: stem) {
        let sibilant = { (p: Pronunciation) in p.phones.last.map { sibilantEnds.contains($0.base) } ?? false }
        let st = ps.map { sibilant($0) ? $0.stresses + [.unstressed] : $0.stresses }
        let prons = ps.map { appending($0, sibilant($0) ? "AH0 Z" : "Z") }
        return Derived(reading: "\(stem) + 's", base: stem, stresses: st, note: "\(w): \(stem) + 's", prons: prons)
      }
    }
    // -'d: a past tense with the e dropped (dismay'd, turn'd, lov'd, stopp'd): the shortest reading of the -ed form,
    // or the stem's own syllables.
    if w.hasSuffix("'d"), w.count > 2 {
      let stem = String(w.dropLast(2))
      if let (form, ps) = dictOnly([stem + "ed", stem + "d"]) {
        let minN = ps.map(\.syllableCount).min()!
        let short = ps.filter { $0.syllableCount == minN }
        // With its phones, so the form's own syncopes still apply (tir'd = tired, and tired as one syllable).
        return Derived(reading: form, base: form, stresses: short.map(\.stresses),
                       note: "elision: \(w) = \(form), -ed silent", prons: short)
      }
      if let (form, st, _) = firstKnown(stems(stem)) {
        return Derived(reading: form + "'d", base: form, stresses: st, note: "elision: \(w) = \(form) + 'd")
      }
    }
    // -'st (know'st, deem'st, mak'st, could'st): the stem's syllables.
    if w.hasSuffix("'st"), w.count > 3 {
      let stem = String(w.dropLast(3))
      if let (form, st, _) = firstKnown(stems(stem)) {
        return Derived(reading: form + "'st", base: form, stresses: st, note: "\(w): \(form) + 'st")
      }
    }
    // Leading apostrophe ('gainst, 'neath, 'mid, 'scape): the full word less its first syllable.
    if cs.first == "'", cs.count > 2, !cs.dropFirst().contains("'") {
      let rest = String(cs.dropFirst())
      if let (form, ps) = dictOnly(["a" + rest, "be" + rest, "e" + rest]) {
        let st = ps.map(\.stresses).filter { $0.count >= 2 }.map { Array($0.dropFirst()) }
        if !st.isEmpty { return Derived(reading: form, base: w, stresses: st, note: "elision: \(w) = \(form) less its first syllable") }
      }
    }
    // Internal apostrophe (heav'n, o'er, e'er, ev'ry, flow'r, glitt'ring, ta'en, whate'er): a letter or two restored
    // at the apostrophe makes a CMUdict word; the unstressed syllable at the apostrophe is dropped.
    if let ap = cs.firstIndex(of: "'"), ap > 0, ap < cs.count - 1 {
      let before = String(cs[..<ap]), after = String(cs[(ap + 1)...])
      for ins in ["e", "v", "ve", "i", "o", "a", "k", "u", "ou", "ea"] {
        let form = before + ins + after
        guard let ps = d.pronunciations(of: form) else { continue }
        // Which syllable: vowel groups in the spelling before the apostrophe.
        var groups = 0, inV = false
        for c in before { let v = vowelLetters.contains(c) || c == "y"; if v && !inV { groups += 1 }; inV = v }
        var st: [[Stress]] = []
        for p in ps {
          var x = p.stresses
          guard x.count >= 2 else { continue }
          var k = min(groups, x.count - 1)
          if x[k] != .unstressed {
            let cands = x.indices.filter { x[$0] == .unstressed }
            guard let near = cands.min(by: { abs($0 - k) < abs($1 - k) }) else { continue }
            k = near
          }
          x.remove(at: k)
          st.append(x)
        }
        if !st.isEmpty { return Derived(reading: form, base: w, stresses: st, note: "elision: \(w) = \(form) less one syllable") }
      }
    }
    let plain = w.replacingOccurrences(of: "'", with: "")
    // Archaic -t past tense (dropt, stept, kist, curst, blest, gusht): the -ed form, -ed silent.
    if plain.hasSuffix("t"), plain.count >= 4, !plain.hasSuffix("ght") {
      let stem = String(plain.dropLast())
      var cands = [stem + "ed"]
      if let l = stem.last, !vowelLetters.contains(l) { cands.append(stem + String(l) + "ed") }
      if let (form, ps) = dictOnly(cands) {
        let minN = ps.map(\.syllableCount).min()!
        return Derived(reading: form, base: form, stresses: ps.filter { $0.syllableCount == minN }.map(\.stresses),
                       note: "\(w) = \(form) (archaic -t past)")
      }
    }
    // where/there/here + a preposition (whereon, thereof, hereafter): stress on the preposition.
    for head in ["where", "there", "here"] where plain.hasPrefix(head) && plain.count > head.count + 1 {
      let rest = String(plain.dropFirst(head.count))
      guard ["on", "in", "of", "to", "at", "by", "with", "upon", "unto", "under", "from", "fore", "after", "out", "withal", "into"].contains(rest),
            let rp = d.pronunciations(of: rest) else { continue }
      let st = rp.map { p -> [Stress] in
        let r = p.stresses.count == 1 ? [Stress.primary] : p.stresses
        return [.secondary] + r
      }
      return Derived(reading: "\(head) + \(rest)", base: plain, stresses: st, note: "\(w): \(head) + \(rest)")
    }
    // Unstressed prefix + a CMUdict word (beweep, unbent, aweary, enwrapped).
    for pre in ["be", "un", "en", "em", "dis", "mis", "a"] where plain.hasPrefix(pre) {
      let rest = String(plain.dropFirst(pre.count))
      guard rest.count >= (pre == "a" ? 4 : 3), let first = rest.first, pre != "a" || !vowelLetters.contains(first),
            let rp = d.pronunciations(of: rest) else { continue }
      let st = rp.map { [Stress.unstressed] + ($0.stresses.count == 1 ? [Stress.primary] : $0.stresses) }
      return Derived(reading: "\(pre)- + \(rest)", base: rest, stresses: st, note: "\(w): \(pre)- + \(rest)")
    }
    // -man / -men compounds of a CMUdict word (herdsman, boatmen): the word plus an unstressed syllable.
    for suf in ["man", "men"] where plain.hasSuffix(suf) && plain.count >= suf.count + 3 {
      let stem = String(plain.dropLast(suf.count))
      if let rp = d.pronunciations(of: stem) {
        return Derived(reading: "\(stem) + \(suf)", base: plain, stresses: rp.map { $0.stresses + [.unstressed] }, note: "\(w): \(stem) + \(suf)")
      }
    }
    // Archaic and regular inflections. Each adds an unstressed syllable or none.
    func inflect(_ suffix: String, extra: Bool, minStem: Int = 2) -> Derived? {
      guard plain.hasSuffix(suffix), plain.count - suffix.count >= minStem else { return nil }
      let stem = String(plain.dropLast(suffix.count))
      guard let (form, st, inner) = firstKnown(stems(stem)) else { return nil }
      return Derived(reading: "\(form) + -\(suffix)", base: form, stresses: st.map { extra ? $0 + [.unstressed] : $0 },
                     note: chain(inner, "\(w): \(form) + -\(suffix)"))
    }
    if let l = inflect("eth", extra: true) ?? inflect("est", extra: true) { return l }
    if plain.hasSuffix("st"), let l = inflect("st", extra: false, minStem: 2) { return l }   // canst, couldst, didst, wast
    if plain.hasSuffix("ies"), plain.count > 4, let (form, st, inner) = firstKnown([String(plain.dropLast(3)) + "y"]) {
      return Derived(reading: "\(form) + -s", base: form, stresses: st, note: chain(inner, "\(w): \(form) + -s"))
    }
    if plain.hasSuffix("es"), plain.count > 4 {
      let stem = String(plain.dropLast(2))
      if let ps = d.pronunciations(of: stem) {
        let st = ps.map { p in (p.phones.last.map { sibilantEnds.contains($0.base) } ?? false) ? p.stresses + [.unstressed] : p.stresses }
        return Derived(reading: "\(stem) + -es", base: stem, stresses: st, note: "\(w): \(stem) + -es")
      }
    }
    if plain.hasSuffix("s"), !plain.hasSuffix("ss"), let l = inflect("s", extra: false, minStem: 3) { return l }
    if plain.hasSuffix("ed"), plain.count > 4 {
      let stem = String(plain.dropLast(2))
      if let (form, ps) = dictOnly(stems(stem)) {
        let st = ps.map { p in (p.phones.last.map { $0.base == "T" || $0.base == "D" } ?? false) ? p.stresses + [.unstressed] : p.stresses }
        return Derived(reading: "\(form) + -ed", base: form, stresses: st, note: "\(w): \(form) + -ed")
      }
    }
    return inflect("ing", extra: true, minStem: 2) ?? inflect("ly", extra: true, minStem: 3)
      ?? inflect("ness", extra: true, minStem: 3) ?? inflect("less", extra: true, minStem: 3)
      ?? inflect("er", extra: true, minStem: 3) ?? inflect("ers", extra: true, minStem: 3)
  }
}

// MARK: - The scanner

/// Scans lines of verse. Immutable after init, so one instance can serve many threads. (Not "Scanner": Foundation
/// has one, and code that imports both would need to qualify every use.)
public final class MeterScanner: Sendable {
  public let dictionary: PronouncingDictionary
  public let settings: ScanSettings

  public init(dictionary: PronouncingDictionary, settings: ScanSettings = .standard) {
    self.dictionary = dictionary
    self.settings = settings
  }

  // MARK: Line analysis (meter-independent)

  struct Analysed {
    let line: String
    let tokens: [ScanToken]
    let lexes: [WordLex]
    let function: [Bool]
    /// Tagged as a verb (a content monosyllable verb yields to a noun next to it; see `sylCost`).
    let verb: [Bool]
    /// CMUdict lists both stress patterns of this two-syllable word (INcrease / inCREASE): its other pattern is an
    /// option of its own, so its primary is never a soft stress that yields to the other syllable.
    let paired: [Bool]
    /// For each word: its options with `.mono` resolved to a strong or weak monosyllable.
    let options: [[(specs: [SyllableKind], opt: WordOption)]]
  }

  /// Two-syllable noun / verb stress pairs (INcense / inCENSE, REcord / reCORD): when CMUdict has both patterns,
  /// the tagger's class picks the cheap one (noun or adjective: first syllable; verb: second). Otherwise unchanged.
  static func isStressPair(_ os: [WordOption]) -> Bool {
    os.contains(where: stressInitial) && os.contains(where: stressFinal)
  }
  static func stressInitial(_ o: WordOption) -> Bool { o.specs.count == 2 && o.specs[0] == .primary && !o.proclitic }
  static func stressFinal(_ o: WordOption) -> Bool {
    o.specs.count == 2 && o.specs[1] == .primary && o.specs[0] != .primary && !o.proclitic
  }

  static func stressPair(_ os: [WordOption], word: String, tag: NLTag?, cost: Double) -> [WordOption] {
    guard let tag, tag == .noun || tag == .adjective || tag == .verb, word != "cannot" else { return os }
    guard let a = os.firstIndex(where: stressInitial), let b = os.firstIndex(where: stressFinal) else { return os }
    let (want, other) = tag == .verb ? (b, a) : (a, b)
    guard os[want].cost > os[other].cost else { return os }
    var out = os
    let low = os[other].cost
    out[want].cost = low
    out[want].note = "\(word): \(tag == .verb ? "verb" : "noun") stress (\(tag == .verb ? "second" : "first") syllable)"
    out[want].noteKind = .variant
    out[other].cost = low + cost
    out[other].note = "\(word): \(tag == .verb ? "noun" : "verb") stress, against the tagger's \(tag == .verb ? "verb" : "noun")"
    out[other].noteKind = .variant
    return out
  }

  func analyse(_ line: String) -> Analysed {
    let straight = ScanText.straighten(line)
    let tokens = ScanText.tokenize(line)
    let lexes = tokens.map { Lexicon.analyse($0.text, dictionary, settings) }
    let tags = tokens.isEmpty ? [] : WordClasses.tags(straight, tokens: tokens)
    let norm = lexes.map(\.base)
    let raw = tokens.map(\.text)
    let fn = tokens.indices.map { WordClasses.isFunction($0, words: norm, raw: raw, tags: tags, phraseStart: tokens[$0].breakBefore) }
    var options: [[(specs: [SyllableKind], opt: WordOption)]] = []
    for (i, lx) in lexes.enumerated() {
      var os = MeterScanner.stressPair(lx.options, word: norm[i], tag: tags[i], cost: settings.stressPairAgainstTag)
      // Synaloepha: the / to before a word of 2+ syllables starting with a vowel letter (optional, costed).
      if (norm[i] == "the" || norm[i] == "to"), i + 1 < tokens.count, startsWithVowel(tokens[i + 1].text),
         lexes[i + 1].options.contains(where: { $0.specs.count >= 2 && !$0.specs.contains(.unknown) }) {
        os.append(WordOption(specs: [.monoFunction], cost: settings.synaloepha,
                             note: "synaloepha: \(norm[i]) + \(tokens[i + 1].text.lowercased())", proclitic: true, reading: norm[i]))
      }
      options.append(os.map { o in
        (o.specs.map { sp -> SyllableKind in
          switch sp {
          case .primary: .primary
          case .secondary: .secondary
          case .unstressed: .unstressed
          case .mono: fn[i] ? .weakMonosyllable : .strongMonosyllable
          case .monoContent: .strongMonosyllable
          case .monoFunction: .weakMonosyllable
          case .unknown: .unknown
          }
        }, o)
      })
    }
    let verb = tokens.indices.map { !fn[$0] && tags[$0] == .verb }
    let paired = lexes.map { MeterScanner.isStressPair($0.options) }
    return Analysed(line: line, tokens: tokens, lexes: lexes, function: fn, verb: verb, paired: paired, options: options)
  }

  func startsWithVowel(_ w: String) -> Bool {
    guard let c = w.lowercased().first(where: { $0.isLetter }) else { return false }
    let folded = String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US"))
    return folded.first.map { Lexicon.vowelLetters.contains($0) } ?? false
  }

  // MARK: The template automaton

  /// State: foot count so far and phase within the foot (see `steps`).
  struct AState: Hashable { var foot: Int; var phase: Int }
  struct Step { let to: AState; let beat: Bool; let cost: Double; let label: (Deviation.Kind, String)? }

  /// The template as a small automaton, one syllable per step. Phases:
  /// iambic 0 start, 1 one off-beat, 2 after a beat, 3 two off-beats · trochaic 0 start, 1 anacrusis, 2 after a beat,
  /// 3 one off-beat, 4 two · anapestic 0 start, 1 one off-beat, 2 two, 3 after a beat · dactylic 0 start,
  /// 1–2 anacrusis, 3 after a beat, 4 one off-beat, 5 two.
  func steps(_ f: MeterFamily, _ a: AState) -> [Step] {
    let s = settings, n = a.foot
    func st(_ foot: Int, _ phase: Int, _ beat: Bool, _ c: Double = 0, _ l: (Deviation.Kind, String)? = nil) -> Step {
      Step(to: AState(foot: foot, phase: phase), beat: beat, cost: c, label: l)
    }
    switch f {
    case .iambic:
      switch a.phase {
      case 0: return [st(0, 1, false), st(1, 2, true, s.iambicHeadless, (.headless, "headless line (no off-beat before the first beat)"))]
      case 1: return [st(n, 3, false), st(n + 1, 2, true)]
      case 3: return [st(n + 1, 2, true, s.iambicAnapest, (.substitution, "anapestic substitution at foot \(n + 1)"))]
      default: return [st(n, 1, false)]
      }
    case .trochaic:
      switch a.phase {
      case 0: return [st(1, 2, true), st(0, 1, false, s.trochaicAnacrusis, (.anacrusis, "anacrusis (extra off-beat before the first beat)"))]
      case 1: return [st(1, 2, true)]
      case 2: return [st(n, 3, false), st(n + 1, 2, true, s.monosyllabicFoot, (.substitution, "foot \(n) has no off-beat"))]
      case 3: return [st(n + 1, 2, true), st(n, 4, false)]
      default: return [st(n + 1, 2, true, s.trochaicDactyl, (.substitution, "dactylic substitution at foot \(n)"))]
      }
    case .anapestic:
      switch a.phase {
      case 0: return [st(0, 1, false), st(1, 3, true, s.anapestNoOffBeat, (.headless, "first foot has no off-beat"))]
      case 1: return [st(n, 2, false), st(n + 1, 3, true, n == 0 ? s.anapestFirstIamb : s.anapestIamb,
                                            (.substitution, n == 0 ? "iamb in foot 1" : "iamb at foot \(n + 1)"))]
      case 2: return [st(n + 1, 3, true)]
      default: return [st(n, 1, false)]
      }
    case .dactylic:
      switch a.phase {
      case 0: return [st(1, 3, true), st(0, 1, false, s.dactylAnacrusis, (.anacrusis, "anacrusis (off-beat before the first beat)"))]
      case 1: return [st(1, 3, true), st(0, 2, false, s.dactylAnacrusis2 - s.dactylAnacrusis)]
      case 2: return [st(1, 3, true)]
      case 3: return [st(n, 4, false), st(n + 1, 3, true, s.monosyllabicFoot, (.substitution, "foot \(n) has one syllable"))]
      case 4: return [st(n, 5, false), st(n + 1, 3, true, s.dactylTrochee, (.substitution, "trochee at foot \(n)"))]
      default: return [st(n + 1, 3, true)]
      }
    }
  }

  /// A line may end in this state: extra cost and label (feminine ending, catalexis …), or nil if it can't.
  func finish(_ f: MeterFamily, _ a: AState) -> (Double, (Deviation.Kind, String)?)? {
    let s = settings
    guard a.foot >= 1 else { return nil }
    switch f {
    case .iambic:
      switch a.phase {
      case 2: return (0, nil)
      case 1: return (s.feminine, (.feminineEnding, "feminine ending"))
      case 3: return (s.doubleFeminine, (.feminineEnding, "double feminine ending"))
      default: return nil
      }
    case .trochaic:
      switch a.phase {
      case 3: return (0, nil)
      case 2: return (s.trochaicCatalexis, (.catalexis, "catalectic (last foot one syllable)"))
      case 4: return (s.trochaicExtraEnd, (.feminineEnding, "extra off-beat at the end"))
      default: return nil
      }
    case .anapestic:
      switch a.phase {
      case 3: return (0, nil)
      case 1: return (s.anapestFeminine, (.feminineEnding, "feminine ending"))
      case 2: return (s.anapestDoubleFeminine, (.feminineEnding, "double feminine ending"))
      default: return nil
      }
    case .dactylic:
      switch a.phase {
      case 5: return (0, nil)
      case 4: return (s.dactylLastTrochee, (.catalexis, "last foot a trochee"))
      case 3: return (s.dactylCatalexis, (.catalexis, "catalectic (last foot one syllable)"))
      default: return nil
      }
    }
  }

  static let maxFeet = 10

  // MARK: Syllable costs (the K&H-style constraints)

  enum Ctx: Int { case none = 0, weak, strong, other }
  static func ctx(_ k: SyllableKind) -> Ctx {
    switch k {
    case .unstressed, .weakMonosyllable: .weak
    case .primary, .secondary, .strongMonosyllable: .strong
    case .unknown: .other
    }
  }

  /// Cost of syllable `k` in a beat / off-beat position, given its neighbours in the same phrase. `soft`: a stress
  /// that yields easily. For a primary, a stressed neighbour inside its own word (some-time, al-most), so either may
  /// take the beat; for a content monosyllable, a verb (in phrasal stress a verb yields to a noun or adjective next
  /// to it: "down the STREET came the", "LOCKS had they").
  /// `double`: the off-beat is one of two in a row (anapest, dactyl), where a stress is rarer than in a single
  /// off-beat (Attridge's double-offbeat condition): a primary or content monosyllable there costs extra.
  /// `inverted`: an iambic beat right after a phrase-initial stress in the off-beat before it, the second half of an
  /// inversion (MU-sic to HEAR): the inversion is one licensed variation, charged at that stress, so the unstressed
  /// syllable here costs only `inversionBeat`, not the full price of a beat with no stress.
  func sylCost(_ k: SyllableKind, beat: Bool, left: Ctx, right: Ctx, phraseStart: Bool, soft: Bool, double: Bool,
               inverted: Bool = false) -> Double {
    let s = settings
    if beat {
      if inverted && (k == .unstressed || k == .weakMonosyllable) { return s.inversionBeat }
      switch k {
      case .unstressed: return s.unstressedOnBeat + (left == .strong && right == .strong ? s.unstressedOnBeatBetweenStresses : 0)
      case .weakMonosyllable: return (left != .strong && right != .strong) ? s.weakMonoOnBeatBetweenWeak : s.weakMonoOnBeat
      case .unknown: return s.unknownSyllable
      default: return 0
      }
    }
    let extra = double ? s.doubleOffBeatStress : 0
    switch k {
    case .primary:
      if phraseStart { return min(s.primaryOffBeatPhraseStart, soft ? s.primaryOffBeatCompound : .infinity) + extra }
      if soft { return s.primaryOffBeatCompound + extra }
      if left == .weak && right == .weak { return s.primaryOffBeatMaximum + extra }
      if left == .weak && right == .none { return s.primaryOffBeatPhraseEnd + extra }
      return s.primaryOffBeatNextToStress + extra
    case .secondary: return s.secondaryOffBeat
    case .strongMonosyllable:
      if phraseStart { return s.strongMonoOffBeatPhraseStart + extra }
      if left == .weak && right == .weak { return s.strongMonoOffBeatMaximum + extra }
      return (soft ? max(0, s.strongMonoOffBeat - s.verbMonoOffBeatRelief) : s.strongMonoOffBeat) + extra
    case .unknown: return s.unknownSyllable
    default: return 0
    }
  }

  // MARK: The alignment (dynamic program over words, syllable by syllable)

  /// One syllable to place. `soft`: a stress that yields easily (see `sylCost`).
  struct Syl { let kind: SyllableKind; let word: Int; let phraseStart: Bool; let merged: Bool; let soft: Bool }

  /// A word option's syllables (word `word`; `verb`: the word is tagged as a verb).
  func syllables(_ kinds: [SyllableKind], word: Int, phraseStart: Bool, verb: Bool, paired: Bool = false) -> [Syl] {
    func stressed(_ k: SyllableKind) -> Bool { k == .primary || k == .secondary }
    return kinds.enumerated().map { j, k in
      let soft = (k == .primary && !paired && ((j > 0 && stressed(kinds[j - 1])) || (j + 1 < kinds.count && stressed(kinds[j + 1]))))
        || (k == .strongMonosyllable && kinds.count == 1 && verb)
      return Syl(kind: k, word: word, phraseStart: j == 0 && phraseStart, merged: false, soft: soft)
    }
  }

  /// The previous syllable, whose cost is charged once the next one is known. `afterOff`: the syllable before it
  /// was an off-beat. `afterInversion`: the syllable before it was a stress at the start of a phrase, in an off-beat,
  /// in the same phrase as this one (the first half of an inversion).
  struct Prev: Hashable {
    let kind: Int; let beat: Bool; let phraseStart: Bool; let left: Int; let soft: Bool   // kind 6 = none
    var afterOff = false
    var afterInversion = false
  }
  struct Key: Hashable {
    let a: AState; let p: Prev
    /// A fixed order, so that ties between equal-cost alignments break the same way on every run (Swift seeds its
    /// hashing per process, so dictionary order alone would not).
    var rank: Int {
      var r = a.foot * 8 + a.phase
      r = r * 8 + p.kind
      r = r * 2 + (p.beat ? 1 : 0)
      r = r * 2 + (p.phraseStart ? 1 : 0)
      r = r * 4 + p.left
      r = r * 2 + (p.soft ? 1 : 0)
      r = r * 2 + (p.afterOff ? 1 : 0)
      return r * 2 + (p.afterInversion ? 1 : 0)
    }
    static func ordered(_ x: Key, _ y: Key) -> Bool { x.rank < y.rank }
  }
  struct Choice { let word: Int; let option: Int; let mergeOption: Int? }
  /// A template label and the syllable (within one choice) where it happened.
  typealias Mark = (at: Int, kind: Deviation.Kind, text: String)
  struct Entry {
    var cost: Double
    var from: Key?
    var fromLayer: Int
    var choice: Choice?
    var beats: [Bool]
    var labels: [Mark]
  }

  static let kinds: [SyllableKind] = [.primary, .secondary, .unstressed, .strongMonosyllable, .weakMonosyllable, .unknown]
  static func kindIndex(_ k: SyllableKind) -> Int { kinds.firstIndex(of: k)! }

  struct Fit {
    var cost: Double
    var feet: Int
    var syllables: [Syl]
    var beats: [Bool]
    var choices: [Choice]
    var labels: [Mark]   // `at` is a global syllable index here
  }

  /// The syllables of one choice (a word option, or a proclitic merged into the next word's first syllable).
  func choiceSyllables(_ an: Analysed, _ ch: Choice) -> [Syl] {
    let i = ch.word
    if let mi = ch.mergeOption {
      let m = an.options[i + 1][mi]
      let rest = syllables(m.specs, word: i + 1, phraseStart: false, verb: an.verb[i + 1], paired: an.paired[i + 1])
      let head = rest[0]
      return [Syl(kind: head.kind, word: i, phraseStart: an.tokens[i].breakBefore, merged: true, soft: head.soft)]
        + rest.dropFirst()
    }
    return syllables(an.options[i][ch.option].specs, word: i, phraseStart: an.tokens[i].breakBefore, verb: an.verb[i],
                     paired: an.paired[i])
  }

  /// Best fit for each foot count (1…maxFeet) of one family.
  func fits(_ an: Analysed, _ f: MeterFamily) -> [Int: Fit] {
    let n = an.tokens.count
    guard n > 0 else { return [:] }
    var layers = [[Key: Entry]](repeating: [:], count: n + 1)
    let start = Key(a: AState(foot: 0, phase: 0), p: Prev(kind: 6, beat: false, phraseStart: false, left: 0, soft: false))
    layers[0][start] = Entry(cost: 0, from: nil, fromLayer: -1, choice: nil, beats: [], labels: [])

    for i in 0..<n {
      if layers[i].isEmpty { continue }
      // Choices at word i: each option alone, or a proclitic option merged into an option of word i + 1.
      var choices: [(Choice, [Syl], Double, Int)] = []   // choice, syllables, option cost, next layer
      for (oi, o) in an.options[i].enumerated() {
        if o.opt.proclitic {
          guard i + 1 < n, startsWithVowel(an.tokens[i + 1].text) else { continue }
          for (mi, m) in an.options[i + 1].enumerated() where m.specs.count >= 2 && !m.opt.proclitic {
            let ch = Choice(word: i, option: oi, mergeOption: mi)
            choices.append((ch, choiceSyllables(an, ch), o.opt.cost + m.opt.cost, i + 2))
          }
        } else {
          let ch = Choice(word: i, option: oi, mergeOption: nil)
          choices.append((ch, choiceSyllables(an, ch), o.opt.cost, i + 1))
        }
      }
      for (key, entry) in layers[i].sorted(by: { Key.ordered($0.key, $1.key) }) {
        for (choice, syls, oc, next) in choices {
          // Expand the syllables through the automaton.
          var paths: [(AState, Prev, Double, [Bool], [Mark])] = [(key.a, key.p, entry.cost + oc, [], [])]
          for (j, sy) in syls.enumerated() {
            var nextPaths: [(AState, Prev, Double, [Bool], [Mark])] = []
            func add(_ x: (AState, Prev, Double, [Bool], [Mark])) { nextPaths.append(x) }
            for (a, p, c, beats, labels) in paths {
              for stp in steps(f, a) where stp.to.foot <= MeterScanner.maxFeet {
                var cost = c + stp.cost
                let here = MeterScanner.ctx(sy.kind)
                if p.kind != 6 {
                  cost += sylCost(MeterScanner.kinds[p.kind], beat: p.beat, left: Ctx(rawValue: p.left)!,
                                  right: sy.phraseStart ? .none : here, phraseStart: p.phraseStart, soft: p.soft,
                                  double: !p.beat && (p.afterOff || !stp.beat), inverted: f == .iambic && p.afterInversion)
                }
                let left: Ctx = (p.kind == 6 || sy.phraseStart) ? .none : MeterScanner.ctx(MeterScanner.kinds[p.kind])
                let np = Prev(kind: MeterScanner.kindIndex(sy.kind), beat: stp.beat, phraseStart: sy.phraseStart, left: left.rawValue,
                              soft: sy.soft, afterOff: p.kind != 6 && !p.beat,
                              afterInversion: p.kind == 0 && !p.beat && p.phraseStart && !sy.phraseStart)
                add((stp.to, np, cost, beats + [stp.beat], stp.label.map { labels + [(j, $0.0, $0.1)] } ?? labels))
              }
            }
            // Inside a long word the paths multiply: those that reach the same state are merged (the cheapest kept,
            // the first on a tie, as at word boundaries; what follows depends only on the state), so a long word
            // costs linear, not exponential, time. Short words never reach the threshold, and merging there would
            // change nothing but speed.
            if nextPaths.count > 32 {
              var merged: [(AState, Prev, Double, [Bool], [Mark])] = []
              var at: [Key: Int] = [:]
              for x in nextPaths {
                let k = Key(a: x.0, p: x.1)
                if let i = at[k] { if x.2 < merged[i].2 - 1e-9 { merged[i] = x } }
                else { at[k] = merged.count; merged.append(x) }
              }
              nextPaths = merged
            }
            paths = nextPaths
          }
          for (a, p, c, beats, labels) in paths {
            let k = Key(a: a, p: p)
            if let old = layers[next][k], old.cost <= c + 1e-9 { continue }
            layers[next][k] = Entry(cost: c, from: key, fromLayer: i, choice: choice, beats: beats, labels: labels)
          }
        }
      }
    }
    // Finals: charge the last syllable, add the ending's cost, keep the best per foot count.
    var best: [Int: (Double, Key, (Deviation.Kind, String)?)] = [:]
    for (k, e) in layers[n].sorted(by: { Key.ordered($0.key, $1.key) }) {
      guard let (fc, fl) = finish(f, k.a), k.p.kind != 6 else { continue }
      let c = e.cost + fc + sylCost(MeterScanner.kinds[k.p.kind], beat: k.p.beat, left: Ctx(rawValue: k.p.left)!, right: .none,
                                    phraseStart: k.p.phraseStart, soft: k.p.soft, double: false,
                                    inverted: f == .iambic && k.p.afterInversion)   // not at the line end: "fought so well" ends a dactylic dimeter
      if let b = best[k.a.foot], b.0 <= c + 1e-9 { continue }
      best[k.a.foot] = (c, k, fl)
    }
    var out: [Int: Fit] = [:]
    for (feet, (c, key, fl)) in best {
      // Walk back.
      var chain: [Entry] = []
      var layer = n, k: Key? = key
      while let kk = k, layer > 0, let e = layers[layer][kk] {
        chain.append(e)
        k = e.from; layer = e.fromLayer
      }
      chain.reverse()
      var syls: [Syl] = [], beats: [Bool] = [], choices: [Choice] = [], labels: [Mark] = []
      for e in chain {
        guard let ch = e.choice else { continue }
        choices.append(ch)
        let base = syls.count
        syls += choiceSyllables(an, ch)
        beats += e.beats
        labels += e.labels.map { (base + $0.at, $0.kind, $0.text) }
      }
      if let fl {
        let at = fl.1.hasPrefix("double") ? [syls.count - 2, syls.count - 1] : [syls.count - 1]
        for x in at where x >= 0 { labels.append((x, fl.0, fl.1)) }
      }
      out[feet] = Fit(cost: c, feet: feet, syllables: syls, beats: beats, choices: choices, labels: labels)
    }
    return out
  }

  // MARK: Marks (conventions 1–4)

  /// Performance marks for an aligned line: lexical marks, then promotion (function word on a beat between two x)
  /// and demotion (content monosyllable off the beat next to a beat in the same phrase).
  func marks(_ syls: [Syl], beats: [Bool]?) -> (marks: [Character], promoted: [Int], demoted: [Int]) {
    var m: [Character] = syls.indices.map { i in
      switch syls[i].kind {
      case .primary: return "/"
      case .secondary: return (beats?[i] ?? false) ? "/" : "x"
      case .unstressed: return "x"
      case .strongMonosyllable: return "/"
      case .weakMonosyllable: return "x"
      case .unknown: return "?"
      }
    }
    guard let beats else { return (m, [], []) }
    var promoted: [Int] = [], demoted: [Int] = []
    // Demotion first (convention 4): a content monosyllable on an off-beat directly next to a beat position in the
    // same phrase is x. Then promotion (convention 3): a function word on a beat between two x syllables (or the
    // line's edge) is /. In this order the result satisfies both conventions at once.
    for i in syls.indices where syls[i].kind == .strongMonosyllable && !beats[i] {
      let leftBeat = i > 0 && beats[i - 1] && !syls[i].phraseStart
      let rightBeat = i + 1 < syls.count && beats[i + 1] && !syls[i + 1].phraseStart
      if leftBeat || rightBeat { m[i] = "x"; demoted.append(i) }
    }
    for i in syls.indices where syls[i].kind == .weakMonosyllable && beats[i] {
      let l: Character = i > 0 ? m[i - 1] : "x"
      let r: Character = i + 1 < syls.count ? m[i + 1] : "x"
      if l == "x" && r == "x" { m[i] = "/"; promoted.append(i) }
    }
    return (m, promoted, demoted)
  }

  /// Words whose syllables have a secondary stress but no primary: CMUdict gives them two equal primaries (see
  /// `Lexicon.specs`). A merged syllable counts for the word it comes from (the one after the proclitic).
  func equalStressWords(_ syls: [Syl]) -> Set<Int> {
    var primary = Set<Int>(), secondary = Set<Int>()
    for s in syls {
      let w = s.merged ? s.word + 1 : s.word
      if s.kind == .primary { primary.insert(w) } else if s.kind == .secondary { secondary.insert(w) }
    }
    return secondary.subtracting(primary)
  }

  func build(_ an: Analysed, fit: Fit?, meter: Meter?, extra: [Deviation] = []) -> LineScan {
    let syls: [Syl]
    var choices: [Choice]
    if let fit { syls = fit.syllables; choices = fit.choices }
    else {
      // Plain beats: each word's cheapest option (the first on a tie). A proclitic the text marks (th', t', i': free)
      // joins a vowel-initial next word as in a metered scan (convention 5); unmarked synaloepha never applies here.
      choices = []
      var s: [Syl] = []
      func cheapest(_ i: Int, _ ok: (WordOption, [SyllableKind]) -> Bool) -> Int? {
        an.options[i].indices.filter { ok(an.options[i][$0].opt, an.options[i][$0].specs) }
          .min { (an.options[i][$0].opt.cost, $0) < (an.options[i][$1].opt.cost, $1) }
      }
      var i = 0
      while i < an.tokens.count {
        if let pi = cheapest(i, { o, _ in o.proclitic && o.cost == 0 }), i + 1 < an.tokens.count,
           startsWithVowel(an.tokens[i + 1].text),
           let mi = cheapest(i + 1, { o, sp in !o.proclitic && sp.count >= 2 }) {
          let ch = Choice(word: i, option: pi, mergeOption: mi)
          choices.append(ch)
          s += choiceSyllables(an, ch)
          i += 2
          continue
        }
        let oi = cheapest(i, { o, _ in !o.proclitic }) ?? 0
        let ch = Choice(word: i, option: oi, mergeOption: nil)
        choices.append(ch)
        s += choiceSyllables(an, ch)
        i += 1
      }
      syls = s
    }
    var (mk, promoted, demoted) = marks(syls, beats: fit?.beats)
    // A word CMUdict gives two equal primary stresses (outside, thirteen: kind secondary, either may take a beat)
    // shows them as / in a plain display, where no beat decides between them (convention 2).
    let equal = equalStressWords(syls)
    if fit == nil {
      for i in syls.indices where syls[i].kind == .secondary && equal.contains(syls[i].merged ? syls[i].word + 1 : syls[i].word) {
        mk[i] = "/"
      }
    }
    // Feet and positions.
    var feetOf: [Int?] = Array(repeating: nil, count: syls.count)
    var positions: [Int?] = Array(repeating: nil, count: syls.count)
    if let fit, let meter {
      let beats = fit.beats
      var count = 0
      var beatIndexAt: [Int] = []
      for b in beats { if b { count += 1 }; beatIndexAt.append(count) }
      for i in syls.indices {
        if meter.family.rising {
          feetOf[i] = beats[i] ? beatIndexAt[i] : min(beatIndexAt[i] + 1, max(fit.feet, 1))
        } else {
          feetOf[i] = beatIndexAt[i]
        }
        positions[i] = i
      }
    }
    var groups = [String](repeating: "", count: an.tokens.count)
    for (i, s) in syls.enumerated() { groups[s.word].append(mk[i]) }
    func sylsOf(_ word: Int) -> [Int] { syls.indices.filter { syls[$0].word == word } }
    var devs: [Deviation] = (fit?.labels ?? []).map { Deviation(kind: $0.kind, text: $0.text, syllables: [$0.at]) }
    var chosen: [Int: WordOption] = [:]
    for ch in choices {
      chosen[ch.word] = an.options[ch.word][ch.option].opt
      if let mi = ch.mergeOption { chosen[ch.word + 1] = an.options[ch.word + 1][mi].opt }
    }
    var words: [ScannedWord] = []
    for (i, t) in an.tokens.enumerated() {
      let o = chosen[i]
      if let note = o?.note { devs.append(Deviation(kind: o!.noteKind, text: note, syllables: sylsOf(i))) }
      words.append(ScannedWord(text: t.text, range: t.start..<t.end, reading: o?.reading ?? an.lexes[i].reading,
                               marks: groups[i], unknown: an.lexes[i].unknown, functionWord: an.function[i]))
    }
    for i in promoted { devs.append(Deviation(kind: .promotion, text: "promoted: \(an.tokens[syls[i].word].text)", syllables: [i])) }
    for i in demoted { devs.append(Deviation(kind: .demotion, text: "demoted: \(an.tokens[syls[i].word].text)", syllables: [i])) }
    if let fit, let meter {
      // Inversions and off-beat stresses, foot by foot.
      var reported = Set<Int>()
      for i in syls.indices where !fit.beats[i] && mk[i] == "/" {
        guard let ft = feetOf[i], !reported.contains(ft) else { continue }
        let inFoot = syls.indices.filter { feetOf[$0] == ft }
        if let b = inFoot.first(where: { fit.beats[$0] }), mk[b] == "x" {
          reported.insert(ft)
          if meter.family.binary {
            let text = ft == 1 ? "inversion at foot 1" : (syls[min(i, b)].phraseStart ? "inversion at foot \(ft) (after a pause)" : "inversion at foot \(ft)")
            devs.append(Deviation(kind: .inversion, text: text, syllables: inFoot))
          } else {
            devs.append(Deviation(kind: .offBeatStress, text: "stress off the beat at foot \(ft)", syllables: inFoot))
          }
        }
      }
    }
    for (i, w) in words.enumerated() where w.unknown {
      let why = an.lexes[i].noVowel ? "CMUdict gives it no vowel" : "not in CMUdict"
      devs.append(Deviation(kind: .unknownWord, text: "unknown word: \(w.text) (\(why); shown as ?)", syllables: sylsOf(i)))
    }
    devs += extra
    // One deviation per label: the same label twice (a repeated word promoted twice, a double feminine ending's two
    // syllables) becomes one deviation covering every syllable it touches.
    var merged: [Deviation] = []
    var at: [String: Int] = [:]
    for d in devs {
      if let k = at[d.text] {
        let m = merged[k]
        let syl = m.syllables + d.syllables.filter { !m.syllables.contains($0) }
        merged[k] = Deviation(kind: m.kind, text: m.text, syllables: syl.sorted())
      } else { at[d.text] = merged.count; merged.append(d) }
    }
    devs = merged
    let out = syls.enumerated().map { i, s in
      ScannedSyllable(word: s.word, kind: s.kind, position: positions[i], foot: feetOf[i], beat: fit?.beats[i], mark: mk[i],
                      merged: s.merged, deviations: devs.filter { $0.syllables.contains(i) }.map(\.text),
                      equalStress: s.kind == .secondary && equal.contains(s.merged ? s.word + 1 : s.word))
    }
    return LineScan(line: an.line, words: words, syllables: out, meter: meter, feet: fit?.feet, cost: fit?.cost ?? 0,
                    deviationDetails: devs)
  }

  // MARK: Public API

  /// The words of a line (convention 7).
  public func words(_ line: String) -> [String] { ScanText.words(line) }

  /// Scan with a meter given. A foot count outside the meter's allowed counts costs `feetMismatch` per foot and is
  /// reported ("5 feet, not 4").
  public func scan(_ line: String, meter: Meter) -> LineScan {
    let an = analyse(line)
    if an.tokens.isEmpty { return build(an, fit: nil, meter: nil) }
    return scan(an, meter: meter)
  }

  func scan(_ an: Analysed, meter: Meter) -> LineScan {
    let all = fits(an, meter.family)
    let allowed = meter.feet
    var best: (Double, Fit, Int)?
    // Any foot count the template reaches (1 to `maxFeet`): with no count given, a 9- or 10-foot line is scanned as
    // it is, not squeezed into 8; with counts given, other counts cost `feetMismatch` per foot.
    for (feet, fit) in all {
      let off = allowed.isEmpty ? 0 : allowed.map { abs($0 - feet) }.min()!
      let c = fit.cost + Double(off) * settings.feetMismatch
      if best == nil || c < best!.0 || (c == best!.0 && (off, feet) < (best!.2, best!.1.feet)) { best = (c, fit, off) }
    }
    guard let (_, fit, off) = best else {
      // No fit at all (a line too long for `maxFeet` feet of this family): plain beats, and say why.
      let why = Deviation(kind: .feetMismatch, text: "no \(meter.family) fit within \(MeterScanner.maxFeet) feet: plain beats shown",
                          syllables: [])
      return build(an, fit: nil, meter: nil, extra: [why])
    }
    let extra = off > 0 ? [Deviation(kind: .feetMismatch, text: "\(fit.feet) feet, not \(allowed.map(String.init).joined(separator: " or "))", syllables: [])] : []
    return build(an, fit: fit, meter: Meter(meter.family, anyOf: meter.feet), extra: extra)
  }

  /// Plain beat display for free verse: lexical stress and word classes only, no template.
  public func plainBeats(_ line: String) -> LineScan { build(analyse(line), fit: nil, meter: nil) }

  /// Each family's best fit (any foot count 1–8), priors included (detection only), best first.
  func familyFits(_ an: Analysed) -> [(fit: FamilyFit, syllables: Int)] {
    var out: [(FamilyFit, Int)] = []
    for f in MeterFamily.allCases {
      let prior = settings.familyPrior[f] ?? 0
      var b: (Double, Fit)?
      for (feet, fit) in fits(an, f) where (1...8).contains(feet) {
        let c = fit.cost + prior + (settings.feetPrior[f]?[feet] ?? 0)
        if b == nil || c < b!.0 || (c == b!.0 && feet < b!.1.feet) { b = (c, fit) }
      }
      guard let (c, fit) = b else { continue }
      out.append((FamilyFit(family: f, feet: fit.feet, cost: c, normalisedCost: c / Double(max(1, fit.syllables.count))), fit.syllables.count))
    }
    return out.sorted { ($0.0.cost, MeterFamily.allCases.firstIndex(of: $0.0.family)!) < ($1.0.cost, MeterFamily.allCases.firstIndex(of: $1.0.family)!) }
  }

  /// The margin a line needs for a definite family: the base margin, more for a short line.
  func neededMargin(syllables: Int) -> Double {
    settings.unclearMargin + settings.shortLineMargin * max(0, settings.shortLine - Double(syllables))
  }

  /// The family of one line with no meter given, or unclear when the best two are within the needed margin.
  public func detect(_ line: String) -> FamilyCall { detect(analyse(line)) }

  func detect(_ an: Analysed) -> FamilyCall {
    let ff = familyFits(an)
    let fs = ff.map(\.fit)
    guard let b = ff.first else { return FamilyCall(family: nil, feet: nil, fits: [], margin: 0) }
    let margin = fs.count > 1 ? fs[1].cost - b.fit.cost : .infinity
    if margin + 1e-9 < neededMargin(syllables: b.syllables) || margin.isNaN { return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin) }
    return FamilyCall(family: b.fit.family, feet: b.fit.feet, fits: fs, margin: margin)
  }

  /// The family of several lines read together (a stanza window): each family's best costs summed over the lines.
  /// `feet` is that family's foot count for `focus` (the line the window is about), or for the first line.
  public func detect(window lines: [String], focus: String? = nil) -> FamilyCall {
    let ans = lines.map(analyse).filter { !$0.tokens.isEmpty }
    guard !ans.isEmpty else { return FamilyCall(family: nil, feet: nil, fits: [], margin: 0) }
    // A window of one line is a line: the single-line rule (with its margins for short lines) decides.
    let focusAn = focus.map(analyse).flatMap { $0.tokens.isEmpty ? nil : $0 }
    if ans.count == 1 && (focusAn == nil || focusAn!.line == ans[0].line) { return detect(ans[0]) }
    var sums: [MeterFamily: Double] = [:], lineCount: [MeterFamily: Int] = [:]
    for an in ans {
      for x in familyFits(an) {
        sums[x.fit.family, default: 0] += x.fit.cost
        lineCount[x.fit.family, default: 0] += 1
      }
    }
    // Feet: the family's count for the focus line; if the focus has no fit (or no words), the first window line's.
    let focusFits = (focusAn.map { [$0] } ?? []) + ans
    var feetOf: [MeterFamily: Int] = [:]
    for an in focusFits {
      for x in familyFits(an) where feetOf[x.fit.family] == nil { feetOf[x.fit.family] = x.fit.feet }
      if feetOf.count == MeterFamily.allCases.count { break }
    }
    // A family must fit every line of the window to be named.
    // A stanza is in one meter: the family prior counts once for the window, not once per line.
    let fs = MeterFamily.allCases.compactMap { f -> FamilyFit? in
      guard let sum = sums[f], lineCount[f] == ans.count, let feet = feetOf[f] else { return nil }
      let c = sum - Double(ans.count - 1) * (settings.familyPrior[f] ?? 0)
      return FamilyFit(family: f, feet: feet, cost: c, normalisedCost: c / Double(ans.count))
    }.sorted { ($0.cost, MeterFamily.allCases.firstIndex(of: $0.family)!) < ($1.cost, MeterFamily.allCases.firstIndex(of: $1.family)!) }
    guard let b = fs.first else { return FamilyCall(family: nil, feet: nil, fits: [], margin: 0) }
    let margin = fs.count > 1 ? fs[1].cost - b.cost : .infinity
    if margin <= settings.windowUnclearMargin + 1e-9 { return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin) }
    return FamilyCall(family: b.family, feet: b.feet, fits: fs, margin: margin)
  }

  /// Every family's best raw cost at each foot count 1–8 (no detection priors), for calibration on a development set.
  public func fitCosts(_ line: String) -> [(family: MeterFamily, feet: Int, cost: Double, syllables: Int)] {
    let an = analyse(line)
    var out: [(MeterFamily, Int, Double, Int)] = []
    for f in MeterFamily.allCases {
      for (feet, fit) in fits(an, f).sorted(by: { $0.key < $1.key }) where (1...8).contains(feet) {
        out.append((f, feet, fit.cost, fit.syllables.count))
      }
    }
    return out
  }

  /// Scan with the detected family when no meter is given (plain beats when unclear).
  public func scanDetected(_ line: String) -> (LineScan, FamilyCall) {
    let an = analyse(line)
    let call = detect(an)
    guard let f = call.family else { return (build(an, fit: nil, meter: nil), call) }
    return (scan(an, meter: call.feet.map { Meter(f, feet: $0) } ?? Meter(f)), call)
  }
}
