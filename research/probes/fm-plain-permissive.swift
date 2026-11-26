import Foundation
import FoundationModels
let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
let s = LanguageModelSession(model: model, instructions: "You are a line editor. Reply ONLY with JSON: {\"edits\":[{\"original\":\"exact substring\",\"options\":[\"replacement for that substring\"]}]}. Never add new content.")
let sentence = CommandLine.arguments[1]
let t0 = Date()
do {
  let r = try await s.respond(to: "Sentence: \(sentence)\nFlag stacked hedges or a buried main verb.")
  print(String(format: "seconds: %.2f", Date().timeIntervalSince(t0))); print(r.content)
} catch { print("error:", error) }
