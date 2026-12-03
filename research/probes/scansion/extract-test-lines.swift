// Extract the 100 scansion test lines by the rule in research/22-scansion-probe.md.
// Swift port (2026-12-03) of the extraction first done with a Python script, which broke the
// project's Swift-only rule; the port must reproduce test-lines.tsv byte for byte.
//
// Text only: no scansion, no stress marks. Reads the tag-stripped Gutenberg texts in ZIM_VERSE,
// plus the raw HTML of PG 17135 (via zimprobe) to recover the drop-cap initials the stripped text lost.
// usage: swift extract-test-lines.swift [out.tsv]   (default: test-lines.tsv next to this script)
import Foundation

let ZIM_VERSE = "/Volumes/ExtSSD/Claude/marginalia-build/pdtext/zim-verse"
let ZIMPROBE = "/Volumes/ExtSSD/Claude/marginalia-build/zimprobe"
let ZIM = "/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim"
let VISIT_ENTRY = "1409631"  // "Twas the Night before Christmas: A Visit from St. Nicholas.17135"
let OUT = CommandLine.arguments.count > 1 ? CommandLine.arguments[1]
  : URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("test-lines.tsv").path

let NBSP = "\u{00A0}"

func fail(_ msg: String) -> Never { FileHandle.standardError.write((msg + "\n").data(using: .utf8)!); exit(1) }
func check(_ ok: Bool, _ msg: @autoclosure () -> String) { if !ok { fail("assertion failed: " + msg()) } }

func re(_ p: String, _ opts: NSRegularExpression.Options = []) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: opts) }
func sub(_ s: String, _ p: NSRegularExpression, _ t: String) -> String {
  p.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: t)
}
func fullmatch(_ s: String, _ p: String) -> Bool {
  let r = re("^(?:" + p + ")$"); return r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
}

let bracketMarker = re("\\[[0-9a-z]+\\]"), spaces = re("\\s+")
/// Collapse whitespace (incl. NBSP), drop editorial bracket markers, trim.
func clean(_ s0: String) -> String {
  var s = s0.replacingOccurrences(of: NBSP, with: " ")
  s = sub(s, bracketMarker, "")  // Byron Vol. 3 page/footnote markers: [405] [304] [mm]
  s = sub(s, spaces, " ").trimmingCharacters(in: .whitespacesAndNewlines)
  check(!s.contains("\t"), "tab in line")
  return s
}
func stripSet(_ s: String, _ chars: String) -> String { s.trimmingCharacters(in: CharacterSet(charactersIn: chars)) }

func read(_ name: String) -> [String] {
  guard let t = try? String(contentsOfFile: ZIM_VERSE + "/" + name, encoding: .utf8) else { fail("cannot read \(name)") }
  return t.components(separatedBy: "\n")
}

func findLine(_ lines: [String], _ text: String, _ start: Int = 0) -> Int {
  for i in start..<lines.count where stripSet(lines[i], " \t" + NBSP) == text { return i }
  fail("heading not found: \(text)")
}

/// Verse lines in [lo, hi) grouped into stanzas split on blank lines.
func stanzas(_ lines: [String], _ lo: Int, _ hi: Int, skip: Set<String> = []) -> [[String]] {
  var out: [[String]] = [], cur: [String] = []
  for raw in lines[lo..<hi] {
    let t = clean(raw)
    if skip.contains(t) { continue }
    if t.isEmpty { if !cur.isEmpty { out.append(cur); cur = [] }; continue }
    cur.append(t)
  }
  if !cur.isEmpty { out.append(cur) }
  return out
}

/// Test line k (0-based) plus up to 3 neighbours from the same stanza: the lines just after it;
/// if fewer than 3 follow, fill with the lines just before.
func window(_ st: [String], _ k: Int) -> String {
  let after = Array(st[min(k + 1, st.count)..<min(k + 4, st.count)])
  let need = 3 - after.count
  let before = Array(st[max(0, k - need)..<k])
  return (before + [st[k]] + after).joined(separator: " / ")
}

