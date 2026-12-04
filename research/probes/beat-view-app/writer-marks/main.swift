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
/// The marks stored for copy `copy` of `line` (by its text and copy number as it was stored).
@MainActor func marksIn(_ line: String, copy: Int = 0) -> [WriterStress] {
  app.db!.stressMarks(doc: doc).filter { $0.key.text == line && $0.key.copy == copy }.values.flatMap { $0 }
}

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
check(marksIn("Shall I compare thee to a summer's day?").first?.stressed == true,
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
check(marksIn("Shall I compare thee to a summer's day?").map(\.part) == [1],
      "the third click forgets com-'s mark in the database; -pare's is kept")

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
b2.shown = false

// Third review (2026-12-04): the same model, on new texts.
@MainActor func open(_ text: String) async {
  app.text = text
  try? Data(text.utf8).write(to: dir.appendingPathComponent("Poem.md"))
  b.documentLoaded()
}
@MainActor func at(_ s: String, occurrence n: Int = 0) -> NSRange {
  var r = NSRange(location: 0, length: 0), from = 0
  let ns = app.text as NSString
  for _ in 0...n { r = ns.range(of: s, range: NSRange(location: from, length: ns.length - from)); from = NSMaxRange(r) }
  return NSRange(location: r.location, length: 0)
}
func sylls(_ s: LineScan, _ word: String) -> [Int] { s.syllables.indices.filter { s.words[s.syllables[$0].word].text == word } }

print("\nReview 3, finding 1: a click never erases the writer's mark on another syllable")
let th = "Th' eternal summer gilds them yet"
await open(th + "\n")
b.choose(.meter(Meter(.iambic, feet: 4)))
await wait("iambic 4 scan of th'") { b.scans.count == 1 && b.scans[0].syllables.count == 8 }
let sum4 = sylls(b.scans[0], "summer")[0]
b.changeMark(.light, line: 0, syllable: sum4)
await wait("sum- marked light") { b.scans.first?.writerMarks == [sum4] }
b.choose(.meter(Meter(.iambic, feet: 5)))
await wait("iambic 5 scan") { b.scans.first?.syllables.count == 9 && b.scans.first?.writerMarks.count == 1 }
let t5 = b.scans[0], sum5 = sylls(t5, "summer")[0], nal5 = sylls(t5, "eternal").last!
check(nal5 == sum4 && t5.writerMarks == [sum5], "under iambic 5, nal has sum-'s old place and the mark is still on sum- (\(t5.scan))")
b.changeMark(.cycle, line: 0, syllable: nal5)
await wait("nal clicked") { b.scans.first?.writerMarks.count == 2 }
let t5b = b.scans[0]
check(t5b.writerMarks == [nal5, sum5] && t5b.syllables[nal5].mark == "/" && t5b.syllables[sum5].mark == "x"
      && marksIn(th).count == 2,
      "one click on nal: nal is the writer's /, sum- keeps the writer's x, both in the database (\(t5b.scan))")
lineViews("6-review3-nal-and-sum")
print("Review 3, finding 2: th' joined to e- doesn't move a mark")
b.choose(.meter(Meter(.iambic, feet: 4)))
await wait("back to iambic 4") { b.scans.first?.syllables.count == 8 && b.scans.first?.writerMarks.count == 2 }
let t4 = b.scans[0], nal4 = sylls(t4, "eternal").last!
check(t4.writerMarks == [nal4, sum4] && t4.syllables[nal4].mark == "/" && t4.plainDeviations.contains("You marked nal (in eternal) as stressed; the dictionary reads it light."),
      "under iambic 4 (th'e- one syllable) both marks are where the writer put them: nal and sum- (\(t4.scan); \(t4.plainDeviations.first ?? ""))")

print("Review 3, finding 5: marks under another meter's reading; marks this meter leaves out")
let fl = "The heaven of the flower and every power"
await open(fl + "\n")
b.choose(.meter(Meter(.iambic, feet: 5)))
await wait("iambic 5 scan of flower") { b.scans.first?.syllables.count == 10 }
b.changeMark(.light, line: 0, syllable: sylls(b.scans[0], "power")[0])
await wait("power light") { b.scans.first?.writerMarks.count == 1 }
b.choose(.meter(Meter(.anapestic, feet: 4)))
await wait("anapestic scan") { b.scans.first?.syllables.count == 11 && b.scans.first?.writerMarks.count == 1 }
let ev = sylls(b.scans[0], "every")
b.changeMark(.stressed, line: 0, syllable: ev[2])   // -ry: its place under iambic 5 was power's
await wait("-ry marked") { b.scans.first?.writerMarks.count == 2 }
check(b.scans[0].writerMarks == [ev[2], sylls(b.scans[0], "power")[0]] && marksIn(fl).count == 2,
      "anapestic 4: marking -ry (power's old place) keeps power's mark (\(b.scans[0].scan))")
b.changeMark(.light, line: 0, syllable: ev[1])      // the middle syllable, which iambic 5 doesn't read
await wait("middle marked") { b.scans.first?.writerMarks.count == 3 }
b.choose(.meter(Meter(.iambic, feet: 5)))
await wait("iambic 5 again") { b.scans.first?.syllables.count == 10 && b.passage != nil }
check(b.shownMarkCount == 2 && b.keptMarkCount == 3,
      "iambic 5 reads ev'ry: 2 marks shown (ry, power), 3 kept, so the footer offers to clear them and says some don't show")
check(b.hiddenMarksNote?.hasPrefix("One of your marks on these lines is on a syllable this meter leaves out") == true,
      "review 4, D: the note says one mark is hidden (\(b.hiddenMarksNote ?? "no note"))")
render(BeatView(b: b, theme: theme, style: EditorStyle(theme: theme, fontName: "Georgia", fontSize: 15, lineHeight: 1.5,
                                                       columnWidth: 640, focus: false, typewriter: false, spelling: false))
         .frame(height: 420), "7-review3-footer-hidden-marks")
b.clearShownMarks()
await wait("cleared all three") { b.shownMarkCount == 0 }
check(marksIn(fl).isEmpty && b.keptMarkCount == 0, "Clear my marks: the one this meter leaves out goes too")

print("Review 3, finding 3: a refrain's copies keep their own marks")
let refrain = "And miles to go before I sleep,"
await open("# One\n\nThe woods are lovely, dark and deep,\n\(refrain)\n\nBut I have promises to keep,\n\(refrain)\n\n# Two\n\n\(refrain)\n")
b.selectionChanged(at("But I have"))
b.choose(.meter(Meter(.iambic, feet: 4)))
await wait("stanza 2") { b.passage?.lines == ["But I have promises to keep,", refrain] && b.scans.count == 2 }
b.changeMark(.stressed, line: 1, syllable: 0)
await wait("And marked in stanza 2") { b.scans.count == 2 && b.scans[1].writerMarks == [0] }
b.selectionChanged(at("The woods"))
await wait("stanza 1") { b.passage?.lines.first == "The woods are lovely, dark and deep," && b.scans.count == 2 }
check(b.scans[1].writerMarks.isEmpty && b.keptMarkCount == 0, "stanza 1's copy, never touched, shows no mark")
b.changeMark(.light, line: 1, syllable: 1)
await wait("miles marked in stanza 1") { b.scans.count == 2 && b.scans[1].writerMarks == [1] }
b.clearShownMarks()
await wait("stanza 1 cleared") { b.shownMarkCount == 0 }
check(marksIn(refrain, copy: 0).isEmpty && marksIn(refrain, copy: 1).count == 1 && marksIn(refrain, copy: 2).isEmpty,
      "Clear my marks in stanza 1 leaves stanza 2's copy its mark")
b.selectionChanged(at(refrain, occurrence: 2))
await wait("poem Two") { b.section?.key == "Two" }
b.choose(.meter(Meter(.iambic, feet: 4)))
await wait("poem Two scan") { b.scans.count == 1 && b.passage?.lines == [refrain] }
check(b.scans[0].writerMarks.isEmpty, "poem Two's copy, in another poem, shows no mark either")

print("Review 3, finding 7: a click on a line that just changed isn't lost")
b.selectionChanged(at("The woods"))
await wait("stanza 1 again") { b.passage?.lines.first == "The woods are lovely, dark and deep," }
pasteDiff(app.text.replacingOccurrences(of: "dark and deep,", with: "dark and deep!"))   // one edit, as the editor sends it
b.changeMark(.stressed, line: 0, syllable: 0)   // on the panel still showing the old line
check(marksIn("The woods are lovely, dark and deep,").isEmpty && marksIn("The woods are lovely, dark and deep!").isEmpty,
      "the click on the out-of-date line isn't taken (nothing stored under the old text)")
await wait("panel caught up") { b.passage?.lines.first == "The woods are lovely, dark and deep!" }
b.changeMark(.stressed, line: 0, syllable: 0)
await wait("click taken") { b.scans.first?.writerMarks == [0] }
check(marksIn("The woods are lovely, dark and deep!").count == 1, "the same click once the panel shows the new line: taken and kept")

print("Review 3, finding 4: two poems named Untitled keep their own meter when one is added above")
let woods = "Whose woods these are I think I know.", shall = "Shall I compare thee to a summer's day?"
await open("# Untitled\n\n\(woods)\n\n# Untitled\n\n\(shall)\n")
b.selectionChanged(at(woods)); b.choose(.meter(Meter(.iambic, feet: 4)))
b.selectionChanged(at(shall)); b.choose(.meter(Meter(.iambic, feet: 5)))
pasteDiff("# Untitled\n\nA new poem goes here\n\n" + app.text)
b.selectionChanged(at(woods))
await wait("woods after the new poem") { b.section?.key == "Untitled\u{1F}2" && b.scans.count == 1 }
check(b.choice == .meter(Meter(.iambic, feet: 4)), "while typing: the woods poem, now the second Untitled, still has iambic 4")
b.selectionChanged(at(shall))
await wait("shall") { b.section?.key == "Untitled\u{1F}3" && b.scans.count == 1 }
check(b.choice == .meter(Meter(.iambic, feet: 5)), "the sonnet, now the third, still has iambic 5")
b.selectionChanged(at("A new poem"))
await wait("new poem") { b.section?.key == "Untitled" }
check(b.choice == nil, "the new poem has no meter until the writer picks one")
b.choose(.plain)
check(app.db!.beatChoices(doc: doc) == ["Untitled": "plain", "Untitled\u{1F}2": "iambic 4", "Untitled\u{1F}3": "iambic 5"],
      "picking for the new poem stores each choice under its poem's key now (\(app.db!.beatChoices(doc: doc)))")
b.documentLoaded()
check(app.db!.beatChoices(doc: doc).count == 3, "opening the file again keeps all three")

print("Review 3, finding 8: a piece over several syllables")
let plainScanner = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: PronouncingDictionary.defaultIndexPath)))
let wl = plainScanner.plainBeats("and w and")
let pw = BeatLineView.pieces(wl).first { $0.text == "w" }!
check(pw.syllables.count == 3, "the piece over w holds 3 syllables (\(pw.syllables))")
check(BeatLineView.pieceLabel(pw, scan: wl, metred: false, target: 1).hasSuffix("3 syllables; syllable 2 is the one a click changes")
      && BeatLineView.helpText(pw, target: 1).contains("left and right arrow keys"),
      "VoiceOver and the tooltip say which syllable a click changes, and how to choose another")
