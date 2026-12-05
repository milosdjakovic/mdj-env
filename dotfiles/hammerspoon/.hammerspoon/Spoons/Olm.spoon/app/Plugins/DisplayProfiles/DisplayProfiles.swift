// Display Profiles, a core list built into Olm.app, step 7.1c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-DISPLAY-PROFILES.md, the port of plugins/displayprofiles/chooser.lua and the api its
// init.lua builds. Every row and its words are DPModel's, held to the fixtures the Lua model records,
// so this file only joins the rows, the store and the engine.
//
// - The list: every profile, curated first, the one matching the displays attached now In use, and a
//   pinned Capture row leading when none matches. Return on the matching profile applies it again, on
//   any other it runs nothing and says why, so no command names monitors that are not attached.
// - Its levels, each pushed over it: Capture and Rename, whose field is the name, and Displays, one
//   inert row per monitor. A level that saves pops back.
// - Its actions: Displays on any profile, Rename and Delete on a captured one, Delete behind a confirm.
//
// The captured profiles are DPStore's, read fresh on every ask, and the curated ones are read from
// this machine's displays.toml on every ask, so an edit there is listed on the next open.

import Foundation
import OlmKit

public actor DisplayProfiles: ListSource {
  /// Lowercase, the name host/bridge's native push gives the app's list of a tool.
  public static let id = "displayprofiles"
  public nonisolated let manifest = Manifest(name: DisplayProfiles.id, title: "Display Profiles", actions: [
    Action(id: "showDisplays", title: "Displays"),
    Action(id: "renameProfile", title: "Rename"),
    Action(id: "deleteProfile", title: "Delete"),
  ])

  /// The Lua manifest's icons, by the key a row names, their sf entries.
  static let symbols = ["apply": "checkmark.circle", "profile": "rectangle.on.rectangle", "displays": "rectangle",
    "reapply": "arrow.triangle.2.circlepath", "rename": "pencil", "delete": "trash", "capture": "plus",
    "save": "square.and.arrow.down", "no": "arrow.uturn.backward", "back": "chevron.left", "hint": "keyboard",
    "warn": "exclamationmark.triangle"]

  let engine: DPEngine
  let store: DPStore?
  let curated: @Sendable () -> [DPProfile]
  let log: @Sendable (String) -> Void

  /// store is nil where this Mac has no LocalHostName, the Lua's degradation: only the curated
  /// profiles, and no Capture, Rename or Delete.
  public init(engine: DPEngine, store: DPStore?, curated: @escaping @Sendable () -> [DPProfile],
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm display profiles: %@", $0) }) {
    self.engine = engine
    self.store = store
    self.curated = curated
    self.log = log
  }

  /// The curated profiles and then the captured ones, init.lua's merge.
  public nonisolated static func merged(curated: [DPProfile], store: DPStore?) -> [DPProfile] {
    curated.map { DPProfile(name: $0.name, command: $0.command) } + (store?.list() ?? [])
  }

  func list() -> [DPProfile] { Self.merged(curated: curated(), store: store) }

  func profile(_ name: String) -> DPProfile? { list().first { DPModel.same($0.name, name) } }

  // MARK: Rows

  /// A model row as the stage draws it, keyed by what choosing it does. Each searches its title alone.
  static func row(_ r: DPRow, at index: Int) -> Row {
    let key: String
    switch r.item {
    case .back: key = "back"
    case .capture: key = "capture"
    case .profile(let name): key = "profile:" + name
    case .noop: key = "noop:\(index)"
    case .saveRename(_, let newName): key = "rename:" + newName
    case .captureAs(let name): key = "capture:" + name
    }
    return Row(key: key, title: r.title, subtitle: r.subtitle, icon: .symbol(symbols[r.icon] ?? symbols["profile"]!),
      filterText: r.title, pinned: r.pinned, inert: !r.enabled)
  }

  static func rows(_ rows: [DPRow]) -> [Row] {
    rows.enumerated().map { row($0.element, at: $0.offset) }
  }

  // MARK: ListSource

  public func open(query: String) async -> Level { Level(placeholder: "Search profiles") }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let profiles = list()
    var model = DPModel.topRows(profiles, active: await engine.current())
    // Capture is offered only where there is a store to keep it, the Lua's degradation.
    if store == nil { model.removeAll { $0.item == .capture } }
    return RowsAnswer(rows: Self.rows(model))
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    if pick.key == "capture", store != nil { return [.push("capture")] }
    guard pick.key.hasPrefix("profile:") else { return [] }
    let name = String(pick.key.dropFirst("profile:".count))
    // Return is a person asking, so it applies whichever side serves the watch, the arrangement
    // already in force and so the same on screen.
    if DPModel.same(name, await engine.current()) {
      await engine.reconcile(force: true, applying: true)
    } else {
      log("'\(name)' was not applied, its displays are not the ones attached")
    }
    return [.hide]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    await run(action, on: pick, choice: nil)
  }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard pick.key.hasPrefix("profile:") else { return [] }
    let name = String(pick.key.dropFirst("profile:".count))
    switch action {
    case "showDisplays": return [.push("displays:" + name)]
    case "renameProfile": return profile(name)?.editable == true ? [.push("rename:" + name)] : []
    case "deleteProfile":
      guard choice == "delete", let store, profile(name)?.editable == true else { return [] }
      if let f = store.remove(name) { log("delete failed, \(f.description)") }
      return [.rows(hold: false)]
    default: return []
    }
  }

  public func applies(_ gate: String, on pick: Pick) async -> Bool {
    guard pick.key.hasPrefix("profile:") else { return gate != "isProfile" && gate != "isCaptured" }
    if gate == "isCaptured" { return profile(String(pick.key.dropFirst("profile:".count)))?.editable == true }
    return true
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == "deleteProfile" else { return [] }
    return [Choice(ref: "cancel", title: "Cancel", icon: .symbol("xmark"), cancel: true),
      Choice(ref: "delete", title: "Delete this profile", icon: .symbol(Self.symbols["delete"]!))]
  }

  public func pushed(_ token: String) async -> (any ListSource)? {
    if token == "capture" { return DPNameLevel(owner: self, renaming: nil) }
    if token.hasPrefix("rename:") { return DPNameLevel(owner: self, renaming: String(token.dropFirst("rename:".count))) }
    if token.hasPrefix("displays:") { return DPDisplaysLevel(owner: self, name: String(token.dropFirst("displays:".count))) }
    return nil
  }

  public func close() async {}

  // MARK: What the levels ask

  /// The arrangement attached now saved under a new name, nil when saved, else why not.
  func capture(_ name: String) async -> String? {
    guard let store else { return "no store configured" }
    if DPModel.checkName(name, names: list().map(\.name)) != nil { return "name already used" }
    guard let command = await engine.currentCommand() else { return "could not read the current arrangement" }
    return store.add(name: name, command: command)?.description
  }

  func rename(_ oldName: String, to newName: String) -> String? {
    guard let store else { return "no store configured" }
    if DPModel.checkName(newName, names: list().map(\.name), oldName: oldName) != nil { return "name already used" }
    return store.rename(oldName, to: newName)?.description
  }
}

