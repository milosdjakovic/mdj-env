// The app's own settings, step 8.4b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SETTINGS.md under 8.4.
// Every declaration Olm.app's window shows, with the default each one takes from ~/.config/olm and
// the value saved in the app's own store, ~/.olm/settings.json, built with no Lua: the fixed
// declarations, the leaders' defaults from the shipped leaders and the app's side of keymap.toml,
// each plugin's settings over its data from plugins.toml's from and merge, and a switch for every
// plugin the app has. The look's rows are declared by OlmLookModel's declareSettings, and from 8.4d
// each plugin's shortcuts and what the Applications and Window Management pages draw are answered here.

import Foundation
import OlmKeys

public enum AppSettings {
  /// The ids Hammerspoon's window has and the app's never will, the chooser being Hammerspoon's
  /// choice between its own two, the canvas themes its canvas chooser's alone, Milos's call of
  /// 2026-12-08, and the switches of the plugins only Hammerspoon has.
  public static func hammerspoonOnly(_ id: String) -> Bool {
    if id == "chooser" || id == "theme" { return true }
    if id.hasPrefix("plugin."), CorePlugins.hammerspoonOnly.contains(String(id.dropFirst(7))) { return true }
    return false
  }

  /// The config files the app reads, each a TOML file of ~/.config/olm read into a table, nil when
  /// missing, machine/<name> for this machine's three.
  public typealias Files = (String) -> [String: Any]?

  /// lib/config.lua's from and merge, a plugin's data from what its entry in plugins.toml names in the
  /// other files. A path's first part is a file, settings, apps with this machine's laid over, or
  /// machine and one of its three, the rest walking into it.
  public static func pluginData(_ identity: String, files: Files) -> [String: Any] {
    guard let entry = files("plugins")?[identity] as? [String: Any] else { return [:] }
    var data = entry["data"] as? [String: Any] ?? [:]
    guard entry["from"] != nil || entry["merge"] != nil else { return data }
    var apps = files("apps") ?? [:]
    for (k, v) in (files("machine/apps")?["apps"] as? [String: Any]) ?? [:] { apps[k] = v }
    func source(_ path: String) -> Any? {
      var parts = path.split(separator: ".").map(String.init)
      guard !parts.isEmpty else { return nil }
      let first = parts.removeFirst()
      var v: Any?
      switch first {
      case "apps": v = apps
      case "machine":
        guard !parts.isEmpty else { return nil }
        v = files("machine/" + parts.removeFirst()) ?? [:]
      default: v = files(first) ?? [:]
      }
      for part in parts {
        guard let t = v as? [String: Any] else { return nil }
        v = t[part]
      }
      return v
    }
    for case let path as String in (entry["merge"] as? [Any]) ?? [] {
      for (k, v) in (source(path) as? [String: Any]) ?? [:] { data[k] = v }
    }
    for (key, path) in (entry["from"] as? [String: Any]) ?? [:] {
      guard let path = path as? String, let v = source(path) else { continue }
      data = SettingsInstance.setting(data, key.split(separator: ".").map(String.init), v)
    }
    return data
  }

  /// lib/keymap.lua's savedLeaders defaults, each shipped leader's key, how it sends and its sheet,
  /// locked where the app's side of keymap.toml names the leader.
  static func declareLeaders(_ s: SettingsInstance, keymap: Any?) {
    let side = KeymapReader.forSide(keymap, "app").0 as? [String: Any]
    let named = Set(((side?["leaders"] as? [String: Any]) ?? [:]).keys.map { $0.lowercased() })
    for name in ["hyper", "meta", "super"] {
      let entry = AppKeymap.shippedLeaders[name] as? [String: Any] ?? [:]
      var key = entry["key"] as? String
      var mods = entry["mods"] as? [String]
      for case let t as [String: Any] in (entry["triggers"] as? [Any]) ?? [] {
        if let k = t["key"] as? String { key = k }
        if let m = t["mods"] as? [String] { mods = m }
      }
      let sends = (key != nil && mods != nil) ? "both" : (mods != nil ? "mods" : "fkey")
      let id = "leader." + name
      s.declare(id + ".key", ["default": key ?? "none"])
      s.declare(id + ".sends", ["default": sends])
      s.declare(id + ".sheet", ["default": entry["sheet"] as? Bool == true])
      if named.contains(name) {
        for f in [".key", ".sends", ".sheet"] { s.declare(id + f, ["locked": "set in keymap.toml"]) }
      }
    }
  }

