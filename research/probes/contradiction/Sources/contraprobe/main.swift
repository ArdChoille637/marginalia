// Contradiction-finder probe (BUILD-PLAN slice 4, ARCHITECTURE essay flow step 5).
//
//   contraprobe embed               Part A: does the contradicting sentence rank near its partner? (no LLM)
//   contraprobe judge               Part B: Gemma "contradicts?" judge on the 32-pair gold set
//   contraprobe sweep [n=150] [k=3] Part C: unseen check across Paine's three books, flags written out for hand labels
//
// Env: HF_HUB_OFFLINE=1 HF_HUB_CACHE=/Volumes/ExtSSD/Models/huggingface/hub. Run from the package folder.

import Foundation
import NaturalLanguage
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import MLXGuidedGeneration
import HuggingFace
import Tokenizers
import MLXEmbedders

let pkg = FileManager.default.currentDirectoryPath
let pdtext = "/Volumes/ExtSSD/Claude/marginalia-build/pdtext"
let args = CommandLine.arguments.dropFirst()
let mode = args.first ?? "judge"
func arg(_ k: String, _ d: Int) -> Int { args.first { $0.hasPrefix(k + "=") }.flatMap { Int($0.dropFirst(k.count + 1)) } ?? d }
func say(_ s: String) { print(s); fflush(stdout) }

// MARK: Gold set

struct Pair { let id, label, a, b, note: String }
let gold: [Pair] = try! String(contentsOfFile: pkg + "/gold.tsv", encoding: .utf8)
  .split(separator: "\n").dropFirst().map { l in
    let f = l.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    return Pair(id: f[0], label: f[1], a: f[2], b: f[3], note: f.count > 4 ? f[4] : "")
  }

// MARK: Seeded sampling

struct SplitMix: RandomNumberGenerator {
  var s: UInt64
  mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
}

/// Claim-like sentences from a PD book (one paragraph per line): 8–40 words, no question, not inside quotation marks.
struct Sent { let book: String; let para: Int; let text: String }
func bookSentences(_ file: String, tag: String) -> [Sent] {
  guard let raw = try? String(contentsOfFile: pdtext + "/" + file, encoding: .utf8) else { return [] }
  var out: [Sent] = []
  let tok = NLTokenizer(unit: .sentence)
  for (pi, p) in raw.split(separator: "\n").enumerated() {
    let ps = String(p); tok.string = ps
    tok.enumerateTokens(in: ps.startIndex..<ps.endIndex) { r, _ in
      let s = ps[r].trimmingCharacters(in: .whitespacesAndNewlines)
      let w = s.split(separator: " ").count
      if (8...40).contains(w), !s.contains("?"), !s.hasPrefix("\""), !s.hasPrefix("“"), !s.contains("”"), s.last == "." {
        out.append(Sent(book: tag, para: pi, text: s))
      }
      return true
    }
  }
  return out
}

// MARK: Embeddings

protocol Embedder { var name: String { get }; func vec(_ s: String) -> [Float]? }

struct SentenceEmb: Embedder {
  let e = NLEmbedding.sentenceEmbedding(for: .english)!
  var name: String { "NLEmbedding.sentence" }
  func vec(_ s: String) -> [Float]? { e.vector(for: s).map { norm($0.map(Float.init)) } }
}

struct ContextualEmb: Embedder {
  let e: NLContextualEmbedding
  init() { e = NLContextualEmbedding(language: .english)!; try! e.load() }
  var name: String { "NLContextualEmbedding (mean of token vectors)" }
  func vec(_ s: String) -> [Float]? {
    guard let r = try? e.embeddingResult(for: s, language: .english) else { return nil }
    var sum = [Double](repeating: 0, count: e.dimension); var n = 0
    r.enumerateTokenVectors(in: s.startIndex..<s.endIndex) { v, _ in
      for i in 0..<min(v.count, sum.count) { sum[i] += v[i] }; n += 1; return true
    }
    return n == 0 ? nil : norm(sum.map { Float($0 / Double(n)) })
  }
}

