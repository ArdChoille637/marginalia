import Foundation
import NaturalLanguage

// Phase D (research/24): the rhyme panel. A lookup the writer opens himself, for one word at a time. It is a
// reference list: it never inserts text, never flags anything, and returns nothing meant for insertion.
// Built from CMUdict, the common-word table (WordFrequency.swift), word lists and rules. No model.
//
// Groups (research/24's definitions, in Pronounce.swift `Rhyme.classify`): perfect, near, slant, and identical
// (homophones), which is shown apart because a homophone isn't a rhyme. A word not in CMUdict is "unknown": its
// rhymes are never guessed. A CMUdict entry with no vowel (hmm, shh) has no rhyme tail and is reported as such.
//
// Fixes from research/21's "Found for Phase D":
// 1–2. Slant needs a non-empty coda; identical needs matching stress (Rhyme.classify).
// 3. Ranking inside each group: frequency band first (log-scaled, from the common-word table: the count weighted by how
//    evenly the sampled books use the word, WordFrequencyTable.usage), closeness in syllable count to the query
//    second, then that weighted count, then A–Z. Names are hidden from the default list.
// 4. Junk is hidden and counted: abbreviations, single letters, leading-apostrophe clitics, possessives, entries with
//    no vowel, and words matched only through a weak form with no stressed vowel (unstressed function words).
// 5. Near is sorted by coda closeness first (Rhyme.codaDistance, in tiers), capped, with its full size reported.
// 6. Every entry carries the rhyme tail used (ARPAbet), its own and the query's.
// Fixes from the review of the panel (before research/24's check):
// 7. Rhymes are found from the main stress (Rhyme.classifyForPanel): *borrow* B AA1 R OW2 rhymes with *sorrow*, and
//    a match found only through a final stress-2 vowel (*borrow* / *so*, *sea* / *company*) is `weak`: it sorts after
//    every other entry of its group. AA and AO count as one vowel before F TH S SH NG G (*dog* / *frog*: `bridged`).
// 8. A casual variant that drops final consonants (*don't(2)* D OW1 N, *hands(2)* H AE1 N Z) is never matched
//    (`reducedVariants`).
// 9. The table's context columns hide words the sample mostly uses in foreign stretches (*bonne*, *quod*), as
//    abbreviations (*lat.*, *wis.*), or as one half of a hyphenated word (*criss*-cross, *semi*-), and its lower-case
//    use keeps ordinary words that are also names (*daisy*, *jersey*). Slurs are never offered (`offensive`).
// The table is loaded lazily, on the first panel. Without it the panel still works: unranked (closest syllable
// count, then A–Z), still junk-filtered, but names can't be told apart and aren't hidden.
//
// The second attempt (research/24's "What the next attempt has to fix"; checked by research/26), as corrected by its
// review. The order inside each group is one score, in band units, higher first, inside four tiers:
//   tier 0  every match, except:
//   tier 1  matches only through CMUdict's 2 on a final syllable (`SecondaryStress.final`: *borrow* / *so*);
//   tier 2  rare words shown because the group has room (`rare`: *mozzarella*, *bummer*);
//   tier 3  the query itself with a prefix in front, for a query of two or more syllables (`prefixed`: *unhappy* for
//           *happy*, *rediscover* for *discover*): the same word again, so after everything else.
// score = commonness (the band on a continuous scale, capped at 9: `WordFrequencyTable.level`; 0 without the table)
// minus (`RhymePanelSettings`, which holds every weight):
//   near   3.5 × the coda distance (`Rhyme.nearDistance`: a consonant slipped in beside its twin, *summer* / *number*
//          0.35, costs less than a changed one, *time* / *mine* 0.6); 1.0 for an inflection of a perfect rhyme
//          (*times*, *climbs* for *time*); 2.5 for a function word;
//   slant  1.0 × the steps between the two vowels (`Rhyme.vowelSteps`: *night* / *late* 1, *fire* / *power* 2);
//          2.5 for a function word (*for*, *or*, *are*, *that*, *it*);
//   near and slant: 0.3 per syllable of difference from the query (at most 2);
//   every group: a real secondary stress 0.8 (a compound, *daylight*, or a 1-0-2 word, *holiday*), 1.0 for
//          the same vowel twice (*twilight*); 4.0 for a match only through another pronunciation, of the query
//          (*walk(2)* W AA1 K: *rock* for *walk*) or of the listed word with a different main vowel (*get(2)* G IH1 T:
//          *get* for *sit*; *job(2)*, the name, for *hope*), but 1.0 when the listed word is a two-sound word
//          (`twoSoundWords`: *again(2)* for *rain*); 2.0 for a doubtful word (often capitalised and rare in lower
//          case: *sark*).
// A two-sound query (a heteronym such as *wind*, *read*, *tear*, or a word with two standard sounds, *again*) shows the
// rhymes of each of its pronunciations in turn, each in its own order (*wind*: *find*, *grinned*, *mind*, *pinned*),
// so neither sense is pushed out of the list by CMUdict's order (review finding 1).
// Ties: closer syllable count, then usage, then A–Z. Without the table: tier, then the closest syllable count, then
// the closest sound, then A–Z. Hidden: the query's own forms (*remembered* for *remember*, *men* for *man*: `ownForm`),
// near words whose coda is more than 3.0 away or whose vowel is r-coloured on one side only (`distant`: *television* /
// *bed*, *care* / *said*), and a compound ending in the query word itself (`containsQuery`: *farmhouse* for *house*,
// *lifetime* for *time*). Fix 5's coda tiers (`Rhyme.codaDistance`) are kept in the entry (`codaTier`) for display.
// The panel compares pronunciations after `Rhyme.panelPhones` (*fire* F AY1 ER0 is F AY1 R, as *admire* is), with
// IH / IY, EH / EY and UH / UW joined before a syllable-final R (*here* / *near*: `Rhyme.rPair`).

public enum RhymeGroupKind: String, CaseIterable, Sendable, Hashable {
  case perfect, near, slant, identical

  /// How the panel heads the group.
  public var title: String {
    switch self {
    case .perfect: "perfect"
    case .near: "near"
    case .slant: "slant"
    case .identical: "same sound (homophones, not rhymes)"
    }
  }

  init?(_ c: RhymeClass) {
    switch c {
    case .perfect: self = .perfect
    case .near: self = .near
    case .slant: self = .slant
    case .identical: self = .identical
    default: return nil
    }
  }
}

/// Why an entry is left out of the default list. Hidden entries are counted per group, and listed with `--all`.
public enum HiddenReason: String, CaseIterable, Sendable, Hashable, CustomStringConvertible {
  /// Dots or digits (*a.m.*), no vowel letter (*dr*, *mr*), only a spelled-out reading (*fbi* as EH F B IY AY), or
  /// (from the table) mostly followed by a full stop that doesn't end a sentence (*lat.*, *wis.*, *os*).
  case abbreviation
  /// A single letter (*c*, *o*), or a word that is only a letter's name (*el*, *ess*, *zee*, *nu*, *rho*). *I* is kept.
  case letter
  /// A non-English function word that English books quote in names and phrases (*de*, *du*, *le*, *mon*, *del*, *der*),
  /// a French elided form (*d'or*, *l'homme*), or (from the table) a word the sample mostly uses in foreign stretches
  /// (*bonne*, *quod*, *si*, *un*).
  case foreign
  /// A leading apostrophe (*'bout*, *'em*), or a bare word the sample mostly writes after one (*mong* for *'mong*).
  case clitic
  /// *-'s* / *-s'* (*bright's*, *dogs'*). Contractions are kept (*it's*, *that's*, *let's*).
  case possessive
  /// No vowel phone (*hmm*, *shh*).
  case noVowel = "no-vowel"
  /// Matched only through a weak form with no stressed vowel (*the* DH AH0, *to(3)* T AH0).
  case unstressed
  /// Listed only capitalised in the word list (*rome*), or mostly capitalised mid-sentence in the sample (*maguire*);
  /// see `RhymePanelModel.isName`.
  case name
  /// Not shown to be a standard word: too rare in the sample, or not in the word list and neither widespread in the
  /// sample nor a regular inflection of a word-list word (*downe*, *gonna*), a dropped-g spelling (*goin*), a mixed-case
  /// or short form not in the word list (*co*, *vo*, *dat*), a regularised past of an irregular verb (*knowed*), or a
  /// dialect spelling (*dis*, *dey*, *tew*); see `RhymePanelModel.isAttested`.
  case unattested
  /// One half of a split word: the sample mostly joins it to another word with a hyphen (*criss*-cross, *semi*-,
  /// *non*-), or it is a suffix written on its own (*ing*, *ly*: a word split at a line break).
  case fragment
  /// A slur (*coon*): never offered, whatever its sound.
  case offensive
  /// One of the query's own forms, not a rhyme (*remembered*, *remembering* for *remember*; *gardens* for *garden*;
  /// *colder* for *cold*): the same lemma (Apple's English lexicon, `EnglishLexicon`), or, for a word it doesn't
  /// know, a regular inflection of the query.
  case ownForm = "own-form"
  /// Near only: the codas are more than 3.0 apart (`Rhyme.nearDistance`), so the words share little but the stressed
  /// vowel (*television* / *bed*); or the vowel is r-coloured in one word only, so they share only CMUdict's label
  /// (*care* / *said*, *fear* / *still*: `NearCosts.rColourMismatch`).
  case distant
  /// The query word itself at the end of a compound: its stressed vowel no longer the main stress (*farmhouse*,
  /// *lighthouse* for *house*; *lifetime*, *meantime* for *time*; *townspeople* for *people*), or the part in front a
  /// stressed word of its own (*boathouse*, *archangel*, *quicksilver*): the same word again, an identical rhyme, not
  /// a rhyme (review finding 4). A bound or unstressed prefix (*unhappy*, *today*) is `RhymeEntry.prefixed` instead.
  case containsQuery = "contains-query"

  public var description: String { rawValue }
  var code: UInt8 { UInt8(HiddenReason.allCases.firstIndex(of: self)! + 1) }
  init?(code: UInt8) {
    guard code > 0, Int(code) <= HiddenReason.allCases.count else { return nil }
    self = HiddenReason.allCases[Int(code) - 1]
  }
}

/// One entry in a group.
public struct RhymeEntry: Hashable, Sendable {
  /// As shown (`RhymePanelModel.display`): the dictionary spelling, with *I* and its contractions, months, days,
  /// languages, nationalities, holidays and religions capitalised.
  public let word: String
  /// CMUdict's spelling (lower case).
  public let dictionaryWord: String
  public let group: RhymeGroupKind
  /// Syllables of the pronunciation that matched.
  public let syllables: Int
  /// This word's pronunciation that matched, and the tail it was compared from (ARPAbet, with CMUdict's stress
  /// digits): from its main stress, or, for a weak entry, its research/21 rhyme tail.
  public let pronunciation: Pronunciation
  public let tail: [Phone]
  /// The query pronunciation it was compared with (index into the panel's `pronunciations`), and that one's tail.
  public let queryVariant: Int
  public let queryTail: [Phone]
  /// Occurrences in the common-word sample; the count weighted by its dispersion (`WordFrequencyTable.usage`), which
  /// the panel ranks by; and the band of that (0 unseen … 10). Nil without the table.
  public let count: Int?
  public let usage: Double?
  public let band: Int?
  /// Near only: how far its coda is from the query's (`Rhyme.nearDistance`) and a coarse tier of that (1 closest,
  /// `RhymePanelModel.codaTier`), shown to the writer.
  public let codaDistance: Double?
  public let codaTier: Int?
  /// Matched through a stress-2 rhyme tail (research/21's), not from the main stress (*so* for *borrow*, *midnight*
  /// for *night*); `secondary` says what that 2 is.
  public let weak: Bool
  /// Matched with two vowel labels counted as one: AA and AO before a "cloth" consonant (*frog* for *dog*), or IH / IY,
  /// EH / EY, UH / UW before a syllable-final R (*near* for *here*: `Rhyme.rPair`).
  public let bridged: Bool
  /// Why it would be hidden; only set in a panel built with `showHidden`.
  public let hidden: HiddenReason?
  /// The ranking score (`RhymePanelModel` header): commonness minus distance and penalties, in band units.
  public let score: Double
  /// The sort tier: 0 normal, 1 only through a final stress-2 vowel, 2 a rare word shown because the group had
  /// room, 3 the query with a prefix in front (`prefixed`).
  public let tier: Int
  /// Matched only through a pronunciation other than the first (the query's `queryVariant`, or this word's
  /// `variantIndex`): *walk(2)* W AA1 K makes *rock* perfect for *walk*; *job(2)*, the name, makes *job* near *hope*.
  /// Ranked `RhymePanelSettings.variantPenalty` lower, unless a two-sound word's (`RhymePanelModel.twoSoundWords`).
  public let variant: Bool
  /// The query word itself with a prefix in front, the query keeping its stress (*unhappy* for *happy*, *endanger*
  /// for *danger*): for a query of two or more syllables, sorted after everything else in the group (tier 3).
  public let prefixed: Bool
  /// Which of this word's CMUdict pronunciations matched (0 its first).
  public let variantIndex: Int
  /// For a weak entry: the kind of the stress-2 vowel it matched through.
  public let secondary: SecondaryStress?
  /// Near: an inflection of a perfect rhyme (*times* for *rhyme*), ranked 1.0 lower.
  public let inflected: Bool
  /// Near and slant: a function word (*for*, *or*, *it*), ranked 2.5 lower.
  public let functionWord: Bool
  /// A word too rare in the old-book sample to be shown as a standard word, but one Apple's English lexicon knows
  /// (*mozzarella*, *bummer*, *commuter*): shown last, because the group had room.
  public let rare: Bool
  /// Slant: steps between the two tail vowels (`Rhyme.vowelSteps`).
  public let vowelSteps: Int?

  public var tailText: String { tail.map(\.symbol).joined(separator: " ") }
  public var queryTailText: String { queryTail.map(\.symbol).joined(separator: " ") }
  public var bandLabel: String { band.map(WordFrequencyTable.bandLabel) ?? "unranked" }
}

