// VPN, a core list built into Olm.app, step 7.3c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-VPN.md,
// the port of plugins/vpn/init.lua. Every row, every word and every reading of a CLI is VPModel's,
// held to the fixtures the Lua model records, so this file joins the reads, the state file, the order
// and the choices.
//
// - An open reads all three answers at once, the status, the backend's own selection and the places,
//   each run with its time limit. The rows answer at once from what the last read left, the waiting
//   row standing while there are no places yet, and the rows again once the read landed, through
//   rowsLanded. A read the list moved away from, a provider switched, lands nowhere.
// - Where a connect goes is the model's three rungs, the backend's selection, the place this tool last
//   connected to on this backend in state.json, and the most recently chosen of the loaded places.
// - Choosing the action row connects to the place it names or disconnects. Choosing a place lifts it
//   to the front of the order in recency.json, remembers it as this backend's target and connects.
// - Provider, the actions pane verb, lists each backend In use, Installed or Not installed. A switch
//   remembers the choice and reads the new backend afresh.
// - Without the backend's CLI the list is one row naming what is missing and the app that provides
//   it. Like every row here it is drawn inert yet keeps its actions pane, so Provider is reachable
//   from it, the Lua row's way out.
//
// The list keeps no watch, so nothing stands aside while Hammerspoon serves the tool.

import Foundation
import OlmKit