/// Capture and Rename, a level whose field is the name: no row until one is typed, then the one that
/// saves it or says why not. Saving pops back.
actor DPNameLevel: ListSource {
  nonisolated let manifest = Manifest(name: DisplayProfiles.id, title: "Display Profiles")
  let owner: DisplayProfiles
  /// The profile renamed, nil for a capture.
  let renaming: String?

  init(owner: DisplayProfiles, renaming: String?) {
    self.owner = owner
    self.renaming = renaming
  }

  func open(query: String) async -> Level {
    // search-exempt, the typed text is a name.
    Level(placeholder: renaming.map { "New name for '\($0)'" } ?? "Name this arrangement", ranking: .source, fit: true)
  }

  func rows(_ query: Query) async throws -> RowsAnswer {
    let profiles = await owner.list()
    if let renaming {
      return RowsAnswer(rows: DisplayProfiles.rows(DPModel.renameRows(name: renaming, query: query.text, profiles: profiles)))
    }
    return RowsAnswer(rows: DisplayProfiles.rows(DPModel.captureRows(query: query.text, profiles: profiles)))
  }

  func choose(_ pick: Pick) async -> [Effect] {
    if pick.key.hasPrefix("capture:"), renaming == nil {
      if let why = await owner.capture(String(pick.key.dropFirst("capture:".count))) {
        owner.log("capture failed, \(why)")
        return []
      }
      return [.pop]
    }
    if pick.key.hasPrefix("rename:"), let renaming {
      if let why = await owner.rename(renaming, to: String(pick.key.dropFirst("rename:".count))) {
        owner.log("rename failed, \(why)")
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

/// Displays, Back and one inert row per monitor of a profile, or a row saying it is gone.
actor DPDisplaysLevel: ListSource {
  nonisolated let manifest = Manifest(name: DisplayProfiles.id, title: "Display Profiles")
  let owner: DisplayProfiles
  let name: String

  init(owner: DisplayProfiles, name: String) {
    self.owner = owner
    self.name = name
  }

  func open(query: String) async -> Level { Level(placeholder: "") }

  func rows(_ query: Query) async throws -> RowsAnswer {
    RowsAnswer(rows: DisplayProfiles.rows(DPModel.displaysRows(await owner.profile(name))))
  }

  func choose(_ pick: Pick) async -> [Effect] { pick.key == "back" ? [.pop] : [] }
  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}
