// Workspaces, a core list built into Olm.app, step 6.4b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-WORKSPACES.md, the port of plugins/workspaces/chooser.lua. Every row and its words
// are WSModel's, held to the fixtures the Lua model records, so this file only joins the rows, the
// layouts file and the windows.
//
// - The list: New snapshot pinned first, then each layout, one that cannot apply on the displays
//   attached now dimmed, its actions pane still open. A typed name no layout matches saves under it.
// - Its levels, each a list pushed over it: New snapshot and Rename, whose field is the name, Apps,
//   and one app's Include or Remove. A level that saves or changes pops back.
// - Its actions: Update Snapshot, Apps, Rename, and Delete behind a confirm, Cancel first.
// - Apply hides the list, places the windows on a queue of their own, says one console line per
//   app and hands the report of the apps not placed in full to report, Hammerspoon's toast until
//   stage 8.
//
// The layouts file is ~/.olm/data/workspaces/layouts.json, the Lua plugin's, read fresh on every
// open and written whole on each change, WSStore.

import Foundation
import OlmKit

public actor Workspaces: ListSource {
  public static let id = "workspaces"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: "workspaces", key: "layouts", title: "Window layouts",
    holds: "The window layouts saved, each app's windows and where they stood", place: .folder("~/.olm/data/workspaces"), shared: true)]
  public nonisolated let manifest = Manifest(name: Workspaces.id, title: "Workspaces", actions: [
    Action(id: "updateLayout", title: "Update Snapshot"),
    Action(id: "editApps", title: "Apps"),
    Action(id: "renameLayout", title: "Rename"),
    Action(id: "deleteLayout", title: "Delete"),
  ])

  /// The Lua manifest's icons, by the key a row names, their sf entries.
  static let symbols = ["available": "rectangle.3.group", "unavailable": "rectangle.dashed", "new": "camera",
    "apply": "macwindow", "apps": "shippingbox", "app": "macwindow", "update": "arrow.triangle.2.circlepath",
    "rename": "pencil", "delete": "trash", "remove": "nosign", "include": "checkmark.circle",
    "save": "square.and.arrow.down", "no": "arrow.uturn.backward", "back": "chevron.left", "hint": "keyboard",
    "warn": "exclamationmark.triangle", "workspaces": "rectangle.3.group"]

  let store: WSStore
  let report: @Sendable (WSReport) async -> Void
  let log: @Sendable (String) -> Void
  private var available: [String: Bool] = [:]

  public init(store: WSStore = WSStore(), report: @escaping @Sendable (WSReport) async -> Void = { _ in },
              log: @escaping @Sendable (String) -> Void = { NSLog("%@", $0) }) {
    self.store = store
    self.report = report
    self.log = log
  }

  // MARK: Rows

  /// A model row as the stage draws it, keyed by what choosing it does.
  static func row(_ r: WSRow, at index: Int, dimmed: Bool = false) -> Row {
    let key: String
    switch r.item {
    case .back: key = "back"
    case .noop: key = "noop:\(index)"
    case .new: key = "new"
    case .layout(let id): key = "layout:" + id
    case .create(let name): key = "create:" + name
    case .app(let bundle, _, _): key = "app:" + (bundle ?? "#\(index)")
    case .include: key = "include"
    case .exclude: key = "exclude"
    case .saveRename(let name): key = "rename:" + name
    case .apply(let id): key = "apply:" + id
    }
    let icon: Icon = r.icon.flatMap { symbols[$0] }.map { Icon.symbol($0) }
      ?? (r.bundle.map { Icon.app($0) } ?? .symbol(symbols["app"]!))
    return Row(key: key, title: r.title, subtitle: r.subtitle, icon: icon, pinned: r.pinned, inert: !r.enabled,
      fallback: r.fallback, dimmed: dimmed)
  }

  static func rows(_ rows: [WSRow], dimmed: (WSRow) -> Bool = { _ in false }) -> [Row] {
    rows.enumerated().map { row($0.element, at: $0.offset, dimmed: dimmed($0.element)) }
  }

  /// The file and the displays attached now, the roles counted.
  func read() async -> (file: WSValue?, attached: WSAttached) {
    let attached = WSModel.roles((await WSWindows.attached()).map(\.screen))
    switch store.read() {
    case .success(let file): return (file, attached)
    case .failure(let f):
      log("Olm workspaces: \(f.description)")
      return (nil, attached)
    }
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    Level(placeholder: "Search layouts")
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let (file, attached) = await read()
    let here = WSModel.topologyLabel(builtIn: attached.builtIn, externals: attached.externals)
    let summaries = file.map { WSModel.summaries($0, builtIn: attached.builtIn, externals: attached.externals) } ?? []
    available = Dictionary(summaries.map { ($0.id, $0.available) }, uniquingKeysWith: { a, _ in a })
    let model = WSModel.topRows(persists: file != nil, here: here, summaries, query: query.text,
      exists: { name in file.map { WSModel.nameExists($0, name) } ?? false })
    let unavailable = Set(summaries.filter { !$0.available }.map(\.id))
    return RowsAnswer(rows: Self.rows(model, dimmed: { r in
      if case .layout(let id) = r.item { return unavailable.contains(id) }
      return false
    }))
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    if pick.key == "new" { return [.push("new")] }
    if pick.key.hasPrefix("create:") {
      let name = String(pick.key.dropFirst("create:".count))
      if let why = await create(name) { log("Olm workspaces: snapshot failed, \(why)") }
      return [.setQuery("")]
    }
    if pick.key.hasPrefix("layout:") || pick.key.hasPrefix("apply:") {
      let id = String(pick.key.drop(while: { $0 != ":" }).dropFirst())
      guard available[id] != false else { return [] }
      // Placed after the list has hidden, so the windows are read without Olm's own panel in front.
      Task.detached { [self] in
        try? await Task.sleep(nanoseconds: 150_000_000)
        await self.apply(id)
      }
      return [.hide]
    }
    return []
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    await run(action, on: pick, choice: nil)
  }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard pick.key.hasPrefix("layout:") else { return [] }
    let id = String(pick.key.dropFirst("layout:".count))
    switch action {
    case "updateLayout":
      let snapshot = await WSWindows.snapshot()
      if case .failure(let f) = store.change({ WSModel.update(&$0, id: id, snapshot: snapshot, taken: Self.now()) }) {
        log("Olm workspaces: update failed, \(f.description)")
      }
      return [.rows(hold: true)]
    case "editApps": return [.push("apps:" + id)]
    case "renameLayout": return [.push("rename:" + id)]
    case "deleteLayout":
      guard choice == "delete" else { return [] }
      if case .failure(let f) = store.remove(id: id) { log("Olm workspaces: delete failed, \(f.description)") }
      return [.rows(hold: false)]
    default: return []
    }
  }

  public func applies(_ gate: String, on pick: Pick) async -> Bool {
    gate == "isLayout" ? pick.key.hasPrefix("layout:") : true
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == "deleteLayout" else { return [] }
    return [Choice(ref: "cancel", title: "Cancel", icon: .symbol("xmark"), cancel: true),
      Choice(ref: "delete", title: "Delete this layout", icon: .symbol(Self.symbols["delete"]!))]
  }

  public func pushed(_ token: String) async -> (any ListSource)? {
    if token == "new" { return WSNameLevel(owner: self, renaming: nil) }
    if token.hasPrefix("apps:") { return WSAppsLevel(owner: self, id: String(token.dropFirst("apps:".count))) }
    if token.hasPrefix("rename:") { return WSNameLevel(owner: self, renaming: String(token.dropFirst("rename:".count))) }
    return nil
  }

  public func close() async {}

  // MARK: What the levels ask

  /// Local YYYY-MM-DD HH:MM, the Lua store's taken.
  static func now() -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.string(from: Date())
  }

  func file() -> WSValue? {
    if case .success(let file) = store.read() { return file }
    return nil
  }

  /// A snapshot saved under a new name, nil when saved, else why not.
  func create(_ name: String) async -> String? {
    let snapshot = await WSWindows.snapshot()
    let id = UUID().uuidString
    if case .failure(let f) = store.change({ WSModel.add(&$0, name: name, snapshot: snapshot, id: id, taken: Self.now()) }) {
      return f.description
    }
    return nil
  }

  func rename(_ id: String, to name: String) -> String? {
    if case .failure(let f) = store.rename(id: id, to: name) { return f.description }
    return nil
  }

  func setExcluded(_ id: String, bundle: String, excluded: Bool) -> String? {
    if case .failure(let f) = store.change({ WSModel.setExcluded(&$0, id: id, bundle: bundle, excluded: excluded) }) {
      return f.description
    }
    return nil
  }

  /// Puts a layout's windows back, one console line per app, and the report of the apps not placed
  /// in full to report.
  func apply(_ id: String) async {
    guard let file = file(), let layout = WSModel.get(file, id) else {
      log("Olm workspaces: apply failed, layout not found")
      return
    }
    let attached = WSModel.roles((await WSWindows.attached()).map(\.screen))
    let (ok, reason) = WSModel.availability(layout, builtIn: attached.builtIn, externals: attached.externals)
    let name = layout["name"].string ?? ""
    guard ok else {
      log("Olm workspaces: apply '\(name)' failed, it \(reason ?? "cannot apply here")")
      return
    }
    let applied = await WSWindows.apply(layout)
    for a in applied {
      log("Olm workspaces: apply '\(name)', \(a.name), \(WSModel.statusDetail(status: a.status, placed: a.placed, recorded: a.recorded))")
    }
    if let shown = WSModel.report(name: name, applied) { await report(shown) }
  }
}