  /// Every setting the app's window shows, over the app's store, its defaults read from files.
  /// keymap is lib/config.lua's keymap, keymap.toml with this machine's app keys, as AppKeymap reads it.
  /// roles, when given, is where each role's leader lands, and lists every plugin's shortcuts on its
  /// switch, a plugin switched off listing none, as Hammerspoon's keymap holds no row of a plugin it
  /// did not load.
  public static func build(store: SettingsStore, files: Files, keymap: Any?, roles: [String: String]? = nil,
    log: @escaping (String) -> Void = { _ in }) -> SettingsInstance {
    let s = SettingsInstance(store: store, log: log)
    let settings = files("settings") ?? [:]

    // The policy the fixed declarations read their defaults from, lib/config.lua's policy.
    var policy: [String: Any] = ["chord": [String: Any]()]
    for k in ["surface", "spacing", "motion", "cheatSheet", "overlayDisplay"] where settings[k] != nil { policy[k] = settings[k] }
    if let limit = (settings["chooser"] as? [String: Any])?["rowLimit"] { policy["chooserRowLimit"] = limit }
    s.overlay("policy", &policy, nil)
    s.declare("placement", ["default": (settings["overlayDisplay"] as? [String: Any])?["mode"] ?? "cursor"])

    // The fn cycle's wait, the stage's CYCLE_IDLE, host/stage/init.lua.
    var stage: [String: Any] = ["CYCLE_IDLE": 0.8]
    s.overlay("stage", &stage, nil)

    // Hammerspoon's choice between its own choosers, never the app's.
    s.declare("chooser", ["absent": true])

    declareLeaders(s, keymap: keymap)

    // Each plugin's own settings over its data, then a switch for every plugin the app has, in the
    // order of their titles as the Lua catalog sorts them, a plugin plugins.toml sets false locked.
    let plugins = files("plugins") ?? [:]
    for p in CorePlugins.all where p.settings != nil {
      var data = pluginData(p.identity, files: files)
      for why in s.plugin(p.identity, p.settings, &data) { log("Olm settings, \(p.identity) \(why)") }
    }
    let sorted = CorePlugins.all.sorted {
      $0.title.lowercased() == $1.title.lowercased() ? $0.identity < $1.identity : $0.title.lowercased() < $1.title.lowercased()
    }
    for p in sorted {
      var fields: [String: Any] = ["section": "plugins", "kind": "switch", "applies": "reload", "title": p.title,
        "detail": p.description, "keywords": [p.identity, "plugin", "enable", "disable"],
        "member": ["list": "plugins.off", "name": p.identity]]
      if let d = p.details { fields["details"] = d }
      if SettingsModel.bool(plugins[p.identity]) == false { fields["locked"] = "set in plugins.toml" }
      s.declare("plugin." + p.identity, fields)
    }
    if let roles {
      let keys = shortcuts(roles: roles)
      let off = Set(SettingsModel.items(s.value("plugins.off")).compactMap { $0 as? String })
      for p in CorePlugins.all where !off.contains(p.identity) && SettingsModel.bool(plugins[p.identity]) != false {
        if let list = keys[p.identity] { s.declare("plugin." + p.identity, ["shortcuts": list]) }
      }
    }
    return s
  }

  /// What a page draws beside a setting, answered by the app as the share is written: the Applications
  /// page's catalog and the Window Management page's actions, each over the value saved now.
  public static func extra(_ s: SettingsInstance, files: @escaping Files) -> (SettingDecl) -> Any? {
    { decl in
      guard decl["extra"] != nil, let id = decl["id"] as? String else { return nil }
      switch id {
      case "apptoggler.apps": return appCatalog(data: pluginData("apptoggler", files: files), overrides: s.value(id))
      case "windowmanager.sizes": return windowCatalog(sizes: s.value(id))
      default: return nil
      }
    }
  }

  // MARK: what a page draws, step 8.4d

  /// The window manager's actions in its launcher order, plugins/windowmanager/init.lua's ORDER, each
  /// its name, its title when it states one, its named size and whether it is listed.
  static let windowOrder: [(name: String, description: String?, size: String?, listed: Bool)] = [
    ("previousDisplay", nil, nil, true), ("nextDisplay", nil, nil, true),
    ("leftHalf", nil, nil, true), ("rightHalf", nil, nil, true), ("fullHeight", nil, nil, true),
    ("reasonableSize", nil, nil, true), ("maximize", nil, nil, true),
    ("increaseSize", nil, nil, true), ("decreaseSize", nil, nil, true),
    ("moveLeft", nil, nil, true), ("moveRight", nil, nil, true), ("moveUp", nil, nil, true), ("moveDown", nil, nil, true),
    ("center", nil, nil, true), ("hideAllExceptFocused", nil, nil, true),
    ("exactSize", nil, nil, false),
    ("smallSize", "Small", "small", true), ("screenRecording", "Recording", "recording", true),
    ("cycleHalves", "Halves, Left and Right", nil, true), ("cycleHalvesStacked", "Halves, Top and Bottom", nil, true),
    ("cycleThirds", "Thirds", nil, true), ("cycleTwoThirds", "Two Thirds", nil, true),
    ("cycleFourths", "Fourths", nil, true), ("cycleQuarters", "Quarters", nil, true),
  ]
  static let windowGroups = ["previousDisplay": "display", "nextDisplay": "display", "increaseSize": "step",
    "decreaseSize": "step", "moveLeft": "step", "moveRight": "step", "moveUp": "step", "moveDown": "step",
    "hideAllExceptFocused": "other"]
  static let sizeActions = ["small": "smallSize", "recording": "screenRecording"]

