// Obsidian's list in Olm.app, step 7.9b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-OBSIDIAN.md, under
// olm://obsidian. The vaults from Obsidian's registry, the notes walked off disk, the rows and the URLs
// from OBModel, held to the fixtures the Lua records, and the notes opened here in the recency.json
// Hammerspoon's list shares. A scan stays fresh for 30 seconds. The first open waits for one, and a
// later open shows the last scan while a stale one is redone and landed in place.

import Foundation
import OlmKit

public actor Obsidian: ListSource {
  public static let id = "obsidian"
  public nonisolated let manifest = Manifest(name: Obsidian.id, title: "Obsidian")

  /// The manifest's icons, by key, their sf entries.
  static let symbols = [OBModel.iconNote: "doc.text", OBModel.iconNew: "plus", OBModel.iconSearch: "magnifyingglass"]
  /// How long a scan stays fresh, the Lua RESCAN_AFTER.
  static let fresh = 30.0
  /// The most notes shown, cut after ranking, the manifest's rowLimit.
  static let rowLimit = 200
  /// How long Obsidian is given to come up before a URL follows a launch, the Lua fire's two seconds.
  let launchWait: Duration

  let system: any OBSystem
  let order: RecencyFile
  let clock: @Sendable () -> Double

  private var vaults: [OBVault] = []
  private var notes: [OBNote]?
  private var scannedAt = 0.0
  private var resting: [OBRow]?
  private var rescan: Task<Void, Never>?
  /// An answer said pending, so the rows of the scan on its way are owed, even when it lands before
  /// the stage asks for them.
  private var owed = false
  /// The items of the rows last answered, by key, what choosing one does.
  private var items: [String: OBItem] = [:]

  public init(system: any OBSystem = OBLiveSystem(),
              order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: "obsidian"), label: "obsidian"),
              clock: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 },
              launchWait: Duration = .seconds(2)) {
    self.system = system
    self.launchWait = launchWait
    self.order = order
    self.clock = clock
  }

  /// One full scan, the registry, the vaults and every note, read off the actor's thread.
  static func scan(_ system: any OBSystem) async -> (vaults: [OBVault], notes: [OBNote]) {
    await Task.detached {
      var apps: [String: Any] = [:], dirs: Set<String> = []
      let registry = system.registry()
      if let reg = registry as? [String: Any], let list = reg["vaults"] as? [String: Any] {
        for case let v as [String: Any] in list.values {
          guard let path = v["path"] as? String, system.isDirectory(path) else { continue }
          dirs.insert(path)
          apps[path] = system.appSettings(path)
        }
      }
      let vaults = OBModel.vaults(registry, apps: apps, dirs: dirs)
      var notes: [OBNote] = []
      for vault in vaults {
        for file in system.files(vault.path, walks: OBModel.walks) {
          if let n = OBModel.note(vault, file.rel, mtime: file.mtime) { notes.append(n) }
        }
      }
      return (vaults, notes)
    }.value
  }

  private func land(_ result: (vaults: [OBVault], notes: [OBNote])) {
    vaults = result.vaults
    notes = result.notes
    scannedAt = clock()
    resting = nil
  }

  /// The first scan waited for, a stale one started in the background.
  private func refresh() async {
    if notes == nil {
      land(await Self.scan(system))
      return
    }
    guard rescan == nil, clock() - scannedAt >= Self.fresh else { return }
    let system = system
    rescan = Task { [weak self] in
      let result = await Self.scan(system)
      await self?.finish(result)
    }
  }

  private func finish(_ result: (vaults: [OBVault], notes: [OBNote])) {
    land(result)
    rescan = nil
  }

  private func restingRows() -> [OBRow] {
    if let resting { return resting }
    let ranks = Dictionary(order.read().enumerated().map { ($0.element, $0.offset + 1) }, uniquingKeysWith: { first, _ in first })
    let built = OBModel.resting(notes ?? [], ranks: ranks, vaultCount: vaults.count)
    resting = built
    return built
  }

  static func key(_ item: OBItem?) -> String {
    switch item {
    case .open(_, _, let key)?: return key
    case .new?: return "new"
    case .search?: return "search"
    case nil: return "none"
    }
  }

  static func row(_ r: OBRow) -> Row {
    let icon = r.icon.map { Icon.symbol(symbols[$0] ?? "doc.text") }
    return Row(key: key(r.item), title: r.title, subtitle: r.subtitle, icon: icon, bonus: r.bonus ?? 0, pinned: r.pinned,
      inert: r.enabled == false, tier: Double(r.tier ?? 0))
  }

  func answer(_ query: String) -> RowsAnswer {
    let rows = OBModel.rows(query, resting: vaults.isEmpty ? [] : restingRows(), vaults: vaults)
    items = Dictionary(rows.compactMap { r in r.item.map { (Self.key($0), $0) } }, uniquingKeysWith: { first, _ in first })
    owed = rescan != nil
    return RowsAnswer(rows: rows.map(Self.row), pending: owed)
  }

  public func open(query: String) async -> Level {
    await refresh()
    return Level(placeholder: OBModel.placeholder, rowLimit: Self.rowLimit)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    answer(query.text)
  }

  /// The rows again once a stale scan has landed, nil when no answer is owed.
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    if let task = rescan { await task.value }
    try Task.checkCancellation()
    guard owed else { return nil }
    return answer(query.text)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let item = items[pick.key], let url = OBModel.url(item, vaults: vaults) else { return [] }
    if case .open(_, _, let key) = item {
      order.touch(key)
      // The pick moved the remembered order, so the resting rows are built again.
      resting = nil
    }
    send(url)
    return [.hide]
  }

  /// Hands the URL to Obsidian, launching it first when it is not running, since the URL alone can
  /// leave it open with no vault, the workaround the Lua fire keeps.
  func send(_ url: String) {
    let system = system, wait = launchWait
    if system.running() {
      system.open(url)
      return
    }
    system.launch()
    Task {
      try? await Task.sleep(for: wait)
      system.open(url)
    }
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func close() async {}

  // For the checks.
  public func scanned() -> Int? { notes?.count }
  public func rescanning() -> Bool { rescan != nil }
}