let shaded = BeatLineView.markText(pw, target: 1, shade: .yellow)
check(shaded.runs.filter { $0.backgroundColor != nil }.count == 1, "the mark a click changes is shaded")
render(VStack { BeatLineView(scan: wl, caret: true, metred: false, caption: nil, theme: theme, font: font) }.padding(8), "8-review3-w-piece")

// Fourth review (2026-12-04).
/// Puts the cursor on the `n`th line with text `s` and waits until the panel shows its stanza for the text now. (The
/// cursor first goes to the empty last line, which has no stanza, so an older panel can't pass for the new one.)
@MainActor func show(_ s: String, occurrence n: Int = 0) async {
  b.selectionChanged(NSRange(location: (app.text as NSString).length, length: 0))
  await wait("cursor on the empty last line") { b.passage == nil && b.scans.isEmpty }
  b.selectionChanged(at(s, occurrence: n))
  await wait("the stanza of \(s.prefix(12))… (\(n))") {
    b.passage.map { p in p.caretLine.map { p.lines[$0] == s } == true } == true
      && b.scans.count == b.passage?.lines.count   // chosen or, with no choice, suggested (detection wired): always scanned
  }
}
/// The writer's marks shown on the `n`th line with text `s`.
/// Review 6: the choice for the lines above the first heading now goes when an edit takes their first line (deletes,
/// breaks or comments it out), or when it changed in another program. These checks are about marks, so the meter is
/// chosen again (plain stress: a mark is kept by its word, so it falls on the same syllable), and a note says so.
@MainActor func meterAgain() async {
  guard b.passage != nil, b.choice == nil else { return }
  print("  (the poem had lost its meter choice: chosen again)")
  b.choose(.plain)
  await wait("scanned again") { b.choice != nil && b.scans.count == b.passage?.lines.count }
}
@MainActor func shownMarks(_ s: String, occurrence n: Int = 0) async -> [Int] {
  await show(s, occurrence: n)
  if b.choice == nil { await meterAgain() }
  guard let p = b.passage, let k = p.caretLine, b.scans.indices.contains(k) else { return [-2] }
  return b.scans[k].writerMarks
}
/// A click on a syllable of the line at the cursor, made again if the panel was a moment behind (as the writer would).
@MainActor func click(_ c: BeatModel.MarkChange, syllable: Int, _ what: String, until done: () -> Bool) async {
  for _ in 0..<5 {
    if let k = b.passage?.caretLine { b.changeMark(c, line: k, syllable: syllable) }
    for _ in 0..<40 { if done() { return }; try? await Task.sleep(for: .milliseconds(25)) }
  }
  check(false, "the click never took: \(what)")
}
@MainActor func caretMarks() -> [Int]? { b.passage?.caretLine.flatMap { b.scans.indices.contains($0) ? b.scans[$0].writerMarks : nil } }
/// The text as the writer leaves it: one edit over the part that changed, sent the way the editor sends it.
@MainActor func typed(_ text: String) { pasteDiff(text) }
@MainActor func anchorsOf(_ line: String) -> [BeatLineAnchor] { app.db!.stressMarks(doc: doc).keys.filter { $0.text == line }.sorted { $0.copy < $1.copy } }