var rows: [(String, String, Int, String, String, String)] = []
func add(_ family: String, _ work: String, _ pg: Int, _ meter: String, _ st: [String], _ k: Int) {
  rows.append((family, work, pg, meter, st[k], window(st, k)))
}

func roman(_ n0: Int) -> String {
  var n = n0, s = ""
  for (v, r) in [(100, "C"), (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
    while n >= v { s += r; n -= v }
  }
  return s
}

// ---------- Iambic: Shakespeare, Sonnets (PG 1041) ----------
let son = read("sonnets.txt")
var heads: [String: Int] = [:]
for (i, raw) in son.enumerated() {
  let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
  if fullmatch(t, "[IVXLC]+"), heads[t] == nil { heads[t] = i }
}
let order = heads.sorted { $0.value < $1.value }
var pos: [String: Int] = [:]
for (idx, kv) in order.enumerated() { pos[kv.key] = idx }
for n in stride(from: 103, to: 152, by: 4) {
  let r = roman(n)
  let lo = heads[r]! + 1
  let hi = pos[r]! + 1 < order.count ? order[pos[r]! + 1].value : son.count
  let st = stanzas(son, lo, hi).flatMap { $0 }  // a sonnet is one stanza (couplet indented)
  check(st.count == 14, "\(r) has \(st.count) lines")
  add("iambic", "Shakespeare, Sonnets \(n) (line 1)", 1041, "iambic:5", st, 0)
}

// ---------- Iambic: Coleridge, Ancient Mariner (PG 151), Part the First ----------
let mar = read("mariner.txt")
let p1 = findLine(mar, "PART THE FIRST.", 250)
let p2 = findLine(mar, "PART THE SECOND.", p1 + 1)
let mst = stanzas(mar, p1 + 1, p2)
check(mst.count == 20, "Mariner I has \(mst.count) stanzas")
for s in [1, 5, 9, 13, 17, 21] {
  // Part the First has only 20 stanzas: rule stanza 21 -> nearest existing stanza, 20 (logged).
  let used = min(s, mst.count)
  let tag = "stanza \(used)" + (used != s ? " (rule: \(s); Part the First has \(mst.count))" : "")
  let st = mst[used - 1]
  add("iambic", "Coleridge, Ancient Mariner I, \(tag), line 1", 151, "iambic:4", st, 0)
  add("iambic", "Coleridge, Ancient Mariner I, \(tag), line 2", 151, "iambic:3", st, 1)
}

// ---------- Trochaic: Longfellow, Hiawatha (PG 19), line 10 of sections I-XIII ----------
let hia = read("hiawatha.txt")
let secs = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV"]
var starts: [Int] = []
var cursor = 400  // past the contents list and the Introduction's opening
for name in secs { let i = findLine(hia, name, cursor); starts.append(i); cursor = i + 1 }
for (j, name) in secs.dropLast().enumerated() {
  let lo = starts[j] + 2  // skip the numeral and the section title line
  let hst = stanzas(hia, lo, starts[j + 1])
  let flat = hst.enumerated().flatMap { (si, s) in s.indices.map { (si, $0) } }
  let (si, li) = flat[9]
  add("trochaic", "Longfellow, Hiawatha \(name), line 10", 19, "trochaic:4", hst[si], li)
}

// ---------- Trochaic: Poe, The Raven (PG 55749), line 1 of stanzas 1-12 ----------
let rav = read("raven.txt")
let r0 = findLine(rav, "The Raven", 970)
guard let r1 = (r0..<rav.count).first(where: { rav[$0].hasPrefix("Here ends The Raven") }) else { fail("Raven end") }
let rst = stanzas(rav, r0 + 1, r1, skip: ["Copyright 1906 by The Harwell-Evans Co."])
check(rst.count == 18 && rst.allSatisfy { $0.count == 6 }, "Raven stanzas \(rst.map(\.count))")
for s in 1...12 { add("trochaic", "Poe, The Raven, stanza \(s), line 1", 55749, "trochaic:8", rst[s - 1], 0) }

// ---------- Anapestic: Moore, A Visit from St. Nicholas (PG 17135) ----------
func zimGet(_ entry: String) -> String {
  let p = Process(); p.executableURL = URL(fileURLWithPath: ZIMPROBE)
  p.arguments = [ZIM, "get", entry]
  let out = Pipe(); p.standardOutput = out
  do { try p.run() } catch { fail("zimprobe: \(error)") }
  let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
  check(p.terminationStatus == 0, "zimprobe exit \(p.terminationStatus)")
  guard let s = String(data: d, encoding: .utf8) else { fail("zimprobe output not UTF-8") }
  return s
}
/// The subset of html.unescape this page needs: numeric references and the common named entities.
/// Any other named entity stops the run, so a gap can't pass silently.
let entity = re("&(#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);")
let named: [String: String] = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": NBSP,
  "rsquo": "\u{2019}", "lsquo": "\u{2018}", "rdquo": "\u{201D}", "ldquo": "\u{201C}",
  "mdash": "\u{2014}", "ndash": "\u{2013}", "hellip": "\u{2026}"]
