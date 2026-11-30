import Foundation
import HuggingFace
import MarginaliaKit
import MLX
import MLXGuidedGeneration
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

/// Gemma 4 E4B on MLX, read from ExtSSD, offline. Grammar-constrained output (MLXGuidedGeneration) for both calls.
/// Same model, settings and prompts as the tested harness and the live demo (ARCHITECTURE: `analyze` uses Gemma).
public final class GemmaEssayModel: EssayModel, @unchecked Sendable {
  public static let modelID = "mlx-community/gemma-4-e4b-it-4bit"
  public static let hubCache = "/Volumes/ExtSSD/Models/huggingface/hub"

  private var container: ModelContainer?
  private var gt: GrammarTokenizer?
  private var c6: GrammarConstraint?
  private var cJ: GrammarConstraint?

  public init() {}

  public var isLoaded: Bool { container != nil }

  /// Loads from ExtSSD (about 10 s). Never touches the network.
  /// Load steps go to stderr (Console), for diagnosing a stuck load.
  public static func trace(_ s: String) { FileHandle.standardError.write(Data("[engine] \(s)\n".utf8)) }

  public func load() async throws {
    if container != nil { return }
    Self.trace("load start; HF_HUB_CACHE=\(ProcessInfo.processInfo.environment["HF_HUB_CACHE"] ?? "unset") offline=\(ProcessInfo.processInfo.environment["HF_HUB_OFFLINE"] ?? "unset")")
    setenv("HF_HUB_CACHE", Self.hubCache, 1)
    setenv("HF_HUB_OFFLINE", "1", 1)
    guard FileManager.default.fileExists(atPath: Self.hubCache) else { throw EngineError.noDrive(Self.hubCache) }
    Self.trace("drive present; loading container")
    let c = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: Self.modelID))
    Self.trace("container loaded; building grammars")
    let box = GrammarBox()
    try await c.perform { context in
      let tk = context.tokenizer
      let gv = TokenizerVocabExtractor.extractForGrammar(from: tk)
      let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tk.eosTokenId ?? 0))
      box.gt = gt
      box.c6 = try GrammarConstraint(tokenizer: gt, jsonSchema: EssayPrompts.schema6, fastForward: true, hostTokenizer: tk)
      box.cJ = try GrammarConstraint(tokenizer: gt, jsonSchema: EssayPrompts.schemaJ, fastForward: true, hostTokenizer: tk)
    }
    gt = box.gt; c6 = box.c6; cJ = box.cJ
    container = c
    Self.trace("ready")
  }

  public func analyze(thesis: String, paragraph: String) async throws -> String {
    guard let c6 else { throw EngineError.notLoaded }
    return try await generate(EssayPrompts.sys6, EssayPrompts.shots6, EssayPrompts.u6(thesis, paragraph), c6, maxTokens: 700)
  }

  public func judge(paragraph: String, words: String, type: String) async throws -> String {
    guard let cJ else { throw EngineError.notLoaded }
    return try await generate(EssayPrompts.sysJ, EssayPrompts.shotsJ, EssayPrompts.uJ(paragraph, words, type), cJ, maxTokens: 80)
  }

  private func generate(_ sys: String, _ shots: [(String, String)], _ user: String, _ c: GrammarConstraint, maxTokens: Int) async throws -> String {
    guard let container, let gt else { throw EngineError.notLoaded }
    let vocab = gt.vocabSize
    return try await container.perform { context in
      var chat: [Chat.Message] = [.system(sys)]
      for (u, a) in shots { chat.append(.user(u)); chat.append(.assistant(a)) }
      chat.append(.user(user))
      let input = try await context.processor.prepare(input: UserInput(chat: chat, additionalContext: ["enable_thinking": false]))
      var text = ""
      _ = try GuidedGenerationLoop.run(input: input, context: context, constraint: try c.freshMatcher(),
                                       maxTokens: maxTokens, vocabSize: vocab) { d in text += d; return true }
      return text
    }
  }

  public enum EngineError: Error, LocalizedError {
    case notLoaded, noDrive(String)
    public var errorDescription: String? {
      switch self {
      case .notLoaded: return "The reader model isn't loaded yet."
      case .noDrive(let p): return "The reader model lives on ExtSSD (\(p)), and that drive isn't connected."
      }
    }
  }
}

private final class GrammarBox: @unchecked Sendable {
  var gt: GrammarTokenizer?
  var c6: GrammarConstraint?
  var cJ: GrammarConstraint?
}
