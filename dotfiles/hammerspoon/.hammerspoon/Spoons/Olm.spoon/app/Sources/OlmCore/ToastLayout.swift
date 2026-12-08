// The message, colour and report toasts laid out by Olm.app, step 8.7 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TOASTS.md. A port of lib/hints.lua's toast, its message, color and list, over the
// kit nodes they place, a text through PaneLayoutEngine, the swatch, a picture and the Dismiss chip of
// lib/ui/layout.lua's badge, answering the very elements host/bridge/pane.lua encodes, so the app
// paints its toasts through PaneElements as it paints a cheat sheet. The tokens are the pane tokens
// `~/.olm/run/chooser.json` hands the app, which carry the toasts' sizes since this step.
// test/fixtures/toasts/toasts.json pins it, recorded from the live Lua by
// test/fixtures-toast-record.lua and run by olm-fixtures.
//
// A report row's picture is written as the app it stands for, { app = bundle }, which PaneElements
// draws from the app's own icon. The Dismiss chip's two elements carry the click id dismiss.
//
// Nothing here touches a window, so a layout runs off the main thread.

import AppKit
@preconcurrency @testable import OlmChooser

public enum ToastLayout {
  /// One row of a report, the app its picture stands for, its name, one phrase and whether it is dimmed.
  public struct Row: Sendable, Equatable {
    public var bundle: String?
    public var label: String
    public var detail: String
    public var dim: Bool
    public init(bundle: String?, label: String, detail: String, dim: Bool) {
      self.bundle = bundle
      self.label = label
      self.detail = detail
      self.dim = dim
    }
  }

  /// One toast, what it says.
  public enum Toast: Sendable, Equatable {
    case message(String)
    case color(String)
    case report(title: String, rows: [Row], secondsLeft: Int)
  }

  /// The click id the report's Dismiss chip answers by.
  public static let dismiss = "dismiss"
  /// lib/hints.lua's toast.list minW and maxW.
  static let reportMinW = 320.0, reportMaxW = 640.0
  /// How long each toast stays up, root/compose.lua's timers, the report's a count of whole seconds.
  public static let messageSeconds = 1.2, colorSeconds = 1.1
  public static let reportSeconds = 5

  /// The content the panel draws inside its padding, at origin, and its size, as SheetGrid's.
  public typealias Built = SheetGrid.Built

  private static func number(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }

  private static func wire(_ c: PaneColor, times alpha: Double = 1) -> [String: Any] {
    ["red": c.red, "green": c.green, "blue": c.blue, "alpha": c.alpha * alpha]
  }

  private static func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [String: Any] {
    ["x": x, "y": y, "w": w, "h": h]
  }

  /// compose.lua's colorOf, a #RRGGBB as a colour, a mid grey for anything else.
  static func colorOf(_ hex: String) -> [String: Any] {
    let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
    guard digits.count == 6, let v = UInt32(digits, radix: 16) else { return ["white": 0.5] }
    return ["red": Double((v >> 16) & 0xff) / 255, "green": Double((v >> 8) & 0xff) / 255,
      "blue": Double(v & 0xff) / 255, "alpha": 1.0]
  }

