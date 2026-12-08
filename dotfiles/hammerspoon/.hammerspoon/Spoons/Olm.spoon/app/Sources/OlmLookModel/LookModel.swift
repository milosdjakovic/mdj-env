// The look Olm.app draws with, worked out by the app, step 8.5a of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-LOOK.md. The document Hammerspoon writes into ~/.olm/run/chooser.json today, from
// the same inputs: settings.toml's surface, spacing and motion, typography.toml with the fonts and
// sizes saved in Olm Settings over it, the glass palette with the saved highlight over it and the
// macOS accent, and two font measurements handed in. Ported from lib/ui/style.lua's token builder,
// lib/ui/toml.lua, root/uispec.lua's spec, lib/ui/themes.lua and lib/ui/appearance.lua for the
// palette, the chooser engine's derived layout and lib/chooser/rowheight.lua, the swift view's
// restyle and place, lib/chooser/providers/swift/pane.lua's tokens and the bar's sizes, and held to
// test/fixtures/look/look.json, recorded from the Lua by test/look-record.lua.

import Foundation
import OlmSettingsModel

public enum LookModel {
  public typealias Color = [String: Double]

  /// What the fonts answer, a role's metrics and a string's exact width.
  public struct Measure {
    public var metrics: (String, Double) -> (ascender: Double, descender: Double, capHeight: Double)
    public var exact: (String, String, Double) -> Double
    public init(metrics: @escaping (String, Double) -> (ascender: Double, descender: Double, capHeight: Double),
      exact: @escaping (String, String, Double) -> Double) {
      self.metrics = metrics
      self.exact = exact
    }
  }

  /// Everything the look is made of.
  public struct Inputs {
    /// settings.toml's three blocks.
    public var surface: [String: Any] = [:]
    public var spacing: [String: Any] = [:]
    public var motion: [String: Any] = [:]
    /// typography.toml's text, nil when there is no file.
    public var typography: String?
    /// The glass palette's text.
    public var palette: String?
    /// The values saved in Olm Settings, by id.
    public var saved: [String: Any] = [:]
    /// The macOS accent as #rrggbb, nil when it cannot be read.
    public var accent: String?
    public init() {}
  }

  // MARK: lib/ui/style.lua

  static let shippedColors: [String: [String: String]] = [
    "dark": ["foreground": "#ebebeb", "subtext": "#8c8c8c", "background": "#29292e", "border": "#59575c",
      "highlight": "#454549", "primary": "#a58be0", "secondary": "#6fc7a0", "tertiary": "#d9a066"],
    "light": ["foreground": "#262626", "subtext": "#6b6b6b", "background": "#cecace", "border": "#a09f9f",
      "highlight": "#bbb7bb", "primary": "#6a4cb8", "secondary": "#2f7d5c", "tertiary": "#a35f1a"],
  ]
  static let shippedFonts = ["ui": ".AppleSystemUIFont", "mono": ".AppleSystemUIFontMonospaced"]
  static let shippedSizes: [String: Double] = ["title": 20, "body": 16, "caption": 14, "section": 14, "code": 14]
  static let roles = ["title", "body", "caption", "section", "code"]
  static let roleRules: [String: (font: String, color: String)] = [
    "title": ("ui", "foreground"), "body": ("ui", "foreground"), "caption": ("ui", "subtext"),
    "section": ("ui", "subtext"), "code": ("mono", "foreground"),
  ]
  static let colorRoles = ["foreground", "subtext", "background", "border", "highlight", "primary", "secondary", "tertiary"]
  static let space: [String: Double] = ["xs": 2, "xss": 4, "s": 6, "sm": 8, "m": 10, "l": 14, "lg": 16, "xl": 20]
  static let alpha: [String: Double] = ["dim": 0.4, "fade": 0.55, "muted": 0.5, "keycap": 0.14]
  static let stroke: [String: Double] = ["border": 1, "graph": 1.5, "symbol": 0.3]
  static let icon: [String: Double] = ["row": 28, "list": 28, "sheet": 32, "swatch": 26]
  static var shippedMotion: [String: Any] { [
    "open": 0.14, "close": 0.09, "rise": 4.0, "scale": 0.98,
    "paneOpen": 0.2, "paneClose": 0.1, "paneFade": 0.06, "reshape": 0.18, "paneContent": 0.12,
    "openCurve": [0.2, 0.8, 0.2, 1.0], "closeCurve": [0.4, 0.0, 1.0, 1.0],
    "paneCurve": [0.4, 0.0, 0.2, 1.0], "paneCloseCurve": [0.25, 0.6, 0.3, 1.0],
    "reshapeCurve": [0.42, 0.0, 0.58, 1.0], "fitCurve": [0.2, 0.8, 0.2, 1.0],
  ] }
  static let badgeRules: [String: (role: String, padY: String, padX: String, gap: String?, minWidth: Double?)] = [
    "cheat": ("body", "s", "m", nil, nil),
    "hint": ("code", "xs", "s", "xss", 0),
    "button": ("caption", "s", "l", nil, nil),
  ]

