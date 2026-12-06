// The Volume field's pure half, the port of plugins/volume/model.lua, step 7.5a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md, held to test/fixtures/volume/model.json.

import Foundation

/// The default output as the model reads it, volume nil where it has no volume control.
public struct VODevice: Sendable, Equatable {
  public var name: String
  public var volume: Double?
  public var muted: Bool
  public init(name: String, volume: Double?, muted: Bool) {
    self.name = name
    self.volume = volume
    self.muted = muted
  }
}

/// The one row a typed value means.
public struct VORow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var enabled: Bool
  /// set, mute, unmute or none.
  public var id: String
  public var level: Int?
}

/// What choosing a row does, in order.
public enum VOStep: Sendable, Equatable {
  case volume(Int)
  case mute(Bool)
}

public enum VOModel {
  public static let accepts = "Type a number from 0 to 100, mute, or unmute"
  public static let placeholder = "Volume"

  /// The level rounded to a whole percentage, nil with no volume control.
  public static func level(_ v: Double?) -> Int? {
    guard let v, v.isFinite else { return nil }
    return Int((v + 0.5).rounded(.down))
  }

  /// Lua's %s, ASCII space and the five controls after tab.
  static func trimmed(_ s: String) -> String {
    let space: Set<UInt8> = [9, 10, 11, 12, 13, 32]
    let b = Array(s.utf8)
    guard let first = b.firstIndex(where: { !space.contains($0) }), let last = b.lastIndex(where: { !space.contains($0) }) else { return "" }
    return String(decoding: b[first...last], as: UTF8.self)
  }

  static func digits(_ b: ArraySlice<UInt8>) -> Bool { b.allSatisfy { $0 >= 48 && $0 <= 57 } }

  public static func row(_ query: String, _ dev: VODevice?) -> VORow {
    guard let dev else {
      return VORow(title: "No output device", subtitle: "Choose an output in Sound settings", icon: "warn", enabled: false, id: "none")
    }
    guard let now = level(dev.volume) else {
      return VORow(title: dev.name + " has no volume control", subtitle: "Choose another output in Sound settings",
        icon: "warn", enabled: false, id: "none")
    }
    let said = "Now \(now)%" + (dev.muted ? ", muted" : "")
    func invalid(_ title: String) -> VORow {
      VORow(title: title, subtitle: said + ". " + accepts, icon: "warn", enabled: false, id: "none")
    }
    let q = trimmed(query)
    if q.isEmpty {
      return VORow(title: "Volume \(now)%" + (dev.muted ? ", muted" : ""), subtitle: accepts,
        icon: dev.muted ? "muted" : "loud", enabled: false, id: "none")
    }
    let b = Array(q.utf8)
    if digits(b[...]) {
      // A run of digits too long for an Int is above 100 all the same.
      guard let n = Int(q), n <= 100 else { return invalid(q + " is above 100") }
      return VORow(title: "Set Volume to \(n)%", subtitle: said, icon: n == 0 ? "quiet" : "loud", enabled: true, id: "set", level: n)
    }
    let word = AUModelBytes.lowered(b)
    if word.count <= 4, Array("mute".utf8.prefix(word.count)) == word {
      return VORow(title: "Mute", subtitle: said, icon: "muted", enabled: true, id: "mute")
    }
    if word.count <= 6, Array("unmute".utf8.prefix(word.count)) == word {
      return VORow(title: "Unmute", subtitle: said, icon: "loud", enabled: true, id: "unmute")
    }
    if b.count >= 2, b[0] == 45, b[1] >= 48, b[1] <= 57 { return invalid(q + " is below 0") }
    if let sep = b.firstIndex(where: { $0 == 46 || $0 == 44 }), digits(b[..<sep]), digits(b[(sep + 1)...]) {
      return invalid(q + " is not a whole number")
    }
    return invalid("Not a volume")
  }

  public static func steps(id: String?, level: Int?) -> [VOStep] {
    switch id {
    case "mute": return [.mute(true)]
    case "unmute": return [.mute(false)]
    case "set":
      guard let level, (0...100).contains(level) else { return [] }
      return level > 0 ? [.volume(level), .mute(false)] : [.volume(level)]
    default: return []
    }
  }
}

/// ASCII lowering, Lua's string.lower.
enum AUModelBytes {
  static func lowered(_ b: [UInt8]) -> [UInt8] { b.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 } }
}
