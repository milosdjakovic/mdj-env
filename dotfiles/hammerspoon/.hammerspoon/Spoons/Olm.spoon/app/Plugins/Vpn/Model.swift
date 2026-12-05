// The VPN plugin's pure half in Swift, the port of plugins/vpn/model.lua, step 7.3a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-VPN.md. olm-fixtures holds every function here to
// test/fixtures/vpn/model.json, recorded from the Lua by test/vpn-record.lua.
//
// Every read works on bytes with the classes Lua's patterns use in the C locale, and each pattern is
// ported to the match Lua's backtracking gives, so a CLI's output reads here as it reads in
// Hammerspoon.

import Foundation

/// What a backend says of its tunnel, model.lua's status.
public struct VPStatus: Equatable, Sendable {
  public var state: String
  public var country: String?
  public var city: String?
  public var hostname: String?

  public init(state: String, country: String? = nil, city: String? = nil, hostname: String? = nil) {
    self.state = state
    self.country = country
    self.city = city
    self.hostname = hostname
  }

  public static let unavailable = VPStatus(state: "unavailable")
}

/// One place a backend lists, the location contract's shape.
public struct VPLocation: Equatable, Sendable {
  public var id: String
  public var label: String
  public var country: String?
  public var countryCode: String
  public var city: String?
  public var cityCode: String
  public var detail: String
  public var terms: [String]

  public init(id: String, label: String, country: String? = nil, countryCode: String, city: String? = nil,
              cityCode: String, detail: String, terms: [String]) {
    self.id = id
    self.label = label
    self.country = country
    self.countryCode = countryCode
    self.city = city
    self.cityCode = cityCode
    self.detail = detail
    self.terms = terms
  }

  /// The target choosing this place connects to, with its label carried.
  public var target: VPTarget { VPTarget(countryCode: countryCode, cityCode: cityCode, label: label) }
}

/// Where a connect goes, a country and maybe a city, with the words it was chosen under.
public struct VPTarget: Equatable, Sendable {
  public var countryCode: String?
  public var cityCode: String?
  public var label: String?

  public init(countryCode: String? = nil, cityCode: String? = nil, label: String? = nil) {
    self.countryCode = countryCode
    self.cityCode = cityCode
    self.label = label
  }
}

/// The state file, ~/.olm/data/vpn/state.json since step 7.3b: the chosen provider's file stem and
/// the last place this tool connected to on each backend, read and written by both Olms.
public struct VPState: Equatable, Sendable {
  public var provider: String?
  public var targets: [String: VPTarget]

  public init(provider: String? = nil, targets: [String: VPTarget] = [:]) {
    self.provider = provider
    self.targets = targets
  }
}

/// A gateway's place as IVPN's last listing named it.
public struct VPPlace: Equatable, Sendable {
  public var city: String?
  public var country: String?
  public init(city: String?, country: String?) {
    self.city = city
    self.country = country
  }
}

/// A backend of the roster, for the Provider choices.
public struct VPEntry: Equatable, Sendable {
  public var id: String
  public var name: String?
  public var usable: Bool
  public init(id: String, name: String?, usable: Bool) {
    self.id = id
    self.name = name
    self.usable = usable
  }
}

/// One Provider choice, model.lua's providerChoices entry.
public struct VPChoice: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var warn: Bool
  public var value: String
  public var current: Bool
  public var enabled: Bool
}

/// What choosing a row means, model.lua's item.
public enum VPItem: Equatable, Sendable {
  case connect(VPTarget?)
  case disconnect
  case unavailable
  case waiting
  case refused
  case location(VPLocation)
}

/// A row's icon, a manifest key or a flag.
public enum VPIcon: Equatable, Sendable {
  case key(String)
  case emoji(String)
  case none
}

/// A row as model.lua answers it.
public struct VPRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var icon: VPIcon
  public var item: VPItem
  /// Drawn inert and chosen by nothing, the Lua's enabled = false.
  public var inert = false
  public var pinned = false
  /// A place, searched by its label and the terms its backend declared.
  public var names: [String]?
}

