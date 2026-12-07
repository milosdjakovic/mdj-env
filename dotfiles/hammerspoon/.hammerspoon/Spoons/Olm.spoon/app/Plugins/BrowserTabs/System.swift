// What Browser tabs asks of the machine, step 7.10c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BROWSERTABS.md, behind BTSystem so olm-fixtures drives the list over a stand-in.
//
// The browsers are scripted through osascript children running the JXA in plugins/browsertabs/scripts,
// which the bundle carries, so macOS attributes each Apple Event to Olm.app, its responsible process,
// and asks Olm.app's grant. Each run is bounded, so a browser that hangs costs its own listing and no
// other. The permission is read in process with AEDeterminePermissionToAutomateTarget, which never
// prompts unless asked to. A window is found and focused through Accessibility by its window number,
// the number hs.window:id() stands on. plugins/browsertabs/AGENTS.md has why each step is shaped so.

import AppKit
import ApplicationServices
import Foundation

// The window number behind an Accessibility window, the private call hs.window:id() stands on.
@_silgen_name("_AXUIElementGetWindow")
private func btWindowNumber(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

/// What a script run answered.
public struct BTRun: Sendable, Equatable {
  public var status: Int32
  public var out: String
  public var err: String
  public init(status: Int32, out: String, err: String) {
    self.status = status
    self.out = out
    self.err = err
  }
}

public protocol BTSystem: Sendable {
  func installed(_ bundleID: String) -> Bool
  func running(_ bundleID: String) -> Bool
  /// Runs a script of the bundle's scripts folder, the prelude before it, with its arguments.
  func script(_ name: String, _ args: [String]) async -> BTRun
  /// The Automation permission's status for Olm.app over a browser, asking macOS when ask is set.
  func permission(_ bundleID: String, ask: Bool) async -> Int
  /// Focuses the window choose picks among the browser's windows, each its number and title, and
  /// answers whether one was focused.
  func focusWindow(_ bundleID: String, choose: @Sendable ([(id: String, title: String)]) -> Int?) -> Bool
  /// Brings the browser forward, the window macOS chooses.
  func activate(_ bundleID: String)
  func frontmost() -> String?
}

public struct BTLiveSystem: BTSystem {
  /// The folder holding prelude.js and each browser's scripts.
  let scripts: URL
  /// How long a script may run before it is stopped.
  let bound: Double

  public init(scripts: URL, bound: Double = 10) {
    self.scripts = scripts
    self.bound = bound
  }

  public func installed(_ bundleID: String) -> Bool {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
  }

  public func running(_ bundleID: String) -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
  }

  public func script(_ name: String, _ args: [String]) async -> BTRun {
    guard let prelude = try? String(contentsOf: scripts.appendingPathComponent("prelude.js"), encoding: .utf8),
          let source = try? String(contentsOf: scripts.appendingPathComponent(name), encoding: .utf8) else {
      return BTRun(status: -1, out: "", err: "the script \(name) is not in the bundle")
    }
    let bound = bound
    return await Task.detached { Self.run(["-l", "JavaScript", "-e", prelude + "\n" + source] + args, bound: bound) }.value
  }

  /// osascript with arguments and no shell, both pipes read as it writes, since a listing can be more
  /// than a pipe holds, and stopped after bound seconds.
  static func run(_ args: [String], bound: Double) -> BTRun {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = args
    let out = Pipe(), err = Pipe()
    p.standardOutput = out
    p.standardError = err
    do { try p.run() } catch {
      return BTRun(status: -1, out: "", err: "osascript did not run, \(error)")
    }
    let group = DispatchGroup()
    nonisolated(unsafe) var outData = Data(), errData = Data()
    group.enter()
    DispatchQueue.global().async { outData = out.fileHandleForReading.readDataToEndOfFile(); group.leave() }
    group.enter()
    DispatchQueue.global().async { errData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
    let stop = DispatchWorkItem { if p.isRunning { p.terminate() } }
    DispatchQueue.global().asyncAfter(deadline: .now() + bound, execute: stop)
    group.wait()
    p.waitUntilExit()
    stop.cancel()
    let said = String(decoding: errData, as: UTF8.self)
    let status = p.terminationReason == .uncaughtSignal ? Int32(-2) : p.terminationStatus
    return BTRun(status: status, out: String(decoding: outData, as: UTF8.self),
      err: status == -2 ? "the browser did not answer within \(Int(bound)) seconds" : said)
  }

  public func permission(_ bundleID: String, ask: Bool) async -> Int {
    // Asking waits for the person, so it never runs on the actor's thread or the main thread.
    await Task.detached {
      var target = AEAddressDesc()
      let bytes = Array(bundleID.utf8)
      let made: OSErr = bytes.withUnsafeBytes { AECreateDesc(typeApplicationBundleID, $0.baseAddress, $0.count, &target) }
      guard made == noErr else { return 1 }
      let status = AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, ask)
      AEDisposeDesc(&target)
      return Int(status)
    }.value
  }

  public func focusWindow(_ bundleID: String, choose: @Sendable ([(id: String, title: String)]) -> Int?) -> Bool {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return false }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 1)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value) == .success,
          let windows = value as? [AXUIElement] else { return false }
    let described = windows.map { w -> (id: String, title: String) in
      var number: CGWindowID = 0
      let id = btWindowNumber(w, &number) == .success ? String(number) : ""
      var title: CFTypeRef?
      AXUIElementCopyAttributeValue(w, kAXTitleAttribute as CFString, &title)
      return (id, title as? String ?? "")
    }
    guard let index = choose(described), windows.indices.contains(index) else { return false }
    let target = windows[index]
    AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
    AXUIElementPerformAction(target, kAXRaiseAction as CFString)
    AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    return true
  }

  public func activate(_ bundleID: String) {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 1)
    AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
  }

  public func frontmost() -> String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
}
