// The keys live while a list is open, step 8.6a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md.
// lib/keymap.lua's applyLists, the person's lists section laid over every list's built bindings, and
// lib/nav.lua's fieldKeys, the keys each list's own field answers, ported line for line over the same
// tables the Lua reads, held to the applyLists and fieldKeys cases recorded in every
// test/fixtures/keys/keymap-fixture*.json.

import Foundation

public enum ListKeys {
  public typealias Binding = [String: Any]

  public struct Options {
    /// The leader the list role lands on, every default binding placed on it.
    public var listLeader: String?
    /// The held leaders a list chord may open with, the list role's leader alone when nil.
    public var heldLeaders: Set<String>?
    /// A leader the person named to its set of modifiers.
    public var modifierLeaders: [String: [String]] = [:]
    /// What the list's own field already does with a key and its sorted modifiers, nil for nothing.
    /// Absent, every chord opening with no held leader is refused.
    public var fieldUses: ((String, [String]) -> String?)?
    public var keycodes: KeymapReader.Keycodes?
    /// Whether a list name belongs to a plugin that exists and is not loaded this time.
    public var known: ((String) -> Bool)?
    public init() {}
  }

  static func truthy(_ v: Any?) -> Bool { !KeymapReader.isNil(v) && !KeymapReader.isFalse(v) }
  static func str(_ v: Any?) -> String { KeymapReader.tostring(v) }
  static func sorted(_ keys: some Sequence<String>) -> [String] { keys.sorted(by: KeymapReader.byteLess) }

  /// Whether a key types a character with no modifier or Shift alone.
  public static func typesCharacter(_ key: Any?) -> Bool {
    guard let key = key as? String else { return false }
    if key.utf8.count == 1 || key == "space" { return true }
    return key.hasPrefix("pad") && key != "padenter" && key != "padclear"
  }

  /// Whether a binding or entry belongs to the open list's own field rather than a held leader.
  static func isFieldLeader(_ leader: Any?, _ held: Set<String>) -> Bool {
    guard let name = leader as? String else { return true }
    return !held.contains(name)
  }

  /// The modifiers a list key the field answers is pressed with, a named leader's set joined.
  public static func fieldMods(_ leader: Any?, _ mods: Any?, _ modifierLeaders: [String: [String]]) -> [String] {
    var union: [Any] = []
    if let name = leader as? String { union += (modifierLeaders[name] ?? []) as [Any] }
    union += (mods as? [Any]) ?? []
    return KeymapReader.mods(union).list
  }

  /// The slot one list key claims inside its list.
  static func listSlot(_ leader: Any?, _ key: Any?, _ mods: Any?, _ keycodes: KeymapReader.Keycodes?) -> String {
    let text: String
    if mods == nil || mods is NSNull {
      text = "any"
    } else {
      let list = KeymapReader.mods(mods as? [Any] ?? []).list
      text = list.isEmpty ? "none" : list.joined(separator: "+")
    }
    let lead = (leader as? String) ?? ""
    return lead + "\0" + KeymapReader.keyName(key, keycodes) + "\0" + text
  }

  static func answers(_ b: Binding, _ name: Any?) -> Bool {
    guard let name = name as? String else { return false }
    return b["action"] as? String == name || (b["shared"] as? String) == name
  }

  struct Held {
    let entry: [String: Any]
    let slot: String
    let section: String
    let whereText: String
    var clash: [Int] = []
    var free: Bool { truthy(entry["free"]) }
    var text: String { str(entry["text"]) }
  }

  static func reaches(_ held: Held, _ b: Binding) -> Bool {
    !(held.section == "all" && !truthy(b["layerKey"]))
  }

