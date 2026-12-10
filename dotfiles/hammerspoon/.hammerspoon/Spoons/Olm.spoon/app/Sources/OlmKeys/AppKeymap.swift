// Olm.app's own keymap, step 8.3c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-KEYMAP.md. The app's
// default keys, AppKeyDefaults, with keymap.toml read from the app's side laid over them, its [app]
// section over the shared keys, the keys and leaders saved in Olm Settings over that, and the
// machine's apps.toml keys under the file's, built by KeymapBuild exactly as lib/keymap.lua builds
// Hammerspoon's. Until 8.3d it binds nothing: each load compares its rows with the ones Hammerspoon
// shares in ~/.olm/run/keymap.json for the same actions, and every difference is a shadow line.
//
// Pure, the files read by the caller, so a check builds it over values of its own.

import Foundation

public enum AppKeymap {
  typealias R = KeymapReader

  /// root/compose.lua's SHIPPED_LEADERS, which olm-fixtures holds to the leaders every recorded
  /// readConfig of the keymap fixtures was handed.
  public static var shippedLeaders: [String: Any] { [
    "hyper": [
      "triggers": [["key": "capsLock"], ["mods": ["shift", "ctrl", "alt", "cmd"]]],
      "ranked": true, "sheet": true,
      "sheetLayout": ["columns": 4, "colWidth": 215, "iconSize": 32, "gap": 10, "groupGap": 20],
    ],
    "meta": [
      "triggers": [["key": "rightOption"], ["mods": ["shift", "ctrl", "alt"]]],
      "drivenRepeat": true, "sheet": true,
      "sheetLayout": ["columns": 2, "colWidth": 250, "badgeWidth": 44, "gap": 12],
    ],
    "super": [
      "triggers": [["key": "rightCommand"], ["mods": ["ctrl", "alt", "cmd"]]],
      "drivenRepeat": true, "sheet": true,
      "sheetLayout": ["columns": 2, "colWidth": 250, "badgeWidth": 44, "gap": 12],
    ],
  ] }

  /// The list role, lib/keymap.lua's LIST_ROLE.
  public static let listRole = "list"

  /// lib/config.lua's keymap, keymap.toml's sections with the machine's app keys laid under the
  /// file's own, a chord the file writes winning.
  public static func config(keymapFile: [String: Any]?, machineApps: [String: Any]?) -> [String: Any] {
    let file = keymapFile ?? [:]
    func table(_ k: String) -> [String: Any] { file[k] as? [String: Any] ?? [:] }
    var keys = table("keys")
    for (chord, action) in machineApps?["keys"] as? [String: Any] ?? [:] where keys[chord] == nil {
      keys[chord] = action
    }
    var out: [String: Any] = ["keys": keys, "leaders": table("leaders"), "roles": table("roles"),
      "aliases": table("aliases"), "lists": table("lists")]
    for side in ["hammerspoon", "app"] { if let v = file[side] { out[side] = v } }
    return out
  }

  /// The root's savedKeys, the keys saved in Olm Settings, an action id to its chord or false, laid
  /// over the keymap's. Answers the keymap and a line for each saved key the file gives another action.
  public static func savedKeys(_ keymap: Any?, _ values: [String: Any]) -> (Any?, [String]) {
    guard var out = keymap as? [String: Any], let saved = values["keys"] as? [String: Any], !saved.isEmpty else {
      return (keymap, [])
    }
    var lines: [String] = []
    var keys: [String: Any] = [:], held: [String: String] = [:]
    for (chord, action) in out["keys"] as? [String: Any] ?? [:] {
      guard let name = action as? String, saved[name] == nil else { continue }
      keys[chord] = action
      held[chord.lowercased()] = name
    }
    for action in saved.keys.sorted(by: R.byteLess) {
      guard let chord = saved[action] as? String else { continue }
      if let other = held[chord.lowercased()], other != action {
        lines.append("the key \(chord) saved for \(action) is \(other)'s in the keymap, so it is left out")
      } else {
        keys[chord] = action
        held[chord.lowercased()] = action
      }
    }
    out["keys"] = keys
    return (out, lines)
  }

