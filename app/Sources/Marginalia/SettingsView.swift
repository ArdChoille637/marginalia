import MarginaliaKit
import SwiftUI

/// Settings → Appearance. Everything customisable, calm defaults (SPEC §4).
struct SettingsView: View {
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
      Picker("Theme", selection: $themeID) {
        ForEach(ThemeSpec.all) { t in
          HStack {
            RoundedRectangle(cornerRadius: 3).fill(Color(hex: t.paper))
              .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color(hex: t.rule)))
              .overlay(Text("Aa").font(.system(size: 9, design: .serif)).foregroundStyle(Color(hex: t.ink)))
              .frame(width: 26, height: 16)
            Text(t.label)
          }.tag(t.id)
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
    .frame(width: 460)
    .padding(.vertical, 8)
  }
}
