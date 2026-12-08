// Olm Settings' pure half, step 8.4a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SETTINGS.md under
// 8.4. Ported line for line from lib/settings.lua: the sections of the window, every fixed
// declaration, the old keys moved into the store, the check of a value against its declaration, the
// check of an application's own place, and a plugin's manifest settings read into declarations.
// Held to test/fixtures/settings/model.json, which test/settings-record.lua records from the Lua,
// by olm-fixtures' runSettingsModel.
//
// A declaration and a value are kept as the JSON the share carries, [String: Any] and the plain
// values JSONSerialization makes, so the port reads as the Lua does and nothing is converted twice.
// No AppKit, so the check programs and the app share one copy.

import Foundation

public typealias SettingDecl = [String: Any]

public enum SettingsModel {
  public static let version = 1

  /// The sidebar of the window, in its order. symbol is the SF Symbol beside the title.
  public static let sections: [[String: String]] = [
    ["id": "general", "title": "General", "symbol": "gearshape"],
    ["id": "appearance", "title": "Appearance", "symbol": "paintbrush"],
    ["id": "motion", "title": "Motion", "symbol": "wind"],
    ["id": "behaviour", "title": "Behaviour", "symbol": "hand.tap"],
    ["id": "leaders", "title": "Leaders", "symbol": "command"],
    ["id": "applications", "title": "Applications", "symbol": "square.grid.2x2"],
    ["id": "windows", "title": "Window Management", "symbol": "macwindow"],
    ["id": "plugins", "title": "Plugins", "symbol": "puzzlepiece.extension"],
  ]

  /// Each old hs.settings key and the id its value moves to, the placement's table read for its mode.
  public static let legacy: [String: String] = [
    "olmChooser": "chooser", "olmTheme": "theme", "olmGlassHighlight": "highlight",
    "overlayDisplayPolicy": "placement", "Olm.disabledPlugins": "plugins.off",
  ]

  /// An old key's value as the id it moves to holds it, nil when there is nothing to move.
  public static func fromLegacy(_ key: String, _ old: Any?) -> (id: String, value: Any?)? {
    guard let id = legacy[key] else { return nil }
    if key == "overlayDisplayPolicy" { return (id, (old as? [String: Any])?["mode"]) }
    return (id, old)
  }

  /// The physical keys a leader may sit on, lib/keyremap.lua's allow list in the order the menu
  /// lists them, and none for a leader of real modifiers alone.
  public static let leaderKeys: [[String: String]] = [
    ["value": "capsLock", "title": "Caps Lock"],
    ["value": "leftShift", "title": "Left Shift"], ["value": "rightShift", "title": "Right Shift"],
    ["value": "leftControl", "title": "Left Control"], ["value": "rightControl", "title": "Right Control"],
    ["value": "leftOption", "title": "Left Option"], ["value": "rightOption", "title": "Right Option"],
    ["value": "leftCommand", "title": "Left Command"], ["value": "rightCommand", "title": "Right Command"],
    ["value": "f13", "title": "F13"], ["value": "f14", "title": "F14"], ["value": "f15", "title": "F15"],
    ["value": "f16", "title": "F16"], ["value": "f17", "title": "F17"], ["value": "f18", "title": "F18"],
    ["value": "f19", "title": "F19"], ["value": "f20", "title": "F20"],
    ["value": "none", "title": "None, Real Modifiers Only"],
  ]

  /// How the key reaches Olm, a function key, the leader's real modifiers, or both.
  public static let leaderSends: [[String: String]] = [
    ["value": "both", "title": "Real Modifiers and a Function Key"],
    ["value": "mods", "title": "Real Modifiers"],
    ["value": "fkey", "title": "A Function Key"],
  ]

  public static let leaderSendsDetail = "A function key needs nothing extra, but stops working while any app has a "
    + "password field open, and Olm tells you which app. Real modifiers need kanata and keep working "
    + "in password fields, but other apps lose the shortcuts they use. Both picks whichever arrives."

  public static let leaderKeyDetail = "A left Shift, Control, Option or Command made a leader stops working as "
    + "itself, so use the right one for that."

  static func n(_ id: String, _ section: String, _ title: String, _ target: [String], _ min: Double, _ max: Double,
    _ step: Double, _ unit: String, _ shipped: Double?, _ keywords: [String] = []) -> SettingDecl {
    var d: SettingDecl = ["id": id, "section": section, "title": title, "kind": "number", "target": target,
      "min": min, "max": max, "step": step, "unit": unit, "keywords": keywords, "applies": "reload"]
    if let shipped { d["shipped"] = shipped }
    return d
  }

