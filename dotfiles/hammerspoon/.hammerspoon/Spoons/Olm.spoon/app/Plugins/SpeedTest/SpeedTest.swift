// Speed Test, a core list built into Olm.app, step 7.7b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-SPEEDTEST.md, the port of plugins/speedtest. Every row, word and page is STModel's,
// held to the fixtures the Lua model records, so this file keeps the run in flight, the network, the
// history file and the levels.
//
// - The run outlives the list. It is held here on the actor, so closing the list leaves it running and
//   its record lands in the history either way, as runner.lua's does.
// - While a run is on the rows answer pending and rowsLanded waits for the next second or the run's
//   end, so the Stop row counts up and the finished run takes its place, the Lua's one-second ticker.
// - The Stop row's preview answers pending, with how far the run has come as its progress, and
//   previewLanded waits for the next figures, so the graph draws as the Lua pane repaints.
// - The history file is the one Hammerspoon's list writes, read again whenever it moved.

import Foundation
import OlmKit

public actor SpeedTest: ListSource {
  public static let id = "speedtest"
  public static let previewPane = PreviewPane(emptyText: "")
  public nonisolated let manifest = Manifest(name: SpeedTest.id, title: "Speed Test", actions: SpeedTest.verbs,
    previewPane: SpeedTest.previewPane)

  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: SpeedTest.id, key: "history", title: "Speed test history",
    holds: "Every run kept per network, the names given to networks and the run settings",
    place: .folder("~/.olm/data/speedtest"), shared: true)]

  static let verbs = [
    Action(id: "setDirection", title: "Direction"), Action(id: "setMeasurement", title: "Measurement"),
    Action(id: "setRuntime", title: "Maximum Runtime"), Action(id: "setProtocol", title: "Protocol"),
    Action(id: "setRelay", title: "iCloud Private Relay"), Action(id: "setCap", title: "Keep per Network"),
    Action(id: "nameNetwork", title: "Name This Network"), Action(id: "clearNetwork", title: "Clear This Network"),
    Action(id: "clearEverything", title: "Clear Every Network"),
  ]

  /// The Lua manifest's icons, by key, their sf entries.
  static let symbols = ["run": "speedometer", "stop": "nosign", "result": "chart.line.uptrend.xyaxis",
    "settings": "gearshape", "networks": "globe", "back": "chevron.left", "empty": "chart.bar",
    "problem": "exclamationmark.triangle", "name": "pencil", "clear": "trash", "speedtest": "speedometer"]

  /// How far past the tool's own maximum a run may go before it is ended, runner.lua's GRACE_SECONDS.
  static let grace = 25.0

  let file: STHistoryFile
  let reader: any STNetworkReader
  let tool: any STTool
  let workDir: URL
  let clock: @Sendable () -> Double
  let log: @Sendable (String) -> Void

  struct Running {
    var startedAt: Double
    var net: STNetwork
    var settings: STSettings
    var samples: [STSample] = []
    var outPath: String
    var run: (any STRun)?
    var guardTask: Task<Void, Never>?
  }

  private var running: Running?
  private var lastReason: String?
  /// Bumped on every reading and on a run's end, what the landed waits look for.
  private var generation = 0
  /// The network this open is about, read once per open, as the Lua's onPresent reads it.
  private var net: STNetwork?
  /// What each row of the rows last answered stands for, by key.
  private var items: [String: STItem] = [:]

  public init(file: STHistoryFile = STHistoryFile(), reader: any STNetworkReader = STLiveNetwork(),
              tool: any STTool = STNetworkQuality(),
              workDir: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".olm/cache/speedtest"),
              clock: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 },
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm speedtest: %@", $0) }) {
    self.file = file
    self.reader = reader
    self.tool = tool
    self.workDir = workDir
    self.clock = clock
    self.log = log
  }

  // MARK: What every level reads

  /// util.stamp, the day unpadded, the month's short name and the local time.
  static let stamp: @Sendable (Int) -> String = { at in
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "d MMM HH:mm"
    return f.string(from: Date(timeIntervalSince1970: TimeInterval(at)))
  }

  func currentNet() -> STNetwork {
    if let net { return net }
    let n = STModel.network(reader.found())
    net = n
    return n
  }

  func history() -> STHistory { file.read() }
  func settings() -> STSettings { STModel.settings(history().settings) }
  func now() -> Int { Int(clock()) }
  func elapsed() -> Int { running.map { Int(clock() - $0.startedAt) } ?? 0 }

  func context() -> STContext {
    let h = history()
    var c = STContext()
    c.available = tool.available
    c.running = running != nil
    c.live = tool.live
    c.elapsed = elapsed()
    c.latest = running?.samples.last
    c.lastReason = lastReason
    c.settings = STModel.settings(h.settings)
    c.net = currentNet()
    c.names = h.names
    c.runs = h.runs
    c.now = now()
    c.stamp = Self.stamp
    return c
  }

  func label(_ netId: String?, _ fallback: String?) -> String { STModel.label(history().names, netId, fallback) }

  /// The rows a level shows, each remembered by key for what choosing it does.
  func answer(_ rows: [STRow], pending: Bool = false, remember: Bool = true) -> RowsAnswer {
    if remember { for r in rows { items[r.key] = r.item } }
    return RowsAnswer(rows: rows.map(Self.row), pending: pending)
  }

  static func row(_ r: STRow) -> Row {
    Row(key: r.key, title: r.title, subtitle: r.subTitle ?? "", icon: .symbol(symbols[r.icon] ?? "speedometer"),
      inert: !r.enabled)
  }

  func item(_ key: String) -> STItem? { items[key] }

  /// The one-line summary a run's Return copies.
  func summary(_ at: Int?) -> String? {
    guard let r = STModel.byId(history().runs, at) else { return nil }
    return STModel.summaryLine(r, label: label(r.net, r.label), stamp: Self.stamp)
  }

  // MARK: The run

  func startRun() {
    guard running == nil, tool.available else { return }
    lastReason = nil
    let s = settings(), target = currentNet(), started = clock()
    try? FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)
    let out = workDir.appendingPathComponent("run-\(Int(started)).json").path
    running = Running(startedAt: started, net: target, settings: s, outPath: out)
    let run = tool.start(s, outPath: out, onOutput: { chunk in Task { await self.heard(chunk, started) } },
      onExit: { code in Task { await self.exited(code, started) } })
    guard let run else {
      finish(nil, "the run could not be started")
      return
    }
    running?.run = run
    let limit = Double(s.maxSeconds ?? 10) + Self.grace
    running?.guardTask = Task {
      try? await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000))
      if Task.isCancelled { return }
      self.timedOut(started, limit: Int(limit))
    }
    generation += 1
  }

  func heard(_ chunk: String, _ started: Double) {
    guard running?.startedAt == started else { return }
    let readings = STModel.readProgress(chunk)
    guard !readings.isEmpty else { return }
    running?.samples += readings
    generation += 1
  }

  func exited(_ code: Int32, _ started: Double) {
    guard let r = running, r.startedAt == started else { return }
    let data = FileManager.default.contents(atPath: r.outPath)
    guard let data, !String(decoding: data, as: UTF8.self).allSatisfy(\.isWhitespace) else {
      log("a run exited \(code) and wrote no result")
      return finish(nil, data == nil ? "the run did not finish" : "the tool wrote no result")
    }
    let decoded = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    switch STModel.parse(decoded, net: r.net, settings: r.settings, trail: r.samples, at: now()) {
    case .record(let record): finish(record, nil)
    case .why(let why):
      log("could not read a finished run, \(why)")
      finish(nil, why)
    }
  }

  func timedOut(_ started: Double, limit: Int) {
    guard let r = running, r.startedAt == started else { return }
    r.run?.stop()
    finish(nil, "the run gave no answer in \(limit) seconds")
  }

  func stopRun() {
    guard let r = running else { return }
    r.run?.stop()
    finish(nil, "stopped")
  }

  /// Everything a run's end does once, however it ended, runner.lua's finish and the chooser's callback.
  func finish(_ record: STRecord?, _ reason: String?) {
    guard let r = running else { return }
    running = nil
    r.guardTask?.cancel()
    try? FileManager.default.removeItem(atPath: r.outPath)
    if let record {
      let cap = settings().cap ?? 50
      file.change { $0.runs = STModel.add($0.runs, record, cap: cap) }
    } else if reason != "stopped" {
      lastReason = reason
    }
    generation += 1
  }

  /// Waits for the next whole second of the run or its next change, a minute at most, nil for no run.
  func nextTick() async {
    let gen = generation, second = elapsed()
    for _ in 0..<600 {
      try? await Task.sleep(nanoseconds: 100_000_000)
      if Task.isCancelled || running == nil || generation != gen || elapsed() != second { return }
    }
  }

  /// Waits for the run's next figures, its end, or with no live figures its next second.
  func nextReading() async {
    let gen = generation, second = elapsed()
    for _ in 0..<600 {
      try? await Task.sleep(nanoseconds: 100_000_000)
      if Task.isCancelled || running == nil || generation != gen { return }
      if !tool.live, elapsed() != second { return }
    }
  }

  // MARK: The pane

  func page(_ item: STItem?) -> Preview? {
    guard let item else { return nil }
    switch item.pane {
    case "result":
      guard let r = STModel.byId(history().runs, item.rid) else { return nil }
      return Self.preview(STModel.resultPage(r, label: label(r.net, r.label), history: STModel.forNetwork(history().runs, r.net)))
    case "trend":
      let here = currentNet()
      let netId = item.netId ?? here.id
      let target = netId == here.id ? here : nil
      let h = history()
      return Self.preview(STModel.trendPage(STModel.forNetwork(h.runs, netId), label: label(netId, target?.label ?? netId),
        note: target.flatMap { STModel.nameNote($0, names: h.names, app: "Olm") }))
    case "running":
      guard let r = running else { return nil }
      let limit = r.settings.maxSeconds ?? 10
      var p = Self.preview(STModel.runningPage(samples: r.samples, elapsed: elapsed(), limit: limit, live: tool.live))
      p.pending = true
      p.progress = min(1, max(0, Double(elapsed()) / Double(max(1, limit))))
      return p
    case "help":
      guard let block = STModel.help(item.help, app: "Olm") else { return nil }
      return Self.preview(STModel.textPage(block.title, block.lines))
    default: return nil
    }
  }

  /// A page of the model's as the pane's own vocabulary, an arrow and Mbps beside each figure.
  static func preview(_ page: STPage) -> Preview {
    Preview(name: "", page: Preview.Page(page.map { $0.map(item) }))
  }

  static func item(_ i: STPageItem) -> Preview.Page.Item {
    switch i {
    case .heading(let l, let f): return .heading(l, facts: f)
    case .figures(let d, let u):
      var list: [Preview.Page.Figure] = []
      if let d { list.append(.init(symbol: "arrow.down", number: d, unit: "Mbps")) }
      if let u { list.append(.init(symbol: "arrow.up", number: u, unit: "Mbps")) }
      return .figures(list)
    case .title(let t, let m): return .title(t, muted: m)
    case .body(let t): return .body(t)
    case .meta(let t): return .meta(t)
    case .paragraph(let t): return .paragraph(t)
    case .curve(let v, let c, let h): return .curve(v, color: c, height: h)
    case .bars(let v, let c, let h, let m): return .bars(v, color: c, height: h, mark: m)
    case .stack(let items): return .stack(items.map(item))
    case .spacer: return .spacer
    }
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    net = nil
    _ = currentNet()
    return Level(placeholder: STModel.placeholder)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    answer(STModel.topRows(context()), pending: running != nil)
  }

  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    await nextTick()
    if Task.isCancelled { return nil }
    return answer(STModel.topRows(context()), pending: running != nil)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    switch item(pick.key)?.act {
    case "run"?:
      startRun()
      return [.rows(hold: true)]
    case "stop"?:
      stopRun()
      return [.rows(hold: true)]
    case "result"?:
      guard let line = summary(item(pick.key)?.rid) else { return [] }
      return [.copyText(line), .hide]
    case "networks"?: return [.push("networks")]
    default: return []
    }
  }

  public func preview(_ pick: Pick) async -> Preview? { page(item(pick.key)) }

  public func previewLanded(_ pick: Pick) async -> Preview? {
    guard item(pick.key)?.pane == "running", running != nil else { return nil }
    await nextReading()
    if Task.isCancelled { return nil }
    // The run ended under the Stop row, which the rows' landing replaces with the finished run.
    return running == nil ? nil : page(item(pick.key))
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { await run(action, on: pick, choice: nil) }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    switch action {
    case "nameNetwork": return [.push("name")]
    case "clearNetwork":
      guard choice == "clear" else { return [] }
      let id = currentNet().id
      file.change { $0.runs = STModel.clear($0.runs, id) }
      return [.rows(hold: false)]
    case "clearEverything":
      guard choice == "clear" else { return [] }
      file.change { $0.runs = STModel.clear($0.runs, nil) }
      return [.rows(hold: false)]
    default:
      guard let choice, let (key, value) = STModel.choiceValue(action, choice) else { return [] }
      file.change { $0.settings = STModel.setting($0.settings, key, value) }
      return [.rows(hold: true)]
    }
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    switch action {
    case "clearNetwork":
      return [Choice(ref: "cancel", title: "Cancel", icon: .symbol("xmark"), cancel: true),
        Choice(ref: "clear", title: "Forget every run on this network", icon: .symbol(Self.symbols["clear"]!))]
    case "clearEverything":
      return [Choice(ref: "cancel", title: "Cancel", icon: .symbol("xmark"), cancel: true),
        Choice(ref: "clear", title: "Forget every run on every network", icon: .symbol(Self.symbols["clear"]!))]
    default:
      return STModel.choices(action, settings()).map {
        Choice(ref: $0.ref, title: $0.title, subtitle: $0.subtitle ?? "", current: $0.current)
      }
    }
  }

  public func applies(_ gate: String, on pick: Pick) async -> Bool {
    switch gate {
    case "hasRuns": return !STModel.forNetwork(history().runs, currentNet().id).isEmpty
    case "hasHistory": return !STModel.networks(history().runs).isEmpty
    default: return true
    }
  }

  public func pushed(_ token: String) async -> (any ListSource)? {
    if token == "networks" { return STNetworksLevel(owner: self) }
    if token == "name" { return STNameLevel(owner: self, target: currentNet()) }
    if token.hasPrefix("net:") {
      let id = String(token.dropFirst("net:".count))
      return STNetworkRunsLevel(owner: self, netId: id, label: label(id, id))
    }
    return nil
  }

  /// The run goes on, and the network is read again on the next open.
  public func close() async { net = nil }

  // MARK: What the levels ask

  func networkRows() -> RowsAnswer { answer(STModel.networkRows(context())) }

  func networkRunsRows(_ netId: String, _ label: String) -> RowsAnswer {
    answer(STModel.networkRunsRows(context(), netId: netId, label: label))
  }

  func namingRows(_ query: String, _ target: STNetwork) -> RowsAnswer {
    answer(STModel.namingRows(query: query, net: target, names: history().names))
  }

  func setName(_ netId: String, _ name: String?) {
    file.change { h in
      if let name, STModel.visible(name) { h.names[netId] = name } else { h.names[netId] = nil }
    }
  }

  /// Whether a run is in flight, for the checks.
  public func isRunning() -> Bool { running != nil }
  public func reason() -> String? { lastReason }
}

