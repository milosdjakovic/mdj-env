// Append Copy and Paste Next, step 6.5e of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CLIPBOARD.md,
// the port of plugins/clipboard/manager/session.lua, whose comments hold the reasons this keeps.
//
// - Append Copy reads the selection, straight off the focused element or by a Command and C whose
//   copy is put back, and glues it onto the newest entry with a newline when that entry is text a
//   real copy made, otherwise starts a new entry as a copy would. Either way the whole of it is put
//   on the clipboard, so a plain paste delivers everything gathered.
// - Paste Next walks the history from the newest, one entry a press, text set straight into the
//   focused field where the field takes it and pasted otherwise, the clipboard put back once a burst
//   goes quiet. A press inside an unsettled paste is queued, at most eight.
// - A walk ends on the app in front changing, ten idle seconds, a genuine copy, or a plain Command
//   and V. The first two are read at the press, the last two are told, noteCapture and userPasted.
//
// The engine is injected, Paster in OlmCore through CBInserting, so this holds the policy and no
// pasteboard, and the fixtures drive it over a fake.

import Foundation
import OlmKit

/// What the session needs of the insertion engine.
@MainActor public protocol CBInserting: AnyObject {
  typealias Snapshot = [[String: Data]]
  func write(_ item: Pasted) -> Bool
  func paste(_ item: Pasted, restoreTo: Snapshot?, quiet: Double?, settled: (@MainActor () -> Void)?) -> Bool
  func insertText(_ text: String) -> Bool
  func readSelection() -> String?
  func copySelection(_ done: @escaping @MainActor (String?) -> Void)
  func snapshot() -> Snapshot
  var isReading: Bool { get }
  var ownPastes: Int { get }
}

@MainActor public final class CBSession {
  public var separator = "\n"
  public var idleReset = 10.0
  public var drainDelay = 0.25
  let maxPending = 8
  let walkTimeout = 2.0

  let store: CBStore
  let engine: CBInserting
  let notify: (String) -> Void
  let frontmost: () -> String?
  let folder: () -> String?
  let clock: () -> Double

  /// notify says a message, frontmost answers the bundle id in front, folder where a file pasted
  /// into Finder lands, clock seconds now.
  public init(store: CBStore = CBStore(), engine: CBInserting, notify: @escaping (String) -> Void,
              frontmost: @escaping () -> String?, folder: @escaping () -> String? = { nil },
              clock: @escaping () -> Double = { Date().timeIntervalSince1970 }) {
    self.store = store
    self.engine = engine
    self.notify = notify
    self.frontmost = frontmost
    self.folder = folder
    self.clock = clock
  }

  func history() -> [CBEntry] { (try? store.read().get()) ?? [] }
  func now() -> Int { Int(clock()) }

  // MARK: Append

  /// The key of the entry the last genuine copy made, and how many pieces are glued onto it.
  private var target: String?
  private var pieces = 1
  /// A new entry being stored, so a held key does not start a second.
  private var appending = false

  /// The newest entry, while it is the target and text.
  func appendable() -> CBEntry? {
    guard let target, let head = history().first, head.key ?? CBModel.key(head) == target,
      head.kind == "text" || head.kind == "url" else { return nil }
    return head
  }

  /// The live accumulator's key and its pieces, for the list's row, nil for a single piece.
  public func accumulator() -> (key: String, pieces: Int)? {
    guard pieces >= 2, let head = appendable(), let key = head.key ?? CBModel.key(head) else { return nil }
    return (key, pieces)
  }