  static func leader(_ name: String, _ title: String) -> [SettingDecl] {
    [
      ["id": "leader.\(name).key", "section": "leaders", "title": "\(title) Key", "kind": "choice", "applies": "reload",
        "choices": leaderKeys, "detail": leaderKeyDetail,
        "keywords": [name, "leader", "modifier", "remap", "caps lock", "left", "right"]],
      ["id": "leader.\(name).sends", "section": "leaders", "title": "\(title) Sends", "kind": "choice", "applies": "reload",
        "choices": leaderSends, "detail": leaderSendsDetail,
        "keywords": [name, "leader", "kanata", "karabiner", "function key", "password", "secure input", "modifiers"]],
      ["id": "leader.\(name).sheet", "section": "leaders", "title": "\(title) Cheat Sheet on Hold", "kind": "switch",
        "applies": "reload", "keywords": [name, "leader", "cheat sheet", "shortcuts", "hold"]],
    ]
  }

  /// The fixed declarations. target is where the value lives once loaded, shipped the default when
  /// the file leaves the key out. Built on each ask, since a table of plain values is not Sendable.
  public static var declared: [SettingDecl] {
    var out: [SettingDecl] = [
      ["id": "chooser", "section": "general", "title": "Chooser", "kind": "choice", "applies": "reload",
        "keywords": ["glass", "canvas", "provider", "picker", "swift"]],
      ["id": "placement", "section": "general", "title": "Placement", "kind": "choice", "applies": "live",
        "keywords": ["display", "screen", "cursor", "monitor", "active window"],
        "choices": [["value": "cursor", "title": "Under the cursor"], ["value": "activeWindow", "title": "With the active window"]]],
      n("rowLimit", "general", "Rows per list", ["policy", "chooserRowLimit"], 10, 500, 10, "rows", 50, ["limit", "more", "page"]),

      ["id": "theme", "section": "appearance", "title": "Theme", "kind": "choice", "applies": "live",
        "keywords": ["colour", "color", "palette", "dark", "light"]],
      ["id": "highlight", "section": "appearance", "title": "Highlight", "kind": "choice", "applies": "live",
        "keywords": ["theme", "accent", "colour", "color", "glass", "selection"]],
      ["id": "font.ui", "section": "appearance", "title": "Interface font", "kind": "font", "applies": "reload",
        "target": ["typography", "fonts", "ui"], "keywords": ["typeface", "text"]],
      ["id": "font.mono", "section": "appearance", "title": "Code font", "kind": "font", "applies": "reload",
        "target": ["typography", "fonts", "mono"], "keywords": ["typeface", "monospaced", "fixed"]],
      n("size.title", "appearance", "Title size", ["typography", "sizes", "title"], 10, 32, 1, "points", nil, ["text", "font"]),
      n("size.body", "appearance", "Body size", ["typography", "sizes", "body"], 10, 32, 1, "points", nil, ["text", "font", "row"]),
      n("size.caption", "appearance", "Caption size", ["typography", "sizes", "caption"], 10, 32, 1, "points", nil,
        ["text", "font", "subtitle"]),
      n("size.section", "appearance", "Section size", ["typography", "sizes", "section"], 10, 32, 1, "points", nil,
        ["text", "font", "heading"]),
      n("size.code", "appearance", "Code size", ["typography", "sizes", "code"], 10, 32, 1, "points", nil,
        ["text", "font", "monospaced"]),
      ["id": "icons.set", "section": "appearance", "title": "Icon set", "kind": "choice", "applies": "reload",
        "target": ["icons", "set"], "keywords": ["symbols", "glyphs", "pictures"]],
      ["id": "icons.fallback", "section": "appearance", "title": "Icon fallback", "kind": "choice", "applies": "reload",
        "target": ["icons", "fallback"], "keywords": ["symbols", "glyphs", "pictures"]],
      n("cornerRadius", "appearance", "Corner radius", ["policy", "surface", "cornerRadius"], 0, 24, 1, "points", 17,
        ["rounded", "corners", "radius"]),
      n("borderWidth", "appearance", "Border width", ["policy", "surface", "borderWidth"], 0, 3, 0.5, "points", 1,
        ["outline", "stroke", "edge"]),
      n("spacing.outer", "appearance", "Outer padding", ["policy", "spacing", "outer"], 0, 24, 1, "points", 9,
        ["margin", "space", "gap"]),
      n("spacing.inner", "appearance", "Inner padding", ["policy", "spacing", "inner"], 0, 24, 1, "points", 14,
        ["margin", "space", "row"]),
      n("spacing.bar", "appearance", "Bar padding", ["policy", "spacing", "bar"], 0, 16, 1, "points", 6,
        ["margin", "space", "bottom bar"]),

      n("motion.show", "motion", "Show and hide", ["policy", "motion", "show"], 0, 0.5, 0.01, "seconds", 0.15,
        ["animation", "speed", "open", "close", "fade"]),
      n("motion.reshape", "motion", "Reshape", ["policy", "motion", "reshape"], 0, 0.5, 0.01, "seconds", 0.18,
        ["animation", "speed", "resize", "preview"]),
      n("motion.rise", "motion", "Rise", ["policy", "motion", "rise"], 0, 20, 1, "points", 4, ["animation", "offset", "slide"]),
      n("motion.scale", "motion", "Scale", ["policy", "motion", "scale"], 0.8, 1, 0.01, "times", 0.98, ["animation", "zoom", "grow"]),

      n("cycleIdle", "behaviour", "The fn cycle's wait", ["stage", "CYCLE_IDLE"], 0.3, 2, 0.05, "seconds", 0.8,
        ["input source", "keyboard", "language", "globe", "fn"]),
      n("cheatSheetDelay", "behaviour", "Cheat sheet delay", ["policy", "chord", "holdDelay"], 0.1, 2, 0.05,
        "seconds", 0.6, ["hold", "reveal", "leader", "hyper", "meta"]),
    ]
    out += leader("hyper", "Hyper") + leader("meta", "META") + leader("super", "SUPER")
    out += [
      ["id": "keys", "section": "applications", "title": "Shortcuts", "kind": "keys", "applies": "reload", "shipped": [Any](),
        "keywords": ["key", "shortcut", "hotkey", "chord", "hyper"]],
      ["id": "plugins.off", "section": "plugins", "title": "Plugins switched off", "kind": "list", "applies": "reload",
        "hidden": true, "shipped": [Any]()],
      ["id": "abilities.off", "section": "plugins", "title": "Abilities turned off", "kind": "list", "applies": "live",
        "hidden": true, "shipped": [Any]()],
    ]
    return out
  }

