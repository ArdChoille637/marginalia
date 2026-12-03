// build-wordfreq.swift: the rhyme panel's common-word table (research/24, fix 3), built from LOCAL data only.
//
// Reads a fixed sample of English book pages from the local Project Gutenberg ZIM, counts lower-cased word
// frequencies, and records how often each word is capitalised NOT at the start of a sentence or line (its "name
// ratio"). Joins /usr/share/dict/words (Webster's Second, 1934): an entry spelled only with a capital is usually a name.
// No downloads, no models. Swift only; ZIM clusters are decompressed by /opt/homebrew/bin/zstd, as zimprobe does.
//
// Build and run (Command Line Tools only):
//   DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O tools/build-wordfreq.swift -o <scratch>/build-wordfreq
//   <scratch>/build-wordfreq                    # writes /Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/
//   <scratch>/build-wordfreq --count            # only counts the book entries (to fix the sample)
// Options: --zim <file.zim>  --out <dir>  --every N (default 30)  --words <file>  --workers N
//
// THE SAMPLE (fixed, so a rebuild gives the same table):
// - Book pages are ZIM entries in namespace C, MIME text/html, not redirects, whose URL ends in ".<digits>" (the
//   Gutenberg book number) and doesn't contain "_cover.". The ZIM lists them sorted by URL (title order).
// - Every Nth of them, starting with the first (k = 0, N, 2N, …). N = 30 by default.
// - Skipped, and counted as skipped: a page with fewer than 1,000 word tokens (not a book text), and a page that
//   isn't English (fewer than 12% of its tokens are among 16 common English function words).
// - Per page: text inside <body> only; <script>, <style> and <head> dropped; tags removed, entities decoded.
//   Gutenberg header and licence text is skipped (most pages in this ZIM have it removed already):
//   - everything before a START marker: "START OF THE/THIS PROJECT GUTENBERG", or the end of the old "small print"
//     licence that older texts put before the book ("*END*THE SMALL PRINT!", "END OF THE SMALL PRINT");
//   - everything from an END marker on: "END OF THE/THIS PROJECT GUTENBERG" and "END OF PROJECT GUTENBERG" (as in
//     "End of Project Gutenberg's …"), also when the marker is split across two blocks;
//   - any block that mentions "gutenberg", "pglaf", "literary archive foundation", "etext", "e-text", "small print",
//     "pgdp" or "proofreading team" (licence, foundation and production-credit paragraphs).
// - At most the first 200,000 word tokens of a page count, so one huge book can't dominate.
//
// TOKENS: runs of ASCII letters, with an apostrophe (' or U+2019) kept between two letters (don't, bright's).
// Hyphens and other punctuation split words. A run touching a non-ASCII letter (café, naïve) is dropped.
// Lower-cased for counting.
//
// CASE: a token is "at a start" when it opens a block (paragraph, line, heading, cell) or follows . ! or ?.
// Tokens not at a start are "mid" tokens; "midcap" counts those starting with a capital. All-capitals tokens
// (headings, emphasis) and blocks in title case (at least 60% of their words capitalised, e.g. titles and
// tables of contents) and h1–h6 headings add to the counts but not to mid / midcap.
// LEAD: "lead" counts tokens right after an apostrophe (' or U+2019) that follows a non-letter: elided forms such
// as 'mong, 'tis, 'em, which this tokenizer counts under the bare word (mong, tis, em). An opening quotation mark
// written as a straight ' also counts, so lead is a share to compare, not a clitic count.
// CONTEXT: every counted token falls in exactly one of these, checked in this order:
//   foreign = in a stretch that isn't English: a block of at least 4 tokens, or an italic run of at least 2, in which
//             under 4% of the tokens are common English words (ENGLISH_CONTEXT below) and at least 8% are common
//             Latin, French, German, Spanish or Italian function words (FOREIGN_CONTEXT): quoted Latin, French, German.
//             (A list, an index or a line of names has neither, and stays plain.);
//   hyph    = joined to a letter by a hyphen on either side (criss-cross, fleur-de-lis, to-morrow, semi-circle);
//   abbr    = followed by a full stop that doesn't end a sentence: the next character, after any spaces, is a
//             lower-case letter, a digit or , ; : ) (lat. 40, ibid., p. 3);
//   ital    = in an italic run (<i>, <em>) of 1 or 2 tokens (a foreign phrase, a title word, or emphasis);
//   plain   = anything else: running English text.
// plainbooks = books with at least one plain use; lowbooks = books with at least one plain use in lower case.
//
// OUTPUT (TSV, UTF-8, sorted bytewise by word; lines starting "#" are metadata):
//   word  count  books  mid  midcap  lead  dict  hyph  ital  foreign  abbr  plainbooks  lowbooks
//   count  = occurrences in the sample;  books = sampled books it occurs in;
//   mid / midcap = see CASE;  lead = see LEAD;  dict = L (lower-case entry in the word list), C (only a capitalised
//   entry, usually a name), - (not in the word list);  hyph / ital / foreign / abbr / plainbooks / lowbooks = see
//   CONTEXT (plain uses = count - hyph - ital - foreign - abbr).
// Rows: every word with count >= 2, plus every word-list entry (count may be 0).
import Darwin
import Foundation

