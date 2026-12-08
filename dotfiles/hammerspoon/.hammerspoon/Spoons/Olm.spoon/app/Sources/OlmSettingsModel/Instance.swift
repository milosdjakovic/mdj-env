// The store and the instance over it, step 8.4b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SETTINGS.md
// under 8.4. Ported line for line from lib/settings.lua's M.store and M.new, and held to the instance
// cases of test/fixtures/settings/model.json by olm-fixtures' runSettingsModel. The file read and
// write are handed in, so the fixtures run it in memory and the app over ~/.olm/settings.json.

import Foundation

/// Lua's equal, two plain values alike, an empty list and an empty table of keys the same, as the
/// Lua cannot tell them apart.
public func settingsEqual(_ a: Any?, _ b: Any?) -> Bool {
  let a: Any? = a is NSNull ? nil : a, b: Any? = b is NSNull ? nil : b
  switch (a, b) {
  case (nil, nil): return true
  case (nil, _), (_, nil): return false
  default: break
  }
  if SettingsModel.isBool(a) || SettingsModel.isBool(b) {
    return SettingsModel.bool(a) != nil && SettingsModel.bool(a) == SettingsModel.bool(b)
  }
  if let x = SettingsModel.number(a) {
    guard let y = SettingsModel.number(b) else { return false }
    return x == y
  }
  if let x = a as? String { return x == b as? String }
  let xl = a as? [Any], yl = b as? [Any], xd = a as? [String: Any], yd = b as? [String: Any]
  if (xl?.isEmpty ?? xd?.isEmpty ?? false) && (yl?.isEmpty ?? yd?.isEmpty ?? false) { return true }
  if let xl, let yl { return xl.count == yl.count && zip(xl, yl).allSatisfy { settingsEqual($0, $1) } }
  if let xd, let yd { return Set(xd.keys) == Set(yd.keys) && xd.allSatisfy { settingsEqual($0.value, yd[$0.key]) } }
  return false
}

/// Lua's truth, anything but nothing and false.
func truthy(_ v: Any?) -> Bool {
  guard let v, !(v is NSNull) else { return false }
  return SettingsModel.bool(v) != false
}

/// One JSON file, { version, values = { id = value } }. A file that cannot be read as a store is said
/// once and kept beside as settings.json.broken before the first write, so nothing set is lost.
public final class SettingsStore: @unchecked Sendable {
  public let path: String
  let writer: (String, Data) -> Bool
  let log: (String) -> Void
  var saved: [String: Any] = [:]
  var broken: Data?
  let lock = NSLock()

  public init(path: String, read: (String) -> Data?, write: @escaping (String, Data) -> Bool, log: @escaping (String) -> Void = { _ in }) {
    self.path = path
    self.writer = write
    self.log = log
    if let data = read(path), !data.isEmpty {
      if let doc = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let values = doc["values"] as? [String: Any] {
        saved = values
      } else if let doc = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let values = doc["values"] as? [Any], values.isEmpty {
        saved = [:]
      } else {
        broken = data
        log("Olm settings, \(path) is not a settings store, so every setting is on its file "
          + "and the file is kept as settings.json.broken at the next change")
      }
    }
  }

  /// The store over a file on disk, written through a temporary file and a rename.
  public static func file(_ path: String, log: @escaping (String) -> Void = { _ in }) -> SettingsStore {
    SettingsStore(path: path, read: { FileManager.default.contents(atPath: $0) }, write: { p, data in
      let url = URL(fileURLWithPath: p)
      try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      return (try? data.write(to: url, options: .atomic)) != nil
    }, log: log)
  }

