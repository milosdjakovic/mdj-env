// The shadow of step 1.3e of docs/PLAN-STANDALONE.md, written once for every source, as
// docs/DESIGN-APP.md says. The Lua list stays the one a person uses, rule 9 of the plan, and each
// answer it settles on is handed here by host/bridge as `~/.olm/run/<tool>shadow.json`, its query
// and its rows' keys in the order the shared search ranked them, followed by
// olm://shadow?tool=<tool>&id=N. This answers the same query through the source on a source of its
// own, so a list a person may have open is never touched, ranks it with the same search the stage
// ranks with, and appends one line per comparison to `~/.olm/log/shadow-<tool>.jsonl`. Nothing is
// shown.
//
// A query the source cannot answer like for like yet is logged as skipped, with the reason the
// composition root's skip answers, each naming the step that builds it.
//
// A list the app answers through the bridge, the launcher since step 2.3, is told what the Lua side
// settled on over the bridge's socket instead, `settled`, and its rows are named by what `named`
// answers, the launcher's memory keys, so a row the Lua side cannot name is left out on both sides.

import Foundation
import OlmKit

@MainActor
public final class Shadow {
  public let tool: String
  private let source: any ListSource
  private let searcher: Searcher
  private let skip: (String) -> String?
  private let requestURL: URL
  private let logURL: URL
  private let named: (@Sendable ([Row]) async -> [String])?
  // What a line calls the side that told the shadow and the side it answered through.
  private let toldAs: String
  private let answeredAs: String
  private var told = 0
  // How many differing keys a line names on each side, so a line stays readable.
  private static let named = 5

  /// named answers the keys of the rows the app ranked that the Lua side names too, every row's key
  /// when nil, the launcher's leaving out a row with no memory key.
  public init(tool: String, source: any ListSource, searcher: Searcher, run: URL, log: URL,
              skip: @escaping (String) -> String?, named: (@Sendable ([Row]) async -> [String])? = nil,
              toldAs: String = "lua", answeredAs: String = "app") {
    self.named = named
    self.toldAs = toldAs
    self.answeredAs = answeredAs
    self.tool = tool
    self.source = source
    self.searcher = searcher
    self.skip = skip
    requestURL = run.appendingPathComponent("\(tool)shadow.json")
    logURL = log.appendingPathComponent("shadow-\(tool).jsonl")
  }

  struct Request {
    var id: Int
    var query: String
    var status: String?
    var keys: [String]
    var claimed = false
  }

  func read() -> Request? {
    guard let data = try? Data(contentsOf: requestURL),
      let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let id = (doc["id"] as? NSNumber)?.intValue,
      let query = doc["query"] as? String
    else { return nil }
    // An empty list reaches here as a JSON object, since Lua cannot tell an empty array from one.
    let keys = (doc["keys"] as? [Any])?.compactMap { $0 as? String } ?? []
    return Request(id: id, query: query, status: doc["status"] as? String, keys: keys)
  }

  /// Compares the request the URL names. A request written since, a newer id, is compared in its
  /// place, since the bridge rewrites one file and the newer answer is the one worth having.
  public func run(id: Int) {
    guard let request = read(), request.id >= id else { return }
    answer(request)
  }

  /// Compares what the Lua side settled on, told over the bridge's socket rather than by a file,
  /// step 2.3, the launcher's.
  public func settled(query: String, keys: [String], status: String?, claimed: Bool) {
    told += 1
    answer(Request(id: told, query: query, status: status, keys: keys, claimed: claimed))
  }

  private func answer(_ request: Request) {
    if let why = skip(request.query) {
      append(["at": Self.now(), "id": request.id, "query": request.query, "skipped": why])
      return
    }
    let source = source, searcher = searcher, named = named
    Task {
      let level = await source.open(query: request.query)
      guard let answer = try? await source.rows(Query(text: request.query, generation: request.id)) else { return }
      let ranked = await searcher.rank(answer, query: request.query, level: level)
      let status = answer.status ?? (ranked.rows.isEmpty ? answer.emptyStatus : nil)
      // A pinned row or one made from the query is the list's own, the `..` row of a browse among
      // them, and the Lua side leaves them out of what it sends too.
      let kept = ranked.rows.filter { !$0.pinned && !$0.fromQuery && !$0.fallback }
      let keys = await named?(kept) ?? kept.map(\.key)
      self.compare(request, keys, status: status)
    }
  }

