// What the app's own look reads from the system, step 8.5b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-LOOK.md: the fonts measured as AppKit draws them, the two questions
// lib/ui/measure.lua asks hs.styledtext and hs.drawing, and the macOS accent as the root's
// systemAccent reads it. One of the files the look rule leaves alone, test/drygate-swiftlook.lua,
// since it is where the look is made rather than a surface keeping one of its own.

import AppKit
import OlmLookModel

enum LookSource {
  static func font(_ name: String, _ size: Double) -> NSFont {
    NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size)
  }

  /// A font's metrics and a string's width in it.
  static var measure: LookModel.Measure {
    LookModel.Measure(metrics: { name, size in
      let f = font(name, size)
      return (Double(f.ascender), Double(f.descender), Double(f.capHeight))
    }, exact: { str, name, size in
      Double((str as NSString).size(withAttributes: [.font: font(name, size)]).width)
    })
  }

  /// The accent set in System Settings as #rrggbb, each channel rounded to a byte, nil when it has
  /// no sRGB form.
  static func accent() -> String? {
    guard let c = NSColor.controlAccentColor.usingColorSpace(.sRGB) else { return nil }
    func byte(_ v: CGFloat) -> Int { max(0, min(255, Int((v * 255 + 0.5).rounded(.down)))) }
    return String(format: "#%02x%02x%02x", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
  }
}
