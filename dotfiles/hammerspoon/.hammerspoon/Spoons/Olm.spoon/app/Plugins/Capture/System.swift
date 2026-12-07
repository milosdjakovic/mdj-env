// What Screen Capture asks of the machine, step 7.11 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CAPTURE.md, behind CPSystem so olm-fixtures drives the chain over a stand-in.

import AppKit
import CoreGraphics
import Foundation

public protocol CPSystem: Sendable {
  func installed(_ bundleID: String) -> Bool
  func running(_ bundleID: String) -> Bool
  /// The bundle id Launch Services opens a scheme's URLs with, nil for none.
  func handler(_ scheme: String) -> String?
  /// Whether /usr/bin/open is there to send a URL in the background.
  func canOpen() -> Bool
  /// Sends a URL through open -g, so its app is not brought forward. False when it did not start.
  func openInBackground(_ url: String) -> Bool
  /// Posts a shortcut to the system, as hs.eventtap.keyStroke does.
  func keystroke(_ chord: CPChord) -> Bool
  /// The ocr tool, nil where it is not installed.
  func ocrTool() -> String?
  /// Runs a tool with no arguments, not waited on. False when it did not start.
  func launch(_ path: String) -> Bool
}

public struct CPLiveSystem: CPSystem {
  public init() {}

  public func installed(_ bundleID: String) -> Bool {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
  }

  public func running(_ bundleID: String) -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
  }

  public func handler(_ scheme: String) -> String? {
    guard let url = URL(string: scheme + "://"),
      let app = NSWorkspace.shared.urlForApplication(toOpen: url) else { return nil }
    return Bundle(url: app)?.bundleIdentifier
  }

  static let open = "/usr/bin/open"

  public func canOpen() -> Bool { FileManager.default.isExecutableFile(atPath: Self.open) }

  public func openInBackground(_ url: String) -> Bool { Self.start(Self.open, ["-g", url]) }

  /// Hammerspoon's names for the modifiers, as Core Graphics flags.
  static let flags: [String: CGEventFlags] = [
    "cmd": .maskCommand, "shift": .maskShift, "ctrl": .maskControl, "alt": .maskAlternate,
  ]
  /// The keys the native shortcuts use, by their virtual key code.
  static let codes: [String: CGKeyCode] = ["4": 21, "5": 23]

  public func keystroke(_ chord: CPChord) -> Bool {
    guard let code = Self.codes[chord.key] else { return false }
    let flags = chord.mods.reduce(CGEventFlags()) { $0.union(Self.flags[$1] ?? []) }
    let source = CGEventSource(stateID: .combinedSessionState)
    guard let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
      let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false) else { return false }
    down.flags = flags
    up.flags = flags
    // To the system and never an app, since the screenshot shortcuts are the system's own.
    down.post(tap: .cghidEventTap)
    up.post(tap: .cghidEventTap)
    return true
  }

  public func ocrTool() -> String? {
    // Where Hammerspoon's resolver finds Homebrew's tools, as display profiles finds displayplacer.
    for dir in ["/opt/homebrew/bin", "/usr/local/bin"] {
      let path = dir + "/" + "ocr"
      if FileManager.default.isExecutableFile(atPath: path) { return path }
    }
    return nil
  }

  public func launch(_ path: String) -> Bool { Self.start(path, []) }

  /// A child with arguments and no shell, its pipes left alone, not waited on.
  static func start(_ path: String, _ args: [String]) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return false }
    return true
  }
}