// MARK: - Options

var zimPath = "/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim"
var outDir = "/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq"
var every = 30
var wordsPath = "/usr/share/dict/words"
var workers = 8
var countOnly = false
var verbose = false
var traceWords = Set<String>()
var traceMax = 20
do {
  var a = Array(CommandLine.arguments.dropFirst())
  while !a.isEmpty {
    let k = a.removeFirst()
    func val() -> String { guard !a.isEmpty else { fatalError("\(k) needs a value") }; return a.removeFirst() }
    switch k {
    case "--zim": zimPath = val()
    case "--out": outDir = val()
    case "--every": every = Int(val()) ?? 30
    case "--words": wordsPath = val()
    case "--workers": workers = max(1, Int(val()) ?? 8)
    case "--count": countOnly = true
    case "--verbose": verbose = true
    case "--trace": traceWords.insert(val().lowercased())
    case "--trace-max": traceMax = Int(val()) ?? 20
    default: fatalError("unknown option \(k)")
    }
  }
}
// --trace <word> (repeatable): logs, on stderr, up to --trace-max counted uses of the word with the page URL, the
// token's context category and the text around it (a development aid; the table written is the same).
func log(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

// MARK: - ZIM (read-only, memory-mapped)

let fd = open(zimPath, O_RDONLY)
guard fd >= 0 else { fatalError("can't open \(zimPath)") }
var st = stat()
fstat(fd, &st)
let fileSize = Int(st.st_size)
guard let base = mmap(nil, fileSize, PROT_READ, MAP_PRIVATE, fd, 0), base != MAP_FAILED else { fatalError("mmap failed") }
let zim = UnsafeRawPointer(base)
func u16(_ o: Int) -> Int { Int(UInt16(littleEndian: zim.loadUnaligned(fromByteOffset: o, as: UInt16.self))) }
func u32(_ o: Int) -> Int { Int(UInt32(littleEndian: zim.loadUnaligned(fromByteOffset: o, as: UInt32.self))) }
func u64(_ o: Int) -> Int { Int(UInt64(littleEndian: zim.loadUnaligned(fromByteOffset: o, as: UInt64.self))) }
func byte(_ o: Int) -> UInt8 { zim.load(fromByteOffset: o, as: UInt8.self) }
func cstring(_ o: Int) -> (String, Int) {
  var e = o
  while byte(e) != 0 { e += 1 }
  return (String(decoding: UnsafeRawBufferPointer(start: zim + o, count: e - o), as: UTF8.self), e + 1)
}

guard u32(0) == 0x044D495A else { fatalError("not a ZIM file") }
let entryCount = u32(24), clusterCount = u32(28)
let urlPtrPos = u64(32), clusterPtrPos = u64(48), mimeListPos = u64(56)
var mimes: [String] = []
do {
  var o = mimeListPos
  while true { let (s, n) = cstring(o); if s.isEmpty { break }; mimes.append(s); o = n }
}
guard let htmlMime = mimes.firstIndex(of: "text/html") else { fatalError("no text/html MIME type in the ZIM") }

struct Book { let entry: Int; let cluster: Int; let blob: Int; let url: String }

/// A book page: namespace C, text/html, not a redirect, URL "<title>.<digits>", not a cover page.
func bookEntry(_ i: Int) -> Book? {
  let o = u64(urlPtrPos + i * 8)
  let mime = u16(o)
  guard mime == htmlMime, byte(o + 3) == UInt8(ascii: "C") else { return nil }
  let cluster = u32(o + 8), blob = u32(o + 12)
  let (url, _) = cstring(o + 16)
  guard !url.contains("_cover.") else { return nil }
  guard let dot = url.lastIndex(of: "."), dot < url.index(before: url.endIndex) else { return nil }
  guard url[url.index(after: dot)...].allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
  return Book(entry: i, cluster: cluster, blob: blob, url: url)
}

let tList = Date()
var books: [Book] = []
for i in 0..<entryCount { if let b = bookEntry(i) { books.append(b) } }
log("ZIM: \(entryCount) entries, \(clusterCount) clusters; \(books.count) book pages (listed in \(Int(Date().timeIntervalSince(tList))) s)")
if countOnly {
  print("book_pages\t\(books.count)")
  for n in [20, 25, 30, 40, 50] { print("every \(n)\t\((books.count + n - 1) / n) pages") }
  exit(0)
}
let sample = stride(from: 0, to: books.count, by: every).map { books[$0] }
log("sample: every \(every)th book page from the first: \(sample.count) pages")

/// The blobs of one cluster, decompressed by zstd (or xz) when compressed.
func clusterBlobs(_ c: Int, tmp: URL) -> (Data, [Int])? {
  let start = u64(clusterPtrPos + c * 8)
  let end = c + 1 < clusterCount ? u64(clusterPtrPos + (c + 1) * 8) : fileSize
  guard end > start + 1 else { return nil }
  let info = byte(start)
  let comp = info & 0x0F, ext = info & 0x10 != 0
  var body = Data(bytes: zim + start + 1, count: end - start - 1)
  if comp == 4 || comp == 5 {
    let f = tmp.appendingPathComponent("cluster-\(c)")
    do { try body.write(to: f) } catch { return nil }
    defer { try? FileManager.default.removeItem(at: f) }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: comp == 5 ? "/opt/homebrew/bin/zstd" : "/opt/homebrew/bin/xz")
    p.arguments = ["-d", "-c", "-q", f.path]
    let out = Pipe(); p.standardOutput = out; p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return nil }
    body = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { return nil }
  }
  let w = ext ? 8 : 4
  guard body.count >= w else { return nil }
  func off(_ k: Int) -> Int {
    body.withUnsafeBytes { ext ? Int(UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: k * w, as: UInt64.self)))
                               : Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: k * w, as: UInt32.self))) }
  }
  let n = off(0) / w
  guard n >= 1, n * w <= body.count else { return nil }
  return (body, (0..<n).map(off))
}

