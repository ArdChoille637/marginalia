// Headless checks for MarginaliaKit (no Xcode, so no XCTest): `swift run marginalia-selftest`.
import CryptoKit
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

beatPassageChecks()
try writerMarkChecks()
try beatReview3Checks()
try beatReview4Checks()
try beatReview5Checks()
try beatReview6Checks()
try beatDetectChecks(tmp: tmp)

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

print("\nPronounce (Phase B, research/21)")
do {
  // A small embedded CMUdict, so these checks never need ExtSSD. Out of order on purpose; variants, comments,
  // a ;;; line, apostrophes, an abbreviation and a word with no vowel.
  let fixture = """
  ;;; test fixture in cmudict.dict format
  night N AY1 T
  light L AY1 T
  knight N AY1 T
  nite N AY1 T # informal spelling
  daylight D EY1 L AY2 T
  time T AY1 M
  mine M AY1 N
  free F R IY1
  freed F R IY1 D
  love L AH1 V
  move M UW1 V
  table T EY1 B AH0 L
  able EY1 B AH0 L
  cat K AE1 T
  dog D AO1 G
  read(2) R EH1 D
  read R IY1 D
  red R EH1 D
  wind W IH1 N D
  wind(2) W AY1 N D
  find F AY1 N D
  pinned P IH1 N D
  'tis T IH1 Z
  o'clock AH0 K L AA1 K
  a AH0
  uh AH1
  banana B AH0 N AE1 N AH0
  hmm HH M
  a.m. EY2 EH1 M
  nite N AY1 T
  cereal S IH1 R IY0 AH0 L
  serial S IH1 R IY2 AH0 L
  duh D AH1
  th T IY1 EY1 CH
  fallin F AE1 L IH0 N
  n EH1 N
  'n AH0 N
  gain G EY1 N
  'gain G EH1 N
  rain R EY1 N
  jus JH UW1
  just JH AH1 S T
  dogs D AO1 G Z
  cafe K AH0 F EY1
  day D EY1
  naive N AY2 IY1 V
  resume R IH0 Z UW1 M
  resume(2) R EH1 Z AH0 M EY2
  rose R OW1 Z
  x-ray EH1 K S R EY2
  """
  let entries = try PronouncingDictionary.parse(fixture)
  let byWord = Dictionary(uniqueKeysWithValues: entries.map { ($0.word, $0.pronunciations) })
  check(entries.count == 46, "parse: 46 words (variants folded in, ;;; line skipped, repeat line dropped): \(entries.count)")
  check(entries.map(\.word) == entries.map(\.word).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }, "parse: words sorted bytewise")
  check(byWord["read"]?.map(\.description) == ["R IY1 D", "R EH1 D"], "parse: variants kept in number order (read, read(2))")
  check(byWord["nite"]?.map(\.description) == ["N AY1 T"], "parse: # comment stripped, exact repeat dropped")
  check(byWord["'tis"] != nil && byWord["o'clock"] != nil && byWord["a.m."] != nil, "parse: apostrophes and periods kept in words")
  for bad in ["night N AY1 TX", "night", "night(x) N AY1 T", "night N AY T"] {
    do { _ = try PronouncingDictionary.parse(bad); check(false, "parse refuses \"\(bad)\"") }
    catch { check(error as? PronounceError == .badLine(1, bad), "parse refuses \"\(bad)\" with its line number") }
  }
  // Line endings: in Swift "\r\n" is one Character, so a CRLF file must not become one line.
  for (name, eol) in [("CRLF", "\r\n"), ("CR", "\r")] {
    let other = try PronouncingDictionary.parse(fixture.replacingOccurrences(of: "\n", with: eol))
    check(other.map(\.word) == entries.map(\.word) && other.map(\.pronunciations) == entries.map(\.pronunciations),
          "parse: a \(name) copy of the fixture parses the same (\(other.count) words)")
  }
  check((try PronouncingDictionary.parse(";;; header\r\nnight N AY1 T\r\nlight L AY1 T\r\n")).map(\.word) == ["light", "night"],
        "parse: a CRLF file starting with ;;; isn't skipped whole")
  check((try PronouncingDictionary.parse("night N AY1 T # note\r\nlight L AY1 T\r\ntime T AY1 M\r\n")).count == 3,
        "parse: a # comment on a CRLF file's first line doesn't cut off the rest")
  do { _ = try PronouncingDictionary.parse("night N AY1 T\r\nlight L AY1 TX\r\n"); check(false, "CRLF bad line refused") }
  catch { check(error as? PronounceError == .badLine(2, "light L AY1 TX"), "parse: line numbers right in a CRLF file") }
  check(PlainText.lines("a\r\nb\nc\rd") == ["a", "b", "c", "d"], "lines: LF, CRLF and CR all end a line")
  let tsvWant = [["id", "word_a", "word_b"], ["1", "night", "light"], ["2", "time", "mine"]]
  for (name, eol) in [("LF", "\n"), ("CRLF", "\r\n"), ("CR", "\r")] {
    check(PlainText.tsvRows(["id\tword_a\tword_b", "1\tnight\tlight", "", "2\ttime\tmine", ""].joined(separator: eol)) == tsvWant,
          "TSV: \(name) rows split, blank line dropped")
  }
  check(PlainText.tsvRows("\u{FEFF}word\tcount\r\nnight\t\t1\r\n") == [["word", "count"], ["night", "", "1"]],
        "TSV: byte-order mark removed, empty fields kept")

  // Index: write, read back, every entry and the source hash identical.
  let dictFile = tmp.appendingPathComponent("fixture.dict"), idxFile = tmp.appendingPathComponent("fixture.idx")
  try Data(fixture.utf8).write(to: dictFile)
  let built = try PronouncingDictionary.buildIndex(from: dictFile, to: idxFile)
  let pd = try PronouncingDictionary(indexURL: idxFile)
  check(pd.sourceSHA256 == (try PronouncingDictionary.sha256Hex(of: dictFile)) && pd.sourceSHA256.count == 64,
        "index keeps the SHA-256 of its source dict: \(pd.sourceSHA256.prefix(12))…")
  check(pd.wordCount == 46 && pd.pronunciationCount == built.pronunciationCount && pd.pronunciationCount == 49, "index round trip: 46 words, 49 pronunciations")
  check((0..<pd.wordCount).allSatisfy { pd.word(at: $0) == entries[$0].word && pd.pronunciations(of: entries[$0].word) == entries[$0].pronunciations },
        "index round trip: every word and pronunciation identical")
  let raw0 = try Data(contentsOf: idxFile)
  var raw = raw0
  raw[raw.count / 2] ^= 0xFF
  check((try? PronouncingDictionary(indexData: raw)) == nil, "a damaged index is refused (checksum)")
  check((try? PronouncingDictionary(indexData: raw.prefix(80))) == nil, "a truncated index is refused")
  check((try? PronouncingDictionary(indexData: Data(fixture.utf8))) == nil, "a file that isn't an index is refused")

  // Structure checks past the checksum: each damaged copy below is resealed with a correct trailing SHA-256.
  func resealed(_ d: Data) -> Data { var b = Data(d.prefix(d.count - 32)); b.append(contentsOf: Array(SHA256.hash(data: b))); return b }
  func refusal(_ d: Data) -> String? { do { _ = try PronouncingDictionary(indexData: d); return nil } catch { return "\(error)" } }
  let W = pd.wordCount, P = pd.pronunciationCount
  let countsAt = 64 + W, phonesPerAt = 64 + 2 * W, wordsAt = 64 + 2 * W + P
  check(refusal(resealed(raw0)) == nil, "a resealed but unchanged index loads")
  var noPron = raw0
  noPron[countsAt + 1] += noPron[countsAt]; noPron[countsAt] = 0
  check(refusal(resealed(noPron))?.contains("no pronunciation") == true, "a word with 0 pronunciations is refused: \(refusal(resealed(noPron)) ?? "loaded")")
  var noPhones = raw0
  noPhones[phonesPerAt + 1] += noPhones[phonesPerAt]; noPhones[phonesPerAt] = 0
  check(refusal(resealed(noPhones))?.contains("no phones") == true, "a pronunciation with 0 phones is refused: \(refusal(resealed(noPhones)) ?? "loaded")")
  var unsorted = raw0
  unsorted[wordsAt] = UInt8(ascii: "z")
  check(refusal(resealed(unsorted))?.contains("not sorted") == true, "unsorted words are refused: \(refusal(resealed(unsorted)) ?? "loaded")")
  var twoWords = try PronouncingDictionary(dictText: "aa AA1\nab AE1\n").indexData()
  twoWords[64 + 4 + 2 + 3] = UInt8(ascii: "a")   // ab → aa
  check(refusal(resealed(twoWords))?.contains("repeated") == true, "a repeated word is refused: \(refusal(resealed(twoWords)) ?? "loaded")")
  var badPhone = raw0
  badPhone[badPhone.count - 33] = 0xFF
  check(refusal(resealed(badPhone))?.contains("invalid phone") == true, "an invalid phone code is refused")
  var badLengths = raw0
  badLengths[64] += 1
  check(refusal(resealed(badLengths))?.contains("add up") == true, "section lengths that don't add up are refused")
  // The reviewer's case: one word, no pronunciation, everything else consistent. Loading it used to work and
  // syllables("cat") then trapped.
  var cat = Data("MARGPRON".utf8)
  for v in [1, 1, 0, 3, 0, 0] as [UInt32] { withUnsafeBytes(of: v.littleEndian) { cat.append(contentsOf: $0) } }
  cat.append(contentsOf: [UInt8](repeating: 0, count: 32) + [3, 0] + Array("cat".utf8))
  cat.append(contentsOf: Array(SHA256.hash(data: cat)))
  check(refusal(cat)?.contains("no pronunciation") == true, "a one-word index with no pronunciation is refused, not loaded")

  // Lookup normalisation.
  for (input, want) in [("Night,", "night"), ("‘night’", "night"), ("KNIGHT", "knight"), ("“table.”", "table"),
                        ("’tis", "'tis"), ("o’clock", "o'clock"), ("(able)", "able"), ("A.M.", "a.m."), ("A.", "a")] {
    check(pd.lookup(input)?.word == want, "lookup \"\(input)\" → \(want) (got \(pd.lookup(input)?.word ?? "nil"))")
  }
  check(pd.lookup("zorbleflax") == nil && pd.pronunciations(of: "zorbleflax") == nil, "unknown word: no pronunciation")
  // Edge apostrophes: never strip one into a different word (th' isn't the letters T-H, fallin' isn't the surname).
  for w in ["th'", "fallin'", "'n'", "‘n’", "night'", "jus'"] {
    check(pd.lookup(w) == nil, "lookup \"\(w)\" → unknown, not matched to another word (got \(pd.lookup(w)?.word ?? "nil"))")
  }
  check(pd.syllables("th'").isEstimate && pd.syllables("fallin'") == .estimate(2) && pd.syllables("'n'") == .estimate(1),
        "elided words not in CMUdict get labelled estimates: th' \(pd.syllables("th'")), fallin' \(pd.syllables("fallin'"))")
  check(pd.rhymeClass("th'", "night") == .unknown && pd.rhymeClass("'n'", "then") == .unknown, "elided words not in CMUdict rhyme as unknown")
  for (input, want) in [("‘Gain", "gain"), ("'gain", "'gain"), ("’gain", "'gain"), ("‘tis", "'tis"), ("'n", "'n"), ("‘n", "'n"),
                        ("dogs'", "dogs"), ("'night", "night"), ("'night'", "night"), ("‘a", "a")] {
    check(pd.lookup(input)?.word == want, "lookup \"\(input)\" → \(want) (got \(pd.lookup(input)?.word ?? "nil"))")
  }
  check(pd.rhymeClass("‘Gain", "rain") == .perfect, "an opening quote (U+2018) isn't an elision: ‘Gain / rain perfect")
  // Spellings CMUdict has in ASCII: diacritics folded, Unicode hyphens read as "-", soft hyphens dropped.
  check(pd.syllables("naïve") == .dictionary(2) && pd.syllables("café") == .dictionary(2) && pd.syllables("cafe\u{301}") == .dictionary(2),
        "diacritics folded for lookup: naïve 2, café 2 (also decomposed): \(pd.syllables("naïve")), \(pd.syllables("café"))")
  check(pd.rhymeClass("café", "day") == .perfect && pd.rhymeClass("Naïve", "naive") == .identical, "café / day perfect; Naïve / naive identical")
  check(pd.pronunciations(of: "résumé")?.map(\.description) == ["R EH1 Z AH0 M EY2"] && pd.syllables("résumé") == .dictionary(3)
        && pd.syllables("resume") == .dictionary(2), "résumé keeps only resume's sounded-é pronunciation (3), resume stays the verb (2)")
  check(pd.lookup("rosé") == nil && pd.syllables("rosé") == .estimate(2), "rosé isn't rose (no sounded final vowel): unknown, estimate 2")
  check(pd.lookup("x\u{2010}ray")?.word == "x-ray" && pd.lookup("X\u{2011}ray")?.word == "x-ray" && pd.lookup("x\u{2212}ray")?.word == "x-ray"
        && pd.lookup("ca\u{AD}fe")?.word == "cafe", "U+2010, U+2011, U+2212 read as a hyphen; soft hyphen ignored")

  // Syllables and stress.
  check(pd.syllables("table") == .dictionary(2) && pd.syllables("Daylight!") == .dictionary(2) && pd.syllables("banana") == .dictionary(3),
        "dictionary syllables = vowel phones (table 2, daylight 2, banana 3)")
  check(pd.syllables("hmm") == .dictionary(0), "a word with no vowel phone has 0 syllables")
  let est = pd.syllables("zorbleflax")
  check(est.isEstimate && est.source == "estimate" && est.count == 3 && est.description.contains("estimate"),
        "unknown word gets a syllable estimate, labelled as an estimate: \(est)")
  check(pd.syllables("1984") == .unknown && pd.syllables("") == .unknown && pd.syllables("—") == .unknown, "no letters → unknown, not estimated")
  check(pd.stressPattern(of: "table") == [.primary, .unstressed] && pd.stressPattern(of: "daylight") == [.primary, .secondary]
        && pd.stressPattern(of: "banana")?.map(\.rawValue) == [0, 1, 0], "stress pattern from the first pronunciation (10, 12, 010)")
  check(pd.stressPattern(of: "zorbleflax") == nil, "stress of an unknown word is never guessed (nil)")

  // Rhyme classes (research/21's definitions).
  func rc(_ a: String, _ b: String) -> RhymeClass { pd.rhymeClass(a, b) }
  check(rc("night", "light") == .perfect && rc("table", "able") == .perfect, "perfect: night/light, table/able")
  check(rc("daylight", "night") == .perfect, "perfect: daylight/night (tail starts at the secondary-stress vowel)")
  check(pd.rhyme("daylight", "night").tailA?.map(\.symbol) == ["AY2", "T"], "rhyme tail of daylight is AY2 T (stress digit ignored when compared)")
  check(rc("a", "duh") == .perfect, "no stressed vowel → tail from the last vowel (a AH0 / duh D AH1)")
  check(rc("cereal", "serial") == .identical && rc("a", "uh") == .perfect,
        "homophones: same base phones and the main stress on the same vowels; 2 and 0 not told apart (cereal IY0 / serial IY2 identical; a AH0 / uh AH1 perfect, not identical)")
  check(rc("time", "mine") == .near && rc("free", "freed") == .near, "near: time/mine, free/freed")
  check(rc("love", "move") == .slant, "slant: love/move")
  check(rc("cat", "dog") == .none && rc("hmm", "cat") == .none, "none: cat/dog; a word with no vowel rhymes with nothing")
  check(rc("night", "knight") == .identical && rc("night", "nite") == .identical, "homophones are identical (night/knight/nite)")
  check(rc("night", "night") == .identical && rc("Night,", "‘night’") == .identical, "the same word is identical, after normalising")
  check(rc("read", "red") == .identical, "several pronunciations: read(2) = red → identical")
  check(rc("wind", "find") == .perfect && rc("wind", "pinned") == .perfect, "several pronunciations: wind rhymes with find (wind 2) and pinned (wind 1)")
  check(pd.rhyme("wind", "find").pronunciationA?.description == "W AY1 N D", "the deciding pronunciation is reported (W AY1 N D)")
  check(rc("night", "zorbleflax") == .unknown && rc("zorbleflax", "zorbleflax") == .unknown, "unknown word → unknown, never guessed")

  // The rhyme panel.
  if let g = pd.rhymes(for: "Night") {
    check(g.word == "night" && Set(g.identical.map(\.word)) == ["knight", "nite"], "panel: homophones listed apart: \(g.identical.map(\.word))")
    check(g.perfect.map(\.word) == ["light", "daylight"], "panel: perfect rhymes, closest syllable count first: \(g.perfect.map(\.word))")
    check(g.near.map(\.word) == ["mine", "time", "find", "wind"],
          "panel: near rhymes, closest ending first (mine, time: one phone off; find, wind: two): \(g.near.map(\.word))")
    check(g.slant.map(\.word) == ["cat"], "panel: slant rhymes: \(g.slant.map(\.word))")
    check(!(g.identical + g.perfect + g.near + g.slant).contains { $0.word == "night" || $0.word.contains(".") },
          "panel: never lists the word itself or abbreviations")
    check(g.near.first { $0.word == "wind" }?.pronunciation.description == "W AY1 N D", "panel: a candidate's matching pronunciation is kept (wind as W AY1 N D)")
  } else { check(false, "panel for a known word") }
  if let g = pd.rhymes(for: "night", limit: 1) {
    check(g.perfect.count == 1 && g.totals[.perfect] == 2, "panel cap: 1 shown of 2 perfect, total kept")
  } else { check(false, "panel cap") }
  for lim in [0, -1] {
    if let g = pd.rhymes(for: "night", limit: lim) {
      check((g.identical + g.perfect + g.near + g.slant).isEmpty && g.totals[.perfect] == 2, "panel cap \(lim): nothing shown, no crash, totals kept")
    } else { check(false, "panel cap \(lim)") }
  }
  check(pd.rhymes(for: "cereal")?.identical.map(\.word) == ["serial"], "panel: stress-only homophones listed as identical (cereal → serial)")
  check(pd.rhymes(for: "zorbleflax") == nil, "panel: unknown word → nothing, never guessed")

  // Phones from outside the index are checked, so a bad stored byte can't decode wrongly or crash later.
  check(Phone(code: 0)?.symbol == "AA0" && Phone(code: 3) == nil && Phone(code: 156) == nil && Phone(code: 255) == nil,
        "Phone(code:): AA0 ok; 3 (AA as a consonant), 156, 255 refused")
  check(Pronunciation(codes: [200]) == nil && Pronunciation(codes: Pronunciation("N AY1 T")!.codes)?.description == "N AY1 T",
        "Pronunciation(codes:): invalid byte refused, valid codes kept")

  // Long runs of letters (a pasted stretched word) stay fast: the estimator is linear in the length.
  let longTokens = ["n" + String(repeating: "o", count: 10_000), String(repeating: "a", count: 20_000),
                    String(String(repeating: "beb", count: 7_000).prefix(20_000))]
  let tLong = Date()
  let longCounts = longTokens.map { pd.syllables($0) }
  let longSecs = Date().timeIntervalSince(tLong)
  check(longSecs < 1.0 && longCounts.allSatisfy(\.isEstimate), String(format: "three 10–20k-letter tokens estimated in %.3f s (was seconds each)", longSecs))

  // The frozen estimator's rules on a few shapes (no dictionary: the rules alone).
  let rules = PronouncingDictionary.estimateSyllablesByRules
  check(rules("glamped") == 1 && rules("rebranded") == 3 && rules("upcycled") == 3, "estimate rules: -ed silent, sounded after d, syllabic -cled")
  check(rules("technophobia") == 5 && rules("scansion") == 2 && rules("mellifluous") == 4, "estimate rules: -ia split, -sion one, -uou two")
  check(rules("well-oiled") == 2 && rules("x9") == nil, "estimate rules: hyphen parts added; digits → no estimate")
  check(rules("trumpism") == 3 && rules("trumpisms") == 3 && rules("spasm") == 2 && rules("spasms") == 2,
        "estimate rules: syllabic -sm, and its plural -sms the same (trumpisms \(rules("trumpisms") ?? -1))")
  check(rules("naïve") == 2 && rules("Zoë") == 2 && rules("coöperate") == 4 && rules("Müller") == 2,
        "estimate rules: a diaeresis after a vowel starts a syllable (naïve 2, Zoë 2, coöperate 4), an umlaut doesn't (Müller 2)")
  check(rules("rosé") == 2 && rules("clichés") == 2 && rules("Brontë") == 2 && rules("sautéed") == 2,
        "estimate rules: a sounded final é / ë isn't a silent e (rosé, clichés, Brontë, sautéed: 2)")
}


