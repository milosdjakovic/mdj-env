// The clipboard's history file, `~/.olm/data/clipboard/history.json`, the one
// plugins/clipboard/manager/store.lua writes, step 6.5b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CLIPBOARD.md Where the history lives. Read fresh on every change and written whole
// and atomically after it, every field this side does not know kept, since Hammerspoon's store
// writes the same file and reads it again when it moves. Every change to the list is CBModel's, so
// it is the one the fixtures hold both sides to, and the media are CBMedia's.
//
// The order of an add is the Lua store's: a copy already in the history moves to the front at no
// copy cost, a new one has its media stored and goes in at the front, and then the count and the
// frozen bytes are trimmed. Every key is recomputed on a read, never trusted from the file, and the
// older copies a read finds sharing one leave with their media.
//
// A file that is there and will not parse, or holds another schema, is the only copy of everything
// copied, so it is never written over. It is read once more after a moment, in case it was caught
// mid write, and then moved aside under a stamped name, as WSStore and the Lua store do.

import Foundation

public struct CBStore: Sendable {
  public static let schema = 2

  public let dir: URL
  public let limits: CBLimits

  public init(dir: URL = CBStore.defaultDir, limits: CBLimits = CBLimits()) {
    self.dir = dir.standardizedFileURL
    self.limits = limits
  }