print("\nReview 4, A: each copy of a refrain keeps its own marks when a copy above is added, deleted or changed")
let R = "Do not go gentle into that good night,"
let oldAge = "Old age should burn and rave at close of day;", wiseMen = "Though wise men at their end know dark is right,"
let vil = "\(R)\n\(oldAge)\n\n\(wiseMen)\n\(R)\n"
/// The villanelle opened with no marks, then mark A ('Do' stressed) on the top copy and mark B ('night' light) on the
/// bottom copy (B only, with `onlyB`).
@MainActor func villanelle(onlyB: Bool = false) async {
  app.db!.clearStressMarks(doc: doc)
  await open(vil)
  await show(R)
  b.choose(.meter(Meter(.iambic, feet: 5)))
  await show(R)
  if !onlyB { await click(.stressed, syllable: 0, "A") { caretMarks() == [0] } }
  await show(R, occurrence: 1)
  await click(.light, syllable: 9, "B") { caretMarks() == [9] }
}
await villanelle()
let setTop = await shownMarks(R, occurrence: 0), setBottom = await shownMarks(R, occurrence: 1)
check(setTop == [0] && setBottom == [9] && anchorsOf(R).count == 2, "set up: A on the top copy, B on the bottom copy")
typed(vil.replacingOccurrences(of: "\(R)\n\(oldAge)", with: "Do not go gently into that good night,\n\(oldAge)"))
let cBottom = await shownMarks(R), cTop = await shownMarks("Do not go gently into that good night,")
check(cBottom == [9] && cTop == [], "(c) the top copy edited, while typing: the untouched bottom copy shows its own B (\(cBottom)); the edited line shows none (\(cTop))")
await open(app.text)
check(app.db!.stressMarks(doc: doc).values.flatMap { $0 }.map(\.stressed) == [false] && anchorsOf(R).count == 1,
      "(c) opened again: only B is kept; A, on the changed line, is forgotten (not moved)")
