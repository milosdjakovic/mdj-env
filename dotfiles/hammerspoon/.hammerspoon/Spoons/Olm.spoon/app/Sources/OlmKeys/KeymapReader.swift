// keymap.toml read by the app, step 8.3a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-KEYMAP.md. A
// port of lib/keymap.lua's reader, readConfig, parseChord, mods, modsText, keyName and forSide, line
// for line, over Foundation values, so the TOML the app parses and the JSON the fixtures record read
// alike. Every problem and note is the Lua one word for word. test/fixtures/keys/*.json, the calls
// Hammerspoon's root made into lib/keymap.lua, are replayed by olm-fixtures, so the two cannot
// disagree. It is pure: the key table, the shipped leaders, the allocation and the standalone keys
// arrive as inputs, as they do in Lua.

import CoreFoundation
import Foundation

public enum KeymapReader {

  // MARK: Lua's view of a Foundation value

  /// What Lua's type() answers for a value, a JSON or TOML value read into Foundation.
  public static func luaType(_ v: Any?) -> String {
    guard let v, !(v is NSNull) else { return "nil" }
    if let n = v as? NSNumber {
      return CFGetTypeID(n as CFTypeRef) == CFBooleanGetTypeID() ? "boolean" : "number"
    }
    if v is Bool { return "boolean" }
    if v is String { return "string" }
    if v is Int || v is Double { return "number" }
    if v is [Any] || v is [String: Any] || v is [AnyHashable: Any] { return "table" }
    return "userdata"
  }

  static func isFalse(_ v: Any?) -> Bool { luaType(v) == "boolean" && (v as? Bool) == false }
  static func isTrue(_ v: Any?) -> Bool { luaType(v) == "boolean" && (v as? Bool) == true }
  /// Whether a value is Lua's true.
  public static func isTrueValue(_ v: Any?) -> Bool { isTrue(v) }
  public static func isNil(_ v: Any?) -> Bool { luaType(v) == "nil" }

  /// Lua's tostring for the values a message names.
  public static func tostring(_ v: Any?) -> String {
    switch luaType(v) {
    case "nil": return "nil"
    case "boolean": return isTrue(v) ? "true" : "false"
    case "string": return v as! String
    case "number":
      let n = v as! NSNumber
      if CFNumberIsFloatType(n) {
        let d = n.doubleValue
        if d == d.rounded(), abs(d) < 1e15 { return String(format: "%.1f", d) }
        return String(d)
      }
      return n.stringValue
    default: return "table"
    }
  }

  /// A table's keys as Lua's pairs would give them, a list's as its positions.
  static func keys(_ t: Any?) -> [Any] {
    if let a = t as? [Any] { return (0..<a.count).map { $0 + 1 } }
    if let d = t as? [AnyHashable: Any] { return d.keys.map(\.base) }
    return []
  }

  /// One field of a table, a list read by position.
  static func field(_ t: Any?, _ k: Any) -> Any? {
    if let a = t as? [Any] {
      if let i = k as? Int, i >= 1, i <= a.count { return a[i - 1] }
      return nil
    }
    if let d = t as? [AnyHashable: Any], let h = k as? AnyHashable { return d[h] }
    return nil
  }

  /// Lua's # on a table, the length of its list part.
  static func len(_ t: Any?) -> Int { (t as? [Any])?.count ?? 0 }

  /// sortedKeys, every key by tostring, byte order.
  static func sortedKeys(_ t: Any?) -> [Any] {
    keys(t).sorted { Array(tostring($0).utf8).lexicographicallyPrecedes(Array(tostring($1).utf8)) }
  }

  public static func byteLess(_ a: String, _ b: String) -> Bool {
    Array(a.utf8).lexicographicallyPrecedes(Array(b.utf8))
  }

  // MARK: Spelling

  static let modAliases: [String: String] = [
    "shift": "shift", "ctrl": "ctrl", "control": "ctrl", "alt": "alt", "option": "alt", "opt": "alt",
    "cmd": "cmd", "command": "cmd",
  ]

