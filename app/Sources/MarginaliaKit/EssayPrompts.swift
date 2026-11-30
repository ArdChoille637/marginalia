import Foundation

// The tested prompts, copied verbatim from the live demo (research/probes/live-demo, harness config
// `c6 screen judge2 virtue cues3`). Change them only with a new test run (docs/PROMPTS.md).

func jsonEnum(_ a: [String]) -> String { "[" + a.map { "\"\($0)\"" }.joined(separator: ",") + "]" }

public enum EssayPrompts {
  public static let names = EssayTables.tiers.keys.sorted()
  public static let sys6 = """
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
  public static let schema6 = #"{"type":"object","additionalProperties":false,"required":["fallacies","claims","logic_score"],"properties":{"#
    + #""fallacies":{"type":"array","maxItems":3,"items":{"type":"object","additionalProperties":false,"required":["type","subtype","confidence","evidence","explanation"],"properties":{"type":{"enum":\#(jsonEnum(names))},"subtype":{"enum":["none","abusive","circumstantial","tu-quoque","fear","pity","flattery","non-expert"]},"confidence":{"type":"number","minimum":0,"maximum":1},"evidence":{"type":"string","maxLength":200},"explanation":{"type":"string","minLength":10,"maxLength":160}}}},"#
    + #""claims":{"type":"array","maxItems":6,"items":{"type":"object","additionalProperties":false,"required":["text","type","stance","strength","unverified"],"properties":{"text":{"type":"string","maxLength":300},"type":{"enum":["factual","normative","causal","definitional"]},"stance":{"enum":["for","against","neutral","deflection"]},"strength":{"type":"integer","minimum":1,"maximum":10},"unverified":{"type":"boolean"}}}},"#
    + #""logic_score":{"type":"integer","minimum":0,"maximum":100}}}"#
  public static func u6(_ thesis: String, _ p: String) -> String { "Thesis: \(thesis)\nParagraph: \(p)" }
  public static let crisis = "Americans must resist Britain and support independence."
  public static let shots6: [(String, String)] = [
    (u6(crisis, "Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it."),
     #"{"fallacies":[{"type":"false-dilemma","subtype":"none","confidence":0.82,"evidence":"men must be either rogues or fools that will not see it","explanation":"Allows only two reasons for disagreeing and leaves out honest disagreement."}],"claims":[{"text":"Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.","type":"factual","stance":"for","strength":4,"unverified":true}],"logic_score":35}"#),
    (u6(crisis, "These are the times that try men’s souls. The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman."),
     #"{"fallacies":[],"claims":[{"text":"The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman.","type":"normative","stance":"for","strength":6,"unverified":false}],"logic_score":60}"#),
    (u6("A large republic controls faction better than a small one.", "There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects."),
     #"{"fallacies":[],"claims":[{"text":"There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.","type":"definitional","stance":"neutral","strength":7,"unverified":false}],"logic_score":80}"#),
  ]
  // judge2 + virtue
  public static let sysJ = """
  You check one fallacy flag on an essay paragraph. You see the paragraph, the exact words flagged, and the fallacy with its definition.
  First write what those words actually do in the argument (under 100 characters). Then answer "yes" only if those words, read in context, commit that fallacy. Answer "no" if they are a claim you could disagree with, strong style, a valid argument, or a different fallacy. If unsure, "unclear".
  If the words report a view the author attributes to someone else ("we are told", "it is said", "opponents claim"), answer "no": the author is not making that argument.
  """
  public static let schemaJ = #"{"type":"object","additionalProperties":false,"required":["what_the_words_do","verdict"],"properties":{"what_the_words_do":{"type":"string","maxLength":100},"verdict":{"enum":["yes","no","unclear"]}}}"#
  public static func uJ(_ p: String, _ ev: String, _ f: String) -> String { "Paragraph: \(p)\nFlagged words: \(ev)\nFallacy: \(f) — \(EssayTables.defs[f] ?? "")" }
  public static let shotsJ: [(String, String)] = [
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
}
