import Foundation

// A reader for the subset of TOML Olm's config is written in, docs/DESIGN-APP-CONFIG.md, and the
// Swift twin of lib/toml.lua. The two are held to the same cases, test/fixtures/config/toml.json,
// which olm-fixtures runs, so a file reads the same in the app and in Hammerspoon.
//
// The subset is comments, [table] and [a.b] headers, [[array.of.tables]], bare and quoted keys,
// basic and literal strings on one line, whole numbers, decimals, true and false, arrays across
// lines with comments and a trailing comma, and inline tables on one line. Dotted keys before an
// equals sign, multi line strings, dates and times, and numbers with underscores, an exponent, a
// base prefix, inf or nan are refused with the file and the line, as the Lua refuses them.

public indirect enum TOMLValue: Equatable, Sendable {
  case string(String)
  case integer(Int)
  case decimal(Double)
  case bool(Bool)
  case array([TOMLValue])
  case table(TOMLTable)

  public var string: String? { if case .string(let s) = self { return s } else { return nil } }
  public var integer: Int? { if case .integer(let n) = self { return n } else { return nil } }
  /// A decimal, or a whole number read as one, since a config value written 2 means 2.0 there.
  public var number: Double? {
    switch self {
    case .decimal(let d): return d
    case .integer(let n): return Double(n)
    default: return nil
    }
  }
  public var bool: Bool? { if case .bool(let b) = self { return b } else { return nil } }
  public var array: [TOMLValue]? { if case .array(let a) = self { return a } else { return nil } }
  public var table: TOMLTable? { if case .table(let t) = self { return t } else { return nil } }

  /// The value as JSONSerialization would have read it, a whole number an Int and a decimal a
  /// Double, so a reader written for a share Hammerspoon wrote reads the file unchanged.
  public var foundation: Any {
    switch self {
    case .string(let s): return s
    case .integer(let n): return n
    case .decimal(let d): return d
    case .bool(let b): return b
    case .array(let a): return a.map(\.foundation)
    case .table(let t): return t.foundation
    }
  }
}

/// A table, its keys in the order the file wrote them.
public struct TOMLTable: Equatable, Sendable {
  public private(set) var keys: [String] = []
  private var values: [String: TOMLValue] = [:]

  public init() {}

  public subscript(key: String) -> TOMLValue? { values[key] }

  mutating func set(_ key: String, _ value: TOMLValue) {
    if values[key] == nil { keys.append(key) }
    values[key] = value
  }

  public var isEmpty: Bool { keys.isEmpty }

  /// The table as JSONSerialization would have read it, see TOMLValue.foundation.
  public var foundation: [String: Any] {
    var out: [String: Any] = [:]
    for key in keys { out[key] = values[key]?.foundation }
    return out
  }
}

public struct TOMLError: Error, CustomStringConvertible, Sendable {
  public let label: String
  public let line: Int
  public let why: String
  public var description: String { "\(label), line \(line), \(why)" }
}

public enum TOML {
  /// The text read to its root table, or a TOMLError naming the line it was refused on.
  public static func parse(_ text: String, label: String = "toml") throws -> TOMLTable {
    var parser = Parser(bytes: Array(text.utf8), label: label)
    return try parser.document()
  }

  public static func read(_ url: URL) throws -> TOMLTable {
    guard let data = FileManager.default.contents(atPath: url.path) else {
      throw TOMLError(label: url.path, line: 0, why: "the file could not be read")
    }
    return try parse(String(decoding: data, as: UTF8.self), label: url.path)
  }

  /// Every leaf a line, the form test/fixtures/config/toml.json expects and lib/toml.lua's
  /// canonical writes, so both readers are compared on types as well as values. An empty array
  /// and an empty table both read {}, since the Lua cannot tell them apart.
  public static func canonical(_ table: TOMLTable) -> String {
    var lines: [String] = []
    walk("", .table(table), &lines)
    return lines.joined(separator: "\n")
  }

