// Processes' pure half, the port of plugins/processes/model.lua, step 7.8a of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-PROCESSES.md, held to test/fixtures/processes/model.json. Every rule's reason is in
// the Lua and in plugins/processes/AGENTS.md. Text is read and cut by its bytes, as Lua's patterns
// read it, and lowered ASCII only, as Lua's lower is.

import Foundation

// MARK: The values

/// One line of `ps -Ao pid=,ppid=,pgid=,rss=,etime=,args=`.
public struct PRProc: Sendable, Equatable {
  public var pid: Int, ppid: Int, pgid: Int, rss: Int, uptime: Int, args: String
  public init(pid: Int, ppid: Int, pgid: Int, rss: Int, uptime: Int, args: String) {
    self.pid = pid; self.ppid = ppid; self.pgid = pgid; self.rss = rss; self.uptime = uptime; self.args = args
  }
}

/// A member of a group's walk.
public struct PRMember: Sendable, Equatable {
  public var pid: Int?, ppid: Int?, depth: Int, label: String?
  public init(pid: Int?, ppid: Int? = nil, depth: Int = 0, label: String? = nil) {
    self.pid = pid; self.ppid = ppid; self.depth = depth; self.label = label
  }
}

/// A row as a source builds it and the merge titles it.
public struct PRRow: Sendable, Equatable {
  public var source: String?
  public var key: String?
  public var title: String?
  public var runtime: String?
  public var pid: Int?
  public var pgid: Int?
  public var ports: [Int] = []
  public var cwd: String?
  public var command: String?
  public var commandFull: String?
  public var status: String?
  public var startedAt: Int?
  public var rss: Int?
  public var tier: Int?
  public var tree: [PRMember] = []
  public var containerId: String?
  public var containerName: String?
  public init() {}
}

/// The person's policy as the sources read it.
public struct PRPolicy: Sendable, Equatable {
  public var runtimes: Set<String> = []
  public var ignore: [String] = []
  public var devRoots: [String] = []
  public var genericDirs: Set<String> = []
  public var grace: Int = 3
  public var confirmAbove: Int = 8
  public var timeout: Double = 5
  public init() {}
}

/// processes.toml's table, every field optional.
public struct PRPolicyOptions: Sendable, Equatable {
  public var runtimes: [String]?
  public var ignoreCommands: [String]?
  public var devRoots: [String]?
  public var genericDirs: [String]?
  public var scanTimeoutSeconds: Double?
  public var graceSeconds: Int?
  public var confirmAbove: Int?
  public var metrics = PRMetricConfig()
  public init() {}

  /// Read from the table the config holds, a key of the wrong type left out.
  public init(json: [String: Any]?) {
    let j = json ?? [:]
    runtimes = j["runtimes"] as? [String]
    ignoreCommands = j["ignoreCommands"] as? [String]
    devRoots = j["devRoots"] as? [String]
    genericDirs = j["genericDirs"] as? [String]
    scanTimeoutSeconds = PRModel.number(j["scanTimeoutSeconds"])
    let stop = j["stop"] as? [String: Any] ?? [:]
    graceSeconds = PRModel.number(stop["graceSeconds"]).map { Int($0) }
    confirmAbove = PRModel.number(stop["confirmAbove"]).map { Int($0) }
    metrics = PRMetricConfig(json: j["metrics"] as? [String: Any])
  }
}

/// The sampler's settings, each nil where the config says nothing.
public struct PRMetricConfig: Sendable, Equatable {
  public var intervalSeconds: Double?
  public var historySamples: Int?
  public var cpuWeight: Double?
  public var memWeight: Double?
  public var memReferenceMb: Double?
  public init() {}
  public init(json: [String: Any]?) {
    let j = json ?? [:]
    intervalSeconds = PRModel.number(j["intervalSeconds"])
    historySamples = PRModel.number(j["historySamples"]).map { Int($0) }
    cpuWeight = PRModel.number(j["cpuWeight"])
    memWeight = PRModel.number(j["memWeight"])
    memReferenceMb = PRModel.number(j["memReferenceMb"])
  }
}

/// A listening process and its ports in the order lsof named them.
public struct PRListener: Sendable, Equatable {
  public var pid: Int, command: String?, ports: [Int]
}

/// One reading of a row, cpu nil until a delta exists.
public struct PRReading: Sendable, Equatable {
  public var cpu: Double?, rss: Int?, score: Double, at: Double
  public init(cpu: Double?, rss: Int?, score: Double = 0, at: Double = 0) {
    self.cpu = cpu; self.rss = rss; self.score = score; self.at = at
  }
}

/// `ps -Ao pid=,pgid=,rss=,time=` at a monotonic time.
public struct PRSnapshot: Sendable {
  public var at: Double
  public var cpu: [Int: Double] = [:]
  public var rss: [Int: Int] = [:]
  public var group: [Int: [Int]] = [:]
}

/// What the sampler keeps for an open list.
public struct PRSampleState: Sendable {
  public var prev: PRSnapshot?
  public var history: [String: [PRReading]] = [:]
  public var samples = 0
  public init() {}
}

/// What the sampler watches.
public struct PRTarget: Sendable, Equatable {
  public var key: String?, pid: Int?, pgid: Int?
  public init(key: String?, pid: Int?, pgid: Int?) { self.key = key; self.pid = pid; self.pgid = pgid }
}

/// A stop's verdict over the group read at the moment of the stop.
public enum PRVerdict: Sendable, Equatable {
  case done(String)
  case refused(String)
  case confirm(String)
  case signal(signal: String, target: String, label: String)
}

/// One row of the list, as the model words it.
public struct PRListRow: Sendable, Equatable {
  public var key: String?
  public var title: String
  public var subtitle: String
  public var glyph: String?
  public var icon: String?
  public var inert = false
  public var filterText: String?
  public var keywords: [String] = []
  public var bonus: Double?
}

/// One of the two answers a confirmation shows.
public struct PRConfirmRow: Sendable, Equatable {
  public var title: String, subtitle: String, icon: String, confirm: Bool
}

/// A live block's figures and its line's values and scale.
public struct PRStrip: Sendable, Equatable {
  public var facts: String, values: [Double], lo: Double, hi: Double
}

