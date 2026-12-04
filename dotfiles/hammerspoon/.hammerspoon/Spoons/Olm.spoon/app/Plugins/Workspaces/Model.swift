// Workspaces' pure half, docs/DESIGN-APP-WORKSPACES.md, the port of plugins/workspaces/model.lua:
// display roles and their words, what a layout needs and whether that is attached, unit rects,
// landing, pairing, what an apply says per app, every change to the layouts file and every row the
// lists show. No accessibility, no file and no window, so test/fixtures/workspaces/model.json holds
// it to the Lua answers.
//
// The layouts file is worked on as a JSON value, the way the Lua works on its decoded table, so a
// field this side does not know and an entry that is not a layout are carried through every change
// and written back as they were read.
//
// Names compare lowercased byte by byte, the way string.lower and < compare them in Lua, and every
// sort breaks a tie on something unique, so both sides answer one order.

import Foundation

/// A JSON value, what the layouts file holds.
public enum WSValue: Sendable, Equatable {
  case null
  case bool(Bool)
  case number(Double)
  case string(String)
  case array([WSValue])
  case object([String: WSValue])

  public init(_ any: Any?) {
    switch any {
    case nil, is NSNull: self = .null
    case let n as NSNumber:
      self = CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
    case let s as String: self = .string(s)
    case let a as [Any]: self = .array(a.map { WSValue($0) })
    case let d as [String: Any]: self = .object(d.mapValues { WSValue($0) })
    default: self = .null
    }
  }

  /// What JSONSerialization writes, a whole number as an integer so version stays 2.
  public var any: Any {
    switch self {
    case .null: return NSNull()
    case .bool(let b): return b
    case .number(let n):
      if n == n.rounded(), abs(n) < 9_007_199_254_740_992 { return NSNumber(value: Int64(n)) }
      return NSNumber(value: n)
    case .string(let s): return s
    case .array(let a): return a.map(\.any)
    case .object(let o): return o.mapValues(\.any)
    }
  }

  public subscript(key: String) -> WSValue {
    get { if case .object(let o) = self { return o[key] ?? .null }; return .null }
    set {
      guard case .object(var o) = self else { return }
      if newValue == .null { o.removeValue(forKey: key) } else { o[key] = newValue }
      self = .object(o)
    }
  }

  public var string: String? { if case .string(let s) = self { return s }; return nil }
  public var number: Double? { if case .number(let n) = self { return n }; return nil }
  public var array: [WSValue]? { if case .array(let a) = self { return a }; return nil }
  public var isObject: Bool { if case .object = self { return true }; return false }
  /// Lua's truth, everything but nil and false.
  public var truthy: Bool {
    switch self {
    case .null, .bool(false): return false
    default: return true
    }
  }
  /// The length Lua's # gives a list, zero for anything else.
  public var count: Int { array?.count ?? 0 }
}

public struct WSRect: Sendable, Equatable {
  public var x, y, w, h: Double
  public init(x: Double, y: Double, w: Double, h: Double) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }
}

/// A display as the roles read it, its full frame's origin and its id.
public struct WSScreen: Sendable, Equatable {
  public var id: Int
  public var uuid: String?
  public var name: String?
  public var builtin: Bool?
  public var frame: WSRect
  public init(id: Int, uuid: String? = nil, name: String? = nil, builtin: Bool? = nil, frame: WSRect) {
    self.id = id
    self.uuid = uuid
    self.name = name
    self.builtin = builtin
    self.frame = frame
  }
}

public struct WSAttached: Sendable, Equatable {
  public var builtIn: Bool
  public var externals: Int
  public var byRole: [String: Int]
  public init(builtIn: Bool, externals: Int, byRole: [String: Int] = [:]) {
    self.builtIn = builtIn
    self.externals = externals
    self.byRole = byRole
  }
}