/// What the list is drawn from, model.lua's rows argument.
public struct VPView: Equatable, Sendable {
  public var available: Bool
  public var query: String
  public var current: VPStatus?
  public var target: VPTarget?
  public var cache: [VPLocation]
  public var refused: Bool
  public var name: String?
  public var note: String?

  public init(available: Bool, query: String = "", current: VPStatus? = nil, target: VPTarget? = nil,
              cache: [VPLocation] = [], refused: Bool = false, name: String? = nil, note: String? = nil) {
    self.available = available
    self.query = query
    self.current = current
    self.target = target
    self.cache = cache
    self.refused = refused
    self.name = name
    self.note = note
  }
}

public enum VPModel {
  // MARK: Lua's classes, on bytes in the C locale

  static func isSpace(_ c: UInt8) -> Bool { c == 0x20 || (c >= 0x09 && c <= 0x0D) }
  static func isAlpha(_ c: UInt8) -> Bool { (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) }
  static func isUpper(_ c: UInt8) -> Bool { c >= 0x41 && c <= 0x5A }
  static func isLower(_ c: UInt8) -> Bool { c >= 0x61 && c <= 0x7A }
  static func isAlnum(_ c: UInt8) -> Bool { isAlpha(c) || (c >= 0x30 && c <= 0x39) }
  static func text(_ b: ArraySlice<UInt8>) -> String { String(decoding: b, as: UTF8.self) }
  static func bytes(_ s: String) -> [UInt8] { Array(s.utf8) }
  static func has(_ s: [UInt8], _ at: Int, _ lit: String) -> Bool {
    let l = bytes(lit)
    return at >= 0 && at + l.count <= s.count && s[at..<(at + l.count)].elementsEqual(l)
  }
  static func skipSpace(_ s: [UInt8], _ i: Int) -> Int {
    var i = i
    while i < s.count, isSpace(s[i]) { i += 1 }
    return i
  }

  /// The lines `(out .. "\n"):gmatch("(.-)\n")` gives.
  static func lines(_ out: String?) -> [[UInt8]] {
    var out = bytes(out ?? "")
    out.append(0x0A)
    return out.split(separator: 0x0A, omittingEmptySubsequences: false).dropLast().map(Array.init)
  }

  /// `^%s*(.-)%s*$`.
  static func trim(_ s: ArraySlice<UInt8>) -> ArraySlice<UInt8> {
    var lo = s.startIndex, hi = s.endIndex
    while lo < hi, isSpace(s[lo]) { lo += 1 }
    while hi > lo, isSpace(s[hi - 1]) { hi -= 1 }
    return s[lo..<hi]
  }

  /// `%((%a%a)%)` at s[i], `letters` letters in brackets: the letters and the index after `)`.
  static func paren(_ s: [UInt8], _ i: Int, letters: Int) -> (String, Int)? {
    guard i >= 0, i + letters + 1 < s.count, s[i] == 0x28, s[i + letters + 1] == 0x29 else { return nil }
    for k in 1...letters where !isAlpha(s[i + k]) { return nil }
    return (text(s[(i + 1)...(i + letters)]), i + letters + 2)
  }

  // MARK: Mullvad

  /// `mullvad status -j` decoded, nil when the run failed or was not JSON.
  public static func mullvadStatus(_ data: Any?) -> VPStatus {
    if data is [Any] { return VPStatus(state: "unknown") }
    guard let d = data as? [String: Any] else { return .unavailable }
    var s = VPStatus(state: d["state"] as? String ?? "unknown")
    if let loc = (d["details"] as? [String: Any])?["location"] as? [String: Any] {
      s.country = loc["country"] as? String
      s.city = loc["city"] as? String
      s.hostname = loc["hostname"] as? String
    }
    return s
  }

