// The Olm Keys page worked out by the app, step 9.2c2 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md.
// A port of lib/hints.lua's keyEntries, every chord the keymap binds as words, the held and named
// leaders' keys a leader at a time in the order each sheet lists them, then the plain combinations,
// then every list's own keys a list at a time in plan order, each in the order its bindings are
// declared, and of lib/keypage.lua's subtitle and rows, Back first and one read only row per key.
// Held to the entries test/sheets-record.lua writes into test/fixtures/keys/sheets-*.json, and
// compared live with Hammerspoon's in the keys shadow.

import Foundation

public enum KeyPage {
  public struct Entry: Equatable {
    public var chord: Chord
    public var description: String
    /// The plugin's name, as a person reads it.
    public var owner: String
    /// The list a list key is live in, nil for a global key.
    public var list: String?
    public init(chord: Chord, description: String, owner: String, list: String? = nil) {
      self.chord = chord; self.description = description; self.owner = owner; self.list = list
    }
  }

  /// Each plugin's name as an entry's owner reads, its description, else its manifest's about title,
  /// else its identity, written out of test/fixtures/keys/sheets-keymap-fixture.json's keyPage and held
  /// to it by olm-fixtures.
  public static let ownerNames: [String: String] = [
    "actionspane": "Actions", "apptoggler": "App Toggler", "arithmetic": "Arithmetic", "audio": "Audio Devices",
    "browserTabs": "Browser Tabs", "caffeinate": "Keep Awake", "capture": "Screen Capture",
    "clipboard": "Clipboard History", "colorPicker": "Color Picker", "convert": "Convert",
    "displayProfiles": "Display Profiles", "dockAutoHide": "Dock", "emoji": "Emoji & Symbol Picker",
    "fileSearch": "File Search", "inputsources": "Input Sources", "launcher": "Launcher",
    "leadersheet": "Leader Sheet", "menuSearch": "Menu Search", "obsidian": "Obsidian",
    "olmchooser": "Olm Chooser", "olmplacement": "Olm Placement", "olmplugins": "Olm Plugins",
    "olmtheme": "Olm Theme", "processes": "Local Servers", "queryscope": "Query Scope", "speedtest": "Speed Test",
    "stage": "Stage", "systemsettings": "System Settings", "textCase": "Text Case", "tmuxSessions": "Tmux Sessions",
    "volume": "Volume", "vpn": "VPN", "wifi": "Wi-Fi", "windowmanager": "Window Manager",
    "windowsize": "Window Size", "workspaces": "Workspaces",
  ]

  /// lib/binder.lua's bindable, a global row the binder binds, one whose source answered something
  /// to run and that was not refused.
  static func bindable(_ row: [String: Any]) -> Bool {
    (row["layer"] as? String ?? KeymapBuild.global) == KeymapBuild.global && row["run"] != nil
      && !KeymapBuild.truthy(row["refused"])
  }