  /// lib/keymap.lua's savedLeaders, the Leaders page's values laid over the leaders section, a
  /// leader the file names keeping the file's.
  public static func savedLeaders(_ keymap: Any?, _ values: [String: Any]) -> Any? {
    guard var out = keymap as? [String: Any] else { return keymap }
    let config = out["leaders"] as? [String: Any] ?? [:]
    var leaders = config
    var changed = false
    for name in ["hyper", "meta", "super"] {
      let entry = shippedLeaders[name] as? [String: Any] ?? [:]
      var key = entry["key"] as? String, mods = entry["mods"] as? [String]
      for t in entry["triggers"] as? [[String: Any]] ?? [] {
        if let k = t["key"] as? String { key = k }
        if let m = t["mods"] as? [String] { mods = m }
      }
      let sends = (key != nil && mods != nil) ? "both" : (mods != nil ? "mods" : "fkey")
      let shippedSheet = R.isTrueValue(entry["sheet"])
      if config.keys.contains(where: { $0.lowercased() == name }) { continue }
      let id = "leader." + name
      let k = values[id + ".key"] ?? (key ?? "none")
      let how = values[id + ".sends"] ?? sends
      let sheet = values[id + ".sheet"] ?? shippedSheet
      var fields: [String: Any] = [:]
      func differs(_ v: Any, _ s: String) -> Bool { R.luaType(v) != "string" || R.tostring(v) != s }
      if differs(k, key ?? "none") || differs(how, sends) {
        if R.tostring(k) == "none" || R.tostring(how) == "mods" {
          if let mods { fields["mods"] = mods }
        } else if R.tostring(how) == "fkey" || mods == nil {
          fields["key"] = k
        } else {
          fields["triggers"] = [["key": k], ["mods": mods!]]
        }
      }
      if !(R.luaType(sheet) == "boolean" && R.isTrueValue(sheet) == shippedSheet) { fields["sheet"] = sheet }
      if !fields.isEmpty {
        leaders[name] = fields
        changed = true
      }
    }
    if !changed { return keymap }
    out["leaders"] = leaders
    return out
  }

  public struct Result {
    /// What KeymapBuild.build answered.
    public var built: [String: Any]
    /// What readConfig read.
    public var config: KeymapReader.Config
    /// Every problem, the side's, the reader's and the build's, in that order.
    public var problems: [[String: Any]]
    /// Every routine line.
    public var notes: [String]
    /// Every proposal that does not hold its chord, docs/DESIGN-APP-KEYCONFLICTS.md. built's bound
    /// rows hold no proposal in a clash.
    public var conflicts: [KeyConflict] = []
  }

  /// The plugins switched off in a file rather than in Olm Settings, plugins.toml's false, asked at
  /// each build. Olm Settings' own list is plugins.off in the values.
  nonisolated(unsafe) public static var offInFiles: @Sendable () -> Set<String> = { [] }

  /// Every plugin switched off, whose keys are not laid out at all, so a key never points at a
  /// plugin that is not there.
  public static func switchedOff(_ values: [String: Any]) -> Set<String> {
    Set((values["plugins.off"] as? [Any] ?? []).compactMap { $0 as? String }).union(offInFiles())
  }