print("\nRhyme panel (Phase D, research/24)")
do {
  // A small CMUdict in cmudict.dict format, so these checks never need ExtSSD. Entries as in cmudict.dict, plus
  // two made-up words (smight, nite's count) to exercise the table rules.
  let fixture = """
  night N AY1 T
  knight N AY1 T
  nite N AY1 T
  light L AY1 T
  delight D IH0 L AY1 T
  bright B R AY1 T
  bright's B R AY1 T S
  sight S AY1 T
  fight F AY1 T
  wright R AY1 T
  wight W AY1 T
  smight S M AY1 T
  ride R AY1 D
  rice R AY1 S
  mine M AY1 N
  time T AY1 M
  find F AY1 N D
  tie T AY1
  sky S K AY1
  i AY1
  dr D R AY1 V
  fbi EH2 F B IY2 AY1
  'bout B AW1 T
  'em AH0 M
  hmm HH M
  shh SH
  the DH AH0
  the(2) DH AH1
  the(3) DH IY0
  see S IY1
  sea S IY1
  c S IY1
  vi V IY1
  tree T R IY1
  company K AH1 M P AH0 N IY2
  go G OW1
  billow B IH1 L OW0
  below B IH0 L OW1
  insight IH1 N S AY2 T
  incite IH2 N S AY1 T
  pair P EH1 R
  pear P EH1 R
  us AH1 S
  us(2) Y UW2 EH1 S
  yes Y EH1 S
  it's IH1 T S
  de D EY1
  mon M AA1 N
  el EH1 L
  """
  let pd = try PronouncingDictionary(dictText: fixture)
  func rc(_ a: String, _ b: String) -> RhymeClass { pd.rhymeClass(a, b) }
  func pr(_ s: String) -> Pronunciation { Pronunciation(s)! }

  // Fixes 1–2: slant needs a coda; identical needs the main stress in the same place.
  check(rc("tree", "go") == .none, "slant needs a non-empty coda: tree / go is none (got \(rc("tree", "go")))")
  check(rc("night", "'bout") == .slant, "slant with a coda still works: night / 'bout (AY T / AW T)")
  check(rc("billow", "below") == .none, "billow / below (1 0 / 0 1) isn't identical; its tails differ, so none (got \(rc("billow", "below")))")
  check(rc("insight", "incite") == .perfect, "insight / incite (1 2 / 2 1) isn't identical: perfect by its tails AY T (got \(rc("insight", "incite")))")
  check(rc("pair", "pear") == .identical && rc("night", "knight") == .identical && rc("see", "sea") == .identical,
        "true homophones are still identical (pair / pear, night / knight, see / sea)")

  // Coda distance (fix 5).
  func cd(_ a: String, _ b: String) -> Double? { pr(a).codaDistance(to: pr(b)) }
  func near(_ x: Double?, _ y: Double) -> Bool { x.map { abs($0 - y) < 1e-9 } ?? false }
  check(near(cd("N AY1 T", "R AY1 D"), 0.5) && near(cd("N AY1 T", "R AY1 S"), 0.65) && near(cd("N AY1 T", "M AY1 N"), 0.9),
        "coda distance: T–D voicing 0.25, T–S manner 0.40, T–N manner + voicing 0.65; each + 0.25 for a different final phone")
  check(near(cd("T AY1 M", "M AY1 N"), 0.6) && near(cd("F R IY1", "F R IY1 D"), 1.25) && near(cd("L AH1 V", "IH0 N AH1 F"), 0.5),
        "coda distance: time / mine 0.60, free / freed 1.25, love / enough 0.50")
  check(near(cd("N AY1 T", "F AY1 N D"), 1.5) && near(cd("N AY1 T", "L AY1 T"), 0) && cd("HH M", "N AY1 T") == nil,
        "coda distance: night / find 1.5 (N added, T–D), the same coda 0, no vowel → nil")
  check(cd("N AY1 T", "F AY1 N D") == cd("F AY1 N D", "N AY1 T") && cd("N AY1 T", "M AY1 N") == cd("M AY1 N", "N AY1 T"),
        "coda distance is symmetric")
  check(RhymePanelModel.codaTier(0.25) == 1 && RhymePanelModel.codaTier(0.5) == 1 && RhymePanelModel.codaTier(0.6) == 2
        && RhymePanelModel.codaTier(0.75) == 2 && RhymePanelModel.codaTier(0.9) == 3 && RhymePanelModel.codaTier(1.25) == 3
        && RhymePanelModel.codaTier(1.5) == 4 && RhymePanelModel.codaTier(2) == 4 && RhymePanelModel.codaTier(2.5) == 5,
        "near tiers: ≤0.5 1, ≤0.75 2, ≤1.25 3, ≤2 4, else 5")

  // Fix 7: a no-vowel entry is flagged, not counted as 0 syllables.
  let hmm = pd.lookupWord("Hmm!")
  check(hmm.status == .noVowel && hmm.syllables == nil && hmm.syllableCount == nil && hmm.word == "hmm" && pd.hasNoVowel("shh"),
        "lookup flags hmm / shh as no-vowel entries (no syllable count, not 0): \(hmm.status.rawValue)")
  let ln = pd.lookupWord("Night,"), lz = pd.lookupWord("zorbleflax"), l0 = pd.lookupWord("1984")
  check(ln.status == .dictionary && ln.syllables == 1 && ln.syllableCount == .dictionary(1)
        && lz.status == .estimate && lz.syllableCount == .estimate(3) && l0.status == .unknown && l0.syllableCount == .unknown,
        "lookup: dictionary (night 1), estimate (zorbleflax 3, labelled), unknown (1984)")
  check(pd.syllables("hmm") == .dictionary(0) && !pd.hasNoVowel("night") && !pd.hasNoVowel("zorbleflax"),
        "syllables(_:) unchanged for older callers (hmm 0); hasNoVowel false for words with a vowel and unknown words")

  // Fix 4: the junk rules, one check per filter.
  func junk(_ w: String, _ ps: [String]) -> HiddenReason? { RhymePanelModel.junkReason(w, pronunciations: ps.map(pr)) }
  check(junk("dr", ["D R AY1 V"]) == .abbreviation && junk("a.m.", ["EY2 EH1 M"]) == .abbreviation,
        "junk: abbreviations (dr: no vowel letter; a.m.: dots)")
  check(junk("'bout", ["B AW1 T"]) == .clitic && junk("'em", ["AH0 M"]) == .clitic, "junk: leading-apostrophe clitics ('bout, 'em)")
  check(junk("bright's", ["B R AY1 T S"]) == .possessive && junk("dogs'", ["D AO1 G Z"]) == .possessive
        && junk("it's", ["IH1 T S"]) == nil && junk("let's", ["L EH1 T S"]) == nil,
        "junk: possessives (bright's, dogs'); contractions kept (it's, let's)")
  check(junk("hmm", ["HH M"]) == .noVowel && junk("shh", ["SH"]) == .noVowel, "junk: entries with no vowel (hmm, shh)")
  check(junk("fbi", ["EH2 F B IY2 AY1"]) == .abbreviation && junk("us", ["AH1 S", "Y UW2 EH1 S"]) == nil,
        "junk: only a spelled-out reading (fbi EH F B IY AY) is an abbreviation; us keeps its word reading")
  check(junk("c", ["S IY1"]) == .letter && junk("el", ["EH1 L"]) == .letter && junk("i", ["AY1"]) == nil,
        "junk: single letters and letter names (c, el); I kept")
  check(junk("vi", ["V IY1"]) == .abbreviation && RhymePanelModel.romanNumeral("xv") && RhymePanelModel.romanNumeral("lxx")
        && !RhymePanelModel.romanNumeral("mix") && !RhymePanelModel.romanNumeral("did") && !RhymePanelModel.romanNumeral("iiii")
        && !RhymePanelModel.romanNumeral("dim"), "junk: Roman numerals (vi, xv, lxx); mix, did, dim, iiii aren't")
  check(junk("de", ["D EY1"]) == .foreign && junk("mon", ["M AA1 N"]) == .foreign && junk("night", ["N AY1 T"]) == nil,
        "junk: non-English function words (de, mon); night is fine")

  // The common-word table (fix 3): tokens 1,000,000, so a count is also per million.
  let tsv = """
  # source\tfixture for the self-tests
  # tokens\t1000000
  # books\t100
  # sample\tfixture
  # columns\tword count books mid midcap lead dict
  time\t9000\t100\t8800\t40\t0\tL
  bright\t500\t60\t480\t5\t0\tL
  company\t900\t80\t850\t3\t0\tL
  delight\t1500\t90\t1400\t10\t0\tL
  downe\t60\t15\t55\t2\t0\t-
  fight\t50\t20\t45\t0\t0\tL
  find\t3000\t99\t2900\t10\t0\tL
  glow\t200\t50\t190\t0\t0\tL
  glowed\t45\t25\t40\t0\t0\t-
  i\t20000\t100\t15000\t15000\t0\tL
  incite\t60\t30\t55\t0\t0\tL
  insight\t120\t50\t110\t2\t0\tL
  it's\t800\t70\t750\t10\t0\t-
  knight\t300\t40\t280\t60\t0\tL
  knowed\t500\t100\t450\t0\t0\t-
  light\t2000\t95\t1900\t20\t0\tL
  mine\t1200\t90\t1100\t5\t0\tL
  nite\t3\t2\t3\t0\t0\t-
  rice\t100\t30\t90\t2\t0\tL
  ride\t400\t70\t380\t4\t0\tL
  sea\t2500\t95\t2400\t30\t0\tL
  see\t5000\t99\t4800\t20\t0\tL
  sight\t400\t80\t380\t3\t0\tL
  sky\t700\t85\t650\t5\t0\tL
  tie\t150\t50\t140\t1\t0\tL
  tis\t100\t40\t20\t2\t95\t-
  tree\t300\t60\t280\t2\t0\tL
  us\t3000\t90\t2900\t5\t0\tL
  wight\t300\t30\t280\t275\t0\tL
  wright\t80\t20\t75\t75\t0\tC
  yes\t2000\t90\t1900\t10\t0\tL
  """
  let table = try WordFrequencyTable(tsv: Data(tsv.utf8))
  check(table.tokens == 1_000_000 && table.books == 100 && table.rowCount == 31 && table.sample == "fixture",
        "table: metadata and 31 rows read (\(table.rowCount))")
  check(table.entry("time")?.count == 9000 && table.entry("wight")?.dict == .lowercase && table.entry("wright")?.dict == .capitalOnly
        && table.entry("downe")?.dict == .absent && table.entry("zorbleflax") == nil,
        "table: unsorted rows sorted, then found by binary search (time, the first row, found)")
  check(near(table.entry("wight")?.nameRatio, 275.0 / 280) && near(table.entry("tis")?.leadRatio, 0.95) && table.entry("fight")?.nameRatio == 0,
        "table: name ratio (mid-sentence capitals / mid-sentence uses) and lead ratio (after an elision apostrophe)")
  check(table.band(count: 0) == 0 && table.band(count: 1) == 4 && table.band(count: 31) == 6 && table.band(count: 32) == 7
        && table.band(count: 1000) == 10 && table.band(count: 900_000) == 10,
        "bands: log-scaled half-decades per million (0 unseen; 1/M → 4; 31 → 6, 32 → 7; ≥1000 → 10)")
  let tinyTable = try WordFrequencyTable(tsv: Data("# tokens\t100000000\nx\t1\t1\t1\t0\t0\tL\n".utf8))
  check(tinyTable.band(count: 1) == 1 && WordFrequencyTable.bandLabel(10) == "very common" && WordFrequencyTable.bandLabel(7) == "common"
        && WordFrequencyTable.bandLabel(5) == "familiar" && WordFrequencyTable.bandLabel(3) == "uncommon"
        && WordFrequencyTable.bandLabel(1) == "rare" && WordFrequencyTable.bandLabel(0) == "unseen",
        "bands: never below 1 when seen (0.01 per million → 1); plain labels")
  do { _ = try WordFrequencyTable(tsv: Data("# tokens\t10\nnight\t3\t1\n".utf8)); check(false, "table: short line refused") }
  catch { check(error as? WordFrequencyTable.TableError == .badLine(2, "night\t3\t1"), "table: a short line is refused with its line number") }
  do { _ = try WordFrequencyTable(tsv: Data("# tokens\t10\nnight\t3\t1\t3\t4\t0\tL\n".utf8)); check(false, "table: midcap > mid refused") }
  catch { check(error as? WordFrequencyTable.TableError == .badLine(2, "night\t3\t1\t3\t4\t0\tL"), "table: midcap above mid is refused") }
  do { _ = try WordFrequencyTable(tsv: Data("night\t3\t1\t3\t0\t0\tL\n".utf8)); check(false, "table: no tokens refused") }
  catch { check(error as? WordFrequencyTable.TableError == .noTokens, "table: no \"# tokens\" line is refused") }

  // Dispersion and the dispersion-weighted count (usage) the panel ranks by: books used in, over the books a word
  // with that count would reach at random, B(1 − e^(−count/B)), with B = 100 here.
  let bright = table.entry("bright")!, sightE = table.entry("sight")!, timeE = table.entry("time")!
  let brightD = 60 / (100 * (1 - exp(-5.0)))
  check(near(table.dispersion(bright), brightD) && near(table.usage(bright), 500 * brightD) && near(table.dispersion(timeE), 1),
        String(format: "dispersion: bright 60 books of %.1f expected → %.3f, usage %.0f; time (all 100 books) 1", 100 * (1 - exp(-5.0)), table.dispersion(bright), table.usage(bright)))
  check(table.band(count: 500) == 9 && table.band(bright) == 8 && table.band(sightE) == 9 && table.usage(sightE) > table.usage(bright),
        "usage band: bright (500 in 60 books) drops to 8; sight (400 in 80 books) keeps 9 and outranks it")

  // The table's verdicts: names, clitics, attestation.
  func verdict(_ w: String) -> HiddenReason? { RhymePanelModel.tableReason(w, table: table) }
  check(verdict("wright") == .name && verdict("wight") == .name && verdict("knight") == nil && verdict("i") == nil
        && RhymePanelModel.isName(table.entry("i")!),
        "names: listed only capitalised (wright), or nearly always capitalised mid-sentence (wight 98%); knight (21%) is a word; I looks like a name to the table (100%), so the table's verdict exempts it")
  check(verdict("tis") == .clitic, "clitic: a bare word the sample mostly writes after an apostrophe (tis, 95%)")
  check(verdict("smight") == .unattested && verdict("nite") == .unattested && verdict("knowed") == .unattested
        && verdict("downe") == .unattested && verdict("glowed") == nil && verdict("it's") == nil && verdict("fight") == nil,
        "unattested: not in the table (smight), too rare (nite), a dialect past (knowed), not a word-list word nor an inflection (downe); glowed (glow + ed), it's (70 books), fight (20 books) are attested")
  // More rules, on a table of 300 books (so a third of them, 100, is above the 70-book floor).
  let t3 = try WordFrequencyTable(tsv: Data("""
  # tokens\t1000000
  # books\t300
  box\t1000\t200\t950\t10\t0\t-
  co\t700\t90\t600\t200\t0\t-
  dat\t900\t80\t850\t5\t0\t-
  gen\t1200\t60\t1100\t1020\t0\tL
  goin\t300\t80\t290\t0\t0\t-
  going\t5000\t290\t4900\t10\t0\tL
  jack\t3000\t250\t2800\t2600\t0\tL
  mile\t800\t150\t780\t10\t0\tL
  miles\t2500\t200\t2400\t60\t0\tC
  nat\t1500\t20\t1300\t1000\t0\tL
  rome\t500\t60\t450\t440\t0\tC
  rud\t106\t13\t20\t5\t1\tL
  state\t5000\t250\t4800\t1400\t0\tL
  states\t3000\t200\t2900\t2100\t0\t-
  """.utf8))
  func v3(_ w: String) -> HiddenReason? { RhymePanelModel.tableReason(w, table: t3) }
  check(v3("rome") == .name && v3("miles") == nil && v3("states") == nil,
        "capital-only in the word list: a name when mostly capitalised (rome); used in lower case, judged as a word (miles 2%: mile + s); an inflection is a name only at 90% (states 72%)")
  check(v3("gen") == .name && v3("nat") == .name && v3("jack") == nil,
        String(format: "names, for words seen 1,000 times or more: gen (93%%, only 80 lower-case uses), nat (77%%, dispersion %.2f: a character in a few books); jack (93%%, 200 lower-case uses, spread out) is a word", t3.dispersion(t3.entry("nat")!)))
  check(v3("goin") == .unattested && v3("co") == .unattested && v3("dat") == .unattested && v3("box") == nil && v3("rud") == .unattested,
        "unattested: a dropped g (goin), mixed case off the word list (co 33%), a short form in under a third of the books (dat 80 of 300), a word-list word in under 20 books (rud); box (200 of 300) is a word")
  check(RhymePanelModel.regularInflection("glowed", isWord: { $0 == "glow" }) && RhymePanelModel.regularInflection("cried", isWord: { $0 == "cry" })
        && RhymePanelModel.regularInflection("stopping", isWord: { $0 == "stop" }) && RhymePanelModel.regularInflection("brightness", isWord: { $0 == "bright" })
        && !RhymePanelModel.regularInflection("downe", isWord: { $0 == "down" }), "regular inflections: glowed, cried, stopping, brightness; downe isn't")

  // The panel, ranked.
  let model = RhymePanelModel(dictionary: pd, table: table)
  let p = model.panel(for: "Night")
  check(p.state == .found && p.word == "night" && p.ranked && p.note.isEmpty && p.groups.map(\.kind) == [.perfect, .near, .slant, .identical],
        "panel: found, ranked, four groups (perfect, near, slant, identical)")
  let perfect = p.group(.perfect)!
  check(perfect.entries.map(\.word) == ["light", "delight", "sight", "bright", "incite", "fight", "insight"],
        "ranking: usage band first (light, delight 10; sight 9; bright 8; incite 7; fight 6), then syllable closeness (light before delight), then usage: \(perfect.entries.map(\.word))")
  check(perfect.total == 7 && perfect.hidden == [.name: 2, .unattested: 1] && perfect.hiddenTotal == 3,
        "perfect: names hidden (wright, wight) and an unattested word (smight), and counted: \(perfect.hidden)")
  let ins = perfect.entries.first { $0.word == "insight" }!, inc = perfect.entries.first { $0.word == "incite" }!
  check(ins.tailText == "AY2 T" && ins.queryTailText == "AY1 T" && ins.band == 7 && inc.band == 7 && (ins.usage ?? 0) > (inc.usage ?? 0),
        "a match only through a secondary-stress tail (insight AY2 T for night AY1 T; from its main stress, IH1 N S AY2 T, it doesn't rhyme) is weak and sorts last: insight (band 7, more used than incite) after fight (6)")
  check(ins.weak && !inc.weak && perfect.entries.filter(\.weak).map(\.word) == ["insight"] && !perfect.entries.contains { $0.bridged },
        "weak: only insight is marked weak; nothing here needs the AA/AO bridge")
  check(perfect.entries.allSatisfy { $0.tailText.hasPrefix("AY") && $0.queryTailText == "AY1 T" && $0.pronunciation.rhymeTail?.map(\.symbol).joined(separator: " ") == $0.tailText },
        "every entry carries its tail and the query's (ARPAbet)")
  let light = perfect.entries[0]
  check(light.syllables == 1 && light.count == 2000 && light.band == 10 && light.bandLabel == "very common" && light.hidden == nil
        && light.codaDistance == nil && perfect.entries[1].syllables == 2,
        "entry: syllables, count, band and label (light 1, 2000, 10, very common); delight 2")
  let nearG = p.group(.near)!
  check(nearG.entries.map(\.word) == ["ride", "rice", "mine", "I", "time", "sky", "tie", "find"],
        "near: by coda tier, then band, syllables, coda distance, count; I shown capitalised: \(nearG.entries.map(\.word))")
  check(nearG.entries.map { $0.codaTier ?? 0 } == [1, 2, 3, 3, 3, 3, 3, 4] && near(nearG.entries[0].codaDistance, 0.5)
        && near(nearG.entries[1].codaDistance, 0.65) && near(nearG.entries[2].codaDistance, 0.9),
        "near: tiers 1 2 3 3 3 3 3 4 (ride 0.5, rice 0.65, mine 0.9; I, time, sky, tie 1.25; find 1.5)")
  check(nearG.total == 8 && nearG.hidden == [.possessive: 1, .abbreviation: 2], "near: bright's (possessive), dr and fbi (abbreviations) hidden and counted: \(nearG.hidden)")
  check(nearG.entries.first { $0.word == "I" }?.dictionaryWord == "i", "display: I capitalised, dictionary word kept")
  let slantG = p.group(.slant)!
  check(slantG.entries.isEmpty && slantG.total == 0 && slantG.hidden == [.clitic: 1], "slant: 'bout hidden as a clitic")
  let idG = p.group(.identical)!
  check(idG.entries.map(\.word) == ["knight"] && idG.hidden == [.unattested: 1], "identical: knight; nite hidden (too rare)")
  check(!(p.groups.flatMap(\.entries)).contains { $0.dictionaryWord == "night" }, "the panel never lists the word itself")

  // Caps, and the full list.
  let capped = model.panel(for: "night", options: RhymePanelOptions(caps: [.near: 3], showHidden: false))
  check(capped.group(.near)!.entries.map(\.word) == ["ride", "rice", "mine"] && capped.group(.near)!.total == 8
        && capped.group(.perfect)!.entries.count == 7, "cap: near capped at 3 shown of 8, total reported; uncapped groups whole")
  check(RhymePanelOptions.standard.caps == [.perfect: 30, .near: 20, .slant: 20, .identical: 10] && !RhymePanelOptions.standard.showHidden,
        "default caps: perfect 30, near 20, slant 20, identical 10; hidden entries not listed")
  let full = model.panel(for: "night", options: .all)
  let fullPerfect = full.group(.perfect)!.entries
  check(fullPerfect.map(\.word) == ["light", "delight", "sight", "bright", "incite", "fight", "insight", "wight", "wright", "smight"]
        && fullPerfect.suffix(3).map { $0.hidden } == [.name, .name, .unattested] && full.group(.perfect)!.total == 7,
        "--all: hidden entries listed after the shown ones, with their reasons: \(fullPerfect.map(\.word))")
  check(full.group(.near)!.entries.filter { $0.hidden != nil }.map { "\($0.word):\($0.hidden!.rawValue)" }.sorted() == ["bright's:possessive", "dr:abbreviation", "fbi:abbreviation"],
        "--all: near's hidden entries with their reasons")

  // Weak forms and spelled-out readings, and the secondary-stress demotion.
  let see = model.panel(for: "see")
  check(see.group(.perfect)!.entries.map(\.word) == ["tree", "company"],
        "company (only its final IY2 matches see's IY1) is weak and ranks below tree, though more common: \(see.group(.perfect)!.entries.map(\.word))")
  check(see.group(.perfect)!.entries.map(\.weak) == [false, true], "company is marked weak, tree isn't")
  check(see.group(.perfect)!.hidden == [.unstressed: 1, .abbreviation: 1], "the (only its weak form DH IY0 matches) hidden as unstressed; vi as an abbreviation: \(see.group(.perfect)!.hidden)")
  check(see.group(.identical)!.entries.map(\.word) == ["sea"] && see.group(.identical)!.hidden == [.letter: 1], "identical: sea; c hidden as a letter")
  let yes = model.panel(for: "yes")
  check(!yes.group(.perfect)!.entries.contains { $0.word == "us" } && yes.group(.slant)!.entries.first { $0.word == "us" }?.tailText == "AH1 S",
        "a spelled-out reading (us(2) Y UW EH S) never makes a rhyme: us is slant to yes by AH1 S")

  // Unknown and no-vowel words.
  let unk = model.panel(for: "zorbleflax")
  check(unk.state == .unknown && unk.groups.isEmpty && unk.pronunciations.isEmpty && unk.note.contains("aren't guessed"),
        "unknown word: state unknown, no groups, never guessed")
  let nv = model.panel(for: "hmm")
  check(nv.state == .noVowel && nv.groups.isEmpty && nv.pronunciations.map(\.description) == ["HH M"] && nv.note.contains("no vowel"),
        "no-vowel entry: flagged, no groups")

  // Without the table: still works, unranked; names can't be told apart.
  let bare = RhymePanelModel(dictionary: pd, table: nil).panel(for: "night")
  check(!bare.ranked && bare.note.contains("Unranked") && bare.group(.perfect)!.entries.map(\.word)
        == ["bright", "fight", "light", "sight", "smight", "wight", "wright", "delight", "incite", "insight"]
        && bare.group(.perfect)!.entries.allSatisfy { $0.count == nil && $0.band == nil && $0.bandLabel == "unranked" },
        "no table: unranked (closest syllables, A–Z, weak tail last), no counts: \(bare.group(.perfect)!.entries.map(\.word))")
  check(bare.group(.near)!.hidden == [.possessive: 1, .abbreviation: 2] && bare.group(.slant)!.hidden == [.clitic: 1],
        "no table: the spelling filters still apply")
  let missing = RhymePanelModel(dictionary: pd, frequencyPath: tmp.appendingPathComponent("no-such-table.tsv").path)
  check(!missing.panel(for: "night").ranked && missing.frequencyStatus.hasPrefix("unranked") && missing.load().table == nil,
        "a missing table file leaves the panel unranked: \(missing.frequencyStatus)")
  // Lazy: the file is read on the first panel, not when the model is made.
  let lazyURL = tmp.appendingPathComponent("lazy-wordfreq.tsv")
  let lazy = RhymePanelModel(dictionary: pd, frequencyPath: lazyURL.path)
  try Data(tsv.utf8).write(to: lazyURL)
  check(lazy.panel(for: "night").ranked && lazy.load().table?.rowCount == 31, "the table loads lazily, on the first panel")

  // Fix 8: the estimator's y + vowel hiatus rules are reachable; and estimates that hang on hyphenation, pinned.
  let rules = PronouncingDictionary.estimateSyllablesByRules
  check(rules("cryoprotectant") == 5 && rules("cryogenic") == 4 && rules("embryo") == 3 && rules("hyena") == 3
        && rules("myopia") == 4 && rules("polyester") == 4,
        "y before a vowel after a consonant is a vowel: cryoprotectant 5 (\(rules("cryoprotectant") ?? -1)), cryogenic 4, embryo 3, hyena 3, myopia 4, polyester 4")
  check(rules("flyer") == 2 && rules("buyer") == 2 && rules("player") == 2 && rules("rye") == 1 && rules("dyes") == 1 && rules("dyed") == 1,
        "y + e: flyer 2, buyer 2, player 2; final -ye, -yes, -yed one syllable (rye, dyes, dyed 1)")
  check(rules("lawyer") == 2 && rules("canyon") == 2 && rules("lanyard") == 2 && rules("halyard") == 2,
        "y stays a glide after vowel + w (lawyer 2), after n (canyon 2) and where hyphenation breaks before it (lanyard, halyard 2)")
  let os = ProcessInfo.processInfo.operatingSystemVersionString
  let hy = PronouncingDictionary.hyphenationPieces
  check(hy("cryoprotectant") == ["cry", "opro", "tec", "tant"] && hy("halyard") == ["hal", "yard"] && hy("created") == ["cre", "at", "ed"]
        && hy("reality") == ["re", "al", "i", "ty"] && hy("museum") == ["mu", "se", "um"] && hy("poetry") == ["po", "et", "ry"],
        "macOS hyphenation (en_US) pinned on \(os): \(["cryoprotectant", "halyard", "created", "reality", "museum", "poetry"].map { hy($0).joined(separator: "-") })")
  check(rules("created") == 3 && rules("reality") == 4 && rules("museum") == 3 && rules("poetry") == 3,
        "estimates that hang on hyphenation (a break between two vowel letters), pinned on \(os): created 3, reality 4, museum 3, poetry 3")
}

