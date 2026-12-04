import CoreFoundation
import CryptoKit
import Foundation

// Phase B, P1 (research/21): pronunciation, syllables, stress and rhyme classes from CMUdict.
// Pure Swift, no model. The dictionary is read once into a compact binary index (`cmudict.idx`) that loads in a few
// milliseconds. Words CMUdict doesn't have are "unknown": their rhyme and stress are never guessed. Only their syllable
// count may be estimated, and an estimate is always labelled as one.
//
// CMUdict: BSD-style licence, © 1993–2015 Carnegie Mellon University (docs/licences/CMUDICT-LICENSE.txt).

// MARK: - Phones

/// ARPAbet vowel stress. CMUdict marks every vowel 0 (unstressed), 1 (primary) or 2 (secondary).
public enum Stress: Int, Sendable, Hashable, CustomStringConvertible {
  case unstressed = 0, primary = 1, secondary = 2
  public var description: String { String(rawValue) }
}

/// One ARPAbet phone, stored as a single byte: `base << 2 | stress` for vowels (stress 0–2), `base << 2 | 3` for consonants.
public struct Phone: Hashable, Sendable, CustomStringConvertible {
  public let code: UInt8

  /// The 39 CMUdict base phones, in `cmudict.phones` order. Changing this table needs a new index version.
  public static let bases = ["AA", "AE", "AH", "AO", "AW", "AY", "B", "CH", "D", "DH", "EH", "ER", "EY", "F", "G", "HH",
                             "IH", "IY", "JH", "K", "L", "M", "N", "NG", "OW", "OY", "P", "R", "S", "SH", "T", "TH",
                             "UH", "UW", "V", "W", "Y", "Z", "ZH"]
  public static let vowelBases: Set<String> = ["AA", "AE", "AH", "AO", "AW", "AY", "EH", "ER", "EY", "IH", "IY", "OW", "OY", "UH", "UW"]

  /// Every valid code, for checking an index file byte by byte.
  static let validCode: [Bool] = {
    var v = [Bool](repeating: false, count: 256)
    for (i, b) in bases.enumerated() {
      if vowelBases.contains(b) { for s in 0...2 { v[i << 2 | s] = true } } else { v[i << 2 | 3] = true }
    }
    return v
  }()

  /// "AY1" → code. Vowels must carry a stress digit, as in CMUdict.
  static let codeForSymbol: [String: UInt8] = {
    var m: [String: UInt8] = [:]
    for (i, b) in bases.enumerated() {
      if vowelBases.contains(b) { for s in 0...2 { m["\(b)\(s)"] = UInt8(i << 2 | s) } } else { m[b] = UInt8(i << 2 | 3) }
    }
    return m
  }()

  /// Nil unless `code` is one this format uses (a vowel with stress 0–2, or a consonant), so a byte from storage
  /// can't decode as a wrong phone or crash `base` / `symbol` later.
  public init?(code: UInt8) {
    guard Phone.validCode[Int(code)] else { return nil }
    self.code = code
  }
  /// For codes already checked (index load, parse).
  init(valid code: UInt8) { self.code = code }
  public init?(symbol: String) {
    guard let c = Phone.codeForSymbol[symbol.uppercased()] else { return nil }
    code = c
  }

  public var base: String { Phone.bases[Int(code >> 2)] }
  public var isVowel: Bool { code & 3 != 3 }
  public var stress: Stress? { isVowel ? Stress(rawValue: Int(code & 3)) : nil }
  /// As CMUdict writes it: "AY1", "T".
  public var symbol: String { isVowel ? "\(base)\(code & 3)" : base }
  public var description: String { symbol }
}

/// One way of saying a word: its phones with stress, as CMUdict lists them.
public struct Pronunciation: Hashable, Sendable, CustomStringConvertible {
  public let codes: [UInt8]
  /// Nil if any byte isn't a valid `Phone` code (see `Phone(code:)`).
  public init?(codes: [UInt8]) {
    guard codes.allSatisfy({ Phone.validCode[Int($0)] }) else { return nil }
    self.codes = codes
  }
  /// For codes already checked (index load, parse).
  init(valid codes: [UInt8]) { self.codes = codes }
  /// "N AY1 T" → a pronunciation; nil if any symbol isn't a CMUdict phone.
  public init?(_ symbols: String) {
    var cs: [UInt8] = []
    for s in symbols.split(whereSeparator: { $0 == " " || $0 == "\t" }) {
      guard let p = Phone(symbol: String(s)) else { return nil }
      cs.append(p.code)
    }
    codes = cs
  }

  public var phones: [Phone] { codes.map(Phone.init(valid:)) }
  /// Syllables = vowel phones. 0 for an entry with no vowel (*hmm*, *shh*): check `hasVowel` and flag those
  /// rather than showing 0 syllables (research/24 fix 7).
  public var syllableCount: Int { codes.reduce(0) { $0 + ($1 & 3 != 3 ? 1 : 0) } }
  /// False for CMUdict's few entries with no vowel phone (*hmm* HH M, *shh* SH): no syllable, no rhyme tail.
  public var hasVowel: Bool { codes.contains { $0 & 3 != 3 } }
  /// True when some vowel carries stress 1 or 2. False for a weak form such as *the* DH AH0 or *to(3)* T AH0
  /// (and for an entry with no vowel).
  public var hasStressedVowel: Bool { codes.contains { $0 & 3 == 1 || $0 & 3 == 2 } }
  /// One stress per syllable, in order.
  public var stresses: [Stress] { codes.compactMap { $0 & 3 != 3 ? Stress(rawValue: Int($0 & 3)) : nil } }
  /// The stresses as digits, e.g. "10" for *table*.
  public var stressPattern: String { stresses.map(\.description).joined() }
  /// Research/21: from the last vowel with stress 1 or 2 to the end; if none, from the last vowel. Nil with no vowel.
  public var rhymeTail: [Phone]? {
    codes.withUnsafeBufferPointer { b in Rhyme.tailStart(b).map { codes[$0...].map(Phone.init(valid:)) } }
  }
  /// How far this pronunciation's coda (what follows its tail vowel) is from another's: `Rhyme.codaDistance`, the
  /// distance the panel sorts near rhymes by. Nil if either has no vowel.
  public func codaDistance(to other: Pronunciation) -> Double? { Rhyme.codaDistance(codes, other.codes) }
  public var description: String { phones.map(\.symbol).joined(separator: " ") }
}

// MARK: - Rhyme classes

/// Research/21's classes. Closest first: identical, perfect, near, slant, none. `unknown` = a word not in CMUdict.
public enum RhymeClass: String, Sendable, Hashable, CaseIterable {
  case identical, perfect, near, slant, none, unknown
  /// Lower is closer. Used for the several-pronunciations rule.
  public var closeness: Int {
    switch self { case .identical: 0; case .perfect: 1; case .near: 2; case .slant: 3; case .none: 4; case .unknown: 5 }
  }
}

/// The costs of the rhyme panel's near distance (`Rhyme.nearDistance`, research/26 attempt). The defaults were set on
/// research/24's development words; `RhymePanelSettings` carries them, and the CLI can override them for calibration.
public struct NearCosts: Sendable, Hashable {
  /// A consonant added or dropped; next to a consonant made at the same place; an R right after the tail vowel.
  public var consonantIndel = 0.6, homorganicIndel = 0.35, rAfterVowel = 0.35
  /// Those two discounted cases in the final cluster, with no vowel after them.
  public var finalClusterDiscounted = 0.6
  /// An R right after the tail vowel changed into another consonant (*star* / *fall*, *star* / *god*): the r colours
  /// the vowel, so the vowel and the coda both change. At least this much.
  public var rChanged = 1.0
  /// A vowel (a syllable) added or dropped inside the coda.
  public var vowelIndel = 1.5
  /// Per consonant added to a coda kept whole (*star* / *part*).
  public var keptAdded = 0.5
  /// An open vowel against a closed one: the first added phone (a nasal or liquid, another voiced consonant, a
  /// voiceless one, R, a vowel), then each further phone.
  public var openSonorant = 0.9, openVoiced = 1.0, openVoiceless = 1.1, openR = 1.6, openVowel = 1.3, openMore = 0.5
  /// Added when the codas end in different phones; when the two last phones differ only in voicing.
  public var finalDiffers = 0.25, voicingOnlyFinal = 0.0
  /// The tail vowel r-coloured in one word only (IH, IY, EH, EY, UH or UW before an R that ends its syllable: *care*
  /// / *said*, *fear* / *still*, *sure* / *should*). CMUdict writes the NEAR, SQUARE and CURE vowels with the label of
  /// a plain vowel, so the label matches while the vowel doesn't. The whole distance; above the panel's 3.0, so such
  /// a word is hidden as distant (fix of the review's finding 8).
  public var rColourMismatch = 3.5
  public init() {}
  public static let standard = NearCosts()
}

enum Rhyme {
  /// Index of the rhyme tail's first phone: the last vowel with stress 1 or 2, else the last vowel. Nil with no vowel.
  static func tailStart(_ p: UnsafeBufferPointer<UInt8>) -> Int? {
    var lastVowel: Int?
    var i = p.count - 1
    while i >= 0 {
      let s = p[i] & 3
      if s != 3 {
        if s != 0 { return i }
        if lastVowel == nil { lastVowel = i }
      }
      i -= 1
    }
    return lastVowel
  }

  /// One pronunciation pair, per research/21 as changed by research/24. Phones are compared as base phones:
  /// cmudict.phones lists 39 phones without stress. Tails ignore stress digits.
  /// - Identical (research/24 fix 2): phone-for-phone the same AND the main stress (1) on the same vowels. 2 and 0
  ///   are not told apart (research/21 finding 6: CMUdict's 2 marks are uneven; *cereal* IY0 / *serial* IY2 stay
  ///   identical). *billow* / *below* (1 0 / 0 1) and *insight* / *incite* (1 2 / 2 1) fall through to the tail
  ///   comparison. (research/24's wording, "stressed (1 or 2) in both or unstressed in both", would leave
  ///   *insight* / *incite* identical, since CMUdict has *incite* IH2 N S AY1 T, and make *cereal* / *serial* none;
  ///   its examples are what this follows, and research/24's amendment of 2026-12-03 states it.)
  /// - Slant (research/24 fix 1): what follows the tail vowel is the same AND isn't empty; *tree* / *go* is none.
  /// `codaDistance` (`Rhyme.codaDistance`, what follows the tail vowels) is filled in for `near`, to sort the panel.
  static func classify(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>) -> (RhymeClass, codaDistance: Double) {
    if identical(a, b) { return (.identical, 0) }
    guard let sa = tailStart(a), let sb = tailStart(b) else { return (.none, 0) }
    let r = classifyTails(a, sa, b, sb, bridgeCloth: false)
    return (r.0, r.codaDistance)
  }

  /// Research/24's identical (fix 2): phone-for-phone the same, with the main stress (1) on the same vowels.
  static func identical(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>) -> Bool {
    guard a.count == b.count else { return false }
    var k = 0
    while k < a.count {
      let x = a[k], y = b[k]
      if x >> 2 != y >> 2 { return false }
      if x & 3 != 3 && (x & 3 == 1) != (y & 3 == 1) { return false }   // main stress on different vowels
      k += 1
    }
    return true
  }

