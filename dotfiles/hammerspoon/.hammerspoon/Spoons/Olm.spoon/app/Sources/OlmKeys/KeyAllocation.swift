// Which function key each held leader listens on, step 8.3a, a port of lib/keyremap.lua's allocate
// and its allow list, line for line, held to test/fixtures/keys/remap.json by olm-fixtures. The
// reader is handed it as Lua's readConfig is, so the leaders the app reads are the ones Hammerspoon
// places. Pure, and answering in the shape the Lua table has, so a fixture compares it whole.

import Foundation

public enum KeyAllocation {
  /// The keys a held leader may name, lib/keyremap.lua's USAGE, to their HID usage.
  public static let usage: [String: UInt64] = [
    "capsLock": 0x700000039,
    "leftControl": 0x7000000E0,
    "leftShift": 0x7000000E1,
    "leftOption": 0x7000000E2,
    "leftCommand": 0x7000000E3,
    "rightControl": 0x7000000E4,
    "rightShift": 0x7000000E5,
    "rightOption": 0x7000000E6,
    "rightCommand": 0x7000000E7,
    "f13": 0x700000068,
    "f14": 0x700000069,
    "f15": 0x70000006A,
    "f16": 0x70000006B,
    "f17": 0x70000006C,
    "f18": 0x70000006D,
    "f19": 0x70000006E,
    "f20": 0x70000006F,
  ]

  /// The keys the engine listens on, in the order a free one is looked for.
  public static let functionKeys = ["f13", "f14", "f15", "f16", "f17", "f18", "f19", "f20"]
  static let isFunction = Set(functionKeys)

  /// The function key a remapped source prefers.
  public static let preferredTarget = ["capsLock": "f18", "rightOption": "f16", "rightCommand": "f17"]

  /// KeyRemap.sources(), the allow list as a set.
  public static var sources: Set<String> { Set(usage.keys) }

  static func less(_ a: String, _ b: String) -> Bool { KeymapReader.byteLess(a, b) }

  /// KeyRemap.allocate(rows), rows of name, key and remapTo, answering leaders, remaps, issues and notes.
  public static func allocate(_ rows: [[String: Any]]) -> [String: Any] {
    var issueList: [(name: String, why: String)] = []
    var notes: [String] = []
    func issue(_ name: String, _ why: String) { issueList.append((name, why)) }
    struct Row { var name: String; var key: String; var remapTo: String?; var remapRaw: Any? }

    var ok: [Row] = []
    for r in rows {
      let name = r["name"] as? String ?? ""
      let keyRaw = r["key"], remapRaw = r["remapTo"]
      let key = keyRaw as? String
      let hasRemap = !KeymapReader.isNil(remapRaw)
      let remap = remapRaw as? String
      var bad: String?
      if key == nil || usage[key!] == nil {
        bad = "has a key of '\(KeymapReader.tostring(keyRaw))', which is not a key Olm can make a leader"
      } else if hasRemap, remap == nil || !isFunction.contains(remap!) {
        bad = "has a remapTo of '\(KeymapReader.tostring(remapRaw))', which is not one of \(functionKeys.first!) to \(functionKeys.last!)"
      } else if hasRemap, isFunction.contains(key!) {
        bad = "has a remapTo beside the key \(key!), which is a function key already and is not remapped"
      }
      if let bad { issue(name, bad) } else { ok.append(Row(name: name, key: key!, remapTo: remap, remapRaw: remapRaw)) }
    }

    var byKey: [String: [String]] = [:]
    for row in ok { byKey[row.key, default: []].append(row.name) }
    var placeable: [Row] = []
    for row in ok {
      let sharing = byKey[row.key]!
      if sharing.count > 1 {
        issue(row.name, "shares the key \(row.key) with \(sharing.sorted(by: less).joined(separator: ", ")), and a key is one leader's")
      } else {
        placeable.append(row)
      }
    }

    var claimed = Set<String>(), direct: [String: String] = [:], pinned: [String: [String]] = [:]
    for row in placeable where isFunction.contains(row.key) { direct[row.key] = row.name }
    for row in placeable { if let t = row.remapTo { pinned[t, default: []].append(row.name) } }
    var placed: [String: (fkey: String, target: String?)] = [:]
    for row in placeable where isFunction.contains(row.key) {
      claimed.insert(row.key)
      placed[row.name] = (row.key, nil)
    }
    let remapRows = placeable.filter { !isFunction.contains($0.key) }.sorted {
      $0.key != $1.key ? less($0.key, $1.key) : less($0.name, $1.name)
    }
    for row in remapRows {
      guard let target = row.remapTo else { continue }
      let users = pinned[target] ?? []
      if let user = direct[target] {
        issue(row.name, "has a remapTo of \(target), which leader \(user) uses directly as its key")
        issue(user, "uses \(target) directly, which leader \(row.name) names as its remapTo")
      } else if users.count > 1 {
        issue(row.name, "has a remapTo of \(target), which \(users.sorted(by: less).joined(separator: ", ")) all name, and a function key is one leader's")
      } else {
        claimed.insert(target)
        placed[row.name] = (target, target)
      }
    }
    var waiting: [Row] = []
    for row in remapRows where row.remapTo == nil {
      if let want = preferredTarget[row.key], !claimed.contains(want) {
        claimed.insert(want)
        placed[row.name] = (want, want)
      } else {
        waiting.append(row)
      }
    }
    for row in waiting {
      guard let free = functionKeys.first(where: { !claimed.contains($0) }) else {
        issue(row.name, "has no function key left to be remapped to, since F13 to F20 are all in use")
        continue
      }
      claimed.insert(free)
      placed[row.name] = (free, free)
      if let want = preferredTarget[row.key] {
        notes.append("leader \(row.name) on \(row.key) prefers \(want), which is in use, so it takes \(free)")
      }
    }

    var leaders: [String: Any] = [:]
    var remaps: [[String: Any]] = []
    for row in placeable {
      guard let slot = placed[row.name] else { continue }
      var entry: [String: Any] = ["fkey": slot.fkey]
      if let t = slot.target {
        entry["target"] = t
        remaps.append(["name": row.name, "key": row.key, "target": t])
      }
      leaders[row.name] = entry
    }
    remaps.sort { less($0["name"] as! String, $1["name"] as! String) }
    issueList.sort { $0.name != $1.name ? less($0.name, $1.name) : less($0.why, $1.why) }
    return ["leaders": leaders, "remaps": remaps, "issues": issueList.map { ["name": $0.name, "why": $0.why] }, "notes": notes]
  }
}
