// Detection wired into the beat view (DECISIONS 2026-12-04, "Only when confident"): drives the real BeatModel (stub
// AppModel, temporary folder, real dictionary) and checks what the writer sees and what is stored. Development lines
// only (research/27's development works and lines written here), never the research/27 test set.
import AppKit
import MarginaliaKit
import SwiftUI

var failures = 0
@MainActor func check(_ ok: Bool, _ what: String) { print(ok ? "  ok   \(what)" : "  FAIL \(what)"); if !ok { failures += 1 } }
@MainActor func wait(_ what: String, _ cond: () -> Bool) async {
  for _ in 0..<200 { if cond() { return }; try? await Task.sleep(for: .milliseconds(25)) }
  check(false, "timed out waiting for \(what)")
}

let ulysses = ["It little profits that an idle king,", "By this still hearth, among these barren crags,",
               "Match’d with an aged wife, I mete and dole", "Unequal laws unto a savage race,",
               "That hoard, and sleep, and feed, and know not me."]
let riders = ["Black Riders came from the sea.", "There was clang and clang of spear and shield,", "And clash and clash of hoof and heel,",
              "Wild shouts and the wave of hair", "In the rush upon the wind:", "Thus the ride of Sin."]
let flower = "The heaven of the flower and every power"
let poem = "# Ulysses\n\n" + ulysses.joined(separator: "\n") + "\n\n# Riders\n\n" + riders.joined(separator: "\n")
  + "\n\n# Flower\n\n" + ulysses.joined(separator: "\n") + "\n" + flower + "\n"
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("detect-harness-\(UUID().uuidString)")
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
let iam5 = BeatChoice.meter(Meter(.iambic, feet: 5)), tro4 = BeatChoice.meter(Meter(.trochaic, feet: 4))
@MainActor func at(_ s: String) -> NSRange { NSRange(location: (app.text as NSString).range(of: s).location, length: 0) }
func sylls(_ s: LineScan, _ word: String) -> [Int] { s.syllables.indices.filter { s.words[s.syllables[$0].word].text == word } }
/// Everything the folder database holds about meter choices for the document.
@MainActor func stored() -> [String: String] { app.db!.beatChoices(doc: doc) }
/// This program's own preferences (its domain is its name, detect-harness): only the panel's on/off switch.
func prefKeys() -> [String] { (UserDefaults.standard.persistentDomain(forName: "detect-harness") ?? [:]).keys.sorted() }

let b = BeatModel(app: app)
b.documentLoaded()
b.shown = true
await wait("dictionary") { b.dictionary == .ready }

print("No choice, blank verse: the suggestion")
b.selectionChanged(at("hearth"))
await wait("suggestion for Ulysses") { b.suggestion != nil && b.passage?.lines == ulysses && b.scans.count == 5 }
check(b.choice == nil && b.suggestion?.sure == true && b.shownChoice == iam5,
      "no choice: Marginalia suggests iambic 5 (\(b.suggestion?.call.label ?? "nil")), the writer's choice stays nil")
check(b.scans.allSatisfy { $0.syllables.allSatisfy { $0.beat != nil } }, "the stanza is shown with beats in the suggested meter")
check(stored().isEmpty && app.db!.beatChoiceRows(doc: doc).isEmpty, "nothing is written to beat_choice (\(stored()))")
check(prefKeys() == ["beatsShown"], "preferences hold only the panel switch (\(prefKeys()))")
check(b.hiddenMarksNote == nil && b.keptMarkCount == 0, "footer: no marks, no hidden-marks note")

print("A writer's mark under the suggestion")
let s0 = b.scans[0], it = sylls(s0, "It")[0]
b.changeMark(.stressed, line: 0, syllable: it)
await wait("mark shown") { b.scans.first?.writerMarks == [it] }
let marked = b.scans[0]
let ref = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: PronouncingDictionary.defaultIndexPath)))
let want = ref.scanPassage(ulysses, choice: iam5, pinned: [0: [0: s0.writerStress(true, atSyllable: it)]])[0]
check(marked.scan == want.scan && marked.syllables == want.syllables && marked.syllables[it].writerMark,
      "the mark is kept and the beats re-fit exactly as under iambic 5 chosen (\(marked.scan))")
check(app.db!.stressMarks(doc: doc).values.flatMap { $0 }.count == 1 && stored().isEmpty,
      "the mark is stored in stress_mark; still no meter choice stored")
check(b.hiddenMarksNote == nil && b.keptMarkCount == 1 && b.shownMarkCount == 1, "footer: one mark, all shown, no note")
b.clearShownMarks()
await wait("cleared") { b.shownMarkCount == 0 }

print("Use this meter: the suggestion kept as the writer's choice")
b.keepSuggestion()
await wait("kept") { b.choice == iam5 && b.suggestion == nil && b.scans.count == 5 }
check(stored() == ["Ulysses": "iambic 5"], "Use this meter stores iambic 5 as the writer's choice (\(stored()))")
check(b.shownChoice == iam5 && b.suggestion == nil, "with a choice, no suggestion")