  /// The class of two tails, a from index `sa` and b from `sb` (perfect, near, slant or none), as `classify` gives
  /// it after its identical check. `bridgeCloth` (the panel only; research/21's pair classes never bridge): AA and AO
  /// count as the same vowel when both are followed by a "cloth" consonant, F, TH, S, SH, NG or G (*dog* D AO1 G /
  /// *frog* F R AA1 G, *cross* AO1 S / *boss* AA1 S, *song* AO1 NG / *pong* AA1 NG). American English splits those
  /// words between the two vowels unevenly, and CMUdict follows the split word by word, so rhyming families come
  /// apart (*dog*, *log*: AO; *frog*, *hog*, *jog*: AA). Before other consonants, and at the end of a word, AA and
  /// AO stay apart (*cot* / *caught*, *doll* / *call*, *car* / *core*). `bridged` says the bridge was used.
  /// `bridgeR` (the panel only): IH and IY, EH and EY, UH and UW count as one vowel when both are followed by an R
  /// that ends the syllable (`rPair`: *here* HH IY1 R / *near* N IH1 R, *poor* P UW1 R / *sure* SH UH1 R).
  static func classifyTails(_ a: UnsafeBufferPointer<UInt8>, _ sa: Int, _ b: UnsafeBufferPointer<UInt8>, _ sb: Int,
                            bridgeCloth: Bool, codaDistances: Bool = true, bridgeR: Bool = false)
    -> (RhymeClass, codaDistance: Double, bridged: Bool) {
    let la = a.count - sa, lb = b.count - sb
    var sameVowel = a[sa] >> 2 == b[sb] >> 2
    var bridged = false
    if !sameVowel && bridgeCloth && clothPair(a, sa, b, sb) { sameVowel = true; bridged = true }
    if !sameVowel && bridgeR && rPair(a, sa, b, sb) { sameVowel = true; bridged = true }
    var sameRest = la == lb
    if sameRest { var k = 1; while k < la { if a[sa + k] >> 2 != b[sb + k] >> 2 { sameRest = false; break }; k += 1 } }
    if sameVowel && sameRest { return (.perfect, 0, bridged) }
    if sameVowel { return (.near, codaDistances ? codaDistance(a, sa + 1, b, sb + 1) : 0, bridged) }
    if sameRest && la > 1 { return (.slant, 0, false) }
    return (.none, 0, false)
  }

  static let aa = UInt8(Phone.bases.firstIndex(of: "AA")!), ao = UInt8(Phone.bases.firstIndex(of: "AO")!)
  static let clothConsonants: Set<UInt8> = Set(["F", "TH", "S", "SH", "NG", "G"].map { UInt8(Phone.bases.firstIndex(of: $0)!) })
  /// AA against AO, each followed by a cloth consonant (see `classifyTails`).
  static func clothPair(_ a: UnsafeBufferPointer<UInt8>, _ sa: Int, _ b: UnsafeBufferPointer<UInt8>, _ sb: Int) -> Bool {
    let va = a[sa] >> 2, vb = b[sb] >> 2
    guard (va == aa && vb == ao) || (va == ao && vb == aa), sa + 1 < a.count, sb + 1 < b.count else { return false }
    return clothConsonants.contains(a[sa + 1] >> 2) && clothConsonants.contains(b[sb + 1] >> 2)
  }

  /// The vowels whose CMUdict label doesn't carry the colour an R after them gives (the NEAR, SQUARE and CURE vowels,
  /// written IH or IY, EH or EY, UH or UW + R): each base vowel's partner, 255 for the others.
  static let rPartner: [UInt8] = {
    var m = [UInt8](repeating: 255, count: Phone.bases.count)
    for (x, y) in [("IH", "IY"), ("EH", "EY"), ("UH", "UW")] {
      let i = UInt8(Phone.bases.firstIndex(of: x)!), j = UInt8(Phone.bases.firstIndex(of: y)!)
      m[Int(i)] = j; m[Int(j)] = i
    }
    return m
  }()
  /// Is the vowel at `v` followed by an R that ends its syllable (the end of the word or a consonant after it)?
  static func rColoured(_ p: UnsafeBufferPointer<UInt8>, _ v: Int) -> Bool {
    guard v + 1 < p.count, p[v + 1] >> 2 == r else { return false }
    return v + 2 == p.count || p[v + 2] & 3 == 3
  }
  /// IH / IY, EH / EY or UH / UW, both r-coloured (`classifyTails`' `bridgeR`).
  static func rPair(_ a: UnsafeBufferPointer<UInt8>, _ sa: Int, _ b: UnsafeBufferPointer<UInt8>, _ sb: Int) -> Bool {
    let partner = rPartner[Int(a[sa] >> 2)]
    guard partner != 255, partner == b[sb] >> 2 else { return false }
    return rColoured(a, sa) && rColoured(b, sb)
  }

  /// A pronunciation as the panel compares it: an ER0 right after AY or AW becomes R (*fire* F AY1 ER0 → F AY1 R,
  /// *power* P AW1 ER0 → P AW1 R). CMUdict writes the same -ire and -our sound both ways (*fire* has both; *admire*
  /// AY1 R, *desire* AY1 ER0), and the two forms must rhyme (review finding 2). Same length, so every index into the
  /// pronunciation stays valid; syllables are counted on the original.
  static func panelPhones(_ p: [UInt8]) -> [UInt8] {
    var q = p
    normalizeForPanel(&q, 0, q.count)
    return q
  }
  /// `panelPhones` in place, on q[from..<to].
  static func normalizeForPanel(_ q: inout [UInt8], _ from: Int, _ to: Int) {
    guard to - from >= 2 else { return }
    for k in (from + 1)..<to where q[k] == er0 {
      let v = q[k - 1]
      if v & 3 != 3 && (v >> 2 == ay || v >> 2 == aw) { q[k] = r << 2 | 3 }
    }
  }
  static let er0 = UInt8(Phone.bases.firstIndex(of: "ER")!) << 2
  static let ay = UInt8(Phone.bases.firstIndex(of: "AY")!), aw = UInt8(Phone.bases.firstIndex(of: "AW")!)

  /// The panel's main-stress tail (research/24, the panel only): when a pronunciation's rhyme tail starts on a
  /// stress-2 vowel with a stress-1 vowel before it, the index of the last stress-1 vowel; else nil. That 2 is often
  /// CMUdict's mark on an unstressed final syllable (*borrow* B AA1 R OW2, *willow* W IH1 L OW2, *company*
  /// K AH1 M P AH0 N IY2: research/21 finding 6, research/24's known limits), and sometimes a real secondary stress
  /// (*daylight* D EY1 L AY2 T). The panel rhymes such a word from its main stress first (*borrow* / *sorrow* AA R OW,
  /// *willow* / *pillow* IH L OW, *shadow* / *meadow* slant), and from the 2 only when that finds nothing, as a weak
  /// rhyme (*borrow* / *so*, *night* / *daylight*).
  static func mainTailStart(_ p: UnsafeBufferPointer<UInt8>) -> Int? {
    guard let s = tailStart(p), p[s] & 3 == 2 else { return nil }
    var i = s - 1
    while i >= 0 { if p[i] & 3 == 1 { return i }; i -= 1 }
    return nil
  }

  /// One pair as the rhyme panel classes it (research/24, research/26 attempt): identical as `classify`; otherwise
  /// the main-stress tails first (`mainTailStart`, else the rhyme tail), with the AA/AO cloth bridge; the rhyme tails
  /// (research/21's), marked `weak`, when the main-stress tails find no class, or when they find a closer class and
  /// either every side's stress-2 vowel is a real secondary stress (`realA` / `realB`: a compound such as *daylight*,
  /// or a 1-0-2 word such as *holiday*; the panel works that out from the spelling, `RhymePanelModel`) or the
  /// main-stress tails were near, the rhyme tails perfect, and every stress-2 vowel the same vowel as its word's main
  /// stress (the same vowel twice: *twilight* T W AY1 L AY2 T / *night*, *lifetime* / *time*). Research/21's pair
  /// class calls those perfect, and so does the panel now. A stress-2 vowel that is only CMUdict's mark on a final
  /// syllable never overrides the main stress: *meadow* / *shadow* stay slant, and *tobacco* / *shadow*
  /// (AE1 K OW2 / AE1 D OW2), *domino* / *tomorrow* stay near (review finding 3). The distance is `nearDistance`
  /// for near (the panel's coda distance) and `vowelSteps` for slant.
  static func classifyForPanel(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>)
    -> (RhymeClass, codaDistance: Double, weak: Bool, bridged: Bool) {
    guard let ta = tailStart(a), let tb = tailStart(b) else {
      return (identical(a, b) ? .identical : .none, 0, false, false)
    }
    return classifyForPanel(a, ta, mainTailStart(a), b, tb, mainTailStart(b))
  }

  /// The same, with each side's `tailStart` and `mainTailStart` worked out already (the panel keeps them per
  /// pronunciation). `realA` / `realB`: whether that side's stress-2 rhyme tail is a real secondary stress.
  static func classifyForPanel(_ a: UnsafeBufferPointer<UInt8>, _ ta: Int, _ ma: Int?, _ b: UnsafeBufferPointer<UInt8>,
                               _ tb: Int, _ mb: Int?, realA: Bool = false, realB: Bool = false,
                               costs: NearCosts = .standard)
    -> (RhymeClass, codaDistance: Double, weak: Bool, bridged: Bool) {
    if identical(a, b) { return (.identical, 0, false, false) }
    let m = panelTails(a, ma ?? ta, b, mb ?? tb, costs: costs)
    if ma == nil && mb == nil { return (m.0, m.distance, false, m.bridged) }
    if m.0 == .none {
      let t = panelTails(a, ta, b, tb, costs: costs)
      return (t.0, t.distance, t.0 != .none, t.bridged)
    }
    let real = (ma == nil || realA) && (mb == nil || realB)
    if real || (m.0 == .near && sameVowelTwice(a, ta, ma) && sameVowelTwice(b, tb, mb)) {
      let t = panelTails(a, ta, b, tb, costs: costs)
      if t.0 != .none && t.0.closeness < m.0.closeness && (real || t.0 == .perfect) { return (t.0, t.distance, true, t.bridged) }
    }
    return (m.0, m.distance, false, m.bridged)
  }

  /// No main-stress tail, or its stress-2 tail vowel the same vowel as its main stress (*twilight* AY1 … AY2).
  static func sameVowelTwice(_ p: UnsafeBufferPointer<UInt8>, _ t: Int, _ m: Int?) -> Bool {
    guard let m else { return true }
    return p[t] >> 2 == p[m] >> 2
  }

  /// `classifyTails` with the cloth and R bridges, giving the panel's distances: `nearDistance` for near,
  /// `vowelSteps` between the two tail vowels for slant.
  static func panelTails(_ a: UnsafeBufferPointer<UInt8>, _ sa: Int, _ b: UnsafeBufferPointer<UInt8>, _ sb: Int,
                         costs: NearCosts = .standard)
    -> (RhymeClass, distance: Double, bridged: Bool) {
    let r = classifyTails(a, sa, b, sb, bridgeCloth: true, codaDistances: false, bridgeR: true)
    switch r.0 {
    case .near: return (.near, nearDistance(a, sa + 1, b, sb + 1, costs: costs), r.bridged)
    case .slant: return (.slant, Double(vowelSteps(a[sa] >> 2, b[sb] >> 2)), false)
    default: return (r.0, 0, r.bridged)
    }
  }

