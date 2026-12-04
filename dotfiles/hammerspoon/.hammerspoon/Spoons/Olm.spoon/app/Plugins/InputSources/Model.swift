// The Input Sources list's pure half in Swift, the port of plugins/inputsources/model.lua and of
// lib/recency.lua's order, step 6.8a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-INPUT-SOURCES.md.
// olm-fixtures holds every function here to test/fixtures/inputsources/model.json, recorded from the
// Lua by test/inputsources-record.lua, so the list, its rows and its order answer as Hammerspoon's do.

import Foundation

/// One enabled source, model.lua's sources entry.
public struct ISSource: Equatable, Sendable {
  public var id: String
  public var name: String
  public var kind: String
  public var icon: String
  public var current: Bool
  public init(id: String, name: String, kind: String, icon: String, current: Bool) {
    self.id = id
    self.name = name
    self.kind = kind
    self.icon = icon
    self.current = current
  }
}

/// A row as model.lua's rows answers it, the inert one where nothing is enabled.
public struct ISRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var chosen: Bool
  /// The source's id, nil for the inert row.
  public var id: String?
}

public enum ISModel {
  public static let layout = "Keyboard layout"
  public static let method = "Input method"
  public static let placeholder = "Search input sources"

  /// Every enabled layout, then every enabled method, a source with no name named by its id.
  public static func sources(layouts: (ids: [String], names: [String]), methods: (ids: [String], names: [String]),
                             current: String?) -> [ISSource] {
    var out: [ISSource] = []
    for (set, kind, icon) in [(layouts, layout, "layout"), (methods, method, "method")] {
      for (i, id) in set.ids.enumerated() {
        out.append(ISSource(id: id, name: i < set.names.count ? set.names[i] : id, kind: kind, icon: icon,
          current: id == current))
      }
    }
    return out
  }

  /// The source in use moved first, the rest kept in order.
  public static func leadCurrent(_ list: [ISSource]) -> [ISSource] {
    guard let i = list.firstIndex(where: \.current) else { return list }
    var out = list
    out.insert(out.remove(at: i), at: 0)
    return out
  }

  public static func rows(_ list: [ISSource]) -> [ISRow] {
    if list.isEmpty {
      return [ISRow(title: "No input sources", subtitle: "System Settings lists none", icon: "layout", chosen: false, id: nil)]
    }
    return list.map { ISRow(title: $0.name, subtitle: $0.current ? "In use" : $0.kind, icon: $0.icon, chosen: $0.current, id: $0.id) }
  }
}

/// lib/recency.lua's order, keys newest first, compared by their bytes as a Lua table compares them.
public enum ISRecency {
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