func unescape(_ s: String) -> String {
  var out = "", last = s.startIndex
  for m in entity.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
    let r = Range(m.range, in: s)!, body = String(s[Range(m.range(at: 1), in: s)!])
    out += s[last..<r.lowerBound]
    if body.hasPrefix("#x") || body.hasPrefix("#X") { out += String(UnicodeScalar(UInt32(body.dropFirst(2), radix: 16)!)!) }
    else if body.hasPrefix("#") { out += String(UnicodeScalar(UInt32(body.dropFirst())!)!) }
    else if let v = named[body] { out += v }
    else { fail("unhandled HTML entity &\(body);") }
    last = r.upperBound
  }
  return out + s[last...]
}
let rawVisit = zimGet(VISIT_ENTRY)
guard let mcc = rawVisit.range(of: "E. McC.") else { fail("Visit marker") }
let body = String(rawVisit[mcc.lowerBound...])
let block = re("<div class=\"initial\">\\s*<img alt=\"([A-Z])\"[^>]*/></div>\\s*<p[^>]*>(.*?)</p>", [.dotMatchesLineSeparators])
let br = re("<br\\s*/?>"), tag = re("<[^>]+>")
var vst: [[String]] = []
for m in block.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
  let initial = String(body[Range(m.range(at: 1), in: body)!]), para = String(body[Range(m.range(at: 2), in: body)!])
  var parts: [String] = [], last = para.startIndex
  for b in br.matches(in: para, range: NSRange(para.startIndex..., in: para)) {
    let r = Range(b.range, in: para)!; parts.append(String(para[last..<r.lowerBound])); last = r.upperBound
  }
  parts.append(String(para[last...]))
  var lines = parts.map { clean(unescape(sub($0, tag, ""))) }.filter { !$0.isEmpty }
  lines[0] = initial + lines[0]  // restore the decorated initial (img alt) lost in the stripped text
  vst.append(lines)
}
check(vst.count == 14 && vst.allSatisfy { $0.count == 4 }, "Visit blocks \(vst.map(\.count))")
let vflat = vst.enumerated().flatMap { (si, s) in s.indices.map { (si, $0) } }
for n in stride(from: 1, to: 50, by: 4) {
  let (si, li) = vflat[n - 1]
  add("anapestic", "Moore, A Visit from St. Nicholas, line \(n)", 17135, "anapestic:4", vst[si], li)
}

// ---------- Anapestic: Byron, The Destruction of Sennacherib (PG 21811) ----------
let byr = read("byron3.txt")
let b0 = findLine(byr, "THE DESTRUCTION OF SENNACHERIB.", 17000)
guard let b1 = (b0..<byr.count).first(where: { byr[$0].hasPrefix("Seaham, Feb. 17, 1815.") }) else { fail("Byron end") }
let bst = stanzas(byr, b0 + 1, b1).filter { !($0.count == 1 && fullmatch($0[0], "[IVX]+\\.")) }
check(bst.count == 6 && bst.allSatisfy { $0.count == 4 }, "Sennacherib stanzas \(bst.map(\.count))")
for s in 1...6 {
  for k in [0, 2] {
    add("anapestic", "Byron, Destruction of Sennacherib, stanza \(roman(s)), line \(k + 1)", 21811, "anapestic:4", bst[s - 1], k)
  }
}

