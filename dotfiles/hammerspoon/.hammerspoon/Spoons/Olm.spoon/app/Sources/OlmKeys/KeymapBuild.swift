// The keymap built by the app, step 8.3c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-KEYMAP.md. A
// port of lib/keymap.lua's build, slotOf, chordText and collisions, line for line, over Foundation
// values, so every row, every problem and every note is the Lua one word for word. olm-fixtures
// replays every build call the Lua tests and the keymap fixtures recorded, test/fixtures/keys/*.json,
// so the two cannot disagree. Pure: the plan, the roles, the descriptors, the shortcuts and the
// person's keys arrive as inputs, and a function a row runs is an opaque value carried through.
// Each source is read on its own, as Lua's pcall reads it, so an injected function that throws
// drops that source's rows with one problem and every other source still builds.

import Foundation

public enum KeymapBuild {
  public static let global = "global"

  typealias R = KeymapReader

  /// Lua's truth, everything but nil and false.
  static func truthy(_ v: Any?) -> Bool {
    let t = R.luaType(v)
    return t != "nil" && !(t == "boolean" && R.isFalse(v))
  }

  /// `a or b` as Lua reads it.
  static func or(_ a: Any?, _ b: @autoclosure () -> Any?) -> Any? { truthy(a) ? a : b() }

  static func f(_ t: Any?, _ k: String) -> Any? { R.field(t, k) }

  /// A modifier list as obj.mods takes it, nil for a catch all.
  static func modsArg(_ v: Any?) -> [Any]? {
    if R.isNil(v) { return nil }
    return v as? [Any] ?? []
  }

  // MARK: Rows

  /// One row, its fields as the Lua table holds them, and its place in binding order beside it.
  final class Row {
    var f: [String: Any]
    var order: Double = .infinity
    var index = 0
    init(_ f: [String: Any]) { self.f = f }
    var layer: String { f["layer"] as? String ?? KeymapBuild.global }
    var leader: String? { f["leader"] as? String }
    var key: String { R.tostring(f["key"]) }
    var mods: [String] { (f["mods"] as? [Any] ?? []).map { R.tostring($0) } }
    var anyMods: Bool { R.isTrueValue(f["anyMods"]) }
    var owner: Any? { f["owner"] }
    var action: Any? { f["action"] }
    var entry: Any? { f["entry"] }
    var source: String? { f["source"] as? String }
    var origin: String? { f["origin"] as? String }
  }

  static let macOrder = ["ctrl": 1, "alt": 2, "shift": 3, "cmd": 4]

  /// obj.shownMods, the modifiers in the order a Mac spells them, nil for a catch all.
  static func shownMods(_ mods: [String], _ anyMods: Bool) -> [String]? {
    if anyMods { return nil }
    return mods.sorted { a, b in
      let ra = macOrder[a] ?? 9, rb = macOrder[b] ?? 9
      return ra != rb ? ra < rb : R.byteLess(a, b)
    }
  }

  static func rowModsText(_ row: Row) -> String {
    if row.anyMods { return "any" }
    return row.mods.isEmpty ? "none" : row.mods.joined(separator: "+")
  }

  static func slotOf(_ row: Row, _ modifierLeaders: [String: [String]]) -> String {
    if let leader = row.leader, let base = modifierLeaders[leader] {
      let list = R.mods(base + row.mods).list
      return [row.layer, "", row.key, list.joined(separator: "+")].joined(separator: "\0")
    }
    return [row.layer, row.leader ?? "", row.key, rowModsText(row)].joined(separator: "\0")
  }

  /// obj.chordText, the chord the way a person reads it.
  static func chordText(_ row: Row) -> String {
    var parts: [String] = []
    if let l = row.leader { parts.append(l) }
    parts += row.mods
    parts.append(row.key)
    var text = parts.joined(separator: "+")
    if row.anyMods { text += " with any modifiers" }
    return text
  }

  // MARK: Inputs

  /// What an injected function throws, its message the one a problem line names.
  public struct Raised: Error, CustomStringConvertible {
    public var message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
  }

