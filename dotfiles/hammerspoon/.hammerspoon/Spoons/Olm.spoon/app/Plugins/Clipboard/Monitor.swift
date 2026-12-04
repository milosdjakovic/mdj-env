// The poll engine, the capture half of plugins/clipboard/manager/monitor.lua, step 6.5c,
// docs/DESIGN-APP-CLIPBOARD.md. macOS says nothing when the pasteboard changes, so its change count,
// a read that costs nothing, is polled, and the content is read only when the count moved. The
// readers then refuse a concealed copy before anything on it is read, and the app frontmost at the
// change, the one that copied, is handed on as the entry's source.
//
// Until the flip the monitor only reports, to the shadow. The insertion engine's own writes, which
// the Lua side hides through paste.accountChange and paste.wroteRecently, come with the paste in
// 6.5d through ignore, and the listen only Command and V watch with Paste Next in 6.5e.

import AppKit

@MainActor public final class CBMonitor {
  /// A change read, what it came to, the bundle id of the app in front and the change count.
  public typealias Copy = @MainActor (CBCapture, _ sourceApp: String?, _ count: Int) -> Void

  public let pasteboard: NSPasteboard
  public let interval: TimeInterval
  let withImage: Bool
  let onCopy: Copy
  /// Asked with a new count before anything is read, true leaving the change unread, since a write
  /// of the insertion engine's own is no copy.
  public var ignore: (@MainActor (Int) -> Bool)?
  private var last = 0
  private var timer: Timer?

  public init(pasteboard: NSPasteboard = .general, interval: TimeInterval = 0.5, withImage: Bool, onCopy: @escaping Copy) {
    self.pasteboard = pasteboard
    self.interval = interval
    self.withImage = withImage
    self.onCopy = onCopy
  }

  /// Begins polling, whatever is on the pasteboard already left alone.
  public func start() {
    stop()
    last = pasteboard.changeCount
    let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.poll() }
    }
    t.tolerance = interval / 5
    RunLoop.main.add(t, forMode: .common)
    timer = t
  }

  public func stop() {
    timer?.invalidate()
    timer = nil
  }

  public var running: Bool { timer != nil }

  /// One look at the change count, reading the copy only when it moved.
  public func poll() {
    let count = pasteboard.changeCount
    guard count != last else { return }
    last = count
    if ignore?(count) == true { return }
    let source = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    onCopy(CBReaders.read(pasteboard, now: Int(Date().timeIntervalSince1970), withImage: withImage), source, count)
  }
}