print("\nRhyme panel: fixes from the review (before research/24's check)")
do {
  // CMUdict's own entries for these words; the table rows below are made up to exercise the rules.
  let fixture = """
  star S T AA1 R
  part P AA1 R T
  stars S T AA1 R Z
  starch S T AA1 R CH
  doll D AA1 L
  call K AO1 L
  fire F AY1 ER0
  fire(2) F AY1 R
  tired T AY1 ER0 D
  i AY1
  borrow B AA1 R OW2
  sorrow S AA1 R OW0
  so S OW1
  willow W IH1 L OW2
  pillow P IH1 L OW0
  dog D AO1 G
  frog F R AA1 G
  log L AO1 G
  alone AH0 L OW1 N
  don't D OW1 N T
  don't(2) D OW1 N
  own OW1 N
  calm K AA1 M
  calm(2) K AA1 L M
  moon M UW1 N
  soon S UW1 N
  coon K UW1 N
  gnome N OW1 M
  home HH OW1 M
  mama M AA1 M AH0
  drama D R AA1 M AH0
  llama L AA1 M AH0
  daisy D EY1 Z IY0
  lazy L EY1 Z IY0
  may M EY1
  say S EY1
  march M AA1 R CH
  polish P AA1 L IH0 SH
  polish(2) P OW1 L IH0 SH
  abolish AH0 B AA1 L IH0 SH
  i'd AY1 D
  side S AY1 D
  possum P AA1 S AH0 M
  blossom B L AA1 S AH0 M
  phoned F OW1 N D
  owned OW1 N D
  kiss K IH1 S
  miss M IH1 S
  criss K R IH1 S
  dis D IH1 S
  vis V IH1 S
  wis W IH1 S
  door D AO1 R
  d'or D AO1 R
  on AA1 N
  bonne B AA1 N
  un AH1 N
  sun S AH1 N
  terrace T EH1 R AH0 S
  ferris F EH1 R IH0 S
  ma M AA1
  gras G R AE1 S
  gras(2) G R AA1
  deleted D IH0 L IY1 T IH0 D
  heated HH IY1 T IH0 D
  """
  let pd = try PronouncingDictionary(dictText: fixture)
  func pr(_ s: String) -> Pronunciation { Pronunciation(s)! }
  func near(_ x: Double?, _ y: Double) -> Bool { x.map { abs($0 - y) < 1e-9 } ?? false }

  // The table, with the six context columns (13 columns): 300 books, 1,000,000 tokens.
  // word count books mid midcap lead dict hyph ital foreign abbr plainbooks lowbooks
  let rows = """
  star 3000 90 2900 30 0 L 10 0 0 0 90 88
  part 400 80 380 4 0 L 0 0 0 0 80 79
  stars 1500 80 1450 20 0 - 0 0 0 0 80 78
  starch 100 30 95 1 0 L 0 0 0 0 30 29
  doll 6000 95 5800 40 0 L 0 0 0 0 95 94
  call 5000 99 4900 50 0 L 0 0 0 0 99 99
  march 2000 90 1900 950 0 L 0 0 0 0 90 85
  fire 3000 95 2900 30 0 L 0 0 0 0 95 94
  tired 1000 90 950 5 0 L 0 0 0 0 90 89
  i 20000 100 15000 15000 0 L 0 0 0 0 100 0
  borrow 300 60 290 2 0 L 0 0 0 0 60 59
  sorrow 800 80 780 5 0 L 0 0 0 0 80 79
  so 20000 100 19000 50 0 L 0 0 0 0 100 100
  willow 200 50 190 2 0 L 0 0 0 0 50 49
  pillow 300 60 290 1 0 L 0 0 0 0 60 59
  dog 2000 90 1900 20 0 L 0 0 0 0 90 89
  frog 300 50 290 2 0 L 0 0 0 0 50 49
  log 500 60 480 3 0 L 0 0 0 0 60 59
  alone 2000 95 1900 5 0 L 0 0 0 0 95 95
  don't 5000 99 4500 100 0 - 0 0 0 0 99 98
  own 6000 99 5800 20 0 L 0 0 0 0 99 99
  calm 1000 90 950 5 0 L 0 0 0 0 90 89
  moon 1000 90 950 20 0 L 0 0 0 0 90 88
  soon 4000 99 3900 10 0 L 0 0 0 0 99 99
  coon 50 25 45 2 0 L 0 0 0 0 25 24
  gnome 35 29 30 5 0 L 10 0 0 0 20 16
  home 9000 100 8800 30 0 L 0 0 0 0 100 100
  mama 400 60 300 250 0 L 0 0 0 0 60 20
  drama 300 60 290 5 0 L 0 0 0 0 60 59
  llama 31 22 30 5 0 L 0 0 1 0 22 17
  daisy 400 70 380 340 0 L 0 0 0 0 70 60
  lazy 600 80 580 3 0 L 0 0 0 0 80 79
  may 30000 100 28000 1700 0 L 0 0 0 0 100 100
  say 20000 100 19000 50 0 L 0 0 0 0 100 100
  polish 300 60 290 30 0 L 0 0 0 0 60 58
  abolish 100 40 95 0 0 L 0 0 0 0 40 40
  i'd 2000 90 1800 1700 0 - 0 0 0 0 90 10
  side 3000 95 2900 10 0 L 0 0 0 0 95 95
  possum 110 42 100 15 58 L 5 0 12 3 34 29
  blossom 300 60 290 2 0 L 0 0 0 0 60 59
  phone 200 50 190 5 0 L 0 0 0 0 50 49
  phoned 56 29 50 0 36 - 0 0 0 0 29 29
  owned 800 90 780 2 0 - 0 0 0 0 90 89
  tis 100 40 20 2 95 - 0 0 0 0 40 30
  kiss 1000 90 950 5 0 L 0 0 0 0 90 89
  miss 3000 99 2000 600 0 L 0 0 0 0 99 99
  criss 59 45 50 0 0 L 54 0 0 0 3 0
  dis 500 40 480 20 0 L 0 0 0 0 40 38
  vis 303 44 280 20 0 L 58 4 91 12 44 40
  wis 159 69 150 85 0 L 5 2 5 64 45 18
  door 3000 99 2900 10 0 L 0 0 0 0 99 99
  d'or 277 70 260 3 0 - 30 25 39 6 50 49
  on 50000 100 48000 100 0 L 0 0 0 0 100 100
  bonne 156 44 150 10 0 L 3 12 77 0 44 27
  un 2672 250 2500 230 134 L 320 30 1188 0 240 200
  vie 499 200 480 20 0 L 5 0 200 0 193 175
  sun 5000 100 4900 100 0 L 0 0 0 0 100 100
  fig 15572 280 15000 11250 0 L 156 0 0 14638 228 184
  figs 1141 212 1000 410 0 - 0 0 0 696 178 157
  lat 663 95 600 160 0 L 7 0 33 305 44 23
  morrow 10301 280 10000 50 0 L 8653 0 0 0 280 270
  terrace 300 60 290 5 0 L 0 0 0 0 60 59
  ferri 95 11 90 86 0 L 0 2 2 0 9 2
  ferris 60 25 50 44 0 - 0 0 0 0 25 5
  ma 3000 90 2900 2000 0 L 0 0 0 0 90 50
  gra 64 18 60 20 0 L 11 31 0 1 10 7
  gras 82 49 70 31 0 - 3 10 18 0 24 13
  delete 23 6 22 1 0 L 0 0 0 0 6 5
  deleted 60 25 55 0 0 - 0 0 0 0 25 24
  heated 300 60 290 1 0 - 0 0 0 0 60 59
  heat 900 90 880 5 0 L 0 0 0 0 90 89
  dey 1846 103 1800 90 0 L 0 0 50 0 102 82
  han 727 97 700 462 0 L 58 7 15 0 86 51
  """
  let tsv13 = "# tokens\t1000000\n# books\t300\n# columns\tword count books mid midcap lead dict hyph ital foreign abbr plainbooks lowbooks\n"
    + rows.split(separator: "\n").map { $0.split(separator: " ").joined(separator: "\t") }.joined(separator: "\n") + "\n"
  let table = try WordFrequencyTable(tsv: Data(tsv13.utf8))
  let rowCount = rows.split(separator: "\n").count
  check(table.hasContext && table.rowCount == rowCount, "13-column table: context columns read (\(table.rowCount) rows)")
  let vis = table.entry("vis")!
  check(vis.hasContext && vis.hyph == 58 && vis.ital == 4 && vis.foreign == 91 && vis.abbr == 12 && vis.plainBooks == 44
        && vis.lowBooks == 40 && vis.plain == 303 - 58 - 4 - 91 - 12,
        "13-column entry: hyph, ital, foreign, abbr, plainbooks, lowbooks; plain = count − the four context counts (\(vis.plain))")
  let seven = try WordFrequencyTable(tsv: Data("# tokens\t10\nnight\t3\t1\t3\t0\t0\tL\n".utf8))
  check(!seven.hasContext && seven.entry("night")!.plain == 3 && !seven.entry("night")!.hasContext,
        "7-column table: no context; plain = count")
  for (bad, why) in [("night\t3\t1\t3\t0\t0\tL\t2\t2\t0\t0\t1\t1", "context counts above the count"),
                     ("night\t3\t2\t3\t0\t0\tL\t0\t0\t0\t0\t1\t2", "lowbooks above plainbooks"),
                     ("night\t3\t1\t3\t0\t0\tL\t0\t0\t0\t0\t2\t1", "plainbooks above books")] {
    do { _ = try WordFrequencyTable(tsv: Data("# tokens\t10\n\(bad)\n".utf8)); check(false, "13-column table: \(why) refused") }
    catch { check(error as? WordFrequencyTable.TableError == .badLine(2, bad), "13-column table: \(why) refused with its line number") }
  }
  do {
    _ = try WordFrequencyTable(tsv: Data("# tokens\t10\nlight\t3\t1\t3\t0\t0\tL\t0\t0\t0\t0\t1\t1\nnight\t3\t1\t3\t0\t0\tL\n".utf8))
    check(false, "a 7-column row in a 13-column table refused")
  } catch { check(error as? WordFrequencyTable.TableError == .badLine(3, "night\t3\t1\t3\t0\t0\tL"), "a 7-column row after 13-column rows is refused") }

  // Finding 1: junk from the context columns, the dialect list and spelling.
  func ctx(_ w: String) -> HiddenReason? { RhymePanelModel.contextReason(table.entry(w)!) }
  check(ctx("bonne") == .foreign && ctx("vis") == .foreign && ctx("un") == .foreign && ctx("vie") == nil,
        "context: foreign (bonne 53%, vis 31%, un 45% and only 42% plain); vie (40%) stays: 175 books use it in plain lower case, 59% plain")
  check(ctx("lat") == .abbreviation && ctx("wis") == .abbreviation && ctx("fig") == nil,
        "context: abbreviations (lat. 46%, wis. 40%); fig (94% Fig.) stays: a fruit in 184 books")
  check(ctx("criss") == .fragment && ctx("morrow") == nil && ctx("star") == nil,
        "context: hyphen halves (criss 92%, plain 8%); morrow (84% to-morrow) stays: 270 books in plain lower case")
  check(RhymePanelModel.contextReason(seven.entry("night")!) == nil, "context: a 7-column table gives no context verdicts")
  func v(_ w: String) -> HiddenReason? { RhymePanelModel.tableReason(w, table: table) }
  check(v("dis") == .unattested && v("dey") == .unattested && v("han") == .unattested && RhymePanelModel.dialectSpellings.contains("tew"),
        "dialect spellings are unattested (dis, dey, han, tew), however many books have them")
  func junk(_ w: String, _ ps: [String]) -> HiddenReason? { RhymePanelModel.junkReason(w, pronunciations: ps.map(pr)) }
  check(junk("d'or", ["D AO1 R"]) == .foreign && junk("l'homme", ["L AO1 M"]) == .foreign && junk("qu'il", ["K IY1 L"]) == .foreign
        && junk("d'you", ["D Y UW1"]) == nil && junk("o'er", ["AO1 R"]) == nil && junk("c'mon", ["K M AA1 N"]) == nil,
        "French elisions are foreign (d'or, l'homme, qu'il); English ones aren't (d'you, o'er, c'mon)")
  check(junk("ing", ["IH1 NG"]) == .fragment && junk("ly", ["L IY1"]) == .fragment && junk("nu", ["N UW1"]) == .letter
        && junk("rho", ["R OW1"]) == .letter && junk("alpha", ["AE1 L F AH0"]) == nil,
        "suffixes written alone are fragments (ing, ly); Greek letter names are letters (nu, rho); alpha is a word")

  // Finding 2: a regular inflection needs a stem in real use.
  let stem = { (s: String) in RhymePanelModel.stemIsWord(s, table: table) }
  check(!stem("ferri") && !stem("gra") && stem("delete") && stem("fig") && stem("phone") && !stem("dey"),
        "stems: ferri (a name) and gra (33% plain, 7 books) aren't words; delete (5 books, all plain), fig (184 books) and phone are; dey (dialect) isn't")
  check(RhymePanelModel.regularInflection("ferris", isWord: { table.entry($0)?.dict == .lowercase })
        && !RhymePanelModel.regularInflection("ferris", isWord: stem) && !RhymePanelModel.regularInflection("gras", isWord: stem),
        "ferris looked like ferri + s to a bare word-list check; not with a stem in real use (nor gras)")
  check(v("ferris") == .name && v("gras") == .unattested && v("deleted") == nil && v("figs") == nil,
        "ferris is a name (88%), gras unattested; deleted (delete + d) and figs (fig + s) are attested inflections")

  // Finding 8 and 15: ordinary words that were hidden.
  check(v("gnome") == nil && v("llama") == nil, "gnome (plain 25 in 20 books) and llama (30 in 22) are attested with the context columns")
  let gnome7 = try WordFrequencyTable(tsv: Data("# tokens\t1000000\n# books\t300\ngnome\t35\t29\t30\t5\t0\tL\n".utf8))
  check(RhymePanelModel.tableReason("gnome", table: gnome7) == .unattested, "without the context columns gnome (35 uses) stays under the 40-use floor")
  check(v("mama") == nil && RhymePanelModel.isName(table.entry("mama")!) && v("ma") == nil,
        "address words are never names (mama 83% capitalised, ma)")
  check(v("daisy") == nil && !RhymePanelModel.isName(table.entry("daisy")!) && v("i'd") == nil,
        "a word 60 books use in plain lower case isn't a name, however often capitalised (daisy 89%)")
  check(v("christmas") == nil && v("bible") == nil && v("easter") == nil && RhymePanelModel.properWords.isSuperset(of: ["christian", "christians", "americans"]),
        "holidays and religions are proper words, never hidden (Christmas, Bible, Easter, Christians)")
  check(v("possum") == nil && v("phoned") == nil && v("tis") == .clitic,
        "clitics need 65% of uses after an apostrophe: possum (53%) and phoned (64%) are words; tis (95%) is a clitic")

  // Finding 11: slurs.
  check(junk("coon", ["K UW1 N"]) == .offensive && junk("chink", ["CH IH1 NG K"]) == nil && junk("moon", ["M UW1 N"]) == nil,
        "slurs are hidden as offensive (coon); chink (a chink of light) isn't listed")

  // Finding 7: reduced variants.
  check(RhymePanelModel.reducedVariants([pr("D OW1 N T"), pr("D OW1 N")]) == [false, true]
        && RhymePanelModel.reducedVariants([pr("K AA1 M"), pr("K AA1 L M")]) == [false, false]
        && RhymePanelModel.reducedVariants([pr("K AH0 N T R AE1 S T S"), pr("K AH0 N T R AE1 S S"), pr("K AH0 N T R AE1 S")]) == [false, true, true],
        "reduced variants: don't(2) D OW1 N drops the T; calm(2) adds an L, so neither is reduced; contrasts(2, 3)")

  // Findings 3–5: panel classes.
  let pc = { (a: String, b: String) in RhymePanelModel.panelClass(pr(a), pr(b)) }
  let bs = pc("B AA1 R OW2", "S AA1 R OW0"), bso = pc("B AA1 R OW2", "S OW1")
  check(bs.0 == .perfect && !bs.weak && bso.0 == .perfect && bso.weak && pd.rhymeClass("borrow", "sorrow") == .none,
        "main stress: borrow / sorrow perfect (AA R OW), borrow / so perfect but weak; research/21's pair class unchanged (borrow / sorrow none)")
  check(pc("W IH1 L OW2", "P IH1 L OW0").0 == .perfect && pc("M EH1 D OW2", "SH AE1 D OW2").0 == .slant,
        "main stress both ways: willow / pillow perfect; meadow / shadow slant (EH D OW / AE D OW)")
  let df = pc("D AO1 G", "F R AA1 G"), dc = pc("D AA1 L", "K AO1 L")
  check(df.0 == .perfect && df.bridged && dc.0 == .slant && !dc.bridged && pd.rhymeClass("dog", "frog") == .slant,
        "AA/AO bridge before cloth consonants: dog / frog perfect (bridged); doll / call stays slant; research/21's pair class unchanged")
  func cd(_ a: String, _ b: String) -> Double? { pr(a).codaDistance(to: pr(b)) }
  check(near(cd("S T AA1 R", "P AA1 R T"), 0.5) && near(cd("S T AA1 R", "S T AA1 R Z"), 0.5) && near(cd("F AY1 ER0", "T AY1 ER0 D"), 0.5)
        && near(cd("S T AA1 R", "D AA1 L"), 0.6) && near(cd("S T AA1 R", "P AA1 R T S"), 1.0),
        "coda: a kept coda plus a consonant 0.5 (star / part, stars; fire / tired), a changed one 0.6 (star / doll), two added 1.0")
  check(near(cd("L AO1", "S T AO1 R"), 1.25) && near(cd("F R IY1", "F R IY1 D"), 1.25) && near(cd("D AO1 G", "S AO1"), 1.25),
        "coda: an empty coda keeps nothing (law / star, free / freed, dog / saw 1.25)")

  let model = RhymePanelModel(dictionary: pd, table: table)
  func words(_ w: String, _ k: RhymeGroupKind) -> [String] { model.panel(for: w).group(k)!.entries.map(\.word) }
  let starNear = model.panel(for: "star").group(.near)!.entries
  let partE = starNear.first { $0.word == "part" }, dollE = starNear.first { $0.word == "doll" }
  check(partE?.codaTier == 1 && dollE?.codaTier == 2 && (dollE?.band ?? 0) > (partE?.band ?? 0)
        && starNear.firstIndex { $0.word == "part" }! < starNear.firstIndex { $0.word == "doll" }!,
        "near: star / part (tier 1) ranks above star / doll (tier 2), though doll is commoner: \(starNear.map(\.word))")
  check(model.panel(for: "fire").group(.near)!.entries.first?.word == "tired", "near: fire / tired first (kept ER plus D)")
  let borrow = model.panel(for: "borrow").group(.perfect)!.entries
  check(borrow.map(\.word) == ["sorrow", "so", "willow"] && borrow.map(\.weak) == [false, true, true] && borrow[0].tailText == "AA1 R OW0"
        && borrow[0].queryTailText == "AA1 R OW2" && borrow[1].tailText == "OW1" && borrow[1].queryTailText == "OW2",
        "borrow: sorrow (from the main stress) before so and willow (weak, through OW2), though so is far commoner; tails as compared")
  check(model.panel(for: "willow").group(.perfect)!.entries.filter { !$0.weak }.map(\.word) == ["pillow"] && words("pillow", .perfect) == ["willow"], "willow / pillow both ways")
  let dog = model.panel(for: "dog").group(.perfect)!.entries
  check(Set(dog.map(\.word)) == ["frog", "log"] && dog.first { $0.word == "frog" }!.bridged && !dog.first { $0.word == "log" }!.bridged,
        "dog: frog (bridged) and log perfect")
  let alone = model.panel(for: "alone")
  check(alone.group(.perfect)!.entries.map(\.word) == ["own"] && alone.group(.near)!.entries.first?.word == "don't",
        "alone: own perfect; don't only near (D OW1 N T), never perfect through don't(2)")
  let dont = model.panel(for: "don't")
  check(dont.usedVariants == [0] && !dont.group(.perfect)!.entries.contains { $0.word == "alone" || $0.word == "own" },
        "the query's own reduced variant isn't used: don't rhymes from D OW1 N T only")
  let moonAll = model.panel(for: "moon", options: .all).group(.perfect)!
  check(moonAll.shown.map(\.word) == ["soon"] && moonAll.hidden == [.offensive: 1] && moonAll.entries.last?.hidden == .offensive,
        "moon: soon; coon hidden as offensive")
  check(words("kiss", .perfect) == ["miss"], "kiss: miss; criss (fragment), dis (dialect), vis (foreign), wis (abbreviation) hidden")
  check(Set(model.panel(for: "kiss").group(.perfect)!.hidden.keys) == [.fragment, .unattested, .foreign, .abbreviation],
        "kiss: the hidden reasons are fragment, unattested, foreign, abbreviation")
  check(words("door", .identical).isEmpty && model.panel(for: "door").group(.identical)!.hidden == [.foreign: 1], "door: d'or hidden as foreign")
  check(words("on", .perfect).isEmpty && words("sun", .perfect).isEmpty, "on: bonne hidden (foreign); sun: un hidden (foreign)")
  check(words("terrace", .near).isEmpty && words("ma", .perfect).isEmpty && words("heated", .perfect) == ["deleted"],
        "terrace: ferris hidden (a name); ma: gras hidden (unattested); heated: deleted shown")
  check(words("home", .perfect) == ["gnome"] && Set(words("drama", .perfect)) == ["llama", "mama"] && words("lazy", .perfect) == ["daisy"],
        "home: gnome; drama: llama, mama; lazy: daisy — no longer hidden")
  check(words("blossom", .perfect) == ["possum"] && words("owned", .perfect) == ["phoned"], "blossom: possum; owned: phoned")

  // Findings 9 and 12: display.
  check(RhymePanelModel.display("may", nameRatio: 0.06) == "may" && RhymePanelModel.display("march", nameRatio: 0.5) == "march"
        && RhymePanelModel.display("august", nameRatio: 0.92) == "August" && RhymePanelModel.display("may") == "may"
        && RhymePanelModel.display("june") == "June" && RhymePanelModel.display("christmas") == "Christmas",
        "display: may, march lower case (name ratios 0.06, 0.50); August (0.92); no table: may lower case; June, Christmas always")
  check(RhymePanelModel.display("polish", pronunciation: pr("P OW1 L IH0 SH")) == "Polish"
        && RhymePanelModel.display("polish", pronunciation: pr("P AA1 L IH0 SH")) == "polish" && RhymePanelModel.display("polish") == "polish",
        "display: Polish by its sound (P OW1 L IH0 SH), polish otherwise")
  check(RhymePanelModel.display("i'd") == "I'd" && RhymePanelModel.display("i'm") == "I'm" && RhymePanelModel.display("i") == "I"
        && RhymePanelModel.display("mama") == "mama", "display: I and its contractions capitalised (I'd, I'm); mama lower case")
  check(words("say", .perfect) == ["may"] && words("abolish", .perfect) == ["polish"] && words("side", .perfect) == ["I'd"]
        && model.panel(for: "starch").group(.perfect)!.entries.map(\.word) == ["march"],
        "panel display: may, polish, march lower case; I'd")

  // Finding 13: showHidden drops the caps, so a negative cap can't crash; the default panel clamps one to 0.
  let star = model.panel(for: "star", options: .all).group(.near)!
  let negAll = model.panel(for: "star", options: RhymePanelOptions(caps: [.near: -5, .perfect: -1], showHidden: true)).group(.near)!
  let neg = model.panel(for: "star", options: RhymePanelOptions(caps: [.near: -5], showHidden: false)).group(.near)!
  check(negAll.entries.map(\.word) == star.entries.map(\.word) && neg.entries.isEmpty && neg.total == star.total,
        "negative caps: no crash; --all lists everything (\(negAll.entries.count)); the default panel shows none, total kept")

  // Finding 14: the estimator's y + vowel words.
  let rules = PronouncingDictionary.estimateSyllablesByRules
  let yWords: [(String, Int)] = [("byelaw", 2), ("byeline", 2), ("byeways", 2), ("ryegrass", 2), ("ryegrasses", 3), ("dyeable", 3),
                                 ("thankyous", 2), ("midyears", 2), ("halfyearly", 3), ("everyones", 3), ("dyeing", 2),
                                 ("goodyear", 2), ("midyear", 2), ("everyone", 3), ("anyone", 3), ("everybody", 4)]
  let yBad = yWords.filter { rules($0.0) != $0.1 }.map { "\($0.0) \(rules($0.0) ?? -1)≠\($0.1)" }
  check(yBad.isEmpty, "estimate rules: bye-/dye-/rye- compounds, -year/-you compounds, every-/any-one: \(yBad.isEmpty ? "all \(yWords.count) right" : yBad.joined(separator: ", "))")
  check(rules("cryoprotectant") == 5 && rules("hyena") == 3 && rules("flyer") == 2 && rules("dyer") == 2 && rules("lawyer") == 2
        && rules("canyon") == 2 && rules("rye") == 1 && rules("dyes") == 1, "estimate rules: the earlier y + vowel words unchanged")
}