  /// keyEntries over the page's keymap, AppKeymap.build with every default and contexts, every list as
  /// ListShare builds it, handed in. appName answers an app's own name for a row standing for an app,
  /// appFor the app an action of the app toggler's stands for where the row does not say, and
  /// listOwners each list's directory.
  public static func entries(_ made: AppKeymap.Result, plan: SheetModel.Plan,
                             names: [String: String] = ownerNames.merging([AppOwn.identity: AppOwn.title]) { $1 },
                             listOwners: [String: String] = CoreSurfaces.owners,
                             appName: (String) -> String? = { _ in nil },
                             appFor: (String, String) -> String? = { _, _ in nil },
                             contexts: [String: Any] = [:]) -> [Entry] {
    var directoryOf: [String: String] = [:]
    for (directory, identity) in plan.order { directoryOf[identity] = directory }
    func ownerName(_ identity: String) -> String {
      let directory = directoryOf[identity] ?? identity
      return names[directory] ?? identity
    }
    var leaderKeys: [String: Key] = [:]
    for l in made.config.leaders {
      leaderKeys[l.name.lowercased()] = Kbd.leader(l.name.lowercased(), word: l.name.prefix(1).uppercased() + l.name.dropFirst().lowercased())
    }
    func chordOf(_ leader: String?, _ key: String, _ mods: [String]?) -> Chord {
      Kbd.binding(key, mods, leader: leader.flatMap { leaderKeys[$0] })
    }

    var out: [Entry] = []
    // An app toggler's row carries the app its action stands for, as its descriptor's app does in
    // Hammerspoon, so its words are the app's own name.
    let live = (made.built["bound"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }.filter(bindable).map { row in
      var row = row
      if row["app"] == nil, row["owner"] as? String == SheetModel.appsOwner, let action = row["action"] as? String,
        let app = appFor(SheetModel.appsOwner, action) { row["app"] = app }
      return row
    }
    for leader in made.config.leaders.map({ $0.name.lowercased() }) {
      for row in SheetModel.rows(bound: live, leader: leader, plan: plan) {
        guard let key = row.key else { continue }
        // An app toggler's default states no words, which the app's list spells as empty.
        var description = row.description.flatMap { $0.isEmpty ? nil : $0 }
        if description == nil, let app = row.app, let name = appName(app), !name.isEmpty { description = name }
        out.append(Entry(chord: chordOf(leader, key, row.mods),
          description: description ?? BarModel.humanize(row.action ?? ""), owner: ownerName(row.owner ?? "")))
      }
    }
    // The plain combinations, which no sheet draws, in the order the binder binds them.
    for row in live where row["leader"] == nil {
      guard let key = row["key"] as? String else { continue }
      out.append(Entry(chord: chordOf(nil, key, row["shownMods"] as? [String]),
        description: row["description"] as? String ?? BarModel.humanize(row["action"] as? String ?? ""),
        owner: ownerName(row["owner"] as? String ?? "")))
    }

    // Every list's own keys, a list at a time in plan order.
    let contextsByDirectory = Dictionary(listOwners.map { ($0.value.lowercased(), $0.key) }, uniquingKeysWith: { a, _ in a })
    let rows = (made.built["rows"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    for (directory, _) in plan.order {
      guard let listName = contextsByDirectory[directory.lowercased()],
        let block = contexts[listName] as? [String: Any] else { continue }
      let declared = (block["bindings"] as? [Any] ?? []).compactMap { ($0 as? [String: Any])?["action"] as? String }
      let mine = rows.filter { $0["layer"] as? String == listName }
      out += listEntries(mine, declared: declared, name: names[directory] ?? directory, chordOf: chordOf)
    }
    return out
  }

  /// The page's keymap and lists: the keymap with every default, the keys Hammerspoon still binds for
  /// the app among them, and every list as ListShare builds it with the person's lists section laid
  /// over it, the build asked once for the lists' inputs and again with them.
  public static func build(keymap: Any?, values: [String: Any], keycodes: KeymapReader.Keycodes,
                           descriptors: [String: Any] = CoreSurfaces.sheetPlan["descriptors"] as? [String: Any] ?? [:])
    -> (made: AppKeymap.Result, contexts: [String: Any]) {
    let defaults = AppKeyDefaults.all + AppKeyDefaults.listed
    let first = AppKeymap.build(keymap: keymap, values: values, keycodes: keycodes, defaults: defaults, descriptors: descriptors)
    var inputs = ListShare.Inputs()
    inputs.lists = first.config.foundation["lists"]
    inputs.leaders = first.config.leaders
    inputs.listLeader = (first.config.roles[AppKeymap.listRole] ?? "HYPER").lowercased()
    inputs.keycodes = keycodes
    inputs.fieldUses = FieldUses.forKeys(keycodes)
    let contexts = ListShare.build(inputs).contexts
    let made = AppKeymap.build(keymap: keymap, values: values, keycodes: keycodes, defaults: defaults,
      descriptors: descriptors, contexts: contexts)
    return (made, contexts)
  }

  /// One list's keys, each at the place its action is first declared in the list's bindings, one
  /// action's keys by key and then by modifiers. rows are the keymap build's rows of that list's layer.
  static func listEntries(_ rows: [[String: Any]], declared: [String], name: String,
                          chordOf: (String?, String, [String]?) -> Chord) -> [Entry] {
    var place: [String: Int] = [:]
    for (i, a) in declared.enumerated() where place[a] == nil { place[a] = i }
    func placeOf(_ r: [String: Any]) -> Int { (r["action"] as? String).flatMap { place[$0] } ?? Int.max }
    let sorted = rows.sorted { a, b in
      let pa = placeOf(a), pb = placeOf(b)
      if pa != pb { return pa < pb }
      let ka = KeymapReader.tostring(a["key"]), kb = KeymapReader.tostring(b["key"])
      if ka != kb { return KeymapReader.byteLess(ka, kb) }
      let ma = (a["shownMods"] as? [String] ?? []).joined(separator: "+")
      let mb = (b["shownMods"] as? [String] ?? []).joined(separator: "+")
      return KeymapReader.byteLess(ma, mb)
    }
    return sorted.map { r in
      Entry(chord: chordOf(r["leader"] as? String, KeymapReader.tostring(r["key"]), r["shownMods"] as? [String]),
        description: r["description"] as? String ?? BarModel.humanize(r["action"] as? String ?? ""),
        owner: name, list: name)
    }
  }

  /// lib/keypage.lua's subtitle, the chord and whose it is: a list key as the chord in that list, a
  /// global key as the chord and its owner, an owner the title already says not said twice.
  public static func subtitle(_ e: Entry) -> String {
    if let list = e.list { return e.chord.text + " in " + list }
    if e.owner == e.description { return e.chord.text }
    return e.chord.text + " · " + e.owner
  }

  /// One row of the page, lib/keypage.lua's rows.
  public struct Row: Equatable, Sendable {
    public var title: String
    public var subtitle: String?
    public var icon: String
    /// Searched beside the title, the owner where the title does not say it.
    public var keywords: String?
    public var back = false
  }

  /// Back, pinned, then one row per entry.
  public static func rows(_ entries: [Entry]) -> [Row] {
    var out = [Row(title: "Back", subtitle: nil, icon: "back", keywords: nil, back: true)]
    for e in entries {
      out.append(Row(title: e.description, subtitle: subtitle(e), icon: "keys",
        keywords: e.owner != e.description ? e.owner : nil))
    }
    return out
  }

  /// Each entry as one line, chord, words, owner and list, the shape the shadow and olm-fixtures compare.
  public static func lines(_ entries: [Entry]) -> [String] {
    entries.map { [$0.chord.text, $0.description, $0.owner, $0.list ?? "-"].joined(separator: "\t") }
  }
}