let cAfter = await shownMarks(R)
check(cAfter == [9], "(c) and the bottom copy still shows B (\(cAfter))")
await villanelle()
edit(NSRange(location: 0, length: 0), "\(R)\nA new line of verse is here;\n\n")   // pasted at the very top (the smallest edit would put it under the top copy)
let aNew = await shownMarks(R, occurrence: 0), aTop = await shownMarks(R, occurrence: 1), aBottom = await shownMarks(R, occurrence: 2)
check(aNew == [] && aTop == [0] && aBottom == [9], "(a) a stanza starting with the refrain added above: new copy none, top A, bottom B (\(aNew), \(aTop), \(aBottom))")
await open(app.text)
let aNew2 = await shownMarks(R, occurrence: 0), aTop2 = await shownMarks(R, occurrence: 1), aBottom2 = await shownMarks(R, occurrence: 2)
check(aNew2 == [] && aTop2 == [0] && aBottom2 == [9], "(a) and the same after opening the file again (\(aNew2), \(aTop2), \(aBottom2))")
await villanelle()
typed("\(wiseMen)\n\(R)\n")
let bLeft = await shownMarks(R)
check(bLeft == [9], "(b) the first stanza deleted: the copy left shows its own B (\(bLeft))")
await open(app.text)
check(app.db!.stressMarks(doc: doc).values.flatMap { $0 }.map(\.stressed) == [false], "(b) opened again: B kept, A forgotten")