  /// The app's keymap over lib/config.lua's keymap, the settings store's values and a key table.
  public static func build(keymap: Any?, values: [String: Any], keycodes: KeymapReader.Keycodes,
                           defaults: [AppKeyDefaults.Binding] = AppKeyDefaults.all,
                           descriptors: [String: Any] = [:], contexts: [String: Any] = [:]) -> Result {
    let off = switchedOff(values)
    // An action the person set to none in Olm Settings, Delete on its recorder, keeps none of its
    // proposals either, since savedKeys only drops the chords the keymap file gives it. Olm.app's
    // alone, so KeymapBuild stays the port, docs/DESIGN-APP-KEYCONFLICTS.md.
    let none = Set((values["keys"] as? [String: Any] ?? [:]).compactMap { id, v in (v as? Bool) == false ? id : nil })
    let defaults = defaults.filter { !off.contains($0.owner) && !none.contains($0.owner + "." + $0.action) }
    let (side, sideProblems) = R.forSide(keymap, "app")
    let (saved, savedLines) = savedKeys(side, values)
    var opts = KeymapReader.Options()
    opts.leaders = shippedLeaders
    opts.sources = KeyAllocation.sources
    opts.allocate = KeyAllocation.allocate
    opts.roleWords = ["app", "window", listRole]
    opts.keycodes = keycodes
    opts.standalone = { KeyCodeTable.standalone($0) }
    let config = R.readConfig(savedLeaders(saved, values), opts)

    var roles: [String: Any] = ["app": "HYPER", "window": "META"]
    var listCatalog = "HYPER"
    for (role, name) in config.roles {
      if role == listRole { listCatalog = name } else { roles[role] = name }
    }
    var modifierSets: [String: [String]] = [:], compositeSets: [String: [String]] = [:]
    for leader in config.leaders {
      let held = !R.isNil(leader.key)
      if !held, let mods = leader.mods { modifierSets[leader.name] = mods }
      if held, let mods = leader.mods { compositeSets[leader.name] = mods }
    }

    // The app's plugins, each binding naming its role and each action a descriptor whose run is its
    // id. An open key is a tool's, the launcher's a host's.
    var effective: [String: Any] = [:], actions: [String: Any] = [:], shortcuts: [Any] = []
    let owners = defaults.map(\.owner).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    for owner in owners {
      var bindings: [Any] = [], descriptors: [String: Any] = [:]
      var description: String?
      for b in defaults where b.owner == owner {
        // A plain combination names no leader and carries its own modifiers, as a manifest row does.
        var row: [String: Any] = ["action": b.action, "key": b.key, "leader": b.role.isEmpty ? false : b.role]
        if !b.mods.isEmpty { row["mods"] = b.mods }
        bindings.append(row)
        if b.action == "open" {
          description = b.description
        } else {
          var d: [String: Any] = ["run": b.id, "description": b.description]
          if b.repeats { d["repeats"] = true }
          if b.afterRelease { d["afterRelease"] = true }
          if let when = b.when { d["when"] = when }
          descriptors[b.action] = d
        }
      }
      var eff: [String: Any] = ["bindings": bindings]
      if let description { eff["description"] = description }
      effective[owner] = eff
      actions[owner] = descriptors
      if owner != "launcher" && description != nil {
        shortcuts.append(["name": owner, "kind": "leader", "fn": owner + ".open"])
      }
    }
    // An action of a plugin the app does not have yet, which a keymap entry or an app key names, is
    // laid out too, so its chord displaces a default as it does in Hammerspoon. Only the app's own
    // rows are compared, and from 8.3d only they are bound.
    for entry in config.keys where !entry.free {
      // The app toggler's actions are this machine's apps, so an app key is laid out even where its
      // default, Finder's, is among the app's own, the Olm Keys page's build.
      guard let owner = entry.owner, let action = entry.action,
        !owners.contains(owner) || (owner == SheetModel.appsOwner && !defaults.contains { $0.owner == owner && $0.action == action })
      else { continue }
      if effective[owner] == nil { effective[owner] = ["bindings": [Any]()] }
      var answered = actions[owner] as? [String: Any] ?? [:]
      var d: [String: Any] = ["run": owner + "." + action]
      // Its words and gate where the caller knows them, the sheets' build from the recorded plan.
      if let known = (descriptors[owner] as? [String: Any])?[action] as? [String: Any] {
        for k in ["description", "when"] { if let v = known[k] { d[k] = v } }
      }
      answered[action] = d
      actions[owner] = answered
    }

    var inputs = KeymapBuild.Inputs()
    // Every list's keys where the caller hands the lists, the Olm Keys page's build, step 9.2c2.
    inputs.plan = ["effective": effective, "contexts": contexts, "identity": [String: Any](),
      "order": effective.keys.sorted(by: R.byteLess)]
    inputs.roles = roles
    inputs.keycodes = keycodes
    inputs.shortcuts = shortcuts
    inputs.actions = actions
    inputs.refusedActions = [String: Any]()
    inputs.hostRun = { $0 == "launcher" ? "launcher.open" : nil }
    inputs.standalone = { KeyCodeTable.standalone($0) }
    // A key the person wrote for a plugin switched off waits for it, said in one routine line.
    var offLines: [String] = []
    inputs.personKeys = config.keys.filter { entry in
      guard let owner = entry.owner, off.contains(owner) else { return true }
      offLines.append("the keymap entry for \(owner).\(entry.action ?? "") waits, since \(owner) is switched off")
      return false
    }.map(\.foundation)
    inputs.modifierLeaders = modifierSets
    inputs.compositeLeaders = compositeSets
    inputs.listLeader = listCatalog.lowercased()
    inputs.known = { _ in true }
    var built = (try? KeymapBuild.build(inputs)) ?? ["rows": [Any](), "bound": [Any](), "problems": [Any](), "notes": [Any]()]

    // The proposals alone, the same build with none of the person's keys, against which a displaced
    // one is found, and every clash taken out of what is bound.
    var bare = inputs
    bare.personKeys = [Any]()
    let proposals = ((try? KeymapBuild.build(bare))?["bound"] as? [Any]) ?? []
    let found = KeyConflicts.find(proposals: proposals, bound: built["bound"] as? [Any] ?? [], modifierLeaders: modifierSets)
    built["bound"] = found.bound

    var problems = sideProblems.map(\.foundation)
    problems += config.problems.map(\.foundation)
    problems += built["problems"] as? [[String: Any]] ?? []
    var notes = savedLines + config.notes + offLines
    notes += built["notes"] as? [String] ?? []
    for c in found.conflicts {
      notes.append(c.kind == .taken
        ? "\(c.id) proposes \(c.chord), which \(c.others.joined(separator: ", ")) holds, so it is unbound until the person moves it"
        : "\(c.id) and \(c.others.joined(separator: ", ")) both propose \(c.chord), so neither is bound until the person moves one")
    }
    var result = Result(built: built, config: config, problems: problems, notes: notes)
    result.conflicts = found.conflicts
    return result
  }

