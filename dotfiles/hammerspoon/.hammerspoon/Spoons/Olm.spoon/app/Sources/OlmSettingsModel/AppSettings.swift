// The app's own settings, step 8.4b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SETTINGS.md under 8.4.
// Every declaration Olm.app's window shows, with the default each one takes from ~/.config/olm and
// the value saved in the app's own store, ~/.olm/settings.json, built with no Lua: the fixed
// declarations, the leaders' defaults from the shipped leaders and the app's side of keymap.toml,
// each plugin's settings over its data from plugins.toml's from and merge, and a switch for every
// plugin the app has. The look's choices and defaults, the theme, the highlight, the fonts and sizes
// and the icon sets, come with 8.5, so they are left out of the shadow until then.

import Foundation
import OlmKeys

public enum AppSettings {
  /// The ids whose choices or defaults come from the look, which the app reads itself from 8.5.
  public static let lookIds: Set<String> = [
    "theme", "highlight", "font.ui", "font.mono", "size.title", "size.body", "size.caption", "size.section",
    "size.code", "icons.set", "icons.fallback",
  ]

  /// The ids Hammerspoon's window has and the app's never will, the chooser being Hammerspoon's
  /// choice between its own two, and the switches of the plugins only Hammerspoon has.
  public static func hammerspoonOnly(_ id: String) -> Bool {
    if id == "chooser" { return true }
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
  public static func build(store: SettingsStore, files: Files, keymap: Any?, log: @escaping (String) -> Void = { _ in })
    -> SettingsInstance {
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
    return s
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

  /// The fields of a row compared. extra and shortcuts are what a plugin knows as the share is
  /// written, the app toggler's catalog and the declared keys, which the app answers at the flip.
  static let compared = ["section", "title", "detail", "details", "kind", "keywords", "applies", "choices", "min", "max",
    "step", "unit", "locked", "page", "plugin", "placeholder", "maxLength", "lines", "scheme", "source", "fixed",
    "default", "value"]

  /// Every difference between the app's share and the one Hammerspoon wrote, one line each, the look
  /// and Hammerspoon's own left out. equal compares two values.
  public static func differences(app: [String: Any], hammerspoon: [String: Any], equal: (Any?, Any?) -> Bool = settingsEqual)
    -> [[String: Any]] {
    let mine = rows(app), theirs = rows(hammerspoon)
    var out: [[String: Any]] = []
    for id in Set(mine.keys).union(theirs.keys).sorted() where !lookIds.contains(id) && !hammerspoonOnly(id) {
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