/// What a stress-2 rhyme tail is (research/26 attempt; `RhymePanelModel.secondaryKind`).
public enum SecondaryStress: String, Sendable, Hashable {
  /// A compound of two words, the second starting the stressed syllable: *day|light*, *rain|bow*, *sun|shine*,
  /// *birth|day*. A real stress, but not the main one: ranked 0.8 lower. (One whose second word is the
  /// query itself, *mid|night* for *night*, is hidden: `HiddenReason.containsQuery`.)
  case compound
  /// An unstressed syllable between the main stress and the 2, and the 2 a full vowel that suffixes don't carry: not
  /// IH, UH or ER (*-ing* IH2 NG, *-ive* IH2 V, *-ym* IH2 M, *-ure* UH2 R), and not IY at the end or before a final
  /// S or Z (*company* … IY2, *companies* … IY2 Z): *hol-i-day*, *yes-ter-day*, *tel-e-vi-sion*. A real stress,
  /// ranked 0.8 lower (review finding 7).
  case pattern
  /// The main-stress comparison found only near, but the research/21 tails (from the 2) are perfect, and the 2 is
  /// the same vowel as the main stress (*twilight* / *night*, AY1 … AY2 T): research/21 says perfect, so the panel
  /// does; ranked 1.0 lower. (*domino* / *tomorrow*, AA1 … OW2, stays near: review finding 3.)
  case sameVowel = "same-vowel"
  /// CMUdict's 2 on a final syllable right after the main stress, or on a suffix (*borrow* B AA1 R OW2, *company*
  /// … IY2, *colouring* … IH2 NG): not a stress a reader hears, so these sort after every other entry of the group
  /// (tier 1).
  case final
}

/// One group of the panel.
public struct RhymeGroup: Sendable {
  public let kind: RhymeGroupKind
  /// Ranked. Capped in the default panel; with `showHidden`, every entry, the hidden ones after the shown ones.
  public let entries: [RhymeEntry]
  /// How many entries the group has after filtering, before the cap: its full size.
  public let total: Int
  /// How many were hidden, by reason.
  public let hidden: [HiddenReason: Int]
  public var hiddenTotal: Int { hidden.values.reduce(0, +) }
  /// The hidden counts, most first; equal counts in `HiddenReason`'s declared order (a dictionary's own order changes
  /// between runs, research/24's cosmetic finding).
  public var hiddenByCount: [(reason: HiddenReason, count: Int)] {
    let order = HiddenReason.allCases
    return hidden.map { (reason: $0.key, count: $0.value) }.sorted {
      $0.count != $1.count ? $0.count > $1.count : order.firstIndex(of: $0.reason)! < order.firstIndex(of: $1.reason)!
    }
  }
  /// Shown (not hidden) entries.
  public var shown: [RhymeEntry] { entries.filter { $0.hidden == nil } }
}

/// What the panel shows for one query.
public struct RhymePanel: Sendable {
  public enum State: String, Sendable, Hashable {
    case found
    /// Not in CMUdict: rhymes are never guessed.
    case unknown
    /// In CMUdict, but no pronunciation has a vowel (*hmm*, *shh*): no syllable, no rhyme tail.
    case noVowel = "no-vowel"
  }
  public let query: String
  /// The dictionary form, or the normalised query when unknown.
  public let word: String
  public let state: State
  /// CMUdict's pronunciations of the query (all of them; `queryVariant` indexes this).
  public let pronunciations: [Pronunciation]
  /// The pronunciations the groups were built from (weak, spelled-out and reduced forms are left out when others
  /// exist).
  public let usedVariants: [Int]
  /// perfect, near, slant, identical (empty unless found).
  public let groups: [RhymeGroup]
  /// True when the common-word table ranked the lists.
  public let ranked: Bool
  /// A sentence for the writer about the state (unknown, no vowel, unranked); empty when there's nothing to say.
  public let note: String

  public func group(_ k: RhymeGroupKind) -> RhymeGroup? { groups.first { $0.kind == k } }
  public var queryTails: [[Phone]] { pronunciations.map { $0.rhymeTail ?? [] } }
}

public struct RhymePanelOptions: Sendable {
  /// Entries shown per group; a missing group means no cap. A negative cap shows none.
  public var caps: [RhymeGroupKind: Int]
  /// List hidden entries too (after the shown ones, each with its reason), and drop the caps.
  public var showHidden: Bool
  public init(caps: [RhymeGroupKind: Int], showHidden: Bool) { self.caps = caps; self.showHidden = showHidden }
  /// The default panel: perfect 30, near 20, slant 20, identical 10.
  public static let standard = RhymePanelOptions(caps: [.perfect: 30, .near: 20, .slant: 20, .identical: 10], showHidden: false)
  /// Everything: no caps, hidden entries listed with their reasons.
  public static let all = RhymePanelOptions(caps: [:], showHidden: true)
}

/// The weights of the panel's score (the header of this file; research/26 attempt). The defaults were set on research/24's
/// 40 development words, research/21's lists and the panel's own self-test words; `applying` overrides them for
/// calibration (the CLI's MARGINALIA_PANEL_SETTINGS), never in the app.
public struct RhymePanelSettings: Sendable, Hashable {
  /// Commonness is capped here (band 9: 320 per million), so the very commonest words tie and closeness decides.
  public var commonnessCap = 9.0
  /// Per unit of near distance (`Rhyme.nearDistance`), and per vowel step for slant (`Rhyme.vowelSteps`).
  public var nearWeight = 3.5, slantWeight = 1.0
  /// Near: an inflection of a perfect rhyme. Near and slant: a function word. Every group: a doubtful word.
  public var inflectionPenalty = 1.0, functionPenalty = 2.5, doubtfulPenalty = 2.0
  /// Per syllable of difference from the query (at most 2 counted).
  public var syllablePenalty = 0.3
  /// Pooled pronunciations (research/24 finding 4). A word's group is the closest class over every pair of
  /// pronunciations (research/21), but a match only through one of the query's other forms (*walk(2)* W AA1 K:
  /// *rock*, *clock* for *walk*; *get(2)* G IH1 T: *sit* for *get*), or only through another pronunciation of the
  /// listed word with a different main vowel from its first (`RhymePanelModel.sameMainVowel`: *get(2)* for *sit*,
  /// *our(3)* AA1 R for *car*, *fine(2)* F IH1 N AH0, the Italian word, for *minute*; *job(2)* JH OW1 B, the name, for
  /// *hope*), ranks this much lower: below the common true rhymes, above the rare ones (review findings 1 and 5;
  /// research/24 had the query's other forms in a tier of their own, after every rare rhyme of the first, and the
  /// listed word's other vowel only 2.0 lower, above most true rhymes). Both are marked `variant`.
  public var variantPenalty = 4.0
  /// A two-sound word's other pronunciation (`RhymePanelModel.twoSoundWords`: *again(2)* AH0 G EY1 N for *rain*,
  /// *read(2)* R IY1 D for *need*) is a real rhyme, so it ranks only this much lower. (A two-sound query instead shows
  /// each pronunciation's rhymes in turn.)
  public var twoSoundPenalty = 1.0
  /// A weak entry's penalty by the kind of stress-2 vowel (`SecondaryStress`); `final` goes to tier 1 instead. A rhyme on
  /// a secondary stress, a compound's second word (*backbone*, *telephone* for *alone*) or a 1-0-2 word (*holiday*),
  /// ranks 0.8 below a main-stress rhyme as common, so it can't push one out of the list (review finding 4: *phone*
  /// behind *undertone*, *backbone*, *limestone*); the same vowel twice 1.0.
  public var compoundPenalty = 0.8, patternPenalty = 0.8, sameVowelPenalty = 1.0
  /// Near words further than this are hidden as `distant`.
  public var distantNear = 3.0
  /// Perfect group, ranked panels only: a rhyme on a real secondary stress (`SecondaryStress` compound or pattern)
  /// gains this much. 0: the research/26 attempt's 0.8 flooded the lists with compounds (*farmhouse*, *rainwater*,
  /// *backbone* ahead of *spouse*, *granddaughter*, *phone*) and, without the table, filled them with surnames split
  /// as compounds (review findings 4 and 10). Kept as a setting for calibration.
  public var secondaryBonus = 0.0
  /// The near distance's costs.
  public var near = NearCosts.standard
  public init() {}
  public static let standard = RhymePanelSettings()

  public func weakPenalty(_ s: SecondaryStress) -> Double {
    switch s { case .compound: compoundPenalty; case .pattern: patternPenalty; case .sameVowel: sameVowelPenalty; case .final: 0 }
  }

  static let names: [String: WritableKeyPath<RhymePanelSettings, Double>] = [
    "commonnessCap": \.commonnessCap, "nearWeight": \.nearWeight, "slantWeight": \.slantWeight,
    "inflectionPenalty": \.inflectionPenalty, "functionPenalty": \.functionPenalty, "doubtfulPenalty": \.doubtfulPenalty, "syllablePenalty": \.syllablePenalty,
    "variantPenalty": \.variantPenalty, "twoSoundPenalty": \.twoSoundPenalty, "compoundPenalty": \.compoundPenalty, "patternPenalty": \.patternPenalty,
    "sameVowelPenalty": \.sameVowelPenalty, "distantNear": \.distantNear, "secondaryBonus": \.secondaryBonus,
    "consonantIndel": \.near.consonantIndel, "homorganicIndel": \.near.homorganicIndel, "rAfterVowel": \.near.rAfterVowel, "rChanged": \.near.rChanged,
    "vowelIndel": \.near.vowelIndel, "finalClusterDiscounted": \.near.finalClusterDiscounted, "keptAdded": \.near.keptAdded, "openSonorant": \.near.openSonorant,
    "openVoiced": \.near.openVoiced, "openVoiceless": \.near.openVoiceless, "openR": \.near.openR,
    "openVowel": \.near.openVowel, "openMore": \.near.openMore, "finalDiffers": \.near.finalDiffers,
    "voicingOnlyFinal": \.near.voicingOnlyFinal, "rColourMismatch": \.near.rColourMismatch,
  ]
  /// These settings with "name=value;…" applied, and the parts not understood.
  public func applying(_ spec: String) -> (RhymePanelSettings, [String]) {
    var s = self, bad: [String] = []
    for part in spec.split(separator: ";") {
      let kv = part.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
      guard kv.count == 2, let path = RhymePanelSettings.names[kv[0]], let v = Double(kv[1]) else { bad.append(String(part)); continue }
      s[keyPath: path] = v
    }
    return (s, bad)
  }
}

public final class RhymePanelModel: @unchecked Sendable {
  public let dictionary: PronouncingDictionary
  /// Where the table is read from (nil: no table).
  public let frequencyPath: String?
  /// The score's weights.
  public let settings: RhymePanelSettings
  private let injected: WordFrequencyTable?
  private let useInjected: Bool
  private let lock = NSLock()
  private var prepared: Prepared?

  /// Reads the table from `frequencyPath` on the first panel; a missing or unreadable table leaves the panel unranked.
  public init(dictionary: PronouncingDictionary, frequencyPath: String? = WordFrequencyTable.defaultPath,
              settings: RhymePanelSettings = .standard) {
    self.dictionary = dictionary; self.frequencyPath = frequencyPath; injected = nil; useInjected = false
    self.settings = settings
  }

  /// With a table already in memory (or nil for none).
  public init(dictionary: PronouncingDictionary, table: WordFrequencyTable?, settings: RhymePanelSettings = .standard) {
    self.dictionary = dictionary; frequencyPath = nil; injected = table; useInjected = true
    self.settings = settings
  }

  /// Per-word and per-pronunciation facts the panel needs, worked out once.
  final class Prepared: @unchecked Sendable {
    var junk: [UInt8] = []          // per word: HiddenReason code from spelling and pronunciations, 0 = none
    var usable: [Bool] = []         // per pronunciation: has a stressed vowel and isn't a spelled-out reading
    var spelled: [Bool] = []        // per pronunciation: a spelled-out reading (us(2) Y UW2 EH1 S = "U.S.")
    var reduced: [Bool] = []        // per pronunciation: a casual variant that drops final consonants (never matched)
    var syllables: [UInt8] = []     // per pronunciation
    var tail: [Int16] = []          // per pronunciation: Rhyme.tailStart, -1 = no vowel
    var mainTail: [Int16] = []      // per pronunciation: Rhyme.mainTailStart, -1 = none
    var table: WordFrequencyTable?
    var tableError: String?
    var tableMs = 0.0
    var count: [Int32] = []         // per word: occurrences in the sample, -1 not in the table
    var band: [UInt8] = []          // per word: band of its usage (dispersion-weighted count), 0 unseen
    var usage: [Float] = []         // per word: dispersion-weighted count (WordFrequencyTable.usage), 0 unseen
    var nameRatio: [Float] = []     // per word: the table's name ratio, -1 unknown (for `display`)
    var tableReason: [UInt8] = []   // per word: clitic, name, unattested, foreign, abbreviation, fragment (from the table)
    var level: [Float] = []         // per word: commonness, `WordFrequencyTable.level` (0 unseen; capped when scored)
    var doubtful: [Bool] = []       // per word: `RhymePanelModel.doubtful`
    var rareOnly: [Bool] = []       // per word: unattested only for rarity (`RhymePanelModel.rareOnly`)
    var secondary: [UInt8] = []     // per pronunciation with a main-stress tail: `SecondaryCode`
    var compoundOfShown: [Bool] = [] // per word: a compound (`SecondaryStress.compound`) of two shown words
    var phones: [UInt8] = []        // the dictionary's phone bytes after `Rhyme.panelPhones` (same offsets)
    var twoSound: [Bool] = []       // per word: in `twoSoundWords`
    var lemmaBase: [Int32] = []     // per word: the base of its irregular family (`irregularForms`), else itself
  }

  /// Loads the table (once) and works out the per-word facts. Returns the table, or nil and the reason.
  @discardableResult
  public func load() -> (table: WordFrequencyTable?, error: String?, milliseconds: Double) {
    let p = prepare()
    return (p.table, p.tableError, p.tableMs)
  }