public actor Vpn: ListSource {
  public static let id = "vpn"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: "vpn", key: "state", title: "VPN choices",
    holds: "The VPN chosen, the locations picked and their order", place: .folder("~/.olm/data/vpn"), shared: true)]
  public nonisolated let manifest = Manifest(name: Vpn.id, title: "VPN", actions: [
    Action(id: "switchProvider", title: "Provider"),
  ])

  /// The Lua manifest's icons, by key, their sf entries.
  static let symbols = ["connect": "lock", "disconnect": "lock.open", "settings": "gearshape",
    "warn": "exclamationmark.triangle", "loading": "clock", "vpn": "globe"]

  let state: VPStateFile
  let order: RecencyFile
  let dirs: [String]
  let backends: [VPBackend]
  let log: @Sendable (String) -> Void

  /// The backend driving the list, its file stem, chosen at the first open.
  private var activeId: String?
  /// Its CLI, nil where it is not installed, looked up again at every open.
  private var path: String?
  private var current = VPStatus.unavailable
  private var target: VPTarget?
  private var cache: [VPLocation] = []
  private var refused = false
  /// IVPN's places by gateway, from its last listing, which its status names a host by.
  private var byHost: [String: VPPlace] = [:]
  /// Raised by a switch, so a read of the backend left behind lands nowhere.
  private var generation = 0
  private var fetch: Task<Void, Never>?
  private var warned: Set<String> = []

  public init(state: VPStateFile = VPStateFile(),
              order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: "vpn"), label: "vpn"),
              dirs: [String] = VPCli.dirs, backends: [VPBackend] = VPBackend.all,
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm vpn: %@", $0) }) {
    self.state = state
    self.order = order
    self.dirs = dirs
    self.backends = backends
    self.log = log
  }

  func backend(_ id: String?) -> VPBackend? { backends.first { $0.id == id } }

  /// The stored provider when its CLI is here, else the first backend whose CLI is, else the first,
  /// init.lua's chooseInitial.
  func chooseInitial() -> String? {
    let stored = state.read().provider
    if let b = backends.first(where: { $0.id == stored && VPCli.find($0.tool, in: dirs) != nil }) { return b.id }
    if let b = backends.first(where: { VPCli.find($0.tool, in: dirs) != nil }) { return b.id }
    return backends.first?.id
  }

  /// The active backend's CLI looked up, and said once when it is missing.
  func resolve() {
    if activeId == nil { activeId = chooseInitial() }
    guard let b = backend(activeId) else { return }
    path = VPCli.find(b.tool, in: dirs)
    if path == nil, warned.insert(b.id).inserted { log("\(b.name) CLI not found, VPN controls disabled. \(b.note)") }
  }

  // MARK: The read

  /// All three answers read at once, unless a read is already on its way.
  func startFetch() {
    guard fetch == nil, let id = activeId, let path else { return }
    let gen = generation, hosts = byHost
    fetch = Task {
      async let status = VPCli.status(id, path, byHost: hosts)
      async let selected = VPCli.selected(id, path)
      async let list = VPCli.locations(id, path)
      let read = await (status, selected, list)
      self.land(gen, status: read.0, selected: read.1, list: read.2)
    }
  }

  /// A read landed, each answer that ran past its limit leaving what the last read left, init.lua's
  /// landedGate.
  func land(_ gen: Int, status: VPStatus?, selected: VPTarget?, list: [VPLocation]?) {
    guard gen == generation else { return }
    fetch = nil
    if let status { current = status }
    if let list {
      let check = VPModel.validateLocations(list.map(VPModel.foundation))
      refused = !check.ok
      var kept = list
      if !check.ok {
        log("the \(activeId ?? "?") provider listed a location that breaks the contract, entry \(check.index ?? 0), \(check.gap ?? "")")
        kept = []
      }
      cache = Recency.order(kept, order.read()) { $0.id }
      if activeId == "ivpn" {
        byHost = [:]
        for l in kept { byHost[l.id] = VPPlace(city: l.city, country: l.country) }
      }
    }
    target = VPModel.targetFrom(read: selected, stored: activeId.flatMap { VPModel.storedTarget(state.read(), id: $0) },
      recent: VPModel.recentTarget(cache, order: order.read()))
  }

  // MARK: Rows

  func view(_ query: String) -> VPView {
    let b = backend(activeId)
    return VPView(available: path != nil, query: query, current: current, target: target, cache: cache,
      refused: refused, name: b?.name ?? activeId, note: b?.note)
  }

  static func key(_ item: VPItem) -> String {
    switch item {
    case .connect: return "connect"
    case .disconnect: return "disconnect"
    case .unavailable: return "unavailable"
    case .waiting: return "waiting"
    case .refused: return "refused"
    case .location(let l): return "loc:" + l.id
    }
  }

  /// A model row as the stage draws it. A row the Lua draws disabled is dimmed, so its actions pane
  /// still opens on it.
  static func row(_ r: VPRow) -> Row {
    let icon: Icon
    switch r.icon {
    case .key(let k): icon = .symbol(symbols[k] ?? symbols["vpn"]!)
    case .emoji(let e): icon = .emoji(e)
    case .none: icon = Icon.none
    }
    return Row(key: key(r.item), title: r.title, subtitle: r.subtitle, icon: icon, pinned: r.pinned,
      names: r.names, dimmed: r.inert)
  }

  func answer(_ query: String) -> RowsAnswer {
    RowsAnswer(rows: VPModel.rows(view(query)).map(Self.row), pending: fetch != nil)
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    resolve()
    startFetch()
    return Level(placeholder: "Search locations")
  }

  public func rows(_ query: Query) async throws -> RowsAnswer { answer(query.text) }

  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    guard let fetch else { return nil }
    await fetch.value
    return answer(query.text)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let id = activeId, let path,
      let row = VPModel.rows(view(pick.query)).first(where: { Self.key($0.item) == pick.key }) else { return [] }
    switch row.item {
    case .connect(let t): act(id, path, connect: t)
    case .disconnect: act(id, path, connect: nil, disconnect: true)
    case .location(let l):
      order.touch(l.id)
      state.change { VPModel.rememberTarget($0, id: id, loc: l.target) }
      act(id, path, connect: VPTarget(countryCode: l.countryCode, cityCode: l.cityCode))
    default: return []
    }
    return [.hide]
  }

  /// A connect or a disconnect off the actor, then the status read again, the engine's refresh, so a
  /// list opened meanwhile says where the tunnel went.
  func act(_ id: String, _ path: String, connect t: VPTarget?, disconnect: Bool = false) {
    let gen = generation, log = log, hosts = byHost
    Task {
      let why = disconnect ? await VPCli.disconnect(id, path) : await VPCli.connect(id, path, t)
      if let why { log((disconnect ? "disconnect" : "connect") + " failed, " + why) }
      let status = await VPCli.status(id, path, byHost: hosts)
      self.refreshed(gen, status)
    }
  }

  func refreshed(_ gen: Int, _ status: VPStatus?) {
    guard gen == generation, let status else { return }
    current = status
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard action == "switchProvider", let choice, switchTo(choice) else { return [] }
    return [.rows(hold: false)]
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == "switchProvider" else { return [] }
    let entries = backends.map { VPEntry(id: $0.id, name: $0.name, usable: VPCli.find($0.tool, in: dirs) != nil) }
    return VPModel.providerChoices(entries, activeId: activeId).map { c in
      Choice(ref: c.value, title: c.title, subtitle: c.subtitle, icon: c.warn ? .symbol(Self.symbols["warn"]!) : nil,
        current: c.current, enabled: c.enabled)
    }
  }

  /// The list on another backend, init.lua's switchTo: a new generation, so nothing of the one left
  /// behind is written under it, the choice remembered and the new backend read. Answers whether it
  /// switched.
  func switchTo(_ id: String) -> Bool {
    guard id != activeId, let b = backend(id), let found = VPCli.find(b.tool, in: dirs) else { return false }
    generation += 1
    fetch?.cancel()
    fetch = nil
    cache = []
    refused = false
    current = .unavailable
    target = nil
    byHost = [:]
    activeId = id
    path = found
    state.change { VPModel.withProvider($0, id: id) }
    startFetch()
    return true
  }

  /// Nothing to let go of, the places kept for the next open as the Lua list keeps them.
  public func close() async {}
}
