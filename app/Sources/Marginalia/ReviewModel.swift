import AppKit
import MarginaliaEngine
import MarginaliaKit
import SwiftUI

/// A flag placed in the current text, ready to show.
struct PlacedFlag: Identifiable, Hashable {
  let flag: EssayFlag
  let range: NSRange
  var id: String { flag.id }
}

/// A claim found in the current text (your exact sentence), with the support found near it.
struct PlacedClaim: Identifiable, Hashable {
  let claim: EssayClaim
  let range: NSRange
  let support: [SupportCue]
  var id: String { "claim|\(claim.paragraph)|\(fold(claim.text))" }
}

/// A coverage note. The ones about a specific counterargument point to its words.
struct PlacedNote: Identifiable, Hashable {
  let note: CoverageNote
  let range: NSRange?
  var id: String { "note|\(note.kind.rawValue)|\(note.paragraph ?? -1)|\(note.quote ?? "")" }
}

/// "You also wrote about this" for one claim (slice 4). Never a verdict.
enum RelatedState: Equatable {
  case working(String)
  case done([TopicMatch])
  case failed(String)
}

enum MarginTab: String, CaseIterable, Identifiable {
  case flags, claims
  var id: String { rawValue }
}

enum Loudness: String, CaseIterable, Identifiable {
  case quiet, normal, everything
  var id: String { rawValue }
  var label: String { rawValue.capitalized }
}

/// Essay Review (SPEC §3.1, §3.3). Drafting shows nothing; Review reads paragraphs on request and shows margin cards.
@MainActor final class ReviewModel: ObservableObject {
  @Published private(set) var reviewing = false
  @Published private(set) var busy = false
  @Published private(set) var engineState: EngineState = .notLoaded
  @Published private(set) var status = ""
  @Published private(set) var placed: [PlacedFlag] = []
  @Published private(set) var inventory: [PlacedClaim] = []
  @Published private(set) var coverage: [PlacedNote] = []
  /// Which list the margin shows. Editor highlights follow it.
  @Published var tab: MarginTab = .flags { didSet { if tab != oldValue { selectedID = nil } } }
  @Published private(set) var dropped: [String] = []
  @Published private(set) var progress: (done: Int, total: Int)?
  @Published var thesis = ""
  @Published var selectedID: String? { didSet { if selectedID != oldValue { peek = nil; selectionChanged() } } }
  /// Same-topic matches per claim id, filled when you select a claim.
  @Published private(set) var related: [String: RelatedState] = [:]
  /// A same-topic sentence you opened: highlighted in the editor until you select something else.
  @Published private(set) var peek: NSRange?
  /// Where "Back" returns after opening a sentence in another file: the file and the claim you were on.
  @Published private(set) var backTo: (doc: String, title: String, claimID: String)?
  /// Bumped to ask the editor to scroll to and select the selected flag's words.
  @Published private(set) var revealToken = 0
  @Published var showDropped = false
  @Published private(set) var mutedTypes: Set<String> = []
  @Published var needsThesis = false

  enum EngineState: Equatable { case notLoaded, loading, ready, failed(String) }

  private let engine = GemmaEssayModel()
  private let embedder = QwenEmbedder()
  private var vectors: [String: [Float]] = [:]
  private var relatedTask: Task<Void, Never>?
  private var pendingPeek: String?
  private var pendingClaim: String?
  /// After Back loads a file, the editor reports its caret at the top. Ignore that, or it would clear the claim being restored.
  private var ignoreCaretUntil = Date.distantPast
  private weak var app: AppModel?
  private var results: [Int: ParagraphResult] = [:]
  private var paragraphs: [EssayParagraph] = []
  private var dismissed: Set<String> = []
  private var task: Task<Void, Never>?
  private var doc: String { app?.selected?.relativePath ?? "" }