  /// "ranked by …" or why not.
  public var frequencyStatus: String {
    let p = prepare()
    if let t = p.table {
      return "ranked by the common-word table: \(t.books) books, \(t.tokens) tokens, \(t.rowCount) words"
    }
    return "unranked: \(p.tableError ?? "no common-word table")"
  }

  func prepare() -> Prepared {
    lock.lock(); defer { lock.unlock() }
    if let p = prepared { return p }
    let p = Prepared()
    let d = dictionary
    // Per pronunciation.
    p.usable = [Bool](repeating: false, count: d.pronunciationCount)
    p.spelled = [Bool](repeating: false, count: d.pronunciationCount)
    p.reduced = [Bool](repeating: false, count: d.pronunciationCount)
    p.syllables = [UInt8](repeating: 0, count: d.pronunciationCount)
    p.tail = [Int16](repeating: -1, count: d.pronunciationCount)
    p.mainTail = [Int16](repeating: -1, count: d.pronunciationCount)
    p.junk = [UInt8](repeating: 0, count: d.wordCount)
    // The panel's phones: fire F AY1 ER0 compared as F AY1 R (`Rhyme.panelPhones`); the tails are found on these.
    p.phones = d.phoneBytes
    for pr in 0..<d.pronunciationCount { Rhyme.normalizeForPanel(&p.phones, d.phoneStart[pr], d.phoneStart[pr + 1]) }
    p.phones.withUnsafeBufferPointer { nb in
      for pr in 0..<d.pronunciationCount {
        let ph = UnsafeBufferPointer(rebasing: nb[d.phoneStart[pr]..<d.phoneStart[pr + 1]])
        p.tail[pr] = Int16(Rhyme.tailStart(ph) ?? -1)
        p.mainTail[pr] = Int16(Rhyme.mainTailStart(ph) ?? -1)
      }
    }
    d.phoneBytes.withUnsafeBufferPointer { pb in
      d.wordBytes.withUnsafeBufferPointer { wb in
        for i in 0..<d.wordCount {
          let w = UnsafeBufferPointer(rebasing: wb[d.wordStart[i]..<d.wordStart[i + 1]])
          let letters = RhymePanelModel.spellableLetters(w)
          var anyVowel = false, allSpelled = true
          let first = d.pronFirst[i], end = d.pronFirst[i + 1]
          for pr in first..<end {
            let ph = UnsafeBufferPointer(rebasing: pb[d.phoneStart[pr]..<d.phoneStart[pr + 1]])
            var syl = 0, stressed = false
            for c in ph where c & 3 != 3 { syl += 1; if c & 3 != 0 { stressed = true } }
            p.syllables[pr] = UInt8(min(syl, 255))
            if syl > 0 { anyVowel = true }
            let spelled = letters.map { RhymePanelModel.spelledOut($0, ph) } ?? false
            p.spelled[pr] = spelled
            if !spelled { allSpelled = false }
            p.usable[pr] = stressed && !spelled
            if pr > first {
              for j in first..<pr where RhymePanelModel.reduces(ph, UnsafeBufferPointer(rebasing: pb[d.phoneStart[j]..<d.phoneStart[j + 1]])) {
                p.reduced[pr] = true; break
              }
            }
          }
          p.junk[i] = RhymePanelModel.spellingReason(w, anyVowel: anyVowel, allSpelled: allSpelled)?.code ?? 0
        }
      }
    }
    // The table.
    let t0 = Date()
    var table: WordFrequencyTable?
    if useInjected { table = injected; if table == nil { p.tableError = "no common-word table given" } }
    else if let path = frequencyPath {
      if FileManager.default.fileExists(atPath: path) {
        do { table = try WordFrequencyTable(url: URL(fileURLWithPath: path)) } catch { p.tableError = "\(path): \(error)" }
      } else { p.tableError = "no common-word table at \(path)" }
    } else { p.tableError = "no common-word table configured" }
    p.table = table
    p.count = [Int32](repeating: -1, count: d.wordCount)
    p.band = [UInt8](repeating: 0, count: d.wordCount)
    p.usage = [Float](repeating: 0, count: d.wordCount)
    p.nameRatio = [Float](repeating: -1, count: d.wordCount)
    p.tableReason = [UInt8](repeating: 0, count: d.wordCount)
    p.level = [Float](repeating: 0, count: d.wordCount)
    p.doubtful = [Bool](repeating: false, count: d.wordCount)
    p.rareOnly = [Bool](repeating: false, count: d.wordCount)
    if let t = table {
      let rows = t.rows(alignedTo: d)
      for i in 0..<d.wordCount {
        let r = Int(rows[i])
        let e = r >= 0 ? t.entry(at: r) : nil
        let w = d.word(at: i)
        if let e {
          p.count[i] = Int32(min(e.count, Int(Int32.max)))
          let u = t.usage(e)
          p.usage[i] = Float(u)
          p.band[i] = UInt8(t.band(e))
          p.level[i] = Float(t.level(usage: u))
          p.nameRatio[i] = e.nameRatio.map(Float.init) ?? -1
          p.doubtful[i] = RhymePanelModel.doubtful(w, e)
        }
        let reason = RhymePanelModel.tableReason(w, e, table: t)
        p.tableReason[i] = reason?.code ?? 0
        if reason == .unattested && p.junk[i] == 0 { p.rareOnly[i] = RhymePanelModel.rareOnly(w, e, table: t) }
      }
    }
    // Real secondary stresses (needs the junk and table verdicts of a compound's parts).
    p.secondary = [UInt8](repeating: 0, count: d.pronunciationCount)
    p.compoundOfShown = [Bool](repeating: false, count: d.wordCount)
    p.phones.withUnsafeBufferPointer { pb in
      d.wordBytes.withUnsafeBufferPointer { wb in
        for i in 0..<d.wordCount {
          for pr in d.pronFirst[i]..<d.pronFirst[i + 1] where p.mainTail[pr] >= 0 {
            let ph = UnsafeBufferPointer(rebasing: pb[d.phoneStart[pr]..<d.phoneStart[pr + 1]])
            let w = UnsafeBufferPointer(rebasing: wb[d.wordStart[i]..<d.wordStart[i + 1]])
            let s = secondaryKind(w, ph, tail: Int(p.tail[pr]), main: Int(p.mainTail[pr]), p)
            p.secondary[pr] = s.code.rawValue
            if let (a, b) = s.parts, p.tableReason[a] == 0 && p.tableReason[b] == 0 && table != nil { p.compoundOfShown[i] = true }
          }
        }
      }
    }
    // Word lists, as dictionary indexes.
    p.twoSound = [Bool](repeating: false, count: d.wordCount)
    for w in RhymePanelModel.twoSoundWords { if let i = d.index(ofKey: w) { p.twoSound[i] = true } }
    p.lemmaBase = (0..<d.wordCount).map { Int32($0) }
    for (form, base) in RhymePanelModel.irregularForms {
      if let i = d.index(ofKey: form), let b = d.index(ofKey: base) { p.lemmaBase[i] = Int32(b) }
    }
    // NLTagger's first question pays its start-up; the table's checks pay it here, and without the table the first
    // panel would (review finding 11).
    _ = EnglishLexicon.shared.lemma("rhymes")
    p.tableMs = Date().timeIntervalSince(t0) * 1000
    prepared = p
    return p
  }

  /// Codes for `Prepared.secondary`.
  enum SecondaryCode: UInt8 { case none = 0, compound = 1, pattern = 2, final = 3 }

  /// What the stress-2 vowel starting a pronunciation's rhyme tail is, when a stress-1 vowel comes before it
  /// (`SecondaryStress`): a compound when the spelling splits into two dictionary words (the first at least 2
  /// letters, the second at least 3, neither junk nor hidden by the table as a name, foreign, abbreviation, fragment
  /// or clitic) whose pronunciations are the two halves of this one, the second starting at the consonants before
  /// the 2 (*day|light* D EY1 | L AY2 T; *rain|bow* via *bow(2)* B OW1); a pattern when an unstressed vowel stands
  /// between the last 1 and the 2 and the 2 is a full vowel no suffix carries (`strongSecondary`: *holiday*
  /// AA1 L AH0 D EY2; not *company* … IY2, *companies* … IY2 Z, *colouring* … IH2 NG); otherwise final. On the panel's
  /// phones (`Prepared.phones`).
  func secondaryKind(_ w: UnsafeBufferPointer<UInt8>, _ ph: UnsafeBufferPointer<UInt8>, tail: Int, main: Int, _ p: Prepared)
    -> (code: SecondaryCode, parts: (Int, Int)?) {
    let d = dictionary
    func usableWord(_ i: Int) -> Bool {
      if p.junk[i] != 0 { return false }
      guard let r = HiddenReason(code: p.tableReason[i]) else { return true }
      return r == .unattested
    }
    func same(_ x: UnsafeBufferPointer<UInt8>, _ y: ArraySlice<UInt8>) -> Bool {
      guard x.count == y.count else { return false }
      var k = 0, j = y.startIndex
      while k < x.count { if x[k] >> 2 != y[j] >> 2 { return false }; k += 1; j += 1 }
      return true
    }
    let n = w.count
    if n >= 5 && w.allSatisfy({ $0 >= 97 && $0 <= 122 }) {
      for cut in 2...(n - 3) {
        guard let si = d.index(ofBytes: UnsafeBufferPointer(rebasing: w[cut..<n])), usableWord(si) else { continue }
        for sp in d.pronFirst[si]..<d.pronFirst[si + 1] {
          let sPh = p.phones[d.phoneStart[sp]..<d.phoneStart[sp + 1]]
          let k = ph.count - sPh.count
          guard k >= 1 && k <= tail, same(UnsafeBufferPointer(rebasing: ph[k...]), sPh) else { continue }
          var onset = true
          for j in k..<tail where ph[j] & 3 != 3 { onset = false; break }
          guard onset, let pi = d.index(ofBytes: UnsafeBufferPointer(rebasing: w[0..<cut])), usableWord(pi) else { continue }
          for pp in d.pronFirst[pi]..<d.pronFirst[pi + 1]
          where same(UnsafeBufferPointer(rebasing: ph[0..<k]), p.phones[d.phoneStart[pp]..<d.phoneStart[pp + 1]]) {
            return (.compound, (pi, si))
          }
        }
      }
    }
    var unstressedBetween = false
    for j in (main + 1)..<tail where ph[j] & 3 == 0 { unstressedBetween = true; break }
    return (unstressedBetween && RhymePanelModel.strongSecondary(ph, tail) ? .pattern : .final, nil)
  }
  static let iy = UInt8(Phone.bases.firstIndex(of: "IY")!)
  static let weakSecondaryVowels: Set<UInt8> = Set(["IH", "UH", "ER"].map { UInt8(Phone.bases.firstIndex(of: $0)!) })
  static let sz: Set<UInt8> = Set(["S", "Z"].map { UInt8(Phone.bases.firstIndex(of: $0)!) })
  /// Is the stress-2 vowel at `t` one a reader hears as a stress after an unstressed syllable (`SecondaryStress.
  /// pattern`)? Not IH, UH or ER, which CMUdict marks 2 on suffixes (*-ing* IH2 NG, *-ive* IH2 V, *-ism*, *-ym*,
  /// *-ure* UH2 R), and not an IY ending the word or followed only by S or Z (*-y* IY2, *-ies* IY2 Z). Review
  /// finding 7: *companies* for *freeze*, *corroborative* for *give*, *synonym* for *swim* were ranked as real rhymes.
  static func strongSecondary(_ ph: UnsafeBufferPointer<UInt8>, _ t: Int) -> Bool {
    let v = ph[t] >> 2
    if weakSecondaryVowels.contains(v) { return false }
    if v == iy && (t == ph.count - 1 || (t == ph.count - 2 && sz.contains(ph[t + 1] >> 2))) { return false }
    return true
  }

  // MARK: The rules (public for the self-tests)

  /// Months, days of the week, languages, nationalities, holidays and religions: capitalised, but not names
  /// (research/24's judge counts them as words), never hidden by the table, and shown capitalised (`display`).
  /// Plurals of the *-an* words are included (*Americans*, *Christians*).
  public static let properWords: Set<String> = {
    let base = [
      "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december",
      "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
      "english", "french", "spanish", "german", "italian", "dutch", "greek", "latin", "russian", "chinese", "japanese",
      "irish", "scottish", "scotch", "welsh", "british", "american", "african", "european", "asian", "indian", "arabic",
      "arab", "hebrew", "polish", "swedish", "danish", "norwegian", "portuguese", "turkish", "persian", "egyptian",
      "roman", "grecian", "saxon", "celtic", "gaelic", "hindi", "korean", "mexican", "canadian", "australian", "swiss",
      "finnish", "hungarian", "czech", "austrian", "belgian", "brazilian", "cuban", "flemish", "icelandic", "syrian",
      // Holidays and religions (review finding 8: *Christmas*, *Easter*, *Bible*, *Christian* were hidden as names).
      "christmas", "easter", "halloween", "passover", "hanukkah", "ramadan", "pentecost", "michaelmas", "candlemas",
      "whitsun", "whitsunday", "bible", "bibles", "christian", "christianity", "christendom", "jewish", "jew", "jews",
      "protestant", "protestants", "catholic", "catholics", "muslim", "muslims", "moslem", "moslems", "hindu", "hindus",
      "buddhist", "buddhists", "quaker", "quakers",
      "greeks", "saxons", "arabs", "turks",
    ]
    var s = Set(base)
    for w in base where w.hasSuffix("an") { s.insert(w + "s") }   // americans, germans, romans, christians
    return s
  }()

  /// Proper words that are also common lower-case words (*may*, *march*): capitalised only when the table says the
  /// sample mostly capitalises them mid-sentence (name ratio at least 0.6: *Scotch* 0.98, *Welsh* 0.99, *August* 0.92;
  /// not *may* 0.06 or *march* 0.50), and lower case without the table. *polish* is capitalised by its sound instead:
  /// *Polish* P OW1 L IH0 SH, *polish* P AA1 L IH0 SH.
  public static let ambiguousProperWords: Set<String> = ["may", "march", "august", "scotch", "welsh", "polish"]

