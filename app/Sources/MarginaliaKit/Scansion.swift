import Foundation
import NaturalLanguage

// Phase C, P2 (research/22): beat patterns and meter family for a line of verse.
// Rules only, no model: lexical stress from CMUdict (Pronounce.swift), monosyllables classed by a closed word list
// plus Apple's NLTagger (.lexicalClass) for words that can be either, and a cost-based alignment to a meter template
// written from the published theory (Kiparsky & Hanson, "A Parametric Theory of Poetic Meter", Language 1996):
// a stress maximum in a weak position is very costly; inversions at the start of a phrase, feminine endings,
// headless and catalectic lines, and substitutions are allowed at small costs. No GPL code was read or ported.
//
// Output follows the hand-scan conventions v2 of research/23 (research/22's 1–9 plus amendments v2-a to v2-h): one
// group of `/` and `x` per word, the performance scan, with promotion and demotion applied. Words CMUdict doesn't have
// as spelled are either BUILT from CMUdict parts by a named rule (affix, elision, hyphenated compound, accent folding),
// and then marked as built with the parts named (`ScannedWord.built`), or UNKNOWN: shown as `?` per estimated syllable,
// their stress never guessed, and the line flagged.
//
// research/23 changes (2026-12-03), each with self-tests:
// - Rule 4 v2: a content monosyllable off the beat is demoted only when a stressed syllable (a first-mark `/`) is
//   directly beside it in its own phrase; line and phrase edges count as `x`. So LOVE is too YOUNG keeps its inversion.
// - Word classes v2: O / oh and existential there are function words; lo, ah, alas, hark, ho, no, yes and the adverbs
//   now, then, here, there, how, so, too are content words; 'tis / tis / 'twas / twas are function words; Like opening
//   a phrase (and like before a noun phrase) is a preposition.
// - Neutral two-syllable prepositions and conjunctions (into, upon, before, …): both syllables are free for the beat;
//   every other word takes CMUdict's first pronunciation unless the meter pays for a variant, which is reported
//   ("variant: <word> as …").
// - Built words carry a `built` mark; hyphenated compounds follow a written stress rule (`Lexicon.compound`); the
//   poet's acute or grave accent is a stress mark and a diaeresis sounds its vowel.
// - Family detection can answer `none` (no regular meter): a line of more than 7 syllables whose best template costs
//   more than `noMeterCeiling` (0.25) per syllable; a window above `noMeterCeilingWindow` (0.15) per syllable, or whose
//   lines differ by 3+ feet while 2+ of them alone fit another family (free verse). Short lines (7 syllables or fewer)
//   need a margin of at least `shortLineFloor` (0.6) for a definite call; and a line whose iambic reading opens with an
//   inversion (/ x x /, also a dactylic or anapestic opening) is unclear when the best ternary reading is within
//   `inversionMargin` (0.5; 1.0 on short lines) of it, either way round. Tuned values and dev results: research/23.
// - Smaller: `&` is the word and; digits and lines of Roman numerals only are not words; a word split over two lines
//   by a trailing hyphen is joined inside a window (`ScanText.joinSplitWords`); a batch window cell splits on " | ",
//   with " / " only as a last-resort separator between lines (`ScanText.splitWindow`).
// - Review fixes before the freeze (F1–F16, self-tested): compound parts keep their word class (a-ROVING,
//   up-GATHERED) and the compound rule is no longer overridden by the noun / verb pair rule (ill-STARRED, DEAD-leaf;
//   a reading against it is a variant); words built by inflection get the dictionary form's syncopes (lab'ring); a
//   diaeresis adds the syllable CMUdict merges (Tha-ïs); there after be is existential only where the be-form opens
//   the clause; why is a content adverb; a ternary reading exactly `inversionMargin` better than an inverted iambic
//   one is still within it; a mid-line inversion close to an anapestic reading is unclear (`midInversionMargin`);
//   & and ordinals in figures (4th) are built, 'twere / 'twould are it were / it would; a line of only I is words;
//   variants are flagged on the word (`ScannedWord.variant`, kind `.variant`) and accents on the syllable
//   (`ScannedSyllable.accent`); a window's focus line is matched with its white space trimmed.
//
// research/25 changes (2026-12-03), each with self-tests ("fix 1" … "fix 9" in marginalia-selftest):
// 1 auxiliary have / do by rule (`WordClasses.isAuxiliary`, `looksParticiple`: archaic and irregular participles,
//   -'d and -ed, adverbs and adjectives skipped; the tagger sees the line with accent marks folded);
// 2 generic one is a function word, interrogative where a content word (`isFunction`);
// 3 adverb particles by rule before the tagger (`particleIsAdverb`: down upon, up an' spake, by and by); the rules
//   ignore the tagger's guess for a word CMUdict can't read;
// 4 spaced contractions joined ('T is = 'tis, there 's = there's; the bare clitic's mark is `-`; `joinClitics`);
// 5 British -re / -our read as -er / -or, and closed compounds split at a hyphenation point into two CMUdict words
//   (`closedCompound`), all marked built;
// 6 a merged or elided polysyllable keeps its stress (`SylSpec.monoElided`, never demoted);
// 7 a written tie-break between alignments of equal cost (`Tie`, `keepOld`);
// 8 common metre by line position within each stanza, in the passage call;
// 9 the beat view's one call, `scanPassage(_:choice:)` with `BeatChoice`, deviations in plain words
//   (`Deviation.plain`). It never runs detection; `detect` stays for marginalia-pronounce.
// NLTagger and macOS hyphenation output may change between macOS versions; the rules that use them say so.
//
// research/27 (2026-12-04): sure meter for a passage, for the beat view when the writer hasn't picked a meter.
// `detectPassage(_:)` returns a `PassageMeterCall`: a family and beats per line, or common metre, only when every
// "sure" test passes (`ScanSettings.sure…`); otherwise not sure, with the reason in plain words, and the view shows plain
// stress. `detectAndScanPassage(_:)` does that and scans with the call's choice, sharing the work (its scans equal
// `scanPassage(lines, choice: call.choice)`, except a title line, `call.headingLines`, scanned with plain stress). Scanning
// with a given meter is unchanged (research/25's regression check: identical). The sure tests were tuned only on
// research/27's development list (probes/sure-meter-dev), then fixed after review on the same list (2026-12-04).
//
// Costs and margins were tuned only on development material named in research/23: probes/scansion-dev/dev-v2.tsv
// (research/22's dev lines and spent test lines, relabelled to v2), family-dev.tsv, verifier-spotcheck.txt and the
// development works in pdtext/zim-verse-dev (Pope, Kingsley, Keats, Lochinvar; Whitman's "Song of Myself" and Lowell's
// "Patterns" as free verse). Never on research/23's test works.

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
  /// Lexical class before the meter (see `SyllableKind`): CMUdict's stress, or a monosyllable's word class. The poet's
  /// accent mark doesn't change it (see `accent`).
  public let kind: SyllableKind
  /// 0-based position in the line's sequence of template slots (nil in a plain beat display).
  public let position: Int?
  /// 1-based foot (0 = an anacrusis before the first foot; nil in a plain beat display).
  public let foot: Int?
  /// True on a beat (strong position), false on an off-beat; nil in a plain beat display, which is also what a line no
  /// meter can fit gets (`LineScan.meter` nil; see `MeterScanner.scanPassage`).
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
  /// A syllable of a neutral two-syllable preposition or conjunction (into, upon, before; convention 2, v2-c): the
  /// syllable on the beat is `/` and the other `x`; with neither on a beat (or no meter), ordinary speech stress.
  /// `kind` holds the speech stress.
  public let neutral: Bool
  /// The poet's acute or grave accent is on this syllable (v2-e: Márgarét, áre): its mark is `/` whatever its lexical
  /// stress (`kind`, `lexicalStress`) says.
  public let accent: Bool
  /// The writer set this syllable's mark themselves (DECISIONS 2026-12-04, "This line only"; `WriterStress`): `mark`
  /// is theirs, kept as given, and the beats were fitted around it. It is never the dictionary's reading: `kind` and
  /// `lexicalStress` still say what the dictionary (and the word-class rules) give the syllable.
  public internal(set) var writerMark: Bool = false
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
    case elision, promotion, demotion, unknownWord, feetMismatch
    /// A reading other than the word's default (`ScannedWord.variant`): a CMUdict variant, a noun / verb stress
    /// pattern from the tagger, a compound's stress against the compound rule. Reported apart from any elision.
    case variant
    /// A word not in CMUdict as spelled, scanned from CMUdict parts ("built: wedding-guest = wedding + guest").
    case built
    /// A mark the writer set on a syllable (`WriterStress`): "You marked gar (in garden) as stressed."
    case writerMark
  }
  public let kind: Kind
  /// Human-readable label, e.g. "inversion at foot 1", "elision: heaven: 1 syllable (syncope of -en)". The research
  /// label, in prosody's terms; `batch-scan` prints these and the scorers read them.
  public let text: String
  /// Indexes into `LineScan.syllables` this applies to (empty when it is about the whole line).
  public let syllables: [Int]
  /// The same in plain words, for the writer (research/25 fix 9): no term to look up, the word named where there is
  /// one. "us takes a beat between two light syllables", not "promoted: us"; "two light syllables come before beat 3
  /// instead of one", not "anapestic substitution at foot 3".
  public let plain: String
  public var description: String { text }

  /// `plain` nil: written from the kind and label alone (`PlainWords.deviation`), for a deviation not about one word.
  init(kind: Kind, text: String, syllables: [Int], plain: String? = nil) {
    self.kind = kind; self.text = text; self.syllables = syllables
    self.plain = plain ?? PlainWords.deviation(kind, text)
  }
}

/// Deviations in plain words (research/25 fix 9). "Beat" is the strong place the meter gives a syllable; a "light"
/// syllable is one said without stress. Nothing else is assumed.
enum PlainWords {
  /// The last number in a label ("anapestic substitution at foot 3" → 3).
  static func number(_ text: String) -> Int? {
    text.split(whereSeparator: { !$0.isNumber }).last.flatMap { Int($0) }
  }

  /// A template label (foot structure, line ends, foot counts) in plain words; any other label is returned as is.
  static func deviation(_ kind: Deviation.Kind, _ text: String) -> String {
    let n = number(text).map(String.init) ?? "?"
    switch kind {
    case .headless:
      if text.hasPrefix("first foot") { return "The line starts on a beat, without the light syllables before it." }
      return "The line starts on a beat; the light syllable before the first beat is left out."
    case .anacrusis:
      return text.contains("extra") ? "An extra light syllable comes before the first beat."
        : "A light syllable comes before the first beat."
    case .substitution:
      if text.hasPrefix("anapestic substitution") { return "Two light syllables come before beat \(n) instead of one." }
      if text.hasPrefix("dactylic substitution") { return "Two light syllables follow beat \(n) instead of one." }
      if text.hasPrefix("iamb") { return "Only one light syllable comes before beat \(n) instead of two." }
      if text.hasPrefix("trochee") { return "Only one light syllable follows beat \(n) instead of two." }
      if text.hasSuffix("has no off-beat") || text.hasSuffix("has one syllable") {
        return "Beat \(n) is followed straight away by the next beat, with no light syllable between."
      }
      return text
    case .feminineEnding:
      if text.hasPrefix("double") { return "The line ends with two extra light syllables after the last beat." }
      return "The line ends with an extra light syllable after the last beat."
    case .catalexis:
      if text.hasPrefix("last foot a trochee") { return "The last beat has one light syllable after it, not two." }
      return "The line ends on its last beat, without the light syllables the pattern has after it."
    case .feetMismatch:
      if text.hasPrefix("no ") { return "The line doesn't fit this meter, so its natural stresses are shown instead." }
      let parts = text.components(separatedBy: " feet, not ")
      if parts.count == 2 {
        return "This line has \(parts[0]) beat\(parts[0] == "1" ? "" : "s"), not the \(parts[1]) the meter asks for."
      }
      return text
    default:
      return text
    }
  }

  /// A word's reading note (elision and the like) in plain words. `usual`: the fewest syllables the word is said in
  /// without any shortening (`MeterScanner.usualSyllables`); nil when not known.
  static func note(_ note: String, word: String, syllables: Int, usual: Int? = nil, builtPlain: String? = nil) -> String {
    if note.contains("joins the next word") || note.hasPrefix("synaloepha") {
      return "\(word) runs into the next word: the two share a syllable."
    }
    if note.contains("read as its own syllable") { return "\(word) is said as a syllable of its own, though printed short." }
    if note.hasPrefix("-ed sounded") { return "The -ed of \(word) is said as a syllable of its own." }
    // research/25a: a built word's parts note can carry an elision after it ("loveliest: lovely + -est; elision: …").
    // Its said length is reported like any other word's; its parts are the built mark's own note.
    if note.hasPrefix("elision") || note.contains("; elision") {
      return length(word: word, syllables: syllables, usual: usual)
    }
    // A note that only names the parts ("summer's: summer + 's"): the same words as the built mark, so a view shows it once.
    return builtPlain ?? "\(word) is read as \(note.components(separatedBy: ": ").dropFirst().joined(separator: ": "))."
  }

  /// How many syllables a word is said in (research/25a). "Shorter" only when that is below the word's usual length
  /// (heav'n in 1, earliest in 2); an ordinary length is said plainly (cheer'd in 1, delay'd in 2, our in 1).
  static func length(word: String, syllables: Int, usual: Int?) -> String {
    let n = "\(syllables) syllable\(syllables == 1 ? "" : "s")"
    if let usual, syllables < usual { return "\(word) is said shorter, in \(n)." }
    return "\(word) is said in \(n)."
  }

  /// A built mark's reading ("whitebeam = white + beam (closed compound)": the part after " = ") with its rule named
  /// in plain words.
  static func built(_ reading: String) -> String {
    var s = reading
    for (term, plain) in [("(elision)", "(shortened)"), ("diaeresis: vowel sounded", "the two dots sound the vowel"),
                          ("accent folded", "accent mark set aside"), ("accent as stress", "the accent marks the stress"),
                          ("archaic -t past", "old past tense in -t"), ("closed compound", "two words written as one"),
                          ("British -re as -er", "British spelling of -er"), ("British -our as -or", "British spelling of -or")] {
      s = s.replacingOccurrences(of: term, with: plain)
    }
    return s
  }

  /// A variant reading in plain words.
  static func variant(_ v: String, word: String, marks: String) -> String {
    if v.contains("against the compound rule") {
      let last = v.contains("stress on the last part")
      return "\(word) is stressed on its \(last ? "last" : "first") part here; such words usually stress the \(last ? "first" : "last")."
    }
    if let r = v.range(of: " stress, against the tagger's ") {
      let theirs = v[..<r.lowerBound].split(separator: " ").last.map(String.init) ?? "other"
      let mine = String(v[r.upperBound...])
      return "\(word) takes its \(theirs) stress (\(marks)), though the sentence uses it as a \(mine)."
    }
    if v.contains("stress, from its word class") {
      let mine = v.contains("(verb stress") ? "verb" : "noun"
      return "\(word) takes its \(mine) stress (\(marks)), as the sentence uses it."
    }
    if v.contains("diaeresis") { return "The two dots in \(word) sound the vowel as its own syllable." }
    return "\(word) is read another way the dictionary allows (\(marks))."
  }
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
  /// The word's group of marks, e.g. "x/"; `-` for a clitic printed apart, which has no syllable of its own (`clitic`).
  public let marks: String
  public let unknown: Bool
  /// True for a function word (article, preposition, conjunction, pronoun, auxiliary, to, of).
  public let functionWord: Bool
  /// Not in CMUdict as spelled, but scanned from CMUdict parts by a rule: the parts, e.g. "wedding-guest = wedding +
  /// guest", "stoppeth = stop + -eth", "turn'd = turned, -ed silent", "pré = pre (accent folded; accent as stress)".
  /// Nil for a dictionary word and for an unknown word (convention 10, v2-d: shown, never passed off as dictionary).
  public let built: String?
  public var isBuilt: Bool { built != nil }
  /// The reading chosen when it isn't the word's default: a CMUdict pronunciation other than the first ("variant:
  /// desolate as D EH1 S AH0 L EY2 T"), a noun / verb stress pattern from the tagger, or a compound's stress against
  /// the compound rule. Nil for the default reading. Also reported as a deviation of kind `.variant`.
  public let variant: String?
  /// A clitic printed as its own word ('T in 'T is, 's in there 's, 'd in They 'd; research/25 fix 4): it has no
  /// syllable of its own, so its `marks` are `-` and no syllable points at it. `joinedWith` is the word it was read with.
  public var clitic: Bool = false
  /// The other half of a spaced contraction: for the clitic, its host (the word with the vowel, which carries the
  /// joined syllable's mark); for the host, the clitic. Nil for any other word. After a sibilant (church 's) the
  /// clitic has a light syllable of its own: `clitic` is false, its marks are `x` (or `/` if promoted), and the built
  /// mark is on the host only.
  public var joinedWith: Int? = nil
  /// The writer set the mark on at least one of this word's syllables (`ScannedSyllable.writerMark`): `marks` holds
  /// their mark there, not the dictionary's.
  public internal(set) var writerMarked: Bool = false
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
  /// Each built word's mark, e.g. "wedding-guest = wedding + guest" (convention 10).
  /// A spaced contraction ('T is, there 's) is listed once, from its host.
  public var builtWords: [String] { words.filter { !$0.clitic }.compactMap(\.built) }
  /// A line with an unknown word is flagged: its scan is incomplete by design.
  public var flagged: Bool { words.contains(where: \.unknown) }
  /// The syllables whose mark the writer set (`ScannedSyllable.writerMark`), in order.
  public var writerMarks: [Int] { syllables.indices.filter { syllables[$0].writerMark } }
  /// Where syllable `i` sits in its word (0-based), as the writer's marks count it (`WriterStress.part`): a syllable
  /// merged across two words (th'e-) is the first of the word after (eternal), and that word's own syllables follow it.
  public func part(ofSyllable i: Int) -> Int { writerStress(true, atSyllable: i).part ?? 0 }

  /// A mark the writer sets on syllable `i`, with the word, part and syllable count that place it (`WriterStress`), so
  /// it stays on the same syllable of the same word under another meter.
  public func writerStress(_ stressed: Bool, atSyllable i: Int) -> WriterStress {
    let s = syllables[i], w = s.merged ? s.word + 1 : s.word
    let own = WriterStress.slots(syllables.map { ($0.word, $0.merged) })[w] ?? [i]
    return WriterStress(stressed: stressed, word: w, part: own.firstIndex(of: i) ?? 0, of: own.count)
  }

  /// The syllable a writer's mark falls on in this scan, by its word and part (`WriterStress`). Nil when it doesn't
  /// fall on any (this reading of the word lacks that syllable), or when the mark has no word and part (such a mark is
  /// placed by its key in `pinned`, not by itself).
  public func syllable(of mark: WriterStress) -> Int? {
    guard let w = mark.word, let part = mark.part else { return nil }
    return WriterStress.place(word: w, part: part, of: mark.of, WriterStress.slots(syllables.map { ($0.word, $0.merged) }))
  }
  /// The i-th word's range in `line`, for placing its marks over it in the editor.
  public func range(ofWord i: Int) -> Range<String.Index> {
    let r = words[i].range
    let lo = line.index(line.startIndex, offsetBy: r.lowerBound)
    return lo..<line.index(lo, offsetBy: r.count)
  }

  // Passage fields (`MeterScanner.scanPassage`; research/25 fix 9). A line scanned alone keeps the defaults.

  /// A line with no words (blank, or only punctuation or figures) in a passage: an empty result that ends the stanza.
  public internal(set) var stanzaBreak: Bool = false
  /// 0-based stanza of the passage (stanzas are separated by lines with no words); nil for a stanza break or a line
  /// scanned alone.
  public internal(set) var stanza: Int? = nil
  /// 1-based line number within its stanza (common metre: odd lines 4 beats, even lines 3); nil as for `stanza`.
  public internal(set) var lineInStanza: Int? = nil

  /// The indexes in `syllables` of word `i`'s syllables, in order (empty for a clitic printed apart, `-`).
  public func syllables(ofWord i: Int) -> [Int] { syllables.indices.filter { syllables[$0].word == i } }

  /// The deviations that touch syllable `i`, in plain words, each wording once (a built word's parts note and its
  /// built mark say the same thing).
  public func plainDeviations(atSyllable i: Int) -> [String] {
    var seen = Set<String>()
    return deviationDetails.filter { $0.syllables.contains(i) }.map(\.plain).filter { seen.insert($0).inserted }
  }

  /// Every deviation of the line in plain words, in order, each wording once.
  public var plainDeviations: [String] {
    var seen = Set<String>()
    return deviationDetails.map(\.plain).filter { seen.insert($0).inserted }
  }

  /// Character offsets in `line` of the part of its word that syllable `i`'s mark goes over, for the beat view: the
  /// word's macOS hyphenation pieces when there are as many as the word has syllables (gar|den), else the word split
  /// into equal parts. Like any hyphenation, a guide for placing marks, not a claim about where syllables divide.
  /// A syllable merged across two words (th'executor) gets its own word's whole range.
  public func characterRange(ofSyllable i: Int) -> Range<Int> {
    let s = syllables[i], w = words[s.word], own = syllables(ofWord: s.word)
    guard own.count > 1, let k = own.firstIndex(of: i) else { return w.range }
    let letters = Array(w.text)
    var cuts: [Int] = []
    if w.text.allSatisfy({ $0.isLetter }) {
      let pieces = PronouncingDictionary.hyphenationPieces(w.text)
      if pieces.count == own.count && pieces.map(\.count).reduce(0, +) == letters.count {
        var at = 0
        for p in pieces { cuts.append(at); at += p.count }
      }
    }
    if cuts.isEmpty { cuts = (0..<own.count).map { $0 * letters.count / own.count } }
    let lo = cuts[k], hi = k + 1 < cuts.count ? cuts[k + 1] : letters.count
    return (w.range.lowerBound + lo)..<(w.range.lowerBound + max(hi, lo + 1))
  }
}

/// How the writer wants a passage's beats shown (research/25 fix 9), for `MeterScanner.scanPassage`.
public enum BeatChoice: Sendable, Hashable {
  /// A meter: a family and a foot count (or counts), e.g. `.meter(Meter(.iambic, feet: 5))`. Every line is fitted to it
  /// (a line too long for any foot count up to 10 gets no fit: `meter` and `beat` nil, natural stresses shown).
  case meter(Meter)
  /// Common metre (fix 8): within each stanza, odd lines iambic 4 and even lines iambic 3, counting from 1; a line
  /// with no words starts a new stanza.
  case commonMetre
  /// Plain stress for free verse (rule 11): each word's dictionary stress and word class, no template, no beats.
  case plain
}

/// A stress the writer set on one syllable (DECISIONS 2026-12-04, "This line only"). The scanner keeps it as given
/// (`/` or `x`), never reports it as the dictionary's reading (`ScannedSyllable.writerMark`), and fits the beats
/// around it as a fixed stress. Passed to `MeterScanner.scan(_:meter:pinned:)`, `plainBeats(_:pinned:)` and
/// `scanPassage(_:choice:pinned:)`. A mark with a word and part is placed by them (`LineScan.syllable(of:)`), and its
/// key in the `pinned` dictionary only orders it (a later key wins when two marks land on one syllable). A mark
/// without them is placed by its key: the syllable's index in the line's scan (`LineScan.syllables`).
public struct WriterStress: Sendable, Hashable {
  /// True: the writer marked the syllable stressed (`/`); false: light (`x`).
  public let stressed: Bool
  /// The word (index into `LineScan.words`) and which of its syllables (0-based) the mark was set on. A syllable a
  /// word shares with the one before it (the e- of th'eternal, read as one syllable with th') counts as the first
  /// syllable of its own word (eternal), not of th': so the mark stays on e- whether or not a meter joins the two
  /// (`LineScan.writerStress(_:atSyllable:)`). When both are given they place the mark, whatever the syllable's index is
  /// now: a meter that reads an earlier word in fewer syllables moves the index, not the mark. Nil: the index alone
  /// places the mark.
  public let word: Int?
  public let part: Int?
  /// How many syllables the word had in the reading the mark was set in (counting a shared first syllable). In a
  /// reading with another count (ev'ry for every), the first and last syllables still find their own; a middle one
  /// would be ambiguous, so its mark is left unused there and comes back with a reading that has it. Nil: placed by
  /// `part` alone.
  public let of: Int?

  public init(stressed: Bool, word: Int? = nil, part: Int? = nil, of: Int? = nil) {
    self.stressed = stressed; self.word = word; self.part = part; self.of = of
  }

  /// `/` stressed, `x` light; any other character is not a mark (nil).
  public init?(mark: Character, word: Int? = nil, part: Int? = nil, of: Int? = nil) {
    guard mark == "/" || mark == "x" else { return nil }
    self.init(stressed: mark == "/", word: word, part: part, of: of)
  }

  public var mark: Character { stressed ? "/" : "x" }

  /// The same mark, stressed or light as given (where it goes unchanged).
  public func with(stressed s: Bool) -> WriterStress { WriterStress(stressed: s, word: word, part: part, of: of) }

  /// Each word's syllables as the writer's marks count them, from a line's syllables in scan order (their word and
  /// whether they were merged across two words): a merged syllable belongs to the word after its own.
  static func slots(_ syls: [(word: Int, merged: Bool)]) -> [Int: [Int]] {
    var own: [Int: [Int]] = [:]
    for (k, s) in syls.enumerated() { own[s.merged ? s.word + 1 : s.word, default: []].append(k) }
    return own
  }

  /// Where marks fall among a line's syllables (see `slots`): syllable index → stressed. A mark with a word and part
  /// goes on that syllable of that word; when the word now has another number of syllables than `of`, only its first
  /// and last syllables are matched (the last only if the word still has two or more), and a middle one is unused.
  /// One without goes on its key (none past the line's end). Marks are placed in key order; a later one on the same
  /// syllable wins.
  static func place(_ pins: [Int: WriterStress], _ syls: [(word: Int, merged: Bool)]) -> [Int: Bool] {
    var out: [Int: Bool] = [:]
    let own = slots(syls)
    for (k, p) in pins.sorted(by: { $0.key < $1.key }) {
      if let w = p.word, let part = p.part {
        if let at = place(word: w, part: part, of: p.of, own) { out[at] = p.stressed }
      } else if syls.indices.contains(k) {
        out[k] = p.stressed
      }
    }
    return out
  }

  static func place(word w: Int, part: Int, of: Int?, _ own: [Int: [Int]]) -> Int? {
    guard let ks = own[w], !ks.isEmpty, part >= 0 else { return nil }
    if of == nil || of == ks.count { return ks.indices.contains(part) ? ks[part] : nil }
    if part == 0 { return ks[0] }
    if let of, part == of - 1, ks.count > 1 { return ks[ks.count - 1] }
    return nil
  }
}

/// The best fit of one family.
public struct FamilyFit: Sendable, Hashable {
  public let family: MeterFamily
  public let feet: Int
  public let cost: Double
  public let normalisedCost: Double
}

