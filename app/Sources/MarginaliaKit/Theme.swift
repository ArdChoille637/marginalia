import Foundation

/// Theme tokens from the v0.1 mockup (design/mockup-v0.1). No red token, on purpose (SPEC §4).
public struct ThemeSpec: Identifiable, Hashable, Sendable {
  public let id: String
  public let label: String
  public let isDark: Bool
  public let chrome, paper, ink, muted, mark, markSoft, panel, rule: String
  /// Binder highlight behind white text: calm, and at least 4.5:1 contrast with white.
  public let selection: String

  public static let all: [ThemeSpec] = [
    ThemeSpec(id: "linen", label: "Linen", isDark: false,
              chrome: "#E9E2D6", paper: "#F6F1E8", ink: "#2E2A26", muted: "#625A51",
              mark: "#8A5F36", markSoft: "#EAD9C3", panel: "#EFE8DC", rule: "#D6CBB9", selection: "#6B5E50"),
    ThemeSpec(id: "slate", label: "Slate", isDark: true,
              chrome: "#1B1E22", paper: "#24282D", ink: "#E4DFD7", muted: "#A69F95",
              mark: "#D0A877", markSoft: "#3E3933", panel: "#202328", rule: "#3A3F46", selection: "#4F5560"),
    ThemeSpec(id: "sepia", label: "Sepia", isDark: false,
              chrome: "#E4D6B8", paper: "#F1E6CC", ink: "#3A2E21", muted: "#63523D",
              mark: "#7E5329", markSoft: "#E2CDA4", panel: "#EADCBD", rule: "#CDBA93", selection: "#6E5A40"),
    ThemeSpec(id: "contrast", label: "High contrast", isDark: false,
              chrome: "#E6E6E6", paper: "#FFFFFF", ink: "#000000", muted: "#333333",
              mark: "#0047A3", markSoft: "#D6E4F7", panel: "#F2F2F2", rule: "#8A8A8A", selection: "#0047A3"),
  ]

  public static func named(_ id: String) -> ThemeSpec { all.first { $0.id == id } ?? all[0] }
}

/// "#RRGGBB" → (r, g, b) in 0…1. Returns nil for anything else.
public func rgb(fromHex hex: String) -> (Double, Double, Double)? {
  var s = hex.trimmingCharacters(in: .whitespaces)
  if s.hasPrefix("#") { s.removeFirst() }
  guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
  return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
}

/// Fonts offered in Settings. All ship with macOS; "System Serif" is New York.
public let editorFontChoices: [String] = ["Georgia", "Iowan Old Style", "Charter", "System Serif", "Palatino", "System Sans", "Menlo"]

/// WCAG contrast ratio between two "#RRGGBB" colours (1…21).
public func contrastRatio(_ a: String, _ b: String) -> Double {
  func lum(_ h: String) -> Double {
    guard let (r, g, b) = rgb(fromHex: h) else { return 0 }
    func ch(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
  }
  let (x, y) = (lum(a), lum(b))
  return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}
