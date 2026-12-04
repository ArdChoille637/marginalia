import AppKit
import UniformTypeIdentifiers
import MarginaliaKit
import SwiftUI

/// Settings: Appearance (SPEC §4), Review (loudness, muted kinds), Data (metrics, SPEC §3.5).
struct SettingsView: View {
  @ObservedObject var m: AppModel
  @ObservedObject var r: ReviewModel

  var body: some View {
    TabView {
      AppearanceSettings().tabItem { Label("Appearance", systemImage: "textformat") }
      ReviewSettings(r: r).tabItem { Label("Review", systemImage: "text.magnifyingglass") }
      DataSettings(m: m).tabItem { Label("Data", systemImage: "externaldrive") }
    }
    .frame(width: 500)
  }
}

struct AppearanceSettings: View {
  @AppStorage(Pref.theme) private var themeID = "linen"
  @AppStorage(Pref.font) private var fontName = "Georgia"
  @AppStorage(Pref.size) private var fontSize = 18.0
  @AppStorage(Pref.lineHeight) private var lineHeight = 1.5
  @AppStorage(Pref.column) private var columnWidth = 680.0
  @AppStorage(Pref.focus) private var focus = false
  @AppStorage(Pref.typewriter) private var typewriter = false
  @AppStorage(Pref.spelling) private var spelling = false

  var body: some View {
    Form {
      // Plain text rows: a pop-up menu can't draw shapes, so swatch rows showed up blank. The preview sits beside it.
      LabeledContent("Theme") {
        HStack(spacing: 8) {
          let t = ThemeSpec.named(themeID)
          RoundedRectangle(cornerRadius: 3).fill(Color(hex: t.paper))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color(hex: t.rule)))
            .overlay(Text("Aa").font(.system(size: 9, design: .serif)).foregroundStyle(Color(hex: t.ink)))
            .frame(width: 26, height: 16)
          Picker("Theme", selection: $themeID) {
            ForEach(ThemeSpec.all) { Text($0.label).tag($0.id) }
          }
          .labelsHidden().fixedSize()
        }
      }
      Picker("Font", selection: $fontName) {
        ForEach(editorFontChoices, id: \.self) { Text($0).tag($0) }
      }
      LabeledContent("Size") {
        HStack {
          Slider(value: $fontSize, in: 11...40, step: 1)
          Text("\(Int(fontSize)) pt").monospacedDigit().frame(width: 44, alignment: .trailing)
        }
      }
      LabeledContent("Line height") {
        HStack {
          Slider(value: $lineHeight, in: 1.0...2.2, step: 0.05)
          Text(String(format: "%.2f", lineHeight)).monospacedDigit().frame(width: 44, alignment: .trailing)
        }
      }
      LabeledContent("Column width") {
        HStack {
          Slider(value: $columnWidth, in: 420...1100, step: 10)
          Text("\(Int(columnWidth))").monospacedDigit().frame(width: 44, alignment: .trailing)
        }
      }
      Toggle("Focus mode (dim all but the current paragraph)", isOn: $focus)
      Toggle("Typewriter scrolling (keep the current line mid-window)", isOn: $typewriter)
      Toggle("Spelling underlines (macOS draws them in red)", isOn: $spelling)
      Button("Reset to defaults") {
        themeID = "linen"; fontName = "Georgia"; fontSize = 18; lineHeight = 1.5
        columnWidth = 680; focus = false; typewriter = false; spelling = false
      }
    }
    .formStyle(.grouped)
    .padding(.vertical, 8)
  }
}

struct ReviewSettings: View {
  @ObservedObject var r: ReviewModel
  @AppStorage(Pref.normalCount) private var normalCount = 8

  var body: some View {
    Form {
      Picker("Loudness", selection: Binding(get: { r.loudness }, set: { r.loudness = $0 })) {
        ForEach(Loudness.allCases) { Text($0.label).tag($0) }
      }
      Stepper("Normal shows up to \(normalCount) flags per document", value: $normalCount, in: 1...30)
        .onChange(of: normalCount) { _, _ in r.settingsChanged() }
      Section("Never flagged") {
        if r.mutedTypes.isEmpty {
          Text("Nothing muted. On any card, “Never flag …” adds that kind here.").foregroundStyle(.secondary)
        } else {
          ForEach(r.mutedTypes.sorted(), id: \.self) { t in
            HStack {
              Text(EssayTables.display[t] ?? t)
              Spacer()
              Button("Flag again") { r.unmute(t) }
            }
          }
        }
      }
    }
    .formStyle(.grouped)
    .padding(.vertical, 8)
  }
}

struct DataSettings: View {
  @ObservedObject var m: AppModel

  var body: some View {
    Form {
      Section {
        Text("Marginalia keeps your thesis, cached reviews, what the checks dropped, dismissals and metrics in a hidden .marginalia folder inside your writing folder. Nothing leaves this Mac. Metrics are never shown while you write; they're for the monthly recap later (Phase 2).")
          .font(.callout).foregroundStyle(.secondary)
      }
      Section("Pronunciations") {
        Text("The beat view uses the CMU Pronouncing Dictionary, copyright 1993–2015 Carnegie Mellon University, under its licence.")
          .font(.callout).foregroundStyle(.secondary)
        if let licence = Bundle.main.url(forResource: "CMUdict-LICENSE", withExtension: "txt") {
          Button("Show the Licence") { NSWorkspace.shared.open(licence) }
        }
      }
      if let db = m.db {
        LabeledContent("Database") { Text(db.url.path).font(.caption).textSelection(.enabled).lineLimit(2) }
        HStack {
          Button("Export Metrics as CSV…") { export(db) }
          Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([db.url]) }
        }
        Button("Delete All Metrics…", role: .destructive) { confirmWipe(db) }
      } else {
        Text("Open a folder first.").foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .padding(.vertical, 8)
  }

  private func export(_ db: AppDatabase) {
    let p = NSSavePanel()
    p.nameFieldStringValue = "marginalia-metrics.csv"
    p.allowedContentTypes = [.commaSeparatedText]
    if p.runModal() == .OK, let url = p.url { try? db.metricsCSV().write(to: url, atomically: true, encoding: .utf8) }
  }

  private func confirmWipe(_ db: AppDatabase) {
    let a = NSAlert()
    a.messageText = "Delete all metrics?"
    a.informativeText = "This removes every recorded metric for this folder. It can't be undone. Your writing, thesis and review cache stay."
    a.addButton(withTitle: "Delete Metrics")
    a.addButton(withTitle: "Cancel")
    if a.runModal() == .alertFirstButtonReturn { db.wipeMetrics() }
  }
}
