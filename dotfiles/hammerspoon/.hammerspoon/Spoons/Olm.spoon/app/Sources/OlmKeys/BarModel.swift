// The bottom bar and its info pane as pure data, step 8.6a of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. lib/hints.lua's bottomBarModel, labelFor, chordFor and actionKinds
// ported line for line over the same tables the Lua reads, held to the bottomBarModel cases
// recorded in test/fixtures/bar/person.json. Every chord is a Kbd chord, never a string.

import Foundation

public enum BarModel {
  public typealias Binding = [String: Any]

  /// What the Lua threads through as deps, each collaborator a closure the caller builds.
  public struct Deps {
    /// A predicate name to its live test, the gate a binding's own when is checked against.
    public var predicates: [String: () -> Bool]?
    /// The shared speller, a leader key, a key name and its modifiers to a chord.
    public var chordLabel: ((Key, String, [String]?) -> Chord)?
    /// The list role's leader, for a binding naming none.
    public var leaderName: Key?
    /// The name a binding spells its leader with to that leader's key.
    public var leaderNames: [String: Key]?
    /// An action to a live word for a context, nil to leave the binding's own.
    public var liveLabels: [String: (String) -> String?]?
    /// The labels the level showing a context declares, by primary, secondary or action.
    public var labelsFor: ((String) -> [String: Any]?)?
    /// The caller's own action kind overrides.
    public var kinds: [String: String]?
    /// Whether Backspace leaves the level showing a context.
    public var backs: ((String) -> Bool)?
    /// The actions pane row under the highlight, an empty table, or nil while it is closed.
    public var actionsPane: (() -> [String: Any]?)?
    public var actionsPaneTitle: (() -> Any?)?
    public var actionsPaneField: (() -> Any?)?
    /// Whether the actions pane would list a verb for the highlighted row.
    public var actionsPaneHasRows: ((String) -> Bool)?
    /// Shared verbs left out of the model.
    public var omitShared: Set<String>?
    /// The leader legend, each line its badges, label and lead.
    public var legend: [[String: Any]]?
    public var title: Any?
    public var panelOwner: Any?
    public init() {}
  }

  static func isNil(_ v: Any?) -> Bool { KeymapReader.isNil(v) }
  static func isFalse(_ v: Any?) -> Bool { KeymapReader.isFalse(v) }
  static func mods(_ v: Any?) -> [String]? {
    guard let a = v as? [Any] else { return nil }
    return a.compactMap { $0 as? String }
  }

  /// The generic navigation vocabulary lib/surface.lua hands out to every list.
  static let genericNav: Set<String> = ["selectNext", "selectPrev", "closeChooser", "openActionsPane"]

  /// lib/hints.lua's actionKinds, each action navigation or verb. Lists are read in name order, so
  /// an action two lists class differently answers the same on every load.
  public static func actionKinds(_ contexts: [String: Any], _ overrides: [String: String]?) -> [String: String] {
    var out: [String: String] = [:]
    var weak: [String] = []
    for name in contexts.keys.sorted(by: KeymapReader.byteLess) {
      let bindings = (contexts[name] as? [String: Any])?["bindings"] as? [Binding] ?? []
      let marked = bindings.contains { !isNil($0["shared"]) }
      for (i, b) in bindings.enumerated() {
        let action = b["action"] as? String ?? ""
        if !isNil(b["shared"]) {
          weak.append(action)
        } else if genericNav.contains(action) || (i == 0 && !marked) {
          out[action] = "navigation"
        } else {
          out[action] = "verb"
        }
      }
    }
    for action in weak where out[action] == nil { out[action] = "navigation" }
    for (k, v) in overrides ?? [:] { out[k] = v }
    return out
  }

  /// camelCase to Title Case, as Lua's gsub of a lower letter before an upper one does it.
  public static func humanize(_ name: String) -> String {
    let c = Array(name)
    var out = ""
    var i = 0
    while i < c.count {
      if i + 1 < c.count, c[i].isASCII, c[i].isLowercase, c[i + 1].isASCII, c[i + 1].isUppercase {
        out.append(c[i]); out.append(" "); out.append(c[i + 1])
        i += 2
      } else {
        out.append(c[i])
        i += 1
      }
    }
    if let f = out.first, f.isASCII, f.isLowercase { out = f.uppercased() + out.dropFirst() }
    return out
  }

  static func active(_ b: Binding, _ deps: Deps) -> Bool {
    guard let when = b["when"] as? String else { return true }
    guard let test = deps.predicates?[when] else { return true }
    return test()
  }

  /// lib/hints.lua's chordFor.
  public static func chordFor(_ b: Binding, _ deps: Deps) -> Chord {
    let key = KeymapReader.tostring(b["key"])
    if isFalse(b["leader"]) { return Kbd.binding(key, mods(b["mods"])) }
    var leader = deps.leaderName
    if let name = b["leader"] as? String, let named = deps.leaderNames?[name] { leader = named }
    if let speller = deps.chordLabel, let leader { return speller(leader, key, mods(b["mods"])) }
    return Kbd.binding(key, mods(b["mods"]))
  }