  /// Settings → Review. Normal shows this many flags per document (SPEC §3.1: "top N, N you set").
  private var normalCount: Int { max(1, UserDefaults.standard.object(forKey: Pref.normalCount) as? Int ?? 8) }
  var loudness: Loudness {
    get { Loudness(rawValue: UserDefaults.standard.string(forKey: Pref.loudness) ?? "") ?? .normal }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: Pref.loudness); objectWillChange.send(); place() }
  }
  func settingsChanged() { if reviewing { place() } }

  init(app: AppModel) {
    self.app = app
    app.onTextChange = { [weak self] _ in self?.textChanged() }
    app.onDocumentChange = { [weak self] in self?.documentChanged() }
    documentChanged()
  }

  // MARK: Mode

  func toggle() { reviewing ? backToDrafting() : review() }

  /// ⌘; : read every paragraph that changed since its last review, then show cards.
  func review() {
    guard let app, app.selected != nil, !busy else { return }
    let text = app.text
    if thesis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      reviewing = true; needsThesis = true
      status = "Essay review needs your thesis: one sentence, in your own words."
      return
    }
    needsThesis = false
    if !reviewing { app.db?.metric("mode", doc: doc, detail: "review") }
    reviewing = true; busy = true; showDropped = false
    app.db?.setThesis(thesis, doc: doc)
    paragraphs = essayParagraphs(text)
    let th = thesis, ps = paragraphs, docID = doc, db = app.db, eng = engine
    task = Task {
      let t0 = Date()
      var fresh = 0
      results = [:]
      progress = (0, ps.count)
      for p in ps {
        if Task.isCancelled { break }
        let key = AppDatabase.cacheKey(thesis: th, paragraph: p.text)
        if let hit = db?.cached(key) {
          results[p.index] = reindexed(hit, p.index)
        } else {
          if engineState != .ready {
            await loadEngine()
            guard engineState == .ready else { break }
          }
          status = "Reading paragraph \(p.index + 1) of \(ps.count)…"
          do {
            let r = try await EssayPipeline.run(model: eng, thesis: th, paragraph: p.text, index: p.index)
            results[p.index] = r
            fresh += 1
            db?.store(r, key: key, doc: docID)
            db?.logRejections(r.dropped, doc: docID, paragraph: p.text)
            logMetrics(r, db: db, doc: docID)
          } catch {
            var r = ParagraphResult(); r.dropped = ["error: \(error.localizedDescription)"]
            results[p.index] = r
          }
        }
        progress = (p.index + 1, ps.count)
        place()
      }
      busy = false; progress = nil
      let secs = Date().timeIntervalSince(t0)
      db?.metric("review_run", value: secs, doc: docID, detail: "paragraphs=\(ps.count) read=\(fresh) cached=\(ps.count - fresh)")
      if fresh > 0 {   // hidden, for the Phase 2 recap (SPEC §3.5)
        for c in inventory { db?.metric("claim_support", doc: docID, detail: c.support.isEmpty ? "none" : c.support.map(\.kind).joined(separator: ",")) }
        for n in coverage { db?.metric("coverage_note", doc: docID, detail: n.note.kind.rawValue) }
      }
      if case .failed(let m) = engineState { status = m; return }
      let cachedNote = fresh < ps.count ? " (\(ps.count - fresh) unchanged, not re-read)" : ""
      let n = placed.count
      status = String(format: "Reviewed %d paragraph%@ in %.0f s%@ · %d flag%@ · everything stays on this Mac.",
                      ps.count, ps.count == 1 ? "" : "s", secs, cachedNote, n, n == 1 ? "" : "s")
    }
  }

  func backToDrafting() {
    task?.cancel(); task = nil
    if reviewing { app?.db?.metric("mode", doc: doc, detail: "drafting") }
    reviewing = false; busy = false; progress = nil; selectedID = nil; needsThesis = false; showDropped = false
    backTo = nil; peek = nil
    placed = []
    status = ""
  }

  private func loadEngine() async {
    engineState = .loading
    status = "Loading the reader (Gemma 4 E4B from ExtSSD, about 10 s)…"
    // Builds are signed with the stable "Marginalia Local Signing" identity, so macOS remembers ExtSSD access across
    // rebuilds. An ad-hoc-signed build counts as new each time and its first ExtSSD read can wait silently. Say so.
    let watchdog = Task { [weak self] in
      try? await Task.sleep(for: .seconds(25))
      guard let self, self.engineState == .loading else { return }
      self.status = "Still loading after 25 s. If macOS asked whether Marginalia may read files on ExtSSD, click Allow. Otherwise quit and reopen."
    }
    GemmaEssayModel.trace("loadEngine called")
    do { try await engine.load(); engineState = .ready } catch {
      GemmaEssayModel.trace("load failed: \(error)")
      engineState = .failed("Couldn't load the reader: \(error.localizedDescription)")
    }
    watchdog.cancel()
  }

  // MARK: Cards

  func select(_ id: String?) {
    selectedID = (selectedID == id) ? nil : id
    if selectedID != nil { revealToken += 1 }
  }

  /// Caret moved in the editor: select the card whose words it's in (no scrolling, you're already there).
  func caretMoved(to location: Int) {
    guard reviewing else { return }
    if Date() < ignoreCaretUntil { return }
    func inside(_ r: NSRange) -> Bool { NSLocationInRange(location, r) || location == NSMaxRange(r) }
    if let p = peek, inside(p) { return }   // you're reading a same-topic sentence you opened
    let hit = tab == .flags ? placed.first { inside($0.range) }?.id : inventory.first { inside($0.range) }?.id
    if hit != selectedID { selectedID = hit }
  }

  func dismiss(_ f: PlacedFlag) {
    dismissed.insert(f.id)
    app?.db?.dismiss(f.id, doc: doc)
    app?.db?.metric("flag_dismissed", doc: doc, detail: "\(f.flag.type)|T\(f.flag.tier)|\(f.flag.source)")
    if selectedID == f.id { selectedID = nil }
    place()
  }

  /// "Never flag this kind" (SPEC §3.1). Undo in Settings → Habits.
  func mute(_ type: String) {
    app?.db?.mute(type)
    app?.db?.metric("type_muted", doc: doc, detail: type)
    mutedTypes = app?.db?.muted() ?? []
    place()
  }

  func unmute(_ type: String) {
    app?.db?.unmute(type)
    app?.db?.metric("type_unmuted", detail: type)
    mutedTypes = app?.db?.muted() ?? []
    place()
  }

  func saveThesis() {
    app?.db?.setThesis(thesis, doc: doc)
    if needsThesis && !thesis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { review() }
  }

  var selectedRange: NSRange? {
    if let peek { return peek }
    guard let s = selectedID else { return nil }
    if tab == .flags { return placed.first { $0.id == s }?.range }
    return inventory.first { $0.id == s }?.range ?? coverage.first { $0.id == s }?.range
  }
  /// What the editor washes: flag words in the Flags tab, your claim sentences in the Claims tab.
  var highlightRanges: [NSRange] { tab == .flags ? placed.map(\.range) : inventory.map(\.range) }
  var verbatimClaimCount: Int { results.values.reduce(0) { $0 + $1.claims.filter(\.verbatim).count } }
  var hiddenByLoudness: Int { max(0, allVisible().count - placed.count) }

  // MARK: Placement (flags follow your exact words as you edit)

  private func allVisible() -> [PlacedFlag] {
    guard let text = app?.text else { return [] }
    var out: [PlacedFlag] = []
    var seen = Set<String>()
    for i in results.keys.sorted() {
      let near = i < paragraphs.count ? paragraphs[i].range : nil
      for f in results[i]?.flags ?? [] where !dismissed.contains(f.id) && !mutedTypes.contains(f.type) && !seen.contains(f.id) {
        guard let r = locate(f.evidence, in: text, near: near) else { continue }   // your words changed: the flag goes
        out.append(PlacedFlag(flag: f, range: r)); seen.insert(f.id)
      }
    }
    return out
  }

  private func place() {
    let all = allVisible()
    let cap: Int? = switch loudness { case .quiet: 3; case .normal: max(1, normalCount); case .everything: nil }
    var keep = all
    if let cap, all.count > cap {
      let top = Set(all.sorted { $0.flag.rank > $1.flag.rank }.prefix(cap).map(\.id))
      keep = all.filter { top.contains($0.id) }
    }
    let ordered = keep.sorted { $0.range.location < $1.range.location }
    if ordered != placed { placed = ordered }
    placeClaims()
    var drop: [String] = []
    for i in results.keys.sorted() {
      drop += (results[i]?.dropped ?? []).map { "¶\(i + 1): \($0)" }
      // SPEC §3.3: a claim is your exact sentence, never a paraphrase. Anything else is dropped (C1), and shown here.
      drop += (results[i]?.claims ?? []).filter { !$0.verbatim }.map { "¶\(i + 1): claim not in your exact words, left out of the inventory (C1): “\($0.text.prefix(90))\($0.text.count > 90 ? "…" : "")”" }
    }
    dropped = drop
    if let c = pendingClaim, inventory.contains(where: { $0.id == c }) { pendingClaim = nil; select(c) }
    if let s = selectedID {
      let ids = tab == .flags ? Set(placed.map(\.id)) : Set(inventory.map(\.id) + coverage.map(\.id))
      if !ids.contains(s) { selectedID = nil }
    }
  }

  /// Claim inventory: your exact sentences, in document order, with nearby support and coverage notes.
  /// Like flags, a claim follows its words as you edit and goes away when they change.
  private func placeClaims() {
    guard let text = app?.text else { return }
    var inv: [PlacedClaim] = []
    var seen = Set<String>()
    for i in results.keys.sorted() {
      let near = i < paragraphs.count ? paragraphs[i].range : nil
      let ptext = i < paragraphs.count ? paragraphs[i].text : ""
      for c in results[i]?.claims ?? [] where c.verbatim {
        guard let r = locate(c.text, in: text, near: near) else { continue }
        let p = PlacedClaim(claim: c, range: r, support: support(for: c, paragraphText: ptext))
        if seen.insert(p.id).inserted { inv.append(p) }
      }
    }
    inv.sort { $0.range.location < $1.range.location }
    if inv != inventory { inventory = inv }
    let allClaims = results.keys.sorted().flatMap { results[$0]?.claims ?? [] }
    let notes = coverageNotes(claims: allClaims, paragraphs: paragraphs.map(\.text)).map { n in
      PlacedNote(note: n, range: n.quote.flatMap { q in
        locate(q, in: text, near: n.paragraph.flatMap { $0 < paragraphs.count ? paragraphs[$0].range : nil })
      })
    }
    if notes != coverage { coverage = notes }
  }

  private func textChanged() { if reviewing { place() } }

  private func documentChanged() {
    relatedTask?.cancel(); relatedTask = nil; related = [:]
    task?.cancel(); task = nil
    results = [:]; paragraphs = []; placed = []; inventory = []; coverage = []; dropped = []
    busy = false; progress = nil; selectedID = nil; needsThesis = false
    guard let app, let db = app.db else { thesis = ""; return }
    dismissed = db.dismissed(doc: doc)
    mutedTypes = db.muted()
    thesis = db.thesis(doc: doc) ?? frontMatterThesis(app.text) ?? ""
    if reviewing { review() }   // stay in Review when switching documents; cached paragraphs come back instantly
    if let t = pendingPeek {
      pendingPeek = nil
      if let r = locate(t, in: app.text) { peek = r; revealToken += 1 }
    }
  }

  private func reindexed(_ r: ParagraphResult, _ i: Int) -> ParagraphResult {
    // A cached paragraph may have moved; renumber it so cards say the right ¶.
    var out = r
    out.flags = r.flags.map { EssayFlag(paragraph: i, type: $0.type, subtype: $0.subtype, tier: $0.tier, confidence: $0.confidence,
                                        evidence: $0.evidence, why: $0.why, source: $0.source) }
    out.claims = r.claims.map { EssayClaim(paragraph: i, text: $0.text, type: $0.type, stance: $0.stance,
                                           strength: $0.strength, unverified: $0.unverified, verbatim: $0.verbatim) }
    return out
  }

  private func logMetrics(_ r: ParagraphResult, db: AppDatabase?, doc: String) {
    for f in r.flags { db?.metric("flag_shown", value: f.confidence, doc: doc, detail: "\(f.type)|T\(f.tier)|\(f.source)") }
    for c in r.claims { db?.metric("claim", value: Double(c.strength), doc: doc, detail: "\(c.type)|\(c.stance)|\(c.unverified ? "unverified" : "")|\(c.verbatim ? "verbatim" : "paraphrase")") }
    if let s = r.logicScore { db?.metric("logic_score", value: Double(s), doc: doc) }
    for d in r.dropped { db?.metric("rejected", doc: doc, detail: d) }
    db?.metric("paragraph_read", value: r.seconds, doc: doc)
  }
}

