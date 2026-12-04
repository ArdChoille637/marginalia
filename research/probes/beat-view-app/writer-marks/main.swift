// Beat view harness for the writer's stress marks: drives the real BeatModel (stub AppModel, temp folder, real
// dictionary), checks the marks round-trip through the folder database, and renders the line views with ImageRenderer.
import AppKit
import MarginaliaKit
import SwiftUI

var failures = 0
@MainActor func check(_ ok: Bool, _ what: String) { print(ok ? "  ok   \(what)" : "  FAIL \(what)"); if !ok { failures += 1 } }
@MainActor func wait(_ what: String, _ cond: () -> Bool) async {
  for _ in 0..<200 { if cond() { return }; try? await Task.sleep(for: .milliseconds(25)) }
  check(false, "timed out waiting for \(what)")
}
let out = URL(fileURLWithPath: CommandLine.arguments[1])

@MainActor func render<V: View>(_ v: V, _ name: String, width: CGFloat = 360) {
  let r = ImageRenderer(content: v.frame(width: width).background(Color(hex: ThemeSpec.named("linen").panel)))
  r.scale = 2
  guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
        let png = rep.representation(using: .png, properties: [:]) else { check(false, "render \(name)"); return }
  try? png.write(to: out.appendingPathComponent("\(name).png"))
  print("  rendered \(name).png")
}