  /// Words used to address or name family members (*mama*, *mom*, *dad*, *granny*, *uncle*): the sample capitalises
  /// them as names (*Mama said*), but they're ordinary words. Never hidden by the table; shown in lower case.
  public static let addressWords: Set<String> = ["mama", "mamma", "momma", "mom", "mommy", "mummy", "papa", "pa", "ma", "dad",
                                                 "daddy", "granny", "grandma", "grandpa", "gramma", "grampa", "nana",
                                                 "auntie", "aunty", "uncle", "sis", "sonny", "missus", "nanny"]

  /// Dialect spellings of common words (*dis* this, *dey* they, *tew* to, *mun* must, *han* have, *gwine* going):
  /// words of written dialogue, not standard words, though the sample has some in many books. Hidden as unattested.
  /// Only spellings that aren't also standard words (so not *dose*, *ma*, *yer*).
  public static let dialectSpellings: Set<String> = ["dis", "dat", "dem", "dese", "dey", "dere", "dar", "wid", "wif",
                                                     "pon", "gwine", "sez", "wuz", "ez", "ter", "fer", "nuff", "jes", "heah",
                                                     "tew", "mun", "wi", "na", "yo", "han", "sich"]

  /// Informal and phonetic spellings of standard words (*nite*, *luv*, *thru*, *gonna*): Apple's English lexicon
  /// knows many of them, so they are named here to keep them hidden as unattested and never shown as rare words.
  /// (Informal words that are words, not respellings, aren't here: *yeah*, *nope*, *fella*, *gal*.)
  public static let nonstandardSpellings: Set<String> = [
    "nite", "nites", "tonite", "lite", "luv", "luvs", "thru", "tho", "altho", "gonna", "wanna", "gotta", "dunno", "kinda",
    "sorta", "outta", "lotta", "lemme", "gimme", "ya", "yah", "yep", "yup", "naw", "cuz", "coz", "oughta", "musta",
    "coulda", "shoulda", "woulda", "betcha", "whatcha", "gotcha", "dontcha", "wassup", "nuthin", "nothin", "somethin",
    "anythin", "everythin", "goin", "comin", "doin", "lovin", "thang", "hafta", "hadda", "useta", "supposta", "probly",
    "prolly",
  ]

  /// Function words: articles, pronouns, the commonest prepositions and conjunctions, auxiliaries and modals,
  /// determiners, wh-words, *not*, and their contractions. They are real rhymes, but in near and slant they would
  /// fill the top by frequency alone (*for*, *or*, *are*, *that*, *it*); there they rank 2.5 lower. Content-like
  /// prepositions and adverbs (*over*, *under*, *above*, *near*, *down*, *never*, *ever*) aren't here, nor *mine*,
  /// which is also a noun (*time* / *mine*).
  public static let functionWords: Set<String> = [
    "a", "an", "the", "i", "me", "my", "you", "your", "yours", "he", "him", "his", "she", "her", "hers", "it", "its",
    "we", "us", "our", "ours", "they", "them", "their", "theirs", "myself", "yourself", "himself", "herself", "itself",
    "ourselves", "themselves", "thee", "thou", "thy", "thine", "ye",
    "this", "that", "these", "those", "who", "whom", "whose", "which", "what", "some", "any", "each", "such", "no", "all",
    "of", "in", "on", "at", "by", "for", "from", "to", "with", "into", "onto", "upon", "unto", "till", "until", "as", "than",
    "via", "per", "and", "or", "nor", "but", "if", "so", "yet", "though", "although", "because", "while", "whether",
    "am", "is", "are", "was", "were", "be", "been", "being", "have", "has", "had", "do", "does", "did", "will", "would",
    "shall", "should", "can", "could", "may", "might", "must", "not", "there", "then", "when", "where",
    "it's", "that's", "i'm", "i'd", "i'll", "i've", "he's", "she's", "we're", "we'd", "we'll", "we've", "they're",
    "they'd", "they'll", "they've", "you're", "you'd", "you'll", "you've", "he'd", "he'll", "she'd", "she'll",
    "isn't", "aren't", "wasn't", "weren't", "don't", "doesn't", "didn't", "won't", "wouldn't", "can't", "couldn't",
    "shouldn't", "hasn't", "haven't", "hadn't", "there's", "what's", "let's", "who's", "where's", "here's",
  ]

  /// Two-sound words: CMUdict lists two pronunciations and both are standard. Heteronyms, two words spelled alike
  /// (*wind* air / *wind* a clock, *read* now / *read* then, *tear* rip / *tear* drop, *wound*, *lead*, *live*, *bow*,
  /// *close*, *use*, *minute*, *present*, *record* …), and words with two sounds standard in a major accent and long
  /// used in verse (*again* and *against* with the vowel of *rain*; *either*, *neither*, *route*, *data* …). CMUdict's
  /// order of the two is not how common each is: real CMUdict lists *wind* the verb (W AY1 N D) first and *read* the
  /// past (R EH1 D) first. A two-sound query shows each pronunciation's rhymes in turn; another word's second sound
  /// ranks only `RhymePanelSettings.twoSoundPenalty` lower. Every other word's other pronunciations are accents or
  /// dialect (*walk(2)* W AA1 K, *get(2)* G IH1 T, *when(3)* W IH1 N, *our(3)* AA1 R) or another word (*fine(2)* the
  /// Italian, *job(2)* the name), and rank `variantPenalty` lower. Only words CMUdict lists with two forms are here.
  public static let twoSoundWords: Set<String> = [
    "wind", "winds", "wound", "read", "lead", "live", "lives", "tear", "tears", "bow", "bows", "sow", "bass", "close",
    "use", "uses", "excuse", "excuses", "abuse", "abuses", "refuse", "dove", "minute", "desert", "deserts", "present",
    "presents", "record", "records", "object", "objects", "subject", "subjects", "project", "projects", "content",
    "contents", "contract", "contracts", "conduct", "convert", "convict", "permit", "permits", "produce", "progress",
    "protest", "protests", "rebel", "rebels", "insult", "insults", "increase", "increases", "decrease", "conflict",
    "conflicts", "console", "invalid", "polish", "separate", "graduate", "estimate", "alternate", "appropriate",
    "associate", "perfect", "suspect", "suspects", "upset", "survey", "torment", "transport", "transfer", "compound",
    "digest", "extract", "frequent", "intimate", "moderate", "deliberate", "advocate", "approximate", "delegate",
    "duplicate", "elaborate", "learned", "aged", "beloved", "buffet",
    "again", "against", "either", "neither", "route", "aunt", "often", "leisure", "tomato", "vase", "data",
  ]

  /// Irregular forms and their base (form, base): verbs that change their vowel or ending (*sang*, *sung* → *sing*;
  /// *bent* → *bend*; *taught* → *teach*) and irregular plurals (*men* → *man*, *wives* → *wife*). Apple's lexicon
  /// misses some (*hung*, *bent*, *drunk*, *broke*: it gives the word itself) and maps *people* to *person*; this list
  /// decides own forms for these instead (`ownForm`, review finding 6). A form in two families keeps the first
  /// (*found* → *find*, *wound* → *wind*, *bore* → *bear*); *lay* (also its own verb) isn't mapped to *lie*.
  public static let irregularForms: [(String, String)] = {
    let families = """
    arise arose arisen|awake awoke awoken|bear bore borne born|beat beaten|become became|begin began begun|bend bent|\
    bid bade bidden|bind bound|bite bit bitten|bleed bled|blow blew blown|break broke broken|breed bred|\
    bring brought|build built|burn burnt|buy bought|catch caught|choose chose chosen|cling clung|come came|\
    creep crept|deal dealt|dig dug|dive dove|do did done|draw drew drawn|dream dreamt|drink drank drunk|\
    drive drove driven|dwell dwelt|eat ate eaten|fall fell fallen|feed fed|feel felt|fight fought|find found|\
    flee fled|fling flung|fly flew flown|forbid forbade forbidden|forget forgot forgotten|forgive forgave forgiven|\
    forsake forsook forsaken|freeze froze frozen|get got gotten|give gave given|go went gone|grind ground|\
    grow grew grown|hang hung|have has had|hear heard|hide hid hidden|hold held|keep kept|kneel knelt|\
    know knew known|lay laid|lead led|lean leant|leap leapt|learn learnt|leave left|lend lent|lie lain|light lit|\
    lose lost|make made|mean meant|meet met|pay paid|rend rent|ride rode ridden|ring rang rung|rise rose risen|\
    run ran|say said says|see saw seen|seek sought|sell sold|send sent|sew sewn|shake shook shaken|shine shone|\
    shoot shot|show shown|shrink shrank shrunk|sing sang sung|sink sank sunk|sit sat|slay slew slain|sleep slept|\
    slide slid|sling slung|slink slunk|smell smelt|smite smote smitten|sow sown|speak spoke spoken|speed sped|\
    spell spelt|spend spent|spill spilt|spin spun|spit spat|spoil spoilt|spring sprang sprung|stand stood|\
    steal stole stolen|stick stuck|sting stung|stink stank stunk|stride strode stridden|strike struck stricken|\
    string strung|strive strove striven|swear swore sworn|sweep swept|swell swollen|swim swam swum|swing swung|\
    take took taken|teach taught|tear tore torn|tell told|think thought|throw threw thrown|tread trod trodden|\
    understand understood|wake woke woken|wear wore worn|weave wove woven|weep wept|win won|wind wound|\
    withdraw withdrew withdrawn|wring wrung|write wrote written|\
    man men|woman women|child children|foot feet|tooth teeth|goose geese|mouse mice|louse lice|ox oxen|\
    wife wives|life lives|knife knives|leaf leaves|wolf wolves|half halves|self selves|shelf shelves|\
    thief thieves|calf calves|loaf loaves|elf elves|sheaf sheaves
    """
    var out: [(String, String)] = [], seen: Set<String> = []
    for fam in families.split(separator: "|") {
      let ws = fam.split(separator: " ").map(String.init)
      for f in ws.dropFirst() where !seen.contains(f) { seen.insert(f); out.append((f, ws[0])) }
    }
    return out
  }()

  /// Two main vowels a word's pronunciations may differ in without counting as a variant (`RhymePanelSettings.
  /// variantPenalty`): the same vowel, or AA and AO, CMUdict's split of the same words by accent (*chalk* CH AA1 K,
  /// *chalk(2)* CH AO1 K).
  static func sameMainVowel(_ x: UInt8, _ y: UInt8) -> Bool {
    x == y || (x == Rhyme.aa && y == Rhyme.ao) || (x == Rhyme.ao && y == Rhyme.aa)
  }

  /// Doubtful: with the context columns, capitalised in at least a quarter of its mid-sentence uses (3 or more) and
  /// in plain lower-case use in under 20 books (*sark* 30%, 14 books): probably more often a name than a word, though
  /// not clearly enough to hide. Ranked `RhymePanelSettings.doubtfulPenalty` (2.0) lower: *sark* for *dark* falls from
  /// 15th (research/24) to the last of the attested words.
  public static func doubtful(_ e: WordFrequencyTable.Entry) -> Bool {
    e.hasContext && e.mid >= 3 && (e.nameRatio ?? 0) >= 0.25 && e.lowBooks < 20
  }

  /// `doubtful`, for a word: never *I* and its contractions (*I'd* is always capitalised), the proper words or the
  /// address words, which the table's verdict exempts too (`tableReason`).
  public static func doubtful(_ w: String, _ e: WordFrequencyTable.Entry) -> Bool {
    if w == "i" || w.hasPrefix("i'") || properWords.contains(w) || addressWords.contains(w) { return false }
    return doubtful(e)
  }

