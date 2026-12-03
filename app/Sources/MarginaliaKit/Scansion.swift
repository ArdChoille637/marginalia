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
  /// A syllable of a neutral two-syllable preposition or conjunction (into, upon, before; convention 2, v2-c): the
  /// syllable on the beat is `/` and the other `x`; with neither on a beat (or no meter), ordinary speech stress.
  /// `kind` holds the speech stress.
  public let neutral: Bool
  /// The poet's acute or grave accent is on this syllable (v2-e: Márgarét, áre): its mark is `/` whatever its lexical
  /// stress (`kind`, `lexicalStress`) says.
  public let accent: Bool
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
  /// Not in CMUdict as spelled, but scanned from CMUdict parts by a rule: the parts, e.g. "wedding-guest = wedding +
  /// guest", "stoppeth = stop + -eth", "turn'd = turned, -ed silent", "pré = pre (accent folded; accent as stress)".
  /// Nil for a dictionary word and for an unknown word (convention 10, v2-d: shown, never passed off as dictionary).
  public let built: String?
  public var isBuilt: Bool { built != nil }
  /// The reading chosen when it isn't the word's default: a CMUdict pronunciation other than the first ("variant:
  /// desolate as D EH1 S AH0 L EY2 T"), a noun / verb stress pattern from the tagger, or a compound's stress against
  /// the compound rule. Nil for the default reading. Also reported as a deviation of kind `.variant`.
  public let variant: String?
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
  public var builtWords: [String] { words.compactMap(\.built) }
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
    "mightst", "must", "ere", "lest", "whilst", "while", "when", "where", "whence", "whither", "whereof", "o'er",
    "'gainst", "'mid", "'midst", "'mong", "'mongst", "'neath", "'twixt", "'tween", "till", "since", "upon", "into",
    // v2-b: vocative and exclamatory O and oh are function words.
    "o", "oh",
  ]
  /// v2-b: always content words, whatever the tagger says (it tags how and why as pronouns, now as an interjection):
  /// the adverbs now, then, here, how, why, too, and the interjections other than O / oh. (there and so: see
  /// `isFunction`.)
  static let content: Set<String> = ["now", "then", "here", "how", "why", "too", "lo", "ah", "alas", "hark", "ho", "no",
                                     "yes", "not", "all", "each", "both", "some", "such", "none", "one", "own", "more",
                                     "most", "much", "self", "yon"]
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
  static func isFunction(_ i: Int, words: [String], raw: [String], tags: [NLTag?], phraseStart: Bool = false,
                         starts: [Bool] = []) -> Bool {
    let w = words[i], tag = tags[i]
    let next = i + 1 < words.count ? words[i + 1] : nil
    if function.contains(w) { return true }
    if content.contains(w) { return false }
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
      // At the start of a line or phrase, but / yet join clauses (conjunctions); elsewhere the tagger decides.
      if w == "but" || w == "yet" { return phraseStart || tag != .adverb }
      if w == "save" { return tag == .preposition || tag == .conjunction }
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
    return functionTag(tag)
  }

  /// NLTagger's lexical class for each token (the tag at the token's first letter).
  static func tags(_ straightLine: String, tokens: [ScanToken]) -> [NLTag?] { partTags(straightLine, tokens: tokens).first }

  /// For each token, the tag at its first letter and the tag of its last hyphen-separated part (the tagger reads the
  /// parts of dead-leaf as dead / leaf; for a word with no hyphen the two can only differ by accident).
  static func partTags(_ straightLine: String, tokens: [ScanToken]) -> (first: [NLTag?], last: [NLTag?]) {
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
        out.append(WordOption(specs: specs(sy.stresses, keepPrimary: sy.keepPrimary), cost: base + sy.cost,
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
          return [WordOption(specs: specs(st), cost: base, note: r.note, variant: variant, reading: r.reading)]
        })
      }
      if !opts.isEmpty { return WordLex(options: opts, unknown: false, reading: r.reading, base: r.base, built: r.built) }
    }
    // Unknown: '?' per estimated syllable; the count may move by one where the meter needs it.
    let n = max(1, d.syllables(token).count ?? 1)
    var opts = [WordOption(specs: Array(repeating: .unknown, count: n), cost: 0, reading: w)]
    opts.append(WordOption(specs: Array(repeating: .unknown, count: n + 1), cost: s.unknownCountOffByOne, reading: w))
    if n > 1 { opts.append(WordOption(specs: Array(repeating: .unknown, count: n - 1), cost: s.unknownCountOffByOne, reading: w)) }
    return WordLex(options: opts, unknown: true, reading: w, base: w)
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
        case .mono: return weak ? .unstressed : .primary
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
                         built: "\(w) = \(form) less its first syllable")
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
                         built: "\(w) = \(form) less one syllable")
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
    if Lexicon.compoundAdverbialModifiers.contains(f) { return true }
    let modifier = Lexicon.compoundLeftModifiers.contains(f) || firstTag == .adjective || firstTag == .number
    // A last part in -ed / -'d after a modifier is an adjective built on a noun (dark-EYED, four-FOOTED,
    // three-PERSON'D) even where the tagger reads the noun inside it (person / 'd); -eed words (seed, steed, creed)
    // and short -ed words (bed, red) are not.
    let l = ScanText.straighten(parts.last ?? "").lowercased()
    let edAdjective = l.hasSuffix("'d")
      || (l.count >= 4 && l.hasSuffix("ed") && !l.hasSuffix("eed"))
    // A colour after a modifier is an adjective too, a colour compound (red-GOLD, pale-BLUE), though tagged noun.
    let colour = Lexicon.compoundColours.contains(PronouncingDictionary.normalize(l))
    return modifier && (lastTag != .noun || edAdjective || colour)
  }

  func analyse(_ line: String) -> Analysed {
    let straight = ScanText.straighten(line)
    let tokens = ScanText.tokenize(line)
    var lexes = tokens.map { Lexicon.analyse($0.text, dictionary, settings) }
    let (tags, lastTags) = tokens.isEmpty ? ([], []) : WordClasses.partTags(straight, tokens: tokens)
    let norm = lexes.map(\.base)
    let raw = tokens.map(\.text)
    let starts = tokens.map(\.breakBefore)
    let fn = tokens.indices.map { WordClasses.isFunction($0, words: norm, raw: raw, tags: tags, phraseStart: starts[$0], starts: starts) }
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
    return Analysed(line: line, tokens: tokens, lexes: lexes, function: fn, verb: verb, paired: paired, options: options)
  }

  /// A syllable spec as the scanner places it: a monosyllable by its word class; the poet's accent as a primary
  /// (always `/`; the syllable's lexical class is kept apart, see `WordOption.lexical`).
  static func kind(_ sp: SylSpec, function: Bool) -> SyllableKind {
    switch sp {
    case .primary: .primary
    case .secondary: .secondary
    case .unstressed: .unstressed
    case .mono: function ? .weakMonosyllable : .strongMonosyllable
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
      guard let lex = o.opt.lexical, lex.count == syls.count else { return syls }
      var out = syls
      for j in out.indices {
        out[j].accent = o.opt.specs[j] == .accent
        out[j].lexical = MeterScanner.kind(lex[j], function: an.function[word])
      }
      return out
    }
    if let mi = ch.mergeOption {
      let m = an.options[i + 1][mi]
      let rest = accented(syllables(m.specs, word: i + 1, phraseStart: false, verb: an.verb[i + 1], paired: an.paired[i + 1]),
                          word: i + 1, m)
      let head = rest[0]
      return [Syl(kind: head.kind, word: i, phraseStart: an.tokens[i].breakBefore, merged: true, soft: head.soft,
                  accent: head.accent, lexical: head.lexical)]
        + rest.dropFirst()
    }
    let o = an.options[i][ch.option]
    return accented(syllables(o.specs, word: i, phraseStart: an.tokens[i].breakBefore, verb: an.verb[i],
                              paired: an.paired[i], neutral: o.opt.neutral), word: i, o)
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
          for (mi, m) in an.options[i + 1].enumerated() where m.specs.count >= 2 && !m.opt.proclitic && !m.opt.neutral {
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
      let lastCost = k.p.neutral != 0 && MeterScanner.neutralHasBeat(k.p, nextBeat: nil) ? 0
        : sylCost(MeterScanner.kinds[k.p.kind], beat: k.p.beat, left: Ctx(rawValue: k.p.left)!, right: .none,
                  phraseStart: k.p.phraseStart, soft: k.p.soft, double: false,
                  inverted: f == .iambic && k.p.afterInversion)   // not at the line end: "fought so well" ends a dactylic dimeter
      let c = e.cost + fc + lastCost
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

  // MARK: Marks (conventions 1–4, v2)

  /// Performance marks for an aligned line. First marks (rules 2–4): a primary `/`, a secondary `/` on a beat and `x`
  /// off it, unstressed `x`, a content monosyllable `/`, a function word `x`; a neutral preposition `/` on its beat
  /// syllable and `x` on the other (speech stress when neither is on a beat). Then demotion and promotion.
  func marks(_ syls: [Syl], beats: [Bool]?) -> (marks: [Character], promoted: [Int], demoted: [Int]) {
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
    guard let beats else { return (m, [], []) }
    var promoted: [Int] = [], demoted: [Int] = []
    // Demotion first, judged on the first marks (rule 4, v2-a): a content monosyllable on an off-beat with a `/`
    // directly beside it in the same phrase is x. Line and phrase edges count as x, so a strong word opening a line
    // or phrase before an x keeps its stress (LOVE is too YOUNG: an initial inversion). Then promotion (rule 3): a
    // function word on a beat between two x syllables (after demotion; the line's edges count as x) is /.
    let first = m
    for i in syls.indices where syls[i].kind == .strongMonosyllable && !beats[i] {
      let leftStress = i > 0 && !syls[i].phraseStart && first[i - 1] == "/"
      let rightStress = i + 1 < syls.count && !syls[i + 1].phraseStart && first[i + 1] == "/"
      if leftStress || rightStress { m[i] = "x"; demoted.append(i) }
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
           let mi = cheapest(i + 1, { o, sp in !o.proclitic && !o.neutral && sp.count >= 2 }) {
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
      // A variant reading is its own deviation (kind .variant), apart from any elision read on top of it.
      if let v = o?.variant { devs.append(Deviation(kind: .variant, text: v, syllables: sylsOf(i))) }
      if let note = o?.note { devs.append(Deviation(kind: o!.noteKind, text: note, syllables: sylsOf(i))) }
      words.append(ScannedWord(text: t.text, range: t.start..<t.end, reading: o?.reading ?? an.lexes[i].reading,
                               marks: groups[i], unknown: an.lexes[i].unknown, functionWord: an.function[i],
                               built: an.lexes[i].unknown ? nil : an.lexes[i].built, variant: o?.variant))
      // Built words are shown as built, with their parts (convention 10).
      if let b = words[i].built { devs.append(Deviation(kind: .built, text: "built: \(b)", syllables: sylsOf(i))) }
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
      // An accented syllable reports its lexical class (CMUdict's stress, or a monosyllable's word class) as its kind,
      // and the accent apart; its mark is the accent's `/`.
      let k = s.lexical ?? s.kind
      return ScannedSyllable(word: s.word, kind: k, position: positions[i], foot: feetOf[i], beat: fit?.beats[i], mark: mk[i],
                             merged: s.merged, deviations: devs.filter { $0.syllables.contains(i) }.map(\.text),
                             equalStress: k == .secondary && equal.contains(s.merged ? s.word + 1 : s.word),
                             neutral: s.neutral, accent: s.accent)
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
  func familyFits(_ an: Analysed) -> [LineFit] {
    var out: [LineFit] = []
    for f in MeterFamily.allCases {
      let prior = settings.familyPrior[f] ?? 0
      var b: (Double, Fit)?
      for (feet, fit) in fits(an, f) where (1...8).contains(feet) {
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

  func detect(_ an: Analysed) -> FamilyCall {
    let ff = familyFits(an)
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
    let perLine = ans.map(familyFits)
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
