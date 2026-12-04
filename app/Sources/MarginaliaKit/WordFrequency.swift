import Foundation

// Phase D (research/24 fix 3): the common-word table the rhyme panel ranks by. Built from LOCAL data only by
// tools/build-wordfreq.swift: word counts from a fixed sample of the local Project Gutenberg ZIM (public-domain
// texts), how often each word is capitalised mid-sentence (its "name ratio"), and whether /usr/share/dict/words
// lists it in lower case or only capitalised. The table is data, not code: it lives outside the repo, in
// /Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/ (README.md there says how it was sampled).
//
// File format (wordfreq.tsv, UTF-8): lines starting "#" are metadata ("# tokens\t<n>", "# books\t<n>",
// "# sample\t<text>", …); every other line is
//   word \t count \t books \t mid \t midcap \t lead \t dict [\t hyph \t ital \t foreign \t abbr \t plainbooks \t lowbooks]
// count = occurrences in the sample; books = sampled books it occurs in; mid = occurrences not at the start of a
// sentence or line; midcap = those of them capitalised; lead = occurrences right after an apostrophe that follows
// a non-letter (elided forms such as 'mong, 'tis are counted under the bare word); dict = L (lower-case entry in the
// word list), C (only a capitalised entry, usually a name), - (not in the word list).
// The six context columns are optional (a 7-column table has none, and the rules that need them are skipped). They
// split the uses by where they stand: hyph = joined to another word by a hyphen (criss-cross); ital = a one- or
// two-word italic run (a foreign word, a title, emphasis); foreign = inside a Latin, French, German, Spanish or
// Italian stretch; abbr = before a full stop that doesn't end a sentence (lat. 40); the rest are plain uses, in
// running English. plainbooks and lowbooks = books with a plain use, and books with a plain use in lower case.
// Every row has 7 columns, or every row 13. Rows sorted bytewise by word (sorted here if they aren't).

public final class WordFrequencyTable: Sendable {
  public static let defaultPath = "/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/wordfreq.tsv"

  /// How /usr/share/dict/words lists a word.
  public enum DictMark: UInt8, Sendable {
    case absent = 0, lowercase = 1, capitalOnly = 2
  }

  public struct Entry: Hashable, Sendable {
    public let count: Int, books: Int, mid: Int, midcap: Int, lead: Int
    public let dict: DictMark
    /// Context counts (see the file format). All 0, with `hasContext` false, when the table has no context columns.
    public let hyph: Int, ital: Int, foreign: Int, abbr: Int, plainBooks: Int, lowBooks: Int
    public let hasContext: Bool

    public init(count: Int, books: Int, mid: Int, midcap: Int, lead: Int, dict: DictMark, hyph: Int = 0, ital: Int = 0,
                foreign: Int = 0, abbr: Int = 0, plainBooks: Int = 0, lowBooks: Int = 0, hasContext: Bool = false) {
      self.count = count; self.books = books; self.mid = mid; self.midcap = midcap; self.lead = lead; self.dict = dict
      self.hyph = hyph; self.ital = ital; self.foreign = foreign; self.abbr = abbr; self.plainBooks = plainBooks
      self.lowBooks = lowBooks; self.hasContext = hasContext
    }

    /// Share of mid-sentence occurrences that are capitalised; nil with no mid-sentence occurrence.
    public var nameRatio: Double? { mid > 0 ? Double(midcap) / Double(mid) : nil }
    /// Share of occurrences right after an apostrophe (high for elided forms: *'mong* 0.72, *'tis* 0.95).
    public var leadRatio: Double { count > 0 ? Double(lead) / Double(count) : 0 }
    /// Plain uses: in running English, not hyphen-joined, italic, foreign or before an abbreviation's full stop
    /// (the count itself when the table has no context columns).
    public var plain: Int { hasContext ? max(0, count - hyph - ital - foreign - abbr) : count }
    /// A context count as a share of all uses.
    public func share(_ n: Int) -> Double { count > 0 ? Double(n) / Double(count) : 0 }
  }

