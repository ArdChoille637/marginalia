import MarginaliaKit
import SwiftUI

struct ContentView: View {
  @ObservedObject var m: AppModel
  @ObservedObject var r: ReviewModel
  @ObservedObject var beats: BeatModel
  @AppStorage(Pref.theme) private var themeID = "linen"
  @AppStorage(Pref.font) private var fontName = "Georgia"
  @AppStorage(Pref.size) private var fontSize = 18.0
  @AppStorage(Pref.lineHeight) private var lineHeight = 1.5
  @AppStorage(Pref.column) private var columnWidth = 680.0
  @AppStorage(Pref.focus) private var focus = false
  @AppStorage(Pref.typewriter) private var typewriter = false
  @AppStorage(Pref.spelling) private var spelling = false
  @Environment(\.scenePhase) private var phase

  private var theme: ThemeSpec { ThemeSpec.named(themeID) }
  private var style: EditorStyle {
    EditorStyle(theme: theme, fontName: fontName, fontSize: fontSize, lineHeight: lineHeight,
                columnWidth: columnWidth, focus: focus, typewriter: typewriter, spelling: spelling)
  }

  var body: some View {
    let renameShown = Binding<Bool>(get: { m.renaming != nil }, set: { if !$0 { m.renaming = nil } })
    let errorShown = Binding<Bool>(get: { m.errorMessage != nil }, set: { if !$0 { m.errorMessage = nil } })
    return themed
      .alert("Rename", isPresented: renameShown) {
        TextField("Name", text: $m.newName)
        Button("Rename") { commitRename() }
        Button("Cancel", role: .cancel) { m.renaming = nil }
      } message: { Text("The file keeps its .md ending and stays in the same folder.") }
      .alert("Marginalia", isPresented: errorShown) {
        Button("OK", role: .cancel) { m.errorMessage = nil }
      } message: { Text(m.errorMessage ?? "") }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
        m.checkExternalChanges()
      }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in
        m.saveNow()
      }
      .onChange(of: m.loadToken) { _, _ in beats.documentLoaded() }
  }

  private func commitRename() {
    if let f = m.renaming { m.rename(f, to: m.newName) }
    m.renaming = nil
  }

  private var themed: some View {
    split
      .toolbarBackground(Color(hex: theme.chrome), for: .windowToolbar)
      .preferredColorScheme(theme.isDark ? ColorScheme.dark : ColorScheme.light)
      .tint(Color(hex: theme.selection))   // calm binder highlight, readable with white text
  }

  private var split: some View {
    NavigationSplitView {
      binder.navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 360)
    } detail: {
      detail
    }
    .navigationTitle(m.selected?.title ?? "Marginalia")
    .navigationSubtitle(m.folderName)
    .toolbar { toolbarItems }
  }

  private var detail: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        editor.frame(minWidth: PanelWidths.editorMin)   // side panels never squeeze the writing to nothing; the window grows instead
        if r.reviewing && m.selected != nil {
          Rectangle().fill(Color(hex: theme.rule)).frame(width: PanelWidths.rule)
          MarginView(r: r, theme: theme).frame(width: PanelWidths.review)
        }
        if beats.shown && m.selected != nil {
          Rectangle().fill(Color(hex: theme.rule)).frame(width: PanelWidths.rule)
          BeatView(b: beats, theme: theme, style: style).frame(width: PanelWidths.beats)
        }
      }
      if r.showDropped && r.reviewing { droppedPanel }
      footer
    }
    // The window grows for open panels through this (MarginaliaApp sets no width of its own: UI-N1).
    .frame(minWidth: PanelWidths.detailMin(reviewing: r.reviewing && m.selected != nil, beatsShown: beats.shown && m.selected != nil))
    .background(Color(hex: theme.paper))
  }

  @ToolbarContentBuilder private var toolbarItems: some ToolbarContent {
    ToolbarItem(placement: .principal) {
      Picker("Mode", selection: Binding(get: { r.reviewing }, set: { $0 ? r.review() : r.backToDrafting() })) {
        Text("Drafting").tag(false)
        Text("Review").tag(true)
      }
      .pickerStyle(.segmented)
      .frame(width: 180)
      .disabled(m.selected == nil)
      .help("Drafting shows no flags. Review reads your essay (⌘;).")
    }
    ToolbarItemGroup {
      Button { m.newDocument() } label: { Label("New Document", systemImage: "square.and.pencil") }
        .help("New document (⌘N)")
      Toggle(isOn: $focus) { Label("Focus", systemImage: "text.aligncenter") }
        .help("Focus mode: dim everything except the paragraph you're in (⇧⌘F)")
      Toggle(isOn: $beats.shown) { Label("Beats", systemImage: "metronome") }
        .disabled(m.selected == nil)
        .help("Beats: a mark over each syllable, in the meter you choose (⌥⌘B)")
    }
  }

  /// Everything the checks rejected (SPEC §2: the no-composition rule can always be audited).
  private var droppedPanel: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 3) {
        ForEach(Array(r.dropped.enumerated()), id: \.offset) { _, d in
          Text(d).font(.system(size: 11)).foregroundStyle(Color(hex: theme.muted)).textSelection(.enabled)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 14).padding(.vertical, 8)
    }
    .frame(maxHeight: 130)
    .background(Color(hex: theme.panel))
    .overlay(alignment: .top) { Rectangle().fill(Color(hex: theme.rule)).frame(height: 0.5) }
  }

  // MARK: Binder

  @ViewBuilder private var binder: some View {
    if !m.hasFolder {
      VStack(spacing: 12) {
        Text("No folder open").font(.headline)
        Text("Marginalia works on a folder of Markdown files. Obsidian vaults work too.")
          .font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary)
        Button("Open Folder…") { m.chooseFolder() }
      }
      .padding()
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(hex: theme.panel))
    } else {
      List(selection: selection) {
        ForEach(groups, id: \.0) { group in
          Section(group.0.isEmpty ? m.folderName : group.0) {
            ForEach(group.1) { f in row(f) }
          }
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color(hex: theme.panel))
      .overlay {
        if m.files.isEmpty {
          VStack(spacing: 10) {
            Text("This folder has no Markdown files yet.").foregroundStyle(.secondary)
            Button("New Document") { m.newDocument() }
          }
        }
      }
    }
  }

  private var selection: Binding<DocFile?> {
    Binding<DocFile?>(get: { m.selected }, set: { m.select($0) })
  }

  private func row(_ f: DocFile) -> some View {
    Text(f.title).lineLimit(1)
      .contextMenu {
        Button("Rename…") { m.newName = f.title; m.renaming = f }
        Button("Show in Finder") { m.revealInFinder(f) }
      }
      .tag(f)   // non-optional tag, outermost, or the List can't match the selection
  }

  private var groups: [(String, [DocFile])] {
    var order: [String] = []
    var by: [String: [DocFile]] = [:]
    for f in m.files {
      if by[f.folder] == nil { order.append(f.folder) }
      by[f.folder, default: []].append(f)
    }
    return order.map { ($0, by[$0]!) }
  }

  // MARK: Editor

  @ViewBuilder private var editor: some View {
    if m.selected != nil {
      EditorView(text: m.loadedText, loadToken: m.loadToken, style: style,
                 highlights: r.reviewing ? r.highlightRanges : [],
                 selectedHighlight: r.reviewing ? r.selectedRange : nil,
                 revealToken: r.revealToken,
                 onChange: { m.textChanged($0); beats.textChanged() },
                 onCaret: { r.caretMoved(to: $0) },
                 onSelection: { beats.selectionChanged($0) },
                 onEdit: { beats.textEdited($0, editedRange: $1, changeInLength: $2) })
    } else {
      VStack(spacing: 10) {
        Text(m.hasFolder ? "Choose a document on the left, or make a new one." : "Open a folder to start writing.")
          .foregroundStyle(Color(hex: theme.muted))
        Button(m.hasFolder ? "New Document" : "Open Folder…") { m.hasFolder ? m.newDocument() : m.chooseFolder() }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var footer: some View {
    HStack(spacing: 10) {
      if r.busy { ProgressView().controlSize(.small) }
      Text(r.reviewing ? r.status : m.status).lineLimit(1)
      Spacer()
      if r.reviewing {
        if !r.dropped.isEmpty {
          Button(r.showDropped ? "Hide what the checks dropped" : "What the checks dropped (\(r.dropped.count))") { r.showDropped.toggle() }
            .buttonStyle(.plain)
        }
        Picker("Loudness", selection: Binding(get: { r.loudness }, set: { r.loudness = $0 })) {
          ForEach(Loudness.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.menu).fixedSize()
        .help("Quiet: top 3 flags. Normal: top N (Settings). Everything: all of them.")
      }
    }
    .font(.system(size: 11))
    .foregroundStyle(Color(hex: theme.muted))
    .padding(.horizontal, 14).padding(.vertical, 6)
    .background(Color(hex: theme.chrome))
    .overlay(alignment: .top) { Rectangle().fill(Color(hex: theme.rule)).frame(height: 0.5) }
  }
}
