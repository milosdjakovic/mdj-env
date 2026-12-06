// The Wi-Fi plugin's pure half in Swift, the port of plugins/wifi/model.lua, step 7.4a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WIFI.md. olm-fixtures holds every function here to
// test/fixtures/wifi/model.json, recorded from the Lua by test/wifi-record.lua.
//
// Whitespace is Lua's %s in the C locale, space, tab, line feed, vertical tab, form feed and carriage
// return, so a name macOS withheld and a line networksetup printed read here as they read in
// Hammerspoon.

import Foundation

/// What the interface reports, hs.wifi.interfaceDetails' three fields the list reads.
public struct WFDetails: Equatable, Sendable {
  public var power: Bool
  public var transmitRate: Double?
  public var rssi: Int?

  public init(power: Bool, transmitRate: Double? = nil, rssi: Int? = nil) {
    self.power = power
    self.transmitRate = transmitRate
    self.rssi = rssi
  }
}

/// One network a scan answered, once per access point, its name maybe withheld.
public struct WFScanned: Equatable, Sendable {
  public var ssid: String?
  public var rssi: Int?
  public var security: [String]

  public init(ssid: String?, rssi: Int? = nil, security: [String] = []) {
    self.ssid = ssid
    self.rssi = rssi
    self.security = security
  }
}

/// One network by name, from a scan or kept as a sighting with when it was last seen.
public struct WFNetwork: Equatable, Sendable {
  public var name: String
  public var rssi: Int?
  public var kind: String?
  public var at: Double?

  public init(name: String, rssi: Int? = nil, kind: String? = nil, at: Double? = nil) {
    self.name = name
    self.rssi = rssi
    self.kind = kind
    self.at = at
  }
}

/// What choosing a row means.
public enum WFItem: Equatable, Sendable {
  case power
  case disconnect(String?)
  case locate
  case none
  case join(String, String)

  public var id: String {
    switch self {
    case .power: return "power"
    case .disconnect: return "disconnect"
    case .locate: return "locate"
    case .none: return "none"
    case .join: return "join"
    }
  }
}

/// One row, as model.lua answers it. enabled is the Lua's, absent, true or false.
public struct WFRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String?
  public var icon: String
  public var enabled: Bool?
  public var pinned: Bool
  public var item: WFItem

  public init(title: String, subtitle: String? = nil, icon: String, enabled: Bool? = nil, pinned: Bool = false, item: WFItem) {
    self.title = title
    self.subtitle = subtitle
    self.icon = icon
    self.enabled = enabled
    self.pinned = pinned
    self.item = item
  }

  /// Whether the Lua draws it disabled.
  public var inert: Bool { enabled == false }
}

/// Everything the rows read, model.lua's view.
public struct WFView: Sendable {
  public var hardware: Bool
  public var details: WFDetails
  public var current: String?
  public var withheld: Bool
  public var nearby: [WFNetwork]
  public var saved: Set<String>
  public var joining: String?
  public var scanning: Bool
  public var scannedOnce: Bool
  public var app: String

  public init(hardware: Bool, details: WFDetails = WFDetails(power: false), current: String? = nil, withheld: Bool = false,
              nearby: [WFNetwork] = [], saved: Set<String> = [], joining: String? = nil, scanning: Bool = false,
              scannedOnce: Bool = false, app: String = "Olm") {
    self.hardware = hardware
    self.details = details
    self.current = current
    self.withheld = withheld
    self.nearby = nearby
    self.saved = saved
    self.joining = joining
    self.scanning = scanning
    self.scannedOnce = scannedOnce
    self.app = app
  }
}

/// What choosing a row asks for.
public enum WFChoice: String, Sendable {
  case disconnect, locate, power, join, ask
}

/// What a join's run came to.
public enum WFOutcome: String, Sendable {
  case joined, ask, failed
}

public enum WFModel {
  public static let scanTimeout: TimeInterval = 20
  public static let scanFresh: TimeInterval = 30
  public static let seenFor: TimeInterval = 120

