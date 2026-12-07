// A command run by a core plugin, never a shell: the program with arguments, off the main thread,
// both streams drained as they come, since a process table prints more than a pipe holds, and stopped
// at a time limit. Shared by every plugin that runs a system tool, docs/DESIGN-APP-PROCESSES.md.

import Foundation

/// What one run answered: whether it exited 0, and what it printed on each stream.
public struct ToolRun: Equatable, Sendable {
  public var ok: Bool
  public var out: String
  public var err: String
  /// The exit status, 0 where it went.
  public var status: Int32

  public init(ok: Bool, out: String = "", err: String = "", status: Int32? = nil) {
    self.status = status ?? (ok ? 0 : 1)
    self.ok = ok
    self.out = out
    self.err = err
  }
}

public enum Tool {
  /// Where Hammerspoon's resolver finds a command on this Mac, Homebrew's and the system's.
  public static let dirs = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]

  /// The command's path in the first of dirs that holds it, nil where it is not installed.
  public static func find(_ tool: String, in dirs: [String] = Tool.dirs) -> String? {
    for dir in dirs {
      let path = dir + "/" + tool
      if FileManager.default.isExecutableFile(atPath: path) { return path }
    }
    return nil
  }

  /// What the program answered for these arguments, a failed run where it would not start, nil where
  /// it ran past the limit.
  public static func run(_ path: String, _ arguments: [String], limit: TimeInterval) async -> ToolRun? {
    await withCheckedContinuation { (done: CheckedContinuation<ToolRun?, Never>) in
      let p = Process()
      p.executableURL = URL(fileURLWithPath: path)
      p.arguments = arguments
      let out = Pipe(), err = Pipe()
      p.standardOutput = out
      p.standardError = err
      p.standardInput = FileHandle.nullDevice
      let once = Once(done)
      let read = Streams()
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
        group.notify(queue: .global(qos: .utility)) {
          let (o, e) = read.get()
          once.resume(ToolRun(ok: ok, out: String(decoding: o, as: UTF8.self), err: String(decoding: e, as: UTF8.self),
            status: proc.terminationStatus))
        }
      }
      do { try p.run() } catch {
        try? out.fileHandleForWriting.close()
        try? err.fileHandleForWriting.close()
        return once.resume(ToolRun(ok: false, err: String(describing: error)))
      }
      DispatchQueue.global().asyncAfter(deadline: .now() + limit) {
        if p.isRunning { p.terminate() }
        once.resume(nil)
      }
    }
  }

  final class Streams: @unchecked Sendable {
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

  final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done: CheckedContinuation<ToolRun?, Never>?
    init(_ done: CheckedContinuation<ToolRun?, Never>) { self.done = done }
    func resume(_ value: ToolRun?) {
      lock.lock()
      let d = done
      done = nil
      lock.unlock()
      d?.resume(returning: value)
    }
  }
}
