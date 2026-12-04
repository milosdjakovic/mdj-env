// The Emoji picker's pure half in Swift, the port of plugins/emoji/model.lua, step 6.6a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-EMOJI.md, and the reader of plugins/emoji/data.lua.
// olm-fixtures holds every function here to test/fixtures/emoji/model.json, recorded from the Lua by
// test/emoji-record.lua, so the rows, the keyword phrases, the pick memory and the resting order
// answer exactly as Hammerspoon's list does, and the reader reads the dataset as Lua's loader does.
//
// The Lua reads text as bytes and its classes are ASCII, so this file does the same: whitespace is
// space, tab, newline, vertical tab, form feed and return, and lower case touches A to Z alone.

import Foundation

/// One glyph of the dataset, data.lua's five fields.
public struct EMEntry: Equatable, Sendable {
  /// The glyph.
  public var e: String
  /// Its name.
  public var n: String
  /// An emoji's shortcodes, or a symbol's synonym line or category.
  public var a: String?
  /// The lowered words the generator folded together, the name first.
  public var k: String?
  /// e for an emoji, s for a symbol.
  public var t: String

  public init(e: String, n: String, a: String? = nil, k: String? = nil, t: String) {
    self.e = e
    self.n = n
    self.a = a
    self.k = k
    self.t = t
  }
}

/// A row as model.lua's row answers it.
public struct EMRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String?
  public var names: [String]
  public var keywords: String
  public var tier: Int
  public var glyph: String
}

/// A glyph as a key of the pick memory, equal only to the same bytes, as a Lua table key is. Swift
/// calls two canonically equivalent strings equal, Å the letter and Å the Ångström sign, and a memory
/// keyed by String would fold their picks into one and write one back where the Lua side kept two.
public struct EMGlyph: Hashable, Sendable, ExpressibleByStringLiteral {
  public let string: String
  public init(_ string: String) { self.string = string }
  public init(stringLiteral value: String) { self.string = value }
  public static func == (a: EMGlyph, b: EMGlyph) -> Bool { a.string.utf8.elementsEqual(b.string.utf8) }
  public func hash(into h: inout Hasher) { for b in string.utf8 { h.combine(b) } }
}

/// The pick memory, { n = tick, g = { glyph = { v = score, k = tick } } }.
public struct EMMemory: Equatable, Sendable {
  /// A glyph's score and the tick it was last picked at, either absent as a written file may leave
  /// it, read as nothing and kept that way, as the Lua reads `v or 0` and `k or 0`.
  public struct Pick: Equatable, Sendable {
    public var v: Double?
    public var k: Int?
    public init(v: Double?, k: Int?) {
      self.v = v
      self.k = k
    }
  }
  public var n: Int
  public var g: [EMGlyph: Pick]
  public init(n: Int = 0, g: [EMGlyph: Pick] = [:]) {
    self.n = n
    self.g = g
  }
}

public enum EMModel {
  public static let recentsMax = 12
  public static let decay = 0.9
  public static let pruneFloor = 0.05

  static func isSpace(_ b: UInt8) -> Bool { b == 32 || (b >= 9 && b <= 13) }
  static func lower(_ s: String) -> [UInt8] { s.utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 } }
  static func words(_ bytes: ArraySlice<UInt8>) -> [String] {
    bytes.split(whereSeparator: isSpace).map { String(decoding: $0, as: UTF8.self) }
  }

  /// An emoji's shortcodes, each a further name, none for a symbol.
  public static func aliases(_ e: EMEntry) -> [String] {
    e.t == "e" ? words(ArraySlice((e.a ?? "").utf8)) : []
  }

  /// The words after the name and an emoji's shortcodes, as comma separated phrases, an ampersand
  /// joining its neighbours, a phrase repeated kept once.
  public static func keywords(_ e: EMEntry) -> String {
    var k = ArraySlice((e.k ?? "").utf8)
    let name = lower(e.n) + [32]
    if k.starts(with: name) { k = k.dropFirst(name.count) }
    if e.t == "e", let a = e.a, !a.isEmpty {
      let aliases = lower(a) + [32]
      if k.starts(with: aliases) { k = k.dropFirst(aliases.count) }
    }
    var phrases: [String] = []
    var join = false
    for w in words(k) {
      if w == "&" && !phrases.isEmpty {
        phrases[phrases.count - 1] += " &"
        join = true
      } else if join {
        phrases[phrases.count - 1] += " " + w
        join = false
      } else {
        phrases.append(w)
      }
    }
    var seen = Set<String>(), out: [String] = []
    for p in phrases where seen.insert(p).inserted { out.append(p) }
    return out.joined(separator: ", ")
  }

  public static func row(_ e: EMEntry) -> EMRow {
    EMRow(title: e.n, subtitle: e.a, names: aliases(e), keywords: keywords(e), tier: e.t == "e" ? 0 : 1, glyph: e.e)
  }

  static func decayed(_ p: EMMemory.Pick, _ n: Int) -> Double { (p.v ?? 0) * pow(decay, Double(n - (p.k ?? 0))) }

  /// The glyphs that lead the empty field, the highest decayed score first, the later pick breaking a
  /// tie, at most twelve, a glyph has does not know skipped.
  public static func recent(_ mem: EMMemory, has: (String) -> Bool) -> [String] {
    let ranked = mem.g.filter { has($0.key.string) }.map { (glyph: $0.key.string, eff: decayed($0.value, mem.n), k: $0.value.k ?? 0) }
      .sorted { x, y in
        if x.eff != y.eff { return x.eff > y.eff }
        if x.k != y.k { return x.k > y.k }
        return Array(x.glyph.utf8).lexicographicallyPrecedes(Array(y.glyph.utf8))
      }
    return ranked.prefix(recentsMax).map(\.glyph)
  }

  /// A pick into the memory: the tick moves on, the glyph decays to it and gains one, and any other
  /// glyph decayed under the floor is dropped.
  public static func promote(_ mem: inout EMMemory, _ glyph: String) {
    guard !glyph.isEmpty else { return }
    mem.n += 1
    let n = mem.n
    let key = EMGlyph(glyph)
    let v = mem.g[key].map { decayed($0, n) + 1 } ?? 1
    mem.g[key] = EMMemory.Pick(v: v, k: n)
    for (g, p) in mem.g where g != key && decayed(p, n) < pruneFloor { mem.g[g] = nil }
  }

  /// The resting order, the recents first and the dataset after with them removed, as glyphs.
  public static func order(_ data: [EMEntry], _ mem: EMMemory) -> [String] {
    let known = Set(data.map(\.e))
    let lead = recent(mem) { known.contains($0) }
    let seen = Set(lead)
    return lead + data.map(\.e).filter { !seen.contains($0) }
  }

  /// FNV-1a over every entry's five fields, model.lua's digest.
  public static func digest(_ data: [EMEntry]) -> String {
    var h: UInt32 = 0x811c9dc5
    func feed<S: Sequence>(_ s: S) where S.Element == UInt8 { for b in s { h = (h ^ UInt32(b)) &* 0x01000193 } }
    for e in data {
      for f in [e.e, e.n, e.a ?? "", e.k ?? ""] { feed(f.utf8); feed([31]) }
      feed(e.t.utf8)
      feed([30])
    }
    return String(format: "%08x", h)
  }
}