  public struct Inputs {
    public var plan: Any?
    public var roles: Any?
    public var keycodes: KeymapReader.Keycodes?
    public var shortcuts: Any?
    public var actions: Any?
    public var refusedActions: Any?
    public var hostRun: ((String) throws -> Any?)?
    public var cycleRun: ((String, Int?) throws -> Any?)?
    public var standalone: ((Any?) throws -> Bool)?
    public var personKeys: Any?
    public var modifierLeaders: [String: [String]] = [:]
    public var compositeLeaders: [String: [String]] = [:]
    public var listLeader: String?
    public var known: ((String) throws -> Bool)?
    public init() {}
  }

  /// A name to a set of modifiers, the shape modifierLeaders and compositeLeaders take.
  public static func leaderSets(_ v: Any?) -> [String: [String]] {
    var out: [String: [String]] = [:]
    for k in R.keys(v) {
      if let name = k as? String, let list = R.field(v, name) as? [Any] { out[name] = list.map { R.tostring($0) } }
    }
    return out
  }

  // MARK: build

  /// obj.build(inputs), answering rows, bound, problems, notes and roles as the Lua table does.
  public static func build(_ inputs: Inputs) throws -> [String: Any] {
    let plan = inputs.plan
    let roles = inputs.roles
    let keycodes = inputs.keycodes
    let identityOf = f(plan, "identity")
    var rows: [Row] = []

    var position: [String: Int] = [:]
    for (i, d) in (f(plan, "order") as? [Any] ?? []).enumerated() { position[R.tostring(d)] = i + 1 }
    func orderOf(_ phase: Int, _ major: Int?, _ minor: Int? = nil) -> Double {
      Double(phase * 1_000_000 + (major ?? 0) * 1000 + (minor ?? 0))
    }
    let actions = inputs.actions
    let refusedActions = inputs.refusedActions

    func leaderOf(_ role: String?) -> String {
      let name = or(f(roles, role ?? "app"), f(roles, "app"))
      return R.tostring(name).lowercased()
    }
    let roleWords = R.sortedKeys(roles).map { R.tostring($0) }
    func roleOfLeader(_ name: String?) -> String? {
      for role in roleWords where leaderOf(role) == name { return role }
      return nil
    }
    let modifierLeaders = inputs.modifierLeaders
    let listLeader = inputs.listLeader ?? leaderOf("app")

    /// add(spec), the spec's fields as Lua names them, an absent one nil.
    func add(_ spec: [String: Any?]) {
      func s(_ k: String) -> Any? { spec[k] ?? nil }
      let layer = (s("layer") as? String) ?? global
      var (mods, anyMods) = R.mods(modsArg(s("mods")))
      if anyMods && R.isNil(s("leader")) && layer == global { anyMods = false }
      var row: [String: Any] = [
        "layer": layer,
        "key": R.keyName(s("key"), keycodes),
        "mods": mods,
        "anyMods": anyMods,
        "origin": or(s("origin"), "default")!,
      ]
      if let shown = shownMods(mods, anyMods) { row["shownMods"] = shown }
      for k in ["leader", "role", "owner", "action", "source", "when", "priority", "description", "group", "app",
        "repeats", "afterRelease", "run", "refused", "quiet", "entry", "field"] {
        if let v = s(k), !R.isNil(v) { row[k] = v }
      }
      let r = Row(row)
      rows.append(r)
      r.order = (s("order") as? Double) ?? .infinity
      r.index = rows.count
    }

    var registered = Set<String>(), kindOf: [String: Any] = [:], shortcutOf: [String: Any] = [:], shortcutAt: [String: Int] = [:]
    for (i, entry) in (inputs.shortcuts as? [Any] ?? []).enumerated() {
      if R.luaType(entry) == "table", let name = f(entry, "name"), truthy(name) {
        let n = R.tostring(name)
        registered.insert(n)
        kindOf[n] = f(entry, "kind")
        shortcutOf[n] = entry
        shortcutAt[n] = i + 1
      }
    }

    var sourceProblems: [[String: Any]] = []
    func source(_ name: String, _ read: () throws -> Void) {
      let mark = rows.count
      do { try read() } catch {
        rows.removeSubrange(mark...)
        sourceProblems.append(["where": "the " + name + " source",
          "why": "reading it raised, " + String(describing: error) + ", so its keys are left out and every other source still binds"])
      }
    }

    func placeOfRow(_ b: Any?, _ eff: Any?) throws -> (place: (leader: String?, role: String?)?, why: String?) {
      let bl = f(b, "leader")
      if R.isFalse(bl) {
        let bare = try inputs.standalone?(f(b, "key")) == true
        let m = f(b, "mods")
        if (R.luaType(m) != "table" || R.len(m) == 0) && !bare {
          return (nil, "states leader false and no mods, and a key with neither a leader nor a modifier would be taken from every app")
        }
        return ((nil, nil), nil)
      }
      if !R.isNil(bl) && R.luaType(bl) != "string" {
        return (nil, "names a leader that is a " + R.luaType(bl) + ", where a row takes a role word or false")
      }
      let role = or(or(bl, f(eff, "leader")), "app")
      guard let roleWord = role as? String, truthy(f(roles, roleWord)) else {
        return (nil, "names the leader role '" + R.tostring(role) + "', which no leader answers")
      }
      return ((leaderOf(roleWord), roleWord), nil)
    }
    var rowProblems: [[String: Any]] = []
    func badRow(_ owner: String, _ b: Any?, _ why: String) {
      rowProblems.append(["where": owner + " " + R.tostring(f(b, "action")),
        "why": "the bindings row " + why + ", so it is not bound"])
    }

    func isOpenRow(_ directory: String, _ b: Any?) -> Bool {
      let a = f(b, "action") as? String
      return (a == "open" || a == "cycle") && !truthy(f(f(actions, directory), a!))
    }

    func cycleOf(_ owner: String, _ key: Any?) throws -> (run: Any?, why: String?) {
      let run = try inputs.cycleRun?(owner, R.codeOf(key, keycodes))
      if !truthy(run) { return (nil, "names cycle, which needs a presentation the stage can show, and this plugin declares none") }
      return (run, nil)
    }

    let effective = f(plan, "effective")
    let directories = R.sortedKeys(effective).map { R.tostring($0) }
    func ownerOf(_ directory: String) -> String { R.tostring(or(f(identityOf, directory), directory)) }

    source("open keys") {
    for (hostIndex0, directory) in directories.enumerated() {
      let hostIndex = hostIndex0 + 1
      let eff = f(effective, directory)
      let owner = ownerOf(directory)
      for b in f(eff, "bindings") as? [Any] ?? [] where isOpenRow(directory, b) {
        let (place, why) = try placeOfRow(b, eff)
        let entry = shortcutOf[owner]
        let description = or(f(b, "description"), f(eff, "description"))
        guard let place else { badRow(owner, b, why!); continue }
        if f(b, "action") as? String == "cycle" {
          let (run, cycleWhy) = try cycleOf(owner, f(b, "key"))
          if let cycleWhy { badRow(owner, b, cycleWhy); continue }
          add(["leader": place.leader, "role": place.role, "key": f(b, "key"), "mods": f(b, "mods"), "owner": owner,
            "action": "cycle", "source": "cycle", "description": description, "origin": "default",
            "run": run, "order": orderOf(2, shortcutAt[owner], 1)])
        } else if let entry {
          let isGlobal = (kindOf[owner] as? String) == "global"
          add(["leader": isGlobal ? nil : place.leader, "role": isGlobal ? nil : place.role,
            "key": f(b, "key"), "mods": f(b, "mods"), "owner": owner,
            "action": "open", "source": "tool", "description": description, "origin": "default",
            "run": f(entry, "fn"), "order": orderOf(2, shortcutAt[owner])])
        } else {
          let run = try inputs.hostRun?(directory)
          add(["leader": place.leader, "role": place.role, "key": f(b, "key"), "mods": f(b, "mods"), "owner": owner,
            "action": "open", "source": "host", "description": description, "origin": "default",
            "run": truthy(run) ? run : nil, "quiet": !truthy(run), "order": orderOf(3, hostIndex)])
        }
      }
    }
    }

    source("bindings") {
    for directory in directories {
      let eff = f(effective, directory)
      let owner = ownerOf(directory)
      let answered = f(actions, directory)
      let refusedHere = f(refusedActions, directory)
      for (i, b) in (f(eff, "bindings") as? [Any] ?? []).enumerated() where !isOpenRow(directory, b) {
        let (place, why) = try placeOfRow(b, eff)
        guard let place else { badRow(owner, b, why!); continue }
        let action = f(b, "action")
        let descriptor = (action as? String).flatMap { f(answered, $0) }
        let hasD = truthy(descriptor)
        var repeats = f(b, "repeats")
        if R.isNil(repeats) && hasD { repeats = f(descriptor, "repeats") }
        let refused = R.isTrueValue(refusedHere)
          || (R.luaType(refusedHere) == "table" && (action as? String).map { R.isTrueValue(f(refusedHere, $0)) } == true)
        add(["leader": place.leader, "role": place.role, "key": f(b, "key"), "mods": f(b, "mods"), "owner": owner,
          "action": action, "source": "bindings",
          "when": or(f(b, "when"), hasD ? f(descriptor, "when") : nil),
          "priority": f(b, "priority"),
          "description": or(f(b, "description"), hasD ? f(descriptor, "description") : nil),
          "group": hasD ? or(f(descriptor, "group"), nil) : nil,
          "app": hasD ? or(f(descriptor, "app"), nil) : nil,
          "origin": "default", "repeats": repeats,
          "run": hasD ? or(f(descriptor, "run"), nil) : nil,
          "afterRelease": hasD ? or(f(descriptor, "afterRelease"), nil) : nil,
          "refused": refused,
          "order": orderOf(1, position[directory], i + 1)])
      }
    }
    }

    source("list keys") {
    let contexts = f(plan, "contexts")
    for nameAny in R.sortedKeys(contexts) {
      let name = R.tostring(nameAny)
      let block = f(contexts, name)
      for b in f(block, "bindings") as? [Any] ?? [] where !R.isFalse(f(b, "chord")) {
        let bl = f(b, "leader")
        let field = R.isFalse(bl) || ((bl as? String).map { modifierLeaders[$0] != nil } ?? false)
        let leader: String? = R.isFalse(bl) ? nil : ((bl as? String) ?? listLeader)
        let mods: Any? = (field && R.isFalse(bl)) ? or(f(b, "mods"), [Any]()) : f(b, "mods")
        add(["layer": name, "leader": leader, "role": field ? nil : roleOfLeader(leader), "key": f(b, "key"),
          "mods": mods, "owner": name, "field": field ? true : nil,
          "action": f(b, "action"), "source": "context", "when": f(block, "when"), "priority": f(block, "priority"),
          "description": f(b, "description"), "origin": truthy(f(b, "entry")) ? "user" : "default", "entry": f(b, "entry")])
      }
    }
    }

    // The person's keymap.
    var notes: [String] = []
    func idOf(_ row: Row) -> String { R.tostring(row.owner) + "." + R.tostring(row.action) }
    var touchedOpen = Set<String>()
    func drop(_ test: (Row) -> Bool) -> [Row] {
      var kept: [Row] = [], dropped: [Row] = []
      for row in rows {
        if test(row) {
          dropped.append(row)
          if row.source == "tool" { touchedOpen.insert(R.tostring(row.owner)) }
        } else {
          kept.append(row)
        }
      }
      rows = kept
      return dropped
    }

    // Every global row the manifests declared, before the person's keys are laid over them, each
    // plugin's shortcuts with the key it suggests, lib/keymap.lua's declared.
    var declared: [[String: Any]] = []
    for row in rows where row.layer == KeymapBuild.global && truthy(row.owner) && truthy(row.action) {
      let parts = (row.leader.map { [$0] } ?? []) + row.mods + [row.key]
      var d: [String: Any] = ["owner": row.owner as Any, "action": row.action as Any, "chord": parts.joined(separator: "+")]
      if let description = row.f["description"] { d["description"] = description }
      declared.append(d)
    }

    let person = inputs.personKeys as? [Any] ?? []
    if !person.isEmpty {
      var dirOf: [String: String] = [:], hostIndexOf: [String: Int] = [:]
      for (i, directory) in directories.enumerated() {
        dirOf[ownerOf(directory)] = directory
        hostIndexOf[directory] = i + 1
      }
      var template: [String: Row] = [:]
      for row in rows where row.layer == global {
        let id = idOf(row)
        if let held = template[id], !(row.order < held.order) { continue }
        template[id] = row
      }

      func resolveTarget(_ entry: Any?) throws -> (target: [String: Any?]?, why: String?, note: String?) {
        let owner = R.tostring(f(entry, "owner")), action = R.tostring(f(entry, "action"))
        guard let directory = dirOf[owner] else {
          if try inputs.known?(owner) == true {
            return (nil, nil, "the keymap entry '" + R.tostring(f(entry, "text")) + "' names " + owner
              + ", which is not running this load, so it binds nothing")
          }
          return (nil, "names '" + owner + "', which is no plugin or host in this load", nil)
        }
        if let held = template[owner + "." + action] {
          var copy: [String: Any?] = held.f.mapValues { $0 }
          copy["order"] = held.order
          return (copy, nil, nil)
        }
        let eff = f(effective, directory)
        let descriptor = f(f(actions, directory), action)
        let refusedHere = f(refusedActions, directory)
        let tail = orderOf(1, position[directory], 900)
        if truthy(descriptor) {
          return (["source": "bindings", "run": f(descriptor, "run"), "when": f(descriptor, "when"),
            "description": f(descriptor, "description"), "group": f(descriptor, "group"), "app": f(descriptor, "app"),
            "repeats": f(descriptor, "repeats"), "afterRelease": f(descriptor, "afterRelease"), "order": tail], nil, nil)
        }
        if R.isTrueValue(refusedHere) || (R.luaType(refusedHere) == "table" && truthy(f(refusedHere, action))) {
          return (["source": "bindings", "refused": true, "order": tail], nil, nil)
        }
        if action == "cycle" {
          let (run, why) = try cycleOf(owner, f(entry, "key"))
          if let why { return (nil, why, nil) }
          return (["source": "cycle", "run": run, "description": f(eff, "description"),
            "order": orderOf(2, shortcutAt[owner], 1)], nil, nil)
        }
        if action == "open" {
          if let shortcut = shortcutOf[owner] {
            return (["source": "tool", "run": f(shortcut, "fn"), "description": f(eff, "description"),
              "order": orderOf(2, shortcutAt[owner])], nil, nil)
          }
          let run = try inputs.hostRun?(directory)
          if truthy(run) {
            return (["source": "host", "run": run, "description": f(eff, "description"),
              "order": orderOf(3, hostIndexOf[directory])], nil, nil)
          }
        }
        return (nil, "names the action '" + action + "', which '" + owner + "' does not answer", nil)
      }

      var wanted: [(entry: Any, target: [String: Any?])] = [], frees: [Any] = [], named = Set<String>()
      for entry in person {
        if truthy(f(entry, "free")) {
          frees.append(entry)
        } else {
          let (target, why, note) = try resolveTarget(entry)
          if let note {
            notes.append(note)
          } else if let target {
            wanted.append((entry, target))
            named.insert(R.tostring(f(entry, "owner")) + "." + R.tostring(f(entry, "action")))
          } else {
            rowProblems.append(["where": "keymap.toml keys " + R.tostring(f(entry, "text")),
              "why": "the entry " + why! + ", so the entry is ignored"])
          }
        }
      }

      _ = drop { $0.layer == global && named.contains(idOf($0)) }
      for (e, t) in wanted {
        func tv(_ k: String) -> Any? { t[k] ?? nil }
        let el = f(e, "leader") as? String
        add(["leader": el, "role": el.flatMap { roleOfLeader($0) },
          "key": f(e, "key"), "mods": f(e, "mods"), "owner": f(e, "owner"), "action": f(e, "action"), "source": tv("source"),
          "when": tv("when"), "priority": tv("priority"), "description": tv("description"), "group": tv("group"),
          "app": tv("app"), "origin": "user", "repeats": tv("repeats"), "afterRelease": tv("afterRelease"), "run": tv("run"),
          "refused": tv("refused"), "quiet": tv("quiet"), "order": tv("order"), "entry": f(e, "text")])
      }

      for e in frees {
        let (mods, anyMods) = R.mods(modsArg(f(e, "mods")))
        var probe: [String: Any] = ["layer": global, "key": f(e, "key") ?? "", "mods": mods, "anyMods": anyMods]
        if let l = f(e, "leader") as? String { probe["leader"] = l }
        let slot = slotOf(Row(probe), modifierLeaders)
        let text = R.tostring(f(e, "text"))
        if let taken = rows.first(where: { truthy($0.entry) && slotOf($0, modifierLeaders) == slot }) {
          rowProblems.append(["where": "keymap.toml keys " + text,
            "why": "the entry frees a chord the entry '" + R.tostring(taken.entry) + "' takes, two of the person's own chords on one slot, so the chord stays bound to " + idOf(taken)])
        } else {
          let dropped = drop { $0.layer == global && slotOf($0, modifierLeaders) == slot }
          if dropped.isEmpty { notes.append("the keymap entry '" + text + "' frees a chord no row holds") }
          for row in dropped {
            notes.append("the keymap entry '" + text + "' frees the chord, so " + idOf(row) + " is not bound there")
          }
        }
      }
    }

    var userSlot: [String: Row] = [:]
    for row in rows where row.layer == global && row.origin == "user" {
      let slot = slotOf(row, modifierLeaders)
      if userSlot[slot] == nil { userSlot[slot] = row }
    }
    for row in drop({ $0.layer == global && $0.origin != "user" && userSlot[slotOf($0, modifierLeaders)] != nil }) {
      let winner = userSlot[slotOf(row, modifierLeaders)]!
      notes.append("the keymap entry '" + R.tostring(winner.entry) + "' takes " + chordText(row) + ", so the default "
        + idOf(row) + " is not bound there")
    }

    var usedLeader = Set<String>()
    for row in rows { if let l = row.leader { usedLeader.insert(l) } }
    for name in modifierLeaders.keys.sorted(by: R.byteLess) where !usedLeader.contains(name) {
      notes.append("the leader " + name + " is named in keymap.toml and no chord uses it")
    }

    var hasOpen = Set<String>()
    for row in rows where row.source == "tool" { hasOpen.insert(R.tostring(row.owner)) }
    for entry in inputs.shortcuts as? [Any] ?? [] {
      guard R.luaType(entry) == "table", f(entry, "kind") as? String == "leader" else { continue }
      let name = R.tostring(f(entry, "name"))
      if !hasOpen.contains(name) && !touchedOpen.contains(name) {
        rowProblems.append(["where": name + " open",
          "why": "the registered tool has a leader shortcut and no bindings row whose action is open, so it has no key"])
      }
    }

    let bound = rows.filter { $0.layer == global }.enumerated().sorted { a, b in
      if a.element.order != b.element.order { return a.element.order < b.element.order }
      if a.element.index != b.element.index { return a.element.index < b.element.index }
      return a.offset < b.offset
    }.map(\.element)

    func sortKey(_ r: Row) -> String {
      [r.layer, r.leader ?? "", r.key, rowModsText(r), R.tostring(or(r.action, "")), R.tostring(or(r.owner, ""))]
        .joined(separator: "\0")
    }
    let sorted = rows.enumerated().sorted { a, b in
      let ka = sortKey(a.element), kb = sortKey(b.element)
      return ka != kb ? R.byteLess(ka, kb) : a.offset < b.offset
    }.map(\.element)

    var problems = collisions(sorted, modifierLeaders, inputs.compositeLeaders)
    problems += rowProblems
    problems += sourceProblems
    return ["rows": sorted.map(\.f), "bound": bound.map(\.f), "problems": problems, "notes": notes,
      "roles": roles ?? [String: Any](), "declared": declared]
  }