  /// The keycode table, Hammerspoon's own, name to code and code to name.
  public struct Keycodes {
    public var byName: [String: Int]
    public var byCode: [Int: String]
    public init(byName: [String: Int], byCode: [Int: String]) {
      self.byName = byName
      self.byCode = byCode
    }
    /// From pairs of code and name, or name and code, as the fixtures record the Lua table.
    public init(pairs: [[Any]]) {
      var byName: [String: Int] = [:], byCode: [Int: String] = [:]
      for p in pairs where p.count == 2 {
        if let code = (p[0] as? NSNumber)?.intValue, luaType(p[0]) == "number", let name = p[1] as? String {
          byCode[code] = name
        } else if let name = p[0] as? String, let code = (p[1] as? NSNumber)?.intValue, luaType(p[1]) == "number" {
          byName[name] = code
        }
      }
      self.byName = byName
      self.byCode = byCode
    }
  }

  static func codeOf(_ key: Any?, _ keycodes: Keycodes?) -> Int? {
    if luaType(key) == "number" { return (key as? NSNumber)?.intValue }
    guard let s = key as? String, let keycodes else { return nil }
    return keycodes.byName[s.lowercased()]
  }

  /// obj.keyName, one spelling for a key.
  public static func keyName(_ key: Any?, _ keycodes: Keycodes?) -> String {
    if let code = codeOf(key, keycodes) {
      if let name = keycodes?.byCode[code] { return name }
      return "code\(code)"
    }
    if let s = key as? String { return s.lowercased() }
    return tostring(key)
  }

  /// obj.mods, the modifiers sorted and spelled one way, and whether the binding was a catch all.
  public static func mods(_ given: [Any]?) -> (list: [String], anyMods: Bool) {
    guard let given else { return ([], true) }
    var seen = Set<String>(), list: [String] = []
    for m in given {
      let word = tostring(m).lowercased()
      let canon = modAliases[word] ?? word
      if seen.insert(canon).inserted { list.append(canon) }
    }
    list.sort(by: byteLess)
    return (list, false)
  }

  /// obj.modsText.
  public static func modsText(_ given: [Any]?) -> String {
    let (list, anyMods) = mods(given)
    if anyMods { return "any" }
    if list.isEmpty { return "none" }
    return list.joined(separator: "+")
  }

  // MARK: Chords

  static let sections = ["keys", "leaders", "roles", "aliases", "lists"]
  static let chordMods: Set<String> = ["shift", "ctrl", "alt", "cmd", "fn"]
  static let leaderModWords: Set<String> = ["shift", "ctrl", "alt", "cmd"]
  static let triggerFields: Set<String> = ["key", "mods", "remapTo", "triggers"]

  /// What a chord may open with, a held leader, or the modifiers a named one holds, or nil for a
  /// modifier leader holding none, which no chord can open with.
  public enum ChordLeader: Equatable {
    case held
    case mods([String]?)
  }

  public struct Chord: Equatable {
    public var leader: String?
    public var mods: [String]?
    public var key: String
  }

  static func realKeycodes(_ keycodes: Keycodes?) -> Bool { codeOf("a", keycodes) != nil }

  /// obj.parseChord.
  public static func parseChord(_ text: Any?, _ leaders: [String: ChordLeader], _ keycodes: Keycodes?,
    _ allowBare: Bool, _ standalone: ((String) -> Bool)?) -> (Chord?, String?) {
    guard let text = text as? String, !text.isEmpty else { return (nil, "is not a chord") }
    var parts: [String]
    var key: String
    let lower = text.lowercased()
    if lower.utf8.count > 4, lower.hasSuffix("+pad+") {
      key = "pad+"
      parts = String(text.dropLast(5)).split(separator: "+", omittingEmptySubsequences: false).map(String.init)
    } else if lower == "pad+" {
      key = "pad+"
      parts = []
    } else {
      parts = text.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
      key = parts.removeLast()
    }
    if key.isEmpty { return (nil, "names no key, the key comes last after a plus sign") }
    var leader: String?
    var given: [String] = [], seen = Set<String>()
    for (i, part) in parts.enumerated() {
      let word = part.lowercased()
      if word.isEmpty {
        return (nil, "has an empty part between two plus signs")
      } else if chordMods.contains(word) {
        if seen.contains(word) { return (nil, "names the modifier \(word) twice") }
        seen.insert(word)
        given.append(word)
      } else if leaders[word] != nil {
        if i != 0 { return (nil, "names the leader \(word) after another part, and a chord opens with its leader") }
        leader = word
      } else {
        return (nil, "names '\(part)', which is neither a leader nor a modifier")
      }
    }
    if leader == nil, given.isEmpty, !allowBare, !(standalone?(key) ?? false) {
      return (nil, "has neither a leader nor a modifier, and a bare key would be taken from every app")
    }
    let base = leader.flatMap { leaders[$0] }
    if let leader, base == .held, seen.contains("fn") {
      return (nil, "names fn on the held leader \(leader), which compares only shift, ctrl, alt and cmd, so the chord would bind as one stating no modifier")
    }
    if let leader, case .mods(let held?)? = base {
      for m in held where seen.contains(m) {
        return (nil, "names \(m), which the leader \(leader) already holds")
      }
    }
    if realKeycodes(keycodes), codeOf(key, keycodes) == nil {
      return (nil, "names the key '\(key)', which the keyboard has no code for")
    }
    var list: [String]?
    if leader == nil || !given.isEmpty { list = mods(given).list }
    return (Chord(leader: leader, mods: list, key: keyName(key, keycodes)), nil)
  }