func norm(_ v: [Float]) -> [Float] { let m = sqrt(v.reduce(0) { $0 + $1 * $1 }); return m == 0 ? v : v.map { $0 / m } }
func cos(_ a: [Float], _ b: [Float]) -> Float { zip(a, b).reduce(0) { $0 + $1.0 * $1.1 } }

// MARK: Judge (Gemma 4 E4B, grammar-constrained, zero-shot: no example sentences in the prompt)

let sysJ = """
You compare two sentences written by the same author and decide whether they contradict each other. You never rewrite or improve the sentences.
Rules:
- A contradiction means the two sentences cannot both be true as the author's own claims about the same subject.
- If a sentence only reports what other people say or believe (for example "critics say" or "some people believe"), it is not the author's own claim.
- Giving a reason, adding a detail, discussing a related topic, or talking about different things is not a contradiction.
- Grades: direct = one says something and the other says its opposite. partial = they conflict on part of the claim, such as all versus some, always versus sometimes, or a stated exception. contextual = they conflict only under a time, circumstance or reading that the sentences leave open. no = both can be true.
- When unsure, answer no.
Fill the fields in order. subject_a and subject_b name what each sentence is about in a few words.
"""
func uJ(_ a: String, _ b: String) -> String { "Sentence A: \(a)\nSentence B: \(b)" }
let schemaJ = #"{"type":"object","additionalProperties":false,"required":["subject_a","subject_b","same_subject","authors_own_claims","both_can_be_true","verdict"],"properties":{"subject_a":{"type":"string","maxLength":80},"subject_b":{"type":"string","maxLength":80},"same_subject":{"enum":["yes","no"]},"authors_own_claims":{"enum":["yes","no"]},"both_can_be_true":{"enum":["yes","no","depends"]},"verdict":{"enum":["direct","partial","contextual","no"]}}}"#

// v2: the grade comes from a relation field (Swift maps it), and the model must quote B's conflicting words (C1-checked).
let sysJ2 = """
You compare two sentences written by the same author and decide whether they contradict each other. You never rewrite or improve the sentences.
Rules:
- A contradiction means the two sentences cannot both be true as the author's own claims.
- If a sentence only reports what other people say or believe (for example "critics say" or "some people believe"), it is not the author's own claim.
- A sentence that gives a reason or evidence for the other, adds a detail, describes a consequence, or talks about a related but different thing does not contradict it.
- relation: "opposite" if B says the opposite of A; "exception" if B names a case, part or exception that A's general claim rules out; "circumstance" if they conflict only at some time, in some circumstance, or under some reading the sentences leave open; "supports" if B gives a reason, evidence, detail or consequence that fits A; "unrelated" if they are about different things.
- conflicting_words: copy, word for word from sentence B, the few words that conflict with A. If nothing in B conflicts with A, write an empty string.
- When unsure, answer no.
Fill the fields in order.
"""
let schemaJ2 = #"{"type":"object","additionalProperties":false,"required":["authors_own_claims","relation","conflicting_words","verdict"],"properties":{"authors_own_claims":{"enum":["yes","no"]},"relation":{"enum":["opposite","exception","circumstance","supports","unrelated"]},"conflicting_words":{"type":"string","maxLength":120},"verdict":{"enum":["contradiction","no"]}}}"#
let v2 = CommandLine.arguments.contains("v2")

