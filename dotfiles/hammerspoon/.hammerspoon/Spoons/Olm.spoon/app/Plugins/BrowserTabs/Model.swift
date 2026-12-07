// Browser tabs' pure half, step 7.10a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BROWSERTABS.md, the
// twin of plugins/browsertabs/model.lua, held to the cases test/browsertabs-record.lua records into
// test/fixtures/browsertabs/model.json. Strings are compared by their bytes, as Lua compares them.

import Foundation

/// One open tab, as a script lists it, stamped with its browser.
public struct BTTab: Sendable, Equatable {
  public var bundleID: String?
  public var browser: String?
  public var windowID: String
  public var windowIndex: Int
  public var tabIndex: Int
  public var title: String
  public var url: String
  public var active: Bool
  public init(bundleID: String? = nil, browser: String? = nil, windowID: String = "", windowIndex: Int = 0,
              tabIndex: Int = 0, title: String = "", url: String = "", active: Bool = false) {
    self.bundleID = bundleID
    self.browser = browser
    self.windowID = windowID
    self.windowIndex = windowIndex
    self.tabIndex = tabIndex
    self.title = title
    self.url = url
    self.active = active
  }
}

/// What is true of a browser now.
public struct BTStatus: Sendable, Equatable {
  public var name: String
  public var bundleID: String
  public var enabled: Bool
  public var installed: Bool
  public var running: Bool
  public init(name: String, bundleID: String, enabled: Bool, installed: Bool, running: Bool) {
    self.name = name
    self.bundleID = bundleID
    self.enabled = enabled
    self.installed = installed
    self.running = running
  }
}

/// Who holds the grant and where the detail is said.
public struct BTVoice: Sendable, Equatable {
  public var who: String
  public var log: String
}

/// What choosing a row does.
public enum BTItem: Sendable, Equatable {
  case tab(BTTab)
  /// Says something and does nothing, a permission row's key and browser when it is one.
  case noop(bundleID: String?, key: String?)
  case request(bundleID: String, key: String)
  case openSettings(bundleID: String, key: String)
}

public enum BTIcon: Sendable, Equatable {
  /// The browser's application icon, by bundle id.
  case app(String?)
  /// One of the manifest's icons, by key.
  case key(String)
}

/// A row of the list, the Lua row's fields.
public struct BTRow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var filterText: String?
  public var names: [String]?
  public var keywords: String?
  public var bonus: Double?
  public var icon: BTIcon
  public var item: BTItem
  public var enabled: Bool?
  public var pinned = false
}

/// A choice of the Browsers action.
public struct BTChoice: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var value: String
  public var enabled: Bool
  public var on: Bool?
  public var icon: String?
}

/// Which of a browser's windows a tab lives in, or why the browser itself is raised.
public enum BTWindowChoice: Sendable, Equatable {
  case found(index: Int, by: String)
  case none(String)
}

public enum BTModel {
  public static let placeholder = "Search open tabs"
  public static let settingsURL = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
  public static let notPermitted = "notPermitted"
  public static let hammerspoon = BTVoice(who: "Hammerspoon", log: "see the Hammerspoon console")
  public static let olm = BTVoice(who: "Olm", log: "see Olm's log")

  public enum State {
    public static let granted = "granted"
    public static let notDetermined = "notDetermined"
    public static let denied = "denied"
    public static let notRunning = "notRunning"
    public static let noTarget = "noTarget"
    public static let unknown = "unknown"
  }

  static let permissionText = [
    "granted": "allowed", "notDetermined": "not asked yet", "denied": "refused",
    "notRunning": "cannot be checked while it is closed", "noTarget": "not answering", "unknown": "unknown",
  ]