  /// obj.isSettingsChord.
  public static func isSettingsChord(_ key: String, _ mods: [String]?, _ leader: String?) -> Bool {
    if key != "," || leader != nil { return false }
    let m = mods ?? []
    return m.count == 1 && (m[0] == "cmd" || m[0] == "command")
  }

  static func isWordList(_ t: Any?) -> Bool {
    if luaType(t) != "table" { return false }
    if let d = t as? [String: Any] { return d.isEmpty }
    for v in t as? [Any] ?? [] {
      guard let s = v as? String, luaType(v) == "string", !s.isEmpty else { return false }
    }
    return true
  }

  static func copyValue(_ v: Any?) -> Any? { v }

  // MARK: Leaders

  /// One leader as the reader holds it, shared and changed in place as the Lua table is.
  public final class Leader {
    public var name: String
    public var key: Any?
    public var mods: [String]?
    public var remapTo: Any?
    public var policy: [String: Any] = [:]
    public var shipped: Bool?
    public var shippedKey: Any?
    public var shippedMods: [String]?
    public var person: Bool?
    init(name: String) { self.name = name }

    /// The entry as the Lua table answers it, a field left out where it is nil.
    public var foundation: [String: Any] {
      var out: [String: Any] = ["name": name, "policy": policy]
      if let key { out["key"] = key }
      if let mods { out["mods"] = mods }
      if let remapTo { out["remapTo"] = remapTo }
      if let shipped { out["shipped"] = shipped }
      if let shippedKey { out["shippedKey"] = shippedKey }
      if let shippedMods { out["shippedMods"] = shippedMods }
      if let person { out["person"] = person }
      return out
    }
  }

  static func shippedLeaders(_ shipped: Any?) -> [String: Leader] {
    var merged: [String: Leader] = [:]
    for nameKey in keys(shipped) {
      let entry = field(shipped, nameKey)
      let lower = tostring(nameKey).lowercased()
      var policy: [String: Any] = [:]
      for f in keys(entry) {
        if let s = f as? String, !triggerFields.contains(s), let v = field(entry, f) { policy[s] = v }
      }
      var key = field(entry, "key"), modsValue = field(entry, "mods")
      for t in field(entry, "triggers") as? [Any] ?? [] {
        if !isNil(field(t, "key")) { key = field(t, "key") }
        if !isNil(field(t, "mods")) { modsValue = field(t, "mods") }
      }
      let m: [String]? = isNil(modsValue) ? nil : mods(modsValue as? [Any] ?? []).list
      let l = Leader(name: lower)
      l.key = isNil(key) ? nil : key
      l.mods = m
      l.policy = policy
      l.shipped = true
      l.shippedKey = l.key
      l.shippedMods = m
      merged[lower] = l
    }
    return merged
  }

  static func listLeaders(_ merged: [String: Leader], _ out: inout [Leader]) -> (identities: [String: String], chord: [String: ChordLeader]) {
    var identities: [String: String] = [:], chord: [String: ChordLeader] = [:]
    let names = merged.keys.sorted(by: byteLess)
    for lower in names {
      let entry = merged[lower]!
      identities[lower] = lower.uppercased()
      if entry.key != nil {
        chord[lower] = .held
        out.append(entry)
      }
    }
    for lower in names {
      let entry = merged[lower]!
      if entry.key == nil {
        if let m = entry.mods { chord[lower] = .mods(m) }
        out.append(entry)
      }
    }
    return (identities, chord)
  }

