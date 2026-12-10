// The held keys served by the app, step 8.6e3 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md: the
// remap, the Caps Lock toggle and the tap that swallows. The engine is OlmKeys' ChordEngine and the
// routing OlmKeys' HeldRoutes, both pure and checked offline. This file is what touches the machine.

import AppKit
import Carbon
import CoreGraphics
import Foundation
import IOKit.hidsystem
import OlmKeys

/// macOS's key remapping table, UserKeyMapping, read and written through IOKit's event system client,
/// as hidutil does, merged with whatever another tool put there, RemapTable.
enum HIDRemap {
  static var key: CFString { "UserKeyMapping" as CFString }

  static func read() -> [RemapTable.Entry] {
    let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
    let list = IOHIDEventSystemClientCopyProperty(client, key) as? [[String: Any]] ?? []
    return list.compactMap { e in
      guard let src = (e["HIDKeyboardModifierMappingSrc"] as? NSNumber)?.uint64Value,
        let dst = (e["HIDKeyboardModifierMappingDst"] as? NSNumber)?.uint64Value else { return nil }
      return RemapTable.Entry(src: src, dst: dst)
    }
  }

  @discardableResult
  static func write(_ entries: [RemapTable.Entry]) -> Bool {
    let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
    let list = entries.map { ["HIDKeyboardModifierMappingSrc": NSNumber(value: $0.src),
      "HIDKeyboardModifierMappingDst": NSNumber(value: $0.dst)] }
    return IOHIDEventSystemClientSetProperty(client, key, list as CFArray)
  }

  /// The app's entries merged in, written only on a difference, answering whether the table holds them.
  /// `retired` are the app's entries for every leader the config remaps; those it no longer serves are
  /// taken out exactly as written, so a leader left with no key types as itself again.
  static func merge(_ ours: [RemapTable.Entry], retired: [RemapTable.Entry] = []) -> Bool {
    let current = read()
    let wanted = RemapTable.merged(RemapTable.without(current, retired.filter { !ours.contains($0) }), ours)
    if wanted == current { return true }
    return write(wanted)
  }
}

/// Caps Lock's light and state, flipped as a quick tap of the key does with the remap taking that away,
/// lib/leader/triggers/held.lua's tap, hs.hid.capslock.toggle.
enum CapsLock {
  static func toggle() {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
    guard service != 0 else { return }
    defer { IOObjectRelease(service) }
    var connect: io_connect_t = 0
    guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect) == KERN_SUCCESS else { return }
    defer { IOServiceClose(connect) }
    var on = false
    guard IOHIDGetModifierLockState(connect, Int32(kIOHIDCapsLockState), &on) == KERN_SUCCESS else { return }
    IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), !on)
  }
}

