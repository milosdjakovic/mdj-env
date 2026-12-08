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
}