/// A static section of the pane.
public struct PRSection: Sendable, Equatable {
  public var heading: String, text: String, color: String
}

/// A glyph in the patched Nerd Font, its tint on a dark list, and whether it is drawn in the system font.
public struct PRGlyph: Sendable, Equatable {
  public var glyph: String, tint: String, system: Bool
}

// MARK: The model

public enum PRModel {
  public static let commandMax = 120
  public static let subtitleMax = 150
  public static let cpuFloor = 5.0
  public static let warmupSeconds = 0.4
  public static let defaultInterval = 1.5
  public static let defaultHistory = 60
  public static let defaultCpuWeight = 0.7
  public static let defaultMemWeight = 0.3
  public static let defaultMemReferenceMb = 1024.0
  public static let placeholder = "Search project, port, runtime"

  public static let procsArgs = ["-Ao", "pid=,ppid=,pgid=,rss=,etime=,args="]
  public static let groupsArgs = ["-Ao", "pid=,pgid="]
  public static let sampleArgs = ["-Ao", "pid=,pgid=,rss=,time="]
  public static let dockerFormat = "{{.ID}}|{{.Names}}|{{.Image}}|{{.Ports}}|{{.Status}}"
  public static let dockerArgs = ["ps", "--format", dockerFormat]

  static func number(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }

  // MARK: Bytes, as Lua reads them