/// The engine's clock on the tap thread's run loop.
final class RunLoopClock: ChordClock {
  final class Timer: ChordTimer {
    var timer: CFRunLoopTimer?
    func stop() {
      if let timer { CFRunLoopTimerInvalidate(timer) }
      timer = nil
    }
  }
  let loop: CFRunLoop
  init(loop: CFRunLoop) { self.loop = loop }
  var now: Double { ProcessInfo.processInfo.systemUptime }
  private func make(_ seconds: Double, _ interval: Double, _ fn: @escaping () -> Void) -> ChordTimer {
    let t = Timer()
    let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + seconds, interval, 0, 0) { [weak t] _ in
      if interval == 0 { t?.timer = nil }
      fn()
    }
    t.timer = timer
    CFRunLoopAddTimer(loop, timer, .commonModes)
    return t
  }
  func after(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer { make(seconds, 0, fn) }
  func every(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer { make(seconds, seconds, fn) }
}

/// The tap that swallows, a session tap at the head on a thread of its own, running the engine there, so
/// a busy main thread never delays a key or gets the tap switched off. Everything the engine decides to
/// do beyond the keyboard is handed to the main thread.
final class HeldTap: @unchecked Sendable {
  /// One leader whose held key the app serves.
  struct Spec: Sendable, Equatable {
    var name: String
    var fkey: Int
    var driven: Bool
    var capsLock: Bool
    var sheet: Bool
  }

  /// What the main thread is told, each called there.
  struct Told: Sendable {
    /// The leader's key went down to start a hold, or came up.
    var leader: @MainActor @Sendable (String, Bool) -> Void
    /// A bound key pressed under a leader: the leader, the key, its modifiers, the depth and whether it
    /// is an autorepeat of the system's.
    var press: @MainActor @Sendable (String, Int, Set<Mod>, Int, Bool) -> Void
    var hold: @MainActor @Sendable (String) -> Void
    var holdEnd: @MainActor @Sendable (String) -> Void
    var tap: @MainActor @Sendable (String) -> Void
    var log: @Sendable (String) -> Void
  }

  private let told: Told
  // Read and written on the tap's thread alone, past start.
  private var loop: CFRunLoop?
  private var port: CFMachPort?
  private var engine: ChordEngine?
  private var specs: [Int: Spec] = [:]
  private var routes: HeldRoutes?
  private var repeatDelay = 0.5
  private var repeatInterval = 0.083

  init(told: Told) { self.told = told }

  /// Makes the tap on a thread of its own and answers whether macOS allowed it, which needs Accessibility.
  func start() -> Bool {
    if loop != nil { return port != nil }
    let ready = DispatchSemaphore(value: 0)
    var made = false
    let t = Thread { [self] in
      guard let tap = makeTap() else {
        ready.signal()
        return
      }
      let current = CFRunLoopGetCurrent()!
      loop = current
      port = tap
      engine = makeEngine(current)
      CFRunLoopAddSource(current, CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
      CGEvent.tapEnable(tap: tap, enable: true)
      made = true
      ready.signal()
      CFRunLoopRun()
    }
    t.name = "olm.keys.held"
    t.qualityOfService = .userInteractive
    t.start()
    _ = ready.wait(timeout: .now() + 2)
    return made
  }

  /// Serves exactly these leaders, each one served before and not named here let go with its hold
  /// ended, and the routes a key under any of them is asked of.
  func serve(_ wanted: [Spec], routes: HeldRoutes?, repeatDelay: Double, repeatInterval: Double) {
    guard let loop else { return }
    CFRunLoopPerformBlock(loop, CFRunLoopMode.commonModes.rawValue) { [self] in
      self.routes = routes
      self.repeatDelay = repeatDelay
      self.repeatInterval = repeatInterval
      guard let engine else { return }
      let next = Dictionary(wanted.map { ($0.fkey, $0) }, uniquingKeysWith: { a, _ in a })
      for code in engine.codes where next[code] != specs[code] { engine.removeKey(code) }
      for (code, spec) in next where specs[code] != spec { engine.addKey(code, options(spec)) }
      specs = next
    }
    CFRunLoopWakeUp(loop)
  }

  private func options(_ spec: Spec) -> ChordEngine.Options {
    let told = self.told, name = spec.name
    var o = ChordEngine.Options()
    o.holdDelay = AppDelegate.sheetHoldDelay
    o.tapThreshold = 0.2
    o.passthrough = true
    o.repeatMode = spec.driven ? .driven : .system
    if spec.capsLock { o.onTap = { Self.main { told.tap(name) } } }
    if spec.sheet {
      o.onHold = { _ in Self.main { told.hold(name) } }
      o.onHoldEnd = { _ in Self.main { told.holdEnd(name) } }
    }
    o.onKey = { [weak self] code, flags in
      let mods = Self.real(flags)
      guard let bound = self?.routes?.bound(name, code: code, mods: mods) else { return nil }
      return ({ depth in Self.main { told.press(name, code, mods, depth ?? 0, depth == nil) } }, bound.repeats)
    }
    return o
  }

  private func makeEngine(_ loop: CFRunLoop) -> ChordEngine {
    let source = CGEventSource(stateID: .privateState)
    let world = ChordEngine.World(
      post: { code, down, mods in
        guard let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(code), keyDown: down) else { return }
        e.flags = Self.flags(mods)
        e.post(tap: .cghidEventTap)
      },
      secureInput: { IsSecureEventInputEnabled() },
      tapEnabled: { [weak self] in self?.port.map { CGEvent.tapIsEnabled(tap: $0) } ?? false },
      restartTap: { [weak self] in if let p = self?.port { CGEvent.tapEnable(tap: p, enable: true) } },
      log: { [told] in told.log($0) },
      repeatDelay: { [weak self] in self?.repeatDelay ?? 0.5 },
      repeatInterval: { [weak self] in self?.repeatInterval ?? 0.083 })
    let engine = ChordEngine(clock: RunLoopClock(loop: loop), world: world)
    engine.passthrough = true
    return engine
  }

  private func makeTap() -> CFMachPort? {
    let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
    let me = Unmanaged.passUnretained(self).toOpaque()
    return CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
      eventsOfInterest: CGEventMask(mask), callback: { _, type, event, info in
        guard let info else { return Unmanaged.passUnretained(event) }
        let me = Unmanaged<HeldTap>.fromOpaque(info).takeUnretainedValue()
        return me.take(type, event) ? nil : Unmanaged.passUnretained(event)
      }, userInfo: me)
  }

  /// Whether the event is swallowed.
  private func take(_ type: CGEventType, _ event: CGEvent) -> Bool {
    guard let engine else { return false }
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
      // With no hold running nothing was lost, so the tap goes straight back on, and during a hold the
      // engine's watch finds it off, ends the hold and turns it on, as ChordKey's does.
      if !specs.keys.contains(where: { engine.isActive($0) }), let port { CGEvent.tapEnable(tap: port, enable: true) }
      return false
    case .keyDown, .keyUp:
      let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
      let down = type == .keyDown
      let fromKeyboard = event.getIntegerValueField(.eventSourceStateID) == Int64(CGEventSourceStateID.hidSystemState.rawValue)
      let spec = specs[code]
      let was = spec != nil && engine.isActive(code)
      let swallowed = engine.handle(down: down, code: code, flags: Self.names(event.flags),
        autorepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0, fromKeyboard: fromKeyboard)
      if let spec {
        let now = engine.isActive(code)
        if now != was {
          let told = self.told
          Self.main { told.leader(spec.name, now) }
        }
      }
      return swallowed
    default:
      return false
    }
  }

  private static func main(_ fn: @escaping @MainActor () -> Void) {
    DispatchQueue.main.async { MainActor.assumeIsolated { fn() } }
  }

  static func names(_ flags: CGEventFlags) -> Set<String> {
    var out: Set<String> = []
    if flags.contains(.maskCommand) { out.insert("cmd") }
    if flags.contains(.maskAlternate) { out.insert("alt") }
    if flags.contains(.maskControl) { out.insert("ctrl") }
    if flags.contains(.maskShift) { out.insert("shift") }
    if flags.contains(.maskSecondaryFn) { out.insert("fn") }
    return out
  }

  static func real(_ names: Set<String>) -> Set<Mod> { Set(names.compactMap(Mod.init(rawValue:))) }

  static func flags(_ mods: [String]) -> CGEventFlags {
    var f: CGEventFlags = []
    for m in mods {
      switch m {
      case "cmd": f.insert(.maskCommand)
      case "alt": f.insert(.maskAlternate)
      case "ctrl": f.insert(.maskControl)
      case "shift": f.insert(.maskShift)
      case "fn": f.insert(.maskSecondaryFn)
      default: break
      }
    }
    return f
  }
}