  /// Word tokens in the sample (the denominator for per-million frequencies).
  public let tokens: Int
  /// Books in the sample.
  public let books: Int
  /// The "# sample" line, as written by the build tool.
  public let sample: String
  public var rowCount: Int { counts.count }
  /// True when the table has the six context columns.
  public let hasContext: Bool

  let wordStart: [Int]
  let wordBytes: [UInt8]
  let counts: [UInt32], bookCounts: [UInt32], mids: [UInt32], midcaps: [UInt32], leads: [UInt32]
  let marks: [UInt8]
  /// Per row, 6 values: hyph, ital, foreign, abbr, plainbooks, lowbooks. Empty without context columns.
  let context: [UInt32]

  public enum TableError: Error, CustomStringConvertible, Equatable {
    case badLine(Int, String)
    case noTokens
    public var description: String {
      switch self {
      case .badLine(let n, let l): "word-frequency table line \(n) not understood: \(l)"
      case .noTokens: "word-frequency table has no \"# tokens\" line (or it is 0)"
      }
    }
  }

  /// Parses the TSV (format above). Byte-level, so the full table (~440,000 rows) loads in a few tens of ms.
  public init(tsv data: Data) throws {
    let b = [UInt8](data)
    var ws = [0], wb: [UInt8] = [], c: [UInt32] = [], bk: [UInt32] = [], md: [UInt32] = [], mc: [UInt32] = [], le: [UInt32] = [], mk: [UInt8] = []
    var cx: [UInt32] = []
    var width = 0   // 7 or 13, set by the first row
    wb.reserveCapacity(b.count / 2)
    var tokens = 0, books = 0, sample = ""
    var i = 0, lineNo = 0
    if b.starts(with: [0xEF, 0xBB, 0xBF]) { i = 3 }
    while i < b.count {
      lineNo += 1
      var e = i
      while e < b.count && b[e] != 10 { e += 1 }
      var end = e
      if end > i && b[end - 1] == 13 { end -= 1 }
      defer { i = e + 1 }
      if end == i { continue }
      if b[i] == 35 {   // "#": metadata
        let line = String(decoding: b[i..<end], as: UTF8.self)
        let f = line.dropFirst().trimmingCharacters(in: .whitespaces).split(separator: "\t", omittingEmptySubsequences: false)
        if f.count >= 2 {
          switch f[0] {
          case "tokens": tokens = Int(f[1]) ?? 0
          case "books": books = Int(f[1]) ?? 0
          case "sample": sample = f.dropFirst().joined(separator: " ")
          default: break
          }
        }
        continue
      }
      // word \t count \t books \t mid \t midcap \t lead \t dict [\t hyph \t ital \t foreign \t abbr \t plainbooks \t lowbooks]
      var fields: [Range<Int>] = []
      var s = i
      for k in i...end where k == end || b[k] == 9 { fields.append(s..<k); s = k + 1 }
      if width == 0 && (fields.count == 7 || fields.count == 13) { width = fields.count }
      func num(_ r: Range<Int>) -> UInt32? {
        guard !r.isEmpty, r.count <= 10 else { return nil }
        var v: UInt64 = 0
        for k in r { guard b[k] >= 48 && b[k] <= 57 else { return nil }; v = v * 10 + UInt64(b[k] - 48) }
        return v <= UInt64(UInt32.max) ? UInt32(v) : nil
      }
      let bad = TableError.badLine(lineNo, String(decoding: b[i..<end], as: UTF8.self))
      guard fields.count == width, !fields[0].isEmpty, let n = num(fields[1]), let nb = num(fields[2]), let m = num(fields[3]),
            let mcap = num(fields[4]), mcap <= m, let ld = num(fields[5]), ld <= n, fields[6].count == 1 else { throw bad }
      let mark: UInt8
      switch b[fields[6].lowerBound] {
      case 76: mark = DictMark.lowercase.rawValue      // L
      case 67: mark = DictMark.capitalOnly.rawValue    // C
      case 45: mark = DictMark.absent.rawValue         // -
      default: throw bad
      }
      if width == 13 {
        var row: [UInt32] = []
        for f in fields[7..<13] { guard let v = num(f) else { throw bad }; row.append(v) }
        // The four context counts can't add up to more than the count; plainbooks ≤ books; lowbooks ≤ plainbooks.
        guard UInt64(row[0]) + UInt64(row[1]) + UInt64(row[2]) + UInt64(row[3]) <= UInt64(n), row[4] <= nb, row[5] <= row[4] else { throw bad }
        cx.append(contentsOf: row)
      }
      wb.append(contentsOf: b[fields[0]]); ws.append(wb.count)
      c.append(n); bk.append(nb); md.append(m); mc.append(mcap); le.append(ld); mk.append(mark)
    }
    guard tokens > 0 else { throw TableError.noTokens }
    // Sorted bytewise for the merge with CMUdict; sort (and drop repeats, keeping the first) if the file isn't.
    let rows = c.count
    var sorted = true
    wb.withUnsafeBufferPointer { u in
      var k = 1
      while k < rows {
        let a = UnsafeBufferPointer(rebasing: u[ws[k - 1]..<ws[k]]), z = UnsafeBufferPointer(rebasing: u[ws[k]..<ws[k + 1]])
        if !a.lexicographicallyPrecedes(z) { sorted = false; break }
        k += 1
      }
    }
    if !sorted {
      let order = (0..<rows).sorted { x, y in wb[ws[x]..<ws[x + 1]].lexicographicallyPrecedes(wb[ws[y]..<ws[y + 1]]) }
      var nws = [0], nwb: [UInt8] = [], nc: [UInt32] = [], nbk: [UInt32] = [], nmd: [UInt32] = [], nmc: [UInt32] = [], nle: [UInt32] = [], nmk: [UInt8] = []
      var ncx: [UInt32] = []
      var last: ArraySlice<UInt8>? = nil
      for r in order {
        let w = wb[ws[r]..<ws[r + 1]]
        if let l = last, l.elementsEqual(w) { continue }
        last = w
        nwb.append(contentsOf: w); nws.append(nwb.count)
        nc.append(c[r]); nbk.append(bk[r]); nmd.append(md[r]); nmc.append(mc[r]); nle.append(le[r]); nmk.append(mk[r])
        if width == 13 { ncx.append(contentsOf: cx[(r * 6)..<(r * 6 + 6)]) }
      }
      ws = nws; wb = nwb; c = nc; bk = nbk; md = nmd; mc = nmc; le = nle; mk = nmk; cx = ncx
    }
    self.tokens = tokens; self.books = books; self.sample = sample
    wordStart = ws; wordBytes = wb; counts = c; bookCounts = bk; mids = md; midcaps = mc; leads = le; marks = mk
    context = cx; hasContext = width == 13
  }