// MARK: - Counting

struct Stat {
  var count = 0, books = 0, mid = 0, midcap = 0, lead = 0
  var hyph = 0, ital = 0, foreign = 0, abbr = 0
  /// Per book: plain uses, and plain uses in lower case. In the totals: books with at least one of each.
  var plain = 0, plainLower = 0
}

let englishMarkers: Set<String> = ["the", "and", "of", "to", "a", "in", "is", "that", "it", "was", "he", "for", "with", "as", "his", "i"]
/// ENGLISH_CONTEXT: common English words that are rare as words of Latin, French, German, Spanish or Italian (so not
/// a, in, is, on, me, no, so, an, was, will, her, or, die, son). See CONTEXT.
let englishContext: Set<String> = ["the", "and", "of", "to", "that", "he", "for", "with", "his", "which", "you", "not", "but",
                                   "have", "this", "they", "from", "she", "had", "by", "were", "are", "there", "would",
                                   "been", "what", "when", "him", "my", "them", "said", "we", "their", "could", "if", "it",
                                   "its", "who", "be", "should", "into", "upon", "our", "your"]
/// FOREIGN_CONTEXT: common function words of Latin, French, German, Spanish and Italian that aren't English words
/// (so not in, a, an, no, die, son, per, ad, ex, er). See CONTEXT.
let foreignContext: Set<String> = [
  // French
  "le", "la", "les", "de", "des", "du", "et", "est", "une", "un", "que", "qui", "pas", "ne", "je", "vous", "il", "ils",
  "elle", "nous", "dans", "pour", "sur", "avec", "au", "aux", "ce", "cette", "mais", "ou", "sont", "mon", "ma", "mes",
  "sa", "ses", "tout", "bien", "en", "j'ai", "c'est", "qu'il", "n'est", "d'un", "d'une", "l'on",
  // Latin
  "cum", "quod", "ut", "sed", "quae", "quam", "enim", "ab", "atque", "autem", "esse", "sunt", "nec", "neque", "vel",
  "aut", "hoc", "haec", "ac", "iam", "jam", "nunc", "tamen", "quid", "quo", "sic", "nisi", "ille", "ipse", "ejus", "eius",
  "non", "qua", "quia", "ita", "erat", "fuit", "omnia", "nos", "tibi", "mihi", "te", "tu", "deus",
  // German
  "der", "das", "und", "ist", "nicht", "ich", "sie", "es", "ein", "eine", "mit", "von", "zu", "auf", "den", "dem",
  "sich", "auch", "wie", "wir", "noch", "nur", "schon", "wenn", "oder", "aus", "bei", "nach", "um", "ihr", "ihm",
  // Spanish, Italian
  "el", "los", "las", "y", "por", "con", "se", "una", "del", "lo", "muy", "pero", "como", "para", "di", "che", "e",
  "della", "delle", "degli", "gli", "sono", "si", "mi", "al",
]
let maxTokensPerBook = 200_000
let minTokensPerBook = 1_000

