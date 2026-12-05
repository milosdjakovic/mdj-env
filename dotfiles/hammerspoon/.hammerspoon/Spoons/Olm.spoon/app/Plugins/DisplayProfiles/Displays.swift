// The attached displays read by the app itself, and those reads in shadow, step 7.1b of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DISPLAY-PROFILES.md.
//
// Core Graphics answers which displays are attached with no program run: CGGetOnlineDisplayList for
// the displays, CGDisplayCreateUUIDFromDisplayID for the persistent id and CGDisplaySerialNumber for
// the serial one, written s and the number, so a profile can be matched without displayplacer. Before
// anything matches on them, DPShadow reads them at launch and after every settled screen change beside
// `displayplacer list`, run off the main thread with a time limit, and logs how the two compare to
// ~/.olm/log/shadow-displays.jsonl, with ~/.olm/log/shadow-displays-count.json counting the outcomes,
// read later and never waited on. Nothing is applied here.

import AppKit
import ApplicationServices
import Foundation

/// The attached displays as matching reads them: every persistent and serial id, sorted by bytes, and
/// the count of screens.
public struct DPAttached: Equatable, Sendable {
  public var ids: [String]
  public var count: Int

  public init(ids: [String], count: Int) {
    self.ids = ids
    self.count = count
  }
}

public enum DPDisplays {
  /// The displays attached now, through Core Graphics. Safe off the main thread.
  public static func attached() -> DPAttached {
    var n: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &n) == .success, n > 0 else { return DPAttached(ids: [], count: 0) }
    var list = [CGDirectDisplayID](repeating: 0, count: Int(n))
    guard CGGetOnlineDisplayList(n, &list, &n) == .success else { return DPAttached(ids: [], count: 0) }
    var ids = Set<String>()
    for display in list.prefix(Int(n)) {
      if let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
        let text = CFUUIDCreateString(nil, uuid) as String? {
        ids.insert(text)
      }
      ids.insert("s\(CGDisplaySerialNumber(display))")
    }
    return DPAttached(ids: ids.sorted(by: DPModel.bytesLess), count: Int(n))
  }

  /// Seconds a displayplacer run may take before it is stopped and read as no answer.
  public static let limit: TimeInterval = 10

  /// displayplacer where Hammerspoon's resolver finds Homebrew's tools, nil where it is not installed.
  public static func tool() -> String? {
    for dir in ["/opt/homebrew/bin", "/usr/local/bin"] {
      let path = dir + "/" + "displayplacer"
      if FileManager.default.isExecutableFile(atPath: path) { return path }
    }
    return nil
  }

  /// What displayplacer printed for these arguments, nil when it failed or ran past the limit. Never a
  /// shell, never on the main thread's time.
  public static func run(_ tool: String, _ arguments: [String]) async -> String? {
    await withCheckedContinuation { (done: CheckedContinuation<String?, Never>) in
      let p = Process()
      p.executableURL = URL(fileURLWithPath: tool)
      p.arguments = arguments
      let out = Pipe()
      p.standardOutput = out
      p.standardError = FileHandle.nullDevice
      p.standardInput = FileHandle.nullDevice
      let once = DPOnce(done)
      // Read as it streams, since the list prints more than a pipe holds and would block otherwise.
      let reader = DispatchQueue(label: "local.olm.displays.read")
      let read = DPRead()
      reader.async { read.data = out.fileHandleForReading.readDataToEndOfFile() }
      p.terminationHandler = { proc in
        let ok = proc.terminationStatus == 0
        // After the read on the same queue, so the whole output is in.
        reader.async { once.resume(ok ? String(decoding: read.data, as: UTF8.self) : nil) }
      }
      do { try p.run() } catch { return once.resume(nil) }
      DispatchQueue.global().asyncAfter(deadline: .now() + limit) {
        if p.isRunning { p.terminate() }
        once.resume(nil)
      }
    }
  }
}

/// The output read on one serial queue, written and read only there.
final class DPRead: @unchecked Sendable {
  var data = Data()
}

/// A continuation resumed by whichever comes first, the run's end or the time limit.
final class DPOnce: @unchecked Sendable {
  private let lock = NSLock()
  private var done: CheckedContinuation<String?, Never>?
  init(_ done: CheckedContinuation<String?, Never>) { self.done = done }
  func resume(_ value: String?) {
    lock.lock()
    let d = done
    done = nil
    lock.unlock()
    d?.resume(returning: value)
  }
}