// MARK: Same-topic view (slice 4, research/19): your other sentences on the same topic. No verdict.

extension ReviewModel {
  private func selectionChanged() {
    guard tab == .claims, let id = selectedID, let c = inventory.first(where: { $0.id == id }) else { return }
    findRelated(c)   // every time: files may have changed. Cheap after the first run (vectors are cached per sentence).
  }

  /// Reads every Markdown file in the folder (your unsaved typing included), embeds only sentences it hasn't seen,
  /// and keeps the closest ones at or above the strict cutoff.
  private func findRelated(_ c: PlacedClaim) {
    guard let app, let ws = app.workspace else { return }
    relatedTask?.cancel()
    let id = c.id, docID = doc, db = app.db, emb = embedder
    var pool: [TopicSentence] = []
    for f in app.files {
      let text = f == app.selected ? app.text : ((try? ws.read(f))?.text ?? "")
      pool += SameTopic.candidates(doc: f.relativePath, text: text)
    }
    let claim = TopicSentence(doc: docID, paragraph: c.claim.paragraph, text: c.claim.text)
    if related[id] == nil { related[id] = .working(emb.isLoaded ? "Looking through your folder…" : "Loading the same-topic model (Qwen3-Embedding, from ExtSSD)…") }
    relatedTask = Task {
      do {
        try await emb.load()
        var mem = vectors
        let t0 = Date()
        let vs = try await SameTopic.vectors(for: pool + [claim], memory: &mem, db: db, embedder: emb) { [weak self] done, total in
          self?.related[id] = .working("Reading your folder for the first time: \(done) of \(total) sentences. Only new sentences are read after this.")
        }
        vectors = mem
        guard !Task.isCancelled, let q = mem[SameTopic.key(claim.text)] else { return }
        let hits = SameTopic.nearest(to: q, claimText: claim.text, doc: docID, paragraph: claim.paragraph, pool: vs.filter { $0.0 != claim })
        related[id] = .done(hits)
        db?.metric("same_topic", value: Double(hits.count), doc: docID,
                   detail: String(format: "pool=%d seconds=%.1f top=%.3f", pool.count, Date().timeIntervalSince(t0), hits.first?.score ?? 0))
      } catch is CancellationError {
      } catch {
        related[id] = .failed(error.localizedDescription)
      }
    }
  }