  /// The Location line `mullvad relay get` prints, a city or a country alone.
  public static func mullvadSelected(_ out: String?) -> VPTarget? {
    guard let out else { return nil }
    let s = bytes(out)
    // Location:%s*(.-)\n. The greedy %s* gives back a line break it crossed when no later one closes
    // the value, which leaves the value empty.
    var rest: ArraySlice<UInt8>?
    var i = 0
    while i < s.count, rest == nil {
      if has(s, i, "Location:") {
        let from = skipSpace(s, i + 9)
        if let nl = s[from...].firstIndex(of: 0x0A) { rest = s[from..<nl] }
        else if s[(i + 9)..<from].contains(0x0A) { rest = [] }
      }
      i += 1
    }
    guard let rest else { return nil }
    let r = Array(rest)
    // ^city%s+(%S+),%s*(%a%a), the run backtracking to each comma inside it, last first.
    if has(r, 0, "city"), r.count > 4, isSpace(r[4]) {
      let start = skipSpace(r, 4)
      var end = start
      while end < r.count, !isSpace(r[end]) { end += 1 }
      var q = end - 1
      while q > start {
        if r[q] == 0x2C {
          let after = skipSpace(r, q + 1)
          if after + 1 < r.count, isAlpha(r[after]), isAlpha(r[after + 1]) {
            return VPTarget(countryCode: text(r[after...(after + 1)]), cityCode: text(r[start..<q]))
          }
        }
        q -= 1
      }
    }
    if has(r, 0, "country"), r.count > 7, isSpace(r[7]) {
      let at = skipSpace(r, 7)
      if at + 1 < r.count, isAlpha(r[at]), isAlpha(r[at + 1]) { return VPTarget(countryCode: text(r[at...(at + 1)])) }
    }
    return nil
  }

  /// `mullvad relay list`: a country line, then its cities one tab in, each relay two tabs in.
  public static func mullvadRelays(_ out: String?) -> [VPLocation] {
    var list: [VPLocation] = []
    var country: String?, ccode: String?
    for line in lines(out) {
      if has(line, 0, "\t\t") { continue }
      if has(line, 0, "\t") {
        // ^\t(.-)%s+%((%a%a%a)%), the shortest city followed by spaces and a three letter code.
        var i = 1
        while i < line.count {
          if isSpace(line[i]) {
            let j = skipSpace(line, i)
            if let (code, _) = paren(line, j, letters: 3), let country, let ccode {
              let city = text(line[1..<i])
              list.append(VPLocation(id: ccode + "/" + code, label: city + ", " + country, country: country,
                countryCode: ccode, city: city, cityCode: code, detail: ccode + " " + code, terms: [code, ccode]))
              break
            }
            if paren(line, j, letters: 3) != nil { break }
          }
          i += 1
        }
      } else {
        // ^(.-)%s+%((%a%a)%)%s*$, the shortest name followed by spaces, a two letter code and the end.
        var i = 0
        while i < line.count {
          if isSpace(line[i]) {
            let j = skipSpace(line, i)
            if let (cc, after) = paren(line, j, letters: 2), skipSpace(line, after) == line.count {
              country = text(line[0..<i])
              ccode = cc
              break
            }
          }
          i += 1
        }
      }
    }
    return list
  }

  /// The argument lists a connect runs in order, the location written first when there is a target.
  public static func mullvadConnect(_ target: VPTarget?) -> [[String]] {
    guard let cc = target?.countryCode, !cc.isEmpty else { return [["connect"]] }
    var set = ["relay", "set", "location", cc]
    if let city = target?.cityCode, !city.isEmpty { set.append(city) }
    return [set, ["connect"]]
  }

  // MARK: IVPN

  public static let ivpnState = ["CONNECTED": "connected", "CONNECTING": "connecting", "RECONNECTING": "connecting",
    "DISCONNECTED": "disconnected", "DISCONNECTING": "disconnecting"]

