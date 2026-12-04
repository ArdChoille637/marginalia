// marginalia-pronounce: CMUdict lookups, syllables and rhyme classes from the command line (research/21, Phase B).
// Same code as the app (MarginaliaKit/Pronounce.swift, RhymePanel.swift). Commands:
//   build-index <cmudict.dict> <out.idx>
//   lookup <word>                 pronunciations, syllables, stress, rhyme tails (no-vowel entries flagged)
//   rhyme <a> <b>                 identical / perfect / near / slant / none / unknown
//   rhymes <word> [--limit N]     research/21's flat lists (kept for comparison; the panel is `panel`)
//   panel <word> [--all]          the rhyme panel (research/24): ranked groups, junk and names hidden and counted;
//                                 --all lists every entry, hidden ones with their reason, no caps
//   batch-panel <file>            one word per line → word\tgroup\trank\tentry\tsyllables\ttail (default panel)
//   syllables <word...>           dictionary count, or an estimate (labelled), or unknown; no-vowel entries flagged
//   hyphenate <word...>           macOS hyphenation pieces and the rules-only estimate (estimator development aid)
//   batch-rhyme <in.tsv>          id\tword_a\tword_b → id\tword_a\tword_b\tclass\ttail_a\ttail_b
//   batch-syllables <in.tsv>      word (first column) → word\tsource\tcount\tfirst_pron\tall_variant_counts
//   check-estimates <dev.tsv>     word\tcount[\twhy] → the estimator against hand counts (exact and within ±1)
//   info                          the index's counts and source hash, and whether it matches cmudict.dict
//   scan [--meter family:feet] [--pin 3/,5x] "<line>"   beat pattern (research/22); with no meter: detected family, or
//                                 plain beats. --pin: the writer's marks (DECISIONS 2026-12-04), syllable numbers from 1
//                                 as the scan without them gives them, each / or x; with no meter, plain beats
//   scan-passage --meter <family:feet> | --common | --plain <file>   (alias: passage) the beat view's call
//                                 (MeterScanner.scanPassage, research/25 fix 9): each line with its marks under
//                                 its syllables and the deviations in plain words; blank lines end stanzas
//                                 (common metre: odd lines iambic 4, even 3); index load and call timed apart
//   detect "<line>"               meter family and feet, unclear, or none (each family's best fit shown)
//   batch-scan <in.tsv>           columns by header (id, meter_given or meter, line, window) →
//                                 id\tscan\tfamily_line\tfeet_line\tfamily_window\tfeet_window\tunknown_words\tdeviations\tms
//                                 \tbuilt_words\tcost_line\tcost_window   (new columns after ms, so research/22's stay put)
//                                 meter_given `free` (or `free verse`, `none`): plain beats, no template (v2-h); the
//                                 family columns are still the detector's calls with no meter given.
//                                 Window cell: lines joined with " | " (the extraction format). A cell with no " | " is
//                                 split on a literal \n, then " // ", then " / " — " / " ONLY as the separator between
//                                 lines, never inside the row's own line (a slash in the verse itself stays whole).
//   detect-passage <file>         research/27: the beat view's sure-meter call (detectAndScanPassage) per passage →
//                                 id\tcall\tms\t… (call iambic:5, common, or none = not sure); see the case below
// Options: --index <path> (default /Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.idx),
//          --wordfreq <path> (default /Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/wordfreq.tsv; "none" for no table).
// Environment: MARGINALIA_SCAN_SETTINGS="name=value;…" overrides scan settings (calibration on development lines only).
import Foundation
import MarginaliaKit

func fail(_ s: String, code: Int32 = 1) -> Never {
  FileHandle.standardError.write(Data((s + "\n").utf8)); exit(code)
}
func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
func ms(_ since: Date) -> String { String(format: "%.1f ms", Date().timeIntervalSince(since) * 1000) }

/// A window cell (batch-scan, batch-fits) holds several lines joined with " | "; see `ScanText.splitWindow` for the
/// fallbacks (" / " only between lines, never inside the row's own line).
func windowLines(_ cell: String, focus: String) -> [String] { ScanText.splitWindow(cell, focus: focus) }

let usage = """
usage: marginalia-pronounce [--index <path>] [--wordfreq <path>|none] <command> …
  build-index <cmudict.dict> <out.idx>
  lookup <word>
  rhyme <a> <b>
  rhymes <word> [--limit N]
  panel <word> [--all]
  batch-panel <file>           (one word per line; blank lines and lines starting "#" skipped)
  syllables <word…>
  hyphenate <word…>
  batch-rhyme <in.tsv>         (id\\tword_a\\tword_b; header skipped if it starts with "id")
  batch-syllables <in.tsv>     (word in the first column; header skipped if it is "word")
  check-estimates <dev.tsv>    (word\\tcount[\\twhy])
  info
  scan [--meter family:feet] [--pin 3/,5x] "<line>"
  scan-passage --meter <family:feet> | --common | --plain <file>   (alias: passage; blank lines end stanzas)
  detect "<line>"
  batch-scan <in.tsv>          (header row starting "id"; columns id, meter_given (or meter), line, window found by name)
  batch-fits <in.tsv>          (calibration: each family's raw cost per foot count for each line and window line)
  detect-passage <file>        (research/27: sure meter per passage; TSV id + line rows, or blank-line blocks starting with an id)
"""