print("The writer's choice wins; clearing it brings the suggestion back")
b.choose(tro4)
await wait("trochaic 4") { b.choice == tro4 && b.scans.count == 5 }
check(b.suggestion == nil && b.shownChoice == tro4 && stored() == ["Ulysses": "trochaic 4"],
      "a writer's choice over the suggestion: shown and stored as chosen (\(stored()))")
b.choose(nil)
await wait("suggestion back") { b.choice == nil && b.suggestion != nil && b.scans.count == 5 }
check(b.suggestion?.call.label == "iambic:5" && b.shownChoice == iam5 && stored().isEmpty,
      "Choose the meter… again: the choice is gone from the database and the suggestion is back (\(stored()))")

print("Free verse: not sure, plain stress and why")
b.selectionChanged(at("clang"))
await wait("Riders") { b.passage?.lines == riders && b.scans.count == 6 && b.suggestion?.opening == riders }
check(b.suggestion?.sure == false && b.shownChoice == .plain && b.scans.allSatisfy { $0.syllables.allSatisfy { $0.beat == nil } },
      "free verse: plain stress, no beats ('\(b.suggestion?.why ?? "")')")
check(stored().isEmpty, "still nothing stored")

print("Typing in another poem: the suggestion holds")
let before = b.suggestion?.call.reason
let ns = NSMutableString(string: app.text)
let end = ns.range(of: "Thus the ride of Sin.")
ns.replaceCharacters(in: NSRange(location: NSMaxRange(end), length: 0), with: " Again")
app.text = ns as String
b.textEdited(ns, editedRange: NSRange(location: NSMaxRange(end), length: 6), changeInLength: 6)
b.textChanged()
b.selectionChanged(at("hearth"))
await wait("back in Ulysses") { b.passage?.lines == ulysses && b.suggestion?.opening == ulysses && b.scans.count == 5 }
check(b.suggestion?.call.label == "iambic:5" && before != nil, "Ulysses keeps its suggestion after an edit in Riders")

print("The hidden-marks note under a suggestion")
b.selectionChanged(at(flower))
await wait("Flower") { b.passage?.lines.last == flower && b.scans.count == 6 }
check(b.suggestion?.call.label == "iambic:5", "the Flower poem is suggested iambic 5 (\(b.suggestion?.call.label ?? "nil"): \(b.suggestion?.why ?? ""))")
// A mark on every's middle syllable, set under a meter that reads every in three syllables.
b.choose(.meter(Meter(.anapestic, feet: 4)))
await wait("anapestic 4") { b.choice == .meter(Meter(.anapestic, feet: 4)) && b.scans.count == 6 && b.scans[5].syllables.count == 11 }
let ev = sylls(b.scans[5], "every")
b.changeMark(.light, line: 5, syllable: ev[1])
await wait("middle of every marked") { b.scans[5].writerMarks.count == 1 }
b.choose(nil)
await wait("suggestion again") { b.choice == nil && b.suggestion != nil && b.scans.count == 6 && b.scans[5].syllables.count == 10 }
check(b.keptMarkCount == 1 && b.shownMarkCount == 0, "under the suggested iambic 5 (ev'ry), the mark is kept but not shown")
check(b.hiddenMarksNote?.hasPrefix("Your mark on these lines is on a syllable this meter leaves out") == true,
      "the footer says so under the suggestion: '\(b.hiddenMarksNote ?? "no note")'")
check(stored().isEmpty, "and the suggestion is still not stored (\(stored()))")

print("Main thread with the panel open: opening a 2,000-line poem with no choice (detection runs in the background)")
var big: [String] = ["# Long", ""]
while big.count < 2000 { big += ulysses; big.append("") }
let bigText = big.joined(separator: "\n")
try Data(bigText.utf8).write(to: dir.appendingPathComponent("Poem.md"))
var times: [Double] = []
for _ in 0..<7 {
  app.text = bigText
  let t0 = DispatchTime.now().uptimeNanoseconds
  b.documentLoaded()
  times.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
  b.selectionChanged(at("hearth"))   // not timed: documentLoaded puts the cursor at the top
  await wait("big poem scanned") {
    b.passage?.lines == ulysses && b.scans.count == 5 && b.suggestion?.opening.filter { !$0.isEmpty }.count == 40
  }
}
let median = times.sorted()[times.count / 2]
check(median < 50, String(format: "documentLoaded with the panel open: median %.1f ms, slowest %.1f (bar 50 ms); suggestion %@",
                          median, times.max()!, b.suggestion?.call.label ?? "nil"))

print(failures == 0 ? "\nHARNESS PASS" : "\nHARNESS FAIL: \(failures)")
exit(failures == 0 ? 0 : 1)
