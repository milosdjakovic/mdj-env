// The Olm Keys page in the app's launcher, step 9.2c2b of docs/PLAN-STANDALONE.md. lib/keypage.lua's
// presentation: the launcher's Olm Keys row pushes it in place, Back first and pinned, then one read
// only row per key the keymap binds, the words OlmKeys' KeyPage works out. A key row does nothing when
// chosen, so the page never closes under a person reading it, and Back or Backspace on the empty field
// gives the launcher back. The keymap is fixed for the load, so the rows are asked once per open.

import Foundation
import OlmKit
import OlmKeys

public actor KeysList: ListSource {
  public static let id = "keys"
  public nonisolated let manifest = Manifest(name: KeysList.id, title: "Olm Keys")
  /// The page's rows, asked at each open, KeyPage.rows over the app's own entries.
  private let rowsNow: @Sendable () async -> [KeyPage.Row]
  private var shown: [Row] = []

  public init(rows: @escaping @Sendable () async -> [KeyPage.Row]) {
    rowsNow = rows
  }

  /// The launcher's own icons, as the Lua page carries the launcher's name.
  static func row(_ r: KeyPage.Row, at i: Int) -> Row {
    let icon = CatalogIcons.icon("launcher", r.icon)
    if r.back { return Row(key: "back", title: r.title, icon: icon, pinned: true) }
    return Row(key: "key:\(i)", title: r.title, subtitle: r.subtitle ?? "", icon: icon,
      keywords: r.keywords.map { [$0] } ?? [])
  }

  public func open(query: String) async -> Level {
    shown = await rowsNow().enumerated().map { Self.row($1, at: $0) }
    return Level(placeholder: "Olm Keys")
  }

  public func rows(_ query: Query) async throws -> RowsAnswer { RowsAnswer(rows: shown) }

  public func choose(_ pick: Pick) async -> [Effect] {
    pick.key == "back" ? [.pop] : []
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func close() async { shown = [] }
}