// The real CMUdict index and common-word table, when ExtSSD is mounted (skipped otherwise).
let realIndex = "/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.idx"
if FileManager.default.fileExists(atPath: realIndex) && FileManager.default.fileExists(atPath: WordFrequencyTable.defaultPath) {
  print("\nRhyme panel on the real data")
  let real = try PronouncingDictionary(indexURL: URL(fileURLWithPath: realIndex))
  let model = RhymePanelModel(dictionary: real)
  let t0 = Date()
  let first = model.panel(for: "deep")
  let firstMs = Date().timeIntervalSince(t0) * 1000
  var times: [Double] = []
  for w in ["deep", "candle", "harbor", "station", "wonder"] {
    let t = Date(); _ = model.panel(for: w); times.append(Date().timeIntervalSince(t) * 1000)
  }
  times.sort()
  let table = model.load().table
  check(first.ranked && (table?.rowCount ?? 0) > 100_000 && (table?.tokens ?? 0) > 10_000_000,
        "real table loads: \(table?.rowCount ?? 0) words, \(table?.tokens ?? 0) tokens, \(table?.books ?? 0) books")
  let top = first.group(.perfect)!.entries.prefix(5).map(\.word)
  check(top.contains("keep") && top.contains("sleep") && first.group(.perfect)!.entries.allSatisfy { ($0.band ?? 0) >= 1 },
        String(format: "deep: keep and sleep in the top 5 %@; first panel (with the table load) %.0f ms, then median %.1f ms", "\(top)", firstMs, times[2]))
  check(times[2] < 50, String(format: "a panel takes under 50 ms once the table is loaded (median %.1f ms, slowest %.1f ms)", times[2], times[4]))
  // The review's cases, on the real data.
  check(table?.hasContext == true && table?.entry("pglaf") == nil && table?.entry("etext") == nil && table?.entry("merchantability") == nil,
        "real table: context columns present; licence-only words (pglaf, etext, merchantability) aren't counted")
  func shown(_ w: String, _ k: RhymeGroupKind) -> [String] { model.panel(for: w).group(k)!.entries.map(\.word) }
  let kiss = shown("kiss", .perfect)
  check(kiss.contains("miss") && kiss.contains("bliss") && Set(kiss).isDisjoint(with: ["dis", "vis", "wis", "bis", "lis", "criss"]),
        "kiss: miss, bliss; no dis, vis, wis, bis, lis, criss: \(kiss)")
  let john = shown("john", .perfect)
  check(john.contains("on") && Set(john).isDisjoint(with: ["non", "bonne"]), "john: on; no non, bonne")
  let starNear = shown("star", .near)
  check(starNear.contains("part") && starNear.contains("heart") && starNear.contains("hard") && Set(starNear).isDisjoint(with: ["fall", "pall", "doll", "law"]),
        "star near: part, heart, hard first (kept R plus a consonant); not fall, pall, doll, law: \(starNear.prefix(8))")
  let borrowP = model.panel(for: "borrow").group(.perfect)!.entries
  let firstWeak = borrowP.firstIndex { $0.weak } ?? borrowP.count
  check((borrowP.firstIndex { $0.word == "sorrow" } ?? Int.max) < firstWeak && (borrowP.firstIndex { $0.word == "morrow" } ?? Int.max) < firstWeak
        && borrowP.first { $0.word == "so" }?.weak == true,
        "borrow: sorrow and morrow ahead of the weak so: \(borrowP.prefix(6).map(\.word))")
  check(shown("dog", .perfect).prefix(6).contains("frog") && shown("dog", .perfect).contains("hog"), "dog: frog and hog perfect")
  check(!shown("alone", .perfect).contains("don't") && !model.panel(for: "moon", options: .all).group(.perfect)!.shown.contains { $0.word == "coon" },
        "alone: don't isn't perfect; moon: coon never shown")
  check(shown("home", .perfect).contains("gnome") && shown("say", .perfect).contains("may") && shown("lazy", .perfect).contains("daisy")
        && shown("side", .perfect).contains("I'd"), "home: gnome; say: may (lower case); lazy: daisy; side: I'd")
} else {
  print("\nRhyme panel on the real data: skipped (ExtSSD data not found)")
}

