// The VPN CLIs run by the app, step 7.3c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-VPN.md, the twin
// of plugins/vpn/providers. Each run is the CLI with arguments, never a shell, off the main thread,
// both streams read as they come, since a relay list prints more than a pipe holds, and stopped at a
// time limit, the Lua's FETCH_TIMEOUT. What each backend's output means is VPModel's, so this file
// holds only which arguments each backend takes and what a run answered.

import Foundation

/// What one run answered: whether it exited 0, and what it printed on each stream.
public struct VPRun: Equatable, Sendable {
  public var ok: Bool
  public var out: String
  public var err: String

  public init(ok: Bool, out: String = "", err: String = "") {
    self.ok = ok
    self.out = out
    self.err = err
  }
}

/// One backend, a provider file of the Lua plugin: its file stem, the identity state.json keeps, the
/// name a row says, what provides its CLI, and the CLI's name.
public struct VPBackend: Equatable, Sendable {
  public var id: String
  public var name: String
  public var note: String
  public var tool: String

  /// In the Lua's PROVIDER_FILES order, which is the fallback order of the first open.
  public static let all = [
    VPBackend(id: "mullvad", name: "Mullvad", note: "The Mullvad VPN app provides the mullvad CLI.", tool: "mullvad"),
    VPBackend(id: "ivpn", name: "IVPN", note: "The IVPN app provides the ivpn CLI.", tool: "ivpn"),
  ]
}

public enum VPCli {
  /// Seconds a run may take before it is stopped and read as no answer, the Lua's FETCH_TIMEOUT.
  public static let limit: TimeInterval = 5

  /// Where Hammerspoon's resolver finds a command on this Mac, Homebrew's and the system's.
  public static let dirs = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]

  /// The CLI's path in the first of dirs that holds it, nil where it is not installed.
  public static func find(_ tool: String, in dirs: [String] = VPCli.dirs) -> String? {
    for dir in dirs {
      let path = dir + "/" + tool
      if FileManager.default.isExecutableFile(atPath: path) { return path }
    }
    return nil
  }

  /// What the CLI answered for these arguments, a failed run where it would not start, nil where it
  /// ran past the limit.
  public static func run(_ tool: String, _ arguments: [String], limit: TimeInterval = VPCli.limit) async -> VPRun? {
    await withCheckedContinuation { (done: CheckedContinuation<VPRun?, Never>) in
      let p = Process()
      p.executableURL = URL(fileURLWithPath: tool)
      p.arguments = arguments
      let out = Pipe(), err = Pipe()
      p.standardOutput = out
      p.standardError = err
      p.standardInput = FileHandle.nullDevice
      let once = VPOnce(done)
      let read = VPRead()
      let group = DispatchGroup()
      for (pipe, isOut) in [(out, true), (err, false)] {
        group.enter()
        DispatchQueue.global(qos: .utility).async {
          let data = pipe.fileHandleForReading.readDataToEndOfFile()
          read.set(data, out: isOut)
          group.leave()
        }
      }
      p.terminationHandler = { proc in
        let ok = proc.terminationStatus == 0
        // Once both streams are read whole.
        group.notify(queue: .global(qos: .utility)) {
          let (o, e) = read.get()
          once.resume(VPRun(ok: ok, out: String(decoding: o, as: UTF8.self), err: String(decoding: e, as: UTF8.self)))
        }
      }
      do { try p.run() } catch {
        // The pipes are closed by nobody, so the readers end on their own as the handles go.
        try? out.fileHandleForWriting.close()
        try? err.fileHandleForWriting.close()
        return once.resume(VPRun(ok: false, err: String(describing: error)))
      }
      DispatchQueue.global().asyncAfter(deadline: .now() + limit) {
        if p.isRunning { p.terminate() }
        once.resume(nil)
      }
    }
  }

  // MARK: What each backend runs

  /// The state of the tunnel, unavailable where the run failed, nil where it ran past the limit.
  public static func status(_ backend: String, _ path: String, byHost: [String: VPPlace]) async -> VPStatus? {
    if backend == "mullvad" {
      guard let r = await run(path, ["status", "-j"]) else { return nil }
      guard r.ok, !r.out.isEmpty else { return .unavailable }
      return VPModel.mullvadStatus(try? JSONSerialization.jsonObject(with: Data(r.out.utf8)))
    }
    guard let r = await run(path, ["status"]) else { return nil }
    return VPModel.ivpnStatus(r.out, ok: r.ok, byHost: byHost)
  }

  /// The backend's own published selection, Mullvad's relay get, nil for none or no answer.
  public static func selected(_ backend: String, _ path: String) async -> VPTarget? {
    guard backend == "mullvad", let r = await run(path, ["relay", "get"]), r.ok else { return nil }
    return VPModel.mullvadSelected(r.out)
  }

  /// Every place the backend offers, empty where the run failed, nil where it ran past the limit.
  public static func locations(_ backend: String, _ path: String) async -> [VPLocation]? {
    let args = backend == "mullvad" ? ["relay", "list"] : ["servers"]
    guard let r = await run(path, args) else { return nil }
    guard r.ok else { return [] }
    return backend == "mullvad" ? VPModel.mullvadRelays(r.out) : VPModel.ivpnServers(r.out)
  }

  /// A connect to the target, or to wherever the backend would go on its own with none, nil when it
  /// went, else why not. Mullvad's steps run in order, each once the one before it succeeded.
  public static func connect(_ backend: String, _ path: String, _ target: VPTarget?) async -> String? {
    let steps = backend == "mullvad" ? VPModel.mullvadConnect(target) : [VPModel.ivpnConnect(target)]
    for args in steps {
      if let why = await step(backend, path, args) { return why }
    }
    return nil
  }

  public static func disconnect(_ backend: String, _ path: String) async -> String? {
    await step(backend, path, ["disconnect"])
  }

  /// One run read as the provider's runAsync reads it: IVPN's failure sentences count with a zero
  /// exit, and a failed exit says what it printed on its error stream.
  static func step(_ backend: String, _ path: String, _ args: [String]) async -> String? {
    guard let r = await run(path, args) else { return "\(args.joined(separator: " ")) ran past \(Int(limit)) seconds" }
    if backend == "ivpn", let bad = VPModel.ivpnFailure(r.out) ?? VPModel.ivpnFailure(r.err) { return bad }
    if !r.ok { return r.err.isEmpty ? "\(args.joined(separator: " ")) failed" : r.err }
    return nil
  }
}

/// The two streams as they were read, each on its own reader.
final class VPRead: @unchecked Sendable {
  private let lock = NSLock()
  private var out = Data(), err = Data()

  func set(_ data: Data, out isOut: Bool) {
    lock.lock()
    if isOut { out = data } else { err = data }
    lock.unlock()
  }

  func get() -> (Data, Data) {
    lock.lock()
    defer { lock.unlock() }
    return (out, err)
  }
}

/// A continuation resumed by whichever comes first, the run's end or the time limit.
final class VPOnce: @unchecked Sendable {
  private let lock = NSLock()
  private var done: CheckedContinuation<VPRun?, Never>?
  init(_ done: CheckedContinuation<VPRun?, Never>) { self.done = done }
  func resume(_ value: VPRun?) {
    lock.lock()
    let d = done
    done = nil
    lock.unlock()
    d?.resume(returning: value)
  }
}