  static func lineHeight(_ size: Double) -> Double { (size * 1.35).rounded(.up) }

  /// lib/ui/style.lua's hexColor, #rrggbb or #rrggbbaa, the # optional.
  public static func hexColor(_ hex: String?) -> Color? {
    guard var s = hex else { return nil }
    if s.hasPrefix("#") { s.removeFirst() }
    guard s.count == 6 || s.count == 8, s.allSatisfy(\.isHexDigit) else { return nil }
    func byte(_ i: Int) -> Double {
      let start = s.index(s.startIndex, offsetBy: i)
      return Double(Int(s[start..<s.index(start, offsetBy: 2)], radix: 16)!) / 255
    }
    return ["red": byte(0), "green": byte(2), "blue": byte(4), "alpha": s.count == 8 ? byte(6) : 1.0]
  }

  static func faded(_ c: Color, _ factor: Double) -> Color {
    var out = c
    out["alpha"] = (c["alpha"] ?? 1) * factor
    return out
  }

  public static func nestedRadius(_ outer: Double, _ gap: Double) -> Double { max(0, outer - gap) }

  /// lib/ui/style.lua's round share of a key chip's height, the cheat and hint badges alike.
  static let keycapRound = 0.2

  /// lib/ui/style.lua's keycapRadius, a chip's height times its round share, 0 on a square surface.
  static func keycapRadius(_ T: Tokens, _ size: String) -> Double {
    (T.radius["surface"] ?? 0) <= 0 ? 0 : T.badgeNumber(size, "height") * keycapRound
  }

  /// lib/ui/style.lua's keycapColor, a key chip's fill, the foreground at the keycap alpha.
  static func keycapColor(_ T: Tokens) -> Color { faded(T.colors["foreground"]!, T.alpha["keycap"]!) }

  // MARK: lib/ui/toml.lua