/// Block-level tags: each starts a new block (a new "start" for the case statistics).
let blockTags: Set<String> = ["p", "div", "br", "h1", "h2", "h3", "h4", "h5", "h6", "li", "tr", "td", "th", "blockquote",
                              "pre", "hr", "table", "ul", "ol", "dt", "dd", "dl", "section", "title", "caption", "center",
                              "body", "figure", "figcaption", "header", "footer", "article", "aside", "nav", "tbody", "thead"]
let headingTags: Set<String> = ["h1", "h2", "h3", "h4", "h5", "h6", "title", "caption", "figcaption"]
let italicTags: Set<String> = ["i", "em"]
let skipTags: Set<String> = ["script", "style", "head"]
/// Entities seen in Gutenberg HTML. Anything else decodes to a space.
let namedEntities: [String: [UInt8]] = [
  "amp": [38], "lt": [60], "gt": [62], "quot": [34], "apos": [39], "nbsp": [32], "rsquo": [0xE2, 0x80, 0x99],
  "lsquo": [0xE2, 0x80, 0x98], "ldquo": [0xE2, 0x80, 0x9C], "rdquo": [0xE2, 0x80, 0x9D], "mdash": [0xE2, 0x80, 0x94],
  "ndash": [0xE2, 0x80, 0x93], "hellip": [46, 46, 46], "shy": [], "zwj": [], "zwnj": [],
]

let traceLock = NSLock()
var traced = 0

/// A token's context (see CONTEXT in the header).
enum Context: UInt8 { case plain, ital, abbr, hyph, foreign }

final class Counter {
  var stats: [String: Stat] = [:]
  var book: [String: Stat] = [:]
  var tokens = 0, books = 0, skippedShort = 0, skippedForeign = 0, failed = 0
  var bookIndex = 0
  var bookTokens = 0
  var stopped = false
  var url = ""
  /// The last bytes of the previous block, lower-cased: a START or END marker split across two blocks.
  var prevTail: [UInt8] = []

  func lowerContains(_ b: ArraySlice<UInt8>, _ needle: [UInt8]) -> Bool {
    guard b.count >= needle.count else { return false }
    var i = b.startIndex
    let last = b.endIndex - needle.count
    let first = needle[0]
    while i <= last {
      var c0 = b[i]; if c0 >= 65 && c0 <= 90 { c0 += 32 }
      if c0 == first {
        var k = 1
        while k < needle.count {
          var c = b[i + k]; if c >= 65 && c <= 90 { c += 32 }
          if c != needle[k] { break }
          k += 1
        }
        if k == needle.count { return true }
      }
      i += 1
    }
    return false
  }

  /// Blocks that are licence, foundation or production-credit text.
  static let skipMarks = ["gutenberg", "pglaf", "literary archive foundation", "etext", "e-text", "small print", "pgdp",
                          "proofreading team"].map { Array($0.utf8) }
  static let startMarks = ["start of the project gutenberg", "start of this project gutenberg", "end*the small print",
                           "end the small print", "end of the small print"].map { Array($0.utf8) }
  static let endMarks = ["end of the project gutenberg", "end of this project gutenberg", "end of project gutenberg"].map { Array($0.utf8) }