  // MARK: The panel's distances (research/26 attempt; research/21's lists keep `codaDistance`)

  /// Vowel closeness for slant (`vowelSteps`): base vowels joined where they sit next to each other in the mouth, or
  /// a diphthong and its start or end: IY–IH, IY–EY, IY–UW, IH–EH, IH–AH, EY–EH, EY–AY, EH–AE, EH–AH, AE–AA, AA–AO,
  /// AA–AH, AA–AY, AA–AW, AO–OW, AO–AH, AO–OY, OW–UW, OW–UH, OW–AW, UH–UW, UH–AH, AH–ER, AY–OY.
  static let vowelEdges = [("IY", "IH"), ("IY", "EY"), ("IY", "UW"), ("IH", "EH"), ("IH", "AH"), ("EY", "EH"), ("EY", "AY"),
                           ("EH", "AE"), ("EH", "AH"), ("AE", "AA"), ("AA", "AO"), ("AA", "AH"), ("AA", "AY"), ("AA", "AW"),
                           ("AO", "OW"), ("AO", "AH"), ("AO", "OY"), ("OW", "UW"), ("OW", "UH"), ("OW", "AW"), ("UH", "UW"),
                           ("UH", "AH"), ("AH", "ER"), ("AY", "OY")]
  /// Steps between two base vowels on `vowelEdges` (0 the same vowel), by breadth-first search; 9 for a consonant.
  static let vowelStepTable: [[UInt8]] = {
    let n = Phone.bases.count
    var adj = [[Int]](repeating: [], count: n)
    for (x, y) in vowelEdges {
      let i = Phone.bases.firstIndex(of: x)!, j = Phone.bases.firstIndex(of: y)!
      adj[i].append(j); adj[j].append(i)
    }
    var t = [[UInt8]](repeating: [UInt8](repeating: 9, count: n), count: n)
    for s in 0..<n where Phone.vowelBases.contains(Phone.bases[s]) {
      t[s][s] = 0
      var queue = [s], k = 0
      while k < queue.count {
        let u = queue[k]; k += 1
        for v in adj[u] where t[s][v] == 9 { t[s][v] = t[s][u] + 1; queue.append(v) }
      }
    }
    return t
  }()
  static func vowelSteps(_ x: UInt8, _ y: UInt8) -> Int { Int(vowelStepTable[Int(x)][Int(y)]) }

  /// The panel's substitution costs (`nearDistance`), symmetric, 0…1:
  /// - two consonants: manner 0.25 when both are obstruents (stop, affricate, fricative) or both sonorants (nasal,
  ///   liquid, glide), 0.45 across; + place 0.35; + voicing 0.25 (t/d 0.25, t/s 0.25, m/n 0.35, t/k 0.35,
  ///   m/v 0.45, t/n 0.70, n/l 0.25);
  /// - two vowels: 0.25 for AH / IH (CMUdict writes the same reduced vowel both ways), else 0.5;
  /// - a vowel and a consonant: 1.
  static let panelSubstitution: [[Double]] = {
    let n = Phone.bases.count
    let ah = Phone.bases.firstIndex(of: "AH")!, ih = Phone.bases.firstIndex(of: "IH")!
    var m = [[Double]](repeating: [Double](repeating: 1, count: n), count: n)
    for i in 0..<n {
      for j in 0..<n {
        if i == j { m[i][j] = 0; continue }
        switch (features[i], features[j]) {
        case let (x?, y?):
          let sx = x.manner >= 3 && x.manner <= 5, sy = y.manner >= 3 && y.manner <= 5
          let manner = x.manner == y.manner ? 0 : (sx == sy ? 0.25 : 0.45)
          m[i][j] = manner + (x.place != y.place ? 0.35 : 0) + (x.voiced != y.voiced ? 0.25 : 0)
        case (nil, nil):
          m[i][j] = (i == ah && j == ih) || (i == ih && j == ah) ? 0.25 : 0.5
        default:
          m[i][j] = 1
        }
      }
    }
    return m
  }()

  /// The panel's coda distance for near rhymes (research/26 attempt), on base phones, a[fa...] against b[fb...], with
  /// `NearCosts` (the defaults given here):
  /// - a coda kept whole plus added consonants (*star* / *part*, *fire* / *tired*): 0.5 per added consonant, as
  ///   `codaDistance`;
  /// - otherwise a weighted edit distance: substitution `panelSubstitution`; a consonant added or dropped 0.6, or
  ///   0.35 when it sits next to a consonant made at the same place (*summer* M / *number* M B, *window* N D /
  ///   *widow* D, *golden* L D / *stolen* L: a consonant slipped in beside its twin is barely heard), or 0.35 for an R
  ///   right after the tail vowel (*morning* / *dawning*, *water* / *quarter*: an r that colours the vowel, silent in
  ///   much of English), but an R right after the tail vowel changed into another consonant at least 1.0 (*star* /
  ///   *fall*: the r colours the vowel, so both change); a vowel (a syllable) added or dropped 1.5;
  /// - an open vowel against a closed one (*day* / *made*) is the added phones: the first consonant 0.9 if a nasal or
  ///   liquid, 1.0 if voiced, 1.1 if voiceless (a sonorant prolongs the open vowel, a voiceless stop cuts it), but R
  ///   1.6 (*sea* / *here*: the r colours the vowel); a first vowel 1.3; each further phone 0.5;
  /// - plus 0.25 when the two codas end in different phones, unless they differ only in voicing (*night* / *ride*,
  ///   *forget* / *instead*: a final stop or fricative is partly devoiced, so t/d, s/z, f/v endings stay close).
  /// Examples: *night* / *ride* 0.25; *summer* / *number* 0.35; *summer* / *cover* 0.45; *time* / *mine* 0.60;
  /// *believe* / *need* 0.85; *day* / *made* 1.25; *star* / *fall* 1.25.
  static func nearDistance(_ a: UnsafeBufferPointer<UInt8>, _ fa: Int, _ b: UnsafeBufferPointer<UInt8>, _ fb: Int,
                           costs c: NearCosts = .standard) -> Double {
    let n = a.count - fa, m = b.count - fb
    // The tail vowel (the same base, or r-bridged partners, which are both r-coloured) r-coloured on one side only.
    if fa >= 1 && fb >= 1 && rPartner[Int(a[fa - 1] >> 2)] != 255 && rColoured(a, fa - 1) != rColoured(b, fb - 1) {
      return c.rColourMismatch
    }
    if n == 0 && m == 0 { return 0 }
    if n == 0 || m == 0 {
      let (l, fl, nl) = n == 0 ? (b, fb, m) : (a, fa, n)
      var cost = 0.0
      for k in 0..<nl {
        let p = l[fl + k]
        if k > 0 { cost += c.openMore; continue }
        if p & 3 != 3 { cost += c.openVowel; continue }
        let base = Int(p >> 2)
        if base == r { cost += c.openR }
        else if let f = features[base] { cost += f.manner == 3 || f.manner == 4 ? c.openSonorant : (f.voiced ? c.openVoiced : c.openVoiceless) }
        else { cost += c.openVoiced }
      }
      return cost + c.finalDiffers
    }
    var kept: Double?
    if n != m {
      let (s, fs, ns, l, fl, nl) = n < m ? (a, fa, n, b, fb, m) : (b, fb, m, a, fa, n)
      var ok = true
      var k = 0
      while k < ns { if s[fs + k] >> 2 != l[fl + k] >> 2 { ok = false; break }; k += 1 }
      if ok { k = ns; while k < nl { if l[fl + k] & 3 != 3 { ok = false; break }; k += 1 } }
      if ok { kept = c.keptAdded * Double(nl - ns) }
    }
    /// Cost of adding or dropping phone k of side x.
    func indel(_ x: UnsafeBufferPointer<UInt8>, _ fx: Int, _ k: Int) -> Double {
      let p = x[fx + k]
      if p & 3 != 3 { return c.vowelIndel }
      // In the final cluster (no vowel after it) the discounts are smaller: *find* N D / *night* T changes the ending.
      var medial = false
      for j in (fx + k + 1)..<x.count where x[j] & 3 != 3 { medial = true; break }
      if k == 0 && p >> 2 == r { return medial ? c.rAfterVowel : c.finalClusterDiscounted }
      guard let f = features[Int(p >> 2)] else { return c.consonantIndel }
      for j in [k - 1, k + 1] where j >= 0 && fx + j < x.count {
        let q = x[fx + j]
        if q & 3 == 3, let g = features[Int(q >> 2)], g.place == f.place { return medial ? c.homorganicIndel : c.finalClusterDiscounted }
      }
      return c.consonantIndel
    }
    // The edit distance, on the stack (the panel runs this for thousands of words per query: review finding 11).
    let edit: Double = withUnsafeTemporaryAllocation(of: Double.self, capacity: n + m + 2 * (m + 1)) { buf in
      let ia = buf.baseAddress!, ib = ia + n
      var prev = ib + m, cur = prev + (m + 1)
      for k in 0..<n { ia[k] = indel(a, fa, k) }
      for k in 0..<m { ib[k] = indel(b, fb, k) }
      prev[0] = 0
      for j in 1...m { prev[j] = prev[j - 1] + ib[j - 1] }
      let rr = Int(r), nb = Phone.bases.count
      panelSubstitutionFlat.withUnsafeBufferPointer { sub in
        for i in 1...n {
          let di = ia[i - 1]
          cur[0] = prev[0] + di
          let x = Int(a[fa + i - 1] >> 2)
          for j in 1...m {
            let y = Int(b[fb + j - 1] >> 2)
            var cost = sub[x * nb + y]
            if x != y && ((i == 1 && x == rr) || (j == 1 && y == rr)) { cost = max(cost, c.rChanged) }
            cur[j] = min(prev[j] + di, cur[j - 1] + ib[j - 1], prev[j - 1] + cost)
          }
          swap(&prev, &cur)
        }
      }
      return prev[m]
    }
    let la = Int(a[a.count - 1] >> 2), lb = Int(b[b.count - 1] >> 2)
    var finalDiffers = 0.0
    if la != lb {
      if let x = features[la], let y = features[lb], x.manner == y.manner && x.place == y.place { finalDiffers = c.voicingOnlyFinal }
      else { finalDiffers = c.finalDiffers }
    }
    let total = edit + finalDiffers
    return kept.map { min($0, total) } ?? total
  }
  static let r = UInt8(Phone.bases.firstIndex(of: "R")!)
  /// `panelSubstitution` in one array (row-major), for `nearDistance`'s inner loop.
  static let panelSubstitutionFlat: [Double] = panelSubstitution.flatMap { $0 }

  // MARK: Coda distance (research/24 fix 5)