  // MARK: collisions

  static func collisions(_ rows: [Row], _ modifierLeaders: [String: [String]], _ compositeLeaders: [String: [String]])
    -> [[String: Any]] {
    var first: [String: Row] = [:], order: [String] = [], extra: [String: [Row]] = [:]
    for row in rows {
      let id = slotOf(row, modifierLeaders)
      if first[id] == nil {
        first[id] = row
        order.append(id)
      } else {
        extra[id, default: []].append(row)
      }
    }
    func named(_ row: Row) -> String {
      var text = "'" + R.tostring(row.owner) + "' action '" + R.tostring(row.action) + "'"
      if truthy(row.entry) { text += " from the keymap entry '" + R.tostring(row.entry) + "'" }
      return text
    }
    var problems: [[String: Any]] = []
    for id in order {
      let a = first[id]!
      for b in extra[id] ?? [] {
        var whereText = chordText(b) + " in " + b.layer
        if truthy(b.entry) {
          whereText = "keymap.toml " + (b.layer == global ? "keys " : "lists ") + R.tostring(b.entry)
        }
        problems.append(["where": whereText,
          "why": named(a) + " and " + named(b) + " both bind " + chordText(b) + " in the " + b.layer
            + " layer, so one of them can never be reached by it"])
      }
    }

    struct Claim { var row: Row; var composite: Bool; var spelled: String }
    var physical: [String: [Claim]] = [:], physicalOrder: [String] = []
    func claimPhysical(_ row: Row, _ mods: [String], _ composite: Bool) {
      let spelled = mods.joined(separator: "+")
      let slot = [global, row.key, spelled].joined(separator: "\0")
      if physical[slot] == nil {
        physical[slot] = []
        physicalOrder.append(slot)
      }
      physical[slot]!.append(Claim(row: row, composite: composite, spelled: (spelled.isEmpty ? "" : spelled + "+") + row.key))
    }
    for row in rows where row.layer == global {
      if let l = row.leader, let base = compositeLeaders[l] {
        let held = Set(base)
        if !row.mods.contains(where: held.contains) {
          claimPhysical(row, R.mods(base + row.mods).list, true)
        }
      } else if row.leader == nil || modifierLeaders[row.leader!] != nil {
        var mods = row.mods
        if let l = row.leader { mods = R.mods(modifierLeaders[l]! + mods).list }
        claimPhysical(row, mods, false)
      }
    }
    for slot in physicalOrder {
      let claims = physical[slot]!
      for i in 0..<claims.count {
        for j in (i + 1)..<max(i + 1, claims.count) {
          let a = claims[i], b = claims[j]
          if (a.composite || b.composite) && a.row.leader != b.row.leader {
            var whereText = chordText(b.row) + " in " + global
            if truthy(b.row.entry) { whereText = "keymap.toml keys " + R.tostring(b.row.entry) }
            problems.append(["where": whereText,
              "why": named(a.row) + " on " + chordText(a.row) + " and " + named(b.row) + " on " + chordText(b.row)
                + " both claim " + b.spelled + " once a leader's modifiers are counted, so on a "
                + "machine sending that leader as modifiers one of them can never be reached by it"])
          }
        }
      }
    }
    return problems
  }

