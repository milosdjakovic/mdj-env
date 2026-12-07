// Screen Capture's four actions run by Olm.app, step 7.11 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CAPTURE.md, sent by Hammerspoon as olm://capture?do=<action> once the key's leader is
// released, while migration.toml's serves names capture. The chain of backends, tried in the order
// settings.toml's capture.providers names, each read on every press.
//
// OCR is the app's own, macOS's area selection read by Vision and copied, so it needs no ocr tool and
// is always usable here, asked by Milos on 2026-12-07 after the tool, run as Olm.app's child, did not
// work. It needs Screen Recording for Olm.app, asked for and said when it is missing. Every outcome is
// said on Olm's toast, since a capture that quietly does nothing reads as a broken key.

import Foundation

public final class Capture: @unchecked Sendable {
  public static let id = "capture"
  public static let actions = ["ocrArea", "captureArea", "captureAreaClipboard", "recordArea"]

  let system: CPSystem
  /// The person's order, read on every press, nil for none.
  let names: () -> [String]?
  let log: (String) -> Void
  /// A line for the person, on Olm's message toast.
  let say: (String) -> Void
  /// Each backend's last reason, so a reason is logged when it changes and once more when it goes.
  private var lastReason: [String: String] = [:]
  private let lock = NSLock()

  public init(system: CPSystem = CPLiveSystem(), names: @escaping () -> [String]?,
              log: @escaping (String) -> Void = { NSLog("Olm capture: %@", $0) },
              say: @escaping (String) -> Void = { _ in }) {
    self.system = system
    self.names = names
    self.log = log
    self.say = say
  }

  /// The words said when Olm.app may not read the screen.
  public static let screenDenied =
    "OCR needs Screen Recording for Olm. Turn Olm on in Privacy & Security, Screen & System Audio Recording, then reopen Olm"
  /// Where a run of the app's OCR is, for the checks to wait on.
  public private(set) var ocrRuns: Task<Void, Never>?

  /// Why a backend stands aside now, nil when it is usable.
  func reason(_ provider: String) -> String? {
    switch provider {
    case "macshot":
      let id = CPModel.macshotBundleID
      let installed = system.installed(id)
      return CPModel.macshotReason(CPMacshotState(installed: installed,
        handler: installed ? system.handler(CPModel.macshotScheme) : nil,
        running: installed && system.running(id), open: installed && system.canOpen()))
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
    say("Nothing could run \(Self.words[action] ?? action), Olm's log says why")
    return nil
  }

  static let words = ["ocrArea": "OCR", "captureArea": "a screenshot", "captureAreaClipboard": "a screenshot",
                       "recordArea": "a recording"]

  /// The app's own OCR, started and not waited on: the area, its text read and copied, each outcome said.
  private func ocr() -> Bool {
    guard system.screenAllowed() else {
      log("macocr, Screen Recording not given to Olm")
      system.askScreen()
      say(Self.screenDenied)
      return true
    }
    let system = system, say = say, log = log
    log("macocr, area selection started")
    ocrRuns = Task.detached {
      guard let image = await system.selectArea() else { log("macocr, no area chosen"); return }
      defer { system.keep(image) }
      guard let lines = system.recognize(image) else {
        log("macocr, Vision could not read the selection")
        say("OCR could not read that area")
        return
      }
      if lines.isEmpty {
        log("macocr, no text in the area, the picture is kept as capture-last.png in Olm's log folder")
        say("No text found in that area")
        return
      }
      let text = lines.joined(separator: "\n")
      system.copy(text)
      log("macocr, \(lines.count) line(s), \(text.count) character(s) copied")
      say(text.count == 1 ? "Text copied, 1 character" : "Text copied, \(text.count) characters")
    }
    return true
  }

  /// A check run with nothing on screen, the whole screen read the way the area is, logged and never
  /// copied or said: whether Olm may read the screen, and how many lines Vision found on it. A screen
  /// macOS hands over as wallpaper alone, which it does where the grant is not in force, reads none.
  public func check() {
    let system = system, log = log
    log("check, Screen Recording preflight \(system.screenAllowed() ? "given" : "not given")")
    ocrRuns = Task.detached {
      guard let image = await system.wholeScreen() else { log("check, the screen could not be read"); return }
      defer { system.keep(image) }
      let lines = system.recognize(image)
      log("check, \(lines.map { "\($0.count) line(s)" } ?? "Vision could not read it") on the screen")
    }
  }

  private func trigger(_ provider: String, _ action: String) -> Bool {
    switch provider {
    case "macshot": return CPModel.url(action).map(system.openInBackground) ?? false
    case "native": return CPModel.chord(action).map(system.keystroke) ?? false
    case "macocr": return ocr()
    default: return false
    }
  }
}