  func flush() -> Bool {
    if let broken {
      _ = writer(path + ".broken", broken)
      self.broken = nil
    }
    let doc: [String: Any] = ["version": SettingsModel.version, "values": saved]
    let data = (try? JSONSerialization.data(withJSONObject: doc, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    let ok = writer(path, data)
    if !ok { log("Olm settings, \(path) could not be written") }
    return ok
  }

  /// The saved value, or nil.
  public func get(_ id: String) -> Any? { lock.withLock { saved[id] } }

  /// Saves a value, nil to remove it, and writes nothing when it is the one already saved.
  @discardableResult public func set(_ id: String, _ value: Any?) -> Bool {
    lock.withLock {
      let value: Any? = value is NSNull ? nil : value
      if settingsEqual(saved[id], value) { return true }
      saved[id] = value
      return flush()
    }
  }

  /// Every saved value by id.
  public func values() -> [String: Any] { lock.withLock { saved } }

  /// Whether the file holds a store yet.
  public var isEmpty: Bool { lock.withLock { saved.isEmpty && broken == nil } }

  /// Fills an empty store once with the values of another, the app's from the store both products
  /// shared until 8.4, Milos's call of 2026-12-02. Answers the ids taken, nothing when this store
  /// already holds a value.
  @discardableResult public func fill(from other: [String: Any]) -> [String] {
    lock.withLock {
      guard saved.isEmpty, broken == nil, !other.isEmpty else { return [] }
      saved = other
      _ = flush()
      return other.keys.sorted()
    }
  }
}

/// The one instance the app holds. It knows every declaration, the default each one was found with,
/// and answers the share the window draws.
public final class SettingsInstance: @unchecked Sendable {
  public let store: SettingsStore
  let log: (String) -> Void
  var order: [String] = []
  var byId: [String: SettingDecl] = [:]
  var defaults: [String: Any] = [:]
  var said: Set<String> = []
  var switchOn: (String) -> Bool = { _ in false }

  public init(store: SettingsStore, declared: [SettingDecl]? = nil, log: @escaping (String) -> Void = { _ in }) {
    self.store = store
    self.log = log
    for decl in declared ?? SettingsModel.declared {
      guard let id = decl["id"] as? String else { continue }
      order.append(id)
      byId[id] = decl
      if decl["target"] == nil, let shipped = decl["shipped"] { defaults[id] = shipped }
    }
  }

  func sayOnce(_ id: String, _ why: String?) {
    if said.contains(id) { return }
    said.insert(id)
    log("Olm settings, the saved \(id) \(why ?? ""), so its file's value is used")
  }

  public func declaration(_ id: String) -> SettingDecl? { byId[id] }

  /// What answers a declaration's liveWhen, a switch's name to whether it is on.
  public func liveWhen(_ fn: @escaping (String) -> Bool) { switchOn = fn }

  /// live or reload, what a declaration applies on now.
  public func applies(_ id: String) -> String? {
    guard let decl = byId[id] else { return nil }
    if let name = decl["liveWhen"] as? String, switchOn(name) { return "live" }
    return decl["applies"] as? String
  }

  /// Lays fields over a declaration, or adds one. default is the file's value for a setting with no target.
  @discardableResult public func declare(_ id: String, _ fields: [String: Any]) -> SettingDecl {
    var decl = byId[id] ?? ["id": id, "keywords": [Any]()]
    if byId[id] == nil { order.append(id) }
    for (k, v) in fields where !(v is NSNull) {
      if k == "default" { defaults[id] = v } else { decl[k] = v }
    }
    byId[id] = decl
    return decl
  }

  /// A plugin's manifest settings declared and laid over its data, a group the data leaves out made
  /// so a saved value still reaches it. Answers the problems the manifest's settings had.
  public func plugin(_ identity: String, _ specs: Any?, _ data: inout [String: Any]) -> [String] {
    let (decls, problems) = SettingsModel.fromManifest(identity, specs)
    if decls.isEmpty { return problems }
    for decl in decls {
      if let target = decl["target"] as? [String], target.count > 2 {
        data = Self.making(data, Array(target[1..<(target.count - 1)]))
      }
      declare(decl["id"] as! String, decl)
    }
    overlay(identity, &data, nil, fill: true)
    return problems
  }

  /// root with a table at each word of path, made where it is not one.
  static func making(_ root: [String: Any], _ path: [String]) -> [String: Any] {
    guard let first = path.first else { return root }
    var out = root
    out[first] = making(root[first] as? [String: Any] ?? [:], Array(path.dropFirst()))
    return out
  }

  /// The table holding a target's last word, walking the words between its first and last, nil when
  /// one of them is not a table.
  static func walk(_ root: [String: Any], _ target: [String]) -> [String: Any]? {
    var node: Any = root
    if target.count > 2 {
      for word in target[1..<(target.count - 1)] {
        guard let table = node as? [String: Any] else { return nil }
        node = table[word] as Any
      }
    }
    return node as? [String: Any]
  }

  static func setting(_ root: [String: Any], _ path: [String], _ value: Any) -> [String: Any] {
    var out = root
    if path.count == 1 { out[path[0]] = value; return out }
    out[path[0]] = setting(root[path[0]] as? [String: Any] ?? [:], Array(path.dropFirst()), value)
    return out
  }

  /// For every declaration whose target starts with name, reads its default out of root, the file's
  /// value, else the same key of shipped, else the declaration's shipped one, and lays the saved value
  /// over it in place. fill also writes the shipped value where the file leaves the key out.
  public func overlay(_ name: String, _ root: inout [String: Any], _ shipped: [String: Any]?, fill: Bool = false) {
    for id in order {
      guard let decl = byId[id], let target = decl["target"] as? [String], target.first == name, target.count >= 2 else { continue }
      let key = target[target.count - 1]
      let parent = Self.walk(root, target)
      var found: Any? = parent?[key]
      if found == nil || found is NSNull, let shipped, let fromShipped = Self.walk(shipped, target) { found = fromShipped[key] }
      if found == nil || found is NSNull { found = decl["shipped"] }
      if let found, !(found is NSNull) { defaults[id] = found } else { defaults[id] = nil }
      let path = Array(target.dropFirst())
      if let savedValue = saved(id), parent != nil {
        root = Self.setting(root, path, savedValue)
      } else if fill, let parent, parent[key] == nil || parent[key] is NSNull, let found {
        root = Self.setting(root, path, found)
      }
    }
  }

  /// The saved value when it is one the declaration allows, else the default.
  public func value(_ id: String) -> Any? {
    if let decl = byId[id], let savedValue = store.get(id) {
      let (ok, why) = SettingsModel.check(decl, savedValue)
      if ok { return savedValue }
      sayOnce(id, why)
    }
    return defaults[id]
  }

  /// The saved value when it is one the declaration allows, else nil.
  public func saved(_ id: String) -> Any? {
    guard let savedValue = store.get(id), let decl = byId[id] else { return nil }
    let (ok, why) = SettingsModel.check(decl, savedValue)
    if ok { return savedValue }
    sayOnce(id, why)
    return nil
  }

  /// The file's value, or the shipped one when the file leaves it out.
  public func `default`(_ id: String) -> Any? { defaults[id] }

  /// The window's change of one setting, checked and saved, or with value nil reset. A value equal to
  /// the default is not saved. A plugin's switch is kept in its list. A hidden, absent or locked
  /// setting is refused.
  public func change(_ id: String, _ value: Any?) -> (ok: Bool, why: String?) {
    let value: Any? = value is NSNull ? nil : value
    guard let decl = byId[id], !truthy(decl["hidden"]), !truthy(decl["absent"]) else {
      return (false, "is not a setting the window shows")
    }
    if truthy(decl["locked"]) { return (false, "is locked, \(SettingsModel.text(decl["locked"]))") }
    if let member = decl["member"] as? [String: Any], let list = member["list"] as? String, let name = member["name"] as? String {
      var on = true
      if let value {
        guard let b = SettingsModel.bool(value) else { return (false, "is not on or off") }
        on = b
      }
      var off = SettingsModel.items(self.value(list)).compactMap { $0 as? String }.filter { $0 != name }
      if !on { off.append(name) }
      off.sort()
      store.set(list, off.isEmpty ? nil : off)
      return (true, nil)
    }
    guard let value else {
      store.set(id, nil)
      return (true, nil)
    }
    let (ok, why) = SettingsModel.check(decl, value)
    if !ok { return (false, why) }
    store.set(id, settingsEqual(value, defaults[id]) ? nil : value)
    return (true, nil)
  }

  /// An exported config taken whole, each value handed to change, and every saved value the file
  /// leaves out reset. Answers each refused id with why.
  public func importing(_ values: Any?, _ change: (String, Any?) -> (ok: Bool, why: String?)) -> [[String: String]] {
    guard let values = values as? [String: Any] else { return [["id": "values", "why": "is not a table"]] }
    var refused: [[String: String]] = []
    for id in order {
      let value = values[id]
      if value == nil || value is NSNull {
        if saved(id) != nil { _ = change(id, nil) }
      } else {
        let (ok, why) = change(id, value)
        if !ok { refused.append(["id": id, "why": why ?? ""]) }
      }
    }
    return refused
  }

  /// The share the window draws, every section in order with each setting's declaration, default and
  /// current value. A hidden or absent declaration is not drawn. extra answers a setting's extra.
  public func share(extra: (SettingDecl) -> Any? = { _ in nil }) -> [String: Any] {
    var sections: [[String: Any]] = []
    var index: [String: Int] = [:]
    for s in SettingsModel.sections {
      index[s["id"]!] = sections.count
      sections.append(["id": s["id"]!, "title": s["title"]!, "symbol": s["symbol"]!, "settings": [[String: Any]]()])
    }
    for id in order {
      guard let decl = byId[id], let section = decl["section"] as? String, let at = index[section],
        !truthy(decl["hidden"]), !truthy(decl["absent"]) else { continue }
      var row: [String: Any] = ["id": id, "keywords": decl["keywords"] ?? [Any]()]
      for f in ["title", "detail", "kind", "choices", "min", "max", "step", "unit", "locked", "page", "placeholder",
        "maxLength", "lines", "scheme", "source", "fixed", "details", "shortcuts"] {
        if let v = decl[f], !(v is NSNull) { row[f] = v }
      }
      if let a = applies(id) { row["applies"] = a }
      if let d = defaults[id] { row["default"] = d }
      if let x = extra(decl) { row["extra"] = x }
      if let member = decl["member"] as? [String: Any], let list = member["list"] as? String, let name = member["name"] as? String {
        row["plugin"] = name
        let off = SettingsModel.items(value(list)).contains { $0 as? String == name }
        row["value"] = !off
        row["default"] = true
      } else if let v = value(id) {
        row["value"] = v
      }
      var list = sections[at]["settings"] as! [[String: Any]]
      list.append(row)
      sections[at]["settings"] = list
    }
    return ["version": SettingsModel.version, "sections": sections.filter { !(($0["settings"] as? [Any])?.isEmpty ?? true) }]
  }
}