public struct WSCounts: Sendable, Equatable {
  public var running: Bool
  public var live, placed, recorded, missing, refused: Int
  /// Whether the apply opened the app itself, step 6.4e, Olm.app's alone.
  public var opened: Bool
  public init(running: Bool, live: Int, placed: Int, recorded: Int, missing: Int = 0, refused: Int = 0, opened: Bool = false) {
    self.running = running
    self.opened = opened
    self.live = live
    self.placed = placed
    self.recorded = recorded
    self.missing = missing
    self.refused = refused
  }
}

/// One app's outcome of an apply, in the layout's own order.
public struct WSApplied: Sendable, Equatable {
  public var bundle: String
  public var name: String
  public var status: String
  public var placed: Int
  public var recorded: Int
  public init(bundle: String, name: String, status: String, placed: Int, recorded: Int) {
    self.bundle = bundle
    self.name = name
    self.status = status
    self.placed = placed
    self.recorded = recorded
  }
}

public struct WSReport: Sendable, Equatable {
  public struct Line: Sendable, Equatable {
    public var bundle: String
    public var label: String
    public var detail: String
    public var dim: Bool
  }
  public var title: String
  public var rows: [Line]
}

/// A layout as the lists read it.
public struct WSSummary: Sendable, Equatable, Identifiable {
  public var id: String
  public var name: String
  public var taken: String?
  public var topology: String
  public var apps: Int
  public var excluded: Int
  public var available: Bool
  public var reason: String?
  public init(id: String, name: String, taken: String?, topology: String, apps: Int, excluded: Int, available: Bool, reason: String?) {
    self.id = id
    self.name = name
    self.taken = taken
    self.topology = topology
    self.apps = apps
    self.excluded = excluded
    self.available = available
    self.reason = reason
  }
}

/// One app of a layout as its list reads it.
public struct WSAppSummary: Sendable, Equatable {
  public var bundle: String?
  public var name: String?
  public var excluded: Bool
  public var windows: Int
  public var displays: String
  public init(bundle: String?, name: String?, excluded: Bool, windows: Int, displays: String) {
    self.bundle = bundle
    self.name = name
    self.excluded = excluded
    self.windows = windows
    self.displays = displays
  }
}

/// What choosing a row does, the Lua row's item.
public enum WSItem: Sendable, Equatable {
  case back, noop, new
  case layout(String)
  case create(String)
  case app(bundle: String?, name: String?, excluded: Bool)
  case include, exclude
  case saveRename(String)
  case apply(String)
}

public struct WSRow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  /// The manifest's icon key, nil on an app row, which wears the app's own icon or the app mark.
  public var icon: String?
  public var bundle: String?
  public var item: WSItem
  public var enabled: Bool
  public var pinned: Bool
  /// Shown under a typed query only when no layout matches, rank.lua's fallback.
  public var fallback: Bool = false
}

public enum WSModel {
  public static let version = 2
  public static let builtinUUID = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
  public static let tolerance = 5.0
  /// Olm's own two processes, never recorded or placed, so a snapshot taken from the launcher does
  /// not record the launcher and an apply does not move it.
  public static let ownBundles: Set<String> = ["org.hammerspoon.Hammerspoon", "local.olm.Olm"]

  public static func recordable(_ bundle: String?) -> Bool {
    guard let bundle, !bundle.isEmpty else { return false }
    return !ownBundles.contains(bundle)
  }

  // MARK: Words

