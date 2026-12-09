// The launcher with its catalog built in the app, step 6.1 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-LAUNCHER.md. Typing asks Hammerspoon only for the rows made from what was typed,
// the calculator, convert and the scopes, through a bridged launcher whose level serves those alone,
// and the catalog is the app's: the applications it finds itself and every other row from the share
// Hammerspoon writes. A typed answer is waited for 50 ms at most. Later than that the catalog is
// shown at once and the typed rows are merged when they land, so typing never waits on Hammerspoon.
//
// Choosing still runs in Hammerspoon, a typed row by its ref and a catalog row by the item the share
// carried, since bringing an app's windows forward needs Accessibility, which is the app toggler's
// step. Hammerspoon keeps the recency and the memory and hands both back, the recency in the share
// and the memory as the bridged launcher has it.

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
  /// Whether the catalogInApp switch is on, read at each pick.
  public var on: @Sendable () -> Bool
  /// What the app may do now, its lists left for the launcher to fill in.
  public var here: @Sendable () -> (serves: Set<String>, window: @Sendable (String) -> Bool, apps: Bool)
  /// Does a planned run, once the launcher has hidden.
  public var run: @Sendable (CatalogRun.Plan) async -> Void
  /// Each pick's plan beside what Hammerspoon answered, while the switch is off, and whether they agree.
  public var log: @Sendable (_ key: String, _ plan: CatalogRun.Plan, _ effects: [String], _ disagreement: String?) -> Void
  /// The person's aliases by scope, keymap.toml's aliases section, which the directory and the words
  /// entering a scope read, step 9.2c3.
  public var aliases: @Sendable () -> [String: [String]] = { [:] }
  public init(on: @escaping @Sendable () -> Bool,
              here: @escaping @Sendable () -> (serves: Set<String>, window: @Sendable (String) -> Bool, apps: Bool),
              run: @escaping @Sendable (CatalogRun.Plan) async -> Void,
              log: @escaping @Sendable (String, CatalogRun.Plan, [String], String?) -> Void,
              aliases: @escaping @Sendable () -> [String: [String]] = { [:] }) {
    self.on = on
    self.here = here
    self.run = run
    self.log = log
    self.aliases = aliases
  }
}

