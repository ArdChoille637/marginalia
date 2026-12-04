import AppKit
import MarginaliaKit
// Review 5, item 5: how long the main thread is held when a long poem with many marks is opened, and when it is left
// within a second of an edit (measured as in review 4b: the 2,000-line poem, 100 refrain lines and 100 other lines
// marked, one meter choice, the panel closed; median of 7 and of 5 runs).
try? await Task.sleep(for: .milliseconds(1))
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("v6time-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: dir.appendingPathComponent(".marginalia"), withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: dir) }
let R = "Do not go gentle into that good night,", A2 = "Rage, rage against the dying of the light."
var big: [String] = ["# Untitled", ""], stanzas = 0
while big.count < 2000 {
  for k in 0..<3 { big.append("Line \(stanzas) \(k) of a long poem with several words in it,") }
  big.append(stanzas % 2 == 0 ? R : A2); big.append(""); stanzas += 1
}
let bigText = big.joined(separator: "\n")
try Data(bigText.utf8).write(to: dir.appendingPathComponent("Big.md"))
try Data("small\n".utf8).write(to: dir.appendingPathComponent("Small.md"))
let app = AppModel()
let ws = Workspace(root: dir)
app.workspace = ws; app.files = try ws.list()
let bigF = app.files.first { $0.relativePath == "Big.md" }!, smallF = app.files.first { $0.relativePath == "Small.md" }!
app.db = try AppDatabase(url: dir.appendingPathComponent(".marginalia/app.sqlite"))
let d = BeatDocument(bigText), key = d.layoutKey
var lines: [BeatLineAnchor: AppDatabase.StressLine] = [:]
let anchors = d.verseLineAnchors
let refr = anchors.filter { $0.text == R || $0.text == A2 }.prefix(100), oth = anchors.filter { !($0.text == R || $0.text == A2) }.prefix(100)
for (k, a) in (Array(refr) + Array(oth)).enumerated() { lines[a] = AppDatabase.StressLine(marks: [WriterStress(stressed: true, word: k % 6, part: 0, of: 1)], layout: key, copies: d.copies(ofText: a.text)) }
_ = app.db!.replaceStressLines(lines, doc: "Big.md", ifStill: nil)
app.db!.setBeatChoices(["Untitled": AppDatabase.BeatChoiceRow(choice: "iambic 5", opening: d.opening(ofSection: "Untitled"))], doc: "Big.md")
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
print("BeatModel.documentLoaded (panel closed) on 2000-line poem, 200 marks + 1 choice: median \(String(format: "%.1f", ts[3])) ms, slowest \(String(format: "%.1f", ts[6]))")
print("marks in db after: \(app.db!.stressMarks(doc: "Big.md").count)")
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
print("leaving the big doc within 1 s of an edit (settle + save): median \(String(format: "%.1f", tl[2])) ms")
print("choice in db after: \(app.db!.beatChoices(doc: "Big.md"))")
exit(0)