  public func appendCopy() {
    if engine.isReading || walking || appending { return }
    func accept(_ text: String?) {
      guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        notify("Nothing selected")
        return
      }
      if let head = appendable(), grow(head, text) {
        notify("Appended, \(pieces) pieces")
        resetSequence()
        return
      }
      appending = true
      Task { @MainActor in
        if await self.startNew(text) { self.notify("Append started") }
        self.appending = false
        self.resetSequence()
      }
    }
    if let direct = engine.readSelection() { accept(direct) } else { engine.copySelection(accept) }
  }

  func startNew(_ text: String) async -> Bool {
    var entry = CBModel.textEntry(text, now: now())
    entry.sourceApp = frontmost()
    guard let stored = try? await store.add(entry, now: now()).get() else { return false }
    target = stored.key ?? CBModel.key(stored)
    pieces = 1
    _ = engine.write(.text(stored.text ?? text))
    return true
  }

  func grow(_ head: CBEntry, _ text: String) -> Bool {
    let grown = CBModel.textEntry((head.text ?? "") + separator + text, now: now())
    guard case .success(let found) = store.replaceText(head, with: grown), let h = found else { return false }
    target = h.key ?? CBModel.key(h)
    pieces += 1
    _ = engine.write(.text(h.text ?? ""))
    return true
  }

  // MARK: Walk

  struct Run {
    var list: [CBEntry]
    var index: Int
    var app: String?
    var clipboard: CBInserting.Snapshot
    var at: Double
  }
  private var run: Run?
  private var walking = false
  private var pending = 0
  private var watchdog: DispatchWorkItem?

  func runStillApplies() -> Bool {
    guard let run else { return false }
    return run.app == frontmost() && clock() - run.at <= idleReset
  }

  /// Ends a walk, so the next press starts from the newest again.
  public func resetSequence() {
    run = nil
    pending = 0
  }

  func releaseWalk() {
    watchdog?.cancel()
    watchdog = nil
    walking = false
    if pending > 0 {
      pending -= 1
      DispatchQueue.main.asyncAfter(deadline: .now() + drainDelay) { MainActor.assumeIsolated { self.pasteNext() } }
    }
  }

  public func pasteNext() {
    if walking {
      if pending < maxPending { pending += 1 }
      return
    }
    if runStillApplies(), var r = run {
      if r.index >= r.list.count - 1 {
        notify("End of history")
        r.at = clock()
        run = r
        pending = 0
        return
      }
      r.index += 1
      run = r
    } else {
      let list = history()
      guard !list.isEmpty else {
        notify("History is empty")
        return
      }
      run = Run(list: list, index: 0, app: frontmost(), clipboard: engine.snapshot(), at: clock())
      pending = 0
    }
    guard var r = run else { return }
    r.at = clock()
    run = r
    let total = r.list.count, entry = r.list[r.index], place = "\(r.index + 1) of \(total)"
    let what = Self.describe(entry)
    if entry.kind == "text" || entry.kind == "url", engine.insertText(entry.text ?? "") {
      notify("\(place), \(what)")
      return
    }
    walking = true
    let dog = DispatchWorkItem { MainActor.assumeIsolated {
      NSLog("Olm clipboard: no settle within %.1fs, the walk released", self.walkTimeout)
      self.releaseWalk()
    } }
    watchdog = dog
    DispatchQueue.main.asyncAfter(deadline: .now() + walkTimeout, execute: dog)
    let item = CBPasting.pasted(entry, media: store.media, folder: entry.kind == "file" ? folder() : nil)
    if let item, engine.paste(item, restoreTo: r.clipboard, quiet: drainDelay + 0.05, settled: { [weak self] in self?.releaseWalk() }) {
      notify("\(place), \(what)\(fileNote(entry))")
    } else {
      notify("\(place), \(what) is gone")
      releaseWalk()
    }
  }

  /// session.lua's describe, what a step handed over.
  public static func describe(_ e: CBEntry) -> String {
    switch e.kind {
    case "text", "url": return "\(e.chars ?? (e.text ?? "").unicodeScalars.count) chars"
    case "image": return e.title ?? "image"
    default:
      let n = e.files?.count ?? e.paths?.count ?? 0
      return n > 1 ? "\(n) files" : "file " + CBModel.oneLine(e.title ?? "", 40)
    }
  }

  func fileNote(_ e: CBEntry) -> String {
    e.kind == "file" && CBModel.fileBadge(e, exists: { FileManager.default.fileExists(atPath: $0) }) == "Deleted"
      ? ", some missing" : ""
  }

  // MARK: Told

  /// A genuine copy the app's monitor read while it serves the clipboard, step 6.5f, stored at the
  /// front as monitor.lua's capture stores it, then noted.
  public func captured(_ read: CBEntry, image: Data?, sourceApp: String?) {
    // Handed to the store and touched nowhere else, though its unknown fields keep it from being Sendable.
    nonisolated(unsafe) var entry = read
    entry.sourceApp = sourceApp
    Task { @MainActor in
      guard case .success(let stored) = await self.store.add(entry, image: image, now: self.now()) else {
        NSLog("Olm clipboard: a copy was not stored")
        return
      }
      self.noteCapture(stored.key ?? CBModel.key(stored))
    }
  }

  /// A genuine copy, its key, which becomes the append's target and ends a walk.
  public func noteCapture(_ key: String?) {
    target = key
    pieces = 1
    resetSequence()
  }

  /// A plain Command and V a person pressed, which ends a walk; one of the engine's own is ignored.
  public func userPasted() {
    if engine.ownPastes > 0 { return }
    resetSequence()
  }
}