  static func less(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }
  static func same(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

  /// Lua's %s, the C locale's white space.
  static func space(_ b: UInt8) -> Bool { b == 32 || (b >= 9 && b <= 13) }
  static func letter(_ b: UInt8) -> Bool { (b >= 65 && b <= 90) || (b >= 97 && b <= 122) }
  static func digit(_ b: UInt8) -> Bool { b >= 48 && b <= 57 }

  static func trim(_ s: String) -> String {
    let b = Array(s.utf8)
    guard let start = b.firstIndex(where: { !space($0) }), let end = b.lastIndex(where: { !space($0) }) else { return "" }
    return String(decoding: b[start...end], as: UTF8.self)
  }

  static func contains(_ hay: String, _ needle: String) -> Bool {
    let h = Array(hay.utf8), n = Array(needle.utf8)
    if n.isEmpty { return true }
    guard n.count <= h.count else { return false }
    for i in 0...(h.count - n.count) where h[i] == n[0] && Array(h[i..<(i + n.count)]) == n { return true }
    return false
  }

  /// Lua's tonumber over a string, as an id is compared: digits, an optional sign and a point,
  /// space around it allowed.
  static func number(_ s: String) -> Double? {
    let t = trim(s)
    guard !t.isEmpty, t.utf8.allSatisfy({ digit($0) || $0 == 46 || $0 == 45 || $0 == 43 || $0 == 101 || $0 == 69 }) else {
      return nil
    }
    return Double(t)
  }

  // MARK: a tab

  public static func keyFor(_ bundleID: String?, _ url: String?) -> String { (bundleID ?? "") + "\0" + (url ?? "") }

  /// The host for a subtitle, www. dropped, the whole string when it is no URL.
  public static func hostOf(_ url: String?) -> String {
    let s = url ?? ""
    let b = Array(s.utf8)
    guard let first = b.first, letter(first) else { return s }
    var i = 1
    while i < b.count, letter(b[i]) || digit(b[i]) || b[i] == 43 || b[i] == 46 || b[i] == 45 { i += 1 }
    guard i + 2 < b.count + 0, b.count >= i + 3, b[i] == 58, b[i + 1] == 47, b[i + 2] == 47 else { return s }
    let start = i + 3
    var end = start
    while end < b.count, b[end] != 47, b[end] != 63, b[end] != 35 { end += 1 }
    guard end > start else { return s }
    var host = Array(b[start..<end])
    if host.starts(with: Array("www.".utf8)) { host.removeFirst(4) }
    return String(decoding: host, as: UTF8.self)
  }

  public static func titleOf(_ t: BTTab) -> String {
    if !t.title.isEmpty { return t.title }
    return t.url.isEmpty ? "Untitled" : t.url
  }

  /// Lua's tostring of a decoded JSON value, an integral number without a point.
  public static func luaString(_ v: Any) -> String {
    if let s = v as? String { return s }
    if let n = v as? NSNumber {
      if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue ? "true" : "false" }
      let d = n.doubleValue
      if d == d.rounded(), abs(d) < 9.007_199_254_740_992e15 { return String(Int64(d)) }
      return String(d)
    }
    return String(describing: v)
  }

  /// Lua's tonumber of a decoded JSON value, a string read as a number, a boolean as nothing.
  public static func luaNumber(_ v: Any?) -> Int? {
    if let n = v as? NSNumber {
      if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
      return Int(exactly: n.doubleValue.rounded()) ?? Int(n.doubleValue)
    }
    if let s = v as? String, let d = number(s) { return Int(d) }
    return nil
  }

  static func isTrue(_ v: Any?) -> Bool {
    guard let n = v as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID() && n.boolValue
  }

  /// A script's decoded answer as tabs, an entry that is no object dropped.
  public static func listing(_ data: Any?) -> [BTTab] {
    guard let list = data as? [Any] else { return [] }
    var out: [BTTab] = []
    // An empty Lua table reaches JSON as [], and Lua keeps it as a tab of defaults.
    for item in list {
      guard let e = item as? [String: Any] ?? ((item as? [Any])?.isEmpty == true ? [:] : nil) else { continue }
      out.append(BTTab(windowID: e["windowID"].map(luaString) ?? "", windowIndex: luaNumber(e["windowIndex"]) ?? 0,
        tabIndex: luaNumber(e["tabIndex"]) ?? 0, title: e["title"] as? String ?? "", url: e["url"] as? String ?? "",
        active: isTrue(e["active"])))
    }
    return out
  }

  // MARK: the order

  static func windowBefore(_ a: String, _ b: String) -> Bool? {
    if let na = number(a), let nb = number(b) { return na == nb ? nil : na < nb }
    return same(a, b) ? nil : less(a, b)
  }

  /// The resting order: each browser in the order named, a browser not named after them, its windows
  /// by id, each window's tabs along its tab bar, arrival breaking every remaining tie.
  public static func resting(_ tabs: [BTTab], browserRank: [String: Int]) -> [BTTab] {
    let list = tabs.enumerated().sorted { x, y in
      let a = x.element, b = y.element
      let ra = a.bundleID.flatMap { browserRank[$0] } ?? Int.max
      let rb = b.bundleID.flatMap { browserRank[$0] } ?? Int.max
      if ra != rb { return ra < rb }
      if let w = windowBefore(a.windowID, b.windowID) { return w }
      if a.tabIndex != b.tabIndex { return a.tabIndex < b.tabIndex }
      return x.offset < y.offset
    }
    return list.map(\.element)
  }