/// Other networks, Back first and each network with runs, choosing one opening its runs.
actor STNetworksLevel: ListSource {
  nonisolated let manifest = Manifest(name: SpeedTest.id, title: "Speed Test", previewPane: SpeedTest.previewPane)
  let owner: SpeedTest
  init(owner: SpeedTest) { self.owner = owner }

  func open(query: String) async -> Level { Level(placeholder: STModel.networksPlaceholder) }
  func rows(_ query: Query) async throws -> RowsAnswer { await owner.networkRows() }
  func choose(_ pick: Pick) async -> [Effect] {
    switch await owner.item(pick.key)?.act {
    case "back"?: return [.pop]
    case "network"?:
      guard let id = await owner.item(pick.key)?.netId else { return [] }
      return [.push("net:" + id)]
    default: return []
    }
  }
  func pushed(_ token: String) async -> (any ListSource)? { await owner.pushed(token) }
  func preview(_ pick: Pick) async -> Preview? { await owner.page(owner.item(pick.key)) }
  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}

/// One network's runs, Back first, Return on a run copying its summary.
actor STNetworkRunsLevel: ListSource {
  nonisolated let manifest = Manifest(name: SpeedTest.id, title: "Speed Test", previewPane: SpeedTest.previewPane)
  let owner: SpeedTest
  let netId: String
  let label: String
  init(owner: SpeedTest, netId: String, label: String) {
    self.owner = owner
    self.netId = netId
    self.label = label
  }

  func open(query: String) async -> Level { Level(placeholder: label) }
  func rows(_ query: Query) async throws -> RowsAnswer { await owner.networkRunsRows(netId, label) }
  func choose(_ pick: Pick) async -> [Effect] {
    switch await owner.item(pick.key)?.act {
    case "back"?: return [.pop]
    case "result"?:
      guard let line = await owner.summary(owner.item(pick.key)?.rid) else { return [] }
      return [.copyText(line), .hide]
    default: return []
    }
  }
  func preview(_ pick: Pick) async -> Preview? { await owner.page(owner.item(pick.key)) }
  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}

