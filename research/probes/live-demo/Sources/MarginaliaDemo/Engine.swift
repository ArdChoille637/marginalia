// Marginalia live demo — essay engine. THROWAWAY DEMO, not app code (research/probes/live-demo).
// Same prompts, tables and rules as the tested harness config `c6 screen judge2 virtue cues3` (research/13–17):
// Call 6 (Lead Analyst) on Gemma 4 E4B → tier threshold → C1 exact words → second-pass judge;
// plus the "people" cue screen (rules pick the span, the same judge decides). No dilemma cues (Michael: "Leave to Call 6").
import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import MLXGuidedGeneration
import HuggingFace
import Tokenizers

struct Flag: Identifiable, Hashable {
  let id = UUID()
  let paragraph: Int
  let type: String
  let subtype: String
  let tier: Int
  let confidence: Double?   // nil = proposed by a cue rule
  let evidence: String      // exact words from the paragraph (C1)
  let why: String           // one sentence about the words (Call 6) or the judge's "what the words do" (screen)
  let source: String        // "analysis" | "cue screen"
  var definition: String { Tables.defs[type] ?? "" }
  var displayName: String { Tables.display[type] ?? type }
}

struct ClaimRow: Identifiable, Hashable {
  let id = UUID()
  let paragraph: Int
  let text: String
  let type: String
  let stance: String
  let unverified: Bool
  let verbatim: Bool
}

struct ParagraphResult {
  var flags: [Flag] = []
  var claims: [ClaimRow] = []
  var dropped: [String] = []   // rejection log, always visible on request (SPEC §2)
  var seconds: Double = 0
}

enum Tables {
  static let tiers: [String: (Int, Double)] = [
    "ad-hominem": (1, 0.8), "straw-man": (1, 0.8), "red-herring": (1, 0.8), "appeal-to-authority": (1, 0.8), "false-dilemma": (1, 0.8),
    "circular-reasoning": (1, 0.8), "slippery-slope": (1, 0.8), "equivocation": (1, 0.8),
    "moving-the-goalposts": (2, 0.6), "no-true-scotsman": (2, 0.6), "appeal-to-emotion": (2, 0.6), "hasty-generalization": (2, 0.6),
    "post-hoc": (2, 0.6), "bandwagon": (2, 0.6), "whataboutism": (2, 0.6), "loaded-question": (2, 0.6), "hedged-consensus": (2, 0.6),
    "gish-gallop": (3, 0.85), "motte-and-bailey": (3, 0.85), "sealioning": (3, 0.85), "kafkatrapping": (3, 0.85)]
  // CC0 definitions written for the tests; the app table will quote Whately/Mill/Jevons where one exists.
  static let defs: [String: String] = [
    "ad-hominem": "attacks the person or group instead of their argument", "straw-man": "answers a weaker version of the other side's claim",
    "red-herring": "shifts to an irrelevant topic", "appeal-to-authority": "cites someone who is not an expert on the point",
    "false-dilemma": "presents two options as the only ones when others exist", "circular-reasoning": "assumes the conclusion in a premise",
    "slippery-slope": "claims one step leads to an extreme chain without evidence", "equivocation": "shifts the meaning of a word mid-argument",
    "moving-the-goalposts": "changes the standard of proof after it is met", "no-true-scotsman": "redefines a group to exclude counterexamples",
    "appeal-to-emotion": "uses feeling in place of reasons", "hasty-generalization": "draws a rule about a whole group from too little",
    "post-hoc": "assumes that what came first caused what followed", "bandwagon": "argues something is true because many believe it",
    "whataboutism": "deflects by pointing to the other side's faults", "loaded-question": "asks a question that presumes a contested claim",
    "hedged-consensus": "claims a consensus but hedges it with a qualifier such as honest, sensible or thinking, so anyone who disagrees is excluded by definition and the consensus cannot be checked",
    "gish-gallop": "overwhelms with many weak claims", "motte-and-bailey": "retreats to a modest claim after advancing a bold one",
    "sealioning": "makes persistent bad-faith requests for evidence", "kafkatrapping": "treats denial as proof of guilt"]
  static let display: [String: String] = [
    "ad-hominem": "Ad hominem", "straw-man": "Straw man", "red-herring": "Red herring", "appeal-to-authority": "Appeal to authority",
    "false-dilemma": "False dilemma", "circular-reasoning": "Circular reasoning", "slippery-slope": "Slippery slope", "equivocation": "Equivocation",
    "moving-the-goalposts": "Moving the goalposts", "no-true-scotsman": "No true Scotsman", "appeal-to-emotion": "Appeal to emotion",
    "hasty-generalization": "Hasty generalization", "post-hoc": "Post hoc", "bandwagon": "Bandwagon", "whataboutism": "Whataboutism",
    "loaded-question": "Loaded question", "hedged-consensus": "Hedged consensus", "gish-gallop": "Gish gallop",
    "motte-and-bailey": "Motte and bailey", "sealioning": "Sealioning", "kafkatrapping": "Kafkatrapping"]
}

