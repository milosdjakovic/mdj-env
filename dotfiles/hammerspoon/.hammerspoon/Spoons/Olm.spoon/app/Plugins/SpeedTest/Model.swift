// Speed Test's pure half, the port of plugins/speedtest/model.lua, step 7.7a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SPEEDTEST.md, held to test/fixtures/speedtest/model.json.
// Every rule's reason is written in the Lua. Text is compared byte for byte, so case and space are
// read as Lua reads them, ASCII only.

import Foundation

/// The run settings, each nil where nothing says, as the Lua's table holds them.
public struct STSettings: Sendable, Equatable {
  public var direction: String?
  public var sequential: Bool?
  public var maxSeconds: Int?
  public var proto: String?
  public var privateRelay: Bool?
  public var cap: Int?

  public init(direction: String? = nil, sequential: Bool? = nil, maxSeconds: Int? = nil, proto: String? = nil,
              privateRelay: Bool? = nil, cap: Int? = nil) {
    self.direction = direction
    self.sequential = sequential
    self.maxSeconds = maxSeconds
    self.proto = proto
    self.privateRelay = privateRelay
    self.cap = cap
  }

  /// Read from the file's settings table, a key of the wrong type left out.
  public init(json: [String: Any]?) {
    let j = json ?? [:]
    direction = j["direction"] as? String
    sequential = STJSON.bool(j["sequential"])
    maxSeconds = STJSON.int(j["maxSeconds"])
    proto = j["protocol"] as? String
    privateRelay = STJSON.bool(j["privateRelay"])
    cap = STJSON.int(j["cap"])
  }

  public var json: [String: Any] {
    var d: [String: Any] = [:]
    if let direction { d["direction"] = direction }
    if let sequential { d["sequential"] = sequential }
    if let maxSeconds { d["maxSeconds"] = maxSeconds }
    if let proto { d["protocol"] = proto }
    if let privateRelay { d["privateRelay"] = privateRelay }
    if let cap { d["cap"] = cap }
    return d
  }
}

public struct STLat: Sendable, Equatable {
  public var min, med, p95, max: Double?
}

public struct STCurve: Sendable, Equatable {
  public var down, up, rpm: [Double]?
}

/// One run kept, the Lua record.
public struct STRecord: Sendable, Equatable {
  public var at: Int?
  public var net, label, kind, iface: String?
  public var down, up, rpm, idleMs: Double?
  public var lat: STLat?
  public var strip: [Double]?
  public var curve: STCurve?
  public var proto, l4s, proxied, endpoint: String?
  public var secs: Double?
  public var direction: String?
  public var sequential: Bool?

  public init() {}

  public init(json j: [String: Any]) {
    at = STJSON.int(j["at"])
    net = j["net"] as? String
    label = j["label"] as? String
    kind = j["kind"] as? String
    iface = j["iface"] as? String
    down = STJSON.num(j["down"])
    up = STJSON.num(j["up"])
    rpm = STJSON.num(j["rpm"])
    idleMs = STJSON.num(j["idleMs"])
    if let l = j["lat"] as? [String: Any] {
      lat = STLat(min: STJSON.num(l["min"]), med: STJSON.num(l["med"]), p95: STJSON.num(l["p95"]), max: STJSON.num(l["max"]))
    }
    strip = STJSON.nums(j["strip"])
    if let c = j["curve"] as? [String: Any] {
      curve = STCurve(down: STJSON.nums(c["down"]), up: STJSON.nums(c["up"]), rpm: STJSON.nums(c["rpm"]))
    } else if let c = j["curve"] as? [Any], c.isEmpty {
      curve = STCurve()
    }
    proto = j["proto"] as? String
    l4s = j["l4s"] as? String
    proxied = j["proxied"] as? String
    endpoint = j["endpoint"] as? String
    secs = STJSON.num(j["secs"])
    direction = j["direction"] as? String
    sequential = STJSON.bool(j["sequential"])
  }

  public var json: [String: Any] {
    var d: [String: Any] = [:]
    if let at { d["at"] = at }
    for (k, v) in [("net", net), ("label", label), ("kind", kind), ("iface", iface), ("proto", proto), ("l4s", l4s),
                   ("proxied", proxied), ("endpoint", endpoint), ("direction", direction)] {
      if let v { d[k] = v }
    }
    for (k, v) in [("down", down), ("up", up), ("rpm", rpm), ("idleMs", idleMs), ("secs", secs)] {
      if let v { d[k] = STJSON.out(v) }
    }
    if let lat {
      var l: [String: Any] = [:]
      for (k, v) in [("min", lat.min), ("med", lat.med), ("p95", lat.p95), ("max", lat.max)] { if let v { l[k] = STJSON.out(v) } }
      d["lat"] = l
    }
    if let strip { d["strip"] = strip.map(STJSON.out) }
    if let curve {
      var c: [String: Any] = [:]
      for (k, v) in [("down", curve.down), ("up", curve.up), ("rpm", curve.rpm)] { if let v { c[k] = v.map(STJSON.out) } }
      d["curve"] = c
    }
    if let sequential { d["sequential"] = sequential }
    return d
  }
}