  /// Manner, place and voicing of each consonant base phone (index into `Phone.bases`); nil for vowels.
  struct Features { let manner: UInt8; let place: UInt8; let voiced: Bool }
  static let features: [Features?] = {
    // manner: 0 stop, 1 affricate, 2 fricative, 3 nasal, 4 liquid, 5 glide, 6 aspirate
    // place:  0 labial (bilabial, labiodental, labio-velar), 1 dental, 2 alveolar, 3 post-alveolar, 4 palatal,
    //         5 velar, 6 glottal
    let table: [String: (UInt8, UInt8, Bool)] = [
      "P": (0, 0, false), "B": (0, 0, true), "T": (0, 2, false), "D": (0, 2, true), "K": (0, 5, false), "G": (0, 5, true),
      "CH": (1, 3, false), "JH": (1, 3, true),
      "F": (2, 0, false), "V": (2, 0, true), "TH": (2, 1, false), "DH": (2, 1, true), "S": (2, 2, false), "Z": (2, 2, true),
      "SH": (2, 3, false), "ZH": (2, 3, true), "HH": (6, 6, false),
      "M": (3, 0, true), "N": (3, 2, true), "NG": (3, 5, true),
      "L": (4, 2, true), "R": (4, 3, true), "W": (5, 0, true), "Y": (5, 4, true),
    ]
    return Phone.bases.map { b in table[b].map { Features(manner: $0.0, place: $0.1, voiced: $0.2) } }
  }()

  /// Substitution cost between two base phones (0…1), symmetric:
  /// - the same phone 0;
  /// - two consonants: 0.40 if the manner differs + 0.35 if the place differs + 0.25 if the voicing differs
  ///   (t/d 0.25, m/n 0.35, t/s 0.40, t/n 0.65, v/d 0.75, m/t 1.0);
  /// - two vowels (what follows a tail vowel can hold unstressed syllables): 0.25 for AH / IH (CMUdict writes the
  ///   same reduced vowel both ways), else 0.5;
  /// - a vowel and a consonant: 1.
  static let substitution: [[Double]] = {
    let n = Phone.bases.count
    let ah = Phone.bases.firstIndex(of: "AH")!, ih = Phone.bases.firstIndex(of: "IH")!
    var m = [[Double]](repeating: [Double](repeating: 1, count: n), count: n)
    for i in 0..<n {
      for j in 0..<n {
        if i == j { m[i][j] = 0; continue }
        switch (features[i], features[j]) {
        case let (x?, y?):
          m[i][j] = (x.manner != y.manner ? 0.40 : 0) + (x.place != y.place ? 0.35 : 0) + (x.voiced != y.voiced ? 0.25 : 0)
        case (nil, nil):
          m[i][j] = (i == ah && j == ih) || (i == ih && j == ah) ? 0.25 : 0.5
        default:
          m[i][j] = 1
        }
      }
    }
    return m
  }()

  /// How far apart two codas are (what follows the tail vowels, a[fa...] and b[fb...]): a weighted edit distance on
  /// base phones. Substitution costs `substitution` (shared manner, place, voicing make phones closer); inserting or
  /// deleting a phone costs 1. The final phone weighs most: when the two codas end in different phones, 0.25 is
  /// added (a shared final consonant keeps an ending close). An empty coda against a non-empty one is the inserted
  /// phones plus that 0.25. Examples (base phones): *night* / *nice* T–S 0.65; *time* / *mine* M–N 0.60;
  /// *love* / *enough* V–F 0.50.
  /// One exception: when one coda is the other with consonants added at the end, the shorter one non-empty and kept
  /// whole (*star* R / *part* R T, *stars* R Z; *fire* ER / *tired* ER D; *bear* R / *stairs* R Z), it costs 0.5
  /// per added consonant: a writer hears the kept ending first, so a plural, a past form or a kept r plus a stop is
  /// closer than a changed consonant. An empty coda keeps nothing, so it stays the inserted phones plus 0.25 (*free* /
  /// *freed* 1.25, *law* / *star* 1.25, *saw* / *dog* 1.25: a vowel left open isn't an ending heard first).
  static func codaDistance(_ a: UnsafeBufferPointer<UInt8>, _ fa: Int, _ b: UnsafeBufferPointer<UInt8>, _ fb: Int) -> Double {
    let n = a.count - fa, m = b.count - fb
    if n != m && n > 0 && m > 0 {
      // A non-empty coda kept whole, plus added consonants?
      let (s, fs, ns, l, fl, nl) = n < m ? (a, fa, n, b, fb, m) : (b, fb, m, a, fa, n)
      var kept = true
      var k = 0
      while k < ns { if s[fs + k] >> 2 != l[fl + k] >> 2 { kept = false; break }; k += 1 }
      if kept {
        k = ns
        while k < nl { if l[fl + k] & 3 != 3 { kept = false; break }; k += 1 }   // added phones must be consonants
      }
      if kept { return 0.5 * Double(nl - ns) }
    }
    let finalDiffers: Double = (n == 0 && m == 0) ? 0 : ((n == 0 || m == 0 || a[a.count - 1] >> 2 != b[b.count - 1] >> 2) ? 0.25 : 0)
    if n == 0 { return Double(m) + finalDiffers }
    if m == 0 { return Double(n) + finalDiffers }
    var prev = (0...m).map(Double.init), cur = [Double](repeating: 0, count: m + 1)
    for i in 1...n {
      cur[0] = Double(i)
      let x = Int(a[fa + i - 1] >> 2)
      for j in 1...m {
        let cost = substitution[x][Int(b[fb + j - 1] >> 2)]
        cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
      }
      swap(&prev, &cur)
    }
    return prev[m] + finalDiffers
  }

  /// The coda distance between two pronunciations' tails (nil if either has no vowel).
  static func codaDistance(_ a: [UInt8], _ b: [UInt8]) -> Double? {
    a.withUnsafeBufferPointer { pa in
      b.withUnsafeBufferPointer { pb in
        guard let sa = tailStart(pa), let sb = tailStart(pb) else { return nil }
        return codaDistance(pa, sa + 1, pb, sb + 1)
      }
    }
  }

  static func classify(_ a: [UInt8], _ b: [UInt8]) -> RhymeClass {
    a.withUnsafeBufferPointer { pa in b.withUnsafeBufferPointer { pb in classify(pa, pb).0 } }
  }
}

/// The class of a word pair, with the pronunciations that decided it.
public struct RhymeResult: Hashable, Sendable {
  public let rhymeClass: RhymeClass
  /// The dictionary forms looked up (after normalising), or the normalised input when unknown.
  public let wordA: String, wordB: String
  /// The pronunciation pair that gave the closest class (nil for unknown words).
  public let pronunciationA: Pronunciation?, pronunciationB: Pronunciation?
  public var tailA: [Phone]? { pronunciationA?.rhymeTail }
  public var tailB: [Phone]? { pronunciationB?.rhymeTail }
}

/// One entry in the rhyme panel.
public struct RhymeMatch: Hashable, Sendable {
  public let word: String
  public let syllables: Int
  /// The candidate's pronunciation that matched, and which of the looked-up word's pronunciations it matched (0-based).
  public let pronunciation: Pronunciation
  public let queryVariant: Int
}

/// The lookup panel's groups. Homophones (identical) are kept apart: they aren't true rhymes.
public struct RhymeGroups: Sendable {
  public let word: String
  public let pronunciations: [Pronunciation]
  public let identical: [RhymeMatch]
  public let perfect: [RhymeMatch]
  public let near: [RhymeMatch]
  public let slant: [RhymeMatch]
  /// How many each group had before the cap.
  public let totals: [RhymeClass: Int]
}

// MARK: - Syllable counts

/// Where a syllable count came from. An estimate is never shown as a dictionary count.
public enum SyllableCount: Hashable, Sendable, CustomStringConvertible {
  /// From CMUdict's first pronunciation.
  case dictionary(Int)
  /// The word isn't in CMUdict: hyphenation plus vowel rules (and known parts of the word). Label it as an estimate.
  case estimate(Int)
  /// No letters to count (empty, digits, symbols).
  case unknown

  public var count: Int? {
    switch self { case .dictionary(let n), .estimate(let n): n; case .unknown: nil }
  }
  public var isEstimate: Bool { if case .estimate = self { true } else { false } }
  public var source: String {
    switch self { case .dictionary: "dictionary"; case .estimate: "estimate"; case .unknown: "unknown" }
  }
  public var description: String {
    switch self {
    case .dictionary(let n): "\(n)"
    case .estimate(let n): "~\(n) (estimate)"
    case .unknown: "unknown"
    }
  }
}

public enum PronounceError: Error, Equatable, CustomStringConvertible {
  case badLine(Int, String)
  case badIndex(String)
  case tooLong(String)
  public var description: String {
    switch self {
    case .badLine(let n, let l): "cmudict line \(n) not understood: \(l)"
    case .badIndex(let why): "pronunciation index unusable: \(why)"
    case .tooLong(let w): "entry too long for the index format: \(w)"
    }
  }
}

// MARK: - Plain text

/// Line and TSV splitting shared by the dictionary parser and the CLI's batch commands.
public enum PlainText {
  /// The lines of a text, for LF, CRLF or lone-CR endings. In Swift "\r\n" is one Character, so splitting on "\n"
  /// alone never splits a CRLF file. Empty lines are kept (line numbers stay right).
  public static func lines(_ text: String) -> [Substring] {
    text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" })
  }

  /// TSV rows: fields split on tabs (empty fields kept), blank lines dropped, a leading byte-order mark removed.
  public static func tsvRows(_ text: String) -> [[String]] {
    let t = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    return lines(t).compactMap { l in
      if l.trimmingCharacters(in: .whitespaces).isEmpty { return nil }
      return l.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    }
  }
}

// MARK: - The dictionary

/// CMUdict in memory: sorted words, each with its pronunciations. Immutable, so safe to share.
///
/// Index file (`cmudict.idx`, little-endian), version 1:
/// ```
///  0  magic "MARGPRON"                     8 bytes
///  8  version (1)                          UInt32
/// 12  word count W                         UInt32
/// 16  pronunciation count P                UInt32
/// 20  word bytes B                         UInt32
/// 24  phone bytes H                        UInt32
/// 28  reserved (0)                         UInt32
/// 32  SHA-256 of the source cmudict.dict   32 bytes
/// 64  word lengths                         W × UInt8
///     pronunciations per word              W × UInt8
///     phones per pronunciation             P × UInt8
///     words, UTF-8, sorted bytewise        B bytes
///     phone codes (Phone.code)             H bytes
/// end SHA-256 of every byte before it      32 bytes
/// ```
public final class PronouncingDictionary: Sendable {
  public static let defaultIndexPath = "/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.idx"
  public static let defaultSourcePath = "/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.dict"
  static let magic = Array("MARGPRON".utf8)
  public static let indexVersion: UInt32 = 1
  static let headerSize = 64

  /// SHA-256 (hex) of the cmudict.dict this was built from.
  public let sourceSHA256: String
  public let wordCount: Int
  public let pronunciationCount: Int

  let sourceHash: [UInt8]
  let wordStart: [Int]    // wordCount + 1 offsets into wordBytes
  let wordBytes: [UInt8]
  let pronFirst: [Int]    // wordCount + 1 indexes into phoneStart
  let phoneStart: [Int]   // pronunciationCount + 1 offsets into phoneBytes
  let phoneBytes: [UInt8]
  /// The longest word, in bytes. Nothing longer can be in the dictionary (bounds the estimator's word-split step).
  let maxWordLength: Int

  // MARK: Building

