// When holding a leader of modifiers shows its cheat sheet, step 8.6e1 of docs/PLAN-STANDALONE.md,
// lib/leader/triggers/modifier.lua's reveal ported. When the real modifiers held become exactly one
// leader's set it arms that leader's hold delay, and when the delay passes with the set unchanged
// and no key pressed the sheet shows. Any key down, or any change of the set, takes it down. A change
// of fn or Caps Lock alone leaves the counted set as it was, which is no change. While a sheet is up
// a poll of the live modifiers takes it down when the set is no longer held, since a tap can miss
// the event that ended the hold.
//
// Pure: it is handed what was heard and the clock's ticks and answers what to do, so the app owns the
// timers, the screen and the bridge and this owns the rule alone.

import Foundation

public struct SheetHold {
  public enum Effect: Equatable {
    /// Start the hold delay for this leader, the arm the app times. A later arm replaces it.
    case arm(String)
    /// Stop a delay that is running.
    case disarm
    /// Show this leader's sheet.
    case show(String)
    /// Take down the sheet this put up.
    case hide
  }

  /// Every leader with a sheet the app shows, by name, and the set of real modifiers it is held as.
  public var leaders: [String: Set<Mod>]
  /// The set last heard, nil until the first flags event or after a poll found it stale.
  public private(set) var lastSet: Set<Mod>?
  /// The leader whose delay is running.
  public private(set) var armed: String?
  /// The leader whose sheet is up.
  public private(set) var shown: String?

  public init(leaders: [String: Set<Mod>]) {
    self.leaders = leaders
  }

  /// The leader held as exactly this set, nil for none.
  public func leader(for mods: Set<Mod>) -> String? {
    guard !mods.isEmpty else { return nil }
    return leaders.keys.sorted().first { leaders[$0] == mods }
  }

  /// The modifiers changed, read off a flags event.
  public mutating func flags(_ mods: Set<Mod>) -> [Effect] {
    if mods == lastSet { return [] }
    lastSet = mods
    var out = stop()
    if let name = leader(for: mods) {
      armed = name
      out.append(.arm(name))
    }
    return out
  }

  /// A key went down, which ends any hold.
  public mutating func keyDown() -> [Effect] { stop() }

  /// The armed delay passed. live is the set held now, read at the moment, and allowed whether the
  /// sheet may show, no list being open.
  public mutating func fired(_ name: String, live: Set<Mod>, allowed: Bool) -> [Effect] {
    guard armed == name else { return [] }
    armed = nil
    guard allowed, leaders[name] == live, shown == nil else { return [] }
    shown = name
    return [.show(name)]
  }

  /// The poll while a sheet is up, with the set held now.
  public mutating func poll(live: Set<Mod>) -> [Effect] {
    guard let name = shown, leaders[name] != live else { return [] }
    // The tap missed the change that ended the hold, so the set it last saw is stale, and forgetting
    // it lets the next press arm again even when it arrives as one event.
    lastSet = nil
    shown = nil
    return [.hide]
  }

  /// The sheet was taken down by something else, an action that hides every overlay.
  public mutating func dropped() { shown = nil }

  private mutating func stop() -> [Effect] {
    var out: [Effect] = []
    if armed != nil {
      armed = nil
      out.append(.disarm)
    }
    if shown != nil {
      shown = nil
      out.append(.hide)
    }
    return out
  }
}
