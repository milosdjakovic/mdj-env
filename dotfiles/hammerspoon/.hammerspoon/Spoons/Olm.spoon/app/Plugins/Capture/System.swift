// What Screen Capture asks of the machine, step 7.11 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CAPTURE.md, behind CPSystem so olm-fixtures drives the chain over a stand-in.

import AppKit
import CoreGraphics
import Foundation
import Vision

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
  /// Whether Olm.app may read the screen, Screen Recording, asked of macOS without a prompt.
  func screenAllowed() -> Bool
  /// Asks macOS for Screen Recording, which prompts once and lists Olm.app in System Settings.
  func askScreen()
  /// Lets the person drag a region with macOS's own selection, the image of it, nil when cancelled.
  func selectArea() async -> URL?
  /// The whole screen as a picture, nil when it could not be read, for the check.
  func wholeScreen() async -> URL?
  /// Keeps the last picture read, replacing the one before, so a run that found nothing can be seen.
  func keep(_ image: URL)
  /// The lines of text Vision reads in an image, top to bottom, nil when it could not read it.
  func recognize(_ image: URL) -> [String]?
  /// Puts text on the clipboard.
  func copy(_ text: String)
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

  public func screenAllowed() -> Bool { CGPreflightScreenCaptureAccess() }

  public func askScreen() { _ = CGRequestScreenCaptureAccess() }

  public func selectArea() async -> URL? { await Self.screencapture(["-i", "-x"]) }

  public func wholeScreen() async -> URL? { await Self.screencapture(["-x", "-m"]) }

  /// screencapture with these arguments into a new file, no sound, waited for off the main thread. An
  /// interactive selection left with Escape leaves no file, which is how a cancel reads.
  static func screencapture(_ args: [String]) async -> URL? {
    let out = FileManager.default.temporaryDirectory.appendingPathComponent("olm-ocr-\(UUID().uuidString).png")
    await Task.detached {
      let p = Process()
      p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
      p.arguments = args + [out.path]
      p.standardOutput = FileHandle.nullDevice
      p.standardError = FileHandle.nullDevice
      guard (try? p.run()) != nil else { return }
      p.waitUntilExit()
    }.value
    return FileManager.default.fileExists(atPath: out.path) ? out : nil
  }

  public func keep(_ image: URL) {
    let fm = FileManager.default
    let last = fm.homeDirectoryForCurrentUser.appendingPathComponent(".olm/log/capture-last.png")
    try? fm.removeItem(at: last)
    if (try? fm.moveItem(at: image, to: last)) == nil { try? fm.removeItem(at: image) }
  }

  public func recognize(_ image: URL) -> [String]? {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    guard (try? VNImageRequestHandler(url: image).perform([request])) != nil else { return nil }
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
  }

  public func copy(_ text: String) {
    DispatchQueue.main.async {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
  }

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