/// Which network this is, util.currentNetwork's answer.
public struct STNetwork: Sendable, Equatable {
  public var id: String
  public var label: String
  public var kind: String
  public var iface: String?
  public var named: Bool

  public init(id: String, label: String, kind: String = "none", iface: String? = nil, named: Bool) {
    self.id = id
    self.label = label
    self.kind = kind
    self.iface = iface
    self.named = named
  }
}

/// What the system answered about the primary interface, model.network's found.
public struct STFound: Sendable, Equatable {
  public var iface: String
  public var wifi: Bool
  public var profile: String?
  public var ssid: String?

  public init(iface: String, wifi: Bool, profile: String? = nil, ssid: String? = nil) {
    self.iface = iface
    self.wifi = wifi
    self.profile = profile
    self.ssid = ssid
  }
}

/// One live reading from the tool's progress line, in Mbps and RPM.
public struct STSample: Sendable, Equatable {
  public var down, up: Double
  public var rpm: Double?
  public init(down: Double, up: Double, rpm: Double?) {
    self.down = down
    self.up = up
    self.rpm = rpm
  }
}

public struct STNetworkEntry: Sendable, Equatable {
  public var id: String
  public var label: String?
  public var kind: String?
  public var count: Int
  public var latest: Int
}

/// What choosing a row reads, the Lua row's item.
public struct STItem: Sendable, Equatable {
  public var act: String
  public var pane: String
  public var rid: Int?
  public var help: String?
  public var netId: String?
  public var name: String?
}

public struct STRow: Sendable, Equatable {
  public var title: String
  public var subTitle: String?
  public var icon: String
  public var item: STItem
  public var enabled: Bool
  public var key: String
}

public struct STChoice: Sendable, Equatable {
  public var ref: String
  public var title: String
  public var subtitle: String?
  public var current: Bool
}

public enum STValue: Sendable, Equatable {
  case text(String), flag(Bool), number(Int)
}

/// One item of a page section, model.lua's page.
public indirect enum STPageItem: Sendable, Equatable {
  case heading(String, facts: String?)
  case figures(down: String?, up: String?)
  case title(String, muted: Bool)
  case body(String)
  case meta(String)
  case paragraph(String)
  case curve([Double], color: String, height: Double)
  case bars([Double], color: String, height: Double, mark: Bool)
  case stack([STPageItem])
  case spacer
}

/// A page, sections set the gap m apart, each a list of items set the gap xs apart.
public typealias STPage = [[STPageItem]]

/// What every row the model builds reads, model.lua's ctx.
public struct STContext: Sendable {
  public var available = true
  public var running = false
  public var live = true
  public var elapsed = 0
  public var latest: STSample?
  public var lastReason: String?
  public var settings = STSettings()
  public var net = STNetwork(id: "none", label: "No network", named: false)
  public var names: [String: String] = [:]
  public var runs: [STRecord] = []
  public var now = 0
  public var stamp: @Sendable (Int) -> String = { _ in "" }

  public init() {}
}

enum STJSON {
  static func num(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }
  static func int(_ v: Any?) -> Int? { num(v).map { Int($0) } }
  static func bool(_ v: Any?) -> Bool? {
    guard let n = v as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return nil }
    return n.boolValue
  }
  static func nums(_ v: Any?) -> [Double]? {
    guard let list = v as? [Any] else { return nil }
    return list.compactMap { num($0) }
  }
  /// A whole number written as one, as Lua's encoder writes it.
  static func out(_ v: Double) -> Any {
    if v == v.rounded(), abs(v) < 9e15 { return Int(v) }
    return v
  }
}

public enum STModel {
  // MARK: Figures

  public static func mbps(_ bits: Double?) -> Double? { bits.map { $0 / 1_000_000 } }

  public static func rate(_ bits: Double?) -> String? {
    guard let m = mbps(bits) else { return nil }
    return m >= 100 ? String(format: "%.0f", m) : String(format: "%.1f", m)
  }

  public static func mbpsText(_ v: Double) -> String { v >= 100 ? String(format: "%.0f", v) : String(format: "%.1f", v) }

  public static func rating(_ rpm: Double?) -> String? {
    guard let rpm else { return nil }
    if rpm < 100 { return "Low" }
    if rpm < 450 { return "Medium" }
    return "High"
  }

  public static func loadedMs(_ rpm: Double?) -> Double? {
    guard let rpm, rpm > 0 else { return nil }
    return 60000 / rpm
  }

  public static func percentile(_ sorted: [Double], _ p: Double) -> Double? {
    let n = sorted.count
    guard n > 0 else { return nil }
    let idx = Swift.min(Swift.max(Int((p * Double(n)).rounded(.up)), 1), n)
    return sorted[idx - 1]
  }

  public static func summarise(_ samples: [Double]?) -> STLat? {
    guard let samples, !samples.isEmpty else { return nil }
    let s = samples.sorted()
    return STLat(min: s.first, med: percentile(s, 0.5), p95: percentile(s, 0.95), max: s.last)
  }

