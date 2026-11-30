// Marginalia live demo — window. THROWAWAY DEMO, not app code.
// Drafting / Review toggle (SPEC §3.1): Drafting shows nothing; Review (⌘;) runs the essay engine paragraph by paragraph
// and shows margin cards. Every card quotes your exact words; nothing is ever written into your text.
import SwiftUI
import AppKit

enum Palette {
  static let paper = Color(red: 0.975, green: 0.962, blue: 0.938)
  static let margin = Color(red: 0.952, green: 0.938, blue: 0.910)
  static let ink = Color(red: 0.24, green: 0.22, blue: 0.20)
  static let soft = Color(red: 0.45, green: 0.42, blue: 0.38)
  static let mark = Color(red: 0.93, green: 0.84, blue: 0.62)        // muted amber, never red
  static let markStrong = Color(red: 0.88, green: 0.74, blue: 0.45)
  static let dot = Color(red: 0.70, green: 0.58, blue: 0.38)
  static let card = Color.white.opacity(0.75)
}

// Verbatim public-domain sample (Paine, The American Crisis), so the demo has something to look at on launch.
let sampleThesis = "Americans must resist Britain and support independence."
let sampleText = """
And what is a Tory? Good God! what is he? I should not be afraid to go with a hundred Whigs against a thousand Tories, were they to attempt to get into arms. Every Tory is a coward; for servile, slavish, self-interested fear is the foundation of Toryism; and a man under such influence, though he may be cruel, never can be brave.

When one villain is suffered to escape, it encourages another to proceed, either from a hope of escaping likewise, or an apprehension that we dare not punish.

The success of the cause, the union of the people, and the means of supporting and securing both, are points which cannot be too much attended to. He who doubts of the former is a desponding coward, and he who wilfully disturbs the latter is a traitor.

The same dread would return to me again were I in your situation, for my solemn belief of your cause is, that it is hellish and damnable, and, under that conviction, every thinking man’s heart must fail him.
"""

@MainActor final class DemoModel: ObservableObject {
  @Published var text = sampleText
  @Published var thesis = sampleThesis
  @Published var reviewing = false
  @Published var status = "Loading Gemma 4 E4B from ExtSSD…"
  @Published var ready = false
  @Published var busy = false
  @Published var paragraphs: [String] = []
  @Published var results: [Int: ParagraphResult] = [:]
  @Published var working: Int? = nil
  @Published var selected: UUID? = nil
  @Published var dismissed: Set<UUID> = []
  @Published var showDropped = false
  private let engine = Engine()
  private var task: Task<Void, Never>?

  func load() {
    Task {
      let t = Date()
      // A rebuilt (ad-hoc signed) app is a new app to macOS: the first read from ExtSSD can wait on a
      // "may this app access files on a removable volume?" prompt, with no sign in the window. Say so.
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(20))
        guard let self, !self.ready, self.status.hasPrefix("Loading") else { return }
        self.status = "Still loading after 20 s. If macOS asked whether Marginalia Demo may read files on ExtSSD, click Allow. Otherwise quit and reopen it."
      }
      do { try await engine.load(); ready = true; status = String(format: "Gemma 4 E4B ready (loaded in %.1f s). Press ⌘; to review.", Date().timeIntervalSince(t)) }
      catch { status = "Couldn't load the model: \(error.localizedDescription)" }
    }
  }

  func review() {
    guard ready, !busy else { return }
    reviewing = true; busy = true
    paragraphs = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    results = [:]; dismissed = []; selected = nil; showDropped = false
    let ps = paragraphs, th = thesis, eng = engine
    task = Task {
      let t = Date()
      for (i, p) in ps.enumerated() {
        if Task.isCancelled { break }
        working = i; status = "Reading paragraph \(i + 1) of \(ps.count)…"
        do { let r = try await eng.analyze(thesis: th, paragraph: p, index: i); results[i] = r }
        catch { results[i] = ParagraphResult(dropped: ["error: \(error.localizedDescription)"]) }
      }
      working = nil; busy = false
      let n = results.values.reduce(0) { $0 + $1.flags.count }
      status = String(format: "Reviewed %d paragraphs in %.0f s · %d flag%@ · everything stays on this Mac.", ps.count, Date().timeIntervalSince(t), n, n == 1 ? "" : "s")
    }
  }

  func backToDrafting() { task?.cancel(); busy = false; working = nil; reviewing = false; status = ready ? "Drafting. No flags while you write. ⌘; to review." : status }
  func visibleFlags(_ i: Int) -> [Flag] { (results[i]?.flags ?? []).filter { !dismissed.contains($0.id) } }
}