  /// Step 8.6d2. The keymap every leader's cheat sheet reads: the app's own defaults and the keys
  /// Hammerspoon still binds for it, AppKeyDefaults.listed, with the person's keymap laid over both,
  /// never bound. A plain combination is on no sheet, and the app toggler's rows are the app keys.
  public static func buildForSheets(keymap: Any?, values: [String: Any], keycodes: KeymapReader.Keycodes,
                                    descriptors: [String: Any] = CoreSurfaces.sheetPlan["descriptors"] as? [String: Any] ?? [:]) -> Result {
    build(keymap: keymap, values: values, keycodes: keycodes,
      defaults: AppKeyDefaults.all + AppKeyDefaults.listed.filter { !$0.role.isEmpty && $0.owner != "apptoggler" },
      descriptors: descriptors)
  }

  /// The keymap the app binds, step 8.3d: the leaders as the reader settled them, and the bound rows of
  /// its own plugins whose action runs answers true, each the row keymap.json shared for it, so the
  /// owner claims and resolves exactly what Hammerspoon bound for the same action. A row with no key
  /// code on this layout is left out, since no key presses it.

  /// Every bound row's chord by action id, the first where an action has several, leader, modifiers
  /// and key joined by +, hyper+C, the shape Olm Settings shows, step 9.2a. Until then it was read
  /// from the keymap Hammerspoon wrote to ~/.olm/run/keymap.json.
  public static func chords(_ made: Result) -> [String: String] {
    var out: [String: String] = [:]
    for case let row as [String: Any] in made.built["bound"] as? [Any] ?? [] {
      guard let owner = row["owner"] as? String, let key = row["key"] else { continue }
      let id = owner + "." + R.tostring(row["action"])
      guard out[id] == nil else { continue }
      var parts: [String] = []
      if let leader = row["leader"] as? String { parts.append(leader) }
      parts += (row["mods"] as? [Any] ?? []).map { R.tostring($0) }
      parts.append(R.tostring(key))
      out[id] = parts.joined(separator: "+")
    }
    return out
  }

