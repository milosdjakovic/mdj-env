// The launcher's two memories kept in the app, step 9.2b3a of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-ALONE.md: the recency timeline, host/launcher's _promote, and what each query has
// come to mean, lib/queryassoc.lua. Both are ports held to test/fixtures/launcher/memory.json, which
// the real Lua recorded, so the app orders the catalog as Hammerspoon's launcher does once it keeps
// them itself. Pure but for load and save, so the fixture drives it with no app.
//
// One difference from the Lua store, on purpose. The Lua store cuts a query's prefixes by bytes, so
// a query with a letter outside ASCII can be stored cut inside that letter, which is no string here.
// Such a spelling is left out. The bridge already leaves it out of what it sends, serve.lua's
// memoryOut, and the app looks a query up at letter boundaries only, so no lookup ever reads it.

import Foundation
import OlmBridge
import OlmSearch

public struct QueryAssoc: Sendable, Equatable {
  public struct Record: Sendable, Equatable, Codable {
    public var v: Double
    public var k: Int
  }
  public struct Entry: Sendable, Equatable, Codable {
    public var lead: String?
    public var n: Int
    public var s: [String: Record]
  }
  public struct Policy: Sendable, Equatable {
    public var decay = 0.80
    public var margin = 0.6
    public var floor = 0.05
    public var maxQueries = 400
    public var minPrefix = 2
    public var maxPrefix = 12
    public init(decay: Double = 0.80, margin: Double = 0.6) {
      self.decay = decay
      self.margin = margin
    }
  }

  public var store: [String: Entry] = [:]
  public var policy: Policy

  public init(policy: Policy = Policy(), store: [String: Entry] = [:]) {
    self.policy = policy
    self.store = store
  }

  func value(_ rec: Record, _ n: Int) -> Double {
    let age = n - rec.k
    if age <= 0 { return rec.v }
    return rec.v * pow(policy.decay, Double(age))
  }

  /// Every spelling a pick is recorded against, queryassoc's spellings, by bytes.
  func spellings(_ q: [UInt8]) -> [String] {
    var out: [[UInt8]] = []
    let len = q.count
    let from = len >= policy.minPrefix ? policy.minPrefix : len
    if from >= 1 { for i in from...min(len, policy.maxPrefix) where i >= 1 { out.append(Array(q[0..<i])) } }
    if len > policy.maxPrefix { out.append(q) }
    return out.compactMap { String(bytes: $0, encoding: .utf8) }
  }

  mutating func bump(_ query: String, _ key: String) {
    var e = store[query] ?? Entry(lead: nil, n: 0, s: [:])
    let n = e.n + 1
    e.n = n
    var rec: Record
    if let old = e.s[key] { rec = Record(v: value(old, n) + 1, k: n) } else { rec = Record(v: 1, k: n) }
    e.s[key] = rec
    for (other, r) in e.s where other != key && value(r, n) < policy.floor { e.s[other] = nil }
    if let lead = e.lead, let leader = e.s[lead] {
      if lead != key && rec.v > value(leader, n) + policy.margin { e.lead = key }
    } else {
      e.lead = key
    }
    store[query] = e
  }

  mutating func trim() {
    guard store.count > policy.maxQueries else { return }
    let ranked = store.map { query, e -> (String, Double) in
      (query, e.s.values.reduce(0) { max($0, value($1, e.n)) })
    }.sorted { a, b in a.1 != b.1 ? a.1 > b.1 : a.0 < b.0 }
    for (query, _) in ranked.dropFirst(policy.maxQueries) { store[query] = nil }
  }

  /// A pick of key made under query, queryassoc's note.
  public mutating func note(_ query: String, _ key: String) {
    guard !query.isEmpty, !key.isEmpty else { return }
    for spelling in spellings(QueryMemory.lowered(query)) { bump(spelling, key) }
    trim()
  }

