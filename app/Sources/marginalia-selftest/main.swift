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


print("Essay: Markdown paragraphs")
let md = """
---
title: Test
thesis: "Government power must be limited."
---
# Heading is skipped

First paragraph line one
continues on line two.

> A quoted opponent: every honest man agrees.

- A list item is its own paragraph.
- Second item.

```
code is skipped
```
<!-- a comment
over lines -->
Last “paragraph” here.
"""
let paras = essayParagraphs(md)
check(paras.map(\.text) == ["First paragraph line one continues on line two.", "A list item is its own paragraph.", "Second item.", "Last “paragraph” here."],
      "skips front matter, heading, quote, code, comment; joins lines; strips list markers: \(paras.map(\.text))")
check(paras.map(\.index) == [0, 1, 2, 3], "paragraphs numbered in order")
let mdNS = md as NSString
check(mdNS.substring(with: paras[0].range) == "First paragraph line one\ncontinues on line two.", "paragraph range covers its source lines")
check(mdNS.substring(with: paras[1].range) == "A list item is its own paragraph.", "list range excludes the marker")
check(frontMatterThesis(md) == "Government power must be limited.", "thesis read from front matter")
check(frontMatterThesis("No front matter.") == nil, "no front matter → no thesis")

print("Essay: finding your words")
check(fold("“It’s”\u{00A0}x").utf16.count == "“It’s”\u{00A0}x".utf16.count, "fold keeps length (ranges stay valid)")
if let r = locate("line one continues", in: md) { check(mdNS.substring(with: r) == "line one\ncontinues", "finds words across a line break") }
else { check(false, "finds words across a line break") }
if let r = locate("Last \"paragraph\" here", in: md) { check(mdNS.substring(with: r) == "Last “paragraph” here", "finds words despite curly vs straight quotes") }
else { check(false, "finds words despite curly vs straight quotes") }
check(locate("words that are not there", in: md) == nil, "changed words → no match (the flag goes)")
let twice = "Fools agree. Middle. Fools agree."
check(locate("Fools agree", in: twice, near: NSRange(location: 21, length: 12))?.location == 21, "prefers the match inside its own paragraph")

print("Essay: people cue screen")
let cuePara = "Every Tory is a coward; for servile fear is the foundation of Toryism. Every honest mind must rejoice. The weather is fine."
let cues = screenClauses(cuePara)
check(Set(cues.map(\.clause)) == ["Every Tory is a coward", "Every honest mind must rejoice"], "cue clauses are verbatim and clipped at ; and .: \(cues.map(\.clause))")
check(cues.first { $0.clause == "Every Tory is a coward" }?.types == ["hasty-generalization", "ad-hominem"], "one clause can carry two cue types")
check(cues.allSatisfy { cuePara.contains($0.clause) }, "every cue clause is your exact words (C1 by construction)")
check(screenClauses("There are two methods of curing the mischiefs of faction.").isEmpty, "no cue in a plain sentence")

print("Essay: pipeline rules (fake model)")
struct FakeModel: EssayModel {
  let c6: String
  let verdicts: [String: String]   // flagged words → verdict
  func analyze(thesis: String, paragraph: String) async throws -> String { c6 }
  func judge(paragraph: String, words: String, type: String) async throws -> String {
    #"{"what_the_words_do":"test","verdict":"\#(verdicts["\(type)|\(words)"] ?? "no")"}"#
  }
}
let para = "Every Tory is a coward; and the cause is just. Men must be either rogues or fools."
let c6 = #"{"fallacies":["#
  + #"{"type":"ad-hominem","subtype":"abusive","confidence":0.91,"evidence":"Every Tory is a coward","explanation":"Attacks Tories."},"#
  + #"{"type":"false-dilemma","subtype":"none","confidence":0.7,"evidence":"Men must be either rogues or fools","explanation":"Two options."},"#
  + #"{"type":"appeal-to-emotion","subtype":"fear","confidence":0.8,"evidence":"words the author never wrote","explanation":"Invented."},"#
  + #"{"type":"post-hoc","subtype":"none","confidence":0.65,"evidence":"the cause is just","explanation":"Judge will reject."}"#
  + #"],"claims":[{"text":"Every Tory is a coward; and the cause is just.","type":"normative","stance":"for","strength":3,"unverified":false},"#
  + #"{"text":"Tories are cowards.","type":"normative","stance":"for","strength":3,"unverified":false}],"logic_score":30}"#