  public static var defaultDir: URL {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".olm/data/clipboard")
  }

  public var url: URL { dir.appendingPathComponent("history.json") }
  public var media: CBMedia { CBMedia(dataDir: dir, limits: limits) }

  public enum Failure: Error, Equatable, CustomStringConvertible {
    /// The file would not read, and was moved to this path, or nil when even that failed.
    case unreadable(movedTo: String?)
    case write(String)

    public var description: String {
      switch self {
      case .unreadable(let to):
        return to.map { "The clipboard history could not be read and was moved to \($0)" }
          ?? "The clipboard history could not be read, and was left where it is"
      case .write(let why): return "The clipboard history could not be written, \(why)"
      }
    }
  }

  // MARK: Reading

  /// The history, newest first, an empty one when there is no file yet.
  public func read() -> Result<[CBEntry], Failure> {
    file().map(\.items)
  }

  /// The history as the file holds it, read and nothing more: no duplicate dropped, nothing written
  /// and a bad file left where it is, nil then. The shadow reads Hammerspoon's file with it.
  public func peek() -> [CBEntry]? {
    guard FileManager.default.fileExists(atPath: url.path) else { return [] }
    return parse()?.items
  }

  struct File {
    var top: [String: Any]
    var items: [CBEntry]
  }

  func file() -> Result<File, Failure> {
    guard FileManager.default.fileExists(atPath: url.path) else { return .success(File(top: [:], items: [])) }
    var parsed = parse()
    if parsed == nil {
      Thread.sleep(forTimeInterval: 0.2)
      parsed = parse()
    }
    guard var f = parsed else { return .failure(.unreadable(movedTo: setAside())) }
    let dropped = CBModel.dedupe(&f.items)
    if !dropped.isEmpty, case .success = write(f) {
      for e in dropped { media.release(e) }
    }
    return .success(f)
  }

  func parse() -> File? {
    guard let data = try? Data(contentsOf: url),
      let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      CBEntry.int(top["schema"]) == Self.schema, let items = top["items"] as? [Any] else { return nil }
    return File(top: top, items: items.compactMap { ($0 as? [String: Any]).map(CBEntry.init(json:)) })
  }

  func setAside() -> String? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMddHHmmss"
    let base = url.path + ".corrupt." + f.string(from: Date())
    var aside = base, n = 1
    while FileManager.default.fileExists(atPath: aside) {
      n += 1
      aside = base + "-\(n)"
    }
    return (try? FileManager.default.moveItem(atPath: url.path, toPath: aside)) == nil ? nil : aside
  }

  func write(_ f: File) -> Result<Void, Failure> {
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      var top = f.top
      top["schema"] = Self.schema
      top["items"] = f.items.map(\.json)
      let data = try JSONSerialization.data(withJSONObject: top, options: [.prettyPrinted, .sortedKeys])
      try data.write(to: url, options: .atomic)
      return .success(())
    } catch {
      return .failure(.write(error.localizedDescription))
    }
  }

  // MARK: Changing

  /// Reads the file, makes one change and writes it back. The body answers the entries that left,
  /// whose media are released once the list is written, or nil when it changed nothing and nothing
  /// is written.
  public func change(_ body: (inout [CBEntry]) -> [CBEntry]?) -> Result<Void, Failure> {
    switch file() {
    case .failure(let f): return .failure(f)
    case .success(var f):
      guard let removed = body(&f.items) else { return .success(()) }
      if case .failure(let w) = write(f) { return .failure(w) }
      for e in removed { media.release(e) }
      return .success(())
    }
  }

  /// A raw entry from a reader put at the front, answering the stored entry. A duplicate moves the
  /// entry already there, a new one has its media stored first, and the count and the frozen bytes
  /// are trimmed after.
  public func add(_ raw: CBEntry, image: Data? = nil, now: Int) async -> Result<CBEntry, Failure> {
    let key = CBModel.key(raw)
    if let key {
      switch read() {
      case .failure(let f): return .failure(f)
      case .success(let items) where items.contains(where: { $0.key == key }):
        var stored = raw
        return change { h in
          stored = CBModel.add(&h, raw).0
          return []
        }.map { stored }
      default: break
      }
    }
    let entry = await media.ingest(raw, image: image, now: now)
    var stored = entry, fresh = true
    let result = change { h in
      let (e, isNew) = CBModel.add(&h, entry)
      stored = e
      fresh = isNew
      var removed = CBModel.reapCount(&h, max: limits.maxEntries)
      removed += media.enforceBudget(&h, cap: limits.maxSnapshotBytes)
      return removed
    }
    // Copied again while its media were stored, so what was just stored is not needed.
    // Copied again while its media were stored, or not written, so what was just stored is not needed.
    if !fresh { media.release(entry) }
    if case .failure = result { media.release(entry) }
    return result.map { stored }
  }

  /// A used entry floated to the top with its time refreshed, answering whether it was found.
  public func moveToFront(_ entry: CBEntry, now: Int) -> Result<Bool, Failure> {
    var found = false
    return change { h in
      found = CBModel.moveToFront(&h, entry, now: now)
      return found ? [] : nil
    }.map { found }
  }

  /// An entry's text replaced in place, any other entry now sharing its key leaving.
  public func replaceText(_ entry: CBEntry, with fresh: CBEntry) -> Result<CBEntry?, Failure> {
    var stored: CBEntry?
    return change { h in
      let (e, dropped) = CBModel.replaceText(&h, entry, fresh)
      stored = e
      return e == nil ? nil : dropped
    }.map { stored }
  }

  /// One entry deleted with its media, answering whether it was there.
  public func remove(_ entry: CBEntry) -> Result<Bool, Failure> {
    var found = false
    return change { h in
      guard let i = CBModel.indexOf(h, entry) else { return nil }
      found = true
      return [h.remove(at: i)]
    }.map { found }
  }

  /// Every entry the predicate takes deleted with its media in one write, answering how many. The
  /// predicate is asked with the entry and its place, 1 based, newest first.
  public func removeWhere(_ pred: (CBEntry, Int) -> Bool) -> Result<Int, Failure> {
    var count = 0
    return change { h in
      let removed = CBModel.removeWhere(&h, pred)
      count = removed.count
      return removed.isEmpty ? nil : removed
    }.map { count }
  }

  /// The whole history deleted with its media, answering how many entries it held.
  public func clear() -> Result<Int, Failure> {
    var count = 0
    return change { h in
      let all = h
      count = all.count
      h = []
      return all
    }.map { count }
  }
}
