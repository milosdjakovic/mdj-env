// A leader's cheat sheet laid out by Olm.app, step 8.6d3 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. A port of lib/cheatsheet.lua's _build, its grid arithmetic, and of the kit
// nodes it places, the key chip of lib/ui/keycap.lua, a text through PaneLayoutEngine and an icon,
// answering the very elements the sheet notification carries, as host/bridge/pane.lua encodes them,
// so the app paints its own sheet through PaneElements as it paints Hammerspoon's. The tokens are the
// pane tokens `~/.olm/run/chooser.json` hands the app, lib/chooser/providers/swift/pane.lua's, which
// carry the cheat chip and its fill since this step. test/fixtures/keys/sheetgrid.json pins
// it, recorded from the live Lua by test/fixtures-sheetgrid-record.lua and run by olm-fixtures.
//
// A picture is written as the app it stands for, { app = bundle }, which PaneElements draws from the
// app's own icon, so a picture is compared by what it stands for and never by its bytes.
//
// Nothing here touches a window, so a layout runs off the main thread.

import AppKit
@preconcurrency @testable import OlmChooser

public enum SheetGrid {
  /// One row of a section, its chord's glyphs, its label and the bundle its icon stands for.
  public struct Row: Sendable {
    public var glyphs: [String]
    public var label: String
    public var icon: String?
    public init(glyphs: [String], label: String, icon: String? = nil) {
      self.glyphs = glyphs
      self.label = label
      self.icon = icon
    }
  }

  /// One section as the renderer takes it, its title, fades and the layout fields it states.
  public struct Section: Sendable {
    public var title: String?
    public var alpha: Double
    public var titleAlpha: Double?
    public var layout: [String: Double]
    public var rows: [Row]
    public init(title: String?, alpha: Double = 1, titleAlpha: Double? = nil, layout: [String: Double] = [:], rows: [Row]) {
      self.title = title
      self.alpha = alpha
      self.titleAlpha = titleAlpha
      self.layout = layout
      self.rows = rows
    }
  }

  /// host/leadersheet's RENDERER_FIELDS, what a leader's layout hands the renderer.
  public static let rendererFields = ["columns", "colWidth", "iconSize", "gap", "groupGap", "badgeWidth"]
  /// lib/cheatsheet.lua's DEFAULTS.
  static let defaults: [String: Double] = ["columns": 2, "colWidth": 250, "iconSize": 0, "gap": 12, "groupGap": 20]
  /// lib/cheatsheet.lua's PADDING_SCALE, the panel pads twice the kit's pad unless a padding is set.
  public static let paddingScale = 2.0

  /// The chip and its fill the pane tokens carry beside what PaneTokens reads.
  struct Chip {
    var height = 0.0, padX = 0.0, gap = 0.0
    var role = "body"
    /// The chip's fill, lib/ui/style.lua's keycapColor resolved for the half.
    var keycap: PaneColor?
    var surfaceRadius = 0.0
    /// The chip's corner as a share of its height, lib/ui/style.lua's badge round, nil for none.
    var round: Double?
    init(_ value: Any?) {
      let o = value as? [String: Any] ?? [:]
      func number(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
      }
      let cheat = (o["badge"] as? [String: Any])?["cheat"] as? [String: Any] ?? [:]
      height = number(cheat["height"]) ?? 0
      padX = number(cheat["padX"]) ?? 0
      gap = number(cheat["gap"]) ?? 0
      role = cheat["text"] as? String ?? "body"
      round = number(cheat["round"])
      if let c = o["keycap"] as? [String: Any], let r = number(c["red"]), let g = number(c["green"]), let b = number(c["blue"]) {
        keycap = PaneColor(red: r, green: g, blue: b, alpha: number(c["alpha"]) ?? 1)
      }
      surfaceRadius = number((o["radius"] as? [String: Any])?["surface"]) ?? 0
    }
  }

  /// The content the panel draws inside its padding, at origin, and its size.
  public struct Built {
    public var w: Double
    public var h: Double
    public var elements: [[String: Any]]
    /// The panel's padding on every side, which the content is shifted by inside the panel.
    public var pad: Double = 0
    /// The surface's corner, what the panel's glass takes.
    public var radius: Double = 0
  }

  private static func px(_ n: Double) -> Double { (n + 0.5).rounded(.down) }

  private static func wire(_ c: PaneColor, times alpha: Double = 1) -> [String: Any] {
    ["red": c.red, "green": c.green, "blue": c.blue, "alpha": c.alpha * alpha]
  }

  private static func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [String: Any] {
    ["x": x, "y": y, "w": w, "h": h]
  }

