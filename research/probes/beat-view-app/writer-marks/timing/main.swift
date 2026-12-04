import AppKit
import MarginaliaKit
// Reviews 5 and 6, speed: how long the main thread is held when a long poem with many marks is opened, and when it is
// left within a second of an edit (measured as in review 4b: the 2,000-line poem, 100 refrain lines and 100 other lines
// marked, one meter choice, the panel closed; median of 7 and of 5 runs).
// Review 6 adds the texts the checkers used to break review 5's numbers: one ’ in the whole poem; a ’ and a — in every
// stanza; every line marked up (a wiki link, an entity, a tag, a comment, a <br>); and the text handed over as the
// editor hands it (an NSString).
try? await Task.sleep(for: .milliseconds(1))
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("v6time-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: dir.appendingPathComponent(".marginalia"), withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: dir) }
let R = "Do not go gentle into that good night,", A2 = "Rage, rage against the dying of the light."
enum Kind: String, CaseIterable {
  case plain = "plain ASCII", oneCurly = "one ’ in the poem", curly = "a ’ and a — in every stanza", markup = "every line marked up"
  case bridged = "a ’ and a — in every stanza, as an NSString"
}
func text(_ kind: Kind) -> String {
  var big: [String] = ["# Untitled", ""], stanzas = 0
  while big.count < 2000 {
    for k in 0..<3 {
      if kind == .markup {
        big.append("Line \(stanzas) \(k) of a [[long|long]] poem&mdash;with <i>several</i> words <!-- n --> in it,<br>and more")
      } else if (kind == .curly || kind == .bridged) && k == 0 {
        big.append("Line \(stanzas) \(k) of a long poem’s words — and several in it,")
      } else {
        big.append("Line \(stanzas) \(k) of a long poem with several words in it,")
      }
    }
    big.append(stanzas % 2 == 0 ? R : A2); big.append(""); stanzas += 1
  }
  if kind == .oneCurly { big[2] = "Line 0 0 of a long poem’s words in it," }
  let t = big.joined(separator: "\n")
  return kind == .bridged ? NSString(string: t) as String : t
}
try Data("small\n".utf8).write(to: dir.appendingPathComponent("Small.md"))
for kind in Kind.allCases {
  let bigText = text(kind), name = "Big-\(Kind.allCases.firstIndex(of: kind)!).md"
  try Data(bigText.utf8).write(to: dir.appendingPathComponent(name))
  let app = AppModel()
  let ws = Workspace(root: dir)
  app.workspace = ws; app.files = try ws.list()
  let bigF = app.files.first { $0.relativePath == name }!, smallF = app.files.first { $0.relativePath == "Small.md" }!
  app.db = try AppDatabase(url: dir.appendingPathComponent(".marginalia/app-\(name).sqlite"))
  let d = BeatDocument(bigText), key = d.layoutKey
  var lines: [BeatLineAnchor: AppDatabase.StressLine] = [:]
  let anchors = d.verseLineAnchors
  let refr = anchors.filter { $0.text == R || $0.text == A2 }.prefix(100), oth = anchors.filter { !($0.text == R || $0.text == A2) }.prefix(100)
  for (k, a) in (Array(refr) + Array(oth)).enumerated() {
    lines[a] = AppDatabase.StressLine(marks: [WriterStress(stressed: true, word: k % 6, part: 0, of: 1)], layout: key, copies: d.copies(ofText: a.text))
  }
  _ = app.db!.replaceStressLines(lines, doc: name, ifStill: nil)
  app.db!.setBeatChoices(["Untitled": AppDatabase.BeatChoiceRow(choice: "iambic 5", opening: d.opening(ofSection: "Untitled"))], doc: name)
  app.selected = smallF; app.text = "small\n"
  let b = BeatModel(app: app)
  b.shown = false
  b.documentLoaded()
  var ts: [Double] = []
  for _ in 0..<7 {
    app.selected = bigF; app.text = bigText
    let t0 = Date(); b.documentLoaded(); ts.append(Date().timeIntervalSince(t0) * 1000)
    app.selected = smallF; app.text = "small\n"; b.documentLoaded()
  }
  ts.sort()
  // Leaving the big doc after an edit, before the second has passed: the stored forms are brought up to date on the
  // main thread then (one reading of the text).
  var tl: [Double] = []
  for _ in 0..<5 {
    app.selected = bigF; app.text = bigText; b.documentLoaded()
    let at = (bigText as NSString).range(of: "Line 0 0").location   // typed in the poem's first line: its choice is kept
    let ns = NSMutableString(string: app.text); ns.insert("x", at: at)
    b.textEdited(ns, editedRange: NSRange(location: at, length: 1), changeInLength: 1); app.text = ns as String; b.textChanged()
    app.selected = smallF; app.text = "small\n"
    let t0 = Date(); b.documentLoaded(); tl.append(Date().timeIntervalSince(t0) * 1000)
  }
  tl.sort()
  print("\(kind.rawValue): open median \(String(format: "%.1f", ts[3])) ms (slowest \(String(format: "%.1f", ts[6]))); leave within 1 s of an edit median \(String(format: "%.1f", tl[2])) ms; marks kept \(app.db!.stressMarks(doc: name).count), choice \(app.db!.beatChoices(doc: name))")
}
exit(0)