struct ContentView: View {
  @ObservedObject var m: DemoModel
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider().opacity(0.4)
      HStack(spacing: 0) {
        page.frame(maxWidth: .infinity)
        Divider().opacity(0.3)
        marginColumn.frame(width: 360)
      }
      Divider().opacity(0.4)
      footer
    }
    .background(Palette.paper)
    .foregroundStyle(Palette.ink)
    .preferredColorScheme(.light)   // the demo has one fixed calm paper theme; system dark mode made the controls unreadable
    .onAppear { m.load(); NSApp.activate(ignoringOtherApps: true) }
  }

  var header: some View {
    HStack(spacing: 14) {
      Text("Marginalia").font(.system(size: 15, weight: .semibold, design: .serif))
      Text("essay demo").font(.system(size: 12)).foregroundStyle(Palette.soft)
      Spacer().frame(width: 12)
      Text("Thesis").font(.system(size: 12)).foregroundStyle(Palette.soft)
      TextField("Your thesis", text: $m.thesis).textFieldStyle(.plain).font(.system(size: 13, design: .serif))
        .padding(.horizontal, 8).padding(.vertical, 4).background(Palette.margin, in: RoundedRectangle(cornerRadius: 6))
        .frame(maxWidth: 420).disabled(m.reviewing)
      Spacer()
      Picker("", selection: Binding(get: { m.reviewing }, set: { $0 ? m.review() : m.backToDrafting() })) {
        Text("Drafting").tag(false); Text("Review").tag(true)
      }.pickerStyle(.segmented).frame(width: 190).disabled(!m.ready)
    }
    .padding(.horizontal, 22).padding(.vertical, 12)
  }

  @ViewBuilder var page: some View {
    if m.reviewing {
      ScrollView {
        VStack(alignment: .leading, spacing: 22) {
          ForEach(Array(m.paragraphs.enumerated()), id: \.offset) { i, p in
            HStack(alignment: .top, spacing: 12) {
              Text(highlighted(p, m.visibleFlags(i), selected: m.selected))
                .font(.system(size: 17, design: .serif)).lineSpacing(6).textSelection(.enabled)
                .opacity(m.working == i ? 0.55 : 1)
              marginDot(i).frame(width: 14)
            }
          }
        }
        .frame(maxWidth: 660).padding(.vertical, 40).padding(.horizontal, 30).frame(maxWidth: .infinity)
      }
    } else {
      TextEditor(text: $m.text)
        .font(.system(size: 17, design: .serif)).lineSpacing(6)
        .scrollContentBackground(.hidden).background(Palette.paper)
        .frame(maxWidth: 660).padding(.vertical, 34).padding(.horizontal, 30).frame(maxWidth: .infinity)
    }
  }

  @ViewBuilder func marginDot(_ i: Int) -> some View {
    if m.working == i { ProgressView().controlSize(.mini).padding(.top, 4) }
    else if !m.visibleFlags(i).isEmpty { Circle().fill(Palette.dot.opacity(0.75)).frame(width: 7, height: 7).padding(.top, 9) }
  }

  var marginColumn: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        if !m.reviewing {
          Text("Drafting mode shows no flags.\nSwitch to Review, or press ⌘;, when you want a read.")
            .font(.system(size: 12)).foregroundStyle(Palette.soft).padding(.top, 40)
        } else {
          ForEach(Array(m.paragraphs.indices), id: \.self) { i in
            ForEach(m.visibleFlags(i)) { f in card(f) }
            if let r = m.results[i], !r.claims.isEmpty {
              DisclosureGroup {
                VStack(alignment: .leading, spacing: 6) {
                  ForEach(r.claims) { c in
                    Text("“\(c.text.prefix(110))\(c.text.count > 110 ? "…" : "")”  \(c.type) · \(c.stance)\(c.unverified ? " · unverified" : "")")
                      .font(.system(size: 11)).foregroundStyle(Palette.soft)
                  }
                }.padding(.top, 4)
              } label: { Text("¶\(i + 1) claims (\(r.claims.count))").font(.system(size: 11)).foregroundStyle(Palette.soft) }
            }
          }
        }
      }
      .padding(18)
    }
    .background(Palette.margin)
  }

  func card(_ f: Flag) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack {
        Text(f.displayName).font(.system(size: 13, weight: .semibold))
        if f.subtype != "none" { Text(f.subtype).font(.system(size: 11)).foregroundStyle(Palette.soft) }
        Spacer()
        Button { m.dismissed.insert(f.id) } label: { Image(systemName: "xmark").font(.system(size: 10)) }
          .buttonStyle(.plain).foregroundStyle(Palette.soft).help("Dismiss")
      }
      Text("¶\(f.paragraph + 1) · Tier \(f.tier) · \(f.confidence.map { String(format: "confidence %.2f", $0) } ?? "found by a phrase rule") · checked twice")
        .font(.system(size: 10.5)).foregroundStyle(Palette.soft)
      Text("“\(f.evidence)”").font(.system(size: 12.5, design: .serif)).italic()
      if !f.why.isEmpty { Text(f.why).font(.system(size: 12)) }
      Text("Definition: \(f.definition).").font(.system(size: 11)).foregroundStyle(Palette.soft)
    }
    .padding(12)
    .background(Palette.card, in: RoundedRectangle(cornerRadius: 9))
    .overlay(RoundedRectangle(cornerRadius: 9).stroke(m.selected == f.id ? Palette.markStrong : Color.clear, lineWidth: 1.5))
    .onTapGesture { m.selected = (m.selected == f.id ? nil : f.id) }
  }

  var footer: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        if m.busy { ProgressView().controlSize(.small) }
        Text(m.status).font(.system(size: 11.5)).foregroundStyle(Palette.soft)
        Spacer()
        let dropped = m.results.keys.sorted().flatMap { i in (m.results[i]?.dropped ?? []).map { "¶\(i + 1): \($0)" } }
        if m.reviewing && !dropped.isEmpty {
          Button(m.showDropped ? "Hide what the checks dropped" : "What the checks dropped (\(dropped.count))") { m.showDropped.toggle() }
            .buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(Palette.soft)
        }
      }
      if m.showDropped && m.reviewing {
        let dropped = m.results.keys.sorted().flatMap { i in (m.results[i]?.dropped ?? []).map { "¶\(i + 1): \($0)" } }
        ScrollView { VStack(alignment: .leading, spacing: 3) { ForEach(dropped, id: \.self) { Text($0).font(.system(size: 11)).foregroundStyle(Palette.soft) } } }
          .frame(maxHeight: 110)
      }
    }
    .padding(.horizontal, 22).padding(.vertical, 9)
  }

  func highlighted(_ p: String, _ flags: [Flag], selected: UUID?) -> AttributedString {
    var a = AttributedString(p)
    let f = fold(p)
    for fl in flags {
      guard let r = f.range(of: fold(fl.evidence)) else { continue }
      let lo = f.distance(from: f.startIndex, to: r.lowerBound), len = f.distance(from: r.lowerBound, to: r.upperBound)
      let s = a.characters.index(a.startIndex, offsetBy: lo), e = a.characters.index(s, offsetBy: len)
      a[s..<e].backgroundColor = fl.id == selected ? Palette.markStrong : Palette.mark
    }
    return a
  }
}

@main struct MarginaliaDemoApp: App {
  @StateObject var m = DemoModel()
  init() {
    setenv("HF_HUB_CACHE", "/Volumes/ExtSSD/Models/huggingface/hub", 1)
    setenv("HF_HUB_OFFLINE", "1", 1)
    NSApplication.shared.setActivationPolicy(.regular)
  }
  var body: some Scene {
    WindowGroup("Marginalia — essay demo") { ContentView(m: m).frame(minWidth: 1100, minHeight: 720) }
      .windowStyle(.titleBar)
      .commands {
        // A real menu item: discoverable, and ⌘; works from anywhere in the window.
        CommandMenu("Review") {
          Button("Review Now") { m.review() }.keyboardShortcut(";", modifiers: .command).disabled(!m.ready || m.busy)
          Button("Back to Drafting") { m.backToDrafting() }.keyboardShortcut("d", modifiers: [.command, .shift]).disabled(!m.reviewing)
        }
      }
  }
}