public actor NativeLauncher: ListSource {
  public nonisolated let manifest: Manifest
  public nonisolated var runsEveryVerb: Bool { false }

  /// Milliseconds a typed answer is waited for before the catalog is shown without it.
  public static let typedBudget = 50

  private let inner: BridgedLauncher
  /// The whole list asked of Hammerspoon, what an open takes while the launcherCatalog switch is off,
  /// nil for the shadow's, which is always the app's.
  private let fallback: BridgedLauncher?
  // Decided at each open, so a list never changes path while it is up.
  private var native = true
  private let shareURL: URL
  /// nil waits for every typed answer, the shadow's, which compares whole lists.
  private let budget: Int?
  private let say: @Sendable (String) -> Void

  private var share: CatalogShare?
  private var shareStamp: Date?
  private var shareChecked = Date.distantPast
  private var installed: [(bundleID: String, name: String)] = []
  private var scanned = Date.distantPast
  private var built: Catalog.Built?
  // Each owner's icons, the app's own table, step 9.2b3c, and for an owner it does not know the
  // bridge's answer while Hammerspoon is there, each such owner named once.
  private var ownerIcons: [String: [String: Icon]] = [:]
  private var iconsCompared = false
  private var waiting: (query: String, task: Task<(RowsAnswer, Bool)?, Never>)?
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
  /// The live details of the rows whose subtitle the app reads itself, by the tool's name lowercased, each
  /// asked once an open, Text Case's selection, step 6.9c, and what they said at the last open.
  private let details: [String: @Sendable () async -> String?]
  private var said: [String: String] = [:]
  /// The launcher's own recency and query memory, step 9.2b3a, ~/.olm/state/launcher-memory.json,
  /// nil for the shadow's. Kept beside Hammerspoon's while the app still hands picks over, and
  /// compared with it at each open, so the switch that makes it the one read loses no order.
  private let memoryURL: URL?
  private var mine: LauncherMemory?
  private let onMemoryCompared: @Sendable (_ picks: Int, _ differences: [String]) -> Void
  /// Running a chosen catalog row in the app, step 9.2b3b, nil for the shadow's.
  private let runs: Runs?
  /// The catalog the app builds itself, step 9.2d4, nil while it reads Hammerspoon's share.
  private let own: (@Sendable () async -> CatalogShare?)?
  /// A run waiting for the launcher to hide, done in close.
  private var waitingRun: CatalogRun.Plan?

  /// Seconds a scan of the applications is kept before an open scans again.
  static let scanAge: TimeInterval = 30

  public init(inner: BridgedLauncher, fallback: BridgedLauncher? = nil, run: URL,
              budget: Int? = NativeLauncher.typedBudget,
              say: @escaping @Sendable (String) -> Void = { NSLog("Olm launcher: %@", $0) },
              externals: @escaping @Sendable () -> [Row] = { [] },
              external: @escaping @Sendable (String) async -> (any ListSource)? = { _ in nil },
              sizes: SizeHooks? = nil,
              details: [String: @Sendable () async -> String?] = [:],
              memory: URL? = nil,
              memoryCompared: @escaping @Sendable (Int, [String]) -> Void = { _, _ in },
              runs: Runs? = nil,
              own: (@Sendable () async -> CatalogShare?)? = nil) {
    self.own = own
    self.runs = runs
    memoryURL = memory
    onMemoryCompared = memoryCompared
    self.sizes = sizes
    self.details = details
    self.externals = externals
    self.external = external
    self.inner = inner
    self.fallback = fallback
    self.manifest = inner.manifest
    shareURL = run.appendingPathComponent("launchercatalog.json")
    self.budget = budget
    self.say = say
  }

  // MARK: The catalog

  private func refresh(force: Bool = false) async {
    let now = Date()
    if force || now.timeIntervalSince(shareChecked) > 1 {
      shareChecked = now
      if let own, let built = await own() {
        share = built
      } else {
      let stamp = (try? FileManager.default.attributesOfItem(atPath: shareURL.path))?[.modificationDate] as? Date
      if stamp != shareStamp || share == nil {
        shareStamp = stamp
        if let data = try? Data(contentsOf: shareURL), let parsed = CatalogShare.parse(data) {
          share = parsed
        } else if share == nil {
          say("no catalog share at \(shareURL.path) yet")
        }
      }
      }
    }
    if force || now.timeIntervalSince(scanned) > Self.scanAge {
      scanned = now
      installed = AppScan.installed()
    }
    guard let share else {
      built = nil
      return
    }
    if inner.shown {
      // The calculator's icon too, which a row the app makes itself wears.
      let owners = Set(share.entries.compactMap { $0.icon["owner"].string } + (share.gate?.sources.sorted() ?? []))
      let missing = owners.subtracting(ownerIcons.keys)
      for owner in missing where CatalogIcons.declared[owner] != nil { ownerIcons[owner] = CatalogIcons.table(owner) }
      let unknown = missing.subtracting(CatalogIcons.declared.keys)
      if !unknown.isEmpty {
        say("icons the app does not carry, for \(unknown.sorted().joined(separator: ", ")), so Hammerspoon's are worn")
        let answered = await inner.icons(unknown)
        for owner in unknown { ownerIcons[owner] = answered[owner] ?? [:] }
      }
      // Once a run, off the path, Hammerspoon's answer beside the app's table, so a manifest's icon
      // changed and not written out again is said.
      if !iconsCompared {
        iconsCompared = true
        let carried = owners.intersection(CatalogIcons.declared.keys)
        Task { await self.compareIcons(carried) }
      }
    }
    let icons = ownerIcons
    let apps = AppScan.listed(installed: installed, running: AppScan.running())
    for name in Set(share.entries.compactMap(\.when)) where gate(name) == nil && unknownGates.insert(name).inserted {
      say("a gate the app does not answer yet, \(name), so its rows are hidden as the Lua catalog hides them")
    }
    // The app's own timeline while it runs the picks, step 9.2b3b, since Hammerspoon sees none of them.
    var ordered = share
    if let own = ownsPicks ? mine : nil { ordered.recency = own.recency.keys }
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
    ownsPicks = runs?.on() ?? false
    if ownsPicks { _ = await ownMemory() }
    await refresh(force: true)
    native = fallback == nil || (share?.inApp ?? false)
    // Off the open's path, at most once a minute, since it asks Hammerspoon for its whole store.
    if memoryURL != nil, Date().timeIntervalSince(compared) > 60 {
      compared = Date()
      Task { await self.compareMemory() }
    }
    if !native, let fallback { return await fallback.open(query: query) }
    return await inner.open(query: query)
  }

  public func prepare() async -> RowsAnswer? {
    await refresh(force: true)
    guard fallback == nil || (share?.inApp ?? false) else { return nil }
    return built.map { RowsAnswer(rows: $0.rows + externals()) }
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    if !native, let fallback { return try await fallback.rows(query) }
    await refresh()
    waiting?.task.cancel()
    waiting = nil
    guard let built else {
      // No share yet, a first load, so the list is Hammerspoon's whole, as before 6.1.
      return try await inner.rows(query)
    }
    let memory = await currentMemory()
    let catalog = Catalog.withBonus(built, memory: memory, query: query.text) + externals()
    localClaimed = nil
    converts = nil
    if query.text.isEmpty { return RowsAnswer(rows: catalog) }
    // A typed word for a list the app shows itself hands the list over with no round trip, as the
    // Lua claim's hand over does, step 6.10d.
    if let (word, prefix, rest) = TypedGate.word(query.text), let name = share?.gate?.handOvers[word],
      let token = await inner.nativeToken(name) {
      localClaimed = true
      return RowsAnswer(rows: [], handOver: HandOver(token: token, prefix: prefix, query: rest))
    }
    // The alias directory's word, answered by the app while it runs the picks, step 9.2c3: every
    // other scope's title and words ranked against what follows the word, as the Lua scope's rows.
    if ownsPicks, let runs, let (word, _, rest) = TypedGate.word(query.text) {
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
    // A query none of Hammerspoon's other sources can answer is the app's alone, the calculator's
    // and convert's.
    if let gate = localGate(), !gate.asks(query.text) {
      localClaimed = false
      let (typed, converting) = await typedHere(query.text)
      if converting { converts = query.text }
      return RowsAnswer(rows: typed + catalog, pending: converting)
    }
    let inner = self.inner
    let task = Task<(RowsAnswer, Bool)?, Never> {
      guard let answer = try? await inner.rows(query) else { return nil }
      return (answer, await inner.claimed)
    }
    if let budget {
      let outcome = await withTaskGroup(of: Outcome.self) { group in
        group.addTask { await task.value.map(Outcome.landed) ?? .failed }
        group.addTask {
          try? await Task.sleep(for: .milliseconds(budget))
          return .late
        }
        let first = await group.next() ?? .late
        group.cancelAll()
        return first
      }
      switch outcome {
      case .landed(let landed): return merge(landed, catalog)
      case .failed: return RowsAnswer(rows: catalog)
      case .late:
        waiting = (query.text, task)
        return RowsAnswer(rows: catalog, pending: true)
      }
    }
    guard let landed = await task.value else { return RowsAnswer(rows: catalog) }
    return merge(landed, catalog)
  }

  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    if !native, let fallback { return try await fallback.rowsLanded(query) }
    if converts == query.text {
      converts = nil
      return try await converted(query)
    }
    guard let w = waiting, w.query == query.text else { return nil }
    waiting = nil
    guard let landed = await w.task.value, let built else { return nil }
    let catalog = Catalog.withBonus(built, memory: await currentMemory(), query: query.text) + externals()
    return merge(landed, catalog)
  }

  // MARK: The typed rows the app answers itself

  static let calcPrefix = "calc:"
  static let sizePrefix = "size:"

  /// The gate with what the app answers itself taken out, convert where qalc is here, nil from a
  /// share that carries none.
  /// The catalog scopes, by scope name the kind of row each narrows to, host/launcher's manifest.
  static let catalogKinds = ["apps": "app", "windowActions": "window", "settingsPanes": "settingsPane"]

  /// The catalog scope a typed word names, with the kind and what follows the word, while the app
  /// runs the picks, nil for any other query.
  private func catalogScope(_ text: String) -> (CatalogScopes.Scope, String, String)? {
    guard ownsPicks, let runs, let (word, _, rest) = TypedGate.word(text) else { return nil }
    let live = AliasDirectory.live(aliases: runs.aliases())
    guard let name = AliasDirectory.scope(of: word, in: live), let kind = Self.catalogKinds[name],
      let scope = live.first(where: { $0.scope.name == name })?.scope else { return nil }
    return (scope, kind, rest)
  }

  private func localGate() -> TypedGate? {
    guard var gate = share?.gate else { return nil }
    if convert.tool != nil { gate.sources.remove("convert") }
    if let sizes, sizes.here() { gate.sources.remove("windowsize") }
    return gate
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

  private enum Outcome: Sendable {
    case landed((RowsAnswer, Bool))
    case failed
    case late
  }

  // The typed rows lead, as rank.lua leads fromQuery rows, and a claim is the whole list.
  private func merge(_ landed: (RowsAnswer, Bool), _ catalog: [Row]) -> RowsAnswer {
    let (typed, claimed) = landed
    if claimed { return typed }
    return RowsAnswer(rows: typed.rows + catalog, rankText: typed.rankText)
  }

  /// The keys the Lua shadow names its rows by, every remembered row's, in order.
  public func remembered(_ rows: [Row]) async -> [String] {
    if !native, let fallback { return await fallback.remembered(rows) }
    let typed = Set(await inner.remembered(rows))
    let mine = built?.remembered ?? []
    return rows.map(\.key).filter { mine.contains($0) || typed.contains($0) }
  }

  /// Whether the last answer was a claim, the typed rows being the whole list.
  public var claimed: Bool {
    get async {
      if !native, let fallback { return await fallback.claimed }
      if let localClaimed { return localClaimed }
      return await inner.claimed
    }
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    if !native, let fallback { return await fallback.choose(pick) }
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
    if await inner.holds(pick.key) { return await inner.choose(pick) }
    guard let item = built?.items[pick.key] else { return [] }
    let plan = await planFor(item)
    // The app runs it, as Hammerspoon would have handed it back, step 9.2b3b. A list whose token the
    // bridged launcher no longer holds is left to Hammerspoon.
    var here: [Effect]?
    if let plan, ownsPicks {
      if case .list(let name) = plan, let token = await inner.nativeToken(name) {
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
    let effects = await inner.chooseItem(item, query: pick.query)
    await remember(pick.key, query: pick.query, effects: effects)
    if let runs, let plan {
      let said = effects.map(Self.word)
      runs.log(pick.key, plan, said, CatalogRun.disagreement(plan, effects: said))
    }
    return effects
  }

  /// The plan for a row, nil where the app runs nothing itself, the shadow's launcher.
  private func planFor(_ item: JSON) async -> CatalogRun.Plan? {
    guard let runs else { return nil }
    let now = runs.here()
    let lists = await inner.nativeNames()
    var here = CatalogRun.Here(serves: now.serves, lists: { lists.contains($0) }, window: now.window, apps: now.apps)
    let live = AliasDirectory.live(aliases: runs.aliases())
    here.queryFor = { AliasDirectory.queryFor($0, in: live) }
    return CatalogRun.plan(item, here: here)
  }

  /// An effect in a word, for the run shadow.
  static func word(_ e: Effect) -> String {
    switch e {
    case .hide: return "hide"
    case .push(let token): return "push:" + token
    case .setQuery: return "setQuery"
    case .rows: return "rows"
    case .pop: return "pop"
    default: return "\(e)"
    }
  }

  // MARK: The app's own memory, step 9.2b3a

  /// Whether the app runs the picks and so orders by its own memory, the catalogInApp switch, read at each open.
  private var ownsPicks = false
  private var memoryCache: [String: [String]]?

  /// The query memory the catalog's bonus reads, the app's own while it runs the picks.
  private func currentMemory() async -> [String: [String]] {
    if ownsPicks, let mine {
      // Kept until the next pick, since the rows are asked on every keystroke.
      if let memoryCache { return memoryCache }
      let made = mine.assoc.memory(usageFree: built?.usageFree ?? [])
      memoryCache = made
      return made
    }
    return await inner.memorySnapshot()
  }

  /// The memory, loaded once, else seeded once from Hammerspoon's, nil for the shadow's or while
  /// Hammerspoon does not answer.
  private func ownMemory() async -> LauncherMemory? {
    guard let memoryURL else { return nil }
    if let mine { return mine }
    if let loaded = LauncherMemory.load(memoryURL) {
      mine = loaded
      return loaded
    }
    // Hammerspoon's store whole, and nothing until it answers, so the seed is never a partial one.
    guard let seeded = await inner.memoryStore().flatMap({ LauncherMemory.seeded(store: $0) }) else { return nil }
    do {
      try seeded.save(memoryURL)
      say("the launcher's memory is seeded from Hammerspoon's, \(seeded.recency.keys.count) recent and \(seeded.assoc.store.count) queries")
    } catch {
      say("the launcher's memory could not be written to \(memoryURL.path), \(error)")
    }
    mine = seeded
    return seeded
  }

  /// A pick recorded as host/launcher records it, by what choosing it did: a row that ran or showed
  /// a list promoted and noted under the query, _promote and _noteAssociation, one that seeded a word
  /// or acted in place promoted alone, and one nothing served neither.
  private func remember(_ key: String, query: String, effects: [Effect]) async {
    guard memoryURL != nil, built?.remembered.contains(key) == true, var memory = await ownMemory() else { return }
    let notes = effects.contains { if case .hide = $0 { return true }; if case .push = $0 { return true }; return false }
    let promotes = notes || effects.contains {
      if case .setQuery = $0 { return true }; if case .rows = $0 { return true }; return false
    }
    guard promotes else { return }
    memory.recency.promote(key, selfKey: share?.selfBundle.map { "app:" + $0 })
    if notes { memory.assoc.note(query, key) }
    picks += 1
    mine = memory
    memoryCache = nil
    if let memoryURL {
      do { try memory.save(memoryURL) } catch { say("the launcher's memory could not be written, \(error)") }
    }
  }
  private var picks = 0
  private var compared = Date.distantPast

  /// The comparison alone, with no list open, olm://catalog?do=memory.
  public func checkMemory() async {
    await refresh(force: true)
    await compareMemory()
  }

  /// The app's memory against Hammerspoon's store, the recency and each query's order, every
  /// difference a line, handed to whoever logs it.
  private func compareIcons(_ owners: Set<String>) async {
    let theirs = await inner.icons(owners)
    let differ = owners.filter { (theirs[$0] ?? [:]) != CatalogIcons.table($0) }.sorted()
    say(differ.isEmpty ? "the launcher's icons match Hammerspoon's for \(owners.count) owners"
      : "the launcher's icons differ from Hammerspoon's for \(differ.joined(separator: ", ")), so CatalogIcons wants writing out again")
  }

  private func compareMemory() async {
    // Hammerspoon's store whole, read the way the seed reads it, since the memory the bridge sends
    // reaches a launcher only once a level opens.
    guard memoryURL != nil, let memory = await ownMemory(),
      let held = await inner.memoryStore().flatMap({ LauncherMemory.seeded(store: $0) }) else { return }
    var out: [String] = []
    if memory.recency.keys != held.recency.keys {
      let first = zip(memory.recency.keys, held.recency.keys).enumerated().first { $0.element.0 != $0.element.1 }?.offset
        ?? min(memory.recency.keys.count, held.recency.keys.count)
      out.append("recency differs from place \(first + 1), the app's \(memory.recency.keys.prefix(first + 3)), Hammerspoon's \(held.recency.keys.prefix(first + 3))")
    }
    let free = built?.usageFree ?? []
    let theirs = held.assoc.memory(usageFree: free)
    let ours = memory.assoc.memory(usageFree: free)
    for query in Set(theirs.keys).union(ours.keys).sorted() where theirs[query] != ours[query] {
      out.append("\(query): the app's \(ours[query] ?? []), Hammerspoon's \(theirs[query] ?? [])")
    }
    onMemoryCompared(picks, out)
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func pushed(_ token: String) async -> (any ListSource)? {
    if token.hasPrefix(Self.externalPrefix) { return await external(String(token.dropFirst(Self.externalPrefix.count))) }
    if !native, let fallback { return await fallback.pushed(token) }
    return await inner.pushed(token)
  }

  public func close() async {
    waiting?.task.cancel()
    waiting = nil
    // A run chosen in the app goes once the list is gone, so focus is back where it was.
    if let plan = waitingRun, let runs {
      waitingRun = nil
      await runs.run(plan)
    }
    if !native, let fallback { return await fallback.close() }
    await inner.close()
  }
}
