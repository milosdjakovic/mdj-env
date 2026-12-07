// Browser tabs' list in Olm.app, step 7.10c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BROWSERTABS.md,
// under olm://browserTabs. Every open tab of every switched on browser, read through the JXA the
// bundle carries, ordered and drawn by BTModel, which the fixtures Hammerspoon's model records hold to
// the Lua's answers. The tabs opened here are the recency.json Hammerspoon's list shares, and the
// Browsers switches the browsers.json beside it.
//
// An open paints the last listing at once in today's order, or Reading tabs on the first, and the
// browsers and their permissions are read in the background, the answer landing in place only when
// it says something new. Choosing a tab asks its browser to select it, then focuses the tab's own
// window and checks the browser came forward, asking once more when it did not.

import Foundation
import OlmKit

/// A browser the list reads, its name, its bundle id and which scripts speak its dictionary.
public struct BTBrowser: Sendable, Equatable {
  public var name: String
  public var bundleID: String
  /// The scripts' stem, safari or chromium.
  public var scripts: String
  public init(name: String, bundleID: String, scripts: String) {
    self.name = name
    self.bundleID = bundleID
    self.scripts = scripts
  }
}

public actor BrowserTabs: ListSource {
  public static let id = "browserTabs"
  public nonisolated let manifest = Manifest(name: BrowserTabs.id, title: "Browser Tabs", actions: [
    Action(id: "toggleBrowser", title: "Browsers"),
  ])

  /// The manifest's icons, by key, their sf entries.
  static let symbols = ["browsers": "macwindow.on.rectangle", "warn": "exclamationmark.triangle",
    "permission": "hand.raised", "ask": "lock.open", "reading": "clock", "none": "nosign"]
  /// The action that switches browsers, the manifest's extra.
  static let toggle = "toggleBrowser"
  /// How long the raise is given before it is checked, the Lua's RAISE_CONFIRM_SECONDS.
  let raiseCheck: Duration

  let browsers: [BTBrowser]
  let defaults: [String]
  let system: any BTSystem
  let order: RecencyFile
  let switches: BTSwitches

  /// The last listing read, nil before the first.
  private var tabs: [BTTab]?
  private var errors: [String: String] = [:]
  private var perms: [String: String] = [:]
  private var reading: Task<Void, Never>?
  /// What the rows last answered said, so a landing that says the same is not drawn again.
  private var answered: String?
  /// The items of the rows last answered, by key, what choosing one does.
  private var items: [String: BTItem] = [:]

  public init(browsers: [BTBrowser], defaults: [String], system: any BTSystem,
              order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: "browserTabs"), limit: 2000, label: "browserTabs"),
              switches: BTSwitches = BTSwitches(), raiseCheck: Duration = .milliseconds(150)) {
    self.browsers = browsers
    self.defaults = defaults
    self.system = system
    self.order = order
    self.switches = switches
    self.raiseCheck = raiseCheck
  }

  func statuses() -> [BTStatus] {
    let stored = switches.read()
    return browsers.map { b in
      BTStatus(name: b.name, bundleID: b.bundleID,
        enabled: BTModel.isEnabled(stored: stored, defaults: defaults, bundleID: b.bundleID),
        installed: system.installed(b.bundleID), running: system.running(b.bundleID))
    }
  }

  func browser(_ bundleID: String?) -> BTBrowser? { browsers.first { $0.bundleID == bundleID } }

  /// Reads every queryable browser's tabs and every switched on browser's permission at once, the
  /// Lua's listTabs and refreshPermissions, a second ask joining the read in flight.
  func read() {
    guard reading == nil else { return }
    let now = statuses(), system = system, browsers = browsers
    reading = Task { [weak self] in
      async let perms = Self.permissions(now, system)
      async let listed = Self.listing(now, browsers, system)
      let (p, l) = await (perms, listed)
      await self?.landed(perms: p, tabs: l.tabs, errors: l.errors)
    }
  }

  static func permissions(_ now: [BTStatus], _ system: any BTSystem) async -> [String: String] {
    await withTaskGroup(of: (String, String).self) { group in
      for s in now where s.installed && s.enabled {
        group.addTask { (s.bundleID, BTModel.stateOf(await system.permission(s.bundleID, ask: false))) }
      }
      var out: [String: String] = [:]
      for await (id, state) in group { out[id] = state }
      return out
    }
  }

  static func listing(_ now: [BTStatus], _ browsers: [BTBrowser], _ system: any BTSystem) async
    -> (tabs: [BTTab], errors: [String: String]) {
    let live = browsers.filter { b in now.contains { $0.bundleID == b.bundleID && $0.enabled && $0.installed && $0.running } }
    let answers = await withTaskGroup(of: (Int, [BTTab]?, String?).self) { group in
      for (i, b) in live.enumerated() {
        group.addTask {
          let run = await system.script(b.scripts + "-list.js", [b.bundleID])
          guard run.status == 0 else {
            NSLog("Olm browser tabs: %@ did not answer, %@", b.name, run.err)
            return (i, nil, BTModel.readError(run.err))
          }
          let body = run.out.trimmingCharacters(in: .whitespacesAndNewlines)
          guard !body.isEmpty else { return (i, nil, "the browser returned nothing") }
          guard let data = try? JSONSerialization.jsonObject(with: Data(body.utf8)), data is [Any] else {
            return (i, nil, "the browser returned an unreadable answer")
          }
          return (i, BTModel.listing(data).map { t in
            var t = t
            t.browser = b.name
            t.bundleID = b.bundleID
            return t
          }, nil)
        }
      }
      var out: [(Int, [BTTab]?, String?)] = []
      for await a in group { out.append(a) }
      return out.sorted { $0.0 < $1.0 }
    }
    var tabs: [BTTab] = [], errors: [String: String] = [:]
    for (i, listed, err) in answers {
      if let listed { tabs += listed }
      if let err { errors[live[i].bundleID] = err }
    }
    return (tabs, errors)
  }

  private func landed(perms: [String: String], tabs: [BTTab], errors: [String: String]) {
    self.perms = perms
    self.tabs = tabs
    self.errors = errors
    reading = nil
  }

  func ranks() -> [String: Int] {
    Dictionary(order.read().enumerated().map { ($0.element, $0.offset + 1) }, uniquingKeysWith: { first, _ in first })
  }

  static func key(_ item: BTItem) -> String {
    switch item {
    case .tab(let t): return "tab\u{1}" + BTModel.keyFor(t.bundleID, t.url) + "\u{1}" + t.windowID + "\u{1}" + String(t.tabIndex)
    case .noop(_, let key): return key ?? "none"
    case .request(_, let key), .openSettings(_, let key): return key
    }
  }

  static func row(_ r: BTRow) -> Row {
    let icon: Icon? = switch r.icon {
    case .app(let bundleID): bundleID.map { Icon.app($0) }
    case .key(let k): Icon.symbol(symbols[k] ?? "rectangle.stack")
    }
    return Row(key: key(r.item), title: r.title, subtitle: r.subtitle, icon: icon, filterText: r.filterText,
      bonus: r.bonus ?? 0, pinned: r.pinned, inert: r.enabled == false, keywords: r.keywords.map { [$0] } ?? [],
      names: r.names)
  }

  /// The rows now, in today's order, and what they say, for the landing to compare.
  func answer() -> (rows: [Row], said: String) {
    let ranks = ranks(), now = statuses()
    let browserRank = Dictionary(browsers.enumerated().map { ($0.element.bundleID, $0.offset + 1) }, uniquingKeysWith: { a, _ in a })
    let listed = BTModel.ordered(tabs ?? [], browserRank: browserRank, ranks: ranks)
    let built = BTModel.listRows(loading: tabs == nil, statuses: now, errors: errors, where: nil, voice: BTModel.olm,
      tabs: listed, ranks: ranks, perms: perms)
    items = Dictionary(built.map { (Self.key($0.item), $0.item) }, uniquingKeysWith: { first, _ in first })
    let said = BTModel.signature(listed) + "\u{2}" + built.filter(\.pinned).map { $0.title + "\u{1}" + $0.subtitle }
      .joined(separator: "\u{2}")
    return (built.map(Self.row), said)
  }

  public func open(query: String) async -> Level {
    read()
    return Level(placeholder: BTModel.placeholder)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let (rows, said) = answer()
    answered = said
    return RowsAnswer(rows: rows, pending: reading != nil)
  }

  /// The rows again once a read has landed, nil when they say what was already drawn, since a redraw
  /// of the same rows would only move the highlight off its row.
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    if let task = reading { await task.value }
    try Task.checkCancellation()
    let (rows, said) = answer()
    guard said != answered else { return nil }
    answered = said
    return RowsAnswer(rows: rows, pending: false)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let item = items[pick.key] else { return [] }
    switch item {
    case .tab(let t):
      // A blank address is never remembered, since every new tab shares it.
      if !t.url.isEmpty { order.touch(BTModel.keyFor(t.bundleID, t.url)) }
      let system = system, wait = raiseCheck
      guard let b = browser(t.bundleID) else { return [.hide] }
      Task.detached { await Self.activate(t, b, system: system, wait: wait) }
      return [.hide]
    case .request(let bundleID, _):
      // The list stays while macOS asks, the person belonging on the row they acted on, and is read
      // again once it is answered, a grant listing the tabs at once.
      let state = BTModel.stateOf(await system.permission(bundleID, ask: true))
      perms[bundleID] = state
      if state != BTModel.State.granted {
        NSLog("Olm browser tabs: the automation request for %@ ended as %@", bundleID, state)
      }
      read()
      return [.rows(hold: true)]
    case .openSettings:
      return [.openURL(BTModel.settingsURL), .hide]
    case .noop:
      return []
    }
  }

  /// Selects the tab in its browser, then focuses its window by number, by the window's name or by the
  /// tab's title, else the browser, and asks once more when the browser is not in front after a beat.
  static func activate(_ t: BTTab, _ b: BTBrowser, system: any BTSystem, wait: Duration) async {
    let run = await system.script(b.scripts + "-activate.js", BTModel.activateArgs(b.bundleID, t))
    let answer = (try? JSONSerialization.jsonObject(with: Data(run.out.utf8))) as? [String: Any]
    guard run.status == 0, BTModel.isTrue(answer?["ok"]) else {
      NSLog("Olm browser tabs: could not open the tab in %@, %@", b.name, run.status == 0 ? "the browser said no" : BTModel.readError(run.err))
      return
    }
    let name = answer?["name"] as? String
    let raise = {
      system.focusWindow(b.bundleID) { windows in
        if case .found(let index, _) = BTModel.windowFor(windows, windowID: t.windowID, windowName: name, tabTitle: t.title) {
          return index
        }
        return nil
      }
    }
    let focused = raise()
    if !focused { system.activate(b.bundleID) }
    try? await Task.sleep(for: wait)
    if system.frontmost() != b.bundleID {
      NSLog("Olm browser tabs: %@ was not frontmost after the raise, raising it again", b.name)
      if !(focused && raise()) { system.activate(b.bundleID) }
    }
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == Self.toggle else { return [] }
    return BTModel.choices(statuses(), perms: perms).map { c in
      Choice(ref: c.value, title: c.title, subtitle: c.subtitle, icon: c.icon.map { .symbol(Self.symbols[$0] ?? "exclamationmark.triangle") },
        enabled: c.enabled, on: c.on)
    }
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  /// Switches one browser on or off, then reads the tabs and the permissions again, so one switched
  /// on shows its tabs or the permission it needs and one switched off drops them.
  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard action == Self.toggle, let choice, browser(choice) != nil else { return [] }
    var stored = switches.read()
    stored[choice] = !BTModel.isEnabled(stored: stored, defaults: defaults, bundleID: choice)
    switches.write(stored)
    read()
    return [.rows(hold: true)]
  }

  public func close() async {}

  // For the checks.
  public func settled() async { if let task = reading { await task.value } }
}

