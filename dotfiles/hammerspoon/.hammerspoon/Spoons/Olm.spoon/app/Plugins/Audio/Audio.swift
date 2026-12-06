// Audio Devices, a core list built into Olm.app, step 7.5 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-AUDIO.md, the port of plugins/audio. Every output then every input CoreAudio
// reports, the one in use on each side wearing Olm's filled ring. Choosing a row makes it the default
// for its side and the list stays up with the ring moved, so an output and an input can both be set
// in one visit. A paired Bluetooth device that is not connected is not listed, since CoreAudio has
// nothing to route sound to until it connects.

import Foundation
import OlmKit

public actor Audio: ListSource {
  public static let id = "audio"
  public nonisolated let manifest = Manifest(name: Audio.id, title: "Audio Devices")

  /// The Lua manifest's icons, their sf entries, and Olm's ring for the device in use.
  static let symbols = ["output": "speaker.wave.3", "input": "mic", "warn": "exclamationmark.triangle"]
  static let chosen = "circle.inset.filled"

  let system: any AUSystem
  private var held: [AUEntry] = []

  public init(system: any AUSystem = AUCoreAudio()) { self.system = system }

  func read() {
    held = AUModel.list(outputs: system.outputs(), inputs: system.inputs(),
      currentOutput: system.current(output: true), currentInput: system.current(output: false))
  }

  static func key(_ kind: String, _ uid: String) -> String { kind + ":" + uid }

  static func row(_ r: AURow) -> Row {
    let icon: Icon = .symbol(r.chosen ? chosen : symbols[r.icon] ?? symbols["warn"]!)
    guard !r.none, let kind = r.kind, let uid = r.uid else {
      return Row(key: "none", title: r.title, subtitle: r.subtitle, icon: icon, pinned: true, inert: true)
    }
    return Row(key: key(kind, uid), title: r.title, subtitle: r.subtitle, icon: icon, filterText: r.filterText)
  }

  public func open(query: String) async -> Level {
    read()
    return Level(placeholder: AUModel.placeholder)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    RowsAnswer(rows: AUModel.rows(held).map(Self.row))
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let d = held.first(where: { Self.key($0.kind, $0.uid) == pick.key }) else { return [] }
    _ = system.setDefault(d.uid, output: d.kind == "output")
    read()
    return [.rows(hold: true)]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  public func actions(on pick: Pick) async -> [String: String]? { [:] }

  /// Nothing to let go of, the devices read afresh on the next open.
  public func close() async {}
}
