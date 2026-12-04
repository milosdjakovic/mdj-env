// The order input sources are shown in, on the app's side, step 6.8c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-INPUT-SOURCES.md, the twin of lib/recency.lua's file store. Both read and write
// ~/.olm/data/inputsources/recency.json, a list of source ids newest first, so the Globe key steps to
// the same source whichever side runs it. Read again whenever the file's time, size or inode moved,
// written atomically, and a file that will not read is moved aside under a stamped name, never
// written over, the Lua side's rule. A missing file is an empty order, the Lua side alone filling it
// from the setting it kept before.

import Foundation

public final class ISOrderFile: @unchecked Sendable {
  public let url: URL
  public let limit: Int?
  private var cached: (stamp: [Int], order: [String])?
  private var sealed = false
  private let lock = NSLock()

  public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".olm/data/inputsources/recency.json")

  public init(url: URL = ISOrderFile.defaultURL, limit: Int? = nil) {
    self.url = url
    self.limit = limit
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
      NSLog("Olm input sources: could not read %@, moved it to %@ and starting afresh", url.path, aside)
    } catch {
      sealed = true
      NSLog("Olm input sources: could not read %@ or move it aside, so it is left alone and nothing is kept", url.path)
    }
    cached = nil
    return []
  }

  /// The key lifted to the front, read fresh and written back atomically, lib/recency's touch.
  @discardableResult public func touch(_ key: String) -> [String] {
    lock.lock()
    defer { lock.unlock() }
    let order = ISRecency.touch(readLocked(), key, limit: limit)
    guard !sealed, let data = try? JSONSerialization.data(withJSONObject: order, options: [.prettyPrinted]) else {
      return order
    }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      cached = stamp().map { ($0, order) }
    } catch {
      NSLog("Olm input sources: could not write %@: %@", url.path, String(describing: error))
    }
    return order
  }
}