  /// lib/cheatsheet.lua's _build over one half's pane tokens. layout is the leader's renderer
  /// fields, padding the panel's, nil for twice the kit's pad. nil where the tokens hold no type roles.
  public static func build(_ sections: [Section], layout: [String: Double], tokens: Any?, padding: Double? = nil,
                           measure: PaneMeasure = PaneMeasure()) -> Built? {
    guard let T = PaneTokens(tokens) else { return nil }
    let chip = Chip(tokens)
    let shown = sections.filter { !$0.rows.isEmpty }
    let pad = padding ?? paddingScale * T.pad
    guard !shown.isEmpty else { return Built(w: 0, h: 0, elements: [], pad: pad, radius: chip.surfaceRadius) }
    let engine = PaneLayoutEngine(T: T, measure: measure)

    // The derived heights under the fixed defaults, then the model's fields, then each section's.
    var base: [String: Double] = ["badgeHeight": chip.height, "badgeWidth": chip.height,
      "rowHeight": chip.height + (T.space["m"] ?? 0),
      "titleHeight": T.role("section").lineHeight + (T.space["m"] ?? 0)]
    for (k, v) in defaults { base[k] = v }
    var L: [String: Double] = [:]
    for (k, v) in base { L[k] = layout[k] ?? v }
    let layouts = shown.map { s -> [String: Double] in
      var l: [String: Double] = [:]
      for (k, v) in L { l[k] = s.layout[k] ?? v }
      return l
    }
    func rowsFor(_ n: Int, _ columns: Double) -> Double { (Double(n) / columns).rounded(.up) }

    var w = 0.0
    for l in layouts { w = max(w, l["columns"]! * l["colWidth"]!) }
    var h = 0.0
    for (i, s) in shown.enumerated() {
      if i > 0 { h += L["groupGap"]! }
      if s.title != nil { h += layouts[i]["titleHeight"]! }
      h += rowsFor(s.rows.count, layouts[i]["columns"]!) * layouts[i]["rowHeight"]!
    }
    func rowSlack(_ l: [String: Double]) -> Double { (l["rowHeight"]! - l["badgeHeight"]!) / 2 }
    let section = T.role("section")
    let topTrim = shown[0].title != nil ? (section.lineHeight - section.capHeight) / 2 : rowSlack(layouts[0])
    let bottomTrim = rowSlack(layouts[shown.count - 1])
    h = h - topTrim - bottomTrim

    var els: [[String: Any]] = []
    // A text kit node in its rect, rounded as _place rounds, its colour faded by alpha.
    func text(_ str: String, _ variant: String, _ x: Double, _ y: Double, _ w: Double, _ hh: Double, _ alpha: Double) {
      let rect = PaneRect(x: px(x), y: px(y), w: px(w), h: px(hh))
      let (items, _) = engine.layout(.text(str, variant, lineBreak: "wordWrap"), rect)
      for case .text(let t) in items {
        var styled: [String: Any] = ["string": t.string, "font": t.font, "size": t.size, "color": wire(t.color, times: alpha),
          "alignment": t.align, "lineBreak": t.lineBreak, "lineHeight": t.lineHeight]
        if t.tight { styled["tight"] = true }
        els.append(["type": "text", "frame": frame(t.frame.x, t.frame.y, t.frame.w, t.frame.h), "text": styled])
      }
    }
    let foreground = T.colors["foreground"] ?? PaneColor(red: 0, green: 0, blue: 0, alpha: 1)
    let key = T.role(chip.role)
    let ascender = Double(key.nsFont.ascender), descender = key.descender
    // keycap.lua's radius, the sheet's badge height times the round share, 0 on a square surface,
    // the corner nested across the padding where the tokens name no share.
    let radius = chip.surfaceRadius <= 0 ? 0 : chip.round.map { L["badgeHeight"]! * $0 } ?? max(0, chip.surfaceRadius - pad)

    var cursor = -topTrim
    for (i, s) in shown.enumerated() {
      let SL = layouts[i]
      let columns = SL["columns"]!, colWidth = SL["colWidth"]!, rowHeight = SL["rowHeight"]!
      let badgeHeight = SL["badgeHeight"]!, badgeWidth = SL["badgeWidth"]!, gap = SL["gap"]!, iconSize = SL["iconSize"]!
      if i > 0 { cursor += L["groupGap"]! }
      if let title = s.title {
        text(title, "section", 0, cursor, columns * colWidth, section.lineHeight, s.titleAlpha ?? s.alpha)
        cursor += SL["titleHeight"]!
      }
      let alpha = s.alpha
      let body = T.role("body")
      for (n, r) in s.rows.enumerated() {
        let col = Double(n % Int(columns)), row = Double(n / Int(columns))
        let x = col * colWidth
        let y = cursor + row * rowHeight
        let badgeTop = y + (rowHeight - badgeHeight) / 2

        // keycap.lua's one chip, its keys centred, each glyph on the badge's baseline.
        let widths = r.glyphs.map { measure.exact($0, key).rounded(.up) }
        let inner = widths.reduce(0, +) + chip.gap * Double(max(0, widths.count - 1))
        let capW = max(inner + 2 * chip.padX, badgeWidth)
        let bw = max(badgeWidth, capW)
        let cx = px(x), cy = px(badgeTop)
        els.append(["type": "rectangle", "action": "fill",
          "fillColor": wire(chip.keycap ?? foreground, times: alpha),
          "roundedRectRadii": ["xRadius": radius, "yRadius": radius],
          "frame": frame(px(cx), px(cy), capW, badgeHeight)])
        var gx = cx + (capW - inner) / 2
        // The chip takes the layout's badge height, as _rowsElements hands the cheat badge.
        let baseline = cy + badgeHeight / 2 + key.capHeight / 2
        for (j, g) in r.glyphs.enumerated() {
          if j > 0 { gx += chip.gap }
          els.append(["type": "text", "text": g, "textFont": key.font, "textSize": key.size,
            "textColor": wire(foreground, times: alpha), "textAlignment": "center", "textLineBreak": "clip",
            "frame": frame(px(gx), px(baseline - ascender), widths[j], px(2 * (ascender - descender)))])
          gx += widths[j]
        }
        var labelX = x + bw + gap

        if iconSize > 0, let icon = r.icon {
          let iy = y + (rowHeight - iconSize) / 2
          els.append(["type": "image", "image": ["app": icon], "imageAlpha": alpha, "imageScaling": "scaleProportionally",
            "frame": frame(px(labelX), px(iy), iconSize, iconSize)])
          labelX += iconSize + gap
        }

        let labelW = colWidth - (labelX - x) - gap
        text(r.label, "body", labelX, y + (rowHeight - body.lineHeight) / 2, labelW, body.lineHeight, alpha)
      }
      cursor += rowsFor(s.rows.count, columns) * rowHeight
    }
    return Built(w: w, h: h, elements: els, pad: pad, radius: chip.surfaceRadius)
  }