  /// The window manager's humanize, a space before each capital after a lower case letter and the first
  /// letter upper cased.
  static func humanize(_ name: String) -> String {
    var out = ""
    var last: Character?
    for c in name {
      if let l = last, l.isLowercase, c.isUppercase { out.append(" ") }
      out.append(c)
      last = c
    }
    return out.prefix(1).uppercased() + out.dropFirst()
  }

  /// plugins/windowmanager/init.lua's catalog over the saved sizes, every listed action with its title,
  /// its group and its named size, for the Window Management page.
  public static func windowCatalog(sizes: Any?) -> [[String: Any]] {
    let list = (sizes as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    var titles: [String: Any] = [:]
    for z in list { if let id = z["id"] as? String { titles[id] = z["name"] } }
    var order = windowOrder.map { (name: $0.name, description: $0.description as Any?, size: $0.size, listed: $0.listed) }
    for (i, a) in order.enumerated() {
      if let size = a.size, let t = titles[size] { order[i] = (a.name, t, size, true) }
    }
    for z in list {
      guard let id = z["id"] as? String, sizeActions[id] == nil else { continue }
      order.append(("size" + id.prefix(1).uppercased() + id.dropFirst(), z["name"], id, true))
    }
    return order.filter(\.listed).map { a in
      var d: [String: Any] = ["action": a.name, "title": (a.description as? String) ?? humanize(a.name),
        "group": a.size != nil ? "size" : windowGroups[a.name] ?? "layout"]
      if let size = a.size { d["size"] = size }
      return d
    }
  }

  /// The app toggler's actionName, the letters and digits of a name, App when none is left.
  static func actionName(_ name: String) -> String {
    let out = String(name.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII }.map(Character.init))
    return out.isEmpty ? "App" : out
  }

  /// plugins/apptoggler/init.lua's catalog, every application the toggler knows sorted by name: its
  /// action name, its bundle id, the style toggles.toml names for it, the hides that style and entry
  /// state, whether the style places it and how, whether the Applications page added it and its path,
  /// and its own mode. data is the plugin's data, apps, styles and toggles, and overrides the saved
  /// Applications value.
  public static func appCatalog(data: [String: Any], overrides: Any?) -> [[String: Any]] {
    let overrides = overrides as? [String: Any] ?? [:]
    var apps: [String: String] = [:]
    var held = Set<String>()
    for (name, bid) in data["apps"] as? [String: Any] ?? [:] {
      guard let bid = bid as? String else { continue }
      apps[name] = bid
      held.insert(bid)
    }
    var added: [String: (name: String, path: Any?)] = [:]
    for bid in overrides.keys.filter({ !held.contains($0) }).sorted(by: KeymapReader.byteLess) {
      let o = overrides[bid] as? [String: Any]
      let base = actionName((o?["name"] as? String) ?? String(bid.split(separator: ".").last ?? Substring(bid)))
      var name = base, n = 2
      while apps[name] != nil {
        name = base + String(n)
        n += 1
      }
      apps[name] = bid
      added[bid] = (name, o?["path"])
    }
    // _styled, each listed app's style and the entry laid over it, an entry naming no app, repeating
    // one or naming a style that is not there left out.
    let styles = data["styles"] as? [String: Any] ?? [:]
    var styled: [String: (spec: [String: Any], style: String?)] = [:]
    for case let entry as [String: Any] in data["toggles"] as? [Any] ?? [] {
      guard let app = entry["app"] as? String, apps[app] != nil, styled[app] == nil else { continue }
      var spec: [String: Any] = [:]
      if let name = entry["style"] {
        guard let s = (name as? String).flatMap({ styles[$0] }) as? [String: Any] else { continue }
        spec = s
      }
      if let h = entry["hides"] { spec["hides"] = h }
      if let p = entry["placement"] {
        if let pt = p as? [String: Any], var merged = spec["placement"] as? [String: Any] {
          for (k, v) in pt { merged[k] = v }
          spec["placement"] = merged
        } else {
          spec["placement"] = p
        }
      }
      styled[app] = (spec, entry["style"] as? String)
    }
    var out: [[String: Any]] = []
    for name in apps.keys.sorted(by: KeymapReader.byteLess) {
      let bid = apps[name]!
      var d: [String: Any] = ["name": name, "bundle": bid, "added": added[bid] != nil]
      let style = styled[name]
      if let style {
        if let s = style.style { d["style"] = s }
        if let h = style.spec["hides"] { d["hides"] = h }
      }
      d["placed"] = style?.spec["placement"] != nil
      if let path = added[bid]?.path { d["path"] = path }
      if let p = style?.spec["placement"] as? [String: Any] {
        var placement: [String: Any] = [:]
        for k in ["width", "height", "padding"] { if let v = p[k] { placement[k] = v } }
        d["placement"] = placement
      }
      if let mode = (overrides[bid] as? [String: Any])?["mode"] { d["mode"] = mode }
      out.append(d)
    }
    return out
  }