/// The family named for a line (or a window of lines), unclear, or none. Output vocabulary (research/23): `iambic`,
/// `trochaic`, `anapestic`, `dactylic`, `unclear`, `none`.
public struct FamilyCall: Sendable {
  /// Nil when unclear (the best two families fit about equally) or none (no regular meter fits).
  public let family: MeterFamily?
  public let feet: Int?
  /// Each family's best fit, best first.
  public let fits: [FamilyFit]
  /// Cost of the second-best family minus the best.
  public let margin: Double
  /// No regular meter: even the best family's fit costs more per syllable than `ScanSettings.noMeterCeiling` (or no
  /// family fits at all). Free verse should come out this way.
  public let none: Bool
  /// The best family's cost per syllable (what the `none` ceiling is compared with).
  public let costPerSyllable: Double
  public init(family: MeterFamily?, feet: Int?, fits: [FamilyFit], margin: Double, none: Bool = false, costPerSyllable: Double = 0) {
    self.family = family; self.feet = feet; self.fits = fits; self.margin = margin; self.none = none
    self.costPerSyllable = costPerSyllable
  }
  public var unclear: Bool { family == nil && !none }
  public var label: String { family?.rawValue ?? (none ? "none" : "unclear") }
}

/// What `MeterScanner.detectPassage` found in a passage: a meter named only when detection is sure (research/27).
public struct PassageMeterCall: Sendable {
  /// The family named; nil when not sure.
  public let family: MeterFamily?
  /// Beats per line named; nil for common metre and when not sure.
  public let beatsPerLine: Int?
  /// Common metre named: within each stanza, odd lines iambic 4 and even lines iambic 3.
  public let commonMetre: Bool
  /// Sure means a meter is named; otherwise the beat view shows plain stress and the writer picks.
  public var sure: Bool { family != nil }
  /// In plain words: what was found when sure, or why it isn't sure.
  public let reason: String
  /// The numbers behind the decision (for checking and tuning; never shown as a meter).
  public let evidence: PassageEvidence
  /// Lines taken as a title or heading (indexes into the lines given): a stanza of one line much shorter than the
  /// rest. They are left out of the decision, and `detectAndScanPassage` scans them with plain stress.
  public let headingLines: [Int]
  public init(family: MeterFamily?, beatsPerLine: Int?, commonMetre: Bool, reason: String, evidence: PassageEvidence,
              headingLines: [Int] = []) {
    self.family = family; self.beatsPerLine = beatsPerLine; self.commonMetre = commonMetre && family != nil
    self.reason = reason; self.evidence = evidence; self.headingLines = headingLines
  }
  /// What to scan with: the named meter, common metre, or plain stress when not sure.
  public var choice: BeatChoice {
    guard let f = family else { return .plain }
    if commonMetre { return .commonMetre }
    return .meter(beatsPerLine.map { Meter(f, feet: $0) } ?? Meter(f))
  }
  /// The scorer's form: `iambic:5`, `common`, or `none` (not sure).
  public var label: String {
    guard let f = family else { return "none" }
    if commonMetre { return "common" }
    return beatsPerLine.map { "\(f.rawValue):\($0)" } ?? f.rawValue
  }
  /// "iambic, 5 beats a line" or "common metre (4 and 3 beats, taking turns)".
  public static func plainName(_ f: MeterFamily, beats: Int?) -> String {
    guard let k = beats else {
      return f == .iambic ? "common metre (4 and 3 beats, taking turns)" : "\(f.rawValue), 4 and 3 beats taking turns"
    }
    return "\(f.rawValue), \(k) beat\(k == 1 ? "" : "s") a line"
  }
}

/// The numbers `detectPassage` decides on, for the best-fitting meter (family and beats, or common metre).
public struct PassageEvidence: Sendable {
  /// Verse lines (lines with words).
  public var lines: Int
  public var syllables = 0
  /// The best meter's cost over the passage per syllable.
  public var costPerSyllable = 0.0
  /// How much worse the best other family fits, per line.
  public var familyMarginPerLine = 0.0
  /// How much worse the same family with another beat count (or common metre against even beats) fits, per line.
  public var beatMarginPerLine = 0.0
  /// Lines whose own call (the single-line detector) is the best family, another family, or no meter.
  public var agreeing = 0, disagreeing = 0, noneLines = 0
  /// Lines whose own cheapest beat count in the family is the one the meter asks of them.
  public var beatsMatching = 0
  /// Lines that start against the family (see `sureOffStartShare`).
  public var offStart = 0
  /// Spread of the lines' syllable counts (standard deviation over the mean; for common metre, odd and even lines apart).
  public var syllableSpread = 0.0
  public var bestFamily: MeterFamily? = nil
  public var bestBeats: Int? = nil
  public var bestCommon = false
  public var runnerUpFamily: MeterFamily? = nil
  /// The same family's next-best beat count (0: common metre).
  public var runnerUpBeats: Int? = nil
  public init(lines: Int) { self.lines = lines }
  public init(lines: Int, syllables: Int, costPerSyllable: Double, familyMarginPerLine: Double, beatMarginPerLine: Double,
              agreeing: Int, disagreeing: Int, noneLines: Int, beatsMatching: Int, syllableSpread: Double,
              bestFamily: MeterFamily?, bestBeats: Int?, bestCommon: Bool, runnerUpFamily: MeterFamily?, runnerUpBeats: Int?) {
    self.lines = lines; self.syllables = syllables; self.costPerSyllable = costPerSyllable
    self.familyMarginPerLine = familyMarginPerLine; self.beatMarginPerLine = beatMarginPerLine
    self.agreeing = agreeing; self.disagreeing = disagreeing; self.noneLines = noneLines; self.beatsMatching = beatsMatching
    self.syllableSpread = syllableSpread; self.bestFamily = bestFamily; self.bestBeats = bestBeats; self.bestCommon = bestCommon
    self.runnerUpFamily = runnerUpFamily; self.runnerUpBeats = runnerUpBeats
  }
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
  /// A hyphenated compound read against the compound stress rule (`Lexicon.compound`): reported as such.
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
  /// … plus this much per syllable the line is shorter than `shortLine` (short lines carry little evidence) …
  public var shortLineMargin = 0.1
  public var shortLine = 7.0
  /// … and never less than this on a line of `shortLine` syllables or fewer (/ x x / x / is iambic trimeter with an
  /// inversion or dactylic dimeter: one line can't say which). Tuned on development lines (research/23).
  public var shortLineFloor = 0.6
  /// The same for a window of lines (summed costs).
  public var windowUnclearMargin = 0.0
  /// No regular meter (`none`): the best family's fit costs more than this per syllable on a single line …
  /// Tuned on the development sets (research/23): every metrical development line costs at most 0.22 per syllable,
  /// every correctly named metrical window at most 0.135 (one malformed spot-check window, 0.16, is the exception),
  /// while the free-verse windows' median is 0.15. The irregularity rule below catches free verse whose lines fit
  /// cheaply one by one but not as a stanza.
  public var noMeterCeiling = 0.25
  /// … or, summed over a window, more than this per syllable; or a window whose lines' foot counts (best family)
  /// differ by at least `noMeterFeetSpread` while at least `noMeterMixedLines` of them alone fit another family best.
  public var noMeterCeilingWindow = 0.15
  public var noMeterFeetSpread = 3.0
  public var noMeterMixedLines = 2.0
  /// A line whose iambic reading opens with an inversion (/ x x /) and whose best ternary reading is within this of
  /// it, either way round, is unclear (`MeterScanner.detect`). Larger values trade definite calls for fewer wrong
  /// ones on the development lines at about five to one; 0.5 keeps coverage near 80% (78.4% of the
  /// development lines after the review fixes). A gap of exactly this much is within it when the ternary reading is
  /// the better one (review F7).
  public var inversionMargin = 0.5
  /// The same on a line of `shortLine` syllables or fewer, where / x x / x / is the whole line (research/23, fix 6).
  public var shortLineInversionMargin = 1.0
  /// A line whose best family is ternary and whose iambic reading has an inversion in mid-line after a stressed beat
  /// (/ /x x /, which an anapestic reading takes as beat, off-beat, off-beat) costing no more than this above it is
  /// unclear (review F8; 0 = off). On the development lines 0.5 turns one wrong call and one right one unclear; 0.8
  /// would cover the reviewer's example ("Sweet rose, whose hue angry and brave", gap 0.80) but turns ten right
  /// anapestic lines unclear for the same one wrong.
  public var midInversionMargin = 0.5
  // Sure meter for a passage (research/27; `MeterScanner.detectPassage`). Tuned on development data only
  // (research/probes/sure-meter-dev). A meter is named only when every test below passes.
  /// At least this many verse lines.
  public var sureMinLines = 3.0
  /// The best meter costs at most this per syllable over the passage.
  public var sureCeiling = 0.12
  /// The best other family costs at least this much more, per line.
  public var sureFamilyMargin = 0.4
  /// At least this share of the lines, read alone, is called the same family …
  public var sureAgreeShare = 0.25
  /// … and at most this share is called another family.
  public var sureDisagreeShare = 0.2
  /// At least this share of the lines has, on its own, exactly the beats the meter asks of it.
  public var sureBeatsShare = 0.75
  /// The same family with another beat count (or common metre against even beats) costs at least this much more, per line.
  public var sureBeatMargin = 0.3
  /// The lines' syllable counts spread at most this much (standard deviation over the mean).
  public var sureSyllableSpread = 0.16
  /// Added once to common metre's cost (against iambic with one beat count).
  public var sureCommonPrior = 0.0
  /// At most this share of the lines starts against the family (headless iambic lines read as well as trochaic ones).
  public var sureOffStartShare = 0.5
  /// Two-line passages: named only when this is on (1), both lines alone are called the meter with its beats, the best
  /// other family costs at least `sureTwoLineFamilyMargin` more per line, the cost per syllable is at most
  /// `sureTwoLineCeiling`, the lines average at least `sureTwoLineSyllables` syllables, and their syllable counts
  /// differ by at most `sureTwoLineSyllableGap`.
  public var sureTwoLines = 1.0
  public var sureTwoLineFamilyMargin = 0.6
  public var sureTwoLineCeiling = 0.1
  public var sureTwoLineSyllables = 12.0
  public var sureTwoLineSyllableGap = 1.0
  /// Three-line passages: at least this many lines, read alone, are called the family.
  public var sureThreeLineAgree = 2.0
  /// Common metre is named only on at least this many lines …
  public var sureCommonMinLines = 4.0
  /// … with at least this many in the odd (4-beat) places of their stanzas and this many in the even (3-beat) ones.
  public var sureCommonMinEach = 2.0
  /// When at least `sureHighAgreeMinLines` lines are given, at least this share of them is called the family on its
  /// own and at most `sureHighAgreeDisagree` another family, the best other family need only cost
  /// `sureHighAgreeFamilyMargin` more per line (not `sureFamilyMargin`).
  public var sureHighAgreeShare = 0.85
  public var sureHighAgreeDisagree = 0.05
  public var sureHighAgreeMinLines = 4.0
  public var sureHighAgreeFamilyMargin = 0.15
  /// Every stanza of 3 or more lines: more than this share of its lines has the beats asked of it and isn't called
  /// another family on its own (a stanza of 2 lines: at least one such line) …
  public var sureStanzaShare = 0.5
  /// … and at most this share of its lines is called another family on its own.
  public var sureStanzaOther = 1.0 / 3.0
  /// A stanza of one line is a heading (left out of the decision) when its syllables are at most this share of the
  /// median of the passage's other verse lines.
  public var sureHeadingShare = 0.6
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
    "shortLineFloor": \.shortLineFloor,
    "windowUnclearMargin": \.windowUnclearMargin,
    "noMeterCeiling": \.noMeterCeiling,
    "noMeterCeilingWindow": \.noMeterCeilingWindow,
    "noMeterFeetSpread": \.noMeterFeetSpread,
    "noMeterMixedLines": \.noMeterMixedLines,
    "inversionMargin": \.inversionMargin,
    "shortLineInversionMargin": \.shortLineInversionMargin,
    "midInversionMargin": \.midInversionMargin,
    "sureMinLines": \.sureMinLines,
    "sureCeiling": \.sureCeiling,
    "sureFamilyMargin": \.sureFamilyMargin,
    "sureAgreeShare": \.sureAgreeShare,
    "sureDisagreeShare": \.sureDisagreeShare,
    "sureBeatsShare": \.sureBeatsShare,
    "sureBeatMargin": \.sureBeatMargin,
    "sureSyllableSpread": \.sureSyllableSpread,
    "sureCommonPrior": \.sureCommonPrior,
    "sureOffStartShare": \.sureOffStartShare,
    "sureTwoLines": \.sureTwoLines,
    "sureTwoLineFamilyMargin": \.sureTwoLineFamilyMargin,
    "sureTwoLineCeiling": \.sureTwoLineCeiling,
    "sureTwoLineSyllables": \.sureTwoLineSyllables,
    "sureTwoLineSyllableGap": \.sureTwoLineSyllableGap,
    "sureThreeLineAgree": \.sureThreeLineAgree,
    "sureCommonMinLines": \.sureCommonMinLines,
    "sureCommonMinEach": \.sureCommonMinEach,
    "sureHighAgreeShare": \.sureHighAgreeShare,
    "sureHighAgreeDisagree": \.sureHighAgreeDisagree,
    "sureHighAgreeMinLines": \.sureHighAgreeMinLines,
    "sureHighAgreeFamilyMargin": \.sureHighAgreeFamilyMargin,
    "sureStanzaShare": \.sureStanzaShare,
    "sureStanzaOther": \.sureStanzaOther,
    "sureHeadingShare": \.sureHeadingShare,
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
  /// A phrase break (line start, punctuation, a dash) before / after this word. Figures between two words aren't a
  /// word but hold a place: a mark after them is a break before the next word, not after this one (in 1804, Scott).
  public let breakBefore: Bool
  public let breakAfter: Bool
  /// Character offsets of `text` in the line (straightening apostrophes maps one Character to one, so these are
  /// offsets into the line as given too).
  public let start: Int, end: Int
}

