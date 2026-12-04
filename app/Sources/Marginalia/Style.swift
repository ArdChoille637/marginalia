import AppKit
import MarginaliaKit
import SwiftUI

/// Settings keys (UserDefaults). One place so menus, Settings and the editor agree.
enum Pref {
  static let theme = "theme", font = "fontName", size = "fontSize", lineHeight = "lineHeight"
  static let column = "columnWidth", focus = "focusMode", typewriter = "typewriter", spelling = "spellingUnderlines"
  static let loudness = "loudness", normalCount = "normalCount"
  static let beats = "beatsShown"
}

/// Everything the editor needs to draw itself.
struct EditorStyle: Equatable {
  var theme: ThemeSpec
  var fontName: String
  var fontSize: Double
  var lineHeight: Double
  var columnWidth: Double
  var focus: Bool
  var typewriter: Bool
  var spelling: Bool

  var font: NSFont {
    let size = CGFloat(fontSize)
    switch fontName {
    case "System Serif":
      let d = NSFont.systemFont(ofSize: size).fontDescriptor.withDesign(.serif)
      return d.flatMap { NSFont(descriptor: $0, size: size) } ?? NSFont.systemFont(ofSize: size)
    case "System Sans": return NSFont.systemFont(ofSize: size)
    case "Menlo": return NSFont(name: "Menlo", size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    default: return NSFont(name: fontName, size: size) ?? NSFont(name: "Georgia", size: size) ?? NSFont.systemFont(ofSize: size)
    }
  }
}

extension NSColor {
  convenience init(hex: String) {
    let (r, g, b) = rgb(fromHex: hex) ?? (0.5, 0.5, 0.5)
    self.init(srgbRed: r, green: g, blue: b, alpha: 1)
  }
}

extension Color {
  init(hex: String) { self.init(nsColor: NSColor(hex: hex)) }
}