  // MARK: Beside the build

  /// obj.leadersInUse(built), every leader some row binds on, a global row counting when the binder
  /// will bind it, a function to run and neither refused nor quiet, a list key always but a field key.
  public static func leadersInUse(_ built: Any?) -> [String] {
    var seen = Set<String>(), out: [String] = []
    for row in f(built, "rows") as? [Any] ?? [] {
      var live = !truthy(f(row, "field"))
      if f(row, "layer") as? String == global {
        live = !R.isNil(f(row, "run")) && R.luaType(f(row, "run")) != "boolean"
          && !truthy(f(row, "refused")) && !truthy(f(row, "quiet"))
      }
      if live, let l = f(row, "leader") as? String, !seen.contains(l) {
        seen.insert(l)
        out.append(l)
      }
    }
    return out.sorted(by: R.byteLess)
  }

  /// obj.retiredPluginFields, the key fields plugins.toml no longer reads.
  public static let retiredPluginFields = ["key", "mods", "leader", "bindings", "surface", "aliases"]

  /// obj.refusePluginKeys(entries), every retired field taken out of the person's plugins.toml
  /// entries, one problem per field naming keymap.toml.
  public static func refusePluginKeys(_ entries: Any?) -> (Any, [[String: Any]]) {
    var out: [String: Any] = [:], problems: [[String: Any]] = []
    let retired = Set(retiredPluginFields)
    for identity in R.sortedKeys(entries) {
      let name = R.tostring(identity)
      let entry = R.field(entries, identity)
      guard let table = entry as? [String: Any] else { out[name] = entry; continue }
      let copy = table.filter { !retired.contains($0.key) }
      if copy.count == table.count { out[name] = table; continue }
      for field in retiredPluginFields where table[field] != nil {
        problems.append(["where": "plugins.toml " + name + " " + field,
          "why": "is retired, every key, list key and alias a person sets is written in keymap.toml, so the field is ignored"])
      }
      if !copy.isEmpty { out[name] = copy }
    }
    return (out, problems)
  }
}
