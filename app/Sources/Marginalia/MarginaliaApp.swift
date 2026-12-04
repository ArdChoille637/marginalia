import AppKit
import MarginaliaEngine
import MarginaliaKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
  var model: AppModel?
  var beats: BeatModel?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSWindow.allowsAutomaticWindowTabbing = false   // one writing window, no tabs
    removeWritingToolsMenu()
    // SwiftUI and AppKit rebuild the main menu after launch, so keep removing it whenever it comes back.
    NotificationCenter.default.addObserver(forName: NSMenu.didAddItemNotification, object: nil, queue: .main) { [weak self] _ in
      self?.removeWritingToolsMenu()
    }
    for delay in [0.5, 2.0] {
      DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.removeWritingToolsMenu() }
    }
  }

  func applicationDidBecomeActive(_ notification: Notification) { removeWritingToolsMenu() }

  func applicationWillTerminate(_ notification: Notification) {
    MainActor.assumeIsolated { model?.saveNow(); beats?.flush() }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

  /// The editor already refuses Writing Tools (writingToolsBehavior = .none). macOS still lists the menu,
  /// which would suggest the app can rewrite your text. It can't, so the menu goes (SPEC §2, §4).
  private func removeWritingToolsMenu() {
    DispatchQueue.main.async {
      guard let menu = NSApp.mainMenu else { return }
      for top in menu.items {
        guard let sub = top.submenu else { continue }
        for item in sub.items where item.title == "Writing Tools" || item.identifier?.rawValue.lowercased().contains("writingtools") == true
          || item.submenu?.items.contains(where: { $0.title == "Show Writing Tools" }) == true {
          sub.removeItem(item)
        }
      }
    }
  }
}

@main struct MarginaliaApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @StateObject private var m: AppModel
  @StateObject private var r: ReviewModel
  @StateObject private var beats: BeatModel
  @AppStorage(Pref.theme) private var themeID = "linen"
  @AppStorage(Pref.size) private var fontSize = 18.0
  @AppStorage(Pref.focus) private var focus = false
  @AppStorage(Pref.typewriter) private var typewriter = false

  init() {
    // Before anything else reads the environment: the reader model is on ExtSSD, and is never downloaded.
    setenv("HF_HUB_CACHE", GemmaEssayModel.hubCache, 1)
    setenv("HF_HUB_OFFLINE", "1", 1)
    NSApplication.shared.setActivationPolicy(.regular)
    let model = AppModel()
    _m = StateObject(wrappedValue: model)
    _r = StateObject(wrappedValue: ReviewModel(app: model))
    _beats = StateObject(wrappedValue: BeatModel(app: model))
  }

  var body: some Scene {
    Window("Marginalia", id: "main") {
      ContentView(m: m, r: r, beats: beats)
        // Only a least height here. The least width comes from the split view: the binder at whatever width it has
        // (or hidden) plus the detail column's least width (PanelWidths). A width set here would override that and let
        // a wider binder push the beat panel off the window's edge.
        .frame(minHeight: 480)
        .onAppear { delegate.model = m; delegate.beats = beats }
    }
    .defaultSize(width: 1180, height: 780)
    .windowResizability(.contentMinSize)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Document") { m.newDocument() }.keyboardShortcut("n")
        Button("Open Folder…") { m.chooseFolder() }.keyboardShortcut("o")
      }
      CommandGroup(replacing: .saveItem) {
        Button("Save") { m.saveNow() }.keyboardShortcut("s")
        Divider()
        Button("Rename Document…") { m.startRename() }
          .keyboardShortcut("r", modifiers: [.command, .shift])
          .disabled(m.selected == nil)
        Button("Show in Finder") { if let f = m.selected { m.revealInFinder(f) } }
          .keyboardShortcut("r", modifiers: [.command, .option])
          .disabled(m.selected == nil)
      }
      CommandMenu("Review") {
        Button("Review Now") { r.review() }
          .keyboardShortcut(";", modifiers: .command)
          .disabled(m.selected == nil || r.busy)
        Button("Back to Drafting") { r.backToDrafting() }
          .keyboardShortcut("d", modifiers: [.command, .shift])
          .disabled(!r.reviewing)
        Divider()
        Button("Show Flags") { r.tab = .flags }
          .keyboardShortcut("1", modifiers: [.command, .option])
          .disabled(!r.reviewing)
        Button("Show Claims") { r.tab = .claims }
          .keyboardShortcut("2", modifiers: [.command, .option])
          .disabled(!r.reviewing)
        Divider()
        Picker("Loudness", selection: Binding(get: { r.loudness }, set: { r.loudness = $0 })) {
          ForEach(Loudness.allCases) { Text($0.label).tag($0) }
        }
        Button(r.showDropped ? "Hide What the Checks Dropped" : "Show What the Checks Dropped") { r.showDropped.toggle() }
          .disabled(!r.reviewing)
      }
      CommandMenu("Format") {
        Button("Bigger Text") { fontSize = min(40, fontSize + 1) }.keyboardShortcut("+")
        Button("Smaller Text") { fontSize = max(11, fontSize - 1) }.keyboardShortcut("-")
        Button("Default Size") { fontSize = 18 }.keyboardShortcut("0")
      }
      CommandGroup(after: .toolbar) {
        Toggle("Focus Mode", isOn: $focus).keyboardShortcut("f", modifiers: [.command, .shift])
        Toggle("Typewriter Scrolling", isOn: $typewriter).keyboardShortcut("t", modifiers: [.command, .shift])
        Toggle("Beats", isOn: $beats.shown).keyboardShortcut("b", modifiers: [.command, .option])
          .disabled(m.selected == nil)
        Picker("Theme", selection: $themeID) {
          ForEach(ThemeSpec.all) { Text($0.label).tag($0.id) }
        }
        Divider()
      }
    }

    Settings { SettingsView(m: m, r: r) }
  }
}