  public convenience init(url: URL) throws {
    try self.init(tsv: try Data(contentsOf: url, options: .mappedIfSafe))
  }

  /// A table row.
  func entry(at r: Int) -> Entry {
    let dict = DictMark(rawValue: marks[r]) ?? .absent
    guard hasContext else {
      return Entry(count: Int(counts[r]), books: Int(bookCounts[r]), mid: Int(mids[r]), midcap: Int(midcaps[r]), lead: Int(leads[r]), dict: dict)
    }
    let x = r * 6
    return Entry(count: Int(counts[r]), books: Int(bookCounts[r]), mid: Int(mids[r]), midcap: Int(midcaps[r]), lead: Int(leads[r]),
                 dict: dict, hyph: Int(context[x]), ital: Int(context[x + 1]), foreign: Int(context[x + 2]), abbr: Int(context[x + 3]),
                 plainBooks: Int(context[x + 4]), lowBooks: Int(context[x + 5]), hasContext: true)
  }

  func word(at r: Int) -> String { String(decoding: wordBytes[wordStart[r]..<wordStart[r + 1]], as: UTF8.self) }

  /// The row for a lower-case word, or nil (binary search).
  public func entry(_ word: String) -> Entry? {
    let q = Array(word.utf8)
    var lo = 0, hi = counts.count
    while lo < hi {
      let mid = (lo + hi) / 2
      let w = wordBytes[wordStart[mid]..<wordStart[mid + 1]]
      if w.elementsEqual(q) { return entry(at: mid) }
      if w.lexicographicallyPrecedes(q) { lo = mid + 1 } else { hi = mid }
    }
    return nil
  }