  static func space(_ b: UInt8) -> Bool { b == 32 || (b >= 9 && b <= 13) }

  static func trim(_ s: String) -> String {
    let b = Array(s.utf8)
    var i = 0, j = b.count
    while i < j, space(b[i]) { i += 1 }
    while j > i, space(b[j - 1]) { j -= 1 }
    return String(decoding: b[i..<j], as: UTF8.self)
  }

  /// A name, or nil where macOS withheld it, a string of spaces.
  public static func readable(_ name: String?) -> String? {
    guard let name, name.utf8.contains(where: { !space($0) }) else { return nil }
    return name
  }

  public static func associated(_ d: WFDetails) -> Bool { d.power && (d.transmitRate ?? 0) > 0 }

  public static func strength(_ rssi: Int?) -> String? {
    guard let rssi, rssi != 0 else { return nil }
    if rssi >= -60 { return "strong signal" }
    if rssi >= -70 { return "good signal" }
    if rssi >= -80 { return "fair signal" }
    return "weak signal"
  }

  public static func security(_ modes: [String]) -> String {
    if modes.contains("Enterprise") { return "enterprise" }
    if modes.contains("None") || modes.isEmpty { return "open" }
    return "personal"
  }

  /// One entry per name in the order first seen, the strongest sighting kept, the nameless left out.
  public static func reduce(_ found: [WFScanned]) -> [WFNetwork] {
    var out: [WFNetwork] = []
    var at: [String: Int] = [:]
    for n in found {
      guard let name = readable(n.ssid) else { continue }
      if let i = at[name] {
        if (n.rssi ?? -999) > (out[i].rssi ?? -999) { out[i].rssi = n.rssi }
      } else {
        at[name] = out.count
        out.append(WFNetwork(name: name, rssi: n.rssi, kind: security(n.security)))
      }
    }
    return out
  }

  public static func sighting(_ prior: WFNetwork?, _ entry: WFNetwork, now: Double) -> WFNetwork {
    WFNetwork(name: entry.name, rssi: entry.rssi ?? prior?.rssi, kind: entry.kind ?? prior?.kind ?? "personal", at: now)
  }

  public static func fresh(_ s: WFNetwork, now: Double) -> Bool { now - (s.at ?? 0) <= seenFor }

  /// The named networks a landed scan found, and what it says about the grant, nil for nothing.
  public static func landed(_ found: [WFScanned], current: String?) -> (list: [WFNetwork], withheld: Bool?) {
    let list = reduce(found)
    if !list.isEmpty { return (list, false) }
    if !found.isEmpty, readable(current) == nil { return (list, true) }
    return (list, nil)
  }

  public static func judge(_ withheld: Bool, current: String?, details: WFDetails) -> Bool {
    if current != nil { return false }
    if details.power, associated(details) { return true }
    return withheld
  }

  /// The names networksetup -listpreferredwirelessnetworks printed, each on an indented line.
  public static func savedNames(_ out: String?) -> Set<String> {
    var names = Set<String>()
    for line in (out ?? "").split(separator: "\n", omittingEmptySubsequences: true) {
      guard let first = line.utf8.first, space(first) else { continue }
      let name = trim(String(line))
      if !name.isEmpty { names.insert(name) }
    }
    return names
  }

  public static func stale(now: Double, scannedAt: Double) -> Bool { now - scannedAt > scanFresh }

  // MARK: Rows

  public static func currentRow(_ d: WFDetails, current: String?) -> WFRow {
    if !d.power { return WFRow(title: "Wi-Fi is off", subtitle: "Turn it on", icon: "off", item: .power) }
    guard let current else {
      if associated(d) {
        return WFRow(title: "Connected", subtitle: "Name hidden, choose to disconnect", icon: "connected", item: .disconnect(nil))
      }
      return WFRow(title: "Not connected", subtitle: "Pick a network below", icon: "network", enabled: false, item: .none)
    }
    let signal = strength(d.rssi).map { ", " + $0 } ?? ""
    return WFRow(title: current, subtitle: "Connected" + signal + ", choose to disconnect", icon: "connected",
                 item: .disconnect(current))
  }