  /// `ivpn status`: its state word and the server, a labelled field or the unlabelled gateway line.
  public static func ivpnStatus(_ out: String?, ok: Bool, byHost: [String: VPPlace]) -> VPStatus {
    guard ok, let out, !out.isEmpty else { return .unavailable }
    let s = bytes(out)
    // VPN%s*:%s*(%u+)
    var word: String?
    var i = 0
    while i < s.count, word == nil {
      if has(s, i, "VPN") {
        var j = skipSpace(s, i + 3)
        if j < s.count, s[j] == 0x3A {
          j = skipSpace(s, j + 1)
          var k = j
          while k < s.count, isUpper(s[k]) { k += 1 }
          if k > j { word = text(s[j..<k]) }
        }
      }
      i += 1
    }
    guard let word else { return .unavailable }
    var status = VPStatus(state: ivpnState[word] ?? "unknown")
    // Server%s*:%s*(%S+), else [\r\n]%s*([%w%.%-]+)%s*%[
    var host: String?
    i = 0
    while i < s.count, host == nil {
      if has(s, i, "Server") {
        var j = skipSpace(s, i + 6)
        if j < s.count, s[j] == 0x3A {
          j = skipSpace(s, j + 1)
          var k = j
          while k < s.count, !isSpace(s[k]) { k += 1 }
          if k > j { host = text(s[j..<k]) }
        }
      }
      i += 1
    }
    i = 0
    while i < s.count, host == nil {
      if s[i] == 0x0A || s[i] == 0x0D {
        let j = skipSpace(s, i + 1)
        var k = j
        while k < s.count, isAlnum(s[k]) || s[k] == 0x2E || s[k] == 0x2D { k += 1 }
        if k > j {
          let m = skipSpace(s, k)
          if m < s.count, s[m] == 0x5B { host = text(s[j..<k]) }
        }
      }
      i += 1
    }
    if let host {
      status.hostname = host
      if let known = byHost[host] {
        status.city = known.city
        status.country = known.country
      }
    }
    return status
  }

  public static let ivpnFailures = ["No servers found", "Please specify server more correctly", "Not logged in",
    "Failed to connect to service"]

  /// The failure sentence out holds, nil for none.
  public static func ivpnFailure(_ out: String?) -> String? {
    guard let out, !out.isEmpty else { return nil }
    let s = bytes(out)
    return ivpnFailures.first { f in
      let fb = bytes(f)
      guard fb.count <= s.count else { return false }
      return (0...(s.count - fb.count)).contains { s[$0..<($0 + fb.count)].elementsEqual(fb) }
    }
  }

  /// `ivpn servers`, its `|` cells, WireGuard rows only.
  public static func ivpnServers(_ out: String?) -> [VPLocation] {
    var list: [VPLocation] = []
    for line in lines(out) {
      let fields = line.split(separator: 0x7C, omittingEmptySubsequences: true).map { trim($0) }
      guard fields.count >= 4, text(fields[0]) == "WireGuard" else { continue }
      let host = text(fields[1]), cell = Array(fields[2]), country = text(fields[3])
      // ^(.-)%s*%((%a%a)%)$, the code closing the cell.
      guard cell.count >= 4, let (code, end) = paren(cell, cell.count - 4, letters: 2), end == cell.count else { continue }
      var cityEnd = cell.count - 4
      while cityEnd > 0, isSpace(cell[cityEnd - 1]) { cityEnd -= 1 }
      let city = text(cell[0..<cityEnd])
      let cc = code.lowercased()
      let first = host.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? host
      list.append(VPLocation(id: host, label: city + ", " + country, country: country, countryCode: cc, city: city,
        cityCode: host, detail: host, terms: (first.isEmpty ? [] : [first]) + [cc]))
    }
    return list
  }

  /// The gateway host when the target names one, else its country, else the last used parameters.
  public static func ivpnConnect(_ target: VPTarget?) -> [String] {
    if let host = target?.cityCode, !host.isEmpty { return ["connect", "-l", host] }
    if let cc = target?.countryCode, !cc.isEmpty { return ["connect", "-cc", cc] }
    return ["connect", "-last"]
  }

  // MARK: The location contract

  public static let requiredLocationStrings = ["id", "label", "detail", "countryCode", "cityCode"]

  /// nil when the location keeps the contract, else the gap. Takes Foundation values, as a listing
  /// decoded from anywhere arrives, an array standing for a Lua table with no fields.
  public static func validateLocation(_ value: Any?) -> String? {
    if value is [Any] { return "id is not a string" }
    guard let loc = value as? [String: Any] else { return "the location is not a table" }
    for name in requiredLocationStrings {
      guard let v = loc[name] as? String else { return name + " is not a string" }
      if v.isEmpty, name != "detail" { return name + " is empty" }
    }
    let cc = bytes(loc["countryCode"] as! String)
    guard cc.count == 2, isLower(cc[0]), isLower(cc[1]) else { return "countryCode is not two lower case letters" }
    if loc["terms"] is [String: Any] { return "terms is not a table of strings" }
    guard let terms = loc["terms"] as? [Any] else { return "terms is not a table of strings" }
    for t in terms {
      guard let term = t as? String else { return "terms is not a table of strings" }
      if term.isEmpty { return "a term is empty" }
      if bytes(term).contains(where: isSpace) { return "a term holds whitespace" }
    }
    return nil
  }

