// marginalia-pronounce: CMUdict lookups, syllables and rhyme classes from the command line (research/21, Phase B).
// Same code as the app (MarginaliaKit/Pronounce.swift). Commands:
//   build-index <cmudict.dict> <out.idx>
//   lookup <word>                 pronunciations, syllables, stress, rhyme tails
//   rhyme <a> <b>                 identical / perfect / near / slant / none / unknown
//   rhymes <word> [--limit N]     the rhyme panel's groups
//   syllables <word...>           dictionary count, or an estimate (labelled), or unknown
//   batch-rhyme <in.tsv>          id\tword_a\tword_b → id\tword_a\tword_b\tclass\ttail_a\ttail_b
//   batch-syllables <in.tsv>      word (first column) → word\tsource\tcount\tfirst_pron\tall_variant_counts
//   check-estimates <dev.tsv>     word\tcount[\twhy] → the estimator against hand counts (exact and within ±1)
//   info                          the index's counts and source hash, and whether it matches cmudict.dict
// Options: --index <path> (default /Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.idx).
import Foundation
import MarginaliaKit

func fail(_ s: String, code: Int32 = 1) -> Never {
  FileHandle.standardError.write(Data((s + "\n").utf8)); exit(code)
}
func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
func ms(_ since: Date) -> String { String(format: "%.1f ms", Date().timeIntervalSince(since) * 1000) }

let usage = """
usage: marginalia-pronounce [--index <path>] <command> …
  build-index <cmudict.dict> <out.idx>
  lookup <word>
  rhyme <a> <b>
  rhymes <word> [--limit N]
  syllables <word…>
  batch-rhyme <in.tsv>         (id\\tword_a\\tword_b; header skipped if it starts with "id")
  batch-syllables <in.tsv>     (word in the first column; header skipped if it is "word")
  check-estimates <dev.tsv>    (word\\tcount[\\twhy])
  info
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
  if let hit = d.lookup(w), let ps = d.pronunciations(of: w) {
    print("\(w) → \(hit.word)")
    for (i, p) in ps.enumerated() {
      print("  \(i + 1). \(p)\tsyllables \(p.syllableCount)\tstress \(p.stressPattern)\trhyme tail \(phones(p.rhymeTail))")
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
    let s = d.syllables(w)
    print("\(w)\t\(s.source)\t\(s.count.map(String.init) ?? "")")
  }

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

default:
  fail(usage, code: 2)
}
