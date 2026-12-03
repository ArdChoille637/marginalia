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
}
print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