  /// The resting order with the tabs opened here leading, the last opened first.
  public static func ordered(_ tabs: [BTTab], browserRank: [String: Int], ranks: [String: Int]) -> [BTTab] {
    let rest0 = resting(tabs, browserRank: browserRank)
    var seen: [(t: BTTab, r: Int, i: Int)] = [], rest: [BTTab] = []
    for (i, t) in rest0.enumerated() {
      if let r = ranks[keyFor(t.bundleID, t.url)] { seen.append((t, r, i)) } else { rest.append(t) }
    }
    seen.sort { $0.r != $1.r ? $0.r < $1.r : $0.i < $1.i }
    return seen.map(\.t) + rest
  }

  /// What a listing is made of, identity and title in order.
  public static func signature(_ tabs: [BTTab]) -> String {
    tabs.map { [$0.bundleID ?? "", $0.url, $0.title].joined(separator: "\0") }.joined(separator: "\u{1}")
  }

  // MARK: the rows

  public static func tabRow(_ t: BTTab, bonus: Double?) -> BTRow {
    var parts: [String] = t.browser.map { [$0] } ?? []
    let host = hostOf(t.url)
    if !host.isEmpty { parts.append(host) }
    let title = titleOf(t)
    var names: [String] = []
    if !host.isEmpty { names.append(host) }
    if !t.url.isEmpty, !same(t.url, host) { names.append(t.url) }
    return BTRow(title: title, subtitle: parts.joined(separator: " · "), filterText: title, names: names,
      keywords: t.browser, bonus: bonus, icon: .app(t.bundleID), item: .tab(t))
  }

  public static func tabRows(_ tabs: [BTTab], ranks: [String: Int]) -> [BTRow] {
    var observed: [Int: Int] = [:], count = 0
    for (i, t) in tabs.enumerated() where ranks[keyFor(t.bundleID, t.url)] != nil {
      count += 1
      observed[i] = count
    }
    return tabs.enumerated().map { i, t in
      tabRow(t, bonus: observed[i].map { Double(count - $0 + 1) / Double(count) })
    }
  }

  static func glyph(_ title: String, _ subtitle: String, _ icon: String, _ item: BTItem, _ enabled: Bool) -> BTRow {
    var r = BTRow(title: title, subtitle: subtitle, icon: .key(icon), item: item, enabled: enabled)
    r.pinned = true
    return r
  }

  /// Why there is nothing to list, pinned, the most actionable reason first.
  public static func emptyRows(loading: Bool, statuses: [BTStatus], errors: [String: String], where place: String?,
                               voice: BTVoice) -> [BTRow] {
    let place = place ?? "with Browsers in Actions"
    if loading { return [glyph("Reading tabs", "Asking the browsers that are open", "reading", .noop(bundleID: nil, key: nil), false)] }
    let refused = statuses.filter { errors[$0.bundleID] == notPermitted }.map(\.name)
    if !refused.isEmpty {
      return [glyph(voice.who + " may not read " + refused.joined(separator: ", "), "macOS is holding its tabs back",
        "permission", .noop(bundleID: nil, key: nil), false)]
    }
    let on = statuses.filter { $0.enabled && $0.installed }
    if on.isEmpty {
      return [glyph("No browser is switched on", "Switch one on " + place, "none", .noop(bundleID: nil, key: nil), false)]
    }
    if !on.contains(where: \.running) {
      return [glyph("No browser is open", "Nothing to list until one is running", "none", .noop(bundleID: nil, key: nil), false)]
    }
    return [glyph("No open tabs", "The browsers that are open reported none", "none", .noop(bundleID: nil, key: nil), false)]
  }

  public static func statusText(_ s: BTStatus, perm: String?) -> String {
    if !s.installed { return "Not installed" }
    if !s.enabled { return "Off" }
    var parts = ["On", s.running ? "open" : "closed"]
    if let perm { parts.append(permissionText[perm] ?? perm) }
    return parts.joined(separator: ", ")
  }

  /// A browser's permission row when its permission asks something.
  public static func attentionRow(_ s: BTStatus, perm: String?, voice: BTVoice) -> BTRow? {
    let key = s.bundleID + ".permission"
    switch perm {
    case State.notDetermined?:
      if s.running {
        return glyph("Ask " + s.name + " for permission", "macOS will ask whether " + voice.who + " may read " + s.name, "ask",
          .request(bundleID: s.bundleID, key: key), true)
      }
      return glyph("Open " + s.name + " first", "Permission can only be asked while it runs", "warn",
        .noop(bundleID: s.bundleID, key: key), false)
    case State.denied?:
      return glyph("Open Automation settings for " + s.name, "macOS never asks twice, so this is changed by hand",
        "permission", .openSettings(bundleID: s.bundleID, key: key), true)
    case State.unknown?, State.noTarget?:
      return glyph("Permission for " + s.name + " cannot be read", "The tab list still works, " + voice.log, "warn",
        .noop(bundleID: s.bundleID, key: key), false)
    default:
      return nil
    }
  }