/// Name This Network, a field that is a name, the typed name saved, or the name given removed.
actor STNameLevel: ListSource {
  nonisolated let manifest = Manifest(name: SpeedTest.id, title: "Speed Test", previewPane: SpeedTest.previewPane)
  let owner: SpeedTest
  let target: STNetwork
  init(owner: SpeedTest, target: STNetwork) {
    self.owner = owner
    self.target = target
  }

  // A field that is a name rather than a search. search-exempt, the typed text is a name.
  func open(query: String) async -> Level { Level(placeholder: STModel.namingPlaceholder, ranking: .source, fit: true) }
  func rows(_ query: Query) async throws -> RowsAnswer { await owner.namingRows(query.text, target) }
  func choose(_ pick: Pick) async -> [Effect] {
    guard let item = await owner.item(pick.key) else { return [] }
    switch item.act {
    case "back": return [.pop]
    case "nameSet":
      await owner.setName(target.id, item.name)
      return [.pop]
    case "nameClear":
      await owner.setName(target.id, nil)
      return [.pop]
    default: return []
    }
  }
  func preview(_ pick: Pick) async -> Preview? { await owner.page(owner.item(pick.key)) }
  func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  func actions(on pick: Pick) async -> [String: String]? { [:] }
  func close() async {}
}