/// v2 rule: verdict contradiction + own claims + a conflict relation + conflicting words found verbatim in B. Grade from relation.
func shown2(_ r: [String: String], b: String) -> String {
  guard r["verdict"] == "contradiction", r["authors_own_claims"] == "yes" else { return "no" }
  // C1: some piece of what the model quoted must be B's exact words. It often quotes "A's words vs B's words", so check each piece.
  let pieces = (r["conflicting_words"] ?? "")
    .components(separatedBy: try! NSRegularExpression(pattern: #"\s+(?:vs\.?|versus|/)\s+|[.;]\s+"#), b: true)
    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased() }
    .filter { !$0.isEmpty }
  guard pieces.contains(where: { b.lowercased().contains($0) }) else { return "no" }
  switch r["relation"] { case "opposite": return "direct"; case "exception": return "partial"; case "circumstance": return "contextual"; default: return "no" }
}

final class Judge: @unchecked Sendable {
  var container: ModelContainer!
  var gt: GrammarTokenizer!
  var c: GrammarConstraint!
  func load() async throws {
    let c0 = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: "mlx-community/gemma-4-e4b-it-4bit"))
    final class Box: @unchecked Sendable { var gt: GrammarTokenizer?; var c: GrammarConstraint? }
    let box = Box()
    try await c0.perform { ctx in
      let tk = ctx.tokenizer
      let gv = TokenizerVocabExtractor.extractForGrammar(from: tk)
      let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tk.eosTokenId ?? 0))
      box.gt = gt
      box.c = try GrammarConstraint(tokenizer: gt, jsonSchema: v2 ? schemaJ2 : schemaJ, fastForward: true, hostTokenizer: tk)
    }
    container = c0; gt = box.gt; c = box.c
  }
  func run(_ a: String, _ b: String) async throws -> [String: String] {
    do { return try await runOnce(a, b) } catch { return ["verdict": "invalid", "raw": "\(error)"] }   // e.g. output cut off: count it, keep going
  }
  private func runOnce(_ a: String, _ b: String) async throws -> [String: String] {
    let vocab = gt.vocabSize, cons = c!
    let text: String = try await container.perform { ctx in
      let input = try await ctx.processor.prepare(input: UserInput(chat: [.system(v2 ? sysJ2 : sysJ), .user(uJ(a, b))], additionalContext: ["enable_thinking": false]))
      var t = ""
      _ = try GuidedGenerationLoop.run(input: input, context: ctx, constraint: try cons.freshMatcher(), maxTokens: 220, vocabSize: vocab) { d in t += d; return true }
      return t
    }
    guard let d = text.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return ["verdict": "invalid", "raw": text] }
    return j.mapValues { "\($0)" }
  }
}

/// What the app would show: the model's verdict, kept only when its own reasoning fields agree.
func shown(_ r: [String: String]) -> String {
  let v = r["verdict"] ?? "invalid"
  guard ["direct", "partial", "contextual"].contains(v) else { return "no" }
  guard r["same_subject"] == "yes", r["authors_own_claims"] == "yes", r["both_can_be_true"] != "yes" else { return "no" }
  return v
}

func write(_ name: String, _ s: String) { try! s.write(toFile: pkg + "/" + name, atomically: true, encoding: .utf8); say("wrote \(name)") }

// MARK: Modes