  /// lib/hints.lua's labelFor.
  public static func labelFor(_ b: Binding, _ context: String, _ live: [String: (String) -> String?]?,
                              _ labels: [String: Any]?) -> String {
    let shared = b["shared"] as? String
    var own: Any?
    if let labels {
      if shared == "primary" || shared == "secondary" { own = labels[shared!] }
      else if shared == nil, let a = b["action"] as? String { own = labels[a] }
    }
    if let s = own as? String, !s.isEmpty { return s }
    if let a = b["action"] as? String, let fn = live?[a], let word = fn(context) { return word }
    if let d = b["description"] as? String { return d }
    if shared == "primary" { return "Open" }
    return humanize(KeymapReader.tostring(b["action"]))
  }

  static func badgesFor(_ b: Binding, _ deps: Deps) -> [Chord] {
    let key = KeymapReader.tostring(b["key"])
    if isFalse(b["chord"]) { return [Kbd.binding(key, mods(b["mods"]))] }
    if b["shared"] as? String == "primary" { return [Kbd.of(Kbd.returnKey)] }
    var badges = [chordFor(b, deps)]
    let doubled: Key?
    switch b["action"] as? String {
    case "selectNext": doubled = Kbd.down
    case "selectPrev": doubled = Kbd.up
    case "closeChooser": doubled = Kbd.escape
    default: doubled = b["shared"] as? String == "close" ? Kbd.escape : nil
    }
    if let doubled { badges.append(Kbd.of(doubled)) }
    return badges
  }

  /// lib/hints.lua's bottomBarModel, the same table: right, keys, keysChord, keysAction, infoIcon,
  /// title, panelOpen, panelAction, panelTitle, panelField and state. A chord is a Chord, and
  /// badges a list of them.
  public static func bottomBar(_ context: String, contexts: [String: Any], deps: Deps) -> [String: Any] {
    let panelRow = deps.actionsPane?()
    let labels = panelRow == nil ? deps.labelsFor?(context) : nil
    let ctx = contexts[context] as? [String: Any]
    let kinds = actionKinds(contexts, deps.kinds)

    var primary: Binding?, secondary: Binding?, panel: Binding?, show: Binding?
    struct Entry { var badges: [Chord]; var label: String; var action: String?; var verb: Bool }
    var keys: [Entry] = []
    var ownBack = false
    var sharedSeen = Set<String>()
    for b in ctx?["bindings"] as? [Binding] ?? [] {
      let shared = b["shared"] as? String
      if shared == "primary" && primary == nil { primary = b }
      guard active(b, deps), !(shared.map { deps.omitShared?.contains($0) ?? false } ?? false) else { continue }
      if b["key"] as? String == "delete", (mods(b["mods"]) ?? []).isEmpty { ownBack = true }
      if shared == "secondary", secondary == nil { secondary = b }
      if shared == "openActionsPane", panel == nil { panel = b }
      if let shared, sharedSeen.contains(shared) {
        // The second key of a shared verb already listed.
      } else if panelRow == nil || (shared != nil && shared != "primary" && !isFalse(b["leader"])) {
        let action = b["action"] as? String
        keys.append(Entry(badges: badgesFor(b, deps), label: labelFor(b, context, deps.liveLabels, labels),
          action: action, verb: shared == nil && kinds[action ?? ""] == "verb"))
      }
      if let shared { sharedSeen.insert(shared) }
      if shared == "showInfo", show == nil { show = b }
    }
    if panelRow != nil || (!ownBack && (deps.backs?(context) ?? false)) {
      keys.append(Entry(badges: [Kbd.of(Kbd.delete)], label: "Back", action: nil, verb: false))
    }
    var right: [[String: Any]] = []
    let primaryLabel: String
    if let row = panelRow {
      let t = row["title"] as? String ?? ""
      primaryLabel = t.isEmpty ? "Run" : t
      secondary = nil
    } else if let primary {
      primaryLabel = labelFor(primary, context, deps.liveLabels, labels)
    } else {
      primaryLabel = labelFor(["shared": "primary"], context, nil, labels)
    }
    var first: [String: Any] = ["label": primaryLabel, "chord": Kbd.of(Kbd.returnKey), "fit": true]
    if panelRow == nil, let a = primary?["action"] { first["action"] = a }
    right.append(first)
    if let secondary {
      var e: [String: Any] = ["label": labelFor(secondary, context, deps.liveLabels, labels),
        "chord": chordFor(secondary, deps), "fit": true]
      e["action"] = secondary["action"]
      right.append(e)
    }
    var paneIdle = false
    if panel != nil, panelRow == nil, let has = deps.actionsPaneHasRows, !has(context) {
      panel = nil
      paneIdle = true
    }
    if let panel {
      var e: [String: Any] = ["label": labelFor(panel, context, deps.liveLabels, labels), "chord": chordFor(panel, deps)]
      e["action"] = panel["action"]
      right.append(e)
    }
    let keysChord = show.map { chordFor($0, deps) }
    let keysAction = show?["action"] as? String

    var onScreen = Set<String>()
    for r in right { if let a = r["action"] as? String { onScreen.insert(a) } }
    if let keysAction { onScreen.insert(keysAction) }
    var listed: [[String: Any]] = []
    for line in deps.legend ?? [] {
      var e: [String: Any] = [:]
      e["badges"] = line["badges"]
      e["label"] = line["label"]
      e["lead"] = line["lead"]
      listed.append(e)
    }
    for k in keys where (k.action == nil || !onScreen.contains(k.action!)) && !((panel != nil || paneIdle) && k.verb) {
      var e: [String: Any] = ["badges": k.badges, "label": k.label]
      e["action"] = k.action
      listed.append(e)
    }

    func alternatives(_ badges: Any?) -> String {
      if let c = badges as? Chord { return c.text }
      return (badges as? [Chord] ?? []).map(\.text).joined(separator: "/")
    }
    var parts = ["keys " + (keysChord?.text ?? "")]
    for r in right { parts.append((r["label"] as? String ?? "") + " " + ((r["chord"] as? Chord)?.text ?? "")) }
    parts.append("|")
    for k in listed { parts.append(alternatives(k["badges"]) + " " + KeymapReader.tostring(k["label"])) }

    var info: [String: Any] = ["icon": "keys"]
    info["owner"] = deps.panelOwner
    var out: [String: Any] = ["right": right, "keys": listed, "infoIcon": info, "panelOpen": panelRow != nil,
      "state": (panelRow != nil ? "panel | " : "") + parts.joined(separator: " | ")]
    out["keysChord"] = keysChord
    out["keysAction"] = keysAction
    out["title"] = deps.title
    out["panelAction"] = panel?["action"]
    if panelRow != nil {
      out["panelTitle"] = deps.actionsPaneTitle?()
      out["panelField"] = deps.actionsPaneField?()
    }
    return out
  }

