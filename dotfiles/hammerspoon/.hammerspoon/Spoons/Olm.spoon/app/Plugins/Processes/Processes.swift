// Local Servers, the Processes list built into Olm.app, step 7.8b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-PROCESSES.md, the port of plugins/processes. Every rule, row, verdict and word is
// PRModel's, held to the fixtures the Lua model records, so this file keeps the scan, the sampler, the
// stop and the levels.
//
// - An open scans before it answers, the three sources side by side and merged in claim order, docker,
//   ports and runtimes, so the list never shows before its rows mean something, as chooser.enter waits.
// - The sampler runs from open to close and nowhere else. Each sample moves the generation, the rows
//   answer pending and rowsLanded waits for the next one, so the figures redraw in place with the rows
//   in the order they were, and the pane says live and follows the same samples.
// - Return reads the group again and stops it: a hide and the outcome on the toast, or the confirm
//   level where the group is large. Force Stop hides at once and kills, Rescan scans again in place,
//   and Sort by Load reorders once by the latest scores.

import Foundation
import OlmConfig
import OlmKit

public actor Processes: ListSource {
  public static let id = "processes"
  public static let previewPane = PreviewPane(emptyText: "")
  public nonisolated let manifest = Manifest(name: Processes.id, title: "Local Servers", actions: Processes.verbs,
    previewPane: Processes.previewPane)

  static let verbs = [
    Action(id: "sortByLoad", title: "Sort by Load"), Action(id: "stopForced", title: "Force Stop"),
    Action(id: "refreshList", title: "Rescan"),
  ]

  /// The manifest's icons, by key, their sf entries.
  static let symbols = ["empty": "nosign", "keep": "arrow.uturn.backward", "stop": "xmark.circle"]

  /// The manifest's shipped policy, which processes.toml's own keys replace one by one.
  static let shipped: [String: [String]] = [
    "runtimes": ["node", "deno", "bun", "python", "python2", "python3", "pypy", "ruby", "puma", "unicorn", "java",
      "kotlin", "scala", "php", "php-fpm", "perl", "beam.smp", "erl", "dotnet", "mono", "caddy", "hugo", "esbuild", "vite",
      "webpack", "gunicorn", "uvicorn", "daphne", "hypercorn", "flask", "rails", "air", "gin", "reflex"],
    "ignoreCommands": ["com.docker.backend", "com.docke", "rapportd", "ControlCenter", "ControlCe", "Google Drive", "Raycast",
      "Code Helper", "Code\\x20H", "identityservicesd", "sharingd", "AirPlayXPCHelper"],
    "genericDirs": ["static", "src", "dist", "build", "public", "app", "apps", "server", "backend", "frontend", "api", "web",
      "client", "www", "packages", "site", "docs"],
  ]

  let system: any PRSystem
  let config: URL?
  let notify: @Sendable (String) -> Void
  let log: @Sendable (String) -> Void

  private var options = PRPolicyOptions()
  private var policy = PRPolicy()
  /// The rows in hand, in the scan's order or the load's, and each key's place in the scan.
  private var rows: [PRRow] = []
  private var places: [String: Int] = [:]
  private var state = PRSampleState()
  private var readings: [String: PRReading] = [:]
  private var sampler: Task<Void, Never>?
  /// Bumped on every sample and every scan, what the landed waits look for.
  private var generation = 0
  /// The row a stop asked to confirm, its key and the question.
  private var pending: (key: String, message: String)?
  /// Why each source could not scan, said once per change.
  private var unavailable: [String: String] = [:]

  public init(system: any PRSystem = PRLiveSystem(), config: URL? = nil,
              notify: @escaping @Sendable (String) -> Void = { _ in },
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm processes: %@", $0) }) {
    self.system = system
    self.config = config
    self.notify = notify
    self.log = log
  }

  // MARK: The policy

  /// processes.toml, its keys over the shipped ones, read on every open as the Lua reads its slice.
  func readPolicy() {
    var doc: [String: Any] = Self.shipped
    if let file = config?.appendingPathComponent("processes.toml"), FileManager.default.fileExists(atPath: file.path) {
      do {
        for (k, v) in try TOML.read(file).foundation { doc[k] = v }
      } catch {
        log("\(error), so the shipped policy is used")
      }
    }
    options = PRPolicyOptions(json: doc)
    policy = PRModel.policy(options, home: system.home)
  }

  // MARK: The scan

  func note(_ source: String, _ why: String?) {
    if unavailable[source] == why { return }
    unavailable[source] = why
    if let why { log("\(source) unavailable, \(why)") }
  }

  func dockerRows() async -> [PRRow] {
    guard system.hasDocker else {
      note("docker", "docker cli not found")
      return []
    }
    let (out, err) = await system.run(.docker, PRModel.dockerArgs, limit: policy.timeout)
    note("docker", out == nil ? err : nil)
    return PRModel.containerRows(out ?? "")
  }

  func portRows() async -> [PRRow] {
    if let why = PRModel.unconfigured("ports", policy) {
      note("ports", why)
      return []
    }
    note("ports", nil)
    async let listen = system.run(.lsof, PRModel.listenArgs(system.user), limit: policy.timeout)
    async let procs = system.run(.ps, PRModel.procsArgs, limit: policy.timeout)
    let listeners = PRModel.parseListeners(await listen.out ?? "")
    let (byPid, byPgid) = PRModel.parseProcs(await procs.out ?? "")
    let pids = PRModel.listenerPids(listeners, policy)
    if pids.isEmpty { return [] }
    let cwds = await system.run(.lsof, PRModel.cwdArgs(pids), limit: policy.timeout).out ?? ""
    return PRModel.portRows(pids, listeners, byPid, byPgid, PRModel.parseCwds(cwds), policy, now: system.now())
  }

  func runtimeRows() async -> [PRRow] {
    if let why = PRModel.unconfigured("runtimes", policy) {
      note("runtimes", why)
      return []
    }
    note("runtimes", nil)
    async let procs = system.run(.ps, PRModel.procsArgs, limit: policy.timeout)
    async let names = system.run(.ps, PRModel.namesArgs(system.user), limit: policy.timeout)
    let (byPid, byPgid) = PRModel.parseProcs(await procs.out ?? "")
    let (candidates, pids) = PRModel.runtimeCandidates(PRModel.parseNames(await names.out ?? ""), byPid, policy)
    if pids.isEmpty { return [] }
    let cwds = await system.run(.lsof, PRModel.cwdArgs(pids), limit: policy.timeout).out ?? ""
    return PRModel.runtimeRows(candidates, byPid, byPgid, PRModel.parseCwds(cwds), policy, now: system.now())
  }

  /// The three sources side by side, merged in claim order, the engine's scan.
  public func scan() async {
    async let docker = dockerRows()
    async let ports = portRows()
    async let runtimes = runtimeRows()
    let merged = PRModel.merge([await docker, await ports, await runtimes], policy.genericDirs)
    rows = merged
    places = PRModel.places(merged)
    generation += 1
  }

  // MARK: The sampler

  /// From open to close, a sample of every row with a pid, the first one soon so the figures arrive.
  func startSampling() {
    sampler?.cancel()
    state = PRSampleState()
    readings = [:]
    sampler = Task { [weak self] in
      while !Task.isCancelled {
        guard let self, let delay = await self.sampleOnce() else { return }
        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
      }
    }
  }

  /// One sample laid over the last, answering how long until the next, nil once closed.
  func sampleOnce() async -> Double? {
    let targets = PRModel.targets(rows)
    if !targets.isEmpty {
      let (out, _) = await system.run(.ps, PRModel.sampleArgs, limit: policy.timeout)
      if Task.isCancelled || sampler == nil { return nil }
      if let out {
        readings = PRModel.sample(&state, PRModel.snapshot(out, at: system.monotonic()), targets, options.metrics)
        generation += 1
      }
    }
    return PRModel.nextDelay(state.samples, options.metrics)
  }

  /// Waits for the next sample or scan, a minute at most, false once the list closed.
  func nextChange() async -> Bool {
    let gen = generation
    for _ in 0..<600 {
      try? await Task.sleep(nanoseconds: 100_000_000)
      if Task.isCancelled || sampler == nil { return false }
      if generation != gen { return true }
    }
    return sampler != nil
  }

  // MARK: The rows

  static func glyph(_ key: String) -> Glyph {
    let g = PRModel.glyphs[key] ?? PRModel.glyphs["fallback"]!
    return Glyph(char: g.glyph, dark: g.tint, light: PRModel.light[key] ?? g.tint, system: g.system,
      emoji: PRModel.emoji[key] ?? PRModel.emoji["fallback"]!)
  }

  func answer() -> RowsAnswer {
    let out = PRModel.listRows(rows, places: places, readings: readings).map { r -> Row in
      if r.inert {
        return Row(key: "empty", title: r.title, subtitle: r.subtitle, icon: .symbol(Self.symbols["empty"]!), pinned: true,
          inert: true)
      }
      return Row(key: r.key ?? "", title: r.title, subtitle: r.subtitle, icon: r.glyph.map { .glyph(Self.glyph($0)) },
        filterText: r.filterText, bonus: r.bonus ?? 0, keywords: r.keywords)
    }
    return RowsAnswer(rows: out, pending: sampler != nil)
  }

  func row(_ key: String) -> PRRow? { rows.first { $0.key == key } }

  // MARK: Stopping

  /// The engine's stop, routed to the source that made the row, the outcome said on the toast.
  func stop(_ row: PRRow, force: Bool, confirmed: Bool) async -> (ok: Bool, message: String?) {
    if row.source == "docker" {
      guard system.hasDocker else { return (false, "docker unavailable, docker cli not found") }
      guard let call = PRModel.dockerStop(row, force: force, grace: policy.grace, timeout: policy.timeout) else {
        return (false, "refusing, no container on this row")
      }
      let (_, err) = await system.run(.docker, call.args, limit: call.budget)
      return (err == nil, PRModel.dockerMessage(row, force: force, err: err))
    }
    return await stopGroup(row, force: force, confirmed: confirmed)
  }

  /// util.stopGroup: the group read again, the verdict, TERM and after the grace KILL for what survived,
  /// or KILL at once where forced.
  func stopGroup(_ row: PRRow, force: Bool, confirmed: Bool) async -> (ok: Bool, message: String?) {
    if let why = PRModel.refuseTarget(row) { return (false, why) }
    let out = await system.run(.ps, PRModel.procsArgs, limit: policy.timeout).out ?? ""
    let (byPid, byPgid) = PRModel.parseProcs(out)
    switch PRModel.stopVerdict(row, byPid, byPgid, force: force, confirmed: confirmed, protected: system.protected(),
                               confirmAbove: policy.confirmAbove) {
    case .done(let m): return (true, m)
    case .refused(let m): return (false, m)
    case .confirm(let m): return (false, m)
    case .signal(let signal, let target, let label):
      if signal == "KILL" {
        let err = system.signal("KILL", target)
        return (err == nil, PRModel.stopMessage(err == nil ? "killed" : "killFailed", label: label, err: err))
      }
      if let err = system.signal("TERM", target) { return (false, PRModel.stopMessage("stopFailed", label: label, err: err)) }
      try? await Task.sleep(nanoseconds: UInt64(Double(policy.grace) * 1_000_000_000))
      let after = await system.run(.ps, PRModel.groupsArgs, limit: policy.timeout).out ?? ""
      if PRModel.survivors(after, pgid: row.pgid) == 0 { return (true, PRModel.stopMessage("stopped", label: label)) }
      if let err = system.signal("KILL", target) { return (false, PRModel.stopMessage("wouldNotDie", label: label, err: err)) }
      return (true, PRModel.stopMessage("forced", label: label, grace: policy.grace))
    }
  }

  /// A stop whose outcome goes to the toast once it lands, the list having hidden.
  func stopInBackground(_ row: PRRow, force: Bool, confirmed: Bool) {
    Task {
      let (ok, message) = await self.stop(row, force: force, confirmed: confirmed)
      if let message, !message.isEmpty { self.notify(message) } else if !ok { self.notify("could not stop") }
    }
  }

  /// Return on a row: the verdict read now, the confirm level where the group is large.
  func choose(key: String) async -> [Effect] {
    guard let target = row(key) else { return [] }
    if target.source != "docker", PRModel.refuseTarget(target) == nil {
      let out = await system.run(.ps, PRModel.procsArgs, limit: policy.timeout).out ?? ""
      let (byPid, byPgid) = PRModel.parseProcs(out)
      if case .confirm(let m) = PRModel.stopVerdict(target, byPid, byPgid, force: false, confirmed: false,
                                                    protected: system.protected(), confirmAbove: policy.confirmAbove) {
        pending = (key, m)
        return [.push("confirm")]
      }
    }
    stopInBackground(target, force: false, confirmed: false)
    return [.hide]
  }

  /// The confirm's answer, Stop Anyway stopping the group as asked, Keep It Running stepping back.
  func confirm(_ yes: Bool) -> [Effect] {
    guard let p = pending else { return [.pop] }
    pending = nil
    guard yes, let target = row(p.key) else { return [.pop] }
    stopInBackground(target, force: false, confirmed: true)
    return [.hide]
  }

  func confirmAnswer() -> RowsAnswer {
    let rows = PRModel.confirmRows(pending?.message).map {
      Row(key: $0.confirm ? "stop" : "keep", title: $0.title, subtitle: $0.subtitle, icon: .symbol(Self.symbols[$0.icon]!),
        pinned: true)
    }
    return RowsAnswer(rows: rows)
  }

  // MARK: The pane

  /// The row's page, the live block first where it has a pid, then its sections and its tree.
  func page(_ key: String?) -> Preview? {
    guard let key, let r = row(key) else { return nil }
    var sections: [[Preview.Page.Item]] = []
    if r.pid != nil {
      let (cpu, mem) = PRModel.liveSpec(r, readings[key], state.history[key])
      sections.append([.heading("CPU", facts: cpu.facts.isEmpty ? nil : cpu.facts),
        .spark(cpu.values, color: "primary", lo: cpu.lo, hi: cpu.hi)])
      sections.append([.heading("MEMORY", facts: mem.facts.isEmpty ? nil : mem.facts),
        .spark(mem.values, color: "secondary", lo: mem.lo, hi: mem.hi)])
    }
    for s in PRModel.sections(r, home: system.home) {
      sections.append([.heading(s.heading, facts: nil), .code(s.text, color: s.color)])
    }
    if !r.tree.isEmpty {
      sections.append([.heading("TREE", facts: PRModel.treeFacts(r.tree)),
        .rest(PRModel.treeLines(r.tree, width: PRModel.pidWidth(r.tree)))])
    }
    if sections.isEmpty { return nil }
    return Preview(name: "", page: Preview.Page(sections), live: r.pid != nil && sampler != nil)
  }

  func pendingKey() -> String? { pending?.key }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    pending = nil
    readPolicy()
    // Shown once the scan lands, each of its runs bounded by scanTimeoutSeconds, as chooser.enter waits.
    await scan()
    startSampling()
    return Level(placeholder: PRModel.placeholder)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer { answer() }

  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    guard await nextChange() else { return nil }
    return answer()
  }

  public func choose(_ pick: Pick) async -> [Effect] { await choose(key: pick.key) }

  public func preview(_ pick: Pick) async -> Preview? { page(pick.key) }

  public func previewLanded(_ pick: Pick) async -> Preview? {
    guard row(pick.key)?.pid != nil, await nextChange() else { return nil }
    return page(pick.key)
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    switch action {
    case "sortByLoad":
      guard !rows.isEmpty else { return [] }
      rows = PRModel.byLoad(rows, readings)
      generation += 1
      return [.rows(hold: false)]
    case "stopForced":
      guard let target = row(pick.key) else { return [] }
      stopInBackground(target, force: true, confirmed: true)
      return [.hide]
    case "refreshList":
      readPolicy()
      await scan()
      return [.rows(hold: true), .refreshPreview]
    default: return []
    }
  }

  public func pushed(_ token: String) async -> (any ListSource)? {
    token == "confirm" ? PRConfirmLevel(owner: self) : nil
  }

  /// The sampler stops with the list, and a confirm left unanswered leaves the process alone.
  public func close() async {
    sampler?.cancel()
    sampler = nil
    pending = nil
    generation += 1
  }

  // MARK: What the checks read

  public func current() -> [PRRow] { rows }
  public func sampling() -> Bool { sampler != nil }
  public func latest() -> [String: PRReading] { readings }
}

/// The confirmation, Keep It Running first so a stray Return leaves the group running, the pane still
/// describing the row the question is about.
actor PRConfirmLevel: ListSource {
  nonisolated let manifest = Manifest(name: Processes.id, title: "Local Servers", previewPane: Processes.previewPane)
  let owner: Processes
  init(owner: Processes) { self.owner = owner }

  func open(query: String) async -> Level { Level(placeholder: PRModel.placeholder) }
  func rows(_ query: Query) async throws -> RowsAnswer { await owner.confirmAnswer() }
  func choose(_ pick: Pick) async -> [Effect] { await owner.confirm(pick.key == "stop") }
  func preview(_ pick: Pick) async -> Preview? { await owner.page(owner.pendingKey()) }
  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}
