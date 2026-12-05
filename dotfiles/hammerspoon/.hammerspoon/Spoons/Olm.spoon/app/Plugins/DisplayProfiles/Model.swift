// Display Profiles' pure half in Swift, the port of plugins/displayprofiles/model.lua, step 7.1a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DISPLAY-PROFILES.md. olm-fixtures holds every function here
// to test/fixtures/displayprofiles/model.json, recorded from the Lua by test/displayprofiles-record.lua.
//
// Every read works on bytes with the classes Lua's patterns use in the C locale, and every sort is by
// bytes as Lua's is, so a command, a list output and a name answer what Hammerspoon answers.

import Foundation

/// One screen of a command, model.lua's parseDisplays entry.
public struct DPDisplay: Equatable, Sendable {
  public var id: String
  public var res: String?
  public var hz: String?
  public var origin: String
  public var main: Bool
}

/// A profile as the list and the store hold it, curated or captured.
public struct DPProfile: Equatable, Sendable {
  public var name: String
  public var command: String
  public var editable: Bool

  public init(name: String, command: String, editable: Bool = false) {
    self.name = name
    self.command = command
    self.editable = editable
  }
}

/// A profile ready to match, model.lua's prepare entry.
public struct DPPrepared: Equatable, Sendable {
  public var name: String
  public var command: String
  public var ids: [String]
  public var count: Int { ids.count }
  public var signature: String
}

/// What choosing a row means, model.lua's item.
public enum DPItem: Equatable, Sendable {
  case back
  case capture
  case profile(String)
  case noop
  case saveRename(name: String, newName: String)
  case captureAs(String)
}

/// A row as model.lua answers it. It searches its title alone, the Lua's filterText.
public struct DPRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var item: DPItem
  public var enabled = true
  public var pinned = false
  public var chosen = false
}

public enum DPModel {
  static func isSpace(_ c: UInt8) -> Bool { c == 0x20 || (c >= 0x09 && c <= 0x0D) }
  static func text(_ b: ArraySlice<UInt8>) -> String { String(decoding: b, as: UTF8.self) }
  static func bytesLess(_ a: String, _ b: String) -> Bool { Array(a.utf8).lexicographicallyPrecedes(Array(b.utf8)) }
  /// Equal by bytes, as Lua compares, where Swift's == is canonical equivalence.
  static func same(_ a: String?, _ b: String?) -> Bool {
    guard let a, let b else { return a == nil && b == nil }
    return a.utf8.elementsEqual(b.utf8)
  }

  /// Every capture of `prefix` then a greedy run of bytes `keep` accepts, at least one, then
  /// `terminator` when one is named, scanned as Lua's gmatch scans.
  static func captures(_ s: [UInt8], _ prefix: String, keep: (UInt8) -> Bool, terminator: UInt8? = nil,
                       first: Bool = false) -> [String] {
    let p = Array(prefix.utf8)
    var out: [String] = []
    var i = 0
    while i + p.count <= s.count {
      guard s[i..<(i + p.count)].elementsEqual(p) else { i += 1; continue }
      var j = i + p.count
      while j < s.count, keep(s[j]) { j += 1 }
      var end = j
      var ok = j > i + p.count
      if ok, let t = terminator {
        if j < s.count, s[j] == t { end = j + 1 } else { ok = false }
      }
      if ok {
        out.append(text(s[(i + p.count)..<j]))
        if first { return out }
        i = end
      } else {
        i += 1
      }
    }
    return out
  }

  static func nonSpace(_ c: UInt8) -> Bool { !isSpace(c) }

  public static func trim(_ s: String?) -> String {
    let b = Array((s ?? "").utf8)
    var lo = 0, hi = b.count
    while lo < hi, isSpace(b[lo]) { lo += 1 }
    while hi > lo, isSpace(b[hi - 1]) { hi -= 1 }
    return text(b[lo..<hi])
  }

