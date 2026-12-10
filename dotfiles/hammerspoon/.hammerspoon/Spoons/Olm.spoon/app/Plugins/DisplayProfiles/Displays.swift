// The attached displays read by the app itself, step 7.1b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-DISPLAY-PROFILES.md.
//
// Core Graphics answers which displays are attached with no program run: CGGetOnlineDisplayList for
// the displays, CGDisplayCreateUUIDFromDisplayID for the persistent id and CGDisplaySerialNumber for
// the serial one, written s and the number, so a profile can be matched without displayplacer.
// displayplacer itself is run off the main thread with a time limit, `run`. Nothing is applied here.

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