  func lowered(_ s: ArraySlice<UInt8>) -> [UInt8] { s.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 } }

  /// One block of text (UTF-8 bytes, entities decoded), with a flag byte per text byte (1 = italic).
  func block(_ t: ArraySlice<UInt8>, flags f: ArraySlice<UInt8>, heading: Bool) {
    if stopped || t.isEmpty { return }
    // Licence and header text. A marker may be split across this block and the one before.
    let joined = prevTail + [32] + lowered(t.prefix(80))
    prevTail = lowered(t.suffix(48))
    if Counter.endMarks.contains(where: { lowerContains(joined[...], $0) || lowerContains(t, $0) }) { stopped = true; return }
    if Counter.startMarks.contains(where: { lowerContains(joined[...], $0) || lowerContains(t, $0) }) {
      book.removeAll(keepingCapacity: true); bookTokens = 0; return
    }
    if Counter.skipMarks.contains(where: { lowerContains(t, $0) }) { return }
    // Pass 1: the tokens, with their case, start, italic, hyphen and full-stop flags.
    struct Tok { let r: Range<Int>; let start, cap, allCaps, lead, italic, hyph, abbr: Bool }
    var toks: [Tok] = []
    var i = t.startIndex
    let end = t.endIndex
    var pendingStart = true
    func isLetter(_ c: UInt8) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
    func isRsquo(_ k: Int) -> Bool { k + 2 < end && t[k] == 0xE2 && t[k + 1] == 0x80 && t[k + 2] == 0x99 }
    while i < end {
      let c = t[i]
      if isLetter(c) {
        let s = i
        var dirty = s > t.startIndex && t[s - 1] >= 0x80 && !isPunctuationEnd(t, s)
        while i < end {
          if isLetter(t[i]) { i += 1; continue }
          if t[i] == 39, i + 1 < end, isLetter(t[i + 1]) { i += 1; continue }
          if isRsquo(i), i + 3 < end, isLetter(t[i + 3]) { i += 3; continue }
          break
        }
        if i < end && t[i] >= 0x80 && !isRsquo(i) && !isPunctuationStart(t, i) { dirty = true }
        if !dirty {
          var caps = 0, letters = 0
          for k in s..<i where isLetter(t[k]) { letters += 1; if t[k] <= 90 { caps += 1 } }
          let afterApostrophe = (s - 1 >= t.startIndex && t[s - 1] == 39 && (s - 2 < t.startIndex || !isLetter(t[s - 2])))
            || (s - 3 >= t.startIndex && t[s - 3] == 0xE2 && t[s - 2] == 0x80 && t[s - 1] == 0x99 && (s - 4 < t.startIndex || !isLetter(t[s - 4])))
          let hyph = (s - 2 >= t.startIndex && t[s - 1] == 45 && isLetter(t[s - 2]))
            || (i + 1 < end && t[i] == 45 && isLetter(t[i + 1]))
          var abbr = false
          if i < end && t[i] == 46 && (i + 1 >= end || t[i + 1] != 46) {
            var j = i + 1
            while j < end && t[j] == 32 { j += 1 }
            if j < end { let n = t[j]; abbr = (n >= 97 && n <= 122) || (n >= 48 && n <= 57) || n == 44 || n == 59 || n == 58 || n == 41 }
          }
          toks.append(Tok(r: s..<i, start: pendingStart, cap: t[s] <= 90, allCaps: letters >= 2 && caps == letters,
                          lead: afterApostrophe, italic: f[s] & 1 != 0, hyph: hyph, abbr: abbr))
        }
        pendingStart = false
        continue
      }
      if c == 46 || c == 33 || c == 63 { pendingStart = true }
      i += 1
    }
    if toks.isEmpty { return }
    func lowerWord(_ r: Range<Int>) -> [UInt8] {
      var lower = [UInt8]()
      lower.reserveCapacity(r.count)
      var k = r.lowerBound
      while k < r.upperBound {
        var ch = t[k]
        if ch == 0xE2 { lower.append(39); k += 3; continue }   // U+2019 between letters → '
        if ch >= 65 && ch <= 90 { ch += 32 }
        lower.append(ch); k += 1
      }
      return lower
    }
    let words = toks.map { String(decoding: lowerWord($0.r), as: UTF8.self) }
    // Foreign stretches: the block, or an italic run of 3 or more tokens.
    func notEnglish(_ range: Range<Int>, minTokens: Int) -> Bool {
      guard range.count >= minTokens else { return false }
      var english = 0, foreign = 0
      for w in words[range] { if englishContext.contains(w) { english += 1 } else if foreignContext.contains(w) { foreign += 1 } }
      return Double(english) < 0.04 * Double(range.count) && Double(foreign) >= 0.08 * Double(range.count)
    }
    var context = [Context](repeating: .plain, count: toks.count)
    let blockForeign = notEnglish(0..<toks.count, minTokens: 4)
    var k = 0
    while k < toks.count {
      guard toks[k].italic else { k += 1; continue }
      var e = k
      while e < toks.count && toks[e].italic { e += 1 }
      let runForeign = notEnglish(k..<e, minTokens: 2)
      for m in k..<e { context[m] = runForeign ? .foreign : (e - k <= 2 ? .ital : .plain) }
      k = e
    }
    for m in 0..<toks.count {
      if blockForeign || context[m] == .foreign { context[m] = .foreign }
      else if toks[m].hyph { context[m] = .hyph }
      else if toks[m].abbr { context[m] = .abbr }
    }
    let capitalised = toks.filter { $0.cap }.count
    let titleCase = heading || (toks.count >= 2 && Double(capitalised) >= 0.6 * Double(toks.count))
    for (m, tk) in toks.enumerated() {
      if bookTokens >= maxTokensPerBook { return }
      bookTokens += 1
      let w = words[m]
      var s = book[w] ?? Stat()
      s.count += 1
      if !tk.start && !tk.allCaps && !titleCase { s.mid += 1; if tk.cap { s.midcap += 1 } }
      if tk.lead { s.lead += 1 }
      switch context[m] {
      case .foreign: s.foreign += 1
      case .hyph: s.hyph += 1
      case .abbr: s.abbr += 1
      case .ital: s.ital += 1
      case .plain: s.plain += 1; if !tk.cap { s.plainLower += 1 }
      }
      book[w] = s
      if !traceWords.isEmpty && traceWords.contains(w) {
        traceLock.lock()
        if traced < traceMax {
          traced += 1
          let a = max(t.startIndex, tk.r.lowerBound - 70), b = min(t.endIndex, tk.r.upperBound + 70)
          log("trace \(w)\t\(context[m])\t\(url)\t…\(String(decoding: t[a..<b], as: UTF8.self))…")
        }
        traceLock.unlock()
      }
    }
  }

  /// A non-ASCII byte right before a word that is punctuation (curly quotes, dashes), not a letter.
  func isPunctuationEnd(_ t: ArraySlice<UInt8>, _ s: Int) -> Bool {
    s >= t.startIndex + 3 && t[s - 3] == 0xE2 && (t[s - 2] == 0x80 || t[s - 2] == 0x84 || t[s - 2] == 0x81)
      || (s >= t.startIndex + 2 && t[s - 2] == 0xC2)   // NBSP, «, ¡, ¿ …
  }
  /// A non-ASCII byte right after a word that starts punctuation (U+2000–U+20FF, U+00A0–U+00BF).
  func isPunctuationStart(_ t: ArraySlice<UInt8>, _ i: Int) -> Bool {
    (t[i] == 0xE2 && i + 1 < t.endIndex && (t[i + 1] == 0x80 || t[i + 1] == 0x81 || t[i + 1] == 0x84)) || t[i] == 0xC2
  }

  /// One book page's HTML.
  func page(_ html: Data) {
    book.removeAll(keepingCapacity: true)
    bookTokens = 0
    stopped = false
    prevTail = []
    let b = [UInt8](html)
    let n = b.count
    var i = 0
    // Start inside <body> when there is one.
    if let r = findLower(b, Array("<body".utf8), from: 0) { i = r }
    var text: [UInt8] = [], flags: [UInt8] = []
    text.reserveCapacity(4096); flags.reserveCapacity(4096)
    var heading = false
    var italic = 0
    func flush() { block(text[...], flags: flags[...], heading: heading); text.removeAll(keepingCapacity: true); flags.removeAll(keepingCapacity: true) }
    func add(_ c: UInt8) { text.append(c); flags.append(italic > 0 ? 1 : 0) }
    while i < n {
      let c = b[i]
      if c == 60 {   // <
        var j = i + 1
        var closing = false
        if j < n && b[j] == 47 { closing = true; j += 1 }
        var name: [UInt8] = []
        while j < n, (b[j] >= 65 && b[j] <= 90) || (b[j] >= 97 && b[j] <= 122) || (b[j] >= 48 && b[j] <= 57) {
          name.append(b[j] >= 65 && b[j] <= 90 ? b[j] + 32 : b[j]); j += 1
        }
        guard let close = b[j...].firstIndex(of: 62) else { break }
        let tag = String(decoding: name, as: UTF8.self)
        if !closing && skipTags.contains(tag) {
          // Skip to the matching closing tag.
          if let e = findLower(b, Array("</\(tag)".utf8), from: close + 1), let gt = b[e...].firstIndex(of: 62) { i = gt + 1 } else { i = n }
          continue
        }
        if italicTags.contains(tag) && !(close > 0 && b[close - 1] == 47) { italic = closing ? max(0, italic - 1) : italic + 1 }
        if blockTags.contains(tag) {
          flush()
          heading = !closing && headingTags.contains(tag)
        }
        i = close + 1
        continue
      }
      if c == 38 {   // &
        var j = i + 1
        while j < n && j - i <= 10 && b[j] != 59 && b[j] != 32 && b[j] != 60 { j += 1 }
        if j < n && b[j] == 59 {
          let name = String(decoding: b[(i + 1)..<j], as: UTF8.self)
          if name.hasPrefix("#") {
            let num = name.dropFirst()
            let v = num.hasPrefix("x") || num.hasPrefix("X") ? UInt32(num.dropFirst(), radix: 16) : UInt32(num)
            if let v, let u = Unicode.Scalar(v) { for x in String(Character(u)).utf8 { add(x) } } else { add(32) }
          } else if let r = namedEntities[name] { for x in r { add(x) } } else { add(32) }
          i = j + 1
          continue
        }
      }
      add(c == 10 || c == 13 || c == 9 ? 32 : c)
      i += 1
    }
    flush()
  }

  func findLower(_ b: [UInt8], _ needle: [UInt8], from: Int) -> Int? {
    guard b.count >= needle.count else { return nil }
    var i = from
    while i <= b.count - needle.count {
      var k = 0
      while k < needle.count {
        var c = b[i + k]; if c >= 65 && c <= 90 { c += 32 }
        if c != needle[k] { break }
        k += 1
      }
      if k == needle.count { return i }
      i += 1
    }
    return nil
  }

  /// Adds the page just read to the totals, if it is a book text in English.
  func commit(_ url: String) {
    let total = book.values.reduce(0) { $0 + $1.count }
    if total < minTokensPerBook { skippedShort += 1; if verbose { log("short\t\(total)\t\(url)") }; return }
    let markers = englishMarkers.reduce(0) { $0 + (book[$1]?.count ?? 0) }
    if Double(markers) < 0.12 * Double(total) { skippedForeign += 1; if verbose { log("foreign\t\(total)\t\(markers)\t\(url)") }; return }
    books += 1
    tokens += total
    bookIndex += 1
    for (w, s) in book {
      var g = stats[w] ?? Stat()
      g.count += s.count; g.mid += s.mid; g.midcap += s.midcap; g.lead += s.lead; g.books += 1
      g.hyph += s.hyph; g.ital += s.ital; g.foreign += s.foreign; g.abbr += s.abbr
      if s.plain > 0 { g.plain += 1 }
      if s.plainLower > 0 { g.plainLower += 1 }
      stats[w] = g
    }
  }
}