  public static func downsample(_ samples: [Double]?, _ buckets: Int) -> [Double]? {
    guard let samples, !samples.isEmpty else { return nil }
    let n = samples.count
    if n <= buckets { return samples }
    return (1...buckets).map { b in
      let from = (b - 1) * n / buckets + 1
      var to = b * n / buckets
      if to < from { to = from }
      let slice = samples[(from - 1)...(to - 1)]
      return slice.reduce(0, +) / Double(slice.count)
    }
  }

  public static func median(_ values: [Double]) -> Double? { summarise(values)?.med }

  public static func peak(_ values: [Double]?) -> Double { (values ?? []).max() ?? 0 }

  // MARK: Time

  public static func relative(_ at: Int?, now: Int, stamp: (Int) -> String) -> String {
    guard let at else { return "" }
    let delta = now - at
    if delta < 45 { return "just now" }
    if delta < 90 { return "a minute ago" }
    let minutes = Int((Double(delta) / 60).rounded(.down))
    if minutes == 1 { return "a minute ago" }
    if minutes < 60 { return "\(minutes) minutes ago" }
    let hours = Int((Double(delta) / 3600).rounded(.down))
    if hours < 24 { return hours == 1 ? "an hour ago" : "\(hours) hours ago" }
    let days = Int((Double(delta) / 86400).rounded(.down))
    if days == 1 { return "yesterday" }
    if days < 7 { return "\(days) days ago" }
    return stamp(at)
  }

  // MARK: Settings

  public static let defaults = STSettings(direction: "both", sequential: true, maxSeconds: 10, proto: "auto",
    privateRelay: false, cap: 50)

  public static func settings(_ saved: STSettings?) -> STSettings {
    let s = saved ?? STSettings()
    let d = defaults
    return STSettings(direction: s.direction ?? d.direction, sequential: s.sequential ?? d.sequential,
      maxSeconds: s.maxSeconds ?? d.maxSeconds, proto: s.proto ?? d.proto,
      privateRelay: s.privateRelay ?? d.privateRelay, cap: s.cap ?? d.cap)
  }

  static let settingKeys = ["direction", "sequential", "maxSeconds", "protocol", "privateRelay", "cap"]
  public static func ownsSetting(_ key: String) -> Bool { settingKeys.contains(key) }

  public static func describeRun(_ s: STSettings) -> String {
    var parts: [String] = []
    switch s.direction {
    case "down": parts.append("download only")
    case "up": parts.append("upload only")
    default: parts.append("both directions")
    }
    if s.sequential == true { parts.append("one at a time") }
    if let p = s.proto, p != "auto" { parts.append(p) }
    if s.privateRelay == true { parts.append("private relay") }
    parts.append("\(s.maxSeconds ?? 20)s")
    return parts.joined(separator: ", ")
  }

  static let protocolWords = ["auto": "Automatic", "h3": "HTTP/3", "h2": "HTTP/2", "noL4S": "Without L4S"]

  struct Verb: Sendable {
    let key: String
    let ring: [STValue]
    let fallback: STValue?
    let bool: Bool
    let word: @Sendable (STValue) -> String
    let sub: (@Sendable (STValue) -> String?)?
  }

  static func text(_ v: STValue) -> String {
    switch v {
    case .text(let s): return s
    case .flag(let b): return b ? "true" : "false"
    case .number(let n): return String(n)
    }
  }

  static let verbs: [String: Verb] = [
    "setDirection": Verb(key: "direction", ring: [.text("both"), .text("down"), .text("up")], fallback: .text("both"),
      bool: false, word: { v in
        if v == .text("down") { return "Download only" }
        if v == .text("up") { return "Upload only" }
        return "Both directions"
      }, sub: nil),
    "setMeasurement": Verb(key: "sequential", ring: [.flag(false), .flag(true)], fallback: nil, bool: true,
      word: { $0 == .flag(true) ? "One direction at a time" : "Both at once" },
      sub: { $0 == .flag(true) ? "closer to capacity" : "like real use" }),
    "setRuntime": Verb(key: "maxSeconds", ring: [.number(10), .number(20), .number(30)], fallback: .number(20), bool: false,
      word: { "\(text($0)) seconds" }, sub: { $0 == .number(10) ? "noisier" : nil }),
    "setProtocol": Verb(key: "protocol", ring: [.text("auto"), .text("h3"), .text("h2"), .text("noL4S")],
      fallback: .text("auto"), bool: false, word: { protocolWords[text($0)] ?? text($0) }, sub: nil),
    "setRelay": Verb(key: "privateRelay", ring: [.flag(false), .flag(true)], fallback: nil, bool: true,
      word: { $0 == .flag(true) ? "Through the relay" : "Directly" }, sub: nil),
    "setCap": Verb(key: "cap", ring: [.number(25), .number(50), .number(200)], fallback: nil, bool: false,
      word: { "\(text($0)) runs" }, sub: nil),
  ]

  static func value(_ s: STSettings, _ key: String) -> STValue? {
    switch key {
    case "direction": return s.direction.map { .text($0) }
    case "sequential": return s.sequential.map { .flag($0) }
    case "maxSeconds": return s.maxSeconds.map { .number($0) }
    case "protocol": return s.proto.map { .text($0) }
    case "privateRelay": return s.privateRelay.map { .flag($0) }
    case "cap": return s.cap.map { .number($0) }
    default: return nil
    }
  }

