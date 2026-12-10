// The launcher, its catalog built in the app, step 6.1 of docs/PLAN-STANDALONE.md, and since step
// 9.2e7 answered by the app alone: the catalog its own, the rows made from what was typed its own,
// the calculator, convert, window size, the alias directory and the catalog scopes, every pick run
// by the app and remembered in its own memory. The lists a row or a typed word leads to are the
// app's own sources, handed in by name.

import AppKit
import Foundation
import OlmBridge
import CoreGraphics
import OlmKit

/// What the launcher needs to answer a typed size itself, step 6.10c, handed in by the app, which
/// holds the window manager.
public struct SizeHooks: Sendable {
  /// Whether the app runs the window manager now, the windowsInApp switch on and Accessibility given.
  public var here: @Sendable () -> Bool
  /// The visible frame's size of the focused window's screen, and the app in front's name when it
  /// has a focused window.
  public var read: @Sendable () async -> (screen: (w: Double, h: Double)?, app: String?)
  /// Sizes the focused window to exactly this and centres it.
  public var resize: @Sendable (Double, Double) async -> Void
  public init(here: @escaping @Sendable () -> Bool,
              read: @escaping @Sendable () async -> (screen: (w: Double, h: Double)?, app: String?),
              resize: @escaping @Sendable (Double, Double) async -> Void) {
    self.here = here
    self.read = read
    self.resize = resize
  }
}

/// What the launcher needs to run a chosen catalog row itself, step 9.2b3b, handed in by the app,
/// which holds the runners.
public struct Runs: Sendable {
  /// What the app may do now, its lists left for the launcher to fill in.
  public var here: @Sendable () -> (serves: Set<String>, window: @Sendable (String) -> Bool, apps: Bool)
  /// Does a planned run, once the launcher has hidden.
  public var run: @Sendable (CatalogRun.Plan) async -> Void
  /// A chosen row the app has no way to run, its key and why, said to the person.
  public var unrun: @Sendable (_ key: String, _ why: String) -> Void
  /// The person's aliases by scope, keymap.toml's aliases section, which the directory and the words
  /// entering a scope read, step 9.2c3.
  public var aliases: @Sendable () -> [String: [String]] = { [:] }
  public init(here: @escaping @Sendable () -> (serves: Set<String>, window: @Sendable (String) -> Bool, apps: Bool),
              run: @escaping @Sendable (CatalogRun.Plan) async -> Void,
              unrun: @escaping @Sendable (String, String) -> Void,
              aliases: @escaping @Sendable () -> [String: [String]] = { [:] }) {
    self.here = here
    self.run = run
    self.unrun = unrun
    self.aliases = aliases
  }
}