  private static func walk(_ path: String, _ value: TOMLValue, _ lines: inout [String]) {
    switch value {
    case .table(let t):
      if t.isEmpty { lines.append(path + " = {}"); return }
      let keys = t.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
      for k in keys {
        let bare = k.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression) != nil
        walk(path + (bare ? "." + k : "[" + quote(k) + "]"), t[k]!, &lines)
      }
    case .array(let a):
      if a.isEmpty { lines.append(path + " = {}"); return }
      for (i, v) in a.enumerated() { walk(path + "[\(i + 1)]", v, &lines) }
    case .string(let s): lines.append(path + " = " + quote(s))
    case .integer(let n): lines.append(path + " = \(n)")
    case .bool(let b): lines.append(path + " = \(b)")
    case .decimal(let d):
      var s = ""
      for p in [15, 16, 17] {
        s = String(format: "%.\(p)g", d)
        if Double(s) == d { break }
      }
      if !s.contains(where: { ".eEn".contains($0) }) { s += ".0" }
      lines.append(path + " = " + s)
    }
  }

  private static func quote(_ s: String) -> String {
    var out = "\""
    for u in s.unicodeScalars {
      switch u {
      case "\"": out += "\\\""
      case "\\": out += "\\\\"
      case "\n": out += "\\n"
      case "\t": out += "\\t"
      default:
        if u.value < 32 || u.value == 127 { out += String(format: "\\u%04x", u.value) } else { out.unicodeScalars.append(u) }
      }
    }
    return out + "\""
  }
}

// The table being built, a reference so a header can reach into it, turned into values at the end.
private final class Node {
  enum Kind { case table, array }
  let kind: Kind
  var keys: [String] = []
  var entries: [String: Entry] = [:]
  var items: [Entry] = []
  var defined = false      // a header declared it, so a second header for it is refused
  var sealed = false       // an inline table or an array written as a value, which no header extends
  var ofTables = false     // an array a [[header]] made, the only array a header may add to
  init(_ kind: Kind) { self.kind = kind }

  func set(_ key: String, _ e: Entry) {
    if entries[key] == nil { keys.append(key) }
    entries[key] = e
  }

  var value: TOMLValue {
    switch kind {
    case .table:
      var t = TOMLTable()
      for k in keys { t.set(k, entries[k]!.value) }
      return .table(t)
    case .array:
      return .array(items.map(\.value))
    }
  }
}

private enum Entry {
  case leaf(TOMLValue)
  case node(Node)
  var value: TOMLValue {
    switch self {
    case .leaf(let v): return v
    case .node(let n): return n.value
    }
  }
}

private struct Parser {
  let bytes: [UInt8]
  let label: String
  var pos = 0

  init(bytes: [UInt8], label: String) {
    self.bytes = bytes
    self.label = label
  }

  // Bytes by name, so the parser reads as the Lua does.
  static let space = UInt8(ascii: " "), tab = UInt8(ascii: "\t"), lf = UInt8(ascii: "\n"), cr = UInt8(ascii: "\r")
  static let hash = UInt8(ascii: "#"), quote = UInt8(ascii: "\""), apostrophe = UInt8(ascii: "'")
  static let backslash = UInt8(ascii: "\\"), equals = UInt8(ascii: "="), dot = UInt8(ascii: ".")
  static let comma = UInt8(ascii: ","), open = UInt8(ascii: "["), close = UInt8(ascii: "]")
  static let brace = UInt8(ascii: "{"), braceClose = UInt8(ascii: "}")

  var atEnd: Bool { pos >= bytes.count }
  func at(_ i: Int) -> UInt8? { i < bytes.count ? bytes[i] : nil }
  var c: UInt8? { at(pos) }

  func fail(_ why: String, at: Int? = nil) -> TOMLError {
    let upto = min(at ?? pos, bytes.count)
    var line = 1
    for b in bytes[0..<upto] where b == Parser.lf { line += 1 }
    return TOMLError(label: label, line: line, why: why)
  }

  func starts(_ s: String, at i: Int? = nil) -> Bool {
    let from = i ?? pos
    let want = Array(s.utf8)
    guard from + want.count <= bytes.count else { return false }
    return Array(bytes[from..<from + want.count]) == want
  }

