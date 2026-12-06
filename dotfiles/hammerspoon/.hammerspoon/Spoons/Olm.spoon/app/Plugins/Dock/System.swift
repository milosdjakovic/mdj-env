// The Dock's two settings, read and written through its preferences domain, step 7.6 of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DOCK.md. Behind DKSystem, so olm-fixtures drives the
// page over a stand-in.
//
// Hiding is told to the running Dock through System Events, the one lever it has, and when macOS
// refuses Olm.app that Apple Event the Dock is restarted instead, so the written preference still
// shows. The delay has no lever, so it always restarts the Dock. plugins/dockautohide/AGENTS.md has
// the measurements behind both.

import Foundation

public protocol DKSystem: Sendable {
  func hiding() -> Bool
  func delayInstant() -> Bool
  /// Writes hiding and makes the running Dock show it.
  func setHiding(_ on: Bool) async
  /// Writes the delay as zero, or removes it for the default, and restarts the Dock.
  func setDelay(instant: Bool)
}

public struct DKDock: DKSystem {
  public init() {}

  static var domain: CFString { "com.apple.dock" as CFString }

  static func read(_ key: String) -> Any? {
    CFPreferencesAppSynchronize(domain)
    return CFPreferencesCopyAppValue(key as CFString, domain)
  }

  static func write(_ key: String, _ value: CFPropertyList?) {
    CFPreferencesSetAppValue(key as CFString, value, domain)
    CFPreferencesAppSynchronize(domain)
  }

  public func hiding() -> Bool { (Self.read("autohide") as? NSNumber)?.boolValue ?? false }

  public func delayInstant() -> Bool { (Self.read("autohide-delay") as? NSNumber)?.doubleValue == 0 }

  public func setHiding(_ on: Bool) async {
    Self.write("autohide", on as CFBoolean)
    // Through osascript as a child, so the app stays responsive while macOS asks, once, whether Olm
    // may control System Events. macOS asks on Olm.app's behalf, its responsible process.
    let told = await Task.detached { () -> Bool in
      Self.run("/usr/bin/osascript", ["-e", "tell application \"System Events\" to tell dock preferences to set autohide to \(on)"])
    }.value
    if !told {
      NSLog("Olm dock: System Events did not take the change, restarting the Dock")
      Self.restart()
    }
  }

  public func setDelay(instant: Bool) {
    Self.write("autohide-delay", instant ? (0 as NSNumber) : nil)
    Self.restart()
  }

  /// The Dock relaunches at once, as any agent does after killall, and reads its preferences again.
  static func restart() { _ = run("/usr/bin/killall", ["Dock"]) }

  /// Runs a tool with arguments and no shell, true when it exits zero.
  @discardableResult
  static func run(_ tool: String, _ args: [String]) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: tool)
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run(); p.waitUntilExit() } catch {
      NSLog("Olm dock: %@ did not run, %@", tool, String(describing: error))
      return false
    }
    return p.terminationStatus == 0
  }
}