  /// Every bound row's chord as parts by action id, the first where an action has several: the
  /// leader's name, nil for a plain combination, the key and the modifiers, what the launcher's
  /// catalog spells a row's chord from, step 9.2b2.
  public static func chordParts(_ made: Result) -> [String: (leader: String?, key: String, mods: [String])] {
    var out: [String: (leader: String?, key: String, mods: [String])] = [:]
    for case let row as [String: Any] in made.built["bound"] as? [Any] ?? [] {
      guard let owner = row["owner"] as? String, let key = row["key"] else { continue }
      let id = owner + "." + R.tostring(row["action"])
      guard out[id] == nil else { continue }
      out[id] = (row["leader"] as? String, R.tostring(key), (row["mods"] as? [Any] ?? []).map { R.tostring($0) })
    }
    return out
  }

  public static func keymap(_ made: Result, keycodes: KeymapReader.Keycodes, runs: (String) -> Bool) -> Keymap {
    // A held leader's function key from the app's own allocation, as Hammerspoon's share carries it,
    // so the held keys can be served with no share, step 9.2d1.
    var fkeys: [String: Int] = [:]
    for (name, entry) in made.config.allocation?["leaders"] as? [String: Any] ?? [:] {
      if let fkey = (entry as? [String: Any])?["fkey"] as? String, let code = keycodes.byName[fkey.lowercased()] {
        fkeys[name.lowercased()] = code
      }
    }
    let leaders = made.config.leaders.map { l -> KeyLeader in
      KeyLeader(name: l.name.lowercased(), held: !R.isNil(l.key), keyCode: R.isNil(l.key) ? nil : fkeys[l.name.lowercased()],
        mods: l.mods.map { Set($0.compactMap(Mod.init(rawValue:))) }, ranked: KeymapBuild.truthy(l.policy["ranked"]))
    }
    var rows: [KeyRow] = []
    for case let row as [String: Any] in made.built["bound"] as? [Any] ?? [] {
      guard let owner = row["owner"] as? String, AppKeyDefaults.binds(owner),
        KeymapBuild.truthy(row["run"]) else { continue }
      let id = owner + "." + R.tostring(row["action"])
      let key = R.tostring(row["key"])
      guard runs(id), let code = keycodes.byName[key.lowercased()] else { continue }
      let leader = row["leader"] as? String
      var mods: Set<Mod>? = R.isTrueValue(row["anyMods"]) ? nil
        : Set((row["mods"] as? [Any] ?? []).compactMap { Mod(rawValue: R.tostring($0)) })
      if leader == nil && mods == nil { mods = [] }
      rows.append(KeyRow(id: id, leader: leader, key: key, keyCode: code, mods: mods, gate: row["when"] as? String,
        priority: (row["priority"] as? NSNumber)?.doubleValue ?? 0, repeats: KeymapBuild.truthy(row["repeats"]),
        afterRelease: KeymapBuild.truthy(row["afterRelease"])))
    }
    return Keymap(leaders: leaders, rows: rows)
  }

  /// One bound row as lib/keyshare.lua shares it, spelled for comparing: id, leader, modifiers, key
  /// code, gate, repeat and release wait.
  static func spelled(id: String, leader: String?, mods: [String]?, keyCode: Int, gate: String?, repeats: Bool,
    afterRelease: Bool) -> String {
    let m = mods.map { $0.sorted().joined(separator: "+") } ?? "any"
    return [id, leader ?? "-", m, String(keyCode), gate ?? "-", repeats ? "repeats" : "-",
      afterRelease ? "afterRelease" : "-"].joined(separator: " ")
  }

  /// The app's bound rows of its own plugins, spelled.
  public static func ownRows(_ built: [String: Any], keycodes: KeymapReader.Keycodes) -> [String] {
    var out: [String] = []
    for case let row as [String: Any] in built["bound"] as? [Any] ?? [] {
      guard let owner = row["owner"] as? String, AppKeyDefaults.binds(owner),
        KeymapBuild.truthy(row["run"]) else { continue }
      let key = R.tostring(row["key"])
      guard let code = keycodes.byName[key.lowercased()] else { continue }
      let leader = row["leader"] as? String
      var mods: [String]? = R.isTrueValue(row["anyMods"]) ? nil : (row["mods"] as? [Any] ?? []).map { R.tostring($0) }
      if leader == nil && mods == nil { mods = [] }
      out.append(spelled(id: owner + "." + R.tostring(row["action"]), leader: leader, mods: mods, keyCode: code,
        gate: row["when"] as? String, repeats: KeymapBuild.truthy(row["repeats"]),
        afterRelease: KeymapBuild.truthy(row["afterRelease"])))
    }
    return out.sorted()
  }

