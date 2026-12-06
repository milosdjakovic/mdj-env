// Speed Test's ties to the system, step 7.7b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SPEEDTEST.md:
// the history file both sides share, which network this is, and the tool that measures. Each behind a
// type a check hands a stand-in for.

import CoreWLAN
import Foundation
import SystemConfiguration

// MARK: The history file

/// The history as the file holds it, store.lua's state.
public struct STHistory: Sendable, Equatable {
  public var runs: [STRecord] = []
  public var names: [String: String] = [:]
  public var settings = STSettings()
  public init() {}
}

/// `~/.olm/data/speedtest/history.json`, the shape store.lua reads and writes, read again whenever the
/// file moved, since Hammerspoon's list may have written it. A file that cannot be read is moved aside
/// once and the history starts from nothing, as VPN's state does.
public final class STHistoryFile: @unchecked Sendable {
  public let url: URL
  private var cached: (stamp: [Int], history: STHistory)?
  private var sealed = false
  private let lock = NSLock()

  public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".olm/data/speedtest/history.json")

  public init(url: URL = STHistoryFile.defaultURL) { self.url = url }

  func stamp() -> [Int]? {
    guard let a = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
    return [Int(((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000), a[.size] as? Int ?? -1,
      a[.systemFileNumber] as? Int ?? -1]
  }

  /// The history a JSON document holds, nil when it is not an object.
  public static func parse(_ data: Data) -> STHistory? {
    guard let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    var h = STHistory()
    h.runs = ((doc["runs"] as? [Any]) ?? []).compactMap { ($0 as? [String: Any]).map(STRecord.init(json:)) }
    h.names = ((doc["names"] as? [String: Any]) ?? [:]).compactMapValues { $0 as? String }
    h.settings = STSettings(json: doc["settings"] as? [String: Any])
    return h
  }

  public static func encode(_ h: STHistory) -> Data? {
    let doc: [String: Any] = ["runs": h.runs.map(\.json), "names": h.names, "settings": h.settings.json]
    return try? JSONSerialization.data(withJSONObject: doc, options: [.prettyPrinted, .sortedKeys])
  }

  public func read() -> STHistory {
    lock.lock()
    defer { lock.unlock() }
    return readLocked()
  }

  private func readLocked() -> STHistory {
    guard let now = stamp() else {
      cached = nil
      return STHistory()
    }
    if let cached, cached.stamp == now { return cached.history }
    if let data = try? Data(contentsOf: url), let h = Self.parse(data) {
      cached = (now, h)
      return h
    }
    let f = DateFormatter()
    f.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + f.string(from: Date())
    do {
      try FileManager.default.moveItem(atPath: url.path, toPath: aside)
      NSLog("Olm speedtest: could not read %@, moved it to %@ and starting afresh", url.path, aside)
    } catch {
      sealed = true
      NSLog("Olm speedtest: could not read %@ or move it aside, so it is left alone and nothing is kept", url.path)
    }
    cached = nil
    return STHistory()
  }

  /// The history read fresh, handed to change, and written back atomically.
  @discardableResult public func change(_ change: (inout STHistory) -> Void) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    var h = readLocked()
    change(&h)
    guard !sealed, let data = Self.encode(h) else { return false }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
    } catch {
      NSLog("Olm speedtest: could not write %@: %@", url.path, String(describing: error))
      return false
    }
    cached = stamp().map { ($0, h) }
    return true
  }
}

// MARK: Which network this is

public protocol STNetworkReader: Sendable {
  /// What the system says about the primary interface, nil for no network, util.currentNetwork's read.
  func found() -> STFound?
}

/// The primary IPv4 interface from the dynamic store, as hs.network.primaryInterfaces reads it, its
/// AirPort entry's ProfileID, which needs no permission, and the name CoreWLAN gives, which Olm.app may
/// read since it holds Location Services, the AirPort entry's SSID_STR where that is blank.
public struct STLiveNetwork: STNetworkReader {
  public init() {}

  public func found() -> STFound? {
    guard let store = SCDynamicStoreCreate(nil, "Olm speedtest" as CFString, nil, nil),
          let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
          let iface = global["PrimaryInterface"] as? String else { return nil }
    let air = SCDynamicStoreCopyValue(store, "State:/Network/Interface/\(iface)/AirPort" as CFString) as? [String: Any]
    guard let air else { return STFound(iface: iface, wifi: false) }
    var ssid = CWWiFiClient.shared().interface(withName: iface)?.ssid()
    if !STModel.visible(ssid) { ssid = air["SSID_STR"] as? String }
    return STFound(iface: iface, wifi: true, profile: air["ProfileID"] as? String, ssid: ssid)
  }
}

// MARK: The tool

/// A run in flight, which a stop ends.
public protocol STRun: Sendable {
  func stop()
}

public protocol STTool: Sendable {
  /// Whether networkQuality is on this Mac.
  var available: Bool { get }
  /// Whether a run reports figures while it is taken, script being there to give it a terminal.
  var live: Bool { get }
  /// Starts the tool writing its answer to outPath, onOutput told each chunk it prints and onExit its
  /// status once it ended, both off the actor. Nil when it could not be started.
  func start(_ settings: STSettings, outPath: String, onOutput: @escaping @Sendable (String) -> Void,
             onExit: @escaping @Sendable (Int32) -> Void) -> STRun?
}

/// `/usr/bin/networkQuality`, under `/usr/bin/script` for a terminal where script is there, runner.lua's
/// commandFor. The typescript goes to /dev/null, the progress lines come through the pipe.
public struct STNetworkQuality: STTool {
  public static let tool = "/usr/bin/networkQuality"
  public static let pty = "/usr/bin/script"

  public init() {}

  public var available: Bool { FileManager.default.isExecutableFile(atPath: Self.tool) }
  public var live: Bool { FileManager.default.isExecutableFile(atPath: Self.pty) }

  public func start(_ settings: STSettings, outPath: String, onOutput: @escaping @Sendable (String) -> Void,
                    onExit: @escaping @Sendable (Int32) -> Void) -> STRun? {
    let args = STModel.args(settings, outPath: outPath)
    let p = Process()
    if live {
      p.executableURL = URL(fileURLWithPath: Self.pty)
      p.arguments = ["-q", "/dev/null", Self.tool] + args
    } else {
      p.executableURL = URL(fileURLWithPath: Self.tool)
      p.arguments = args
    }
    let out = Pipe(), input = Pipe()
    p.standardOutput = out
    p.standardError = out
    // A pipe held open rather than the app's own stdin, so script reads no end of input and the tool's
    // terminal stays up for the whole run, as hs.task gives it.
    p.standardInput = input
    out.fileHandleForReading.readabilityHandler = { h in
      let data = h.availableData
      if !data.isEmpty { onOutput(String(decoding: data, as: UTF8.self)) }
    }
    p.terminationHandler = { proc in
      out.fileHandleForReading.readabilityHandler = nil
      try? input.fileHandleForWriting.close()
      onExit(proc.terminationStatus)
    }
    do { try p.run() } catch {
      out.fileHandleForReading.readabilityHandler = nil
      NSLog("Olm speedtest: could not start %@, %@", p.executableURL?.path ?? "", String(describing: error))
      return nil
    }
    return STProcessRun(process: p)
  }
}

final class STProcessRun: STRun, @unchecked Sendable {
  let process: Process
  init(process: Process) { self.process = process }
  func stop() { if process.isRunning { process.terminate() } }
}