  /// The kit's subset, sections, key = "string" and, with numbers, key = whole number, nil when a
  /// line is none of those or a key or section is given twice.
  static func parse(_ text: String, numbers: Bool) -> [String: [String: Any]]? {
    var out: [String: [String: Any]] = ["": [:]]
    var current = ""
    for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
      var line = String(raw)
      if line.hasSuffix("\r") { line.removeLast() }
      let t = line.trimmingCharacters(in: .whitespaces)
      if t.isEmpty || t.hasPrefix("#") { continue }
      if let m = t.wholeMatch(of: /\[([A-Za-z0-9_\-.]+)\]\s*(#.*)?/) {
        let name = String(m.1)
        if out[name] != nil { return nil }
        out[name] = [:]
        current = name
        continue
      }
      var key: String?, value: Any?
      if let m = t.wholeMatch(of: /([A-Za-z0-9_\-]+)\s*=\s*"([^"]*)"(\s+#.*)?/) {
        key = String(m.1); value = String(m.2)
      } else if numbers, let m = t.wholeMatch(of: /([A-Za-z0-9_\-]+)\s*=\s*(-?\d+)(\s+#.*)?/) {
        key = String(m.1); value = Double(m.2)
      }
      guard let key, let value else { return nil }
      if out[current]?[key] != nil { return nil }
      out[current]?[key] = value
    }
    return out
  }

  /// lib/ui/style.lua's loadTypography, only the valid keys, fonts and sizes.
  static func typography(_ text: String?) -> (fonts: [String: String], sizes: [String: Double]) {
    guard let text, let parsed = parse(text, numbers: true) else { return ([:], [:]) }
    var fonts: [String: String] = [:], sizes: [String: Double] = [:]
    for key in shippedFonts.keys {
      if let v = parsed["fonts"]?[key] as? String, !v.isEmpty { fonts[key] = v }
    }
    for key in shippedSizes.keys {
      if let v = parsed["sizes"]?[key] as? Double, v > 0, v.isFinite { sizes[key] = v }
    }
    return (fonts, sizes)
  }

  // MARK: the colours, lib/ui/themes.lua and lib/ui/appearance.lua over the glass palette

  /// The glass palette, lib/chooser/providers/swift/palette/glass.toml as the app's own copy, which
  /// olm-fixtures holds to the palette every look case was recorded with while both exist.
  public static let glassPalette = """
# The glass theme, made for the swift chooser's glass surface. Hand written from the semantic
# colours AppKit answers on macOS 26, read off NSColor in sRGB under darkAqua and aqua.
#
# theme-exempt, Apple's own semantic colours copied as values, not painted from theme/palettes
#
# Glass shows what is behind it, so every colour that lies over it is translucent the way
# Apple's are, white over the dark half and black over the light half at a fixed alpha, and
# the glass shows through. foreground is labelColor and subtext is secondaryLabelColor.
# highlight is systemFill, the soft wash a row gets in Spotlight, where the default theme's
# opaque grey covered the glass. border is separatorColor. The three accents are
# systemPurple, systemGreen and systemOrange.
#
# background is the one colour kept opaque, windowBackgroundColor as AppKit answers it. On the
# glass chooser it fills only the info pane, which then hides the rows under it. On the canvas
# chooser it fills the whole panel with no blur behind it, so a translucent fill would show the
# desktop sharp through the list. Every translucent colour above blends over it there the way
# it blends over glass, which is what lets one theme serve both choosers.

[dark]
foreground = "#ffffffd8"
subtext    = "#ffffff8c"
background = "#1e1e1e"
border     = "#ffffff19"
highlight  = "#ffffff19"
primary    = "#db34f2"
secondary  = "#30d158"
tertiary   = "#ff9230"

[light]
foreground = "#000000d8"
subtext    = "#0000007f"
background = "#ffffff"
border     = "#00000019"
highlight  = "#00000019"
primary    = "#cb30e0"
secondary  = "#34c759"
tertiary   = "#ff8d28"

"""

  /// The highlight choices the glass offers, lib/chooser/providers/swift/init.lua's appearance.
  public static let highlightDefault = "olm"
  public static let highlightChoices: [(name: String, title: String, system: Bool)] = [
    ("olm", "Default", false), ("macos", "macOS", true),
  ]

  /// Each half's eight roles as hex, a role the palette leaves out or gets wrong nil, so the shipped
  /// colour stands, and whether the highlight follows the accent.
  static func colors(palette: String?, highlight: Any?, accent: String?) -> ([String: [String: String]], Bool) {
    let parsed = palette.flatMap { parse($0, numbers: false) }
    func valid(_ v: Any?) -> String? {
      guard let s = v as? String, s.hasPrefix("#") else { return nil }
      let digits = s.dropFirst()
      return (digits.count == 6 || digits.count == 8) && digits.allSatisfy(\.isHexDigit) ? s : nil
    }
    var out: [String: [String: String]] = [:]
    for half in ["dark", "light"] {
      let given = parsed?[half] ?? parsed?["dark"] ?? [:]
      var roles: [String: String] = [:]
      for role in colorRoles { if let v = valid(given[role]) { roles[role] = v } }
      out[half] = roles
    }
    let name = (highlight as? String).flatMap { n in highlightChoices.contains { $0.name == n } ? n : nil } ?? highlightDefault
    let system = highlightChoices.first { $0.name == name }?.system ?? false
    guard system, let accent, accent.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil else { return (out, false) }
    out["dark"]?["highlight"] = accent
    out["light"]?["highlight"] = accent
    return (out, true)
  }

  // MARK: the tokens

  struct Tokens {
    var colors: [String: Color]
    var fonts: [String: String]
    var text: [String: [String: Any]]
    var space: [String: Double]
    var radius: [String: Double]
    var stroke: [String: Double]
    var alpha: [String: Double]
    var meter: [String: Any]
    var motion: [String: Any]
    var badge: [String: [String: Any]]
    var inset: (x: Double, y: Double)
    var pad: Double
    var inner: Double
    var barInner: Double

    func font(_ role: String) -> String { text[role]?["font"] as? String ?? "" }
    func size(_ role: String) -> Double { text[role]?["size"] as? Double ?? 0 }
    func line(_ role: String) -> Double { text[role]?["lineHeight"] as? Double ?? 0 }
    func badgeNumber(_ name: String, _ field: String) -> Double { badge[name]?[field] as? Double ?? 0 }
  }

  /// root/uispec.lua's padding, a number from zero up.
  static func padding(_ v: Any?) -> Double? {
    guard let n = SettingsModel.number(v), !SettingsModel.isBool(v), n >= 0 else { return nil }
    return n
  }

  static func tokens(_ half: String, _ inputs: Inputs, colors: [String: [String: String]], followsAccent: Bool,
    fonts typoFonts: [String: String], sizes typoSizes: [String: Double]) -> Tokens {
    var resolved: [String: Color] = [:]
    for role in colorRoles {
      resolved[role] = hexColor(colors[half]?[role]) ?? hexColor(shippedColors[half]![role])!
    }
    var fonts = shippedFonts
    for (k, v) in typoFonts { fonts[k] = v }
    var sizes = shippedSizes
    for (k, v) in typoSizes { sizes[k] = v }
    var text: [String: [String: Any]] = [:]
    for role in roles {
      let rule = roleRules[role]!
      let size = sizes[role]!
      text[role] = ["font": fonts[rule.font]!, "size": size, "lineHeight": lineHeight(size), "color": rule.color]
    }
    var badges: [String: [String: Any]] = [:]
    for (name, rule) in badgeRules {
      var b: [String: Any] = [
        "height": (text[rule.role]!["lineHeight"] as! Double) + 2 * space[rule.padY]!,
        "padX": space[rule.padX]!, "gap": rule.gap.map { space[$0]! } ?? 0.0, "text": rule.role, "radius": "nested",
      ]
      if let m = rule.minWidth { b["minWidth"] = m }
      badges[name] = b
    }
    let outer = padding(inputs.spacing["outer"]), inner = padding(inputs.spacing["inner"])
    let bar = padding(inputs.spacing["bar"])
    let inset = (x: outer ?? space["l"]!, y: space["m"]!)
    var radius: [String: Double] = ["surface": SettingsModel.number(inputs.surface["cornerRadius"]) ?? 0]
    radius["nested"] = nestedRadius(radius["surface"]!, inset.x)
    var strokes = stroke
    if let b = SettingsModel.number(inputs.surface["borderWidth"]) { strokes["border"] = b }
    var motion = shippedMotion
    for (k, v) in specMotion(inputs.motion) { motion[k] = v }
    return Tokens(colors: resolved, fonts: fonts, text: text, space: space, radius: radius, stroke: strokes,
      alpha: alpha, meter: ["height": 6.0, "track": "border", "fill": followsAccent ? "highlight" : "foreground"],
      motion: motion, badge: badges, inset: inset, pad: inset.x, inner: inner ?? space["l"]!, barInner: bar ?? space["s"]!)
  }

  /// root/uispec.lua's motion, show spread over the six times it stands for.
  static func specMotion(_ m: [String: Any]) -> [String: Double] {
    let show = padding(m["show"])
    var out: [String: Double] = [:]
    for key in ["open", "close", "paneOpen", "paneClose"] { if let v = padding(m[key]) ?? show { out[key] = v } }
    if let v = padding(m["rise"]) { out["rise"] = v }
    if let v = SettingsModel.number(m["scale"]), !SettingsModel.isBool(m["scale"]), v > 0, v <= 1 { out["scale"] = v }
    if let v = padding(m["paneFade"]) ?? show.map({ $0 * 0.3 }) { out["paneFade"] = v }
    if let v = padding(m["reshape"]) { out["reshape"] = v }
    if let v = padding(m["paneContent"]) { out["paneContent"] = v }
    return out
  }

  // MARK: the engine's layout, lib/chooser/rowheight.lua and the shortcut column

  static var defaultLayout: [String: Any] { [
    "width": 480.0, "baseH": 57.0, "rowH": 47.0, "rowCount": 9.0, "peek": 0.3, "padX": 14.0, "iconSize": 33.0,
    "iconGap": 14.0, "marginX": 14.0, "marginY": 10.0, "showRowNumbers": true, "caretWidth": 2.0, "bottomBarH": 0.0,
    "gap": 12.0, "topFrac": 0.06, "minVPad": 60.0, "titleLineBreak": "truncateTail", "paneMaxW": 480.0,
  ] }
  static let subGap = 5.3, iconScale = 1.26, fieldPadY = 1.5, iconArt = 824.0 / 1024, iconPadLeft = 1.38

  /// The bare key caps' width, lib/ui/keycap.lua's width at the row title's size.
  static func bareWidth(_ glyphs: [String], _ T: Tokens, _ measure: Measure) -> Double {
    let font = T.font(T.badge["hint"]!["text"] as! String), size = T.size("body")
    _ = measure.exact("/", T.font("caption"), T.size("caption"))
    var inner = 0.0
    for (i, g) in glyphs.enumerated() {
      inner += measure.exact(g, font, size).rounded(.up) + (i > 0 ? T.badgeNumber("hint", "gap") : 0)
    }
    return inner
  }

  static func layout(_ T: Tokens, _ measure: Measure) -> [String: Any] {
    var layout = defaultLayout
    layout["padX"] = T.inner
    layout["iconGap"] = T.inner
    layout["marginX"] = T.inset.x
    layout["marginY"] = T.inset.x
    func cap(_ role: String) -> Double { measure.metrics(T.font(role), T.size(role)).capHeight }
    let subStep = cap("caption") + subGap
    let rowH = (2 * T.inset.y + cap("body") + subStep).rounded(.up)
    let fieldH = (max(rowH, 2 * T.inset.y + cap("title")) + 2 * T.inset.y * (fieldPadY - 1)).rounded(.up)
    let iconH = ((cap("body") + subStep) * iconScale).rounded(.down)
    layout["iconSize"] = iconH
    layout["iconFrame"] = (iconH / iconArt + 0.5).rounded(.down)
    layout["numW"] = max(bareWidth(["\u{2318}", "9"], T, measure), bareWidth(["\u{21A9}"], T, measure)).rounded(.up) // kbd-exempt, the row shortcut's glyphs as lib/kbd.lua spells them, held to it by test/fixtures/look/look.json until step 8.6 brings the keys into the app
    layout["rowH"] = rowH
    layout["baseH"] = fieldH
    // The swift view's own bar region, View colon bottomBarHeight: the bar's row with its padding
    // around it, that padding again around the group, and the bar pad below it.
    layout["bottomBarH"] = barHeight(T) + 2 * barPadding(T) + T.pad
    layout["bottomBarSpan"] = true
    layout["gap"] = 0.0
    return layout
  }

  static func barPadding(_ T: Tokens) -> Double { T.barInner }
  static func barHeight(_ T: Tokens) -> Double {
    max(T.badgeNumber("hint", "height"), T.line("body")) + 2 * barPadding(T)
  }

  // MARK: the swift view's restyle and place, and the pane's tokens

  static func font(_ name: String, _ size: Double) -> [String: Any] { ["name": name, "size": size] }

  static let numberKeys: [[[String: String]]] = (1...9).map { [["glyph": "\u{2318}"], ["glyph": String($0)]] } // kbd-exempt, the row shortcut's glyphs as lib/kbd.lua spells them, held to it by test/fixtures/look/look.json until step 8.6 brings the keys into the app
  static let returnKey: [[[String: String]]] = [[["glyph": "\u{21A9}", "symbol": "return"]]] // kbd-exempt, the row shortcut's glyphs as lib/kbd.lua spells them, held to it by test/fixtures/look/look.json until step 8.6 brings the keys into the app

  static func style(_ T: Tokens, layout: [String: Any]) -> [String: Any] {
    let c = T.colors
    let hint = T.badge["hint"]!["text"] as! String
    return [
      "text": c["foreground"]!, "textDim": faded(c["foreground"]!, T.alpha["dim"]!),
      "sub": c["subtext"]!, "subDim": faded(c["subtext"]!, T.alpha["dim"]!),
      "highlight": c["highlight"]!, "number": c["subtext"]!, "background": c["background"]!,
      "caption": c["subtext"]!, "badge": c["subtext"]!, "keycap": faded(c["foreground"]!, T.alpha["keycap"]!),
      "fieldFont": font(T.font("title"), T.size("title")), "titleFont": font(T.font("body"), T.size("body")),
      "subFont": font(T.font("caption"), T.size("caption")), "numberFont": font(T.font("body"), T.size("body")),
      "numberKeys": numberKeys, "returnKey": returnKey,
      "captionFont": font(T.font("caption"), T.size("caption")),
      "keycapFont": font(T.font(hint), T.size(hint)), "rowKeyFont": font(T.font(hint), T.size("body")),
      "symbolWeight": T.stroke["symbol"]!, "radius": T.radius["surface"]!,
      "highlightRadius": nestedRadius(T.radius["surface"]!, layout["marginX"] as! Double),
    ]
  }

  static func metrics(_ T: Tokens, layout L: [String: Any]) -> [String: Any] {
    func n(_ k: String) -> Double { L[k] as? Double ?? 0 }
    let iconPad = (n("rowH") - n("iconSize")) / 2
    return [
      "rowH": n("rowH"), "iconSize": n("iconSize"), "iconFrame": n("iconFrame"), "iconPad": iconPad,
      "iconPadLeft": iconPad * iconPadLeft, "iconGap": n("iconGap"), "padX": n("padX"), "numW": n("numW"),
      "padBottom": n("marginY"), "pad": T.pad, "showNumbers": L["showRowNumbers"] as? Bool == true,
      "barInset": n("marginX"), "barGap": T.space["s"]!, "barGapWide": T.space["l"]!, "infoIcon": T.line("section"),
      "keysPad": T.pad, "barPad": T.pad, "barPillH": barHeight(T), "barPillPad": barPadding(T),
      "keycapH": T.badgeNumber("hint", "height"), "keycapRadius": keycapRadius(T, "hint"),
      "keycapPadX": T.badgeNumber("hint", "padX"),
      "keycapGap": T.badgeNumber("hint", "gap"), "keycapOr": "/",
    ]
  }

  static func pane(_ T: Tokens, surface: [String: Any]) -> [String: Any] {
    let bw = SettingsModel.number(surface["borderWidth"]) ?? 1
    let corner = SettingsModel.number(surface["cornerRadius"]) ?? 0
    var text: [String: Any] = [:]
    for (role, v) in T.text { text[role] = ["font": v["font"]!, "size": v["size"]!, "lineHeight": v["lineHeight"]!, "color": v["color"]!] }
    return [
      "pad": T.pad, "space": T.space, "radius": ["nested": T.radius["nested"]!, "surface": T.radius["surface"]!],
      "interior": ["inset": bw, "radius": max(0, corner - bw)],
      "fonts": ["mono": T.fonts["mono"]!, "ui": T.fonts["ui"]!], "text": text, "colors": T.colors,
      "meter": T.meter, "stroke": ["border": T.stroke["border"]!, "graph": T.stroke["graph"]!],
      // The cheat sheet's key chip and its fill, step 8.6d3, pane.lua's tokens.
      "badge": ["cheat": ["height": T.badgeNumber("cheat", "height"), "padX": T.badgeNumber("cheat", "padX"),
        "gap": T.badgeNumber("cheat", "gap"), "text": T.badge["cheat"]?["text"] as? String ?? "body",
        "round": keycapRound],
        // The report toast's Dismiss chip, step 8.7.
        "button": ["height": T.badgeNumber("button", "height"), "padX": T.badgeNumber("button", "padX"),
          "text": T.badge["button"]?["text"] as? String ?? "caption"]],
      "keycap": keycapColor(T),
      // The toasts' row icon, swatch and the report's fade for a row naming nothing, step 8.7.
      "icon": ["sheet": icon["sheet"]!, "swatch": icon["swatch"]!],
      "muted": T.alpha["muted"]!,
    ]
  }

  // MARK: the window's look rows

  /// The icon sources the app draws with, lib/icons/sources, by name and title in the order the
  /// root builds them, and lib/icons/config.lua's shipped choice.
  public static let iconSources: [(name: String, title: String)] = [("emoji", "Emoji"), ("sf", "SF Symbols")]
  static let iconsShipped = ["set": "emoji", "fallback": "emoji"]

  /// Step 8.4d. The look's rows of Olm Settings declared over the app's instance as root/compose.lua
  /// declares them while the glass serves: the fonts' and sizes' defaults from typography.toml over the
  /// shipped ones, the icon sets offered with icons.toml's choice as the default, the highlight's
  /// choices, and no theme, since the app takes the glass alone, Milos's call of 2026-12-08.
  public static func declareSettings(_ s: SettingsInstance, typography text: String?, icons: [String: Any]?) {
    let offered = iconSources.map { ["value": $0.name, "title": $0.title] }
    s.declare("icons.set", ["choices": offered])
    s.declare("icons.fallback", ["choices": offered])
    // lib/icons/config.lua's load, a key naming no source keeping the shipped one.
    var chosen: [String: Any] = iconsShipped
    for (key, _) in iconsShipped {
      if let v = icons?[key] as? String, iconSources.contains(where: { $0.name == v }) { chosen[key] = v }
    }
    s.overlay("icons", &chosen, nil)
    let (fonts, sizes) = typography(text)
    var typo: [String: Any] = ["fonts": fonts, "sizes": sizes]
    s.overlay("typography", &typo, ["fonts": shippedFonts, "sizes": shippedSizes])
    s.declare("theme", ["absent": true])
    s.declare("highlight", ["choices": highlightChoices.map { ["value": $0.name, "title": $0.title] },
      "default": highlightDefault])
  }

  // MARK: the document

  /// The whole look, as Hammerspoon writes it into ~/.olm/run/chooser.json.
  public static func document(_ given: Inputs, measure: Measure) -> [String: Any] {
    var inputs = given
    var (fonts, sizes) = typography(inputs.typography)
    // The fonts and sizes saved in Olm Settings, laid over the file as the settings store does.
    let store = SettingsStore(path: "memory", read: { _ in
      try? JSONSerialization.data(withJSONObject: ["values": inputs.saved])
    }, write: { _, _ in true })
    let settings = SettingsInstance(store: store)
    // The surface, the padding and the motion saved in Olm Settings, laid over settings.toml's as
    // root/compose.lua lays them over the policy.
    var policy: [String: Any] = ["surface": inputs.surface, "spacing": inputs.spacing, "motion": inputs.motion]
    settings.overlay("policy", &policy, nil)
    inputs.surface = policy["surface"] as? [String: Any] ?? inputs.surface
    inputs.spacing = policy["spacing"] as? [String: Any] ?? inputs.spacing
    inputs.motion = policy["motion"] as? [String: Any] ?? inputs.motion
    var typo: [String: Any] = ["fonts": fonts, "sizes": sizes]
    settings.overlay("typography", &typo, ["fonts": shippedFonts, "sizes": shippedSizes])
    fonts = (typo["fonts"] as? [String: Any] ?? [:]).compactMapValues { $0 as? String }
    sizes = (typo["sizes"] as? [String: Any] ?? [:]).compactMapValues { SettingsModel.number($0) }
    let (colors, follows) = Self.colors(palette: inputs.palette, highlight: store.get("highlight"), accent: inputs.accent)
    var style: [String: Any] = [:], pane: [String: Any] = [:]
    var layout: [String: Any] = [:], metrics: [String: Any] = [:], motion: [String: Any] = [:]
    for half in ["dark", "light"] {
      let T = tokens(half, inputs, colors: colors, followsAccent: follows, fonts: fonts, sizes: sizes)
      if half == "dark" {
        layout = Self.layout(T, measure)
        motion = T.motion
      }
      style[half] = Self.style(T, layout: layout)
      metrics = Self.metrics(T, layout: layout)
      pane[half] = Self.pane(T, surface: inputs.surface)
    }
    return ["style": style, "layout": layout, "metrics": metrics, "motion": motion, "pane": pane]
  }
}