  /// lib/keymap.lua's applyLists. contexts is changed in place, every list's bindings the one answer.
  public static func applyLists(_ contexts: inout [String: Any], _ lists: Any?, _ opts: Options)
    -> (problems: [[String: Any]], notes: [String]) {
    var problems: [[String: Any]] = []
    var notes: [String] = []
    func problem(_ whereText: String, _ why: String) {
      problems.append(["where": "keymap.toml lists " + whereText, "why": why])
    }
    let heldLeaders = opts.heldLeaders ?? Set(opts.listLeader.map { [$0] } ?? [])
    let keycodes = opts.keycodes

    // Every default binding rides the list role.
    for name in contexts.keys {
      guard var block = contexts[name] as? [String: Any] else { continue }
      var bindings = block["bindings"] as? [Binding] ?? []
      for i in bindings.indices where !(KeymapReader.isFalse(bindings[i]["chord"])) && KeymapReader.isNil(bindings[i]["leader"]) {
        if let l = opts.listLeader { bindings[i]["leader"] = l }
      }
      block["bindings"] = bindings
      contexts[name] = block
    }

    // Each section's readable entries.
    let given = lists as? [String: Any] ?? [:]
    var sections: [String: [Held]] = [:]
    for name in sorted(given.keys) {
      var valid: [Held] = []
      var bySlot: [String: Int] = [:]
      for case let e as [String: Any] in given[name] as? [Any] ?? [] {
        let whereText = name + " " + str(e["text"])
        let field = isFieldLeader(e["leader"], heldLeaders)
        let fm = field ? fieldMods(e["leader"], e["mods"], opts.modifierLeaders) : []
        var refusal: String?
        if field {
          let onlyShift = fm.isEmpty || (fm.count == 1 && fm[0] == "shift")
          let hasFn = fm.contains("fn")
          if opts.fieldUses == nil {
            let names = sorted(heldLeaders)
            refusal = "opens with " + ((e["leader"] as? String) ?? "no leader") + ", and a list key opens with a held leader, "
              + (names.isEmpty ? "of which this load has none" : names.joined(separator: ", ")) + ", so the entry is ignored"
          } else if hasFn {
            refusal = "names fn, which the list's field does not compare, so the chord would act on the "
              + "key without it, and the entry is ignored"
          } else if onlyShift && typesCharacter(e["key"]) {
            refusal = "names a key that types a character into the list's field, so the entry is ignored, a key "
              + "the field answers needs a modifier other than shift"
          } else if let use = opts.fieldUses?(e["key"] as? String ?? "", fm) {
            refusal = "names a chord the list's field already reads, " + use + ", so the entry is ignored"
          }
        }
        if let refusal {
          problem(whereText, refusal)
          continue
        }
        if field && typesCharacter(e["key"]) && !fm.contains("ctrl") && !fm.contains("cmd") {
          notes.append("the keymap entry 'lists " + whereText + "' takes a chord that types a character "
            + "into the field, Option on a printable key, so in that list the chord acts and the character is not typed")
        }
        let slot = field ? listSlot("", e["key"], fm, keycodes) : listSlot(e["leader"], e["key"], e["mods"], keycodes)
        let held = Held(entry: e, slot: slot, section: name, whereText: whereText)
        if let at = bySlot[slot] {
          valid[at].clash.append(valid.count)
          valid.append(Held(entry: e, slot: slot, section: name, whereText: "\u{0}clash"))
        } else {
          bySlot[slot] = valid.count
          valid.append(held)
        }
      }
      var kept: [Held] = []
      for held in valid where held.whereText != "\u{0}clash" {
        if !held.clash.isEmpty {
          let texts = ["'" + held.text + "'"] + held.clash.map { "'" + valid[$0].text + "'" }
          problem(held.whereText, "the entries " + texts.joined(separator: " and ") + " are two of the person's own chords on one slot of "
            + name + ", so neither is applied")
        } else {
          kept.append(held)
        }
      }
      sections[name] = kept
    }

    for name in sorted(sections.keys) where name != "all" && contexts[name] == nil {
      if opts.known?(name) == true {
        notes.append("the keymap lists section '" + name + "' names a list that is not loaded this time, so it binds nothing")
      } else {
        problem(name, "names no list in this load, a list is named by its manifest's surface context, so the section is ignored")
      }
    }

    // Which entries some list answered or freed something in, by section and index.
    var reached = Set<String>()
    func id(_ h: Held, _ i: Int) -> String { h.section + "\u{0}" + String(i) }

    for listName in sorted(contexts.keys) {
      guard var block = contexts[listName] as? [String: Any] else { continue }
      let own = sections[listName] ?? []
      let bindings = block["bindings"] as? [Binding] ?? []
      var ownSlot = Set<String>(), ownBinding = Set<Int>()
      for held in own {
        ownSlot.insert(held.slot)
        if !held.free {
          for (i, b) in bindings.enumerated() where answers(b, held.entry["action"]) { ownBinding.insert(i) }
        }
      }
      func overridden(_ held: Held) -> Bool {
        if ownSlot.contains(held.slot) { return true }
        if held.free { return false }
        return bindings.indices.contains { ownBinding.contains($0) && answers(bindings[$0], held.entry["action"]) }
      }
      var layer: [(Held, String)] = []
      for (i, held) in (sections["all"] ?? []).enumerated() {
        if !overridden(held) { layer.append((held, id(held, i))) } else { reached.insert(id(held, i)) }
      }
      for (i, held) in own.enumerated() { layer.append((held, id(held, i))) }

      var moved = Set<Int>()
      var chordsFor: [Int: [Held]] = [:]
      var chordOrder: [Int] = []
      for (held, hid) in layer {
        let e = held.entry
        if held.free { continue }
        var first: Int?
        var listedOnly = false
        for (i, b) in bindings.enumerated() where answers(b, e["action"]) && reaches(held, b) {
          if KeymapReader.isFalse(b["chord"]) {
            listedOnly = true
          } else {
            if first == nil { first = i }
            moved.insert(i)
          }
        }
        if let first {
          reached.insert(hid)
          if chordsFor[first] == nil { chordOrder.append(first) }
          chordsFor[first, default: []].append(held)
        } else if held.section != "all" {
          let action = str(e["action"])
          if let need = (block["unmet"] as? [String: Any])?[action], !(need is NSNull) {
            notes.append("the keymap entry 'lists " + listName + " " + held.text + "' names "
              + action + ", which needs " + str(need) + " and this machine lacks it, so it binds nothing")
          } else if listedOnly {
            problem(held.whereText, "names " + action + ", which the list lists with chord false, a key it reads for itself, so it is no person setting and the entry is ignored")
          } else {
            problem(held.whereText, "names the action '" + action + "', which the list " + listName + " does not answer, so the entry is ignored")
          }
        }
      }

      var rebuilt: [Binding] = []
      for (i, b) in bindings.enumerated() {
        if !moved.contains(i) {
          rebuilt.append(b)
        } else if let list = chordsFor[i] {
          for held in list {
            var copy = b
            copy["leader"] = held.entry["leader"] ?? false
            if held.entry["leader"] is NSNull { copy["leader"] = false }
            copy["key"] = held.entry["key"]
            copy["mods"] = held.entry["mods"]
            copy["fn"] = nil
            copy["layerKey"] = nil
            copy["entry"] = held.section + " " + held.text
            rebuilt.append(copy)
          }
        }
      }

      func slotOfBinding(_ b: Binding) -> String {
        if isFieldLeader(b["leader"] is Bool ? nil : b["leader"], heldLeaders) {
          return listSlot("", b["key"], fieldMods(b["leader"], b["mods"], opts.modifierLeaders), keycodes)
        }
        return listSlot(b["leader"], b["key"], b["mods"], keycodes)
      }
      var takenBy: [String: Binding] = [:]
      for b in rebuilt where b["entry"] != nil {
        let s = slotOfBinding(b)
        if takenBy[s] == nil { takenBy[s] = b }
      }
      var frees: [String: (Held, String)] = [:]
      for (held, hid) in layer where held.free { frees[held.slot] = (held, hid) }
      var final: [Binding] = []
      for b in rebuilt {
        let slot: String? = (b["entry"] == nil && !(KeymapReader.isFalse(b["chord"]))) ? slotOfBinding(b) : nil
        var free = slot.flatMap { frees[$0] }
        if let f = free, !reaches(f.0, b) { free = nil }
        let winner = slot.flatMap { takenBy[$0] }
        if let (fh, fid) = free {
          reached.insert(fid)
          notes.append("the keymap entry 'lists " + fh.section + " " + fh.text
            + "' frees the chord in " + listName + ", so " + listName + "." + str(b["action"]) + " is not bound there")
        } else if let winner {
          notes.append("the keymap entry 'lists " + str(winner["entry"]) + "' takes " + str(b["key"]) + " in "
            + listName + ", so the default " + listName + "." + str(b["action"]) + " is not bound there")
        } else {
          final.append(b)
        }
      }
      block["bindings"] = final
      contexts[listName] = block
    }

    for (i, held) in (sections["all"] ?? []).enumerated() where !reached.contains(id(held, i)) {
      if held.free {
        notes.append("the keymap entry 'lists all " + held.text + "' frees a chord no list holds")
      } else {
        problem(held.whereText, "names the action '" + str(held.entry["action"]) + "', which no list answers on a key of Olm's own all layer, and all moves only those, so the entry is ignored, a list's own key is moved in that list's table")
      }
    }
    for name in sorted(sections.keys) where name != "all" && contexts[name] != nil {
      for (i, held) in (sections[name] ?? []).enumerated() where held.free && !reached.contains(id(held, i)) {
        notes.append("the keymap entry 'lists " + name + " " + held.text + "' frees a chord no key of the list holds")
      }
    }
    problems += navigationProblems(contexts)
    return (problems, notes)
  }