  static func lowerBytes(_ s: String?) -> [UInt8] {
    (s ?? "").utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 }
  }
  static func less(_ a: [UInt8], _ b: [UInt8]) -> Bool { a.lexicographicallyPrecedes(b) }
  static func less(_ a: String?, _ b: String?) -> Bool { less(Array((a ?? "").utf8), Array((b ?? "").utf8)) }

  public static func trim(_ s: String?) -> String {
    let ws: Set<UInt8> = [9, 10, 11, 12, 13, 32]
    let b = Array((s ?? "").utf8)
    guard let first = b.firstIndex(where: { !ws.contains($0) }), let last = b.lastIndex(where: { !ws.contains($0) }) else { return "" }
    return String(decoding: b[first...last], as: UTF8.self)
  }

  static func countLabel(_ n: Int, _ one: String, _ many: String) -> String { "\(n) " + (n == 1 ? one : many) }

  // MARK: Displays and roles

  public static func isBuiltin(uuid: String?, name: String?) -> Bool {
    if uuid == builtinUUID { return true }
    let n = name ?? ""
    return n.contains("Built-in") || n == "Color LCD"
  }

  public static func externalRole(_ i: Int) -> String { i == 1 ? "external" : "external\(i)" }

  /// The number of an external role, "external" being 1, nil for anything else, Lua's
  /// tonumber(role:match("^external(%d+)$")).
  static func externalNumber(_ role: String?, bareIsOne: Bool) -> Int? {
    guard let role, role.hasPrefix("external") else { return nil }
    let rest = role.dropFirst("external".count)
    if rest.isEmpty { return bareIsOne ? 1 : nil }
    guard rest.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else { return nil }
    return Int(rest)
  }

  /// The first built in panel is internal, every other display an external role counted left to
  /// right, then top to bottom, then by id. A screen that knows whether it is built in says so,
  /// which Olm.app reads from CGDisplayIsBuiltin, and one that does not is judged by UUID and name.
  public static func roles(_ screens: [WSScreen]) -> WSAttached {
    var internalScreen: WSScreen?
    var externals: [WSScreen] = []
    for s in screens {
      if internalScreen == nil, s.builtin ?? isBuiltin(uuid: s.uuid, name: s.name) { internalScreen = s } else { externals.append(s) }
    }
    externals.sort { a, b in
      if a.frame.x != b.frame.x { return a.frame.x < b.frame.x }
      if a.frame.y != b.frame.y { return a.frame.y < b.frame.y }
      return less(String(a.id), String(b.id))
    }
    var byRole: [String: Int] = [:]
    if let i = internalScreen { byRole["internal"] = i.id }
    for (i, s) in externals.enumerated() { byRole[externalRole(i + 1)] = s.id }
    return WSAttached(builtIn: internalScreen != nil, externals: externals.count, byRole: byRole)
  }

  public static func topologyLabel(builtIn: Bool, externals n: Int) -> String {
    var ext = ""
    if n == 1 { ext = "one external display" } else if n == 2 { ext = "two external displays" } else if n > 2 { ext = "\(n) external displays" }
    if builtIn && n == 0 { return "the built in display only" }
    if builtIn { return "the built in display and " + ext }
    if n == 0 { return "no display" }
    return ext + ", lid closed"
  }

  static func topologyLabel(_ t: WSValue) -> String {
    topologyLabel(builtIn: t["internal"].truthy, externals: Int(t["externals"].number ?? 0))
  }

  public static func roleLabel(_ role: String?) -> String {
    if role == "internal" { return "the built in display" }
    if role == "external" { return "the external display" }
    if let n = externalNumber(role, bareIsOne: false) {
      let ordinals = ["second", "third", "fourth"]
      let ordinal = n - 2 >= 0 && n - 2 < ordinals.count ? ordinals[n - 2] : "\(n)th"
      return "the \(ordinal) external display"
    }
    return "an unknown display"
  }

  /// Whether every display a layout places a window on is attached, and what is missing.
  public static func availability(_ layout: WSValue, builtIn: Bool, externals attached: Int) -> (available: Bool, reason: String?) {
    var needsInternal = false, externals = 0
    for app in layout["apps"].array ?? [] where !app["excluded"].truthy {
      for w in app["windows"].array ?? [] {
        if w["display"].string == "internal" { needsInternal = true }
        if let n = externalNumber(w["display"].string, bareIsOne: true), n > externals { externals = n }
      }
    }
    if needsInternal && !builtIn { return (false, "needs the built in display") }
    if externals > attached {
      return (false, externals == 1 ? "needs an external display" : "needs \(externals) external displays")
    }
    return (true, nil)
  }

  // MARK: Frames

  public static func round4(_ v: Double) -> Double { (v * 10000 + 0.5).rounded(.down) / 10000 }

  public static func unitRect(_ f: WSRect, in v: WSRect) -> WSRect {
    WSRect(x: round4((f.x - v.x) / v.w), y: round4((f.y - v.y) / v.h), w: round4(f.w / v.w), h: round4(f.h / v.h))
  }

  public static func fromUnit(_ u: WSRect, in v: WSRect) -> WSRect {
    WSRect(x: v.x + u.x * v.w, y: v.y + u.y * v.h, w: u.w * v.w, h: u.h * v.h)
  }

  public static func sameFrame(_ a: WSRect, _ b: WSRect) -> Bool {
    abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance && abs(a.w - b.w) <= tolerance && abs(a.h - b.h) <= tolerance
  }

  public static func screenAt(_ screens: [WSScreen], _ x: Double, _ y: Double) -> Int? {
    screens.first { x >= $0.frame.x && x < $0.frame.x + $0.frame.w && y >= $0.frame.y && y < $0.frame.y + $0.frame.h }?.id
  }

  /// A readback off by more than the tolerance still counts as landed when it landed on the
  /// display that was asked for, since an app with a grid of its own never answers the exact frame.
  public static func landed(_ after: WSRect, wanted: WSRect, screens: [WSScreen]) -> Bool {
    if sameFrame(after, wanted) { return true }
    let w = screenAt(screens, wanted.x + wanted.w / 2, wanted.y + wanted.h / 2)
    let g = screenAt(screens, after.x + after.w / 2, after.y + after.h / 2)
    return w != nil && w == g
  }

  /// The windows of an app a layout can place, a whole unit and a display named.
  public static func recorded(_ app: WSValue) -> [(title: String, display: String, unit: WSRect)] {
    (app["windows"].array ?? []).compactMap { w in
      let u = w["unit"]
      guard let display = w["display"].string, let x = u["x"].number, let y = u["y"].number,
        let width = u["w"].number, let h = u["h"].number else { return nil }
      return (w["title"].string ?? "", display, WSRect(x: x, y: y, w: width, h: h))
    }
  }

  /// Recorded windows paired with live ones by index, exact titles first, then in order front to
  /// back on both sides. Answers zero based pairs.
  public static func pair(recorded: [String], live: [String]) -> [(Int, Int)] {
    var out: [(Int, Int)] = []
    var usedLive = Set<Int>(), usedRec = Set<Int>()
    for (ri, title) in recorded.enumerated() where !title.isEmpty {
      if let li = live.indices.first(where: { !usedLive.contains($0) && live[$0] == title }) {
        out.append((ri, li))
        usedLive.insert(li)
        usedRec.insert(ri)
      }
    }
    var li = 0
    for ri in recorded.indices where !usedRec.contains(ri) {
      while li < live.count && usedLive.contains(li) { li += 1 }
      if li >= live.count { break }
      out.append((ri, li))
      usedLive.insert(li)
    }
    return out
  }

  public static func status(_ c: WSCounts) -> String {
    // An app the apply opened, step 6.4e, Olm.app's alone: placed in full reads as placed, any
    // less says it was opened.
    if c.opened && c.running {
      if c.live == 0 { return "openedNoWindow" }
      if c.placed < c.recorded { return "openedPartial" }
    }
    if !c.running { return "notOpen" }
    if c.live == 0 { return "noWindow" }
    if c.placed == c.recorded { return "placed" }
    if c.placed > 0 { return "partial" }
    if c.missing > 0 { return "noDisplay" }
    if c.refused > 0 { return "refused" }
    return "partial"
  }

  public static func statusDetail(status: String, placed: Int, recorded: Int) -> String {
    switch status {
    case "placed": return recorded == 1 ? "placed" : "\(recorded) windows placed"
    case "partial": return "\(placed) of \(recorded) windows placed"
    case "notOpen": return "not open"
    case "noWindow": return "open, no window"
    case "noDisplay": return "its display is not attached"
    case "openedNoWindow": return "opened, no window yet"
    case "openedPartial": return "opened, \(placed) of \(recorded) windows placed"
    case "refused": return "would not move"
    default: return ""
    }
  }

  /// The report an apply shows, only the apps not placed in full, nil when everything landed.
  public static func report(name: String, _ rows: [WSApplied]) -> WSReport? {
    let lines = rows.filter { $0.status != "placed" }.map {
      WSReport.Line(bundle: $0.bundle, label: $0.name, detail: statusDetail(status: $0.status, placed: $0.placed, recorded: $0.recorded),
        dim: $0.status == "notOpen")
    }
    return lines.isEmpty ? nil : WSReport(title: name + ", not placed", rows: lines)
  }

  // MARK: The layouts file

  public static func emptyFile() -> WSValue { .object(["version": .number(Double(version)), "layouts": .array([])]) }

  public static func validFile(_ read: WSValue) -> Bool {
    read.isObject && read["layouts"].array != nil
  }

  static func layoutLess(_ a: WSValue, _ b: WSValue) -> Bool {
    nameLess(name: a["name"].string, id: a["id"].string, name: b["name"].string, id: b["id"].string)
  }

  static func nameLess(name an: String?, id ai: String?, name bn: String?, id bi: String?) -> Bool {
    let la = lowerBytes(an), lb = lowerBytes(bn)
    if la != lb { return less(la, lb) }
    if (an ?? "") != (bn ?? "") { return less(an, bn) }
    return less(ai, bi)
  }

  /// Every layout with an id, by name.
  public static func list(_ file: WSValue) -> [WSValue] {
    (file["layouts"].array ?? []).filter { $0.isObject && $0["id"].string != nil }.sorted(by: layoutLess)
  }

  static func index(_ file: WSValue, _ id: String?) -> Int? {
    guard let id else { return nil }
    return (file["layouts"].array ?? []).firstIndex { $0.isObject && $0["id"].string == id }
  }

  public static func get(_ file: WSValue, _ id: String?) -> WSValue? {
    index(file, id).map { file["layouts"].array![$0] }
  }

  public static func nameExists(_ file: WSValue, _ name: String) -> Bool {
    (file["layouts"].array ?? []).contains { $0.isObject && $0["name"].string == name }
  }

  static func validSnapshot(_ s: WSValue) -> Bool {
    s.isObject && s["topology"].isObject && (s["apps"].array != nil || s["apps"].isObject)
  }

  static func topology(_ s: WSValue) -> WSValue {
    .object(["internal": .bool(s["topology"]["internal"] == .bool(true)),
      "externals": s["topology"]["externals"] == .null ? .number(0) : s["topology"]["externals"]])
  }

  static func layouts(_ file: WSValue) -> [WSValue] { file["layouts"].array ?? [] }

  public struct Answer: Sendable, Equatable {
    public var ok: Bool
    public var value: String?
    public var message: String?
    static let yes = Answer(ok: true)
    static func no(_ m: String) -> Answer { Answer(ok: false, message: m) }
  }

  /// A new layout named by the person, filled from a snapshot, its id and its moment handed in.
  public static func add(_ file: inout WSValue, name raw: String, snapshot: WSValue, id: String, taken: String) -> Answer {
    let name = trim(raw)
    if name.isEmpty { return .no("name is empty") }
    if nameExists(file, name) { return .no("name already used") }
    if !validSnapshot(snapshot) { return .no("not a snapshot") }
    let apps: [WSValue] = (snapshot["apps"].array ?? []).map { app in
      var entry = WSValue.object(["excluded": .bool(false)])
      entry["bundle"] = app["bundle"]
      entry["name"] = app["name"]
      entry["windows"] = app["windows"]
      return entry
    }
    let layout = WSValue.object(["id": .string(id), "name": .string(name), "taken": .string(taken),
      "topology": topology(snapshot), "apps": .array(apps)])
    file["layouts"] = .array(layouts(file) + [layout])
    return Answer(ok: true, value: id)
  }

  /// Replace what a layout records with a fresh snapshot, keeping its name and its exclusions, an
  /// excluded app that is not open now carried at the end in the layout's own order.
  public static func update(_ file: inout WSValue, id: String, snapshot: WSValue, taken: String) -> Answer {
    guard let at = index(file, id) else { return .no("layout not found") }
    if !validSnapshot(snapshot) { return .no("not a snapshot") }
    var all = layouts(file)
    var layout = all[at]
    var excludedBefore: [String: WSValue] = [:], order: [String] = []
    for app in layout["apps"].array ?? [] where app["excluded"].truthy {
      let bundle = app["bundle"].string ?? ""
      if excludedBefore[bundle] == nil {
        excludedBefore[bundle] = app
        order.append(bundle)
      }
    }
    var apps: [WSValue] = [], seen = Set<String>()
    for app in snapshot["apps"].array ?? [] {
      let bundle = app["bundle"].string ?? ""
      seen.insert(bundle)
      var entry = WSValue.object(["excluded": .bool(excludedBefore[bundle] != nil)])
      entry["bundle"] = app["bundle"]
      entry["name"] = app["name"]
      entry["windows"] = app["windows"]
      apps.append(entry)
    }
    for bundle in order where !seen.contains(bundle) { apps.append(excludedBefore[bundle]!) }
    layout["apps"] = .array(apps)
    layout["topology"] = topology(snapshot)
    layout["taken"] = .string(taken)
    all[at] = layout
    file["layouts"] = .array(all)
    return .yes
  }

  public static func setExcluded(_ file: inout WSValue, id: String, bundle: String, excluded: Bool) -> Answer {
    guard let at = index(file, id) else { return .no("layout not found") }
    var all = layouts(file)
    var apps = all[at]["apps"].array ?? []
    guard let i = apps.firstIndex(where: { $0["bundle"].string == bundle }) else { return .no("that app is not in this layout") }
    apps[i]["excluded"] = .bool(excluded)
    all[at]["apps"] = .array(apps)
    file["layouts"] = .array(all)
    return .yes
  }

  public static func rename(_ file: inout WSValue, id: String, name raw: String) -> Answer {
    let name = trim(raw)
    if name.isEmpty { return .no("name is empty") }
    guard let at = index(file, id) else { return .no("layout not found") }
    var all = layouts(file)
    if all[at]["name"].string == name { return .yes }
    if nameExists(file, name) { return .no("name already used") }
    all[at]["name"] = .string(name)
    file["layouts"] = .array(all)
    return .yes
  }

  /// Whether applying a layout opens the apps it names that are not running, step 6.4e, on unless
  /// its page in Olm Settings turned it off. The field is Olm.app's, and Hammerspoon's list keeps it
  /// untouched, since it writes each layout back as it read it.
  public static func opensClosed(_ layout: WSValue) -> Bool {
    if case .bool(let on) = layout["openClosed"] { return on }
    return true
  }

  public static func setOpensClosed(_ file: inout WSValue, id: String, on: Bool) -> Answer {
    guard let at = index(file, id) else { return .no("layout not found") }
    var all = layouts(file)
    all[at]["openClosed"] = .bool(on)
    file["layouts"] = .array(all)
    return .yes
  }

  /// An app and its recorded windows taken out of a layout for good, Olm Settings' Remove on a
  /// layout's page, asked for by Milos on 2026-12-02. Olm.app's alone, so no Lua fixture holds it.
  public static func removeApp(_ file: inout WSValue, id: String, bundle: String) -> Answer {
    guard let at = index(file, id) else { return .no("layout not found") }
    var all = layouts(file)
    var apps = all[at]["apps"].array ?? []
    guard let i = apps.firstIndex(where: { $0["bundle"].string == bundle }) else { return .no("that app is not in this layout") }
    apps.remove(at: i)
    all[at]["apps"] = .array(apps)
    file["layouts"] = .array(all)
    return .yes
  }

  public static func remove(_ file: inout WSValue, id: String) -> Answer {
    guard let at = index(file, id) else { return .no("layout not found") }
    var all = layouts(file)
    all.remove(at: at)
    file["layouts"] = .array(all)
    return .yes
  }

  // MARK: What the lists read

  public static func summaries(_ file: WSValue, builtIn: Bool, externals: Int) -> [WSSummary] {
    list(file).map { layout in
      let apps = layout["apps"].array ?? []
      let excluded = apps.filter { $0["excluded"].truthy }.count
      let a = availability(layout, builtIn: builtIn, externals: externals)
      return WSSummary(id: layout["id"].string ?? "", name: layout["name"].string ?? "", taken: layout["taken"].string,
        topology: topologyLabel(layout["topology"]), apps: apps.count - excluded, excluded: excluded,
        available: a.available, reason: a.reason)
    }.sorted { a, b in
      if a.available != b.available { return a.available }
      return nameLess(name: a.name, id: a.id, name: b.name, id: b.id)
    }
  }

  public static func apps(_ layout: WSValue?) -> [WSAppSummary] {
    ((layout ?? .null)["apps"].array ?? []).map { app in
      var displays: [String] = [], seen = Set<String>()
      for w in app["windows"].array ?? [] {
        if let d = w["display"].string, !seen.contains(d) {
          seen.insert(d)
          displays.append(roleLabel(d))
        }
      }
      return WSAppSummary(bundle: app["bundle"].string, name: app["name"].string ?? app["bundle"].string,
        excluded: app["excluded"] == .bool(true), windows: app["windows"].count, displays: displays.joined(separator: " and "))
    }.sorted { a, b in
      if a.excluded != b.excluded { return b.excluded }
      let la = lowerBytes(a.name), lb = lowerBytes(b.name)
      if la != lb { return less(la, lb) }
      return less(a.bundle, b.bundle)
    }
  }

  // MARK: Rows

  static func row(_ title: String, _ subtitle: String, _ icon: String, _ item: WSItem, _ enabled: Bool, pinned: Bool = false) -> WSRow {
    WSRow(title: title, subtitle: subtitle, icon: icon, item: item, enabled: enabled, pinned: pinned)
  }

  public static func backRow() -> WSRow { row("Back", "", "back", .back, true, pinned: true) }

  /// New snapshot leads, pinned, then every layout, the ones that apply here first. Once a name is
  /// typed the first row saves a snapshot under it instead, a fallback shown only when no layout
  /// matches, or says the name is used.
  public static func topRows(persists: Bool, here: String, _ summaries: [WSSummary],
                             query: String = "", exists: (String) -> Bool = { _ in false }) -> [WSRow] {
    guard persists else {
      return [row("Nothing can be stored", "No file was given for layouts to live in", "warn", .noop, false, pinned: true)]
    }
    let name = trim(query)
    let first: WSRow
    if name.isEmpty {
      first = row("New snapshot", "Record where every window sits on " + here, "new", .new, true, pinned: true)
    } else if exists(name) {
      var used = row("Name already used", "Choose a name no other layout has", "warn", .noop, false)
      used.fallback = true
      first = used
    } else {
      var save = row("Save as '\(name)'", "Record where every window sits on " + here, "new", .create(name), true)
      save.fallback = true
      first = save
    }
    return [first]
      + summaries.map { l in
        let sub = l.available
          ? "Applies here, " + countLabel(l.apps, "app", "apps") + ", taken on " + l.topology
          : "Not here, it " + (l.reason ?? "") + ", taken on " + l.topology
        return row(l.name, sub, l.available ? "available" : "unavailable", .layout(l.id), true)
      }
  }

  public static func newRows(query: String, exists: (String) -> Bool) -> [WSRow] {
    let name = trim(query)
    if name.isEmpty { return [] }
    if exists(name) { return [row("Name already used", "Choose a name no other layout has", "warn", .noop, false)] }
    return [row("Save as '\(name)'", "Record where every window sits now", "save", .create(name), true)]
  }

  /// What an app's row says under its name, in the Apps level and on the layout's page in Olm
  /// Settings alike.
  public static func appDetail(_ a: WSAppSummary) -> String {
    a.excluded
      ? "Excluded, this layout leaves it alone"
      : countLabel(a.windows, "window", "windows") + " on " + a.displays
  }

  /// Every display role the layout's included windows sit on, the built in display first, then the
  /// externals in order, what Olm Settings lists under a layout's displays.
  public static func rolesUsed(_ layout: WSValue) -> [String] {
    var internalUsed = false, externals = Set<Int>()
    for app in layout["apps"].array ?? [] where !app["excluded"].truthy {
      for w in app["windows"].array ?? [] {
        if w["display"].string == "internal" { internalUsed = true }
        if let n = externalNumber(w["display"].string, bareIsOne: true) { externals.insert(n) }
      }
    }
    return (internalUsed ? ["internal"] : []) + externals.sorted().map(externalRole)
  }

  public static func appsRows(_ apps: [WSAppSummary]) -> [WSRow] {
    guard !apps.isEmpty else {
      return [backRow(), row("Nothing recorded here", "Update the snapshot with some windows open", "hint", .noop, false, pinned: true)]
    }
    return [backRow()] + apps.map { a in
      WSRow(title: a.name ?? "", subtitle: appDetail(a), icon: nil, bundle: a.bundle,
        item: .app(bundle: a.bundle, name: a.name, excluded: a.excluded), enabled: true, pinned: false)
    }
  }

  public static func appRows(name: String, excluded: Bool) -> [WSRow] {
    excluded
      ? [backRow(), row("Include '\(name)' again", "Place its windows when this layout is applied", "include", .include, true)]
      : [backRow(), row("Remove '\(name)'", "Leave this app alone when this layout is applied", "remove", .exclude, true)]
  }

  public static func renameRows(current: String, query: String, exists: (String) -> Bool) -> [WSRow] {
    let name = trim(query)
    if name.isEmpty { return [] }
    if name != current && exists(name) { return [row("Name already used", "Choose a name no other layout has", "warn", .noop, false)] }
    return [row("Save as '\(name)'", "Rename '\(current)'", "save", .saveRename(name), true)]
  }

  public static func renamePlaceholder(_ name: String?) -> String { "New name for '\(name ?? "this layout")'" }

  /// The launcher scoped to the layouts, one row per layout, choosing one applies it.
  public static func scopeRows(persists: Bool, _ summaries: [WSSummary]) -> [WSRow] {
    guard persists else {
      return [row("Nothing can be stored", "No place was given for layouts to live in", "warn", .noop, false, pinned: true)]
    }
    let out = summaries.map { l in
      l.available
        ? row(l.name, "Apply, " + countLabel(l.apps, "app", "apps") + ", taken on " + l.topology, "available", .apply(l.id), true)
        : row(l.name, "Not here, it " + (l.reason ?? ""), "unavailable", .noop, false)
    }
    return out.isEmpty ? [row("No layout to apply", "Open Workspaces and take a snapshot", "hint", .noop, false, pinned: true)] : out
  }
}
