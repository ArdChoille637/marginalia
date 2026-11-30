import Foundation
import HuggingFace
import MarginaliaKit
import MLX
import MLXEmbedders
import MLXHuggingFace
import MLXLMCommon
import Tokenizers

/// Qwen3-Embedding 0.6B on MLX, from ExtSSD, offline (research/19 round 3). Same settings as the probe:
/// last-token pooling with the padding mask, the shared instruction on every sentence, normalized vectors.
public final class QwenEmbedder: SentenceEmbedder, @unchecked Sendable {
  private var container: EmbedderModelContainer?
  private var eos: Int?

  public init() {}

  public var isLoaded: Bool { container != nil }

  /// The model's folder in the ExtSSD cache. The app never downloads it; if it's missing, it says so.
  public static var modelFolder: String {
    GemmaEssayModel.hubCache + "/models--" + SameTopic.modelID.replacingOccurrences(of: "/", with: "--")
  }

  public func load() async throws {
    if container != nil { return }
    setenv("HF_HUB_CACHE", GemmaEssayModel.hubCache, 1)
    setenv("HF_HUB_OFFLINE", "1", 1)
    guard FileManager.default.fileExists(atPath: GemmaEssayModel.hubCache) else { throw GemmaEssayModel.EngineError.noDrive(GemmaEssayModel.hubCache) }
    guard FileManager.default.fileExists(atPath: Self.modelFolder) else { throw Missing.model(Self.modelFolder) }
    GemmaEssayModel.trace("embedder load start")
    let c = try await EmbedderModelFactory.shared.loadContainer(from: #hubDownloader(), using: #huggingFaceTokenizerLoader(),
                                                                configuration: EmbedderRegistry.qwen3_embedding)
    // The tokenizer adds <|endoftext|> itself (checked in the probe); add it only if a future tokenizer stops doing so.
    let id = await c.perform { ctx in ctx.tokenizer.convertTokenToId("<|endoftext|>") }
    let probe = await c.perform { ctx in ctx.tokenizer.encode(text: "hello", addSpecialTokens: true) }
    eos = probe.last == id ? nil : id
    container = c
    GemmaEssayModel.trace("embedder ready")
  }

  public func embed(_ texts: [String]) async throws -> [[Float]] {
    guard let c = container else { throw GemmaEssayModel.EngineError.notLoaded }
    let eos = self.eos
    var out: [[Float]] = []
    var i = 0
    while i < texts.count {
      try Task.checkCancellation()
      let batch = Array(texts[i..<min(i + 32, texts.count)])
      let vs: [[Float]] = await c.perform { ctx in
        let ins = batch.map { (t: String) -> [Int] in
          var x = Array(ctx.tokenizer.encode(text: SameTopic.instruction + t, addSpecialTokens: true).prefix(192))
          if let eos { x.append(eos) }
          return x
        }
        let L = ins.map(\.count).max() ?? 1
        let ids = stacked(ins.map { MLXArray($0 + Array(repeating: 0, count: L - $0.count)) })
        let mask = stacked(ins.map { MLXArray(Array(repeating: true, count: $0.count) + Array(repeating: false, count: L - $0.count)) })
        let r = ctx.pooling(ctx.model(ids, positionIds: nil, tokenTypeIds: MLXArray.zeros(like: ids), attentionMask: mask),
                            mask: mask, normalize: true, applyLayerNorm: false)
        r.eval()
        return r.map { $0.asArray(Float.self) }
      }
      out += vs; i += 32
    }
    return out
  }

  public enum Missing: Error, LocalizedError {
    case model(String)
    public var errorDescription: String? {
      switch self {
      case .model(let p): return "The same-topic model isn't on ExtSSD (expected \(p)). Marginalia never downloads it by itself."
      }
    }
  }
}