  /// Parses cmudict.dict text: `word PH1 PH0 …`, variants `word(2)`, `# comments`, `;;;` comment lines.
  /// Words are lowercased and sorted bytewise; variants keep their number order; exact repeats are dropped.
  public static func parse(_ text: String) throws -> [(word: String, pronunciations: [Pronunciation])] {
    var byWord: [String: [(variant: Int, order: Int, codes: [UInt8])]] = [:]
    var order = 0
    var lineNo = 0
    for rawLine in PlainText.lines(text) {
      lineNo += 1
      var line = rawLine
      if line.hasPrefix(";;;") { continue }
      if let h = line.firstIndex(of: "#") { line = line[..<h] }
      let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
      if tokens.isEmpty { continue }
      guard tokens.count >= 2 else { throw PronounceError.badLine(lineNo, String(rawLine)) }
      var word = tokens[0].lowercased()
      var variant = 1
      if word.hasSuffix(")"), let open = word.lastIndex(of: "(") {
        guard let v = Int(word[word.index(after: open)..<word.index(before: word.endIndex)]), v >= 1 else {
          throw PronounceError.badLine(lineNo, String(rawLine))
        }
        variant = v
        word = String(word[..<open])
      }
      guard !word.isEmpty else { throw PronounceError.badLine(lineNo, String(rawLine)) }
      var codes: [UInt8] = []
      codes.reserveCapacity(tokens.count - 1)
      for t in tokens.dropFirst() {
        guard let c = Phone.codeForSymbol[String(t)] else { throw PronounceError.badLine(lineNo, String(rawLine)) }
        codes.append(c)
      }
      byWord[word, default: []].append((variant, order, codes))
      order += 1
    }
    let words = byWord.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    return words.map { w in
      var seen = Set<[UInt8]>()
      let prons = byWord[w]!.sorted { ($0.variant, $0.order) < ($1.variant, $1.order) }
        .filter { seen.insert($0.codes).inserted }
        .map { Pronunciation(valid: $0.codes) }
      return (w, prons)
    }
  }

  /// Builds the dictionary from cmudict.dict text. `sourceData` (default: the text's UTF-8) is what gets hashed.
  public convenience init(dictText: String, sourceData: Data? = nil) throws {
    let data = sourceData ?? Data(dictText.utf8)
    try self.init(entries: try PronouncingDictionary.parse(dictText), sourceHash: Array(SHA256.hash(data: data)))
  }

  /// Reads and parses a cmudict.dict file.
  public convenience init(dictURL: URL) throws {
    let data = try Data(contentsOf: dictURL)
    guard let text = String(data: data, encoding: .utf8) else { throw PronounceError.badLine(0, "not UTF-8") }
    try self.init(dictText: text, sourceData: data)
  }

  init(entries: [(word: String, pronunciations: [Pronunciation])], sourceHash: [UInt8]) throws {
    var ws = [0], wb: [UInt8] = [], pf = [0], ps = [0], pb: [UInt8] = []
    var longest = 0
    for (w, prons) in entries {
      let u = Array(w.utf8)
      guard u.count <= 255, prons.count <= 255, prons.allSatisfy({ $0.codes.count <= 255 }) else { throw PronounceError.tooLong(w) }
      wb += u; ws.append(wb.count)
      longest = max(longest, u.count)
      for p in prons { pb += p.codes; ps.append(pb.count) }
      pf.append(ps.count - 1)
    }
    self.sourceHash = sourceHash
    sourceSHA256 = sourceHash.map { String(format: "%02x", $0) }.joined()
    wordCount = entries.count
    pronunciationCount = ps.count - 1
    wordStart = ws; wordBytes = wb; pronFirst = pf; phoneStart = ps; phoneBytes = pb
    maxWordLength = longest
  }

  // MARK: The index file

  /// The binary index (format above).
  public func indexData() -> Data {
    var d = Data()
    d.reserveCapacity(PronouncingDictionary.headerSize + 2 * wordCount + pronunciationCount + wordBytes.count + phoneBytes.count + 32)
    func u32(_ v: Int) { var x = UInt32(v).littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
    d.append(contentsOf: PronouncingDictionary.magic)
    u32(Int(PronouncingDictionary.indexVersion)); u32(wordCount); u32(pronunciationCount); u32(wordBytes.count); u32(phoneBytes.count); u32(0)
    d.append(contentsOf: sourceHash)
    d.append(contentsOf: (0..<wordCount).map { UInt8(wordStart[$0 + 1] - wordStart[$0]) })
    d.append(contentsOf: (0..<wordCount).map { UInt8(pronFirst[$0 + 1] - pronFirst[$0]) })
    d.append(contentsOf: (0..<pronunciationCount).map { UInt8(phoneStart[$0 + 1] - phoneStart[$0]) })
    d.append(contentsOf: wordBytes)
    d.append(contentsOf: phoneBytes)
    d.append(contentsOf: Array(SHA256.hash(data: d)))
    return d
  }

  public func writeIndex(to url: URL) throws { try indexData().write(to: url, options: .atomic) }

  /// Reads an index written by `indexData()`. Checks magic, version, sizes and the trailing hash; then the structure
  /// the lookups rely on, since the hash only proves the file is consistent with itself: every word non-empty, words
  /// sorted bytewise with no repeats (binary search), every word with at least one pronunciation and every
  /// pronunciation with at least one phone (callers read the first one), every phone code valid.
  public init(indexData d: Data) throws {
    let h = PronouncingDictionary.headerSize
    guard d.count >= h + 32 else { throw PronounceError.badIndex("too short (\(d.count) bytes)") }
    let bytes = [UInt8](d)
    guard Array(bytes[0..<8]) == PronouncingDictionary.magic else { throw PronounceError.badIndex("not a Marginalia pronunciation index") }
    func u32(_ at: Int) -> Int { Int(UInt32(bytes[at]) | UInt32(bytes[at + 1]) << 8 | UInt32(bytes[at + 2]) << 16 | UInt32(bytes[at + 3]) << 24) }
    let version = u32(8)
    guard version == Int(PronouncingDictionary.indexVersion) else { throw PronounceError.badIndex("version \(version), this build reads \(PronouncingDictionary.indexVersion)") }
    let w = u32(12), p = u32(16), b = u32(20), ph = u32(24)
    let expected = h + 2 * w + p + b + ph + 32
    guard bytes.count == expected else { throw PronounceError.badIndex("size \(bytes.count), header says \(expected)") }
    let body = bytes.count - 32
    let stored = Array(bytes[body...])
    let actual = bytes.withUnsafeBufferPointer { Array(SHA256.hash(data: UnsafeRawBufferPointer(rebasing: UnsafeRawBufferPointer($0)[0..<body]))) }
    guard stored == actual else { throw PronounceError.badIndex("checksum mismatch (damaged file)") }

    var ws = [Int](repeating: 0, count: w + 1), pf = [Int](repeating: 0, count: w + 1), ps = [Int](repeating: 0, count: p + 1)
    var o = h
    for i in 0..<w { ws[i + 1] = ws[i] + Int(bytes[o + i]) }
    o += w
    for i in 0..<w { pf[i + 1] = pf[i] + Int(bytes[o + i]) }
    o += w
    for i in 0..<p { ps[i + 1] = ps[i] + Int(bytes[o + i]) }
    o += p
    guard ws[w] == b, pf[w] == p, ps[p] == ph else { throw PronounceError.badIndex("section lengths don't add up") }
    let wb = Array(bytes[o..<(o + b)]); o += b
    let pb = Array(bytes[o..<(o + ph)])
    let valid = Phone.validCode
    guard pb.allSatisfy({ valid[Int($0)] }) else { throw PronounceError.badIndex("invalid phone code") }
    var longest = 0
    for i in 0..<w {
      guard ws[i + 1] > ws[i] else { throw PronounceError.badIndex("word \(i) is empty") }
      guard pf[i + 1] > pf[i] else { throw PronounceError.badIndex("word \(i) has no pronunciation") }
      longest = max(longest, ws[i + 1] - ws[i])
    }
    for i in 0..<p where ps[i + 1] == ps[i] { throw PronounceError.badIndex("pronunciation \(i) has no phones") }
    let sorted = wb.withUnsafeBufferPointer { u -> Bool in
      var i = 1
      while i < w {
        let a = UnsafeBufferPointer(rebasing: u[ws[i - 1]..<ws[i]]), c = UnsafeBufferPointer(rebasing: u[ws[i]..<ws[i + 1]])
        if !a.lexicographicallyPrecedes(c) { return false }
        i += 1
      }
      return true
    }
    guard sorted else { throw PronounceError.badIndex("words not sorted, or repeated") }

    sourceHash = Array(bytes[32..<64])
    sourceSHA256 = sourceHash.map { String(format: "%02x", $0) }.joined()
    wordCount = w; pronunciationCount = p
    wordStart = ws; wordBytes = wb; pronFirst = pf; phoneStart = ps; phoneBytes = pb
    maxWordLength = longest
  }

  public convenience init(indexURL: URL) throws {
    try self.init(indexData: try Data(contentsOf: indexURL, options: .mappedIfSafe))
  }

  /// Builds `indexURL` from `dictURL` and returns the dictionary.
  @discardableResult
  public static func buildIndex(from dictURL: URL, to indexURL: URL) throws -> PronouncingDictionary {
    let d = try PronouncingDictionary(dictURL: dictURL)
    try d.writeIndex(to: indexURL)
    return d
  }

  /// SHA-256 (hex) of a file, to check an index against its source.
  public static func sha256Hex(of url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
  }

  // MARK: Lookup

  /// One form to try for a raw word. `possessive`: made by dropping the apostrophe of a final *s'* / *x'* / *z'*, so
  /// it is refused when a dropped *t* would also make a word (*jus'*, *las'*). `soundedFinalE`: made by folding a final
  /// *é* / *ë* (*café*, *Zoë*); only pronunciations ending in that vowel (then this many of S, Z, D) are kept.
  struct Key: Equatable {
    let text: String
    var possessive = false
    var soundedFinalE: Int? = nil
  }

  /// The forms tried for a raw word, in order. Words CMUdict doesn't have are never matched to a different word,
  /// so an apostrophe at a word's edge is only removed where that can't change the pronunciation:
  /// - lowercased; U+2010, U+2011, U+2212 read as "-", soft hyphens removed; surrounding punctuation stripped with
  ///   apostrophes kept, so CMUdict's own *'tis*, *'em*, *goin'*, *dogs'* are found as written.
  /// - U+2018 before the word is an opening quotation mark (typeset text uses U+2019 for the apostrophe, and the editor
  ///   has smart quotes off): *‘Gain* → *gain*, *‘night’* → *night*. Only if that isn't a word is it read as an
  ///   apostrophe (*‘twas* → *'twas*). Other apostrophe-like marks (U+2019, U+02BC, U+2032, `, ´) are apostrophes.
  /// - Paired quotes round a word (*'night'*) are stripped, and a leading apostrophe (*'Hello*, an opening quote or a
  ///   front elision such as *'bout*, where the letters left are the word spoken). Not when one letter would be left
  ///   (*'n'* is *and*, not the letter n), except the words *a*, *i*, *o*.
  /// - A trailing apostrophe is an elision mark (*th'*, *fallin'*, *t'*), so it is kept and the word stays unknown;
  ///   except after s, x or z (a possessive, *dogs'*), and not even then when a dropped t would make a word (*jus'*).
  /// - Then only whitespace trimmed (abbreviations such as *a.m.*).
  /// - Last, each form with its diacritics folded (CMUdict is ASCII: *naïve* → *naive*, *café* → *cafe*); a folded
  ///   sounded final *é* / *ë* must still be a vowel in the pronunciation (*résumé* takes resume's R EH1 Z AH0 M EY2,
  ///   never the verb; *rosé* doesn't match *rose*).
  public static func lookupKeys(_ raw: String) -> [String] { keys(raw).map(\.text) }

  static func keys(_ raw: String) -> [Key] {
    let t = canonical(raw.lowercased()).trimmingCharacters(in: .whitespacesAndNewlines)
    var out: [Key] = []
    func add(_ k: Key) { if !k.text.isEmpty && !out.contains(where: { $0.text == k.text }) { out.append(k) } }
    // An opening quotation mark: a U+2018 among the punctuation before the first letter or digit.
    let sc = t.unicodeScalars
    let lead = sc.firstIndex(where: { CharacterSet.alphanumerics.contains($0) }) ?? sc.endIndex
    if sc[..<lead].contains("\u{2018}") {
      var q = String.UnicodeScalarView()
      for j in sc.indices { q.append(j < lead && sc[j] == "\u{2018}" ? "\u{E000}" : sc[j]) }
      edgeKeys(straighten(String(q)), opened: true).forEach(add)
    }
    let a = straighten(t)
    edgeKeys(a, opened: false).forEach(add)
    add(Key(text: a))
    for k in out where k.text.unicodeScalars.contains(where: { !$0.isASCII }) {
      add(Key(text: fold(k.text), possessive: k.possessive, soundedFinalE: soundedFinalE(k.text)))
    }
    return out
  }

  /// Keys from one reading of the token (apostrophes already straightened). `opened`: an opening quotation mark was
  /// turned into U+E000, so it is trimmed with the other punctuation.
  static func edgeKeys(_ s: String, opened: Bool) -> [Key] {
    let edge = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'")).inverted
    let core = Substring(s.trimmingCharacters(in: edge))
    func word(_ x: Substring) -> Bool {
      !x.isEmpty && x.first != "'" && x.last != "'" && (x.count >= 2 || x == "a" || x == "i" || x == "o")
    }
    if opened {
      // ‘word’ (the closing mark pairs with the opening one), or ‘word.
      let inner = core.hasSuffix("'") ? core.dropLast() : core
      return word(inner) ? [Key(text: String(inner))] : []
    }
    var out = [Key(text: String(core))]
    if core.count >= 3, core.hasPrefix("'"), core.hasSuffix("'") {
      let inner = core.dropFirst().dropLast()
      if word(inner) { out.append(Key(text: String(inner))) }
    } else if core.hasPrefix("'") {
      let rest = core.dropFirst()
      if word(rest) { out.append(Key(text: String(rest))) }
    } else if core.count >= 3, core.hasSuffix("'"), let c = core.dropLast().last, c == "s" || c == "x" || c == "z" {
      out.append(Key(text: String(core.dropLast()), possessive: true))
    }
    return out
  }

  /// The main normalised form: lowercased, apostrophes straightened, surrounding punctuation stripped.
  public static func normalize(_ raw: String) -> String { lookupKeys(raw).first ?? "" }

  static let apostropheMarks: Set<Unicode.Scalar> = ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "\u{0060}", "\u{00B4}"]