  static func bytes(_ s: String) -> [UInt8] { Array(s.utf8) }
  static func text(_ b: ArraySlice<UInt8>) -> String { String(decoding: b, as: UTF8.self) }
  static func text(_ b: [UInt8]) -> String { String(decoding: b, as: UTF8.self) }
  /// Lua's %s: space, tab, newline, vertical tab, form feed, return.
  static func space(_ c: UInt8) -> Bool { c == 32 || (c >= 9 && c <= 13) }
  static func digit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }
  static func lower(_ s: String) -> String {
    text(bytes(s).map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 })
  }
  static func hasPrefix(_ s: String, _ p: String) -> Bool {
    let a = bytes(s), b = bytes(p)
    return a.count >= b.count && Array(a[0..<b.count]) == b
  }
  /// Lua's lines over [^\r\n]+.
  static func lines(_ s: String) -> [[UInt8]] {
    bytes(s).split(whereSeparator: { $0 == 10 || $0 == 13 }).map(Array.init)
  }
  static func dropSpaces(_ s: String) -> [UInt8] { bytes(s).filter { !space($0) } }
  static func int(_ b: ArraySlice<UInt8>) -> Int? {
    guard !b.isEmpty, b.allSatisfy(digit) else { return nil }
    return Int(text(b))
  }
  /// Lua's tonumber over a whole string, decimal only, surrounding space allowed.
  static func luaNumber(_ s: String) -> Double? {
    let t = s.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r\u{0B}\u{0C}"))
    guard !t.isEmpty, t.utf8.allSatisfy({ digit($0) || $0 == 46 || $0 == 43 || $0 == 45 || $0 == 101 || $0 == 69 }) else {
      return nil
    }
    return Double(t)
  }
  static func luaInt(_ s: String) -> Int? {
    guard let d = luaNumber(s), d == d.rounded(), abs(d) < 9e15 else { return nil }
    return Int(d)
  }

  /// Fields of digits, each followed by at least one space, from i. Answers the numbers and where the
  /// spaces after the last one end, nil when a field is not all digits.
  static func digitFields(_ b: [UInt8], from i: Int, count: Int) -> ([Int], Int)? {
    var i = i, out: [Int] = []
    for _ in 0..<count {
      let start = i
      while i < b.count, digit(b[i]) { i += 1 }
      guard i > start, let n = Int(text(b[start..<i])) else { return nil }
      out.append(n)
      let gap = i
      while i < b.count, space(b[i]) { i += 1 }
      if i == gap { return nil }
    }
    return (out, i)
  }

  // MARK: Time, size and paths

  public static func etimeSeconds(_ s: String?) -> Int {
    guard let s else { return 0 }
    let b = dropSpaces(s)
    var days = 0, rest = b[...]
    if let dash = b.firstIndex(of: 45) {
      guard let d = int(b[..<dash]) else { return 0 }
      days = d
      rest = b[(dash + 1)...]
      let parts = rest.split(separator: 58, omittingEmptySubsequences: false)
      guard parts.count == 3, let h = int(parts[0]), let m = int(parts[1]), let sec = int(parts[2]) else { return 0 }
      return days * 86400 + h * 3600 + m * 60 + sec
    }
    let parts = rest.split(separator: 58, omittingEmptySubsequences: false)
    let ns = parts.map { int($0) }
    if ns.contains(where: { $0 == nil }) { return 0 }
    let v = ns.map { $0! }
    if v.count == 3 { return v[0] * 3600 + v[1] * 60 + v[2] }
    if v.count == 2 { return v[0] * 60 + v[1] }
    return 0
  }

  public static func humanDuration(_ seconds: Double?) -> String {
    let s = Int((seconds ?? 0).rounded(.down))
    if s < 60 { return "\(s)s" }
    if s < 3600 { return "\(s / 60)m" }
    if s < 86400 { return "\(s / 3600)h" }
    return "\(s / 86400)d"
  }

  public static func humanBytes(_ kb: Double?) -> String {
    let k = kb ?? 0
    if k < 1024 { return String(format: "%d", Int(k)) + " KB" }
    if k < 1024 * 1024 { return "\(Int((k / 1024 + 0.5).rounded(.down))) MB" }
    return String(format: "%.1f GB", k / 1024 / 1024)
  }

  static func stripSlashes(_ path: String) -> [UInt8] {
    var b = bytes(path)
    while b.last == 47 { b.removeLast() }
    return b
  }

  public static func basename(_ path: String?) -> String? {
    guard let path, !path.isEmpty else { return nil }
    let b = stripSlashes(path)
    let start = (b.lastIndex(of: 47).map { $0 + 1 }) ?? 0
    return start < b.count ? text(b[start...]) : nil
  }

  public static func dirname(_ path: String?) -> String? {
    guard let path, !path.isEmpty else { return nil }
    let b = stripSlashes(path)
    guard let slash = b.lastIndex(of: 47), slash + 1 < b.count else { return nil }
    return text(b[..<slash])
  }

  /// Whitespace runs folded to one space and the ends trimmed, cut to max bytes with an ellipsis.
  public static func elide(_ s: String?, _ max: Int? = nil) -> String? {
    guard let s else { return nil }
    var out: [UInt8] = [], inSpace = false
    for c in bytes(s) {
      if space(c) {
        if !inSpace { out.append(32) }
        inSpace = true
      } else {
        out.append(c)
        inSpace = false
      }
    }
    if out.first == 32 { out.removeFirst() }
    if out.last == 32 { out.removeLast() }
    if let max, out.count > max { return text(out[0..<Swift.max(0, max - 1)]) + "…" }
    return text(out)
  }

  // MARK: The process table

  /// `ps -Ao pid=,ppid=,pgid=,rss=,etime=,args=` by pid and each group's members in the order printed.
  public static func parseProcs(_ out: String) -> (byPid: [Int: PRProc], byPgid: [Int: [PRProc]]) {
    var byPid: [Int: PRProc] = [:], byPgid: [Int: [PRProc]] = [:]
    for line in lines(out) {
      var i = 0
      while i < line.count, space(line[i]) { i += 1 }
      guard let (n, after) = digitFields(line, from: i, count: 4) else { continue }
      i = after
      let start = i
      while i < line.count, !space(line[i]) { i += 1 }
      guard i > start else { continue }
      let etime = text(line[start..<i])
      while i < line.count, space(line[i]) { i += 1 }
      let p = PRProc(pid: n[0], ppid: n[1], pgid: n[2], rss: n[3], uptime: etimeSeconds(etime), args: text(line[i...]))
      byPid[p.pid] = p
      byPgid[p.pgid, default: []].append(p)
    }
    return (byPid, byPgid)
  }

  /// A group as a pre order walk, roots and children each by pid.
  public static func orderGroup(_ members: [PRProc], _ max: Int?) -> [PRMember] {
    var inGroup = Set<Int>(), children: [Int: [PRProc]] = [:], roots: [PRProc] = []
    for p in members { inGroup.insert(p.pid) }
    for p in members {
      if inGroup.contains(p.ppid) { children[p.ppid, default: []].append(p) } else { roots.append(p) }
    }
    var ordered: [PRMember] = []
    func walk(_ p: PRProc, _ depth: Int) {
      ordered.append(PRMember(pid: p.pid, ppid: p.ppid, depth: depth, label: elide(p.args, max) ?? "?"))
      for kid in (children[p.pid] ?? []).sorted(by: { $0.pid < $1.pid }) { walk(kid, depth + 1) }
    }
    for root in roots.sorted(by: { $0.pid < $1.pid }) { walk(root, 0) }
    return ordered
  }

  // MARK: The policy

  public static func policy(_ o: PRPolicyOptions, home: String?) -> PRPolicy {
    var p = PRPolicy()
    p.grace = o.graceSeconds ?? 3
    p.confirmAbove = o.confirmAbove ?? 8
    p.timeout = o.scanTimeoutSeconds ?? 5
    p.runtimes = Set((o.runtimes ?? []).map(lower))
    p.ignore = (o.ignoreCommands ?? []).map(lower)
    p.devRoots = (o.devRoots ?? []).map { (home ?? "") + "/" + $0 }
    p.genericDirs = Set((o.genericDirs ?? []).map(lower))
    return p
  }

  /// Why a source cannot scan under this policy, nil when it can.
  public static func unconfigured(_ source: String, _ p: PRPolicy) -> String? {
    if source == "ports" {
      if p.runtimes.isEmpty && p.devRoots.isEmpty { return "not configured, no runtimes or dev roots" }
    } else if source == "runtimes" {
      if p.runtimes.isEmpty { return "not configured, no runtimes" }
      if p.devRoots.isEmpty { return "not configured, no dev roots" }
    }
    return nil
  }

  public static func ignored(_ p: PRPolicy, _ command: String?) -> Bool {
    let c = lower(command ?? "")
    return p.ignore.contains { hasPrefix(c, $0) }
  }

  public static func underDevRoot(_ p: PRPolicy, _ cwd: String?) -> Bool {
    guard let cwd else { return false }
    return p.devRoots.contains { hasPrefix(cwd, $0) }
  }

  // MARK: The tool calls

  public static func listenArgs(_ user: String?) -> [String] {
    var args = ["-a", "-nP", "-iTCP", "-sTCP:LISTEN", "-Fpcn"]
    if let user, !user.isEmpty { args.insert(contentsOf: ["-u", user], at: 1) }
    return args
  }

  public static func cwdArgs(_ pids: [Int]) -> [String] {
    ["-a", "-p", pids.map(String.init).joined(separator: ","), "-d", "cwd", "-Fpn"]
  }

  public static func namesArgs(_ user: String?) -> [String] {
    if let user, !user.isEmpty { return ["-U", user, "-o", "pid=,ucomm="] }
    return ["-Ao", "pid=,ucomm="]
  }

  // MARK: The parsers

  public static func parseListeners(_ out: String) -> [Int: PRListener] {
    var byPid: [Int: PRListener] = [:], seen: [Int: Set<Int>] = [:]
    var pid: Int?
    for line in lines(out) {
      let tag = line[0], value = text(line[1...])
      if tag == 112 {
        pid = luaInt(value)
        if let pid, byPid[pid] == nil {
          byPid[pid] = PRListener(pid: pid, command: nil, ports: [])
          seen[pid] = []
        }
      } else if tag == 99, let pid {
        byPid[pid]?.command = value
      } else if tag == 110, let pid, byPid[pid] != nil {
        let v = line[1...]
        var j = v.endIndex
        while j > v.startIndex, digit(v[j - 1]) { j -= 1 }
        guard j < v.endIndex, j > v.startIndex, v[j - 1] == 58, let port = Int(text(v[j...])) else { continue }
        if !(seen[pid]?.contains(port) ?? false) {
          seen[pid]?.insert(port)
          byPid[pid]?.ports.append(port)
        }
      }
    }
    return byPid
  }

  public static func parseCwds(_ out: String) -> [Int: String] {
    var byPid: [Int: String] = [:]
    var pid: Int?
    for line in lines(out) {
      let tag = line[0], value = text(line[1...])
      if tag == 112 { pid = luaInt(value) } else if tag == 110, let pid { byPid[pid] = value }
    }
    return byPid
  }

  public static func parseNames(_ out: String) -> [Int: String] {
    var byPid: [Int: String] = [:]
    for line in lines(out) {
      var i = 0
      while i < line.count, space(line[i]) { i += 1 }
      let start = i
      while i < line.count, digit(line[i]) { i += 1 }
      guard i > start, let pid = Int(text(line[start..<i])) else { continue }
      let gap = i
      while i < line.count, space(line[i]) { i += 1 }
      guard i > gap else { continue }
      var end = line.count
      while end > i, space(line[end - 1]) { end -= 1 }
      if end > i { byPid[pid] = text(line[i..<end]) }
    }
    return byPid
  }

  /// The host ports of docker's Ports field, once each, sorted.
  public static func publishedPorts(_ field: String?) -> [Int] {
    var ports: [Int] = [], seen = Set<Int>()
    func inClass(_ c: UInt8) -> Bool {
      digit(c) || c == 46 || c == 91 || c == 93 || c == 58 || (c >= 97 && c <= 102) || (c >= 65 && c <= 70)
    }
    for mapping in bytes(field ?? "").split(separator: 44) {
      let m = Array(mapping)
      var i = 0
      while i < m.count, space(m[i]) { i += 1 }
      var k = i
      var found: Int?
      while true {
        if k < m.count, m[k] == 58 {
          var j = k + 1
          while j < m.count, digit(m[j]) { j += 1 }
          if j > k + 1, j + 1 < m.count, m[j] == 45, m[j + 1] == 62 {
            found = Int(text(m[(k + 1)..<j]))
            break
          }
        }
        guard k < m.count, inClass(m[k]) else { break }
        k += 1
      }
      if let n = found, !seen.contains(n) {
        seen.insert(n)
        ports.append(n)
      }
    }
    return ports.sorted()
  }

  // MARK: The rows each source builds

  static func rowOf(_ source: String, _ key: String, _ runtime: String?, _ pid: Int, _ proc: PRProc, _ ports: [Int],
                    _ cwd: String?, _ tier: Int, _ tree: [PRMember], _ now: Int) -> PRRow {
    var r = PRRow()
    r.source = source; r.key = key; r.runtime = runtime; r.pid = pid; r.pgid = proc.pgid; r.ports = ports; r.cwd = cwd
    r.command = elide(proc.args, commandMax); r.commandFull = proc.args
    r.status = "up " + humanDuration(Double(proc.uptime)); r.startedAt = now - proc.uptime
    r.rss = proc.rss; r.tier = tier; r.tree = tree
    return r
  }

  public static func listenerPids(_ listeners: [Int: PRListener], _ p: PRPolicy) -> [Int] {
    listeners.keys.sorted().filter { !ignored(p, listeners[$0]?.command) }
  }

  public static func portRows(_ pids: [Int], _ listeners: [Int: PRListener], _ procs: [Int: PRProc],
                              _ groups: [Int: [PRProc]], _ cwds: [Int: String], _ p: PRPolicy, now: Int) -> [PRRow] {
    var rows: [PRRow] = []
    for pid in pids {
      guard let entry = listeners[pid], let proc = procs[pid] else { continue }
      let cwd = cwds[pid]
      guard p.runtimes.contains(lower(entry.command ?? "")) || underDevRoot(p, cwd) else { continue }
      rows.append(rowOf("ports", "pid:\(pid)", entry.command, pid, proc, entry.ports.sorted(), cwd, 0,
        orderGroup(groups[proc.pgid] ?? [proc], commandMax), now))
    }
    return rows
  }

  public static func runtimeCandidates(_ names: [Int: String], _ procs: [Int: PRProc], _ p: PRPolicy)
    -> (candidates: [Int: String], pids: [Int]) {
    var candidates: [Int: String] = [:], pids: [Int] = []
    for pid in names.keys.sorted() {
      let name = names[pid]!
      if procs[pid] != nil, p.runtimes.contains(lower(name)), !ignored(p, name) {
        candidates[pid] = name
        pids.append(pid)
      }
    }
    return (candidates, pids)
  }

  public static func runtimeRows(_ candidates: [Int: String], _ procs: [Int: PRProc], _ groups: [Int: [PRProc]],
                                 _ cwds: [Int: String], _ p: PRPolicy, now: Int) -> [PRRow] {
    let pgids = Set(candidates.keys.compactMap { procs[$0]?.pgid }).sorted()
    var rows: [PRRow] = []
    for pgid in pgids {
      let ordered = orderGroup(groups[pgid] ?? [], commandMax)
      guard let rep = ordered.first(where: { m in m.pid.map { candidates[$0] != nil && underDevRoot(p, cwds[$0]) } ?? false })?.pid,
            let proc = procs[rep] else { continue }
      rows.append(rowOf("runtimes", "pgid:\(pgid)", candidates[rep], rep, proc, [], cwds[rep], 2, ordered, now))
    }
    return rows
  }

  public static func containerRows(_ out: String) -> [PRRow] {
    var rows: [PRRow] = []
    for line in lines(out) {
      let parts = line.split(separator: 124, maxSplits: 4, omittingEmptySubsequences: false)
      guard parts.count == 5, !parts[0].isEmpty else { continue }
      var r = PRRow()
      let id = text(parts[0]), name = text(parts[1])
      r.source = "docker"; r.key = "container:" + id; r.title = name; r.runtime = "docker"
      r.containerId = id; r.containerName = name; r.ports = publishedPorts(text(parts[3])); r.command = text(parts[2])
      r.status = text(parts[4]); r.startedAt = 0; r.tier = 1; r.tree = []
      rows.append(r)
    }
    return rows
  }

  // MARK: The merge

  public static func label(_ row: PRRow, _ genericDirs: Set<String>) -> String {
    if let t = row.title, !t.isEmpty { return t }
    if let base = basename(row.cwd) {
      if genericDirs.contains(lower(base)), let parent = basename(dirname(row.cwd)) { return parent + " / " + base }
      return base
    }
    if let r = row.runtime, let pid = row.pid { return "\(r) \(pid)" }
    return row.runtime ?? "pid " + (row.pid.map(String.init) ?? "nil")
  }

  static func less(_ a: String, _ b: String) -> Bool { bytes(a).lexicographicallyPrecedes(bytes(b)) }

  public static func merge(_ perSource: [[PRRow]], _ genericDirs: Set<String>) -> [PRRow] {
    var claimedPorts = Set<Int>(), claimedPids = Set<Int>(), kept: [PRRow] = []
    for rows in perSource {
      for var row in rows {
        let ports = row.ports
        var pids = row.pid.map { [$0] } ?? []
        pids += row.tree.compactMap(\.pid)
        let suppressed = ports.isEmpty ? pids.contains(where: claimedPids.contains) : ports.allSatisfy(claimedPorts.contains)
        if !suppressed {
          claimedPorts.formUnion(ports)
          claimedPids.formUnion(pids)
          row.title = label(row, genericDirs)
          kept.append(row)
        }
      }
    }
    return kept.sorted { a, b in
      if (a.tier ?? 0) != (b.tier ?? 0) { return (a.tier ?? 0) < (b.tier ?? 0) }
      if (a.startedAt ?? 0) != (b.startedAt ?? 0) { return (a.startedAt ?? 0) > (b.startedAt ?? 0) }
      if a.title != b.title { return less(a.title ?? "nil", b.title ?? "nil") }
      return less(a.key ?? "nil", b.key ?? "nil")
    }
  }

  // MARK: Stopping

  public static func processCount(_ n: Int) -> String { "\(n) process" + (n == 1 ? "" : "es") }

  public static func refuseTarget(_ row: PRRow) -> String? {
    guard let target = row.pgid ?? row.pid, target > 1 else { return "refusing, no safe target" }
    return nil
  }

  /// protected is each { pid, name } never to be signalled, the process asking among them.
  public static func stopVerdict(_ row: PRRow, _ procs: [Int: PRProc], _ groups: [Int: [PRProc]], force: Bool,
                                 confirmed: Bool, protected: [(pid: Int?, name: String)], confirmAbove: Int) -> PRVerdict {
    var members: [PRProc]?
    if let g = row.pgid, let m = groups[g] { members = m } else if let pid = row.pid, let p = procs[pid] { members = [p] }
    guard let members, !members.isEmpty else { return .done("already gone") }
    for p in members {
      if p.pid == 1 { return .refused("refusing, group contains launchd") }
      for guardian in protected where guardian.pid == p.pid { return .refused("refusing, group contains " + guardian.name) }
    }
    if members.count > confirmAbove && !confirmed { return .confirm("\(members.count) processes, confirm to stop") }
    let target = row.pgid.map { "-\($0)" } ?? row.pid.map(String.init) ?? ""
    return .signal(signal: force ? "KILL" : "TERM", target: target, label: processCount(members.count))
  }

  public static func survivors(_ out: String, pgid: Int?) -> Int {
    guard let pgid else { return 0 }
    var n = 0
    for line in lines(out) {
      var i = 0
      while i < line.count, space(line[i]) { i += 1 }
      guard let (f, after) = digitFields(line + [32], from: i, count: 2), after >= line.count else { continue }
      if f[1] == pgid { n += 1 }
    }
    return n
  }

  public static func stopMessage(_ step: String, label: String, err: String? = nil, grace: Int = 0) -> String? {
    switch step {
    case "killed": return "killed " + label
    case "killFailed": return "kill failed, " + (err ?? "nil")
    case "stopFailed": return "stop failed, " + (err ?? "nil")
    case "stopped": return "stopped " + label
    case "wouldNotDie": return "would not die, " + (err ?? "nil")
    case "forced": return "forced after \(grace)s, " + label
    default: return nil
    }
  }

  public static func dockerStop(_ row: PRRow, force: Bool, grace: Int, timeout: Double) -> (args: [String], budget: Double)? {
    guard let id = row.containerId else { return nil }
    return (force ? ["kill", id] : ["stop", "--time", String(grace), id], force ? timeout : Double(grace) + timeout)
  }

  public static func dockerMessage(_ row: PRRow, force: Bool, err: String?) -> String {
    if let err { return (force ? "kill failed, " : "stop failed, ") + err }
    return (force ? "killed " : "stopped ") + (row.containerName ?? row.containerId ?? "nil")
  }

  // MARK: The live sampler

  public static func cpuSeconds(_ s: String?) -> Double? {
    guard let s else { return nil }
    let b = dropSpaces(s)
    var total = 0.0, rest = b[...]
    if let dash = b.firstIndex(of: 45), let d = int(b[..<dash]) {
      total = Double(d) * 86400
      rest = b[(dash + 1)...]
    }
    let fields = rest.split(separator: 58)
    if fields.isEmpty { return nil }
    for (i, f) in fields.enumerated() {
      guard let n = luaNumber(text(f)) else { return nil }
      total += n * pow(60, Double(fields.count - 1 - i))
    }
    return total
  }

  public static func snapshot(_ out: String, at: Double) -> PRSnapshot {
    var snap = PRSnapshot(at: at)
    for line in lines(out) {
      var i = 0
      while i < line.count, space(line[i]) { i += 1 }
      guard let (n, after) = digitFields(line, from: i, count: 3) else { continue }
      i = after
      let start = i
      while i < line.count, !space(line[i]) { i += 1 }
      guard i > start else { continue }
      let time = text(line[start..<i])
      while i < line.count, space(line[i]) { i += 1 }
      guard i == line.count else { continue }
      let pid = n[0], pgid = n[1]
      snap.cpu[pid] = cpuSeconds(time) ?? 0
      snap.rss[pid] = n[2]
      snap.group[pgid, default: []].append(pid)
    }
    return snap
  }

  public static func score(cpu: Double?, rss: Int?, _ cfg: PRMetricConfig) -> Double {
    let reference = (cfg.memReferenceMb ?? defaultMemReferenceMb) * 1024
    return (cfg.cpuWeight ?? defaultCpuWeight) * ((cpu ?? 0) / 100) + (cfg.memWeight ?? defaultMemWeight) * (Double(rss ?? 0) / reference)
  }

  /// One sample laid over the state, answering the readings by key and moving the state on.
  public static func sample(_ state: inout PRSampleState, _ snap: PRSnapshot, _ targets: [PRTarget],
                            _ cfg: PRMetricConfig) -> [String: PRReading] {
    let prev = state.prev
    let elapsed = prev.map { snap.at - $0.at } ?? 0
    var readings: [String: PRReading] = [:], seen = Set<String>()
    for t in targets {
      guard let key = t.key else { continue }
      var members: [Int]?
      if let g = t.pgid, let m = snap.group[g] { members = m } else if let pid = t.pid, snap.rss[pid] != nil { members = [pid] }
      guard let members else { continue }
      seen.insert(key)
      var rss = 0, delta = 0.0, paired = false
      for pid in members {
        rss += snap.rss[pid] ?? 0
        if let before = prev?.cpu[pid], let after = snap.cpu[pid] {
          paired = true
          if after > before { delta += after - before }
        }
      }
      let cpu: Double? = (paired && elapsed > 0) ? delta / elapsed * 100 : nil
      let reading = PRReading(cpu: cpu, rss: rss, score: score(cpu: cpu, rss: rss, cfg), at: snap.at)
      readings[key] = reading
      if cpu != nil {
        var ring = state.history[key] ?? []
        ring.append(reading)
        let cap = cfg.historySamples ?? defaultHistory
        if ring.count > cap { ring.removeFirst(ring.count - cap) }
        state.history[key] = ring
      }
    }
    for key in state.history.keys where !seen.contains(key) { state.history[key] = nil }
    state.prev = snap
    state.samples += 1
    return readings
  }

  public static func nextDelay(_ samples: Int, _ cfg: PRMetricConfig) -> Double {
    samples < 2 ? warmupSeconds : (cfg.intervalSeconds ?? defaultInterval)
  }

  public static func targets(_ rows: [PRRow]) -> [PRTarget] {
    rows.compactMap { r in r.key != nil && r.pid != nil ? PRTarget(key: r.key, pid: r.pid, pgid: r.pgid) : nil }
  }

  // MARK: The icons

  // theme-exempt, brand colours of the languages and frameworks these icons stand for, never the palette's, ported from plugins/processes/model.lua
  public static let glyphs: [String: PRGlyph] = [
    "node": PRGlyph(glyph: "\u{e718}", tint: "#6CC24A", system: false),
    "bun": PRGlyph(glyph: "\u{e781}", tint: "#F2E4C8", system: false),
    "deno": PRGlyph(glyph: "\u{e781}", tint: "#A6C8FF", system: false),
    "python": PRGlyph(glyph: "\u{e606}", tint: "#4B8BBE", system: false),
    "ruby": PRGlyph(glyph: "\u{e739}", tint: "#E04A42", system: false),
    "php": PRGlyph(glyph: "\u{e608}", tint: "#8B92D4", system: false),
    "java": PRGlyph(glyph: "\u{e738}", tint: "#F89820", system: false),
    "go": PRGlyph(glyph: "\u{e626}", tint: "#00ADD8", system: false),
    "rust": PRGlyph(glyph: "\u{e7a8}", tint: "#E5A176", system: false),
    "perl": PRGlyph(glyph: "\u{e67e}", tint: "#B39DDB", system: false),
    "dotnet": PRGlyph(glyph: "\u{f013}", tint: "#B98EE0", system: false),
    "docker": PRGlyph(glyph: "\u{e650}", tint: "#2496ED", system: false),
    "compose": PRGlyph(glyph: "\u{e64f}", tint: "#2496ED", system: false),
    "web": PRGlyph(glyph: "\u{f0ac}", tint: "#22B455", system: false),
    "database": PRGlyph(glyph: "\u{e64d}", tint: "#7FB3D5", system: false),
    "next": PRGlyph(glyph: "\u{25b2}", tint: "#EDEDED", system: true),
    "nuxt": PRGlyph(glyph: "\u{e643}", tint: "#00DC82", system: false),
    "vite": PRGlyph(glyph: "\u{f0e7}", tint: "#FFC848", system: false),
    "react": PRGlyph(glyph: "\u{e625}", tint: "#61DAFB", system: false),
    "vue": PRGlyph(glyph: "\u{e6a0}", tint: "#42B883", system: false),
    "angular": PRGlyph(glyph: "\u{e753}", tint: "#DD1B16", system: false),
    "svelte": PRGlyph(glyph: "\u{e697}", tint: "#FF3E00", system: false),
    "webpack": PRGlyph(glyph: "\u{e7b2}", tint: "#8DD6F9", system: false),
    "typescript": PRGlyph(glyph: "\u{e628}", tint: "#3178C6", system: false),
    "rails": PRGlyph(glyph: "\u{e604}", tint: "#E0402B", system: false),
    "django": PRGlyph(glyph: "\u{e606}", tint: "#44B78B", system: false),
    "laravel": PRGlyph(glyph: "\u{e73f}", tint: "#F05340", system: false),
    "terminal": PRGlyph(glyph: "\u{e795}", tint: "#9AA0A6", system: false),
    "fallback": PRGlyph(glyph: "\u{f013}", tint: "#9AA0A6", system: false),
  ]

  public static let light: [String: String] = [
    "next": "#1A1A1A", "bun": "#8A7355", "deno": "#2B5EA8", "vite": "#C98A00", "nuxt": "#00A862",
    "react": "#0B96C2", "webpack": "#3D8FC7", "node": "#4E9635", "database": "#4A7FA5", "php": "#6B72B4",
    "rust": "#9C6644", "java": "#D97706",
  ]

  public static let emoji: [String: String] = [
    "node": "🟩", "bun": "🥟", "deno": "🦕",
    "python": "🐍", "ruby": "💎", "php": "🐘", "java": "☕", "go": "🐹",
    "rust": "🦀", "perl": "🐫", "dotnet": "🟪",
    "docker": "🐳", "compose": "🐳",
    "web": "🌐", "database": "🗄️",
    "next": "▲", "nuxt": "⛰️", "vite": "⚡", "react": "⚛️", "vue": "🟩",
    "angular": "🅰️", "svelte": "🟧", "webpack": "📦", "typescript": "🔷",
    "rails": "💎", "django": "🐍", "laravel": "🐘",
    "terminal": "⌨️", "fallback": "⚙️",
  ]

  public static let runtime: [String: String] = [
    "node": "node", "nodejs": "node", "node.js": "node",
    "bun": "bun", "deno": "deno",
    "python": "python", "python2": "python", "python3": "python", "pypy": "python",
    "ruby": "ruby", "irb": "ruby",
    "php": "php", "php-fpm": "php",
    "java": "java", "kotlin": "java", "scala": "java",
    "go": "go", "golang": "go",
    "rust": "rust", "cargo": "rust",
    "perl": "perl",
    "dotnet": "dotnet",
    "docker": "docker",
    "nginx": "web", "httpd": "web", "apache2": "web", "caddy": "web", "traefik": "web",
    "postgres": "database", "mysqld": "database", "redis-server": "database",
    "mongod": "database",
    "bash": "terminal", "zsh": "terminal", "sh": "terminal", "fish": "terminal",
  ]

  public static let rules: [(label: String, key: String?, needles: [String])] = [
    ("next", "next", ["next-server", "/next/dist/bin", "next dev", "next start"]),
    ("nuxt", "nuxt", ["nuxt dev", "/nuxt/bin", "nuxi"]),
    ("vite", "vite", ["/vite", "vite.config", "vite dev", "vite build"]),
    ("astro", nil, ["/astro/", "astro dev"]),
    ("remix", nil, ["remix-serve", "remix vite"]),
    ("gatsby", nil, ["gatsby develop", "/gatsby/"]),
    ("storybook", nil, ["storybook"]),
    ("nest", nil, ["@nestjs", "nest start"]),
    ("angular", "angular", ["@angular/cli", "ng serve"]),
    ("vue", "vue", ["vue-cli-service", "@vue/cli"]),
    ("svelte", "svelte", ["svelte-kit", "sveltekit", "/svelte"]),
    ("react", "react", ["react-scripts"]),
    ("webpack", "webpack", ["webpack"]),
    ("ts-node", "typescript", ["ts-node", "tsx watch"]),
    ("rails", "rails", ["rails server", "bin/rails", "/rails"]),
    ("puma", nil, ["puma"]),
    ("sidekiq", nil, ["sidekiq"]),
    ("jekyll", nil, ["jekyll serve"]),
    ("django", "django", ["manage.py runserver", "manage.py", "django"]),
    ("flask", nil, ["flask run"]),
    ("uvicorn", nil, ["uvicorn"]),
    ("gunicorn", nil, ["gunicorn"]),
    ("celery", nil, ["celery"]),
    ("laravel", "laravel", ["artisan serve", "artisan"]),
    ("symfony", nil, ["symfony serve", "bin/console"]),
    ("hugo", nil, ["hugo server"]),
    ("spring", nil, ["spring-boot", "springboot"]),
    ("compose", "compose", ["docker-compose", "docker compose"]),
  ]

  static func haystack(_ row: PRRow) -> String {
    lower([row.commandFull, row.command, row.cwd].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "))
  }

  static func contains(_ hay: String, _ needle: String) -> Bool {
    let h = bytes(hay), n = bytes(needle)
    guard !n.isEmpty else { return true }
    guard h.count >= n.count else { return false }
    for i in 0...(h.count - n.count) where h[i] == n[0] && Array(h[i..<(i + n.count)]) == n { return true }
    return false
  }

  /// The framework a row's command and cwd name, its label and icon key.
  public static func classify(_ row: PRRow) -> (label: String?, key: String?) {
    let hay = haystack(row)
    if hay.isEmpty { return (nil, nil) }
    for rule in rules where rule.needles.contains(where: { contains(hay, $0) }) { return (rule.label, rule.key) }
    return (nil, nil)
  }

  /// A row's icon key, always one of glyphs, and the label it reads as, nil to keep the runtime.
  public static func iconFor(_ row: PRRow) -> (key: String, label: String?) {
    let runtimeKey = runtime[lower(row.runtime ?? "")]
    if runtimeKey == "docker" { return (contains(haystack(row), "compose") ? "compose" : "docker", nil) }
    let (label, iconKey) = classify(row)
    let key = iconKey ?? runtimeKey ?? ""
    return (glyphs[key] == nil ? "fallback" : key, label)
  }

  // MARK: The list

  public static func titleFor(_ row: PRRow) -> String? {
    if row.ports.isEmpty { return row.title }
    return (row.title ?? "") + "   " + row.ports.map { ":\($0)" }.joined(separator: " ")
  }

  public static func staticSubtitle(_ row: PRRow, _ label: String?) -> String {
    var bits: [String] = []
    if let l = label ?? row.runtime { bits.append(l) }
    if let pid = row.pid { bits.append("pid \(pid)") }
    if let s = row.status, !s.isEmpty { bits.append(lower(s)) }
    if let c = row.command, !c.isEmpty, c != row.title { bits.append(c) }
    return bits.joined(separator: " · ")
  }

  public static func formatCpu(_ pct: Double) -> String {
    if pct < 0.05 { return "0%" }
    if pct < 10 { return String(format: "%.1f%%", pct) }
    return String(format: "%.0f%%", pct)
  }

  public static func liveSubtitle(_ row: PRRow, _ reading: PRReading?) -> String {
    var bits: [String] = []
    if let cpu = reading?.cpu { bits.append(formatCpu(cpu)) }
    if let kb = reading?.rss ?? row.rss { bits.append(humanBytes(Double(kb))) }
    return bits.joined(separator: " · ")
  }

  public static func subtitleFor(_ row: PRRow, _ label: String?, _ reading: PRReading?) -> String {
    let st = staticSubtitle(row, label), live = liveSubtitle(row, reading)
    if live.isEmpty { return elide(st, subtitleMax) ?? "" }
    if st.isEmpty { return elide(live, subtitleMax) ?? "" }
    return elide(live + " · " + st, subtitleMax) ?? ""
  }

  public static func keywordsFor(_ row: PRRow, _ label: String?) -> [String] {
    var out: [String] = []
    func add(_ v: String?) { if let v, !v.isEmpty { out.append(v) } }
    add(label)
    if row.runtime != label { add(row.runtime) }
    if row.command != row.title { add(row.command) }
    add(basename(row.cwd))
    add(row.containerName)
    return out
  }

  /// The list's rows over the rows in hand, places each key's place in the scan's order.
  public static func listRows(_ rows: [PRRow], places: [String: Int], readings: [String: PRReading]) -> [PRListRow] {
    if rows.isEmpty {
      return [PRListRow(title: "Nothing running", subtitle: "No development servers or containers found", icon: "empty",
        inert: true)]
    }
    let count = Double(rows.count)
    return rows.map { row in
      let title = titleFor(row) ?? ""
      let (key, label) = iconFor(row)
      let place = row.key.flatMap { places[$0] }
      return PRListRow(key: row.key, title: title, subtitle: subtitleFor(row, label, row.key.flatMap { readings[$0] }),
        glyph: key, filterText: title, keywords: keywordsFor(row, label),
        bonus: place.map { (count - Double($0) + 1) / count })
    }
  }

  public static func places(_ rows: [PRRow]) -> [String: Int] {
    var out: [String: Int] = [:]
    for (i, r) in rows.enumerated() { if let k = r.key { out[k] = i + 1 } }
    return out
  }

  public static func confirmRows(_ message: String?) -> [PRConfirmRow] {
    [PRConfirmRow(title: "Keep It Running", subtitle: "", icon: "keep", confirm: false),
     PRConfirmRow(title: "Stop Anyway", subtitle: message ?? "", icon: "stop", confirm: true)]
  }

  public static func byLoad(_ rows: [PRRow], _ readings: [String: PRReading]) -> [PRRow] {
    let scored = rows.enumerated().map { (i, r) in (i, r, r.key.flatMap { readings[$0]?.score } ?? -1) }
    return scored.sorted { a, b in a.2 != b.2 ? a.2 > b.2 : a.0 < b.0 }.map(\.1)
  }

  // MARK: The preview pane

  public static func trail(_ history: [PRReading]?, cpu: Bool) -> [Double] {
    (history ?? []).map { cpu ? ($0.cpu ?? 0) : Double($0.rss ?? 0) }
  }

  public static func extremes(_ values: [Double]) -> (lo: Double, hi: Double) {
    guard let first = values.first else { return (0, 0) }
    return (values.reduce(first, min), values.reduce(first, max))
  }

  public static func liveSpec(_ row: PRRow, _ reading: PRReading?, _ history: [PRReading]?) -> (cpu: PRStrip, mem: PRStrip) {
    let cpuTrail = trail(history, cpu: true), memTrail = trail(history, cpu: false)
    var facts: [String] = []
    let cpu = reading?.cpu
    if let cpu { facts.append(formatCpu(cpu)) }
    let cpuPeak = extremes(cpuTrail).hi
    if cpuPeak > (cpu ?? 0) { facts.append("peak " + formatCpu(cpuPeak)) }
    let cpuStrip = PRStrip(facts: facts.joined(separator: "   "), values: cpuTrail, lo: 0, hi: max(cpuPeak, cpuFloor))
    facts = []
    let rss = reading?.rss ?? row.rss
    if let rss { facts.append(humanBytes(Double(rss))) }
    let (memLo, memHi) = extremes(memTrail)
    if memHi > Double(rss ?? 0) { facts.append("peak " + humanBytes(memHi)) }
    return (cpuStrip, PRStrip(facts: facts.joined(separator: "   "), values: memTrail, lo: memLo, hi: memHi))
  }

  public static func sections(_ row: PRRow, home: String?) -> [PRSection] {
    var out: [PRSection] = []
    func add(_ heading: String, _ text: String?, _ color: String) {
      if let text, !text.isEmpty { out.append(PRSection(heading: heading, text: text, color: color)) }
    }
    add("PORTS", row.ports.map { ":\($0)" }.joined(separator: " · "), "foreground")
    add("DIRECTORY", row.cwd.map { cwd in
      if let home, !home.isEmpty, hasPrefix(cwd, home) { return "~" + text(bytes(cwd)[bytes(home).count...]) }
      return cwd
    }, "subtext")
    add(row.containerId != nil ? "IMAGE" : "COMMAND", row.commandFull ?? row.command, "foreground")
    add("CONTAINER", row.containerId.map { text(bytes($0).prefix(12)) }, "subtext")
    return out
  }

  public static func treeFacts(_ tree: [PRMember]) -> String { "stops " + processCount(tree.count) }

  public static func pidWidth(_ tree: [PRMember]) -> Int {
    tree.map { ($0.pid.map(String.init) ?? "?").utf8.count }.max() ?? 0
  }

  public static func treeLines(_ tree: [PRMember], width: Int) -> [String] {
    var out: [String] = [], prefix: [String] = []
    for (i, m) in tree.enumerated() {
      let depth = m.depth
      var last = true
      for other in tree[(i + 1)...] {
        if other.depth < depth { break }
        if other.depth == depth { last = false; break }
      }
      var drawn = (0..<depth).map { $0 < prefix.count ? prefix[$0] : "" }.joined()
      if depth > 0 { drawn += last ? "└─ " : "├─ " }
      while prefix.count <= depth { prefix.append("") }
      prefix[depth] = (depth > 0 && !last) ? "│  " : "   "
      let pid = m.pid.map(String.init) ?? "?"
      out.append(drawn + pid + String(repeating: " ", count: max(0, width - pid.utf8.count)) + " " + (m.label ?? ""))
    }
    return out
  }

  public static func moreLine(_ count: Int) -> String { "… \(count) more" }
}
