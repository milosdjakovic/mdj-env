// Each list's keys document worked out by the app, step 8.6b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. The same document the bridge writes as ~/.olm/run/<tool>keys.json at every
// load, root/compose.lua's call of lib/hints.lua's appShare: every list built from its surface block,
// the person's lists section laid over them, Actions dropped where the pane would repeat the bar, and
// each list's bar at rest and with the actions pane open, the pane's rows and the field's keys,
// flattened as the swift view's barShare and actionsShare flatten them. Pictures are left out, since
// the app draws an icon from its name, so a symbol is compared and a picture is not.
//
// The share is a snapshot taken at load with no list open, so every live gate answers false there,
// the stage shows no list, and Backspace leaves nothing. That is what the app answers too.

import Foundation

public enum ListShare {
  public typealias Binding = [String: Any]

  /// lib/nav.lua's three renames, an action to the verb the app runs, root/compose.lua's navMethodFor.
  public static let methodFor = ["closeChooser": "hide", "refreshList": "refresh", "revealInFinder": "reveal"]
  /// The root's action kind overrides, actions that move the view or leave a page.
  public static let kindOverrides = ["scrollPreviewDown": "navigation", "scrollPreviewUp": "navigation",
    "leavePage": "navigation", "leaveManageHistory": "navigation"]
  /// The shipped leaders the info pane's legend names, in order, root/compose.lua's LEADER_SYMBOLS.
  public static let legendLeaders = [("HYPER", Kbd.hyper), ("META", Kbd.meta), ("SUPER", Kbd.superKey)]

  public struct Inputs {
    /// The person's lists section, as KeymapReader.Config.foundation answers it.
    public var lists: Any?
    /// Every leader of the load, as the reader answers them.
    public var leaders: [KeymapReader.Leader] = []
    /// The leader the list role lands on, lowercase.
    public var listLeader = "hyper"
    public var keycodes: KeymapReader.Keycodes?
    /// What the list's own field already reads, the swift chooser's, FieldUses.
    public var fieldUses: ((String, [String]) -> String?)?
    /// The info pane's header, Olm's name and version.
    public var title: String?
    /// The icon set in use, icons.toml's set with the saved one over it, sf or emoji.
    public var iconSet = "emoji"
    public init() {}
  }

  public struct Built {
    public var contexts: [String: Any]
    public var problems: [[String: Any]]
    public var notes: [String]
    /// The lists that lost Actions, sorted.
    public var idle: [String]
  }

  /// lib/hints.lua's ownVerbs.
  static func ownVerbs(_ ctx: [String: Any], _ kinds: [String: String]) -> [String] {
    let bindings = ctx["bindings"] as? [Binding] ?? []
    let secondary = bindings.first { $0["shared"] as? String == "secondary" }?["action"] as? String
    var out: [String] = []
    for b in bindings where KeymapReader.isNil(b["shared"]) {
      let a = b["action"] as? String ?? ""
      if kinds[a] == "verb", a != secondary { out.append(a) }
    }
    for b in ctx["panel"] as? [Binding] ?? [] { out.append(b["action"] as? String ?? "") }
    return out
  }

  /// lib/hints.lua's dropIdleActionsPanes, in place, answering the lists that lost Actions.
  public static func dropIdleActionsPanes(_ contexts: inout [String: Any], kinds overrides: [String: String]) -> [String] {
    let kinds = BarModel.actionKinds(contexts, overrides)
    var dropped: [String] = []
    for name in contexts.keys {
      guard var ctx = contexts[name] as? [String: Any] else { continue }
      if KeymapReader.isTrueValue(ctx["actionsInApp"]) || !ownVerbs(ctx, kinds).isEmpty { continue }
      let bindings = ctx["bindings"] as? [Binding] ?? []
      let kept = bindings.filter { $0["shared"] as? String != "openActionsPane" }
      if kept.count != bindings.count {
        ctx["bindings"] = kept
        contexts[name] = ctx
        dropped.append(name)
      }
    }
    return dropped.sorted(by: KeymapReader.byteLess)
  }