  /// Hammerspoon's shared rows of the app's plugins, spelled.
  public static func sharedRows(_ share: Keymap) -> [String] {
    share.rows.compactMap { row -> String? in
      guard let owner = row.id.split(separator: ".").first, AppKeyDefaults.binds(String(owner)) else { return nil }
      return spelled(id: row.id, leader: row.leader, mods: row.mods.map { $0.map(\.rawValue) }, keyCode: row.keyCode,
        gate: row.gate, repeats: row.repeats, afterRelease: row.afterRelease)
    }.sorted()
  }

  /// Every row one side binds and the other does not, each once, the app's first.
  public static func differences(own: [String], shared: [String]) -> [(side: String, row: String)] {
    var left = own, right = shared
    for row in own { if let i = right.firstIndex(of: row) { right.remove(at: i); left.remove(at: left.firstIndex(of: row)!) } }
    return left.map { ("app", $0) } + right.map { ("hammerspoon", $0) }
  }
}

/// The comparison at every load, ~/.olm/log/shadow-keymap.jsonl a line per row one side binds and the
/// other does not, and shadow-keymap-count.json the loads compared, the rows each held and how many
/// differed, so an empty log is read beside the loads it covered. Every problem and note the app's
/// build had goes to the console, prefixed Olm keymap, as Hammerspoon's do.
public enum KeymapShadow {
  public struct Outcome: Sendable {
    public var compared: Int
    public var differences: Int
  }

  @discardableResult
  public static func compare(keymap: Any?, values: [String: Any], share: Keymap, keycodes: KeymapReader.Keycodes,
    log: URL?, say: (String) -> Void) -> Outcome {
    let made = AppKeymap.build(keymap: keymap, values: values, keycodes: keycodes)
    for p in made.problems { say("Olm keymap, the app's, " + KeymapReader.tostring(p["where"]) + " " + KeymapReader.tostring(p["why"])) }
    for n in made.notes { say("Olm keymap, the app's, " + n) }
    let own = AppKeymap.ownRows(made.built, keycodes: keycodes)
    let diff = AppKeymap.differences(own: own, shared: AppKeymap.sharedRows(share))
    let at = ISO8601DateFormatter().string(from: Date())
    if let log {
      try? FileManager.default.createDirectory(at: log, withIntermediateDirectories: true)
      let url = log.appendingPathComponent("shadow-keymap.jsonl")
      var text = ""
      for d in diff {
        let doc: [String: Any] = ["at": at, "only": d.side, "row": d.row]
        if let data = try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys]) {
          text += String(decoding: data, as: UTF8.self) + "\n"
        }
      }
      if !text.isEmpty {
        if let handle = try? FileHandle(forWritingTo: url) {
          handle.seekToEndOfFile()
          handle.write(Data(text.utf8))
          try? handle.close()
        } else {
          try? Data(text.utf8).write(to: url)
        }
      }
      let countURL = log.appendingPathComponent("shadow-keymap-count.json")
      var counts = (try? JSONSerialization.jsonObject(with: Data(contentsOf: countURL))) as? [String: Any] ?? [:]
      counts["loads"] = ((counts["loads"] as? Int) ?? 0) + 1
      counts["rows"] = ((counts["rows"] as? Int) ?? 0) + own.count
      counts["differences"] = ((counts["differences"] as? Int) ?? 0) + diff.count
      counts["updated"] = at
      if let data = try? JSONSerialization.data(withJSONObject: counts, options: [.sortedKeys]) {
        try? data.write(to: countURL, options: .atomic)
      }
    }
    say(diff.isEmpty
      ? "Olm keymap, the app's own keymap binds what Hammerspoon binds for its \(own.count) keys"
      : "Olm keymap, the app's own keymap differs from Hammerspoon's in \(diff.count) row(s), ~/.olm/log/shadow-keymap.jsonl")
    return Outcome(compared: own.count, differences: diff.count)
  }
}