print("\nScansion (Phase C, research/22)")
do {
  // CMUdict's entries for these checks' words (and the stems the derivation rules look up), copied from
  // cmudict.dict so the checks never need ExtSSD; "; " separates entries. The lines are development lines from
  // research/probes/scansion-dev (never the probe's test lines), plus a few made-up phrases.
  let fixture = """
  'tis T IH1 Z; a AH0; a(2) EY1; above AH0 B AH1 V; adore AH0 D AO1 R; air EH1 R; all AO1 L; an AE1 N; an(2) AH0 N
  and AH0 N D; and(2) AE1 N D; are AA1 R; are(2) ER0; as AE1 Z; as(2) EH1 Z; ascend AH0 S EH1 N D
  ascending AH0 S EH1 N D IH0 NG; at AE1 T; be B IY1; be(2) B IY0; before B IH0 F AO1 R; before(2) B IY2 F AO1 R
  beheld B IY0 HH EH1 L D; bellow B EH1 L OW0; bellowing B EH1 L OW0 IH0 NG; bend B EH1 N D; bends B EH1 N D Z
  bir B ER1; bird B ER1 D; blue B L UW1; bosom B UH1 Z AH0 M; both B OW1 TH; bove B OW1 V; bright B R AY1 T
  built B IH1 L T; but B AH1 T; by B AY1; can K AE1 N; can(2) K AH0 N; cat K AE1 T; cloud K L AW1 D
  clouds K L AW1 D Z; column K AA1 L AH0 M; columns K AA1 L AH0 M Z; compare K AH0 M P EH1 R; d D IY1; day D EY1
  deem D IY1 M; devil D EH1 V AH0 L; di D IY1; di(2) D AY1; did D IH1 D; did(2) D IH0 D; dismay D IH0 S M EY1
  dismayed D IH0 S M EY1 D; do D UW1; dog D AO1 G; dore D AO1 R; e IY1; earth ER1 TH; en EH1 N; end EH1 N D
  ever EH1 V ER0; every EH1 V ER0 IY0; every(2) EH1 V R IY0; evil IY1 V AH0 L; executor IH0 G Z EH1 K Y AH0 T ER0
  false F AO1 L S; few F Y UW1; flower F L AW1 ER0; follow F AA1 L OW0; for F AO1 R; for(2) F ER0; for(3) F R ER0
  fore F AO1 R; foregone F AO1 R G AO1 N; forest F AO1 R AH0 S T; forest(2) F AO1 R IH0 S T; fresh F R EH1 SH
  freshness F R EH1 SH N AH0 S; from F R AH1 M; full F UH1 L; gaz G AA1 Z; gaz(2) G AE1 Z; gaze G EY1 Z
  gazed G EY1 Z D; go G OW1; god G AA1 D; grievance G R IY1 V AH0 N S; grievances G R IY1 V AH0 N S AH0 Z
  grievances(2) G R IY1 V AH0 N S IH0 Z; grieve G R IY1 V; hang HH AE1 NG; hap HH AE1 P; heaven HH EH1 V AH0 N
  heavin HH EH1 V IH0 N; held HH EH1 L D; henri HH EH1 N R IY0; henri(2) AO2 R IY1; henri(3) AA2 N R IY1
  henrie HH EH1 N ER0 IY0; henry HH EH1 N R IY0; here HH IY1 R; him HH IH1 M; him(2) IH0 M; i AY1; if IH1 F
  if(2) IH0 F; in IH0 N; in(2) IH1 N; incense IH2 N S EH1 N S; incense(2) IH1 N S EH2 N S; is IH1 Z; is(2) IH0 Z
  it IH1 T; it(2) IH0 T; joyous JH OY1 AH0 S; leave L IY1 V; leaves L IY1 V Z; like L AY1 K; loss L AO1 S
  losses L AO1 S AH0 Z; losses(2) L AO1 S IH0 Z; moment M OW1 M AH0 N T; morn M AO1 R N; morning M AO1 R N IH0 NG
  mountain M AW1 N T AH0 N; my M AY1; ne N IY1; ne(2) N EY1; ne'er N EH1 R; neer N IH1 R; neier N AY1 ER0
  neighbor N EY1 B ER0; neighboring N EY1 B ER0 IH0 NG; neuer N OY1 ER0; never N EH1 V ER0
  nevermore N EH1 V ER0 M AO2 R; no N OW1; none N AH1 N; normandy N AO1 R M AH0 N D IY0; o OW1; o' OW1; of AH1 V
  oh OW1; on AA1 N; on(2) AO1 N; or AO1 R; or(2) ER0; over OW1 V ER0; pale P EY1 L; peasant P EH1 Z AH0 N T
  peasants P EH1 Z AH0 N T S; pleasant P L EH1 Z AH0 N T; prairie P R EH1 R IY0; prophet P R AA1 F AH0 T
  quoth K W OW1 TH; raven R EY1 V AH0 N; ray R EY1; rays R EY1 Z; re R EY1; re(2) R IY1; reign R EY1 N
  render R EH1 N D ER0; rendered R EH1 N D ER0 D; restore R IH0 S T AO1 R; restored R IH0 S T AO1 R D; rome R OW1 M
  rush R AH1 SH; rushed R AH1 SH T; s EH1 S; sai S AY1; sai(2) EH1 S EY1 AY1; said S EH1 D; sat S AE1 T
  shall SH AE1 L; shone SH OW1 N; shrine SH R AY1 N; silent S AY1 L AH0 N T; smoke S M OW1 K; sorrow S AA1 R OW0
  sorrows S AA1 R OW0 Z; state S T EY1 T; still S T IH1 L; such S AH1 CH; summer S AH1 M ER0; summer's S AH1 M ER0 Z
  summers S AH1 M ER0 Z; sunshine S AH1 N SH AY2 N; sweet S W IY1 T; t T IY1; th T IY1 EY1 CH; that DH AE1 T
  that(2) DH AH0 T; the DH AH0; the(2) DH AH1; the(3) DH IY0; thee DH IY1; then DH EH1 N; there DH EH1 R
  they DH EY1; thing TH IH1 NG; think TH IH1 NG K; thou DH AW1; through TH R UW1; thy DH AY1; ti T IY1; tis T IH1 Z
  to T UW1; to(2) T IH0; to(3) T AH0; toward T AH0 W AO1 R D; toward(2) T AO1 R D; u Y UW1; unto AH1 N T UW0
  us AH1 S; us(2) Y UW2 EH1 S; wa W AA1; was W AA1 Z; was(2) W AH0 Z; wat W AO1 T; water W AO1 T ER0; we W IY1
  were W ER1; westward W EH1 S T W ER0 D; when W EH1 N; when(2) HH W EH1 N; when(3) W IH1 N; when(4) HH W IH1 N
  where W EH1 R; where(2) HH W EH1 R; yellow Y EH1 L OW0
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc = MeterScanner(dictionary: try PronouncingDictionary(dictText: fixture))
  func kinds(_ r: LineScan) -> Set<Deviation.Kind> { Set(r.deviationDetails.map(\.kind)) }

  // Tokenisation (convention 7).
  check(sc.words("Shall I compare thee to a summer’s day?") == ["Shall", "I", "compare", "thee", "to", "a", "summer's", "day"],
        "words: split on spaces, edge punctuation stripped, curly apostrophe kept inside (summer's)")
  check(sc.words("Is there—is there balm in Gilead?—tell me") == ["Is", "there", "is", "there", "balm", "in", "Gilead", "tell", "me"],
        "words: em dashes split words, like spaces")
  check(sc.words("“Prophet!” said I, “thing of evil!—prophet") == ["Prophet", "said", "I", "thing", "of", "evil", "prophet"],
        "words: quotation marks stripped")
  check(sc.words("Get thee back--into the snow-white tempest") == ["Get", "thee", "back", "into", "the", "snow-white", "tempest"],
        "words: a plain-text -- splits; a hyphen stays inside the word")
  check(sc.words("Th' executor, 'tis o'er") == ["Th'", "executor", "'tis", "o'er"], "words: th' and 'tis keep their apostrophes")

  // Elision (convention 5): marked in the text.
  let el = sc.plainBeats("heav'n o'er e'er ne'er ev'ry flow'r 'tis dismay'd")
  check(el.words.map(\.marks) == ["/", "x", "/", "/", "/x", "/", "x", "x/"],
        "elision marked in the text: heav'n 1, o'er 1, e'er 1, ne'er 1, ev'ry 2, flow'r 1, 'tis 1, dismay'd 2 (\(el.scan))")
  check(el.deviationDetails.filter { $0.kind == .elision }.count >= 6 && !el.flagged,
        "elision marked in the text: each reported as an elision, none unknown (\(el.deviationDetails.map { "\($0.kind): \($0.text)" }))")
  let restored = sc.scan("All losses are restor’d and sorrows end.", meter: Meter(.iambic, feet: 5))
  check(restored.scan == "x /x / x/ x /x /" && restored.deviations.contains { $0.contains("restor'd") && $0.contains("-ed silent") },
        "elision: restor'd is 2 syllables, -ed silent (\(restored.scan))")
  // Elision the meter needs: heaven as one syllable in a trochaic octameter line.
  let raven = sc.scan("By that Heaven that bends above us—by that God we both adore—", meter: Meter.parse("trochaic octameter")!)
  check(raven.scan == "/ x / x / x/ x / x / x / x/" && raven.words[2].marks == "/",
        "elision the meter needs: Heaven 1 syllable in trochaic octameter (\(raven.scan))")
  check(raven.deviationDetails.contains { $0.kind == .elision && $0.text.contains("heaven") }, "elision the meter needs: reported (syncope of -en)")
  // th' joins a vowel-initial word: one syllable, which belongs to th'.
  let th = sc.scan("And th' executor", meter: Meter(.iambic))
  check(th.words.map(\.marks) == ["/", "x", "/xx"] && th.syllables.count == 5 && th.syllables[1].merged,
        "elision: th' + executor share one syllable, marked merged (\(th.scan))")

  // Monosyllables (conventions 3 and 4): function words x, content words /, promotion and demotion by the meter.
  let plain = sc.plainBeats("The dog and the cat")
  check(plain.scan == "x / x x /" && plain.words.map(\.functionWord) == [true, false, true, true, false] && plain.meter == nil,
        "monosyllables: articles and conjunctions x, nouns / (plain beats, no meter)")
  check(plain.syllables.allSatisfy { $0.beat == nil && $0.foot == nil && $0.position == nil },
        "plain beats: no template positions")
  let s18 = sc.scan("Shall I compare thee to a summer’s day?", meter: Meter(.iambic, feet: 5))
  check(s18.scan == "x / x/ x / x /x /", "regular iambic pentameter: research/22's own example (\(s18.scan))")
  check(s18.deviationDetails.filter { $0.kind == .promotion }.map(\.text) == ["promoted: I", "promoted: to"],
        "promotion: function words on a beat between two x (I, to)")
  let m206 = sc.scan("But no sweet bird did follow,", meter: Meter.parse("common metre: iambic 4 (odd lines) / 3 (even lines)")!)
  check(m206.scan == "x / x / x /x" && m206.feet == 3 && m206.deviationDetails.contains { $0.kind == .demotion && $0.text.hasSuffix("sweet") },
        "demotion: a content word off the beat next to a beat (sweet) (\(m206.scan))")

  // The template: regular line, inversion, feminine ending, catalexis.
  let s73 = sc.scan("When yellow leaves, or none, or few, do hang", meter: Meter(.iambic, feet: 5))
  check(s73.scan == "x /x / x / x / x /" && s73.cost == 0 && s73.deviations.isEmpty,
        "regular iambic line: cost 0, no deviations (\(s73.scan))")
  check(s73.syllables.map { $0.beat == true ? "S" : "w" }.joined() == "wSwSwSwSwS" && s73.syllables.map { $0.foot ?? 0 } == [1, 1, 2, 2, 3, 3, 4, 4, 5, 5],
        "regular iambic line: beats alternate, feet 1–5")
  let haply = sc.scan("Haply I think on thee, and then my state,", meter: Meter(.iambic, feet: 5))
  check(haply.scan == "/x x / x / x / x /" && haply.deviationDetails.contains { $0.kind == .inversion && $0.text == "inversion at foot 1" },
        "inversion at foot 1 (\(haply.scan))")
  check(!haply.flagged && haply.words[0].reading.contains("hap"), "a word derived by rule (haply = hap + -ly) is not unknown")
  check(m206.deviationDetails.contains { $0.kind == .feminineEnding } && m206.syllables.last!.deviations.contains("feminine ending"),
        "feminine ending, on the last syllable")
  check(raven.feet == 8 && raven.deviationDetails.contains { $0.kind == .catalexis }, "catalexis: trochaic octameter, last foot one syllable")
  let short = sc.scan("“Prophet!” said I, “thing of evil!—prophet still, if bird or devil!—", meter: Meter.parse("trochaic tetrameter")!)
  check(short.feet == 8 && short.deviationDetails.contains { $0.kind == .feetMismatch && $0.text == "8 feet, not 4" },
        "given meter with the wrong foot count: the line's own count, reported (8 feet, not 4)")

  // Phase D's API: lexical stress, mark, template position, deviations per syllable.
  check(s18.syllables.count == 10 && s18.syllables.allSatisfy { $0.position != nil && $0.beat != nil },
        "every syllable of a metered scan has a position and a beat")
  check(s18.syllables[2].lexicalStress == .unstressed && s18.syllables[3].lexicalStress == .primary && s18.syllables[0].lexicalStress == nil,
        "lexical stress for polysyllables (com-PARE), nil for monosyllables")
  check(s18.syllables[1].deviations == ["promoted: I"], "deviations attached to the syllables they touch")
  let again = sc.scan("Shall I compare thee to a summer’s day?", meter: Meter(.iambic, feet: 5))
  check(again.scan == s18.scan && again.deviations == s18.deviations && again.cost == s18.cost, "the same line scans the same way twice")

  // Noun / verb stress pairs: the tagger's class picks CMUdict's variant.
  check(sc.plainBeats("clouds of incense").words[2].marks == "/x" && sc.plainBeats("they incense him").words[1].marks == "x/",
        "incense: IN-cense as a noun, in-CENSE as a verb")

  // Family detection, no meter given (clear development lines), and unclear on an ambiguous one.
  let fam: [(String, MeterFamily, Int)] = [
    ("When yellow leaves, or none, or few, do hang", .iambic, 5),
    ("“Prophet!” said I, “thing of evil!—prophet still, if bird or devil!—", .trochaic, 8),
    ("Of the rays from the mountain that shone on thy shrine.", .anapestic, 4),
    ("Such as the peasants of Normandy built in the reign of the Henries.", .dactylic, 6),
  ]
  for (line, f, feet) in fam {
    let call = sc.detect(line)
    check(call.family == f && call.feet == feet, "detect: \(f) \(feet) (got \(call.label) \(call.feet ?? 0), margin \(String(format: "%.2f", call.margin)))")
  }
  for line in ["Water, water, every where,", "Quoth the Raven, “Nevermore.”"] {
    let call = sc.detect(line)
    check(call.unclear && call.fits.count == 4, "detect: unclear on /x/x/x/ (headless iambic = catalectic trochaic): \(line)")
  }
  let (det, detCall) = sc.scanDetected("Water, water, every where,")
  check(detCall.unclear && det.meter == nil && det.scan == "/x /x /xx x",
        "unclear: falls back to plain beats, dictionary stress only (every 3 syllables, where x) (\(det.scan))")
  let window = ["All the air was full of freshness,", "All the earth was bright and joyous,", "And before him, through the sunshine,",
                "Westward toward the neighboring forest"]
  let wcall = sc.detect(window: window, focus: window[0])
  check(wcall.family == .trochaic && wcall.feet == 4, "detect: a stanza window (Hiawatha) is trochaic 4 (got \(wcall.label))")

  // Unknown words: shown as ?, never given a stress, and the line is flagged.
  let sion = sc.scan("I beheld thee, oh Sion! when rendered to Rome:", meter: Meter(.anapestic, feet: 4))
  let sionSyl = sion.syllables.filter { $0.word == 4 }
  check(sion.words[4].marks == "?" && sion.flagged && sion.unknownWords == ["Sion"], "unknown word: Sion shown as ?, line flagged (\(sion.scan))")
  check(sionSyl.allSatisfy { $0.kind == .unknown && $0.mark == "?" && $0.lexicalStress == nil },
        "unknown word: its syllables carry no stress at all")
  check(sion.deviationDetails.contains { $0.kind == .unknownWord }, "unknown word: reported")
  let zorb = sc.plainBeats("Zorblax the cat")
  check(zorb.words[0].unknown && zorb.words[0].marks.allSatisfy { $0 == "?" } && zorb.scan.hasSuffix(" x /"),
        "unknown word in plain beats: only ?, the rest scanned (\(zorb.scan))")

  // Meters and settings.
  check(Meter.parse("common metre: iambic 4 (odd lines) / 3 (even lines)") == Meter(.iambic, anyOf: [4, 3])
        && Meter.parse("trochaic octameter") == Meter(.trochaic, feet: 8) && Meter.parse("dactylic:6") == Meter(.dactylic, feet: 6)
        && Meter.parse("free verse") == nil, "Meter.parse: common metre, foot names, family:n; nil with no family")
  var st = ScanSettings.standard
  let bad = st.apply("unclearMargin=0.6; feet.iambic.8=2; family.dactylic=0.1; nonsense=1")
  check(st.unclearMargin == 0.6 && st.feetPrior[.iambic]?[8] == 2 && st.familyPrior[.dactylic] == 0.1 && bad == ["nonsense=1"],
        "ScanSettings.apply: named settings and priors set, the unknown name returned")

  // Review fixes before the research/22 freeze. Lines: development lines (Sonnets 1–100, Ancient Mariner Parts 2–7,
  // Charge stanza V) and other public-domain verse (Milton, Wordsworth, Keats, Julius Caesar), plus made-up
  // phrases; never the probe's test lines. Their CMUdict entries are copied below as for the fixture above (heaven's,
  // armed and the -in' words' bare forms are left out on purpose, so the derivation rules are what is tested).
  let fixture2 = """
  again AH0 G EH1 N; again(2) AH0 G EY1 N; alarms AH0 L AA1 R M Z; alchemy AE1 L K AH0 M IY0; anew AH0 N UW1
  anew(2) AH0 N Y UW1; arm AA1 R M; art AA1 R T; awakened AH0 W EY1 K AH0 N D; away AH0 W EY1; back B AE1 K
  being B IY1 IH0 NG; beneath B IH0 N IY1 TH; better B EH1 T ER0; blaze B L EY1 Z; blessed B L EH1 S T; boon B UW1 N
  came K EY1 M; come K AH1 M; creatures K R IY1 CH ER0 Z; dark D AA1 R K; death D EH1 TH; desire D IH0 Z AY1 ER0
  die D AY1; done D AH1 N; dwell D W EH1 L; eave IY1 V; evening IY1 V N IH0 NG; eye AY1; eyes AY1 Z; face F EY1 S
  fairest F EH1 R IH0 S T; flatter F L AE1 T ER0; forth F AO1 R TH; fought F AO1 T; fruitful F R UW1 T F AH0 L
  gate G EY1 T; getting G EH1 T IH0 NG; getting(2) G IH1 T IH0 NG; gilding G IH1 L D IH0 NG; given G IH1 V AH0 N
  given(2) G IH1 V IH0 N; gives G IH1 V Z; glittering G L IH1 T ER0 IH0 NG; glorious G L AO1 R IY0 AH0 S
  golden G OW1 L D AH0 N; green G R IY1 N; grow G R OW1; had HH AE1 D; have HH AE1 V; he HH IY1; hear HH IY1 R
  hearts HH AA1 R T S; heavenly HH EH1 V AH0 N L IY0; heavens HH EH1 V AH0 N Z; hell HH EH1 L; high HH AY1; hmm HH M
  increase IH2 N K R IY1 S; increase(2) IH1 N K R IY2 S; jaws JH AO1 Z; kissing K IH1 S IH0 NG; late L EY1 T
  lay L EY1; left L EH1 F T; life L AY1 F; little L IH1 T AH0 L; lived L IH1 V D; lived(2) L AY1 V D
  lives L IH1 V Z; lives(2) L AY1 V Z; lo L OW1; long L AO1 NG; loving L AH1 V IH0 NG; many M EH1 N IY0; me M IY1
  meadows M EH1 D OW2 Z; mellow M EH1 L OW0; men M EH1 N; midst M IH1 D S T; midst(2) M IH1 S T; mists M IH1 S T S
  moon M UW1 N; more M AO1 R; mouth M AW1 TH; much M AH1 CH; muse M Y UW1 Z; music M Y UW1 Z IH0 K
  nature N EY1 CH ER0; night N AY1 T; nineteen N AY1 N T IY1 N; not N AA1 T; our AW1 ER0; our(2) AW1 R; our(3) AA1 R
  ours AW1 ER0 Z; ours(2) AA1 R Z; ours(3) AW1 R Z; out AW1 T; outside AW1 T S AY1 D; powers P AW1 ER0 Z
  princes P R IH1 N S AH0 Z; princes(2) P R IH1 N S IH0 Z; psyche S AY1 K IY0; robin R AA1 B AH0 N
  robin(2) R AA1 B IH0 N; rock R AA1 K; roll R OW1 L; sadly S AE1 D L IY0; sang S AE1 NG; season S IY1 Z AH0 N
  secret S IY1 K R AH0 T; secret(2) S IY1 K R IH0 T; see S IY1; seeing S IY1 IH0 NG; seen S IY1 N; she SH IY1
  shh SH; should SH UH1 D; sing S IH1 NG; slave S L EY1 V; so S OW1; sons S AH1 N Z; soon S UW1 N
  sordid S AO1 R D AH0 D; sovereign S AA1 V R AH0 N; spending S P EH1 N D IH0 NG; stars S T AA1 R Z
  streams S T R IY1 M Z; tend T EH1 N D; than DH AE1 N; than(2) DH AH0 N; them DH EH1 M; them(2) DH AH0 M
  themselves DH EH0 M S EH1 L V Z; themselves(2) DH AH0 M S EH1 L V Z; this DH IH1 S; this(2) DH IH0 S
  tired T AY1 ER0 D; too T UW1; top T AA1 P; top(2) T AO1 P; tops T AA1 P S; tried T R AY1 D; under AH1 N D ER0
  up AH1 P; vain V EY1 N; waste W EY1 S T; well W EH1 L; wept W EH1 P T; what W AH1 T; what(2) HH W AH1 T; why W AY1
  why(2) HH W AY1; wind W AY1 N D; wind(2) W IH1 N D; winged W IH1 NG D; with W IH1 DH; with(2) W IH1 TH
  with(3) W IH0 TH; with(4) W IH0 DH; world W ER1 L D; your Y AO1 R; your(2) Y UH1 R
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc2 = MeterScanner(dictionary: try PronouncingDictionary(dictText: fixture + "\n" + fixture2))
  let i5 = Meter(.iambic, feet: 5)

  // A polysyllabic first-foot inversion costs about what a monosyllabic one does, so it beats a headless line plus an
  // elision the meter doesn't need (convention 5), and family detection no longer reads such lines as ternary.
  let s57 = sc2.scan("Being your slave what should I do but tend,", meter: i5)
  check(s57.scan == "/x x / x / x / x /" && kinds(s57).contains(.inversion) && !kinds(s57).contains(.headless)
        && !kinds(s57).contains(.elision), "inversion, not headless + elision: Being has 2 syllables (Sonnet 57.1) (\(s57.scan))")
  let seeing = sc2.scan("Seeing the world grow dark beneath the moon", meter: i5)
  check(seeing.scan == "/x x / x / x/ x /" && !kinds(seeing).contains(.headless), "inversion, not headless + elision: Seeing (\(seeing.scan))")
  for line in ["Music to hear, why hear’st thou music sadly?", "Little we see in Nature that is ours;"] {
    let c = sc2.detect(line)
    check(c.family == nil || c.family == .iambic, "detect: an inverted iambic line isn't named another family: \(line) (got \(c.label))")
  }
  let s33 = ["Full many a glorious morning have I seen", "Flatter the mountain tops with sovereign eye,",
             "Kissing with golden face the meadows green,", "Gilding pale streams with heavenly alchemy;"]
  let ww = ["The world is too much with us; late and soon,", "Getting and spending, we lay waste our powers;—",
            "Little we see in Nature that is ours;", "We have given our hearts away, a sordid boon!"]
  for (name, w) in [("Sonnet 33", s33), ("Wordsworth", ww)] {
    let c = sc2.detect(window: w, focus: w[0])
    check(c.family == .iambic, "detect: a quatrain of inverted lines is iambic as a window (\(name): got \(c.label))")
  }
  let charge = ["They that had fought so well", "Came thro' the jaws of Death,", "Back from the mouth of Hell,", "All that was left of them,"]
  check(sc2.detect(window: charge, focus: charge[0]).family == .dactylic,
        "detect: the Charge's /xx/x/ lines stay dactylic as a window (a monosyllabic inversion gets no discount)")

  // -en syncope before an inflection (heavens, heavenly), and in a possessive the rules derive (heaven's).
  let milton = sc2.scan("Sing, Heavenly Muse, that on the secret top", meter: i5)
  check(milton.scan == "/ /x / x / x /x /" && milton.deviations.contains { $0.contains("heavenly: 2 syllables (syncope of -en)") },
        "syncope of -en before -ly: heav'nly, no anapestic substitution (\(milton.scan))")
  let caesar = sc2.scan("The heavens themselves blaze forth the death of princes.", meter: i5)
  check(caesar.scan == "x / x/ x / x / x /x", "syncope of -en before -s: heav'ns (\(caesar.scan))")
  let gate = sc2.scan("To heaven’s high gate", meter: Meter(.iambic, feet: 2))
  check(gate.words[1].marks == "/" && gate.words[1].reading.contains("heaven") && gate.deviations.contains { $0.contains("syncope of -en") },
        "a derived possessive keeps the syncope: heaven's (not in this fixture) as heav'n's (\(gate.scan))")

  // -èd: sounded, whether or not CMUdict has a sounded variant (it has neither for winged nor blessed).
  let keats = sc2.scan("The wingèd Psyche with awaken’d eyes?", meter: i5)
  check(!keats.flagged && keats.words[1].marks == "/x" && keats.scan == "x /x /x / x/x /",
        "-èd sounded: wingèd 2 syllables, not unknown (\(keats.scan))")
  let blest = sc2.scan("Thou art more blessèd than the sons of men", meter: i5)
  check(!blest.flagged && blest.words[3].marks == "/x" && blest.deviations.contains { $0.hasPrefix("-ed sounded") },
        "-èd sounded: blessèd 2 syllables (\(blest.scan))")
  let armed = sc2.plainBeats("armèd men")
  check(!armed.flagged && armed.words[0].marks == "/x", "-èd on a word CMUdict lacks: the stem (arm) plus a sounded syllable (\(armed.scan))")

  // CMUdict's spelled-out variants are not readings: us(2) is "U.S.".
  let ww1 = sc2.scan(ww[0], meter: i5)
  check(ww1.scan == "x / x / x / x / x /" && ww1.words[6].marks == "x" && !ww1.deviations.contains { $0.contains("Y UW2 EH1 S") },
        "a spelled-out variant (us as U.S.) is never a reading (\(ww1.scan))")

  // Single quotation marks against apostrophes (convention 7), and trailing elisions CMUdict lacks.
  check(sc2.words("‘Not I’ again she said, and wept anew") == ["Not", "I", "again", "she", "said", "and", "wept", "anew"],
        "words: ‘…’ stripped; I’ closes the quotation rather than being i' = in")
  let notI = sc2.scan("‘Not I’ again she said, and wept anew", meter: i5)
  // v2: not is an adverb (a content word), and at the line's edge with x beside it it keeps its stress (rule 4 v2).
  check(notI.scan == "/ x x/ x / x / x/" && notI.words[1].reading == "i" && !kinds(notI).contains(.headless),
        "‘Not I’ scans like ‘Not I,’ (\(notI.scan))")
  let robin = sc2.scan("He sang ‘the robin’ under every eave", meter: i5)
  check(!robin.flagged && robin.words[3].text == "robin", "robin’ closing a quotation is robin, not unknown (\(robin.scan))")
  check(sc2.words("‘Tis done, and th’ executor") == ["'Tis", "done", "and", "th'", "executor"]
        && sc2.words("‘Lo, th’ executor’") == ["Lo", "th'", "executor"],
        "words: ‘Tis keeps its apostrophe (a front elision); th’ stays an elision even inside a quotation")
  let rock = sc2.plainBeats("Rock an' roll wi' me")
  check(!rock.flagged && rock.words[1].reading == "and" && rock.words[3].reading == "with" && rock.words[1].functionWord,
        "an' = and, wi' = with (\(rock.scan))")
  let gdrop = sc2.plainBeats("mornin' lovin' evenin'")
  check(!gdrop.flagged && gdrop.words.map(\.reading) == ["morning", "loving", "evening"], "-in' = -ing (\(gdrop.scan))")
  let vain = sc2.plainBeats("‘I tried, but all in vain’, she said")
  check(!vain.flagged && vain.words[5].text == "vain", "a quotation's closing mark after -in is stripped: vain (\(vain.scan))")

  // Noun / verb stress pairs: the other pattern is its own option, so the tagger's primary is not a soft stress.
  let s1 = sc2.scan("From fairest creatures we desire increase,", meter: i5)
  check(s1.scan == "x /x /x / x/ x/" && s1.words[5].marks == "x/", "increase as in-CREASE at the line end, not // (Sonnet 1.1) (\(s1.scan))")

  // A one-line window is decided like the line.
  for line in ["Lived on; and so did I.", "Season of mists and mellow fruitfulness,", "And the moon on the top of the world,"] {
    let l = sc2.detect(line), w = sc2.detect(window: [line], focus: line)
    check(l.label == w.label && l.feet == w.feet, "detect: a one-line window is decided like the line: \(line) (\(l.label) / \(w.label))")
  }

  // Deviations per syllable: a repeated label covers every syllable it applies to.
  let s18x = sc2.scan("So long lives this, and this gives life to thee.", meter: i5)
  let pro = s18x.deviationDetails.filter { $0.text == "promoted: this" }
  check(pro.count == 1 && pro[0].syllables == [3, 5] && s18x.syllables[5].deviations.contains("promoted: this"),
        "a word promoted twice: one label, both syllables (\(pro.map(\.syllables)))")
  check(s18x.syllables.indices.allSatisfy { i in s18x.syllables[i].mark == "/" || !s18x.syllables[i].deviations.contains { $0.hasPrefix("promoted") } }
        && s18x.deviationDetails.allSatisfy { !$0.syllables.isEmpty || $0.kind == .feetMismatch },
        "every promotion label sits on a / syllable")

  // NLTagger is told the text is English.
  let die = sc2.plainBeats("Then die, die, die!")
  check(die.scan == "/ / / /" && !die.words[1].functionWord, "die is an English verb, not the German article (\(die.scan))")

  // Plain beats merge a proclitic the text marks, as a metered scan does.
  let thx = sc2.plainBeats("And th' executor")
  check(thx.scan == "x x /xx" && thx.syllables.count == 5 && thx.syllables[1].merged
        && !thx.deviations.contains { $0.contains("own syllable") }, "plain beats: th' joins executor (\(thx.scan))")

  // Two equal primaries (outside, nineteen) show as stresses in plain beats, and are primaries lexically.
  let eq = sc2.plainBeats("Outside, nineteen")
  check(eq.scan == "// //" && eq.syllables.allSatisfy { $0.lexicalStress == .primary && $0.equalStress },
        "two equal primaries: / in plain beats, lexical stress primary (\(eq.scan))")

  // CMUdict entries with no vowel are shown as ? and flagged, like unknown words.
  let hmm = sc2.plainBeats("Hmm, said the cat, shh")
  check(hmm.flagged && hmm.unknownWords == ["Hmm", "shh"] && hmm.deviationDetails.filter { $0.kind == .unknownWord }.count == 2,
        "hmm / shh: ?, flagged and reported (\(hmm.scan))")

  // A long word: paths through it are merged by state, so time is linear in its syllables.
  let long = Array(repeating: "glittering", count: 12).joined(separator: "-")
  let t0 = Date()
  _ = sc2.scanDetected(long)
  let took = Date().timeIntervalSince(t0)
  check(took < 0.5, "12 × glittering joined by hyphens scans in \(Int(took * 1000)) ms (was seconds)")

  // Word ranges in the line as given (Phase D places marks over words).
  let line18 = "Shall I compare thee to a summer’s day?"
  let r18 = sc2.scan(line18, meter: i5)
  check(String(line18[r18.range(ofWord: 6)]) == "summer’s" && r18.words[6].text == "summer's" && String(line18[r18.range(ofWord: 0)]) == "Shall",
        "word ranges: summer’s found in the line as given, though its text is straightened")
  check(s18x.words[3].range != s18x.words[5].range && String(s18x.line[s18x.range(ofWord: 5)]) == "this", "word ranges: a repeated word has its own range")

  // Foot counts: 9–10 feet scanned as they are; no fit explained; a count below 1 means none given.
  let ten = "The day is done, the night is come, the stars are out, the moon is up, the wind is still"
  let tenScan = sc2.scan(ten, meter: Meter(.iambic))
  check(tenScan.feet == 10 && tenScan.scan == "x / x / x / x / x / x / x / x / x / x /" && tenScan.cost == 0,
        "iambic with no count: a 10-foot line is 10 feet, not squeezed into 8 (\(tenScan.feet ?? 0) feet: \(tenScan.scan), cost \(tenScan.cost))")
  let tooLong = sc2.scan(String(repeating: "the day is done, ", count: 9), meter: Meter(.iambic, feet: 8))
  check(tooLong.meter == nil && tooLong.deviationDetails.contains { $0.kind == .feetMismatch && $0.text.hasPrefix("no iambic fit within 10 feet") },
        "no fit at all: plain beats, and the reason given")
  check(Meter(.iambic, feet: 0).feet.isEmpty && Meter(.iambic, anyOf: [0, 5]).feet == [5] && Meter.parse("iambic:10") == Meter(.iambic, feet: 10),
        "Meter: a count below 1 means any count; counts up to 10 parse")
  let noFocus = sc.detect(window: window, focus: "—")
  check(noFocus.family == .trochaic && noFocus.feet == 4, "detect(window:): a focus with no words takes the first line's feet, not 0 (\(noFocus.feet ?? 0))")

  // research/23 (hand-scan conventions v2). Lines: development lines (Sonnet 151 from research/22's spent set, the
  // verifier spot-check poems, the Charge, Song of Myself) and made-up phrases; never research/23's test works.
  let fixture3 = """
  'twas T W AH1 Z; ah AA1; alarm AH0 L AA1 R M; alas AH0 L AE1 S; bitter B IH1 T ER0; bread B R EH1 D
  butter B AH1 T ER0; conscience K AA1 N SH AH0 N S; desolate D EH1 S AH0 L AH0 T; desolate(2) D EH1 Z AH0 L AH0 T
  desolate(3) D EH1 S AH0 L EY2 T; despair D IH0 S P EH1 R; disposition D IH2 S P AH0 Z IH1 SH AH0 N
  feathers F EH1 DH ER0 Z; flag F L AE1 G; grand G R AE1 N D; grandpre G R AE1 N D P R EY2; guess G EH1 S
  guest G EH1 S T; hark HH AA1 R K; hope HH OW1 P; hopeful HH OW1 P F AH0 L; how HH AW1; hug HH AH1 G
  idle AY1 D AH0 L; into IH1 N T UW0; into(2) IH0 N T UW1; into(3) IH0 N T AH0; know N OW1; line L AY1 N
  lonely L OW1 N L IY0; look L UH1 K; love L AH1 V; lovely L AH1 V L IY0; man M AE1 N
  margaret M AA1 R G ER0 IH0 T; margaret(2) M AA1 R G R AH0 T; margaret(3) M AA1 R G R IH0 T; mighty M AY1 T IY0
  mortality M AO0 R T AE1 L AH0 T IY0; must M AH1 S T; now N AW1; pre P R IY1; red R EH1 D; rose R OW1 Z
  saber S EY1 B ER0; sabre S EY1 B ER0; sea S IY1; song S AO1 NG; stop S T AA1 P; stuff S T AH1 F; try T R AY1
  turn T ER1 N; turned T ER1 N D; twas T W AH1 Z; upon AH0 P AA1 N; valley V AE1 L IY0; walk W AO1 K
  walk(2) W AA1 K; walked W AO1 K T; wedding W EH1 D IH0 NG; works W ER1 K S; woven W OW1 V AH0 N; ye Y IY1
  ye(2) Y EH1; you Y UW1; young Y AH1 NG; zoe Z OW1 IY0
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc3 = MeterScanner(dictionary: try PronouncingDictionary(dictText: fixture + "\n" + fixture2 + "\n" + fixture3))

  // [v2-a] Rule 4: a content monosyllable is demoted only next to a stressed syllable in its own phrase; line and
  // phrase edges count as x, so an initial inversion survives (LOVE is too YOUNG).
  let love = sc3.scan("Love is too young to know what conscience is", meter: i5)
  check(love.scan == "/ x x / x / x /x /" && love.deviationDetails.contains { $0.kind == .demotion && $0.text == "demoted: too" }
        && !love.deviationDetails.contains { $0.text == "demoted: Love" },
        "v2 rule 4: Love keeps its stress at the line's edge; too (next to young) is demoted (\(love.scan))")
  let hope = sc3.scan("Hope is the thing with feathers—", meter: Meter(.iambic, feet: 3))
  check(hope.scan == "/ x x / x /x" && kinds(hope).contains(.inversion), "v2 rule 4: Hope is an initial inversion, not demoted (\(hope.scan))")
  let look = sc3.scan("Look on my works, ye Mighty, and despair!", meter: i5)
  check(look.words[0].marks == "/" && look.scan == "/ x x / x /x / x/", "v2 rule 4: Look keeps its stress (\(look.scan))")
  check(sc.scan("But no sweet bird did follow,", meter: Meter(.iambic, feet: 3)).words[2].marks == "x",
        "v2 rule 4: sweet, off the beat between no and bird (both /), is still demoted")

  // [v2-b] Word classes: O and oh function words; ah, lo, alas, hark content; now, then, how content; existential
  // there and 'twas function words; Like opening a phrase is a preposition.
  let oh = sc3.plainBeats("O lovely oh")
  check(oh.words[0].functionWord && oh.words[2].functionWord && oh.scan == "x /x x", "v2: O and oh are function words (\(oh.scan))")
  let ah = sc3.plainBeats("Ah, lo, alas, hark")
  check(ah.words.allSatisfy { !$0.functionWord } && ah.scan == "/ / x/ /", "v2: ah, lo, alas, hark are content words (\(ah.scan))")
  let now = sc3.plainBeats("now and then, how sweet")
  check(now.scan == "/ x / / /" && !now.words[0].functionWord && !now.words[2].functionWord && !now.words[3].functionWord,
        "v2: now, then, how are content words (\(now.scan))")
  let thereWas = sc3.plainBeats("There was a man"), lookThere = sc3.plainBeats("Look there!")
  check(thereWas.words[0].functionWord && thereWas.words[0].marks == "x" && !lookThere.words[1].functionWord && lookThere.words[1].marks == "/",
        "v2: existential there (before was) is a function word; there as a place is content (\(thereWas.scan) | \(lookThere.scan))")
  let twas = sc3.plainBeats("'Twas the night")
  check(twas.words[0].functionWord && twas.words[0].marks == "x", "v2: 'twas is a function word (\(twas.scan))")
  let likeP = sc3.plainBeats("Like a bird"), likeV = sc3.plainBeats("I like the sea")
  check(likeP.words[0].functionWord && likeP.words[0].marks == "x" && !likeV.words[1].functionWord && likeV.words[1].marks == "/",
        "v2: Like opening a line is a preposition; I like is a verb (\(likeP.scan) | \(likeV.scan))")

  // [v2-c] Neutral two-syllable prepositions: the syllable on the beat is /, either way; speech stress with no beat.
  let walked = sc3.scan("I walked into the sea", meter: Meter(.iambic, feet: 3))
  let valley = sc3.scan("Into the valley of Death", meter: Meter(.dactylic))
  check(walked.words[2].marks == "x/" && valley.words[0].marks == "/x" && walked.syllables.filter { $0.word == 2 }.allSatisfy(\.neutral),
        "v2: into is neutral, in-TO on an iambic beat, IN-to on a dactylic one (\(walked.scan) | \(valley.scan))")
  check(sc3.plainBeats("into the sea").words[0].marks == "/x" && sc3.plainBeats("upon the sea").words[0].marks == "x/",
        "v2: with no template, speech stress: IN-to (first syllable), up-ON (second)")
  // Otherwise CMUdict's first pronunciation; another variant is reported as one.
  let deso = sc3.scan("The desolate and lonely sea", meter: Meter(.iambic, feet: 4))
  check(deso.deviations.contains("variant: desolate as D EH1 S AH0 L EY2 T"), "a CMUdict variant is reported: variant: desolate as … (\(deso.deviations))")

  // [v2-d] Built words: marked as built, with their parts, in the API and the deviations (batch output).
  let built = sc3.plainBeats("The Wedding-Guest stoppeth turn'd")
  check(built.builtWords == ["wedding-guest = wedding + guest", "stoppeth = stop + -eth", "turn'd = turned, -ed silent"]
        && !built.words[0].isBuilt && built.words[1].marks == "/xx" && built.deviationDetails.filter { $0.kind == .built }.count == 3
        && built.deviations.contains("built: wedding-guest = wedding + guest"),
        "built words carry a built mark naming their parts; a noun + noun compound stresses its first part (\(built.builtWords))")
  let pre = sc3.plainBeats("Grand-Pré")
  check(pre.words[0].built?.contains("accent folded") == true && pre.words[0].marks == "x/",
        "accent folding is never silent: Grand-Pré built, accent as stress (\(pre.words[0].built ?? "nil"))")
  let sabring = sc3.plainBeats("sabring")
  check(sabring.syllables.count == 2 && sabring.words[0].isBuilt && !sabring.flagged, "sabring = sabre + -ing: 2 syllables (\(sabring.scan))")
  let zorb2 = sc3.plainBeats("Zorblax-quux")
  check(zorb2.flagged && !zorb2.words[0].isBuilt && zorb2.builtWords.isEmpty, "a word that can't be built is unknown, not built")

  // [v2-e] The poet's accent marks win; a diaeresis sounds the vowel; & is and.
  let marg = sc3.plainBeats("Márgarét, áre you")
  check(marg.words[0].marks == "/x/" && marg.words[1].marks == "/" && marg.words[0].isBuilt,
        "accent marks as stress: Márgarét /x/, áre / (\(marg.scan))")
  let zoe = sc3.plainBeats("Zoë")
  check(zoe.syllables.count == 2 && zoe.words[0].built?.contains("diaeresis") == true, "diaeresis: Zoë 2 syllables (\(zoe.scan))")
  let amp = sc3.plainBeats("bread & butter")
  check(sc3.words("bread & butter") == ["bread", "&", "butter"] && amp.words[1].reading == "and" && amp.words[1].functionWord && amp.scan == "/ x /x",
        "& is the word and (\(amp.scan))")

  // Non-words: digits and a heading of Roman numerals; a word split over two lines by a hyphen is joined in a window.
  check(sc3.words("Line 42 of the song") == ["Line", "of", "the", "song"] && sc3.words("XIV.").isEmpty && sc3.words("LIII").isEmpty
        && sc3.words("I like the sea") == ["I", "like", "the", "sea"], "digits and Roman-numeral headings are not words (I in a line is)")
  check(ScanText.joinSplitWords(["I caught this morning morning's minion, king-", "dom of daylight's dauphin"])
        == ["I caught this morning morning's minion, king-dom", "of daylight's dauphin"]
        && ScanText.joinSplitWords(["the end --", "and more"]) == ["the end --", "and more"],
        "a trailing hyphen joins the next line's first word (king- / dom); a dash doesn't")
  // batch-scan's window cell: " | " between lines; " / " only as a last resort and never inside the row's own line.
  check(ScanText.splitWindow("a line / with a slash | the next line", focus: "a line / with a slash") == ["a line / with a slash", "the next line"]
        && ScanText.splitWindow("And / or this / the next line", focus: "And / or this") == ["And / or this", "the next line"]
        && ScanText.splitWindow("one // two") == ["one", "two"] && ScanText.splitWindow("just one") == ["just one"],
        "window cells: | first; / only between lines, never inside the focus line")

  // [v2] none: free verse (Song of Myself) fits no meter; a window of it is none; plain beats when scanned.
  let whit = "And as to you Death, and you bitter hug of mortality, it is idle to try to alarm me."
  let whitCall = sc3.detect(whit)
  check(whitCall.none && !whitCall.unclear && whitCall.label == "none" && whitCall.family == nil
        && whitCall.costPerSyllable > ScanSettings.standard.noMeterCeiling,
        "none: a free-verse line's best fit costs more than the ceiling per syllable (\(whitCall.label), \(String(format: "%.3f", whitCall.costPerSyllable)))")
  let (whitScan, _) = sc3.scanDetected(whit)
  check(whitScan.meter == nil && !whitScan.flagged, "none: scanned as plain beats (\(whitScan.scan))")
  let whitWin = sc3.detect(window: [whit, "I guess it must be the flag of my disposition, out of hopeful green stuff woven."], focus: whit)
  check(whitWin.label == "none", "none: a free-verse window (got \(whitWin.label), \(String(format: "%.3f", whitWin.costPerSyllable)) per syllable)")
  let s73call = sc.detect("When yellow leaves, or none, or few, do hang")
  check(!s73call.none && s73call.costPerSyllable < 0.05 && s73call.label == "iambic", "a regular line is not none (\(s73call.label))")
  check(sc3.detect("Look there!").label == "unclear", "a phrase of a few syllables is unclear, never none")

  // [fix 6] Short lines: / x x / x / is iambic trimeter with an inversion or a dactylic line; one line can't say.
  check(sc3.detect("Red as a rose is she;").unclear, "short line /xx/x/: unclear")
  let wsettings = ScanSettings.standard
  check(wsettings.shortLineFloor > 0 && wsettings.shortLineInversionMargin >= wsettings.inversionMargin,
        "short lines need a larger margin (floor \(wsettings.shortLineFloor))")

  // Review fixes before the research/23 freeze (F1–F16). Lines: development lines (Sonnets 1–100, Donne's Holy Sonnet
  // XIV from the verifier spot-check), other public-domain verse not among research/23's test works (Byron, Herrick,
  // Wordsworth, Goldsmith, Dryden, Keats, Blake, the KJV Psalm 139, Song of Myself) and made-up phrases.
  let fixture4 = """
  aerial EH1 R IY0 AH0 L; batter B AE1 T ER0; break B R EY1 K; cheered CH IH1 R D; comments K AA1 M EH0 N T S
  compile K AH0 M P AY1 L; compiled K AH0 M P AY1 L D; dead D EH1 D; eloise IH0 L OY1 Z; eloise(2) EH1 L OW0 IY0 Z
  england IH1 NG G L AH0 N D; far F AA1 R; fen F EH1 N; first F ER1 S T; flowers F L AW1 ER0 Z; fly F L AY1
  flying F L AY1 IH0 NG; fourth F AO1 R TH; gather G AE1 DH ER0; gathered G AE1 DH ER0 D; gold G OW1 L D
  hath HH AE1 TH; health HH EH1 L TH; heart HH AA1 R T; his HH IH1 Z; his(2) HH IH0 Z; ill IH1 L
  increased IH2 N K R IY1 S T; increased(2) IH1 N K R IY2 S T; king K IH1 NG; labour L EY1 B ER0; laugh L AE1 F
  leaf L IY1 F; may M EY1; met M EH1 T; need N IY1 D; old OW1 L D; person P ER1 S AH0 N; plenty P L EH1 N T IY0
  plenty(2) P L EH1 N IY0; praise P R EY1 Z; proud P R AW1 D; richly R IH1 CH L IY0; rove R OW1 V
  roving R OW1 V IH0 NG; self S EH1 L F; side S AY1 D; sleeping S L IY1 P IH0 NG; starred S T AA1 R D
  sun S AH1 N; swain S W EY1 N; taught T AO1 T; tell T EH1 L; thais T AY1 Z; three TH R IY1; time T AY1 M
  two T UW1; voice V OY1 S; wander W AA1 N D ER0; weep W IY1 P; while W AY1 L; while(2) HH W AY1 L
  will W IH1 L; will(2) W AH0 L; would W UH1 D
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc4 = MeterScanner(dictionary: try PronouncingDictionary(dictText: [fixture, fixture2, fixture3, fixture4].joined(separator: "\n")))
  func variantNoted(_ r: LineScan) -> Bool { r.deviations.contains { $0.contains("stress, from its word class") } }

  // [F1] A hyphenated a- / up- compound: the particle or prefix is unstressed, as written solid (a-ROVING, up-GATHERED).
  let flying = sc4.scan("Old Time is still a-flying;", meter: Meter(.iambic, feet: 3))
  check(flying.scan == "x / x / x/x" && flying.words[4].marks == "x/x" && !variantNoted(flying),
        "F1: a-flying is x/x, 3 syllables, no noun / verb variant (Herrick) (\(flying.scan))")
  check(sc4.plainBeats("a-roving").words[0].marks == "x/x", "F1: a-roving is x/x (Byron)")
  let upg = sc4.scan("And are up-gathered now like sleeping flowers;", meter: i5)
  check(upg.scan == "x / x/x / x /x /" && upg.words[2].marks == "x/x",
        "F1: up-gathered is x/x, and are is promoted (Wordsworth) (\(upg.scan))")

  // [F2, F10] The compound rule decides two-syllable compounds; the noun / verb pair rule no longer overrides it.
  for (phrase, word, marks) in [("the ill-starred king", 1, "x/"), ("He was self-taught and proud", 2, "x/"),
                                ("the red-gold sun", 1, "x/"), ("a dead-leaf", 1, "/x"),
                                ("Batter my heart, three-person'd God; for you", 3, "x/x")] {
    let r = sc4.plainBeats(phrase)
    check(r.words[word].marks == marks && r.words[word].isBuilt && !variantNoted(r),
          "F2/F10: \(r.words[word].text) is \(marks) by the compound rule (got \(r.words[word].marks))")
  }
  // A reading against the rule, taken for the meter, is a variant (kind .variant, ScannedWord.variant), not a
  // CMUdict noun / verb pair.
  let selfVar = sc4.scan("self-taught", meter: Meter(.trochaic, feet: 1))
  check(selfVar.words[0].marks == "/x" && selfVar.words[0].variant != nil && selfVar.deviationDetails.contains { $0.kind == .variant }
        && !variantNoted(selfVar), "F2: self-taught as /x against the rule is reported as a variant (\(selfVar.deviations))")

  // [F3] A word built by inflection gets the syncopes its dictionary form would (lab'ring, wand'rest).
  let lab = sc4.scan("Where health and plenty cheered the labouring swain,", meter: i5)
  check(lab.scan == "x / x /x / x /x /" && lab.words[6].marks == "/x" && lab.words[6].isBuilt,
        "F3: labouring (labour + -ing) as lab'ring, no anapestic substitution (Goldsmith) (\(lab.scan))")
  let wand = sc4.scan("Where wanderest thou so late beneath the moon?", meter: i5)
  check(wand.words[1].marks == "/x", "F3: wanderest (wander + -est) as wand'rest (\(wand.scan))")

  // [F4] A diaeresis sounds its vowel: a syllable CMUdict's reading lacks is added.
  let thais = sc4.scan("The lovely Thaïs by his side", meter: Meter(.iambic, feet: 4))
  check(thais.scan == "x /x /x / x /" && thais.words[2].marks == "/x" && thais.words[2].built?.contains("diaeresis") == true,
        "F4: Thaïs is 2 syllables (Dryden) (\(thais.scan))")
  check(sc4.plainBeats("aërial").syllables.count == 4 && sc4.plainBeats("Eloïse").syllables.count == 3,
        "F4: aërial 4 syllables, Eloïse 3")

  // [F5] There after a form of be is existential only where the be-form opens the clause (is there, was there).
  for (phrase, i) in [("I was there", 2), ("My heart is there", 3), ("thou art there", 2)] {
    let r = sc4.plainBeats(phrase)
    check(!r.words[i].functionWord && r.words[i].marks == "/", "F5: locative there is content: \(phrase) (\(r.scan))")
  }
  let isThere = sc4.plainBeats("Is there a man")
  check(isThere.words[1].functionWord && isThere.words[1].marks == "x", "F5: existential there in a question stays a function word (\(isThere.scan))")

  // [F6] Why is a content adverb, like how.
  let why = sc4.scan("Why did I laugh to-night? No voice will tell:", meter: i5)
  check(why.scan == "/ x x / x/ x / x /", "F6: Why keeps its stress at the line's edge; did is not promoted (Keats) (\(why.scan))")
  let whyP = sc4.plainBeats("Why do you weep"), howP = sc4.plainBeats("How do you weep")
  check(!whyP.words[0].functionWord && whyP.scan == howP.scan, "F6: why scans like how (\(whyP.scan) | \(howP.scan))")

  // [F7] A ternary reading exactly the inversion margin better than an inverted iambic one is still within it.
  let eng = sc4.detect("England hath need of thee: she is a fen")
  check(eng.unclear, "F7: England hath need of thee… is unclear, not dactylic (Wordsworth) (\(eng.label), margin \(eng.margin))")

  // [F8] A mid-line inversion after a stressed beat that an anapestic reading takes as / x x: unclear within
  // midInversionMargin (Sonnet 85.2, a development line read as anapestic before).
  check(sc4.detect("While comments of your praise richly compil’d,").unclear,
        "F8: a mid-line inversion close to an anapestic reading is unclear")

  // [F9] & is built (the sign read as the word).
  let ampB = sc4.plainBeats("Gave thee life & bid thee feed.")
  check(ampB.words[3].isBuilt && ampB.builtWords.contains { $0.hasPrefix("& = and") }, "F9: & is marked built (\(ampB.builtWords))")

  // [F11] A focus line with leading or trailing white space is still the window's one line.
  for focus in ["Red as a rose is she; ", "  Red as a rose is she;"] {
    check(sc4.detect(window: [focus], focus: focus).unclear, "F11: a one-line window with spaces is decided like the line: '\(focus)'")
  }
  check(sc4.detect(window: ["Look there! "], focus: "Look there! ").label == "unclear", "F11: a short phrase with a trailing space is unclear, not none")

  // [F12] An ordinal in figures is the ordinal word, built; one with no word is unknown, not its letters.
  let fourth = sc4.scan("We met upon the 4th of May", meter: Meter(.iambic, feet: 4))
  check(fourth.scan == "x / x/ x / x /" && fourth.words[4].text == "4th" && fourth.words[4].built?.contains("fourth") == true,
        "F12: 4th is fourth, built (\(fourth.scan))")
  let ord = sc4.plainBeats("the 1st and the 101st")
  check(ord.words[1].marks == "/" && ord.words[1].isBuilt && ord.words[4].unknown && ord.unknownWords == ["101st"],
        "F12: 1st is first; 101st is unknown, not st (\(ord.scan))")

  // [F13] A variant reading is marked as one on the word and in the deviation's kind, even with an -ed sounded.
  let incr = sc4.scan("Increasèd sorrow", meter: Meter(.trochaic, feet: 2))
  check(incr.words[0].variant?.contains("IH1 N K R IY2 S T") == true
        && incr.deviationDetails.contains { $0.kind == .variant && $0.text.hasPrefix("variant: increased") },
        "F13: increasèd read with CMUdict's variant: ScannedWord.variant set, deviation kind .variant (\(incr.deviationDetails.map { "\($0.kind)" }))")

  // [F14] The poet's accent is its own flag; lexical stress and class stay CMUdict's and the word class's.
  let margA = sc3.plainBeats("Márgarét, áre you")
  check(margA.syllables[2].accent && margA.syllables[2].mark == "/" && margA.syllables[2].lexicalStress == .unstressed
        && margA.syllables[3].accent && margA.syllables[3].lexicalStress == nil && margA.syllables[3].kind == .weakMonosyllable
        && !margA.syllables[1].accent,
        "F14: -gét and áre carry the accent flag; -gét is lexically unstressed, áre a function-word monosyllable")

  // [F15] A line of only I is words, not a Roman-numeral heading.
  check(sc4.words("I!") == ["I"] && sc4.plainBeats("I, I, I.").words.count == 3 && sc4.words("IV.").isEmpty,
        "F15: I alone is a word; IV. is still a heading")

  // [F16] 'Twere and 'twould are built (it were, it would), not unknown.
  let twere = sc4.scan("’Twere better far to die", meter: Meter(.iambic, feet: 3))
  let twould = sc4.scan("’Twould break my heart in two", meter: Meter(.iambic, feet: 3))
  check(!twere.flagged && twere.scan == "x /x / x /" && twere.words[0].isBuilt && !twould.flagged && twould.scan == "x / x / x /",
        "F16: 'twere and 'twould scan (\(twere.scan) | \(twould.scan))")

  // research/25 word fixes (1–8) and the beat-view passage call (9). Lines: made-up phrases and development lines
  // (Pope's Rape of the Lock, Scott's Marmion, Kingsley's Andromeda), never research/23's test lines except b03 + b04,
  // which research/25 names as fix 8's test. Each message quotes the cause the fix answers. Entries copied from
  // cmudict.dict.
  let fixture5 = """
  's EH1 S; aisle AY1 L; aisle(2) AY1 AH0 L; basalt B AH0 S AO1 L T; beam B IY1 M; bell B EH1 L
  ben B EH1 N; beside B IH0 S AY1 D; beside(2) B IY2 S AY1 D; birds B ER1 D Z; care K EH1 R; cleft K L EH1 F T
  could K UH1 D; crag K R AE1 G; cranny K R AE1 N IY0; doth D AO1 TH; down D AW1 N; even IY1 V IH0 N
  fair F EH1 R; faith F EY1 TH; fallen F AA1 L AH0 N; fell F EH1 L; friend F R EH1 N D; game G EY1 M
  grey G R EY1; homage AA1 M AH0 JH; homage(2) HH AA1 M AH0 JH; kings K IH1 NG Z; ling L IH1 NG; looks L UH1 K S
  manna M AE1 N AH0; marmion M AA1 R M IY0 AH0 N; merry M EH1 R IY0; mountains M AW1 N T AH0 N Z; nevis N EH1 V IH0 S
  one W AH1 N; overthrew OW2 V ER0 TH R UW1; pam P AE1 M; path P AE1 TH; pillars P IH1 L ER0 Z; queens K W IY1 N Z
  rather R AE1 DH ER0; rather(2) R AH1 DH ER0; rise R AY1 Z; roaring R AO1 R IH0 NG; roses R OW1 Z IH0 Z
  safely S EY1 F L IY0; sate S EY1 T; saw S AO1; settle S EH1 T AH0 L; sil S IH1 L; since S IH1 N S
  somber S AA1 M B ER0; south S AW1 TH; spake S P EY1 K; swore S W AO1 R; there's DH EH1 R Z; they'd DH EY1 D
  till T IH1 L; toil T OY1 L; toiled T OY1 L D; trod T R AA1 D; trust T R AH1 S T; valor V AE1 L ER0; van V AE1 N
  wear W EH1 R; white W AY1 T; white(2) HH W AY1 T; wrath R AE1 TH; home HH OW1 M; light L AY1 T; part P AA1 R T
  ride R AY1 D; wife W AY1 F; usher AH1 SH ER0; wealthy W EH1 L TH IY0
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc5 = MeterScanner(dictionary: try PronouncingDictionary(dictText: [fixture, fixture2, fixture3, fixture4, fixture5].joined(separator: "\n")))
  let iam3 = Meter(.iambic, feet: 3), iam4 = Meter(.iambic, feet: 4), iam5 = Meter(.iambic, feet: 5)

  // [Fix 1] Auxiliary have / do by rule, not only by the tagger reading the next word as a verb. Cause: research/23's
  // q010 have toil'd, q015 doth know, q021 did ride, q087 doth safely trust scored right only because the auxiliary was
  // demoted as a content word ("demoted: have").
  for (phrase, i, why) in [("And I have trod the path", 2, "an irregular participle (trod)"),
                           ("Since I have toil'd so long", 2, "a -'d participle (toil'd)"),
                           ("He doth safely trust his friend", 1, "an adverb skipped (doth safely trust)"),
                           ("And did ride away", 1, "a bare verb the tagger may read as a noun (did ride)"),
                           ("The leaves have fáir fállen", 2, "an adjective skipped; accented fáir fállen are tagged with their accents folded")] {
    let r = sc5.plainBeats(phrase)
    check(r.words[i].functionWord && r.words[i].marks == "x",
          "fix 1: \(r.words[i].text) is an auxiliary before \(why) (\(phrase): \(r.scan))")
  }
  let toil3 = sc5.scan("Since I have toil'd so long", meter: iam3)
  check(!toil3.deviations.contains("demoted: have"),
        "fix 1: have toil'd is not 'demoted: have' (the cause: an auxiliary scored as a demoted content word) (\(toil3.deviations))")
  for (phrase, i) in [("I have a care", 1), ("They did homage to the king", 1)] {
    let r = sc5.plainBeats(phrase)
    check(!r.words[i].functionWord, "fix 1: main-verb \(r.words[i].text) stays a content word (\(phrase): \(r.scan))")
  }

  // [Fix 2] One and where by use, not by a hard-coded list. Cause: the lists made one a content word everywhere (One
  // could see he was wise, q053) and where a function word everywhere (Where are the songs of Spring?, n01).
  let oneG = sc5.plainBeats("One could hear the bell")
  check(oneG.words[0].functionWord && oneG.words[0].marks == "x", "fix 2: generic One (One could …) is a pronoun, a function word (\(oneG.scan))")
  let oneN = sc5.plainBeats("They fell one by one"), oneD = sc5.plainBeats("the one I love")
  check(!oneN.words[2].functionWord && !oneN.words[4].functionWord && !oneD.words[1].functionWord,
        "fix 2: numeral one (one by one) and noun one (the one) stay content words (\(oneN.scan) | \(oneD.scan))")
  for (phrase, i) in [("Where are the roses now?", 0), ("But where are they?", 1)] {
    let r = sc5.plainBeats(phrase)
    check(!r.words[i].functionWord && r.words[i].marks == "/", "fix 2: interrogative where is a content word (\(phrase): \(r.scan))")
  }
  for phrase in ["Where the mountains rise", "Where, in a secret aisle beneath,"] {
    let r = sc5.plainBeats(phrase)
    check(r.words[0].functionWord, "fix 2: relative where stays a function word, even set off by a comma (\(phrase): \(r.scan))")
  }

  // [Fix 3] Particles by rule before the tagger. Cause: the tagger read adverb particles as prepositions (threw its
  // patches down upon me, q106; Then up an' spake, b05; By and by, q086).
  let downUp = sc5.scan("Looks down upon the Wear;", meter: iam3)
  check(downUp.scan == "x / x/ x /" && !downUp.words[1].functionWord,
        "fix 3: down before another preposition (down upon) is an adverb (Marmion) (\(downUp.scan))")
  let upSpake = sc5.plainBeats("Then up and spake the king")
  check(!upSpake.words[1].functionWord && upSpake.words[1].marks == "/", "fix 3: up opening its clause before and + verb is an adverb (\(upSpake.scan))")
  let byBy = sc5.plainBeats("By and by they come")
  check(!byBy.words[0].functionWord && !byBy.words[2].functionWord, "fix 3: both by of by and by are content words (\(byBy.scan))")
  let inCame = sc5.plainBeats("In came the king")
  check(!inCame.words[0].functionWord, "fix 3: In opening its clause before its verb is an adverb, whatever the tagger says (\(inCame.scan))")
  let oaken = sc5.plainBeats("On oaken settle Marmion sate,")
  check(oaken.words[0].functionWord && oaken.words[1].unknown,
        "fix 3: the tagger's guess for an unknown word (oaken as a verb) doesn't make On an adverb (Marmion) (\(oaken.scan))")

  // [Fix 4] Spaced contractions joined. Cause: Dickinson's 'T is / there 's / They 'd: 'T and 'd came out unknown, and
  // 's became a syllable of its own that could take a beat (d07, d04).
  let tis = sc5.plainBeats("'T is the season")
  check(tis.scan == "- x x /x" && tis.words[0].clitic && tis.words[0].joinedWith == 1 && tis.words[1].joinedWith == 0
        && tis.syllables(ofWord: 0).isEmpty && tis.syllables.count == 4 && !tis.flagged
        && tis.builtWords == ["'T is = 'tis ('t printed apart, joined)"],
        "fix 4: 'T is = 'tis; 'T has no syllable of its own and is shown - (\(tis.scan), \(tis.builtWords))")
  let theres = sc5.plainBeats("And there 's a light"), theyd = sc5.plainBeats("They 'd go")
  check(theres.scan == "x x - x /" && theres.words[2].clitic && theres.builtWords.count == 1 && theyd.scan == "x - /" && !theyd.flagged,
        "fix 4: there 's and They 'd are joined; 's and 'd get - and never a syllable (\(theres.scan) | \(theyd.scan))")

  // [Fix 5] Builder gaps, marked built. Cause: sombre (q081) and whitebeam / straightway (h06, d06) were unknown though
  // CMUdict has somber, white, beam, straight, way. A split must not invent a reading for a name (Mannahatta).
  for (word, built, marks) in [("sombre", "sombre = somber (British -re as -er)", "/x"),
                               ("valour", "valour = valor (British -our as -or)", "/x"),
                               ("whitebeam", "whitebeam = white + beam (closed compound)", "/x")] {
    let r = sc5.plainBeats(word)
    check(r.words[0].built == built && r.words[0].marks == marks, "fix 5: \(built), \(marks) (got \(r.words[0].built ?? "nil"), \(r.scan))")
  }
  let forswore = sc5.plainBeats("his faith forswore")
  check(forswore.words[2].built == "forswore = for + swore (closed compound)" && forswore.words[2].marks == "x/",
        "fix 5: forswore = for + swore, the verb prefix for- unstressed (\(forswore.scan))")
  for (phrase, i, why) in [("A song of Mannahatta", 3, "a capitalised word inside the line is a name"),
                           ("Bennevis grey", 0, "NLTagger knows ben only as the name Ben"),
                           ("In wrath, for loss of silvan game,", 5, "sil is no word (a three-letter part with no lemma)"),
                           ("darkling", 0, "-ling is a suffix, not the word ling")] {
    let r = sc5.plainBeats(phrase)
    check(r.words[i].unknown && r.words[i].built == nil, "fix 5: \(r.words[i].text) is not split: \(why) (\(r.scan))")
  }

  // [Fix 6] A merged or elided polysyllable keeps its primary stress. Cause: h01 under iambic 5 merged Crying to one
  // syllable and demoted it ("demoted: Crying"), against rule 2.
  let flyingM = sc5.scan("Flying Fár from hóme, the birds go south again.", meter: iam5)
  check(flyingM.scan == "/ / x / x / x / x/" && flyingM.words[0].marks == "/" && !flyingM.deviations.contains("demoted: Flying")
        && flyingM.deviations.contains { $0.contains("-ing merged") },
        "fix 6: Flying merged to one syllable keeps its stress, never demoted (\(flyingM.scan); \(flyingM.deviations))")
  let evn = sc5.scan("Ev'n mighty Pam, that Kings and Queens o'erthrew", meter: iam5)
  check(evn.words[0].marks == "/" && !evn.deviations.contains("demoted: Ev'n"),
        "fix 6: elided Ev'n (even less one syllable) keeps its stress (Pope) (\(evn.scan))")

  // [Fix 7] A written tie-break between alignments of equal cost: fewer function words on a beat, then fewer stressed
  // syllables off the beat, then the first found. Cause: in q086 two hexameter alignments cost the same and the code
  // took the unnatural one, with they promoted. This Kingsley line keeps the before basalt off the beat; it scans the
  // same without the tie-break (the code review found that), so the check that the tie-break decides is review fix 7.
  let roar = sc5.scan("Roaring in cranny and crag, till the pillars and clefts of the basalt", meter: Meter(.dactylic, feet: 6))
  check(roar.scan == "/x x /x x / x x /x x / x x x/" && !roar.deviations.contains("promoted: the"),
        "fix 7: the before basalt stays off the beat (Kingsley) (\(roar.scan))")

  // [Fix 8] Common metre by stanza position. Cause: given common metre, every line could take 4 or 3 feet, so a line
  // opening with an anapest got a phantom fourth beat (b04 And a wealthy wife was she, with And on a beat).
  let ballad = ["There lived a man beside the sea,", "And a merry man was he;", "", "And a merry man was he;"]
  let cm = sc5.scanPassage(ballad, choice: .commonMetre)
  check(cm.count == 4 && cm[0].scan == "x / x / x/ x /" && cm[0].meter?.feet == [4] && cm[1].scan == "x x /x / x /"
        && cm[1].meter?.feet == [3] && cm[1].syllables[0].beat == false,
        "fix 8: common metre: line 1 of the stanza iambic 4, line 2 iambic 3; And stays off the beat (\(cm.map(\.scan)))")
  check(cm[2].stanzaBreak && cm[2].words.isEmpty && cm[2].syllables.isEmpty && cm[3].stanza == 1 && cm[3].lineInStanza == 1
        && cm[3].meter?.feet == [4] && cm[1].stanza == 0 && cm[1].lineInStanza == 2,
        "fix 8: a blank line ends the stanza; the next line is line 1 again, iambic 4")
  // research/25's own fix-8 test (bar f): b03 + b04 as one stanza in common metre.
  let usher = sc5.scanPassage(["There lived a wife at Usher's Well,", "And a wealthy wife was she;"], choice: .commonMetre)
  check(usher.map(\.scan) == ["x / x / x /x /", "x x /x / x /"],
        "fix 8: b03 + b04 as one stanza in common metre give x / x / x /x / and x x /x / x / (4-or-3 on every line gave b04 a phantom fourth beat, And on a beat) (\(usher.map(\.scan)))")
  check(Meter.parse("common metre")?.feet == [4, 3],
        "fix 8: a single line given as common metre, with no stanza around it, keeps 4 or 3 feet")

  // [Fix 9] The beat-view call: one call per passage, never detection; words, syllables and marks, beats, built and
  // unknown words, deviations in plain words. Cause: the app needs one call it can rely on (research/25 fix 9).
  func requireSendable<T: Sendable>(_: T.Type) {}
  requireSendable(BeatChoice.self); requireSendable(LineScan.self); requireSendable(Deviation.self)
  let passage = ["Where are the roses now?", "", "'T is the season", "A song of Mannahatta", "whitebeam and sombre",
                 "Flying Fár from hóme, the birds go south again.", "And rather part of us than ours;"]
  let viaMeter = sc5.scanPassage(passage, choice: .meter(iam4))
  let viaPlain = sc5.scanPassage(passage, choice: .plain)
  check(viaMeter.count == passage.count && viaPlain.count == passage.count, "fix 9: one result per line given")
  check(zip(passage, viaMeter).allSatisfy { line, r in line.isEmpty ? r.stanzaBreak : r.scan == sc5.scan(line, meter: iam4).scan },
        "fix 9: .meter scans each line as scan(_:meter:) does (no detection)")
  check(zip(passage, viaPlain).allSatisfy { line, r in line.isEmpty ? r.stanzaBreak : (r.scan == sc5.plainBeats(line).scan && r.meter == nil
          && r.syllables.allSatisfy { $0.beat == nil }) }, "fix 9: .plain is plain stress for every line: no meter, no beats")
  check(viaMeter.filter { !$0.stanzaBreak }.allSatisfy { r in r.syllables.allSatisfy { $0.beat != nil } },
        "fix 9: with a meter, every syllable is on or off the beat")
  let us = viaMeter[6]
  check(us.plainDeviations.contains("us takes a beat between two light syllables."),
        "fix 9: plain words: 'us takes a beat between two light syllables', not 'promoted: us' (\(us.plainDeviations))")
  let jargon = ["foot", "feet", "promot", "demot", "anapest", "iamb", "dactyl", "trochee", "catalect", "feminine",
                "anacrusis", "elision", "syncope", "synaloepha", "diaeresis", "CMUdict", "inversion", "variant", "substitution"]
  let allPlain = (viaMeter + viaPlain + sc5.scanPassage(passage, choice: .meter(Meter(.trochaic, feet: 3)))).flatMap(\.plainDeviations)
  let withJargon = allPlain.filter { p in jargon.contains { p.lowercased().contains($0.lowercased()) } }
  check(!allPlain.isEmpty && withJargon.isEmpty, "fix 9: no deviation's plain wording uses a term to look up (\(withJargon))")
  check(viaMeter.allSatisfy { r in r.deviationDetails.allSatisfy { d in d.syllables.allSatisfy { $0 < r.syllables.count } } }
        && us.plainDeviations(atSyllable: us.syllables(ofWord: 4)[0]).contains("us takes a beat between two light syllables."),
        "fix 9: each deviation is tied to its syllables")
  let mann = viaMeter[3], twoBuilt = viaMeter[4]
  check(mann.flagged && mann.words[3].unknown && mann.syllables(ofWord: 3).allSatisfy { mann.syllables[$0].mark == "?" }
        && twoBuilt.builtWords == ["whitebeam = white + beam (closed compound)", "sombre = somber (British -re as -er)"],
        "fix 9: unknown words flagged with ? marks; built words with their parts (\(twoBuilt.builtWords))")
  // Every syllable's mark has a place over its own word, in order (the view puts marks over syllables).
  check(viaMeter.allSatisfy { r in
    r.syllables.indices.allSatisfy { i in
      let c = r.characterRange(ofSyllable: i), w = r.words[r.syllables[i].word].range
      return c.lowerBound >= w.lowerBound && c.upperBound <= w.upperBound && !c.isEmpty
        && (i == 0 || c.lowerBound >= r.characterRange(ofSyllable: i - 1).lowerBound)
    }
  }, "fix 9: each syllable's character range lies in its word, in line order")
  let roses = viaMeter[0]
  check(roses.characterRange(ofSyllable: roses.syllables(ofWord: 3)[1]).lowerBound > roses.words[3].range.lowerBound,
        "fix 9: a two-syllable word's second mark sits after its first (roses)")

  // research/25, fixes after the code review (before the freeze). Lines: the reviewer's, from public-domain works not
  // in any scored set (Wordsworth, Gray, Goldsmith, Scott, Whitman, Shelley), and made-up phrases. Each message names
  // the cause. Entries copied from cmudict.dict.
  let fixture6 = """
  sly S L AY1; set S EH1 T; tee T IY1; brig B R IH1 G; ands AE1 N D Z; ban B AE1 N; inter IH2 N T ER1
  fused F Y UW1 Z D; has HH AE1 Z; has(2) HH AH0 Z; soared S AO1 R D; shadow SH AE1 D OW2; town T AW1 N
  par P AA1 R; took T UH1 K; feast F IY1 S T; maid M EY1 D; reply R IH0 P L AY1; reply(2) R IY0 P L AY1
  unroll AH2 N R OW1 L; oft AO1 F T; harvest HH AA1 R V AH0 S T; their DH EH1 R; sickle S IH1 K AH0 L
  yield Y IY1 L D; put P UH1 T; clothes K L OW1 DH Z; clothes(2) K L OW1 Z; horse HH AO1 R S; rung R AH1 NG
  bells B EH1 L Z; loud L AW1 D; save S EY1 V; river R IH1 V ER0; runs R AH1 N Z; youth Y UW1 TH
  faded F EY1 D AH0 D; faded(2) F EY1 D IH0 D; robes R OW1 B Z; stay S T EY1; behind B IH0 HH AY1 N D
  haggard HH AE1 G ER0 D; wild W AY1 L D; church CH ER1 CH; rang R AE1 NG; deed D IY1 D; duty D UW1 T IY0
  duty(2) D Y UW1 T IY0; vouch V AW1 CH; safe S EY1 F; arms AA1 R M Z; spread S P R EH1 D; sand S AE1 N D
  worn W AO1 R N; creed K R IY1 D; stand S T AE1 N D; knights N AY1 T S; beetle B IY1 T AH0 L; wheels W IY1 L Z
  wheels(2) HH W IY1 L Z; word W ER1 D; sleep S L IY1 P; caves K EY1 V Z; waters W AO1 T ER0 Z
  hidden HH IH1 D AH0 N; bended B EH1 N D IH0 D; knee N IY1; beg B EH1 G; speed S P IY1 D; only OW1 N L IY0
  win W IH1 N; race R EY1 S; straight S T R EY1 T; way W EY1; words W ER1 D Z; dum D AH1 M; fries F R AY1 Z
  ere EH1 R; thronged TH R AO1 NG D; rest R EH1 S T; farewell F EH2 R W EH1 L
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc6 = MeterScanner(dictionary: try PronouncingDictionary(dictText: [fixture, fixture2, fixture3, fixture4, fixture5, fixture6].joined(separator: "\n")))

  // [Review, fix 5] Closed compounds: a split must not make false parts or give a prefixed verb the compound noun's
  // stress. Cause: the splitter built lambent = lam + bent, settee = set + tee, brigands = brig + ands, Theban = the +
  // ban (a name at the line's start), interfused = inter + fused (stressed /x/), and out- verbs stressed first.
  for (phrase, i, why) in [("the sly settee", 2, "a doubled consonant at the split (set + tee) spells one consonant"),
                           ("the brigands came", 1, "a second part starting with a vowel (brig + ands)"),
                           ("Theban and Trojan", 0, "a capitalised word, even the line's first, may be a name"),
                           ("more deeply interfused,", 2, "inter- is a bound prefix, not a word (inter + fused)"),
                           ("and partook of the feast", 1, "a verb whose first part isn't a particle (par + took)")] {
    let r = sc6.plainBeats(phrase)
    check(r.words[i].unknown && r.words[i].built == nil, "review fix 5: \(r.words[i].text) is not split: \(why) (\(r.scan))")
  }
  let dumfries = sc6.plainBeats("Dumfries is far away"), straightway = sc6.plainBeats("Straightway in such words as follow.")
  check(dumfries.words[0].unknown && straightway.words[0].built == "straightway = straight + way (closed compound)"
        && straightway.words[0].marks == "/x",
        "review fix 5: a capitalised first word is split only if NLTagger knows it as a common word: Straightway (Hiawatha), not the name Dumfries = dum + fries (\(dumfries.scan) | \(straightway.scan))")
  let soared = sc6.plainBeats("He has outsoared the shadow")
  check(soared.words[2].built == "outsoared = out + soared (closed compound)" && soared.words[2].marks == "x/",
        "review fix 5: out- in front of a participle is unstressed, outSOARED, as hyphenated out-WORN (Shelley) (\(soared.scan))")
  let outworks = sc6.plainBeats("the outworks of the town")
  check(outworks.words[1].built == "outworks = out + works (closed compound)" && outworks.words[1].marks == "/x",
        "review fix 5: out- in front of a noun makes a compound noun, OUTworks (\(outworks.scan))")
  let spread = sc6.scan("With arms outspread upon the sand", meter: iam4)
  check(spread.words[2].marks == "x/" && !spread.deviations.contains { $0.contains("against the compound rule") },
        "review fix 5: outspread is outSPREAD by the rule itself, not as a reading against it (\(spread.scan); \(spread.deviations))")
  // The function-word rule must not lose the adverb ere-, unstressed like for- (Evangeline's erelong, three times).
  let erelong = sc6.plainBeats("Thronged erelong was the church with men.")
  check(erelong.words[1].built == "erelong = ere + long (closed compound)" && erelong.words[1].marks == "x/",
        "review fix 5: erelong = ere + long, stressed ereLONG like forSWORE (Longfellow) (\(erelong.scan))")

  // [Review, fix 1] Periphrastic do with a whole phrase before its verb, and a phrase-final verb the tagger misreads.
  // Cause: did / does stayed content words before a noun or prepositional phrase (Then did the little Maid reply) and
  // before a line-final verb tagged as an adjective (did not unroll;), and were scanned or demoted as stressed words.
  let maid = sc6.scan("Then did the little Maid reply,", meter: iam4)
  check(maid.words[1].functionWord && maid.scan == "/ x x /x / x/" && !maid.deviations.contains("demoted: Then"),
        "review fix 1: did the little Maid reply: did is an auxiliary, Then keeps its stress (Wordsworth) (\(maid.scan); \(maid.deviations))")
  let harvest = sc6.scan("Oft did the Harvest to their Sickle yield,", meter: iam5)
  check(harvest.words[1].functionWord && harvest.scan == "/ x x /x / x /x /",
        "review fix 1: did the Harvest to their Sickle yield: did is an auxiliary (Gray) (\(harvest.scan))")
  let unroll = sc6.scan("The man did not unroll;", meter: iam3)
  check(unroll.words[2].functionWord && !unroll.deviations.contains("demoted: did"),
        "review fix 1: did not unroll; with unroll tagged an adjective: did is an auxiliary (\(unroll.scan); \(unroll.deviations))")
  for (phrase, i) in [("He did his duty", 1), ("They did the deed again", 1)] {
    let r = sc6.plainBeats(phrase)
    check(!r.words[i].functionWord, "review fix 1: main-verb did before its object stays a content word (\(phrase): \(r.scan))")
  }

  // [Review, fixes 2 and 3] one, where, save and particles. Causes: not one / only one read as the generic pronoun; the
  // first of Where, where left a function word; save (except) read as the verb at a line start; a participle used as an
  // adjective after a fronted preposition (In faded robes) read as its verb; put on his clothes left to the tagger,
  // which gave the line a phantom beat on When.
  let notOne = sc6.scan("Not one would stay behind", meter: iam3)
  check(!notOne.words[1].functionWord && notOne.scan == "x / x / x/",
        "review fix 2: not one would: the emphatic numeral, a content word (\(notOne.scan))")
  check(!sc6.plainBeats("Only one can win the race").words[1].functionWord, "review fix 2: only one can: the numeral")
  let whereWhere = sc6.scan("Where, where was the king then!", meter: iam3)
  check(!whereWhere.words[0].functionWord && !whereWhere.words[1].functionWord && whereWhere.words[0].marks == "/",
        "review fix 2: Where, where …: both are the interrogative, content words (\(whereWhere.scan))")
  let saveWhere = sc6.scan("Save where the river runs", meter: iam3)
  check(saveWhere.words[0].functionWord && saveWhere.scan.hasPrefix("x /"),
        "review fix 2: save before where means except, a function word (Gray) (\(saveWhere.scan))")
  for phrase in ["In faded robes she walked", "On bended knee I beg", "In hidden caves the waters sleep"] {
    let r = sc6.scan(phrase, meter: phrase.count > 26 ? iam4 : iam3)
    check(r.words[0].functionWord && !r.deviations.contains { $0.hasPrefix("demoted:") },
          "review fix 3: a fronted preposition before an adjective participle stays a preposition (\(phrase): \(r.scan))")
  }
  let clothes = sc6.scan("When he put on his clothes.", meter: iam3)
  check(!clothes.words[3].functionWord && clothes.scan == "x / x / x /",
        "review fix 3: put on his clothes: on is the particle, and When gets no phantom beat (Goldsmith) (\(clothes.scan))")
  let sat = sc6.plainBeats("He sat on his horse")
  check(sat.words[2].functionWord, "review fix 3: sat on his horse: on stays a preposition (\(sat.scan))")
  let rungOut = sc6.scan("The bells were rung out, loud and long", meter: iam4)
  check(!rungOut.words[4].functionWord && !rungOut.deviations.contains("promoted: out"),
        "review fix 3: a particle ending its phrase (rung out,) is an adverb (\(rungOut.scan); \(rungOut.deviations))")
  // Figures aren't a word, but the comma after them doesn't end the phrase of the word before (Scott's editor).
  let figures = sc6.plainBeats("When, in 1804, he came")
  check(figures.words[1].text == "in" && figures.words[1].functionWord && figures.words[1].marks == "x"
        && ScanText.tokenize("When, in 1804, he came").map(\.breakAfter) == [true, false, false, false],
        "review fix 3: in before a number in figures keeps its object: a preposition, not a phrase-final adverb (\(figures.scan))")

  // [Review, fix 4] Spaced contractions. Causes: a clitic typed with a smart quote (‘T is, look ‘d) was taken for an
  // opening quotation mark and became a syllable; after a sibilant (church 's) the joined word's extra syllable was
  // drawn over the host; a reading note on 'T were told the writer that were was shortened.
  let curlyT = sc6.plainBeats("\u{2018}T is the season"), curlyD = sc6.scan("His eye look \u{2018}d haggard wild:", meter: iam3)
  check(curlyT.scan == "- x x /x" && curlyT.words[0].clitic && curlyD.words[3].clitic && curlyD.scan == "x / x - /x /",
        "review fix 4: ‘T and ‘d typed with U+2018 are clitics, not quotation marks (\(curlyT.scan) | \(curlyD.scan))")
  let church = sc6.scan("The church 's bell rang out", meter: iam3)
  check(church.scan == "x / x / x /" && church.words[2].marks == "x" && !church.words[2].clitic
        && church.words[2].joinedWith == 1 && church.syllables(ofWord: 1).count == 1
        && church.builtWords == ["church 's = church's ('s printed apart, its own syllable)"],
        "review fix 4: church 's: the extra syllable of church's is the clitic's own, x (\(church.scan); \(church.builtWords))")
  let tWere = sc6.scanPassage(["'T were long to tell"], choice: .meter(iam3))[0]
  check(tWere.plainDeviations.contains("'T were is said shorter, in 1 syllable.")
        && !tWere.plainDeviations.contains("were is said shorter, in 1 syllable."),
        "review fix 4: the elision note names the pair, 'T were, not the host (\(tWere.plainDeviations))")

  // [Review, fix 7] The tie-break decides a real tie. Cause: the Kingsley line above scans the same without it, so
  // nothing tested it. In this made-up line, given dactylic 4, two alignments cost the same: a trochee in foot 3 with
  // long on its beat, or a final trochee with long demoted and farewell stressed on both syllables. Neither puts a
  // function word on a beat; the second takes a stressed syllable off the beat, so the tie-break keeps the first.
  // Without the tie-break the scanner kept the second (checked against a build with keepOld always true).
  let tie = sc6.scan("Here we may rest, and then a long farewell.", meter: Meter(.dactylic, feet: 4))
  check(tie.scan == "/ x x / x / x / x/" && !tie.deviations.contains("demoted: long")
        && tie.deviations.contains("trochee at foot 3"),
        "review fix 7: of two equal-cost alignments, the one with fewer stressed syllables off the beat: a LONG fareWELL, not long demoted (\(tie.scan); \(tie.deviations))")

  // [Review, fix 9] Passage call: plain stress for our; singular beat; a line with no fit; \r\n line ends.
  let ourPlain = sc6.scanPassage(["In our youth"], choice: .plain)[0]
  check(ourPlain.words[1].marks == "x", "review fix 9: plain stress shows the function word our as x, not /x (\(ourPlain.scan))")
  let oneBeat = sc6.scanPassage(["O"], choice: .commonMetre)[0]
  check(oneBeat.plainDeviations.contains("This line has 1 beat, not the 4 the meter asks for."),
        "review fix 9: one beat is 'beat', not 'beats' (\(oneBeat.plainDeviations))")
  let noFit = sc6.scanPassage([Array(repeating: "the merry man beside the sea", count: 6).joined(separator: " ")],
                                choice: .meter(iam5))[0]
  check(noFit.meter == nil && noFit.syllables.allSatisfy { $0.beat == nil }
        && noFit.plainDeviations.contains("The line doesn't fit this meter, so its natural stresses are shown instead."),
        "review fix 9: a line too long for any foot count has meter nil and no beats, as documented (\(noFit.syllables.count) syllables)")
  let crlf = ScanText.lines("There lived a man beside the sea,\r\nAnd a merry man was he;\r\n\r\nAnd a merry man was he;\r\n")
  let crlfScan = sc6.scanPassage(crlf, choice: .commonMetre)
  check(crlf.count == 4 && crlfScan.map { $0.lineInStanza ?? 0 } == [1, 2, 0, 1] && crlfScan[1].scan == "x x /x / x /",
        "review fix 9: \\r\\n ends a line once; no stanza break after every line (\(crlf.count) lines, \(crlfScan.map(\.scan)))")

  // [research/25a] Plain wording only: three gaps research/25's verifier found in the notes under a line. Each line
  // must keep the scan it had before the change (checked here; research/25's scorer checks every set). Lines: the
  // verifier's examples (research/25, Verification), one development line (s018-05), and made-up lines.
  let fixture7 = """
  a AH0; a(2) EY1; all AO1 L; and AH0 N D; and(2) AE1 N D; as AE1 Z; as(2) EH1 Z; auburn AA1 B ER0 N
  blooms B L UW1 M Z; boat B OW1 T; call K AO1 L; cheered CH IH1 R D; coffins K AO1 F IH0 N Z; dark D AA1 R K
  delayed D IH0 L EY1 D; down D AW1 N; eye AY1; for F AO1 R; for(2) F ER0; for(3) F R ER0; hangs HH AE1 NG Z
  has HH AE1 Z; has(2) HH AH0 Z; health HH EH1 L TH; heaven HH EH1 V AH0 N; hill HH IH1 L; hot HH AA1 T; how HH AW1
  is IH1 Z; is(2) IH0 Z; it IH1 T; it(2) IH0 T; labour L EY1 B ER0; lay L EY1; lingering L IH1 NG G ER0 IH0 NG
  lingering(2) L IH1 NG G R IH0 NG; long L AO1 NG; loud L AW1 D; loved L AH1 V D; lovely L AH1 V L IY0; me M IY1
  missed M IH1 S T; much M AH1 CH; night N AY1 T; of AH1 V; our AW1 ER0; our(2) AW1 R; our(3) AA1 R; over OW1 V ER0
  parting P AA1 R T IH0 NG; plain P L EY1 N; plenty P L EH1 N T IY0; plenty(2) P L EH1 N IY0; river R IH1 V ER0
  road R OW1 D; sea S IY1; shines SH AY1 N Z; shook SH UH1 K; sings S IH1 NG Z; sometime S AH1 M T AY2 M
  still S T IH1 L; summer S AH1 M ER0; sung S AH1 NG; swain S W EY1 N; sweet S W IY1 T; that DH AE1 T
  that(2) DH AH0 T; the DH AH0; the(2) DH AH1; the(3) DH IY0; three TH R IY1; thrush TH R AH1 SH; to T UW1
  to(2) T IH0; to(3) T AH0; too T UW1; village V IH1 L AH0 JH; village(2) V IH1 L IH0 JH
  wanderer W AA1 N D ER0 ER0; was W AA1 Z; was(2) W AH0 Z; we W IY1; where W EH1 R; where(2) HH W EH1 R
  woman W UH1 M AH0 N; years Y IH1 R Z; years(2) Y ER0 Z; you Y UW1
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc7 = MeterScanner(dictionary: try PronouncingDictionary(dictText: fixture7))
  func passageLine(_ line: String, _ m: Meter) -> LineScan { sc7.scanPassage([line], choice: .meter(m))[0] }
  let r25a = [
    passageLine("Hangs a Thrush that sings loud, it has sung for three years:", Meter(.anapestic, feet: 4)),
    passageLine("Woman much missed, how you call to me, call to me,", Meter(.dactylic, feet: 4)),
    passageLine("Over the hill, down to the sea", Meter(.dactylic, feet: 3)),
    passageLine("Sometime too hot the eye of heaven shines,", iam5),
    passageLine("Sweet Auburn! loveliest village of the plain,", iam5),
    passageLine("Where health and plenty cheer'd the labouring swain,", iam5),
    passageLine("The wanderer's road is long", iam3),
    passageLine("And parting summer's lingering blooms delay'd:", iam5),
    passageLine("Shook all our coffins as we lay,", iam4),
    passageLine("We lov'd the river, cheer'd the boat", iam4),
    passageLine("The night was dark, and heav'n was still", iam4),
  ]
  let r25aScans = ["/ x / x x / x x / x x /", "/x x / / x / x x / x x", "/x x / / x x /", "// x / x / x /x /",
                   "x /x /x /x / x /", "x / x /x / x /x /", "x /x / x /", "x /x /x /x / x/", "x / x /x / x /",
                   "x / x /x / x /", "x / x / x / x /"]
  check(r25a.map(\.scan) == r25aScans, "25a: every line keeps the scan it had before the wording change (\(r25a.map(\.scan)))")
  // Item 1. A stressed syllable off the beat got no note when its beat was stressed too (Hangs, how). Now it does, tied
  // to the stressed syllables; a beat that is light keeps its own note (sea).
  let hangs = r25a[0], woman = r25a[1], down = r25a[2], sometime = r25a[3]
  check(hangs.plainDeviations.contains("Hangs is stressed but isn't on a beat; beat 1, Thrush, is stressed too.")
        && hangs.plainDeviations(atSyllable: 0).contains("Hangs is stressed but isn't on a beat; beat 1, Thrush, is stressed too.")
        && hangs.deviationDetails.contains { $0.kind == .offBeatStress && $0.syllables == [0, 2] },
        "25a item 1: Hangs (anapestic) gets a note that it is stressed off the beat beside a stressed beat (\(hangs.plainDeviations))")
  check(woman.plainDeviations.contains("how is stressed but isn't on a beat; beat 2, missed, is stressed too."),
        "25a item 1: how (dactylic) gets the same note (\(woman.plainDeviations))")
  check(down.plainDeviations.contains("down is stressed but isn't on a beat; beat 2, hill, is stressed too.")
        && down.plainDeviations.contains("sea is stressed but falls between beats, beside beat 3, which is light."),
        "25a item 1: made-up line: down gets the new note; sea, beside a light beat, keeps the old one (\(down.plainDeviations))")
  check(sometime.plainDeviations.contains("Sometime is stressed on two syllables, but only one of them is on a beat (beat 1).")
        && sometime.deviations.contains("stress off the beat at foot 1, beside a stressed beat"),
        "25a item 1: a word stressed on two syllables, one off the beat (iambic, s018-05) (\(sometime.plainDeviations))")
  // Item 2. A built word read shorter lost its said length (loveliest = lovely + -est, said in 2).
  let auburn = r25a[4], health = r25a[5], wanderer = r25a[6]
  check(auburn.plainDeviations.contains("loveliest is said shorter, in 2 syllables.")
        && auburn.plainDeviations.contains("loveliest isn't in the dictionary as spelled, so it is read as lovely + -est."),
        "25a item 2: loveliest: its parts and its length, 2 syllables (\(auburn.plainDeviations))")
  check(health.plainDeviations.contains("labouring is said shorter, in 2 syllables."),
        "25a item 2: labouring is said in 2 syllables (\(health.plainDeviations))")
  check(wanderer.plainDeviations.contains("wanderer's is said shorter, in 2 syllables."),
        "25a item 2: made-up line: wanderer's (wanderer + 's) is said in 2 syllables (\(wanderer.plainDeviations))")
  // Item 3. "Said shorter" only below the word's usual length: cheer'd, lov'd (1), delay'd (2), our (1: the dictionary
  // has it so), lingering (2: likewise) are ordinary. heav'n (1, from heaven's 2) is shorter.
  let summer = r25a[7], shook = r25a[8], loved = r25a[9], heav = r25a[10]
  check(health.plainDeviations.contains("cheer'd is said in 1 syllable.")
        && summer.plainDeviations.contains("delay'd is said in 2 syllables.")
        && summer.plainDeviations.contains("lingering is said in 2 syllables.")
        && shook.plainDeviations.contains("our is said in 1 syllable.")
        && loved.plainDeviations.contains("lov'd is said in 1 syllable.") && loved.plainDeviations.contains("cheer'd is said in 1 syllable."),
        "25a item 3: ordinary lengths are said plainly (\(health.plainDeviations + summer.plainDeviations + shook.plainDeviations + loved.plainDeviations))")
  check(!(r25a.flatMap(\.plainDeviations)).contains { $0.contains("shorter") && !["loveliest", "labouring", "wanderer's", "heav'n"].contains(String($0.split(separator: " ")[0])) }
        && heav.plainDeviations.contains("heav'n is said shorter, in 1 syllable."),
        "25a item 3: 'shorter' only for loveliest, labouring, wanderer's and heav'n (\(r25a.flatMap(\.plainDeviations).filter { $0.contains("shorter") }))")
  check(health.deviations.contains("elision: cheer'd = cheered, -ed silent") && shook.deviations.contains("elision: our: 1 syllable (vowel + r merged)"),
        "25a items 2-3: the research labels are unchanged; only the plain wording is new (\(health.deviations); \(shook.deviations))")
  let r25aJargon = r25a.flatMap(\.plainDeviations).filter { p in jargon.contains { p.lowercased().contains($0.lowercased()) } }
  check(r25aJargon.isEmpty, "25a: no term to look up in the new plain wording (\(r25aJargon))")
}

// research/27: sure meter for a passage (MeterScanner.detectPassage / detectAndScanPassage). Development material only
// (research/27 §5: works saved for research/22–25 in marginalia-build/pdtext/zim-verse*, and made-up lines). Needs the
// real CMUdict index; skipped without ExtSSD.
if FileManager.default.fileExists(atPath: realIndex) {
  print("\nSure meter for a passage (research/27)")
  let scR = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: realIndex)))
  let gilpin = ["John Gilpin's spouse said to her dear:", "Though wedded we have been", "These twice ten tedious years, yet we",
                "No holiday have seen."]
  let ulysses = ["It little profits that an idle king,", "By this still hearth, among these barren crags,",
                 "Match’d with an aged wife, I mete and dole", "Unequal laws unto a savage race,",
                 "That hoard, and sleep, and feed, and know not me."]
  let hiawatha = ["Should you ask me, whence these stories?", "Whence these legends and traditions,", "With the odors of the forest",
                  "With the dew and damp of meadows,", "With the curling smoke of wigwams,", "With the rushing of great rivers,"]
  let riders = ["Black Riders came from the sea.", "There was clang and clang of spear and shield,", "And clash and clash of hoof and heel,",
                "Wild shouts and the wave of hair", "In the rush upon the wind:", "Thus the ride of Sin."]
  let snark = ["The crew was complete: it included a Boots—", "A maker of Bonnets and Hoods—",
               "A Barrister, brought to arrange their disputes—", "And a Broker, to value their goods."]
  let locksley = ["’Tis the place, and all around it, as of old, the curlews call,",
                  "Dreary gleams about the moorland flying over Locksley Hall;"]
  let g = scR.detectPassage(gilpin)
  check(g.sure && g.commonMetre && g.label == "common" && g.choice == .commonMetre && g.reason.hasPrefix("common metre"),
        "sure meter: a common-metre stanza (Gilpin) is named common metre (\(g.label): \(g.reason))")
  let u = scR.detectPassage(ulysses)
  check(u.sure && u.family == .iambic && u.beatsPerLine == 5 && u.label == "iambic:5" && u.choice == .meter(Meter(.iambic, feet: 5)),
        "sure meter: blank verse (Ulysses) is named iambic 5 (\(u.label))")
  let h = scR.detectPassage(hiawatha)
  check(h.label == "trochaic:4", "sure meter: Hiawatha's opening is named trochaic 4 (\(h.label): \(h.reason))")
  let r = scR.detectPassage(riders)
  check(!r.sure && r.label == "none" && r.choice == .plain && !r.reason.isEmpty,
        "sure meter: free verse (Crane) is not named; plain stress, with the reason (\(r.reason))")
  let sn = scR.detectPassage(snark)
  check(!sn.sure && sn.reason.contains("take turns between 4 and 3 beats"),
        "sure meter: anapestic lines taking turns between 4 and 3 beats (Snark) aren't named anapestic 4 or common metre (\(sn.label): \(sn.reason))")
  let lk = scR.detectPassage(locksley)
  check(lk.label == "trochaic:8", "sure meter: two long lines that each show the meter alone (Locksley Hall) are named trochaic 8 (\(lk.label))")
  let two = scR.detectPassage(Array(gilpin.prefix(2)))
  check(!two.sure && two.reason.hasPrefix("Two lines are too few"), "sure meter: two short lines are never enough (\(two.reason))")
  let one = scR.detectPassage([ulysses[0]])
  check(!one.sure && one.reason.hasPrefix("Too few lines"), "sure meter: one line is never enough (\(one.reason))")
  let empty = scR.detectPassage(["", "  ", "1804"])
  check(!empty.sure && empty.evidence.lines == 0 && empty.reason == "There are no lines with words to read.",
        "sure meter: no lines with words: not sure, and says so")
  // Made-up lines: a short phrase repeated is no evidence of a meter.
  let madeUp = scR.detectPassage(["the cat", "a dog", "the cat"])
  check(!madeUp.sure, "sure meter: three two-syllable phrases aren't named (\(madeUp.reason))")
  // Common metre counts from each stanza's first line: two stanzas with a blank line between are still common metre.
  let twoStanzas = scR.detectPassage(gilpin + [""] + gilpin)
  check(twoStanzas.label == "common" && twoStanzas.evidence.lines == 8 && twoStanzas.evidence.beatsMatching == 8,
        "sure meter: a blank line starts a new stanza; common metre counts again from its first line (\(twoStanzas.label))")
  // The app's call: detectAndScanPassage gives detectPassage's call and exactly scanPassage's scans with its choice.
  var same = true, sameCall = true
  for p in [gilpin, ulysses, hiawatha, riders, snark, locksley, gilpin + [""] + gilpin, ["", "  "]] {
    let (call, scans) = scR.detectAndScanPassage(p)
    let alone = scR.detectPassage(p)
    let ref = scR.scanPassage(p, choice: call.choice)
    sameCall = sameCall && call.label == alone.label && call.reason == alone.reason
    same = same && scans.count == p.count && zip(scans, ref).allSatisfy { a, b in
      a.scan == b.scan && a.meter == b.meter && a.feet == b.feet && a.cost == b.cost && a.deviations == b.deviations
        && a.stanzaBreak == b.stanzaBreak && a.stanza == b.stanza && a.lineInStanza == b.lineInStanza
        && a.syllables.map(\.beat) == b.syllables.map(\.beat)
    }
  }
  check(sameCall, "sure meter: detectAndScanPassage's call is detectPassage's (label and reason)")
  check(same, "sure meter: detectAndScanPassage's scans are exactly scanPassage's with the call's choice (shared work changes nothing)")
  // research/27 review fixes (development material only).
  // Three lines are never common metre: a 3-line stanza can't be a whole common-metre stanza. Marmion's iambic-4
  // introductions, where one short or misread middle line made 3 lines look like 4, 3, 4 beats.
  var threeCommon: [String] = []
  for p in [["A worthy meed may thus be won;", "Ytene’s oaks-beneath whose shade", "Their theme the merry minstrels made,"],
            ["Speak more the father than the friend:", "Scarce had lamented Forbes paid", "The tribute to his Minstrel’s shade;"],
            Array(gilpin.prefix(3))] {
    let c = scR.detectPassage(p)
    if c.commonMetre || c.label == "common" { threeCommon.append(p[0]) }
  }
  check(threeCommon.isEmpty, "sure meter: a 3-line passage is never named common metre (\(threeCommon))")
  let gilpin3 = scR.detectPassage(Array(gilpin.prefix(3)))
  check(!gilpin3.sure && gilpin3.reason.hasPrefix("Too few lines to be sure of common metre"),
        "sure meter: three lines of a common-metre stanza aren't named, and the reason says common metre needs more lines (\(gilpin3.label): \(gilpin3.reason))")
  // A blank line after every line (one-line stanzas): no 4-and-3 candidate, so the meter is still named, and the
  // reason never claims the lines take turns.
  let hiaDouble = scR.detectPassage(hiawatha.flatMap { [$0, ""] }.dropLast())
  check(hiaDouble.label == "trochaic:4" && !hiaDouble.reason.contains("take turns"),
        "sure meter: Hiawatha with a blank line after every line is still named trochaic 4 (\(hiaDouble.label): \(hiaDouble.reason))")
  let ulyDouble = scR.detectPassage(ulysses.flatMap { [$0, ""] }.dropLast())
  check(ulyDouble.label == "iambic:5" && !ulyDouble.reason.contains("take turns") && !ulyDouble.reason.contains("common metre"),
        "sure meter: Ulysses with a blank line after every line is still named iambic 5 (\(ulyDouble.label): \(ulyDouble.reason))")
  // A common-metre stanza with a blank line after every line can't show its stanzas: never named 4 beats a line.
  let gilpinDouble = scR.detectPassage((gilpin + gilpin).flatMap { [$0, ""] }.dropLast())
  check(!gilpinDouble.sure, "sure meter: a ballad stanza with a blank line after every line isn't named (\(gilpinDouble.label): \(gilpinDouble.reason))")
  // A title above the poem, with a blank line after it, is a heading: left out of the decision and scanned plain.
  let pope = ["What dire offence from am'rous causes springs,", "What mighty contests rise from trivial things,",
              "I sing — This verse to Caryl, Muse! is due:", "This, ev'n Belinda may vouchsafe to view:"]
  let popeTitled = ["Canto I", ""] + pope
  let pt = scR.detectAndScanPassage(popeTitled)
  check(pt.call.label == "iambic:5" && pt.call.headingLines == [0] && pt.scans[0].meter == nil
          && pt.scans[0].syllables.allSatisfy { $0.beat == nil } && pt.scans[2].meter == Meter(.iambic, feet: 5),
        "sure meter: a title line above the poem ('Canto I') is a heading: left out, scanned plain; the poem is still iambic 5 (\(pt.call.label), headings \(pt.call.headingLines))")
  let ut = scR.detectPassage(["Ulysses", ""] + ulysses)
  check(ut.label == "iambic:5" && ut.headingLines == [0], "sure meter: 'Ulysses' above the poem is a heading (\(ut.label): \(ut.reason))")
  // Every stanza must follow the meter: a free-verse or common-metre stanza after blank verse isn't carried along.
  let devDir = "/Volumes/ExtSSD/Claude/marginalia-build/pdtext/zim-verse2/"
  func devVerse(_ file: String, _ n: Int) -> [String]? {
    guard let t = try? String(contentsOfFile: devDir + file, encoding: .utf8) else { return nil }
    let ls = ScanText.lines(t).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    return ls.count >= n ? Array(ls.prefix(n)) : nil
  }
  if let uly20 = devVerse("ulysses.txt", 20), let lock40 = devVerse("locksley-hall.txt", 40) {
    let ur = scR.detectPassage(uly20 + [""] + Array(riders.prefix(5)))
    check(!ur.sure && ur.reason.hasPrefix("Part of the passage, from line 22,"),
          "sure meter: Ulysses then a Black Riders stanza isn't named; the reason points at the free-verse stanza (\(ur.label): \(ur.reason))")
    let ug = scR.detectPassage(Array(uly20.prefix(12)) + [""] + gilpin)
    check(!ug.sure, "sure meter: Ulysses then a common-metre stanza isn't named (\(ug.label): \(ug.reason))")
    // More lines of the same poem don't make the call less sure: Locksley Hall at 8 and 40 lines stays trochaic 8.
    let lk8 = scR.detectPassage(Array(lock40.prefix(8))), lk40 = scR.detectPassage(lock40)
    check(lk8.label == "trochaic:8" && lk40.label == "trochaic:8",
          "sure meter: Locksley Hall at 8 and 40 lines is still trochaic 8 (\(lk8.label), \(lk40.label): \(lk40.reason))")
    let lkCouplets = scR.detectPassage(stride(from: 0, to: 40, by: 2).flatMap { [lock40[$0], lock40[$0 + 1], ""] }.dropLast())
    check(lkCouplets.label == "trochaic:8", "sure meter: Locksley Hall in 20 two-line stanzas is trochaic 8 (\(lkCouplets.label): \(lkCouplets.reason))")
  } else { print("  (skipped: development texts in \(devDir) not found)") }
  // Two lines of very different length aren't enough, however long (a free-verse guard).
  let twoUneven = scR.detectPassage(["’Tis the place, and all around it, as of old, the curlews call,",
                                     "Dreary gleams about the moorland flying over Locksley Hall and over all the hills;"])
  check(!twoUneven.sure, "sure meter: two long lines of different lengths aren't named (\(twoUneven.label): \(twoUneven.reason))")
  // The reasons are plain words: no prosody terms to look up.
  let terms = ["foot", "feet", "catalect", "anacrusis", "headless", "cost", "margin", "synaloepha", "elision", "trimeter",
               "tetrameter", "pentameter", "hexameter", "octameter"]
  let reasons = [g, u, h, r, sn, lk, two, one, empty, madeUp, twoStanzas, gilpin3, hiaDouble, ulyDouble, gilpinDouble, pt.call, ut, twoUneven].map(\.reason)
  let jargonReasons = reasons.filter { t in terms.contains { t.lowercased().contains($0) } }
  check(jargonReasons.isEmpty, "sure meter: reasons use no term to look up (\(jargonReasons))")
  // Speed (an app requirement): sure detection plus the scan of a 40-line passage under 250 ms, first call after the
  // load included. research/25's 40-line development passage.
  let passage40 = "/Users/home/Claude/marginalia/research/probes/scansion-fixes/passages/andromeda-40.txt"
  if let text = try? String(contentsOfFile: passage40, encoding: .utf8) {
    let lines = ScanText.lines(text)
    let scFresh = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: realIndex)))
    let t = Date()
    let (call40, scans40) = scFresh.detectAndScanPassage(lines)
    let ms40 = Date().timeIntervalSince(t) * 1000
    check(lines.count == 40 && scans40.count == 40 && call40.label == "dactylic:6" && ms40 < 250,
          String(format: "sure meter: 40 lines (Andromeda) named dactylic 6 and scanned in %.0f ms (under 250 ms) (%@)", ms40, call40.label))
  } else { print("  (skipped: \(passage40) not found)") }
} else {
  print("\n(skipped sure-meter checks: no CMUdict index on ExtSSD)")
}
print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
