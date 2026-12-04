// App-level checks for the second beat view review: scroll to the cursor's line (model/beat-panel-no-initial-scroll-
// to-caret, UI-5), meter choices after renames and new files made outside the app (model/beat-choice-keyed-by-
// absolute-path, UI-2, MODEL-N3), and the window's least width with a wider or hidden binder (UI-N1).
// Built with swiftc against MarginaliaKit and the app's own AppModel/BeatModel/BeatView/FolderWatcher/Style sources.
import AppKit
import MarginaliaKit
import SwiftUI

var failures = 0
@MainActor func check(_ ok: Bool, _ what: String) {
  print(ok ? "  ok   \(what)" : "  FAIL \(what)")
  if !ok { failures += 1 }
}
@MainActor func pump(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
@MainActor func wait(_ timeout: Double, _ cond: () -> Bool) -> Bool {
  let end = Date().addingTimeInterval(timeout)
  while Date() < end { if cond() { return true }; pump(0.02) }
  return cond()
}
func views<T: NSView>(_ v: NSView, _ t: T.Type) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap { views($0, t) } }

final class Frames: ObservableObject { var beats: CGRect = .zero; @Published var review = true; @Published var beatsShown = true }

/// The window's layout as the app builds it (ContentView.split + MarginaliaApp's frame), with plain colours inside.
struct LayoutProbe: View {
  @ObservedObject var s: Frames
  var body: some View {
    NavigationSplitView {
      Color.gray.navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 360)
    } detail: {
      HStack(spacing: 0) {
        Color.white.frame(minWidth: 280)
        if s.review { Rectangle().frame(width: 0.5); Color.blue.frame(width: 340) }
        if s.beatsShown {
          Rectangle().frame(width: 0.5)
          Color.red.frame(width: 360).background(GeometryReader { g in
            Color.clear.onAppear { s.beats = g.frame(in: .global) }.onChange(of: g.frame(in: .global)) { _, f in s.beats = f }
          })
        }
      }
#if NEW
      .frame(minWidth: PanelWidths.detailMin(reviewing: s.review, beatsShown: s.beatsShown))
#endif
    }
#if NEW
    .frame(minHeight: 480)
#else
    .frame(minWidth: max(760, 230 + 280 + (s.review ? 340.5 : 0) + (s.beatsShown ? 360.5 : 0)), minHeight: 480)
#endif
  }
}