  public static func choices(_ verb: String, _ s: STSettings) -> [STChoice] {
    guard let v = verbs[verb] else { return [] }
    var current = value(s, v.key)
    if v.bool { current = .flag(current == .flag(true)) } else if current == nil { current = v.fallback }
    return v.ring.map { STChoice(ref: text($0), title: v.word($0), subtitle: v.sub?($0), current: $0 == current) }
  }

  /// The setting's key and the value a choice stands for, nil for one not offered.
  public static func choiceValue(_ verb: String, _ ref: String) -> (key: String, value: STValue)? {
    guard let v = verbs[verb], let value = v.ring.first(where: { text($0) == ref }) else { return nil }
    return (v.key, value)
  }

  /// The settings with one changed.
  public static func setting(_ s: STSettings, _ key: String, _ v: STValue) -> STSettings {
    var s = s
    switch (key, v) {
    case ("direction", .text(let t)): s.direction = t
    case ("sequential", .flag(let b)): s.sequential = b
    case ("maxSeconds", .number(let n)): s.maxSeconds = n
    case ("protocol", .text(let t)): s.proto = t
    case ("privateRelay", .flag(let b)): s.privateRelay = b
    case ("cap", .number(let n)): s.cap = n
    default: break
    }
    return s
  }

  // MARK: Names

