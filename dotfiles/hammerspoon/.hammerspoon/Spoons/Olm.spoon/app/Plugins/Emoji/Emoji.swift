// The Emoji & Symbol Picker, a core list built into Olm.app, step 6.6c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-EMOJI.md, the port of plugins/emoji's hammerspoon backend. Every row and every
// pick is EMModel's, held to the fixtures the Lua model records, so this file joins the dataset, the
// pick memory and the paste.
//
// - The list: every glyph of data.lua, read from the bundle's Resources/emoji/data.lua once, the
//   most used first and the rest in the dataset's order, ranked by the shared search, an emoji above
//   every symbol, a hundred rows shown.
// - Return hides the list, pastes the glyph into the app in front through Paster, whose writes are
//   marked, puts the clipboard back once the paste settles, the pasteText effect, lib/paste.lua's
//   pasteText, and remembers the pick.
// - Copy, the secondary, writes the glyph plainly, a copy the clipboard history records, as
//   hs.pasteboard.setContents is recorded on the Lua side, and remembers nothing, as there.
//
// Until the flip, step 6.6d, only olm://emoji opens this list.

import AppKit
import OlmKit

public actor Emoji: ListSource {
  public static let id = "emoji"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: "emoji", key: "recent", title: "Recent emoji",
    holds: "The emoji picked most recently, which lead the list", place: .folder("~/.olm/data/emoji"), shared: true)]
  public static let placeholder = "Search by name or keyword"
  public nonisolated let manifest = Manifest(name: Emoji.id, title: "Emoji & Symbol Picker", actions: [
    Action(id: "copySelected", title: "Copy"),
  ])

  let dataset: URL
  let memory: EMMemoryFile
  private var loaded: Loaded?

  /// The rows in the dataset's order and each glyph's place, by its bytes, since Swift calls two
  /// canonically equivalent strings equal, Å the letter and Å the Ångström sign among the dataset's
  /// six such pairs, and the Lua list shows both.
  struct Loaded {
    var rows: [Row]
    var bytes: [[UInt8]]
    var byGlyph: [[UInt8]: Int]
    func has(_ glyph: String) -> Bool { byGlyph[Array(glyph.utf8)] != nil }
  }

  /// dataset is the bundle's data.lua, memory the pick memory both sides share.
  public init(dataset: URL, memory: EMMemoryFile = EMMemoryFile()) {
    self.dataset = dataset
    self.memory = memory
  }

  /// Every row, built once, in the dataset's order.
  func load() -> Loaded {
    if let loaded { return loaded }
    var entries: [EMEntry] = []
    if let read = EMData.load(dataset) {
      entries = read.entries
      if read.skipped > 0 { NSLog("Olm emoji: %d line(s) of %@ skipped", read.skipped, dataset.path) }
    } else {
      NSLog("Olm emoji: could not read the dataset at %@", dataset.path)
    }
    var done = Loaded(rows: [], bytes: [], byGlyph: [:])
    done.rows.reserveCapacity(entries.count)
    for e in entries {
      let b = Array(e.e.utf8)
      if done.byGlyph[b] == nil { done.byGlyph[b] = done.rows.count }
      done.rows.append(Self.row(EMModel.row(e)))
      done.bytes.append(b)
    }
    if !done.rows.isEmpty { loaded = done }
    return done
  }

  static func row(_ r: EMRow) -> Row {
    Row(key: r.glyph, title: r.title, subtitle: r.subtitle ?? "", icon: .emoji(r.glyph),
      keywords: r.keywords.isEmpty ? [] : [r.keywords], names: r.names.isEmpty ? nil : r.names, tier: Double(r.tier))
  }

  public func open(query: String) async -> Level {
    Level(placeholder: Self.placeholder, rowLimit: 100)
  }

  /// Every row whatever is typed, the recents first, the shared search ranking them.
  public func rows(_ query: Query) async throws -> RowsAnswer {
    let all = load()
    let lead = EMModel.recent(memory.read()) { all.has($0) }
    guard !lead.isEmpty else { return RowsAnswer(rows: all.rows) }
    let seen = Set(lead.map { Array($0.utf8) })
    var rows = lead.compactMap { all.byGlyph[Array($0.utf8)].map { all.rows[$0] } }
    rows.reserveCapacity(all.rows.count)
    for (i, r) in all.rows.enumerated() where !seen.contains(all.bytes[i]) { rows.append(r) }
    return RowsAnswer(rows: rows)
  }

  public func prepare() async -> RowsAnswer? {
    try? await rows(Query(text: "", generation: 0))
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard load().has(pick.key) else { return [] }
    memory.pick(pick.key)
    return [.hide, .pasteText(pick.key)]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    guard action == "copySelected", load().has(pick.key) else { return [] }
    return [.hide, .copyText(pick.key)]
  }

  /// Nothing to let go of, the rows kept for the next open.
  public func close() async {}
}
