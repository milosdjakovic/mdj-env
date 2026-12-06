// The Audio list's pure half, the port of plugins/audio/model.lua, step 7.5a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md, held to test/fixtures/audio/model.json.

import Foundation

/// A device as CoreAudio names it.
public struct AUDevice: Sendable, Equatable {
  public var uid: String
  public var name: String
  public init(uid: String, name: String) {
    self.uid = uid
    self.name = name
  }
}

/// A device on one side of the list.
public struct AUEntry: Sendable, Equatable {
  public var uid: String
  public var name: String
  /// output or input.
  public var kind: String
  public var current: Bool
  public init(uid: String, name: String, kind: String, current: Bool) {
    self.uid = uid
    self.name = name
    self.kind = kind
    self.current = current
  }
}

/// One row as the model words it, the inert one when there are no devices.
public struct AURow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var chosen: Bool
  public var filterText: String?
  public var kind: String?
  public var uid: String?
  public var none: Bool
}

public enum AUModel {
  public static let placeholder = "Search audio devices"

  /// A name's bytes lowered as Lua's string.lower lowers them, ASCII only, so the two sort alike.
  static func lowered(_ s: String) -> [UInt8] { s.utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 } }

  /// One side's devices, the one in use first, then the rest by name, a tie by uid.
  public static func side(_ devices: [AUDevice], current: String?, kind: String) -> [AUEntry] {
    devices.map { AUEntry(uid: $0.uid, name: $0.name, kind: kind, current: current != nil && $0.uid == current) }
      .sorted { a, b in
        if a.current != b.current { return a.current }
        let la = lowered(a.name), lb = lowered(b.name)
        if la != lb { return la.lexicographicallyPrecedes(lb) }
        return Array(a.uid.utf8).lexicographicallyPrecedes(Array(b.uid.utf8))
      }
  }

  /// Outputs first, then inputs.
  public static func list(outputs: [AUDevice], inputs: [AUDevice], currentOutput: String?, currentInput: String?) -> [AUEntry] {
    side(outputs, current: currentOutput, kind: "output") + side(inputs, current: currentInput, kind: "input")
  }

  public static func rows(_ list: [AUEntry]) -> [AURow] {
    if list.isEmpty {
      return [AURow(title: "No audio devices", subtitle: "CoreAudio reported none", icon: "warn", chosen: false,
        filterText: nil, kind: nil, uid: nil, none: true)]
    }
    return list.map { d in
      let label = d.kind == "output" ? "Output" : "Input"
      return AURow(title: d.name, subtitle: label + (d.current ? ", in use" : ""), icon: d.kind == "output" ? "output" : "input",
        chosen: d.current, filterText: d.name + " " + label, kind: d.kind, uid: d.uid, none: false)
    }
  }
}