  /// The first entry that breaks the contract, its index counted from one, and the gap.
  public static func validateLocations(_ value: Any?) -> (ok: Bool, index: Int?, gap: String?) {
    // A table keyed by name is a table whose ipairs walks nothing.
    if value is [String: Any] { return (true, nil, nil) }
    guard let list = value as? [Any] else { return (false, 0, "the listing is not a table") }
    for (i, loc) in list.enumerated() {
      if let gap = validateLocation(loc) { return (false, i + 1, gap) }
    }
    return (true, nil, nil)
  }

  /// A typed location as the contract reads it.
  public static func foundation(_ l: VPLocation) -> [String: Any] {
    var d: [String: Any] = ["id": l.id, "label": l.label, "countryCode": l.countryCode, "cityCode": l.cityCode,
      "detail": l.detail, "terms": l.terms]
    if let c = l.country { d["country"] = c }
    if let c = l.city { d["city"] = c }
    return d
  }

  // MARK: The list's policy

  public static let stateWord = ["connected": "Connected", "connecting": "Connecting", "disconnecting": "Disconnecting",
    "disconnected": "Disconnected"]

  public static func statusText(_ name: String?, _ s: VPStatus?) -> String {
    let name = name ?? "VPN"
    guard let s, s.state != "unavailable" else { return name + " is not responding" }
    return (stateWord[s.state] ?? s.state) + " (" + name + ")"
  }

  public static func connectedLabel(_ s: VPStatus) -> String? {
    if let city = s.city, let country = s.country { return city + ", " + country }
    return s.hostname
  }

  public static func targetLabel(_ t: VPTarget?, _ cache: [VPLocation]) -> String? {
    guard let t else { return nil }
    for loc in cache where loc.countryCode == t.countryCode && (t.cityCode == nil || loc.cityCode == t.cityCode) {
      if t.cityCode != nil { return loc.label }
      return loc.country ?? t.label ?? t.countryCode
    }
    if let label = t.label { return label }
    if let city = t.cityCode { return city + ", " + (t.countryCode ?? "") }
    return t.countryCode
  }

  /// The flag emoji of a two letter lower case country code.
  public static func flag(_ cc: String?) -> String? {
    guard let cc else { return nil }
    let b = bytes(cc)
    guard b.count == 2, isLower(b[0]), isLower(b[1]) else { return nil }
    let base: UInt32 = 0x1F1E6
    var out = String.UnicodeScalarView()
    for c in b { out.append(Unicode.Scalar(base + UInt32(c - 0x61))!) }
    return String(out)
  }

  /// The target of the loaded place chosen most recently, order the remembered ids newest first.
  public static func recentTarget(_ cache: [VPLocation], order: [String]?) -> VPTarget? {
    guard !cache.isEmpty, let order else { return nil }
    var rank: [String: Int] = [:]
    for (i, id) in order.enumerated() where rank[id] == nil { rank[id] = i }
    var best: VPLocation?, bestRank = Int.max
    for loc in cache {
      if let r = rank[loc.id], r < bestRank { best = loc; bestRank = r }
    }
    return best?.target
  }

  public static func targetFrom(read: VPTarget?, stored: VPTarget?, recent: VPTarget?) -> VPTarget? {
    if let read { return read }
    if let stored, stored.countryCode != nil { return stored }
    return recent
  }

  // The state file, model.lua's twin. A Lua table is a JSON object or array alike, and an empty
  // one is written as [], so an array reads as a table with no named keys.

  private static func table(_ v: Any?) -> (fields: [String: Any], numbered: Bool)? {
    if let d = v as? [String: Any] { return (d, false) }
    if let a = v as? [Any] { return ([:], !a.isEmpty) }
    return nil
  }