  func title(of docPath: String) -> String {
    app?.files.first { $0.relativePath == docPath }?.title ?? (docPath as NSString).deletingPathExtension
  }

  func isCurrentDoc(_ docPath: String) -> Bool { docPath == doc }

  /// Shows a same-topic sentence in the editor. In another file: opens it, and "Back" returns to this claim.
  func open(_ m: TopicMatch) {
    guard let app else { return }
    app.db?.metric("same_topic_opened", doc: doc, detail: m.sentence.doc == doc ? "same file" : "other file")
    if m.sentence.doc == doc {
      guard let r = locate(m.sentence.text, in: app.text) else { status = "That sentence has changed since it was found."; return }
      peek = r; revealToken += 1
      return
    }
    guard let f = app.files.first(where: { $0.relativePath == m.sentence.doc }) else { status = "That file is no longer in the folder."; return }
    let here = (doc: doc, title: app.selected?.title ?? "", claimID: selectedID ?? "")
    pendingPeek = m.sentence.text
    app.select(f)
    if app.selected == f { backTo = here } else { pendingPeek = nil }
  }

  func goBack() {
    guard let app, let b = backTo, let f = app.files.first(where: { $0.relativePath == b.doc }) else { backTo = nil; return }
    backTo = nil
    pendingClaim = b.claimID
    ignoreCaretUntil = Date().addingTimeInterval(1)
    tab = .claims
    app.select(f)
  }
}