switch mode {
case "embed":
  // Pool = every gold sentence + 300 decoys from Mill, On Liberty. For each contradiction pair (both ways), where does the partner rank?
  var rng = SplitMix(s: 42)
  let decoys = bookSentences("john-stuart-mill_on-liberty.txt", tag: "mill").shuffled(using: &rng).prefix(300).map(\.text)
  var pool: [String] = []
  for p in gold { for s in [p.a, p.b] where !pool.contains(s) { pool.append(s) } }
  pool += decoys
  var md = "# Part A: retrieval (\(Date()))\n\nPool: \(pool.count) sentences (\(pool.count - decoys.count) gold + \(decoys.count) decoys from Mill, *On Liberty*). For each contradiction pair, both directions, rank of the partner among all others (1 = nearest).\n\n"
  for emb in [SentenceEmb() as Embedder, ContextualEmb() as Embedder] {
    let t0 = Date()
    let vs = pool.map { emb.vec($0) ?? [] }
    let secs = Date().timeIntervalSince(t0)
    var ranks: [(String, Int)] = []
    for p in gold where p.label != "no" {
      for (x, y) in [(p.a, p.b), (p.b, p.a)] {
        let ix = pool.firstIndex(of: x)!, iy = pool.firstIndex(of: y)!
        let sims = pool.indices.filter { $0 != ix }.map { ($0, cos(vs[ix], vs[$0])) }.sorted { $0.1 > $1.1 }
        ranks.append(("\(p.id)", (sims.firstIndex { $0.0 == iy } ?? 999) + 1))
      }
    }
    func at(_ k: Int) -> String { "\(ranks.filter { $0.1 <= k }.count)/\(ranks.count)" }
    let line = "**\(emb.name)**: recall@3 \(at(3)), @5 \(at(5)), @10 \(at(10)), @20 \(at(20)); embedding \(pool.count) sentences took \(String(format: "%.1f", secs)) s"
    say(line)
    md += "- " + line + "\n  - ranks: " + ranks.map { "\($0.0) \($0.1)" }.joined(separator: ", ") + "\n"
  }
  write("run-embed.md", md)

case "judge":
  let j = Judge(); let t0 = Date()
  try await j.load(); say(String(format: "Gemma loaded in %.1f s", Date().timeIntervalSince(t0)))
  var md = "# Part B: judge on the gold set (\(Date()))\n\nZero-shot, grammar-constrained Gemma 4 E4B. `raw` = the model's verdict; `shown` = after the Swift rule (same_subject = yes, authors_own_claims = yes, both_can_be_true ≠ yes).\n\n| id | gold | raw | shown | same | own | both true | subjects |\n|---|---|---|---|---|---|---|---|\n"
  var rows: [(gold: String, raw: String, shown: String)] = []
  let t1 = Date()
  for p in gold {
    let r = try await j.run(p.a, p.b)
    let s = v2 ? shown2(r, b: p.b) : shown(r)
    rows.append((p.label, r["verdict"] ?? "invalid", s))
    let line = v2
      ? "| \(p.id) | \(p.label) | \(r["verdict"] ?? "invalid") | \(s) | \(r["relation"] ?? "") | \(r["authors_own_claims"] ?? "") | \(r["conflicting_words"] ?? "") | |"
      : "| \(p.id) | \(p.label) | \(r["verdict"] ?? "invalid") | \(s) | \(r["same_subject"] ?? "") | \(r["authors_own_claims"] ?? "") | \(r["both_can_be_true"] ?? "") | \(r["subject_a"] ?? "") / \(r["subject_b"] ?? "") |"
    say(line); md += line + "\n"
  }
  let secs = Date().timeIntervalSince(t1)
  func detect(_ key: KeyPath<(gold: String, raw: String, shown: String), String>) -> String {
    let pos = rows.filter { $0.gold != "no" }, neg = rows.filter { $0.gold == "no" }
    let tp = pos.filter { $0[keyPath: key] != "no" && $0[keyPath: key] != "invalid" }.count
    let fp = neg.filter { $0[keyPath: key] != "no" && $0[keyPath: key] != "invalid" }.count
    let exact = pos.filter { $0[keyPath: key] == $0.gold }.count
    var by = ""
    for l in ["direct", "partial", "contextual"] {
      let g = pos.filter { $0.gold == l }
      by += " \(l) \(g.filter { $0[keyPath: key] != "no" && $0[keyPath: key] != "invalid" }.count)/\(g.count);"
    }
    return "caught \(tp)/\(pos.count) (\(by.dropLast()) ), false alarms \(fp)/\(neg.count), grade exactly right \(exact)/\(pos.count)"
  }
  let summary = "\n**raw:** \(detect(\.raw))\n\n**shown:** \(detect(\.shown))\n\n\(gold.count) pairs in \(String(format: "%.0f", secs)) s (\(String(format: "%.1f", secs / Double(gold.count))) s each).\n"
  say(summary); md += summary
  write(v2 ? "run-judge-v2.md" : "run-judge.md", md)

case "sweep":
  // Unseen check: Paine's three books, one author, several documents (what the finder does with your folder).
  let n = arg("n", 150), k = arg("k", 3)
  var all: [Sent] = []
  for (f, t) in [("thomas-paine_essays.txt", "Essays"), ("thomas-paine_the-american-crisis.txt", "Crisis"), ("thomas-paine_the-age-of-reason.txt", "Age of Reason")] {
    all += bookSentences(f, tag: t)
  }
  var rng = SplitMix(s: 7)
  let pool = Array(all.shuffled(using: &rng).prefix(1500))
  say("pool: \(pool.count) sentences from \(all.count) claim-like sentences")
  let emb = ContextualEmb()
  let useSentence = args.contains("emb=sentence")
  let se = SentenceEmb()
  let vs = pool.map { (useSentence ? se.vec($0.text) : emb.vec($0.text)) ?? [] }
  var pairs: [(Int, Int, Float)] = []
  var seen = Set<String>()
  for i in 0..<min(n, pool.count) {
    let near = pool.indices.filter { $0 != i && !(pool[$0].book == pool[i].book && pool[$0].para == pool[i].para) }
      .map { ($0, cos(vs[i], vs[$0])) }.sorted { $0.1 > $1.1 }.prefix(k)
    for (jx, s) in near {
      let key = "\(min(i, jx))-\(max(i, jx))"
      if seen.insert(key).inserted { pairs.append((i, jx, s)) }
    }
  }
  say("judging \(pairs.count) pairs (\(n) seeds × top-\(k), deduped)")
  let j = Judge(); try await j.load()
  var md = "# Part C: unseen sweep, Paine (\(Date()))\n\n\(pool.count) claim-like sentences sampled from *Essays*, *The American Crisis* and *The Age of Reason*; \(n) seeds × top-\(k) neighbours from other paragraphs (\(useSentence ? "NLEmbedding.sentence" : "NLContextualEmbedding")); \(pairs.count) pairs judged.\n\nEvery pair the model called a contradiction is listed, with `shown` after the Swift rule. **label** is mine, added by hand after the run.\n\n"
  var raw = 0, show = 0, invalid = 0
  let t1 = Date()
  for (x, (i, jx, s)) in pairs.enumerated() {
    let a = pool[i], b = pool[jx]
    let r = try await j.run(a.text, b.text)
    let v = r["verdict"] ?? "invalid", sh = v2 ? shown2(r, b: b.text) : shown(r)
    if v != "no" && v != "invalid" { raw += 1 }
    if v == "invalid" { invalid += 1 }
    if sh != "no" { show += 1 }
    if v != "no" && v != "invalid" {
      md += "### \(raw). raw \(v) · shown \(sh) · cos \(String(format: "%.2f", s))\n- A (\(a.book) ¶\(a.para + 1)): \(a.text)\n- B (\(b.book) ¶\(b.para + 1)): \(b.text)\n- fields: relation \(r["relation"] ?? ""), words “\(r["conflicting_words"] ?? "")”, same_subject \(r["same_subject"] ?? ""), own \(r["authors_own_claims"] ?? ""), both true \(r["both_can_be_true"] ?? ""); subjects: \(r["subject_a"] ?? "") / \(r["subject_b"] ?? "")\n- label: \n\n"
    }
    if (x + 1) % 25 == 0 { say("  \(x + 1)/\(pairs.count) · raw \(raw) · shown \(show) · \(String(format: "%.1f", Date().timeIntervalSince(t1) / Double(x + 1))) s/pair") }
  }
  let sum = "\n**\(pairs.count) pairs: raw contradiction verdicts \(raw), shown after the rule \(show), invalid \(invalid).** \(String(format: "%.0f", Date().timeIntervalSince(t1))) s.\n"
  say(sum); md += sum
  write("sweep-paine\(useSentence ? "-sentence" : "")\(v2 ? "-v2" : "").md", md)

case "topic":
  // Same-topic view probe (research/19). Methods, top-1 neighbour each; pairs written BLIND for hand labels.
  let seeds = arg("n", 30)
  var all: [Sent] = []
  for (f, t) in [("thomas-paine_essays.txt", "Essays"), ("thomas-paine_the-american-crisis.txt", "Crisis"), ("thomas-paine_the-age-of-reason.txt", "Age of Reason")] {
    all += bookSentences(f, tag: t)
  }
  var rng = SplitMix(s: 7)
  let pool = Array(all.shuffled(using: &rng).prefix(1500))
  let ctx = ContextualEmb(), sen = SentenceEmb()
  let terms = pool.map { contentLemmas($0.text) }
  let rawC = pool.map { ctx.vec($0.text) ?? [] }, rawS = pool.map { sen.vec($0.text) ?? [] }
  let cenC = centered(rawC), cenS = centered(rawS)
  let tfidf = TfIdf(terms)
  struct Method { let name: String; let score: (Int, Int) -> Float; let gate: Bool }
  let useQ = args.contains("qwen"), useBGE = args.contains("bge") || useQ
  let tag = useQ ? "qwen" : "bge", ename = useQ ? "qwen3-embedding" : "bge-small", mA = useQ ? "M8" : "M6", mB = useQ ? "M9" : "M7"
  let bge = useBGE ? try await BGE.load(qwen: useQ) : nil
  let vB = useBGE ? try await bge!.embed(pool.map(\.text)) : []
  var methods: [Method] = [
    Method(name: "M1 contextual raw", score: { cos(rawC[$0], rawC[$1]) }, gate: false),
    Method(name: "M2 contextual centered", score: { cos(cenC[$0], cenC[$1]) }, gate: false),
    Method(name: "M3 contextual centered + shared noun", score: { cos(cenC[$0], cenC[$1]) }, gate: true),
    Method(name: "M4 sentence centered + shared noun", score: { cos(cenS[$0], cenS[$1]) }, gate: true),
    Method(name: "M5 lexical tf-idf (nouns, verbs, adjectives)", score: { tfidf.cos($0, $1) }, gate: false),
  ]
  if useBGE {
    methods += [Method(name: "\(mA) \(ename)", score: { cos(vB[$0], vB[$1]) }, gate: false),
                Method(name: "\(mB) \(ename) + shared noun", score: { cos(vB[$0], vB[$1]) }, gate: true)]
  }
  func sharesNoun(_ i: Int, _ j: Int) -> Bool { !terms[i].nouns.isDisjoint(with: terms[j].nouns) }
  var blind: [String: (a: Int, b: Int)] = [:]          // pair key -> sentences
  var key: [(method: String, seed: Int, pair: String, score: Float)] = []
  for s in 0..<seeds {
    for m in methods {
      let cand = pool.indices.filter { $0 != s && !(pool[$0].book == pool[s].book && pool[$0].para == pool[s].para) && (!m.gate || sharesNoun(s, $0)) }
      guard let best = cand.max(by: { m.score(s, $0) < m.score(s, $1) }) else { key.append((m.name, s, "-", 0)); continue }
      let pk = "\(min(s, best))-\(max(s, best))"
      blind[pk] = (s, best)
      key.append((m.name, s, pk, m.score(s, best)))
    }
  }
  // Blind file: pairs in a shuffled order, no method or score shown.
  var order = Array(blind.keys); order.shuffle(using: &rng)
  var ids: [String: String] = [:]
  var bl = "id\tlabel\tA\tB\n"
  for (n, pk) in order.enumerated() {
    let id = String(format: "t%03d", n + 1); ids[pk] = id
    let (a, b) = blind[pk]!
    bl += "\(id)\t\t\(pool[a].text)\t\(pool[b].text)\n"
  }
  write(useBGE ? "topic-blind-\(tag).tsv" : "topic-blind.tsv", bl)
  write(useBGE ? "topic-key-\(tag).tsv" : "topic-key.tsv", "method\tseed\tid\tscore\n" + key.map { "\($0.method)\t\($0.seed)\t\(ids[$0.pair] ?? "-")\t\(String(format: "%.3f", $0.score))" }.joined(separator: "\n") + "\n")
  say("\(seeds) seeds × \(methods.count) methods → \(blind.count) distinct pairs to label")

  // Sanity: every gold pair is same-topic. Partner rank among gold + 300 Mill decoys, centered vectors.
  var grng = SplitMix(s: 42)
  let decoys = bookSentences("john-stuart-mill_on-liberty.txt", tag: "mill").shuffled(using: &grng).prefix(300).map(\.text)
  var gp: [String] = []
  for p in gold { for x in [p.a, p.b] where !gp.contains(x) { gp.append(x) } }
  gp += decoys
  let gt = gp.map { contentLemmas($0) }, gtf = TfIdf(gt)
  let gc = centered(gp.map { ctx.vec($0) ?? [] }), gs = centered(gp.map { sen.vec($0) ?? [] })
  let gB = useBGE ? try await bge!.embed(gp) : []
  var gscore: [(String, (Int, Int) -> Float, Bool)] = [
    ("M2 contextual centered", { cos(gc[$0], gc[$1]) }, false), ("M3 contextual centered + shared noun", { cos(gc[$0], gc[$1]) }, true),
    ("M4 sentence centered + shared noun", { cos(gs[$0], gs[$1]) }, true), ("M5 lexical tf-idf", { gtf.cos($0, $1) }, false)]
  if useBGE { gscore += [("\(mA) \(ename)", { cos(gB[$0], gB[$1]) }, false), ("\(mB) \(ename) + shared noun", { cos(gB[$0], gB[$1]) }, true)] }
  for (name, f, gate) in gscore {
    var hit = 0, tot = 0
    for p in gold {
      for (x, y) in [(p.a, p.b), (p.b, p.a)] {
        let ix = gp.firstIndex(of: x)!, iy = gp.firstIndex(of: y)!
        let c = gp.indices.filter { $0 != ix && (!gate || !gt[ix].nouns.isDisjoint(with: gt[$0].nouns)) }.sorted { f(ix, $0) > f(ix, $1) }
        tot += 1; if c.prefix(3).contains(iy) { hit += 1 }
      }
    }
    say("gold same-topic recall@3, \(name): \(hit)/\(tot)")
  }

default:
  say("usage: contraprobe embed | judge | sweep [n=150] [k=3] [emb=sentence]")
}