  static func straighten(_ s: String) -> String {
    guard s.unicodeScalars.contains(where: apostropheMarks.contains) else { return s }
    var out = String.UnicodeScalarView()
    for u in s.unicodeScalars { out.append(apostropheMarks.contains(u) ? "'" : u) }
    return String(out)
  }

  /// Unicode hyphens and the minus sign read as "-" (CMUdict writes *x-ray*, *co-op*); soft hyphens are invisible.
  static func canonical(_ s: String) -> String {
    let marks: Set<Unicode.Scalar> = ["\u{00AD}", "\u{2010}", "\u{2011}", "\u{2212}"]
    guard s.unicodeScalars.contains(where: marks.contains) else { return s }
    var out = String.UnicodeScalarView()
    for u in s.unicodeScalars where u != "\u{00AD}" { out.append(marks.contains(u) ? "-" : u) }
    return String(out)
  }

  /// Diacritics folded, and æ / œ spelled out: CMUdict has only ASCII spellings.
  static func fold(_ s: String) -> String {
    s.replacingOccurrences(of: "æ", with: "ae").replacingOccurrences(of: "œ", with: "oe")
      .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
  }

  static func hasDiacritic(_ c: Character) -> Bool {
    c.unicodeScalars.contains { !$0.isASCII } && String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US")) != String(c)
  }

  /// A word whose last accented letter is an e with an accent or diaeresis, followed only by e, s or d letters
  /// (*café*, *Zoë*, *fiancée*, *clichés*, *sautéed*): that e is sounded. Returns how many consonants follow it in
  /// speech (0, or 1 for a final s or d); nil if the word doesn't end that way.
  static func soundedFinalE(_ w: String) -> Int? {
    let cs = Array(w)
    guard let i = cs.lastIndex(where: hasDiacritic), "éèêë".contains(cs[i]) else { return nil }
    let after = cs[(i + 1)...]
    guard after.allSatisfy({ $0 == "e" || $0 == "s" || $0 == "d" }) else { return nil }
    let n = after.filter { $0 != "e" }.count
    return n <= 1 ? n : nil
  }

  /// Does a pronunciation end in a vowel followed by exactly `consonants` of S, Z, D?
  static func endsInVowel(_ p: Pronunciation, then consonants: Int) -> Bool {
    guard let v = p.codes.lastIndex(where: { $0 & 3 != 3 }) else { return false }
    let rest = p.codes[(v + 1)...]
    return rest.count == consonants && rest.allSatisfy { ["S", "Z", "D"].contains(Phone(valid: $0).base) }
  }

  /// Binary search for an exact (already normalised) key.
  func index(ofKey key: String) -> Int? {
    Array(key.utf8).withUnsafeBufferPointer { index(ofBytes: $0) }
  }

  /// The same, for a key given as UTF-8 bytes.
  func index(ofBytes q: UnsafeBufferPointer<UInt8>) -> Int? {
    return wordBytes.withUnsafeBufferPointer { wb -> Int? in
      var lo = 0, hi = wordCount
      while lo < hi {
        let mid = (lo + hi) / 2
        let s = wordStart[mid], e = wordStart[mid + 1]
        var c = 0
        var i = 0
        while i < q.count && s + i < e {
          if wb[s + i] != q[i] { c = wb[s + i] < q[i] ? -1 : 1; break }
          i += 1
        }
        if c == 0 { c = (e - s) == q.count ? 0 : ((e - s) < q.count ? -1 : 1) }
        if c == 0 { return mid }
        if c < 0 { lo = mid + 1 } else { hi = mid }
      }
      return nil
    }
  }

  /// A raw word resolved: the dictionary form, its position, and the pronunciations that apply (all of CMUdict's,
  /// in its order, except that a folded sounded final é / ë keeps only those ending in that vowel).
  struct Resolved { let word: String; let index: Int; let pronunciations: [Pronunciation] }

  func resolve(_ raw: String) -> Resolved? {
    for k in PronouncingDictionary.keys(raw) {
      guard let i = index(ofKey: k.text) else { continue }
      if k.possessive && index(ofKey: k.text + "t") != nil { continue }   // jus' / las': a dropped t, not a possessive
      var ps = pronunciations(at: i)
      if let n = k.soundedFinalE {
        ps = ps.filter { PronouncingDictionary.endsInVowel($0, then: n) }
        if ps.isEmpty { continue }
      }
      return Resolved(word: k.text, index: i, pronunciations: ps)
    }
    return nil
  }

  /// The dictionary form and position a raw word resolves to, or nil if CMUdict doesn't have it.
  public func lookup(_ raw: String) -> (word: String, index: Int)? { resolve(raw).map { ($0.word, $0.index) } }

  public func contains(_ word: String) -> Bool { resolve(word) != nil }

  /// The i-th word in sorted order.
  public func word(at i: Int) -> String { String(decoding: wordBytes[wordStart[i]..<wordStart[i + 1]], as: UTF8.self) }

  func pronunciations(at i: Int) -> [Pronunciation] {
    (pronFirst[i]..<pronFirst[i + 1]).map { Pronunciation(valid: Array(phoneBytes[phoneStart[$0]..<phoneStart[$0 + 1]])) }
  }

  /// Every pronunciation CMUdict lists (first = its main one), or nil for an unknown word.
  public func pronunciations(of word: String) -> [Pronunciation]? { resolve(word)?.pronunciations }

  /// Dictionary count (first pronunciation), else an estimate, else unknown.
  public func syllables(_ word: String) -> SyllableCount {
    if let p = pronunciations(of: word) { return .dictionary(p[0].syllableCount) }
    if let e = estimateSyllables(word) { return .estimate(e) }
    return .unknown
  }

  /// Stress per syllable of the first pronunciation. Nil for an unknown word: stress is never guessed.
  public func stressPattern(of word: String) -> [Stress]? { pronunciations(of: word)?.first?.stresses }

  /// True when the word is in CMUdict but none of its pronunciations has a vowel (*hmm* HH M, *shh* SH, *mm* M).
  /// Such a word has no syllables to count and no rhyme tail: flag it, don't show 0 (research/24 fix 7).
  public func hasNoVowel(_ word: String) -> Bool {
    guard let ps = pronunciations(of: word) else { return false }
    return !ps.contains(where: \.hasVowel)
  }

  /// A word looked up, with CMUdict entries that have no vowel flagged instead of counted as 0 syllables
  /// (research/24 fix 7). `syllables(_:)` is unchanged (it still gives `.dictionary(0)` for *hmm*), for callers
  /// written against research/21.
  public struct WordLookup: Hashable, Sendable {
    public enum Status: String, Sendable, Hashable {
      /// In CMUdict, with a vowel: `syllables` counts the first pronunciation that has one.
      case dictionary
      /// In CMUdict, but no pronunciation has a vowel (*hmm*, *shh*): `syllables` is nil. Not 0.
      case noVowel = "no-vowel"
      /// Not in CMUdict: `syllables` is the labelled estimate. Stress and rhyme are never guessed.
      case estimate
      /// Not in CMUdict and nothing to count (no letters, digits inside).
      case unknown
    }
    public let input: String
    /// The dictionary form, or the normalised input when the word isn't in CMUdict.
    public let word: String
    public let status: Status
    /// CMUdict's pronunciations, first = its main one (empty unless the word is in CMUdict).
    public let pronunciations: [Pronunciation]
    public let syllables: Int?
    /// The syllable count as `SyllableCount` (a no-vowel entry gives nil).
    public var syllableCount: SyllableCount? {
      switch status {
      case .dictionary: syllables.map(SyllableCount.dictionary)
      case .estimate: syllables.map(SyllableCount.estimate)
      case .noVowel: nil
      case .unknown: .unknown
      }
    }
  }

  /// Looks a word up: dictionary, no-vowel entry, estimate or unknown.
  public func lookupWord(_ raw: String) -> WordLookup {
    if let r = resolve(raw) {
      if let p = r.pronunciations.first(where: \.hasVowel) {
        return WordLookup(input: raw, word: r.word, status: .dictionary, pronunciations: r.pronunciations, syllables: p.syllableCount)
      }
      return WordLookup(input: raw, word: r.word, status: .noVowel, pronunciations: r.pronunciations, syllables: nil)
    }
    let norm = PronouncingDictionary.normalize(raw)
    if let e = estimateSyllables(raw) { return WordLookup(input: raw, word: norm, status: .estimate, pronunciations: [], syllables: e) }
    return WordLookup(input: raw, word: norm, status: .unknown, pronunciations: [], syllables: nil)
  }

