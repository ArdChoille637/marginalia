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

/// Widths of the writing column and the side panels. Only the detail column (writing plus open panels) gets a least
/// width; the binder is the split view's own business (dragged anywhere from 180 to 360 pt, or hidden), so the window's
/// least width always follows the binder's real width and a panel never runs off the window's edge.
enum PanelWidths {
  static let editorMin: CGFloat = 280, review: CGFloat = 340, beats: CGFloat = 360, rule: CGFloat = 0.5

  /// The detail column's least width: the writing (at least 280 pt) and whichever panels are open; never under 530 pt
  /// (with the binder at its usual 230 pt, the window's old 760-pt floor).
  static func detailMin(reviewing: Bool, beatsShown: Bool) -> CGFloat {
    max(530, editorMin + (reviewing ? review + rule : 0) + (beatsShown ? beats + rule : 0))
  }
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
