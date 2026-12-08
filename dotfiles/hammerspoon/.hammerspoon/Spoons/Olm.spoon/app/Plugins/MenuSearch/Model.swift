// Menu Search's pure half, docs/DESIGN-APP-MENU-SEARCH.md, the parts of plugins/menusearch that
// decide what a row is and in which order the rows stand, with no accessibility and no file, so the
// fixtures can hold them to the Lua plugin.

import Foundation
import OlmKeys
import OlmKit

/// One menu item as it is kept, its path from the top level menu and its shortcut as spelled.
public struct MenuItem: Sendable, Equatable, Codable {
  public var path: [String]
  public var shortcut: String?

  public init(path: [String], shortcut: String? = nil) {
    self.path = path
    self.shortcut = shortcut
  }
}

/// An item with its key, the path and the shortcut joined by the unit separator and how many times
/// that pair was seen so far, the Lua plugin's keyedList, so two windows sharing a title are two rows.
public struct KeyedItem: Sendable, Equatable {
  public var item: MenuItem
  public var key: String
}

public enum MenuModel {
  static let sep = "\u{1F}"

  /// Keys each item in the list's own order, counting each path and shortcut pair as it goes.
  public struct Keyer: Sendable {
    private var seen: [String: Int] = [:]
    public init() {}
    public mutating func key(_ item: MenuItem) -> String {
      let base = item.path.joined(separator: MenuModel.sep) + MenuModel.sep + (item.shortcut ?? "")
      let n = (seen[base] ?? 0) + 1
      seen[base] = n
      return base + "#" + String(n)
    }
  }

  public static func keyed(_ items: [MenuItem]) -> [KeyedItem] {
    var keyer = Keyer()
    return items.map { KeyedItem(item: $0, key: keyer.key($0)) }
  }

  /// The row a person sees, its title the item's own, its subtitle the parents and the shortcut, its
  /// search the title with every parent a keyword of its own, plugins/menusearch's buildRow.
  public static func row(_ k: KeyedItem, bundle: String?, dimmed: Bool = false) -> Row {
    let title = k.item.path.last ?? ""
    let parents = Array(k.item.path.dropLast())
    let trail = parents.joined(separator: " \u{25B8} ")
    var subtitle = trail
    if let s = k.item.shortcut { subtitle = (trail.isEmpty ? "" : trail + "   ") + s }
    return Row(key: k.key, title: title, subtitle: subtitle, icon: bundle.map { .app($0) }, filterText: title,
      inert: dimmed, keywords: parents)
  }

  /// The items a person ran lead in the order they were run, the rest following in their own
  /// order, lib/recency.lua's order.
  public static func ordered(_ items: [KeyedItem], recent: [String]) -> [KeyedItem] {
    guard !recent.isEmpty else { return items }
    var rank: [String: Int] = [:]
    for (i, key) in recent.enumerated() where rank[key] == nil { rank[key] = i }
    let lead = items.filter { rank[$0.key] != nil }.sorted { rank[$0.key]! < rank[$1.key]! }
    return lead + items.filter { rank[$0.key] == nil }
  }

  /// A key run moved to the front, at most limit kept, lib/recency.lua's touch.
  public static func touched(_ recent: [String], _ key: String, limit: Int = 50) -> [String] {
    Array(([key] + recent.filter { $0 != key }).prefix(limit))
  }

  /// A bundle id as a file name, every character outside the plainly safe set percent encoded, the
  /// Lua plugin's encodeBundleId, so a bundle id can never steer a write out of the folder.
  public static func fileName(_ bundle: String) -> String {
    var out = ""
    for b in bundle.utf8 {
      let c = Character(UnicodeScalar(b))
      if c.isASCII && (c.isLetter || c.isNumber || c == "." || c == "-" || c == "_") { out.append(c) }
      else { out += String(format: "%%%02X", b) }
    }
    return out
  }

  public static func bundle(fromFileName name: String) -> String? {
    name.removingPercentEncoding
  }
}

/// lib/kbd.lua's vocabulary as the bridge shares it, kbd.json, so a shortcut is spelled the way
/// kbd.text(kbd.binding(char, mods)) spells it and no glyph is written in Swift.
public struct KeyVocabulary: Sendable, Equatable {
  public var modifiers: [(name: String, glyph: String)]
  public var named: [String: String]
  public var shifted: [String: String]

  public static func == (a: KeyVocabulary, b: KeyVocabulary) -> Bool {
    a.named == b.named && a.shifted == b.shifted && a.modifiers.map(\.name) == b.modifiers.map(\.name)
      && a.modifiers.map(\.glyph) == b.modifiers.map(\.glyph)
  }

  /// The app's own, from Kbd, the one spelling of a key, step 9.2a. Until then it was read from
  /// ~/.olm/run/kbd.json, which Hammerspoon wrote.
  public static var own: KeyVocabulary {
    let v = Kbd.vocabulary
    return KeyVocabulary(modifiers: v.modifiers, named: v.named, shifted: v.shifted)
  }

  public init(modifiers: [(name: String, glyph: String)], named: [String: String], shifted: [String: String]) {
    self.modifiers = modifiers
    self.named = named
    self.shifted = shifted
  }

  /// The share's JSON, nil when it is not the shape the bridge writes.
  public static func parse(_ data: Data) -> KeyVocabulary? {
    guard let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let mods = doc["modifiers"] as? [[String: Any]] else { return nil }
    let modifiers = mods.compactMap { m -> (String, String)? in
      guard let n = m["name"] as? String, let g = m["glyph"] as? String else { return nil }
      return (n, g)
    }
    return KeyVocabulary(modifiers: modifiers.map { (name: $0.0, glyph: $0.1) },
      named: doc["named"] as? [String: String] ?? [:], shifted: doc["shifted"] as? [String: String] ?? [:])
  }

  /// A shortcut's character and modifier names spelled as text, nil where the item has none.
  public func spell(_ char: String?, mods: [String]) -> String? {
    guard let char, !char.isEmpty else { return nil }
    var held = Set(mods.map { named[$0.lowercased()] ?? $0 })
    var glyph = named[char.lowercased()] ?? char.uppercased()
    if let s = shifted[char.lowercased()], let shift = named["shift"], held.contains(shift) {
      held.remove(shift)
      glyph = s
    }
    return modifiers.filter { held.contains($0.glyph) }.map(\.glyph).joined() + glyph
  }
}