public final class DPShadow: @unchecked Sendable {
  public struct Counts: Sendable, Equatable {
    public var reads = 0, same = 0, differs = 0, noAnswer = 0
  }

  /// How the app's read compares with displayplacer's, one log line's fields but the time. nil for
  /// displayplacer gives what no answer is logged as.
  public static func compare(native: DPAttached, placer: DPAttached?) -> [String: Any] {
    var line: [String: Any] = ["native": ["ids": native.ids, "count": native.count]]
    guard let placer else {
      line["outcome"] = "noAnswer"
      return line
    }
    line["placer"] = ["ids": placer.ids, "count": placer.count]
    if native == placer {
      line["outcome"] = "same"
    } else {
      line["outcome"] = "differs"
      let n = Set(native.ids), p = Set(placer.ids)
      line["onlyNative"] = n.subtracting(p).sorted(by: DPModel.bytesLess)
      line["onlyPlacer"] = p.subtracting(n).sorted(by: DPModel.bytesLess)
    }
    return line
  }

  private let queue = DispatchQueue(label: "local.olm.displays.shadow")
  private let logURL: URL?
  private let countURL: URL?
  private let tool: String?
  private let settle: Double
  private var counts = Counts()
  private var pending: DispatchWorkItem?
  private var observer: NSObjectProtocol?
  private let stamp: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
  }()

  /// log is the folder, ~/.olm/log for the app. settle is the seconds a burst of screen changes is
  /// given before one read, the Lua's settleDelay.
  public init(log: URL?, tool: String? = DPDisplays.tool(), settle: Double = 1.5) {
    logURL = log?.appendingPathComponent("shadow-displays.jsonl")
    countURL = log?.appendingPathComponent("shadow-displays-count.json")
    self.tool = tool
    self.settle = settle
    if let log { try? FileManager.default.createDirectory(at: log, withIntermediateDirectories: true) }
  }

  public var current: Counts { queue.sync { counts } }

  /// One read now, then one after every settled screen change, for the app's life. On the main thread.
  @MainActor public func start() {
    check("launch")
    observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                      object: nil, queue: .main) { [weak self] _ in
      guard let self else { return }
      self.pending?.cancel()
      let item = DispatchWorkItem { [weak self] in self?.check("change") }
      self.pending = item
      DispatchQueue.main.asyncAfter(deadline: .now() + self.settle, execute: item)
    }
  }

  /// Reads both ways off the main thread and logs the comparison.
  public func check(_ reason: String) {
    let tool = tool
    Task.detached(priority: .utility) { [weak self] in
      let t0 = Date()
      let native = DPDisplays.attached()
      let nativeMs = Int(Date().timeIntervalSince(t0) * 1000)
      let t1 = Date()
      let output: String? = if let tool { await DPDisplays.run(tool, ["list"]) } else { nil }
      let placerMs = Int(Date().timeIntervalSince(t1) * 1000)
      let placer = output.map { out in
        let a = DPModel.attached(out)
        return DPAttached(ids: a.ids, count: a.count)
      }
      var line = DPShadow.compare(native: native, placer: placer)
      line["reason"] = reason
      line["nativeMs"] = nativeMs
      line["placerMs"] = placerMs
      if tool == nil { line["tool"] = "absent" }
      self?.record(line)
    }
  }

  private func record(_ line: [String: Any]) {
    var line = line
    line["at"] = stamp.string(from: Date())
    let outcome = line["outcome"] as? String
    // Bytes before the queue, so nothing of the line crosses threads.
    guard var bytes = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
    bytes.append(0x0A)
    let data = bytes
    queue.async {
      self.counts.reads += 1
      switch outcome {
      case "same": self.counts.same += 1
      case "differs": self.counts.differs += 1
      default: self.counts.noAnswer += 1
      }
      self.write(data)
      self.writeCounts()
    }
  }

  private func write(_ data: Data) {
    guard let logURL else { return }
    if let h = try? FileHandle(forWritingTo: logURL) {
      h.seekToEndOfFile()
      h.write(data)
      try? h.close()
    } else {
      try? data.write(to: logURL)
    }
  }

  private func writeCounts() {
    guard let countURL else { return }
    let o: [String: Any] = ["reads": counts.reads, "same": counts.same, "differs": counts.differs,
      "noAnswer": counts.noAnswer, "updated": stamp.string(from: Date())]
    if let data = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]) {
      try? data.write(to: countURL, options: .atomic)
    }
  }
}
