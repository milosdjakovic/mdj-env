// What each leader's cheat sheet holds, step 8.6d of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md.
// A port of host/leadersheet's ownSections, its blocks by cheatSheetOrder, its sections by group with
// every faded one after every one in full colour, an app section's icon grid ordered by key, and of
// the show's sections, a live block asked again and a row whose gate is false left out. Held to every
// leader of three fixture keymaps in test/fixtures/keys/sheets-*.json, recorded by
// test/sheets-record.lua through the dry composition run.

import Foundation

public enum SheetModel {
  /// Where a row is filed, a descriptor's group.
  public indirect enum Group {
    case none
    case word(String)
    case titled(String, faded: Bool)
    /// Asked again at every show, the app toggler's running and dormant split.
    case live(() -> Group)
  }

  /// One entry of lib/hints.lua's sheetRows.
  public struct Row {
    public var key: String?
    public var mods: [String]?
    public var action: String?
    public var description: String?
    public var when: String?
    public var group: Group = .none
    public var app: String?
    public var owner: String?
    // Set by resolveApps, the app's icon, false where the app gave none.
    var appIcon: String??
    public init(key: String?, mods: [String]? = nil, action: String? = nil, description: String? = nil,
                when: String? = nil, group: Group = .none, app: String? = nil, owner: String? = nil) {
      self.key = key; self.mods = mods; self.action = action; self.description = description
      self.when = when; self.group = group; self.app = app; self.owner = owner
    }
  }

  public struct SheetRow {
    public var badge: Chord
    public var label: String
    /// The app's icon, as appInfo answered it, nil for none.
    public var icon: String?
    public var when: String?
  }

  public struct Section {
    public var title: String?
    public var alpha: Double = 1
    public var titleAlpha: Double?
    /// An icon grid, every row standing for an app.
    public var icons = false
    /// A plain grid's own layout, the leader's columns and column width with no icon gutter.
    public var columns: Any?
    public var colWidth: Any?
    public var iconSize: Any?
    public var rows: [SheetRow] = []
  }

  public enum Entry {
    case section(Section)
    case live([Row], layout: [String: Any])
  }

  static let fadedAlpha = 0.55
  static let fadedTitleAlpha = 1.0

  /// leadersheet's humanize, camelCase to Title Case.
  static func humanize(_ name: String) -> String {
    var out = ""
    let chars = Array(name)
    for (i, c) in chars.enumerated() {
      if i > 0, c.isASCII, c.isUppercase, chars[i - 1].isASCII, chars[i - 1].isLowercase { out.append(" ") }
      out.append(c)
    }
    if let f = out.first, f.isASCII, f.isLowercase { out = f.uppercased() + out.dropFirst() }
    return out
  }

