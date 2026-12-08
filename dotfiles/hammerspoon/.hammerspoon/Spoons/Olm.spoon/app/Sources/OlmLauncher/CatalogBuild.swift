// The launcher's rows that are not applications, built in the app, step 9.2b of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md. A port of host/launcher's _buildActionRows and
// the rows catalogShare hands the app, which until now came from Hammerspoon as
// ~/.olm/run/launchercatalog.json. It is pure: what it reads arrives as data, each registered tool's
// row in the registry's order, every supplier's rows, the launcher's own special rows and their
// order, and two answers, the chord an action is bound to and a tool's alias hint. olm-fixtures holds
// it to test/fixtures/launcher/catalog.json, recorded inside Hammerspoon by
// test/launcher-catalog-record.lua.

import Foundation
import OlmBridge
import OlmKeys

public enum CatalogBuild {
  /// A chord as a subtitle spells it: a leader's name, nil for a plain combination, its key and its
  /// modifiers.
  public struct Chord: Equatable, Sendable {
    public var leader: String?
    public var key: String
    public var mods: [String]
    public init(leader: String?, key: String, mods: [String] = []) {
      self.leader = leader
      self.key = key
      self.mods = mods
    }
  }

  /// What the build reads, the fields of the recording.
  public struct Inputs: @unchecked Sendable {
    /// Each registered tool's row, in the registry's order: name, tool, title, prefix, detail or
    /// detailLive, keywords, icon.
    public var listing: [[String: Any]]
    /// Each supplier's rows, in the set's order, as host/launcher receives them.
    public var suppliers: [[[String: Any]]]
    /// The launcher's own declared rows, name, description, detail, keywords, icon.
    public var special: [[String: Any]]
    /// The number the launcher's own rows sort by.
    public var order: Double?
    public init(listing: [[String: Any]], suppliers: [[[String: Any]]], special: [[String: Any]], order: Double?) {
      self.listing = listing
      self.suppliers = suppliers
      self.special = special
      self.order = order
    }
  }

  static let plugin = "Plugin", olm = "Olm", ownIcons = "launcher"

  /// A chord's text, the leader's glyph and the key's, or the plain combination's keys.
  public static func spell(_ c: Chord) -> String {
    Kbd.binding(c.key, c.mods.isEmpty ? nil : c.mods, leader: c.leader.map { Kbd.leader($0) }).text
  }

  public static func keywordList(_ v: Any?) -> [String] { keywords(v) }

  static func keywords(_ v: Any?) -> [String] {
    if let list = v as? [Any] { return list.compactMap { $0 as? String } }
    if let s = v as? String { return [s] }
    return []
  }