var args = Array(CommandLine.arguments.dropFirst())
var indexPath = PronouncingDictionary.defaultIndexPath
if let i = args.firstIndex(of: "--index") {
  guard i + 1 < args.count else { fail(usage, code: 2) }
  indexPath = args[i + 1]; args.removeSubrange(i...(i + 1))
}
var limit = 60
if let i = args.firstIndex(of: "--limit") {
  guard i + 1 < args.count, let n = Int(args[i + 1]), n > 0 else { fail(usage, code: 2) }
  limit = n; args.removeSubrange(i...(i + 1))
}
var meterArg: Meter?
if let i = args.firstIndex(of: "--meter") {
  guard i + 1 < args.count, let m = Meter.parse(args[i + 1]) else { fail("--meter needs a family, e.g. iambic:5 or \"trochaic octameter\"\n" + usage, code: 2) }
  meterArg = m; args.removeSubrange(i...(i + 1))
}
var wordfreqPath: String? = WordFrequencyTable.defaultPath
if let i = args.firstIndex(of: "--wordfreq") {
  guard i + 1 < args.count else { fail(usage, code: 2) }
  wordfreqPath = args[i + 1] == "none" ? nil : args[i + 1]; args.removeSubrange(i...(i + 1))
}
var showAll = false
if let i = args.firstIndex(of: "--all") { showAll = true; args.remove(at: i) }
guard let command = args.first else { fail(usage, code: 2) }
let rest = Array(args.dropFirst())

func loadIndex() -> PronouncingDictionary {
  let t = Date()
  do {
    let d = try PronouncingDictionary(indexURL: URL(fileURLWithPath: indexPath))
    note("index \(indexPath): \(d.wordCount) words, \(d.pronunciationCount) pronunciations, loaded in \(ms(t))")
    return d
  } catch {
    fail("can't load the index at \(indexPath): \(error)\nbuild it with: marginalia-pronounce build-index <cmudict.dict> <out.idx>")
  }
}

/// The scanner, with MARGINALIA_SCAN_SETTINGS="name=value;…" applied if set (calibration on development lines only).
func makeScanner() -> MeterScanner {
  var settings = ScanSettings.standard
  if let spec = ProcessInfo.processInfo.environment["MARGINALIA_SCAN_SETTINGS"], !spec.isEmpty {
    let bad = settings.apply(spec)
    if !bad.isEmpty { fail("MARGINALIA_SCAN_SETTINGS: not understood: \(bad.joined(separator: ", "))", code: 2) }
  }
  return MeterScanner(dictionary: loadIndex(), settings: settings)
}
func phones(_ p: [Phone]?) -> String { p.map { $0.map(\.symbol).joined(separator: " ") } ?? "" }

/// TSV rows (PlainText.tsvRows: LF, CRLF or CR line ends; empty fields kept; blank lines and a BOM dropped).
func tsvRows(_ path: String) -> [[String]] {
  guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("can't read \(path) as UTF-8") }
  return PlainText.tsvRows(text)
}

/// A batch file with nothing to score is an error, never an empty result with exit 0.
func requireRows(_ rows: [[String]], _ path: String) {
  if rows.isEmpty { fail("no data rows in \(path)") }
}

