// The held key's engine, step 8.6e3 of docs/PLAN-STANDALONE.md, lib/chordkey.lua ported line for line
// and held to its recorded timelines, test/fixtures/keys/chord.json, by olm-fixtures. A held leader's
// function key, Caps Lock as F18 or Right Option as F16 after the remap, is swallowed whole: a quick
// tap does what the key does alone, a hold past the delay shows the sheet, a key pressed under it runs
// what it is bound to, and an unbound one passes on as the leader and the key when passthrough says so.
// A key up that never comes is caught three ways, secure input turned on and the tap switched off,
// both asked by a watch every quarter second from the hold's start, and thirty seconds without a key
// down. lib/chordkey.lua's comments hold the why of each rule, and this keeps its order exactly.
//
// The engine knows no clock and no keyboard. It is handed a clock and the world, what it posts and
// asks, so the fixture runs it on a virtual clock and the app on the tap's own run loop. It is
// confined to whichever thread drives it.

import Foundation

/// A timer the engine can stop.
public protocol ChordTimer: AnyObject { func stop() }

/// The clock the engine schedules on.
public protocol ChordClock: AnyObject {
  var now: Double { get }
  func after(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer
  func every(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer
}

public final class ChordEngine {
  /// What the engine does to and asks of the machine.
  public struct World {
    /// Posts a key event, the code, down or up and the modifiers it carries, fn included.
    public var post: (Int, Bool, [String]) -> Void
    public var secureInput: () -> Bool
    public var tapEnabled: () -> Bool
    public var restartTap: () -> Void
    public var log: (String) -> Void
    public var repeatDelay: () -> Double
    public var repeatInterval: () -> Double
    public init(post: @escaping (Int, Bool, [String]) -> Void, secureInput: @escaping () -> Bool,
      tapEnabled: @escaping () -> Bool, restartTap: @escaping () -> Void, log: @escaping (String) -> Void,
      repeatDelay: @escaping () -> Double, repeatInterval: @escaping () -> Double) {
      self.post = post
      self.secureInput = secureInput
      self.tapEnabled = tapEnabled
      self.restartTap = restartTap
      self.log = log
      self.repeatDelay = repeatDelay
      self.repeatInterval = repeatInterval
    }
  }

  public enum RepeatMode: String { case system, driven }

  /// What a bound key runs, handed its depth, nil when an autorepeat of the system calls it.
  public typealias Handler = (Int?) -> Void

  /// One held key's settings and its consumer.
  public struct Options {
    public var holdDelay: Double?
    public var tapThreshold: Double?
    public var passthrough: Bool?
    public var repeatMode: RepeatMode?
    public var repeatDelay: Double?
    public var repeatInterval: Double?
    public var onTap: (() -> Void)?
    public var onHold: ((Int) -> Void)?
    public var onHoldEnd: ((Int) -> Void)?
    /// The key pressed and the modifiers held, fn included, answering its handler and whether it repeats.
    public var onKey: ((Int, Set<String>) -> (Handler, Bool)?)?
    public init() {}
  }

  final class Key {
    let code: Int
    let holdDelay: Double
    let tapThreshold: Double
    let passthrough: Bool
    let repeatMode: RepeatMode
    let repeatDelay: Double?
    let repeatInterval: Double?
    let options: Options
    var active = false
    var used = false
    var shown = false
    var downTime = 0.0
    var holdTimer: ChordTimer?
    var passthroughDown = false
    var passedKeys: Set<Int> = []
    var repeatTimer: ChordTimer?
    var repeatCode: Int?
    var repeatFired = 0
    var staleTimer: ChordTimer?
    init(code: Int, engine: ChordEngine, options: Options) {
      self.code = code
      holdDelay = options.holdDelay ?? engine.holdDelay
      tapThreshold = options.tapThreshold ?? engine.tapThreshold
      passthrough = options.passthrough ?? engine.passthrough
      repeatMode = options.repeatMode ?? engine.repeatMode
      repeatDelay = options.repeatDelay
      repeatInterval = options.repeatInterval
      self.options = options
    }
  }

  /// lib/chordkey.lua's STALE_WINDOW and WATCH_INTERVAL, and the beat an overlay's teardown is given.
  public static let staleWindow = 30.0
  public static let watchInterval = 0.25
  public static let overlaySettle = 0.05
  static let mods = ["cmd", "alt", "ctrl", "shift", "fn"]

  public var holdDelay = 0.6
  public var tapThreshold = 0.2
  public var passthrough = false
  public var repeatMode = RepeatMode.system

  private let clock: ChordClock
  private let world: World
  private var keys: [Int: Key] = [:]
  private var order: [Int] = []
  private var deferred: [ObjectIdentifier: ChordTimer] = [:]
  private var watch: ChordTimer?

  public init(clock: ChordClock, world: World) {
    self.clock = clock
    self.world = world
  }

  public func addKey(_ code: Int, _ options: Options) {
    if keys[code] == nil { order.append(code) }
    keys[code] = Key(code: code, engine: self, options: options)
  }

  /// Takes a key out, its hold ended first.
  public func removeKey(_ code: Int) {
    guard let k = keys[code] else { return }
    if k.active { release(k) }
    stopKey(k)
    keys[code] = nil
    order.removeAll { $0 == code }
  }

  public var codes: [Int] { order }

  public func isActive(_ code: Int) -> Bool { keys[code]?.active == true }

  /// One key event from the tap, answering whether it is swallowed. fromKeyboard is false for an event
  /// a program posted, which always passes.
  public func handle(down: Bool, code: Int, flags: Set<String>, autorepeat: Bool, fromKeyboard: Bool) -> Bool {
    guard fromKeyboard else { return false }
    if let k = keys[code] {
      if down {
        if !k.active {
          k.active = true
          k.used = false
          k.shown = false
          k.passthroughDown = false
          k.passedKeys = []
          k.downTime = clock.now
          if let onHold = k.options.onHold {
            k.holdTimer = clock.after(k.holdDelay) { [weak k] in
              guard let k, k.active, !k.used else { return }
              k.shown = true
              onHold(k.code)
            }
          }
          watchHolds()
        }
        armStale(k)
      } else {
        release(k)
      }
      return true
    }
    for c in order {
      guard let held = keys[c], held.active else { continue }
      if down { armStale(held) }
      if down && !autorepeat {
        held.used = true
        cancelHold(held)
        let wasShown = held.shown
        if held.shown, let end = held.options.onHoldEnd {
          end(held.code)
          held.shown = false
        }
        if let (fn, repeats) = held.options.onKey?(code, flags) {
          after(wasShown ? Self.overlaySettle : 0) { fn(0) }
          if repeats && held.repeatMode == .driven { startRepeat(held, code, fn) }
          return true
        }
        if held.passthrough {
          passDown(held)
          held.passedKeys.insert(code)
          world.post(code, true, Self.list(flags))
        }
        return true
      }
      if down && autorepeat {
        if let (fn, repeats) = held.options.onKey?(code, flags), repeats, held.repeatMode != .driven { fn(nil) }
        return true
      }
      if !down && held.repeatCode == code { stopRepeat(held) }
      if held.passthrough && held.passedKeys.contains(code) {
        if !down {
          held.passedKeys.remove(code)
          world.post(code, false, Self.list(flags))
        }
        return true
      }
      return true
    }
    return false
  }

  /// Every hold ended and every timer stopped.
  public func stop() {
    stopWatch()
    for c in order { if let k = keys[c] { stopKey(k) } }
  }

  private func stopKey(_ k: Key) {
    cancelHold(k)
    stopRepeat(k)
    cancelStale(k)
    k.active = false
    k.shown = false
    k.passthroughDown = false
    k.passedKeys = []
  }

  static func list(_ flags: Set<String>) -> [String] { mods.filter { flags.contains($0) } }

  private func after(_ delay: Double, _ fn: @escaping () -> Void) {
    final class Slot {}
    let slot = Slot()
    let id = ObjectIdentifier(slot)
    deferred[id] = clock.after(delay) { [weak self] in
      _ = slot
      self?.deferred[id] = nil
      fn()
    }
  }

  private func cancelHold(_ k: Key) {
    k.holdTimer?.stop()
    k.holdTimer = nil
  }

  private func stopRepeat(_ k: Key) {
    k.repeatTimer?.stop()
    k.repeatTimer = nil
    k.repeatCode = nil
    k.repeatFired = 0
  }

  private func repeatWait(_ k: Key, _ fired: Int) -> Double {
    fired == 0 ? (k.repeatDelay ?? world.repeatDelay()) : (k.repeatInterval ?? world.repeatInterval())
  }

  private func startRepeat(_ k: Key, _ code: Int, _ fn: @escaping Handler) {
    stopRepeat(k)
    k.repeatCode = code
    k.repeatFired = 0
    func tick() {
      guard k.active, k.repeatCode == code else { return }
      fn(k.repeatFired + 1)
      k.repeatFired += 1
      k.repeatTimer = clock.after(repeatWait(k, k.repeatFired)) { tick() }
    }
    k.repeatTimer = clock.after(repeatWait(k, 0)) { tick() }
  }

  private func cancelStale(_ k: Key) {
    k.staleTimer?.stop()
    k.staleTimer = nil
  }

  private func armStale(_ k: Key) {
    cancelStale(k)
    k.staleTimer = clock.after(Self.staleWindow) { [weak self, weak k] in
      guard let self, let k else { return }
      k.staleTimer = nil
      guard k.active else { return }
      self.release(k, lost: "it saw no key-down for \(Self.number(Self.staleWindow))s")
    }
  }

  private func watchHolds() {
    guard watch == nil else { return }
    watch = clock.every(Self.watchInterval) { [weak self] in
      guard let self else { return }
      let any = self.order.contains { self.keys[$0]?.active == true }
      guard any else { return self.stopWatch() }
      var why: String?
      if self.world.secureInput() {
        why = "secure input was turned on while it was held"
      } else if !self.world.tapEnabled() {
        why = "the system disabled the event tap while it was held"
        self.world.restartTap()
      }
      guard let why else { return }
      for c in self.order { if let k = self.keys[c], k.active { self.release(k, lost: why) } }
      self.stopWatch()
    }
  }

  private func stopWatch() {
    watch?.stop()
    watch = nil
  }

  /// lib/chordkey.lua's _release, the real key up and every recovery alike.
  private func release(_ k: Key, lost: String? = nil) {
    if let lost { world.log("leader \(k.code) was released without its key-up, because \(lost)") }
    cancelHold(k)
    stopRepeat(k)
    cancelStale(k)
    let wasShown = k.shown, wasUsed = k.used
    let heldFor = clock.now - k.downTime
    k.shown = false
    k.active = false
    if k.passthrough { endPassthrough(k) }
    if lost == nil, let tap = k.options.onTap, !wasUsed, heldFor < k.tapThreshold { after(0, tap) }
    if wasShown, let end = k.options.onHoldEnd { end(k.code) }
  }

  private func passDown(_ k: Key) {
    guard !k.passthroughDown else { return }
    k.passthroughDown = true
    world.post(k.code, true, [])
  }

  private func endPassthrough(_ k: Key) {
    for code in k.passedKeys.sorted() { world.post(code, false, []) }
    k.passedKeys = []
    if k.passthroughDown {
      k.passthroughDown = false
      world.post(k.code, false, [])
    }
  }

  /// A number as Lua's tostring spells it, a whole one with no point.
  static func number(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }
}