  private func compare(_ request: Request, _ app: [String], status: String?) {
    let lua = request.keys
    var line: [String: Any] = [
      "at": Self.now(), "id": request.id, "query": request.query,
      "same": lua == app, toldAs: lua.count, answeredAs: app.count,
    ]
    let T = toldAs.prefix(1).uppercased() + toldAs.dropFirst(), A = answeredAs.prefix(1).uppercased() + answeredAs.dropFirst()
    if let s = request.status { line["\(toldAs)Status"] = s }
    if request.claimed { line["claimed"] = true }
    if let status { line["\(answeredAs)Status"] = status }
    if lua != app {
      let shared = min(lua.count, app.count)
      line["firstDiff"] = ((0..<shared).first { lua[$0] != app[$0] } ?? shared) + 1
      let luaSet = Set(lua), appSet = Set(app)
      line["only\(T)"] = Array(lua.filter { !appSet.contains($0) }.prefix(Self.named))
      line["only\(A)"] = Array(app.filter { !luaSet.contains($0) }.prefix(Self.named))
      line["\(toldAs)Top"] = Array(lua.prefix(Self.named))
      line["\(answeredAs)Top"] = Array(app.prefix(Self.named))
    }
    append(line)
  }

  private static func now() -> String { ISO8601DateFormatter().string(from: Date()) }

  private func append(_ line: [String: Any]) {
    guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
    data.append(0x0A)
    try? FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let handle = try? FileHandle(forWritingTo: logURL) {
      defer { try? handle.close() }
      _ = try? handle.seekToEnd()
      try? handle.write(contentsOf: data)
    } else {
      try? data.write(to: logURL)
    }
  }
}

/// The list a person uses, passed through unchanged, each answer it settles on once typing pauses
/// handed to seen, so a shadow compares against the list in use rather than one nobody opens. The
/// launcher's since step 6.1, docs/DESIGN-APP-LAUNCHER.md, since the Lua launcher has not been the
/// one opened since the flip of Hyper and Space on 2026-11-18 and its shadow had stopped being told.
public actor ShadowTee: ListSource {
  public nonisolated let manifest: Manifest
  public nonisolated var runsEveryVerb: Bool { inner.runsEveryVerb }
  private let inner: any ListSource
  private let pause: Duration
  private let seen: @Sendable (String, RowsAnswer, Level) async -> Void
  private var level = Level()
  private var pending: Task<Void, Never>?

  public init(_ inner: any ListSource, pause: Duration = .milliseconds(400),
              seen: @escaping @Sendable (String, RowsAnswer, Level) async -> Void) {
    self.inner = inner
    self.manifest = inner.manifest
    self.pause = pause
    self.seen = seen
  }

  private func settle(_ query: String, _ answer: RowsAnswer) {
    pending?.cancel()
    let pause = pause, seen = seen, level = level
    pending = Task {
      try? await Task.sleep(for: pause)
      guard !Task.isCancelled else { return }
      await seen(query, answer, level)
    }
  }

  public func open(query: String) async -> Level {
    level = await inner.open(query: query)
    return level
  }
  public func rows(_ query: Query) async throws -> RowsAnswer {
    let answer = try await inner.rows(query)
    if !answer.pending { settle(query.text, answer) }
    return answer
  }
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    let answer = try await inner.rowsLanded(query)
    if let answer, !answer.pending { settle(query.text, answer) }
    return answer
  }
  public func choose(_ pick: Pick) async -> [Effect] {
    pending?.cancel()
    return await inner.choose(pick)
  }
  public func run(_ action: String, on pick: Pick) async -> [Effect] { await inner.run(action, on: pick) }
  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    await inner.run(action, on: pick, choice: choice)
  }
  public func actions(on pick: Pick) async -> [String: String]? { await inner.actions(on: pick) }
  public func choices(_ action: String, on pick: Pick) async -> [Choice] { await inner.choices(action, on: pick) }
  public func preview(_ pick: Pick) async -> Preview? { await inner.preview(pick) }
  public func previewLanded(_ pick: Pick) async -> Preview? { await inner.previewLanded(pick) }
  public func prepare() async -> RowsAnswer? { await inner.prepare() }
  public func applies(_ gate: String, on pick: Pick) async -> Bool { await inner.applies(gate, on: pick) }
  public func label(_ verb: String, on pick: Pick) async -> String? { await inner.label(verb, on: pick) }
  public func pushed(_ token: String) async -> (any ListSource)? { await inner.pushed(token) }
  public func back() async -> Bool { await inner.back() }
  public func positioned(frame: ScreenRect?, pane: ScreenRect?) async { await inner.positioned(frame: frame, pane: pane) }
  public func highlighted(_ pick: Pick?) async { await inner.highlighted(pick) }
  public func close() async {
    await inner.close()
  }
}
