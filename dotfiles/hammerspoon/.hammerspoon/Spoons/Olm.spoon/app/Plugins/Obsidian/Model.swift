// Obsidian's pure half, step 7.9a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-OBSIDIAN.md, the twin
// of plugins/obsidian/model.lua, held to the cases test/obsidian-record.lua records into
// test/fixtures/obsidian/model.json. Strings are compared by their bytes, as Lua compares them.

import Foundation

/// A vault Obsidian's registry lists whose folder exists.
public struct OBVault: Sendable, Equatable {
  public var id: String
  public var path: String
  public var name: String
  public var open: Bool
  public var ignore: [String]
  public init(id: String, path: String, name: String, open: Bool, ignore: [String]) {
    self.id = id
    self.path = path
    self.name = name
    self.open = open
    self.ignore = ignore
  }
}

/// A markdown file under a vault.
public struct OBNote: Sendable, Equatable {
  public var vault: OBVault
  public var rel: String
  public var name: String
  public var folder: String
  public var mtime: Double
  public var ignored: Bool
}

/// What choosing a row does.
public enum OBItem: Sendable, Equatable {
  case open(vault: String, rel: String, key: String)
  case new(String)
  case search(String)
}

/// A row of the list, the Lua row's fields.
public struct OBRow: Sendable, Equatable {
  public var title: String
  public var subtitle: String
  public var icon: String?
  public var item: OBItem?
  public var enabled: Bool?
  public var tier: Int?
  public var bonus: Double?
  public var pinned = false
}

public enum OBModel {
  public static let iconNote = "note"
  public static let iconNew = "new"
  public static let iconSearch = "search"
  public static let placeholder = "Search notes"

  static func less(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }
  static func same(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }
  static func hasPrefix(_ s: String, _ p: String) -> Bool { s.utf8.starts(with: p.utf8) }

  /// A JSON true, not a number that bridges to one.
  static func isTrue(_ v: Any?) -> Bool {
    guard let n = v as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID() && n.boolValue
  }

  /// The last path component, or the path when it ends in a slash, Lua's "([^/]+)$" or the path.
  static func lastPart(_ path: String) -> String {
    let bytes = Array(path.utf8)
    guard let last = bytes.last, last != UInt8(ascii: "/") else { return path }
    let start = bytes.lastIndex(of: UInt8(ascii: "/")).map { $0 + 1 } ?? 0
    return String(decoding: bytes[start...], as: UTF8.self)
  }

  /// The vaults from the registry decoded, each vault path's app.json decoded and the vault paths that
  /// are directories, the open one first, then by name, then by id.
  public static func vaults(_ registry: Any?, apps: [String: Any], dirs: Set<String>) -> [OBVault] {
    guard let reg = registry as? [String: Any], let list = reg["vaults"] as? [String: Any] else { return [] }
    var out: [OBVault] = []
    for (id, value) in list {
      guard let v = value as? [String: Any], let path = v["path"] as? String, dirs.contains(path) else { continue }
      var ignore: [String] = []
      if let app = apps[path] as? [String: Any], let filters = app["userIgnoreFilters"] as? [Any] {
        for case let f as String in filters {
          let b = Array(f.utf8)
          let regex = b.count >= 2 && b.first == UInt8(ascii: "/") && b.last == UInt8(ascii: "/")
          if !regex { ignore.append(f) }
        }
      }
      out.append(OBVault(id: id, path: path, name: lastPart(path), open: isTrue(v["open"]), ignore: ignore))
    }
    out.sort { a, b in
      if a.open != b.open { return a.open }
      if !same(a.name, b.name) { return less(a.name, b.name) }
      return less(a.id, b.id)
    }
    return out
  }

  /// Whether a vault relative path sits under an excluded prefix.
  public static func ignored(_ rel: String, _ prefixes: [String]) -> Bool {
    prefixes.contains { hasPrefix(rel, $0) }
  }

  /// Whether the walk looks at a directory entry at all, no dot entry.
  public static func walks(_ entry: String) -> Bool {
    guard let first = entry.utf8.first else { return false }
    return first != UInt8(ascii: ".")
  }

  /// The note a vault relative path makes, nil for a file that is not markdown.
  public static func note(_ vault: OBVault, _ rel: String, mtime: Double) -> OBNote? {
    let entry = Array(lastPart(rel).utf8)
    guard entry.count >= 3, entry.suffix(3).elementsEqual(".md".utf8) else { return nil }
    let bytes = Array(rel.utf8)
    let folder = bytes.lastIndex(of: UInt8(ascii: "/")).map { String(decoding: bytes[..<$0], as: UTF8.self) } ?? ""
    return OBNote(vault: vault, rel: rel, name: String(decoding: entry.dropLast(3), as: UTF8.self), folder: folder,
      mtime: mtime, ignored: ignored(rel, vault.ignore))
  }

