import AppKit
import MarginaliaKit
import SwiftUI

/// Renders the beat panel (header and footer; ImageRenderer leaves ScrollView contents blank) to PNG.
@MainActor func renderPanel(_ b: BeatModel, theme: ThemeSpec, style: EditorStyle, to url: URL) {
  let r = ImageRenderer(content: BeatView(b: b, theme: theme, style: style).frame(width: 360, height: 420))
  r.scale = 2
  guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
        let png = rep.representation(using: .png, properties: [:]) else { print("  (render failed)"); return }
  try? png.write(to: url)
}
