// Screen Capture's four actions run by Olm.app, step 7.11 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CAPTURE.md, sent by Hammerspoon as olm://capture?do=<action> once the key's leader is
// released, while migration.toml's serves names capture. The chain of backends, tried in the order
// settings.toml's capture.providers names, each read on every press.

import Foundation

public final class Capture: @unchecked Sendable {
  public static let id = "capture"
  public static let actions = ["ocrArea", "captureArea", "captureAreaClipboard", "recordArea"]

  let system: CPSystem
  /// The person's order, read on every press, nil for none.
  let names: () -> [String]?
  let log: (String) -> Void
  /// Each backend's last reason, so a reason is logged when it changes and once more when it goes.
  private var lastReason: [String: String] = [:]
  private let lock = NSLock()

  public init(system: CPSystem = CPLiveSystem(), names: @escaping () -> [String]?,
              log: @escaping (String) -> Void = { NSLog("Olm capture: %@", $0) }) {
    self.system = system
    self.names = names
    self.log = log
  }

  /// Why a backend stands aside now, nil when it is usable.
  func reason(_ provider: String) -> String? {
    switch provider {
    case "macshot":
      let id = CPModel.macshotBundleID
      let installed = system.installed(id)
      return CPModel.macshotReason(CPMacshotState(installed: installed,
        handler: installed ? system.handler(CPModel.macshotScheme) : nil,
        running: installed && system.running(id), open: installed && system.canOpen()))
    case "macocr": return system.ocrTool() == nil ? "not installed" : nil
    default: return nil
    }
  }

  /// Runs an action through the chain, the first backend that supports it, is usable and starts
  /// handling it. Answers the backend that did, nil for none.
  @discardableResult public func run(_ action: String) -> String? {
    lock.lock()
    defer { lock.unlock() }
    let (chain, unknown) = CPModel.chain(names())
    for name in unknown { log("no capture provider answers to '\(name)'") }
    for provider in chain where CPModel.supports(provider, action) {
      if let reason = reason(provider) {
        if lastReason[provider] != reason {
          log("\(provider) unavailable, \(reason)")
          lastReason[provider] = reason
        }
        continue
      }
      if lastReason.removeValue(forKey: provider) != nil { log("\(provider) available") }
      if trigger(provider, action) { return provider }
    }
    log("no provider handled action '\(action)'")
    return nil
  }

  private func trigger(_ provider: String, _ action: String) -> Bool {
    switch provider {
    case "macshot": return CPModel.url(action).map(system.openInBackground) ?? false
    case "native": return CPModel.chord(action).map(system.keystroke) ?? false
    case "macocr": return system.ocrTool().map(system.launch) ?? false
    default: return false
    }
  }
}