  func isLineEnd(_ i: Int) -> Bool {
    at(i) == Parser.lf || (at(i) == Parser.cr && at(i + 1) == Parser.lf)
  }

  mutating func skipSpace() {
    while let b = c, b == Parser.space || b == Parser.tab { pos += 1 }
  }

  mutating func skipComment() throws {
    guard c == Parser.hash else { return }
    while let b = c {
      if b == Parser.lf || (b == Parser.cr && at(pos + 1) == Parser.lf) { return }
      if b < 32 && b != Parser.tab { throw fail("a control character in a comment") }
      pos += 1
    }
  }

  mutating func skipBlank() throws {
    while !atEnd {
      skipSpace()
      try skipComment()
      if c == Parser.lf { pos += 1 } else if c == Parser.cr && at(pos + 1) == Parser.lf { pos += 2 } else { return }
    }
  }

  mutating func endOfLine(_ what: String) throws {
    skipSpace()
    try skipComment()
    if atEnd { return }
    if c == Parser.lf { pos += 1; return }
    if c == Parser.cr && at(pos + 1) == Parser.lf { pos += 2; return }
    throw fail("something after \(what) on the same line")
  }

  static func isHex(_ b: UInt8) -> Bool {
    (b >= 48 && b <= 57) || (b >= 65 && b <= 70) || (b >= 97 && b <= 102)
  }

  mutating func basicString() throws -> String {
    let start = pos
    if starts("\"\"\"") { throw fail("a multi line string, which the subset leaves out") }
    pos += 1
    var out: [UInt8] = []
    while true {
      guard let b = c else { throw fail("a string that never ends", at: start) }
      if b == Parser.quote { pos += 1; break }
      if b == Parser.lf || b == Parser.cr { throw fail("a string that never ends on its line", at: start) }
      if b == Parser.backslash {
        let e = at(pos + 1) ?? 0
        let simple: [UInt8: UInt8] = [UInt8(ascii: "b"): 8, UInt8(ascii: "t"): 9, UInt8(ascii: "n"): 10,
          UInt8(ascii: "f"): 12, UInt8(ascii: "r"): 13, Parser.quote: Parser.quote, Parser.backslash: Parser.backslash]
        if let s = simple[e] {
          out.append(s)
          pos += 2
        } else if e == UInt8(ascii: "u") || e == UInt8(ascii: "U") {
          let width = e == UInt8(ascii: "u") ? 4 : 8
          let from = pos + 2
          let hex = from + width <= bytes.count ? Array(bytes[from..<from + width]) : []
          let name = String(UnicodeScalar(e))
          guard hex.count == width, hex.allSatisfy(Parser.isHex),
            let code = UInt32(String(decoding: hex, as: UTF8.self), radix: 16) else {
            throw fail("an escape \\\(name) without \(width) hex digits")
          }
          guard let scalar = UnicodeScalar(code) else { throw fail("an escape that is no character", at: pos) }
          out.append(contentsOf: Array(String(scalar).utf8))
          pos = from + width
        } else {
          throw fail("the escape \\\(String(UnicodeScalar(e))), which TOML does not have")
        }
      } else {
        if (b < 32 && b != Parser.tab) || b == 127 { throw fail("a control character in a string") }
        out.append(b)
        pos += 1
      }
    }
    return String(decoding: out, as: UTF8.self)
  }

  mutating func literalString() throws -> String {
    let start = pos
    if starts("'''") { throw fail("a multi line string, which the subset leaves out") }
    pos += 1
    let from = pos
    while true {
      guard let b = c else { throw fail("a string that never ends", at: start) }
      if b == Parser.apostrophe { break }
      if b == Parser.lf || b == Parser.cr { throw fail("a string that never ends on its line", at: start) }
      if (b < 32 && b != Parser.tab) || b == 127 { throw fail("a control character in a string") }
      pos += 1
    }
    let s = String(decoding: bytes[from..<pos], as: UTF8.self)
    pos += 1
    return s
  }