  // MARK: Rhyme

  /// Research/21's class for a pair. Same word → identical. Either word unknown → unknown (never guessed).
  /// Several pronunciations → the closest class over every pair.
  public func rhyme(_ a: String, _ b: String) -> RhymeResult {
    let ra = resolve(a), rb = resolve(b)
    guard let la = ra, let lb = rb else {
      return RhymeResult(rhymeClass: .unknown, wordA: ra?.word ?? PronouncingDictionary.normalize(a),
                         wordB: rb?.word ?? PronouncingDictionary.normalize(b), pronunciationA: nil, pronunciationB: nil)
    }
    let pa = la.pronunciations, pb = lb.pronunciations
    if la.index == lb.index {
      return RhymeResult(rhymeClass: .identical, wordA: la.word, wordB: lb.word, pronunciationA: pa[0], pronunciationB: pb[0])
    }
    var best: (RhymeClass, Pronunciation, Pronunciation)?
    for x in pa {
      for y in pb {
        let c = Rhyme.classify(x.codes, y.codes)
        if best == nil || c.closeness < best!.0.closeness { best = (c, x, y) }
      }
    }
    return RhymeResult(rhymeClass: best!.0, wordA: la.word, wordB: lb.word, pronunciationA: best!.1, pronunciationB: best!.2)
  }

  public func rhymeClass(_ a: String, _ b: String) -> RhymeClass { rhyme(a, b).rhymeClass }

  /// research/21's flat rhyme lists, kept for comparison (the `rhymes` command). The panel the app shows is
  /// `RhymePanelModel` (research/24): ranked by a common-word table, junk and names hidden.
  /// Every other CMUdict word grouped by its closest class to `word`, capped at `limit` per group.
  /// Sorted by closeness in syllable count, then alphabetically; near rhymes first by how close their endings are
  /// (`Rhyme.codaDistance`).
  /// Abbreviations (words with "." or digits) are left out. Nil for an unknown word. A limit below 0 counts as 0.
  public func rhymes(for word: String, limit: Int = 60) -> RhymeGroups? {
    guard let hit = resolve(word) else { return nil }
    let qProns = hit.pronunciations
    let limit = max(0, limit)
    let qSyl = qProns[0].syllableCount
    struct Hit { let i: Int; let pron: Int; let qv: Int; let syl: Int; let coda: Double }
    var groups: [RhymeClass: [Hit]] = [:]
    phoneBytes.withUnsafeBufferPointer { pb in
      wordBytes.withUnsafeBufferPointer { wb in
        let qs = qProns.map { p in p.codes }
        for i in 0..<wordCount where i != hit.index {
          var skip = false
          for k in wordStart[i]..<wordStart[i + 1] { let c = wb[k]; if c == 46 || (c >= 48 && c <= 57) { skip = true; break } }
          if skip { continue }
          var best: (RhymeClass, Double, Int, Int)?   // class, coda distance, pron index, query variant
          for p in pronFirst[i]..<pronFirst[i + 1] {
            let cand = UnsafeBufferPointer(rebasing: pb[phoneStart[p]..<phoneStart[p + 1]])
            for (qv, q) in qs.enumerated() {
              let r = q.withUnsafeBufferPointer { Rhyme.classify($0, cand) }
              if r.0 == .none { continue }
              if best == nil || r.0.closeness < best!.0.closeness || (r.0 == best!.0 && r.codaDistance < best!.1) {
                best = (r.0, r.codaDistance, p, qv)
              }
            }
          }
          if let b = best {
            let syl = (phoneStart[b.2]..<phoneStart[b.2 + 1]).reduce(0) { $0 + (pb[$1] & 3 != 3 ? 1 : 0) }
            groups[b.0, default: []].append(Hit(i: i, pron: b.2, qv: b.3, syl: syl, coda: b.1))
          }
        }
      }
    }
    func finish(_ c: RhymeClass) -> [RhymeMatch] {
      let hs = groups[c] ?? []
      let named = hs.map { ($0, self.word(at: $0.i)) }
      let sorted = named.sorted { x, y in
        let (a, wa) = x, (b, wb) = y
        if c == .near && a.coda != b.coda { return a.coda < b.coda }
        if c != .identical {
          let da = abs(a.syl - qSyl), db = abs(b.syl - qSyl)
          if da != db { return da < db }
        }
        return wa.utf8.lexicographicallyPrecedes(wb.utf8)
      }
      return sorted.prefix(limit).map { h, w in
        RhymeMatch(word: w, syllables: h.syl, pronunciation: Pronunciation(valid: Array(phoneBytes[phoneStart[h.pron]..<phoneStart[h.pron + 1]])), queryVariant: h.qv)
      }
    }
    var totals: [RhymeClass: Int] = [:]
    for c in [RhymeClass.identical, .perfect, .near, .slant] { totals[c] = groups[c]?.count ?? 0 }
    return RhymeGroups(word: hit.word, pronunciations: qProns, identical: finish(.identical), perfect: finish(.perfect),
                       near: finish(.near), slant: finish(.slant), totals: totals)
  }
}

// MARK: - Syllable estimate for words CMUdict doesn't have

extension PronouncingDictionary {
  /// A syllable estimate for a word that isn't in CMUdict (also works on known words, for testing).
  /// Nil when there's nothing to count: no letters, or digits / symbols inside the word.
  ///
  /// How (tuned only on research/probes/pronounce-dev/estimator-dev.tsv, then frozen; changed after that only for
  /// review findings, never on probe words: accents, the -isms rule, linear time; dev score unchanged):
  /// 0. Accents that change the count are read before they are folded away: a diaeresis on a vowel after a vowel
  ///    starts a syllable (*naïve*, *Zoë*, *coöperate*), and a sounded final *é* / *ë* is not a silent e (*rosé*).
  /// 1. Hyphens split the word; the parts are counted separately and added.
  /// 2. Vowel-letter rules: vowel groups, split at hiatus pairs (*-ia*, *-io*, *-uo* …), after a vowel-final prefix
  ///    (*re-imagine*, *co-op*) and at the vowel-to-vowel breaks macOS hyphenation finds (*cre-at-ed*); silent *e*
  ///    at the end, before a suffix (*grace-less*, *binge-able*), *-es* and *-ed*; syllabic *-le* and *-ism*.
  /// 3. One dictionary rule: a part that starts with a known CMUdict word ending in a consonant + *e*, followed by a
  ///    consonant (*life|hack*, *live|streaming*), takes that word's syllables, plus the rules on the rest.
  ///    (A wider split into known words and affixes was tried on the dev set and did worse: CMUdict's many names
  ///    and rare words make false parts, e.g. *stay + cation*.)
  public func estimateSyllables(_ raw: String) -> Int? {
    SyllableEstimator.estimate(raw, maxKnown: maxWordLength) { [self] w in pronunciations(of: w)?.first?.syllableCount }
  }

  /// Steps 0–2 only, with no dictionary.
  public static func estimateSyllablesByRules(_ raw: String) -> Int? { SyllableEstimator.estimate(raw, known: nil) }

  /// macOS's hyphenation pieces for a lower-case word (en_US), as the estimator reads them (research/20 §A2): the
  /// estimator splits vowel pairs where these break. Public so self-tests can pin them: the hyphenation data isn't
  /// pinned across macOS versions, so a change shows up as a failing test (research/24 fix 8).
  public static func hyphenationPieces(_ word: String) -> [String] { SyllableEstimator.hyphenationPieces(word.lowercased()) }
}

enum SyllableEstimator {
  static func letters(_ raw: String) -> [String]? {
    var s = PronouncingDictionary.fold(accentBreaks(PronouncingDictionary.normalize(raw)))
    s = s.lowercased()
    var possessiveSibilant = false
    if s.hasSuffix("'s") {
      let stem = s.dropLast(2)
      possessiveSibilant = ["s", "x", "z", "ch", "sh", "ce", "ge", "se", "ze"].contains { stem.hasSuffix($0) }
      s = String(stem) + (possessiveSibilant ? "es" : "s")
    }
    s = s.replacingOccurrences(of: "'", with: "")
    let parts = s.split(whereSeparator: { $0 == "-" || $0 == "\u{2010}" || $0 == "\u{2011}" }).map(String.init)
    guard !parts.isEmpty, parts.allSatisfy({ p in !p.isEmpty && p.unicodeScalars.allSatisfy { $0.value >= 97 && $0.value <= 122 } }) else { return nil }
    return parts
  }

  /// Step 0, on the unfolded word: a "-" before a diaeresis vowel that follows a vowel (*na-ïve*, *Zo-ë*; not
  /// *Müller*), and a sounded final é / ë (with any e, s or d after it) spelled "ay", which the rules count as one
  /// syllable and never as a silent e (*rosé* → *rosay*, *clichés* → *clichays*, *Brontë* → *brontay*).
  static func accentBreaks(_ w: String) -> String {
    guard w.unicodeScalars.contains(where: { !$0.isASCII }) else { return w }
    var cs: [Character] = []
    for c in w {
      if let p = cs.last, hasDiaeresis(c), "aeiouy".contains(PronouncingDictionary.fold(String(p))) { cs.append("-") }
      cs.append(c)
    }
    if PronouncingDictionary.soundedFinalE(String(cs)) != nil, let i = cs.lastIndex(where: PronouncingDictionary.hasDiacritic) {
      let tail = cs[(i + 1)...].filter { $0 != "e" }
      cs = Array(cs[..<i]) + ["a", "y"] + tail
    }
    return String(cs)
  }

  static func hasDiaeresis(_ c: Character) -> Bool {
    String(c).decomposedStringWithCanonicalMapping.unicodeScalars.contains { $0.value == 0x308 }
  }

  static func estimate(_ raw: String, maxKnown: Int = 0, known: ((String) -> Int?)?) -> Int? {
    guard let parts = letters(raw) else { return nil }
    return parts.reduce(0) { $0 + count($1, maxKnown: maxKnown, known: known) }
  }

  /// One hyphen-free part. Step 3 (two known words, the first ending in consonant + e), else the rules.
  /// `maxKnown`: the dictionary's longest word; a longer head or rest can't be known, so those cuts are skipped
  /// (keeps a long run of letters linear instead of building and looking up every prefix).
  static func count(_ w: String, maxKnown: Int, known: ((String) -> Int?)?) -> Int {
    let cs = Array(w)
    if let known, cs.count >= 7 {
      var cut = min(cs.count - 3, maxKnown)   // the rest keeps at least 3 letters; the head has at least 4
      let lowest = max(4, cs.count - maxKnown)
      while cut >= lowest {
        if cs[cut - 1] == "e", !isVowelLetter(cs[cut - 2]), !isVowelLetter(cs[cut]),
           let k = known(String(cs[..<cut])), let r = known(String(cs[cut...])) {
          return k + r
        }
        cut -= 1
      }
    }
    return byRules(w)
  }

  static func isVowelLetter(_ c: Character) -> Bool { vowelLetters.contains(c) || c == "y" }

