// Key conflicts, docs/DESIGN-APP-KEYCONFLICTS.md, Olm.app's alone. A plugin's keys are proposals. A
// person's chord on a proposal's slot keeps the key and the proposal it displaces is a conflict, said
// and never dropped in silence. Two proposals on one slot bind neither, both conflicts until the
// person moves or frees one. KeymapBuild stays the port of lib/keymap.lua, so Hammerspoon's rule is
// untouched, and this reads what it built: the proposals as a build with no keys of the person's
// laid out, and the rows the full build binds.
//
// Pure, over the rows the two builds answered.

import Foundation

/// One proposal that does not hold its chord, and what holds it or clashes with it.
public struct KeyConflict: Equatable, Sendable {
  public enum Kind: String, Sendable {
    /// A key of the person's holds the chord, so the proposal is unbound.
    case taken
    /// Another proposal asks for the same chord, so neither is bound.
    case clash
  }
  /// The proposal's action id, owner and action, `vpn.open`.
  public var id: String
  /// The chord it proposes, leader, modifiers and key joined by `+`.
  public var chord: String
  public var kind: Kind
  /// The action id holding the chord, or each other proposal asking for it, sorted.
  public var others: [String]

  public init(id: String, chord: String, kind: Kind, others: [String]) {
    self.id = id
    self.chord = chord
    self.kind = kind
    self.others = others
  }
}

public enum KeyConflicts {
  typealias R = KeymapReader

  /// The conflicts of a build, and its bound rows with every clashing proposal taken out.
  /// proposals are the rows a build with no person keys bound, bound the full build's, and
  /// modifierLeaders each modifier leader's set, so a chord spelled two ways is one slot.
  public static func find(proposals: [Any], bound: [Any], modifierLeaders: [String: [String]])
    -> (conflicts: [KeyConflict], bound: [Any]) {
    func row(_ any: Any) -> KeymapBuild.Row? {
      guard let f = any as? [String: Any] else { return nil }
      let r = KeymapBuild.Row(f)
      guard r.layer == KeymapBuild.global, R.luaType(r.owner) == "string", R.luaType(r.action) == "string" else { return nil }
      return r
    }
    func id(_ r: KeymapBuild.Row) -> String { R.tostring(r.owner) + "." + R.tostring(r.action) }
    func chord(_ r: KeymapBuild.Row) -> String {
      ((r.leader.map { [$0] } ?? []) + r.mods + [r.key]).joined(separator: "+")
    }
    func slot(_ r: KeymapBuild.Row) -> String { KeymapBuild.slotOf(r, modifierLeaders) }

    // Every bound row by slot, the person's and the proposals'.
    var held: [String: [KeymapBuild.Row]] = [:]
    for any in bound { if let r = row(any) { held[slot(r), default: []].append(r) } }

    var conflicts: [KeyConflict] = []
    var seen = Set<String>()
    // An action the person gave keys of their own keeps them, so its proposal is moved, not lost.
    let named = Set(bound.compactMap(row).filter { $0.origin == "user" }.map(id))

    // A proposal the person's key displaced. One the person moved, freed or switched off is no
    // conflict, since its slot holds no key of the person's or holds its own action.
    for any in proposals {
      guard let p = row(any), !named.contains(id(p)) else { continue }
      let here = held[slot(p)] ?? []
      guard !here.contains(where: { id($0) == id(p) }) else { continue }
      let holders = Set(here.filter { $0.origin == "user" }.map(id)).sorted()
      guard !holders.isEmpty, seen.insert(id(p) + "\0" + slot(p)).inserted else { continue }
      conflicts.append(KeyConflict(id: id(p), chord: chord(p), kind: .taken, others: holders))
    }

    // Two proposals on one slot, neither the person's, both unbound.
    var clashing = Set<String>()
    for (s, rows) in held {
      let proposed = rows.filter { $0.origin != "user" }
      let ids = Set(proposed.map(id))
      guard ids.count > 1, !rows.contains(where: { $0.origin == "user" }) else { continue }
      for r in proposed where seen.insert(id(r) + "\0" + s).inserted {
        conflicts.append(KeyConflict(id: id(r), chord: chord(r), kind: .clash, others: ids.subtracting([id(r)]).sorted()))
      }
      clashing.insert(s)
    }

    let kept = bound.filter { any in
      guard let r = row(any) else { return true }
      return !(r.origin != "user" && clashing.contains(slot(r)))
    }
    conflicts.sort { $0.id != $1.id ? $0.id < $1.id : $0.chord < $1.chord }
    return (conflicts, kept)
  }
}
