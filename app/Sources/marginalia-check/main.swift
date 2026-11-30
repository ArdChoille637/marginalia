// marginalia-check: the app's essay pipeline, headless, on one Markdown file.
//   marginalia-check <file.md> [--thesis "…"]
// Same code path as Review in the app (MarginaliaKit pipeline + Gemma engine). No cache, no database.
import Foundation
import MarginaliaEngine
import MarginaliaKit

var args = Array(CommandLine.arguments.dropFirst())

// marginalia-check --same-topic <folder> "<sentence>": the same-topic view, headless (no database).
// marginalia-check --pair "<a>" "<b>": one cosine score, to compare with the probe.
if args.first == "--pair", args.count == 3 {
  let e = QwenEmbedder(); try await e.load()
  let v = try await e.embed([args[1], args[2]])
  print(String(format: "cosine %.3f", SameTopic.cosine(v[0], v[1]))); exit(0)
}
if args.first == "--same-topic", args.count == 3 {
  let ws = Workspace(root: URL(fileURLWithPath: args[1], isDirectory: true))
  var pool: [TopicSentence] = []
  for f in try ws.list() { if let t = try? ws.read(f).text { pool += SameTopic.candidates(doc: f.relativePath, text: t) } }
  let e = QwenEmbedder()
  let t0 = Date(); try await e.load()
  print(String(format: "loaded %@ in %.1f s; %d sentences", SameTopic.modelID, Date().timeIntervalSince(t0), pool.count))
  var mem: [String: [Float]] = [:]
  let t1 = Date()
  let vs = try await SameTopic.vectors(for: pool + [TopicSentence(doc: "", paragraph: -1, text: args[2])], memory: &mem, db: nil, embedder: e)
  print(String(format: "embedded in %.1f s", Date().timeIntervalSince(t1)))
  let q = mem[SameTopic.key(args[2])]!
  let all = SameTopic.nearest(to: q, claimText: args[2], doc: "", paragraph: -1, pool: vs, cutoff: -1, limit: 8)
  for h in all { print(String(format: "  %.3f %@ %@ ¶%d “%@”", h.score, h.score >= SameTopic.cutoff ? "SHOWN" : "below", h.sentence.doc, h.sentence.paragraph + 1, h.sentence.text)) }
  exit(0)
}
var thesis: String?
if let i = args.firstIndex(of: "--thesis"), i + 1 < args.count { thesis = args[i + 1]; args.removeSubrange(i...(i + 1)) }
guard let path = args.first, let doc = try? String(contentsOfFile: path, encoding: .utf8) else {
  FileHandle.standardError.write(Data("usage: marginalia-check <file.md> [--thesis \"…\"]\n".utf8)); exit(2)
}
guard let th = thesis ?? frontMatterThesis(doc) else {
  FileHandle.standardError.write(Data("no thesis: pass --thesis or add `thesis:` front matter\n".utf8)); exit(2)
}

let model = GemmaEssayModel()
let t0 = Date()
try await model.load()
print(String(format: "loaded %@ in %.1f s", GemmaEssayModel.modelID, Date().timeIntervalSince(t0)))
let paras = essayParagraphs(doc)
print("thesis: \(th)\nparagraphs: \(paras.count)\n")
var total = 0
var allClaims: [EssayClaim] = []
let t1 = Date()
for p in paras {
  let r = try await EssayPipeline.run(model: model, thesis: th, paragraph: p.text, index: p.index)
  print(String(format: "¶%d (%.1f s): %d flag(s), %d claim(s), %d dropped", p.index + 1, r.seconds, r.flags.count, r.claims.count, r.dropped.count))
  for f in r.flags {
    let conf = f.confidence.map { String(format: "%.2f", $0) } ?? "rule"
    let anchored = locate(f.evidence, in: doc, near: p.range) != nil ? "" : "  [NOT FOUND IN FILE]"
    print("  FLAG \(f.displayName) [T\(f.tier) \(conf) \(f.source)] “\(f.evidence)”\(anchored)")
  }
  for c in r.claims {
    let sup = support(for: c, paragraphText: p.text).map { "\($0.kind) “\($0.quote)”" }
    print("  CLAIM [\(c.type) · \(c.stance)\(c.unverified ? " · unverified" : "")\(c.verbatim ? "" : " · NOT VERBATIM")] “\(c.text)”")
    print("    support: \(sup.isEmpty ? "none found" : sup.joined(separator: " | "))")
  }
  allClaims += r.claims
  for d in r.dropped { print("  dropped: \(d)") }
  total += r.flags.count
}
print(String(format: "\n%d flags in %.0f s", total, Date().timeIntervalSince(t1)))
print("\ncoverage:")
for n in coverageNotes(claims: allClaims, paragraphs: paras.map(\.text)) {
  print("  \(n.text)\(n.quote.map { " ¶\((n.paragraph ?? 0) + 1) “\($0)”" } ?? "")")
}