/// The held keys' notice under secure input, step 8.6e4, lib/securenotice.lua's: while secure input is
/// on, each held key the app serves is claimed as a hotkey, which still fires, and its press says which
/// application holds secure input. While it is off nothing is claimed and the tap hears the keys.
@MainActor
final class HeldNotice {
  private var keys: [(code: Int, name: String)] = []
  private var claims: [UInt32: String] = [:]
  private var on = false
  private var timer: Timer?
  private let say: (String) -> Void
  private lazy var hotKeys = HotKeys { [weak self] id, down in
    guard down, let self, let name = self.claims[id] else { return }
    let holder = Self.holder()
    self.say(SecureNotice.message(holder: holder, leader: SecureNotice.spelled(name)))
  }

  init(say: @escaping (String) -> Void) { self.say = say }

  /// Watches for these keys, every earlier one let go.
  func watch(_ next: [(code: Int, name: String)]) {
    release()
    keys = next
    timer?.invalidate()
    timer = nil
    guard !keys.isEmpty else { return }
    sync()
    timer = Timer.scheduledTimer(withTimeInterval: SecureNotice.poll, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.sync() }
    }
  }

  private func sync() {
    let want = IsSecureEventInputEnabled()
    guard want != on else { return }
    on = want
    AppDelegate.heldLog(want ? "secure input is on, the held keys say why when pressed" : "secure input is off, the tap hears the held keys")
    if want {
      for k in keys {
        if let id = hotKeys.claim(code: k.code, mods: [], exclusive: false) {
          claims[id] = k.name
        } else {
          AppDelegate.heldLog("the notice could not claim %@'s key %d", k.name, k.code)
        }
      }
    } else {
      release()
    }
  }

  private func release() {
    for id in claims.keys { hotKeys.release(id) }
    claims = [:]
    on = false
  }

  /// The application holding secure input, from the registry's console sessions, nil when none is known.
  static func holder() -> String? {
    let root = IORegistryGetRootEntry(kIOMainPortDefault)
    defer { IOObjectRelease(root) }
    let users = IORegistryEntryCreateCFProperty(root, "IOConsoleUsers" as CFString, kCFAllocatorDefault, 0)?
      .takeRetainedValue() as? [[String: Any]] ?? []
    for pid in SecureNotice.holders(users) {
      if let name = NSRunningApplication(processIdentifier: pid)?.localizedName { return name }
    }
    return nil
  }
}
