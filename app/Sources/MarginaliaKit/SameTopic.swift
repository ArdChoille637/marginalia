import CryptoKit
import Foundation

/// Slice 4, "You also wrote about this" (research/19 round 3). When you select a claim, the margin shows your other
/// sentences on the same topic, from any file in the folder. **No verdict**: the app never says whether they agree or
/// conflict. That judgment is yours. Retrieval only: Qwen3-Embedding 0.6B, cosine similarity, a strict cutoff.
public enum SameTopic {
  public static let modelID = "mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ"
  /// The probe's instruction, the same on both sides (a symmetric task). Changing it invalidates every cached vector.
  public static let instruction = "Instruct: Find sentences by the same author that discuss the same topic\nQuery: "
  /// Strict cutoff, chosen by Michael 2026-11-29: on Paine, matches at or above 0.67 were 77% same-topic, 0% unrelated,
  /// and a match came up for about 30% of claims (research/19, round 3, option d2).
  public static let cutoff: Float = 0.67
  public static let maxShown = 3
  /// Same filter shape as the probe (8–40 words there), widened a little for modern prose.
  public static let wordRange = 8...60

  /// Cache key for one sentence's vector: model + instruction + the exact text.
  public static func key(_ text: String) -> String {
    let h = SHA256.hash(data: Data("\(modelID)\u{1F}\(instruction)\u{1F}\(text)".utf8))
    return h.map { String(format: "%02x", $0) }.joined()
  }

  /// Sentences in one document that can be shown as matches: complete statements, not headings, lists of links or questions.
  public static func candidates(doc: String, text: String) -> [TopicSentence] {
    var out: [TopicSentence] = []
    for p in essayParagraphs(text) {
      for s in sentences(p.text) {
        let t = s.text
        let n = t.split(whereSeparator: { $0.isWhitespace }).count
        guard wordRange.contains(n), !t.hasPrefix("#"), !t.hasSuffix("?"), !t.contains("](") else { continue }
        out.append(TopicSentence(doc: doc, paragraph: p.index, text: t))
      }
    }
    return out
  }

  /// The closest sentences at or above the cutoff, best first. Skips the claim's own paragraph and repeats of the claim.
  public static func nearest(to query: [Float], claimText: String, doc: String, paragraph: Int,
                             pool: [(TopicSentence, [Float])], cutoff: Float = cutoff, limit: Int = maxShown) -> [TopicMatch] {
    let fc = fold(claimText)
    var seen = Set<String>()
    var hits: [TopicMatch] = []
    for (s, v) in pool {
      if s.doc == doc && s.paragraph == paragraph { continue }
      let fs = fold(s.text)
      if fs == fc || fs.contains(fc) || fc.contains(fs) { continue }
      let c = cosine(query, v)
      if c >= cutoff, seen.insert("\(s.doc)|\(fs)").inserted { hits.append(TopicMatch(sentence: s, score: c)) }
    }
    return Array(hits.sorted { $0.score > $1.score }.prefix(limit))
  }

  public static func cosine(_ a: [Float], _ b: [Float]) -> Float {
    guard a.count == b.count, !a.isEmpty else { return 0 }
    var d: Float = 0, na: Float = 0, nb: Float = 0
    for i in a.indices { d += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return na > 0 && nb > 0 ? d / (na.squareRoot() * nb.squareRoot()) : 0
  }
}

/// One of your sentences, where it lives.
public struct TopicSentence: Hashable, Sendable, Codable {
  /// The file's path inside the folder (DocFile.relativePath).
  public let doc: String
  public let paragraph: Int
  public let text: String
  public init(doc: String, paragraph: Int, text: String) { self.doc = doc; self.paragraph = paragraph; self.text = text }
}

public struct TopicMatch: Hashable, Sendable, Identifiable {
  public let sentence: TopicSentence
  public let score: Float
  public var id: String { "\(sentence.doc)|\(sentence.paragraph)|\(fold(sentence.text))" }
  public init(sentence: TopicSentence, score: Float) { self.sentence = sentence; self.score = score }
}

/// Turns sentences into vectors. The app's is Qwen3 on MLX; tests use a fake.
public protocol SentenceEmbedder: Sendable {
  func embed(_ texts: [String]) async throws -> [[Float]]
}

extension SameTopic {
  /// Vectors for every sentence. Uses the in-memory cache, then the database, and embeds only what's new.
  /// `progress(done, toEmbed)` is called after each batch of new sentences.
  public static func vectors(for sents: [TopicSentence], memory: inout [String: [Float]], db: AppDatabase?,
                             embedder: SentenceEmbedder, batch: Int = 64,
                             progress: (Int, Int) -> Void = { _, _ in }) async throws -> [(TopicSentence, [Float])] {
    var missing: [String] = []
    var missingKeys = Set<String>()
    for s in sents {
      let k = key(s.text)
      if memory[k] != nil || missingKeys.contains(k) { continue }
      if let v = db?.vector(k) { memory[k] = v } else { missing.append(s.text); missingKeys.insert(k) }
    }
    missing.sort { $0.utf8.count < $1.utf8.count }   // similar lengths per batch: less padding, much faster
    var done = 0
    var i = 0
    while i < missing.count {
      try Task.checkCancellation()
      let chunk = Array(missing[i..<min(i + batch, missing.count)])
      let vs = try await embedder.embed(chunk)
      for (t, v) in zip(chunk, vs) {
        let k = key(t)
        memory[k] = v
        db?.storeVector(v, key: k)
      }
      done += chunk.count; i += batch
      progress(done, missing.count)
    }
    return sents.compactMap { s in memory[key(s.text)].map { (s, $0) } }
  }
}