extension String {
  /// Splits on a regex. (The `b:` label just keeps this apart from Foundation's components(separatedBy:).)
  func components(separatedBy re: NSRegularExpression, b: Bool) -> [String] {
    let ns = self as NSString
    var out: [String] = [], start = 0
    for m in re.matches(in: self, range: NSRange(location: 0, length: ns.length)) {
      out.append(ns.substring(with: NSRange(location: start, length: m.range.location - start))); start = NSMaxRange(m.range)
    }
    out.append(ns.substring(from: start))
    return out
  }
}

// MARK: Same-topic helpers (research/19)

/// Subtract the pool's mean vector and renormalize: removes the shared direction that made every pair score 0.9+.
func centered(_ vs: [[Float]]) -> [[Float]] {
  guard let d = vs.first(where: { !$0.isEmpty })?.count else { return vs }
  var mean = [Float](repeating: 0, count: d); var n: Float = 0
  for v in vs where v.count == d { for i in 0..<d { mean[i] += v[i] }; n += 1 }
  mean = mean.map { $0 / max(n, 1) }
  return vs.map { v in v.count == d ? norm(zip(v, mean).map { $0 - $1 }) : v }
}

/// Lemmas of content words. Nouns are kept apart for the shared-noun gate. Generic nouns don't count as a topic.
enum Words {
  static let genericNouns: Set<String> = ["thing", "time", "man", "men", "way", "part", "case", "kind", "sort", "manner", "number", "means", "sake",
  "account", "respect", "instance", "degree", "fact", "matter", "world", "day", "year", "one", "other", "nothing", "something", "anything",
  "everything", "person", "people", "place", "end", "reason", "subject", "word", "words", "idea", "state", "side", "question", "point"]
  static let stopVerbs: Set<String> = ["be", "have", "do", "say", "make", "go", "come", "take", "give", "get", "see", "know", "think", "let", "shall", "will", "may", "can", "must", "would", "could", "should"]
}
struct Lemmas { let nouns: Set<String>; let all: [String] }
func contentLemmas(_ s: String) -> Lemmas {
  let t = NLTagger(tagSchemes: [.lexicalClass, .lemma]); t.string = s
  var nouns = Set<String>(), all: [String] = []
  t.enumerateTags(in: s.startIndex..<s.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitPunctuation, .omitWhitespace]) { tag, r in
    let lemma = (t.tag(at: r.lowerBound, unit: .word, scheme: .lemma).0?.rawValue ?? String(s[r])).lowercased()
    guard lemma.count > 2 else { return true }
    switch tag {
    case .noun?: if !Words.genericNouns.contains(lemma) { nouns.insert(lemma); all.append(lemma) }
    case .verb?: if !Words.stopVerbs.contains(lemma) { all.append(lemma) }
    case .adjective?: all.append(lemma)
    default: break
    }
    return true
  }
  return Lemmas(nouns: nouns, all: all)
}