/// New snapshot and Rename, a level whose field is the name: no row until one is typed, then the
/// one that saves it or says why not. Saving pops back.
actor WSNameLevel: ListSource {
  nonisolated let manifest = Manifest(name: Workspaces.id, title: "Workspaces")
  let owner: Workspaces
  /// The layout renamed, nil for a new snapshot.
  let renaming: String?

  init(owner: Workspaces, renaming: String?) {
    self.owner = owner
    self.renaming = renaming
  }

  private func current() async -> String? {
    guard let renaming, let file = await owner.file() else { return nil }
    return WSModel.get(file, renaming)?["name"].string
  }

  func open(query: String) async -> Level {
    // A field that is a name rather than a search. search-exempt, the typed text is a name.
    if renaming != nil { return Level(placeholder: WSModel.renamePlaceholder(await current()), ranking: .source, fit: true) }
    return Level(placeholder: "Name for this snapshot", ranking: .source, fit: true)
  }

  func rows(_ query: Query) async throws -> RowsAnswer {
    let file = await owner.file()
    let exists: (String) -> Bool = { name in file.map { WSModel.nameExists($0, name) } ?? false }
    if renaming != nil {
      return RowsAnswer(rows: Workspaces.rows(WSModel.renameRows(current: await current() ?? "", query: query.text, exists: exists)))
    }
    return RowsAnswer(rows: Workspaces.rows(WSModel.newRows(query: query.text, exists: exists)))
  }

  func choose(_ pick: Pick) async -> [Effect] {
    if pick.key.hasPrefix("create:") {
      if let why = await owner.create(String(pick.key.dropFirst("create:".count))) {
        NSLog("Olm workspaces: snapshot failed, %@", why)
      }
      return [.pop]
    }
    if pick.key.hasPrefix("rename:"), let renaming {
      if let why = await owner.rename(renaming, to: String(pick.key.dropFirst("rename:".count))) {
        NSLog("Olm workspaces: rename failed, %@", why)
        return []
      }
      return [.pop]
    }
    return []
  }

  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}

