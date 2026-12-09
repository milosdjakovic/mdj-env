// What Tmux Sessions reads and does outside itself, step 9.2c4 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TMUX.md, behind a protocol so a check hands in a stand in: tmux, the terminals, and
// the one terminal choice the app keeps.

import AppKit
import Foundation
import OlmKit

public protocol TMSystem: Sendable {
  /// Where tmux is, nil where it is not installed.
  func tmux() -> String?
  /// What tmux answered for these arguments, nil where it failed or did not answer.
  func run(_ tmux: String, _ args: [String]) async -> String?
  func installed(_ bundle: String) -> Bool
  func running(_ bundle: String) -> Bool
  /// Brings a terminal forward, launching it when it is not running.
  func activate(_ bundle: String)
  /// Runs an AppleScript, nil when it went, else what it said.
  func script(_ source: String) async -> String?
  /// Runs open with these arguments, nil when it went, else what it said.
  func open(_ args: [String]) async -> String?
}

public struct TMLiveSystem: TMSystem {
  /// Seconds a tmux run or a script may take.
  static let limit: TimeInterval = 5
  public init() {}

  public func tmux() -> String? { Tool.find("tmux") }

  public func run(_ tmux: String, _ args: [String]) async -> String? {
    guard let r = await Tool.run(tmux, args, limit: Self.limit), r.ok else { return nil }
    return r.out
  }

  public func installed(_ bundle: String) -> Bool {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) != nil
  }

  public func running(_ bundle: String) -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty
  }

  public func activate(_ bundle: String) {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return }
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    NSWorkspace.shared.openApplication(at: url, configuration: config)
  }

  public func script(_ source: String) async -> String? {
    guard let r = await Tool.run("/usr/bin/osascript", ["-e", source], limit: Self.limit) else {
      return "the terminal did not answer within \(Int(Self.limit)) seconds"
    }
    return r.ok ? nil : (r.err.isEmpty ? "the terminal refused the script" : r.err.trimmingCharacters(in: .whitespacesAndNewlines))
  }

  public func open(_ args: [String]) async -> String? {
    guard let r = await Tool.run("/usr/bin/open", args, limit: Self.limit) else { return "open did not answer" }
    return r.ok ? nil : (r.err.isEmpty ? "open failed" : r.err.trimmingCharacters(in: .whitespacesAndNewlines))
  }
}

/// The terminal a fresh attach opens into, ~/.olm/data/tmuxSessions/terminal.json, the app's own,
/// since Hammerspoon keeps its choice in hs.settings, which the app never reads.
public final class TMTerminalFile: @unchecked Sendable {
  public let url: URL
  private let lock = NSLock()

  public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".olm/data/tmuxSessions/terminal.json")

  public init(url: URL = TMTerminalFile.defaultURL) { self.url = url }

  public func read() -> String? {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: url),
      let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    return doc["terminal"] as? String
  }

  public func write(_ name: String) {
    lock.lock()
    defer { lock.unlock() }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONSerialization.data(withJSONObject: ["terminal": name], options: [.prettyPrinted]).write(to: url, options: .atomic)
    } catch {
      NSLog("Olm tmux: could not write %@: %@", url.path, String(describing: error))
    }
  }
}