  /// The id tokens a command names, in order, each once.
  public static func commandIds(_ command: String?) -> [String] {
    var out: [String] = [], seen = Set<String>()
    for id in captures(Array((command ?? "").utf8), "id:", keep: nonSpace) where seen.insert(id).inserted {
      out.append(id)
    }
    return out
  }

  /// The ids sorted by bytes and joined with +, the loop guard's key.
  public static func signature(_ ids: [String]) -> String {
    ids.sorted(by: bytesLess).joined(separator: "+")
  }

  /// Each profile naming an id, ready to match, and the names of those naming none.
  public static func prepare(_ profiles: [DPProfile]) -> (prepared: [DPPrepared], ignored: [String]) {
    var prepared: [DPPrepared] = [], ignored: [String] = []
    for p in profiles {
      let ids = commandIds(p.command)
      if ids.isEmpty {
        ignored.append(p.name)
      } else {
        prepared.append(DPPrepared(name: p.name, command: p.command, ids: ids, signature: signature(ids)))
      }
    }
    return (prepared, ignored)
  }

  /// The displays `displayplacer list` printed, every persistent and serial id sorted, and the count
  /// of screens, one per persistent id.
  public static func attached(_ output: String?) -> (ids: [String], count: Int) {
    let s = Array((output ?? "").utf8)
    let persistent = captures(s, "Persistent screen id: ", keep: nonSpace)
    let serial = captures(s, "Serial screen id: ", keep: nonSpace)
    return (Array(Set(persistent + serial)).sorted(by: bytesLess), persistent.count)
  }

  /// The index of the first prepared profile naming exactly count screens, every one among ids.
  public static func match(_ prepared: [DPPrepared], ids: [String], count: Int) -> Int? {
    let set = Set(ids)
    return prepared.firstIndex { $0.count == count && $0.ids.allSatisfy(set.contains) }
  }

  /// The command `displayplacer list` ends with, the Lua's "\n(displayplacer [^\n]+)%s*$": the first
  /// line after a newline that starts so and has only whitespace after it, kept whole.
  public static func currentCommand(_ output: String?) -> String? {
    let s = Array((output ?? "").utf8)
    let p = Array("\ndisplayplacer ".utf8)
    var i = 0
    while i + p.count <= s.count {
      if s[i..<(i + p.count)].elementsEqual(p) {
        var j = i + p.count
        while j < s.count, s[j] != 0x0A { j += 1 }
        if j > i + p.count, s[j...].allSatisfy(isSpace) { return text(s[(i + 1)..<j]) }
      }
      i += 1
    }
    return nil
  }

  /// One entry per quoted screen spec, main the screen at origin 0,0.
  public static func parseDisplays(_ command: String?) -> [DPDisplay] {
    let s = Array((command ?? "").utf8)
    var out: [DPDisplay] = []
    var i = 0
    while i < s.count {
      guard s[i] == 0x22 else { i += 1; continue }
      var j = i + 1
      while j < s.count, s[j] != 0x22 { j += 1 }
      guard j < s.count, j > i + 1 else { i += 1; continue }
      let spec = Array(s[(i + 1)..<j])
      i = j + 1
      guard let id = captures(spec, "id:", keep: nonSpace, first: true).first else { continue }
      let origin = captures(spec, "origin:(", keep: { $0 != 0x29 }, terminator: 0x29, first: true).first ?? ""
      out.append(DPDisplay(id: id, res: captures(spec, "res:", keep: nonSpace, first: true).first,
                           hz: captures(spec, "hz:", keep: nonSpace, first: true).first,
                           origin: origin, main: origin == "0,0"))
    }
    return out
  }

