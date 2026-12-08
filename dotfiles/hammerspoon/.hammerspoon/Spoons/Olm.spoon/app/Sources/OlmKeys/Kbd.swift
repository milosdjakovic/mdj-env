// The key vocabulary, a port of lib/kbd.lua, step 8.6a of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. Every key a person reads in Olm.app's bar, floating panes and cheat
// sheets is a constant here once the app lays them out itself, as every key in Hammerspoon's is a
// constant of lib/kbd.lua. A key is a name, a glyph, a kind and an optional SF Symbol, and a chord
// is a list of keys, never a string. This file and lib/kbd.lua are the two the dry gate's key rule
// never reads, test/drygate-kbd.lua, and the recorded bar cases hold every glyph to the Lua's.

import Foundation

public struct Key: Hashable, Sendable {
  public let name: String
  public let glyph: String
  public let kind: String
  public let symbol: String?
  public init(_ name: String, _ glyph: String, _ kind: String, _ symbol: String? = nil) {
    self.name = name
    self.glyph = glyph
    self.kind = kind
    self.symbol = symbol
  }
}

public struct Chord: Hashable, Sendable {
  public let keys: [Key]
  public init(_ keys: [Key]) {
    precondition(!keys.isEmpty, "a chord takes at least one key")
    self.keys = keys
  }
  /// kbd.text, its glyphs with nothing between them.
  public var text: String { keys.map(\.glyph).joined() }
  /// kbd.wire, one entry per key, the shape the bar share carries.
  public var wire: [[String: String]] {
    keys.map { k in
      var d = ["glyph": k.glyph]
      if let s = k.symbol { d["symbol"] = s }
      return d
    }
  }
}

public enum Kbd {
  public static let ctrl = Key("ctrl", "\u{2303}", "modifier")
  public static let alt = Key("alt", "\u{2325}", "modifier")
  public static let shift = Key("shift", "\u{21E7}", "modifier")
  public static let cmd = Key("cmd", "\u{2318}", "modifier")
  public static let modifiers = [ctrl, alt, shift, cmd]

  public static let returnKey = Key("return", "\u{21A9}", "key", "return")
  public static let enter = Key("enter", "\u{2324}", "key")
  public static let space = Key("space", "\u{2423}", "key")
  public static let tab = Key("tab", "\u{21E5}", "key")
  public static let escape = Key("escape", "esc", "key")
  public static let delete = Key("delete", "\u{232B}", "key")
  public static let forwardDelete = Key("forwarddelete", "\u{2326}", "key")
  public static let left = Key("left", "\u{2190}", "key")
  public static let right = Key("right", "\u{2192}", "key")
  public static let up = Key("up", "\u{2191}", "key")
  public static let down = Key("down", "\u{2193}", "key")
  public static let question = Key("?", "?", "key")
  public static let capsLock = Key("capslock", "\u{21EA}", "key", "capslock")
  public static let rightHand = Key("righthand", "right", "side")
  public static let leftHand = Key("lefthand", "left", "side")
  public static let hyper = Key("hyper", "\u{2726}", "leader", "sparkle")
  public static let meta = Key("meta", "\u{25C6}", "leader")
  public static let superKey = Key("super", "\u{25CF}", "leader")

  static let named: [String: Key] = [
    "ctrl": ctrl, "control": ctrl, "alt": alt, "option": alt, "shift": shift,
    "cmd": cmd, "command": cmd,
    "return": returnKey, "enter": enter, "pad_enter": enter, "space": space, "tab": tab,
    "escape": escape, "delete": delete, "forwarddelete": forwardDelete,
    "left": left, "right": right, "up": up, "down": down, "?": question,
    "hyper": hyper, "meta": meta, "super": superKey,
    "capslock": capsLock, "caps": capsLock, "caps_lock": capsLock, "caps lock": capsLock,
  ]
  static let shifted: [String: Key] = ["/": question]

  /// lib/kbd.lua's vocabulary, the modifiers in order and every named and shifted key's glyph, what
  /// Menu Search spells a menu item's shortcut by, step 9.2a.
  public static var vocabulary: (modifiers: [(name: String, glyph: String)], named: [String: String], shifted: [String: String]) {
    (modifiers.map { ($0.name, $0.glyph) }, named.mapValues(\.glyph), shifted.mapValues(\.glyph))
  }

  /// Lua's string.upper, which raises only a to z, so a key like č reads as Lua spells it.
  static func asciiUpper(_ s: String) -> String {
    String(String.UnicodeScalarView(s.unicodeScalars.map { $0.value >= 97 && $0.value <= 122 ? Unicode.Scalar($0.value - 32)! : $0 }))
  }

  /// kbd.named, a key name that is data to its key, any other a plain key drawn upper cased.
  public static func named(_ name: String) -> Key {
    let lower = name.lowercased()
    return named[lower] ?? Key(lower, asciiUpper(name), "key")
  }

  /// kbd.leader, a shipped leader's constant or a leader the person named, read as its word.
  public static func leader(_ name: String, word: String? = nil) -> Key {
    if let k = named[name.lowercased()], k.kind == "leader" { return k }
    return Key(name.lowercased(), word ?? name, "leader")
  }

  public static func of(_ keys: Key...) -> Chord { Chord(keys) }

  /// kbd.modifiers, modifier names as one chord in the menu bar's order, nil when none is one.
  public static func modifiers(_ mods: [String]) -> Chord? {
    let held = Set(mods.map { named($0) })
    let keys = modifiers.filter { held.contains($0) }
    return keys.isEmpty ? nil : Chord(keys)
  }

  /// kbd.binding, a key name, its modifiers and an optional leader as one chord, the leader first,
  /// the modifiers in the menu bar's order, then the key, Shift folded into a shifted character.
  public static func binding(_ keyName: String, _ mods: [String]?, leader: Key? = nil) -> Chord {
    var held = Set((mods ?? []).map { named($0) })
    var k = named(keyName)
    if let s = shifted[k.name], held.contains(shift) {
      held.remove(shift)
      k = s
    }
    var keys: [Key] = []
    if let leader { keys.append(leader) }
    keys += modifiers.filter { held.contains($0) }
    keys.append(k)
    return Chord(keys)
  }

  /// kbd.physical, a held leader's physical key as the keys a person reads.
  public static func physical(_ name: String) -> Chord {
    let lower = name.lowercased()
    for (prefix, hand) in [("right", rightHand), ("left", leftHand)] where lower.hasPrefix(prefix) && lower.count > prefix.count {
      if let m = named[String(lower.dropFirst(prefix.count))], m.kind == "modifier" { return Chord([hand, m]) }
    }
    return Chord([named(name)])
  }
}
