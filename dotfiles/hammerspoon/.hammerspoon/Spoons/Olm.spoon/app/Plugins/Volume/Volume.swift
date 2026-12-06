// Volume, a core list built into Olm.app, step 7.5 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-AUDIO.md, the port of plugins/volume. One row that follows the field: a whole
// number from 0 to 100 sets the default output's volume, a level above zero unmuting, the start of
// mute or unmute does that, and anything else is an inert row saying what the field takes, so Return
// never applies a bad value. The field is a value and not a search, so the list ranks nothing, and it
// is as tall as its one row.

import AudioPlugin
import Foundation
import OlmKit

public actor Volume: ListSource {
  public static let id = "volume"
  public nonisolated let manifest = Manifest(name: Volume.id, title: "Volume")

  /// The Lua manifest's icons, their sf entries.
  static let symbols = ["muted": "speaker.slash", "quiet": "speaker.wave.1", "loud": "speaker.wave.3",
    "warn": "exclamationmark.triangle"]

  let system: any AUSystem

  public init(system: any AUSystem = AUCoreAudio()) { self.system = system }

  /// The default output, read on every call, since headphones or a display can take over.
  func device() -> VODevice? { system.output().map { VODevice(name: $0.name, volume: $0.volume, muted: $0.muted) } }

  public func open(query: String) async -> Level {
    Level(placeholder: VOModel.placeholder, ranking: .source, fit: true)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let r = VOModel.row(query.text, device())
    return RowsAnswer(rows: [Row(key: r.id, title: r.title, subtitle: r.subtitle,
      icon: .symbol(Self.symbols[r.icon] ?? Self.symbols["warn"]!), inert: !r.enabled)], fit: true)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    let dev = device()
    guard VOModel.level(dev?.volume) != nil else { return [] }
    let r = VOModel.row(pick.query, dev)
    guard r.enabled, r.id == pick.key else { return [] }
    for step in VOModel.steps(id: r.id, level: r.level) {
      switch step {
      case .volume(let n): system.setVolume(n)
      case .mute(let on): system.setMuted(on)
      }
    }
    return [.hide]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  public func actions(on pick: Pick) async -> [String: String]? { [:] }
  public func close() async {}
}