  /// Unattested only for rarity: a word of at least 4 letters (a–z only) that `tableReason` calls unattested because
  /// it is absent from the sample or under the floors of `isAttested`, and not for being a dialect or nonstandard
  /// spelling, a dialect past, a dropped g, or capitalised in a quarter or more of its mid-sentence uses (3 or more). The panel
  /// may show such a word last, as `rare`, when Apple's English lexicon knows it (`EnglishLexicon.knowsAsWritten`)
  /// and the group has room (*bummer* 13 uses, *commuter* 15, *fella* 22 books, *mozzarella* absent).
  public static func rareOnly(_ w: String, _ e: WordFrequencyTable.Entry?, table t: WordFrequencyTable) -> Bool {
    guard w.utf8.count >= 4, w.utf8.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return false }
    if dialectSpellings.contains(w) || nonstandardSpellings.contains(w) || dialectPast(w) { return false }
    guard let e else { return true }
    if e.mid >= 3 && (e.nameRatio ?? 0) >= 0.25 { return false }
    if droppedG(w, e, table: t) { return false }
    return true
  }

  /// Slurs: never offered as rhymes, whatever their sound (*coon* for *moon*). *chink* (mostly "a chink of light")
  /// isn't listed.
  public static let offensiveWords: Set<String> = [
    "coon", "coons", "darky", "darkey", "darkie", "darkies", "darkeys", "nigger", "niggers", "nigga", "niggas", "nigra",
    "kike", "kikes", "spic", "spics", "spick", "wop", "wops", "dago", "dagos", "dagoes", "wetback", "wetbacks",
    "raghead", "ragheads", "towelhead", "towelheads", "kaffir", "kaffirs", "kafir", "pickaninny", "pickaninnies",
    "piccaninny", "sambo", "sambos", "redskin", "redskins", "squaw", "squaws", "honky", "honkies", "polack", "polacks",
    "chinaman", "chinamen", "jigaboo", "jigaboos", "golliwog", "golliwogs", "wog", "wogs", "yid", "yids", "gook", "gooks",
    "beaner", "beaners", "kraut", "krauts", "boche", "gyppo", "paki", "pakis", "jap", "japs", "injun", "injuns",
  ]

  /// Suffixes the sample has written on their own, where a word was split at a line break or a suffix is quoted
  /// (*even ing*, *-ly*): hidden as fragments.
  public static let suffixFragments: Set<String> = ["ing", "ings", "ly", "tion", "tions", "sion", "ness", "ment", "ments",
                                                    "ous", "ity", "ful"]

  /// Stems whose *-'s* is a contraction (*it's* = it is), not a possessive.
  public static let contractionStems: Set<String> = ["it", "he", "she", "that", "what", "there", "here", "where", "who",
                                                      "how", "when", "why", "let", "this"]

  /// A name, from the table (months, days, languages, nationalities, holidays, religions, address words, *I* and
  /// *I'll* / *I'm* are exempt before this):
  /// - never a word the sample uses in plain lower-case running text in at least 30 books (`lowBooks`, with the
  ///   table's context columns): *daisy* 125, *jersey* 52, *derby* 34, *harry* (to harry) 44;
  /// - listed only capitalised in the word list: a name when at least half its mid-sentence uses are capitalised, or
  ///   it has under 5 (*Rome*). Webster's Second lists some words only as names (*Miles*, *Hunter*, *Leads*, *Acts*):
  ///   used in lower case in the sample, they are judged as words not in the word list;
  /// - a lower-case word-list entry, with at least 5 mid-sentence uses seen: a name when at least 95% of them are
  ///   capitalised (*maria*, *luke*); or at least 65% for a word seen under 1,000 times (*randle*, *petre*, *tong*);
  ///   or at least 75% with fewer than 150 lower-case mid-sentence uses (*gen* 92%, 84; *ted*), or at least 75% and
  ///   concentrated in a few books, dispersion under 0.15 (*nat* 76%, 0.11: a character's name). Common words that are
  ///   also names stay words (*god* 91%, *jack* 93% with 723 lower-case uses, *smith* 91% / 379, *china* 88% / 816,
  ///   *nick* 81% / 250);
  /// - a word not in the word list: a name when at least 3 mid-sentence uses are seen and at least 60% are
  ///   capitalised (*maguire*, *kong*); 90% for a regular inflection of a word-list word (*states* 74% is a word).
  public static func isName(_ e: WordFrequencyTable.Entry, dispersion: Double = 1, inflection: Bool = false) -> Bool {
    if e.hasContext && e.lowBooks >= 30 { return false }
    let ratio = e.nameRatio ?? 0
    switch e.dict {
    case .capitalOnly where e.mid < 5 || ratio >= 0.5: return true
    case .lowercase:
      return e.mid >= 5 && (ratio >= 0.95 || (ratio >= 0.65 && e.count < 1000)
                             || (ratio >= 0.75 && (e.mid - e.midcap < 150 || dispersion < 0.15)))
    case .capitalOnly, .absent: return e.mid >= 3 && ratio >= (inflection ? 0.9 : 0.6)
    }
  }

  /// The context columns' verdict (a table with them only; words seen under 10 times are left alone):
  /// - `foreign`: at least 30% of its uses are in foreign stretches, counting a short italic run as half
  ///   ((foreign + ital/2) / count ≥ 0.3: *bonne* 0.53, *quod* 0.58, *si* 0.60, *vis*, *bis*), unless it is in plain
  ///   lower-case English use in at least 150 books and over half its uses are plain (*vie* 175 books, 58% plain);
  ///   or, given the word, at least 12% foreign that way, in plain lower-case use in under 50 books, and unknown to
  ///   Apple's English lexicon (`EnglishLexicon`: *carte* 0.23 in 30 books, as in *carte blanche*; not *tot* 0.25,
  ///   52 books, nor *ad*, *lo*, used in plain English in hundreds of books);
  /// - `abbreviation`: at least 35% of its uses are followed by a full stop that doesn't end a sentence, and it is in
  ///   plain lower-case use in under 60 books (*lat.* 46%, *wis.* 40%, *os* 35%; not *fig* 184 books, *cent* 599);
  /// - `fragment`: at least half its uses are joined to another word by a hyphen, and under 20% are plain or it is in
  ///   plain lower-case use in under 25 books, and in under 150 (*criss*, *semi*, *demi*, *non*, *sub*, *lis*, *nu*;
  ///   not *morrow* 591 books, *boo* 49%). Given the word, the under-25-books clause spares a word the lexicon knows
  ///   (*shooter*, 61% in *sharp-shooter*, 38% plain, 24 books): a real word that is often half a compound.
  /// A table without context columns gives nil.
  public static func contextReason(_ e: WordFrequencyTable.Entry, word: String? = nil) -> HiddenReason? {
    guard e.hasContext, e.count >= 10 else { return nil }
    let c = Double(e.count)
    let plainShare = Double(e.plain) / c
    let foreignShare = (Double(e.foreign) + 0.5 * Double(e.ital)) / c
    if foreignShare >= 0.3 - 1e-9 && (e.lowBooks < 150 || plainShare < 0.5) { return .foreign }
    if let w = word, foreignShare >= 0.12 - 1e-9 && e.lowBooks < 50 && EnglishLexicon.shared.lemma(w) == nil { return .foreign }
    guard e.lowBooks < 150 else { return nil }
    if Double(e.abbr) / c >= 0.35 - 1e-9 && e.lowBooks < 60 { return .abbreviation }
    if Double(e.hyph) / c >= 0.5 - 1e-9 {
      if plainShare < 0.2 { return .fragment }
      if e.lowBooks < 25 && !(word.map(EnglishLexicon.shared.knows) ?? false) { return .fragment }
    }
    return nil
  }

  /// The table's verdict on a word not already hidden by its spelling: an elided form (`clitic`), `foreign`,
  /// `abbreviation` or `fragment` (`contextReason`), a `name`, `unattested`, or nil (shown). *I* and its contractions,
  /// the proper words and the address words are never hidden here. A word missing from the table is unattested, and so
  /// is a dialect or nonstandard spelling (`dialectSpellings`, `nonstandardSpellings`).
  public static func tableReason(_ w: String, table t: WordFrequencyTable) -> HiddenReason? {
    tableReason(w, t.entry(w), table: t)
  }

  static func tableReason(_ w: String, _ e: WordFrequencyTable.Entry?, table t: WordFrequencyTable) -> HiddenReason? {
    if w == "i" || w.hasPrefix("i'") { return nil }   // I, I'll, I'm, I'd: always capitalised, never names
    if properWords.contains(w) || addressWords.contains(w) { return nil }
    if dialectSpellings.contains(w) || nonstandardSpellings.contains(w) { return .unattested }
    guard let e else { return .unattested }
    if e.count >= 10 && e.leadRatio >= 0.65 { return .clitic }   // mong ('mong), tis ('tis), em ('em); not possum 0.53
    if let r = contextReason(e, word: w) { return r }
    let inflection = e.dict != .lowercase && !w.contains("'") && regularInflection(w, isWord: { stemIsWord($0, table: t) })
    if isName(e, dispersion: t.dispersion(e), inflection: inflection) { return .name }
    return isAttested(w, e, table: t, inflection: inflection) ? nil : .unattested
  }

  /// A stem that `regularInflection` may build on: a lower-case word-list entry in real English use, and not taken for
  /// a name, a dialect spelling, or a foreign, abbreviated or hyphen-bound word. Real use: with the table's context
  /// columns, in plain lower-case use in at least 5 sampled books, and plain in at least half its uses or in plain
  /// lower-case use in at least 150 books (*delete* 5 books, *disallow* 17, *remand* 14: rarer than *deleted*,
  /// *disallowed*, *remanded*, but plain words; *fig* is 94% *Fig.*, but in 184 books as a fruit); without
  /// them, seen at least 10 times in at least 5 books. (Any word-list entry used to do: Webster's Second lists *ferri*
  /// and *gra*, which made *ferris* and *gras* look like plurals; *ferri* is a name here, and *gra* is plain in only
  /// 33% of its uses, mostly italic.)
  public static func stemIsWord(_ s: String, table t: WordFrequencyTable) -> Bool {
    guard let e = t.entry(s), e.dict == .lowercase, !dialectSpellings.contains(s) else { return false }
    let used = e.hasContext ? e.lowBooks >= 5 && (2 * e.plain >= e.count || e.lowBooks >= 150) : e.count >= 10 && e.books >= 5
    return used && contextReason(e) == nil && !isName(e, dispersion: t.dispersion(e))
  }

  /// Is the word shown to be a standard word (`HiddenReason.unattested` otherwise)?
  /// - never a regularised past of an irregular verb (*knowed*, *growed*, *throwed*);
  /// - a lower-case word-list entry: with the table's context columns, in plain English use at least 25 times in at
  ///   least 18 sampled books (*gnome* 25 / 20, *llama* 30 / 22); without them, seen at least 40 times in at least 20
  ///   books, 1% of them (the word list alone isn't enough: Webster's Second lists *retter*, *fretter*, *clootie*,
  ///   and dialect such as *rud*, *thowt*);
  /// - a word not in the word list as a lower-case word (Webster's Second lacks many plain words: *box*, *feet*,
  ///   *held*, *colour*, plurals):
  ///   - a regular inflection of a word-list word (`stemIsWord`), seen at least 40 times in at least 20 books
  ///     (*glowed*, *lanterns*, *brightness*, *miles*);
  ///   - never a dropped-g spelling: *-in* where the *-ing* form is the commoner (*goin*, *nothin*);
  ///   - otherwise in at least 70 sampled books (*goodbye*, *doth*, *don't*, *heard*), and capitalised in under 20% of
  ///     its mid-sentence uses (so not *co* 32%, *lang*, *tel*: abbreviations, foreign words, names), and, for a word
  ///     of 1–3 letters without an apostrophe, in at least a third of the sampled books (*has*, *box*; not *vo*,
  ///     *dat*, *op*, *jus*, *pre*).
  /// `inflection`: whether `w` is a regular inflection of a word-list word (worked out if nil).
  public static func isAttested(_ w: String, _ e: WordFrequencyTable.Entry, table t: WordFrequencyTable, inflection: Bool? = nil) -> Bool {
    if dialectPast(w) { return false }
    if e.dict == .lowercase { return e.hasContext ? e.plain >= 25 && e.plainBooks >= 18 : e.count >= 40 && e.books >= 20 }
    let apostrophe = w.contains("'")
    if inflection ?? (!apostrophe && regularInflection(w, isWord: { stemIsWord($0, table: t) })) {
      return e.books >= 20 && e.count >= 40
    }
    if droppedG(w, e, table: t) { return false }
    guard e.books >= 70 else { return false }
    if e.mid >= 3 && (e.nameRatio ?? 0) >= 0.2 { return false }
    if !apostrophe && w.utf8.count <= 3 && e.books * 3 < t.books { return false }
    return true
  }

  /// *goin*, *nothin*, *mornin*: a word ending *-in* whose *-ing* form the sample uses more.
  static func droppedG(_ w: String, _ e: WordFrequencyTable.Entry, table t: WordFrequencyTable) -> Bool {
    guard w.utf8.count >= 4, w.hasSuffix("in"), let g = t.entry(w + "g") else { return false }
    return g.count > e.count
  }

  /// Irregular verbs whose regularised past (*knowed*) is dialect, not standard English. Verbs whose -ed / -d form is
  /// also a standard word are left out (see: *seed*; ring: *ringed*; win: *wined*; sit: *sited*; tear: *teared*;
  /// sing: *singed*; leave: *leaved*).
  static let irregularVerbs = ["know", "grow", "throw", "draw", "blow", "come", "run", "give", "take", "catch", "hold", "eat",
                               "fight", "find", "sell", "tell", "think", "bring", "buy", "teach", "write", "ride",
                               "speak", "break", "choose", "fall", "fly", "freeze", "get", "hear", "hide", "keep",
                               "lose", "make", "meet", "say", "shake", "sleep", "stand", "steal", "strike", "swear",
                               "wear", "begin", "drink", "drive", "feel", "mean", "send", "spend", "build", "bite",
                               "dig", "swim", "shoot", "slide", "seek", "sweep", "weep", "go", "do", "fling",
                               "sting", "swing", "spring", "stink", "shrink", "forget", "forgive", "forsake", "arise"]
  static let dialectPasts: Set<String> = Set(irregularVerbs.flatMap { v in v.hasSuffix("e") ? [v + "d"] : [v + "ed"] })
  /// *knowed*, *comed*, *gived*: an irregular verb with a regular -ed.
  public static func dialectPast(_ w: String) -> Bool { dialectPasts.contains(w) }

  /// Is `w` a regular inflection or derivation of a word `isWord` accepts, one or two suffixes deep (*glowed*,
  /// *cried*, *stopping*, *larger*, *happily*, *brightness*, *players*)? Suffixes: -s -es -ies, -ed -d -ied, -ing,
  /// -er -est -ier -iest, -ly -ily -ally, -ness -less -ment -ful -ship -hood; with a dropped final e, a doubled final
  /// consonant, and y → i undone.
  public static func regularInflection(_ w: String, isWord: (String) -> Bool, depth: Int = 0) -> Bool {
    let cs = Array(w)
    let n = cs.count
    guard n >= 4 else { return false }
    func stem(_ drop: Int, _ add: String = "") -> String { String(cs[0..<(n - drop)]) + add }
    func doubled(_ drop: Int) -> String? {   // stopp|ed → stop
      let k = n - drop
      guard k >= 3, cs[k - 1] == cs[k - 2], !"aeiou".contains(cs[k - 1]) else { return nil }
      return String(cs[0..<(k - 1)])
    }
    var stems: [String] = []
    func suffix(_ s: String) -> Bool { w.hasSuffix(s) && n - s.count >= 2 }
    if suffix("ies") { stems.append(stem(3, "y")) }
    if suffix("es") { stems.append(stem(2)) }
    if suffix("s") && !w.hasSuffix("ss") { stems.append(stem(1)) }
    if suffix("ied") { stems.append(stem(3, "y")) }
    if suffix("ed") { stems += [stem(2), stem(1)] + [doubled(2)].compactMap { $0 } }
    if suffix("ing") {
      stems += [stem(3), stem(3, "e")] + [doubled(3)].compactMap { $0 }
      if w.hasSuffix("ying") { stems.append(stem(4, "ie")) }
    }
    if suffix("ier") { stems.append(stem(3, "y")) }
    if suffix("iest") { stems.append(stem(4, "y")) }
    if suffix("er") { stems += [stem(2), stem(1)] + [doubled(2)].compactMap { $0 } }
    if suffix("est") { stems += [stem(3), stem(2)] + [doubled(3)].compactMap { $0 } }
    if suffix("ily") { stems.append(stem(3, "y")) }
    if suffix("ally") { stems.append(stem(4)) }
    if suffix("ly") { stems.append(stem(2)) }
    for s in ["ness", "less", "ment", "ful", "ship", "hood"] where suffix(s) {
      stems.append(stem(s.count))
      if cs[n - s.count - 1] == "i" { stems.append(stem(s.count + 1, "y")) }
    }
    for s in stems where s.count >= 2 {
      if isWord(s) { return true }
      if depth == 0 && regularInflection(s, isWord: isWord, depth: 1) { return true }
    }
    return false
  }

  /// Words that are only the name of a letter (*el*, *ess*, *zee*, Greek *nu*, *rho*, *psi*) or a sol-fa note (*re*,
  /// *mi*, *fa*, *la*, *ti*): hidden like single letters. (*do*, *so* and *sol* the sun aren't only notes; *sol* is
  /// left to the table. Greek letters with an English use stay: *alpha*, *beta*, *gamma*, *delta*, *pi*, *sigma*,
  /// *lambda*, *omega*.)
  public static let letterNameWords: Set<String> = ["el", "em", "en", "ess", "es", "ar", "ef", "eff", "dee", "vee", "zee",
                                                    "zed", "aitch", "wye", "cee", "re", "mi", "fa", "la", "ti",
                                                    "nu", "xi", "mu", "rho", "tau", "psi", "phi", "chi", "eta", "zeta",
                                                    "theta", "iota", "kappa", "omicron", "upsilon", "epsilon"]

  /// A Roman numeral of 2–4 letters (*ii*, *vi*, *xv*, *lxx*): Gutenberg's chapter and volume numbers. *mix* (1009)
  /// is a word.
  public static func romanNumeral(_ w: String) -> Bool {
    guard w.count >= 2 && w.count <= 4, w != "mix" else { return false }
    let values: [Character: Int] = ["i": 1, "v": 5, "x": 10, "l": 50, "c": 100, "d": 500, "m": 1000]
    let ds = w.compactMap { values[$0] }
    guard ds.count == w.count else { return false }
    // Value it, then check that writing the value back gives the same letters (rejects "iiii", "il", "vx").
    var total = 0
    for k in ds.indices { total += k + 1 < ds.count && ds[k] < ds[k + 1] ? -ds[k] : ds[k] }
    guard total > 0 && total < 4000 else { return false }
    let table: [(Int, String)] = [(1000, "m"), (900, "cm"), (500, "d"), (400, "cd"), (100, "c"), (90, "xc"), (50, "l"),
                                  (40, "xl"), (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i")]
    var rest = total, out = ""
    for (v, s) in table { while rest >= v { out += s; rest -= v } }
    return out == w
  }
  /// Non-English function words that English books quote in names and phrases (*de*, *du*, *le*, *mon*, *del*).
  /// Only words that aren't also English words (so not *la* the note, *lo*, *son*, *die*, *van*, *per*, *con*).
  public static let foreignWords: Set<String> = ["de", "du", "des", "le", "les", "mon", "mes", "et", "une", "je", "nous",
                                                 "vous", "qui", "que", "il", "ils", "elle", "del", "los", "las", "und",
                                                 "der", "das", "ein", "eine", "ich", "von", "da", "di", "della", "dei",
                                                 "au", "aux", "sur", "avec", "est", "ne", "ce", "cet",
                                                 "dans", "zu", "mit", "nicht", "ist", "ou", "sont", "roi", "rois"]

  /// A French elided form: *d'* (not *d'you*, *d'ye*), *l'*, *j'*, *qu'* before more letters (*d'or*, *l'homme*,
  /// *qu'il*). English elisions (*o'er*, *e'en*, *c'mon*, *s'pose*) aren't these.
  static func frenchElision(_ w: UnsafeBufferPointer<UInt8>) -> Bool {
    let n = w.count
    guard n >= 3 else { return false }
    if w[1] == 39 && n > 2 {
      if w[0] == 108 || w[0] == 106 { return true }                   // l', j'
      if w[0] == 100 { return w[2] != 121 }                           // d' (not d'y…)
    }
    return n > 3 && w[0] == 113 && w[1] == 117 && w[2] == 39          // qu'
  }

  /// The reason a dictionary entry is junk from its spelling and pronunciations alone, or nil.
  public static func junkReason(_ word: String, pronunciations: [Pronunciation]) -> HiddenReason? {
    let w = Array(word.utf8)
    let letters = w.withUnsafeBufferPointer(spellableLetters)
    let allSpelled = !pronunciations.isEmpty && pronunciations.allSatisfy { p in
      letters.map { l in p.codes.withUnsafeBufferPointer { spelledOut(l, $0) } } ?? false
    }
    return w.withUnsafeBufferPointer {
      spellingReason($0, anyVowel: pronunciations.contains(where: \.hasVowel), allSpelled: allSpelled)
    }
  }

  static func spellingReason(_ w: UnsafeBufferPointer<UInt8>, anyVowel: Bool, allSpelled: Bool) -> HiddenReason? {
    let n = w.count
    if n >= 3 && n <= 12 && offensiveWords.contains(String(decoding: w, as: UTF8.self)) { return .offensive }
    if !anyVowel { return .noVowel }
    guard let first = w.first else { return .abbreviation }
    if first == 39 { return .clitic }                                   // 'bout, 'em
    if n >= 2 && w[n - 1] == 39 && w[n - 2] == 115 { return .possessive } // dogs'
    if n >= 3 && w[n - 2] == 39 && w[n - 1] == 115 {                    // bright's (not it's, that's, let's)
      let stem = String(decoding: UnsafeBufferPointer(rebasing: w[0..<(n - 2)]), as: UTF8.self)
      if !contractionStems.contains(stem) { return .possessive }
    }
    if frenchElision(w) { return .foreign }                             // d'or, l'homme
    var vowelLetter = false
    for c in w {
      if c == 46 || (c >= 48 && c <= 57) { return .abbreviation }       // a.m., 3d
      if c == 97 || c == 101 || c == 105 || c == 111 || c == 117 || c == 121 { vowelLetter = true }
    }
    if n == 1 { return first == 105 ? nil : .letter }                   // c, o (not I)
    if !vowelLetter { return .abbreviation }                            // dr, mr, mrs, st, tv, nbc
    if n <= 7 {
      let s = String(decoding: w, as: UTF8.self)
      if letterNameWords.contains(s) { return .letter }                 // el, ess, zee, re, mi, nu, rho
      if foreignWords.contains(s) { return .foreign }                   // de, du, le, mon
      if romanNumeral(s) { return .abbreviation }                       // ii, vi, xv
      if suffixFragments.contains(s) { return .fragment }               // ing, ly
    }
    if allSpelled { return .abbreviation }                              // fbi EH F B IY AY
    return nil
  }

  /// The letters of a word that could be an initialism: 2–6 ASCII letters, nothing else.
  static func spellableLetters(_ w: UnsafeBufferPointer<UInt8>) -> [UInt8]? {
    guard w.count >= 2 && w.count <= 6, w.allSatisfy({ $0 >= 97 && $0 <= 122 }) else { return nil }
    return Array(w)
  }

  /// Letter names as base-phone indexes (*w* and *z* have two).
  static let letterNames: [[[UInt8]]] = {
    func ph(_ s: String) -> [UInt8] { s.split(separator: " ").map { UInt8(Phone.bases.firstIndex(of: String($0))!) } }
    let names: [String: [String]] = [
      "a": ["EY"], "b": ["B IY"], "c": ["S IY"], "d": ["D IY"], "e": ["IY"], "f": ["EH F"], "g": ["JH IY"], "h": ["EY CH"],
      "i": ["AY"], "j": ["JH EY"], "k": ["K EY"], "l": ["EH L"], "m": ["EH M"], "n": ["EH N"], "o": ["OW"], "p": ["P IY"],
      "q": ["K Y UW"], "r": ["AA R"], "s": ["EH S"], "t": ["T IY"], "u": ["Y UW"], "v": ["V IY"],
      "w": ["D AH B AH L Y UW", "D AH B AH Y UW"], "x": ["EH K S"], "y": ["W AY"], "z": ["Z IY", "Z EH D"],
    ]
    return (97...122).map { c in names[String(UnicodeScalar(UInt8(c)))]!.map(ph) }
  }()

  /// Is this pronunciation the word's letters spelled out, one letter name after another (*fbi* EH F B IY AY,
  /// *us(2)* Y UW EH S)? Base phones, stress ignored.
  static func spelledOut(_ letters: [UInt8], _ p: UnsafeBufferPointer<UInt8>) -> Bool {
    func go(_ li: Int, _ pi: Int) -> Bool {
      if li == letters.count { return pi == p.count }
      for name in letterNames[Int(letters[li] - 97)] where pi + name.count <= p.count {
        var ok = true
        for k in 0..<name.count where p[pi + k] >> 2 != name[k] { ok = false; break }
        if ok && go(li + 1, pi + name.count) { return true }
      }
      return false
    }
    return go(0, 0)
  }

  /// Is pronunciation `p` a reduced form of an earlier-listed pronunciation `q` of the same word: the same base
  /// phones up to and including the last vowel, at the same place, and what follows that vowel a proper subsequence
  /// of `q`'s (*don't(2)* D OW1 N of *don't* D OW1 N T; *hands(2)* H AE1 N Z; *contrasts(3)*)? Such a casual
  /// variant drops final consonants, and rhymes through it are false (*don't* / *alone*). Where the shorter form is
  /// listed first (*calm* K AA1 M, *calm(2)* K AA1 L M) neither counts as reduced.
  static func reduces(_ p: UnsafeBufferPointer<UInt8>, _ q: UnsafeBufferPointer<UInt8>) -> Bool {
    guard p.count < q.count else { return false }
    var lv = -1
    for k in p.indices where p[k] & 3 != 3 { lv = k }
    guard lv >= 0 else { return false }
    var lq = -1
    for k in q.indices where q[k] & 3 != 3 { lq = k }
    guard lq == lv else { return false }
    for k in 0...lv where p[k] >> 2 != q[k] >> 2 { return false }
    // p's coda a subsequence of q's (shorter, so proper).
    var j = lv + 1
    for k in (lv + 1)..<p.count {
      while j < q.count && q[j] >> 2 != p[k] >> 2 { j += 1 }
      if j == q.count { return false }
      j += 1
    }
    return true
  }

  /// For each pronunciation of a word, in CMUdict's order: is it a reduced form of an earlier one (`reduces`)?
  public static func reducedVariants(_ prons: [Pronunciation]) -> [Bool] {
    prons.indices.map { k in
      prons[k].codes.withUnsafeBufferPointer { p in
        (0..<k).contains { j in prons[j].codes.withUnsafeBufferPointer { reduces(p, $0) } }
      }
    }
  }

  /// Two pronunciations as the panel classes them (`Rhyme.classifyForPanel`, with the standard `NearCosts`, on
  /// `Rhyme.panelPhones`): from the main stress, with the AA/AO cloth bridge and the R bridge; `weak` when only the
  /// research/21 tails match. `codaDistance` is `Rhyme.nearDistance` for near and `Rhyme.vowelSteps` for slant (0
  /// otherwise). Compound and 1-0-2 words aren't told apart here (no spelling): only the panel does that.
  public static func panelClass(_ a: Pronunciation, _ b: Pronunciation) -> (RhymeClass, codaDistance: Double, weak: Bool, bridged: Bool) {
    let x = Rhyme.panelPhones(a.codes), y = Rhyme.panelPhones(b.codes)
    return x.withUnsafeBufferPointer { pa in y.withUnsafeBufferPointer { pb in Rhyme.classifyForPanel(pa, pb) } }
  }

  /// Near tiers by coda distance (`Rhyme.nearDistance`), for display only (the order is the score's): 1 up to 0.5
  /// (one phone changed in voicing or manner, *night* / *ride* 0.25, *night* / *nice*; a consonant slipped in beside
  /// its twin, *summer* / *number* 0.35; a kept coda plus one consonant, *star* / *part*, *fire* / *tired*; a reduced
  /// vowel, *paris* / *terrace*), 2 up to 0.75 (a changed place, *time* / *mine* 0.6), 3 up to 1.25 (an open syllable
  /// against a closed one, *day* / *made*), 4 up to 2, 5 beyond.
  public static func codaTier(_ d: Double) -> Int {
    d <= 0.5 + 1e-9 ? 1 : d <= 0.75 + 1e-9 ? 2 : d <= 1.25 + 1e-9 ? 3 : d <= 2 + 1e-9 ? 4 : 5
  }

  /// How a word is shown: *I* and its contractions (*I'm*, *I'd*), and the proper words (months, days, languages,
  /// nationalities, holidays, religions) capitalised. An ambiguous proper word (*may*, *march*: `ambiguousProperWords`)
  /// is capitalised only with a name ratio of at least 0.6 from the table, and *polish* only when the pronunciation
  /// that matched is *Polish* P OW1 L IH0 SH.
  public static func display(_ w: String, nameRatio: Double? = nil, pronunciation: Pronunciation? = nil) -> String {
    if w == "i" { return "I" }
    if w.hasPrefix("i'") { return "I" + w.dropFirst() }
    guard properWords.contains(w) else { return w }
    let capital = w.prefix(1).uppercased() + w.dropFirst()
    if w == "polish" {
      guard let p = pronunciation, let ow = Phone.bases.firstIndex(of: "OW"), p.codes.count > 1 else { return w }
      return Int(p.codes[1] >> 2) == ow ? capital : w
    }
    if ambiguousProperWords.contains(w) { return (nameRatio ?? 0) >= 0.6 ? capital : w }
    return capital
  }

  // MARK: The panel

  public func panel(for raw: String, options: RhymePanelOptions = .standard) -> RhymePanel {
    let p = prepare()
    let d = dictionary
    let ranked = p.table != nil
    let unrankedNote = ranked ? "" : "Unranked (\(p.tableError ?? "no common-word table")): closest syllable count first, then the closest sound, then A–Z; names aren't hidden."
    guard let hit = d.resolve(raw) else {
      let w = PronouncingDictionary.normalize(raw)
      return RhymePanel(query: raw, word: w, state: .unknown, pronunciations: [], usedVariants: [], groups: [], ranked: ranked,
                        note: "\(w.isEmpty ? raw : w) isn't in CMUdict, so its rhymes aren't guessed.")
    }
    let all = hit.pronunciations
    guard all.contains(where: \.hasVowel) else {
      return RhymePanel(query: raw, word: hit.word, state: .noVowel, pronunciations: all, usedVariants: [], groups: [], ranked: ranked,
                        note: "\(hit.word) has no vowel sound in CMUdict (\(all.map(\.description).joined(separator: " | "))), so it has no syllable and no rhyme tail.")
    }
    // The query's forms: those with a stressed vowel that aren't spelled out or reduced; failing that, those with a
    // stressed vowel that aren't spelled out; failing that, every form with a vowel. Forms the panel compares the same
    // (`Rhyme.panelPhones`: *fire* F AY1 ER0 and *fire(2)* F AY1 R) count once.
    let qLetters = Array(hit.word.utf8).withUnsafeBufferPointer(RhymePanelModel.spellableLetters)
    let reducedQ = RhymePanelModel.reducedVariants(all)
    var used = all.indices.filter { k in
      all[k].hasStressedVowel && !(qLetters.map { l in all[k].codes.withUnsafeBufferPointer { RhymePanelModel.spelledOut(l, $0) } } ?? false)
    }
    if used.contains(where: { !reducedQ[$0] }) { used = used.filter { !reducedQ[$0] } }
    if used.isEmpty { used = all.indices.filter { all[$0].hasVowel } }
    var seenForms: [[UInt8]] = []
    used = used.filter { k in
      let n = Rhyme.panelPhones(all[k].codes)
      if seenForms.contains(n) { return false }
      seenForms.append(n)
      return true
    }
    let qs = used.map { Rhyme.panelPhones(all[$0].codes) }
    let qSyl = used.map { all[$0].syllableCount }
    let qTail = qs.map { q in q.withUnsafeBufferPointer { Rhyme.tailStart($0) ?? 0 } }
    let qMain = qs.map { q in q.withUnsafeBufferPointer { Rhyme.mainTailStart($0) } }
    // What each query form's stress-2 rhyme tail is, from its spelling (`secondaryKind`).
    let qBytes = Array(hit.word.utf8)
    let qSecondary: [SecondaryCode] = qs.indices.map { k in
      guard let m = qMain[k] else { return .none }
      return qBytes.withUnsafeBufferPointer { w in qs[k].withUnsafeBufferPointer { secondaryKind(w, $0, tail: qTail[k], main: m, p).code } }
    }
    let qReal = qSecondary.map { $0 == .compound || $0 == .pattern }
    // The query forms in one array, so the main loop takes their buffers once.
    var qStart = [0]
    for q in qs { qStart.append(qStart.last! + q.count) }
    let qFlat = qs.flatMap { $0 }
    let lexicon = EnglishLexicon.shared
    let st = settings
    let kN = st.nearWeight, kS = st.slantWeight
    // A two-sound query (`twoSoundWords`: *wind*, *read*, *again*) shows each pronunciation's rhymes in turn; any other
    // query's other forms rank `variantPenalty` lower (*walk(2)*: *rock* for *walk*).
    let twoSound = p.twoSound[hit.index] && qs.count > 1
    let queryVariantPenalty = twoSound ? 0 : st.variantPenalty

    struct Match {
      let c: RhymeClass; let dist: Double; let pron: Int; let qv: Int; let weak: Bool; let sec: SecondaryStress?
      let bridged: Bool
      /// Through another of this word's pronunciations, with a different main vowel (`variantPenalty`, or
      /// `twoSoundPenalty` for a two-sound word); 0 otherwise.
      let cvar: Double
      var final: Bool { sec == .final }
      /// Weak, variant and distance penalties (`RhymePanelSettings`), to choose between pairs.
      let penalty: Double
    }
    /// Not through CMUdict's 2 on a final syllable (tier 1); then the closer class (research/21: the closest class
    /// over every pair of pronunciations); then through the query's first form; then the smaller penalty.
    func better(_ r: Match, than b: Match?) -> Bool {
      guard let b else { return true }
      if r.final != b.final { return !r.final }
      if r.c != b.c { return r.c.closeness < b.c.closeness }
      if (r.qv == 0) != (b.qv == 0) { return r.qv == 0 }
      return r.penalty < b.penalty
    }
    struct Hit {
      let i: Int32; let pron: Int32; let qv: Int8; let cls: RhymeClass; let dist: Double; var reason: UInt8
      let weak: Bool; let sec: SecondaryStress?; let bridged: Bool; let variant: Bool; let cvar: Double
      var tier: UInt8 = 0; var score: Double = 0; var inflected = false; var fn = false; var rare = false
      var prefixed = false
      /// A two-sound query: the place among the shown entries of its own tier matched through the same query form.
      var senseRank: Int32 = 0
    }
    var hits: [[Hit]] = [[], [], [], []]   // RhymeGroupKind.allCases order
    func kindIndex(_ c: RhymeClass) -> Int? {
      switch c { case .perfect: 0; case .near: 1; case .slant: 2; case .identical: 3; default: nil }
    }
    p.phones.withUnsafeBufferPointer { pb in
      qFlat.withUnsafeBufferPointer { qb in
        for i in 0..<d.wordCount where i != hit.index {
          var best: Match?
          var fallback: Match?   // through a pronunciation with no stressed vowel, or a spelled-out one
          var firstUsable = -1, firstVowel: UInt8 = 255
          for pr in d.pronFirst[i]..<d.pronFirst[i + 1] {
            if p.reduced[pr] { continue }
            let ct = Int(p.tail[pr])
            if ct < 0 { continue }
            let cm: Int? = p.mainTail[pr] >= 0 ? Int(p.mainTail[pr]) : nil
            let cSec = SecondaryCode(rawValue: p.secondary[pr]) ?? .none
            let cReal = cSec == .compound || cSec == .pattern
            let cand = UnsafeBufferPointer(rebasing: pb[d.phoneStart[pr]..<d.phoneStart[pr + 1]])
            let vowel = cand[cm ?? ct] >> 2
            if firstUsable < 0 && p.usable[pr] { firstUsable = pr; firstVowel = vowel }
            let cvar = pr == firstUsable || firstUsable < 0 || RhymePanelModel.sameMainVowel(vowel, firstVowel) ? 0
              : (p.twoSound[i] ? st.twoSoundPenalty : st.variantPenalty)
            for qv in 0..<qs.count {
              let q = UnsafeBufferPointer(rebasing: qb[qStart[qv]..<qStart[qv + 1]])
              let r = Rhyme.classifyForPanel(q, qTail[qv], qMain[qv], cand, ct, cm, realA: qReal[qv], realB: cReal, costs: st.near)
              if r.0 == .none { continue }
              var sec: SecondaryStress?
              if r.weak {
                let real = (qMain[qv] == nil || qReal[qv]) && (cm == nil || cReal)
                if real {
                  sec = qSecondary[qv] == .pattern || cSec == .pattern ? .pattern : .compound
                } else {
                  // Weak and not real: through the same vowel twice when the main-stress tails had a class
                  // (`Rhyme.classifyForPanel` allows that only then) and the 2 is a full vowel (`strongSecondary`:
                  // *twilight* / *night*; not *synonym* / *swim*, IH2 M, a suffix: review finding 7), else through
                  // a final 2.
                  let main = Rhyme.panelTails(q, qMain[qv] ?? qTail[qv], cand, cm ?? ct, costs: st.near).0
                  let full = (cm == nil || RhymePanelModel.strongSecondary(cand, ct))
                    && (qMain[qv] == nil || RhymePanelModel.strongSecondary(q, qTail[qv]))
                  sec = main == .none || !full ? .final : .sameVowel
                }
              }
              let pen = (sec.map(st.weakPenalty) ?? 0) + cvar + (qv == 0 ? 0 : queryVariantPenalty)
                + (r.0 == .near ? kN * r.codaDistance : r.0 == .slant ? kS * r.codaDistance : 0)
              let m = Match(c: r.0, dist: r.codaDistance, pron: pr, qv: qv, weak: r.weak, sec: sec, bridged: r.bridged, cvar: cvar, penalty: pen)
              if p.usable[pr] { if better(m, than: best) { best = m } }
              else if better(m, than: fallback) { fallback = m }
            }
          }
          var reason = p.junk[i]
          var chosen = best
          if chosen == nil, let w = fallback {
            chosen = w
            if reason == 0 { reason = (p.spelled[w.pron] ? HiddenReason.abbreviation : .unstressed).code }
          }
          guard let c = chosen, let k = kindIndex(c.c) else { continue }
          if reason == 0 && ranked {
            reason = p.tableReason[i]
          }
          // A variant match: not through the query's first form and this word's first usable pronunciation.
          let variant = !(c.qv == 0 && c.pron == firstUsable)
          hits[k].append(Hit(i: Int32(i), pron: Int32(c.pron), qv: Int8(c.qv), cls: c.c, dist: c.dist, reason: reason,
                             weak: c.weak, sec: c.sec, bridged: c.bridged, variant: variant, cvar: c.cvar))
        }
      }
    }

    // The query's own forms (`HiddenReason.ownForm`): the same irregular family (`irregularForms`: *men* for *man*,
    // *sang* and *sung* for *sing*, *bent* for *bend*), or a regular inflection either way (*remembered*, *peoples*),
    // unless Apple's lexicon gives the two different lemmas (*cared* is *care*, not *car*). Only words whose spelling
    // starts like the query's are looked at, and the lexicon only for those the rules accept, so the check costs
    // little (review findings 6 and 11: the research/26 attempt asked the lexicon about every word sharing the
    // query's first two letters, and missed irregular forms).
    let qBase = p.lemmaBase[hit.index]
    let qBaseWord = d.word(at: Int(qBase))
    func ownForm(_ i: Int) -> Bool {
      if p.lemmaBase[i] == qBase { return true }
      let ws = d.wordStart[i], n = d.wordStart[i + 1] - ws, qn = qBytes.count
      var cp = 0
      while cp < n && cp < qn && d.wordBytes[ws + cp] == qBytes[cp] { cp += 1 }
      guard cp >= 1 && cp >= min(n, qn) - 3 && abs(n - qn) <= 7 else { return false }
      let w = d.word(at: i)
      let wBaseWord = p.lemmaBase[i] == Int32(i) ? w : d.word(at: Int(p.lemmaBase[i]))
      guard RhymePanelModel.regularInflection(w, isWord: { $0 == hit.word || $0 == qBaseWord })
              || RhymePanelModel.regularInflection(hit.word, isWord: { $0 == w || $0 == wBaseWord }) else { return false }
      if let lw = lexicon.lemma(w)?.lowercased(), let lq = lexicon.lemma(hit.word)?.lowercased(),
         lw != lq && lw != hit.word && lq != w && lw != qBaseWord { return false }
      return true
    }
    // The query word itself with something in front: the candidate spelled as the query with letters before it, and
    // the pronunciation that matched one of the query's forms with phones and a vowel before it. 1 a compound, the
    // part in front a word of two or more letters (not junk, a name or foreign) and either the query's main stress gone
    // (*farmhouse* … AW2 S, *lifetime*, *midnight*, *townspeople*) or the part in front stressed (*boathouse* B OW1 T
    // HH AW1 S, *archangel* AA2 R K EY1 …, *overshadow*, *quicksilver*); 2 a prefixed form, the query keeping its
    // stress after an unstressed or bound prefix (*unhappy*, *endanger*, *rediscover*; *today*, *delight*, *below*);
    // 0 neither, the query's letters only an ending (*colouring* for *ring*, *holiday* for *day*).
    func queryInside(_ h: Hit) -> Int {
      let i = Int(h.i)
      let ws = d.wordStart[i], n = d.wordStart[i + 1] - ws, qn = qBytes.count
      guard n > qn else { return 0 }
      for k in 0..<qn where d.wordBytes[ws + n - qn + k] != qBytes[k] { return 0 }
      let pr = Int(h.pron), cs = d.phoneStart[pr], cl = d.phoneStart[pr + 1] - cs
      func frontIsWord() -> Bool {
        // A hyphen between the two counts as nothing (*all-time*, *part-time* for *time*).
        let end = ws + n - qn - (d.wordBytes[ws + n - qn - 1] == 45 ? 1 : 0)
        guard end - ws >= 2 else { return false }
        let pi = d.wordBytes.withUnsafeBufferPointer { d.index(ofBytes: UnsafeBufferPointer(rebasing: $0[ws..<end])) }
        guard let pi else { return false }
        return p.junk[pi] == 0 && (p.tableReason[pi] == 0 || p.tableReason[pi] == HiddenReason.unattested.code)   // as `secondaryKind`
      }
      // Any of the query's forms (*misremember* M IH0 S R IY0 M … ends in *remember(2)* R IY0 M …, though it
      // matched through *remember* R IH0 M …).
      formLoop: for q in qs {
        let off = cl - q.count
        guard off >= 1 else { continue }
        var vowelBefore = false, stressedBefore = false
        for k in 0..<off where p.phones[cs + k] & 3 != 3 {
          vowelBefore = true
          if p.phones[cs + k] & 3 != 0 { stressedBefore = true }
        }
        guard vowelBefore else { continue }
        for k in 0..<q.count where p.phones[cs + off + k] >> 2 != q[k] >> 2 { continue formLoop }
        let demoted = q.firstIndex(where: { $0 & 3 == 1 }).map { p.phones[cs + off + $0] & 3 != 1 } ?? true
        if demoted { return frontIsWord() ? 1 : 0 }
        return stressedBefore && frontIsWord() ? 1 : 2
      }
      return 0
    }
    // A near word that sounds like a perfect rhyme plus -s, -z, -t, -d, -es, -ed (bases), spelled with a final s or
    // d, whose regular stem is in CMUdict and a perfect rhyme of the query (*times* for *mine*); not a word Apple's
    // lexicon takes for its own lemma (*tired* for *fire*: an adjective). The lexicon is asked only once the rest holds.
    let suffixes: Set<[UInt8]> = Set([["S"], ["Z"], ["T"], ["D"], ["AH", "Z"], ["IH", "Z"], ["AH", "D"], ["IH", "D"]].map {
      $0.map { UInt8(Phone.bases.firstIndex(of: $0)!) }
    })
    func inflectionOfPerfect(_ h: Hit) -> Bool {
      let i = Int(h.i), pr = Int(h.pron), qv = Int(h.qv)
      let q = qs[qv]
      let qStart = h.weak ? qTail[qv] : (qMain[qv] ?? qTail[qv])
      let ct = Int(p.tail[pr]), cm = Int(p.mainTail[pr])
      let cStart = h.weak || cm < 0 ? ct : cm
      let c0 = d.phoneStart[pr] + cStart, cl = d.phoneStart[pr + 1] - c0
      let ql = q.count - qStart
      guard cl > ql && cl - ql <= 2 else { return false }
      for k in 0..<ql where p.phones[c0 + k] >> 2 != q[qStart + k] >> 2 { return false }
      guard suffixes.contains((ql..<cl).map { p.phones[c0 + $0] >> 2 }) else { return false }
      let ws = d.wordStart[i], we = d.wordStart[i + 1]
      guard we - ws >= 3 else { return false }
      for k in ws..<we where d.wordBytes[k] < 97 || d.wordBytes[k] > 122 { return false }
      let last = d.wordBytes[we - 1]
      guard last == 115 || last == 100 else { return false }
      let w = d.word(at: i)
      let cs = Array(w), n = cs.count
      func cut(_ k: Int, _ add: String = "") -> String { String(cs[0..<(n - k)]) + add }
      var stems: [String] = []
      if w.hasSuffix("ies") || w.hasSuffix("ied") { stems.append(cut(3, "y")) }
      if w.hasSuffix("es") || w.hasSuffix("ed") { stems.append(cut(2)) }
      stems.append(cut(1))
      if n >= 5 && w.hasSuffix("ed") && cs[n - 3] == cs[n - 4] { stems.append(cut(3)) }
      var found = false
      stemLoop: for s in stems where s != hit.word {
        guard let si = d.index(ofKey: s) else { continue }
        for sp in d.pronFirst[si]..<d.pronFirst[si + 1] where p.usable[sp] && p.tail[sp] >= 0 {
          let sm: Int? = p.mainTail[sp] >= 0 ? Int(p.mainTail[sp]) : nil
          let cls = p.phones[d.phoneStart[sp]..<d.phoneStart[sp + 1]].withUnsafeBufferPointer { sb in
            q.withUnsafeBufferPointer { Rhyme.classifyForPanel($0, qTail[qv], qMain[qv], sb, Int(p.tail[sp]), sm, costs: st.near).0 }
          }
          if cls == .perfect || cls == .identical { found = true; break stemLoop }
        }
      }
      guard found else { return false }
      if let l = lexicon.lemma(w), l == w { return false }
      return true
    }

    let unattested = HiddenReason.unattested.code, ownCode = HiddenReason.ownForm.code, distantCode = HiddenReason.distant.code
    let insideCode = HiddenReason.containsQuery.code
    let standardCaps = RhymePanelOptions.standard.caps
    for (k, kind) in RhymeGroupKind.allCases.enumerated() {
      for j in hits[k].indices {
        var h = hits[k][j]
        let i = Int(h.i)
        let rareCandidate = h.reason == unattested && p.rareOnly[i]
        if h.reason == 0 || rareCandidate {
          let inside = queryInside(h)
          if kind == .near && h.dist > st.distantNear + 1e-9 { h.reason = distantCode }
          else if ownForm(i) { h.reason = ownCode }
          else if inside == 1 { h.reason = insideCode }
          else {
            if inside == 2 && qSyl[0] >= 2 { h.prefixed = true }
            // A compound of two shown words, too rare to be attested but known to the lexicon, is shown in its place
            // in the perfect group.
            if rareCandidate && kind == .perfect && p.compoundOfShown[i] && lexicon.knowsAsWritten(d.word(at: i)) { h.reason = 0 }
          }
        }
        var s = ranked ? min(st.commonnessCap, Double(p.level[i])) : 0
        if kind == .near || kind == .slant {
          s -= st.syllablePenalty * Double(min(2, abs(Int(p.syllables[Int(h.pron)]) - qSyl[Int(h.qv)])))
        }
        if kind == .near { s -= kN * h.dist }
        if kind == .slant { s -= kS * h.dist }
        if let sec = h.sec {
          s -= st.weakPenalty(sec)
          if ranked && kind == .perfect && (sec == .compound || sec == .pattern) { s += st.secondaryBonus }
        }
        s -= h.cvar
        if h.qv != 0 { s -= queryVariantPenalty }
        if kind == .near || kind == .slant, RhymePanelModel.functionWords.contains(d.word(at: i)) {
          h.fn = true; s -= st.functionPenalty
        }
        if kind == .near && h.reason == 0 && inflectionOfPerfect(h) { h.inflected = true; s -= st.inflectionPenalty }
        if ranked && p.doubtful[i] { s -= st.doubtfulPenalty }
        h.score = s
        h.tier = h.prefixed ? 3 : (h.sec == .final ? 1 : 0)
        hits[k][j] = h
      }
      // Rare words, when the group has room under the standard cap.
      let shownCount = hits[k].reduce(0) { $0 + ($1.reason == 0 ? 1 : 0) }
      if ranked && shownCount < (standardCaps[kind] ?? Int.max) {
        for j in hits[k].indices where hits[k][j].reason == unattested && p.rareOnly[Int(hits[k][j].i)] {
          if lexicon.knowsAsWritten(d.word(at: Int(hits[k][j].i))) {
            hits[k][j].reason = 0; hits[k][j].rare = true; hits[k][j].tier = hits[k][j].prefixed ? 3 : 2
          }
        }
      }
    }

    // Ranking: tier; for a two-sound query, the place within its own form's list; then score (higher first),
    // syllable closeness, usage, A–Z. Without the table (every score's commonness 0): tier, syllable closeness first,
    // then the score (the closest sound), then A–Z, as the unranked note says (review finding 10).
    func wordLess(_ a: Int, _ b: Int) -> Bool {
      d.wordBytes[d.wordStart[a]..<d.wordStart[a + 1]].lexicographicallyPrecedes(d.wordBytes[d.wordStart[b]..<d.wordStart[b + 1]])
    }
    func sylGap(_ h: Hit) -> Int { abs(Int(p.syllables[Int(h.pron)]) - qSyl[Int(h.qv)]) }
    func less(_ a: Hit, _ b: Hit) -> Bool {
      if a.tier != b.tier { return a.tier < b.tier }
      if a.senseRank != b.senseRank { return a.senseRank < b.senseRank }
      if twoSound && a.qv != b.qv { return a.qv < b.qv }
      if !ranked { let ga = sylGap(a), gb = sylGap(b); if ga != gb { return ga < gb } }
      if abs(a.score - b.score) > 1e-9 { return a.score > b.score }
      let ga = sylGap(a), gb = sylGap(b); if ga != gb { return ga < gb }
      if ranked { let ua = p.usage[Int(a.i)], ub = p.usage[Int(b.i)]; if ua != ub { return ua > ub } }
      return wordLess(Int(a.i), Int(b.i))
    }
    if twoSound {
      // Each form's shown entries ranked on their own, tier by tier; the lists then alternate (*wind*: *find*,
      // *grinned*, *mind*, *pinned* …).
      for k in hits.indices {
        var buckets: [Int: [Int]] = [:]
        for j in hits[k].indices where hits[k][j].reason == 0 {
          buckets[Int(hits[k][j].tier) * 64 + Int(hits[k][j].qv), default: []].append(j)
        }
        for (_, idx) in buckets {
          for (r, j) in idx.sorted(by: { less(hits[k][$0], hits[k][$1]) }).enumerated() { hits[k][j].senseRank = Int32(r) }
        }
      }
    }
    func entry(_ h: Hit, _ kind: RhymeGroupKind) -> RhymeEntry {
      let i = Int(h.i), pr = Int(h.pron)
      let w = d.word(at: i)
      let pron = Pronunciation(valid: Array(d.phoneBytes[d.phoneStart[pr]..<d.phoneStart[pr + 1]]))
      let qv = Int(h.qv)
      let q = all[used[qv]]
      // The tails compared: from the main stress, or the research/21 tails for a weak entry (shown as CMUdict
      // writes them; the panel compared them after `Rhyme.panelPhones`, which keeps every index).
      let ct = Int(p.tail[pr]), cm = Int(p.mainTail[pr])
      let start = h.weak || cm < 0 ? ct : cm
      let qStart = h.weak ? qTail[qv] : (qMain[qv] ?? qTail[qv])
      let ratio = p.nameRatio[i]
      return RhymeEntry(word: RhymePanelModel.display(w, nameRatio: ratio >= 0 ? Double(ratio) : nil, pronunciation: pron),
                        dictionaryWord: w, group: kind, syllables: Int(p.syllables[pr]),
                        pronunciation: pron, tail: pron.codes[max(0, start)...].map(Phone.init(valid:)),
                        queryVariant: used[qv], queryTail: q.codes[qStart...].map(Phone.init(valid:)),
                        count: ranked ? Int(max(0, p.count[i])) : nil, usage: ranked ? Double(p.usage[i]) : nil,
                        band: ranked ? Int(p.band[i]) : nil,
                        codaDistance: kind == .near ? h.dist : nil, codaTier: kind == .near ? RhymePanelModel.codaTier(h.dist) : nil,
                        weak: h.weak, bridged: h.bridged, hidden: HiddenReason(code: h.reason),
                        score: h.score, tier: Int(h.tier), variant: h.variant, prefixed: h.prefixed, variantIndex: pr - d.pronFirst[i],
                        secondary: h.sec, inflected: h.inflected, functionWord: h.fn, rare: h.rare,
                        vowelSteps: kind == .slant ? Int(h.dist) : nil)
    }
    var groups: [RhymeGroup] = []
    for (k, kind) in RhymeGroupKind.allCases.enumerated() {
      let shown = hits[k].filter { $0.reason == 0 }
      var hidden: [HiddenReason: Int] = [:]
      for h in hits[k] where h.reason != 0 { if let r = HiddenReason(code: h.reason) { hidden[r, default: 0] += 1 } }
      var list: [RhymeEntry]
      if options.showHidden {
        // Every entry, caps dropped: the shown ones, then the hidden ones with their reasons.
        list = shown.sorted(by: less).map { entry($0, kind) }
        list += hits[k].filter { $0.reason != 0 }.sorted(by: less).map { entry($0, kind) }
      } else {
        let cap = max(0, options.caps[kind] ?? Int.max)
        list = shown.sorted(by: less).prefix(cap).map { entry($0, kind) }
      }
      groups.append(RhymeGroup(kind: kind, entries: list, total: shown.count, hidden: hidden))
    }
    return RhymePanel(query: raw, word: hit.word, state: .found, pronunciations: all, usedVariants: used, groups: groups,
                      ranked: ranked, note: unrankedNote)
  }
}

/// Apple's English lexicon, read through NLTagger's lemma scheme (part of macOS: no model is downloaded or run by
/// Marginalia), for the rhyme panel's word checks. A word is tagged alone, with the language set to English (left to
/// guess, NLTagger reads single words as Italian or French: *fella*, *della*). The lemma it gives:
/// - lower case: an English word it knows (*mozzarella*, *bummer*, *shooter*; *lights* → *light*, *colder* → *cold*);
/// - capitalised: a name it knows (*Stella*, *Holden*);
/// - none: a word it doesn't know (*carte*, *forsooth*, *lo*).
/// Answers are cached. NLTagger isn't thread-safe, so one lock guards the tagger and the cache.
public final class EnglishLexicon: @unchecked Sendable {
  public static let shared = EnglishLexicon()
  private let tagger = NLTagger(tagSchemes: [.lemma])
  private let lock = NSLock()
  private var cache: [String: String] = [:]   // "" = no lemma

  /// The lemma of `w` alone, or nil when the lexicon doesn't know it.
  public func lemma(_ w: String) -> String? {
    lock.lock(); defer { lock.unlock() }
    if let c = cache[w] { return c.isEmpty ? nil : c }
    tagger.string = w
    tagger.setLanguage(.english, range: w.startIndex..<w.endIndex)
    let tag = tagger.tag(at: w.startIndex, unit: .word, scheme: .lemma).0?.rawValue ?? ""
    cache[w] = tag
    return tag.isEmpty ? nil : tag
  }

  /// Known as a lower-case English word (a lower-case lemma).
  public func knows(_ w: String) -> Bool {
    guard let l = lemma(w), let f = l.unicodeScalars.first else { return false }
    return CharacterSet.lowercaseLetters.contains(f)
  }

  /// Known as written: a lower-case lemma that is the word itself or the word's own stem (*mozzarellas* →
  /// *mozzarella*, *studied* → *study*), not a respelling it normalises (*nuthin* → *nothing*, *goin* → *go*).
  public func knowsAsWritten(_ w: String) -> Bool {
    guard knows(w), let l = lemma(w) else { return false }
    if l == w { return true }
    return l.count >= 3 && w.hasPrefix(String(l.prefix(l.count - 1)))
  }
}