switch command {
case "build-index":
  guard rest.count == 2 else { fail(usage, code: 2) }
  let src = URL(fileURLWithPath: rest[0]), out = URL(fileURLWithPath: rest[1])
  do {
    let t0 = Date()
    let d = try PronouncingDictionary(dictURL: src)
    let parsed = Date().timeIntervalSince(t0)
    if d.wordCount == 0 { fail("build-index: no entries in \(src.path) (not a cmudict.dict?); nothing written") }
    let t1 = Date()
    try d.writeIndex(to: out)
    let written = Date().timeIntervalSince(t1)
    let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
    let t2 = Date()
    let back = try PronouncingDictionary(indexURL: out)
    let loaded = Date().timeIntervalSince(t2)
    guard back.sourceSHA256 == d.sourceSHA256, back.wordCount == d.wordCount, back.pronunciationCount == d.pronunciationCount else {
      fail("the index read back differently from what was written")
    }
    print("source  \(src.path)")
    print("sha256  \(d.sourceSHA256)")
    print("words   \(d.wordCount)  pronunciations \(d.pronunciationCount)")
    print("index   \(out.path)  \(size) bytes  (version \(PronouncingDictionary.indexVersion))")
    print(String(format: "timing  parse+build %.0f ms, write %.1f ms, load back %.1f ms", parsed * 1000, written * 1000, loaded * 1000))
  } catch { fail("build-index failed: \(error)") }

case "info":
  let d = loadIndex()
  print("index   \(indexPath)")
  print("words   \(d.wordCount)  pronunciations \(d.pronunciationCount)")
  print("source  sha256 \(d.sourceSHA256)")
  let src = URL(fileURLWithPath: PronouncingDictionary.defaultSourcePath)
  if let s = try? PronouncingDictionary.sha256Hex(of: src) {
    print("        \(s == d.sourceSHA256 ? "matches" : "DOES NOT MATCH") \(src.path)")
  }
  // Load timing over several runs (the first includes reading the file from disk).
  var times: [Double] = []
  for _ in 0..<5 {
    let t = Date(); _ = try? PronouncingDictionary(indexURL: URL(fileURLWithPath: indexPath)); times.append(Date().timeIntervalSince(t) * 1000)
  }
  print(String(format: "load    %@ ms", times.map { String(format: "%.1f", $0) }.joined(separator: ", ")))

case "lookup":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  let w = rest[0]
  let found = d.lookupWord(w)
  if found.status == .noVowel {
    // research/24 fix 7: flagged, never shown as 0 syllables.
    print("\(w) → \(found.word): NO VOWEL in CMUdict, so no syllable count and no rhyme tail (an interjection or abbreviation)")
    for (i, p) in found.pronunciations.enumerated() { print("  \(i + 1). \(p)\tsyllables: none (no vowel)") }
  } else if let hit = d.lookup(w), let ps = d.pronunciations(of: w) {
    print("\(w) → \(hit.word)")
    for (i, p) in ps.enumerated() {
      let syl = p.hasVowel ? "syllables \(p.syllableCount)" : "syllables: none (no vowel)"
      print("  \(i + 1). \(p)\t\(syl)\tstress \(p.stressPattern)\trhyme tail \(phones(p.rhymeTail))")
    }
  } else {
    print("\(w): not in CMUdict (unknown). Stress and rhyme: unknown, not guessed.")
    print("  syllables: \(d.syllables(w))")
  }

case "rhyme":
  guard rest.count == 2 else { fail(usage, code: 2) }
  let d = loadIndex()
  let r = d.rhyme(rest[0], rest[1])
  print("\(rest[0]) / \(rest[1]): \(r.rhymeClass.rawValue)")
  if r.rhymeClass != .unknown {
    print("  \(r.wordA): \(r.pronunciationA!)   tail \(phones(r.tailA))")
    print("  \(r.wordB): \(r.pronunciationB!)   tail \(phones(r.tailB))")
  } else {
    for (w, k) in [(rest[0], r.wordA), (rest[1], r.wordB)] where !d.contains(w) { print("  \(k): not in CMUdict") }
  }

case "rhymes":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  let t = Date()
  guard let g = d.rhymes(for: rest[0], limit: limit) else { print("\(rest[0]): not in CMUdict (unknown). Rhymes not guessed."); exit(0) }
  note("rhymes found in \(ms(t))")
  print("\(g.word): \(g.pronunciations.map(\.description).joined(separator: " | "))")
  for (name, c, list) in [("identical (homophones)", RhymeClass.identical, g.identical), ("perfect", .perfect, g.perfect),
                          ("near", .near, g.near), ("slant", .slant, g.slant)] {
    let total = g.totals[c] ?? 0
    print("\n\(name): \(total)\(total > list.count ? " (first \(list.count) shown)" : "")")
    if !list.isEmpty { print("  " + list.map(\.word).joined(separator: ", ")) }
  }

case "syllables":
  guard !rest.isEmpty else { fail(usage, code: 2) }
  let d = loadIndex()
  for w in rest {
    let s = d.lookupWord(w)   // no-vowel entries say so, with no count (research/24 fix 7)
    print("\(w)\t\(s.status.rawValue)\t\(s.syllables.map(String.init) ?? "")")
  }

case "hyphenate":
  guard !rest.isEmpty else { fail(usage, code: 2) }
  print("os\t\(ProcessInfo.processInfo.operatingSystemVersionString)")
  for w in rest {
    print("\(w)\t\(PronouncingDictionary.hyphenationPieces(w).joined(separator: "-"))\trules \(PronouncingDictionary.estimateSyllablesByRules(w).map(String.init) ?? "")")
  }

case "panel":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  let model = RhymePanelModel(dictionary: d, frequencyPath: wordfreqPath)
  let tl = model.load()
  note(tl.table != nil ? String(format: "common-word table loaded in %.1f ms", tl.milliseconds) : "no common-word table: \(tl.error ?? "")")
  let t = Date()
  let panel = model.panel(for: rest[0], options: showAll ? .all : .standard)
  note("panel built in \(ms(t))")
  switch panel.state {
  case .unknown, .noVowel:
    print("\(rest[0]): \(panel.note)")
  case .found:
    print("\(panel.word): " + panel.pronunciations.enumerated().map { k, p in
      "\(p)" + (panel.usedVariants.contains(k) ? "" : " (not used)") + "  [tail \(phones(p.rhymeTail))]"
    }.joined(separator: " | "))
    print(model.frequencyStatus)
    if !panel.note.isEmpty { print(panel.note) }
    print("A reference list: nothing is inserted.")
    for g in panel.groups {
      let hidden = g.hidden.sorted { $0.value > $1.value }.map { "\($0.value) \($0.key.rawValue)" }.joined(separator: ", ")
      let shown = g.shown.count
      print("\n\(g.kind.title): \(g.total)\(g.total > shown ? " (first \(shown) shown)" : "")\(hidden.isEmpty ? "" : "; hidden: \(hidden)")")
      for (k, e) in g.entries.enumerated() {
        let rank = e.hidden == nil ? String(format: "%3d.", k + 1) : "   -"
        let near = e.codaDistance.map { String(format: "  coda %.2f (tier %d)", $0, e.codaTier ?? 0) } ?? ""
        let freq = e.count.map { c in "  \(e.bandLabel) (\(c); weighted \(Int((e.usage ?? 0).rounded())))" } ?? ""
        let hid = e.hidden.map { "  [hidden: \($0.rawValue)]" } ?? ""
        let marks = (e.weak ? "  [weak: final stress-2 vowel only]" : "") + (e.bridged ? "  [AA/AO bridged]" : "")
        print("  \(rank) \(e.word.padding(toLength: 18, withPad: " ", startingAt: 0)) \(e.syllables) syl  tail \(e.tailText)\(e.queryVariant != panel.usedVariants.first || e.weak ? " (vs \(e.queryTailText))" : "")\(near)\(freq)\(marks)\(hid)")
      }
    }
  }

case "batch-panel":
  guard rest.count == 1 else { fail(usage, code: 2) }
  guard let text = try? String(contentsOfFile: rest[0], encoding: .utf8) else { fail("can't read \(rest[0]) as UTF-8") }
  let words = PlainText.lines(text).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
  if words.isEmpty { fail("no words in \(rest[0])") }
  let tIndex = Date()
  let d = loadIndex()
  let indexMs = Date().timeIntervalSince(tIndex) * 1000
  let model = RhymePanelModel(dictionary: d, frequencyPath: wordfreqPath)
  let tl = model.load()
  note(tl.table != nil ? String(format: "common-word table loaded (and per-word facts worked out) in %.1f ms", tl.milliseconds)
                       : "no common-word table: \(tl.error ?? "") — lists are unranked")
  print("word\tgroup\trank\tentry\tsyllables\ttail")
  var times: [Double] = []
  for w in words {
    let t = Date()
    let panel = model.panel(for: w)
    times.append(Date().timeIntervalSince(t) * 1000)
    if panel.state != .found { print("\(w)\t\(panel.state.rawValue)\t\t\t\t"); continue }
    for g in panel.groups {
      for (k, e) in g.entries.enumerated() { print("\(w)\t\(g.kind.rawValue)\t\(k + 1)\t\(e.word)\t\(e.syllables)\t\(e.tailText)") }
    }
  }
  let sorted = times.sorted()
  note(String(format: "%d queries: median %.1f ms, slowest %.1f ms (%@); index load %.1f ms", times.count, sorted[sorted.count / 2],
              sorted.last!, words[times.firstIndex(of: sorted.last!)!], indexMs))

case "batch-rhyme":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  var rows = tsvRows(rest[0])
  // A header starts with "id": "id\t…", or "id…\tword_a…". A data row such as "id01\tnight\tlight" is kept.
  if let h = rows.first, let f = h.first?.lowercased(), f.hasPrefix("id"),
     f == "id" || (h.count > 1 && h[1].lowercased().hasPrefix("word")) { rows.removeFirst() }
  requireRows(rows, rest[0])
  print("id\tword_a\tword_b\tclass\ttail_a\ttail_b")
  for r in rows {
    guard r.count >= 3 else { note("skipped (needs id, word_a, word_b): \(r.joined(separator: "\\t"))"); continue }
    let res = d.rhyme(r[1], r[2])
    print("\(r[0])\t\(r[1])\t\(r[2])\t\(res.rhymeClass.rawValue)\t\(phones(res.tailA))\t\(phones(res.tailB))")
  }

case "batch-syllables":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  var rows = tsvRows(rest[0])
  if let f = rows.first?.first, f.trimmingCharacters(in: .whitespaces).lowercased() == "word" { rows.removeFirst() }
  requireRows(rows, rest[0])
  print("word\tsource\tcount\tfirst_pron\tall_variant_counts")
  for r in rows {
    let w = r[0]
    let s = d.syllables(w)
    let ps = d.pronunciations(of: w)
    let first = ps?.first?.description ?? ""
    let all = ps?.map { String($0.syllableCount) }.joined(separator: ",") ?? ""
    // A no-vowel entry (hmm, shh) is flagged, with no count (research/24 fix 7).
    if d.hasNoVowel(w) { print("\(w)\tno-vowel\t\t\(first)\t"); continue }
    print("\(w)\t\(s.source)\t\(s.count.map(String.init) ?? "")\t\(first)\t\(all)")
  }

case "check-estimates":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let d = loadIndex()
  var rows = tsvRows(rest[0])
  if let f = rows.first?.first, f.lowercased() == "word" { rows.removeFirst() }
  requireRows(rows, rest[0])
  var exact = 0, within = 0, n = 0, inDict = 0
  print("word\thand\testimate\tdiff")
  for r in rows {
    guard r.count >= 2, let hand = Int(r[1]) else { note("skipped: \(r.joined(separator: "\\t"))"); continue }
    if d.contains(r[0]) { inDict += 1; note("in CMUdict (not a fair estimator word): \(r[0])") }
    guard let e = d.estimateSyllables(r[0]) else { print("\(r[0])\t\(hand)\t\t"); n += 1; continue }
    n += 1
    if e == hand { exact += 1 }
    if abs(e - hand) <= 1 { within += 1 }
    print("\(r[0])\t\(hand)\t\(e)\t\(e == hand ? "" : String(format: "%+d", e - hand))")
  }
  if n == 0 { fail("check-estimates: no row had a word and a whole-number count in \(rest[0])") }
  let pct = { (k: Int) in n == 0 ? 0 : Double(k) * 100 / Double(n) }
  print(String(format: "\nexact %d/%d (%.1f%%), within ±1 %d/%d (%.1f%%)%@", exact, n, pct(exact), within, n, pct(within),
               inDict > 0 ? " — \(inDict) word(s) are in CMUdict" : ""))

case "scan":
  // --pin 3/,5x: the writer's marks on syllables 3 and 5 (numbered from 1).
  var opts = rest
  var pins: [Int: WriterStress] = [:]
  if let i = opts.firstIndex(of: "--pin") {
    guard i + 1 < opts.count else { fail(usage, code: 2) }
    for item in opts[i + 1].split(separator: ",") {
      guard let m = item.last, let n = Int(item.dropLast()), n >= 1, let w = WriterStress(mark: m) else {
        fail("--pin: give syllable numbers from 1, each followed by / or x, e.g. 3/,5x", code: 2)
      }
      pins[n - 1] = w
    }
    opts.removeSubrange(i...(i + 1))
  }
  guard opts.count == 1 else { fail(usage, code: 2) }
  let sc = makeScanner()
  let t = Date()
  let result: LineScan
  var call: FamilyCall?
  if !pins.isEmpty { result = meterArg.map { sc.scan(opts[0], meter: $0, pinned: pins) } ?? sc.plainBeats(opts[0], pinned: pins) }
  else if let m = meterArg { result = sc.scan(opts[0], meter: m) } else { (result, call) = sc.scanDetected(opts[0]) }
  let took = ms(t)
  print(opts[0])
  print(result.scan)
  if let m = result.meter { print("meter   \(m.family.rawValue), \(result.feet ?? 0) feet\(call != nil ? " (detected)" : "")  cost \(String(format: "%.2f", result.cost))") }
  else { print("meter   none (plain beats: lexical stress only)\(call.map { "; family \($0.label)" } ?? "")") }
  print("words   " + result.words.map { "\($0.text)[\($0.marks)]\($0.unknown ? "?" : "")\($0.isBuilt ? "+" : "")\($0.writerMarked ? "*" : "")" }.joined(separator: " "))
  for w in result.words { if let b = w.built { print("built   \(b)") } }
  if result.meter != nil {
    print("beats   " + result.syllables.map { s in "\(s.beat == true ? "S" : "w")\(s.foot ?? 0)" }.joined(separator: " "))
  }
  for d in result.deviations { print("  - \(d)") }
  for d in result.deviationDetails where d.kind == .writerMark { print("  > \(d.plain)") }
  if result.flagged { print("FLAGGED: unknown word(s) \(result.unknownWords.joined(separator: ", ")); their stress is not guessed") }
  note("scanned in \(took)")

case "scan-passage", "passage":
  // The beat view's call (research/25 fix 9), for checking: MeterScanner.scanPassage on a text file, one line per
  // line, blank lines between stanzas. Prints each line with its marks under its syllables, then the deviations in
  // plain words. The index load and the call are timed apart (bar g: the first call after the load is the one timed).
  var opts = rest
  var choice: BeatChoice?
  if let i = opts.firstIndex(of: "--common") { choice = .commonMetre; opts.remove(at: i) }
  if let i = opts.firstIndex(of: "--plain") {
    guard choice == nil else { fail("scan-passage: give one of --meter, --common, --plain\n" + usage, code: 2) }
    choice = .plain; opts.remove(at: i)
  }
  if let m = meterArg {
    guard choice == nil else { fail("scan-passage: give one of --meter, --common, --plain\n" + usage, code: 2) }
    choice = .meter(m)
  }
  guard let choice, opts.count == 1 else { fail("scan-passage: --meter <family:feet> | --common | --plain <file>\n" + usage, code: 2) }
  guard let text = try? String(contentsOfFile: opts[0], encoding: .utf8) else { fail("can't read \(opts[0]) as UTF-8") }
  // One line per line whatever the line ends (ScanText.lines: \r\n is one end, not two, so a Windows-saved file
  // doesn't get a blank line, a stanza break, after every line).
  let lines = ScanText.lines(text)
  let tLoad = Date()
  let sc = makeScanner()
  let loadMs = Date().timeIntervalSince(tLoad) * 1000
  let t = Date()
  let scans = sc.scanPassage(lines, choice: choice)
  let callMs = Date().timeIntervalSince(t) * 1000
  let choiceText: String
  switch choice {
  case .meter(let m): choiceText = "meter \(m)"
  case .commonMetre: choiceText = "common metre (odd lines iambic 4, even lines iambic 3, by stanza)"
  case .plain: choiceText = "plain stress (no meter)"
  }
  print("passage \(opts[0]): \(lines.count) lines, \(choiceText)")
  let pad = String(repeating: " ", count: 7)
  for (n, s) in scans.enumerated() {
    if s.stanzaBreak { print(""); continue }
    print(String(format: "%3d %2d ", n + 1, s.lineInStanza ?? 0) + s.line)
    // Each syllable's mark over (here: under) its part of the word; a clitic printed apart gets `-`.
    var row: [Character] = []
    func put(_ c: Character, at col: Int) {
      var at = col
      if let last = row.lastIndex(where: { $0 != " " }), at <= last { at = last + 1 }
      while row.count < at { row.append(" ") }
      row.append(c)
    }
    for (wi, w) in s.words.enumerated() {
      let own = s.syllables(ofWord: wi)
      if own.isEmpty { for c in w.marks { put(c, at: w.range.lowerBound) }; continue }
      for si in own { put(s.syllables[si].mark, at: s.characterRange(ofSyllable: si).lowerBound) }
    }
    let meterNote = s.meter.map { m in
      "   [\(m.family.rawValue) \(m.feet.map(String.init).joined(separator: "|")): \(s.feet ?? 0) \(s.feet == 1 ? "foot" : "feet")]"
    } ?? ""
    print(pad + String(row) + meterNote)
    for d in s.plainDeviations { print(pad + "  - " + d) }
  }
  print(String(format: "index load %.1f ms (apart)  scanPassage %.1f ms for %d lines", loadMs, callMs, lines.count))

case "detect":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let sc = makeScanner()
  let t = Date()
  let call = sc.detect(rest[0])
  let took = ms(t)
  print("\(call.label)\(call.feet.map { " \($0) feet" } ?? "")  margin \(String(format: "%.2f", call.margin))  best cost per syllable \(String(format: "%.3f", call.costPerSyllable))")
  for f in call.fits { print(String(format: "  %-10@ %d feet  cost %.2f  (%.3f per syllable)", f.family.rawValue as NSString, f.feet, f.cost, f.normalisedCost)) }
  note("detected in \(took)")

case "batch-scan":
  guard rest.count == 1 else { fail(usage, code: 2) }
  let sc = makeScanner()
  var rows = tsvRows(rest[0])
  guard let header = rows.first, header.first?.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("id") == true else {
    fail("batch-scan: the first row must be a header starting with \"id\" (columns id, meter_given, line, window)")
  }
  rows.removeFirst()
  requireRows(rows, rest[0])
  let cols = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
  func col(_ name: String) -> Int? { cols.firstIndex(of: name) }
  guard let idC = col("id"), let lineC = col("line") else { fail("batch-scan: header needs at least id and line columns: \(header)") }
  let meterC = col("meter_given") ?? col("meter"), windowC = col("window")
  // Beat agreement needs each work's meter: say so when the file can't give it, rather than scan by detection quietly.
  if meterC == nil { note("batch-scan: no meter_given (or meter) column: every line is scanned with its detected family") }
  /// meter_given for free verse: scanned as plain beats with no template (v2-h).
  let freeMeters: Set<String> = ["free", "free verse", "free-verse", "none", "plain"]
  print("id\tscan\tfamily_line\tfeet_line\tfamily_window\tfeet_window\tunknown_words\tdeviations\tms\tbuilt_words\tcost_line\tcost_window")
  var total = 0.0, n = 0
  for r in rows {
    func cell(_ c: Int?) -> String { c.flatMap { $0 < r.count ? r[$0] : nil } ?? "" }
    let id = cell(idC), line = cell(lineC)
    guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { note("skipped (no line): \(id)"); continue }
    let t = Date()
    let meterCell = cell(meterC).trimmingCharacters(in: .whitespaces)
    let free = freeMeters.contains(meterCell.lowercased())
    let given = free ? nil : Meter.parse(meterCell)
    if given == nil && !meterCell.isEmpty && !free {
      note("batch-scan: \(id): meter \"\(meterCell)\" not understood (no family named): scanned with the detected family")
    }
    let call = sc.detect(line)
    let scanned: LineScan
    if free { scanned = sc.plainBeats(line) }
    else if let g = given { scanned = sc.scan(line, meter: g) }
    else if let f = call.family { scanned = sc.scan(line, meter: call.feet.map { Meter(f, feet: $0) } ?? Meter(f)) }
    else { scanned = sc.plainBeats(line) }
    var window = windowLines(cell(windowC), focus: line)
    let trimmed = line.trimmingCharacters(in: .whitespaces)
    if !window.contains(where: { $0 == trimmed }) { window.insert(trimmed, at: 0) }
    let wcall = sc.detect(window: window, focus: line)
    let elapsed = Date().timeIntervalSince(t) * 1000
    total += elapsed; n += 1
    let clean = { (s: String) in s.replacingOccurrences(of: "\t", with: " ") }
    print([id, scanned.scan, call.label, call.feet.map(String.init) ?? "", wcall.label, wcall.feet.map(String.init) ?? "",
           scanned.unknownWords.joined(separator: ","), clean(scanned.deviations.joined(separator: "; ")),
           String(format: "%.1f", elapsed), clean(scanned.builtWords.joined(separator: "; ")),
           String(format: "%.3f", call.costPerSyllable), String(format: "%.3f", wcall.costPerSyllable)].joined(separator: "\t"))
  }
  if n == 0 { fail("batch-scan: no data row had a line in \(rest[0])") }
  note(String(format: "%d lines, %.1f ms per line on average", n, total / Double(n)))


case "detect-passage", "batch-detect-passage":
  // research/27: the beat view's sure-meter call (MeterScanner.detectAndScanPassage, the same function the app calls)
  // on a file of passages. One row per passage: id, call (iambic:5 / common / none), ms (detection plus scan, timed
  // in-process after the index load; the first call carries the tagger's warm-up), then the reason, the numbers
  // behind it and the heading lines left out (1-based, comma-separated). Input, either:
  //   - TSV: a header row naming an id column (id or pid) and a text column (line, text or passage), or no header
  //     (id first, text last). Rows with the same id in a row are one passage's lines; a passage given as one row has
  //     its lines joined with " | " (else a literal \n, " // " or " / "); a blank text cell is a stanza break;
  //   - text: passages separated by blank lines, each starting with a line holding only its id.
  guard rest.count == 1 else { fail("detect-passage <passages.tsv | passages.txt>\n" + usage, code: 2) }
  guard let text = try? String(contentsOfFile: rest[0], encoding: .utf8) else { fail("can't read \(rest[0]) as UTF-8") }
  var passages: [(id: String, lines: [String])] = []
  let rawLines = ScanText.lines(text)
  if rawLines.contains(where: { $0.contains("\t") }) {
    var rows = PlainText.tsvRows(text)
    var idC = 0, textC: Int? = nil
    if let h = rows.first?.map({ $0.trimmingCharacters(in: .whitespaces).lowercased() }), h.first == "id" || h.first == "pid" || h.contains("id") && (h.contains("line") || h.contains("text") || h.contains("passage")) {
      idC = h.firstIndex(of: "id") ?? h.firstIndex(of: "pid") ?? 0
      textC = h.firstIndex(of: "line") ?? h.firstIndex(of: "text") ?? h.firstIndex(of: "passage")
      rows.removeFirst()
    }
    requireRows(rows, rest[0])
    for r in rows {
      let id = idC < r.count ? r[idC].trimmingCharacters(in: .whitespaces) : ""
      let cell = (textC.map { $0 < r.count ? r[$0] : "" } ?? (r.count > 1 ? r[r.count - 1] : "")).trimmingCharacters(in: .whitespaces)
      guard !id.isEmpty else { continue }
      if passages.last?.id == id { passages[passages.count - 1].lines.append(cell) }
      else { passages.append((id, [cell])) }
    }
    // A passage given as one row: its lines joined in the cell.
    for k in passages.indices where passages[k].lines.count == 1 {
      // The extraction format (" | "), else a literal \n, " // " or " / " (ScanText.splitWindow, as batch-scan reads windows).
      passages[k].lines = ScanText.splitWindow(passages[k].lines[0])
    }
  } else {
    var cur: (id: String, lines: [String])?
    for l in rawLines {
      let t = l.trimmingCharacters(in: .whitespaces)
      if t.isEmpty { if let c = cur { passages.append(c) }; cur = nil; continue }
      if cur == nil { cur = (t, []) } else { cur!.lines.append(t) }
    }
    if let c = cur { passages.append(c) }
  }
  passages.removeAll { $0.lines.allSatisfy { $0.isEmpty } }
  if passages.isEmpty { fail("detect-passage: no passages in \(rest[0])") }
  let tLoad = Date()
  let sc = makeScanner()
  note(String(format: "index load %.1f ms (apart)", Date().timeIntervalSince(tLoad) * 1000))
  print("id\tcall\tms\tlines\tsyllables\treason\tbest\tcost_per_syl\tfamily_margin\tbeat_margin\tagree\tdisagree\tnone_lines\tbeats_match\tspread\trunner_family\trunner_beats\toff_start\theadings")
  var slowest = 0.0
  for p in passages {
    let t = Date()
    let (call, scans) = sc.detectAndScanPassage(p.lines)
    let elapsed = Date().timeIntervalSince(t) * 1000
    slowest = max(slowest, elapsed)
    precondition(scans.count == p.lines.count)
    let e = call.evidence
    let best = e.bestFamily.map { f in e.bestCommon ? (f == .iambic ? "common" : "\(f.rawValue):4/3") : "\(f.rawValue):\(e.bestBeats ?? 0)" } ?? ""
    func num(_ x: Double) -> String { x.isFinite ? String(format: "%.3f", x) : "inf" }
    print([p.id, call.label, String(format: "%.1f", elapsed), String(e.lines), String(e.syllables), call.reason.replacingOccurrences(of: "\t", with: " "),
           best, num(e.costPerSyllable), num(e.familyMarginPerLine), num(e.beatMarginPerLine), String(e.agreeing),
           String(e.disagreeing), String(e.noneLines), String(e.beatsMatching), num(e.syllableSpread),
           e.runnerUpFamily?.rawValue ?? "", e.runnerUpBeats.map(String.init) ?? "", String(e.offStart),
           call.headingLines.map { String($0 + 1) }.joined(separator: ",")].joined(separator: "\t"))
  }
  note(String(format: "%d passages; slowest %.1f ms", passages.count, slowest))

case "batch-fits":
  // Calibration aid: every family's raw cost at each foot count, for each row's line (which = 0) and window lines (1…).
  guard rest.count == 1 else { fail(usage, code: 2) }
  let sc = makeScanner()
  var rows = tsvRows(rest[0])
  guard let header = rows.first, header.first?.lowercased().hasPrefix("id") == true else { fail("batch-fits: header row starting \"id\" needed") }
  rows.removeFirst()
  requireRows(rows, rest[0])
  let cols = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
  guard let idC = cols.firstIndex(of: "id"), let lineC = cols.firstIndex(of: "line") else { fail("batch-fits: needs id and line columns") }
  let windowC = cols.firstIndex(of: "window")
  print("id\twhich\tfamily\tfeet\tcost\tsyllables")
  for r in rows {
    // Short rows (fewer fields than the header) read missing fields as empty, as batch-scan does.
    func cell(_ c: Int?) -> String { c.flatMap { $0 < r.count ? r[$0] : nil } ?? "" }
    let id = cell(idC), line = cell(lineC)
    guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { note("skipped (no line): \(id)"); continue }
    // Window lines split as batch-scan splits them; a word split over two lines by a hyphen is joined, as detection does.
    let window = ScanText.joinSplitWords(windowLines(cell(windowC), focus: line))
      .filter { $0 != line.trimmingCharacters(in: .whitespaces) }
    for (w, l) in ([line] + window).enumerated() {
      for f in sc.fitCosts(l) {
        let cost = String(format: "%.3f", f.cost)
        print("\(id)\t\(w)\t\(f.family.rawValue)\t\(f.feet)\t\(cost)\t\(f.syllables)")
      }
    }
  }


default:
  fail(usage, code: 2)
}
