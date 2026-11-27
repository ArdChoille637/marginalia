import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import MLXGuidedGeneration
import HuggingFace
import Tokenizers

let id = "mlx-community/Qwen3.5-4B-4bit"
let container = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: id))

let rules = """
You are a line editor. You never write new content and never rewrite whole sentences. \
Given one sentence, flag at most 2 short spans with a real problem: stacked hedges, a long subject before the main verb, \
or a needlessly repeated word. For each span give 1-3 DIFFERENT replacements for that span only. \
If the sentence is fine, return an empty edits list. Most sentences are fine.
"""
let schema = #"""
{"type":"object","properties":{"edits":{"type":"array","maxItems":2,"items":{"type":"object","properties":{
 "category":{"type":"string","enum":["stacked_hedges","buried_verb","repetition"]},
 "original":{"type":"string","maxLength":160},
 "options":{"type":"array","minItems":1,"maxItems":3,"items":{"type":"string","maxLength":160}}},
 "required":["category","original","options"],"additionalProperties":false}}},
 "required":["edits"],"additionalProperties":false}
"""#
let shots: [Chat.Message] = [
  .system(rules),
  .user("Sentence: The rain stopped at noon."),
  .assistant(#"{"edits":[]}"#),
  .user("Sentence: It seemed to her that perhaps the house might possibly be empty."),
  .assistant(#"{"edits":[{"category":"stacked_hedges","original":"perhaps the house might possibly be","options":["the house might be","perhaps the house was"]}]}"#),
  .user("Sentence: He opened the box and the box was empty."),
  .assistant(#"{"edits":[{"category":"repetition","original":"and the box was","options":["and it was"]}]}"#),
  .user("Sentence: She walked to the door and opened it."),
  .assistant(#"{"edits":[]}"#),
]
let sentences = [
  "The letter that Agnes had carried folded in her coat pocket since the morning of the funeral was, she thought, perhaps not entirely meant for her.",
  "He hit the man until the man stopped moving, and then, he thought, perhaps he had gone a little too far.",
  "She set it on the table between them.",
  "The kettle had boiled dry before either of them noticed.",
  "It is important to note that the report that the committee that met on Tuesday wrote was, I think, somewhat possibly late."
]

let results: [(String, Double, Int)] = try await container.perform { context in
  let tok = context.tokenizer
  let gv = TokenizerVocabExtractor.extractForGrammar(from: tok)
  let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tok.eosTokenId ?? 0))
  let tc = Date()
  let constraint = try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: tok)
  print(String(format: "grammar compile: %.2f s", Date().timeIntervalSince(tc)))
  var out: [(String, Double, Int)] = []
  for s in sentences {
    let input = try await context.processor.prepare(input: UserInput(
      chat: shots + [.user("Sentence: \(s)")], additionalContext: ["enable_thinking": false]))
    var text = ""
    let t = Date()
    let n = try GuidedGenerationLoop.run(input: input, context: context, constraint: try constraint.freshMatcher(),
                                         maxTokens: 300, vocabSize: gt.vocabSize) { d in text += d; return true }
    out.append((text, Date().timeIntervalSince(t), n))
  }
  return out
}
for (i, r) in results.enumerated() {
  print(String(format: "\n--- #%d  %.2f s  %d tokens", i + 1, r.1, r.2))
  print(r.0)
  if let d = r.0.data(using: .utf8), (try? JSONSerialization.jsonObject(with: d)) != nil { print("[valid JSON]") } else { print("[INVALID JSON]") }
}
