// The layouts file, `~/.olm/data/workspaces/layouts.json`, the one plugins/workspaces/store.lua
// writes, docs/DESIGN-APP-WORKSPACES.md Where layouts live. Read fresh on every ask, so a layout
// taken from the list shows at once, and written whole and atomically on each change, keeping every
// field and entry it does not know, since the change itself is WSModel's on the decoded value.
//
// A file that is there and will not parse, or is not this shape, is the only copy of every layout a
// person took, so it is never written over. It is read once more after a moment, in case it was
// caught mid write, and then moved aside under a stamped name, the way the Lua store does it.

import Foundation

public struct WSStore: Sendable {
  public let url: URL

  public init(url: URL = WSStore.defaultURL) { self.url = url }

  public static var defaultURL: URL {
    FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent(".olm/data/workspaces/layouts.json")
  }

  public enum Failure: Error, Equatable, CustomStringConvertible {
    /// The file would not read, and was moved to this path, or nil when even that failed.
    case unreadable(movedTo: String?)
    case refused(String)
    case write(String)

    public var description: String {
      switch self {
      case .unreadable(let to):
        return to.map { "The layouts file could not be read and was moved to \($0)" }
          ?? "The layouts file could not be read, and was left where it is"
      case .refused(let why): return why.prefix(1).uppercased() + why.dropFirst()
      case .write(let why): return "The layouts file could not be written, \(why)"
      }
    }
  }

  /// The whole file, an empty one when there is none yet.
  public func read() -> Result<WSValue, Failure> {
    guard FileManager.default.fileExists(atPath: url.path) else { return .success(WSModel.emptyFile()) }
    if let value = parse() { return .success(value) }
    Thread.sleep(forTimeInterval: 0.2)
    if let value = parse() { return .success(value) }
    return .failure(.unreadable(movedTo: setAside()))
  }

  /// Every layout as the lists summarise it, for the displays attached now.
  public func summaries(builtIn: Bool, externals: Int) -> Result<[WSSummary], Failure> {
    read().map { WSModel.summaries($0, builtIn: builtIn, externals: externals) }
  }

  /// Reads the file, makes one change through the model and writes it back, or says why not.
  public func change(_ body: (inout WSValue) -> WSModel.Answer) -> Result<Void, Failure> {
    switch read() {
    case .failure(let f): return .failure(f)
    case .success(var file):
      let answer = body(&file)
      guard answer.ok else { return .failure(.refused(answer.message ?? "refused")) }
      return write(file)
    }
  }

  public func rename(id: String, to name: String) -> Result<Void, Failure> {
    change { WSModel.rename(&$0, id: id, name: name) }
  }

  public func remove(id: String) -> Result<Void, Failure> {
    change { WSModel.remove(&$0, id: id) }
  }

  /// Whether applying the layout opens the apps that are not running.
  public func setOpensClosed(id: String, on: Bool) -> Result<Void, Failure> {
    change { WSModel.setOpensClosed(&$0, id: id, on: on) }
  }

  /// An app left out of a layout or taken back in, its windows kept either way, so a new snapshot
  /// keeps it out and Include has something to place.
  public func setExcluded(id: String, bundle: String, excluded: Bool) -> Result<Void, Failure> {
    change { WSModel.setExcluded(&$0, id: id, bundle: bundle, excluded: excluded) }
  }

  private func parse() -> WSValue? {
    guard let data = try? Data(contentsOf: url),
      let any = try? JSONSerialization.jsonObject(with: data) else { return nil }
    let value = WSValue(any)
    return WSModel.validFile(value) ? value : nil
  }

  private func setAside() -> String? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMddHHmmss"
    let aside = url.path + ".corrupt." + f.string(from: Date())
    return (try? FileManager.default.moveItem(atPath: url.path, toPath: aside)) == nil ? nil : aside
  }

  private func write(_ file: WSValue) -> Result<Void, Failure> {
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      let data = try JSONSerialization.data(withJSONObject: file.any, options: [.prettyPrinted, .sortedKeys])
      try data.write(to: url, options: .atomic)
      return .success(())
    } catch {
      return .failure(.write(error.localizedDescription))
    }
  }
}