  /// The arguments displayplacer runs with, never through a shell, nil for anything a shell would
  /// read as more than one displayplacer run, the Lua's args.
  public static func args(_ command: String?) -> [String]? {
    let s = Array((command ?? "").utf8)
    let meta = Set(";&|<>`$()\\".utf8)
    let dquoteRefused = Set("$`\\".utf8)
    var words: [String] = [], word: [UInt8] = [], inWord = false
    var i = 0
    while i < s.count {
      let c = s[i]
      if c == 0x22 || c == 0x27 {
        guard let close = s[(i + 1)...].firstIndex(of: c) else { return nil }
        let inner = s[(i + 1)..<close]
        if c == 0x22, inner.contains(where: dquoteRefused.contains) { return nil }
        word.append(contentsOf: inner)
        inWord = true
        i = close + 1
      } else if isSpace(c) {
        if inWord {
          words.append(text(word[...]))
          word = []
          inWord = false
        }
        i += 1
      } else if meta.contains(c) {
        return nil
      } else {
        word.append(c)
        inWord = true
        i += 1
      }
    }
    if inWord { words.append(text(word[...])) }
    guard let first = words.first, first == "displayplacer" || first.hasSuffix("/displayplacer"),
      words.count > 1 else { return nil }
    return Array(words.dropFirst())
  }

  /// nil for a name a capture or a rename may take, else the reason.
  public static func checkName(_ newName: String?, names: [String], oldName: String? = nil) -> String? {
    let name = trim(newName)
    if name.isEmpty { return "name is empty" }
    if same(name, oldName) { return nil }
    return names.contains { same($0, name) } ? "name already used" : nil
  }

  public static let backRow = DPRow(title: "Back", subtitle: "", icon: "back", item: .back, pinned: true)

  /// The profile list, the one in force marked chosen, a pinned capture row leading when none is.
  public static func topRows(_ profiles: [DPProfile], active: String?) -> [DPRow] {
    var out: [DPRow] = []
    if active == nil {
      out.append(DPRow(title: "Capture current arrangement", subtitle: "The displays attached now match no profile",
                       icon: "capture", item: .capture, pinned: true))
    }
    for p in profiles {
      let isActive = same(p.name, active)
      let n = parseDisplays(p.command).count
      let sub = (isActive ? "In use, " : "") + "\(n)" + (n == 1 ? " display" : " displays")
      out.append(DPRow(title: p.name, subtitle: sub, icon: "profile", item: .profile(p.name), chosen: isActive))
    }
    return out
  }

  /// Back, then one inert row per monitor, or a pinned row saying the profile is gone.
  public static func displaysRows(_ profile: DPProfile?) -> [DPRow] {
    guard let profile else {
      return [backRow, DPRow(title: "Profile is gone", subtitle: "It may have been removed", icon: "warn",
                             item: .noop, enabled: false, pinned: true)]
    }
    return [backRow] + parseDisplays(profile.command).map { d in
      DPRow(title: (d.res ?? "?") + (d.main ? "   (main)" : ""),
            subtitle: "id " + d.id + (d.hz.map { ", " + $0 + "hz" } ?? "") + ", origin (" + d.origin + ")",
            icon: "displays", item: .noop, enabled: false)
    }
  }

  static let usedRow = DPRow(title: "Name already used", subtitle: "Choose a name no other profile has",
                             icon: "warn", item: .noop, enabled: false)

  /// Nothing until a name is typed, then Save as it, or an inert row while another profile has it.
  public static func renameRows(name: String, query: String, profiles: [DPProfile]) -> [DPRow] {
    let newName = trim(query)
    if newName.isEmpty { return [] }
    if checkName(newName, names: profiles.map(\.name), oldName: name) != nil { return [usedRow] }
    return [DPRow(title: "Save as '" + newName + "'", subtitle: "Rename '" + name + "'", icon: "save",
                  item: .saveRename(name: name, newName: newName))]
  }

  /// The capture level, the same shape as rename.
  public static func captureRows(query: String, profiles: [DPProfile]) -> [DPRow] {
    let newName = trim(query)
    if newName.isEmpty { return [] }
    if checkName(newName, names: profiles.map(\.name)) != nil { return [usedRow] }
    return [DPRow(title: "Capture as '" + newName + "'", subtitle: "Save the arrangement attached now", icon: "save",
                  item: .captureAs(newName))]
  }
}