  static let luaSpace: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0B, 0x0C, 0x0D]
  static func visible(_ t: String?) -> Bool { t.map { $0.utf8.contains { !luaSpace.contains($0) } } ?? false }

  public static func nameOf(_ names: [String: String], _ netId: String?) -> String? {
    guard let netId, let name = names[netId], visible(name) else { return nil }
    return name
  }

  public static func label(_ names: [String: String], _ netId: String?, _ fallback: String?) -> String {
    nameOf(names, netId) ?? fallback ?? "Unknown network"
  }

  public static func network(_ found: STFound?) -> STNetwork {
    guard let found else { return STNetwork(id: "none", label: "No network", kind: "none", named: false) }
    let iface = found.iface
    guard found.wifi else { return STNetwork(id: "iface:" + iface, label: iface, kind: "wired", iface: iface, named: true) }
    let ssid = visible(found.ssid) ? found.ssid : nil
    let label = ssid ?? found.profile.map { "Wi-Fi " + String(decoding: $0.utf8.prefix(4), as: UTF8.self) } ?? "Wi-Fi"
    return STNetwork(id: found.profile.map { "wifi:" + $0 } ?? "iface:" + iface, label: label, kind: "wifi",
      iface: iface, named: ssid != nil)
  }

  // MARK: The history

  static func newest(_ a: STRecord, _ b: STRecord) -> Bool {
    let x = a.at ?? 0, y = b.at ?? 0
    if x != y { return x > y }
    return bytesLess(a.net ?? "", b.net ?? "")
  }

  static func bytesLess(_ a: String, _ b: String) -> Bool { Array(a.utf8).lexicographicallyPrecedes(Array(b.utf8)) }

  public static func add(_ runs: [STRecord], _ record: STRecord, cap: Int) -> [STRecord] {
    var seen: [String: Int] = [:]
    return (runs + [record]).sorted(by: newest).filter { r in
      let net = r.net ?? "unknown"
      seen[net, default: 0] += 1
      return seen[net]! <= cap
    }
  }

  public static func forNetwork(_ runs: [STRecord], _ netId: String?) -> [STRecord] {
    runs.filter { $0.net == netId }.sorted(by: newest)
  }

  public static func byId(_ runs: [STRecord], _ at: Int?) -> STRecord? {
    guard let at else { return nil }
    return runs.first { $0.at == at }
  }

  public static func networks(_ runs: [STRecord]) -> [STNetworkEntry] {
    var order: [STNetworkEntry] = []
    var index: [String: Int] = [:]
    for r in runs {
      let net = r.net ?? "unknown"
      if index[net] == nil {
        index[net] = order.count
        order.append(STNetworkEntry(id: net, label: r.label, kind: r.kind, count: 0, latest: 0))
      }
      let i = index[net]!
      order[i].count += 1
      if (r.at ?? 0) > order[i].latest {
        order[i].latest = r.at ?? 0
        order[i].label = r.label ?? order[i].label
      }
    }
    return order.sorted { $0.latest != $1.latest ? $0.latest > $1.latest : bytesLess($0.id, $1.id) }
  }

  public static func clear(_ runs: [STRecord], _ netId: String?) -> [STRecord] {
    guard let netId else { return [] }
    return runs.filter { $0.net != netId }
  }

  // MARK: The tool

  static let progress = try! NSRegularExpression(pattern:
    "Downlink:[ \\t\\n\\r\\x0B\\x0C]*([0-9.]+)[ \\t\\n\\r\\x0B\\x0C]*Mbps,[ \\t\\n\\r\\x0B\\x0C]*([0-9]+)[ \\t\\n\\r\\x0B\\x0C]*RPM[ \\t\\n\\r\\x0B\\x0C]*-[ \\t\\n\\r\\x0B\\x0C]*Uplink:[ \\t\\n\\r\\x0B\\x0C]*([0-9.]+)[ \\t\\n\\r\\x0B\\x0C]*Mbps,[ \\t\\n\\r\\x0B\\x0C]*([0-9]+)[ \\t\\n\\r\\x0B\\x0C]*RPM")

  public static func readProgress(_ chunk: String?) -> [STSample] {
    guard let chunk else { return [] }
    let ns = chunk as NSString
    return progress.matches(in: chunk, range: NSRange(location: 0, length: ns.length)).map { m in
      func n(_ i: Int) -> Double { Double(ns.substring(with: m.range(at: i))) ?? 0 }
      return STSample(down: n(1), up: n(3), rpm: Swift.max(n(2), n(4)))
    }
  }

  public static func args(_ s: STSettings, outPath: String) -> [String] {
    var a = ["-c" + outPath, "-M", String(s.maxSeconds ?? 10)]
    if s.sequential == true { a.append("-s") }
    if s.direction == "down" { a.append("-u") }
    if s.direction == "up" { a.append("-d") }
    if let p = s.proto, p != "auto" { a += ["-f", p] }
    if s.privateRelay == true { a.append("-p") }
    return a
  }

  static func dominant(_ counted: Any?) -> String? {
    guard let counted = counted as? [String: Any] else { return nil }
    var best: String?, bestCount = -Double.infinity
    for (key, count) in counted {
      guard let c = STJSON.num(count) else { continue }
      if c > bestCount || (c == bestCount && bytesLess(key, best ?? "")) {
        best = key
        bestCount = c
      }
    }
    return best
  }

  static func shortEndpoint(_ host: Any?) -> String? {
    guard let host = host as? String else { return nil }
    let head = host.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? host
    return head.isEmpty ? host : head
  }

  static func loadedSamples(_ p: [String: Any]) -> [Double]? {
    func list(_ k: String) -> [Double]? { STJSON.nums(p[k]).flatMap { $0.isEmpty ? nil : $0 } }
    if let l = list("lud_foreign_h2_req_resp") { return l }
    let fd = list("lud_foreign_dl_h2_req_resp"), fu = list("lud_foreign_ul_h2_req_resp")
    if fd != nil || fu != nil { return (fd ?? []) + (fu ?? []) }
    if let l = list("lud_self_h2_req_resp") { return l }
    let sd = list("lud_self_dl_h2_req_resp"), su = list("lud_self_ul_h2_req_resp")
    if sd != nil || su != nil { return (sd ?? []) + (su ?? []) }
    return nil
  }

  static func rpmOf(_ p: [String: Any]) -> Double? {
    if let r = STJSON.num(p["responsiveness"]) { return r }
    let dl = STJSON.num(p["dl_responsiveness"]), ul = STJSON.num(p["ul_responsiveness"])
    guard dl != nil || ul != nil else { return nil }
    return (Swift.min(dl ?? ul!, ul ?? dl!) + 0.5).rounded(.down)
  }

  static func secsOf(_ p: [String: Any]) -> Double? {
    let dl = STJSON.num(p["dl_phase_duration"]), ul = STJSON.num(p["ul_phase_duration"])
    guard dl != nil || ul != nil else { return nil }
    return (dl ?? 0) + (ul ?? 0)
  }

  public static let curvePoints = 40

  static func curveOf(_ trail: [STSample]?) -> STCurve? {
    guard let trail, !trail.isEmpty else { return nil }
    return STCurve(down: downsample(trail.map(\.down), curvePoints), up: downsample(trail.map(\.up), curvePoints),
      rpm: downsample(trail.map { $0.rpm ?? 0 }, curvePoints))
  }

  public enum Parsed: Equatable { case record(STRecord), why(String) }

  /// A finished run's record from the tool's JSON decoded, nil where it could not be read.
  public static func parse(_ parsed: [String: Any]?, net: STNetwork, settings: STSettings, trail: [STSample]?, at: Int) -> Parsed {
    guard let p = parsed else { return .why("the tool wrote something this could not read") }
    guard p["dl_throughput"] != nil || p["ul_throughput"] != nil else {
      return .why("the run finished without measuring anything")
    }
    let other = p["other"] as? [String: Any] ?? [:]
    let latency = loadedSamples(p)
    var r = STRecord()
    r.at = at
    r.net = net.id
    r.label = net.label
    r.kind = dominant(other["interface-type"]) ?? net.kind
    r.iface = p["interface_name"] as? String ?? net.iface
    r.down = STJSON.num(p["dl_throughput"])
    r.up = STJSON.num(p["ul_throughput"])
    r.rpm = rpmOf(p)
    r.idleMs = STJSON.num(p["base_rtt"])
    r.lat = summarise(latency)
    r.strip = downsample(latency, 12)
    r.curve = curveOf(trail)
    r.proto = dominant(other["protocols_seen"])
    r.l4s = dominant(other["l4s_enablement"])
    r.proxied = dominant(other["proxy_state"])
    r.endpoint = shortEndpoint(p["test_endpoint"])
    r.secs = secsOf(p)
    r.direction = settings.direction
    r.sequential = settings.sequential == true
    return .record(r)
  }

  // MARK: Rows

  static func row(_ title: String, _ sub: String?, _ icon: String, _ item: STItem, _ enabled: Bool, _ key: String) -> STRow {
    STRow(title: title, subTitle: sub, icon: icon, item: item, enabled: enabled, key: key)
  }

  static func item(_ act: String, _ pane: String, rid: Int? = nil, help: String? = nil, netId: String? = nil,
                   name: String? = nil) -> STItem {
    STItem(act: act, pane: pane, rid: rid, help: help, netId: netId, name: name)
  }

  public static func backRow() -> STRow { row("Back", nil, "back", item("back", "none"), true, "back") }

  public static func runningSubtitle(elapsed: Int, live: Bool, latest: STSample?) -> String {
    let t = "\(elapsed)s"
    if !live { return "running, \(t), no live figures without script" }
    guard let latest else { return "warming up, \(t)" }
    return String(format: "%.1f down, %.1f up, %.0f RPM, ", latest.down, latest.up, latest.rpm ?? 0) + t
  }

  public static func resultTitle(_ r: STRecord) -> String {
    var parts: [String] = []
    if let d = rate(r.down) { parts.append(d + " down") }
    if let u = rate(r.up) { parts.append(u + " up") }
    if let rpm = r.rpm { parts.append(String(format: "%.0f RPM", rpm)) }
    return parts.isEmpty ? "Nothing measured" : parts.joined(separator: "   ")
  }

  public static func summaryLine(_ r: STRecord, label: String, stamp: (Int) -> String) -> String {
    var parts: [String] = []
    if let d = rate(r.down) { parts.append(d + " Mbps down") }
    if let u = rate(r.up) { parts.append(u + " Mbps up") }
    if let rpm = r.rpm {
      parts.append(String(format: "%.0f RPM", rpm))
      if let l = loadedMs(rpm) { parts.append(String(format: "%.0f ms under load", l)) }
    }
    parts.append(label)
    parts.append(r.at.map(stamp) ?? "")
    return parts.joined(separator: ", ")
  }

  static func resultRow(_ c: STContext, _ r: STRecord) -> STRow {
    let l = label(c.names, r.net, r.label)
    return row(resultTitle(r), relative(r.at, now: c.now, stamp: c.stamp) + ", " + l, "result",
      item("result", "result", rid: r.at), true, "run:" + (r.at.map(String.init) ?? "nil"))
  }

  public static func topRows(_ c: STContext) -> [STRow] {
    var rows: [STRow] = []
    let l = label(c.names, c.net.id, c.net.label)
    if !c.available {
      rows.append(row("networkQuality is not on this Mac", "the tool this measures with ships with macOS", "problem",
        item("none", "help", help: "missing"), false, "missing"))
    } else if c.running {
      rows.append(row("Stop", runningSubtitle(elapsed: c.elapsed, live: c.live, latest: c.latest), "stop",
        item("stop", "running"), true, "stop"))
    } else {
      rows.append(row("Run test", describeRun(c.settings) + ", on " + l, "run", item("run", "trend"), true, "start"))
    }
    if let why = c.lastReason {
      rows.append(row("The last run did not finish", why, "problem", item("none", "none"), false, "failed"))
    }
    let history = forNetwork(c.runs, c.net.id)
    rows += history.map { resultRow(c, $0) }
    if history.isEmpty && c.available {
      rows.append(row("No runs on " + l + " yet", "one reading says little, the second one is where this starts to be useful",
        "empty", item("none", "trend"), false, "none"))
    }
    let nets = networks(c.runs)
    if nets.count > 1 {
      rows.append(row("Other networks", "\(nets.count - 1) more with runs kept", "networks",
        item("networks", "help", help: "networks"), true, "networks"))
    }
    return rows
  }

  public static func networkRows(_ c: STContext) -> [STRow] {
    [backRow()] + networks(c.runs).map { e in
      var sub = "\(e.count)" + (e.count == 1 ? " run, " : " runs, ") + relative(e.latest, now: c.now, stamp: c.stamp)
      if e.id == c.net.id { sub += ", connected now" }
      return row(label(c.names, e.id, e.label), sub, "networks", item("network", "trend", netId: e.id), true, "net:" + e.id)
    }
  }

  public static func networkRunsRows(_ c: STContext, netId: String, label l: String) -> [STRow] {
    let runs = forNetwork(c.runs, netId)
    var rows = [backRow()] + runs.map { resultRow(c, $0) }
    if runs.isEmpty { rows.append(row("Nothing kept for " + l, nil, "empty", item("none", "none"), false, "none")) }
    return rows
  }

  public static let namingPlaceholder = "Type a name for this network"
  public static let placeholder = "Measure this connection"
  public static let networksPlaceholder = "Networks measured from this Mac"

  /// Lua's ^%s*(.-)%s*$, ASCII space only.
  static func trimmed(_ s: String) -> String {
    let b = Array(s.utf8)
    guard let first = b.firstIndex(where: { !luaSpace.contains($0) }),
          let last = b.lastIndex(where: { !luaSpace.contains($0) }) else { return "" }
    return String(decoding: b[first...last], as: UTF8.self)
  }

  public static func namingRows(query: String?, net: STNetwork, names: [String: String]) -> [STRow] {
    var rows = [backRow()]
    let typed = trimmed(query ?? "")
    if !typed.isEmpty {
      rows.append(row("Call it " + typed, "every run already kept here keeps its place", "name",
        item("nameSet", "help", help: "name", name: typed), true, "nameSet"))
    } else {
      rows.append(row("Currently " + label(names, net.id, net.label),
        net.named ? "this is the network's real name" : "macOS is not telling this Mac the real name", "name",
        item("none", "help", help: "name"), false, "current"))
    }
    if nameOf(names, net.id) != nil {
      rows.append(row("Remove the name", "go back to whatever macOS answers", "clear", item("nameClear", "help", help: "name"),
        true, "nameClear"))
    }
    return rows
  }

  // MARK: Words

  public static func help(_ which: String?, app: String) -> (title: String, lines: [String])? {
    switch which {
    case "networks":
      return ("Other networks", [
        "Every network this Mac has measured, each with its own history kept separately.",
        "",
        "A trend drawn across two different networks would be a number about nowhere, which is why they never share a line.",
      ])
    case "name":
      return ("Name This Network", [
        "Wi-Fi network names are a location on modern macOS, so an app is only told one if it holds Location Services permission, and " + app + " has never asked for it. It is not refused outright either, the name simply comes back blank, which is why this shows a made up label instead.",
        "",
        "Nothing is lost by that. Readings are filed against the network profile itself, which needs no permission and does not change, so naming a network here only changes what it is called on screen. Every reading already kept stays exactly where it is.",
        "",
        "Granting " + app + " Location Services in System Settings would make the real names appear on their own.",
      ])
    case "missing":
      return ("Nothing to measure with", [
        "networkQuality ships with macOS and lives in /usr/bin. This Mac answers nothing there.",
        "",
        "The history already kept still opens and still reads.",
      ])
    default: return nil
    }
  }

  public static func nameNote(_ net: STNetwork, names: [String: String], app: String) -> String? {
    if net.named || nameOf(names, net.id) != nil { return nil }
    return "This is a made up label. macOS treats a Wi-Fi name as a location and only tells an app "
      + "that holds Location Services, which " + app + " has never been granted. Readings are filed "
      + "against the network itself rather than its name, so nothing is mixed up by it. Name it "
      + "from the actions pane, or grant the permission and real names appear on their own."
  }

  // MARK: Pages

  public static let graphH = 30.0
  public static let stripH = 22.0

  static func seriesBlock(_ label: String, _ facts: String?, _ graph: STPageItem, _ line: String? = nil) -> [STPageItem] {
    var items: [STPageItem] = [.heading(label, facts: facts), graph]
    if let line { items.append(.meta(line)) }
    return items
  }

  static func throughput(_ down: [Double]?, _ up: [Double]?) -> STPage {
    var page: STPage = []
    if let down, !down.isEmpty {
      page.append(seriesBlock("DOWNLOAD", "Peak " + mbpsText(peak(down)) + " Mbps", .curve(down, color: "primary", height: graphH)))
    }
    if let up, !up.isEmpty {
      page.append(seriesBlock("UPLOAD", "Peak " + mbpsText(peak(up)) + " Mbps", .curve(up, color: "secondary", height: graphH)))
    }
    return page
  }

  static func figures(_ down: String?, _ up: String?) -> STPageItem? {
    down == nil && up == nil ? nil : .figures(down: down, up: up)
  }

  public static func runningPage(samples: [STSample], elapsed: Int, limit: Int, live: Bool) -> STPage {
    let head = STPageItem.heading("MEASURING", facts: "\(elapsed)s of \(limit)s")
    if !live {
      return [[head, .title("Running.", muted: false)],
        [.paragraph("No figures while this runs. The tool only reports progress to a terminal, "
          + "and script, which is what gives it one, is missing from this Mac.")]]
    }
    guard let latest = samples.last else {
      return [[head, .title("Warming up", muted: false)],
        [.paragraph("The first figures land a second or two in, once the flows are open.")]]
    }
    var page: STPage = [[head] + [figures(String(format: "%.1f", latest.down), String(format: "%.1f", latest.up))!]]
    page += throughput(samples.map(\.down), samples.map(\.up))
    let r = rating(latest.rpm)
    if let rpm = latest.rpm, rpm > 0 {
      page.append(seriesBlock("RESPONSIVENESS", r, .curve(samples.map { $0.rpm ?? 0 }, color: "tertiary", height: stripH),
        String(format: "%.0f RPM, %.0f ms under load", rpm, loadedMs(rpm) ?? 0)))
    } else {
      page.append([.heading("RESPONSIVENESS", facts: r), .meta("Not measured yet")])
    }
    page.append([.paragraph("These are live and still settling. The reading that gets "
      + "kept is the tool's own final answer rather than the last of these.")])
    return page
  }

  public static func standing(_ r: STRecord?, _ history: [STRecord]?) -> String? {
    guard let r, let down = r.down, let history else { return nil }
    var better = 0, total = 0
    for o in history where o.at != r.at {
      guard let od = o.down else { continue }
      total += 1
      if down > od { better += 1 }
    }
    return total == 0 ? nil : "Faster than \(better) of the last \(total) runs here"
  }

  static func asciiUpper(_ s: String) -> String {
    String(decoding: s.utf8.map { (0x61...0x7A).contains($0) ? $0 - 32 : $0 }, as: UTF8.self)
  }

  public static func linkLine(_ r: STRecord) -> String {
    let kind = r.kind == "wifi" ? "Wi-Fi" : (r.kind ?? "link")
    let b = Array(kind.utf8)
    var parts = [b.isEmpty ? "" : asciiUpper(String(decoding: b.prefix(1), as: UTF8.self)) + String(decoding: b.dropFirst(), as: UTF8.self)]
    if let i = r.iface { parts.append(i) }
    if let p = r.proto { parts.append(asciiUpper(p)) }
    return parts.joined(separator: ", ")
  }

  public static func stateLine(_ r: STRecord) -> String? {
    var parts: [String] = []
    if let l = r.l4s { parts.append("L4S " + (l == "enabled" ? "on" : "off")) }
    if let p = r.proxied { parts.append(p == "not_proxied" ? "not proxied" : "proxied") }
    return parts.isEmpty ? nil : parts.joined(separator: ", ")
  }

  public static func resultPage(_ r: STRecord, label: String?, history: [STRecord]) -> STPage {
    var page: STPage = [[figures(rate(r.down), rate(r.up)) ?? .title("Nothing measured", muted: true)]]
    page += throughput(r.curve?.down, r.curve?.up)
    if let rpm = r.rpm {
      var detail = [String(format: "%.0f RPM", rpm)]
      if let l = loadedMs(rpm) { detail.append(String(format: "%.0f ms under load", l)) }
      if let idle = r.idleMs { detail.append(String(format: "%.0f ms idle", idle)) }
      page.append([.heading("RESPONSIVENESS", facts: rating(rpm)), .meta(detail.joined(separator: ", "))])
    }
    if let strip = r.strip, let lat = r.lat {
      let range = String(format: "%.0f to %.0f ms", lat.min ?? 0, lat.max ?? 0)
      page.append(seriesBlock("LATENCY UNDER LOAD", range, .curve(strip, color: "tertiary", height: stripH),
        lat.med.map { String(format: "Median %.0f ms, 95th %.0f ms", $0, lat.p95 ?? $0) }))
    }
    var link: [STPageItem] = [.meta(linkLine(r))]
    if let s = stateLine(r) { link.append(.meta(s)) }
    var where_: [String] = []
    if let e = r.endpoint { where_.append(e) }
    if let s = r.secs { where_.append(String(format: "%.0f s", s)) }
    if !where_.isEmpty { link.append(.meta(where_.joined(separator: ", "))) }
    page.append([.heading("LINK", facts: nil), .stack(link)])
    if let place = standing(r, history) {
      page.append([.heading(asciiUpper(label ?? "THIS NETWORK"), facts: nil), .meta(place)])
    }
    return page
  }

  public static func series(_ history: [STRecord], _ field: KeyPath<STRecord, Double?>) -> [Double] {
    history.reversed().compactMap { $0[keyPath: field] }
  }

  static func direction(_ label: String, _ values: [Double], _ color: String) -> [STPageItem] {
    let med = median(values)
    return seriesBlock(label, "Now " + (rate(values.last) ?? "") + ", best " + (rate(peak(values)) ?? "") + " Mbps",
      .bars(values, color: color, height: graphH, mark: true), med.map { "Median " + (rate($0) ?? "") + " Mbps" })
  }

  public static func trendPage(_ history: [STRecord], label: String?, note: String?) -> STPage {
    var page: STPage = [[.heading("TREND", facts: history.isEmpty ? nil : "\(history.count) runs"),
      .body(label ?? "This network")]]
    func addNote() { if let note { page.append([.paragraph(note)]) } }
    if history.isEmpty {
      page.append([.paragraph("No runs on this network yet. One takes about ten "
        + "seconds and draws its own graph while it goes.")])
      addNote()
      return page
    }
    if history.count == 1 {
      let only = history[0]
      page.append([.paragraph("One reading so far, so this is its own shape rather than a trend.")])
      if let shape = only.curve, shape.down != nil || shape.up != nil {
        page += throughput(shape.down, shape.up)
      } else {
        page.append([.heading("THIS READING", facts: (rate(only.down) ?? "?") + " down, " + (rate(only.up) ?? "?") + " up"),
          .paragraph("It was taken before the live figures were kept, so it has no shape of its own. The next one will.")])
      }
      addNote()
      return page
    }
    let downs = series(history, \.down), ups = series(history, \.up), rpms = series(history, \.rpm)
    if !downs.isEmpty { page.append(direction("DOWNLOAD", downs, "primary")) }
    if !ups.isEmpty { page.append(direction("UPLOAD", ups, "secondary")) }
    if !rpms.isEmpty {
      page.append(seriesBlock("RESPONSIVENESS", median(rpms).map { String(format: "Median %.0f RPM", $0) },
        .bars(rpms, color: "tertiary", height: stripH, mark: false)))
    }
    addNote()
    return page
  }

  public static func textPage(_ title: String?, _ lines: [String]) -> STPage {
    [[.heading(asciiUpper(title ?? ""), facts: nil), .stack(lines.map { $0.isEmpty ? .spacer : .paragraph($0) })]]
  }
}