public enum ScanText {
  static let apostrophes: Set<Character> = ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "`", "\u{00B4}"]
  static let dashes: Set<Character> = ["\u{2014}", "\u{2013}", "\u{2015}"]
  /// Phrase edges (v2-a): comma, semicolon, colon, full stop, question and exclamation marks, brackets, an ellipsis
  /// (and dashes, handled with them). Quotation marks alone are not phrase edges.
  static let breakMarks: Set<Character> = [",", ";", ":", ".", "!", "?", ")", "(", "]", "[", "\u{2026}"]

  /// Apostrophe-like marks become "'" (one Character each, so offsets don't move).
  public static func straighten(_ s: String) -> String {
    String(s.map { apostrophes.contains($0) ? "'" : $0 })
  }

  /// Letters make words; so does `&` (the word *and*, v2-e). Digits never do: a printed line number (*shuffled20*,
  /// *none, 315*) or a section number is not a word.
  static func isWordChar(_ c: Character) -> Bool { c.isLetter || c == "&" }

  /// A valid Roman numeral in capitals (I, IV, XIV, LXVIII): a line of nothing else is a heading, not verse.
  static func isRomanNumeral(_ s: String) -> Bool {
    guard !s.isEmpty, s.allSatisfy({ "IVXLCDM".contains($0) }) else { return false }
    let values: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
    var total = 0, prev = 0
    for c in s.reversed() { let v = values[c]!; if v < prev { total -= v } else { total += v; prev = v } }
    // Round trip: only the canonical spelling of its value counts (no IIII, no IC).
    var n = total, out = ""
    for (v, r) in [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
                   (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
      while n >= v { out += r; n -= v }
    }
    return out == s && total > 0
  }

  /// The lines of a window written in one cell (batch-scan's window column): joined with " | " (the extraction
  /// format); failing that, a literal \n, " // ", or " / ". A separator is never looked for inside `focus` (the row's
  /// own line): its text is kept whole first, so a slash in the verse ("and / or") can't split it. " / " is read only
  /// as the separator between lines.
  public static func splitWindow(_ cell: String, focus: String = "") -> [String] {
    let f = focus.trimmingCharacters(in: .whitespaces), keep = "\u{E000}"
    for sep in [" | ", "\\n", " // ", " / "] {
      var c = cell
      if !f.isEmpty && f.contains(sep) { c = c.replacingOccurrences(of: f, with: keep) }
      guard c.contains(sep) else { continue }
      return c.components(separatedBy: sep)
        .map { $0.replacingOccurrences(of: keep, with: f).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
    let t = cell.trimmingCharacters(in: .whitespaces)
    return t.isEmpty ? [] : [t]
  }

  /// Joins a word split across two lines by a trailing hyphen (*king- / dom*): the first word of the next line moves
  /// up to the end of the line before, hyphen and all (the compound rules then read *king-dom* as *kingdom*). Only
  /// when the next line starts with a lower-case letter. Used inside a window, where lines are read together.
  public static func joinSplitWords(_ lines: [String]) -> [String] {
    var out = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    guard out.count > 1 else { return out }
    for i in 0..<(out.count - 1) {
      let a = out[i], b = out[i + 1]
      guard a.hasSuffix("-"), !a.hasSuffix("--"), a.count >= 2,
            a[a.index(a.endIndex, offsetBy: -2)].isLetter, let f = b.first, f.isLetter, f.isLowercase else { continue }
      let head = b.prefix(while: { !$0.isWhitespace })
      let tail = b.dropFirst(head.count).trimmingCharacters(in: .whitespaces)
      // The moved piece keeps its trailing punctuation (a phrase edge) with it.
      out[i] = a + head
      out[i + 1] = tail
    }
    return out.filter { $0.contains(where: { $0.isLetter }) }
  }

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
  /// Clitics printed as their own word ('T is, there 's, They 'd: research/25 fix 4). Smart quotes turn the apostrophe
  /// typed before them, at a line start or after a space, into U+2018 (‘T is, there ‘s), as typeset Gutenberg texts
  /// print it too. A ‘ before one of these, with nothing else in the word, is that apostrophe, never a quotation mark:
  /// no quotation opens on a bare s, d or t.
  static let bareClitics: Set<String> = ["s", "d", "ll", "re", "ve", "m", "t"]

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
      // An ordinal in figures (4th, 21st, 101st) keeps its digits: it is a word (read as one, or unknown). Other
      // digits never make a word.
      if a > s, cs[a - 1].isNumber {
        var a0 = a
        while a0 > s && cs[a0 - 1].isNumber { a0 -= 1 }
        let letters = cs[a..<b].prefix(while: isWordChar)
        if isOrdinalInFigures(String(cs[a0..<a]) + String(letters)) { a = a0 }
      }
      if cs[s..<a].contains(where: { $0 == "'" }) && orig[s..<a].contains("\u{2018}") { quoteOpen = true }
      if a < b, orig[a] == "\u{2018}" {
        // ‘word: a quotation mark unless the letters after it are a front elision (‘tis) or a bare clitic printed as
        // its own word (‘T is, there ‘s, look ‘d: the letters are the whole word).
        let run = cs[(a + 1)..<b].prefix(while: isWordChar)
        let letters = String(run).lowercased()
        let bare = bareClitics.contains(letters) && !cs[(a + 1 + run.count)..<b].contains(where: isWordChar)
        if !frontElided.contains(letters) && !bare { a += 1; quoteOpen = true }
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
        // A number in figures stands for words the scan leaves out: a mark after it ends ITS phrase, not the word
        // before it ("in 1804, Scott": in isn't phrase-final). Only a mark before the figures ends the word before.
        let before = cs[s..<e].firstIndex(where: \.isNumber).map { f in
          cs[s..<f].contains { breakMarks.contains($0) || dashes.contains($0) || $0 == "-" }
        } ?? (lead || trail || dash)
        if before, let last = out.popLast() {
          out.append(ScanToken(text: last.text, breakBefore: last.breakBefore, breakAfter: true, start: last.start, end: last.end))
        }
        pendingBreak = pendingBreak || lead || trail || dash
        continue
      }
      out.append(ScanToken(text: String(cs[a..<b]), breakBefore: pendingBreak || lead, breakAfter: trail || dash, start: a, end: b))
      pendingBreak = trail || dash
    }
    // A heading line, one Roman numeral and at most a full stop (XIV., LIII, I.), has no words. A line of more than
    // one word, or with other punctuation (I! — I, I, I.), is verse: the pronoun I.
    if out.count == 1, isRomanNumeral(out[0].text),
       cs.indices.allSatisfy({ (out[0].start..<out[0].end).contains($0) || cs[$0].isWhitespace || cs[$0] == "." }) {
      return []
    }
    return out
  }

  /// Figures followed by st, nd, rd or th (4th, 101st, 4st): an ordinal written in figures, kept as one word.
  public static func isOrdinalInFigures(_ token: String) -> Bool {
    let t = token.lowercased()
    let digits = t.prefix(while: { $0.isASCII && $0.isNumber })
    return !digits.isEmpty && ["st", "nd", "rd", "th"].contains(String(t.dropFirst(digits.count)))
  }

  /// An ordinal written in figures, 1st to 99th with its own suffix (4th, 21st, 2nd), as words: "fourth",
  /// "twenty-first". Nil for anything else (a bare number, 4st, 101st: such a token is an unknown word).
  public static func ordinalWords(_ token: String) -> String? {
    let t = token.lowercased()
    let digits = t.prefix(while: { $0.isASCII && $0.isNumber })
    let suffix = String(t.dropFirst(digits.count))
    guard (1...2).contains(digits.count), let n = Int(digits), (1...99).contains(n) else { return nil }
    let want = n % 10 == 1 && n != 11 ? "st" : n % 10 == 2 && n != 12 ? "nd" : n % 10 == 3 && n != 13 ? "rd" : "th"
    guard suffix == want else { return nil }
    let ordinal = ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth",
                   "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth",
                   "eighteenth", "nineteenth"]
    let tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
    let tensOrdinal = ["", "", "twentieth", "thirtieth", "fortieth", "fiftieth", "sixtieth", "seventieth", "eightieth",
                       "ninetieth"]
    if n < 20 { return ordinal[n] }
    return n % 10 == 0 ? tensOrdinal[n / 10] : tens[n / 10] + "-" + ordinal[n % 10]
  }

  /// The words of a line, as the hand scans count them.
  public static func words(_ line: String) -> [String] { tokenize(line).map(\.text) }

  /// A passage's text as its lines, for `MeterScanner.scanPassage`: split at \n, \r\n or \r, each ending counted once
  /// (splitting at every newline character would cut \r\n twice and put a blank line, a stanza break, after every line
  /// of a Windows-saved file). A final line ending doesn't make a last empty line; a blank line inside stays (it ends a
  /// stanza).
  public static func lines(_ text: String) -> [String] {
    var out = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
      .components(separatedBy: "\n")
    if out.last == "" { out.removeLast() }
    return out
  }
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
    // v2-b: 'tis / 'twas with or without the apostrophe (CMUdict has twas, as Moore's "Twas the night" prints it).
    "tis", "twas", "twere", "twill", "'twould", "twould", "there's",
    "shall", "shalt", "should", "shouldst", "would", "wouldst", "could", "couldst", "canst", "wilt", "mayst",
    "mightst", "must", "ere", "lest", "whilst", "while", "when", "whence", "whither", "whereof", "o'er",
    "'gainst", "'mid", "'midst", "'mong", "'mongst", "'neath", "'twixt", "'tween", "till", "since", "upon", "into",
    // v2-b: vocative and exclamatory O and oh are function words.
    "o", "oh",
  ]
  /// v2-b: always content words, whatever the tagger says (it tags how and why as pronouns, now as an interjection):
  /// the adverbs now, then, here, how, why, too, and the interjections other than O / oh. (there and so: see
  /// `isFunction`.)
  static let content: Set<String> = ["now", "then", "here", "how", "why", "too", "lo", "ah", "alas", "hark", "ho", "no",
                                     "yes", "not", "all", "each", "both", "some", "such", "none", "own", "more",
                                     "most", "much", "self", "yon"]
  // research/25 fix 2: one and where are decided by rule (`isFunction`), no longer by these lists.
  /// Forms of be, do and have and the modals: interrogative where opens its clause on one of these (Where are the
  /// songs; where is he; where shall I go).
  static let whereInversion: Set<String> = [
    "is", "are", "was", "were", "am", "art", "wast", "wert", "'s", "do", "does", "did", "doth", "dost", "didst",
    "have", "has", "had", "hath", "hast", "hadst", "shall", "shalt", "should", "shouldst", "will", "wilt", "would",
    "wouldst", "can", "canst", "could", "couldst", "may", "mayst", "might", "must",
  ]
  /// Modals and auxiliaries after which one is the generic pronoun (One could see, one may, one must).
  static let genericOneVerbs: Set<String> = [
    "could", "would", "should", "may", "might", "must", "can", "cannot", "can't", "will", "shall", "need", "dare",
    "ought", "mayst", "canst", "couldst", "wouldst", "shouldst", "does", "did", "doth", "hath", "has", "had",
  ]
  /// Determiners and quantifiers that make one a numeral or a noun (the one, this one, each one, no one, every one).
  static let oneDeterminers: Set<String> = ["the", "th'", "a", "this", "that", "each", "every", "no", "any", "some",
                                            "which", "what", "such", "my", "thy", "his", "her", "our", "your", "their"]
  /// Words that make the one after them the emphatic numeral, not the generic pronoun, even before a modal: not one
  /// would stay, only one can win, scarce one could, all but one could (but inside its phrase; a but that opens it is
  /// the conjunction: But one could see …).
  static let oneNumeralBefore: Set<String> = ["not", "only", "just", "scarce", "scarcely", "hardly", "nearly", "almost",
                                              "never", "ne'er", "save", "except"]
  /// Words after which save means "except", a conjunction or preposition (Save that from yonder …, Save where the
  /// Beetle wheels, save when, save only): no object of the verb save can start with them.
  static let saveExcept: Set<String> = ["that", "where", "when", "whence", "whither", "while", "whilst", "what", "only",
                                        "as", "for", "but", "where'er", "when'er", "wherever", "whenever"]
  /// Adverb particles the tagger reads as prepositions (fix 3): down, up, out, off, on, in, by, round, forth.
  static let particles: Set<String> = ["down", "up", "out", "off", "on", "in", "by", "round", "forth"]
  /// Prepositions after which a particle is an adverb (down upon, out of, up to, round about, in at).
  static let particleFollowers: Set<String> = [
    "upon", "on", "onto", "into", "unto", "to", "in", "at", "from", "with", "through", "thro'", "thro", "o'er", "over",
    "under", "among", "amid", "amidst", "across", "along", "against", "before", "behind", "beneath", "below", "beside",
    "beyond", "between", "toward", "towards", "of", "till", "until", "about", "around", "within", "without",
  ]
  /// Words that may open a clause before a fronted particle (Then up an' spake, And down came the rain).
  static let clauseOpeners: Set<String> = ["then", "and", "but", "so", "now", "or", "when", "while", "till"]
  /// Past participles and archaic past tenses that the tagger often reads as nouns or adjectives (have trod, had
  /// spake, hath writ, have fállen): after a form of have they make it an auxiliary (fix 1). Nouns that would read
  /// as objects (rose, saw, ground) are left out.
  static let irregularParticiples: Set<String> = [
    "trod", "trodden", "fallen", "spake", "spoke", "spoken", "wrought", "writ", "written", "smote", "smitten", "slain",
    "slew", "sown", "sewn", "strewn", "strown", "borne", "born", "torn", "worn", "sworn", "shorn", "drunk", "drunken",
    "sunk", "sunken", "shrunk", "stung", "sung", "sprung", "flung", "swung", "wrung", "clung", "hung", "rung", "begun",
    "run", "won", "spun", "shone", "gone", "done", "seen", "been", "given", "forgiven", "taken", "mistaken", "forsaken",
    "shaken", "broken", "chosen", "frozen", "stolen", "woken", "risen", "arisen", "driven", "striven", "ridden",
    "hidden", "hid", "bidden", "forbidden", "bitten", "beaten", "eaten", "eat", "swollen", "grown", "blown", "flown",
    "known", "shown", "thrown", "drawn", "withdrawn", "laid", "paid", "said", "made", "heard", "kept", "slept", "wept",
    "swept", "crept", "felt", "dealt", "dreamt", "meant", "sent", "spent", "lent", "bent", "rent", "built", "girt",
    "gilt", "burnt", "learnt", "spilt", "spelt", "left", "lost", "taught", "caught", "sought", "brought", "bought",
    "fought", "thought", "told", "sold", "held", "beheld", "upheld", "withheld", "found", "bound", "wound", "stood",
    "understood", "withstood", "got", "gotten", "forgot", "forgotten", "begot", "begotten", "shod", "fled", "bled",
    "fed", "led", "misled", "sped", "wed", "met", "set", "let", "put", "cut", "hit", "shut", "cast", "hurt", "burst",
    "slid", "bid", "rid", "lit", "sat", "sate", "spat", "shot", "clad", "wist", "holpen", "molten", "graven", "laden",
    "hewn", "mown", "sawn", "wove", "woven", "clove", "cloven", "drove", "rode", "strove", "throve", "thriven", "wrote",
    "froze", "chose", "broke", "awoke", "tore", "wore", "swore", "began", "ran", "sang", "rang", "sank", "shrank",
    "drank", "sprang", "swam", "came", "become", "overcome", "knew", "grew", "threw", "blew", "flew", "drew", "dwelt",
    "knelt", "leapt", "slunk", "stuck", "struck", "stricken", "strung", "wrapt", "rapt",
  ]
  /// Pronouns whose -'d is had / would (they'd, I'd), not a past participle.
  static let dContractionHosts: Set<String> = ["i", "you", "he", "she", "we", "they", "it", "who", "thou", "ye", "that",
                                               "there"]
  /// Objects after which do is the main verb, not an auxiliary (do battle, did homage, doth good, do nothing).
  static let doObjects: Set<String> = [
    "battle", "homage", "penance", "justice", "reverence", "honour", "honor", "service", "duty", "good", "harm",
    "wrong", "right", "ill", "evil", "mischief", "violence", "obeisance", "credit", "nothing", "naught", "nought",
    "aught", "ought", "something", "anything", "everything", "business", "work", "worship", "murder", "sin", "likewise",
    "otherwise", "thus", "as", "well", "less", "little", "enough", "none",
  ]

  /// Does word `j` look like a past participle or past tense by rule (fix 1)? `w`: the normalised token; `base`: the
  /// dictionary form it was read as (fállen → fallen, toil'd → toiled); `built`: its built mark, if any. -'d and -èd
  /// count; so does an -ed word whose CMUdict reading is a regular past (-ed silent, or sounded after t / d: wanted),
  /// not an -ed adjective (wicked, naked, sacred, hundred), and an archaic -t past (dropt).
  static func looksParticiple(_ w: String, base: String, built: String?, _ d: PronouncingDictionary) -> Bool {
    if irregularParticiples.contains(w) || irregularParticiples.contains(base) { return true }
    if w.hasSuffix("'d"), w.count >= 4, !dContractionHosts.contains(String(w.dropLast(2))) { return true }
    if w.hasSuffix("èd") { return true }
    if built?.contains("archaic -t past") == true { return true }
    for x in [w, base] where x.hasSuffix("ed") && x.count >= 4 && !x.hasSuffix("eed") && x.allSatisfy(\.isLetter) {
      guard let p = d.pronunciations(of: x)?.first else { return true }   // not in CMUdict: built by rule as -ed
      let ph = p.phones
      guard let last = ph.last, last.base == "D" || last.base == "T" else { return false }
      if ph.count >= 3, ph[ph.count - 2].isVowel, ph[ph.count - 2].stress == .unstressed {
        return ph[ph.count - 3].base == "T" || ph[ph.count - 3].base == "D"
      }
      return true
    }
    return false
  }
  /// Words after which a form of be opens an inverted clause ("and is there", "but was there"), as at a phrase start.
  static let invertingConjunctions: Set<String> = ["and", "but", "or", "nor", "yet", "for"]
  static let be: Set<String> = ["is", "are", "was", "were", "be", "been", "am", "art", "wast", "wert", "'tis", "'twas",
                                "tis", "twas"]
  /// Existential there (v2-b): before a form of be, come or lie ("there was", "there came", "there lay the steed").
  static let thereVerbs: Set<String> = ["is", "are", "was", "were", "be", "been", "am", "'tis", "'twas", "come", "comes",
                                        "came", "coming", "cometh", "lie", "lies", "lay", "lying", "lain", "lieth", "'s"]
  /// Words that can be either; NLTagger's lexical class decides.
  static let ambiguous: Set<String> = [
    "down", "up", "out", "off", "on", "in", "by", "near", "past", "round", "like", "but", "so", "there", "yet",
    "save", "over", "before", "after", "about", "above", "below", "along", "beyond", "within", "without",
  ]
  static let modals: Set<String> = ["will", "can", "may", "might"]
  /// Words that open a noun phrase (after a preposition such as like): articles, possessives, demonstratives,
  /// quantifiers, object pronouns.
  static let npStart: Set<String> = ["a", "an", "the", "th'", "my", "thy", "thine", "mine", "his", "her", "its", "our",
                                     "your", "their", "this", "that", "these", "those", "some", "any", "every", "each",
                                     "no", "one", "two", "three", "all", "both", "such", "many", "much", "me", "thee",
                                     "him", "us", "them", "you", "ye", "it", "what", "whose", "yon", "yonder"]
  /// Subject pronouns and auxiliaries: like after these is the verb.
  static let likeVerbBefore: Set<String> = ["i", "thou", "he", "she", "we", "you", "ye", "they", "who", "would", "should",
                                            "could", "might", "may", "must", "shall", "will", "do", "does", "did", "dost",
                                            "doth", "to", "not", "never", "men", "they'd", "i'd"]
  static let subjectPronouns: Set<String> = ["i", "thou", "he", "she", "we", "you", "ye", "they", "it", "that"]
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
  /// Conventions 3 and 4 with v2-b. Degree adverbs (so fair, too late, more lovely) are content words, as v2-b says;
  /// off the beat beside the stressed word they modify, rule 4 demotes them.
  /// `starts[k]`: word k opens a phrase (line start or after punctuation); empty when not known.
  /// `participle[k]`: word k looks like a past participle or past tense by rule (`looksParticiple`); empty when not
  /// known.
  ///
  /// Rules come before the tagger wherever the conventions say what a word is (research/25): auxiliary have and do
  /// (fix 1), generic one and interrogative where (fix 2), adverb particles (fix 3). NLTagger still decides the rest
  /// (a noun or verb after an auxiliary, a preposition left over, …). Its output may change between macOS versions,
  /// so a scan that depends on it holds for this OS build only.
  static func isFunction(_ i: Int, words: [String], raw: [String], tags: [NLTag?], phraseStart: Bool = false,
                         starts: [Bool] = [], participle: [Bool] = [], endsPhrase: Bool = false,
                         ends: [Bool] = []) -> Bool {
    let w = words[i], tag = tags[i]
    let next = i + 1 < words.count ? words[i + 1] : nil
    func edge(_ k: Int) -> Bool { k == 0 || (k < starts.count && starts[k]) }
    func opensPhrase(_ k: Int) -> Bool { k == 0 || (k < starts.count && starts[k]) || phraseStart && k == i }
    if function.contains(w) { return true }
    if content.contains(w) { return false }
    if w == "one" {
      // Fix 2: the generic pronoun (One could see he was wise) is a function word; a numeral or noun (one by one,
      // One more Unfortunate, the one) stays a content word.
      // Not one would stay, only one can win: the numeral, emphatic, even before a modal.
      let prev = i > 0 ? words[i - 1] : ""
      let numeral = oneDeterminers.contains(prev)
        || (!edge(i) && (oneNumeralBefore.contains(prev) || (prev == "but" && !edge(i - 1))))
      if let n = next, i + 1 < words.count, !edge(i + 1), genericOneVerbs.contains(n), !numeral { return true }
      return false
    }
    if w == "where" {
      // Fix 2: interrogative where is an adverb, a content word (v2-b): it opens its phrase (or follows and / but /
      // or there) before a form of be, do or have or a modal (Where are the songs; Ay, where are they?), or is a
      // whole phrase that ends the line (… but where?). Relative and conjunctive where stays a function word (where
      // the mountains, Where ignorant armies clash, every where), even set off by commas (Where, in a secret aisle
      // beneath, …: the comma alone can't tell a question from a relative clause).
      let opens = opensPhrase(i) || (i > 0 && invertingConjunctions.contains(words[i - 1]) && opensPhrase(i - 1))
      if opens {
        if let n = next, !edge(i + 1), whereInversion.contains(n) { return false }
        if next == nil { return false }
        // Where said twice (Where, where was Roderick then!): the first is the second's word, a question or not.
        if next == "where" {
          return isFunction(i + 1, words: words, raw: raw, tags: tags, phraseStart: edge(i + 1), starts: starts,
                            participle: participle, endsPhrase: endsPhrase, ends: ends)
        }
      }
      return true
    }
    // Exclamative what (what a …) is a content word (v2-b); otherwise what is a pronoun or determiner.
    if w == "what" { return !(next == "a" || next == "an") }
    if w == "there" {
      // Existential there (v2-b): before a form of be, come or lie, past not / never / a modal (there will be).
      var j = i + 1
      while j < words.count && j <= i + 2 && (["not", "never", "ne'er"].contains(words[j]) || modals.contains(words[j])
              || ["shall", "should", "would", "must", "could"].contains(words[j])) { j += 1 }
      if j < words.count, thereVerbs.contains(words[j]) { return true }
      // Or after a form of be that opens an inverted clause (Is there balm, Was there a man, and is there one): the
      // be-form at a phrase start or after a conjunction. After a subject it is the place adverb, a content word
      // (thou art there, I was there, he will be there).
      if i > 0, be.contains(words[i - 1]) {
        let k = i - 1
        let opens = k == 0 || (k < starts.count && starts[k]) || (k > 0 && invertingConjunctions.contains(words[k - 1]))
        if opens { return true }
      }
      return false
    }
    if w == "so" {
      // so before a clause (so that, so I) or opening one at a line start before a subject is the conjunction;
      // otherwise the adverb (so fair, so long, so as, and so).
      if let n = next { return n == "that" || subjectPronouns.contains(n) && phraseStart }
      return false
    }
    if w == "like" {
      // A preposition when the tagger says so, when it opens a phrase (Like the leaves …: the tagger calls it an
      // interjection there), or before a noun phrase unless a subject or auxiliary comes before it (I like the …).
      if tag == .preposition || tag == .conjunction { return true }
      guard let n = next else { return false }
      if phraseStart { return true }
      let prev = i > 0 ? words[i - 1] : ""
      return !likeVerbBefore.contains(prev) && (npStart.contains(n) || tags[i + 1] == .noun || tags[i + 1] == .adjective)
    }
    if w == "need" || w == "dare" {
      // Modal need / dare: need not have, dare not go (no -s, a bare verb after not).
      if next == "not", i + 2 < words.count, tags[i + 2] == .verb || have.contains(words[i + 2]) || be.contains(words[i + 2]) { return true }
      return false
    }
    if ambiguous.contains(w) {
      // Particles and adverbs (up in "girded up", on in "lived on") are content; prepositions are function.
      // Fix 3: rules first. By and by is one adverb (both by are content words); a particle right before another
      // preposition (down upon, out of, round about) is an adverb; so is one before and + a verb (Then up an' spake)
      // or one that opens its clause before its verb (Up rose the sun). Otherwise the tagger decides.
      if particles.contains(w), particleIsAdverb(i, words: words, tags: tags, starts: starts, participle: participle,
                                                 endsPhrase: endsPhrase, ends: ends) {
        return false
      }
      // At the start of a line or phrase, but / yet join clauses (conjunctions); elsewhere the tagger decides.
      if w == "but" || w == "yet" { return phraseStart || tag != .adverb }
      // save meaning "except" (Save that …, Save where …, save when): a conjunction or preposition whatever the tagger
      // says (it reads a save opening the line as the verb); before anything else the tagger decides.
      if w == "save" {
        if let n = next, !edge(i + 1), saveExcept.contains(n) { return true }
        return tag == .preposition || tag == .conjunction
      }
      return tag == .preposition || tag == .conjunction || tag == .determiner || tag == .pronoun
    }
    if modals.contains(w) {
      let capitalised = raw[i].first?.isUppercase == true && i > 0
      return !(tag == .noun || capitalised)
    }
    if have.contains(w) || doVerbs.contains(w) {
      return isAuxiliary(i, words: words, raw: raw, tags: tags, starts: starts, participle: participle)
    }
    return functionTag(tag)
  }

  /// Forms of put and take, whose particle stays an adverb before the object (put on his clothes, took off his hat,
  /// take up thy bed): phrasal verbs, not a verb and a preposition.
  static let phrasalPutTake: Set<String> = ["put", "puts", "putting", "puttest", "putteth", "take", "takes", "took",
                                            "taken", "taking", "takest", "taketh", "tookest", "ta'en"]
  /// Particles that make a phrasal verb with put and take.
  static let phrasalParticles: Set<String> = ["on", "off", "up", "down", "out"]

  /// Fix 3: is particle `i` (down, up, out, …) an adverb by rule? By and by; right before another preposition (with
  /// no punctuation between: down upon, out of, up to); before and / an' / & and a verb (up an' spake, sate down and
  /// wept); or opening its clause (at a phrase start, or after then / and / but …) right before a verb (Up rose the
  /// sun, And down came the rain). A verb here: tagged as one (not an -ing form, which a preposition can govern: in
  /// seeking, by being), or a past form by rule; but not a participle in -ed / -en / -n before a noun or adjective,
  /// which is an adjective (In faded robes, On bended knee, In hidden caves: prepositions). Also an adverb: a particle
  /// that ends its phrase, with punctuation after it (rung out, / come in!), since a preposition needs its object
  /// (`ends`: punctuation follows each word, `ScanToken.breakAfter`, which a number in figures between keeps off the
  /// word before it: in 1804, Scott; with no `ends`, the next word's phrase start, and `endsPhrase` for the line's
  /// last word); out before a noun phrase (poured out his soul: out
  /// isn't a preposition but in out of); and on / off / up / down / out after put or take before its object (put on
  /// his clothes). False means the rules don't say; the tagger then decides.
  static func particleIsAdverb(_ i: Int, words: [String], tags: [NLTag?], starts: [Bool], participle: [Bool],
                               endsPhrase: Bool = false, ends: [Bool] = []) -> Bool {
    let w = words[i], n = words.count
    func edge(_ k: Int) -> Bool { k == 0 || (k < starts.count && starts[k]) }
    func verb(_ k: Int) -> Bool {
      guard k < n, !edge(k) else { return false }
      if k < participle.count && participle[k] { return true }
      return tags[k] == .verb && !words[k].hasSuffix("ing") && !be.contains(words[k])
    }
    /// A participle form (-ed, -'d, -èd, -en, -wn, -rn) right before a noun or adjective: used as an adjective.
    func attributive(_ k: Int) -> Bool {
      let x = words[k]
      guard ["ed", "'d", "èd", "en", "wn", "rn"].contains(where: { x.hasSuffix($0) }), k + 1 < n, !edge(k + 1) else { return false }
      return tags[k + 1] == .noun || tags[k + 1] == .adjective
    }
    if w == "by" {
      if i + 2 < n, words[i + 1] == "and", words[i + 2] == "by", !edge(i + 1), !edge(i + 2) { return true }
      if i >= 2, words[i - 1] == "and", words[i - 2] == "by", !edge(i - 1), !edge(i) { return true }
      return false   // by + a preposition or a verb: the tagger decides (by in "stood by" is rare in verse)
    }
    // Ending its phrase, punctuation after it: no object follows, so not a preposition.
    if i < ends.count ? ends[i] : (i + 1 < n ? edge(i + 1) : endsPhrase) { return true }
    guard i + 1 < n else { return false }
    if particleFollowers.contains(words[i + 1]) { return true }
    if ["and", "an'", "&"].contains(words[i + 1]) && verb(i + 2) { return true }
    // out before a noun phrase is the particle (poured out his soul), except in the compound preposition from out (from
    // out my heart).
    if w == "out" && npStart.contains(words[i + 1]) && !(i > 0 && !edge(i) && words[i - 1] == "from") { return true }
    if phrasalParticles.contains(w), i > 0, !edge(i), phrasalPutTake.contains(words[i - 1]),
       npStart.contains(words[i + 1]) || tags[i + 1] == .determiner { return true }
    // Opening its clause: only clause openers (then, and, but, …) between the phrase start and the particle.
    var k = i - 1
    while k >= 0 && !edge(k + 1) && clauseOpeners.contains(words[k]) { k -= 1 }
    if edge(k + 1) && verb(i + 1) && !attributive(i + 1) { return true }
    return false
  }

  /// Fix 1: is have / do (word `i`) an auxiliary? Past not / never, a subject pronoun (did he ride), adverbs (doth
  /// safely trust), and for have an adjective too (Have fáir fállen), up to three words, with no punctuation between,
  /// the next word decides. After have: a verb by the tagger, or a past participle by rule (`looksParticiple`: have
  /// trod, have toil'd, hath writ). After do: a verb by the tagger, or any word that can be a bare verb (doth know,
  /// did ride: the tagger often reads these as nouns), that is, not a function word, adjective, number, word in -s or
  /// do's common objects (did homage, do nothing). A main-verb have or do (have a care, do it, I did,) stays a content
  /// word. The tagger's output may change between macOS versions; these rules don't.
  ///
  /// Periphrastic do in verse also puts a whole noun phrase or prepositional phrase before its verb (Then did the
  /// little Maid reply; Oft did the Harvest to their Sickle yield; The Owl does to the Moon complain), and the tagger
  /// misreads the verb that ends the phrase (reply as an adverb, yield as a noun, unroll as an adjective). So do is
  /// also an auxiliary (`doBeforePhrase`) when a determiner or preposition follows it and the phrase ends, after a
  /// noun, on one more word that can be a bare verb; and when the word after the skips (did ne'er unroll;) ends its
  /// phrase and can be a bare verb, even tagged adjective.
  static func isAuxiliary(_ i: Int, words: [String], raw: [String] = [], tags: [NLTag?], starts: [Bool],
                          participle: [Bool]) -> Bool {
    let isDo = doVerbs.contains(words[i])
    func edge(_ k: Int) -> Bool { k < starts.count && starts[k] }
    func participleAt(_ k: Int) -> Bool { k < participle.count && participle[k] }
    var j = i + 1, skipped = 0
    while j < words.count && !edge(j) {
      let x = words[j], t = tags[j]
      if t == .verb || participleAt(j) { return true }
      let adverb = t == .adverb || (x.count >= 5 && x.hasSuffix("ly") && t != .noun && t != .adjective)
      let adjective = !isDo && t == .adjective
      guard skipped < 3, skipForAux.contains(x) || adverb || adjective else { break }
      j += 1; skipped += 1
    }
    guard isDo, j < words.count, !edge(j) else { return false }
    let x = words[j], t = tags[j]
    // do + a noun phrase or a prepositional phrase, then the verb that ends the phrase.
    if (npStart.contains(x) && !objectPronouns.contains(x)) || t == .determiner || t == .preposition {
      return doBeforePhrase(j, words: words, raw: raw, tags: tags, starts: starts, participle: participle)
    }
    // do + a bare verb the tagger missed.
    if function.contains(x) || npStart.contains(x) || doObjects.contains(x) || content.contains(x) { return false }
    // A word that ends its phrase (did ne'er unroll;) is the verb even when the tagger calls it an adjective.
    let last = j + 1 < words.count ? edge(j + 1) : true
    if t == .adjective && !(last && bareVerbForm(x)) { return false }
    if t == .number || t == .preposition || t == .conjunction || t == .determiner || t == .pronoun
      || t == .particle || t == .interjection { return false }
    if x.hasSuffix("s") && !x.hasSuffix("ss") && !x.hasSuffix("us") && !x.hasSuffix("is") { return false }
    return x.first?.isLetter == true
  }

  /// Object pronouns that open no subject (did him wrong, do them good): after do they are its object.
  static let objectPronouns: Set<String> = ["me", "thee", "him", "us", "them", "you", "ye", "it"]
  /// Adverbs that end a phrase after do's object (did the deed again, did the work alone): not a verb.
  static let phraseEndAdverbs: Set<String> = [
    "again", "anew", "alone", "away", "aright", "amiss", "apart", "aside", "afar", "ago", "back", "home", "today",
    "tonight", "tomorrow", "yesterday", "forth", "once", "twice", "thrice", "first", "last", "best", "better", "worse",
    "too", "so", "still", "yet", "ever", "never", "ne'er", "e'er", "here", "there", "then", "now", "well", "indeed",
    "instead", "together", "likewise", "otherwise", "thus", "since", "before", "after", "long", "fast", "hard", "soon",
    "late", "early", "aloud", "alike", "abroad", "below", "above", "within", "without", "unseen", "unknown",
  ]
  /// Can `x` be a bare verb (the base form after do)? Letters only, no -s plural or third person, no -ly, -ed or -ing,
  /// no nominal suffix (-ness, -ment, -tion …), and no word that is a function word, a quantifier, a common adverb
  /// or one of do's objects.
  static func bareVerbForm(_ x: String) -> Bool {
    guard x.count >= 2, x.allSatisfy({ $0.isLetter || $0 == "'" }), x.first?.isLetter == true else { return false }
    if function.contains(x) || npStart.contains(x) || content.contains(x) || doObjects.contains(x)
      || skipForAux.contains(x) || phraseEndAdverbs.contains(x) { return false }
    if x.hasSuffix("s") && !x.hasSuffix("ss") && !x.hasSuffix("us") && !x.hasSuffix("is") { return false }
    // -ly is an adverb's ending, except in the verbs reply, apply, supply, comply, imply, multiply, rely, ally, rally …
    if x.hasSuffix("ly") && !x.hasSuffix("ply") && !lyVerbs.contains(x) { return false }
    for suffix in ["ed", "'d", "ing", "ness", "ment", "ments", "tion", "sion", "ity", "ance", "ence", "ship", "hood",
                   "dom", "ful", "less", "ous"] where x.hasSuffix(suffix) && x.count > suffix.count + 2 { return false }
    return true
  }
  /// Verbs in -ly other than -ply (reply, apply …): not adverbs.
  static let lyVerbs: Set<String> = ["rely", "fly", "ally", "dally", "sally", "tally", "rally", "bully", "sully", "belly"]

  /// do + a phrase opening at `j` with a determiner or a preposition: an auxiliary when the phrase (no punctuation
  /// inside) runs at least three words and ends on a word that can be a bare verb (`bareVerbForm`, not tagged as an
  /// adjective, number or function word) right after a noun (tagged as one, or written with a capital inside the line,
  /// as 18th-century printing capitalises nouns): did the little Maid reply, does to the Moon complain. A phrase that
  /// ends on its own noun (did his duty, did the deed, did the work of ten) leaves do the main verb.
  static func doBeforePhrase(_ j: Int, words: [String], raw: [String], tags: [NLTag?], starts: [Bool],
                             participle: [Bool]) -> Bool {
    func edge(_ k: Int) -> Bool { k < starts.count && starts[k] }
    var e = j
    while e + 1 < words.count && !edge(e + 1) { e += 1 }
    guard e >= j + 2 else { return false }
    let v = words[e], h = e - 1
    guard bareVerbForm(v), !(e < participle.count && participle[e]) else { return false }
    if let t = tags[e], [.adjective, .number, .pronoun, .determiner, .preposition, .conjunction, .particle].contains(t) {
      return false
    }
    let head = words[h]
    guard h > j, !function.contains(head), !npStart.contains(head), !head.hasSuffix("'s"), !head.hasSuffix("s'") else {
      return false
    }
    let capital = h < raw.count && raw[h].first?.isUppercase == true && (e >= raw.count || raw[e].first?.isUppercase != true)
    return tags[h] == .noun || capital
  }

  /// Accented letters folded (á → a, è → e, ï → i), one Character for one, so the folded line has the same offsets.
  /// A letter that wouldn't fold to exactly one Character is kept.
  static func foldAccents(_ s: String) -> String {
    guard s.contains(where: PronouncingDictionary.hasDiacritic) else { return s }
    return String(s.map { c -> Character in
      guard PronouncingDictionary.hasDiacritic(c) else { return c }
      let f = String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US"))
      return f.count == 1 ? f.first! : c
    })
  }

  /// NLTagger's lexical class for each token (the tag at the token's first letter).
  static func tags(_ straightLine: String, tokens: [ScanToken]) -> [NLTag?] { partTags(straightLine, tokens: tokens).first }

  /// For each token, the tag at its first letter and the tag of its last hyphen-separated part (the tagger reads the
  /// parts of dead-leaf as dead / leaf; for a word with no hyphen the two can only differ by accident).
  static func partTags(_ straightLine: String, tokens: [ScanToken]) -> (first: [NLTag?], last: [NLTag?]) {
    let tagger = NLTagger(tagSchemes: [.lexicalClass])
    // The poet's accent marks (fáir fállen, Whát) make the tagger read words as nouns: it reads the line with them
    // folded (research/25, fix 1). Each letter folds to one letter, so offsets don't move.
    let s = foldAccents(straightLine)
    tagger.string = s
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
    let first = tokens.map { t -> NLTag? in
      var first = t.start
      while first < t.end && !cs[first].isLetter && !cs[first].isNumber { first += 1 }
      return spans.first { $0.0 <= first && first < $0.1 }?.2 ?? spans.first { $0.0 < t.end && $0.1 > t.start }?.2
    }
    let last = tokens.enumerated().map { k, t -> NLTag? in
      guard let h = cs[t.start..<t.end].lastIndex(of: "-"), h + 1 < t.end else { return first[k] }
      return spans.first { $0.0 <= h + 1 && h + 1 < $0.1 }?.2 ?? first[k]
    }
    return (first, last)
  }
}

// MARK: - Word options (lexical stress and elision)

/// One syllable of a word option before the meter: stress from CMUdict, or a monosyllable whose class decides.
enum SylSpec: Hashable {
  case primary, secondary, unstressed
  case mono            // the whole word is one syllable: class from word lists and the tagger
  case monoContent, monoFunction   // one-syllable readings whose class is already known
  /// A polysyllable read in one syllable by an elision (crying as cry'ing, fire as one syllable, heav'n, e'er): placed
  /// like `mono` (by its word class), but a content word keeps its primary stress, so it is never demoted (rule 2;
  /// research/25 fix 6).
  case monoElided
  case unknown
  /// The poet's acute or grave accent on this syllable (v2-e: Márgarét, áre): a primary stress no rule moves.
  case accent
}

