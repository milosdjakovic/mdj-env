// The Dock page's pure half, the port of plugins/dockautohide/model.lua, step 7.6a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DOCK.md, held to test/fixtures/dockautohide/model.json.

import Foundation

public struct DKRow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var icon: String
  /// hiding or delay.
  public var item: String
}

/// What choosing a row does.
public enum DKStep: Sendable, Equatable {
  case hiding(on: Bool)
  case delay(instant: Bool)
}

public enum DKModel {
  /// Whether `defaults read com.apple.dock autohide` said the Dock hides, its output holding a 1.
  public static func hidingOn(_ out: String?) -> Bool { out?.contains("1") ?? false }

  /// Whether `defaults read com.apple.dock autohide-delay` read zero, as Lua's tonumber reads it.
  public static func delayInstant(_ out: String?) -> Bool {
    guard let out else { return false }
    let t = out.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r\u{0B}\u{0C}"))
    return Double(t) == 0
  }

  public static func rows(hiding: Bool, instant: Bool) -> [DKRow] {
    [DKRow(title: hiding ? "Turn Dock Hiding Off" : "Turn Dock Hiding On", subtitle: "Applies right away",
           icon: "dockautohide", item: "hiding"),
     DKRow(title: instant ? "Restore the Default Dock Delay" : "Make the Dock Instant",
           subtitle: "Restarts the Dock to apply", icon: "delay", item: "delay")]
  }

  public static func act(_ kind: String?, hiding: Bool, instant: Bool) -> DKStep? {
    switch kind {
    case "hiding": return .hiding(on: !hiding)
    case "delay": return .delay(instant: !instant)
    default: return nil
    }
  }
}