  // MARK: plain values, read as Lua reads its types

  public static func isBool(_ v: Any?) -> Bool {
    if v is Bool, !(v is NSNumber) { return true }
    guard let n = v as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID()
  }

  public static func bool(_ v: Any?) -> Bool? { isBool(v) ? (v as? Bool ?? (v as? NSNumber)?.boolValue) : nil }

  /// A number, never a boolean, as Lua's type(v) == "number".
  public static func number(_ v: Any?) -> Double? {
    if v == nil || isBool(v) || v is String { return nil }
    if let d = v as? Double { return d }
    if let i = v as? Int { return Double(i) }
    return (v as? NSNumber)?.doubleValue
  }

  static func isTable(_ v: Any?) -> Bool { v is [Any] || v is [String: Any] }

  /// ipairs, a list's items in order, nothing for a table of keys.
  public static func items(_ v: Any?) -> [Any] { v as? [Any] ?? [] }

  /// Lua's type() of a value.
  static func luaType(_ v: Any?) -> String {
    if v == nil || v is NSNull { return "nil" }
    if isBool(v) { return "boolean" }
    if v is String { return "string" }
    if number(v) != nil { return "number" }
    if isTable(v) { return "table" }
    return "userdata"
  }

  /// tostring of a value in a reason, a whole number with no point, as the Lua's integers print.
  static func text(_ v: Any?) -> String {
    if v == nil || v is NSNull { return "nil" }
    if let b = bool(v) { return b ? "true" : "false" }
    if let s = v as? String { return s }
    if let d = number(v) {
      if d == d.rounded(), abs(d) < 1e15 { return String(Int64(d)) }
      return String(format: "%.14g", d)
    }
    return "table"
  }

  static func nonEmptyString(_ v: Any?) -> Bool { (v as? String).map { !$0.isEmpty } ?? false }

  // MARK: the checks

  static let sizeAnchors: Set<String> = ["topLeft", "top", "topRight", "left", "center", "right", "bottomLeft", "bottom", "bottomRight"]
  static let sizeDisplays: Set<String> = ["current", "builtin", "external", "pointer"]
  static let placeDisplays: Set<String> = ["was", "active", "pointer"]