  /// Occurrences per million tokens of the sample.
  public func perMillion(_ count: Int) -> Double { perMillion(Double(count)) }
  public func perMillion(_ count: Double) -> Double { count * 1_000_000 / Double(tokens) }

  /// The frequency band: log-scaled, in half-decades of occurrences per million tokens.
  /// 0 unseen; 1 under 0.1 per million; 2 [0.1, 0.32); 3 [0.32, 1); 4 [1, 3.2); 5 [3.2, 10); 6 [10, 32);
  /// 7 [32, 100); 8 [100, 320); 9 [320, 1000); 10 at least 1000.
  public func band(count: Int) -> Int { band(usage: Double(count)) }
  public func band(usage: Double) -> Int {
    guard usage > 0 else { return 0 }
    return max(1, min(10, Int((2 * log10(perMillion(usage))).rounded(.down)) + 4))
  }

  /// How evenly a word is spread over the sampled books (0…1): the books it occurs in, over the books a word with its
  /// count would be expected to reach if its uses fell at random (Poisson), B(1 − e^(−count/B)) for B sampled books.
  /// About 1 for a word every writer uses; low for one concentrated in a few books: dialect spellings (*dat* 0.13,
  /// *thar* 0.15), one book's character names, abbreviations of reference works (*op* 0.10). Books differ in length,
  /// so this is an approximation.
  public func dispersion(_ e: Entry) -> Double {
    guard e.count > 0, books > 0 else { return 0 }
    let b = Double(books)
    let expected = b * (1 - exp(-Double(e.count) / b))
    return expected > 0 ? min(1, Double(e.books) / expected) : 0
  }

  /// The frequency the panel ranks by: the count weighted by its dispersion (Juilland's usage, U = D × F), so a word
  /// used across many books outranks one used as often in a few. Never above the count.
  public func usage(_ e: Entry) -> Double { Double(e.count) * dispersion(e) }

  /// The band of a word's usage (dispersion-weighted count).
  public func band(_ e: Entry) -> Int { band(usage: usage(e)) }

  /// The band on a continuous scale, for the rhyme panel's score: 2 log10(per million) + 4, so band b covers
  /// [b, b + 1); 0 unseen, and at least 0.5 when seen.
  public func level(usage: Double) -> Double {
    guard usage > 0 else { return 0 }
    return max(0.5, 2 * log10(perMillion(usage)) + 4)
  }

  /// A plain label for a band.
  public static func bandLabel(_ band: Int) -> String {
    switch band {
    case 9...: "very common"
    case 7...8: "common"
    case 5...6: "familiar"
    case 3...4: "uncommon"
    case 1...2: "rare"
    default: "unseen"
    }
  }

  /// For each CMUdict word (by its index), the table row with the same spelling, or -1. One merge pass: both lists
  /// are sorted bytewise.
  func rows(alignedTo d: PronouncingDictionary) -> [Int32] {
    var out = [Int32](repeating: -1, count: d.wordCount)
    var r = 0
    let rows = counts.count
    d.wordBytes.withUnsafeBufferPointer { dw in
      wordBytes.withUnsafeBufferPointer { tw in
        for i in 0..<d.wordCount {
          let a = UnsafeBufferPointer(rebasing: dw[d.wordStart[i]..<d.wordStart[i + 1]])
          while r < rows {
            let t = UnsafeBufferPointer(rebasing: tw[wordStart[r]..<wordStart[r + 1]])
            if t.lexicographicallyPrecedes(a) { r += 1; continue }
            if t.elementsEqual(a) { out[i] = Int32(r) }
            break
          }
        }
      }
    }
    return out
  }
}