  /// The elements moved by the panel's padding, as lib/panel.lua hands its backend the content.
  public static func shifted(_ built: Built) -> [[String: Any]] {
    built.elements.map { e in
      var e = e
      if var f = e["frame"] as? [String: Any] {
        f["x"] = ((f["x"] as? Double) ?? 0) + built.pad
        f["y"] = ((f["y"] as? Double) ?? 0) + built.pad
        e["frame"] = f
      }
      return e
    }
  }

  /// What differs between a sheet Hammerspoon sent and the app's own, its size, its corner and each
  /// element, frames within half a point and every other number within a millionth, a picture by
  /// its place and fade alone since the two name it differently. Five at most.
  public static func differences(sent: [String: Any], own: Built) -> [String] {
    var out: [String] = []
    func num(_ v: Any?) -> Double? {
      guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
      return n.doubleValue
    }
    func same(_ want: Any?, _ got: Any?, _ at: String, frame: Bool) {
      guard out.count < 5 else { return }
      if let w = num(want), let g = num(got) {
        if abs(w - g) > (frame ? 0.5 : 1e-6) { out.append("\(at) \(w) against \(g)") }
      } else if let w = want as? [String: Any], let g = got as? [String: Any] {
        for k in Set(w.keys).union(g.keys).sorted() { same(w[k], g[k], at + "." + k, frame: frame || k == "frame") }
      } else if let w = want as? String, let g = got as? String {
        if w != g { out.append("\(at) \(w) against \(g)") }
      } else if let w = want as? Bool, let g = got as? Bool {
        if w != g { out.append("\(at) \(w) against \(g)") }
      } else if want != nil || got != nil {
        out.append("\(at) \(want.map { "\($0)" } ?? "nil") against \(got.map { "\($0)" } ?? "nil")")
      }
    }
    let f = sent["frame"] as? [String: Any] ?? [:]
    same(f["w"], own.w + 2 * own.pad, "w", frame: true)
    same(f["h"], own.h + 2 * own.pad, "h", frame: true)
    same(sent["radius"], own.radius, "radius", frame: true)
    let want = sent["elements"] as? [[String: Any]] ?? []
    let got = shifted(own)
    if want.count != got.count { out.append("\(want.count) elements sent, \(got.count) laid out") }
    for (i, (w, g)) in zip(want, got).enumerated() {
      var w = w, g = g
      if w["type"] as? String == "image", g["type"] as? String == "image" { w["image"] = nil; g["image"] = nil }
      same(w, g, "element \(i + 1)", frame: false)
    }
    return out
  }
}