  /// The state a file's decoded value holds, each target only its three text fields, or nil when
  /// the value is not a state.
  public static func stateFrom(_ v: Any?) -> VPState? {
    guard let (d, _) = table(v) else { return nil }
    var state = VPState()
    if let p = d["provider"] {
      guard let p = p as? String else { return nil }
      state.provider = p
    }
    if let t = d["targets"] {
      guard let (td, numbered) = table(t), !numbered else { return nil }
      for (k, x) in td {
        guard let (f, _) = table(x) else { return nil }
        state.targets[k] = VPTarget(countryCode: f["countryCode"] as? String, cityCode: f["cityCode"] as? String,
                                    label: f["label"] as? String)
      }
    }
    return state
  }

  /// The state the two settings the Lua plugin kept make, each part kept only in its right shape.
  public static func seedState(provider: Any?, targets: Any?) -> VPState {
    VPState(provider: provider as? String,
            targets: targets.flatMap { stateFrom(["targets": $0]) }?.targets ?? [:])
  }

  public static func stateEmpty(_ s: VPState) -> Bool { s.provider == nil && s.targets.isEmpty }

  /// The place this tool last connected to on backend id, nil when it names no country.
  public static func storedTarget(_ s: VPState, id: String) -> VPTarget? {
    guard let t = s.targets[id], t.countryCode != nil else { return nil }
    return t
  }

  public static func rememberTarget(_ s: VPState, id: String, loc: VPTarget) -> VPState {
    var s = s
    s.targets[id] = VPTarget(countryCode: loc.countryCode, cityCode: loc.cityCode, label: loc.label)
    return s
  }

  public static func withProvider(_ s: VPState, id: String) -> VPState {
    var s = s
    s.provider = id
    return s
  }

  public static func actionRow(_ current: VPStatus?, target: VPTarget?, cache: [VPLocation], name: String?) -> VPRow {
    let current = current ?? .unavailable
    if current.state == "connected" || current.state == "connecting" {
      let where_ = connectedLabel(current)
      return VPRow(title: where_.map { "Disconnect from " + $0 } ?? "Disconnect", subtitle: statusText(name, current),
                   icon: .key("disconnect"), item: .disconnect)
    }
    let where_ = targetLabel(target, cache)
    return VPRow(title: where_.map { "Connect to " + $0 } ?? "Connect", subtitle: statusText(name, current),
                 icon: .key("connect"), item: .connect(target))
  }

  public static func providerChoices(_ entries: [VPEntry], activeId: String?) -> [VPChoice] {
    entries.map { e in
      let detail = e.id == activeId ? "In use" : (e.usable ? "Installed" : "Not installed")
      return VPChoice(title: e.name ?? e.id, subtitle: detail, warn: !e.usable, value: e.id, current: e.id == activeId,
                      enabled: e.usable)
    }
  }

  public static func unavailableRow(_ name: String?, note: String?) -> VPRow {
    VPRow(title: (name ?? "VPN") + " CLI not found", subtitle: note ?? "The provider CLI is not installed",
          icon: .key("warn"), item: .unavailable, inert: true, pinned: true)
  }

  public static let waitingRow = VPRow(title: "Reading the locations", subtitle: "One moment", icon: .key("loading"),
                                       item: .waiting, inert: true, pinned: true)

  public static func refusedRow(_ name: String?) -> VPRow {
    VPRow(title: "The " + (name ?? "VPN") + " list breaks the contract", subtitle: "See the console", icon: .key("warn"),
          item: .refused, inert: true, pinned: true)
  }

  public static func locationRow(_ loc: VPLocation) -> VPRow {
    VPRow(title: loc.label, subtitle: loc.detail, icon: flag(loc.countryCode).map { .emoji($0) } ?? .none,
          item: .location(loc), names: loc.terms)
  }

  /// The list: the action row on an empty field, the waiting or refused row while there are no
  /// places, then every place.
  public static func rows(_ v: VPView) -> [VPRow] {
    guard v.available else { return [unavailableRow(v.name, note: v.note)] }
    var out: [VPRow] = []
    if v.query.isEmpty { out.append(actionRow(v.current, target: v.target, cache: v.cache, name: v.name)) }
    if v.refused { out.append(refusedRow(v.name)) } else if v.cache.isEmpty { out.append(waitingRow) }
    return out + v.cache.map(locationRow)
  }
}
