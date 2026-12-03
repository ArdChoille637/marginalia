// Scores `marginalia-pronounce batch-scan` output against hand scans (research/22's measures).
// swiftc -O score.swift -o /tmp/score-scan && /tmp/score-scan dev-lines.tsv run.tsv [--misses]
// gold: header with id, family, scan (alternate full scan optional, column "alt_scan"); run: batch-scan's TSV.
// Rows shorter than their header (trailing empty fields left off) read the missing fields as empty.
// Beat agreement: every group equal (or equal to the alternate), and no unknown word. Families: single line and window.
import Foundation

func fail(_ s: String) -> Never { FileHandle.standardError.write(Data((s + "\n").utf8)); exit(1) }
func rows(_ path: String) -> [[String]] {
  guard let t = try? String(contentsOfFile: path, encoding: .utf8) else { fail("can't read \(path)") }
  return t.split(whereSeparator: { $0 == "\n" || $0 == "\r\n" }).filter { !$0.isEmpty }
    .map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
}
let a = CommandLine.arguments
guard a.count >= 3 else { fail("usage: score-scan <gold.tsv> <run.tsv> [--misses]") }
let showMisses = a.contains("--misses")
let g = rows(a[1]), r = rows(a[2])
func cols(_ h: [String]) -> [String: Int] { Dictionary(uniqueKeysWithValues: h.enumerated().map { ($1.lowercased(), $0) }) }
let gc = cols(g[0]), rc = cols(r[0])
guard let gi = gc["id"], let gf = gc["family"], let gs = gc["scan"] else { fail("gold needs id, family, scan") }
let galt = gc["alt_scan"], gl = gc["line"]
guard let ri = rc["id"], let rs = rc["scan"], let rfl = rc["family_line"], let rfw = rc["family_window"],
      let ru = rc["unknown_words"], let rms = rc["ms"] else { fail("run needs batch-scan columns") }
let rdev = rc["deviations"]
/// A field, or "" when the row is shorter than the header (a TSV row written without its trailing empty fields).
func at(_ row: [String], _ i: Int) -> String { i < row.count ? row[i] : "" }
var run: [String: [String]] = [:]
for x in r.dropFirst() { run[at(x, ri)] = x }

struct Tally { var n = 0, beat = 0, wrongLine = 0, definite = 0, rightLine = 0, rightWindow = 0, unknown = 0 }
var all = Tally(), per: [String: Tally] = [:]
var times: [Double] = []
var misses: [String] = [], wrong: [String] = [], windowWrong: [String] = []
for x in g.dropFirst() {
  let id = at(x, gi), fam = at(x, gf)
  guard let y = run[id] else { fail("no run row for \(id)") }
  var t = per[fam] ?? Tally()
  t.n += 1; all.n += 1
  let unk = !at(y, ru).isEmpty
  if unk { t.unknown += 1; all.unknown += 1 }
  let ok = !unk && (at(y, rs) == at(x, gs) || (galt.map { !at(x, $0).isEmpty && at(y, rs) == at(x, $0) } ?? false))
  if ok { t.beat += 1; all.beat += 1 }
  else {
    misses.append("\(id)\t\(gl.map { at(x, $0) } ?? "")\n    gold \(at(x, gs))\n    scan \(at(y, rs))\(unk ? "   (unknown: \(at(y, ru)))" : "")\(rdev.map { "\n    dev  \(at(y, $0))" } ?? "")")
  }
  let fl = at(y, rfl)
  if fl != "unclear" {
    t.definite += 1; all.definite += 1
    if fl == fam { t.rightLine += 1; all.rightLine += 1 } else { t.wrongLine += 1; all.wrongLine += 1; wrong.append("\(id) \(fam) → \(fl)") }
  }
  if at(y, rfw) == fam { t.rightWindow += 1; all.rightWindow += 1 } else { windowWrong.append("\(id) \(fam) → \(at(y, rfw))") }
  if let ms = Double(at(y, rms)) { times.append(ms) }
  per[fam] = t
}
func pct(_ k: Int, _ n: Int) -> String { n == 0 ? "-" : String(format: "%.1f%%", Double(k) * 100 / Double(n)) }
func line(_ name: String, _ t: Tally) -> String {
  "\(name.padding(toLength: 10, withPad: " ", startingAt: 0)) n=\(t.n)  beat \(t.beat) (\(pct(t.beat, t.n)))  line: definite \(t.definite) (\(pct(t.definite, t.n))), right \(t.rightLine), WRONG \(t.wrongLine)  window right \(t.rightWindow) (\(pct(t.rightWindow, t.n)))  unknown-word lines \(t.unknown)"
}
print(line("ALL", all))
for f in ["iambic", "trochaic", "anapestic", "dactylic"] where per[f] != nil { print(line(f, per[f]!)) }
let sorted = times.sorted()
if !sorted.isEmpty {
  print(String(format: "time per line (scan + detect + window): mean %.1f ms, median %.1f ms, max %.1f ms",
               sorted.reduce(0, +) / Double(sorted.count), sorted[sorted.count / 2], sorted.last!))
}
if !wrong.isEmpty { print("\nwrong family (single line):\n  " + wrong.joined(separator: "\n  ")) }
if !windowWrong.isEmpty { print("\nwindow not right:\n  " + windowWrong.joined(separator: "\n  ")) }
if showMisses { print("\nbeat misses (\(misses.count)):\n" + misses.joined(separator: "\n")) }