// Work: the sample grouped by cluster, so each cluster is decompressed once.
let byCluster = Dictionary(grouping: sample, by: \.cluster).sorted { $0.key < $1.key }
let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("build-wordfreq-\(getpid())")
try? FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tmpRoot) }
let counters = (0..<workers).map { _ in Counter() }
let lock = NSLock()
var next = 0
var done = 0
let tCount = Date()
DispatchQueue.concurrentPerform(iterations: workers) { w in
  let counter = counters[w]
  while true {
    lock.lock()
    let k = next; next += 1
    lock.unlock()
    if k >= byCluster.count { break }
    let (cluster, pages) = byCluster[k]
    guard let (body, offs) = clusterBlobs(cluster, tmp: tmpRoot) else { counter.failed += pages.count; if verbose { log("unreadable cluster \(cluster): \(pages.map(\.url))") }; continue }
    for p in pages {
      guard p.blob + 1 < offs.count, offs[p.blob] <= offs[p.blob + 1], offs[p.blob + 1] <= body.count else { counter.failed += 1; continue }
      counter.url = p.url
      counter.page(body.subdata(in: offs[p.blob]..<offs[p.blob + 1]))
      counter.commit(p.url)
    }
    lock.lock()
    done += 1
    if done % 200 == 0 { log("  \(done)/\(byCluster.count) clusters, \(Int(Date().timeIntervalSince(tCount))) s") }
    lock.unlock()
  }
}