let poem = "# Sonnet\n\nShall I compare thee to a summer's day?\nThou art more lovely and more temperate:\n\nRough winds do shake the darling buds of May,\n"
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("beat-harness-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: dir.appendingPathComponent(".marginalia"), withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: dir) }
try Data(poem.utf8).write(to: dir.appendingPathComponent("Poem.md"))

let app = AppModel()
let ws = Workspace(root: dir)
app.workspace = ws
app.files = try ws.list()
app.selected = app.files.first
app.db = try AppDatabase(url: dir.appendingPathComponent(".marginalia/app.sqlite"))
app.text = poem
let doc = app.selected!.relativePath

let b = BeatModel(app: app)
b.documentLoaded()
b.shown = true
await wait("dictionary") { b.dictionary == .ready }
b.selectionChanged(NSRange(location: (poem as NSString).range(of: "compare").location, length: 0))
b.choose(.meter(Meter(.iambic, feet: 5)))
await wait("first scan") { b.scans.count == 2 && b.passage?.lines.count == 2 }
let theme = ThemeSpec.named("linen")
let font = NSFont(name: "Georgia", size: 15)!
@MainActor func lineViews(_ name: String) {
  let views = VStack(alignment: .leading, spacing: 6) {
    ForEach(b.scans.indices, id: \.self) { i in
      BeatLineView(scan: b.scans[i], caret: i == 0, metred: true, caption: nil, theme: theme, font: font)
    }
  }.padding(8)
  render(views, name)
}
print("Before any mark")
let before = b.scans[0]
check(before.writerMarks.isEmpty && b.shownMarkCount == 0, "no writer marks to start with (\(before.scan))")
lineViews("1-before")
let com = before.syllables.indices.first { before.words[before.syllables[$0].word].text == "compare" }!

print("Click com- (cycle): stressed")
b.changeMark(.cycle, line: 0, syllable: com)
await wait("rescan after click") { b.scans.first?.writerMarks == [com] }
let s1 = b.scans[0]
check(s1.syllables[com].mark == "/" && s1.syllables[com].writerMark && b.shownMarkCount == 1, "click 1: com- is the writer's / (\(s1.scan))")
check(app.db!.stressMarks(doc: doc)["Shall I compare thee to a summer's day?"]?[com]?.stressed == true,
      "click 1: kept in the folder database under the line's text")
let piecesS1 = BeatLineView.pieces(s1)
let comPiece = piecesS1.first { $0.syllables.contains(com) }!
check(comPiece.writer == [true], "the piece over com- carries the writer flag (drawn underlined)")
check(BeatLineView.pieceLabel(comPiece, scan: s1, metred: true).contains("your mark"),
      "VoiceOver: '\(BeatLineView.pieceLabel(comPiece, scan: s1, metred: true))'")
let spoken = BeatLineView.spoken(s1, pieces: piecesS1, metred: true, caption: nil, caret: true)
check(spoken.contains("You marked com (in compare) as stressed"), "VoiceOver line summary includes the plain note: \(spoken)")
lineViews("2-com-stressed")

print("Mark -pare light (menu)")
b.changeMark(.light, line: 0, syllable: com + 1)
await wait("rescan after menu") { b.scans.first?.writerMarks == [com, com + 1] }
let s2 = b.scans[0]
check(s2.syllables[com].beat == true && s2.syllables[com + 1].beat == false && before.syllables[com].beat == false,
      "beats re-fit around the marks: com- now on the beat (\(before.scan) → \(s2.scan))")
lineViews("3-com-stressed-pare-light")
render(VStack(alignment: .leading, spacing: 6) { BeatLineView(scan: b.scans[0], caret: true, metred: true, caption: nil, theme: ThemeSpec.named("slate"), font: font) }.padding(8).background(Color(hex: ThemeSpec.named("slate").panel)), "3b-dark-theme")
render(BeatView(b: b, theme: theme, style: EditorStyle(theme: theme, fontName: "Georgia", fontSize: 15, lineHeight: 1.5,
                                                       columnWidth: 640, focus: false, typewriter: false, spelling: false))
         .frame(height: 420), "4-panel-header-footer")

print("Other lines keep the dictionary's reading; plain stress keeps the marks")
check(b.scans[1].writerMarks.isEmpty, "the second line has no marks")
b.choose(.plain)
await wait("plain rescan") { b.scans.first?.meter == nil && b.scans.first?.writerMarks == [com, com + 1] }
check(b.scans[0].syllables[com].mark == "/" && b.scans[0].syllables[com + 1].mark == "x", "plain stress: the writer's marks shown (\(b.scans[0].scan))")
render(VStack { BeatLineView(scan: b.scans[0], caret: true, metred: false, caption: nil, theme: theme, font: font) }.padding(8), "5-plain-stress")
b.choose(.meter(Meter(.iambic, feet: 5)))
await wait("meter rescan") { b.scans.first?.meter != nil }

print("Cycle back to the dictionary")
b.changeMark(.cycle, line: 0, syllable: com)   // stressed → light
await wait("cycle to light") { b.scans.first.map { $0.syllables[com].mark == "x" && $0.syllables[com].writerMark } == true }
b.changeMark(.cycle, line: 0, syllable: com)   // light → dictionary
await wait("cycle to dictionary") { b.scans.first.map { !$0.syllables[com].writerMark } == true }
check(app.db!.stressMarks(doc: doc)["Shall I compare thee to a summer's day?"]?[com] == nil, "the third click forgets the mark in the database")

print("Clear my marks in this stanza; reload; a changed line")
b.changeMark(.stressed, line: 1, syllable: 0)
await wait("mark on line 2") { b.scans.count == 2 && b.scans[1].writerMarks == [0] }
b.clearShownMarks()
await wait("cleared") { b.shownMarkCount == 0 }
check(app.db!.stressMarks(doc: doc).isEmpty, "Clear my marks in this stanza: none left in the database")
b.changeMark(.stressed, line: 1, syllable: 0)
await wait("mark again") { b.shownMarkCount == 1 }
let b2 = BeatModel(app: app)
b2.documentLoaded(); b2.shown = true
await wait("second model dictionary") { b2.dictionary == .ready }
b2.selectionChanged(NSRange(location: (poem as NSString).range(of: "lovely").location, length: 0))
await wait("second model scan") { b2.scans.count == 2 }
check(b2.scans[1].writerMarks == [0], "a fresh model (the document opened again) reads the marks back")
app.text = poem.replacingOccurrences(of: "more temperate", with: "more temp'rate")
b2.documentLoaded()
check(app.db!.stressMarks(doc: doc).isEmpty, "opening the document with that line changed forgets its marks")
b.shown = false; b2.shown = false
print(failures == 0 ? "\nHARNESS PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
