// The app's one twin of lib/recency.lua, its order and its file store, built for input sources in
// step 6.8c of docs/PLAN-STANDALONE.md and moved here in 6.9b for text case, so every list whose order
// both sides share takes the same door, docs/DESIGN-APP-TEXT-CASE.md. A list's file is
// ~/.olm/data/<plugin>/recency.json, a list of keys newest first, the path lib/services.lua hands a
// plugin whose manifest says needs.lib.recency.file = true. Read again whenever the file's time, size
// or inode moved, written atomically, and a file that will not read is moved aside under a stamped
// name, never written over, the Lua side's rule. A missing file is an empty order, the Lua side alone
// filling it from the setting it kept before.

import Foundation

/// lib/recency.lua's order over plain lists, keys compared by their bytes, since Swift calls two
/// canonically equivalent strings equal and the Lua side tells them apart.
public enum Recency {
  /// The key first and every other key after, as many as the limit allows.
  public static func touch(_ order: [String], _ key: String, limit: Int? = nil) -> [String] {
    var out = [key]
    for prev in order where !prev.utf8.elementsEqual(key.utf8) && (limit == nil || out.count < limit!) { out.append(prev) }
    return out
  }

  /// The items whose key the order holds, by their first place in it, then the rest as they came.
  public static func order<T>(_ items: [T], _ order: [String], key: (T) -> String) -> [T] {
    var rank: [[UInt8]: Int] = [:]
    for (i, k) in order.enumerated() where rank[Array(k.utf8)] == nil { rank[Array(k.utf8)] = i + 1 }
    var seen: [(item: T, rank: Int, arrival: Int)] = [], rest: [T] = []
    for item in items {
      if let r = rank[Array(key(item).utf8)] { seen.append((item, r, seen.count)) } else { rest.append(item) }
    }
    seen.sort { $0.rank != $1.rank ? $0.rank < $1.rank : $0.arrival < $1.arrival }
    return seen.map(\.item) + rest
  }
}

/// One list's order in its recency.json, shared with the Lua side.
public final class RecencyFile: @unchecked Sendable {
  public let url: URL
  public let limit: Int?
  /// The list's name in a log line, "input sources".
  public let label: String
  private var cached: (stamp: [Int], order: [String])?
  private var sealed = false
  private let lock = NSLock()

  /// ~/.olm/data/<plugin>/recency.json, where lib/services.lua keeps a plugin's order.
  public static func url(plugin: String) -> URL {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".olm/data/\(plugin)/recency.json")
  }

  public init(url: URL, limit: Int? = nil, label: String) {
    self.url = url
    self.limit = limit
    self.label = label
  }

  func stamp() -> [Int]? {
    guard let a = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
    return [Int(((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000), a[.size] as? Int ?? -1,
      a[.systemFileNumber] as? Int ?? -1]
  }

  /// The order a JSON document holds, nil when it is not a list of strings, lib/recency's validOrder.
  /// An empty object is an empty list, as Lua writes either for an empty table.
  public static func parse(_ data: Data) -> [String]? {
    guard let doc = try? JSONSerialization.jsonObject(with: data) else { return nil }
    if let d = doc as? [String: Any], d.isEmpty { return [] }
    guard let list = doc as? [Any] else { return nil }
    var out: [String] = []
    for x in list {
      guard let s = x as? String else { return nil }
      out.append(s)
    }
    return out
  }

  /// The order as the file holds it now, read again only when the file moved.
  public func read() -> [String] {
    lock.lock()
    defer { lock.unlock() }
    return readLocked()
  }

  private func readLocked() -> [String] {
    guard let now = stamp() else {
      cached = nil
      return []
    }
    if let cached, cached.stamp == now { return cached.order }
    if let data = try? Data(contentsOf: url), let order = Self.parse(data) {
      cached = (now, order)
      return order
    }
    let f = DateFormatter()
    f.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + f.string(from: Date())
    do {
      try FileManager.default.moveItem(atPath: url.path, toPath: aside)
      NSLog("Olm %@: could not read %@, moved it to %@ and starting afresh", label, url.path, aside)
    } catch {
      sealed = true
      NSLog("Olm %@: could not read %@ or move it aside, so it is left alone and nothing is kept", label, url.path)
    }
    cached = nil
    return []
  }

  /// The order replaced whole, lib/recency's prune once it has dropped what is gone, step 9.2c4.
  public func replace(_ order: [String]) {
    lock.lock()
    defer { lock.unlock() }
    guard !sealed, let data = try? JSONSerialization.data(withJSONObject: order, options: [.prettyPrinted]) else { return }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      cached = stamp().map { ($0, order) }
    } catch {
      NSLog("Olm %@: could not write %@: %@", label, url.path, String(describing: error))
    }
  }

  /// The key lifted to the front, read fresh and written back atomically, lib/recency's touch.
  @discardableResult public func touch(_ key: String) -> [String] {
    lock.lock()
    defer { lock.unlock() }
    let order = Recency.touch(readLocked(), key, limit: limit)
    guard !sealed, let data = try? JSONSerialization.data(withJSONObject: order, options: [.prettyPrinted]) else {
      return order
    }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      cached = stamp().map { ($0, order) }
    } catch {
      NSLog("Olm %@: could not write %@: %@", label, url.path, String(describing: error))
    }
    return order
  }
}
