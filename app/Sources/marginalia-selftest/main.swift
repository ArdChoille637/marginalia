// Headless checks for MarginaliaKit (no Xcode, so no XCTest): `swift run marginalia-selftest`.
import Foundation
import MarginaliaKit

var failures = 0
func check(_ ok: Bool, _ what: String) {
  print(ok ? "  ok   \(what)" : "  FAIL \(what)")
  if !ok { failures += 1 }
}

let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-selftest-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: tmp.appendingPathComponent("Part 1"), withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: tmp.appendingPathComponent(".obsidian"), withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tmp) }

func put(_ rel: String, _ s: String) throws { try Data(s.utf8).write(to: tmp.appendingPathComponent(rel)) }
try put("10 later.md", "ten")
try put("2 early.md", "two")
try put("Part 1/01-arrival.md", "Arrival — “quoted”\u{00A0}text.\n")
try put("notes.txt", "not markdown")
try put(".hidden.md", "hidden")
try put(".obsidian/workspace.md", "settings")
try Data([0xFF, 0xFE, 0x00, 0xD8]).write(to: tmp.appendingPathComponent("broken.md"))

print("Workspace")
let ws = Workspace(root: tmp)
var files = try ws.list()
check(files.map(\.relativePath) == ["2 early.md", "10 later.md", "broken.md", "Part 1/01-arrival.md"],
      "lists only Markdown, skips hidden + .obsidian, natural order: \(files.map(\.relativePath))")
let arrival = files.first { $0.title == "01-arrival" }!
check(arrival.folder == "Part 1", "sub-folder recorded")

let (t, _) = try ws.read(arrival)
check(t == "Arrival — “quoted”\u{00A0}text.\n", "reads UTF-8 exactly (dashes, curly quotes, NBSP)")
try ws.write(t + "More.\n", to: arrival)
check(try ws.read(arrival).text == t + "More.\n", "writes and reads back byte-exact")

do { _ = try ws.read(files.first { $0.title == "broken" }!); check(false, "refuses non-UTF-8") }
catch let e as WorkspaceError { check(e == .notUTF8("broken.md"), "refuses non-UTF-8 instead of damaging it") }

let u1 = try ws.create()
let u2 = try ws.create()
check(u1.relativePath == "Untitled.md" && u2.relativePath == "Untitled 2.md", "new files get unique names")
let u3 = try ws.create(in: "Part 1")
check(u3.relativePath == "Part 1/Untitled.md", "new file lands in the current sub-folder")

let r = try ws.rename(u1, to: "Chapter One")
check(r.relativePath == "Chapter One.md" && FileManager.default.fileExists(atPath: r.url.path), "rename keeps .md")
do { _ = try ws.rename(u2, to: "Chapter One"); check(false, "rename refuses to overwrite") }
catch let e as WorkspaceError { check(e == .exists("Chapter One.md"), "rename refuses to overwrite another file") }
let rc = try ws.rename(r, to: "chapter one")
check(rc.title == "chapter one", "case-only rename works")
for bad in ["", "  ", ".dot", "a/b", "a:b"] {
  do { _ = try ws.rename(u2, to: bad); check(false, "rejects bad name \"\(bad)\"") }
  catch { check(error as? WorkspaceError == .badName(bad), "rejects bad name \"\(bad)\"") }
}

let data = try ws.dataFolder()
check(data.lastPathComponent == ".marginalia", ".marginalia data folder created")
files = try ws.list()
check(!files.contains { $0.relativePath.hasPrefix(".marginalia") }, "data folder never shows in the binder")

print("Focus paragraphs")
let doc = "One.\n\nTwo two.\nThree." as NSString
check(doc.substring(with: paragraphRange(in: doc, at: 1)) == "One.\n", "first paragraph")
check(doc.substring(with: paragraphRange(in: doc, at: 8)) == "Two two.\n", "middle line")
check(doc.substring(with: paragraphRange(in: doc, at: doc.length)) == "Three.", "caret at end")

print("Themes")
check(ThemeSpec.all.count == 4 && ThemeSpec.all.allSatisfy { rgb(fromHex: $0.paper) != nil && rgb(fromHex: $0.ink) != nil }, "4 themes, valid colours")
for t in ThemeSpec.all {
  check(contrastRatio(t.ink, t.paper) >= 7, "\(t.label): text on paper \(String(format: "%.1f", contrastRatio(t.ink, t.paper))):1 (≥ 7)")
  check(contrastRatio("#FFFFFF", t.selection) >= 4.5, "\(t.label): binder highlight \(String(format: "%.1f", contrastRatio("#FFFFFF", t.selection))):1 with white text (≥ 4.5)")
}
check(ThemeSpec.named("nope").id == "linen", "unknown theme falls back to Linen")

print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