var stats: [String: Stat] = [:]
var tokens = 0, booksUsed = 0, skippedShort = 0, skippedForeign = 0, failed = 0
for c in counters {
  tokens += c.tokens; booksUsed += c.books; skippedShort += c.skippedShort; skippedForeign += c.skippedForeign; failed += c.failed
  for (w, s) in c.stats {
    var g = stats[w] ?? Stat()
    g.count += s.count; g.mid += s.mid; g.midcap += s.midcap; g.lead += s.lead; g.books += s.books
    g.hyph += s.hyph; g.ital += s.ital; g.foreign += s.foreign; g.abbr += s.abbr; g.plain += s.plain; g.plainLower += s.plainLower
    stats[w] = g
  }
}
log("counted \(tokens) tokens in \(booksUsed) books (\(skippedShort) short pages and \(skippedForeign) non-English pages skipped, \(failed) unreadable) in \(Int(Date().timeIntervalSince(tCount))) s")

// MARK: - The word list

var lowerEntries = Set<String>(), capEntries = Set<String>()
if let text = try? String(contentsOfFile: wordsPath, encoding: .utf8) {
  for line in text.split(whereSeparator: \.isNewline) {
    let w = String(line).trimmingCharacters(in: .whitespaces)
    guard !w.isEmpty, w.unicodeScalars.allSatisfy({ $0.isASCII && (CharacterSet.letters.contains($0) || $0 == "'") }) else { continue }
    if w == w.lowercased() { lowerEntries.insert(w) } else { capEntries.insert(w.lowercased()) }
  }
} else { log("word list \(wordsPath) not readable: dict column will be '-'") }
log("word list: \(lowerEntries.count) lower-case entries, \(capEntries.subtracting(lowerEntries).count) capitalised-only")

