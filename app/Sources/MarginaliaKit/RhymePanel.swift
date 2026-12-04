import Foundation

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
  /// Near only: how far its coda is from the query's (`Rhyme.codaDistance`) and the tier it sorts in (1 closest).
  public let codaDistance: Double?
  public let codaTier: Int?
  /// Matched only through a final stress-2 vowel, not from the main stress (*so* for *borrow*, *company* for *sea*):
  /// sorted after every other entry of its group.
  public let weak: Bool
  /// Matched with AA and AO counted as one vowel before a "cloth" consonant (*frog* for *dog*).
  public let bridged: Bool
  /// Why it would be hidden; only set in a panel built with `showHidden`.
  public let hidden: HiddenReason?

  public var tailText: String { tail.map(\.symbol).joined(separator: " ") }
  public var queryTailText: String { queryTail.map(\.symbol).joined(separator: " ") }
  public var bandLabel: String { band.map(WordFrequencyTable.bandLabel) ?? "unranked" }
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

public final class RhymePanelModel: @unchecked Sendable {
  public let dictionary: PronouncingDictionary
  /// Where the table is read from (nil: no table).
  public let frequencyPath: String?
  private let injected: WordFrequencyTable?
  private let useInjected: Bool
  private let lock = NSLock()
  private var prepared: Prepared?

  /// Reads the table from `frequencyPath` on the first panel; a missing or unreadable table leaves the panel unranked.
  public init(dictionary: PronouncingDictionary, frequencyPath: String? = WordFrequencyTable.defaultPath) {
    self.dictionary = dictionary; self.frequencyPath = frequencyPath; injected = nil; useInjected = false
  }