// ---------- Dactylic: Longfellow, Evangeline (PG 2039) ----------
let eva = read("evangeline.txt")
/// Evangeline prints every verse line followed by a blank line; a verse paragraph starts on a line
/// indented with four NBSPs (continuations have two).
func paragraphs(_ lo: Int, _ hi: Int) -> [[String]] {
  var paras: [[String]] = []
  for raw in eva[lo..<hi] {
    if clean(raw).isEmpty { continue }
    let lead = raw.prefix { $0 == " " || String($0) == NBSP }
    let nb = lead.filter { String($0) == NBSP }.count
    if nb >= 4 || paras.isEmpty { paras.append([]) }
    paras[paras.count - 1].append(clean(raw))
  }
  return paras
}
guard let ePre = eva.indices.first(where: { eva[$0].contains("THIS is the forest primeval") }) else { fail("Prelude") }
let eP1 = findLine(eva, "PART THE FIRST.", ePre)
let eP2 = findLine(eva, "PART THE SECOND.", eP1)
let prelude = paragraphs(ePre, eP1)
let pflat = prelude.enumerated().flatMap { (pi, p) in p.indices.map { (pi, $0) } }
check(pflat.count == 19, "Prelude has \(pflat.count) lines")
for n in [1, 11, 21] {
  let used = min(n, pflat.count)  // Prelude has 19 lines: rule line 21 -> nearest existing line, 19 (logged).
  let tag = "line \(used)" + (used != n ? " (rule: \(n); Prelude has \(pflat.count))" : "")
  let (pi, li) = pflat[used - 1]
  add("dactylic", "Longfellow, Evangeline, Prelude \(tag)", 2039, "dactylic:6", prelude[pi], li)
}
for (part, plo, phi) in [("First", eP1, eP2), ("Second", eP2, eva.count)] {
  var cur = plo + 1
  for name in ["I", "II", "III", "IV", "V"] {
    guard let i = (cur..<phi).first(where: { [name, name + "."].contains(stripSet(eva[$0], " " + NBSP)) }) else { fail("Evangeline \(part) \(name)") }
    cur = i + 1
    let paras = paragraphs(i + 1, phi)
    add("dactylic", "Longfellow, Evangeline, Part the \(part) \(name), line 1", 2039, "dactylic:6", paras[0], 0)
  }
}

// ---------- Dactylic: Tennyson, The Charge of the Light Brigade (PG 23597) ----------
let ten = read("tennyson-beauties.txt")
guard let t0 = ten.indices.first(where: { ten[$0].trimmingCharacters(in: .whitespacesAndNewlines) == "ContentsTHE CHARGE OF THE LIGHT BRIGADE." }) else { fail("Charge start") }
guard let t1 = (t0..<ten.count).first(where: { ten[$0].hasPrefix("ContentsFROM") }) else { fail("Charge end") }
let tst = stanzas(ten, t0 + 1, t1)
  .filter { !($0.count == 1 && fullmatch($0[0], "[IVX]+\\.")) }
  .filter { !($0.count == 1 && $0[0].hasPrefix("\"")) }  // illustration caption
check(tst.map(\.count) == [8, 9, 9, 12, 11, 6], "Charge stanzas \(tst.map(\.count))")
for s in 1...4 {
  for k in 0..<3 {
    add("dactylic", "Tennyson, Charge of the Light Brigade, stanza \(roman(s)), line \(k + 1)", 23597, "dactylic:2", tst[s - 1], k)
  }
}

// ---------- write ----------
check(rows.count == 100, "\(rows.count) rows")
var text = "id\tfamily\twork\tpg_id\tmeter_given\tline\twindow\n"
for (n, r) in rows.enumerated() {
  text += "c" + String(format: "%03d", n + 1) + "\t\(r.0)\t\(r.1)\t\(r.2)\t\(r.3)\t\(r.4)\t\(r.5)\n"
}
try! text.write(toFile: OUT, atomically: true, encoding: .utf8)
FileHandle.standardError.write("wrote \(rows.count) rows to \(OUT)\n".data(using: .utf8)!)
