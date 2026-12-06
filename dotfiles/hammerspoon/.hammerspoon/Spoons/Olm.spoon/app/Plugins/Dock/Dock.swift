// Dock, a core list built into Olm.app, step 7.6 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-DOCK.md, the port of plugins/dockautohide. A page of two rows, hiding then the
// show delay, each titled by what choosing it does. Choosing one flips it and the page stays up with
// both rows read again, so the wording is always the Dock's state now.

import Foundation
import OlmKit

public actor Dock: ListSource {
  /// The registry's name, the camelCase the Lua manifest gives.
  public static let id = "dockAutoHide"
  public nonisolated let manifest = Manifest(name: Dock.id, title: "Dock")

  /// The Lua manifest's icons, their sf entries.
  static let symbols = ["dockautohide": "dock.rectangle", "delay": "timer"]

  let system: any DKSystem

  public init(system: any DKSystem = DKDock()) { self.system = system }

  public func open(query: String) async -> Level { Level(placeholder: "Dock") }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let rows = DKModel.rows(hiding: system.hiding(), instant: system.delayInstant()).map {
      Row(key: $0.item, title: $0.title, subtitle: $0.subtitle, icon: .symbol(Self.symbols[$0.icon] ?? "dock.rectangle"))
    }
    return RowsAnswer(rows: rows)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    switch DKModel.act(pick.key, hiding: system.hiding(), instant: system.delayInstant()) {
    case .hiding(let on): await system.setHiding(on)
    case .delay(let instant): system.setDelay(instant: instant)
    case nil: return []
    }
    return [.rows(hold: true)]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  public func actions(on pick: Pick) async -> [String: String]? { [:] }
  public func close() async {}
}