  static func positive(_ v: Any?) -> Bool {
    if v == nil || v is NSNull { return true }
    guard let d = number(v) else { return false }
    return d == d && d > 0
  }

  /// Whether an application's own place from the Applications page is one the app can run, and why not.
  public static func checkPlace(_ place: Any?) -> (ok: Bool, why: String?) {
    guard let p = place as? [String: Any] else {
      return place is [Any] ? (true, nil) : (false, "is not a table")
    }
    if let display = p["display"], !(display is NSNull), !placeDisplays.contains(display as? String ?? "\u{0}") {
      return (false, "names a display that is not one of three")
    }
    if let center = p["center"], !(center is NSNull), !isBool(center) { return (false, "says center as neither on nor off") }
    if let size = p["size"], !(size is NSNull) {
      guard isTable(size) else { return (false, "has a size that is not a table") }
      let s = size as? [String: Any] ?? [:]
      let unit = s["unit"] as? String
      if unit != "points" && unit != "percent" { return (false, "measures its size in neither points nor percent") }
      for k in ["width", "height", "minWidth", "minHeight", "maxWidth", "maxHeight"] where !positive(s[k]) {
        return (false, "has a \(k) that is not a size")
      }
      guard let w = number(s["width"]), let h = number(s["height"]) else { return (false, "has a size with no width or no height") }
      if unit == "percent" && (w > 100 || h > 100) { return (false, "asks for more than all of the display") }
    }
    if let padding = p["padding"], !(padding is NSNull) {
      guard isTable(padding) else { return (false, "has a padding that is not a table") }
      let pad = padding as? [String: Any] ?? [:]
      for k in ["x", "y"] {
        guard let v = pad[k], !(v is NSNull) else { continue }
        guard let d = number(v), d == d, d >= 0 else { return (false, "has a padding that is not a distance") }
      }
    }
    return (true, nil)
  }