  // MARK: The actions pane

  /// What the hosting scope declares for each of a tool's verbs, its closes.
  public typealias Hosted = [String: [String: Any]]

  /// lib/hints.lua's rowsFor, the actions pane's rows for one list, Back first, then the verbs in
  /// declaration order, sectioned. A row is the Lua's table, its chord a Chord.
  public static func rows(_ context: String, contexts: [String: Any], deps: Deps, owners: [String: Any]? = nil,
                          hosted: Hosted? = nil) -> [[String: Any]] {
    var back: [String: Any] = ["title": "Back", "chord": Kbd.of(Kbd.delete), "icon": "back"]
    back["owner"] = deps.panelOwner
    var rows: [[String: Any]] = [back]
    guard let ctx = contexts[context] as? [String: Any] else { return rows }
    let kinds = actionKinds(contexts, deps.kinds)
    let labels = deps.labelsFor?(context)
    let bindings = ctx["bindings"] as? [Binding] ?? []
    let secondaryAction = bindings.first { $0["shared"] as? String == "secondary" }?["action"] as? String
    for b in bindings + (ctx["panel"] as? [Binding] ?? []) {
      let shared = b["shared"] as? String
      let action = b["action"] as? String
      var listed: Bool
      if shared == "primary" || shared == "secondary" { listed = false }
      else if isNil(b["key"]) { listed = true }
      else { listed = shared == nil && kinds[action ?? ""] == "verb" }
      if listed, shared == nil, let secondaryAction, action == secondaryAction { listed = false }
      guard listed, active(b, deps), hosted.map({ h in action.map { h[$0] != nil } ?? false }) ?? true else { continue }
      var chord: Chord? = isNil(b["key"]) ? nil : chordFor(b, deps)
      if shared == "primary" { chord = Kbd.of(Kbd.returnKey) }
      var icon = b["icon"]
      var iconOwner = owners?[context]
      if isNil(icon), shared == "primary" || shared == "secondary" {
        icon = shared
        iconOwner = deps.panelOwner
      }
      var closes: Any?
      if let hosted {
        if shared != "primary" { chord = nil }
        closes = hosted[action ?? ""]?["closes"]
      }
      var row: [String: Any] = ["title": labelFor(b, context, deps.liveLabels, labels)]
      row["action"] = action
      row["chord"] = chord
      row["icon"] = icon
      row["owner"] = iconOwner
      row["closes"] = closes
      for k in ["shared", "section", "applies", "choices", "confirm"] { row[k] = b[k] }
      rows.append(row)
    }
    return sectioned(rows)
  }

  /// lib/hints.lua's sectioned, Back and the shared rows first, then the verbs with no section,
  /// then each section in the order its first verb came.
  public static func sectioned(_ rows: [[String: Any]]) -> [[String: Any]] {
    var lead: [[String: Any]] = [], plain: [[String: Any]] = [], order: [String] = []
    var groups: [String: [[String: Any]]] = [:]
    for row in rows {
      let shared = row["shared"] as? String
      if isNil(row["action"]) || shared == "primary" || shared == "secondary" {
        lead.append(row)
      } else if let section = row["section"], !isNil(section) {
        let name = KeymapReader.tostring(section)
        if groups[name] == nil { order.append(name) }
        groups[name, default: []].append(row)
      } else {
        plain.append(row)
      }
    }
    return lead + plain + order.flatMap { groups[$0] ?? [] }
  }
}
