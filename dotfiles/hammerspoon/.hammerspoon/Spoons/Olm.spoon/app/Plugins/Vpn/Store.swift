// The VPN's state file on the app's side, step 7.3c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-VPN.md, the twin of plugins/vpn/state.lua. Both read and write
// ~/.olm/data/vpn/state.json, `{ "provider": stem, "targets": { stem: { countryCode, cityCode, label } } }`,
// so a provider chosen or a place connected to in one list is the other's too. It is read again
// whenever the file's time, size or inode moved, and written atomically, a new file renamed over the
// old, which the Lua side sees by its inode. A file that will not read is moved aside under a stamped
// name, never written over. The shape is VPModel's stateFrom, which reads `[]` as an empty table,
// since hs.json writes an empty Lua table so.
//
// The Lua side alone fills a missing file from the two settings it kept before 7.3b, since the app
// must not read hs.settings. It did so on its first load after 7.3b, so a file missing here is a
// machine with nothing chosen yet, read as the empty state and written only by a first choice.

import Foundation

public final class VPStateFile: @unchecked Sendable {
  public let url: URL
  private var cached: (stamp: [Int], state: VPState)?
  private var sealed = false
  private let lock = NSLock()

  public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".olm/data/vpn/state.json")

  public init(url: URL = VPStateFile.defaultURL) {
    self.url = url
  }

  func stamp() -> [Int]? {
    guard let a = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
    return [Int(((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000), a[.size] as? Int ?? -1,
      a[.systemFileNumber] as? Int ?? -1]
  }

  /// The state a JSON document holds, nil when it is not this shape.
  public static func parse(_ data: Data) -> VPState? {
    guard let doc = try? JSONSerialization.jsonObject(with: data) else { return nil }
    return VPModel.stateFrom(doc)
  }

  /// The state as a JSON document, a field that is nil left out, as hs.json leaves a nil out.
  public static func encode(_ state: VPState) -> Data? {
    var targets: [String: Any] = [:]
    for (id, t) in state.targets {
      var d: [String: Any] = [:]
      d["countryCode"] = t.countryCode
      d["cityCode"] = t.cityCode
      d["label"] = t.label
      targets[id] = d
    }
    var doc: [String: Any] = ["targets": targets]
    doc["provider"] = state.provider
    return try? JSONSerialization.data(withJSONObject: doc, options: [.prettyPrinted, .sortedKeys])
  }

  /// The state as the file holds it now, read again only when the file moved.
  public func read() -> VPState {
    lock.lock()
    defer { lock.unlock() }
    return readLocked()
  }

  private func readLocked() -> VPState {
    guard let now = stamp() else {
      cached = nil
      return VPState()
    }
    if let cached, cached.stamp == now { return cached.state }
    if let data = try? Data(contentsOf: url), let state = Self.parse(data) {
      cached = (now, state)
      return state
    }
    let f = DateFormatter()
    f.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + f.string(from: Date())
    do {
      try FileManager.default.moveItem(atPath: url.path, toPath: aside)
      NSLog("Olm vpn: could not read %@, moved it to %@ and starting afresh", url.path, aside)
    } catch {
      sealed = true
      NSLog("Olm vpn: could not read %@ or move it aside, so it is left alone and nothing is kept", url.path)
    }
    cached = nil
    return VPState()
  }

  /// The state read fresh, handed to change, and written back atomically, state.lua's change.
  @discardableResult public func change(_ change: (VPState) -> VPState) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    let state = change(readLocked())
    guard !sealed, let data = Self.encode(state) else { return false }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
    } catch {
      NSLog("Olm vpn: could not write %@: %@", url.path, String(describing: error))
      return false
    }
    cached = stamp().map { ($0, state) }
    return true
  }
}