print("Review 4, A: a refrain whose neighbour is edited too")
await villanelle()
let rage = oldAge.replacingOccurrences(of: "rave", with: "rage")
typed(vil.replacingOccurrences(of: oldAge, with: rage))
let nTop = await shownMarks(R, occurrence: 0), nBottom = await shownMarks(R, occurrence: 1)
check(nTop == [0] && nBottom == [9], "the line under the top copy edited: each copy keeps its own (\(nTop), \(nBottom))")
await wait("stored a second later") { anchorsOf(R).first?.below == rage }
check(anchorsOf(R).map(\.below) == [rage, ""], "a second later the top copy's marks are stored with its new neighbour (\(anchorsOf(R).map(\.below)))")
edit(NSRange(location: 0, length: 0), "\(R)\nA new line of verse is here;\n\n")   // pasted at the very top
let n2 = [await shownMarks(R, occurrence: 0), await shownMarks(R, occurrence: 1), await shownMarks(R, occurrence: 2)]
check(n2 == [[], [0], [9]], "then a stanza starting with the refrain added above: still each its own (\(n2))")
await open(app.text)
let n3 = [await shownMarks(R, occurrence: 0), await shownMarks(R, occurrence: 1), await shownMarks(R, occurrence: 2)]
check(n3 == [[], [0], [9]], "and after opening the file again (\(n3))")

print("Review 4, A: marking a line again stores its neighbours now")
await villanelle(onlyB: true)
let wiser = wiseMen.replacingOccurrences(of: "right,", with: "right;")
check(anchorsOf(R).map(\.above) == [wiseMen], "B is stored with the line above it")
typed(vil.replacingOccurrences(of: wiseMen, with: wiser))
let still = await shownMarks(R, occurrence: 1)
check(still == [9] && anchorsOf(R).map(\.above) == [wiseMen],
      "the line above it edited: B still shows (the only marked copy, found by its copy number); not certain, so not stored again")
await click(.stressed, syllable: 0, "re-mark") { caretMarks() == [0, 9] }
check(anchorsOf(R).map(\.above) == [wiser] && marksIn(R, copy: 1).count == 2,
      "the bottom copy marked again: its marks are stored with the edited line above it, once (\(anchorsOf(R).map(\.above)))")