  static func isBare(_ b: UInt8) -> Bool {
    (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b == UInt8(ascii: "_") || b == UInt8(ascii: "-")
  }

  mutating func key() throws -> String {
    if c == Parser.quote { return try basicString() }
    if c == Parser.apostrophe { return try literalString() }
    let from = pos
    while let b = c, Parser.isBare(b) { pos += 1 }
    if pos == from { throw fail("a key was expected here") }
    return String(decoding: bytes[from..<pos], as: UTF8.self)
  }

  var delimited: Bool {
    guard let b = c else { return true }
    return [Parser.space, Parser.tab, Parser.comma, Parser.close, Parser.braceClose, Parser.hash, Parser.lf, Parser.cr].contains(b)
  }

  static func isDigit(_ b: UInt8?) -> Bool { b.map { $0 >= 48 && $0 <= 57 } ?? false }

  mutating func number() throws -> TOMLValue {
    let start = pos
    var i = pos
    if at(i) == UInt8(ascii: "+") || at(i) == UInt8(ascii: "-") { i += 1 }
    let digitsFrom = i
    while Parser.isDigit(at(i)) { i += 1 }
    if i == digitsFrom { throw fail("a value was expected here") }
    var decimal = false
    if at(i) == Parser.dot && Parser.isDigit(at(i + 1)) {
      decimal = true
      i += 1
      while Parser.isDigit(at(i)) { i += 1 }
    }
    pos = i
    if !delimited {
      let b = c!
      if b == UInt8(ascii: "_") { throw fail("a number with an underscore, which the subset leaves out", at: start) }
      if b == UInt8(ascii: "e") || b == UInt8(ascii: "E") { throw fail("a number with an exponent, which the subset leaves out", at: start) }
      if b == UInt8(ascii: "-") || b == UInt8(ascii: ":") { throw fail("a date or a time, which the subset leaves out", at: start) }
      throw fail("a number followed by something that is not a separator", at: start)
    }
    if at(digitsFrom) == 48 && Parser.isDigit(at(digitsFrom + 1)) { throw fail("a number with a leading zero", at: start) }
    let s = String(decoding: bytes[start..<pos], as: UTF8.self)
    if decimal {
      guard let d = Double(s) else { throw fail("a value was expected here", at: start) }
      return .decimal(d)
    }
    guard let n = Int(s) else { throw fail("a whole number too large to hold", at: start) }
    return .integer(n)
  }

  mutating func inlineTable() throws -> Entry {
    pos += 1
    let t = Node(.table)
    t.sealed = true
    skipSpace()
    if c == Parser.braceClose { pos += 1; return .node(t) }
    while true {
      skipSpace()
      let at = pos
      if atEnd || c == Parser.lf || c == Parser.cr { throw fail("an inline table that does not end on its line") }
      let k = try key()
      skipSpace()
      if c == Parser.dot { throw fail("a dotted key, which the subset leaves out") }
      if c != Parser.equals { throw fail("an equals sign was expected after the key \(k)") }
      pos += 1
      skipSpace()
      if t.entries[k] != nil { throw fail("the key \(k) is set twice", at: at) }
      t.set(k, try value())
      skipSpace()
      if c == Parser.comma {
        pos += 1
        skipSpace()
        if c == Parser.braceClose { throw fail("a comma before the end of an inline table") }
      } else if c == Parser.braceClose {
        pos += 1
        break
      } else if atEnd || c == Parser.lf || c == Parser.cr {
        throw fail("an inline table that does not end on its line")
      } else {
        throw fail("a comma or the end of the inline table was expected")
      }
    }
    return .node(t)
  }

  mutating func array() throws -> Entry {
    pos += 1
    let a = Node(.array)
    a.sealed = true
    while true {
      try skipBlank()
      if atEnd { throw fail("an array that never ends") }
      if c == Parser.close { pos += 1; break }
      a.items.append(try value())
      try skipBlank()
      if c == Parser.comma {
        pos += 1
      } else if c == Parser.close {
        pos += 1
        break
      } else if atEnd {
        throw fail("an array that never ends")
      } else {
        throw fail("a comma or the end of the array was expected")
      }
    }
    return .node(a)
  }

  mutating func value() throws -> Entry {
    if c == Parser.quote { return .leaf(.string(try basicString())) }
    if c == Parser.apostrophe { return .leaf(.string(try literalString())) }
    if c == Parser.open { return try array() }
    if c == Parser.brace { return try inlineTable() }
    if starts("true") {
      pos += 4
      if !delimited { throw fail("a value was expected here", at: pos - 4) }
      return .leaf(.bool(true))
    }
    if starts("false") {
      pos += 5
      if !delimited { throw fail("a value was expected here", at: pos - 5) }
      return .leaf(.bool(false))
    }
    let signed = c == UInt8(ascii: "+") || c == UInt8(ascii: "-")
    let word = signed ? pos + 1 : pos
    if starts("inf", at: word) || starts("nan", at: word) { throw fail("inf or nan, which the subset leaves out") }
    if atEnd || c == Parser.lf || c == Parser.cr || c == Parser.hash { throw fail("a value was expected after the equals sign") }
    return .leaf(try number())
  }

  mutating func headerPath() throws -> [String] {
    var path: [String] = []
    while true {
      skipSpace()
      path.append(try key())
      skipSpace()
      if c == Parser.dot { pos += 1 } else { return path }
    }
  }

  // The table that holds the last part of a header, each missing part made on the way.
  func walk(_ root: Node, _ path: [String], at: Int) throws -> Node {
    var t = root
    for k in path.dropLast() {
      switch t.entries[k] {
      case nil:
        let n = Node(.table)
        t.set(k, .node(n))
        t = n
      case .leaf?:
        throw fail("the header names \(k), which is already a value", at: at)
      case .node(let n)?:
        if n.sealed { throw fail("the header names \(k), which is already a value", at: at) }
        if n.kind == .array {
          guard case .node(let last)? = n.items.last else { throw fail("the header names \(k), which is already a value", at: at) }
          t = last
        } else {
          t = n
        }
      }
    }
    return t
  }

  mutating func document() throws -> TOMLTable {
    let root = Node(.table)
    var current = root
    while true {
      try skipBlank()
      if atEnd { break }
      let at = pos
      if starts("[[") {
        pos += 2
        let path = try headerPath()
        if !starts("]]") { throw fail("a header that does not end in ]]") }
        pos += 2
        let parent = try walk(root, path, at: at)
        let k = path.last!
        let list: Node
        switch parent.entries[k] {
        case nil:
          list = Node(.array)
          list.ofTables = true
          parent.set(k, .node(list))
        case .node(let n)? where n.ofTables:
          list = n
        default:
          throw fail("the header [[\(path.joined(separator: "."))]] names something that is not an array of tables", at: at)
        }
        let t = Node(.table)
        list.items.append(.node(t))
        current = t
        try endOfLine("a header")
      } else if c == Parser.open {
        pos += 1
        let path = try headerPath()
        if c != Parser.close { throw fail("a header that does not end in ]") }
        pos += 1
        let parent = try walk(root, path, at: at)
        let k = path.last!
        let t: Node
        switch parent.entries[k] {
        case nil:
          t = Node(.table)
          parent.set(k, .node(t))
        case .node(let n)? where n.kind == .table && !n.sealed && !n.defined:
          t = n
        default:
          throw fail("the table [\(path.joined(separator: "."))] is declared twice", at: at)
        }
        t.defined = true
        current = t
        try endOfLine("a header")
      } else {
        let k = try key()
        skipSpace()
        if c == Parser.dot { throw fail("a dotted key, which the subset leaves out") }
        if c != Parser.equals { throw fail("an equals sign was expected after the key \(k)") }
        pos += 1
        skipSpace()
        if current.entries[k] != nil { throw fail("the key \(k) is set twice", at: at) }
        current.set(k, try value())
        try endOfLine("a value")
      }
    }
    guard case .table(let t) = root.value else { return TOMLTable() }
    return t
  }
}
