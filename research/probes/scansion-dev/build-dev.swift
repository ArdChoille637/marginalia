// Builds dev-lines.tsv from dev-src.txt: finds each line in its source text and adds its stanza window
// (the line plus up to 3 neighbouring lines of the same stanza or passage, joined with " | ").
// swiftc -O build-dev.swift -o /tmp/build-dev && /tmp/build-dev dev-src.txt <pdtext/zim-verse dir> > dev-lines.tsv
import Foundation

func fail(_ s: String) -> Never { FileHandle.standardError.write(Data((s + "\n").utf8)); exit(1) }

/// Editorial markers ([mg], [303], [lp]) removed; NBSPs and outer spaces trimmed.
func clean(_ s: String) -> String {
  var t = s.replacingOccurrences(of: "\u{00A0}", with: " ")
  t = t.replacingOccurrences(of: #"\[[0-9a-zA-Z]{1,4}\]"#, with: "", options: .regularExpression)
  return t.trimmingCharacters(in: .whitespaces)
}
/// For matching only: quotes straightened, dashes as "--", spaces collapsed.
func key(_ s: String) -> String {
  var t = clean(s)
  for (a, b) in [("\u{2019}", "'"), ("\u{2018}", "'"), ("\u{201C}", "\""), ("\u{201D}", "\""), ("\u{2014}", "--")] {
    t = t.replacingOccurrences(of: a, with: b)
  }
  return t.split(separator: " ").joined(separator: " ")
}

let args = CommandLine.arguments
guard args.count == 3 else { fail("usage: build-dev <dev-src.txt> <verse dir>") }
guard let src = try? String(contentsOfFile: args[1], encoding: .utf8) else { fail("can't read \(args[1])") }
var texts: [String: [String]] = [:]

print("id\tfamily\tmeter_given\tline\twindow\tscan")
var n = 0
for raw in src.split(separator: "\n", omittingEmptySubsequences: true) where !raw.hasPrefix("#") {
  let f = raw.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
  guard f.count == 6 else { fail("bad record: \(raw)") }
  let (id, family, meter, file, line, scan) = (f[0], f[1], f[2], f[3], f[4], f[5])
  if texts[file] == nil {
    guard let t = try? String(contentsOfFile: args[2] + "/" + file, encoding: .utf8) else { fail("can't read \(file)") }
    texts[file] = t.components(separatedBy: "\n")
  }
  let lines = texts[file]!
  let want = key(line)
  let hits = lines.indices.filter { key(lines[$0]) == want }
  guard let at = hits.last else { fail("\(id): line not found in \(file): \(line)") }
  if hits.count > 1 { FileHandle.standardError.write(Data("\(id): \(hits.count) matches, using the last (the poem, after any essay quotation or contents line)\n".utf8)) }
  // Evangeline prints a blank line after every verse line: its passage is the run of non-blank lines up to the next
  // indented paragraph start. Elsewhere a stanza is a run of non-blank lines.
  let spaced = file == "evangeline.txt"
  func isBlank(_ i: Int) -> Bool { clean(lines[i]).isEmpty }
  func paraStart(_ i: Int) -> Bool { lines[i].hasPrefix("\u{00A0}\u{00A0}\u{00A0}\u{00A0}") || lines[i].hasPrefix("    ") }
  func neighbours(_ dir: Int) -> [Int] {
    var out: [Int] = []
    if spaced && dir < 0 && paraStart(at) { return out }   // the passage starts here
    var i = at + dir
    while i >= 0 && i < lines.count && out.count < 3 {
      if isBlank(i) { if spaced { i += dir; continue } else { break } }
      if spaced && dir > 0 && paraStart(i) { break }         // next passage
      out.append(i)
      if spaced && dir < 0 && paraStart(i) { break }         // first line of this passage
      i += dir
    }
    return out
  }
  let after = neighbours(1), before = neighbours(-1)
  var window = Array(after.prefix(3))
  if window.count < 3 { window = Array(before.prefix(3 - window.count)).reversed() + window }
  let all = (window.filter { $0 < at } + [at] + window.filter { $0 > at }).map { clean(lines[$0]) }
  print([id, family, meter, clean(lines[at]), all.joined(separator: " | "), scan].joined(separator: "\t"))
  n += 1
}
FileHandle.standardError.write(Data("\(n) lines\n".utf8))