  /// The rows, in the order host/launcher lists them. chord answers the chord a recorded row names,
  /// or for the app the keymap's, keyed by the row: a tool by its name, a contributed row as given.
  public static func build(_ input: Inputs, toolChord: (String) -> Chord?, rowChord: ([String: Any]) -> Chord?,
    hint: (String) -> String) -> [CatalogShare.Entry] {
    var rows: [CatalogShare.Entry] = []

    func add(_ title: String, _ subtitle: String?, _ item: [String: Any], icon: Any?, when: String?,
      keywords kw: [String], owner: String?, prefix: String?, live: Bool = false) {
      var terms = kw
      var sub = subtitle
      if let prefix { terms.append(prefix) }
      var hinted = ""
      if item["kind"] as? String == "special", item["owner"] == nil, let name = item["name"] as? String {
        hinted = hint(name)
        sub = (sub ?? "") + hinted
        if !hinted.isEmpty { terms.append(hinted) }
      }
      var iconJSON = JSON.null
      if let key = icon as? String { iconJSON = .object(["owner": .string(owner ?? ownIcons), "key": .string(key)]) }
      else if let spec = icon as? [String: Any] { iconJSON = JSON(spec) }
      let kind = item["kind"] as? String ?? ""
      let id = (item["key"] as? String) ?? (item["name"] as? String) ?? ""
      let key: String? = (kind == "calc" || kind == "scope" || item["remember"] as? Bool == false) ? nil : kind + ":" + id
      rows.append(CatalogShare.Entry(key: key, title: title, subtitle: sub ?? "", keywords: terms, word: prefix,
        when: when, icon: iconJSON, item: JSON(item), live: live ? (prefix ?? "", hinted) : nil))
    }

    func contributedSubtitle(_ r: [String: Any]) -> String? {
      let group = r["group"] as? String
      if let group, let detail = r["detail"] as? String, !detail.isEmpty { return group + " · " + detail }
      if let group, let c = rowChord(r) { return group + " · " + spell(c) }
      return group
    }
    func addContributed(_ r: [String: Any]) {
      let item = r["item"] as? [String: Any] ?? [:]
      add(r["title"] as? String ?? "", contributedSubtitle(r), item, icon: r["icon"], when: r["when"] as? String,
        keywords: keywords(r["keywords"]), owner: (r["iconOwner"] as? String) ?? (item["owner"] as? String),
        prefix: r["group"] as? String)
    }

    // Which tools have a row of their own, so a row their plugin contributed follows it.
    var toolRow: Set<String> = []
    for e in input.listing { toolRow.insert((e["tool"] as? String) ?? (e["name"] as? String) ?? "") }

    // The rest, sorted by the declared number, a row with none after every numbered one, a tie in
    // the order pushed: the launcher's own rows first, then each supplier's in turn.
    struct Pushed { var own: [String: Any]?; var contributed: [String: Any]?; var order: Double?; var seq: Int }
    var entries: [Pushed] = []
    var follows: [String: [[String: Any]]] = [:]
    for r in input.special { entries.append(Pushed(own: r, contributed: nil, order: input.order, seq: entries.count)) }
    for supplier in input.suppliers {
      for r in supplier {
        guard let item = r["item"] as? [String: Any], r["title"] != nil else { continue }
        if let owner = item["owner"] as? String, toolRow.contains(owner) {
          follows[owner, default: []].append(r)
        } else {
          entries.append(Pushed(own: nil, contributed: r, order: (r["order"] as? NSNumber)?.doubleValue, seq: entries.count))
        }
      }
    }
    entries.sort { a, b in
      if (a.order != nil) != (b.order != nil) { return a.order != nil }
      if let x = a.order, let y = b.order, x != y { return x < y }
      return a.seq < b.seq
    }

    for e in input.listing {
      guard let name = e["name"] as? String, let title = e["title"] as? String else { continue }
      let tool = (e["tool"] as? String) ?? name
      let prefix = (e["prefix"] as? String) ?? plugin
      let live = e["detailLive"] as? Bool == true
      var sub: String
      if let detail = e["detail"] as? String, !live {
        sub = prefix + " · " + detail
      } else if let c = toolChord(name) {
        sub = prefix + " · " + spell(c)
      } else {
        sub = prefix
      }
      // A row fronting an application wears that application's picture, so it names no icon.
      add(title, sub, ["kind": "special", "name": name], icon: e["bundle"] == nil ? e["icon"] : nil, when: nil,
        keywords: e["keywords"].map { keywords($0) } ?? [], owner: tool, prefix: prefix, live: live)
      for r in follows[tool] ?? [] { addContributed(r) }
    }
    for e in entries {
      if let r = e.own {
        let detail = r["detail"] as? String
        add(r["description"] as? String ?? "", olm + ((detail?.isEmpty == false) ? " · " + detail! : ""),
          ["kind": "special", "name": r["name"] as? String ?? ""], icon: r["icon"], when: nil,
          keywords: keywords(r["keywords"]), owner: nil, prefix: olm)
      } else if let r = e.contributed {
        addContributed(r)
      }
    }
    return rows
  }
}