  /// The remembered key, the vault id and the vault relative path.
  public static func keyOf(_ n: OBNote) -> String { n.vault.id + "/" + n.rel }

  /// The note rows in resting order, the remembered ones leading by their place.
  public static func resting(_ notes: [OBNote], ranks: [String: Int], vaultCount: Int) -> [OBRow] {
    let list = notes.sorted { a, b in
      if a.ignored != b.ignored { return b.ignored }
      if a.mtime != b.mtime { return a.mtime > b.mtime }
      if !same(a.rel, b.rel) { return less(a.rel, b.rel) }
      return less(a.vault.id, b.vault.id)
    }
    var seen: [(n: OBNote, r: Int, i: Int)] = [], rest: [OBNote] = []
    for (i, n) in list.enumerated() {
      if let r = ranks[keyOf(n)] { seen.append((n, r, i)) } else { rest.append(n) }
    }
    seen.sort { $0.r != $1.r ? $0.r < $1.r : $0.i < $1.i }
    let ordered = seen.map(\.n) + rest
    let count = seen.count
    return ordered.enumerated().map { index, n in
      let i = index + 1
      var whereAt = n.folder.isEmpty ? n.vault.name : n.folder
      if vaultCount > 1, !n.folder.isEmpty { whereAt = n.vault.name + "  " + n.folder }
      var row = OBRow(title: n.name, subtitle: whereAt, icon: iconNote, item: .open(vault: n.vault.id, rel: n.rel, key: keyOf(n)))
      if n.ignored { row.tier = 1 }
      if i <= count { row.bonus = Double(count - i + 1) / Double(count) }
      return row
    }
  }

  /// Lua's %s, the C locale's white space.
  static func space(_ b: UInt8) -> Bool { b == 32 || (b >= 9 && b <= 13) }

  static func trim(_ s: String) -> String {
    let b = Array(s.utf8)
    guard let start = b.firstIndex(where: { !space($0) }), let end = b.lastIndex(where: { !space($0) }) else { return "" }
    return String(decoding: b[start...end], as: UTF8.self)
  }

  /// The list's rows for a query.
  public static func rows(_ query: String?, resting: [OBRow], vaults: [OBVault]) -> [OBRow] {
    let q = trim(query ?? "")
    guard let first = vaults.first else {
      var r = OBRow(title: "Obsidian knows no vaults yet", subtitle: "open a vault in Obsidian once and it appears here",
        enabled: false)
      r.pinned = true
      return [r]
    }
    var rows = resting
    if !q.isEmpty {
      var new = OBRow(title: "New note \"\(q)\"", subtitle: "creates it in " + first.name, icon: iconNew, item: .new(q))
      new.pinned = true
      rows.append(new)
      var search = OBRow(title: "Search notes for \"\(q)\"", subtitle: "full text search inside Obsidian", icon: iconSearch,
        item: .search(q))
      search.pinned = true
      rows.append(search)
    }
    return rows
  }

  /// Percent encoded, everything but ASCII letters, digits and - . _ ~, a byte at a time.
  public static func enc(_ s: String) -> String {
    var out = ""
    for b in s.utf8 {
      let keep = (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b == 45 || b == 46 || b == 95 || b == 126
      out += keep ? String(UnicodeScalar(b)) : String(format: "%%%02X", b)
    }
    return out
  }

  /// The obsidian URL choosing an item sends, nil for none.
  public static func url(_ item: OBItem?, vaults: [OBVault]) -> String? {
    switch item {
    case .open(let vault, let rel, _)?:
      var path = rel
      if path.utf8.count >= 3, path.utf8.suffix(3).elementsEqual(".md".utf8) {
        path = String(decoding: Array(path.utf8).dropLast(3), as: UTF8.self)
      }
      return "obsidian://open?vault=" + enc(vault) + "&file=" + enc(path)
    case .new(let name)?:
      guard let v = vaults.first else { return nil }
      return "obsidian://new?vault=" + enc(v.id) + "&name=" + enc(name)
    case .search(let words)?:
      guard let v = vaults.first else { return nil }
      return "obsidian://search?vault=" + enc(v.id) + "&query=" + enc(words)
    case nil:
      return nil
    }
  }
}
