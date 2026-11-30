import Foundation

/// The two model calls essay review needs. The MLX engine implements this; tests use a fake.
public protocol EssayModel: Sendable {
  /// Call 6 (Lead Analyst): raw JSON matching `EssayPrompts.schema6`.
  func analyze(thesis: String, paragraph: String) async throws -> String
  /// Second-pass judge: raw JSON matching `EssayPrompts.schemaJ`.
  func judge(paragraph: String, words: String, type: String) async throws -> String
}

public enum EssayPipeline {
  /// Changes whenever prompts, tables or rules change, so cached results are never reused across versions.
  public static let version = "essay-1 c6+screen judge2 virtue cues3 (2026-11-29)"

  /// One paragraph through the tested pipeline. The model only proposes; every rule here is code (SPEC §2).
  public static func run(model: EssayModel, thesis: String, paragraph para: String, index: Int) async throws -> ParagraphResult {
    let t0 = Date()
    var r = ParagraphResult()
    let fp = fold(para)

    func judge(_ ev: String, _ ty: String) async throws -> (what: String, verdict: String) {
      let j = parse(try await model.judge(paragraph: para, words: ev, type: ty))
      return (j?["what_the_words_do"] as? String ?? "", j?["verdict"] as? String ?? "invalid")
    }
    func name(_ ty: String) -> String { EssayTables.display[ty] ?? ty }

    // 1. Call 6 → C3 (known type) → tier threshold → C1 exact words → second-pass judge
    if let j = parse(try await model.analyze(thesis: thesis, paragraph: para)) {
      for c in (j["claims"] as? [[String: Any]]) ?? [] {
        let tx = c["text"] as? String ?? ""
        r.claims.append(EssayClaim(paragraph: index, text: tx, type: c["type"] as? String ?? "", stance: c["stance"] as? String ?? "",
                                   strength: c["strength"] as? Int ?? 0, unverified: (c["unverified"] as? Bool) ?? false,
                                   verbatim: !tx.isEmpty && fp.contains(fold(tx))))
      }
      r.logicScore = j["logic_score"] as? Int
      for f in (j["fallacies"] as? [[String: Any]]) ?? [] {
        let ty = f["type"] as? String ?? "", conf = (f["confidence"] as? Double) ?? 0, ev = f["evidence"] as? String ?? ""
        guard let (tier, th) = EssayTables.tiers[ty] else { r.dropped.append("unknown fallacy type \"\(ty)\" (C3)"); continue }
        if conf < 0.5 || conf < th {
          r.dropped.append("\(name(ty)) at \(String(format: "%.2f", conf)): below the Tier \(tier) threshold (\(th))"); continue
        }
        if ev.trimmingCharacters(in: .whitespaces).isEmpty || !fp.contains(fold(ev)) {
          r.dropped.append("\(name(ty)): its quoted words aren't in your paragraph (C1)"); continue
        }
        let (what, v) = try await judge(ev, ty)
        if v != "yes" { r.dropped.append("\(name(ty)) on “\(ev.prefix(60))…”: second check said \(v) (\(what))"); continue }
        r.flags.append(EssayFlag(paragraph: index, type: ty, subtype: f["subtype"] as? String ?? "none", tier: tier, confidence: conf,
                                 evidence: ev, why: f["explanation"] as? String ?? "", source: "analysis"))
      }
    } else {
      r.dropped.append("the analysis returned invalid JSON")
    }

    // 2. People cue screen: rules pick the verbatim clause, the same judge decides.
    for (clause, types, labels) in screenClauses(para) {
      // Skip only a cue whose span AND type the analysis already flagged (same union as the tested harness).
      let already = r.flags.filter { fold(clause).contains(fold($0.evidence)) || fold($0.evidence).contains(fold(clause)) }.map(\.type)
      for ty in types where !already.contains(ty) {
        let (what, v) = try await judge(clause, ty)
        if v == "yes" {
          r.flags.append(EssayFlag(paragraph: index, type: ty, subtype: "none", tier: EssayTables.tiers[ty]?.tier ?? 0, confidence: nil,
                                   evidence: clause, why: what, source: "cue screen"))
          break
        }
        r.dropped.append("cue “\(labels.joined(separator: ", "))” → \(name(ty)): second check said \(v) (\(what))")
      }
    }
    r.seconds = Date().timeIntervalSince(t0)
    return r
  }

  private static func parse(_ s: String) -> [String: Any]? {
    (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any]
  }
}