  /// Every query held, sorted by bytes as Lua's table.sort compares strings.
  public func queries() -> [String] { store.keys.sorted { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) } }

  /// The keys remembered for the query or its longest held prefix, the leader first, queryassoc's orderFor.
  public func orderFor(_ query: String) -> [String] {
    guard !query.isEmpty else { return [] }
    let q = QueryMemory.lowered(query)
    var i = q.count
    var found: Entry?
    while i >= 1 {
      if let p = String(bytes: q[0..<i], encoding: .utf8), let e = store[p] {
        found = e
        break
      }
      i -= 1
    }
    guard let e = found else { return [] }
    let ranked = e.s.map { ($0.key, value($0.value, e.n)) }.sorted { a, b in
      a.1 != b.1 ? a.1 > b.1 : Array(a.0.utf8).lexicographicallyPrecedes(Array(b.0.utf8))
    }
    var out = ranked.map(\.0).filter { $0 != e.lead }
    if let lead = e.lead { out.insert(lead, at: 0) }
    return out
  }

  /// The memory as the app's catalog reads it, every query's order with the keys whose kind ignores
  /// usage left out, host/launcher's memory().
  public func memory(usageFree: Set<String>) -> [String: [String]] {
    var out: [String: [String]] = [:]
    for query in queries() {
      let order = orderFor(query).filter { !usageFree.contains($0) }
      if !order.isEmpty { out[query] = order }
    }
    return out
  }
}

/// The recency timeline, host/launcher's _promote, the most recent first, at most fifty.
public struct Recency: Sendable, Equatable {
  public static let max = 50
  public var keys: [String]
  public init(_ keys: [String] = []) { self.keys = keys }
  public mutating func promote(_ key: String, selfKey: String?) {
    guard key != selfKey else { return }
    keys.removeAll { $0 == key }
    keys.insert(key, at: 0)
    if keys.count > Self.max { keys.removeLast(keys.count - Self.max) }
  }
}

/// Both memories in one file of the app's own, ~/.olm/state/launcher-memory.json.
public struct LauncherMemory: Sendable, Equatable {
  public var assoc: QueryAssoc
  public var recency: Recency

  public init(assoc: QueryAssoc = QueryAssoc(), recency: Recency = Recency()) {
    self.assoc = assoc
    self.recency = recency
  }

  struct Disk: Codable {
    var version: Int
    var recency: [String]
    var queries: [String: QueryAssoc.Entry]
  }

  public static func load(_ url: URL, policy: QueryAssoc.Policy = .init()) -> LauncherMemory? {
    guard let data = try? Data(contentsOf: url), let disk = try? JSONDecoder().decode(Disk.self, from: data),
      disk.version == 1 else { return nil }
    return LauncherMemory(assoc: QueryAssoc(policy: policy, store: disk.queries), recency: Recency(disk.recency))
  }

  public func save(_ url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys]
    try enc.encode(Disk(version: 1, recency: recency.keys, queries: assoc.store)).write(to: url, options: .atomic)
  }

  /// Seeded once from Hammerspoon's store as the bridge's memoryStore answers it, exactly, so the
  /// app's memory goes on from where Hammerspoon's stands. nil for an answer with no queries table.
  public static func seeded(store answer: JSON, policy: QueryAssoc.Policy = .init()) -> LauncherMemory? {
    // An empty table crosses as an empty array.
    guard let queries = answer["queries"].object ?? (answer["queries"].array?.isEmpty == true ? [:] : nil) else { return nil }
    var assoc = QueryAssoc(policy: policy)
    for (query, e) in queries {
      var s: [String: QueryAssoc.Record] = [:]
      for (key, r) in e["s"].object ?? [:] {
        if let v = r["v"].number, let k = r["k"].number { s[key] = QueryAssoc.Record(v: v, k: Int(k)) }
      }
      guard !s.isEmpty else { continue }
      let lead = e["lead"].string.flatMap { s[$0] != nil ? $0 : nil }
      assoc.store[query] = QueryAssoc.Entry(lead: lead, n: Int(e["n"].number ?? 0), s: s)
    }
    let recency = (answer["recency"].array ?? []).compactMap(\.string)
    return LauncherMemory(assoc: assoc, recency: Recency(Array(recency.prefix(Recency.max))))
  }
}