  /// Every list as the root builds it at load.
  public static func build(_ inputs: Inputs) -> Built {
    var contexts = Surfaces.contexts()
    var opts = ListKeys.Options()
    opts.listLeader = inputs.listLeader
    opts.heldLeaders = Set(inputs.leaders.filter { !KeymapReader.isNil($0.key) }.map(\.name))
    for l in inputs.leaders where KeymapReader.isNil(l.key) { if let m = l.mods { opts.modifierLeaders[l.name] = m } }
    opts.fieldUses = inputs.fieldUses
    opts.keycodes = inputs.keycodes
    let names = Set(contexts.keys)
    opts.known = { names.contains($0) }
    let (problems, notes) = ListKeys.applyLists(&contexts, inputs.lists, opts)
    let idle = dropIdleActionsPanes(&contexts, kinds: kindOverrides)
    return Built(contexts: contexts, problems: problems, notes: notes, idle: idle)
  }

  /// labels.leaderLegend, one line per shipped leader of the load.
  public static func legend(_ leaders: [KeymapReader.Leader]) -> [[String: Any]] {
    var lines: [[String: Any]] = []
    for (catalog, symbol) in legendLeaders {
      let word = catalog.prefix(1) + catalog.dropFirst().lowercased()
      for spec in leaders where spec.name.uppercased() == catalog {
        var where_: Chord?
        if let key = spec.key, !KeymapReader.isNil(key) {
          where_ = Kbd.physical(KeymapReader.tostring(key))
        } else if let mods = spec.mods, !mods.isEmpty {
          where_ = Kbd.modifiers(mods)
        }
        var line: [String: Any] = ["lead": Kbd.of(symbol), "label": String(word)]
        if let where_ { line["badges"] = [where_] }
        lines.append(line)
      }
    }
    return lines
  }

  /// The deps the root hands appShare, answered as they stand at load.
  public static func deps(_ inputs: Inputs) -> BarModel.Deps {
    var deps = BarModel.Deps()
    var predicates: [String: () -> Bool] = [:]
    for c in Surfaces.contexts().values {
      for b in (c as? [String: Any])?["bindings"] as? [Binding] ?? [] {
        if let w = b["when"] as? String { predicates[w] = { false } }
      }
    }
    deps.predicates = predicates
    deps.chordLabel = { leader, key, mods in Kbd.binding(key, mods, leader: leader) }
    var names: [String: Key] = [:]
    for l in inputs.leaders { names[l.name] = Kbd.leader(l.name, word: l.name.prefix(1).uppercased() + l.name.dropFirst()) }
    deps.leaderNames = names
    deps.leaderName = names[inputs.listLeader]
    deps.kinds = kindOverrides
    deps.labelsFor = { _ in nil }
    deps.backs = { _ in false }
    deps.actionsPane = { nil }
    deps.legend = legend(inputs.leaders)
    deps.title = inputs.title
    deps.panelOwner = "actionspane"
    return deps
  }

  static func wire(_ v: Any?) -> [[[String: String]]] {
    if let c = v as? Chord { return [c.wire] }
    if let a = v as? [Chord] { return a.map(\.wire) }
    return []
  }

  /// An icon key read against its owner's manifest, as the icon engine reads it: the spec's SF
  /// Symbol under the sf set, its emoji otherwise.
  public static func icon(_ key: Any?, owner: Any?, set: String) -> (symbol: String?, emoji: String?) {
    guard let key = key as? String, let owner = owner as? String,
      let spec = CoreSurfaces.icons[owner]?[key] else { return (nil, nil) }
    if set == "sf", let sf = spec["sf"] as? String { return (sf, nil) }
    return (nil, spec["emoji"] as? String)
  }

  /// The swift view's bottomBarData, every chord through kbd.wire, an icon by its symbol or emoji.
  static func barData(_ model: [String: Any], set: String) -> [String: Any] {
    var right: [[String: Any]] = []
    for r in model["right"] as? [[String: Any]] ?? [] {
      var e: [String: Any] = ["label": r["label"] as? String ?? "", "chord": wire(r["chord"]),
        "fit": KeymapReader.isTrueValue(r["fit"])]
      if let a = r["action"] as? String { e["action"] = methodFor[a] ?? a }
      right.append(e)
    }
    var keys: [[String: Any]] = []
    for k in model["keys"] as? [[String: Any]] ?? [] {
      var e: [String: Any] = ["label": k["label"] as? String ?? "", "chord": wire(k["badges"])]
      e["section"] = k["section"]
      if let lead = k["lead"] { e["lead"] = wire(lead) }
      keys.append(e)
    }
    var out: [String: Any] = ["right": right, "keys": keys, "keysChord": wire(model["keysChord"]),
      "panelOpen": KeymapReader.isTrueValue(model["panelOpen"])]
    out["title"] = model["title"]
    out["panelTitle"] = model["panelTitle"]
    if let info = model["infoIcon"] as? [String: Any] {
      let (symbol, emoji) = icon(info["icon"], owner: info["owner"], set: set)
      out["keysSymbol"] = symbol
      out["keysEmoji"] = emoji
    }
    return out
  }