/// Apps, Back first and each app of a layout, an excluded one last, choosing one opening its own
/// level.
actor WSAppsLevel: ListSource {
  nonisolated let manifest = Manifest(name: Workspaces.id, title: "Workspaces")
  let owner: Workspaces
  let id: String
  private var apps: [String: WSAppSummary] = [:]

  init(owner: Workspaces, id: String) {
    self.owner = owner
    self.id = id
  }

  func open(query: String) async -> Level { Level(placeholder: "Search apps in this layout") }

  func rows(_ query: Query) async throws -> RowsAnswer {
    let summaries = WSModel.apps(await owner.file().flatMap { WSModel.get($0, id) })
    let rows = Workspaces.rows(WSModel.appsRows(summaries))
    apps = [:]
    for (i, a) in summaries.enumerated() { apps["app:" + (a.bundle ?? "#\(i + 1)")] = a }
    return RowsAnswer(rows: rows)
  }

  func choose(_ pick: Pick) async -> [Effect] {
    if pick.key == "back" { return [.pop] }
    guard let a = apps[pick.key], let bundle = a.bundle else { return [] }
    return [.push(bundle)]
  }

  func pushed(_ token: String) async -> (any ListSource)? {
    guard let a = apps["app:" + token] else { return nil }
    return WSAppLevel(owner: owner, id: id, bundle: token, name: a.name ?? token, excluded: a.excluded)
  }

  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}

/// One app of a layout, Back and Remove it or Include it again, which returns to Apps.
actor WSAppLevel: ListSource {
  nonisolated let manifest = Manifest(name: Workspaces.id, title: "Workspaces")
  let owner: Workspaces
  let id: String
  let bundle: String
  let name: String
  let excluded: Bool

  init(owner: Workspaces, id: String, bundle: String, name: String, excluded: Bool) {
    self.owner = owner
    self.id = id
    self.bundle = bundle
    self.name = name
    self.excluded = excluded
  }

  // search-exempt, two rows that are a choice rather than a search.
  func open(query: String) async -> Level { Level(placeholder: "", ranking: .source, fit: true) }

  func rows(_ query: Query) async throws -> RowsAnswer {
    RowsAnswer(rows: Workspaces.rows(WSModel.appRows(name: name, excluded: excluded)))
  }

  func choose(_ pick: Pick) async -> [Effect] {
    switch pick.key {
    case "back": return [.pop]
    case "include", "exclude":
      if let why = await owner.setExcluded(id, bundle: bundle, excluded: pick.key == "exclude") {
        NSLog("Olm workspaces: %@ failed, %@", pick.key, why)
        return []
      }
      return [.pop]
    default: return []
    }
  }

  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}