/// Plain TF-IDF cosine over content lemmas (no embeddings at all), as a baseline.
struct TfIdf {
  let vecs: [[String: Float]]
  init(_ docs: [Lemmas]) {
    var df: [String: Int] = [:]
    for d in docs { for w in Set(d.all) { df[w, default: 0] += 1 } }
    let n = Float(docs.count)
    vecs = docs.map { d in
      var tf: [String: Float] = [:]; for w in d.all { tf[w, default: 0] += 1 }
      var v = tf.mapValues { $0 }; for (w, c) in tf { v[w] = c * log(n / Float(df[w] ?? 1)) }
      let m = sqrt(v.values.reduce(0) { $0 + $1 * $1 }); return m == 0 ? v : v.mapValues { $0 / m }
    }
  }
  func cos(_ i: Int, _ j: Int) -> Float { vecs[i].reduce(0) { $0 + $1.value * (vecs[j][$1.key] ?? 0) } }
}

// MARK: bge-small (MLXEmbedders), research/19 round 2

final class BGE: @unchecked Sendable {
  let c: EmbedderModelContainer
  /// Qwen3-Embedding: last-token pooling, needs <|endoftext|> at the end and the same instruction on both sides (symmetric task).
  var prefix = "", eos: Int? = nil
  init(_ c: EmbedderModelContainer) { self.c = c }
  /// Downloads once into HF_HUB_CACHE (ExtSSD), then loads from there.
  static func load(qwen: Bool = false) async throws -> BGE {
    let t0 = Date()
    let c = try await EmbedderModelFactory.shared.loadContainer(from: #hubDownloader(), using: #huggingFaceTokenizerLoader(),
                                                                configuration: qwen ? EmbedderRegistry.qwen3_embedding : EmbedderRegistry.bge_small)
    say(String(format: "%@ loaded in %.1f s", qwen ? "qwen3-embedding" : "bge-small", Date().timeIntervalSince(t0)))
    let e = BGE(c)
    if qwen {
      e.prefix = "Instruct: Find sentences by the same author that discuss the same topic\nQuery: "
      e.eos = await c.perform { ctx in ctx.tokenizer.convertTokenToId("<|endoftext|>") }
      let probe = await c.perform { ctx in ctx.tokenizer.encode(text: "hello", addSpecialTokens: true) }
      say("qwen eos id \(e.eos.map(String.init) ?? "nil"), tokenizer adds it itself: \(probe.last == e.eos)")
      if probe.last == e.eos { e.eos = nil }
    }
    return e
  }
  /// Normalized CLS-pooled sentence vectors (the model's own pooling config), in batches of 64, max 128 tokens.
  func embed(_ texts: [String]) async throws -> [[Float]] {
    var out: [[Float]] = []
    var i = 0
    while i < texts.count {
      let batch = Array(texts[i..<min(i + 64, texts.count)])
      let vs: [[Float]] = await c.perform { ctx in
        let ins = batch.map { (t: String) -> [Int] in
          var x = Array(ctx.tokenizer.encode(text: self.prefix + t, addSpecialTokens: true).prefix(160))
          if let e = self.eos { x.append(e) }
          return x
        }
        let L = ins.map(\.count).max() ?? 1
        let ids = stacked(ins.map { MLXArray($0 + Array(repeating: 0, count: L - $0.count)) })
        let mask = stacked(ins.map { MLXArray(Array(repeating: true, count: $0.count) + Array(repeating: false, count: L - $0.count)) })
        let r = ctx.pooling(ctx.model(ids, positionIds: nil, tokenTypeIds: MLXArray.zeros(like: ids), attentionMask: mask), mask: mask, normalize: true, applyLayerNorm: false)
        r.eval()
        return r.map { $0.asArray(Float.self) }
      }
      out += vs; i += 64
    }
    return out
  }
}