  /// Whether value is one decl allows, and the reason in words when it is not.
  public static func check(_ decl: SettingDecl, _ value: Any?) -> (ok: Bool, why: String?) {
    let value: Any? = value is NSNull ? nil : value
    let kind = decl["kind"] as? String
    switch kind {
    case "choice":
      guard let s = value as? String else { return (false, "is not one of its choices") }
      guard let choices = decl["choices"] as? [[String: Any]] else { return (true, nil) }
      if choices.contains(where: { $0["value"] as? String == s }) { return (true, nil) }
      return (false, "is \(s), which is not one of its choices")
    case "number":
      guard let d = number(value), d == d else { return (false, "is not a number") }
      if let min = number(decl["min"]), d < min { return (false, "is below \(text(decl["min"]))") }
      if let max = number(decl["max"]), d > max { return (false, "is above \(text(decl["max"]))") }
      return (true, nil)
    case "font":
      return nonEmptyString(value) ? (true, nil) : (false, "is not a font name")
    case "switch", "checkbox":
      return isBool(value) ? (true, nil) : (false, "is not on or off")
    case "handler":
      return (false, "is the app macOS opens it with, which Olm.app asks macOS to change")
    case "text":
      guard let s = value as? String else { return (false, "is not words") }
      if let max = number(decl["maxLength"]), Double(s.utf8.count) > max { return (false, "is longer than \(text(decl["maxLength"]))") }
      let lines = decl["lines"].map { !($0 is NSNull) && !(bool($0) == false) } ?? false
      if !lines && (s.contains("\n") || s.contains("\r")) { return (false, "is more than one line") }
      return (true, nil)
    case "keys":
      guard isTable(value) else { return (false, "is not a table of actions and their keys") }
      if let list = value as? [Any], !list.isEmpty { return (false, "holds an entry that is not an action by its id") }
      let table = value as? [String: Any] ?? [:]
      for action in table.keys.sorted() {
        let chord = table[action]
        if !action.contains(".") { return (false, "holds an entry that is not an action by its id") }
        if bool(chord) == false { continue }
        guard let s = chord as? String, s.contains("+") else {
          return (false, "gives \(action) a key that is neither a chord nor none")
        }
      }
      return (true, nil)
    case "apps":
      guard isTable(value) else { return (false, "is not a table of applications") }
      if let list = value as? [Any], !list.isEmpty { return (false, "holds an entry that is not an application by its bundle id") }
      let table = value as? [String: Any] ?? [:]
      for bundle in table.keys.sorted() {
        guard let o = table[bundle] as? [String: Any] else {
          if table[bundle] is [Any] { continue }
          return (false, "holds an entry that is not an application by its bundle id")
        }
        if let mode = o["mode"], !(mode is NSNull), mode as? String != "cycle" && mode as? String != "hides" {
          return (false, "gives \(bundle) a mode that is neither cycle nor hides")
        }
        let nameBad = o["name"].map { !($0 is NSNull) && !($0 is String) } ?? false
        let pathBad = o["path"].map { !($0 is NSNull) && !($0 is String) } ?? false
        if nameBad || pathBad { return (false, "gives \(bundle) a name or a path that is not words") }
        if let place = o["place"], !(place is NSNull) {
          let (ok, why) = checkPlace(place)
          if !ok { return (false, "gives \(bundle) a place that \(why ?? "")") }
        }
        if let key = o["key"], !(key is NSNull) {
          var fine = false
          if let k = key as? [String: Any], nonEmptyString(k["key"]), let code = number(k["code"]), code == code.rounded(), code >= 0 {
            let leaderFine = k["leader"] == nil || k["leader"] is NSNull || k["leader"] is String
            let mods = k["mods"]
            let modsFine = mods == nil || mods is NSNull || isTable(mods)
            fine = leaderFine && modsFine
            if fine {
              for m in items(mods) where !["shift", "ctrl", "alt", "cmd"].contains(m as? String ?? "") { fine = false }
            }
          }
          if !fine { return (false, "gives \(bundle) a key that is not a key") }
        }
      }
      return (true, nil)
    case "sizes":
      guard isTable(value) else { return (false, "is not a list of sizes") }
      var seen = Set<String>()
      for (index, item) in items(value).enumerated() {
        let i = index + 1
        guard let z = item as? [String: Any], let id = z["id"] as? String, id.range(of: "^[a-z][A-Za-z0-9]*$", options: .regularExpression) != nil else {
          return (false, "holds size \(i) with no id of letters and digits")
        }
        if seen.contains(id) { return (false, "holds the size \(id) twice") }
        seen.insert(id)
        guard let name = z["name"] as? String, !name.isEmpty else { return (false, "gives the size \(id) no name") }
        guard let w = number(z["width"]), let h = number(z["height"]), w > 0, h > 0 else {
          return (false, "gives \(name) a width or a height that is not a size")
        }
        let unit = z["unit"] as? String
        if unit != "points" && unit != "percent" { return (false, "gives \(name) a unit that is neither points nor percent") }
        if unit == "percent" && (w > 100 || h > 100) { return (false, "gives \(name) more than all of the screen") }
        if !sizeAnchors.contains(z["anchor"] as? String ?? "") { return (false, "gives \(name) no anchor of the nine") }
        if !sizeDisplays.contains(z["display"] as? String ?? "") { return (false, "gives \(name) a display that is not one of four") }
      }
      return (true, nil)
    case "list", "picks":
      guard isTable(value) else { return (false, "is not a list of names") }
      for (index, item) in items(value).enumerated() where !(item is String) {
        return (false, "item \(index + 1) is not a name")
      }
      return (true, nil)
    default:
      return (false, "has a kind nothing checks, \(text(decl["kind"]))")
    }
  }

  // MARK: a plugin's own settings, its manifest's settings list

  static let kinds: Set<String> = ["number", "switch", "checkbox", "text", "choice", "apps", "sizes", "handler", "picks"]

  /// A choice spec's choices, each a value and a title, two or more, shipping one of them, else nil.
  static func readChoices(_ spec: [String: Any]) -> [[String: String]]? {
    guard let list = spec["choices"] as? [Any], list.count >= 2 else { return nil }
    var out: [[String: String]] = []
    var shipped = false
    for c in list {
      guard let c = c as? [String: Any], let value = c["value"] as? String, let title = c["title"] as? String else { return nil }
      if let s = spec["shipped"] as? String, s == value { shipped = true }
      out.append(["value": value, "title": title])
    }
    return shipped ? out : nil
  }

  static func isWholeNumber(_ v: Any?) -> Bool {
    guard let d = number(v) else { return false }
    return d == d.rounded()
  }