/// The Browsers switches, browsers.json under ~/.olm/data/browserTabs, a map from bundle id to on that
/// Hammerspoon's list reads and writes too, plugins/browsertabs/state.lua. A file that will not read is
/// moved aside under a stamped name rather than written over, as the Lua store does.
public final class BTSwitches: @unchecked Sendable {
  public let url: URL
  private let lock = NSLock()

  public init(url: URL = RecencyFile.url(plugin: "browserTabs").deletingLastPathComponent().appendingPathComponent("browsers.json")) {
    self.url = url
  }

  public func read() -> [String: Bool] {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: url) else { return [:] }
    if let map = BTModel.browsersFrom(try? JSONSerialization.jsonObject(with: data)) { return map }
    let stamp = DateFormatter()
    stamp.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + stamp.string(from: Date())
    if (try? FileManager.default.moveItem(atPath: url.path, toPath: aside)) != nil {
      NSLog("Olm browser tabs: could not read %@, moved it to %@ and starting afresh", url.path, aside)
    }
    return [:]
  }

  public func write(_ map: [String: Bool]) {
    lock.lock()
    defer { lock.unlock() }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      let data = try JSONSerialization.data(withJSONObject: map, options: [.prettyPrinted, .sortedKeys])
      try data.write(to: url, options: .atomic)
    } catch {
      NSLog("Olm browser tabs: could not write %@, %@", url.path, String(describing: error))
    }
  }
}
