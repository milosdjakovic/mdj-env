// The profiles a person captured and the ones curated for this machine, as Olm.app reads them, step
// 7.1c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DISPLAY-PROFILES.md Where the data lives.
//
// DPStore is plugins/displayprofiles/store.lua's twin over the same file,
// ~/.config/olm/displayProfiles.json, a map from LocalHostName to a list of { name, command }. It is
// read fresh on every ask and written whole on each change, every other host and every field it does
// not know kept as they were. The file is a link stow made into the dotfiles/olm package, so a write
// goes to the file the link names, keeping it tracked. A file that is there and does not read as a map
// is the only copy of every profile captured anywhere, so it is never written over, as the Lua store
// refuses too.
//
// DPCurated reads this machine's own profiles, ~/.config/olm/machine/displays.toml's profiles list,
// read only here as in the Lua.

import Foundation
import OlmConfig
import SystemConfiguration

public struct DPStore: Sendable {
  public let url: URL
  public let host: String

  public init(url: URL, host: String) {
    self.url = url
    self.host = host
  }

  /// This Mac's LocalHostName, the key the Lua root reads through scutil, nil where macOS has none.
  public static func localHostName() -> String? {
    guard let name = SCDynamicStoreCopyLocalHostName(nil) as String?, !name.isEmpty else { return nil }
    return name
  }

  public enum Failure: Error, Equatable, CustomStringConvertible {
    case unreadable
    case refused(String)
    case write(String)

    public var description: String {
      switch self {
      case .unreadable: return "the profiles file could not be read, so it was left as it is"
      case .refused(let why): return why
      case .write(let why): return "the profiles file could not be written, \(why)"
      }
    }
  }

  /// The whole file, an empty map when there is none yet.
  func readAll() -> Result<[String: Any], Failure> {
    guard FileManager.default.fileExists(atPath: url.path) else { return .success([:]) }
    guard let data = try? Data(contentsOf: url),
      let all = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return .failure(.unreadable) }
    return .success(all)
  }

  /// This host's captured profiles in file order, every one editable, none where the file has none
  /// or will not read.
  public func list() -> [DPProfile] {
    guard case .success(let all) = readAll(), let list = all[host] as? [Any] else { return [] }
    return list.compactMap { entry in
      guard let e = entry as? [String: Any], let name = e["name"] as? String, let command = e["command"] as? String else { return nil }
      return DPProfile(name: name, command: command, editable: true)
    }
  }

  /// Reads the file, changes this host's list and writes it back, nil once written, else why not.
  func change(_ body: (inout [[String: Any]]) -> Failure?) -> Failure? {
    switch readAll() {
    case .failure(let f): return f
    case .success(var all):
      var list = (all[host] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
      if let refused = body(&list) { return refused }
      all[host] = list
      return write(all)
    }
  }

  /// A captured profile added at the end, refused when the name is empty or this host has it.
  public func add(name: String, command: String) -> Failure? {
    let name = DPModel.trim(name)
    if name.isEmpty { return .refused("name is empty") }
    if command.isEmpty { return .refused("no arrangement to capture") }
    return change { list in
      if list.contains(where: { DPModel.same($0["name"] as? String, name) }) { return .refused("name already used") }
      list.append(["name": name, "command": command])
      return nil
    }
  }

  public func rename(_ oldName: String, to newName: String) -> Failure? {
    let newName = DPModel.trim(newName)
    if newName.isEmpty { return .refused("name is empty") }
    if DPModel.same(newName, oldName) { return nil }
    return change { list in
      if list.contains(where: { DPModel.same($0["name"] as? String, newName) }) { return .refused("name already used") }
      guard let i = list.firstIndex(where: { DPModel.same($0["name"] as? String, oldName) }) else { return .refused("profile not found") }
      list[i]["name"] = newName
      return nil
    }
  }

  public func remove(_ name: String) -> Failure? {
    change { list in
      guard let i = list.firstIndex(where: { DPModel.same($0["name"] as? String, name) }) else { return .refused("profile not found") }
      list.remove(at: i)
      return nil
    }
  }

  /// Pretty printed with sorted keys, so a hand edit or a git diff reads cleanly, written atomically
  /// to the file the link names.
  func write(_ all: [String: Any]) -> Failure? {
    do {
      var data = try JSONSerialization.data(withJSONObject: all, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
      data.append(0x0A)
      try data.write(to: url.resolvingSymlinksInPath(), options: .atomic)
      return nil
    } catch {
      return .write(error.localizedDescription)
    }
  }
}

public enum DPCurated {
  /// This machine's curated profiles, read only, from displays.toml's profiles list. A table keyed by
  /// host, the shape the Lua files had, gives this host's list, as the Lua root's configure reads it.
  public static func read(_ url: URL, host: String?) -> [DPProfile] {
    guard let doc = try? TOML.read(url).foundation else { return [] }
    var list = doc["profiles"] as? [Any]
    if list == nil, let host, let byHost = doc["profiles"] as? [String: Any] { list = byHost[host] as? [Any] }
    return (list ?? []).compactMap { entry in
      guard let e = entry as? [String: Any], let name = e["name"] as? String, let command = e["command"] as? String else { return nil }
      return DPProfile(name: name, command: command)
    }
  }
}