  /// Each plugin's shortcuts as Olm Settings lists them on its page, lib/keymap.lua's declared: every
  /// default key the plugins ship, the app's own and those Hammerspoon still binds, on the leader its
  /// role lands on, by owner, an action listed once, Open titled Open.
  public static func shortcuts(roles: [String: String]) -> [String: [[String: Any]]] {
    var out: [String: [[String: Any]]] = [:]
    for b in AppKeyDefaults.all + AppKeyDefaults.listed {
      var parts: [String] = []
      if !b.role.isEmpty { parts.append((roles[b.role] ?? b.role).lowercased()) }
      parts += b.mods
      parts.append(b.key)
      var list = out[b.owner] ?? []
      guard !list.contains(where: { $0["action"] as? String == b.id }) else { continue }
      var row: [String: Any] = ["action": b.id, "chord": parts.joined(separator: "+")]
      if b.action == "open" { row["title"] = "Open" } else if !b.description.isEmpty { row["title"] = b.description }
      list.append(row)
      out[b.owner] = list
    }
    return out
  }

  /// Step 8.4d2. What Hammerspoon's store would need told to hold the app's values, each an id and its
  /// value, nil to reset, a plugin switched off or on told by its switch. Hammerspoon's own rows, the
  /// chooser, the theme and its own plugins' switches, are its alone and never told.
  public static func owed(mine: [String: Any], theirs: [String: Any]) -> [(String, Any?)] {
    var out: [(String, Any?)] = []
    for id in Set(mine.keys).union(theirs.keys).sorted() where !hammerspoonOnly(id) {
      if id == "plugins.off" {
        let a = Set(SettingsModel.items(mine[id]).compactMap { $0 as? String })
        let b = Set(SettingsModel.items(theirs[id]).compactMap { $0 as? String })
        for name in a.symmetricDifference(b).sorted() where !CorePlugins.hammerspoonOnly.contains(name) {
          out.append(("plugin." + name, !a.contains(name)))
        }
        continue
      }
      if !settingsEqual(mine[id], theirs[id]) { out.append((id, mine[id])) }
    }
    return out
  }

  // MARK: the shadow

  /// One row of a share by id, its section beside it.
  static func rows(_ share: [String: Any]) -> [String: [String: Any]] {
    var out: [String: [String: Any]] = [:]
    for case let section as [String: Any] in (share["sections"] as? [Any]) ?? [] {
      for case let row as [String: Any] in (section["settings"] as? [Any]) ?? [] {
        guard let id = row["id"] as? String else { continue }
        var r = row
        r["section"] = section["id"]
        out[id] = r
      }
    }
    return out
  }

  /// The fields of a row compared, every one the window reads, extra and shortcuts answered by the app
  /// itself since 8.4d.
  static let compared = ["section", "title", "detail", "details", "kind", "keywords", "applies", "choices", "min", "max",
    "step", "unit", "locked", "page", "plugin", "placeholder", "maxLength", "lines", "scheme", "source", "fixed",
    "default", "value", "extra", "shortcuts"]

  /// Every difference between the app's share and the one Hammerspoon wrote, one line each,
  /// Hammerspoon's own left out. equal compares two values.
  public static func differences(app: [String: Any], hammerspoon: [String: Any], equal: (Any?, Any?) -> Bool = settingsEqual)
    -> [[String: Any]] {
    let mine = rows(app), theirs = rows(hammerspoon)
    var out: [[String: Any]] = []
    for id in Set(mine.keys).union(theirs.keys).sorted() where !hammerspoonOnly(id) {
      guard let a = mine[id] else { out.append(["id": id, "what": "only Hammerspoon's"]); continue }
      guard let h = theirs[id] else { out.append(["id": id, "what": "only the app's"]); continue }
      for f in compared where !equal(a[f], h[f]) {
        var line: [String: Any] = ["id": id, "what": f]
        if let v = a[f] { line["app"] = v }
        if let v = h[f] { line["hammerspoon"] = v }
        out.append(line)
      }
    }
    return out
  }
}