print("Review 4, A: two identical lines side by side")
let x = "The woods are lovely, dark and deep,", y = "And miles to go before I sleep,", z = "Whose woods these are I think I know."
app.db!.clearStressMarks(doc: doc)
await open("\(x)\n\(R)\n\(R)\n\(y)\n")
await show(R)
b.choose(.meter(Meter(.iambic, feet: 5)))
await show(R)
await click(.stressed, syllable: 0, "top of the pair") { b.scans.count == 4 && b.scans[1].writerMarks == [0] }
await click(.light, syllable: 9, "bottom of the pair") { b.scans.count == 4 && b.scans[1].writerMarks == [0, 9] }   // still line 1 at the cursor
await show(R, occurrence: 1)
await click(.stressed, syllable: 9, "bottom of the pair, its own") { b.scans.count == 4 && b.scans[2].writerMarks == [9] }
await click(.light, syllable: 1, "top again, its own syllable") { b.scans.count == 4 && b.scans[2].writerMarks == [1, 9] }
let p0 = [await shownMarks(R, occurrence: 0), await shownMarks(R, occurrence: 1)]
check(p0 == [[0, 9], [1, 9]], "set up: two different sets of marks on two identical lines side by side (\(p0))")
typed(app.text.replacingOccurrences(of: x, with: z))
let p1 = [await shownMarks(R, occurrence: 0), await shownMarks(R, occurrence: 1)]
check(p1 == p0, "the line above them edited: each keeps its own (\(p1))")
typed("\(R)\n\(y)\n\n" + app.text)
let p2 = [await shownMarks(R, occurrence: 0), await shownMarks(R, occurrence: 1), await shownMarks(R, occurrence: 2)]
check(p2 == [[]] + p0, "then a stanza starting with the same line added above: the new copy has none (\(p2))")

print("Review 4, B: a meter choice stays with a poem whose first line was revised, when a poem of the same name is added above")
await open("# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n")
await show("Beta line here")
b.choose(.meter(Meter(.anapestic, feet: 4)))
typed("# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here, revised\n")
await show("Beta line here, revised")
check(app.db!.beatChoiceRows(doc: doc)["Untitled\u{1F}2"]?.opening == "beta line here", "not stored on the keystroke")
await wait("stored a second later") { app.db!.beatChoiceRows(doc: doc)["Untitled\u{1F}2"]?.opening == "beta line here revised" }
check(app.db!.beatChoiceRows(doc: doc)["Untitled\u{1F}2"]?.opening == "beta line here revised",
      "a second later the choice is stored with the revised first line")
typed("# Untitled\n\nAlpha line here\n\n# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta line here, revised\n")
await show("Beta line here, revised")
check(b.section?.key == "Untitled\u{1F}3" && b.choice == .meter(Meter(.anapestic, feet: 4)),
      "a third Untitled added between: the revised poem keeps anapestic 4")
await show("Gamma line here")
check(b.section?.key == "Untitled\u{1F}2" && b.choice == nil, "the new poem has no meter")
await open(app.text)
check(app.db!.beatChoices(doc: doc) == ["Untitled\u{1F}3": "anapestic 4"], "opened again: stored under the revised poem (\(app.db!.beatChoices(doc: doc)))")

print("Review 4, D: when the note on hidden marks shows")
app.db!.clearStressMarks(doc: doc)
await open(fl + "\n")
await show(fl)
b.choose(.meter(Meter(.anapestic, feet: 4)))
await wait("anapestic flower") { b.scans.first?.syllables.count == 11 }
let mid = sylls(b.scans[0], "every")[1]
await click(.light, syllable: mid, "middle of every") { b.scans.first?.writerMarks == [mid] }
b.choose(.meter(Meter(.iambic, feet: 5)))
check(b.hiddenMarksNote == nil, "just after choosing a meter, before its scan arrives: no note")
await wait("iambic 5 flower") { b.scans.first?.syllables.count == 10 && b.hiddenMarksNote != nil }
check(b.shownMarkCount == 0 && b.keptMarkCount == 1
      && b.hiddenMarksNote?.hasPrefix("Your mark on these lines is on a syllable this meter leaves out") == true,
      "the only mark hidden: the note says so, not \"some\" (\(b.hiddenMarksNote ?? "no note"))")
render(BeatView(b: b, theme: theme, style: EditorStyle(theme: theme, fontName: "Georgia", fontSize: 15, lineHeight: 1.5,
                                                       columnWidth: 640, focus: false, typewriter: false, spelling: false))
         .frame(height: 420), "9-review4-footer-all-hidden")
b.choose(nil)
await wait("no meter") { b.choice == nil && b.suggestion != nil && b.scans.count == 1 }
check(b.suggestion?.sure == false && b.shownChoice == .plain && b.keptMarkCount == 1 && b.shownMarkCount == 1 && b.hiddenMarksNote == nil,
      "no meter chosen: one line is too few to be sure, so plain stress (every in full); the mark is kept and shown, no note")
b.clearShownMarks()
b.shown = false
b.shown = true
await review5()
await review6()
await review7()
b.shown = false
print(failures == 0 ? "\nHARNESS PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
