// Screen Capture's pure half, the port of plugins/capture/model.lua, step 7.11 of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CAPTURE.md, held to test/fixtures/capture/model.json.

import Foundation

/// A native shortcut, the modifiers by Hammerspoon's names and the key.
public struct CPChord: Sendable, Equatable {
  public var mods: [String]
  public var key: String
}

/// What macshot's usability is read from.
public struct CPMacshotState: Sendable, Equatable {
  public var installed: Bool
  /// The bundle id owning the scheme, nil for none.
  public var handler: String?
  public var running: Bool
  public var open: Bool
  public init(installed: Bool, handler: String?, running: Bool, open: Bool) {
    self.installed = installed
    self.handler = handler
    self.running = running
    self.open = open
  }
}

public enum CPModel {
  public static let shipped = ["macshot", "native", "macocr"]
  public static let macshotBundleID = "com.sw33tlie.macshot.macshot"
  public static let macshotScheme = "macshot"

  static let urls = [
    "captureArea": "macshot://capture",
    "captureAreaClipboard": "macshot://quick-capture",
    "recordArea": "macshot://record",
  ]
  static let chords = [
    "captureArea": CPChord(mods: ["cmd", "shift"], key: "4"),
    "captureAreaClipboard": CPChord(mods: ["cmd", "ctrl", "shift"], key: "4"),
    "recordArea": CPChord(mods: ["cmd", "shift"], key: "5"),
  ]
  static let supported: [String: Set<String>] = [
    "macshot": Set(urls.keys), "native": Set(chords.keys), "macocr": ["ocrArea"],
  ]

  /// The names a backend answers to in the person's order, and the ones nothing answers to. None
  /// given, or none known, is the shipped order.
  public static func chain(_ names: [String]?) -> (chain: [String], unknown: [String]) {
    var chain: [String] = [], unknown: [String] = []
    for name in names ?? [] {
      if supported[name] != nil { chain.append(name) } else { unknown.append(name) }
    }
    return (chain.isEmpty ? shipped : chain, unknown)
  }

  public static func supports(_ provider: String, _ action: String) -> Bool {
    supported[provider]?.contains(action) ?? false
  }

  public static func url(_ action: String) -> String? { urls[action] }

  public static func chord(_ action: String) -> CPChord? { chords[action] }

  /// Nil when macshot is usable, else why not, in the Lua's words.
  public static func macshotReason(_ s: CPMacshotState) -> String? {
    if !s.installed { return "not installed" }
    guard let handler = s.handler else {
      return macshotScheme + ":// URLs not available (enable the URL scheme in macshot settings)"
    }
    if handler.lowercased() != macshotBundleID.lowercased() {
      return "the " + macshotScheme + ":// scheme is handled by " + handler + ", not macshot"
    }
    if !s.running { return "not running" }
    if !s.open { return "open is not resolved, so the url cannot be delivered in the background" }
    return nil
  }

  /// The first backend in the chain that supports the action and has no reason to stand aside.
  public static func pick(_ action: String, _ chain: [String], _ reasons: [String: String]) -> String? {
    chain.first { supports($0, action) && reasons[$0] == nil }
  }
}