  public static func permissionRows(_ statuses: [BTStatus], perms: [String: String], voice: BTVoice) -> [BTRow] {
    statuses.filter { $0.installed && $0.enabled }.compactMap { attentionRow($0, perm: perms[$0.bundleID], voice: voice) }
  }

  /// The tab list as the tool shows it, the permission rows first, then every tab or the reason.
  public static func listRows(loading: Bool, statuses: [BTStatus], errors: [String: String], where place: String?,
                              voice: BTVoice, tabs: [BTTab], ranks: [String: Int], perms: [String: String]) -> [BTRow] {
    permissionRows(statuses, perms: perms, voice: voice) + (tabs.isEmpty
      ? emptyRows(loading: loading, statuses: statuses, errors: errors, where: place, voice: voice)
      : tabRows(tabs, ranks: ranks))
  }

  public static func choices(_ statuses: [BTStatus], perms: [String: String]) -> [BTChoice] {
    statuses.map { s in
      BTChoice(title: s.name, subtitle: statusText(s, perm: perms[s.bundleID]), value: s.bundleID, enabled: s.installed,
        on: s.installed ? s.enabled : nil, icon: s.installed ? nil : "warn")
    }
  }

  public static func isEnabled(stored: [String: Bool], defaults: [String], bundleID: String) -> Bool {
    if let v = stored[bundleID] { return v }
    return defaults.contains(bundleID)
  }

  // MARK: the switches in a file

  /// The switches a file's decoded value holds, or nil when it is no map from bundle id to on.
  /// An empty map may arrive as an empty list.
  public static func browsersFrom(_ v: Any?) -> [String: Bool]? {
    if let list = v as? [Any] { return list.isEmpty ? [:] : nil }
    guard let d = v as? [String: Any] else { return nil }
    var out: [String: Bool] = [:]
    for (k, on) in d {
      guard let n = on as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return nil }
      out[k] = n.boolValue
    }
    return out
  }

  /// The switches the setting kept before the file, each entry kept only when it is the right shape.
  public static func seedBrowsers(_ v: Any?) -> [String: Bool] {
    guard let d = v as? [String: Any] else { return [:] }
    return d.compactMapValues { on in
      guard let n = on as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return nil }
      return n.boolValue
    }
  }

  // MARK: what the scripts and the probe say

  public static func readError(_ stderr: String?) -> String {
    let why = stderr ?? ""
    let lower = String(decoding: why.utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 }, as: UTF8.self)
    if contains(why, "-1743") || contains(lower, "not authori") || contains(lower, "not permitted") { return notPermitted }
    let t = trim(why)
    return t.isEmpty ? "the browser did not answer" : t
  }

  public static func stateOf(_ status: Int) -> String {
    switch status {
    case 0: return State.granted
    case -1744: return State.notDetermined
    case -1743: return State.denied
    case -600: return State.notRunning
    case -1728: return State.noTarget
    default: return State.unknown
    }
  }

  public static func activateArgs(_ bundleID: String, _ tab: BTTab) -> [String] {
    [bundleID, tab.windowID, tab.tabIndex == 0 ? "" : String(tab.tabIndex), tab.url]
  }

  /// Which of a browser's windows a chosen tab lives in: by id, else the one whose title contains
  /// the window's name, else the tab's title, each only when exactly one matches.
  public static func windowFor(_ windows: [(id: String, title: String)], windowID: String?, windowName: String?,
                               tabTitle: String?) -> BTWindowChoice {
    let wid = windowID ?? ""
    if !wid.isEmpty, let i = windows.firstIndex(where: { same($0.id, wid) }) { return .found(index: i, by: "id") }
    var tried = 0
    for (want, by) in [(windowName ?? "", "name"), (tabTitle ?? "", "title")] where !want.isEmpty {
      tried += 1
      let hits = windows.indices.filter { contains(windows[$0].title, want) }
      if hits.count == 1 { return .found(index: hits[0], by: by) }
    }
    return .none(tried == 0 ? "no id, no name and no title to match on" : "no single window matched the name or the title")
  }
}
