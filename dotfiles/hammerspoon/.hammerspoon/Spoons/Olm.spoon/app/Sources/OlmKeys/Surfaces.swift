// A list's bindings built from its manifest's surface block, step 8.6b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. lib/surface.lua's context ported line for line: the primary, the
// secondary, the move keys, the extra rows, the close and the shared verbs every list carries, each
// shared verb on the key Olm's own all layer gives it. The person's lists section is laid over the
// built block afterwards, ListKeys.applyLists, never here. Held to the surface.context cases of
// test/fixtures/keys/surfaces.json. The declarations are trusted as the manifests ship them, since
// CoreSurfaces is held to the recording, so the Lua's validation is not repeated.

import Foundation

public enum Surfaces {
  public typealias Binding = [String: Any]

  /// The gate the move keys of a list with no navigation of its own carry, lib/surface.lua's PANE_OPEN.
  public static let paneOpen = "actionsPaneOpen"

  static func isNil(_ v: Any?) -> Bool { KeymapReader.isNil(v) }

  static func layerPlaces(_ entry: Any?) -> [[String: Any]] {
    guard let entry, !isNil(entry) else { return [] }
    if let d = entry as? [String: Any] { return d["key"] != nil ? [d] : [] }
    if let a = entry as? [Any] { return a.compactMap { $0 as? [String: Any] } }
    return [["key": entry]]
  }

  static func shared(_ verb: String, _ action: String, _ description: String, _ keys: [String: Any]?) -> [Binding] {
    layerPlaces(keys?[verb]).compactMap { place in
      guard let key = place["key"], !isNil(key) else { return nil }
      var b: Binding = ["shared": verb, "key": key, "layerKey": true, "action": action, "description": description]
      b["mods"] = place["mods"]
      b["leader"] = place["leader"]
      return b
    }
  }

  static func keep(_ b: Binding, _ available: Set<String>?) -> Bool {
    guard let need = b["needs"] as? String else { return true }
    guard let available else { return true }
    return available.contains(need)
  }

  /// lib/surface.lua's whenFor.
  public static func whenFor(_ name: String, _ decl: [String: Any]) -> String {
    decl["when"] as? String ?? name + "Open"
  }

  /// lib/surface.lua's context, one list's block: name, when, priority, bindings, and panel, unmet
  /// and actionsInApp where the Lua sets them.
  public static func context(_ name: String, _ decl: [String: Any], available: Set<String>? = nil,
                             keys: [String: Any]?) -> [String: Any] {
    var bindings: [Binding] = []
    var unmet: [String: Any] = [:]
    func take(_ b: Binding) -> Bool {
      if keep(b, available) { return true }
      if let a = b["action"] as? String { unmet[a] = b["needs"] }
      return false
    }
    let p = decl["primary"] as? [String: Any] ?? [:]
    var primary: Binding = ["shared": "primary", "layerKey": true]
    primary["key"] = keys?["primary"]
    for k in ["action", "description", "chord", "needs", "repeats", "icon"] { primary[k] = p[k] }
    if primary["key"] != nil, take(primary) { bindings.append(primary) }

    if let s = decl["secondary"] as? [String: Any] {
      for var b in shared("secondary", s["action"] as? String ?? "", s["description"] as? String ?? "", keys) {
        if s["description"] == nil { b["description"] = nil }
        for k in ["needs", "repeats", "icon", "applies"] { b[k] = s[k] }
        if take(b) { bindings.append(b) }
      }
    }

    let noNav = KeymapReader.isFalse(decl["nav"])
    for (verb, desc) in [("selectNext", "Move Down"), ("selectPrev", "Move Up")] {
      for var b in shared(verb, verb, desc, keys) {
        if noNav { b["gate"] = paneOpen; b["when"] = paneOpen }
        if take(b) { bindings.append(b) }
      }
    }

    var panel: [Binding] = []
    for case let row as Binding in decl["extra"] as? [Any] ?? [] where take(row) {
      if isNil(row["key"]) { panel.append(row) } else { bindings.append(row) }
    }

    if !KeymapReader.isFalse(decl["close"]) {
      let close = decl["close"] as? [String: Any] ?? [:]
      var key = close["key"]
      var layerKey: Any?
      if key == nil || isNil(key) { key = keys?["close"]; layerKey = true }
      if let key, !isNil(key) {
        var b: Binding = ["shared": "close", "key": key, "action": close["action"] ?? "closeChooser",
          "description": close["description"] ?? "Close"]
        b["layerKey"] = layerKey
        for k in ["chord", "needs", "repeats"] { b[k] = close[k] }
        if take(b) { bindings.append(b) }
      }
    }

    for (verb, desc) in [("openActionsPane", "Actions"), ("showInfo", "Info"), ("openSettings", "Olm Settings")] {
      bindings += shared(verb, verb, desc, keys)
    }

    var out: [String: Any] = ["name": name, "when": whenFor(name, decl), "priority": decl["priority"] ?? 100,
      "bindings": bindings]
    if !panel.isEmpty { out["panel"] = panel }
    if !unmet.isEmpty { out["unmet"] = unmet }
    if KeymapReader.isTrueValue(decl["actionsInApp"]) { out["actionsInApp"] = true }
    return out
  }

  /// Every list's block from CoreSurfaces, before the person's lists section is laid over it.
  public static func contexts(available: Set<String>? = nil) -> [String: Any] {
    var out: [String: Any] = [:]
    for (name, decl) in CoreSurfaces.surfaces {
      out[name] = context(name, decl, available: available, keys: CoreSurfaces.listDefaults)
    }
    return out
  }
}