  public static func networkRow(_ n: WFNetwork, saved: Set<String>, joining: String?) -> WFRow {
    var parts: [String] = []
    if joining == n.name { parts.append("joining") }
    else if saved.contains(n.name) { parts.append("saved") }
    else if n.kind == "open" { parts.append("open") }
    else if n.kind == "enterprise" { parts.append("enterprise, join it in System Settings") }
    else { parts.append("secured") }
    if let s = strength(n.rssi) { parts.append(s) }
    let sub = parts.joined(separator: ", ")
    let usable = saved.contains(n.name) || n.kind != "enterprise"
    return WFRow(title: n.name, subtitle: sub.prefix(1).uppercased() + sub.dropFirst(),
                 icon: saved.contains(n.name) ? "saved" : "network", enabled: usable,
                 item: .join(n.name, n.kind ?? "personal"))
  }

  /// Saved first, then the stronger, then by name, compared on bytes as Lua compares strings.
  public static func order(_ list: [WFNetwork], saved: Set<String>) -> [WFNetwork] {
    list.sorted { a, b in
      let sa = saved.contains(a.name), sb = saved.contains(b.name)
      if sa != sb { return sa }
      let ra = a.rssi ?? -999, rb = b.rssi ?? -999
      if ra != rb { return ra > rb }
      return Array(a.name.utf8).lexicographicallyPrecedes(Array(b.name.utf8))
    }
  }

  public static func rows(_ v: WFView) -> [WFRow] {
    guard v.hardware else {
      return [WFRow(title: "No Wi-Fi hardware", subtitle: "This Mac reports no wireless interface", icon: "warn",
                    enabled: false, pinned: true, item: .none)]
    }
    var out = [currentRow(v.details, current: v.current)]
    if v.withheld {
      out.append(WFRow(title: "Allow Location Services",
        subtitle: "macOS hides network names without it. If nothing asks, turn \(v.app) on in "
          + "System Settings, Privacy and Security, Location Services",
        icon: "permission", pinned: true, item: .locate))
      return out
    }
    guard v.details.power else { return out }
    let list = v.nearby.filter { $0.name != v.current }
    out += order(list, saved: v.saved).map { networkRow($0, saved: v.saved, joining: v.joining) }
    if list.isEmpty {
      if v.scanning || !v.scannedOnce {
        out.append(WFRow(title: "Looking for networks", subtitle: "One moment", icon: "loading", enabled: false,
                         pinned: true, item: .none))
      } else {
        out.append(WFRow(title: "No other networks in range", icon: "network", enabled: false, pinned: true, item: .none))
      }
    }
    return out
  }

  /// The launcher scope's rows, every state row pinned.
  public static func scoped(_ rows: [WFRow]) -> [WFRow] {
    rows.map { r in
      guard r.item == .none else { return r }
      var c = r
      c.pinned = true
      return c
    }
  }

  // MARK: Acting

  public static func choice(_ item: WFItem?, saved: Set<String>, joining: String?) -> WFChoice? {
    switch item {
    case .disconnect: return .disconnect
    case .locate: return .locate
    case .power: return .power
    case .join(let name, let kind):
      if joining != nil { return nil }
      return saved.contains(name) || kind == "open" ? .join : .ask
    default: return nil
    }
  }

  public static func joinArgs(device: String, name: String, password: String?) -> [String] {
    ["-setairportnetwork", device, name] + (password.map { [$0] } ?? [])
  }

  /// networksetup exits zero either way, so any output at all is the failure, and a join with no
  /// password that failed asks for one once.
  public static func joinOutcome(code: Int32, out: String?, err: String?, password: String?, retried: Bool)
    -> (outcome: WFOutcome, said: String) {
    let said = trim((out ?? "") + (err ?? ""))
    if code == 0 && said.isEmpty { return (.joined, said) }
    if password == nil && !retried { return (.ask, said) }
    return (.failed, said)
  }
}
