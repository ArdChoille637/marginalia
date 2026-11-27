import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

let id = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "mlx-community/Qwen3.5-4B-4bit"
print("model:", id)
let t0 = Date()
let container = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: id))
print(String(format: "load (incl. download if needed): %.1f s", Date().timeIntervalSince(t0)))

let rules = """
You are a line editor. You never write new content. Given one sentence, flag at most 2 spans \
(stacked hedges, or a long subject before the main verb) and give 1-2 replacements for each span only. \
Reply ONLY with JSON: {"edits":[{"original":"exact substring","options":["replacement"]}]}
"""

let sentences = [
  "The letter that Agnes had carried folded in her coat pocket since the morning of the funeral was, she thought, perhaps not entirely meant for her.",
  "He hit the man until the man stopped moving, and then, he thought, perhaps he had gone a little too far.",
  "She set it on the table between them."
]
for s in sentences {
  let session = ChatSession(container, instructions: rules,
                            generateParameters: GenerateParameters(maxTokens: 220, temperature: 0.0),
                            additionalContext: ["enable_thinking": false])
  let t = Date()
  let out = try await session.respond(to: "Sentence: \(s)")
  print(String(format: "\n--- %.2f s", Date().timeIntervalSince(t)))
  print(out)
}