  /// One key the open list's own field answers, as lib/nav.lua's fieldKeys lists it.
  public struct FieldKey {
    public let context: String
    public let key: String
    public let code: Int
    public let mods: [String]
    public let when: String?
    public let priority: Any?
    public let binding: Binding
  }

  static let fieldModNames = ["shift", "ctrl", "alt", "cmd"]

  /// lib/nav.lua's fieldKeys, the keys half: every binding of every list that opens with no held
  /// leader, false or a leader the person named from modifiers, in list name order, with the four
  /// modifiers it is pressed with exactly. A key the keyboard has no code for is left out.
  public static func fieldKeys(_ contexts: [String: Any], keycodes: KeymapReader.Keycodes?,
                               modifierLeaders: [String: [String]]) -> [FieldKey] {
    var out: [FieldKey] = []
    for name in sorted(contexts.keys) {
      let block = contexts[name] as? [String: Any] ?? [:]
      for b in block["bindings"] as? [Binding] ?? [] {
        let leader = b["leader"]
        let named = (leader as? String).flatMap { modifierLeaders[$0] }
        let field = !KeymapReader.isFalse(b["chord"]) && (KeymapReader.isFalse(leader) || named != nil)
        guard field, let key = b["key"] as? String, let code = keycodes?.byName[key] else { continue }
        var need = Set(named ?? [])
        for m in b["mods"] as? [Any] ?? [] { if let m = m as? String { need.insert(m) } }
        let list = fieldModNames.filter { need.contains($0) }.sorted()
        out.append(FieldKey(context: name, key: key, code: code, mods: list, when: block["when"] as? String,
          priority: block["priority"], binding: b))
      }
    }
    return out
  }

  public static let moveVerbs = ["selectNext", "selectPrev"]

  /// lib/keymap.lua's navigationProblems, a list left with no key for a move verb.
  public static func navigationProblems(_ contexts: [String: Any]) -> [[String: Any]] {
    var problems: [[String: Any]] = []
    for listName in sorted(contexts.keys) {
      var has = Set<String>()
      for b in (contexts[listName] as? [String: Any])?["bindings"] as? [Binding] ?? []
      where !(KeymapReader.isFalse(b["chord"])) && b["key"] != nil && !(b["key"] is NSNull) {
        has.insert((b["shared"] as? String) ?? (b["action"] as? String) ?? "")
        if let a = b["action"] as? String { has.insert(a) }
      }
      for verb in moveVerbs where !has.contains(verb) {
        problems.append(["where": "the list " + listName + " " + verb,
          "why": "has no key, so the list and its actions pane cannot move that way on a key and the chord "
            + "falls through to its global meaning, a move key is never taken for another action or freed"])
      }
    }
    return problems
  }
}