  /// A plugin's settings list read into declarations, and the problems with the specs left out.
  public static func fromManifest(_ identity: String, _ specs: Any?) -> (declared: [SettingDecl], problems: [String]) {
    var out: [SettingDecl] = []
    var problems: [String] = []
    guard let specs, !(specs is NSNull) else { return (out, problems) }
    guard isTable(specs) else { return (out, ["settings is a \(luaType(specs)) rather than a list"]) }
    let sectionIds = Set(sections.compactMap { $0["id"] })
    var seen = Set<String>()
    for (index, item) in items(specs).enumerated() {
      let where_ = "settings[\(index + 1)]"
      var why: String?
      let spec = item as? [String: Any] ?? [:]
      let key = spec["key"] as? String
      let kind = spec["kind"] as? String
      let at = spec["at"] as? [Any] ?? []
      let present = { (k: String) -> Bool in spec[k] != nil && !(spec[k] is NSNull) }
      if !(item is [String: Any] || item is [Any]) {
        why = "is not a table"
      } else if key == nil || key!.range(of: "^[A-Za-z0-9_]+$", options: .regularExpression) == nil {
        why = "names no key of letters and digits"
      } else if seen.contains(key!) {
        why = "repeats the key \(key!)"
      } else if kind != "handler" && at.isEmpty {
        why = "names no path into the plugin's data in at"
      } else if present("onChange") && !nonEmptyString(spec["onChange"]) {
        why = "has an onChange that names no member"
      } else if kind == "picks" && !nonEmptyString(spec["source"]) {
        why = "is a picks setting with no source, the list Olm.app finds its choices in, such as browsers"
      } else if kind == "picks" && present("fixed") && !isTable(spec["fixed"]) {
        why = "is a picks setting whose fixed choices are not a list of names"
      } else if kind == "handler" && (spec["scheme"] as? String)?.range(of: "^[A-Za-z][A-Za-z0-9+.-]*$", options: .regularExpression) == nil {
        why = "is a handler with no scheme, such as https"
      } else if !nonEmptyString(spec["title"]) {
        why = "has no title"
      } else if present("section") && !sectionIds.contains(spec["section"] as? String ?? "\u{0}") {
        why = "names no section of the window, \(text(spec["section"]))"
      } else if kind == nil || !kinds.contains(kind!) {
        why = "has the kind \(text(spec["kind"])), where a number, a switch, a checkbox, a text, a choice, a handler or picks is read"
      } else if !present("section") && (kind == "apps" || kind == "sizes") {
        why = "is a \(kind!) setting with no section, and only its own section draws one"
      } else if kind == "text" && present("maxLength") && !((number(spec["maxLength"]) ?? 0) > 0) {
        why = "is a text with a maxLength that is not a length"
      } else if present("lines") && !(kind == "text" && isWholeNumber(spec["lines"])
        && (number(spec["lines"]) ?? 0) >= 2 && (number(spec["lines"]) ?? 0) <= 20) {
        why = "has lines that are not a text's rows, a whole number from 2 to 20"
      } else if present("placeholder") && !(spec["placeholder"] is String) {
        why = "has a placeholder that is not words"
      } else if kind == "choice" && readChoices(spec) == nil {
        why = "is a choice with no list of two or more, each a value and a title, shipping one of them"
      } else if kind == "number" && !({
        guard let min = number(spec["min"]), let max = number(spec["max"]), let step = number(spec["step"]) else { return false }
        return min < max && step > 0
      }()) {
        why = "is a number with no range, min below max and a step above nothing"
      }
      if why == nil {
        for word in (kind == "handler" ? [] : at) where !nonEmptyString(word) {
          why = "has a path in at that is not words"
        }
      }
      if let why {
        problems.append("\(where_) \(why), so it is left out")
        continue
      }
      let k = key!, kd = kind!
      seen.insert(k)
      var d: SettingDecl = ["id": "\(identity).\(k)", "section": spec["section"] as? String ?? "plugins",
        "title": spec["title"]!, "kind": kd, "keywords": present("keywords") ? spec["keywords"]! : [Any](),
        "applies": (kd == "handler" || present("onChange")) ? "live" : "reload", "owner": identity]
      if !present("section") { d["page"] = identity }
      if kd != "handler" { d["target"] = [identity] + at }
      for f in ["placeholder", "maxLength", "lines", "min", "max", "step", "unit", "shipped", "onChange"] where present(f) {
        d[f] = spec[f]!
      }
      if let detail = spec["detail"] as? String { d["detail"] = detail }
      if kd == "choice" { d["choices"] = readChoices(spec) }
      if let extra = spec["extra"] as? String { d["extra"] = extra }
      if let liveWhen = spec["liveWhen"] as? String { d["liveWhen"] = liveWhen }
      if kd == "handler" { d["scheme"] = spec["scheme"] }
      if kd == "picks" {
        d["source"] = spec["source"]
        d["fixed"] = present("fixed") ? spec["fixed"]! : [Any]()
      }
      out.append(d)
    }
    return (out, problems)
  }
}
