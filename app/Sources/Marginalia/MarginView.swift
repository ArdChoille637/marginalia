import MarginaliaKit
import SwiftUI

/// The margin in Review: your thesis, then one quiet card per flag, in the order your words appear.
/// Cards describe your words; they never suggest new text (SPEC §2 essay carve-out).
struct MarginView: View {
  @ObservedObject var r: ReviewModel
  let theme: ThemeSpec

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          if let b = r.backTo {
            Button { r.goBack() } label: { Label("Back to \(b.title)", systemImage: "chevron.left").font(.system(size: 12)) }
              .buttonStyle(.plain).foregroundStyle(Color(hex: theme.mark))
              .help("Return to the claim you were on")
          }
          thesisBox
          if !r.needsThesis {
            Picker("Show", selection: $r.tab) {
              Text("Flags (\(r.placed.count))").tag(MarginTab.flags)
              Text("Claims (\(r.inventory.count))").tag(MarginTab.claims)
            }
            .pickerStyle(.segmented).labelsHidden()
            .help("Flags: possible fallacies. Claims: your claims as your exact sentences, with support and coverage.")
          }
          if r.tab == .flags { flagsList } else { claimsList }
        }
        .padding(16)
      }
      .onChange(of: r.selectedID) { _, id in
        if let id { withAnimation(nil) { proxy.scrollTo(id, anchor: .center) } }
      }
    }
    .background(Color(hex: theme.panel))
  }

  private var muted: Color { Color(hex: theme.muted) }
  private var ink: Color { Color(hex: theme.ink) }

  private var thesisBox: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text("Thesis").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
      TextField("One sentence, in your own words", text: $r.thesis, axis: .vertical)
        .textFieldStyle(.plain)
        .font(.system(size: 13, design: .serif))
        .foregroundStyle(ink)
        .lineLimit(1...4)
        .padding(8)
        .background(Color(hex: theme.paper), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: r.needsThesis ? theme.mark : theme.rule), lineWidth: r.needsThesis ? 1.5 : 0.5))
        .onSubmit { r.saveThesis() }
        .accessibilityLabel("Thesis")
      if r.needsThesis {
        Text("Essay review compares each paragraph with your thesis. Type it, then press Return.")
          .font(.system(size: 11)).foregroundStyle(muted)
      }
    }
    .padding(.bottom, 4)
  }

  private func card(_ p: PlacedFlag) -> some View {
    let f = p.flag
    let selected = r.selectedID == p.id
    return VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline) {
        Text(f.displayName).font(.system(size: 13, weight: .semibold)).foregroundStyle(ink)
        if f.subtype != "none" { Text(f.subtype).font(.system(size: 11)).foregroundStyle(muted) }
        Spacer()
        Button { r.dismiss(p) } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .medium)) }
          .buttonStyle(.plain).foregroundStyle(muted).help("Dismiss this flag").accessibilityLabel("Dismiss")
      }
      Text("¶\(f.paragraph + 1) · Tier \(f.tier) · \(f.confidence.map { String(format: "confidence %.2f", $0) } ?? "found by a phrase rule") · checked twice")
        .font(.system(size: 10.5)).foregroundStyle(muted)
      Text("“\(f.evidence)”").font(.system(size: 12.5, design: .serif)).italic().foregroundStyle(ink)
      if !f.why.isEmpty { Text(f.why).font(.system(size: 12)).foregroundStyle(ink) }
      Text("Definition: \(f.definition).").font(.system(size: 11)).foregroundStyle(muted)
      Button("Never flag \(f.displayName.lowercased())") { r.mute(f.type) }
        .buttonStyle(.plain).font(.system(size: 10.5)).foregroundStyle(muted)
        .help("Stops this kind of flag everywhere. Undo in Settings → Review.")
    }
    .padding(11)
    .background(Color(hex: theme.paper), in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color(hex: theme.mark) : Color(hex: theme.rule), lineWidth: selected ? 1.5 : 0.5))
    .contentShape(Rectangle())
    .onTapGesture { r.select(p.id) }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("\(f.displayName) flag")
  }

  private var finished: Bool { !r.busy && !r.needsThesis && r.progress == nil && !r.status.isEmpty }

  @ViewBuilder private var flagsList: some View {
    if r.placed.isEmpty && finished {
      Text("No flags in this document.").font(.system(size: 12)).foregroundStyle(muted)
    }
    ForEach(r.placed) { p in card(p).id(p.id) }
    if r.hiddenByLoudness > 0 {
      Text("\(r.hiddenByLoudness) more at loudness Everything.").font(.system(size: 11)).foregroundStyle(muted)
    }
  }

  // MARK: Claims (SPEC §3.3 claim inventory)

  @ViewBuilder private var claimsList: some View {
    if !r.coverage.isEmpty { coverageBox }
    if r.inventory.isEmpty && finished {
      Text("No claims found in this document.").font(.system(size: 12)).foregroundStyle(muted)
    }
    if !r.inventory.isEmpty { Text(typeSummary).font(.system(size: 11)).foregroundStyle(muted) }
    ForEach(r.inventory) { c in claimRow(c).id(c.id) }
  }

  /// "3 normative · 2 factual · 1 causal", in your document's terms.
  private var typeSummary: String {
    var counts: [String: Int] = [:]
    for c in r.inventory { counts[c.claim.type, default: 0] += 1 }
    return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
      .map { "\($0.value) \($0.key)" }.joined(separator: " · ")
  }

  private var coverageBox: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Coverage").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
      ForEach(r.coverage) { n in
        let selected = r.selectedID == n.id
        VStack(alignment: .leading, spacing: 3) {
          Text(n.note.text).font(.system(size: 12)).foregroundStyle(ink)
          if let q = n.note.quote, let p = n.note.paragraph {
            Text("¶\(p + 1) “\(q)”").font(.system(size: 11.5, design: .serif)).italic().foregroundStyle(ink).lineLimit(3)
          }
        }
        .padding(.vertical, 3).padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Color(hex: theme.markSoft) : .clear, in: RoundedRectangle(cornerRadius: 5))
        .contentShape(Rectangle())
        .onTapGesture { if n.range != nil { r.select(n.id) } }
        .id(n.id)
      }
      Text("Found by phrase rules. These are observations, not instructions.").font(.system(size: 10.5)).foregroundStyle(muted)
    }
    .padding(10)
    .background(Color(hex: theme.paper), in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: theme.rule), lineWidth: 0.5))
  }

  private func claimRow(_ p: PlacedClaim) -> some View {
    let c = p.claim
    let selected = r.selectedID == p.id
    return VStack(alignment: .leading, spacing: 5) {
      Text("“\(c.text)”").font(.system(size: 12.5, design: .serif)).italic().foregroundStyle(ink)
        .lineLimit(selected ? nil : 3)
      Text("¶\(c.paragraph + 1) · \(c.type) · \(stanceLabel(c.stance))\(c.unverified ? " · factual claim — unverified" : "")")
        .font(.system(size: 10.5)).foregroundStyle(muted)
      if p.support.isEmpty {
        Text("Support: none found").font(.system(size: 11)).foregroundStyle(muted)
      } else {
        // One line per sentence, kinds joined, so the same words never show twice.
        ForEach(supportLines(p), id: \.quote) { line in
          if line.isClaim {
            Text("Support: \(line.kinds), in the claim itself").font(.system(size: 11)).foregroundStyle(muted)
          } else {
            (Text("Support: \(line.kinds) ").font(.system(size: 11)).foregroundStyle(muted)
             + Text("“\(line.quote)”").font(.system(size: 11, design: .serif)).italic().foregroundStyle(ink))
              .lineLimit(selected ? nil : 2)
          }
        }
      }
      if selected { relatedSection(p.id) }
    }
    .padding(11)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(hex: theme.paper), in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color(hex: theme.mark) : Color(hex: theme.rule), lineWidth: selected ? 1.5 : 0.5))
    .contentShape(Rectangle())
    .onTapGesture { r.select(p.id) }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Claim, paragraph \(c.paragraph + 1), \(c.type), \(stanceLabel(c.stance))")
  }

  // MARK: Same-topic view (slice 4). Your sentences only, never a verdict on whether they agree.

  @ViewBuilder private func relatedSection(_ id: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Rectangle().fill(Color(hex: theme.rule)).frame(height: 0.5).padding(.vertical, 2)
      Text("You also wrote about this").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
      switch r.related[id] {
      case .working(let s)?:
        HStack(spacing: 6) { ProgressView().controlSize(.mini); Text(s).font(.system(size: 11)).foregroundStyle(muted) }
      case .failed(let s)?:
        Text(s).font(.system(size: 11)).foregroundStyle(muted)
      case .done(let hits)?:
        if hits.isEmpty {
          Text("Nothing else in this folder is close enough in topic.").font(.system(size: 11)).foregroundStyle(muted)
        } else {
          ForEach(hits) { h in relatedRow(h) }
          Text("Matched by topic only. Whether they agree is yours to judge.").font(.system(size: 10.5)).foregroundStyle(muted)
        }
      case nil:
        EmptyView()
      }
    }
  }

  private func relatedRow(_ h: TopicMatch) -> some View {
    let s = h.sentence
    let place = r.isCurrentDoc(s.doc) ? "This document, ¶\(s.paragraph + 1)" : "\(r.title(of: s.doc)), ¶\(s.paragraph + 1)"
    return Button { r.open(h) } label: {
      VStack(alignment: .leading, spacing: 2) {
        Text(place).font(.system(size: 10.5)).foregroundStyle(muted)
        Text("“\(s.text)”").font(.system(size: 12, design: .serif)).italic().foregroundStyle(ink)
          .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.vertical, 3).padding(.horizontal, 6)
      .background(Color(hex: theme.panel), in: RoundedRectangle(cornerRadius: 5))
    }
    .buttonStyle(.plain)
    .help(r.isCurrentDoc(s.doc) ? "Show it in the text" : "Open \(r.title(of: s.doc)) at this sentence. Back returns here.")
    .accessibilityLabel("\(place): \(s.text)")
  }

  private func supportLines(_ p: PlacedClaim) -> [(quote: String, kinds: String, isClaim: Bool)] {
    var order: [String] = []
    var kinds: [String: [String]] = [:]
    for s in p.support {
      if kinds[s.quote] == nil { order.append(s.quote) }
      kinds[s.quote, default: []].append(s.kind)
    }
    let claim = fold(p.claim.text)
    return order.map { q in
      let fq = fold(q)
      return (q, kinds[q]!.joined(separator: ", "), fq.contains(claim) || claim.contains(fq))
    }.sorted { $0.isClaim && !$1.isClaim }
  }

  private func stanceLabel(_ s: String) -> String {
    switch s {
    case "for": return "for the thesis"
    case "against": return "against the thesis"
    case "neutral": return "neutral"
    case "deflection": return "deflection"
    default: return s
    }
  }
}
