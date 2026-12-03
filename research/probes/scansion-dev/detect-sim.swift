// Detection calibration on the development lines only (research/22): replays the family call from
// `marginalia-pronounce batch-fits` output (every family's raw cost per foot count) under different priors and margins,
// so the unclear margin can be chosen without re-running the scanner.
// swiftc -O detect-sim.swift -o /tmp/detect-sim
// marginalia-pronounce batch-fits dev-in.tsv > fits.tsv      (dev-in.tsv: dev-lines.tsv's id, meter_given, line, window)
// /tmp/detect-sim dev-lines.tsv fits.tsv margin=0.35 shortL=7 shortM=0.1 \
//   feet=i1:1,i2:0.3,i6:0.3,i7:0.3,i8:1,t1:1,t2:0.3,t5:0.3,t6:1,t7:1,a1:1,a5:0.5,a6:1,a7:1,a8:1,d1:1,d3:0.3,d5:0.5,d7:1,d8:1 [pairs|distp]
// (fam=t:0.1,… adds family priors; wm= the window margin.) The scanner's ScanSettings defaults are the values chosen.
import Foundation
let a = CommandLine.arguments
func rows(_ p: String) -> [[String]] { try! String(contentsOfFile: p, encoding: .utf8).split(separator: "\n").map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) } }
let gold = Dictionary(uniqueKeysWithValues: rows(a[1]).dropFirst().map { ($0[0], $0[1]) })
var order: [String] = rows(a[1]).dropFirst().map { $0[0] }
// fits[id][which][family][feet] = (cost, syl)
var fits: [String: [Int: [String: [Int: (Double, Int)]]]] = [:]
for r in rows(a[2]).dropFirst() {
  fits[r[0], default: [:]][Int(r[1])!, default: [:]][r[2], default: [:]][Int(r[3])!] = (Double(r[4])!, Int(r[5])!)
}
let fams = ["iambic", "trochaic", "anapestic", "dactylic"]
struct P { var fam: [String: Double]; var feet: [String: [Int: Double]]; var margin: Double; var shortM: Double; var shortL: Int; var wm: Double }
func best(_ f: [String: [Int: (Double, Int)]], _ p: P) -> [(String, Int, Double, Int)] {
  var out: [(String, Int, Double, Int)] = []
  for fam in fams {
    guard let byFeet = f[fam] else { continue }
    var b: (Int, Double, Int)?
    for (ft, (c, s)) in byFeet {
      let cc = c + (p.fam[fam] ?? 0) + (p.feet[fam]?[ft] ?? 0)
      if b == nil || cc < b!.1 || (cc == b!.1 && ft < b!.0) { b = (ft, cc, s) }
    }
    if let b { out.append((fam, b.0, b.1, b.2)) }
  }
  return out.sorted { ($0.2, fams.firstIndex(of: $0.0)!) < ($1.2, fams.firstIndex(of: $1.0)!) }
}
func run(_ p: P, verbose: Bool) -> (Int, Int, Int, Int) {
  var definite = 0, right = 0, wrong = 0, wright = 0
  var wrongs: [String] = [], wwrong: [String] = []
  var margins: [(Double, String, String)] = []
  for id in order {
    let g = gold[id]!
    let b = best(fits[id]![0]!, p)
    let m = b[1].2 - b[0].2
    let need = p.margin + p.shortM * Double(max(0, p.shortL - b[0].3))
    margins.append((m - need, id, b[0].0 == g ? "ok" : "WRONG:" + b[0].0))
    if m >= need { definite += 1; if b[0].0 == g { right += 1 } else { wrong += 1; wrongs.append("\(id) \(g)→\(b[0].0) m=\(String(format: "%.2f", m)) need=\(String(format: "%.2f", need))") } }
    var sums: [String: Double] = [:]
    for (_, f) in fits[id]! { for x in best(f, p) { sums[x.0, default: 0] += x.2 } }
    let ws = sums.sorted { $0.value < $1.value }
    if ws[0].key == g && ws[1].value - ws[0].value > p.wm { wright += 1 } else { wwrong.append("\(id) \(g)→\(ws[0].key) m=\(String(format: "%.2f", ws[1].value - ws[0].value))") }
  }
  if verbose {
    print("definite \(definite)/\(order.count) (\(String(format: "%.1f", Double(definite) * 100 / Double(order.count)))%) right \(right) WRONG \(wrong)  window \(wright)/\(order.count)")
    for w in wrongs { print("  wrong \(w)") }
    for w in wwrong { print("  window \(w)") }
  }
  return (definite, right, wrong, wright)
}
// Params from args: fam=t:0.2,a:0.3,d:0.3 margin=0.5 shortM=0.1 shortL=10 wm=0 feet=i8:1,i1:1,...
var p = P(fam: [:], feet: [:], margin: 0.5, shortM: 0, shortL: 0, wm: 0)
let code = ["i": "iambic", "t": "trochaic", "a": "anapestic", "d": "dactylic"]
for arg in a.dropFirst(3) {
  let kv = arg.split(separator: "=", maxSplits: 1).map(String.init)
  switch kv[0] {
  case "fam": for x in kv[1].split(separator: ",") { let y = x.split(separator: ":"); p.fam[code[String(y[0])]!] = Double(y[1])! }
  case "feet": for x in kv[1].split(separator: ",") { let y = x.split(separator: ":"); let f = code[String(y[0].prefix(1))]!; p.feet[f, default: [:]][Int(y[0].dropFirst())!] = Double(y[1])! }
  case "margin": p.margin = Double(kv[1])!
  case "shortM": p.shortM = Double(kv[1])!
  case "shortL": p.shortL = Int(kv[1])!
  case "wm": p.wm = Double(kv[1])!
  default: break
  }
}
_ = run(p, verbose: true)
if a.contains("dist") {
  var lines: [(Double, String)] = []
  for id in order {
    let b = best(fits[id]![0]!, p)
    lines.append((b[1].2 - b[0].2, "\(id) \(gold[id]!) best=\(b[0].0)\(b[0].1) 2nd=\(b[1].0)\(b[1].1) syl=\(b[0].3) \(b[0].0 == gold[id]! ? "" : "  <<WRONG")"))
  }
  for (m, s) in lines.sorted(by: { $0.0 < $1.0 }) { print(String(format: "%.2f  ", m) + s) }
}
if a.contains("pairs") {
  var pairs: [String: [String]] = [:]
  for id in order {
    let b = best(fits[id]![0]!, p)
    let m = b[1].2 - b[0].2
    let need = p.margin + p.shortM * Double(max(0, p.shortL - b[0].3))
    if m < need || b[0].0 != gold[id]! {
      let other = b[0].0 == gold[id]! ? b[1].0 : b[0].0
      pairs["\(gold[id]!) vs \(other)\(b[0].0 == gold[id]! ? "" : (m >= need ? " WRONG" : " (unclear, lost)"))", default: []].append(id + String(format: "(%.2f)", b[0].0 == gold[id]! ? m : -m))
    }
  }
  for (k, v) in pairs.sorted(by: { $0.value.count > $1.value.count }) { print("\(v.count)\t\(k): \(v.joined(separator: " "))") }
}
if a.contains("distp") {
  var lines: [(Double, String)] = []
  for id in order {
    let b = best(fits[id]![0]!, p)
    lines.append((b[1].2 - b[0].2, "\(id) \(gold[id]!) best=\(b[0].0)\(b[0].1) 2nd=\(b[1].0)\(b[1].1) syl=\(b[0].3) \(b[0].0 == gold[id]! ? "" : "  <<WRONG")"))
  }
  for (m, s) in lines.sorted(by: { $0.0 < $1.0 }) { print(String(format: "%.2f  ", m) + s) }
}