  // MARK: The answer

  public struct Problem: Equatable {
    public var `where`: String
    public var why: String
    public var foundation: [String: Any] { ["where": `where`, "why": why] }
  }

  public struct KeyEntry {
    public var text: String
    public var leader: String?
    public var mods: [String]?
    public var key: String
    public var free: Bool
    public var owner: String?
    public var action: String?
    public var foundation: [String: Any] {
      var out: [String: Any] = ["text": text, "key": key, "free": free]
      if let leader { out["leader"] = leader }
      if let mods { out["mods"] = mods }
      if let owner { out["owner"] = owner }
      if let action { out["action"] = action }
      return out
    }
  }

  public struct Config {
    public var keys: [KeyEntry] = []
    public var leaders: [Leader] = []
    public var roles: [String: String] = [:]
    public var aliases: [String: [String]] = [:]
    public var lists: [String: [KeyEntry]] = [:]
    public var allocation: [String: Any]?
    public var problems: [Problem] = []
    public var notes: [String] = []

    public var foundation: [String: Any] {
      var out: [String: Any] = [
        "keys": keys.map(\.foundation), "leaders": leaders.map(\.foundation), "roles": roles,
        "aliases": aliases, "lists": lists.mapValues { $0.map(\.foundation) },
        "problems": problems.map(\.foundation), "notes": notes,
      ]
      if let allocation { out["allocation"] = allocation }
      return out
    }
  }

  public struct Options {
    /// The leaders Olm ships, lowercase name to its entry.
    public var leaders: Any?
    /// The keys a held leader may name, nil to take any.
    public var sources: Set<String>?
    /// lib/keyremap.lua's allocate, handed the held leaders as name, key and remapTo.
    public var allocate: (([[String: Any]]) -> [String: Any])?
    public var roleWords: [String] = []
    public var keycodes: Keycodes?
    public var standalone: ((String) -> Bool)?
    public init() {}
  }

  // MARK: forSide

  static let sides: Set<String> = ["app", "hammerspoon"]

  /// obj.forSide, keymap.toml as one side reads it, [app] or [hammerspoon] laid over the shared
  /// sections entry by entry, a list's table chord by chord, the other side's dropped unread.
  public static func forSide(_ config: Any?, _ side: String) -> (Any?, [Problem]) {
    var problems: [Problem] = []
    guard let config = config as? [String: Any] else { return (config, problems) }
    if !config.keys.contains(where: { sides.contains($0) }) { return (config, problems) }
    var out = config.filter { !sides.contains($0.key) }
    guard let own = config[side] else { return (out, problems) }
    guard let ownTable = own as? [String: Any] else {
      if let a = own as? [Any], a.isEmpty { return (out, problems) }
      problems.append(Problem(where: "keymap.toml \(side)", why: "is a \(luaType(own)) rather than a table of sections, so it is ignored"))
      return (out, problems)
    }
    for name in ownTable.keys.sorted(by: byteLess) {
      let layer = ownTable[name]
      if !sections.contains(name) {
        problems.append(Problem(where: "keymap.toml \(side) \(name)",
          why: "is not a section Olm reads, which are \(sections.joined(separator: ", ")), so it is ignored"))
      } else if luaType(layer) != "table" {
        problems.append(Problem(where: "keymap.toml \(side) \(name)",
          why: "is a \(luaType(layer)) rather than a table, so the section is ignored"))
      } else {
        var merged = out[name] as? [String: Any] ?? [:]
        for (k, v) in layer as? [String: Any] ?? [:] {
          if name == "lists", let inner = v as? [String: Any], let was = merged[k] as? [String: Any] {
            merged[k] = was.merging(inner) { _, new in new }
          } else {
            merged[k] = v
          }
        }
        out[name] = merged
      }
    }
    return (out, problems)
  }

  // MARK: readConfig