  static func asciiLower(_ s: String) -> String {
    String(decoding: s.utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 }, as: UTF8.self)
  }

  // Letters and digits first, then symbols, ignoring case.
  static func byKey(_ a: Row, _ b: Row) -> Bool {
    func rank(_ k: String) -> Int {
      k.count == 1 && k.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0)) } ? 0 : 1
    }
    let ka = a.key ?? "", kb = b.key ?? ""
    if rank(ka) != rank(kb) { return rank(ka) < rank(kb) }
    return KeymapReader.byteLess(asciiLower(ka), asciiLower(kb))
  }

  static func sectionOf(_ row: Row, layout: [String: Any], resolve: Bool) -> (String?, Bool) {
    var group = row.group
    if case .live(let ask) = group {
      if !resolve { return (layout["title"] as? String, false) }
      group = ask()
    }
    switch group {
    case .titled(let title, let faded) where !title.isEmpty: return (title, faded)
    case .word(let word) where !word.isEmpty: return (word, false)
    default: return (layout["title"] as? String, false)
    }
  }

  static func plain(_ section: inout Section, _ layout: [String: Any]) {
    section.columns = layout["columns"]
    section.colWidth = layout["colWidth"]
    section.iconSize = 0
  }

  static func sectionsFromRows(_ rows: [Row], layout: [String: Any], resolve: Bool) -> [Section] {
    struct Found { var title: String?; var faded: Bool; var rows: [Row]; var apps: Bool }
    var found: [Found] = []
    for row in rows where row.key != nil {
      let (title, faded) = sectionOf(row, layout: layout, resolve: resolve)
      if let i = found.firstIndex(where: { $0.title == title }) {
        found[i].rows.append(row)
        if row.appIcon == nil { found[i].apps = false }
      } else {
        found.append(Found(title: title, faded: faded, rows: [row], apps: row.appIcon != nil))
      }
    }
    var out: [Section] = []
    for pass in [false, true] {
      for f in found where f.faded == pass {
        var section = Section(title: f.title, alpha: pass ? fadedAlpha : 1, titleAlpha: pass ? fadedTitleAlpha : nil)
        var list = f.rows
        if f.apps {
          section.icons = true
          list.sort(by: byKey)
        } else {
          plain(&section, layout)
        }
        for row in list {
          let label = row.description ?? row.action.map(humanize) ?? row.key ?? ""
          section.rows.append(SheetRow(badge: Kbd.binding(row.key ?? "", row.mods), label: label,
            icon: f.apps ? (row.appIcon ?? nil) : nil, when: row.when))
        }
        out.append(section)
      }
    }
    return out
  }

  /// Each row standing for an app resolved to its name and icon, a row whose app appInfo does not
  /// know left off, and a description a row states kept over the app's own name.
  static func resolveApps(_ rows: [Row], _ appInfo: ((String) -> (name: String?, icon: String?)?)?) -> [Row] {
    guard let appInfo else { return rows }
    return rows.compactMap { row in
      guard let app = row.app else { return row }
      guard let info = appInfo(app) else { return nil }
      var copy = row
      copy.description = row.description ?? info.name ?? row.action ?? app
      copy.appIcon = .some(info.icon)
      return copy
    }
  }

  /// LeaderSheet.ownSections, a leader's rows as the entries its sheet draws, in order.
  public static func ownSections(_ rows: [Row], layout: [String: Any],
                                 appInfo: ((String) -> (name: String?, icon: String?)?)? = nil,
                                 orderOf: (String?) -> Double? = { _ in nil }, ownOrder: Double? = nil) -> [Entry] {
    struct Block { var order: Double?; var position: Int; var rows: [Row]; var live: Bool }
    var blocks: [Block] = []
    for row in resolveApps(rows, appInfo) {
      let order = orderOf(row.owner) ?? ownOrder
      let isLive: Bool = { if case .live = row.group { return true }; return false }()
      if let i = blocks.firstIndex(where: { $0.order == order }) {
        blocks[i].rows.append(row)
        if isLive { blocks[i].live = true }
      } else {
        blocks.append(Block(order: order, position: blocks.count + 1, rows: [row], live: isLive))
      }
    }
    blocks.sort { a, b in
      if a.order != b.order {
        guard let x = a.order else { return false }
        guard let y = b.order else { return true }
        return x < y
      }
      return a.position < b.position
    }
    var out: [Entry] = []
    for block in blocks {
      if block.live {
        out.append(.live(block.rows, layout: layout))
      } else {
        out += sectionsFromRows(block.rows, layout: layout, resolve: false).map { .section($0) }
      }
    }
    return out
  }

  /// A live entry asked now, its sections as ownSections built them.
  public static func asked(_ entry: Entry) -> [Section] {
    switch entry {
    case .section(let s): return [s]
    case .live(let rows, let layout): return sectionsFromRows(rows, layout: layout, resolve: true)
    }
  }

  /// LeaderSheet:sections, every section the sheet draws right now: each live block asked again and
  /// taken as buildLive takes it, and a row whose gate is false left out. An empty section is kept,
  /// since the renderer drops it.
  public static func sections(_ entries: [Entry], layout: [String: Any], active: (String?) -> Bool) -> [Section] {
    var out: [Section] = []
    for entry in entries {
      var built: [Section]
      switch entry {
      case .section(let s): built = [s]
      case .live:
        built = asked(entry).map { s in
          var live = Section(title: s.title, alpha: s.alpha, titleAlpha: s.titleAlpha, rows: s.rows)
          if !s.icons { plain(&live, layout) }
          return live
        }
      }
      for var s in built {
        s.rows = s.rows.filter { active($0.when) }
        out.append(s)
      }
    }
    return out
  }

  // MARK: The rows, step 8.6d2

  /// The order a sheet lists its rows in: the plugins in plan order, a directory and the identity
  /// its rows are owned by, and the tools in registration order.
  public struct Plan {
    public var order: [(directory: String, identity: String)] = []
    public var tools: [String] = []
    /// Each owner's cheatSheetOrder, and the sheet host's own, where every other owner's rows sit.
    public var orders: [String: Double] = [:]
    public var ownOrder: Double?
    public init(order: [(directory: String, identity: String)], tools: [String]) {
      self.order = order
      self.tools = tools
    }
    /// From the shape test/sheets-record.lua writes and CoreSurfaces keeps.
    public init(_ doc: [String: Any]?) {
      order = (doc?["order"] as? [[String: Any]] ?? []).compactMap {
        guard let d = $0["directory"] as? String else { return nil }
        return (d, $0["identity"] as? String ?? d)
      }
      tools = doc?["tools"] as? [String] ?? []
      for (owner, v) in doc?["orders"] as? [String: Any] ?? [:] {
        if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { orders[owner] = n.doubleValue }
      }
      ownOrder = (doc?["ownOrder"] as? NSNumber)?.doubleValue
    }
  }

  /// lib/hints.lua's sheetRows, every global chord the keymap holds on one leader in the order its
  /// sheet lists them: the tools first in registration order, then each plugin in plan order, its host
  /// key and then its bindings, a chord listed once by its key and modifiers. bound is the keymap
  /// build's bound rows in their own order.
  public static func rows(bound: [Any], leader: String, plan: Plan) -> [Row] {
    let mine = bound.compactMap { $0 as? [String: Any] }.filter {
      ($0["leader"] as? String) == leader && (($0["layer"] as? String) ?? "global") == "global"
    }
    var out: [Row] = [], seen: Set<String> = []
    func add(_ row: [String: Any], _ label: String?) {
      guard let key = row["key"] as? String else { return }
      let mods = row["shownMods"] as? [String]
      let mark = key + "/" + (mods ?? []).joined(separator: "+")
      guard seen.insert(mark).inserted else { return }
      out.append(Row(key: key, mods: mods, action: row["action"] as? String, description: label,
        when: row["when"] as? String, group: .none, app: row["app"] as? String, owner: row["owner"] as? String))
    }
    // A tool's rows in registration order, then any tool the plan does not name in bound order.
    let rank = Dictionary(plan.tools.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    let toolRows = mine.enumerated().filter { ["tool", "cycle"].contains($0.element["source"] as? String) }
      .sorted { a, b in
        let ra = rank[a.element["owner"] as? String ?? ""] ?? Int.max, rb = rank[b.element["owner"] as? String ?? ""] ?? Int.max
        return ra != rb ? ra < rb : a.offset < b.offset
      }
    for (_, row) in toolRows {
      add(row, row["description"] as? String ?? row["owner"] as? String)
    }
    for (directory, identity) in plan.order {
      for source in ["host", "bindings"] {
        for row in mine where row["source"] as? String == source && row["owner"] as? String == identity {
          var fallback: String? = source == "host" ? directory : BarModel.humanize(row["action"] as? String ?? "")
          if row["app"] != nil && source == "bindings" { fallback = nil }
          add(row, row["description"] as? String ?? fallback)
        }
      }
    }
    return out
  }

  // MARK: Every leader's sheet

  /// One app key from the app's own catalog.
  public struct AppKeyed {
    public var bundle: String
    public var leader: String?
    public var key: String
    public var mods: [String]
    public init(bundle: String, leader: String?, key: String, mods: [String]) {
      self.bundle = bundle; self.leader = leader; self.key = key; self.mods = mods
    }
  }

  /// The owner the app keys stand in for, root/compose.lua's appKeys.replaces.
  public static let appsOwner = "apptoggler"

  /// root/compose.lua's withAppKeyRows: the app toggler's app rows left out and the app's own app keys
  /// on this leader in their place, each filed under RUNNING, or DORMANT faded, asked at every show.
  public static func withAppKeys(_ rows: [Row], leader: String, apps: [AppKeyed],
                                 running: @escaping (String) -> Bool) -> [Row] {
    // Every row of the app toggler's, since its actions are all apps, the machine's apps.toml keys
    // reaching the app's build with no descriptor to say so.
    var out = rows.filter { $0.owner != appsOwner }
    for a in apps where a.leader == leader {
      let bundle = a.bundle
      out.append(Row(key: a.key, mods: a.mods.isEmpty ? nil : a.mods, action: "app:" + bundle,
        group: .live({ running(bundle) ? .titled("RUNNING", faded: false) : .titled("DORMANT", faded: true) }),
        app: bundle, owner: appsOwner))
    }
    return out
  }

  /// lib/leader.lua's sheetHeading, the title of the first role by name the leader holds that has one,
  /// else the leader's own name.
  public static func sheetHeading(_ catalogName: String, roles: [String: String], titles: [String: String]) -> String {
    for role in roles.keys.sorted(by: KeymapReader.byteLess) where roles[role] == catalogName {
      if let t = titles[role], !t.isEmpty { return t }
    }
    return catalogName
  }

  /// lib/leader.lua's sheetLayout over lib/cheatsheet.lua's defaults.
  public static func sheetLayout(_ policy: [String: Any], heading: String) -> [String: Any] {
    var out: [String: Any] = ["title": heading, "columns": 2, "colWidth": 250, "gap": 12]
    for (k, v) in policy["sheetLayout"] as? [String: Any] ?? [:] { out[k] = v }
    return out
  }

  /// root/compose.lua's shipped role titles.
  public static let shippedRoleTitles = ["app": "ACTIONS", "window": "WINDOW MANAGEMENT"]

  public struct Leader {
    public var name: String
    public var layout: [String: Any]
    public var entries: [Entry]
  }

  /// Every leader whose policy states a sheet and some row uses, in the keymap's order, each with its
  /// layout and its entries, from the sheets keymap AppKeymap.buildForSheets answered.
  public static func leaders(_ made: AppKeymap.Result, plan: Plan, roleTitles: [String: String] = shippedRoleTitles,
                             apps: [AppKeyed] = [], running: @escaping (String) -> Bool = { _ in false },
                             appInfo: ((String) -> (name: String?, icon: String?)?)? = nil) -> [Leader] {
    var roles = ["app": "HYPER", "window": "META"]
    for (role, name) in made.config.roles where role != AppKeymap.listRole { roles[role] = name }
    let inUse = Set(KeymapBuild.leadersInUse(made.built).map { $0.lowercased() })
    let bound = made.built["bound"] as? [Any] ?? []
    var out: [Leader] = []
    for leader in made.config.leaders where KeymapBuild.truthy(leader.policy["sheet"]) {
      let name = leader.name.lowercased()
      guard inUse.contains(name) else { continue }
      let layout = sheetLayout(leader.policy, heading: sheetHeading(leader.name.uppercased(), roles: roles, titles: roleTitles))
      let rows = withAppKeys(SheetModel.rows(bound: bound, leader: name, plan: plan), leader: name, apps: apps, running: running)
      out.append(Leader(name: name, layout: layout,
        entries: ownSections(rows, layout: layout, appInfo: appInfo, orderOf: { $0.flatMap { plan.orders[$0] } },
          ownOrder: plan.ownOrder)))
    }
    return out
  }

  /// Every leader's sheet as lines, what it draws right now, for comparing with Hammerspoon's. Sorted
  /// by leader, each section after its live groups and gates, each row its badge, label, whether it
  /// draws an icon and its gate. test/sheets-lines.lua writes the same lines from Hammerspoon's host.
  public static func lines(_ leaders: [Leader], active: (String?) -> Bool) -> [String] {
    func n(_ v: Any?) -> String {
      guard let v else { return "-" }
      if let d = v as? Double { return d == d.rounded() ? String(Int(d)) : String(d) }
      if let x = v as? NSNumber { return x.doubleValue == x.doubleValue.rounded() ? String(x.intValue) : x.stringValue }
      return "\(v)"
    }
    var out: [String] = []
    for leader in leaders.sorted(by: { KeymapReader.byteLess($0.name, $1.name) }) {
      out.append(["leader", leader.name, n(leader.layout["title"]), n(leader.layout["columns"]), n(leader.layout["colWidth"]),
        n(leader.layout["iconSize"])].joined(separator: "\t"))
      for section in sections(leader.entries, layout: leader.layout, active: active) {
        out.append(["section", section.title ?? "-", n(section.alpha), n(section.titleAlpha), n(section.columns),
          n(section.colWidth), n(section.iconSize)].joined(separator: "\t"))
        for r in section.rows {
          out.append(["row", r.badge.text, r.label, r.icon == nil ? "-" : "icon", r.when ?? "-"].joined(separator: "\t"))
        }
      }
    }
    return out
  }
}