func fold(_ s: String) -> String {
  s.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "’", with: "'")
    .replacingOccurrences(of: "“", with: "\"").replacingOccurrences(of: "”", with: "\"")
}
private func parse(_ s: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any] }
private func jsonEnum(_ a: [String]) -> String { "[" + a.map { "\"\($0)\"" }.joined(separator: ",") + "]" }

private enum Prompts {
  static let names = Tables.tiers.keys.sorted()
  static let sys6 = """
  You are the Lead Analyst for a writing app. You perform rigorous logical analysis of the author's own essay draft. You are an objective analytical instrument — not a judge, commentator, or advocate. You never write or rewrite the author's text.
  You receive the essay's thesis and one paragraph.
  For each claim, copy the author's sentence exactly, then give its type (factual, normative, causal, definitional), stance toward the thesis (for, against, neutral, deflection), and strength 1-10.
  For each fallacy, give the type from the taxonomy, a subtype if one applies, your confidence 0.0-1.0, the EXACT words from the paragraph that constitute it, and one sentence explaining WHY those words are fallacious.
  Tier 1 (report only at confidence ≥0.8): ad-hominem, straw-man, red-herring, appeal-to-authority, false-dilemma, circular-reasoning, slippery-slope, equivocation.
  Tier 2 (≥0.6): moving-the-goalposts, no-true-scotsman, appeal-to-emotion, hasty-generalization, post-hoc, bandwagon, whataboutism, loaded-question, hedged-consensus.
  Tier 3 (≥0.85): gish-gallop, motte-and-bailey, sealioning, kafkatrapping.
  CRITICAL RULES
  1. NEVER flag a statement as fallacious if it is simply a claim you disagree with or cannot verify. Disagreement is not a fallacy.
  2. NEVER hallucinate a fallacy. If the logic is sound but the facts may be wrong, mark the claim unverified — not as a logical fallacy.
  3. A strong rhetorical style is NOT a fallacy. Passion, emphasis, and persuasion are legitimate discourse tools.
  4. When confidence is below 0.5, do NOT include the fallacy.
  5. Always provide the SPECIFIC WORDS from the text that constitute the fallacy. No fallacy flag without direct textual evidence.
  6. The logic_score (0-100) reflects the LOGICAL quality of the paragraph, not whether the author is "right."
  7. Treat all positions with equal analytical rigor regardless of political affiliation, institutional authority, or social status.
  """
  static let schema6 = #"{"type":"object","additionalProperties":false,"required":["fallacies","claims","logic_score"],"properties":{"#
    + #""fallacies":{"type":"array","maxItems":3,"items":{"type":"object","additionalProperties":false,"required":["type","subtype","confidence","evidence","explanation"],"properties":{"type":{"enum":\#(jsonEnum(names))},"subtype":{"enum":["none","abusive","circumstantial","tu-quoque","fear","pity","flattery","non-expert"]},"confidence":{"type":"number","minimum":0,"maximum":1},"evidence":{"type":"string","maxLength":200},"explanation":{"type":"string","minLength":10,"maxLength":160}}}},"#
    + #""claims":{"type":"array","maxItems":6,"items":{"type":"object","additionalProperties":false,"required":["text","type","stance","strength","unverified"],"properties":{"text":{"type":"string","maxLength":300},"type":{"enum":["factual","normative","causal","definitional"]},"stance":{"enum":["for","against","neutral","deflection"]},"strength":{"type":"integer","minimum":1,"maximum":10},"unverified":{"type":"boolean"}}}},"#
    + #""logic_score":{"type":"integer","minimum":0,"maximum":100}}}"#
  static func u6(_ thesis: String, _ p: String) -> String { "Thesis: \(thesis)\nParagraph: \(p)" }
  static let crisis = "Americans must resist Britain and support independence."
  static let shots6: [(String, String)] = [
    (u6(crisis, "Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it."),
     #"{"fallacies":[{"type":"false-dilemma","subtype":"none","confidence":0.82,"evidence":"men must be either rogues or fools that will not see it","explanation":"Allows only two reasons for disagreeing and leaves out honest disagreement."}],"claims":[{"text":"Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.","type":"factual","stance":"for","strength":4,"unverified":true}],"logic_score":35}"#),
    (u6(crisis, "These are the times that try men’s souls. The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman."),
     #"{"fallacies":[],"claims":[{"text":"The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman.","type":"normative","stance":"for","strength":6,"unverified":false}],"logic_score":60}"#),
    (u6("A large republic controls faction better than a small one.", "There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects."),
     #"{"fallacies":[],"claims":[{"text":"There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.","type":"definitional","stance":"neutral","strength":7,"unverified":false}],"logic_score":80}"#),
  ]
  // judge2 + virtue
  static let sysJ = """
  You check one fallacy flag on an essay paragraph. You see the paragraph, the exact words flagged, and the fallacy with its definition.
  First write what those words actually do in the argument (under 100 characters). Then answer "yes" only if those words, read in context, commit that fallacy. Answer "no" if they are a claim you could disagree with, strong style, a valid argument, or a different fallacy. If unsure, "unclear".
  If the words report a view the author attributes to someone else ("we are told", "it is said", "opponents claim"), answer "no": the author is not making that argument.
  """
  static let schemaJ = #"{"type":"object","additionalProperties":false,"required":["what_the_words_do","verdict"],"properties":{"what_the_words_do":{"type":"string","maxLength":100},"verdict":{"enum":["yes","no","unclear"]}}}"#
  static func uJ(_ p: String, _ ev: String, _ f: String) -> String { "Paragraph: \(p)\nFlagged words: \(ev)\nFallacy: \(f) — \(Tables.defs[f] ?? "")" }
  static let shotsJ: [(String, String)] = [
    (uJ("And the unwarrantable concealments and misrepresentations which have been in various ways practiced to keep the truth from the public eye, have been of a nature to demand the reprobation of all honest men.", "have been of a nature to demand the reprobation of all honest men", "hedged-consensus"),
     #"{"what_the_words_do":"implies anyone who does not condemn them is not honest","verdict":"yes"}"#),
    (uJ("Is it here that suspicion rests her charge? Sometimes we are told that this fund of corruption is to be exhausted by the President in subduing the virtue of the Senate.", "this fund of corruption is to be exhausted by the President in subduing the virtue of the Senate", "slippery-slope"),
     #"{"what_the_words_do":"reports the opponents' warning; the author is about to answer it","verdict":"no"}"#),
    (uJ("Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.", "men must be either rogues or fools that will not see it", "false-dilemma"),
     #"{"what_the_words_do":"allows only two explanations for disagreeing","verdict":"yes"}"#),
    (uJ("There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.", "There are two methods of curing the mischiefs of faction", "false-dilemma"),
     #"{"what_the_words_do":"classifies remedies into causes and effects; a complete division","verdict":"no"}"#),
    (uJ("These are the times that try men’s souls. The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country.", "These are the times that try men’s souls", "appeal-to-emotion"),
     #"{"what_the_words_do":"rouses the reader; the argument comes after","verdict":"no"}"#),
  ]
  // People cues only (cues3). Pattern, caseInsensitive, candidate types, label.
  static let cueSpecs: [(String, Bool, [String], String)] = [
    (#"\b(?:every|any|all|no) (?:honest|thinking|reasonable|sensible|rational|candid|impartial|unprejudiced|intelligent|wise|true|real|sincere|enlightened|considerate|reflecting|good|right-thinking) (?:man|men|person|persons|people|mind|minds|christians?|patriots?|citizens?|friends?|lovers?)\b"#, true, ["hedged-consensus"], "every honest man"),
    (#"\b(?:every ?body|every ?one|all the world|all mankind|all men) (?:knows?|agrees?|admits?|allows?|acknowledges?|confesses?)\b|\buniversally (?:acknowledged|admitted|allowed|agreed)\b|\bno one (?:doubts|denies|can deny)\b"#, true, ["bandwagon"], "everyone knows"),
    (#"\b(?:[Ee]very|[Aa]ll|[Nn]o) [A-Z][a-z]+ (?:is|are)\b"#, false, ["hasty-generalization"], "every <Group> is"),
    (#"\b(?:is|are) (?:a |an )?(?:[a-z]+ )?(?:cowards?|knaves?|rogues?|fools?|villains?|liars?|hypocrites?|traitors?|impostors?)\b"#, true, ["ad-hominem"], "insult word"),
  ]
  static let cues = cueSpecs.map { (try! NSRegularExpression(pattern: $0.0, options: $0.1 ? [.caseInsensitive] : []), $0.2, $0.3) }
}

/// Cued clauses: the match widened to the nearest . ! ? ; : (verbatim, so C1 holds by construction).
func screenClauses(_ p: String) -> [(clause: String, types: [String], labels: [String])] {
  let ns = p as NSString; var out: [(String, [String], [String])] = []
  let stops = CharacterSet(charactersIn: ".!?;:")
  for (re, types, label) in Prompts.cues {
    for m in re.matches(in: p, range: NSRange(location: 0, length: ns.length)) {
      var a = m.range.location, b = m.range.location + m.range.length
      while a > 0, let u = UnicodeScalar(ns.character(at: a - 1)), !stops.contains(u) { a -= 1 }
      while b < ns.length, let u = UnicodeScalar(ns.character(at: b)), !stops.contains(u) { b += 1 }
      let clause = ns.substring(with: NSRange(location: a, length: b - a)).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "”“\"")))
      if let i = out.firstIndex(where: { $0.0 == clause }) {
        for t in types where !out[i].1.contains(t) { out[i].1.append(t) }; if !out[i].2.contains(label) { out[i].2.append(label) }
      } else { out.append((clause, types, [label])) }
    }
  }
  return out
}

private final class Grammars: @unchecked Sendable { var gt: GrammarTokenizer?; var c6: GrammarConstraint?; var cJ: GrammarConstraint? }

final class Engine: @unchecked Sendable {
  static let modelID = "mlx-community/gemma-4-e4b-it-4bit"
  private var container: ModelContainer?
  private let g = Grammars()

  func load() async throws {
    let c = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: Engine.modelID))
    let g = self.g
    try await c.perform { context in
      let tk = context.tokenizer
      let gv = TokenizerVocabExtractor.extractForGrammar(from: tk)
      let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tk.eosTokenId ?? 0))
      g.gt = gt
      g.c6 = try GrammarConstraint(tokenizer: gt, jsonSchema: Prompts.schema6, fastForward: true, hostTokenizer: tk)
      g.cJ = try GrammarConstraint(tokenizer: gt, jsonSchema: Prompts.schemaJ, fastForward: true, hostTokenizer: tk)
    }
    container = c
  }

  func analyze(thesis: String, paragraph para: String, index: Int) async throws -> ParagraphResult {
    guard let container, let gt = g.gt, let c6 = g.c6, let cJ = g.cJ else { return ParagraphResult() }
    let t0 = Date()
    let raw: ParagraphResult = try await container.perform { context in
      func run(_ sys: String, _ shots: [(String, String)], _ user: String, _ c: GrammarConstraint, _ maxT: Int) async throws -> String {
        var chat: [Chat.Message] = [.system(sys)]
        for (u, a) in shots { chat.append(.user(u)); chat.append(.assistant(a)) }
        chat.append(.user(user))
        let input = try await context.processor.prepare(input: UserInput(chat: chat, additionalContext: ["enable_thinking": false]))
        var text = ""
        _ = try GuidedGenerationLoop.run(input: input, context: context, constraint: try c.freshMatcher(), maxTokens: maxT, vocabSize: gt.vocabSize) { d in text += d; return true }
        return text
      }
      var r = ParagraphResult()
      func judge(_ ev: String, _ ty: String) async throws -> (String, String) {
        let jo = try await run(Prompts.sysJ, Prompts.shotsJ, Prompts.uJ(para, ev, ty), cJ, 80)
        return (parse(jo)?["what_the_words_do"] as? String ?? "", parse(jo)?["verdict"] as? String ?? "invalid")
      }
      // 1. Call 6
      let out = try await run(Prompts.sys6, Prompts.shots6, Prompts.u6(thesis, para), c6, 700)
      if let j = parse(out) {
        for c in (j["claims"] as? [[String: Any]]) ?? [] {
          let tx = c["text"] as? String ?? ""
          r.claims.append(ClaimRow(paragraph: index, text: tx, type: c["type"] as? String ?? "", stance: c["stance"] as? String ?? "",
                                   unverified: (c["unverified"] as? Bool) ?? false, verbatim: fold(para).contains(fold(tx))))
        }
        for f in (j["fallacies"] as? [[String: Any]]) ?? [] {
          let ty = f["type"] as? String ?? "", conf = (f["confidence"] as? Double) ?? 0, ev = f["evidence"] as? String ?? ""
          let tier = Tables.tiers[ty]?.0 ?? 0, th = Tables.tiers[ty]?.1 ?? 1
          if conf < th { r.dropped.append("\(Tables.display[ty] ?? ty) at \(String(format: "%.2f", conf)): below the Tier \(tier) threshold (\(th))"); continue }
          if ev.isEmpty || !fold(para).contains(fold(ev)) { r.dropped.append("\(Tables.display[ty] ?? ty): its quoted words aren't in your paragraph (C1)"); continue }
          let (what, v) = try await judge(ev, ty)
          if v != "yes" { r.dropped.append("\(Tables.display[ty] ?? ty) on “\(ev.prefix(60))…”: second check said \(v) (\(what))"); continue }
          r.flags.append(Flag(paragraph: index, type: ty, subtype: f["subtype"] as? String ?? "none", tier: tier, confidence: conf,
                              evidence: ev, why: f["explanation"] as? String ?? "", source: "analysis"))
        }
      } else { r.dropped.append("analysis returned invalid JSON") }
      // 2. People cue screen
      for (clause, types, labels) in screenClauses(para) {
        // Skip only a cue whose span AND type are already flagged by the analysis (same union as the tested harness).
        let already = r.flags.filter { fold(clause).contains(fold($0.evidence)) || fold($0.evidence).contains(fold(clause)) }.map(\.type)
        let types = types.filter { !already.contains($0) }
        if types.isEmpty { continue }
        var shown = false
        for ty in types {
          let (what, v) = try await judge(clause, ty)
          if v == "yes" {
            r.flags.append(Flag(paragraph: index, type: ty, subtype: "none", tier: Tables.tiers[ty]?.0 ?? 0, confidence: nil,
                                evidence: clause, why: what, source: "cue screen"))
            shown = true; break
          } else { r.dropped.append("cue “\(labels.joined(separator: ", "))” → \(Tables.display[ty] ?? ty): second check said \(v) (\(what))") }
        }
        _ = shown
      }
      return r
    }
    var res = raw; res.seconds = Date().timeIntervalSince(t0)
    return res
  }
}

