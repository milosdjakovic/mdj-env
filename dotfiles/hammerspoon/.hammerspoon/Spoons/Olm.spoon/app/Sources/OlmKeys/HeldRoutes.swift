// Where a key pressed under a held leader goes, step 8.6e3 of docs/PLAN-STANDALONE.md, while the app
// serves the held key. Two questions, asked on two threads.
//
// bound, on the tap's thread, inside the event: whether the key is swallowed, and whether an autorepeat
// of it is handed on. A key is bound when any row of the leader sits on it or a list binding does, gates
// aside, which is exactly when lib/leader.lua swallows it, since a key whose every row is gated off is a
// bound no op there. Anything else passes on as the leader and the key, ChordKey's passthrough.
//
// target, on the main thread, with the live gates: which row runs, the app's own or Hammerspoon's, as
// lib/leader.lua's _resolve ranks the global rows. A list binding is asked of Hammerspoon first, by the
// caller, since only Hammerspoon knows whether its list is open.
//
// Pure, built from the app's own keymap, Hammerspoon's shared one and the list bindings Hammerspoon
// answers releaseHeld with, so olm-keys-check drives it with no keyboard.

import Foundation

public struct HeldRoutes: Sendable {
  public enum Target: Sendable, Equatable {
    /// A row the app runs.
    case app(KeyRow)
    /// A row Hammerspoon runs, asked of it by heldKey.
    case hammerspoon(KeyRow)
    /// Rows sit on the key and every one is gated off, a no op.
    case swallowed
  }

  /// Each served leader by name, its function key and its rows, the app's and Hammerspoon's together.
  public private(set) var leaders: [String: KeyLeader] = [:]
  private var keymap: Keymap
  private var own: Set<String>
  private var lists: [String: [KeyOwner.ListCombo]]

  /// own is the keymap the app binds, shared Hammerspoon's, replaced the prefix of Hammerspoon's rows
  /// the app's own stand in for, its app keys, and lists each leader's list bindings.
  public init(own: Keymap, shared: Keymap, replaced: String? = nil, serving: [String],
    lists: [String: [KeyOwner.ListCombo]]) {
    let ownIds = Set(own.rows.map(\.id))
    var rows = own.rows
    for row in shared.rows where !ownIds.contains(row.id) {
      if let replaced, row.id.hasPrefix(replaced) { continue }
      rows.append(row)
    }
    var leaders: [String: KeyLeader] = [:]
    for name in serving {
      guard let l = shared.leaders.first(where: { $0.name == name }), l.keyCode != nil else { continue }
      // Only the held half is asked here, so the leader is handed on without its modifiers.
      leaders[name] = KeyLeader(name: l.name, held: true, keyCode: l.keyCode, mods: nil, ranked: l.ranked)
    }
    self.leaders = leaders
    keymap = Keymap(leaders: Array(leaders.values), rows: rows.filter { r in r.leader.map { leaders[$0] != nil } ?? false })
    self.own = ownIds
    self.lists = lists.filter { leaders[$0.key] != nil }
  }

  /// The served leader listening on this function key.
  public func leader(fkey: Int) -> KeyLeader? { leaders.values.first { $0.keyCode == fkey } }

  /// Whether a list binding of the leader sits on the key with these modifiers.
  public func isList(_ leader: String, code: Int, mods: Set<Mod>) -> Bool {
    (lists[leader] ?? []).contains { $0.code == code && $0.mods == mods }
  }

  /// Whether the key is swallowed, and whether its autorepeat is handed on, nil for a key that passes.
  public func bound(_ leader: String, code: Int, mods: Set<Mod>) -> (repeats: Bool, list: Bool)? {
    let list = isList(leader, code: code, mods: mods)
    switch resolve(leader, code: code, mods: mods, gate: { _ in true }) {
    case .runs(let row)?: return (row.repeats || list, list)
    case .swallowed?: return (list, list)
    case nil: return list ? (true, true) : nil
    }
  }

  /// The row that runs the press, the gates answering now, nil for nothing bound.
  public func target(_ leader: String, code: Int, mods: Set<Mod>, gate: (String) -> Bool) -> Target? {
    switch resolve(leader, code: code, mods: mods, gate: gate) {
    case .runs(let row)?: return own.contains(row.id) ? .app(row) : .hammerspoon(row)
    case .swallowed?: return .swallowed
    case nil: return nil
    }
  }

  private func resolve(_ leader: String, code: Int, mods: Set<Mod>, gate: (String) -> Bool) -> Resolution? {
    guard let l = leaders[leader], let fkey = l.keyCode else { return nil }
    var one = keymap
    one.leaders = [l]
    return Resolver(keymap: one).resolve(code: code, mods: mods, held: [fkey], gate: gate)
  }
}