/// The reader of data.lua, the generator's fixed shape, one entry a line, each value a string %q
/// wrote. A line that is not an entry is skipped and counted, and the frame, return, the braces and
/// a comment, is read past.
public enum EMData {
  public static func parse(_ text: String) -> (entries: [EMEntry], skipped: Int) {
    var entries: [EMEntry] = [], skipped = 0
    for raw in text.split(separator: "\n", omittingEmptySubsequences: true) {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.isEmpty || line.hasPrefix("--") || line == "return {" || line == "}" { continue }
      if let e = entry(Array(line.utf8)) { entries.append(e) } else { skipped += 1 }
    }
    return (entries, skipped)
  }

  /// The dataset at a path, nil when the file will not read.
  public static func load(_ url: URL) -> (entries: [EMEntry], skipped: Int)? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return parse(String(decoding: data, as: UTF8.self))
  }

  static func entry(_ b: [UInt8]) -> EMEntry? {
    var i = 0
    func at(_ c: UInt8) -> Bool { i < b.count && b[i] == c }
    guard at(123) else { return nil }  // {
    i += 1
    var fields: [String: String] = [:]
    while i < b.count && !at(125) {  // }
      var key: [UInt8] = []
      while i < b.count, (b[i] >= 97 && b[i] <= 122) { key.append(b[i]); i += 1 }
      guard !key.isEmpty, at(61) else { return nil }  // =
      i += 1
      guard let value = string(b, &i) else { return nil }
      fields[String(decoding: key, as: UTF8.self)] = value
      if at(44) { i += 1 }  // ,
    }
    guard at(125) else { return nil }
    i += 1
    if at(44) { i += 1 }
    guard i == b.count, let e = fields["e"], let n = fields["n"], let t = fields["t"] else { return nil }
    return EMEntry(e: e, n: n, a: fields["a"], k: fields["k"], t: t)
  }

  /// A double quoted Lua string at i, its escapes undone, i left after the closing quote.
  static func string(_ b: [UInt8], _ i: inout Int) -> String? {
    guard i < b.count, b[i] == 34 else { return nil }
    i += 1
    var out: [UInt8] = []
    while i < b.count {
      let c = b[i]
      if c == 34 {
        i += 1
        return String(decoding: out, as: UTF8.self)
      }
      if c != 92 {
        out.append(c)
        i += 1
        continue
      }
      i += 1
      guard i < b.count else { return nil }
      let x = b[i]
      let simple: [UInt8: UInt8] = [97: 7, 98: 8, 102: 12, 110: 10, 114: 13, 116: 9, 118: 11, 92: 92, 34: 34, 39: 39, 10: 10]
      if let s = simple[x] {
        out.append(s)
        i += 1
      } else if x >= 48 && x <= 57 {
        var v = 0, digits = 0
        while digits < 3, i < b.count, b[i] >= 48, b[i] <= 57 {
          v = v * 10 + Int(b[i] - 48)
          i += 1
          digits += 1
        }
        guard v <= 255 else { return nil }
        out.append(UInt8(v))
      } else {
        return nil
      }
    }
    return nil
  }
}
