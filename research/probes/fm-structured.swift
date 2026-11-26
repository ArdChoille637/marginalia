import Foundation
import FoundationModels

let permissive = CommandLine.arguments.count > 2
let model = permissive ? SystemLanguageModel(guardrails: .permissiveContentTransformations) : SystemLanguageModel.default
print("guardrails:", permissive ? "permissive" : "default")
print("availability:", model.availability)
guard case .available = model.availability else { exit(1) }

// Schema built at runtime (no @Generable macro needed).
let edit = DynamicGenerationSchema(
    name: "Edit",
    properties: [
        .init(name: "original", description: "Exact substring copied from the sentence", schema: DynamicGenerationSchema(type: String.self)),
        .init(name: "options", description: "1 to 3 replacements for that substring only",
              schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: String.self), minimumElements: 1, maximumElements: 3))
    ])
let list = DynamicGenerationSchema(
    name: "EditList",
    properties: [
        .init(name: "edits", description: "Edits; may be empty",
              schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(referenceTo: "Edit"), minimumElements: 0, maximumElements: 3))
    ])
let schema = try GenerationSchema(root: list, dependencies: [edit])

let sentence = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "The report that the committee had prepared over several long months of careful review was, I think, perhaps not entirely finished."
let session = LanguageModelSession(model: model, instructions: "You are a line editor. Never add new content. Only flag a span of the sentence and give short replacements for that span.")
let t0 = Date()
do {
    let r = try await session.respond(to: "Sentence: \(sentence)\nFlag stacked hedges or a buried main verb.", schema: schema)
    print(String(format: "seconds: %.2f", Date().timeIntervalSince(t0)))
    let edits = try r.content.value([GeneratedContent].self, forProperty: "edits")
    for e in edits {
        let o = try e.value(String.self, forProperty: "original")
        print("ORIGINAL:", o, "| found verbatim:", sentence.contains(o))
        for opt in try e.value([String].self, forProperty: "options") { print("   ->", opt) }
    }
    // second call, same session: warm latency
    let t1 = Date()
    _ = try await session.respond(to: "Sentence: She set it on the table between them.\nFlag stacked hedges or a buried main verb.", schema: schema)
    print(String(format: "warm seconds: %.2f", Date().timeIntervalSince(t1)))
} catch {
    print("error:", error)
}