  // MARK: Hyphenation

  /// CFLocale is immutable, so sharing it across threads is safe.
  nonisolated(unsafe) static let hyphenLocale: CFLocale = CFLocaleCreate(nil, CFLocaleIdentifier("en_US" as CFString))

  /// macOS's hyphenation break points (offsets into the word), first to last.
  static func hyphenBreaks(_ w: String) -> [Int] {
    let s = w as CFString
    let n = CFStringGetLength(s)
    var out: [Int] = []
    var idx = n
    while idx > 0 {
      let b = CFStringGetHyphenationLocationBeforeIndex(s, idx, CFRange(location: 0, length: n), 0, hyphenLocale, nil)
      if b == kCFNotFound || b <= 0 || b >= idx { break }
      out.append(b); idx = b
    }
    return out.reversed()
  }

  /// The word cut at macOS's hyphenation points (research/20 §A2). Typesetting breaks, not syllables.
  static func hyphenationPieces(_ w: String) -> [String] {
    let cs = Array(w)
    var out: [String] = [], prev = 0
    for b in hyphenBreaks(w) where b > prev && b < cs.count { out.append(String(cs[prev..<b])); prev = b }
    out.append(String(cs[prev...]))
    return out
  }

  // MARK: Vowel rules

  static let vowelLetters: Set<Character> = ["a", "e", "i", "o", "u"]
  /// Prefixes ending in a vowel that keep their own syllable before another vowel (*re-imagine*, *co-op*, *micro-aggression*).
  static let vowelPrefixes = ["micro", "macro", "electro", "neuro", "hydro", "photo", "proto", "pseudo", "auto",
                              "anti", "semi", "multi", "poly", "mono", "techno", "crypto", "re", "de", "pre", "pro", "co", "bi", "tri"]
  /// Suffixes after which a stem's final e is silent.
  static let vowelSuffixes = ["able", "ably", "ible", "ibly", "ing", "ish", "ism", "ist", "ed", "er", "est", "en"]
  static let consonantSuffixes = ["ness", "less", "ful", "ment", "ly", "some", "ship", "hood", "wise"]

  static func byRules(_ w: String) -> Int {
    let s = Array(w)
    let n = s.count
    if n == 0 { return 0 }
    // Which letters are vowels: a e i o u; y unless word-initial or a glide before a vowel; u after q, and u after g
    // before e/i/a, is a consonant. Y before a vowel (research/24 fix 8): before i, a vowel after a consonant (-ying);
    // before a, e, o, u, a vowel after a consonant (cry|o, em|bry|o, hy|e|na, dry|ad), so the y + vowel hiatus pairs
    // below can run; but a glide where macOS hyphenation breaks right before it (court|yard, hal|yard), after n
    // (canyon, banyan; but any|one) and after a vowel + w (lawyer, sawyer).
    let breaks = hyphenBreaks(w)
    let breakBefore = Set(breaks)
    var vowel = [Bool](repeating: false, count: n)
    for i in 0..<n {
      let c = s[i]
      if vowelLetters.contains(c) { vowel[i] = true }
      if c == "y" {
        if i == 0 { vowel[i] = false }
        else if i + 1 < n, vowelLetters.contains(s[i + 1]) {
          let p = s[i - 1]
          if s[i + 1] == "i" { vowel[i] = !vowelLetters.contains(p) }
          else {
            let afterVowelW = p == "w" && i >= 2 && vowelLetters.contains(s[i - 2])
            let rest = String(s[(i + 1)...])
            let yOne = rest == "one" || rest == "ones"   // any|one, every|one
            vowel[i] = !vowelLetters.contains(p) && p != "y" && (p != "n" || yOne) && !afterVowelW && !breakBefore.contains(i)
          }
        }
        else { vowel[i] = !vowelLetters.contains(s[i - 1]) }
      }
    }
    // A compound's second part that starts with y is a glide (court|yard, mid|year, half|yearly, high|yield,
    // un|yielding, thank|you): y followed by a common y-word, alone or with an inflection, after a part with a vowel.
    if n >= 5 {
      for i in 2..<(n - 2) where s[i] == "y" && vowel[i] && s[..<i].contains(where: { vowelLetters.contains($0) }) {
        let rest = String(s[i...])
        if yWords.contains(where: { y in rest == y || (rest.hasPrefix(y) && yWordEndings.contains(String(rest.dropFirst(y.count)))) }) {
          vowel[i] = false
        }
      }
    }
    // The silent e of dye-, bye-, rye-, lye-, stye- before more letters (dye|ing, dye|able, bye|law, rye|grass,
    // dyes): one syllable, not y|e. Not before r (dy|er, dy|ers).
    for m in ["bye", "dye", "rye", "lye", "stye"] where n > m.count && w.hasPrefix(m) && s[m.count] != "r" {
      vowel[m.count - 1] = false
    }
    for i in 1..<n where s[i] == "u" {
      if s[i - 1] == "q" { vowel[i] = false } else if s[i - 1] == "g", i + 1 < n, "eia".contains(s[i + 1]) { vowel[i] = false }
    }
    func cons(_ i: Int) -> Bool { i >= 0 && i < n && !vowel[i] }
    let firstVowel = vowel.firstIndex(of: true) ?? n
    // Forced breaks between two vowel letters: from hyphenation, and after a vowel-final prefix. Not when the left
    // vowel is a silent e before a vowel suffix (binge|able, like|able).
    var forced = Set<Int>()   // a break before index k
    for b in breaks where b > 0 && b < n && vowel[b - 1] && vowel[b] {
      let rest = String(s[b..<min(n, b + 4)])   // the longest vowel suffix has 4 letters
      let syllabicLe = b >= 2 && s[b - 2] == "l" && cons(b - 3)
      let silentE = s[b - 1] == "e" && cons(b - 2) && !syllabicLe && firstVowel < b - 2
        && vowelSuffixes.contains { rest.hasPrefix($0) }
      if !silentE { forced.insert(b) }
    }
    for p in vowelPrefixes where n >= p.count + 3 && w.hasPrefix(p) {
      let k = p.count
      if vowel[k - 1] && vowel[k] { forced.insert(k) }
      break
    }
    var count = 0
    var i = 0
    while i < n {
      if !vowel[i] { i += 1; continue }
      var j = i
      while j + 1 < n && vowel[j + 1] { j += 1 }
      count += 1
      var k = i
      while k < j {
        if forced.contains(k + 1) || hiatus(s, k, groupStart: i, groupEnd: j) { count += 1 }
        k += 1
      }
      i = j + 1
    }
    // Silent e inside the word before a consonant suffix: vowel + consonant + e + -less/-ness/-ment/… (graceless).
    if n >= 6 {
      for k in 2..<(n - 2) where s[k] == "e" && cons(k - 1) && vowel[k - 2] && cons(k + 1) {
        let rest = String(s[(k + 1)..<min(n, k + 5)])   // the longest consonant suffix has 4 letters
        if consonantSuffixes.contains(where: { rest.hasPrefix($0) }) { count -= 1 }
      }
    }
    // Word-final adjustments.
    if n >= 3, s[n - 1] == "e", cons(n - 2), count > 1 {
      let syllabicLe = (s[n - 2] == "l" || s[n - 2] == "r") && cons(n - 3) && s[n - 3] != s[n - 2]
      if !syllabicLe && !w.hasSuffix("phe") { count -= 1 }
    } else if n >= 4, w.hasSuffix("es"), cons(n - 3), count > 1 {
      let syllabic = s[n - 3] == "l" && cons(n - 4) && s[n - 4] != "l"
      let sibilant = ["ses", "xes", "zes", "ces", "ges", "ches", "shes"].contains { w.hasSuffix($0) }
      if !syllabic && !sibilant { count -= 1 }
    } else if n >= 4, w.hasSuffix("ed"), cons(n - 3), count > 1 {
      let sounded = s[n - 3] == "t" || s[n - 3] == "d"
      let syllabic = s[n - 3] == "l" && cons(n - 4) && s[n - 4] != "l"
      if !sounded && !syllabic { count -= 1 }
    }
    // Syllabic -sm (prism, spasm) and its plural -sms: the s of -sm, then a vowel before it.
    let smS = w.hasSuffix("sms") ? n - 3 : (w.hasSuffix("sm") ? n - 2 : -1)
    if smS > 0, vowel[smS - 1] { count += 1 }
    // every- in a compound is two syllables, ev'ry, as CMUdict has it in everyone, everything, everywhere.
    if n > 5 && w.hasPrefix("every") && count > 2 { count -= 1 }
    return max(count, 1)
  }

  /// Common words that start with y, for compounds whose second part is one (*mid|year*, *court|yard*, *thank|you*).
  static let yWords = ["year", "yard", "you", "your", "yours", "young", "yield", "yell", "yellow", "yoke", "york", "yarn", "yawn"]
  /// What may follow such a word in a compound: nothing, or an inflection (*midyears*, *halfyearly*, *unyielding*).
  static let yWordEndings: Set<String> = ["s", "ly", "ing", "ed", "er", "ers", "ings"]

  /// Does the vowel pair s[k], s[k+1] (inside one vowel group) belong to two syllables?
  static func hiatus(_ s: [Character], _ k: Int, groupStart: Int, groupEnd: Int) -> Bool {
    let a = s[k], b = s[k + 1], n = s.count
    let before: Character? = k > 0 ? s[k - 1] : nil
    let beforeBefore: Character? = k > 1 ? s[k - 2] : nil
    // What follows the pair: only its length and first two letters are ever needed (keeps long vowel runs linear).
    let restCount = n - (k + 2)
    let after = restCount > 0 ? String(s[(k + 2)..<min(n, k + 4)]) : ""
    // i + vowel after c, t, s, g, x, sh: one syllable (-tion, -cial, -sion, -gion, -cious, fuchsia, -tient).
    func palatal(_ allowX: Bool) -> Bool {
      guard k == groupStart, let p = before else { return false }
      if "ctsg".contains(p) { return true }
      if allowX && p == "x" { return true }
      return p == "h" && beforeBefore == "s"
    }
    switch (a, b) {
    case ("i", "a"): return !palatal(false)
    case ("i", "o"), ("i", "u"): return !palatal(true)
    case ("i", "i"), ("a", "o"), ("y", "i"), ("y", "a"), ("y", "o"): return true
    case ("y", "e"):
      // hy|e|na, fly|er, poly|ester; but a final -ye, -yes, -yed is one syllable (rye, dyes, dyed, goodbye)
      return !(restCount == 0 || (restCount == 1 && (after == "s" || after == "d")))
    case ("e", "o"): return !(before.map { "gc".contains($0) } ?? false)
    case ("u", "a"), ("u", "o"): return true
    case ("u", "e"):
      // fluent, cruel, duet; not blue, blues, glued
      return !(restCount == 0 || (restCount == 1 && (after == "s" || after == "d" || after == "r")))
    case ("u", "i"): return ["ty", "d", "n", "st", "sm"].contains { after.hasPrefix($0) }
    case ("i", "e"):
      if palatal(false) { return false }
      return ["r", "st", "t", "nt", "nc"].contains { after.hasPrefix($0) } && !after.hasPrefix("rr")
    case ("a", "i"): return restCount == 1 && after == "c"   // -aic: trochaic, mosaic
    default: return false
    }
  }
}