// MARK: - Write

var rows = Set(stats.filter { $0.value.count >= 2 }.keys)
rows.formUnion(lowerEntries); rows.formUnion(capEntries)
let sorted = rows.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
let zimName = URL(fileURLWithPath: zimPath).lastPathComponent
var out = """
# Marginalia word-frequency table, for the rhyme panel (research/24 fix 3). See README.md.
# source\t\(zimName)\t\(fileSize) bytes
# sample\tevery \(every)th book page (namespace C, text/html, URL ending .<number>, not _cover.), from the first: \(sample.count) pages
# books\t\(booksUsed)\t(skipped: \(skippedShort) under \(minTokensPerBook) tokens, \(skippedForeign) not English, \(failed) unreadable)
# tokens\t\(tokens)
# per_book_cap\t\(maxTokensPerBook)
# wordlist\t\(wordsPath)\t\(lowerEntries.count) lower-case\t\(capEntries.subtracting(lowerEntries).count) capitalised-only
# columns\tword\tcount\tbooks\tmid\tmidcap\tlead\tdict\thyph\tital\tforeign\tabbr\tplainbooks\tlowbooks

"""
out.reserveCapacity(sorted.count * 40)
for w in sorted {
  let s = stats[w] ?? Stat()
  let dict = lowerEntries.contains(w) ? "L" : (capEntries.contains(w) ? "C" : "-")
  out += "\(w)\t\(s.count)\t\(s.books)\t\(s.mid)\t\(s.midcap)\t\(s.lead)\t\(dict)\t\(s.hyph)\t\(s.ital)\t\(s.foreign)\t\(s.abbr)\t\(s.plain)\t\(s.plainLower)\n"
}
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let outFile = URL(fileURLWithPath: outDir).appendingPathComponent("wordfreq.tsv")
try Data(out.utf8).write(to: outFile, options: .atomic)
log("wrote \(outFile.path): \(sorted.count) rows")
print("rows\t\(sorted.count)\nbooks\t\(booksUsed)\ntokens\t\(tokens)\nsample_pages\t\(sample.count)")
