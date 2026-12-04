// The pick memory's file on the app's side, step 6.6c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-EMOJI.md, the twin of plugins/emoji/memory.lua. Both read and write
// ~/.olm/data/emoji/recency.json, `{ "n": tick, "g": { glyph: { "v": score, "k": tick } } }`, so a
// favourite follows a person from one list to the other. It is read again whenever the file's time,
// size or inode moved, and written atomically, a new file renamed over the old, which the Lua side
// sees by its inode. A file that will not read is moved aside under a stamped name, never written
// over, the Lua side's rule. An empty `g` may arrive as `[]`, since hs.json writes an empty table so.

import Foundation

public final class EMMemoryFile: @unchecked Sendable {
  public let url: URL
  private var cached: (stamp: [Int], mem: EMMemory)?
  private var sealed = false
  private let lock = NSLock()

  public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".olm/data/emoji/recency.json")

  public init(url: URL = EMMemoryFile.defaultURL) {
    self.url = url
  }

  func stamp() -> [Int]? {
    guard let a = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
    return [Int(((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000), a[.size] as? Int ?? -1,
      a[.systemFileNumber] as? Int ?? -1]
  }

  /// The memory a JSON document holds, nil when it is not this shape, memory.lua's valid.
  public static func parse(_ data: Data) -> EMMemory? {
    // Read as NSDictionary throughout, since a Swift dictionary keyed by String folds two
    // canonically equivalent glyphs into one key, and NSString compares them literally.
    guard let doc = try? JSONSerialization.jsonObject(with: data) as? NSDictionary else { return nil }
    var mem = EMMemory()
    if let n = doc["n"] {
      guard let n = n as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
      mem.n = n.intValue
    }
    switch doc["g"] {
    case nil, is NSNull: break
    case let list as [Any] where list.isEmpty: break
    case let g as NSDictionary:
      for (key, rec) in g {
        guard let glyph = key as? String, let r = rec as? [String: Any] else { return nil }
        mem.g[EMGlyph(glyph)] = EMMemory.Pick(v: (r["v"] as? NSNumber)?.doubleValue, k: (r["k"] as? NSNumber)?.intValue)
      }
    default: return nil
    }
    return mem
  }

  /// The memory as a JSON document, a missing score or tick left missing.
  public static func encode(_ mem: EMMemory) -> Data? {
    let g = NSMutableDictionary()
    for (glyph, p) in mem.g {
      var d: [String: Any] = [:]
      d["v"] = p.v
      d["k"] = p.k
      g[glyph.string as NSString] = d
    }
    return try? JSONSerialization.data(withJSONObject: ["n": mem.n, "g": g], options: [.prettyPrinted, .sortedKeys])
  }

  /// The memory as the file holds it now, read again only when the file moved.
  public func read() -> EMMemory {
    lock.lock()
    defer { lock.unlock() }
    return readLocked()
  }

  private func readLocked() -> EMMemory {
    guard let now = stamp() else {
      cached = nil
      return EMMemory()
    }
    if let cached, cached.stamp == now { return cached.mem }
    if let data = try? Data(contentsOf: url), let mem = Self.parse(data) {
      cached = (now, mem)
      return mem
    }
    let f = DateFormatter()
    f.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + f.string(from: Date())
    do {
      try FileManager.default.moveItem(atPath: url.path, toPath: aside)
      NSLog("Olm emoji: could not read %@, moved it to %@ and starting a fresh memory", url.path, aside)
    } catch {
      sealed = true
      NSLog("Olm emoji: could not read %@ or move it aside, so it is left alone and picks are not kept", url.path)
    }
    cached = nil
    return EMMemory()
  }

  /// A pick, read fresh, promoted and written back atomically.
  @discardableResult public func pick(_ glyph: String) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    var mem = readLocked()
    guard !sealed else { return false }
    EMModel.promote(&mem, glyph)
    guard let data = Self.encode(mem) else { return false }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
    } catch {
      NSLog("Olm emoji: could not write %@: %@", url.path, String(describing: error))
      return false
    }
    cached = stamp().map { ($0, mem) }
    return true
  }
}
