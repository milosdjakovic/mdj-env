// The app's share of macOS's key remapping table, step 8.6e3, docs/DESIGN-APP-BARS.md. The table,
// UserKeyMapping, is one list for the whole session, and a tool that sets it replaces all of it, which
// would take away the entries of another tool that remaps through it. So the app merges: an entry whose
// source key is one the app remaps is replaced by the app's, every other entry stays where it was, and
// taking the app's entries away removes only entries that are exactly the app's. A leader the person
// defines by its modifiers alone, for a tool such as kanata or Hyperkey.app to send, has no entry here
// at all, so its key stays that tool's.
//
// Pure, the table in and the table out, so olm-keys-check drives it with no keyboard.

import Foundation

public enum RemapTable {
  public struct Entry: Sendable, Equatable, Hashable {
    public var src: UInt64
    public var dst: UInt64
    public init(src: UInt64, dst: UInt64) {
      self.src = src
      self.dst = dst
    }
  }

  /// The app's entries from KeyAllocation.allocate's remaps, each source key once.
  public static func entries(_ allocation: [String: Any]?) -> [Entry] {
    var out: [Entry] = []
    var seen = Set<UInt64>()
    for case let row as [String: Any] in allocation?["remaps"] as? [Any] ?? [] {
      guard let key = row["key"] as? String, let target = row["target"] as? String,
        let src = KeyAllocation.usage[key], let dst = KeyAllocation.usage[target], seen.insert(src).inserted else { continue }
      out.append(Entry(src: src, dst: dst))
    }
    return out
  }

  /// The table with the app's entries in: one on a source the app remaps replaced, the rest kept in order.
  public static func merged(_ current: [Entry], _ ours: [Entry]) -> [Entry] {
    let mine = Set(ours.map(\.src))
    return current.filter { !mine.contains($0.src) } + ours
  }

  /// The table with the app's entries out, only those exactly the app's.
  public static func without(_ current: [Entry], _ ours: [Entry]) -> [Entry] {
    let mine = Set(ours)
    return current.filter { !mine.contains($0) }
  }
}
