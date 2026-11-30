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
          thesisBox
          if r.placed.isEmpty && !r.busy && !r.needsThesis && r.progress == nil && !r.status.isEmpty {
            Text("No flags in this document.").font(.system(size: 12)).foregroundStyle(muted)
          }
          ForEach(r.placed) { p in card(p).id(p.id) }
          if r.hiddenByLoudness > 0 {
            Text("\(r.hiddenByLoudness) more at loudness Everything.").font(.system(size: 11)).foregroundStyle(muted)
          }
          if !r.claims.isEmpty { claimsList }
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

  private var claimsList: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(r.claims.enumerated()), id: \.offset) { _, c in
          Text("¶\(c.paragraph + 1) “\(c.text.prefix(120))\(c.text.count > 120 ? "…" : "")” \(c.type) · \(c.stance)\(c.unverified ? " · factual claim — unverified" : "")\(c.verbatim ? "" : " · not your exact words")")
            .font(.system(size: 11)).foregroundStyle(muted)
        }
      }
      .padding(.top, 4)
    } label: {
      Text("Claims (\(r.claims.count))").font(.system(size: 11)).foregroundStyle(muted)
    }
    .padding(.top, 6)
  }
}
