// Processes' ties to the system, step 7.8b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-PROCESSES.md: the
// tools a scan and a stop run, the signals, the clock and who must never be signalled. Each behind a
// type a check hands a stand-in for, so what the tools print is PRModel's to read.

import AppKit
import Darwin
import Foundation
import OlmKit

public protocol PRSystem: Sendable {
  /// What the tool answered for the arguments, nil where it failed or ran past the limit, with why.
  func run(_ tool: PRTool, _ arguments: [String], limit: Double) async -> (out: String?, err: String?)
  /// Whether docker is installed.
  var hasDocker: Bool { get }
  /// The signal sent, KILL or TERM, to a pid or, written with a leading minus, a group, nil when it
  /// went, else why not.
  func signal(_ name: String, _ target: String) -> String?
  /// Every process a stop must never signal, Olm.app itself and Hammerspoon, read at the stop.
  func protected() -> [(pid: Int?, name: String)]
  /// Seconds on a clock that only moves forward, which a CPU difference is taken over.
  func monotonic() -> Double
  /// Seconds since 1970, which an uptime is taken from.
  func now() -> Int
  /// Who is running Olm.app, the processes listed being theirs.
  var user: String? { get }
  /// The home folder, the dev roots under it and the pane's ~.
  var home: String { get }
}

public enum PRTool: Sendable { case ps, lsof, docker }

public struct PRLiveSystem: PRSystem {
  public static let ps = "/bin/ps"
  public static let lsof = "/usr/sbin/lsof"
  let docker: String?

  public init() { docker = Tool.find("docker") }

  public var hasDocker: Bool { docker != nil }
  public var user: String? { ProcessInfo.processInfo.environment["USER"] ?? NSUserName() }
  public var home: String { FileManager.default.homeDirectoryForCurrentUser.path }

  /// util.run's answer: the output where the run exited 0, else why not.
  public func run(_ tool: PRTool, _ arguments: [String], limit: Double) async -> (out: String?, err: String?) {
    let path: String?
    switch tool {
    case .ps: path = Self.ps
    case .lsof: path = Self.lsof
    case .docker: path = docker
    }
    guard let path else { return (nil, "docker cli not found") }
    guard let r = await Tool.run(path, arguments, limit: limit) else { return (nil, "timed out") }
    // util.run's rule: any output is the answer, lsof exiting 1 on finding nothing among them, and a
    // run with none that did not exit 0 says its exit and what it printed on its error stream.
    if r.ok || !r.out.isEmpty { return (r.out, nil) }
    let err = r.err.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
    return (nil, "exit \(r.status)" + (err.isEmpty ? "" : " " + err))
  }

  public func signal(_ name: String, _ target: String) -> String? {
    let sig = name == "KILL" ? SIGKILL : SIGTERM
    guard let n = Int32(target) else { return "no target" }
    let rc = n < 0 ? killpg(-n, sig) : kill(n, sig)
    // ESRCH, the group already gone, is what the stop wanted.
    if rc == 0 || errno == ESRCH { return nil }
    return String(cString: strerror(errno))
  }

  public func protected() -> [(pid: Int?, name: String)] {
    var out: [(pid: Int?, name: String)] = [(Int(getpid()), "Olm")]
    for app in NSRunningApplication.runningApplications(withBundleIdentifier: "org.hammerspoon.Hammerspoon") {
      out.append((Int(app.processIdentifier), "Hammerspoon"))
    }
    return out
  }

  public func monotonic() -> Double { ProcessInfo.processInfo.systemUptime }
  public func now() -> Int { Int(Date().timeIntervalSince1970) }
}