  /// One toast laid out over one half's pane tokens, nil where they hold no type roles.
  public static func build(_ toast: Toast, tokens: Any?, measure: PaneMeasure = PaneMeasure()) -> Built? {
    guard let T = PaneTokens(tokens) else { return nil }
    let raw = tokens as? [String: Any] ?? [:]
    let engine = PaneLayoutEngine(T: T, measure: measure)
    let space = { (name: String) in T.space[name] ?? 0 }
    func textW(_ s: String, _ role: String) -> Double { measure.exact(s, T.role(role)).rounded(.up) }
    var els: [[String: Any]] = []
    var id: String?
    // A kit text in its rect, its colour faded by alpha, as SheetGrid's text.
    func text(_ str: String, _ role: String, color: String? = nil, align: String? = nil, lineBreak: String,
              _ x: Double, _ y: Double, _ w: Double, _ h: Double, alpha: Double = 1) {
      let (items, _) = engine.layout(.text(str, role, color: color, align: align, lineBreak: lineBreak),
        PaneRect(x: x, y: y, w: w, h: h))
      for case .text(let t) in items {
        var styled: [String: Any] = ["string": t.string, "font": t.font, "size": t.size, "color": wire(t.color, times: alpha),
          "alignment": t.align, "lineBreak": t.lineBreak, "lineHeight": t.lineHeight]
        if t.tight { styled["tight"] = true }
        var el: [String: Any] = ["type": "text", "frame": frame(t.frame.x, t.frame.y, t.frame.w, t.frame.h), "text": styled]
        if let id { el["id"] = id; el["trackMouseUp"] = true }
        els.append(el)
      }
    }
    let surface = number((raw["radius"] as? [String: Any])?["surface"]) ?? 0
    let nested = T.nestedRadius
    let icons = raw["icon"] as? [String: Any] ?? [:]

    switch toast {
    case .message(let str):
      let v = T.role("title")
      let w = textW(str, "title"), h = v.lineHeight
      text(str, "title", align: "center", lineBreak: "wordWrap", 0, (h - v.lineHeight) / 2, w, v.lineHeight)
      return Built(w: w, h: h, elements: els, pad: T.pad, radius: surface)

    case .color(let hex):
      let swatch = number(icons["swatch"]) ?? 0, v = T.role("code"), gap = space("l")
      let bw = number((raw["stroke"] as? [String: Any])?["border"]) ?? 1
      let w = swatch + gap + textW(hex, "code"), h = max(swatch, v.lineHeight)
      let r = nested
      els.append(["type": "rectangle", "action": "fill", "fillColor": colorOf(hex),
        "roundedRectRadii": ["xRadius": r, "yRadius": r], "frame": frame(0, (h - swatch) / 2, swatch, swatch)])
      // The outline inside the swatch, inset by half its width, its corner less half its width.
      let inner = max(0, r - bw / 2)
      els.append(["type": "rectangle", "action": "stroke", "strokeColor": wire(T.colors["border"] ?? PaneColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)),
        "strokeWidth": bw, "roundedRectRadii": ["xRadius": inner, "yRadius": inner],
        "frame": frame(bw / 2, (h - swatch) / 2 + bw / 2, swatch - bw, swatch - bw)])
      text(hex, "code", lineBreak: "wordWrap", swatch + gap, (h - v.lineHeight) / 2, w - swatch - gap, v.lineHeight)
      return Built(w: w, h: h, elements: els, pad: T.pad, radius: surface)

    case .report(let title, let rows, let secondsLeft):
      let button = (raw["badge"] as? [String: Any])?["button"] as? [String: Any] ?? [:]
      let chipH = number(button["height"]) ?? 0, padX = number(button["padX"]) ?? 0
      let chipRole = button["text"] as? String ?? "caption"
      let head = T.role("title"), label = T.role("body"), detail = T.role("caption")
      let icon = number(icons["sheet"]) ?? 0, gap = space("m")
      let muted = number(raw["muted"]) ?? 1
      let titleH = head.lineHeight + space("m")
      let rowH = max(icon, label.lineHeight) + 2 * space("s")
      let barH = chipH + 2 * space("s")
      var w = textW(title, "title")
      for r in rows { w = max(w, icon + gap + textW(r.label, "body") + gap * 2 + textW(r.detail, "caption")) }
      w = min(max(w, reportMinW), reportMaxW)
      let h = titleH + Double(rows.count) * rowH + barH

      text(title, "title", lineBreak: "wordWrap", 0, 0, w, head.lineHeight)
      for (i, r) in rows.enumerated() {
        let y = titleH + Double(i) * rowH
        let alpha = r.dim ? muted : 1
        if let bundle = r.bundle {
          els.append(["type": "image", "image": ["app": bundle], "imageAlpha": alpha, "imageScaling": "scaleProportionally",
            "frame": frame(0, y + (rowH - icon) / 2, icon, icon)])
        }
        let x = icon + gap
        let detailW = textW(r.detail, "caption")
        text(r.label, "body", lineBreak: "truncateTail", x, y + (rowH - label.lineHeight) / 2,
          w - x - detailW - gap, label.lineHeight, alpha: alpha)
        text(r.detail, "caption", align: "right", lineBreak: "wordWrap", w - detailW, y + (rowH - detail.lineHeight) / 2,
          detailW, detail.lineHeight, alpha: alpha)
      }
      // The bottom bar, the countdown on the left and Dismiss as a chip on the right.
      let fy = h - barH
      let word = "Dismiss"
      let chipW = max(chipH, textW(word, chipRole) + 2 * padX)
      let countdown = secondsLeft > 0 ? "Closing in \(secondsLeft)" : ""
      text(countdown, "caption", lineBreak: "wordWrap", 0, fy + (barH - detail.lineHeight) / 2, w - chipW - gap,
        detail.lineHeight)
      let cx = w - chipW, cy = fy + (barH - chipH) / 2
      let foreground = T.colors["foreground"] ?? PaneColor(red: 0, green: 0, blue: 0, alpha: 1)
      let keycap = (raw["keycap"] as? [String: Any]).flatMap { c -> PaneColor? in
        guard let r = number(c["red"]), let g = number(c["green"]), let b = number(c["blue"]) else { return nil }
        return PaneColor(red: r, green: g, blue: b, alpha: number(c["alpha"]) ?? 1)
      } ?? foreground
      els.append(["type": "rectangle", "action": "fill", "fillColor": wire(keycap),
        "roundedRectRadii": ["xRadius": nested, "yRadius": nested], "frame": frame(cx, cy, chipW, chipH),
        "id": dismiss, "trackMouseUp": true])
      let v = T.role(chipRole)
      id = dismiss
      // A chip's word is the foreground whatever its role's colour, lib/ui/layout.lua's badge.
      text(word, chipRole, color: "foreground", align: "center", lineBreak: "wordWrap", cx, cy + (chipH - v.lineHeight) / 2, chipW, v.lineHeight)
      id = nil
      return Built(w: w, h: h, elements: els, pad: T.pad, radius: surface)
    }
  }
}