struct WordOption: Hashable {
  var specs: [SylSpec]
  var cost: Double
  var note: String?
  /// What kind of choice `note` records (an elision, a sounded -ed, a derivation rule's note).
  var noteKind: Deviation.Kind = .elision
  /// A reading other than the word's default, reported on its own (kind `.variant`) so the beat view can find it:
  /// a CMUdict pronunciation other than the first ("variant: desolate as D EH1 S AH0 L EY2 T"), a noun / verb stress
  /// pattern picked by the tagger, or a compound's stress against the compound rule. Nil for the default reading.
  var variant: String? = nil
  /// th' / t' / i' (and the / to by synaloepha): joins the next word's first syllable.
  var proclitic = false
  var reading: String
  /// A neutral two-syllable preposition or conjunction (v2-c): `specs` is its speech stress, but either syllable takes
  /// the beat at no cost.
  var neutral = false
  /// A hyphenated compound's reading: main stress on the last part (true) or the first (false); nil otherwise.
  var compoundLast: Bool? = nil
  /// The syllables' specs before the poet's accent marks were applied (`Lexicon.withAccents`), so a syllable keeps
  /// its CMUdict stress and word class lexically while its mark follows the accent. Nil when no accent applies.
  var lexical: [SylSpec]? = nil
}

struct WordLex {
  var options: [WordOption]
  var unknown: Bool
  var reading: String
  /// The word used for the function-word lists (stem of an inflected form: canst → can).
  var base: String
  /// In CMUdict, but with no vowel (hmm, shh): shown as ? like an unknown word.
  var noVowel = false
  /// Not in CMUdict as spelled, built from parts by a rule: "wedding-guest = wedding + guest" (convention 10).
  var built: String? = nil
  /// A hyphenated compound built from its parts: the parts as written, for the compound stress rule.
  var compoundParts: [String]? = nil
  /// Its last part was found only with its accents folded (a foreign word or name: Grand-Pré).
  var compoundLastFolded = false
  /// A compound written solid (whitebeam = white + beam, fix 5): the tagger can't see its parts, so the compound rule
  /// reads it from its first part alone (`MeterScanner.compoundStressLast`).
  var compoundClosed = false
}

/// A reading derived by rule from a word CMUdict has: its stress patterns (first = main), what it was read as.
struct Derived {
  var reading: String
  var base: String
  var stresses: [[Stress]]
  var note: String
  /// The derived word's phones, where the rule builds them (a possessive), so the syncope rules apply (heaven's).
  var prons: [Pronunciation]? = nil
  /// The built mark: the word and its parts ("stoppeth = stop + -eth").
  var built: String
  /// A polysyllable with a syllable dropped where the text marks it (heav'n, e'er, 'gainst): a reading left with one
  /// syllable keeps its stress (`SylSpec.monoElided`, fix 6).
  var shortened = false
}

enum Lexicon {
  static let sibilantEnds: Set<String> = ["S", "Z", "SH", "ZH", "CH", "JH"]
  static let vowelLetters: Set<Character> = ["a", "e", "i", "o", "u"]