let fake = FakeModel(c6: c6, verdicts: ["ad-hominem|Every Tory is a coward": "yes", "hasty-generalization|Every Tory is a coward": "yes"])
let res = try await EssayPipeline.run(model: fake, thesis: "T", paragraph: para, index: 2)
check(res.flags.map(\.type) == ["ad-hominem", "hasty-generalization"], "kept: judged-yes analysis flag + cue flag of a new type: \(res.flags.map(\.type))")
check(res.flags.first?.confidence == 0.91 && res.flags.last?.confidence == nil, "analysis flag keeps confidence; cue flag has none")
check(res.flags.allSatisfy { $0.paragraph == 2 && para.contains($0.evidence) }, "every shown flag quotes your exact words")
check(res.dropped.contains { $0.hasPrefix("False dilemma at 0.70: below the Tier 1 threshold") }, "Tier 1 below 0.8 dropped")
check(res.dropped.contains { $0.contains("aren't in your paragraph (C1)") }, "invented evidence dropped by C1")
check(res.dropped.contains { $0.hasPrefix("Post hoc on") && $0.contains("second check said no") }, "judge 'no' dropped")
check(!res.dropped.contains { $0.contains("insult word") && $0.contains("Ad hominem") }, "cue type already flagged on same span is not re-judged")
check(res.claims.count == 2 && res.claims[0].verbatim && !res.claims[1].verbatim, "claims checked for exact wording (paraphrase marked)")
check(res.logicScore == 30, "hidden logic score kept for metrics")
let bad = try await EssayPipeline.run(model: FakeModel(c6: "not json", verdicts: [:]), thesis: "T", paragraph: "Plain words.", index: 0)
check(bad.flags.isEmpty && bad.dropped == ["the analysis returned invalid JSON"], "invalid model output → nothing shown, reason logged")
let unknown = try await EssayPipeline.run(model: FakeModel(c6: #"{"fallacies":[{"type":"made-up","subtype":"none","confidence":0.99,"evidence":"Plain","explanation":"x x x x x x"}],"claims":[],"logic_score":50}"#, verdicts: [:]), thesis: "T", paragraph: "Plain words.", index: 0)
check(unknown.flags.isEmpty && unknown.dropped.first?.contains("(C3)") == true, "unknown fallacy name dropped (C3)")

print("Database")
let dbURL = tmp.appendingPathComponent("test.sqlite")
let db = try AppDatabase(url: dbURL)
db.setThesis("  Power must be limited.  ", doc: "a.md")
check(db.thesis(doc: "a.md") == "Power must be limited.", "thesis saved, trimmed")
let k1 = AppDatabase.cacheKey(thesis: "T", paragraph: para), k2 = AppDatabase.cacheKey(thesis: "T2", paragraph: para)
check(k1 != k2 && k1 == AppDatabase.cacheKey(thesis: "T", paragraph: para), "cache key changes with thesis, stable otherwise")
db.store(res, key: k1, doc: "a.md")
check(db.cached(k1) == res && db.cached(k2) == nil, "review result round-trips through the cache")
db.dismiss("ad-hominem|Every Tory is a coward", doc: "a.md")
check(db.dismissed(doc: "a.md") == ["ad-hominem|Every Tory is a coward"] && db.dismissed(doc: "b.md").isEmpty, "dismissals are per document")
db.mute("bandwagon"); db.mute("post-hoc"); db.unmute("post-hoc")
check(db.muted() == ["bandwagon"], "mute / unmute")
db.logRejections(res.dropped, doc: "a.md", paragraph: para)
check(db.rejectionCount() == res.dropped.count, "every rejection logged")
db.metric("words", value: 12, doc: "a.md"); db.metric("flag_shown", value: 0.9, doc: "a.md", detail: "ad-hominem|T1|analysis, \"quoted\"")
check(db.metricCount("words") == 1, "metric recorded")
let csv = db.metricsCSV()
check(csv.hasPrefix("time,document,name,value,detail\n") && csv.contains("\"ad-hominem|T1|analysis, \"\"quoted\"\"\""), "CSV export escapes commas and quotes")
db.renameDoc(from: "a.md", to: "b.md")
check(db.thesis(doc: "b.md") == "Power must be limited." && db.dismissed(doc: "b.md").count == 1 && db.thesis(doc: "a.md") == nil, "rename keeps thesis and dismissals with the file")
db.wipeMetrics()
check(db.metricCount("words") == 0 && db.thesis(doc: "b.md") != nil, "wipe metrics leaves everything else")

print("\nClaim inventory")
do {
  let p1 = "Cities should fund buses. A 2021 survey found 62 percent of riders have no car. For example, Dayton cut fares and ridership rose."
  let p2 = "Buses are always late."
  let p3 = "Critics argue that buses waste money. But empty buses are a scheduling problem, not a funding one."
  let p4 = "Some people say fares should rise."
  let ps = [p1, p2, p3, p4]
  func k(_ s: [SupportCue]) -> Set<String> { Set(s.map(\.kind)) }
  check(sentences(p1).map(\.text) == ["Cities should fund buses.", "A 2021 survey found 62 percent of riders have no car.",
                                       "For example, Dayton cut fares and ridership rose."], "sentences kept verbatim")
  let cues = supportCues(in: p1)
  check(k(cues) == ["statistic", "study", "example"], "support kinds found: statistic, study, example")
  check(cues.allSatisfy { p1.contains($0.quote) }, "every support quote is the author's exact words")
  check(supportCues(in: "In 1776 the war began.").isEmpty, "a bare year is not a statistic")
  check(k(supportCues(in: "According to the mayor, routes are full.")) == ["expert"], "according to = expert")
  check(k(supportCues(in: "Economists at the bank said fares matter.")) == ["expert"], "economists ... said = expert")
  let c1 = EssayClaim(paragraph: 0, text: "Cities should fund buses.", type: "normative", stance: "for", strength: 6, unverified: false, verbatim: true)
  let c2 = EssayClaim(paragraph: 1, text: "Buses are always late.", type: "factual", stance: "against", strength: 3, unverified: true, verbatim: true)
  check(support(for: c2, paragraphText: p2).isEmpty, "claim with no evidence nearby: none found")
  let qp = "He wrote, \"Trains are better than any bus could be.\""
  check(!k(support(for: EssayClaim(paragraph: 0, text: "Trains are better than any bus could be.", type: "normative", stance: "for", strength: 4, unverified: false, verbatim: true), paragraphText: qp)).contains("quotation"),
        "a claim's own quotation marks don't count as its support")
  let counters = counterarguments(claims: [c1, c2], paragraphs: ps)
  check(counters.contains { $0.paragraph == 2 && $0.answered }, "\"Critics argue ... But ...\" counts as answered")
  check(counters.contains { $0.paragraph == 3 && !$0.answered }, "\"Some people say ...\" with no reply is unanswered")
  check(counters.contains { $0.paragraph == 1 && $0.quote == "Buses are always late." && !$0.answered }, "an against claim followed by a new objection is unanswered")
  check(counterarguments(claims: [c2], paragraphs: ["Fund buses.", "Buses are always late.", "Yet most arrive on time."]).first?.answered == true,
        "an against claim answered by the next paragraph's opening \"Yet\"")
  let notes = coverageNotes(claims: [c1, c2], paragraphs: ps)
  check(!notes.contains { $0.kind == .noCounterargument }, "no 'no counterargument' note when there is one")
  check(notes.filter { $0.kind == .counterNoResponse }.map(\.quote) == ["Buses are always late.", "Some people say fares should rise."], "unanswered counters noted with their words")
  check(notes.contains { $0.kind == .noSupport && $0.text == "No support found for 1 of 2 claims." }, "support coverage counted")
  let plain = coverageNotes(claims: [c1], paragraphs: [p1])
  check(plain.map(\.kind) == [.noCounterargument], "one-sided essay: 'No counterargument found.' only")
  let para = EssayClaim(paragraph: 0, text: "Cities ought to pay for buses.", type: "normative", stance: "against", strength: 6, unverified: false, verbatim: false)
  check(counterarguments(claims: [para], paragraphs: [p1]).isEmpty, "a paraphrased claim is never used as a counterargument")
}

print("Same-topic view (slice 4)")
do {
  let doc = "# Buses\n\nCities should fund buses because riders depend on them every day.\n\nIs this right?\n\nFares for buses should stay low so that riders keep using the routes they need.\n\nShort one.\n"
  let cs = SameTopic.candidates(doc: "a.md", text: doc)
  check(cs.map(\.text) == ["Cities should fund buses because riders depend on them every day.", "Fares for buses should stay low so that riders keep using the routes they need."],
        "candidates: full sentences only (no heading, question or short line): \(cs.map(\.text))")
  check(cs.map(\.paragraph) == [0, 2], "candidates keep the margin's paragraph numbers (headings aren't paragraphs): \(cs.map(\.paragraph))")
  // A fake embedder: one dimension per word, so sentences sharing words are close. Counts calls.
  final class Fake: SentenceEmbedder, @unchecked Sendable {
    var calls = 0, texts = 0
    let vocab = ["buses", "riders", "fares", "routes", "trains", "weather", "cities", "fund"]
    func embed(_ ts: [String]) async throws -> [[Float]] {
      calls += 1; texts += ts.count
      return ts.map { t in let w = t.lowercased(); return vocab.map { w.contains($0) ? 1 : 0 } }
    }
  }
  let fake = Fake()
  let dbURL = tmp.appendingPathComponent("topic.sqlite")
  let tdb = try AppDatabase(url: dbURL)
  let other = SameTopic.candidates(doc: "b.md", text: "Trains and buses share the same riders on the busiest routes in town.\n\nThe weather this spring was the warmest anyone in the valley could remember.\n")
  var mem: [String: [Float]] = [:]
  let pool = try await SameTopic.vectors(for: cs + other, memory: &mem, db: tdb, embedder: fake)
  check(pool.count == 4 && fake.texts == 4, "embeds every new sentence once (\(fake.texts))")
  var mem2: [String: [Float]] = [:]
  _ = try await SameTopic.vectors(for: cs + other, memory: &mem2, db: tdb, embedder: fake)
  check(fake.texts == 4, "second run reads vectors from the database, embeds nothing new")
  check(tdb.vector(SameTopic.key(cs[0].text)) == mem[SameTopic.key(cs[0].text)], "vector survives the database byte-exact")
  let q = mem[SameTopic.key(cs[0].text)]!
  let hits = SameTopic.nearest(to: q, claimText: cs[0].text, doc: "a.md", paragraph: cs[0].paragraph, pool: pool, cutoff: 0.3)
  check(!hits.contains { $0.sentence.doc == "a.md" && $0.sentence.paragraph == cs[0].paragraph }, "never shows the claim's own paragraph")
  check(hits.count == 2 && hits.contains { $0.sentence.doc == "b.md" }, "both same-topic sentences found, from this file and another: \(hits.map { $0.sentence.text.prefix(20) })")
  check(!hits.contains { $0.sentence.text.contains("weather") }, "unrelated sentence stays below the cutoff")
  check(hits.map(\.score) == hits.map(\.score).sorted(by: >), "best first")
  check(SameTopic.nearest(to: q, claimText: cs[0].text, doc: "a.md", paragraph: cs[0].paragraph, pool: pool, cutoff: 0.99).isEmpty, "strict cutoff can show nothing")
  check(SameTopic.cutoff == 0.67, "the app uses the strict cutoff Michael chose (0.67)")
}

print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