  /// With a table already in memory (or nil for none).
  public init(dictionary: PronouncingDictionary, table: WordFrequencyTable?) {
    self.dictionary = dictionary; frequencyPath = nil; injected = table; useInjected = true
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
            p.tail[pr] = Int16(Rhyme.tailStart(ph) ?? -1)
            p.mainTail[pr] = Int16(Rhyme.mainTailStart(ph) ?? -1)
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
    if let t = table {
      let rows = t.rows(alignedTo: d)
      for i in 0..<d.wordCount {
        let r = Int(rows[i])
        let e = r >= 0 ? t.entry(at: r) : nil
        if let e {
          p.count[i] = Int32(min(e.count, Int(Int32.max)))
          p.usage[i] = Float(t.usage(e))
          p.band[i] = UInt8(t.band(e))
          p.nameRatio[i] = e.nameRatio.map(Float.init) ?? -1
        }
        p.tableReason[i] = RhymePanelModel.tableReason(d.word(at: i), e, table: t)?.code ?? 0
      }
    }
    p.tableMs = Date().timeIntervalSince(t0) * 1000
    prepared = p
    return p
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
  /// - `abbreviation`: at least 35% of its uses are followed by a full stop that doesn't end a sentence, and it is in
  ///   plain lower-case use in under 60 books (*lat.* 46%, *wis.* 40%, *os* 35%; not *fig* 184 books, *cent* 599);
  /// - `fragment`: at least half its uses are joined to another word by a hyphen, and under 20% are plain or it is in
  ///   plain lower-case use in under 25 books, and in under 150 (*criss*, *semi*, *demi*, *non*, *sub*, *lis*, *nu*;
  ///   not *morrow* 591 books, *boo* 49%).
  /// A table without context columns gives nil.
  public static func contextReason(_ e: WordFrequencyTable.Entry) -> HiddenReason? {
    guard e.hasContext, e.count >= 10 else { return nil }
    let c = Double(e.count)
    let plainShare = Double(e.plain) / c
    if (Double(e.foreign) + 0.5 * Double(e.ital)) / c >= 0.3 - 1e-9 && (e.lowBooks < 150 || plainShare < 0.5) { return .foreign }
    guard e.lowBooks < 150 else { return nil }
    if Double(e.abbr) / c >= 0.35 - 1e-9 && e.lowBooks < 60 { return .abbreviation }
    if Double(e.hyph) / c >= 0.5 - 1e-9 && (plainShare < 0.2 || e.lowBooks < 25) { return .fragment }
    return nil
  }

  /// The table's verdict on a word not already hidden by its spelling: an elided form (`clitic`), `foreign`,
  /// `abbreviation` or `fragment` (`contextReason`), a `name`, `unattested`, or nil (shown). *I* and its contractions,
  /// the proper words and the address words are never hidden here. A word missing from the table is unattested.
  public static func tableReason(_ w: String, table t: WordFrequencyTable) -> HiddenReason? {
    tableReason(w, t.entry(w), table: t)
  }

  static func tableReason(_ w: String, _ e: WordFrequencyTable.Entry?, table t: WordFrequencyTable) -> HiddenReason? {
    if w == "i" || w.hasPrefix("i'") { return nil }   // I, I'll, I'm, I'd: always capitalised, never names
    if properWords.contains(w) || addressWords.contains(w) { return nil }
    if dialectSpellings.contains(w) { return .unattested }
    guard let e else { return .unattested }
    if e.count >= 10 && e.leadRatio >= 0.65 { return .clitic }   // mong ('mong), tis ('tis), em ('em); not possum 0.53
    if let r = contextReason(e) { return r }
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

  /// Two pronunciations as the panel classes them (`Rhyme.classifyForPanel`): from the main stress, with the AA/AO
  /// cloth bridge; `weak` when only the research/21 tails (a final stress-2 vowel) match.
  public static func panelClass(_ a: Pronunciation, _ b: Pronunciation) -> (RhymeClass, codaDistance: Double, weak: Bool, bridged: Bool) {
    a.codes.withUnsafeBufferPointer { pa in b.codes.withUnsafeBufferPointer { pb in Rhyme.classifyForPanel(pa, pb) } }
  }

  /// Near tiers by coda distance (`Rhyme.codaDistance`): 1 up to 0.5 (a kept coda plus one consonant, *star* /
  /// *part*, *fire* / *tired*; one phone changed in voicing only, *love* / *enough*; a reduced vowel, *paris* /
  /// *terrace*), 2 up to 0.75 (one phone changed in place or manner, *time* / *mine*, *night* / *nice*), 3 up to 1.25
  /// (two added consonants, or a phone changed in more features), 4 up to 2, 5 beyond.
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
    let unrankedNote = ranked ? "" : "Unranked (\(p.tableError ?? "no common-word table")): closest syllable count first, then A–Z; names aren't hidden."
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
    // stressed vowel that aren't spelled out; failing that, every form with a vowel.
    let qLetters = Array(hit.word.utf8).withUnsafeBufferPointer(RhymePanelModel.spellableLetters)
    let reducedQ = RhymePanelModel.reducedVariants(all)
    var used = all.indices.filter { k in
      all[k].hasStressedVowel && !(qLetters.map { l in all[k].codes.withUnsafeBufferPointer { RhymePanelModel.spelledOut(l, $0) } } ?? false)
    }
    if used.contains(where: { !reducedQ[$0] }) { used = used.filter { !reducedQ[$0] } }
    if used.isEmpty { used = all.indices.filter { all[$0].hasVowel } }
    let qs = used.map { all[$0].codes }
    let qSyl = used.map { all[$0].syllableCount }
    let qTail = qs.map { q in q.withUnsafeBufferPointer { Rhyme.tailStart($0) ?? 0 } }
    let qMain = qs.map { q in q.withUnsafeBufferPointer { Rhyme.mainTailStart($0) } }

    /// `weak`: matched only through the research/21 tails, a final stress-2 vowel (`Rhyme.classifyForPanel`).
    struct Hit { let i: Int32; let pron: Int32; let qv: Int8; let coda: Double; let reason: UInt8; let weak: Bool; let bridged: Bool }
    struct Match { let c: RhymeClass; let coda: Double; let pron: Int; let qv: Int; let weak: Bool; let bridged: Bool }
    /// Non-weak before weak, then the closer class, then the closer coda.
    func better(_ r: Match, than b: Match?) -> Bool {
      guard let b else { return true }
      if r.weak != b.weak { return !r.weak }
      if r.c != b.c { return r.c.closeness < b.c.closeness }
      return r.coda < b.coda
    }
    var hits: [[Hit]] = [[], [], [], []]   // RhymeGroupKind.allCases order
    func kindIndex(_ c: RhymeClass) -> Int? {
      switch c { case .perfect: 0; case .near: 1; case .slant: 2; case .identical: 3; default: nil }
    }
    d.phoneBytes.withUnsafeBufferPointer { pb in
      for i in 0..<d.wordCount where i != hit.index {
        var best: Match?
        var fallback: Match?   // through a pronunciation with no stressed vowel, or a spelled-out one
        for pr in d.pronFirst[i]..<d.pronFirst[i + 1] {
          if p.reduced[pr] { continue }
          let ct = Int(p.tail[pr])
          if ct < 0 { continue }
          let cm: Int? = p.mainTail[pr] >= 0 ? Int(p.mainTail[pr]) : nil
          let cand = UnsafeBufferPointer(rebasing: pb[d.phoneStart[pr]..<d.phoneStart[pr + 1]])
          for (qv, q) in qs.enumerated() {
            let r = q.withUnsafeBufferPointer { Rhyme.classifyForPanel($0, qTail[qv], qMain[qv], cand, ct, cm) }
            if r.0 == .none { continue }
            let m = Match(c: r.0, coda: r.codaDistance, pron: pr, qv: qv, weak: r.weak, bridged: r.bridged)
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
        hits[k].append(Hit(i: Int32(i), pron: Int32(c.pron), qv: Int8(c.qv), coda: c.coda, reason: reason, weak: c.weak, bridged: c.bridged))
      }
    }

    // Ranking.
    func wordLess(_ a: Int, _ b: Int) -> Bool {
      d.wordBytes[d.wordStart[a]..<d.wordStart[a + 1]].lexicographicallyPrecedes(d.wordBytes[d.wordStart[b]..<d.wordStart[b + 1]])
    }
    func sylGap(_ h: Hit) -> Int { abs(Int(p.syllables[Int(h.pron)]) - qSyl[Int(h.qv)]) }
    func less(_ kind: RhymeGroupKind) -> (Hit, Hit) -> Bool {
      return { a, b in
        if a.weak != b.weak { return !a.weak }
        if kind == .near {
          let ta = RhymePanelModel.codaTier(a.coda), tb = RhymePanelModel.codaTier(b.coda)
          if ta != tb { return ta < tb }
        }
        if ranked {
          let ba = p.band[Int(a.i)], bb = p.band[Int(b.i)]
          if ba != bb { return ba > bb }
        }
        if kind != .identical { let ga = sylGap(a), gb = sylGap(b); if ga != gb { return ga < gb } }
        if kind == .near && a.coda != b.coda { return a.coda < b.coda }
        if ranked { let ua = p.usage[Int(a.i)], ub = p.usage[Int(b.i)]; if ua != ub { return ua > ub } }
        return wordLess(Int(a.i), Int(b.i))
      }
    }
    func entry(_ h: Hit, _ kind: RhymeGroupKind) -> RhymeEntry {
      let i = Int(h.i), pr = Int(h.pron)
      let w = d.word(at: i)
      let pron = Pronunciation(valid: Array(d.phoneBytes[d.phoneStart[pr]..<d.phoneStart[pr + 1]]))
      let qv = Int(h.qv)
      let q = all[used[qv]]
      // The tails compared: from the main stress, or the research/21 tails for a weak entry.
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
                        codaDistance: kind == .near ? h.coda : nil, codaTier: kind == .near ? RhymePanelModel.codaTier(h.coda) : nil,
                        weak: h.weak, bridged: h.bridged, hidden: HiddenReason(code: h.reason))
    }
    var groups: [RhymeGroup] = []
    for (k, kind) in RhymeGroupKind.allCases.enumerated() {
      let shown = hits[k].filter { $0.reason == 0 }
      var hidden: [HiddenReason: Int] = [:]
      for h in hits[k] where h.reason != 0 { if let r = HiddenReason(code: h.reason) { hidden[r, default: 0] += 1 } }
      let cmp = less(kind)
      var list: [RhymeEntry]
      if options.showHidden {
        // Every entry, caps dropped: the shown ones, then the hidden ones with their reasons.
        list = shown.sorted(by: cmp).map { entry($0, kind) }
        list += hits[k].filter { $0.reason != 0 }.sorted(by: cmp).map { entry($0, kind) }
      } else {
        let cap = max(0, options.caps[kind] ?? Int.max)
        list = shown.sorted(by: cmp).prefix(cap).map { entry($0, kind) }
      }
      groups.append(RhymeGroup(kind: kind, entries: list, total: shown.count, hidden: hidden))
    }
    return RhymePanel(query: raw, word: hit.word, state: .found, pronunciations: all, usedVariants: used, groups: groups,
                      ranked: ranked, note: unrankedNote)
  }
}