  /// Stresses → syllable specs. A word with two primary stresses (foregone, CMUdict 1 1) gets two flexible stresses;
  /// a word with no primary takes its first secondary as primary. `keepPrimary`: a polysyllable read in one
  /// syllable (heaven as heav'n) keeps its stress (convention 2) instead of becoming a free monosyllable. `elided`: the
  /// one syllable left of a polysyllable shortened by elision (`SylSpec.monoElided`: never demoted).
  static func specs(_ st: [Stress], keepPrimary: Bool = false, elided: Bool = false) -> [SylSpec] {
    if st.count == 1 {
      if keepPrimary && st[0] != .unstressed { return [.primary] }
      return elided && st[0] != .unstressed ? [.monoElided] : [.mono]
    }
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

  /// `vowel`: which vowel (0-based, among the word's vowels) the shorter reading drops.
  struct Syncope { let stresses: [Stress]; let cost: Double; let note: String; let keepPrimary: Bool; var vowel = -1 }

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
        out.append(Syncope(stresses: without(i + 1), cost: 0.15, note: "\(word): \(sylls) (vowel + r merged)", keepPrimary: false, vowel: n + 1))
      }
      // every, glittering, memory, dangerous: ER0 straight into an unstressed vowel → the ER0 is not a syllable.
      if v.base == "ER", v.stress == .unstressed, let nx = next, nx.isVowel, nx.stress == .unstressed {
        out.append(Syncope(stresses: without(i), cost: 0.3, note: "\(word): \(sylls) (syncope)", keepPrimary: true, vowel: n))
      }
      // glorious, various, envious, radiant: IY0 / IH0 gliding into an unstressed vowel.
      if (v.base == "IY" || v.base == "IH"), v.stress == .unstressed, n > 0, let nx = next, nx.isVowel, nx.stress == .unstressed {
        out.append(Syncope(stresses: without(i), cost: 0.35, note: "\(word): \(sylls) (glide)", keepPrimary: true, vowel: n))
      }
      // being, doing, dying: stressed vowel straight into -ing.
      if v.stress != .unstressed, let nx = next, nx.base == "IH", nx.stress == .unstressed, i + 2 == ph.count - 1, ph[i + 2].base == "NG" {
        out.append(Syncope(stresses: without(i + 1), cost: 0.5, note: "\(word): \(sylls) (-ing merged)", keepPrimary: false, vowel: n + 1))
      }
    }
    // heaven, even, given, seven: unstressed vowel + N after V, at the end of the word or before an inflection
    // (heavens, heaven's, heavenly, heavenward).
    if let nk = ph.indices.last(where: { ph[$0].base == "N" }), nk >= 2, ph[nk - 1].isVowel, ph[nk - 1].stress == .unstressed,
       ph[nk - 2].base == "V", enInflections.contains(ph[(nk + 1)...].map(\.symbol)) {
      out.append(Syncope(stresses: without(nk - 1), cost: 0.3, note: "\(word): \(sylls) (syncope of -en)", keepPrimary: true,
                         vowel: vowels.firstIndex(of: nk - 1) ?? -1))
    }
    return out
  }
  /// The phones `derive`'s inflections add to a CMUdict stem (an unstressed syllable, or none for -s and -st).
  static let inflectionPhones: [String: String] = [
    "eth": "IH0 TH", "est": "IH0 S T", "st": "S T", "s": "Z", "ing": "IH0 NG", "ly": "L IY0", "ness": "N AH0 S",
    "less": "L AH0 S", "er": "ER0", "ers": "ER0 Z",
  ]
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

  /// Options from CMUdict's pronunciations of `w` (all variants, plus syncopes and a sounded -ed). `keepVowel`: vowels
  /// no syncope may drop (the two a diaeresis keeps apart).
  static func fromDictionary(_ w: String, prons: [Pronunciation], reading: String,
                             spelledSounded: Bool, settings s: ScanSettings, keepVowels: Set<Int> = []) -> [WordOption] {
    var out: [WordOption] = []
    let lower = w.lowercased()
    for (k, p) in prons.enumerated() {
      let base = k == 0 ? 0 : s.variantPronunciation
      let st = p.stresses
      if st.isEmpty { continue }
      // A spelled-out variant (us as "U.S.", am as "A.M.") is another word's reading, never a metrical option.
      if k > 0 && spelledOut(p, word: w) { continue }
      // CMUdict's first pronunciation is the default; any other is a choice the meter pays for, and is reported as a
      // variant (its own deviation, kind `.variant`), also when an elision or a sounded -ed is read on top of it.
      let variant: String? = k == 0 ? nil : "variant: \(reading) as \(p)"
      out.append(WordOption(specs: specs(st), cost: base, note: nil, variant: variant, reading: reading))
      for sy in syncopes(p, word: reading) where !sy.stresses.isEmpty && !keepVowels.contains(sy.vowel) {
        out.append(WordOption(specs: specs(sy.stresses, keepPrimary: sy.keepPrimary, elided: true), cost: base + sy.cost,
                              note: "elision: " + sy.note, variant: variant, reading: reading))
      }
      // A silent -ed may be sounded where the meter needs it (convention 5): cost; required when spelled -èd.
      let ph = p.phones
      if lower.hasSuffix("ed"), ph.count >= 2, let last = ph.last, last.base == "D" || last.base == "T",
         !ph[ph.count - 2].isVowel, !["T", "D"].contains(ph[ph.count - 2].base) {
        out.append(WordOption(specs: specs(st + [.unstressed]), cost: spelledSounded ? base : base + s.sedSounded,
                              note: "-ed sounded: \(reading)", variant: variant, reading: reading))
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
  /// it + were / would with the i dropped ('twere, 'twould; also printed without the apostrophe): one syllable, a
  /// function word (v2-b treats 'tis and 'twas the same way). CMUdict has neither form.
  static let frontElidedIt: [String: String] = ["'twere": "it were", "twere": "it were", "'twould": "it would",
                                                 "twould": "it would"]

  // MARK: Accent marks (v2-e)

  /// The poet's marks on a word: which vowel groups carry an acute or grave accent (a stress mark; the è of a final
  /// -èd only sounds the -ed), whether a diaeresis splits two vowels (Zoë, coöperate), and how many vowel groups the
  /// spelling has (a silent final e, es or ed not counted).
  struct AccentMarks {
    var stressed: [Int]; var groups: Int; var diaeresis: Bool
    /// The vowel group a diaeresis vowel starts (Thaïs: 1, aërial: 1, Eloïse: 2): the syllable the diaeresis sounds.
    var splitGroup: Int? = nil
  }

  static let acuteGrave: Set<Character> = ["á", "é", "í", "ó", "ú", "ý", "à", "è", "ì", "ò", "ù"]
  static let diaeresisVowels: Set<Character> = ["ä", "ë", "ï", "ö", "ü", "ÿ"]

  static func accentMarks(_ token: String) -> AccentMarks? {
    let cs = Array(token.lowercased().filter { $0.isLetter })
    guard cs.contains(where: { acuteGrave.contains($0) || diaeresisVowels.contains($0) }) else { return nil }
    func base(_ c: Character) -> Character {
      String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US")).first ?? c
    }
    func vowel(_ i: Int) -> Bool {
      let b = base(cs[i])
      if b == "y" { return i > 0 && !(i + 1 < cs.count && Lexicon.vowelLetters.contains(base(cs[i + 1]))) }
      return Lexicon.vowelLetters.contains(b)
    }
    var groups = 0, inV = false, stressed: [Int] = [], diaeresis = false, splitGroup: Int? = nil
    var lastGroupStart = -1
    for i in cs.indices {
      guard vowel(i) else { inV = false; continue }
      let split = diaeresisVowels.contains(cs[i]) && inV
      if split { diaeresis = true; if splitGroup == nil { splitGroup = groups } }
      if !inV || split { groups += 1; lastGroupStart = i }
      let sedSuffix = cs[i] == "è" && i == cs.count - 2 && cs[i + 1] == "d"
      if acuteGrave.contains(cs[i]) && !sedSuffix && stressed.last != groups - 1 { stressed.append(groups - 1) }
      inV = true
    }
    // A silent final e (áre, Leáves): a last group of a plain e, after a consonant, followed by nothing, s or d.
    if groups >= 2, lastGroupStart > 0, cs[lastGroupStart] == "e", !vowel(lastGroupStart - 1),
       cs[(lastGroupStart + 1)...].allSatisfy({ $0 == "s" || $0 == "d" }), cs.count - lastGroupStart <= 2,
       !stressed.contains(groups - 1) {
      groups -= 1
    }
    return AccentMarks(stressed: stressed, groups: groups, diaeresis: diaeresis, splitGroup: splitGroup)
  }

  /// Does `p` sound the diaeresis vowel that starts vowel group `k` (k ≥ 1)? Vowel groups before it are taken to map
  /// one to one onto `p`'s vowels; it is sounded when vowel k directly follows vowel k − 1 (hiatus: Zoë Z OW1 IY0),
  /// and merged when a consonant or nothing follows vowel k − 1 (Thaïs as thais T AY1 Z).
  static func soundsDiaeresis(_ p: Pronunciation, group k: Int) -> Bool {
    let vs = p.phones.indices.filter { p.phones[$0].isVowel }
    return k >= 1 && k < vs.count && vs[k] == vs[k - 1] + 1
  }

  /// `p` with an unstressed vowel added right after vowel k − 1: the syllable a diaeresis sounds where CMUdict merges
  /// it (thais T AY1 Z → T AY1 AH0 Z). Nil when `p` has no vowel k − 1.
  static func sounding(_ p: Pronunciation, group k: Int) -> Pronunciation? {
    let vs = p.phones.indices.filter { p.phones[$0].isVowel }
    guard k >= 1, k - 1 < vs.count, let ah = Pronunciation("AH0")?.codes else { return nil }
    var codes = p.codes
    codes.insert(contentsOf: ah, at: vs[k - 1] + 1)
    return Pronunciation(codes: codes)
  }

  /// v2-e: a diaeresis sounds its vowel. CMUdict's readings that sound it are the word's readings (the first of them is
  /// the default; one that isn't CMUdict's first is reported as a variant). If none does, the first reading with the
  /// vowel added as its own unstressed syllable is the default, and the same with the stress moved onto the added
  /// syllable is an option at `variantPronunciation` (Tha-ïs, a-ër-i-al: CMUdict can't say which the poet meant),
  /// both marked built. Nil when the word isn't in CMUdict or the split can't be placed.
  static func diaeresisOptions(_ token: String, group k: Int, _ d: PronouncingDictionary, _ s: ScanSettings)
    -> (options: [WordOption], added: Bool)? {
    guard let ps = d.pronunciations(of: token), let first = ps.first else { return nil }
    let reading = d.lookup(token)?.word ?? PronouncingDictionary.normalize(token)
    let sounded = ps.enumerated().filter { soundsDiaeresis($0.element, group: k) }
    // No syncope may merge the two vowels the diaeresis keeps apart; other syncopes stay (th' a-ër-ial, glide on -ial).
    let keep: Set<Int> = [k - 1, k]
    if !sounded.isEmpty {
      var out: [WordOption] = []
      for (n, (idx, p)) in sounded.enumerated() {
        var opts = fromDictionary(token, prons: [p], reading: reading, spelledSounded: false, settings: s, keepVowels: keep)
        for j in opts.indices {
          if n > 0 { opts[j].cost += s.variantPronunciation }
          if idx > 0 { opts[j].variant = "variant: \(reading) as \(p) (the diaeresis sounds the vowel)" }
        }
        out += opts
      }
      return out.isEmpty ? nil : (dedupe(out), false)
    }
    guard let split = sounding(first, group: k) else { return nil }
    var out = fromDictionary(token, prons: [split], reading: reading, spelledSounded: false, settings: s, keepVowels: keep)
    guard !out.isEmpty else { return nil }
    // The stress on the added syllable instead: the merged vowel's stress moves onto it (a-ËR-i-al), at a cost.
    let vs = split.phones.indices.filter { split.phones[$0].isVowel }
    var codes = split.codes
    let a = vs[k - 1], b = vs[k]
    if codes[a] & 3 != 0 {
      codes[b] = (codes[b] & ~3) | (codes[a] & 3)
      codes[a] = codes[a] & ~3
      if let moved = Pronunciation(codes: codes) {
        out += fromDictionary(token, prons: [moved], reading: reading, spelledSounded: false, settings: s, keepVowels: keep)
          .map { o in
            var o = o
            o.cost += s.variantPronunciation
            o.variant = "\(reading): stress on the vowel the diaeresis sounds"
            return o
          }
      }
    }
    return (dedupe(out), true)
  }

  /// An option with the poet's accents as stresses: each accented group's syllable is `.accent` (a primary no rule
  /// moves) and any other primary yields (secondary). Groups map onto syllables in order; when the counts differ,
  /// the first and last groups still map to the first and last syllables.
  static func withAccents(_ o: WordOption, _ m: AccentMarks) -> WordOption {
    guard !m.stressed.isEmpty, !o.specs.isEmpty, !o.specs.contains(.unknown) else { return o }
    let n = o.specs.count
    var at = Set<Int>()
    for g in m.stressed {
      if m.groups == n { at.insert(g) }
      else if g == m.groups - 1 { at.insert(n - 1) }
      else { at.insert(min(g, n - 1)) }
    }
    var o = o
    // The specs as CMUdict and the word class give them stay with the option (lexical stress, `ScannedSyllable.kind`).
    if o.lexical == nil { o.lexical = o.specs }
    o.specs = o.specs.enumerated().map { i, sp in
      if at.contains(i) { return .accent }
      return sp == .primary ? .secondary : sp
    }
    return o
  }

  /// Every analysis of one token. Never guesses stress: rules only build a word from ones CMUdict has, and every
  /// word built that way carries a `built` mark naming its parts.
  static func analyse(_ token: String, _ d: PronouncingDictionary, _ s: ScanSettings) -> WordLex {
    var lex = analyseCore(token, d, s)
    // A compound's parts have had their own marks applied.
    guard !lex.unknown, lex.compoundParts == nil, let m = accentMarks(token) else { return lex }
    // v2-e: a diaeresis sounds its vowel: CMUdict's readings that sound it, or one built with the vowel added.
    if m.diaeresis {
      if let k = m.splitGroup, let r = diaeresisOptions(token, group: k, d, s) {
        let opts = r.options, added = r.added
        lex.options = opts
        let w = PronouncingDictionary.normalize(token)
        let how = added ? "diaeresis: vowel sounded as a syllable CMUdict's reading lacks"
          : (opts.contains { $0.variant != nil } ? "diaeresis: vowel sounded, as in a CMUdict variant" : nil)
        if let how { lex.built = "\(w) = \(lex.reading) (\(accentNote(token, diaeresis: how)))" }
      } else if let full = lex.options.first?.specs.count {
        // Not in CMUdict as spelled (a word built by rule): at least no reading may merge the vowel away.
        let kept = lex.options.filter { $0.specs.count >= full }
        if !kept.isEmpty { lex.options = kept }
      }
    }
    // v2-e: the poet's acute and grave accents are stress marks.
    if !m.stressed.isEmpty { lex.options = dedupe(lex.options.map { withAccents($0, m) }) }
    return lex
  }

  static func analyseCore(_ token: String, _ d: PronouncingDictionary, _ s: ScanSettings) -> WordLex {
    let w = PronouncingDictionary.normalize(token)
    // & is the word and (v2-e). CMUdict has no &, so it is built, never passed off as a dictionary word (v2-d).
    if w == "&" || token == "&" {
      return WordLex(options: [WordOption(specs: [.monoFunction], cost: 0, reading: "and")], unknown: false,
                     reading: "and", base: "and", built: "& = and (the sign read as the word)")
    }
    // An ordinal written in figures (4th, 21st): read as the word (fourth, twenty-first), built from it.
    if let words = ScanText.ordinalWords(token) {
      var lex = analyseCore(words, d, s)
      if !lex.unknown { lex.built = "\(token) = \(words) (ordinal in figures" + (lex.built.map { "; \($0)" } ?? "") + ")" }
      return lex
    }
    // Any other ordinal in figures (101st, 4st) is unknown: its syllables aren't guessed from the letters.
    if ScanText.isOrdinalInFigures(token) {
      let t = token.lowercased()
      return WordLex(options: [WordOption(specs: [.unknown], cost: 0, reading: t),
                               WordOption(specs: [.unknown, .unknown], cost: s.unknownCountOffByOne, reading: t)],
                     unknown: true, reading: t, base: t)
    }
    // 'twere / 'twould (it were, it would): CMUdict has neither; one unstressed syllable, like 'tis and 'twas.
    if let full = frontElidedIt[w] {
      return WordLex(options: [WordOption(specs: [.monoFunction], cost: 0, note: "elision: \(w) = \(full)", reading: full)],
                     unknown: false, reading: full, base: w, built: "\(w) = \(full) (elision)")
    }
    // Proclitics: th' / t' / i' join the next word's first syllable when it starts with a vowel.
    if ["th'", "t'", "i'"].contains(w) {
      let reading = w == "th'" ? "the" : (w == "t'" ? "to" : "in")
      return WordLex(options: [
        WordOption(specs: [.monoFunction], cost: 0, note: "elision: \(w) joins the next word", proclitic: true, reading: reading),
        WordOption(specs: [.monoFunction], cost: s.procliticUnmerged, note: "\(w) read as its own syllable", reading: reading),
      ], unknown: false, reading: reading, base: w, built: "\(w) = \(reading) (elision)")
    }
    if let e = elidedForms[w] {
      return WordLex(options: [WordOption(specs: [e.spec], cost: 0, note: "elision: \(w) = \(e.reading)", reading: e.reading)],
                     unknown: false, reading: e.reading, base: e.reading, built: "\(w) = \(e.reading) (elision)")
    }
    let spelledSounded = token.lowercased().hasSuffix("èd")
    let marked = token.contains(where: PronouncingDictionary.hasDiacritic)
    if let ps = d.pronunciations(of: token) {
      let reading = d.lookup(token)?.word ?? w
      let opts = fromDictionary(token, prons: ps, reading: reading, spelledSounded: spelledSounded, settings: s)
      // CMUdict has a few words with no vowel (hmm, shh): no syllable to stress, so shown as ? and flagged.
      if opts.isEmpty {
        return WordLex(options: [WordOption(specs: [.unknown], cost: 0, reading: reading)], unknown: true, reading: reading,
                       base: reading, noVowel: true)
      }
      // Found only with its accents folded (CMUdict is ASCII): built, never passed off as the dictionary word
      // (pré is CMUdict's abbreviation pre).
      var built: String? = nil
      if marked && reading != w { built = "\(w) = \(reading) (\(accentNote(token)))" }
      return WordLex(options: opts, unknown: false, reading: reading, base: reading, built: built)
    }
    // -èd (convention 5: a sounded -ed): CMUdict's -ed form with the -ed sounded, or the stem plus a syllable.
    // (The dictionary lookup above finds only a variant that already sounds it, as learnèd → learned(2).)
    if spelledSounded, w.count > 3 {
      let stem = String(w.dropLast(2))
      let form = stem + "ed"
      if let ps = d.pronunciations(of: form) {
        let opts = fromDictionary(form, prons: ps, reading: form, spelledSounded: true, settings: s)
        if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: form, base: form, built: "\(w) = \(form), -èd sounded") }
      }
      for c in stems(stem) where c.count >= 2 {
        guard let ps = d.pronunciations(of: c) else { continue }
        let opts = ps.enumerated().filter { !$0.element.stresses.isEmpty }.map { k, p in
          WordOption(specs: specs(p.stresses + [.unstressed]), cost: k == 0 ? 0 : s.variantPronunciation,
                     note: "-ed sounded: \(c) + -èd", reading: c + "ed")
        }
        if !opts.isEmpty {
          return WordLex(options: dedupe(opts), unknown: false, reading: c + "ed", base: c + "ed", built: "\(w) = \(c) + -èd (sounded)")
        }
      }
    }
    // A trailing apostrophe CMUdict doesn't know: an' = and, wi' = with, a dropped g (mornin' = morning), or else a
    // closing quotation mark the tokenizer couldn't tell from an elision (vain’ at the end of a quotation).
    if w.count >= 3, w.hasSuffix("'"), !w.dropLast().contains("'") {
      let bare = String(w.dropLast())
      if let full = ["an": "and", "wi": "with"][bare] {
        return WordLex(options: [WordOption(specs: [.monoFunction], cost: 0, note: "elision: \(w) = \(full)", reading: full)],
                       unknown: false, reading: full, base: full, built: "\(w) = \(full) (elision)")
      }
      if bare.count >= 4, bare.hasSuffix("in"), let ps = d.pronunciations(of: bare + "g") {
        let opts = fromDictionary(bare + "g", prons: ps, reading: bare + "g", spelledSounded: false, settings: s)
          .map { o -> WordOption in
            var o = o
            o.noteKind = .elision
            o.note = ["elision: \(w) = \(bare)g", o.note].compactMap { $0 }.joined(separator: "; ")
            return o
          }
        if !opts.isEmpty {
          return WordLex(options: opts, unknown: false, reading: bare + "g", base: bare + "g", built: "\(w) = \(bare)g (-in' for -ing)")
        }
      }
      let lex = analyse(bare, d, s)
      if !lex.unknown { return lex }
    }
    // Hyphenated compound: the joined spelling if CMUdict has it (death-bed → deathbed), else each part.
    if w.contains("-") {
      let joined = w.replacingOccurrences(of: "-", with: "")
      if let ps = d.pronunciations(of: joined) {
        // The reading is CMUdict's spelling (accents folded, and said so: never silent).
        let reading = d.lookup(joined)?.word ?? joined
        let opts = fromDictionary(joined, prons: ps, reading: reading, spelledSounded: spelledSounded, settings: s)
        if !opts.isEmpty {
          let accents = marked ? "; " + accentNote(token) : ""
          return WordLex(options: opts, unknown: false, reading: reading, base: reading,
                         built: "\(w) = \(reading) (hyphen dropped\(accents))")
        }
      }
      if let lex = compound(token, d, s) { return lex }
    }
    if let r = derive(w, d, depth: 2) {
      var opts: [WordOption]
      if let ps = r.prons, !ps.isEmpty {
        // Phones built by the rule: the dictionary's options, syncopes included (heaven's as one syllable).
        opts = fromDictionary(w, prons: ps, reading: r.reading, spelledSounded: false, settings: s).map { o in
          var o = o
          o.noteKind = .elision   // the rule's own note, labelled as the rule always was (a variant is reported apart)
          o.note = [r.note, o.note].compactMap { $0 }.joined(separator: "; ")
          return o
        }
      } else {
        opts = dedupe(r.stresses.enumerated().filter { !$0.element.isEmpty }.flatMap { k, st -> [WordOption] in
          let base = k == 0 ? 0 : s.variantPronunciation
          // The stem's other CMUdict stress patterns are variants, reported as such (stress digits: no phones here).
          let variant: String? = k == 0 ? nil : "variant: \(r.reading) as stress \(st.map(\.description).joined())"
          return [WordOption(specs: specs(st, elided: r.shortened), cost: base, note: r.note, variant: variant, reading: r.reading)]
        })
      }
      if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: r.reading, base: r.base, built: r.built) }
    }
    // British -re for American -er (fix 5): sombre = somber, sabre = saber, spectres = specters, centred = centered.
    // CMUdict spells most such words -er only.
    if let f = reAsEr(w), let ps = d.pronunciations(of: f) {
      let opts = fromDictionary(f, prons: ps, reading: f, spelledSounded: false, settings: s)
      if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: f, base: f, built: "\(w) = \(f) (British -re as -er)") }
    }
    // British -our for American -or (fix 5): valour = valor. CMUdict has most -our words; the rest are read this way
    // before any split could make a false compound (val + our).
    if let f = ourAsOr(w), let ps = d.pronunciations(of: f) {
      let opts = fromDictionary(f, prons: ps, reading: f, spelledSounded: false, settings: s)
      if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: f, base: f, built: "\(w) = \(f) (British -our as -or)") }
    }
    // Unknown: '?' per estimated syllable; the count may move by one where the meter needs it.
    let n = max(1, d.syllables(token).count ?? 1)
    var opts = [WordOption(specs: Array(repeating: .unknown, count: n), cost: 0, reading: w)]
    opts.append(WordOption(specs: Array(repeating: .unknown, count: n + 1), cost: s.unknownCountOffByOne, reading: w))
    if n > 1 { opts.append(WordOption(specs: Array(repeating: .unknown, count: n - 1), cost: s.unknownCountOffByOne, reading: w)) }
    return WordLex(options: opts, unknown: true, reading: w, base: w)
  }

  /// The -er spelling of a British -re word (consonant + re, + s or d): sombre → somber, spectres → specters, centred →
  /// centered. Nil for anything else (a word of fewer than five letters, or a vowel before -re: are, here, ore).
  static func reAsEr(_ w: String) -> String? {
    guard w.count >= 5, w.allSatisfy(\.isLetter) else { return nil }
    for (end, repl) in [("re", "er"), ("res", "ers"), ("red", "ered")] where w.hasSuffix(end) {
      let stem = w.dropLast(end.count)
      guard let c = stem.last, !vowelLetters.contains(c), c != "y", stem.count >= 3 else { continue }
      return stem + repl
    }
    return nil
  }

  /// The -or spelling of a British -our word (consonant + our, + s, ed or ing): valour → valor, labours → labors,
  /// harboured → harbored. Nil for anything else (a word of fewer than five letters, or a vowel before -our).
  static func ourAsOr(_ w: String) -> String? {
    guard w.count >= 5, w.allSatisfy(\.isLetter) else { return nil }
    for (end, repl) in [("our", "or"), ("ours", "ors"), ("oured", "ored"), ("ouring", "oring")] where w.hasSuffix(end) {
      let stem = w.dropLast(end.count)
      guard let c = stem.last, !vowelLetters.contains(c), stem.count >= 2 else { continue }
      return stem + repl
    }
    return nil
  }

  /// What folding a marked word did, for its built mark.
  static func accentNote(_ token: String, diaeresis: String? = nil) -> String {
    let l = token.lowercased()
    var what: [String] = []
    if let m = accentMarks(token) {
      if !m.stressed.isEmpty { what.append("accent as stress") }
      if m.diaeresis { what.append(diaeresis ?? "diaeresis: vowel sounded") }
    }
    if l.hasSuffix("èd") { what.append("-èd sounded") }
    return what.isEmpty ? "accent folded" : "accent folded; " + what.joined(separator: "; ")
  }

  /// First parts that always put a compound's stress on its last part: adverbial modifiers and the tens of compound
  /// numbers (well-BRED, ill-STARRED, half-SEEN, self-TAUGHT, all-SEEING, thrice-BLEST, mid-MAY, twenty-ONE).
  static let compoundAdverbialModifiers: Set<String> = [
    "well", "ill", "ever", "never", "half", "all", "self", "much", "thrice", "twice", "mid",
    "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety",
  ]
  /// First parts that put the stress on the last part unless that part is a noun (with the tagger's adjectives and
  /// numbers): common adjectives of English compounds and adverb particles. new-FALLEN, high-HEELED, up-GATHERED,
  /// out-WORN, sweet-VOICED; but a noun after them makes a compound noun, stressed first: DEAD-leaf, BLUE-bell,
  /// OUT-house.
  static let compoundLeftModifiers: Set<String> = [
    "new", "old", "grand", "great", "high", "low", "good", "fair", "full", "dark", "bright", "deep", "long", "broad",
    "wide", "slow", "swift", "hard", "soft", "sweet", "true", "free", "black", "white", "red", "green", "blue", "gray",
    "grey", "golden", "up", "down", "out", "in", "on", "off", "forth",
  ]
  /// First parts that are unstressed, like the same prefixes written solid (aweary, unnumbered, bedimmed: `derive`'s
  /// unstressed-prefix rule): a- (a-roving, a-flying), be-, un-, en-, em-, dis-, mis-, and the proclitic to / the.
  static let compoundUnstressedFirst: Set<String> = ["a", "an", "be", "un", "en", "em", "dis", "mis", "to", "the"]
  /// Colours, which after a modifier make a colour adjective stressed last (red-GOLD, dark-BLUE, pale-GREEN), though
  /// the tagger reads most of them as nouns.
  static let compoundColours: Set<String> = [
    "red", "gold", "golden", "green", "blue", "white", "black", "gray", "grey", "brown", "silver", "purple", "yellow",
    "pink", "crimson", "scarlet", "azure", "amber",
  ]

  /// A hyphenated compound CMUdict doesn't have joined: each part analysed, built as "a-b = a + b". Both stress
  /// readings are made (main stress on the first part, later primaries secondary; or on the last part), each flagged
  /// in `compoundLast`; the scanner prices them by the compound stress rule, which needs the tagger
  /// (`MeterScanner.compoundStressLast`). A reading whose main part would have no stress (a-ROVING has no first-part
  /// reading) isn't made, and a compound with one reading isn't priced. Nil if any part is unknown (the whole word is
  /// then unknown).
  static func compound(_ token: String, _ d: PronouncingDictionary, _ s: ScanSettings) -> WordLex? {
    let w = PronouncingDictionary.normalize(token)
    let rawParts = ScanText.straighten(token).split(separator: "-").map(String.init).filter { !$0.isEmpty }
    let parts = w.split(separator: "-").map(String.init).filter { !$0.isEmpty }
    guard parts.count >= 2 else { return nil }
    let lexes = (rawParts.count == parts.count ? rawParts : parts).map { analyse($0, d, s) }
    guard !lexes.contains(where: \.unknown) else { return nil }
    // A part's stresses as primary / secondary / unstressed. A monosyllable counts as stressed, except by its word
    // class: an unstressed prefix or proclitic as the first part (a-, un-, be-, to; `compoundUnstressedFirst`), and a
    // closed-class function word after the first part (forget-me-not, will-o'-the-wisp, man-of-war). A function word
    // as the first part otherwise keeps its stress (SHE-wolf).
    func level(_ o: WordOption, part: Int) -> [SylSpec] {
      let b = lexes[part].base.lowercased()
      let weak = part == 0 ? compoundUnstressedFirst.contains(b) : WordClasses.function.contains(b)
      return o.specs.map { sp in
        switch sp {
        case .mono, .monoElided: return weak ? .unstressed : .primary
        case .monoContent: return .primary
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
          let variant = [c.variant, o.variant].compactMap { $0 }.joined(separator: "; ")
          let sp = level(o, part: pi)
          next.append(WordOption(specs: c.specs + sp, cost: c.cost + o.cost, note: note.isEmpty ? nil : note,
                                 variant: variant.isEmpty ? nil : variant,
                                 reading: c.reading + (pi > 0 ? "-" : "") + lexes[pi].reading))
          nextRanges.append(r + [c.specs.count..<(c.specs.count + sp.count)])
        }
      }
      let order = next.indices.sorted { next[$0].cost < next[$1].cost }.prefix(8)
      combos = order.map { next[$0] }; combosRanges = order.map { nextRanges[$0] }
    }
    var out: [WordOption] = []
    func stressed(_ sp: SylSpec) -> Bool { sp == .primary || sp == .secondary || sp == .accent }
    for (c, ranges) in zip(combos, combosRanges) {
      let firstHas = ranges.first.map { $0.contains { stressed(c.specs[$0]) } } ?? false
      let lastHas = ranges.last.map { $0.contains { stressed(c.specs[$0]) } } ?? false
      // Main stress on the first part: later parts' primaries become secondary (an accent mark stays).
      var first = c.specs
      for r in ranges.dropFirst() { for k in r where first[k] == .primary { first[k] = .secondary } }
      // Main stress on the last part instead.
      var last = c.specs
      for r in ranges.dropLast() { for k in r where last[k] == .primary { last[k] = .secondary } }
      if firstHas && lastHas && first != last {
        var a = c; a.specs = first; a.compoundLast = false; out.append(a)
        var b = c; b.specs = last; b.compoundLast = true; out.append(b)
      } else {
        // One reading only: the part that has a stress carries it (a-ROVING), or the readings coincide.
        var a = c; a.specs = lastHas && !firstHas ? last : first; out.append(a)
      }
    }
    let reading = lexes.map(\.reading).joined(separator: "-")
    // The built mark names the parts, and any part that was itself built: "grand-pré = grand + pre (pré = pre …)".
    let partsBuilt = lexes.compactMap(\.built)
    let built = "\(w) = " + lexes.map(\.reading).joined(separator: " + ")
      + (partsBuilt.isEmpty ? "" : " (" + partsBuilt.joined(separator: "; ") + ")")
    var lex = WordLex(options: dedupe(out), unknown: false, reading: reading, base: reading, built: built)
    lex.compoundParts = (rawParts.count == parts.count ? rawParts : parts)
    lex.compoundLastFolded = lexes.last.map { $0.built?.contains("accent folded") == true } ?? false
    return lex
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
        return Derived(reading: "\(stem) + 's", base: stem, stresses: st, note: "\(w): \(stem) + 's", prons: prons,
                       built: "\(w) = \(stem) + 's")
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
                       note: "elision: \(w) = \(form), -ed silent", prons: short, built: "\(w) = \(form), -ed silent")
      }
      if let (form, st, _) = firstKnown(stems(stem)) {
        return Derived(reading: form + "'d", base: form, stresses: st, note: "elision: \(w) = \(form) + 'd",
                       built: "\(w) = \(form) + 'd")
      }
    }
    // -'st (know'st, deem'st, mak'st, could'st): the stem's syllables.
    if w.hasSuffix("'st"), w.count > 3 {
      let stem = String(w.dropLast(3))
      if let (form, st, _) = firstKnown(stems(stem)) {
        return Derived(reading: form + "'st", base: form, stresses: st, note: "\(w): \(form) + 'st", built: "\(w) = \(form) + 'st")
      }
    }
    // Leading apostrophe ('gainst, 'neath, 'mid, 'scape): the full word less its first syllable.
    if cs.first == "'", cs.count > 2, !cs.dropFirst().contains("'") {
      let rest = String(cs.dropFirst())
      if let (form, ps) = dictOnly(["a" + rest, "be" + rest, "e" + rest]) {
        let st = ps.map(\.stresses).filter { $0.count >= 2 }.map { Array($0.dropFirst()) }
        if !st.isEmpty {
          return Derived(reading: form, base: w, stresses: st, note: "elision: \(w) = \(form) less its first syllable",
                         built: "\(w) = \(form) less its first syllable", shortened: true)
        }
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
        if !st.isEmpty {
          return Derived(reading: form, base: w, stresses: st, note: "elision: \(w) = \(form) less one syllable",
                         built: "\(w) = \(form) less one syllable", shortened: true)
        }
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
                       note: "\(w) = \(form) (archaic -t past)", built: "\(w) = \(form) (archaic -t past)")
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
      return Derived(reading: "\(head) + \(rest)", base: plain, stresses: st, note: "\(w): \(head) + \(rest)",
                     built: "\(w) = \(head) + \(rest)")
    }
    // Unstressed prefix + a CMUdict word (beweep, unbent, aweary, enwrapped).
    for pre in ["be", "un", "en", "em", "dis", "mis", "a"] where plain.hasPrefix(pre) {
      let rest = String(plain.dropFirst(pre.count))
      guard rest.count >= (pre == "a" ? 4 : 3), let first = rest.first, pre != "a" || !vowelLetters.contains(first),
            let rp = d.pronunciations(of: rest) else { continue }
      let st = rp.map { [Stress.unstressed] + ($0.stresses.count == 1 ? [Stress.primary] : $0.stresses) }
      return Derived(reading: "\(pre)- + \(rest)", base: rest, stresses: st, note: "\(w): \(pre)- + \(rest)",
                     built: "\(w) = \(pre)- + \(rest)")
    }
    // -man / -men compounds of a CMUdict word (herdsman, boatmen): the word plus an unstressed syllable.
    for suf in ["man", "men"] where plain.hasSuffix(suf) && plain.count >= suf.count + 3 {
      let stem = String(plain.dropLast(suf.count))
      if let rp = d.pronunciations(of: stem) {
        return Derived(reading: "\(stem) + \(suf)", base: plain, stresses: rp.map { $0.stresses + [.unstressed] },
                       note: "\(w): \(stem) + \(suf)", built: "\(w) = \(stem) + \(suf)")
      }
    }
    // Archaic and regular inflections. Each adds an unstressed syllable or none.
    func inflect(_ suffix: String, extra: Bool, minStem: Int = 2) -> Derived? {
      guard plain.hasSuffix(suffix), plain.count - suffix.count >= minStem else { return nil }
      let stem = String(plain.dropLast(suffix.count))
      guard let (form, st, inner) = firstKnown(stems(stem)) else { return nil }
      let reading = "\(form) + -\(suffix)"
      // -ing on a stem in consonant + re / le, its e dropped (sabre → sabring, dimple → dimpling): the stem's last
      // syllable (a syllabic r or l) joins the -ing, so no syllable is added. The spelling without the e marks it.
      if suffix == "ing", extra, form == stem + "e", form.count >= 4, form.hasSuffix("re") || form.hasSuffix("le"),
         let c = form.dropLast(2).last, !vowelLetters.contains(c), let ps = d.pronunciations(of: form) {
        let syllabic = ps.filter { p in
          let ph = p.phones
          return ph.last.map { ($0.base == "ER" && $0.stress == .unstressed) } == true
            || (ph.count >= 2 && ph.last?.base == "L" && ph[ph.count - 2].base == "AH" && ph[ph.count - 2].stress == .unstressed)
        }
        if !syllabic.isEmpty {
          return Derived(reading: reading, base: form, stresses: syllabic.map(\.stresses),
                         note: "\(w): \(form) + -ing (-\(form.suffix(2)) + -ing: no extra syllable)",
                         built: "\(w) = \(form) + -ing (-\(form.suffix(2)) + -ing: no extra syllable)")
        }
      }
      // With the stem's phones plus the suffix's when the stem is a CMUdict word, so the syncope rules apply to the
      // built word as to a dictionary one (labouring as lab'ring, wanderest as wand'rest, like laboring).
      let prons = inner == nil ? d.pronunciations(of: form)?.map { appending($0, inflectionPhones[suffix] ?? "") } : nil
      return Derived(reading: reading, base: form, stresses: st.map { extra ? $0 + [.unstressed] : $0 },
                     note: chain(inner, "\(w): \(form) + -\(suffix)"), prons: prons, built: "\(w) = \(reading)")
    }
    if let l = inflect("eth", extra: true) ?? inflect("est", extra: true) { return l }
    if plain.hasSuffix("st"), let l = inflect("st", extra: false, minStem: 2) { return l }   // canst, couldst, didst, wast
    if plain.hasSuffix("ies"), plain.count > 4, let (form, st, inner) = firstKnown([String(plain.dropLast(3)) + "y"]) {
      return Derived(reading: "\(form) + -s", base: form, stresses: st, note: chain(inner, "\(w): \(form) + -s"),
                     built: "\(w) = \(form) + -s")
    }
    if plain.hasSuffix("es"), plain.count > 4 {
      let stem = String(plain.dropLast(2))
      if let ps = d.pronunciations(of: stem) {
        let st = ps.map { p in (p.phones.last.map { sibilantEnds.contains($0.base) } ?? false) ? p.stresses + [.unstressed] : p.stresses }
        return Derived(reading: "\(stem) + -es", base: stem, stresses: st, note: "\(w): \(stem) + -es", built: "\(w) = \(stem) + -es")
      }
    }
    if plain.hasSuffix("s"), !plain.hasSuffix("ss"), let l = inflect("s", extra: false, minStem: 3) { return l }
    if plain.hasSuffix("ed"), plain.count > 4 {
      let stem = String(plain.dropLast(2))
      if let (form, ps) = dictOnly(stems(stem)) {
        let st = ps.map { p in (p.phones.last.map { $0.base == "T" || $0.base == "D" } ?? false) ? p.stresses + [.unstressed] : p.stresses }
        return Derived(reading: "\(form) + -ed", base: form, stresses: st, note: "\(w): \(form) + -ed", built: "\(w) = \(form) + -ed")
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
    /// Word k opens a phrase (the line's start or punctuation before it; a host after a front clitic, 'T is, opens the
    /// clitic's phrase).
    let starts: [Bool]
    /// A spaced clitic and its host point at each other (fix 4).
    let partner: [Int?]
    /// The word is a clitic printed apart, with no syllable of its own (`-`).
    let clitic: [Bool]
    /// A clitic printed apart that has a syllable of its own after a sibilant (church 's): marked `x`, not `-`.
    let ownSyllable: [Bool]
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
    func pattern(_ o: WordOption) -> String { o.specs.map { $0 == .primary ? "/" : "x" }.joined() }
    let (mine, theirs) = tag == .verb ? ("verb", "noun") : ("noun", "verb")
    out[want].cost = low
    out[want].variant = "variant: \(word) as \(pattern(os[want])) (\(mine) stress, from its word class)"
    out[other].cost = low + cost
    out[other].variant = "\(word) as \(pattern(os[other])): \(theirs) stress, against the tagger's \(mine)"
    return out
  }

  // MARK: Neutral prepositions and compound stress (convention 2, v2-c; convention 10)

  /// Two-syllable prepositions and conjunctions that are metrically neutral (v2-c): the syllable on a beat is `/`
  /// and the other `x`, at no cost either way.
  static let neutralWords: Set<String> = [
    "into", "unto", "onto", "upon", "within", "without", "before", "behind", "beneath", "between", "beyond", "below",
    "above", "across", "along", "among", "against", "around", "about", "after", "over", "under", "until", "unless",
  ]
  /// Their ordinary speech stress, used when neither syllable is on a beat and in free verse: the first syllable for
  /// these, the second for the rest.
  static let neutralFirstStress: Set<String> = ["into", "unto", "onto", "after", "over", "under"]
  /// Never adverbs: neutral wherever they stand, unless punctuation follows.
  static let alwaysPrepositions: Set<String> = ["into", "unto", "onto", "upon", "among", "against", "between", "beneath",
                                                "until", "unless", "across"]

  /// Is word `i` one of `neutralWords` used as a preposition or conjunction? (An adverb: "the day is over", "never
  /// before", "turn about,": punctuation or the line's end after it, or no noun phrase after it.)
  func neutralUse(_ i: Int, norm: [String], tokens: [ScanToken], tags: [NLTag?]) -> Bool {
    let w = norm[i]
    guard MeterScanner.neutralWords.contains(w) else { return false }
    if w == "until" || w == "unless" { return true }
    if tokens[i].breakAfter { return false }
    let always = MeterScanner.alwaysPrepositions.contains(w)
    guard i + 1 < norm.count else { return always }
    if tags[i] == .preposition || tags[i] == .conjunction || always { return true }
    let next = tags[i + 1]
    return WordClasses.npStart.contains(norm[i + 1]) || next == .noun || next == .adjective || next == .pronoun
      || next == .determiner || next == .number
  }

  /// The compound stress rule (convention 10, Michael 2026-12-03 "Show, marked as built"): a hyphenated compound
  /// stresses its LAST part when that part is a name (found only with its accents folded, as Grand-Pré), when the first
  /// part is an adverbial modifier (`Lexicon.compoundAdverbialModifiers`: well-BRED, ill-STARRED, self-TAUGHT,
  /// mid-MAY), or when the first part is an adjective, a number or a particle (`Lexicon.compoundLeftModifiers`, or
  /// tagged adjective or number) and the last part isn't a noun, or is an -ed adjective built on one (new-FALLEN,
  /// three-PERSON'D, dark-EYED, high-HEELED, up-GATHERED). Otherwise its FIRST part: compound nouns (WEDDING-guest,
  /// BIRCH-tree, WAR-cry, DEAD-leaf, BLUE-bell) and noun + adjective (SNOW-white). The other reading is allowed at
  /// `compoundLaterStress` and reported as a variant against the rule; in verse the meter often takes it (of the
  /// NEW-fallen SNOW).
  static func compoundStressLast(_ lex: WordLex, firstTag: NLTag?, lastTag: NLTag?) -> Bool {
    guard let parts = lex.compoundParts, let first = parts.first else { return false }
    if lex.compoundLastFolded { return true }
    let f = PronouncingDictionary.normalize(first)
    let l = ScanText.straighten(parts.last ?? "").lowercased()
    // Written solid, -most makes a superlative stressed first (TOPmost, HINDmost, MIDmost, OUTmost), as CMUdict's
    // utmost, innermost and uppermost are.
    if lex.compoundClosed && l == "most" { return false }
    if Lexicon.compoundAdverbialModifiers.contains(f) { return true }
    // Written solid (fix 5): the tagger sees only the whole word, not its last part. A solid compound whose first part
    // isn't an adverbial modifier is a compound noun or adverb, stressed on its first part (WHITEbeam, STRAIGHTway).
    // The verb prefixes for- and with- are never stressed (forBEARS, forSWORE, withSTOOD), nor ere- (ereLONG,
    // ereWHILE), nor fore- in a verb (foreDOOM, foreSHOWing; a FOREhead is a noun). A particle in front of a verb or participle is unstressed too
    // (outSOARED, outSPREAD, outWORN, overARCHED, underGIRT, as hyphenated out-WORN is): the word tagged as a verb or
    // an adjective, or its last part a participle (-ed, -'d, -en, -n, an irregular past) or -ing. A particle before a
    // noun makes a compound noun stressed first (OUTworks, OVERhand).
    if lex.compoundClosed {
      if f == "for" || f == "with" || f == "ere" { return true }
      if f == "fore" { return firstTag == .verb }
      guard MeterScanner.closedParticlePrefixes.contains(f) else { return false }
      if firstTag == .verb || firstTag == .adjective { return true }
      let participleLast = l.hasSuffix("ing") || l.hasSuffix("'d") || (l.count >= 4 && l.hasSuffix("ed") && !l.hasSuffix("eed"))
        || l.hasSuffix("en") || l.hasSuffix("wn") || l.hasSuffix("rn") || WordClasses.irregularParticiples.contains(l)
      return participleLast
    }
    let modifier = Lexicon.compoundLeftModifiers.contains(f) || firstTag == .adjective || firstTag == .number
    // A last part in -ed / -'d after a modifier is an adjective built on a noun (dark-EYED, four-FOOTED,
    // three-PERSON'D) even where the tagger reads the noun inside it (person / 'd); -eed words (seed, steed, creed)
    // and short -ed words (bed, red) are not.
    let edAdjective = l.hasSuffix("'d")
      || (l.count >= 4 && l.hasSuffix("ed") && !l.hasSuffix("eed"))
    // A colour after a modifier is an adjective too, a colour compound (red-GOLD, pale-BLUE), though tagged noun.
    let colour = Lexicon.compoundColours.contains(PronouncingDictionary.normalize(l))
    return modifier && (lastTag != .noun || edAdjective || colour)
  }

  /// Clitics printed as their own word (fix 4): after their host ('s, 'd, 'll, 're, 've, 'm: there 's, They 'd) …
  static let backClitics: Set<String> = ["'s", "'d", "'ll", "'re", "'ve", "'m"]
  /// … and 'T before is / was / were / would / will ('T is = 'tis).
  static let frontCliticHosts: Set<String> = ["is", "was", "were", "would", "will"]

  /// Fix 4: joins each clitic printed as its own word to its neighbour before lookup ('T is = 'tis, there 's =
  /// there's, They 'd = they'd). The host (the word with the vowel) takes the joined word's readings; the clitic keeps
  /// its place as a printed word (rule 8: one group per printed word) with no syllable of its own, shown as `-`.
  /// Both are marked built. Returns, for each word, its partner's index (host ↔ clitic) and whether it is the clitic.
  /// After a sibilant (church 's, horse 's) the joined word has one syllable more than its host (church's, two): that
  /// syllable is the clitic's own. The host then keeps its own reading, and the clitic is a light function syllable
  /// (`ownSyllable`), marked `x` (promoted like any function word), not `-`; the built mark is the host's alone.
  func joinClitics(_ tokens: [ScanToken], _ lexes: inout [WordLex])
    -> (partner: [Int?], clitic: [Bool], ownSyllable: [Bool]) {
    var partner = [Int?](repeating: nil, count: tokens.count)
    var clitic = [Bool](repeating: false, count: tokens.count)
    var ownSyllable = [Bool](repeating: false, count: tokens.count)
    for i in tokens.indices where partner[i] == nil {
      let c = ScanText.straighten(tokens[i].text).lowercased()
      var host: Int?
      if MeterScanner.backClitics.contains(c), i > 0, partner[i - 1] == nil, !tokens[i].breakBefore,
         tokens[i - 1].text.contains(where: \.isLetter), !tokens[i - 1].text.hasSuffix("'") {
        host = i - 1
      } else if c == "'t", i + 1 < tokens.count, !tokens[i + 1].breakBefore,
                MeterScanner.frontCliticHosts.contains(tokens[i + 1].text.lowercased()) {
        host = i + 1
      }
      guard let h = host else { continue }
      let front = h > i
      let hostText = ScanText.straighten(tokens[h].text)
      let joinedText = front ? "'t" + hostText.lowercased() : hostText + c
      let printed = front ? "\(tokens[i].text) \(tokens[h].text)" : "\(tokens[h].text) \(tokens[i].text)"
      var lex = Lexicon.analyse(joinedText, dictionary, settings)
      let how: String
      if lex.unknown || lex.noVowel {
        // The joined spelling isn't a word we can read ('T will): the host's own reading, the clitic adding no syllable.
        lex = lexes[h]
        how = "\(printed) = \(lex.reading) (\(c) printed apart; no syllable of its own)"
      } else {
        how = "\(printed) = \(PronouncingDictionary.normalize(joinedText)) (\(c) printed apart, joined)"
      }
      if lex.unknown { continue }
      partner[h] = i; partner[i] = h
      // church 's: the joined word's extra syllable is the clitic's own.
      if !front, !lexes[h].unknown, let joinedCount = lex.options.first?.specs.count,
         let hostCount = lexes[h].options.first?.specs.count, joinedCount == hostCount + 1 {
        lexes[h].built = "\(printed) = \(PronouncingDictionary.normalize(joinedText)) (\(c) printed apart, its own syllable)"
        lexes[i] = WordLex(options: [WordOption(specs: [.monoFunction], cost: 0, reading: c)], unknown: false, reading: c,
                           base: c, built: nil)
        ownSyllable[i] = true
        continue
      }
      lex.built = how
      lexes[h] = lex
      lexes[i] = WordLex(options: [WordOption(specs: [], cost: 0, reading: c)], unknown: false, reading: c, base: c, built: how)
      clitic[i] = true
    }
    return (partner, clitic, ownSyllable)
  }

  /// Second parts that are unstressed suffixes, not words, though CMUdict lists a word or name spelled the same
  /// (dark-ling, stream-let, lamb-kin, home-ward): a split there would give the suffix a stress.
  static let suffixParts: Set<String> = [
    "ling", "lings", "let", "lets", "kin", "kins", "ock", "ocks", "ess", "ette", "ettes", "ful", "ness", "less", "ly",
    "ment", "ments", "ship", "ships", "hood", "hoods", "dom", "doms", "some", "ster", "sters", "ward", "wards", "wise",
    "ing", "ings", "est", "eth", "ed", "er", "ers", "en", "ens", "ish", "age", "ages", "ism", "ist", "ists", "ity", "ous",
    "les", "red", "ton", "tons", "son", "sons", "ville", "land", "lands", "ford", "fords", "ham", "by", "stead",
  ]

  /// First parts that are bound prefixes, not words of their own, though CMUdict lists a word spelled the same (com,
  /// per, trans, inter, sub …): a word in them (interfused, transmuted, compeers, persimmon, subjoined) is a prefixed
  /// word whose stress the prefix doesn't tell, never a compound of two words.
  static let boundPrefixes: Set<String> = [
    "com", "con", "contra", "per", "par", "pro", "pre", "sub", "sup", "trans", "inter", "intra", "intro", "super",
    "semi", "multi", "mono", "poly", "meta", "anti", "auto", "retro", "bene", "ver", "dis", "mis", "non", "circum",
    "extra", "ultra", "hyper", "pseudo", "demi", "quasi",
  ]
  /// Particles that make verbs and participles stressed on the stem when written solid (outSOARED, overARCHED,
  /// underGIRT, downPRESSED, upGROWN), as CMUdict's own words of this kind are (outstretched, overarching).
  static let closedParticlePrefixes: Set<String> = ["out", "over", "under", "up", "down", "in", "on", "off", "through",
                                                    "thorough", "forth", "back", "by"]

  /// Fix 5: a word not in CMUdict as spelled and not built by any other rule, read as two CMUdict words written solid
  /// (whitebeam = white + beam, straightway = straight + way), with the compound stress rule. Every word built this
  /// way is listed in research/25 and was checked by ear. CMUdict is full of names, abbreviations and fragments that
  /// make false parts (kirt + les, doub + let, blea + red, brig + ands, gib + bet, sal + low), so a split must pass all
  /// of these, and anything in doubt stays unknown (`?`), the honest result:
  /// - the word is plain lower-case letters, at least six. A capitalised word may be a name, and a split must never
  ///   invent a reading for a name (Mannahatta, Theban, Dumfries, Glencairn): it is split only as the line's first
  ///   word (verse capitalises it there), and only when NLTagger's lemma scheme, reading the line, gives it a
  ///   lower-case lemma, that is, knows it as a common English word (Straightway; not Theban, whose lemma keeps its
  ///   capital, nor Dumfries, which it has no lemma for). `analyse` decides that and passes the word lower-cased;
  /// - both parts are CMUdict words of at least three letters, as spelled; the split falls at one of macOS's
  ///   hyphenation points for the word (white-beam, straight-way; not kir-tles, dou-blet, bleared). Like the tagger,
  ///   the hyphenation data may change between macOS versions;
  /// - the second part starts with a consonant letter (not brig + ands, sim + iles, dumb + arton), and the split
  ///   doesn't fall between a doubled consonant (not gib + bet, hum + mock, set + tee, pen + non, sal + low: a doubled
  ///   letter there spells one consonant of one word);
  /// - the second part isn't an unstressed suffix or a place-name ending (`suffixParts`: dark-ling, stream-let,
  ///   Chandler-ville), and neither part is a function word (val + our, the + ban, was + sail, how + beit), except the
  ///   verb prefixes for- and with- and the adverb ere- as the first part (forswore, withstood, erelong); the first
  ///   part isn't a bound prefix (`boundPrefixes`: inter + fused, trans + muted, com + peers, per + simmon);
  /// - no part is a name or a stray abbreviation to NLTagger's lemma scheme: a part it lemmatises only with a capital
  ///   (Ben, Val, Kirt: Bennevis stays unknown), or a part of four letters or fewer it has no lemma for (sil + van,
  ///   mule + teer, mat + tock). Like the hyphenation, this may change between macOS versions; it only ever leaves a
  ///   word unknown.
  /// Of several splits, the most even one (then the longer first part). Nil if none. A verb built this way is also
  /// left unknown unless its first part is a particle or for- / with- / fore- (`analyse`): vouchSAFE, gainSAID and
  /// partook don't follow the compound rule.
  /// Does NLTagger's lemma scheme, reading the whole line, give the token a lemma in lower case (a common word it
  /// knows: Straightway → straightway), not one with a capital (a name: Theban) or none (Dumfries, Glencairn)? The
  /// tagger's lexicon may change between macOS versions; a word it doesn't know stays unknown.
  static func commonWordLemma(_ straightLine: String, at token: ScanToken) -> Bool {
    let s = WordClasses.foldAccents(straightLine)
    let tagger = NLTagger(tagSchemes: [.lemma])
    tagger.string = s
    tagger.setLanguage(.english, range: s.startIndex..<s.endIndex)
    guard token.start < s.count else { return false }
    let at = s.index(s.startIndex, offsetBy: token.start)
    let (lemma, _) = tagger.tag(at: at, unit: .word, scheme: .lemma)
    guard let l = lemma?.rawValue, let c = l.first else { return false }
    return c.isLowercase
  }

  func closedCompound(_ text: String) -> WordLex? {
    let t = text
    guard t.count >= 6, t.allSatisfy({ $0.isASCII && $0.isLetter && $0.isLowercase }) else { return nil }
    let w = t, cs = Array(w)
    var lemmas: NLTagger?
    func plainWord(_ s: String) -> Bool {
      if lemmas == nil { lemmas = NLTagger(tagSchemes: [.lemma]) }
      guard let tagger = lemmas else { return false }
      tagger.string = s
      tagger.setLanguage(.english, range: s.startIndex..<s.endIndex)
      let (lemma, _) = tagger.tag(at: s.startIndex, unit: .word, scheme: .lemma)
      guard let l = lemma?.rawValue, !l.isEmpty else { return s.count > 4 }
      return l.first?.isUppercase != true
    }
    func word(_ s: String) -> Bool {
      guard s.contains(where: { "aeiouy".contains($0) }), let ps = dictionary.pronunciations(of: s) else { return false }
      return ps.contains { $0.hasVowel }
    }
    func consonant(_ c: Character) -> Bool { !"aeiou".contains(c) }
    // Offsets of macOS's hyphenation points (the pieces' running lengths).
    var breaks = Set<Int>(), at = 0
    for p in PronouncingDictionary.hyphenationPieces(w).dropLast() { at += p.count; breaks.insert(at) }
    var best: (Int, Int)?   // (shorter part, first part length)
    for k in 3...(cs.count - 3) where breaks.contains(k) {
      let a = String(cs[..<k]), b = String(cs[k...])
      guard consonant(cs[k]), !(cs[k] == cs[k - 1]), !MeterScanner.suffixParts.contains(b),
            !WordClasses.function.contains(b), !WordClasses.function.contains(a) || ["for", "with", "ere"].contains(a),
            !MeterScanner.boundPrefixes.contains(a), word(a), word(b), plainWord(a), plainWord(b) else { continue }
      let score = (min(a.count, b.count), a.count)
      if best == nil || score > best! { best = score }
    }
    guard let (_, k) = best else { return nil }
    let a = String(cs[..<k]), b = String(cs[k...])
    guard var lex = Lexicon.compound(a + "-" + b, dictionary, settings) else { return nil }
    lex.built = "\(w) = \(lex.reading.replacingOccurrences(of: "-", with: " + ")) (closed compound)"
    lex.compoundClosed = true
    return lex
  }

  func analyse(_ line: String) -> Analysed {
    let straight = ScanText.straighten(line)
    let tokens = ScanText.tokenize(line)
    var lexes = tokens.map { Lexicon.analyse($0.text, dictionary, settings) }
    let (partner, clitic, ownSyllable) = joinClitics(tokens, &lexes)
    var unsplit: [Int: WordLex] = [:]
    for i in lexes.indices where lexes[i].unknown && !lexes[i].noVowel && !clitic[i] {
      var text = tokens[i].text
      // A capitalised first word is split only if NLTagger knows it, in this line, as a common word (a lower-case
      // lemma: Straightway), never a name (Theban, Dumfries). Anywhere else a capital keeps a word unsplit.
      if i == 0, text.first?.isUppercase == true, text.dropFirst().allSatisfy({ $0.isLowercase }),
         MeterScanner.commonWordLemma(straight, at: tokens[i]) { text = text.lowercased() }
      if let c = closedCompound(text) { unsplit[i] = lexes[i]; lexes[i] = c }
    }
    let (tags, lastTags) = tokens.isEmpty ? ([], []) : WordClasses.partTags(straight, tokens: tokens)
    // A solid compound the tagger reads as a verb follows the compound rule only with a particle or for- / with- /
    // fore- in front (outSOARED, forSWORE). Any other is left unknown (vouchSAFE, gainSAID, partook = par + took): its
    // stress can't be told from its parts. Not for the line's first word, which the tagger reads as an imperative
    // when it can't place it (whitebeam alone); a capitalised first word is split only as a common word (above).
    for (i, original) in unsplit where i > 0 && tags[i] == .verb {
      let f = lexes[i].compoundParts?.first.map(PronouncingDictionary.normalize) ?? ""
      if !(MeterScanner.closedParticlePrefixes.contains(f) || ["for", "with", "ere", "fore"].contains(f)) { lexes[i] = original }
    }
    let norm = lexes.map(\.base)
    let raw = tokens.map(\.text)
    // A host after a front clitic ('T is) opens the phrase the clitic opens.
    let starts = tokens.indices.map { i in tokens[i].breakBefore || (partner[i].map { clitic[$0] && $0 < i && tokens[$0].breakBefore } ?? false) }
    let participle = tokens.indices.map {
      WordClasses.looksParticiple(PronouncingDictionary.normalize(tokens[$0].text), base: norm[$0], built: lexes[$0].built, dictionary)
    }
    // The word-class rules don't take the tagger's guess for a word CMUdict can't read (it called "oaken" a verb, which
    // made "On oaken settle" an adverb particle opening its clause): an unknown word has no tag for them.
    let ruleTags = tokens.indices.map { lexes[$0].unknown ? nil : tags[$0] }
    // Punctuation after the line's last word ends its phrase (a particle there has no object: rung out,).
    let endsPhrase = tokens.last?.breakAfter ?? false
    var fn = tokens.indices.map {
      WordClasses.isFunction($0, words: norm, raw: raw, tags: ruleTags, phraseStart: starts[$0], starts: starts,
                             participle: participle, endsPhrase: endsPhrase, ends: tokens.map(\.breakAfter))
    }
    for i in tokens.indices where clitic[i] || ownSyllable[i] { fn[i] = true }
    for i in lexes.indices {
      // Neutral prepositions: one option, speech stress, free for the beat (the DP and `marks` read `neutral`).
      if !lexes[i].unknown, lexes[i].options.first?.specs.count == 2, neutralUse(i, norm: norm, tokens: tokens, tags: tags) {
        let first = MeterScanner.neutralFirstStress.contains(norm[i])
        var o = WordOption(specs: first ? [.primary, .unstressed] : [.unstressed, .primary], cost: 0, reading: lexes[i].reading)
        o.neutral = true
        lexes[i].options = [o]
      }
      // Compound stress by the rule; the other reading costs extra and is reported as a variant.
      if lexes[i].compoundParts != nil {
        let last = MeterScanner.compoundStressLast(lexes[i], firstTag: tags[i], lastTag: lastTags[i])
        lexes[i].options = lexes[i].options.map { o in
          guard let cl = o.compoundLast, cl != last else { return o }
          var o = o
          o.cost += settings.compoundLaterStress
          o.variant = [o.variant, "\(lexes[i].reading): stress on the \(cl ? "last" : "first") part, against the compound rule"]
            .compactMap { $0 }.joined(separator: "; ")
          return o
        }
      }
    }
    var options: [[(specs: [SyllableKind], opt: WordOption)]] = []
    for (i, lx) in lexes.enumerated() {
      // A built compound's two readings are priced by the compound rule above, never as a CMUdict noun / verb pair.
      var os = lx.compoundParts != nil ? lx.options
        : MeterScanner.stressPair(lx.options, word: norm[i], tag: tags[i], cost: settings.stressPairAgainstTag)
      // Synaloepha: the / to before a word of 2+ syllables starting with a vowel letter (optional, costed).
      if (norm[i] == "the" || norm[i] == "to"), i + 1 < tokens.count, startsWithVowel(tokens[i + 1].text),
         lexes[i + 1].options.contains(where: { $0.specs.count >= 2 && !$0.specs.contains(.unknown) }) {
        os.append(WordOption(specs: [.monoFunction], cost: settings.synaloepha,
                             note: "synaloepha: \(norm[i]) + \(tokens[i + 1].text.lowercased())", proclitic: true, reading: norm[i]))
      }
      options.append(os.map { o in (o.specs.map { MeterScanner.kind($0, function: fn[i]) }, o) })
    }
    let verb = tokens.indices.map { !fn[$0] && tags[$0] == .verb }
    let paired = lexes.map { MeterScanner.isStressPair($0.options) }
    return Analysed(line: line, tokens: tokens, lexes: lexes, function: fn, verb: verb, paired: paired, options: options,
                    starts: starts, partner: partner, clitic: clitic, ownSyllable: ownSyllable)
  }

  /// A syllable spec as the scanner places it: a monosyllable by its word class; the poet's accent as a primary
  /// (always `/`; the syllable's lexical class is kept apart, see `WordOption.lexical`).
  static func kind(_ sp: SylSpec, function: Bool) -> SyllableKind {
    switch sp {
    case .primary: .primary
    case .secondary: .secondary
    case .unstressed: .unstressed
    case .mono, .monoElided: function ? .weakMonosyllable : .strongMonosyllable
    case .monoContent: .strongMonosyllable
    case .monoFunction: .weakMonosyllable
    case .unknown: .unknown
    case .accent: .primary
    }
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
  struct Syl {
    let kind: SyllableKind; let word: Int; let phraseStart: Bool; let merged: Bool; let soft: Bool
    /// A syllable of a neutral preposition (v2-c); `kind` is its speech stress.
    var neutral = false
    /// The poet's accent mark makes this syllable a stress (`kind` is then `.primary`); `lexical` is its class without
    /// the mark (CMUdict's stress, or a monosyllable's word class). Nil: the same as `kind`.
    var accent = false
    var lexical: SyllableKind? = nil
    /// The one syllable of a content polysyllable shortened by elision (crying as one syllable, heav'n): placed as a
    /// content monosyllable, but never demoted (rule 2, fix 6).
    var elided = false
  }

  /// A word option's syllables (word `word`; `verb`: the word is tagged as a verb; `neutral`: a neutral preposition).
  func syllables(_ kinds: [SyllableKind], word: Int, phraseStart: Bool, verb: Bool, paired: Bool = false,
                 neutral: Bool = false) -> [Syl] {
    func stressed(_ k: SyllableKind) -> Bool { k == .primary || k == .secondary }
    return kinds.enumerated().map { j, k in
      let soft = !neutral && ((k == .primary && !paired && ((j > 0 && stressed(kinds[j - 1])) || (j + 1 < kinds.count && stressed(kinds[j + 1]))))
        || (k == .strongMonosyllable && kinds.count == 1 && verb))
      return Syl(kind: k, word: word, phraseStart: j == 0 && phraseStart, merged: false, soft: soft, neutral: neutral)
    }
  }

  /// The previous syllable, whose cost is charged once the next one is known. `afterOff`: the syllable before it
  /// was an off-beat. `afterInversion`: the syllable before it was a stress at the start of a phrase, in an off-beat,
  /// in the same phrase as this one (the first half of an inversion). `neutral`: 1 or 2 for the first or second
  /// syllable of a neutral preposition, 0 otherwise.
  struct Prev: Hashable {
    let kind: Int; let beat: Bool; let phraseStart: Bool; let left: Int; let soft: Bool   // kind 6 = none
    var afterOff = false
    var afterInversion = false
    var neutral = 0
  }

  /// A neutral preposition costs nothing when either of its syllables is on a beat (v2-c). `p`: one of its syllables;
  /// `nextBeat`: whether the syllable after `p` is on a beat (nil at the line's end).
  static func neutralHasBeat(_ p: Prev, nextBeat: Bool?) -> Bool {
    p.neutral == 1 ? (p.beat || nextBeat == true) : (p.beat || !p.afterOff)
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
      r = r * 2 + (p.afterInversion ? 1 : 0)
      return r * 3 + p.neutral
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
    var tie = Tie()
  }

  /// The tie-break between alignments of equal cost (research/25 fix 7), in this order:
  /// 1. fewer function words on a beat (promoted or not: a natural reading puts its beats on content words);
  /// 2. then fewer stressed syllables off the beat (a content monosyllable or a polysyllable's primary stress);
  /// 3. then, still equal, the first found, in the fixed order of `Key.rank`, as before (repeatable on every run).
  /// Costs are equal when they differ by at most 1e-9 (they are sums of settings).
  /// In *By and by they shall marry*, two dactylic alignments could cost the same; the tie-break takes *BY and BY
  /// they shall MAR-ry* (no function word on a beat) over *BY and by THEY shall* (they promoted, by off the beat).
  struct Tie: Comparable {
    var weakOnBeat = 0
    var stressOffBeat = 0
    static func < (a: Tie, b: Tie) -> Bool { (a.weakOnBeat, a.stressOffBeat) < (b.weakOnBeat, b.stressOffBeat) }
    /// The count after placing syllable `s` on a beat or off it.
    func adding(_ s: Syl, beat: Bool) -> Tie {
      var t = self
      if s.neutral { return t }
      if beat && s.kind == .weakMonosyllable { t.weakOnBeat += 1 }
      if !beat && (s.kind == .strongMonosyllable || s.kind == .primary) { t.stressOffBeat += 1 }
      return t
    }
  }

  /// Keep the stored alignment (`old`) rather than a new one? The cheaper wins; on equal cost, the tie-break (`Tie`);
  /// fully equal, the one found first.
  static func keepOld(_ oldCost: Double, _ oldTie: Tie, _ newCost: Double, _ newTie: Tie) -> Bool {
    if oldCost < newCost - 1e-9 { return true }
    if newCost < oldCost - 1e-9 { return false }
    return !(newTie < oldTie)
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
    /// The poet's accents: which syllables carry one, and their classes without it.
    func accented(_ syls: [Syl], word: Int, _ o: (specs: [SyllableKind], opt: WordOption)) -> [Syl] {
      var out = syls
      // Fix 6: the one syllable of a content polysyllable shortened by elision keeps its primary stress: never
      // demoted, and reported as the word's primary.
      let sp = o.opt.lexical ?? o.opt.specs
      if sp.count == out.count && !an.function[word] {
        for j in out.indices where sp[j] == .monoElided { out[j].elided = true; out[j].lexical = .primary }
      }
      guard let lex = o.opt.lexical, lex.count == syls.count else { return out }
      for j in out.indices {
        out[j].accent = o.opt.specs[j] == .accent
        out[j].lexical = lex[j] == .monoElided && !an.function[word] ? .primary : MeterScanner.kind(lex[j], function: an.function[word])
      }
      return out
    }
    if let mi = ch.mergeOption {
      let m = an.options[i + 1][mi]
      let rest = accented(syllables(m.specs, word: i + 1, phraseStart: false, verb: an.verb[i + 1], paired: an.paired[i + 1]),
                          word: i + 1, m)
      let head = rest[0]
      var merged = Syl(kind: head.kind, word: i, phraseStart: an.starts[i], merged: true, soft: head.soft,
                       accent: head.accent, lexical: head.lexical)
      merged.elided = head.elided
      return [merged] + rest.dropFirst()
    }
    let o = an.options[i][ch.option]
    return accented(syllables(o.specs, word: i, phraseStart: an.starts[i], verb: an.verb[i],
                              paired: an.paired[i], neutral: o.opt.neutral), word: i, o)
  }

  // MARK: The writer's marks (DECISIONS 2026-12-04)

  /// Where the writer's marks fall among `syls` (a line's syllables in scan order): syllable index → stressed. A mark
  /// with a word and part goes on that syllable of that word (a merged syllable counts as the first of the word after
  /// it; see `WriterStress.place`); one without goes on its index (none past the line's end). Marks are placed in key
  /// order; a later one on the same syllable wins.
  func placeWriterMarks(_ pins: [Int: WriterStress], _ syls: [Syl]) -> [Int: Bool] {
    WriterStress.place(pins, syls.map { ($0.word, $0.merged) })
  }

  /// `syls` as the fitting and the marks see them once the writer has marked some: a neutral preposition with a marked
  /// syllable is no longer free to follow the beat (its other syllable keeps its speech stress). With `asStresses`,
  /// each marked syllable also becomes a fixed stress for the alignment: stressed as a primary, light as an unstressed
  /// syllable, neither yielding (the word it belongs to is unchanged).
  func withWriterMarks(_ syls: [Syl], _ placed: [Int: Bool], asStresses: Bool) -> [Syl] {
    let words = Set(placed.keys.map { syls[$0].word })
    return syls.enumerated().map { k, s in
      var t = s
      if words.contains(s.word) { t.neutral = false }
      if asStresses, let st = placed[k] {
        t = Syl(kind: st ? .primary : .unstressed, word: s.word, phraseStart: s.phraseStart, merged: s.merged, soft: false)
      }
      return t
    }
  }

  /// Best fit for each foot count (1…maxFeet) of one family.
  /// `frozen` (with `pins`): the writer's marks are set. Each word keeps the reading (and the merges) of `frozen`, the
  /// choices of the fit the marks were placed on, so syllable indexes don't move; `pins` (syllable index → stressed)
  /// are fixed stresses there, and only the beats are fitted again. Nil: every reading is tried, as always.
  func fits(_ an: Analysed, _ f: MeterFamily, frozen: [Choice]? = nil, pins: [Int: Bool] = [:]) -> [Int: Fit] {
    let n = an.tokens.count
    guard n > 0 else { return [:] }
    var layers = [[Key: Entry]](repeating: [:], count: n + 1)
    let start = Key(a: AState(foot: 0, phase: 0), p: Prev(kind: 6, beat: false, phraseStart: false, left: 0, soft: false))
    layers[0][start] = Entry(cost: 0, from: nil, fromLayer: -1, choice: nil, beats: [], labels: [])
    // The frozen choices by first word, with their syllables as the alignment sees them (marks as fixed stresses).
    var fixed: [Int: (Choice, [Syl])] = [:]
    if let frozen {
      let all = frozen.map { choiceSyllables(an, $0) }
      let seen = withWriterMarks(all.flatMap { $0 }, pins, asStresses: true)
      var at = 0
      for (ch, s) in zip(frozen, all) { fixed[ch.word] = (ch, Array(seen[at..<(at + s.count)])); at += s.count }
    }

    for i in 0..<n {
      if layers[i].isEmpty { continue }
      // Choices at word i: each option alone, or a proclitic option merged into an option of word i + 1.
      var choices: [(Choice, [Syl], Double, Int)] = []   // choice, syllables, option cost, next layer
      if frozen != nil {
        if let (ch, syls) = fixed[i] {
          let oc = ch.mergeOption.map { an.options[i][ch.option].opt.cost + an.options[i + 1][$0].opt.cost }
            ?? an.options[i][ch.option].opt.cost
          choices.append((ch, syls, oc, ch.mergeOption == nil ? i + 1 : i + 2))
        }
      } else {
      for (oi, o) in an.options[i].enumerated() {
        if o.opt.proclitic {
          guard i + 1 < n, startsWithVowel(an.tokens[i + 1].text) else { continue }
          for (mi, m) in an.options[i + 1].enumerated() where m.specs.count >= 2 && !m.opt.proclitic && !m.opt.neutral {
            let ch = Choice(word: i, option: oi, mergeOption: mi)
            choices.append((ch, choiceSyllables(an, ch), o.opt.cost + m.opt.cost, i + 2))
          }
        } else {
          let ch = Choice(word: i, option: oi, mergeOption: nil)
          choices.append((ch, choiceSyllables(an, ch), o.opt.cost, i + 1))
        }
      }
      }
      for (key, entry) in layers[i].sorted(by: { Key.ordered($0.key, $1.key) }) {
        for (choice, syls, oc, next) in choices {
          // Expand the syllables through the automaton.
          var paths: [(AState, Prev, Double, [Bool], [Mark], Tie)] = [(key.a, key.p, entry.cost + oc, [], [], entry.tie)]
          for (j, sy) in syls.enumerated() {
            var nextPaths: [(AState, Prev, Double, [Bool], [Mark], Tie)] = []
            func add(_ x: (AState, Prev, Double, [Bool], [Mark], Tie)) { nextPaths.append(x) }
            for (a, p, c, beats, labels, tie) in paths {
              for stp in steps(f, a) where stp.to.foot <= MeterScanner.maxFeet {
                var cost = c + stp.cost
                // A neutral syllable reads as stressed on a beat and unstressed off it.
                let here: Ctx = sy.neutral ? (stp.beat ? .strong : .weak) : MeterScanner.ctx(sy.kind)
                if p.kind != 6 && !(p.neutral != 0 && MeterScanner.neutralHasBeat(p, nextBeat: stp.beat)) {
                  cost += sylCost(MeterScanner.kinds[p.kind], beat: p.beat, left: Ctx(rawValue: p.left)!,
                                  right: sy.phraseStart ? .none : here, phraseStart: p.phraseStart, soft: p.soft,
                                  double: !p.beat && (p.afterOff || !stp.beat), inverted: f == .iambic && p.afterInversion)
                }
                let pctx: Ctx = p.kind == 6 ? .none
                  : (p.neutral != 0 ? (p.beat ? .strong : .weak) : MeterScanner.ctx(MeterScanner.kinds[p.kind]))
                let left: Ctx = (p.kind == 6 || sy.phraseStart) ? .none : pctx
                let np = Prev(kind: MeterScanner.kindIndex(sy.kind), beat: stp.beat, phraseStart: sy.phraseStart, left: left.rawValue,
                              soft: sy.soft, afterOff: p.kind != 6 && !p.beat,
                              afterInversion: p.kind == 0 && p.neutral == 0 && !p.beat && p.phraseStart && !sy.phraseStart,
                              neutral: sy.neutral ? (j == 0 ? 1 : 2) : 0)
                add((stp.to, np, cost, beats + [stp.beat], stp.label.map { labels + [(j, $0.0, $0.1)] } ?? labels,
                     tie.adding(sy, beat: stp.beat)))
              }
            }
            // Inside a long word the paths multiply: those that reach the same state are merged (the cheapest kept,
            // with the tie-break and then the first on a tie, as at word boundaries; what follows depends only on the
            // state), so a long word costs linear, not exponential, time. Short words never reach the threshold, and
            // merging there would change nothing but speed.
            if nextPaths.count > 32 {
              var merged: [(AState, Prev, Double, [Bool], [Mark], Tie)] = []
              var at: [Key: Int] = [:]
              for x in nextPaths {
                let k = Key(a: x.0, p: x.1)
                if let i = at[k] { if !MeterScanner.keepOld(merged[i].2, merged[i].5, x.2, x.5) { merged[i] = x } }
                else { at[k] = merged.count; merged.append(x) }
              }
              nextPaths = merged
            }
            paths = nextPaths
          }
          for (a, p, c, beats, labels, tie) in paths {
            let k = Key(a: a, p: p)
            if let old = layers[next][k], MeterScanner.keepOld(old.cost, old.tie, c, tie) { continue }
            layers[next][k] = Entry(cost: c, from: key, fromLayer: i, choice: choice, beats: beats, labels: labels, tie: tie)
          }
        }
      }
    }
    // Finals: charge the last syllable, add the ending's cost, keep the best per foot count (tie-break: `Tie`).
    var best: [Int: (Double, Key, (Deviation.Kind, String)?, Tie)] = [:]
    for (k, e) in layers[n].sorted(by: { Key.ordered($0.key, $1.key) }) {
      guard let (fc, fl) = finish(f, k.a), k.p.kind != 6 else { continue }
      let lastCost = k.p.neutral != 0 && MeterScanner.neutralHasBeat(k.p, nextBeat: nil) ? 0
        : sylCost(MeterScanner.kinds[k.p.kind], beat: k.p.beat, left: Ctx(rawValue: k.p.left)!, right: .none,
                  phraseStart: k.p.phraseStart, soft: k.p.soft, double: false,
                  inverted: f == .iambic && k.p.afterInversion)   // not at the line end: "fought so well" ends a dactylic dimeter
      let c = e.cost + fc + lastCost
      if let b = best[k.a.foot], MeterScanner.keepOld(b.0, b.3, c, e.tie) { continue }
      best[k.a.foot] = (c, k, fl, e.tie)
    }
    var out: [Int: Fit] = [:]
    for (feet, (c, key, fl, _)) in best {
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

  // MARK: Marks (conventions 1–4, v2)

  /// Performance marks for an aligned line. First marks (rules 2–4): a primary `/`, a secondary `/` on a beat and `x`
  /// off it, unstressed `x`, a content monosyllable `/`, a function word `x`; a neutral preposition `/` on its beat
  /// syllable and `x` on the other (speech stress when neither is on a beat). Then demotion and promotion.
  /// `pins`: the writer's marks (syllable index → stressed). Each is the syllable's mark as given, read as such by its
  /// neighbours, and never demoted or promoted.
  func marks(_ syls: [Syl], beats: [Bool]?, pins: [Int: Bool] = [:]) -> (marks: [Character], promoted: [Int], demoted: [Int]) {
    // A neutral word with a syllable on a beat follows the beat (v2-c).
    var neutralOnBeat = Set<Int>()
    if let beats { for i in syls.indices where syls[i].neutral && beats[i] { neutralOnBeat.insert(syls[i].word) } }
    var m: [Character] = syls.indices.map { i in
      if syls[i].neutral, neutralOnBeat.contains(syls[i].word), let beats { return beats[i] ? "/" : "x" }
      switch syls[i].kind {
      case .primary: return "/"
      case .secondary: return (beats?[i] ?? false) ? "/" : "x"
      case .unstressed: return "x"
      case .strongMonosyllable: return "/"
      case .weakMonosyllable: return "x"
      case .unknown: return "?"
      }
    }
    for (i, st) in pins { m[i] = st ? "/" : "x" }
    guard let beats else { return (m, [], []) }
    var promoted: [Int] = [], demoted: [Int] = []
    // Demotion first, judged on the first marks (rule 4, v2-a): a content monosyllable on an off-beat with a `/`
    // directly beside it in the same phrase is x. Line and phrase edges count as x, so a strong word opening a line
    // or phrase before an x keeps its stress (LOVE is too YOUNG: an initial inversion). Then promotion (rule 3): a
    // function word on a beat between two x syllables (after demotion; the line's edges count as x) is /.
    // Fix 6: a content polysyllable read in one syllable by an elision (Crying, heav'n) keeps its primary: never demoted.
    let first = m
    for i in syls.indices where syls[i].kind == .strongMonosyllable && !beats[i] && !syls[i].elided && pins[i] == nil {
      let leftStress = i > 0 && !syls[i].phraseStart && first[i - 1] == "/"
      let rightStress = i + 1 < syls.count && !syls[i + 1].phraseStart && first[i + 1] == "/"
      if leftStress || rightStress { m[i] = "x"; demoted.append(i) }
    }
    for i in syls.indices where syls[i].kind == .weakMonosyllable && beats[i] && pins[i] == nil {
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

  /// research/25a: the fewest syllables a word is said in with nothing shortened, so its plain note can tell a
  /// shortening (heav'n, earliest in 2, loveliest in 2) from an ordinary length (cheer'd in 1, delay'd in 2, our in 1).
  /// The shortest of: the word's own readings that carry no elision and sound no -ed (a built word's parts give its
  /// built length), and every CMUdict reading of the form it was read as, or of the full form an elision note names
  /// (our's one-syllable reading counts; 'twere = it were is two). Nil when none is known. Wording only: no mark,
  /// beat or cost reads it.
  func usualSyllables(_ lex: WordLex, option o: WordOption) -> Int? {
    var counts = lex.options.filter { op in
      let n = op.note ?? ""
      return !op.proclitic && !n.contains("elision") && !n.contains("-ed sounded")
    }.map(\.specs.count).filter { $0 > 0 }
    var forms = [o.reading]
    if let note = o.note,
       let seg = note.components(separatedBy: "; ").first(where: { $0.hasPrefix("elision: ") && $0.contains(" = ") }),
       let eq = seg.range(of: " = ") {
      var full = String(seg[eq.upperBound...])
      for cut in [", ", " (", " less ", " + "] { if let c = full.range(of: cut) { full = String(full[..<c.lowerBound]) } }
      forms.append(full)
    }
    for form in forms where !form.isEmpty && !form.contains("+") {
      var total = 0, known = true
      for w in form.split(separator: " ").map(String.init) {
        let ps = dictionary.pronunciations(of: w) ?? []
        let ns = ps.enumerated().filter { $0.offset == 0 || !Lexicon.spelledOut($0.element, word: w) }
          .map(\.element.syllableCount).filter { $0 > 0 }
        guard let m = ns.min() else { known = false; break }
        total += m
      }
      if known { counts.append(total) }
    }
    return counts.min()
  }

  /// `pins`: the writer's marks (`WriterStress`), placed on this scan's syllables by `placeWriterMarks`.
  func build(_ an: Analysed, fit: Fit?, meter: Meter?, extra: [Deviation] = [], pins: [Int: WriterStress] = [:]) -> LineScan {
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
           let mi = cheapest(i + 1, { o, sp in !o.proclitic && !o.neutral && sp.count >= 2 }) {
          let ch = Choice(word: i, option: pi, mergeOption: mi)
          choices.append(ch)
          s += choiceSyllables(an, ch)
          i += 2
          continue
        }
        var oi = cheapest(i, { o, _ in !o.proclitic }) ?? 0
        // A function word CMUdict reads first in two syllables with the stress on the first (our as AW1 ER0) but
        // also in one (AW1 R) takes the one: rule 11 shows a function word as x, as a metered scan does by eliding it.
        if an.function[i], an.options[i][oi].specs == [.primary, .unstressed],
           let mono = cheapest(i, { o, sp in !o.proclitic && !o.neutral && sp.count == 1 }) {
          oi = mono
        }
        let ch = Choice(word: i, option: oi, mergeOption: nil)
        choices.append(ch)
        s += choiceSyllables(an, ch)
        i += 1
      }
      syls = s
    }
    let placed = pins.isEmpty ? [:] : placeWriterMarks(pins, syls)
    var (mk, promoted, demoted) = placed.isEmpty ? marks(syls, beats: fit?.beats)
      : marks(withWriterMarks(syls, placed, asStresses: false), beats: fit?.beats, pins: placed)
    // A word CMUdict gives two equal primary stresses (outside, thirteen: kind secondary, either may take a beat)
    // shows them as / in a plain display, where no beat decides between them (convention 2).
    let equal = equalStressWords(syls)
    if fit == nil {
      for i in syls.indices where syls[i].kind == .secondary && equal.contains(syls[i].merged ? syls[i].word + 1 : syls[i].word)
        && placed[i] == nil {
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
    // A clitic printed apart has no syllable of its own: `-` (fix 4; the joined syllable's mark is on its host).
    for i in an.tokens.indices where an.clitic[i] && groups[i].isEmpty { groups[i] = "-" }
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
      let built = an.lexes[i].unknown ? nil : an.lexes[i].built
      // The built mark in plain words (used for the built deviation, and for a reading note that only names the parts).
      var builtPlain: String?
      // A spaced contraction's two words as printed ("'T were"): a reading note on the host is about the pair, not
      // the host alone ('T were is said in one syllable; were itself isn't shortened).
      var noteWord = t.text
      if let p = an.partner[i], !an.ownSyllable[i], !an.ownSyllable[p] {
        noteWord = "\(an.tokens[min(i, p)].text) \(an.tokens[max(i, p)].text)"
      }
      if let b = built {
        let sides = b.components(separatedBy: " = ")
        let rhs = sides.dropFirst().joined(separator: " = ")
        if let p = an.partner[i] {
          // A spaced contraction: "'T is = 'tis ('t printed apart, joined)"; after a sibilant the clitic keeps its own
          // syllable ("church 's = church's ('s printed apart, its own syllable)").
          let joined = rhs.components(separatedBy: " (").first ?? rhs
          let c = an.clitic[i] ? t.text : an.tokens[p].text
          builtPlain = an.ownSyllable[p]
            ? "\(sides.first ?? t.text) is read as one word, \(joined); \(c) is said as a light syllable of its own."
            : "\(sides.first ?? t.text) is read as one word, \(joined); \(c) has no syllable of its own."
        } else {
          builtPlain = "\(t.text) isn't in the dictionary as spelled, so it is read as \(PlainWords.built(rhs))."
        }
      }
      // A variant reading is its own deviation (kind .variant), apart from any elision read on top of it.
      if let v = o?.variant {
        devs.append(Deviation(kind: .variant, text: v, syllables: sylsOf(i), plain: PlainWords.variant(v, word: t.text, marks: groups[i])))
      }
      if let note = o?.note {
        devs.append(Deviation(kind: o!.noteKind, text: note, syllables: sylsOf(i),
                              plain: PlainWords.note(note, word: noteWord, syllables: sylsOf(i).count,
                                                     usual: usualSyllables(an.lexes[i], option: o!), builtPlain: builtPlain)))
      }
      words.append(ScannedWord(text: t.text, range: t.start..<t.end, reading: o?.reading ?? an.lexes[i].reading,
                               marks: groups[i], unknown: an.lexes[i].unknown, functionWord: an.function[i],
                               built: built, variant: o?.variant,
                               clitic: an.clitic[i], joinedWith: an.partner[i]))
      if !placed.isEmpty && sylsOf(i).contains(where: { placed[$0] != nil }) { words[words.count - 1].writerMarked = true }
      // Built words are shown as built, with their parts (convention 10). A spaced contraction's two words share one
      // built mark (one deviation, on the host's syllables).
      if let b = built, let plain = builtPlain {
        devs.append(Deviation(kind: .built, text: "built: \(b)", syllables: sylsOf(i), plain: plain))
      }
    }
    for i in promoted {
      let w = an.tokens[syls[i].word].text
      devs.append(Deviation(kind: .promotion, text: "promoted: \(w)", syllables: [i],
                            plain: "\(w) takes a beat between two light syllables."))
    }
    for i in demoted {
      let w = an.tokens[syls[i].word].text
      devs.append(Deviation(kind: .demotion, text: "demoted: \(w)", syllables: [i],
                            plain: "\(w) is said lightly, beside a stronger stress."))
    }
    if let fit, let meter {
      // Inversions and off-beat stresses, foot by foot.
      var reported = Set<Int>()
      for i in syls.indices where !fit.beats[i] && mk[i] == "/" {
        guard let ft = feetOf[i], !reported.contains(ft) else { continue }
        let inFoot = syls.indices.filter { feetOf[$0] == ft }
        guard let b = inFoot.first(where: { fit.beats[$0] }) else { continue }
        if mk[b] == "/" {
          // research/25a: a stressed syllable off the beat whose beat is stressed too (HANGS a THRUSH, anapestic;
          // MISSED, HOW you, dactylic) had no note. Marks and beats are unchanged; this only says what they show.
          reported.insert(ft)
          let off = inFoot.filter { !fit.beats[$0] && mk[$0] == "/" }
          let bw = an.tokens[syls[b].word].text
          var others: [String] = []
          for k in off where syls[k].word != syls[b].word {
            let w = an.tokens[syls[k].word].text
            if !others.contains(w) { others.append(w) }
          }
          var plain: [String] = []
          if !others.isEmpty {
            let one = others.count == 1
            plain.append("\(others.joined(separator: " and ")) \(one ? "is" : "are") stressed but \(one ? "isn't" : "aren't") on a beat; beat \(ft), \(bw), is stressed too.")
          }
          if off.contains(where: { syls[$0].word == syls[b].word }) {
            plain.append("\(bw) is stressed on two syllables, but only one of them is on a beat (beat \(ft)).")
          }
          devs.append(Deviation(kind: .offBeatStress, text: "stress off the beat at foot \(ft), beside a stressed beat",
                                syllables: (off + [b]).sorted(), plain: plain.joined(separator: " ")))
          continue
        }
        if mk[b] == "x" {
          reported.insert(ft)
          let sw = an.tokens[syls[i].word].text, bw = an.tokens[syls[b].word].text
          if meter.family.binary {
            let text = ft == 1 ? "inversion at foot 1" : (syls[min(i, b)].phraseStart ? "inversion at foot \(ft) (after a pause)" : "inversion at foot \(ft)")
            let plain = i < b
              ? (syls[i].word == syls[b].word
                 ? "The pattern turns round at beat \(ft): \(sw) is stressed just before the beat, and its next syllable, on the beat, is light."
                 : "The pattern turns round at beat \(ft): \(sw) is stressed just before the beat, and \(bw), on the beat, is light.")
              : "The pattern turns round at beat \(ft): \(bw), on the beat, is light, and \(sw) after it is stressed."
            devs.append(Deviation(kind: .inversion, text: text, syllables: inFoot, plain: plain))
          } else {
            devs.append(Deviation(kind: .offBeatStress, text: "stress off the beat at foot \(ft)", syllables: inFoot,
                                  plain: "\(sw) is stressed but falls between beats, beside beat \(ft), which is light."))
          }
        }
      }
    }
    for (i, w) in words.enumerated() where w.unknown {
      let why = an.lexes[i].noVowel ? "CMUdict gives it no vowel" : "not in CMUdict"
      // Syllables of the word the writer marked show their marks, not ?.
      let own = sylsOf(i), marked = own.filter { placed[$0] != nil }.count
      if marked > 0 && !own.isEmpty {
        let all = marked == own.count
        let plain = "\(w.text) isn't in the pronouncing dictionary; " + (all ? "the stress shown is your mark." : "only the syllables you marked show a stress (the rest show ?).")
        devs.append(Deviation(kind: .unknownWord, text: "unknown word: \(w.text) (\(why); \(all ? "your marks shown" : "your marks shown, the rest as ?"))",
                              syllables: own, plain: plain))
        continue
      }
      let plain = an.lexes[i].noVowel ? "The dictionary gives \(w.text) no vowel, so its stress isn't shown (?)."
        : "\(w.text) isn't in the pronouncing dictionary, so its stress isn't shown (?)."
      devs.append(Deviation(kind: .unknownWord, text: "unknown word: \(w.text) (\(why); shown as ?)", syllables: sylsOf(i), plain: plain))
    }
    devs += extra
    func scanned(_ devs: [Deviation]) -> [ScannedSyllable] {
      syls.enumerated().map { i, s in
        // An accented syllable reports its lexical class (CMUdict's stress, or a monosyllable's word class) as its kind,
        // and the accent apart; its mark is the accent's `/`.
        let k = s.lexical ?? s.kind
        var out = ScannedSyllable(word: s.word, kind: k, position: positions[i], foot: feetOf[i], beat: fit?.beats[i], mark: mk[i],
                                  merged: s.merged, deviations: devs.filter { $0.syllables.contains(i) }.map(\.text),
                                  equalStress: k == .secondary && equal.contains(s.merged ? s.word + 1 : s.word),
                                  neutral: s.neutral, accent: s.accent)
        out.writerMark = placed[i] != nil
        return out
      }
    }
    if !placed.isEmpty {
      // The writer's marks come first, one note each: whose mark it is, on which part of which word, and (when it
      // differs) what the dictionary says, so a mark of theirs is never read as the dictionary's.
      let probe = LineScan(line: an.line, words: words, syllables: scanned([]), meter: nil, feet: nil, cost: 0, deviationDetails: [])
      let chars = Array(an.line)
      var notes: [Deviation] = []
      for i in placed.keys.sorted() {
        let st = placed[i]!, s = syls[i]
        let w = an.tokens[s.word].text
        let r = probe.characterRange(ofSyllable: i).clamped(to: 0..<chars.count)
        let piece = r.isEmpty ? w : String(chars[r])
        let which = sylsOf(s.word).count > 1 && piece != w ? "\(piece) (in \(w))" : w
        let k = s.lexical ?? s.kind
        let dictionary: Bool? = s.neutral || s.accent ? nil : {
          switch k {
          case .primary, .strongMonosyllable: return true
          case .unstressed, .weakMonosyllable: return false
          case .secondary, .unknown: return nil
          }
        }()
        var plain = "You marked \(which) as \(st ? "stressed" : "light")"
        if k == .unknown { plain += "; the dictionary doesn't have this word." }
        else if let d = dictionary, d != st { plain += "; the dictionary reads it \(d ? "stressed" : "light")." }
        else { plain += "." }
        notes.append(Deviation(kind: .writerMark, text: "writer's mark: syllable \(i + 1) (\(piece == w ? w : "\(piece) in \(w)")) \(st ? "/" : "x")",
                               syllables: [i], plain: plain))
      }
      devs = notes + devs
    }
    // One deviation per label: the same label twice (a repeated word promoted twice, a double feminine ending's two
    // syllables) becomes one deviation covering every syllable it touches.
    var merged: [Deviation] = []
    var at: [String: Int] = [:]
    for d in devs {
      if let k = at[d.text] {
        let m = merged[k]
        let syl = m.syllables + d.syllables.filter { !m.syllables.contains($0) }
        merged[k] = Deviation(kind: m.kind, text: m.text, syllables: syl.sorted(), plain: m.plain)
      } else { at[d.text] = merged.count; merged.append(d) }
    }
    devs = merged
    return LineScan(line: an.line, words: words, syllables: scanned(devs), meter: meter, feet: fit?.feet, cost: fit?.cost ?? 0,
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

  /// Scan with a meter given and the writer's marks kept (DECISIONS 2026-12-04, "This line only"). `pinned` maps a
  /// syllable's index in the line's scan (as `scan(_:meter:)` gives it) to the writer's `/` or `x`
  /// (`WriterStress`). Each word keeps the reading that scan chose, so no index moves; the marked syllables keep the
  /// writer's marks, are never promoted or demoted, and count as fixed stresses (stressed as a word's main stress,
  /// light as an unstressed syllable) when the beats are fitted again around them. The result says which marks are
  /// the writer's (`ScannedSyllable.writerMark`, `ScannedWord.writerMarked`, `LineScan.writerMarks`), with a plain note
  /// for each ("You marked gar (in garden) as stressed."). With `pinned` empty this is `scan(_:meter:)`, exactly.
  public func scan(_ line: String, meter: Meter, pinned: [Int: WriterStress]) -> LineScan {
    let an = analyse(line)
    if an.tokens.isEmpty { return build(an, fit: nil, meter: nil) }
    return scan(an, meter: meter, pins: pinned)
  }

  /// The best of a family's fits for a meter: the cheapest once a foot count outside the meter's costs `feetMismatch`
  /// per foot (ties: nearer the counts asked for, then fewer feet). Nil when no foot count fits at all.
  func bestFit(_ all: [Int: Fit], _ allowed: [Int]) -> (fit: Fit, off: Int)? {
    var best: (Double, Fit, Int)?
    // Any foot count the template reaches (1 to `maxFeet`): with no count given, a 9- or 10-foot line is scanned as
    // it is, not squeezed into 8; with counts given, other counts cost `feetMismatch` per foot.
    for (feet, fit) in all {
      let off = allowed.isEmpty ? 0 : allowed.map { abs($0 - feet) }.min()!
      let c = fit.cost + Double(off) * settings.feetMismatch
      if best == nil || c < best!.0 || (c == best!.0 && (off, feet) < (best!.2, best!.1.feet)) { best = (c, fit, off) }
    }
    return best.map { ($0.1, $0.2) }
  }

  /// `cached`: this family's fits for the line, already worked out (`detectAndScanPassage`); the same as computing them.
  /// It feeds only the first fit: a refit around the writer's marks is always worked out here.
  func scan(_ an: Analysed, meter: Meter, cached: [Int: Fit]? = nil, pins: [Int: WriterStress] = [:]) -> LineScan {
    let allowed = meter.feet
    guard let (fit, off) = bestFit(cached ?? fits(an, meter.family), allowed) else {
      // No fit at all (a line too long for `maxFeet` feet of this family): plain beats, and say why.
      let why = Deviation(kind: .feetMismatch, text: "no \(meter.family) fit within \(MeterScanner.maxFeet) feet: plain beats shown",
                          syllables: [])
      return build(an, fit: nil, meter: nil, extra: [why], pins: pins)
    }
    func mismatch(_ f: Fit, _ off: Int) -> [Deviation] {
      off > 0 ? [Deviation(kind: .feetMismatch, text: "\(f.feet) feet, not \(allowed.map(String.init).joined(separator: " or "))", syllables: [])] : []
    }
    if !pins.isEmpty {
      // The writer's marks: placed on this fit's syllables, then the beats fitted again with every word's reading kept.
      let placed = placeWriterMarks(pins, fit.syllables)
      if !placed.isEmpty, let (refit, roff) = bestFit(fits(an, meter.family, frozen: fit.choices, pins: placed), allowed) {
        return build(an, fit: refit, meter: Meter(meter.family, anyOf: meter.feet), extra: mismatch(refit, roff), pins: pins)
      }
    }
    return build(an, fit: fit, meter: Meter(meter.family, anyOf: meter.feet), extra: mismatch(fit, off), pins: pins)
  }

  /// Plain beat display for free verse: lexical stress and word classes only, no template.
  public func plainBeats(_ line: String) -> LineScan { build(analyse(line), fit: nil, meter: nil) }

  /// Plain beat display with the writer's marks kept (see `scan(_:meter:pinned:)`; indexes as `plainBeats(_:)` gives
  /// them). With `pinned` empty this is `plainBeats(_:)`, exactly.
  public func plainBeats(_ line: String, pinned: [Int: WriterStress]) -> LineScan {
    build(analyse(line), fit: nil, meter: nil, pins: pinned)
  }

  /// The beat view's one call (research/25 fix 9): scans a passage, given as its lines, with the writer's choice of
  /// meter, common metre or plain stress. Returns one `LineScan` per line given, in order:
  /// - words: `text`, `range` (character offsets in the line), `reading`, the word's `marks`, `unknown`, `built` (the
  ///   rule and parts, e.g. "whitebeam = white + beam (closed compound)"), `clitic` / `joinedWith` for 'T is;
  /// - syllables: `mark` (`/`, `x`, `?` for a syllable of an unknown word; a bare clitic has no syllable and its word's
  ///   marks are `-`), `beat` (on or off the beat; nil for plain stress, and nil for a line the meter can't fit at all,
  ///   see below), `word`; `characterRange(ofSyllable:)` places a mark over its part of the word;
  /// - `deviationDetails`, each with its syllables and its `plain` wording for the writer (`plainDeviations(atSyllable:)`).
  ///
  /// A line with no words (blank, or only punctuation or figures) comes back empty with `stanzaBreak` set; it ends the
  /// stanza, which matters for common metre: odd lines of each stanza are iambic 4, even lines iambic 3. A given meter
  /// is used as given (a foot count the line doesn't fit costs extra and is reported: "This line has 5 beats, not the
  /// 4 the meter asks for."). A line too long for the meter at any foot count (over `maxFeet`, 10 feet) has no fit:
  /// it comes back with `meter` nil and every syllable's `beat` nil, its natural stresses shown, and the deviation
  /// "The line doesn't fit this meter, so its natural stresses are shown instead." So, with a meter or common metre,
  /// `beat` is set on every syllable exactly when `meter` is set; read `beat` only then, never force it. The call
  /// never runs meter detection, and needs nothing else from this file. Safe to
  /// call from any thread; a 40-line passage takes well under 200 ms once the index is loaded (research/25 bar g).
  public func scanPassage(_ lines: [String], choice: BeatChoice) -> [LineScan] {
    scanPassage(lines.map(analyse), choice: choice)
  }

  /// `scanPassage(_:choice:)` with the writer's marks kept: `pinned[k]` holds the marks for `lines[k]`, keyed as in
  /// `scan(_:meter:pinned:)` (and `plainBeats(_:pinned:)` for plain stress). Lines with no entry scan as without.
  public func scanPassage(_ lines: [String], choice: BeatChoice, pinned: [Int: [Int: WriterStress]]) -> [LineScan] {
    scanPassage(lines.map(analyse), choice: choice, pinned: pinned)
  }

  /// `scanPassage` on lines already analysed; `cached[k][f]`: line k's fits in family f, when already worked out
  /// (`detectAndScanPassage`). The same result as working them out here. `pinned` as in `scanPassage(_:choice:pinned:)`.
  func scanPassage(_ ans: [Analysed], choice: BeatChoice, pinned: [Int: [Int: WriterStress]] = [:],
                   cached: [[MeterFamily: [Int: Fit]]]? = nil) -> [LineScan] {
    var out: [LineScan] = []
    out.reserveCapacity(ans.count)
    var stanza = 0, inStanza = 0
    for (k, an) in ans.enumerated() {
      let pins = pinned[k] ?? [:]
      if an.tokens.isEmpty {
        var empty = LineScan(line: an.line, words: [], syllables: [], meter: nil, feet: nil, cost: 0, deviationDetails: [])
        empty.stanzaBreak = true
        if inStanza > 0 { stanza += 1; inStanza = 0 }
        out.append(empty)
        continue
      }
      inStanza += 1
      var ls: LineScan
      switch choice {
      case .meter(let m): ls = scan(an, meter: m, cached: cached?[k][m.family], pins: pins)
      case .commonMetre: ls = scan(an, meter: Meter(.iambic, feet: inStanza % 2 == 1 ? 4 : 3), cached: cached?[k][.iambic], pins: pins)
      case .plain: ls = build(an, fit: nil, meter: nil, pins: pins)
      }
      ls.stanza = stanza
      ls.lineInStanza = inStanza
      out.append(ls)
    }
    return out
  }

  /// One family's best fit to one line, for detection.
  struct LineFit {
    let fit: FamilyFit
    let syllables: Int
    /// The iambic fit opens on a stress off the beat (an inversion, / x x /, or a stressed first syllable before a
    /// stressed beat, / / x /): the opening a dactylic or anapestic reading can take as its first beat.
    let invertedStart: Bool
    /// The iambic fit has an inversion in mid-line after a stressed beat (/ /x x /: "whose hue angry and brave"),
    /// the shape an anapestic reading takes as its beat and two off-beats.
    let invertedMid: Bool
  }

  /// Each family's best fit (any foot count 1–8), priors included (detection only), best first.
  /// `cached`: the line's fits per family, already worked out (the same as working them out here).
  func familyFits(_ an: Analysed, cached: [MeterFamily: [Int: Fit]]? = nil) -> [LineFit] {
    var out: [LineFit] = []
    for f in MeterFamily.allCases {
      let prior = settings.familyPrior[f] ?? 0
      var b: (Double, Fit)?
      for (feet, fit) in cached?[f] ?? fits(an, f) where (1...8).contains(feet) {
        let c = fit.cost + prior + (settings.feetPrior[f]?[feet] ?? 0)
        if b == nil || c < b!.0 || (c == b!.0 && feet < b!.1.feet) { b = (c, fit) }
      }
      guard let (c, fit) = b else { continue }
      let n = fit.syllables.count
      out.append(LineFit(fit: FamilyFit(family: f, feet: fit.feet, cost: c, normalisedCost: c / Double(max(1, n))),
                         syllables: n, invertedStart: f == .iambic && Self.invertedStart(fit),
                         invertedMid: f == .iambic && Self.invertedMid(fit)))
    }
    return out.sorted { ($0.fit.cost, MeterFamily.allCases.firstIndex(of: $0.fit.family)!) < ($1.fit.cost, MeterFamily.allCases.firstIndex(of: $1.fit.family)!) }
  }

  /// An iambic fit that opens on a stress off the beat: first syllable stressed (primary or content monosyllable) and
  /// off the beat, second on it.
  static func invertedStart(_ fit: Fit) -> Bool {
    guard fit.syllables.count >= 3, fit.beats.count == fit.syllables.count, !fit.beats[0], fit.beats[1] else { return false }
    let a = fit.syllables[0].kind
    return a == .primary || a == .strongMonosyllable
  }

  /// An iambic fit with a mid-line inversion after a stressed beat: a beat, then a stressed syllable (primary or
  /// content monosyllable) off the beat, then an unstressed one on the beat.
  static func invertedMid(_ fit: Fit) -> Bool {
    let s = fit.syllables, b = fit.beats
    guard s.count >= 5, b.count == s.count else { return false }
    func strong(_ k: SyllableKind) -> Bool { k == .primary || k == .strongMonosyllable }
    for i in 2..<(s.count - 1) where b[i - 1] && !b[i] && b[i + 1] && strong(s[i].kind) && !strong(s[i + 1].kind)
      && s[i + 1].kind != .secondary && strong(s[i - 1].kind) {
      return true
    }
    return false
  }

  /// The margin a line needs for a definite family: the base margin, more for a short line (per syllable short of
  /// `shortLine`), and at least `shortLineFloor` on any line of `shortLine` syllables or fewer.
  func neededMargin(syllables: Int) -> Double {
    let m = settings.unclearMargin + settings.shortLineMargin * max(0, settings.shortLine - Double(syllables))
    return Double(syllables) <= settings.shortLine ? max(m, settings.shortLineFloor) : m
  }

  /// The family of one line with no meter given; unclear when the best two are within the needed margin; none when
  /// even the best family costs more than `noMeterCeiling` per syllable on a line of more than `shortLine` syllables
  /// (or no family fits).
  ///
  /// Inversion against ternary (research/23, fix 6): an iambic line that opens with an inversion begins / x x /, which
  /// is also how a dactylic or anapestic line goes ("Then can I grieve at grievances foregone" reads as dactylic
  /// tetrameter; "Flash'd all their sabres bare" as iambic trimeter). One line can't say which, so when the iambic
  /// reading opens with an inversion and the best ternary reading is within `inversionMargin` of it, either way round,
  /// the line is unclear. A stanza window decides (`detect(window:)`).
  /// The same for an iambic reading with a mid-line inversion after a stressed beat (/ /x x /) when the line's best
  /// family is ternary and the iambic reading is within `midInversionMargin` of it.
  public func detect(_ line: String) -> FamilyCall { detect(analyse(line)) }

  func detect(_ an: Analysed, familyFits given: [LineFit]? = nil) -> FamilyCall {
    let ff = given ?? familyFits(an)
    let fs = ff.map(\.fit)
    guard let b = ff.first else {
      return FamilyCall(family: nil, feet: nil, fits: [], margin: 0, none: !an.tokens.isEmpty)
    }
    let perSyl = b.fit.cost / Double(max(1, b.syllables))
    let margin = fs.count > 1 ? fs[1].cost - b.fit.cost : .infinity
    // None needs a line longer than `shortLine`: a phrase of a few syllables can't show that no meter fits.
    if perSyl > settings.noMeterCeiling + 1e-9 && Double(b.syllables) > settings.shortLine {
      return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin, none: true, costPerSyllable: perSyl)
    }
    var unclear = margin + 1e-9 < neededMargin(syllables: b.syllables) || margin.isNaN
    if !unclear, let iamb = ff.first(where: { $0.fit.family == .iambic }), iamb.invertedStart,
       let tern = ff.first(where: { !$0.fit.family.binary }),
       b.fit.family == .iambic || !b.fit.family.binary {
      let m = Double(b.syllables) <= settings.shortLine
        ? max(settings.inversionMargin, settings.shortLineInversionMargin) : settings.inversionMargin
      // A ternary reading that beats the iambic one by the margin exactly is still "within" it (review F7): costs are
      // sums of settings in steps of 0.05, so a gap of exactly 0.5 is common. An iambic reading that wins by the
      // margin keeps its call, as everywhere else in detection (a margin needed is a margin met).
      let gap = abs(iamb.fit.cost - tern.fit.cost)
      if b.fit.family.binary ? gap + 1e-9 < m : gap <= m + 1e-9 { unclear = true }
    }
    if !unclear, settings.midInversionMargin > 0, !b.fit.family.binary,
       let iamb = ff.first(where: { $0.fit.family == .iambic }), iamb.invertedMid,
       iamb.fit.cost - b.fit.cost <= settings.midInversionMargin + 1e-9 {
      unclear = true
    }
    if unclear { return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin, costPerSyllable: perSyl) }
    return FamilyCall(family: b.fit.family, feet: b.fit.feet, fits: fs, margin: margin, costPerSyllable: perSyl)
  }

  /// The family of several lines read together (a stanza window): each family's best costs summed over the lines.
  /// `feet` is that family's foot count for `focus` (the line the window is about), or for the first line.
  /// A word split over two lines by a hyphen ("king-" / "dom") is joined first (`ScanText.joinSplitWords`).
  ///
  /// None (research/23, fix 5): the best family's summed cost over the window's summed syllables is above
  /// `noMeterCeilingWindow`; or the lines are irregular in both length and family: in the best family their foot
  /// counts differ by `noMeterFeetSpread` or more, and at least `noMeterMixedLines` of them, read alone, fit another
  /// family best (free verse; a stanza in one meter keeps one family, and its line lengths vary by a foot or two).
  public func detect(window rawLines: [String], focus: String? = nil) -> FamilyCall {
    let lines = ScanText.joinSplitWords(rawLines)
    let ans = lines.map(analyse).filter { !$0.tokens.isEmpty }
    guard !ans.isEmpty else { return FamilyCall(family: nil, feet: nil, fits: [], margin: 0) }
    // A window of one line is a line: the single-line rule (with its margins for short lines) decides. The focus is
    // trimmed as the window's lines are, so an indented line or one with a trailing space is still that line.
    let focusAn = focus.map { analyse($0.trimmingCharacters(in: .whitespacesAndNewlines)) }.flatMap { $0.tokens.isEmpty ? nil : $0 }
    if ans.count == 1 && (focusAn == nil || focusAn!.line == ans[0].line) { return detect(ans[0]) }
    let perLine = ans.map { familyFits($0) }
    var sums: [MeterFamily: Double] = [:], lineCount: [MeterFamily: Int] = [:], sylSums: [MeterFamily: Int] = [:]
    var feetRange: [MeterFamily: (Int, Int)] = [:]
    for lf in perLine {
      for x in lf {
        let f = x.fit.family
        sums[f, default: 0] += x.fit.cost
        lineCount[f, default: 0] += 1
        sylSums[f, default: 0] += x.syllables
        let r = feetRange[f] ?? (x.fit.feet, x.fit.feet)
        feetRange[f] = (min(r.0, x.fit.feet), max(r.1, x.fit.feet))
      }
    }
    // Feet: the family's count for the focus line; if the focus has no fit (or no words), the first window line's.
    var feetOf: [MeterFamily: Int] = [:]
    for lf in (focusAn.map { [familyFits($0)] } ?? []) + perLine {
      for x in lf where feetOf[x.fit.family] == nil { feetOf[x.fit.family] = x.fit.feet }
      if feetOf.count == MeterFamily.allCases.count { break }
    }
    // A family must fit every line of the window to be named.
    // A stanza is in one meter: the family prior counts once for the window, not once per line.
    let fs = MeterFamily.allCases.compactMap { f -> FamilyFit? in
      guard let sum = sums[f], lineCount[f] == ans.count, let feet = feetOf[f] else { return nil }
      let c = sum - Double(ans.count - 1) * (settings.familyPrior[f] ?? 0)
      return FamilyFit(family: f, feet: feet, cost: c, normalisedCost: c / Double(ans.count))
    }.sorted { ($0.cost, MeterFamily.allCases.firstIndex(of: $0.family)!) < ($1.cost, MeterFamily.allCases.firstIndex(of: $1.family)!) }
    guard let b = fs.first else { return FamilyCall(family: nil, feet: nil, fits: [], margin: 0, none: true) }
    let perSyl = b.cost / Double(max(1, sylSums[b.family] ?? 1))
    let margin = fs.count > 1 ? fs[1].cost - b.cost : .infinity
    let spread = feetRange[b.family].map { $0.1 - $0.0 } ?? 0
    let mixed = perLine.filter { $0.first?.fit.family != b.family }.count
    let irregular = Double(spread) + 1e-9 >= settings.noMeterFeetSpread && Double(mixed) + 1e-9 >= settings.noMeterMixedLines
    if perSyl > settings.noMeterCeilingWindow + 1e-9 || irregular {
      return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin, none: true, costPerSyllable: perSyl)
    }
    if margin <= settings.windowUnclearMargin + 1e-9 {
      return FamilyCall(family: nil, feet: nil, fits: fs, margin: margin, costPerSyllable: perSyl)
    }
    return FamilyCall(family: b.family, feet: b.feet, fits: fs, margin: margin, costPerSyllable: perSyl)
  }

  // MARK: Sure meter for a passage (research/27)

  /// A family's (or common metre's) fit to every line of a passage.
  struct PassageCandidate {
    let family: MeterFamily
    /// Beats per line; nil for common metre (odd lines of a stanza 4, even lines 3).
    let beats: Int?
    /// Summed over the lines as a scan with this meter given prices them, plus the detection priors once.
    let cost: Double
    /// Lines whose own cheapest beat count in this family is the one this meter asks of them …
    let exact: Int
    /// … and which lines they are (in the order of the verse lines).
    let exactLines: [Bool]
    /// Syllables per line in the fits chosen.
    let syllables: [Int]
    /// Lines that start against the family: on a beat in a rising family (headless iambic), off it in a falling one
    /// (anacrusis).
    let offStart: Int
    /// Lines taking turns between 4 and 3 beats by their order in the passage, not by stanza (only when every stanza is
    /// one line): a guard, never named.
    var byOrder = false
  }

  /// A line's cost and foot count with `beats` beats asked for, as `scan(_:meter:)` picks them (cheapest, then the
  /// fewest feet away, then the fewest feet).
  func costAt(_ fits: [Int: Fit], beats k: Int) -> (cost: Double, feet: Int)? {
    var best: (Double, Int, Int)?
    for (feet, fit) in fits {
      let off = abs(feet - k)
      let c = fit.cost + Double(off) * settings.feetMismatch
      if best == nil || c < best!.0 || (c == best!.0 && (off, feet) < (best!.1, best!.2)) { best = (c, off, feet) }
    }
    return best.map { ($0.0, $0.2) }
  }

  /// A line's own cheapest beat count in one family (no priors; ties to the fewer).
  static func ownBeats(_ fits: [Int: Fit]) -> Int? {
    var best: (Double, Int)?
    for (feet, fit) in fits where best == nil || (fit.cost, feet) < best! { best = (fit.cost, feet) }
    return best?.1
  }

  /// A line's syllables as its own best iambic reading counts them (another family's when iambic has no fit).
  static func plainSyllables(_ d: [MeterFamily: [Int: Fit]]) -> Int {
    for f in [MeterFamily.iambic] + MeterFamily.allCases {
      if let fits = d[f], let k = ownBeats(fits), let fit = fits[k] { return fit.syllables.count }
    }
    return 0
  }

  /// Names the meter of a passage (its lines; blank lines end stanzas) only when it is sure (research/27). Otherwise
  /// `sure` is false and `reason` says why in plain words; the beat view then shows plain stress and the writer picks.
  /// `choice` is what to scan with: the named meter, or `.plain` when not sure. Same thing as the first half of
  /// `detectAndScanPassage`, which also scans the passage with that choice.
  ///
  /// Pass the poem's lines with blank lines between stanzas. A title or heading above the poem ("Canto I",
  /// "Ulysses") is fine if a blank line follows it: a stanza of one line much shorter than the passage's other lines
  /// (`sureHeadingShare` of their median syllables or less) is taken as a heading, left out of the decision, and
  /// listed in `headingLines`. A title with no blank line after it counts as a verse line and usually makes the call
  /// not sure.
  ///
  /// How: every candidate meter (each family at 1–8 beats a line, and lines taking turns between 4 and 3 beats by
  /// stanza position; with a blank line after every line, by their order instead, as a guard that is never named) is
  /// fitted to every line as a scan with that meter given would fit it, and the costs are summed; the cheapest is the
  /// best reading (a tie goes to one beat count). It is
  /// named only if all of these hold (settings `sure…`, tuned on development data only): enough lines (3; or 2 long
  /// lines that each show the meter alone); a low cost per syllable; the best other family clearly worse (a little
  /// less clearly when nearly every line reads as this family on its own); enough lines called this family on their
  /// own and few called another (2 of 3 when there are 3); most lines with exactly the beats asked of them; another
  /// beat count clearly worse; even line lengths; not most lines starting the other way round (headless iambic reads
  /// as trochaic); and every stanza of 2 or more lines following the meter on its own (more than half of its lines
  /// with the beats asked of them and not called another family, at most a third called another family; in a stanza
  /// of 2 lines, one). Lines taking turns between 4 and 3 beats are named only in the iambic family (common metre),
  /// and only on 4 or more lines with at least 2 of each length.
  public func detectPassage(_ lines: [String]) -> PassageMeterCall {
    let ans = lines.map(analyse)
    return detectPassage(ans, cache: passageFits(ans))
  }

  /// The beat view's call when the writer hasn't picked a meter: `detectPassage`, then `scanPassage` with its
  /// `choice` (plain stress when not sure), sharing the work. The scans are exactly `scanPassage(lines, choice:
  /// call.choice)`, except that a heading line (`call.headingLines`) is scanned with plain stress.
  public func detectAndScanPassage(_ lines: [String]) -> (call: PassageMeterCall, scans: [LineScan]) {
    let ans = lines.map(analyse)
    let cache = passageFits(ans)
    let call = detectPassage(ans, cache: cache)
    var scans = scanPassage(ans, choice: call.choice, cached: cache)
    if call.sure {
      for k in call.headingLines {
        var ls = build(ans[k], fit: nil, meter: nil)
        ls.stanza = scans[k].stanza
        ls.lineInStanza = scans[k].lineInStanza
        scans[k] = ls
      }
    }
    return (call, scans)
  }

  /// Every family's fits for each line (empty for a line with no words).
  func passageFits(_ ans: [Analysed]) -> [[MeterFamily: [Int: Fit]]] {
    ans.map { an in
      guard !an.tokens.isEmpty else { return [:] }
      var d: [MeterFamily: [Int: Fit]] = [:]
      for f in MeterFamily.allCases { d[f] = fits(an, f) }
      return d
    }
  }

  func detectPassage(_ ans: [Analysed], cache: [[MeterFamily: [Int: Fit]]]) -> PassageMeterCall {
    let s = settings
    // Stanzas: the verse lines (lines with words) between lines with none.
    var stanzas: [[Int]] = [], cur: [Int] = []
    for (k, an) in ans.enumerated() {
      if an.tokens.isEmpty { if !cur.isEmpty { stanzas.append(cur); cur = [] }; continue }
      cur.append(k)
    }
    if !cur.isEmpty { stanzas.append(cur) }
    // Headings: a stanza of one line much shorter than the passage's other verse lines (a title such as "Canto I"
    // above the poem, with a blank line after it). Left out of the decision; `detectAndScanPassage` scans it plain.
    var headings: [Int] = []
    let verse = stanzas.flatMap { $0 }
    if stanzas.count > 1 {
      let syl = Dictionary(uniqueKeysWithValues: verse.map { ($0, Self.plainSyllables(cache[$0])) })
      for st in stanzas where st.count == 1 {
        let others = verse.filter { $0 != st[0] }.map { syl[$0]! }.sorted()
        guard others.count >= 2 else { continue }
        let m = others.count
        let median = m % 2 == 1 ? Double(others[m / 2]) : Double(others[m / 2 - 1] + others[m / 2]) / 2
        if Double(syl[st[0]]!) <= s.sureHeadingShare * median + 1e-9 { headings.append(st[0]) }
      }
    }
    // The verse lines left, each with its place in its stanza (common metre counts from each stanza's first line)
    // and its stanza. A heading is a stanza of its own, so leaving it out moves no other line's place.
    var idx: [Int] = [], place: [Int] = [], stanzaOf: [Int] = []
    for (si, st) in stanzas.enumerated() where !(st.count == 1 && headings.contains(st[0])) {
      for (p, k) in st.enumerated() { idx.append(k); place.append(p + 1); stanzaOf.append(si) }
    }
    let n = idx.count
    func notSure(_ why: String, _ ev: PassageEvidence) -> PassageMeterCall {
      PassageMeterCall(family: nil, beatsPerLine: nil, commonMetre: false, reason: why, evidence: ev, headingLines: headings)
    }
    guard n > 0 else { return notSure("There are no lines with words to read.", PassageEvidence(lines: 0)) }
    // Each line's own call (the single-line detector), for agreement.
    let calls = idx.map { k in detect(ans[k], familyFits: familyFits(ans[k], cached: cache[k])) }
    // Lines taking turns between 4 and 3 beats, by stanza place, is a candidate when some stanza has a second line.
    // With one line to a stanza (a blank line after every line) that would ask 4 beats of every line, the same as even
    // 4 beats; then lines taking turns by their order in the passage are tried instead, only as a guard: a ballad
    // stanza with a blank line after every line mustn't pass for even 4 beats.
    let alternates = place.contains { $0 % 2 == 0 }
    // Every candidate meter's fit to the whole passage.
    var cands: [PassageCandidate] = []
    for f in MeterFamily.allCases {
      guard idx.allSatisfy({ !(cache[$0][f] ?? [:]).isEmpty }) else { continue }
      let own = idx.map { Self.ownBeats(cache[$0][f]!) }
      let prior = s.familyPrior[f] ?? 0
      var asks: [[Int]] = (1...8).map { k in Array(repeating: k, count: n) }
      // Lines taking turns between 4 and 3 beats, counted from each stanza's first line: common metre in the iambic
      // family; in another family a pattern the app doesn't name, kept so that it can't pass for even beats.
      if alternates { asks.append(place.map { $0 % 2 == 1 ? 4 : 3 }) }
      else if n >= 2 { asks.append((0..<n).map { $0 % 2 == 0 ? 4 : 3 }) }
      for (a, ask) in asks.enumerated() {
        var cost = 0.0, exact = 0, exactLines: [Bool] = [], syl: [Int] = [], offStart = 0
        for (j, k) in idx.enumerated() {
          let fitsK = cache[k][f]!
          guard let (c, feet) = costAt(fitsK, beats: ask[j]) else { exactLines.append(false); continue }
          cost += c
          syl.append(fitsK[feet]?.syllables.count ?? 0)
          if let first = fitsK[feet]?.beats.first, first == f.rising { offStart += 1 }
          exactLines.append(own[j] == ask[j])
          if own[j] == ask[j] { exact += 1 }
        }
        let common = a == 8
        cost += prior + (common ? (f == .iambic ? s.sureCommonPrior : 0) : (s.feetPrior[f]?[a + 1] ?? 0))
        var cand = PassageCandidate(family: f, beats: common ? nil : a + 1, cost: cost, exact: exact,
                                    exactLines: exactLines, syllables: syl, offStart: offStart)
        cand.byOrder = common && !alternates
        cands.append(cand)
      }
    }
    let order = MeterFamily.allCases
    // Cheapest first; on a tie, the family order, then one beat count before lines taking turns (nil sorts last).
    cands.sort { ($0.cost, order.firstIndex(of: $0.family)!, $0.beats ?? Int.max) < ($1.cost, order.firstIndex(of: $1.family)!, $1.beats ?? Int.max) }
    guard let b = cands.first else {
      return notSure("No regular meter fits every line.", PassageEvidence(lines: n))
    }
    let totalSyl = b.syllables.reduce(0, +)
    let perSyl = b.cost / Double(max(1, totalSyl))
    let otherFamily = cands.first { $0.family != b.family }
    let otherBeats = cands.first { $0.family == b.family && $0.beats != b.beats }
    let famMargin = otherFamily.map { ($0.cost - b.cost) / Double(n) } ?? .infinity
    let beatMargin = otherBeats.map { ($0.cost - b.cost) / Double(n) } ?? .infinity
    let agree = calls.filter { $0.family == b.family }.count
    let disagree = calls.filter { $0.family != nil && $0.family != b.family }.count
    let noneLines = calls.filter(\.none).count
    let mean = Double(totalSyl) / Double(n)
    let sd = (b.syllables.map { pow(Double($0) - mean, 2) }.reduce(0, +) / Double(n)).squareRoot()
    // Common metre alternates 8 and 6 syllables by design: its spread is measured within odd and even lines apart.
    let spread: Double
    if b.beats == nil {
      var parts: [[Int]] = [[], []]
      for (j, c) in b.syllables.enumerated() { parts[place[j] % 2].append(c) }
      spread = parts.filter { !$0.isEmpty }.map { p -> Double in
        let m = Double(p.reduce(0, +)) / Double(p.count)
        return (p.map { pow(Double($0) - m, 2) }.reduce(0, +) / Double(p.count)).squareRoot() / max(1, m)
      }.max() ?? 0
    } else { spread = sd / max(1, mean) }
    var ev = PassageEvidence(lines: n, syllables: totalSyl, costPerSyllable: perSyl, familyMarginPerLine: famMargin,
                             beatMarginPerLine: beatMargin, agreeing: agree, disagreeing: disagree, noneLines: noneLines,
                             beatsMatching: b.exact, syllableSpread: spread, bestFamily: b.family, bestBeats: b.beats,
                             bestCommon: b.beats == nil, runnerUpFamily: otherFamily?.family, runnerUpBeats: otherBeats.map { $0.beats ?? 0 })
    ev.offStart = b.offStart
    let name = PassageMeterCall.plainName(b.family, beats: b.beats)
    let dn = Double(n)
    // Two lines are enough only when both are long and both, read alone, say the same meter and beats.
    let twoLineCase = n == 2 && agree == 2 && b.exact == 2 && famMargin + 1e-9 >= s.sureTwoLineFamilyMargin
      && perSyl <= s.sureTwoLineCeiling + 1e-9 && mean + 1e-9 >= s.sureTwoLineSyllables
      && b.syllables.count == 2 && Double(abs(b.syllables[0] - b.syllables[1])) <= s.sureTwoLineSyllableGap + 1e-9
    if dn + 1e-9 < s.sureMinLines && !(s.sureTwoLines > 0.5 && twoLineCase) {
      return notSure(n == 2
        ? "Two lines are too few to be sure unless both are long, about the same length, and each one alone shows the same meter."
        : "Too few lines to be sure: it takes at least \(Int(s.sureMinLines)) lines.", ev)
    }
    if b.byOrder {
      return notSure("The lines take turns between 4 and 3 beats, but with a blank line after every line the stanzas can't be told apart, so no meter is named.", ev)
    }
    if b.beats == nil && b.family != .iambic {
      return notSure("The lines take turns between 4 and 3 beats in \(b.family == .anapestic ? "an" : "a") \(b.family.rawValue) pattern. That isn't common metre, so no meter is named.", ev)
    }
    // Common metre needs whole pairs of lines: at least 4 lines, and at least 2 in the odd (4-beat) and 2 in the even
    // (3-beat) places of their stanzas. Three lines can't show it (4 and 3 beats taking turns is not one short line).
    if b.beats == nil {
      let even = place.filter { $0 % 2 == 0 }.count
      if dn + 1e-9 < s.sureCommonMinLines || Double(even) + 1e-9 < s.sureCommonMinEach || Double(n - even) + 1e-9 < s.sureCommonMinEach {
        return notSure("Too few lines to be sure of common metre (4 and 3 beats, taking turns): it takes at least \(Int(s.sureCommonMinLines)) lines, \(Int(s.sureCommonMinEach)) of each length.", ev)
      }
    }
    if perSyl > s.sureCeiling + 1e-9 {
      return notSure("The lines don't keep one steady pattern of light and strong syllables.", ev)
    }
    // The family margin is per line. When nearly every line reads as this family on its own and almost none as
    // another, a smaller margin per line is enough: more lines of the same poem shouldn't make the call less sure.
    let nearlyAll = dn + 1e-9 >= s.sureHighAgreeMinLines && Double(agree) + 1e-9 >= s.sureHighAgreeShare * dn
      && Double(disagree) <= s.sureHighAgreeDisagree * dn + 1e-9
    let famNeed = nearlyAll ? min(s.sureFamilyMargin, s.sureHighAgreeFamilyMargin) : s.sureFamilyMargin
    if famMargin + 1e-9 < famNeed, let o = otherFamily {
      return notSure("Two patterns fit about equally well: \(name) and \(PassageMeterCall.plainName(o.family, beats: o.beats)).", ev)
    }
    let agreeNeed = max(s.sureAgreeShare * dn, n == 3 ? s.sureThreeLineAgree : 0)
    if Double(agree) + 1e-9 < agreeNeed || Double(disagree) > s.sureDisagreeShare * dn + 1e-9 {
      return notSure("The lines don't agree: \(agree) of \(n) read as \(b.family.rawValue) on their own, \(disagree) as another pattern.", ev)
    }
    if Double(b.exact) + 1e-9 < s.sureBeatsShare * dn {
      return notSure("The lines don't keep the same number of beats: \(b.exact) of \(n) fit \(name).", ev)
    }
    if beatMargin + 1e-9 < s.sureBeatMargin, let o = otherBeats {
      return notSure("The number of beats isn't clear: \(name) or \(PassageMeterCall.plainName(o.family, beats: o.beats)).", ev)
    }
    if spread > s.sureSyllableSpread + 1e-9 {
      return notSure("The lines vary too much in length for one meter.", ev)
    }
    if Double(b.offStart) > s.sureOffStartShare * dn + 1e-9 {
      return notSure(b.family.rising
        ? "Most lines start on a strong syllable, so they read just as well the other way round (DUM-da instead of da-DUM)."
        : "Most lines start with a light syllable, so they read just as well the other way round (da-DUM instead of DUM-da).", ev)
    }
    // Every stanza of 2 or more lines must follow the meter on its own (`sureStanzaShare`, `sureStanzaOther`):
    // otherwise a stanza in another meter, or in free verse, could ride along with the rest of the passage. For a
    // passage of one stanza this follows from the tests above; it matters when the passage spans stanzas.
    var j0 = 0
    while j0 < n {
      var j1 = j0
      while j1 < n && stanzaOf[j1] == stanzaOf[j0] { j1 += 1 }
      let ns = j1 - j0
      if ns >= 2 {
        var good = 0, other = 0
        for j in j0..<j1 {
          let against = calls[j].family != nil && calls[j].family != b.family
          if against { other += 1 }
          if b.exactLines[j] && !against { good += 1 }
        }
        // Two lines: at least one follows. Three or more: more than half follow, and at most a third are called
        // another family.
        let follows = ns == 2
          ? good >= 1
          : Double(good) > s.sureStanzaShare * Double(ns) + 1e-9 && Double(other) <= s.sureStanzaOther * Double(ns) + 1e-9
        if !follows {
          return notSure("Part of the passage, from line \(idx[j0] + 1), doesn't follow \(name).", ev)
        }
      }
      j0 = j1
    }
    return PassageMeterCall(family: b.family, beatsPerLine: b.beats, commonMetre: b.beats == nil,
                            reason: "\(name): \(agree) of \(n) lines read as \(b.family.rawValue) on their own, and \(b.exact) of \(n) have exactly the beats this meter asks for.",
                            evidence: ev, headingLines: headings)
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

  /// Scan with the detected family when no meter is given (plain beats when unclear or none).
  public func scanDetected(_ line: String) -> (LineScan, FamilyCall) {
    let an = analyse(line)
    let call = detect(an)
    guard let f = call.family else { return (build(an, fit: nil, meter: nil), call) }
    return (scan(an, meter: call.feet.map { Meter(f, feet: $0) } ?? Meter(f)), call)
  }
}