  /// The swift view's actionsShare, every row but Back, its icon by its symbol or emoji.
  static func actionsData(_ rows: [[String: Any]], set: String) -> [[String: Any]] {
    rows.compactMap { row in
      guard let a = row["action"] as? String else { return nil }
      var e: [String: Any] = ["title": row["title"] as? String ?? "", "chord": wire(row["chord"]),
        "action": methodFor[a] ?? a, "confirm": !KeymapReader.isNil(row["confirm"]) && !KeymapReader.isFalse(row["confirm"]),
        "choices": !KeymapReader.isNil(row["choices"])]
      e["section"] = row["section"]
      e["applies"] = row["applies"]
      let (symbol, emoji) = icon(row["icon"], owner: row["owner"], set: set)
      e["symbol"] = symbol
      e["emoji"] = emoji
      return e
    }
  }

  /// lib/hints.lua's appShare for one list: bar, panelBar, actions and fieldKeys.
  public static func document(_ context: String, _ built: Built, _ inputs: Inputs) -> [String: Any] {
    let deps = deps(inputs)
    let bar = BarModel.bottomBar(context, contexts: built.contexts, deps: deps)
    var panelDeps = deps
    panelDeps.actionsPane = { ["title": ""] }
    panelDeps.actionsPaneTitle = { nil }
    let panelBar = BarModel.bottomBar(context, contexts: built.contexts, deps: panelDeps)
    let rows = BarModel.rows(context, contexts: built.contexts, deps: deps, owners: CoreSurfaces.owners)
    var fieldKeys: [[String: Any]] = []
    let ctx = built.contexts[context] as? [String: Any]
    for b in ctx?["bindings"] as? [Binding] ?? [] {
      guard KeymapReader.isFalse(b["leader"]), !KeymapReader.isFalse(b["chord"]), let key = b["key"] as? String else { continue }
      if let w = b["when"] as? String, deps.predicates?[w]?() == false { continue }
      guard let code = inputs.keycodes?.byName[key] else { continue }
      let a = b["action"] as? String ?? ""
      fieldKeys.append(["code": code, "mods": b["mods"] as? [String] ?? [], "verb": methodFor[a] ?? a])
    }
    // Every row with its gate left open, which only the app reads: a list the app serves answers
    // which actions apply itself, so a row gated off when this was written keeps its icon and chord.
    var open = deps
    open.predicates = nil
    // A row's when gate rides as its applies gate, so the list's own source answers it over the row,
    // as Clipboard History's two pages answer clipboardHistoryList and clipboardManagingHistory.
    var when: [String: String] = [:]
    for b in (ctx?["bindings"] as? [Binding] ?? []) + (ctx?["panel"] as? [Binding] ?? []) {
      if let a = b["action"] as? String, let w = b["when"] as? String, when[a] == nil { when[a] = w }
    }
    let allRows = BarModel.rows(context, contexts: built.contexts, deps: open, owners: CoreSurfaces.owners).map { r in
      var r = r
      if KeymapReader.isNil(r["applies"]), let a = r["action"] as? String, let w = when[a] { r["applies"] = w }
      return r
    }
    return ["bar": barData(bar, set: inputs.iconSet), "panelBar": barData(panelBar, set: inputs.iconSet),
      "actions": actionsData(rows, set: inputs.iconSet), "fieldKeys": fieldKeys,
      "allActions": actionsData(allRows, set: inputs.iconSet)]
  }

  /// The parts of a keys document the app answers, a file the bridge wrote read the same way, so
  /// the two compare value for value: the pictures and their tint left out, since the app draws an
  /// emoji where Hammerspoon sends its picture, and the symbols compared.
  public static func comparable(_ doc: Any?) -> Any? {
    let dropped: Set<String> = ["keysImage", "keysTint", "keysEmoji", "image", "tint", "emoji",
      "panelHeld", "panelPlaceholder"]
    func walk(_ v: Any?, inChord: Bool) -> Any? {
      if let d = v as? [String: Any] {
        var out: [String: Any] = [:]
        for (k, x) in d {
          if !inChord && dropped.contains(k) { continue }
          out[k] = walk(x, inChord: inChord || k == "chord" || k == "keysChord" || k == "lead")
        }
        return out
      }
      if let a = v as? [Any] { return a.map { walk($0, inChord: inChord) as Any } }
      return v
    }
    return walk(doc, inChord: false)
  }