public actor NativeLauncher: ListSource {
  public nonisolated let manifest: Manifest
  public nonisolated var runsEveryVerb: Bool { false }

  /// Milliseconds a typed answer is waited for before the catalog is shown without it.
  public static let typedBudget = 50

  /// The app's own lists by name, the ones a row or a typed word leads to.
  private let natives: [String: any ListSource]
  private let say: @Sendable (String) -> Void

  private var share: CatalogShare?
  private var shareChecked = Date.distantPast
  private var installed: [(bundleID: String, name: String)] = []
  private var scanned = Date.distantPast
  private var built: Catalog.Built?
  // Each owner's icons, the app's own table, step 9.2b3c.
  private var ownerIcons: [String: [String: Icon]] = [:]
  private var unknownGates: Set<String> = []
  /// Whether the last answer was a claim, set when the app answered the typed rows itself.
  private var localClaimed: Bool?
  /// Convert, run by the app where qalc is installed, step 6.10b.
  private let convert = Convert(tool: Convert.find())
  /// The query whose conversion the next rowsLanded runs.
  private var converts: String?
  /// Window size, answered by the app while it runs the window manager, step 6.10c.
  private let sizes: SizeHooks?
  /// The rows of the plugins the app runs, and the list each opens, docs/DESIGN-APP-PLUGINS.md.
  private let externals: @Sendable () -> [Row]
  private let external: @Sendable (String) async -> (any ListSource)?
  static let externalPrefix = "plugin:"
  static let nativePrefix = "native:"
  /// The live details of the rows whose subtitle the app reads itself, by the tool's name lowercased, each
  /// asked once an open, Text Case's selection, step 6.9c, and what they said at the last open.
  private let details: [String: @Sendable () async -> String?]
  private var said: [String: String] = [:]
  /// The launcher's own recency and query memory, step 9.2b3a, ~/.olm/state/launcher-memory.json.
  private let memoryURL: URL?
  private var mine: LauncherMemory?
  /// Running a chosen catalog row in the app, step 9.2b3b.
  private let runs: Runs?
  /// The catalog the app builds itself, step 9.2d4.
  private let own: @Sendable () async -> CatalogShare?
  /// A run waiting for the launcher to hide, done in close.
  private var waitingRun: CatalogRun.Plan?

  /// Seconds a scan of the applications is kept before an open scans again.
  static let scanAge: TimeInterval = 30

  public init(natives: [String: any ListSource],
              say: @escaping @Sendable (String) -> Void = { NSLog("Olm launcher: %@", $0) },
              externals: @escaping @Sendable () -> [Row] = { [] },
              external: @escaping @Sendable (String) async -> (any ListSource)? = { _ in nil },
              sizes: SizeHooks? = nil,
              details: [String: @Sendable () async -> String?] = [:],
              memory: URL? = nil,
              runs: Runs? = nil,
              own: @escaping @Sendable () async -> CatalogShare?) {
    self.own = own
    self.runs = runs
    memoryURL = memory
    self.sizes = sizes
    self.details = details
    self.externals = externals
    self.external = external
    self.natives = natives
    self.manifest = Manifest(name: "launcher", title: "Launcher")
    self.say = say
  }

  // MARK: The catalog

  private func refresh(force: Bool = false) async {
    let now = Date()
    if force || now.timeIntervalSince(shareChecked) > 1 {
      shareChecked = now
      if let built = await own() { share = built } else if share == nil { say("the catalog could not be built") }
    }
    if force || now.timeIntervalSince(scanned) > Self.scanAge {
      scanned = now
      installed = AppScan.installed()
    }
    guard let share else {
      built = nil
      return
    }
    // The calculator's icon too, which a row the app makes itself wears.
    let owners = Set(share.entries.compactMap { $0.icon["owner"].string } + (share.gate?.sources.sorted() ?? []))
    let missing = owners.subtracting(ownerIcons.keys)
    for owner in missing {
      if CatalogIcons.declared[owner] == nil { say("no icons in the app's table for \(owner)") }
      ownerIcons[owner] = CatalogIcons.declared[owner] != nil ? CatalogIcons.table(owner) : [:]
    }
    let icons = ownerIcons
    let apps = AppScan.listed(installed: installed, running: AppScan.running())
    for name in Set(share.entries.compactMap(\.when)) where gate(name) == nil && unknownGates.insert(name).inserted {
      say("a gate the app does not answer yet, \(name), so its rows are hidden as the Lua catalog hides them")
    }
    // The app's own timeline, step 9.2b3b.
    var ordered = share
    if let mine { ordered.recency = mine.recency.keys }
    built = Catalog.build(ordered, apps: apps, gate: { [self] in gate($0) }, icon: { spec in
      if let id = spec["app"].string { return .app(id) }
      if let name = spec["sf"].string { return .symbol(name) }
      if let glyph = spec["emoji"].string { return .emoji(glyph) }
      if let owner = spec["owner"].string, let key = spec["key"].string { return icons[owner]?[key] }
      return nil
    }, detail: { [said] in said[$0.lowercased()] })
  }

  // The gates the app answers itself, by the Lua predicate's name, nil for one it does not know.
  private nonisolated func gate(_ name: String) -> Bool? {
    switch name {
    case "multipleDisplays":
      var count: UInt32 = 0
      CGGetActiveDisplayList(0, nil, &count)
      return count > 1
    // host/bridge's own rows. This launcher is the app's, so the app is running and ready, and
    // Quit Olm App and Olm Settings show, which hiding them as unknown gates had lost, found by
    // Milos on 2026-12-01. inOlmApp is the gate those two wear since 2026-12-02, false in
    // Hammerspoon, so they show here alone. App Launcher opens this same launcher, so it stays out.
    case "olmAppRunning", "olmAppReady", "inOlmApp": return true
    case "olmAppLauncher": return false
    default: return nil
    }
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    // Read once an open, as the Lua plugins cache theirs behind the open id, since the rows are
    // asked on every keystroke.
    var now: [String: String] = [:]
    for (name, read) in details { if let d = await read() { now[name] = d } }
    said = now
    _ = ownMemory()
    await refresh(force: true)
    return Level(placeholder: "", ranking: .app)
  }

  public func prepare() async -> RowsAnswer? {
    await refresh(force: true)
    return built.map { RowsAnswer(rows: $0.rows + externals()) }
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    await refresh()
    guard let built else { return RowsAnswer(rows: externals()) }
    let memory = currentMemory()
    let catalog = Catalog.withBonus(built, memory: memory, query: query.text) + externals()
    localClaimed = nil
    converts = nil
    if query.text.isEmpty { return RowsAnswer(rows: catalog) }
    // A typed word for a list the app shows itself hands the list over with no round trip, as the
    // Lua claim's hand over does, step 6.10d.
    if let (word, prefix, rest) = TypedGate.word(query.text), let name = share?.gate?.handOvers[word],
      let token = nativeToken(name) {
      localClaimed = true
      return RowsAnswer(rows: [], handOver: HandOver(token: token, prefix: prefix, query: rest))
    }
    // The alias directory's word, answered by the app while it runs the picks, step 9.2c3: every
    // other scope's title and words ranked against what follows the word, as the Lua scope's rows.
    if let runs, let (word, _, rest) = TypedGate.word(query.text) {
      let live = AliasDirectory.live(aliases: runs.aliases())
      if AliasDirectory.scope(of: word, in: live) == AliasDirectory.name {
        localClaimed = true
        let rows = AliasDirectory.entries(live).map {
          Row(key: AliasDirectory.prefix + $0.item, title: $0.title, subtitle: $0.subtitle,
            icon: $0.icon.flatMap { [owner = $0.iconOwner] key in CatalogIcons.icon(owner, key) })
        }
        return RowsAnswer(rows: rows, rankText: rest,
          emptyStatus: AliasDirectory.title + " has nothing matching " + rest)
      }
    }
    // A word that narrows the catalog to one kind, the launcher's catalogScopes, answered here with
    // the rows this open built, step 9.2e1, as the Lua scope reads rowsOfKind: Applications on a or app,
    // Window Actions on w or window.
    if let (scope, kind, rest) = catalogScope(query.text) {
      localClaimed = true
      let rows = built.rows.filter { built.items[$0.key]?["kind"].string == kind }
      return RowsAnswer(rows: rows, rankText: rest, emptyStatus: scope.title + " has nothing matching " + rest)
    }
    // The rows made from what was typed, the calculator's, window size's and convert's.
    localClaimed = false
    let (typed, converting) = await typedHere(query.text)
    if converting { converts = query.text }
    return RowsAnswer(rows: typed + catalog, pending: converting)
  }

  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    guard converts == query.text else { return nil }
    converts = nil
    return try await converted(query)
  }

  // MARK: The typed rows the app answers itself

  static let calcPrefix = "calc:"
  static let sizePrefix = "size:"

  /// The catalog scopes, by scope name the kind of row each narrows to, host/launcher's manifest.
  static let catalogKinds = ["apps": "app", "windowActions": "window", "settingsPanes": "settingsPane"]

  /// The catalog scope a typed word names, with the kind and what follows the word, while the app
  /// runs the picks, nil for any other query.
  private func catalogScope(_ text: String) -> (CatalogScopes.Scope, String, String)? {
    guard let runs, let (word, _, rest) = TypedGate.word(text) else { return nil }
    let live = AliasDirectory.live(aliases: runs.aliases())
    guard let name = AliasDirectory.scope(of: word, in: live), let kind = Self.catalogKinds[name],
      let scope = live.first(where: { $0.scope.name == name })?.scope else { return nil }
    return (scope, kind, rest)
  }

  /// The calculator's row, window size's and convert's, each where Hammerspoon wired it, as the Lua rows read, and
  /// whether a conversion is still running, its row then the Lua placeholder.
  private func typedHere(_ query: String) async -> ([Row], Bool) {
    let sources = share?.gate?.sources ?? []
    if sources.contains("arithmetic"), let value = Arithmetic.answer(query) {
      return ([Row(key: Self.calcPrefix + value, title: value, subtitle: "Copy the result",
        icon: ownerIcons["arithmetic"]?["arithmetic"], fromQuery: true)], false)
    }
    if sources.contains("windowsize"), let sizes, sizes.here(), WindowSize.parse(query) != nil {
      let (screen, app) = await sizes.read()
      guard let screen, let size = WindowSize.answer(query, screen: screen,
        smallest: share?.gate?.smallestEdge ?? 200, app: app) else { return ([], false) }
      return ([Row(key: Self.sizePrefix + "\(size.width)x\(size.height)", title: size.title, subtitle: size.subtitle,
        icon: ownerIcons["windowsize"]?["windowsize"], fromQuery: true)], false)
    }
    guard sources.contains("convert"), convert.tool != nil, Convert.parts(query) != nil else { return ([], false) }
    let icon = ownerIcons["convert"]?["convert"]
    switch await convert.cached(query) {
    case .value(let value)?:
      return ([Row(key: Self.calcPrefix + value, title: value, subtitle: "Copy the result", icon: icon, fromQuery: true)], false)
    case .miss?:
      return ([], false)
    case nil:
      return ([Row(key: "convert:pending", title: "Converting", icon: icon, fromQuery: true, inert: true)], true)
    }
  }

  /// The conversion's answer once typing has paused. The Lua plugin waits a quarter second, since
  /// each run there is a process the list waits on. Here a run is off the list's path and a newer
  /// keystroke cancels this wait, so a short pause only keeps a burst of keys from starting one run
  /// each.
  private func converted(_ query: Query) async throws -> RowsAnswer? {
    try await Task.sleep(for: .milliseconds(80))
    _ = await convert.convert(query.text)
    try Task.checkCancellation()
    return try await rows(query)
  }

  /// Every remembered row's key, in order.
  public func remembered(_ rows: [Row]) async -> [String] {
    let mine = built?.remembered ?? []
    return rows.map(\.key).filter { mine.contains($0) }
  }

  /// Whether the last answer was a claim, the typed rows being the whole list.
  public var claimed: Bool {
    get async { localClaimed ?? false }
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    if pick.key.hasPrefix(Self.externalPrefix) { return [.push(pick.key)] }
    if pick.key.hasPrefix(Self.calcPrefix) {
      // As the Lua calc row's run, the result on the pasteboard once the list is gone.
      let value = String(pick.key.dropFirst(Self.calcPrefix.count))
      await MainActor.run {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
      }
      return [.hide]
    }
    if pick.key.hasPrefix(Self.sizePrefix), let sizes {
      // As the Lua row's launcherRun, the window manager's exact size on the window in front.
      let parts = pick.key.dropFirst(Self.sizePrefix.count).split(separator: "x")
      if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]) { await sizes.resize(w, h) }
      return [.hide]
    }
    if pick.key.hasPrefix(AliasDirectory.prefix) {
      // A row of the app's own alias directory, which writes its scope's word into the field.
      let scope = String(pick.key.dropFirst(AliasDirectory.prefix.count))
      guard let text = AliasDirectory.queryFor(scope, in: AliasDirectory.live(aliases: runs?.aliases() ?? [:])) else { return [] }
      return [.setQuery(text)]
    }
    guard let item = built?.items[pick.key] else { return [] }
    let plan = planFor(item)
    // The app runs it, step 9.2b3b. A row it has no way to run is said, never silently dropped.
    var here: [Effect]?
    if let plan {
      if case .list(let name) = plan, let token = nativeToken(name) {
        here = [.push(token)]
      } else if case .query(let text) = plan {
        here = [.setQuery(text)]
      } else if plan.afterHide {
        waitingRun = plan
        here = [.hide]
      }
    }
    if let here {
      // A row taken inside a catalog scope is a scope row in Lua, which no memory keeps.
      if catalogScope(pick.query) == nil { await remember(pick.key, query: pick.query, effects: here) }
      return here
    }
    let why: String
    if case .hammerspoon(let reason)? = plan { why = reason } else { why = "no way to run it" }
    runs?.unrun(pick.key, why)
    return [.hide]
  }

  /// The token the stage pushes for one of the app's own lists, nil for a name it holds none for.
  private func nativeToken(_ name: String) -> String? {
    natives[name] != nil ? Self.nativePrefix + name : nil
  }

  /// The plan for a row, nil where the app runs nothing itself, the shadow's launcher.
  private func planFor(_ item: JSON) -> CatalogRun.Plan? {
    guard let runs else { return nil }
    let now = runs.here()
    let lists = Set(natives.keys)
    var here = CatalogRun.Here(serves: now.serves, lists: { lists.contains($0) }, window: now.window, apps: now.apps)
    let live = AliasDirectory.live(aliases: runs.aliases())
    here.queryFor = { AliasDirectory.queryFor($0, in: live) }
    return CatalogRun.plan(item, here: here)
  }

  // MARK: The app's own memory, step 9.2b3a

  private var memoryCache: [String: [String]]?

  /// The query memory the catalog's bonus reads, the app's own while it runs the picks.
  private func currentMemory() -> [String: [String]] {
    guard let mine else { return [:] }
    // Kept until the next pick, since the rows are asked on every keystroke.
    if let memoryCache { return memoryCache }
    let made = mine.assoc.memory(usageFree: built?.usageFree ?? [])
    memoryCache = made
    return made
  }

  /// The memory, loaded once, empty on a machine that has none yet, nil with no file to keep it in.
  private func ownMemory() -> LauncherMemory? {
    guard let memoryURL else { return nil }
    if let mine { return mine }
    let loaded = LauncherMemory.load(memoryURL) ?? LauncherMemory()
    mine = loaded
    return loaded
  }

  /// A pick recorded as host/launcher records it, by what choosing it did: a row that ran or showed
  /// a list promoted and noted under the query, _promote and _noteAssociation, one that seeded a word
  /// or acted in place promoted alone, and one nothing served neither.
  private func remember(_ key: String, query: String, effects: [Effect]) async {
    guard memoryURL != nil, built?.remembered.contains(key) == true, var memory = ownMemory() else { return }
    let notes = effects.contains { if case .hide = $0 { return true }; if case .push = $0 { return true }; return false }
    let promotes = notes || effects.contains {
      if case .setQuery = $0 { return true }; if case .rows = $0 { return true }; return false
    }
    guard promotes else { return }
    memory.recency.promote(key, selfKey: share?.selfBundle.map { "app:" + $0 })
    if notes { memory.assoc.note(query, key) }
    mine = memory
    memoryCache = nil
    if let memoryURL {
      do { try memory.save(memoryURL) } catch { say("the launcher's memory could not be written, \(error)") }
    }
  }
  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func pushed(_ token: String) async -> (any ListSource)? {
    if token.hasPrefix(Self.externalPrefix) { return await external(String(token.dropFirst(Self.externalPrefix.count))) }
    guard token.hasPrefix(Self.nativePrefix) else { return nil }
    let name = String(token.dropFirst(Self.nativePrefix.count))
    guard let source = natives[name] else {
      say("\(name) is a list the app holds no source for")
      return nil
    }
    return source
  }

  public func close() async {
    // A run chosen in the app goes once the list is gone, so focus is back where it was.
    if let plan = waitingRun, let runs {
      waitingRun = nil
      await runs.run(plan)
    }
  }
}