  /// obj.readConfig, keymap.toml as one shape, every entry checked here so the rest reads clean data.
  public static func readConfig(_ config: Any?, _ opts: Options) -> Config {
    var out = Config()
    func problem(_ where: String, _ why: String) {
      out.problems.append(Problem(where: "keymap.toml " + `where`, why: why))
    }
    var merged = shippedLeaders(opts.leaders)
    if isNil(config) {
      _ = listLeaders(merged, &out.leaders)
      return out
    }
    if luaType(config) != "table" {
      problem("itself", "answers a \(luaType(config)) rather than a table, so every key keeps its default")
      _ = listLeaders(merged, &out.leaders)
      return out
    }
    for name in sortedKeys(config) {
      let s = tostring(name)
      if !(name is String) || !sections.contains(s) {
        problem(s, "is not a section Olm reads, which are \(sections.joined(separator: ", ")), so it is ignored")
      } else if luaType(field(config, name)) != "table" {
        problem(s, "is a \(luaType(field(config, name))) rather than a table, so the section is ignored")
      }
    }
    func section(_ name: String) -> Any {
      let v = field(config, name)
      return luaType(v) == "table" ? v! : [String: Any]()
    }
    let roleWord = Set(opts.roleWords)

    let leaders = section("leaders")
    var named = Set<String>()
    func leaderMods(_ given: Any?) -> ([String]?, String?) {
      guard luaType(given) == "table", len(given) > 0, let list = given as? [Any] else {
        return (nil, "has mods that are not a list of modifiers, or an empty one")
      }
      var words: [Any] = []
      for m in list {
        let word = tostring(m).lowercased()
        if !leaderModWords.contains(word) {
          return (nil, "has mods holding '\(tostring(m))', and a leader holds only shift, ctrl, alt and cmd")
        }
        words.append(word)
      }
      return (mods(words).list, nil)
    }
    func badKey(_ key: Any?) -> String? {
      if let s = key as? String, luaType(key) == "string", opts.sources == nil || opts.sources!.contains(s) { return nil }
      let known = (opts.sources ?? []).sorted(by: byteLess)
      return "has a key of '\(tostring(key))', which is not a key Olm can make a leader"
        + (known.isEmpty ? "" : ", the keys it knows are " + known.joined(separator: ", "))
    }
    func readTriggers(_ list: Any?) -> (key: Any?, remapTo: Any?, mods: [String]?, why: String?) {
      if luaType(list) != "table" || len(list) == 0 || len(list) != sortedKeys(list).count {
        return (nil, nil, nil, "has triggers that are not a list of { key = ... } and { mods = ... } entries")
      }
      if len(list) > 2 {
        return (nil, nil, nil, "has more than two triggers, and a leader listens on at most one key and one set of modifiers")
      }
      var key: Any?, remapTo: Any?, m: [String]?
      for (i, t) in (list as! [Any]).enumerated() {
        let where_ = "has a trigger, number \(i + 1), that "
        if luaType(t) != "table" {
          return (nil, nil, nil, where_ + "is a \(luaType(t)) rather than a table of key or mods")
        }
        for f in sortedKeys(t) {
          let s = f as? String
          if s != "key" && s != "mods" && s != "remapTo" {
            return (nil, nil, nil, where_ + "states '\(tostring(f))', and a trigger holds only key, remapTo or mods")
          }
        }
        let tk = field(t, "key"), tm = field(t, "mods"), tr = field(t, "remapTo")
        if !isNil(tk), !isNil(tm) {
          return (nil, nil, nil, where_ + "states both mods and key, and one trigger is one or the other")
        } else if !isNil(tm) {
          if !isNil(tr) { return (nil, nil, nil, where_ + "states remapTo beside mods, and only a held key is remapped") }
          if m != nil {
            return (nil, nil, nil, "has two triggers of mods, and a leader listens on at most one key and one set of modifiers")
          }
          let (got, why) = leaderMods(tm)
          if got == nil { return (nil, nil, nil, why) }
          m = got
        } else if !isNil(tk) {
          if key != nil {
            return (nil, nil, nil, "has two triggers of key, and a leader listens on at most one key and one set of modifiers")
          }
          if let why = badKey(tk) { return (nil, nil, nil, why) }
          key = tk
          remapTo = isNil(tr) ? nil : tr
        } else {
          return (nil, nil, nil, where_ + "states neither mods nor key")
        }
      }
      return (key, remapTo, m, nil)
    }
    for nameKey in sortedKeys(leaders) {
      let where_ = "leaders " + tostring(nameKey)
      let set = field(leaders, nameKey)
      let lower = (nameKey as? String)?.lowercased()
      let isWord = lower.map { l in
        guard let first = l.unicodeScalars.first, first.isASCII, CharacterSet.letters.contains(first) else { return false }
        return l.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
      } ?? false
      if lower == nil || !isWord {
        problem(where_, "is not a name, a leader is one word of letters and digits, so it is ignored")
      } else if chordMods.contains(lower!) {
        problem(where_, "is a modifier word, so a chord could not tell the two apart, and it is ignored")
      } else if roleWord.contains(lower!) {
        problem(where_, "is a role word, \(lower!), which the roles section moves, so a chord could not tell the two apart and it is ignored")
      } else if named.contains(lower!) {
        problem(where_, "names a leader already named in another case, so it is ignored")
      } else {
        let lower = lower!
        named.insert(lower)
        let isNew = merged[lower] == nil
        var fields: Any? = set
        if luaType(set) == "table", isNil(field(set, "mods")), isNil(field(set, "key")), isNil(field(set, "triggers")), len(set) > 0 {
          fields = ["mods": set!]
          out.notes.append("leaders \(tostring(nameKey)) is a bare list of modifiers, read as mods, so write mods = { ... } instead")
        }
        var m: [String]?, key: Any?, remapTo: Any?, bad: String?
        let fm = field(fields, "mods"), fk = field(fields, "key"), ft = field(fields, "triggers"), fr = field(fields, "remapTo")
        if luaType(fields) != "table" {
          bad = "is a \(luaType(set)) rather than a table of mods or key and behaviour fields"
        } else if !isNil(ft), !isNil(fm) || !isNil(fk) || !isNil(fr) {
          bad = "states triggers beside mods, key or remapTo, and triggers holds them all, a remapTo inside its key trigger"
        } else if !isNil(ft) {
          (key, remapTo, m, bad) = readTriggers(ft)
        } else if !isNil(fm), !isNil(fk) {
          bad = "states both mods and key, and a leader is one or the other"
        } else if !isNil(fm), !isNil(fr) {
          bad = "states remapTo beside mods, and only a held key is remapped"
        } else if isNil(fm), isNil(fk), !isNil(fr) {
          bad = "states remapTo without a key, and the two replace together, so write the key beside it"
        } else if isNil(fm), isNil(fk) {
          if isNew { bad = "states neither mods nor key, and a leader is one or the other" }
        } else if !isNil(fm) {
          (m, bad) = leaderMods(fm)
        } else {
          key = fk
          remapTo = isNil(fr) ? nil : fr
          bad = badKey(key)
        }
        if let bad {
          problem(where_, bad + ", so " + (isNew ? "it is ignored" : "the shipped default is kept"))
        } else {
          let entry = merged[lower] ?? Leader(name: lower)
          merged[lower] = entry
          if m != nil || key != nil {
            entry.mods = m
            entry.key = key
            entry.remapTo = remapTo
            entry.person = true
          }
          for f in sortedKeys(fields) {
            guard let s = f as? String else { continue }
            if s == "tapTogglesCapsLock" {
              problem(where_, "has tapTogglesCapsLock, which is retired, a quick tap toggles Caps Lock when the key is "
                + "capsLock and does nothing for any other key, so the field is ignored")
            } else if !triggerFields.contains(s) {
              var value = field(fields, s)
              if let v = value as? [String: Any], let was = entry.policy[s] as? [String: Any] {
                value = was.merging(v) { _, new in new }
              } else if let v = value as? [Any], var was = entry.policy[s] as? [Any] {
                for (i, x) in v.enumerated() { if i < was.count { was[i] = x } else { was.append(x) } }
                value = was
              }
              entry.policy[s] = value
            }
          }
        }
      }
    }
    if let allocate = opts.allocate {
      var result: [String: Any] = [:]
      while true {
        var rows: [[String: Any]] = []
        for lower in merged.keys.sorted(by: byteLess) {
          let entry = merged[lower]!
          if let key = entry.key {
            var row: [String: Any] = ["name": lower, "key": key]
            if let r = entry.remapTo { row["remapTo"] = r }
            rows.append(row)
          }
        }
        result = allocate(rows)
        var dropped = false
        for issue in result["issues"] as? [[String: Any]] ?? [] {
          let name = issue["name"] as? String ?? ""
          if let entry = merged[name], entry.person == true {
            problem("leaders " + name, (issue["why"] as? String ?? "") + ", so "
              + (entry.shipped == true ? "the shipped default is kept" : "it is ignored"))
            if entry.shipped == true {
              entry.key = entry.shippedKey
              entry.mods = entry.shippedMods
              entry.remapTo = nil
              entry.person = nil
            } else {
              merged[name] = nil
            }
            dropped = true
          }
        }
        if !dropped { break }
      }
      for issue in result["issues"] as? [[String: Any]] ?? [] {
        problem("leaders " + (issue["name"] as? String ?? ""), issue["why"] as? String ?? "")
      }
      for note in result["notes"] as? [Any] ?? [] { out.notes.append(tostring(note)) }
      out.allocation = result
    }
    let (identities, chordLeaders) = listLeaders(merged, &out.leaders)

    let roles = section("roles")
    for role in sortedKeys(roles) {
      let where_ = "roles " + tostring(role)
      let value = field(roles, role)
      if !(role is String) || !roleWord.contains(role as! String) {
        problem(where_, "is not a role the roles section moves, which are \(opts.roleWords.joined(separator: ", ")), so it is ignored")
      } else if let v = value as? String, luaType(value) == "string", let identity = identities[v.lowercased()] {
        out.roles[role as! String] = identity
      } else {
        problem(where_, "names '\(tostring(value))', which is no leader, so the role keeps its default")
      }
    }

    let aliases = section("aliases")
    for identity in sortedKeys(aliases) {
      let words = field(aliases, identity)
      if !(identity is String) || !isWordList(words) {
        problem("aliases " + tostring(identity), "is not a list of words, so the plugin keeps its own aliases")
      } else {
        out.aliases[identity as! String] = (words as? [Any] ?? []).compactMap { $0 as? String }
      }
    }

    let keysSection = section("keys")
    for textKey in sortedKeys(keysSection) {
      let text = tostring(textKey)
      let where_ = "keys " + text
      let value = field(keysSection, textKey)
      if !isFalse(value), luaType(value) != "string" {
        problem(where_, "answers a \(luaType(value)), where a chord takes an action id such as vpn.open, or false to free it, so the entry is ignored")
        continue
      }
      let (chord, why) = parseChord(textKey, chordLeaders, opts.keycodes, false, opts.standalone)
      guard let chord else {
        problem(where_, (why ?? "") + ", so the entry is ignored")
        continue
      }
      var entry = KeyEntry(text: text, leader: chord.leader, mods: chord.mods, key: chord.key, free: isFalse(value))
      if let s = value as? String, luaType(value) == "string" {
        guard let dot = s.firstIndex(of: "."), dot != s.startIndex, s.index(after: dot) != s.endIndex else {
          problem(where_, "names '\(s)', which is not an action id, the plugin or host identity, a dot and the action, so the entry is ignored")
          continue
        }
        entry.owner = String(s[..<dot])
        entry.action = String(s[s.index(after: dot)...])
      }
      out.keys.append(entry)
    }

    let lists = section("lists")
    for nameKey in sortedKeys(lists) {
      let layer = field(lists, nameKey)
      guard let name = nameKey as? String, !name.isEmpty else {
        problem("lists " + tostring(nameKey), "is not a list name, so the section is ignored")
        continue
      }
      if luaType(layer) != "table" {
        problem("lists " + name, "is a \(luaType(layer)) rather than a table of chords, so it is ignored")
        continue
      }
      var entries: [KeyEntry] = []
      for textKey in sortedKeys(layer) {
        let text = tostring(textKey)
        let where_ = "lists \(name) \(text)"
        let value = field(layer, textKey)
        if !isFalse(value), luaType(value) != "string" || (value as? String) == "" {
          problem(where_, "answers a \(luaType(value)), where a list chord takes the name of a surface action such as selectNext, or false to free it, so the entry is ignored")
          continue
        }
        let (chord, why) = parseChord(textKey, chordLeaders, opts.keycodes, true, nil)
        guard let chord else {
          problem(where_, (why ?? "") + ", so the entry is ignored")
          continue
        }
        let action = isFalse(value) ? nil : value as? String
        if action != "openSettings", isSettingsChord(chord.key, chord.mods, chord.leader) {
          problem(where_, "is Command and comma, which opens Olm Settings from every list, so the entry is ignored")
          continue
        }
        entries.append(KeyEntry(text: text, leader: chord.leader, mods: chord.mods, key: chord.key,
          free: isFalse(value), action: action))
      }
      out.lists[name] = entries
    }
    return out
  }
}