  // MARK: The shadow

  /// The inputs over this machine's files, as the app's keymap reads them.
  public static func inputs(keymapFile: [String: Any]?, machineApps: [String: Any]?, values: [String: Any],
                            keycodes: KeymapReader.Keycodes, title: String?, iconsFile: [String: Any]? = nil) -> Inputs {
    let made = AppKeymap.build(keymap: AppKeymap.config(keymapFile: keymapFile, machineApps: machineApps),
      values: values, keycodes: keycodes)
    var inputs = Inputs()
    inputs.lists = made.config.foundation["lists"]
    inputs.leaders = made.config.leaders
    inputs.listLeader = (made.config.roles[AppKeymap.listRole] ?? "HYPER").lowercased()
    inputs.keycodes = keycodes
    inputs.fieldUses = FieldUses.forKeys(keycodes)
    inputs.title = title
    let saved = (values["icons"] as? [String: Any])?["set"] ?? values["icons.set"]
    inputs.iconSet = (saved as? String) ?? (iconsFile?["set"] as? String) ?? "emoji"
    return inputs
  }

  public struct Shadow {
    public var compared: [String] = []
    /// Each list that differs to its differences, one line each.
    public var differences: [String: [String]] = [:]
    /// Lists whose file the last load did not write, a list Hammerspoon no longer shares.
    public var stale: [String] = []
    public var idle: [String] = []
  }

  static func canon(_ v: Any?) -> String {
    guard let v, !(v is NSNull) else { return "nil" }
    if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? "true" : "false") : n.stringValue }
    if let s = v as? String { return "\"" + s + "\"" }
    if let d = try? JSONSerialization.data(withJSONObject: v, options: [.sortedKeys, .fragmentsAllowed]) {
      return String(decoding: d, as: UTF8.self)
    }
    return String(describing: v)
  }

  /// Every value of two documents that differs, by its path.
  public static func differences(_ a: Any?, _ b: Any?, _ path: String) -> [String] {
    var out: [String] = []
    func walk(_ a: Any?, _ b: Any?, _ path: String) {
      if let x = a as? [String: Any], let y = b as? [String: Any] {
        for k in Set(x.keys).union(y.keys).sorted() { walk(x[k], y[k], path + "." + k) }
      } else if let x = a as? [Any], let y = b as? [Any] {
        if x.count != y.count { out.append("\(path) has \(x.count) where Hammerspoon has \(y.count)") }
        for i in 0..<min(x.count, y.count) { walk(x[i], y[i], path + "[\(i)]") }
      } else if canon(a) != canon(b) {
        out.append("\(path) is \(canon(a)) where Hammerspoon has \(canon(b))")
      }
    }
    walk(a, b, path)
    return out
  }

  /// Every list the app builds compared with the keys file the last load of Hammerspoon wrote for it
  /// in run, ~/.olm/run. A file older than the launcher's by more than a minute is not compared.
  public static func shadow(_ inputs: Inputs, run: URL) -> Shadow {
    let built = build(inputs)
    var out = Shadow()
    out.idle = built.idle
    func modified(_ u: URL) -> Date? { (try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date }
    let loaded = modified(run.appendingPathComponent("launcherkeys.json")) ?? .distantPast
    for name in built.contexts.keys.sorted(by: KeymapReader.byteLess) {
      let file = run.appendingPathComponent(name.lowercased() + "keys.json")
      guard let data = try? Data(contentsOf: file), let theirs = try? JSONSerialization.jsonObject(with: data) else { continue }
      if let m = modified(file), m < loaded.addingTimeInterval(-60) { out.stale.append(name); continue }
      out.compared.append(name)
      // allActions is the app's alone, Hammerspoon writes none.
      var mine = document(name, built, inputs)
      mine["allActions"] = nil
      let lines = differences(comparable(mine), comparable(theirs), name)
      if !lines.isEmpty { out.differences[name] = lines }
    }
    return out
  }
}
