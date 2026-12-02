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
  check(rc("cereal", "serial") == .identical && rc("a", "uh") == .identical,
        "homophones compare base phones, stress digits ignored (cereal IY0 / serial IY2; a AH0 / uh AH1)")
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

print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