@main struct Probe {
  @MainActor static func main() {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let domain = ProcessInfo.processInfo.processName
    UserDefaults.standard.removePersistentDomain(forName: domain)
    defer { UserDefaults.standard.removePersistentDomain(forName: domain); UserDefaults.standard.synchronize() }
    let vault = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try? FileManager.default.removeItem(at: vault)
    try! FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
    func put(_ name: String, _ text: String) { try! Data(text.utf8).write(to: vault.appendingPathComponent(name)); Thread.sleep(forTimeInterval: 0.03) }

    let sonnet = (1...14).map { "Shall I compare thee to a summer's day, line \($0)" }.joined(separator: "\n")
    let second = (1...30).map { "And every fair from fair sometime declines \($0)" }.joined(separator: "\n")
    let poems = "# Sonnet 18\n\n\(sonnet)\n\n# Second\n\n\(second)\n"
    put("Poems.md", poems)
    put("Other.md", "Just a line\n")

    let app = AppModel()
    app.open(folder: vault, restoreLastFile: false)
    let b = BeatModel(app: app)
    func open(_ name: String) {
      app.select(app.files.first { $0.relativePath == name })
      b.documentLoaded()   // ContentView does this when loadToken changes
      _ = wait(5) { b.passage == nil || b.scans.count == b.passage!.lines.count || b.choice == nil }
      pump(0.3)
      pump(0.05)
    }
    func caret(_ text: String, _ s: String) { b.selectionChanged(NSRange(location: (text as NSString).range(of: s).location, length: 0)) }

    print("Scroll to the cursor's line")
    open("Poems.md")
    b.shown = true
    check(wait(20) { b.dictionary == .ready }, "pronouncing dictionary opens")
    caret(poems, "declines 3\n")
    b.choose(.meter(Meter(.iambic, feet: 5)))   // the second poem has its own choice
    _ = wait(5) { b.passage?.caretLine == 2 && b.scans.count == b.passage!.lines.count }
    caret(poems, "line 14")
    b.choose(.meter(Meter(.iambic, feet: 5)))
    _ = wait(5) { b.passage != nil && b.scans.count == b.passage!.lines.count }
    let theme = ThemeSpec.named("linen")
    let style = EditorStyle(theme: theme, fontName: "Georgia", fontSize: 18, lineHeight: 1.5, columnWidth: 680, focus: false,
                            typewriter: false, spelling: false)
    let host = NSHostingView(rootView: BeatView(b: b, theme: theme, style: style).frame(width: 360, height: 520))
    let win = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 360, height: 520), styleMask: [.borderless],
                       backing: .buffered, defer: false)
    win.contentView = host
    win.alphaValue = 0
    win.orderFrontRegardless()
    func scrollY() -> CGFloat? { views(host, NSScrollView.self).first.map { $0.contentView.bounds.origin.y } }
    func toTop() { if let sv = views(host, NSScrollView.self).first { sv.contentView.scroll(to: .zero); sv.reflectScrolledClipView(sv.contentView) }; pump(0.2) }
    pump(0.6)
    let y1 = scrollY() ?? -1
    check(y1 > 100, "panel opened with the cursor on line 14 of a sonnet under a heading: scrolled to it (y \(Int(y1)))")
    toTop()
    caret(poems, "declines 25")
    _ = wait(5) { b.passage?.caretLine == 24 && b.scans.count == b.passage!.lines.count }
    pump(0.6)
    let y2 = scrollY() ?? -1
    check(y2 > 100, "cursor moved to line 25 of the second poem, panel scrolled to the top first: scrolled to it (y \(Int(y2)))")
    toTop()
    caret(poems, "declines 3\n")
    _ = wait(5) { b.passage?.caretLine == 2 }
    pump(0.6)
    let y3 = scrollY() ?? -1
    check(y3 < 60, "cursor on line 3: the list stays near the top (y \(Int(y3)))")
    win.orderOut(nil)

    print("Rendered panel (header label, footer count)")
    let out = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    let verse41 = (1...41).map { "It was a summer evening, line \($0)" }.joined(separator: "\n")
    let labels = "Opening words of it\n\n# Untitled\n\nShall I compare thee\n\n# Untitled\n\n\(verse41)\n"
    put("Labels.md", labels)
    app.reloadList(); open("Labels.md")
    caret(labels, "Opening"); pump(0.5)
    renderPanel(b, theme: theme, style: style, to: out.appendingPathComponent("1-above-first-heading.png"))
    caret(labels, "line 41"); b.choose(.commonMetre)
    _ = wait(5) { b.passage != nil && b.scans.count == b.passage!.lines.count }; pump(0.3)
    renderPanel(b, theme: theme, style: style, to: out.appendingPathComponent("2-second-untitled-common-41.png"))
    caret(labels, "Shall"); pump(0.5)
    renderPanel(b, theme: theme, style: style, to: out.appendingPathComponent("3-first-untitled.png"))
    check(b.choice == nil, "the first Untitled poem does not share the second one's meter (\(b.choice?.storageKey ?? "none"))")

    print("Meter choices and files changed outside Marginalia")
    put("Untitled.md", "Shall I compare thee to a summer's day?\n")
    app.reloadList()
    open("Untitled.md")
    b.choose(.meter(Meter(.iambic, feet: 5)))
    open("Other.md")
    try! FileManager.default.moveItem(at: vault.appendingPathComponent("Untitled.md"), to: vault.appendingPathComponent("Ode.md"))
    put("Untitled.md", "So much depends\nupon a red wheel barrow\n")
    app.reloadList()
    open("Untitled.md")
    check(b.choice == nil, "Untitled.md renamed to Ode.md in Finder, a new Untitled.md made there: it has no meter (\(b.choice?.storageKey ?? "none"))")
    open("Ode.md")
    check(b.choice == .meter(Meter(.iambic, feet: 5)), "Ode.md keeps the meter chosen before the Finder rename (\(b.choice?.storageKey ?? "none"))")

    put("Draft.md", "Old words of a poem\n")
    app.reloadList()
    open("Draft.md")
    b.choose(.meter(Meter(.anapestic, feet: 3)))
    open("Other.md")
    try! FileManager.default.removeItem(at: vault.appendingPathComponent("Draft.md"))
    put("Draft.md", "A different poem entirely\n")
    app.reloadList()
    open("Draft.md")
    check(b.choice == nil, "Draft.md deleted and made again in Finder with other words: no meter (\(b.choice?.storageKey ?? "none"))")

    open("Ode.md")
    app.textChanged("A new first line\nShall I compare thee to a summer's day?\n")
    app.saveNow()
    open("Other.md"); open("Ode.md")
    check(b.choice == .meter(Meter(.iambic, feet: 5)), "Ode.md edited and saved in Marginalia (first line changed) keeps its meter")

    print("Window least width with a wider or hidden binder")
    let st = Frames()
    let lhost = NSHostingView(rootView: LayoutProbe(s: st))
    lhost.sizingOptions = [.minSize]
    let lwin = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 1400, height: 800), styleMask: [.titled, .resizable],
                        backing: .buffered, defer: false)
    lwin.contentView = lhost
    lwin.alphaValue = 0
    lwin.orderFrontRegardless()
    pump(0.5)
    func shrink() { lwin.setContentSize(NSSize(width: max(990, lwin.contentMinSize.width), height: 800)); pump(0.4) }
    guard let split = views(lhost, NSSplitView.self).first else { check(false, "found the split view"); return }
    for binder in [230.0, 290.0, 360.0] {
      lwin.setContentSize(NSSize(width: 1500, height: 800)); pump(0.3)
      split.setPosition(binder, ofDividerAt: 0); pump(0.4)
      shrink()
      let w = lwin.contentView!.bounds.width
      check(st.beats.maxX <= w + 0.5 && st.beats.minX >= 0,
            "binder \(Int(binder)) pt, both panels, window at its least width \(Int(w)): beat panel inside (x \(Int(st.beats.minX))…\(Int(st.beats.maxX)))")
    }
    if let item = (split.delegate as? NSSplitViewController)?.splitViewItems.first {
      item.isCollapsed = true; pump(0.5)
      st.review = false; st.beatsShown = false; pump(0.4)
      check(lwin.contentMinSize.width < 760, "binder hidden, no panels: the window's least width drops to the writing's (\(Int(lwin.contentMinSize.width)))")
      st.review = true; st.beatsShown = true; pump(0.4)
      check(lwin.contentMinSize.width < 1100, "binder hidden, both panels: least width \(Int(lwin.contentMinSize.width)), not 1211")
    } else { check(false, "found the binder's split item") }
    lwin.orderOut(nil)

    try? FileManager.default.removeItem(at: vault)
    print(failures == 0 ? "\nALL PASS" : "\n\(failures) FAILED")
  }
}
