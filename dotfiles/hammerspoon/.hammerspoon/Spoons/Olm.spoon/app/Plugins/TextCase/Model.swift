// The Text Case list's pure half in Swift, the port of plugins/textcase/transforms.lua and
// plugins/textcase/model.lua, step 6.9a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TEXT-CASE.md.
// olm-fixtures holds every function here to test/fixtures/textcase/model.json, recorded from the Lua
// by test/textcase-record.lua.
//
// Every case works on the text's bytes with the character classes Lua's patterns use in the C locale,
// so only ASCII letters are recased and an accented letter separates words in the reshaping cases, as
// Hammerspoon's list does. Only ASCII bytes are changed or inserted, so the result is as valid UTF-8 as
// the selection was.

import Foundation

/// One case of the catalog, transforms.lua's entry.
public struct TCTransform: Sendable {
  public let id: String
  public let name: String
  public let apply: @Sendable (String) -> String
}

/// A row as model.lua answers it, the inert one where nothing is selected.
public struct TCRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var icon: String
  /// The case's id, nil for the inert row.
  public var id: String?
  /// The selection in this case, nil for the inert row and for a sample row.
  public var text: String?
  public var enabled = true
  public var pinned = false
}

public enum TCModel {
  public static let previewMax = 80
  public static let sample = "the quick brown fox"
  public static let detail = "recase the selection in place"
  public static let detailNoSelection = "no text selected, select some first"
  public static let noSelectionTitle = "No text selected"
  public static let noSelectionSubtitle = "Select some text, then open Text Case"

  /// The catalog in transforms.lua's order.
  public static let transforms: [TCTransform] = [
    TCTransform(id: "upper", name: "UPPER CASE") { TCBytes.map($0) { TCBytes.upper($0) } },
    TCTransform(id: "lower", name: "lower case") { TCBytes.map($0) { TCBytes.lower($0) } },
    TCTransform(id: "title", name: "Title Case") { TCBytes.title($0) },
    TCTransform(id: "sentence", name: "Sentence case") { TCBytes.sentence($0) },
    TCTransform(id: "capitalize", name: "Capitalize") { TCBytes.capitalize($0) },
    TCTransform(id: "toggle", name: "tOGGLE cASE") { TCBytes.map($0) { TCBytes.toggle($0) } },
    TCTransform(id: "camel", name: "camelCase") { TCBytes.camel($0) },
    TCTransform(id: "pascal", name: "PascalCase") { TCBytes.pascal($0) },
    TCTransform(id: "snake", name: "snake_case") { TCBytes.joined($0, "_") },
    TCTransform(id: "constant", name: "CONSTANT_CASE") { TCBytes.map(TCBytes.joined($0, "_")) { TCBytes.upper($0) } },
    TCTransform(id: "kebab", name: "kebab-case") { TCBytes.joined($0, "-") },
    TCTransform(id: "dot", name: "dot.case") { TCBytes.joined($0, ".") },
  ]

  /// Whitespace folded to single spaces and trimmed, "(empty)" for nothing, and anything longer than
  /// previewMax bytes cut to previewMax - 1 bytes and an ellipsis, the cut moved back to the start of a
  /// character.
  public static func preview(_ s: String) -> String {
    var b = TCBytes.folded(Array(s.utf8))
    if b.isEmpty { return "(empty)" }
    if b.count > previewMax {
      var cut = previewMax - 1
      while cut > 0, b[cut] >= 0x80, b[cut] < 0xC0 { cut -= 1 }
      b = Array(b[0..<cut]) + Array("…".utf8)
    }
    return String(decoding: b, as: UTF8.self)
  }

  /// A row a case over the selection, its result carried for the paste, or one inert row when the
  /// selection is empty or only whitespace.
  /// Whether nothing but whitespace is there, Lua's ^%s*$, the C locale's spaces.
  public static func isBlank(_ text: String) -> Bool { text.utf8.allSatisfy(TCBytes.isSpace) }

  public static func rows(_ text: String?, _ transforms: [TCTransform] = transforms) -> [TCRow] {
    guard let text, !isBlank(text) else {
      return [TCRow(title: noSelectionTitle, subtitle: noSelectionSubtitle, icon: "none", enabled: false, pinned: true)]
    }
    return transforms.map { t in
      let result = t.apply(text)
      return TCRow(title: t.name, subtitle: preview(result), icon: t.id, id: t.id, text: result)
    }
  }

  /// A row a case over the sample phrase, carrying no result, where the selection cannot be read yet.
  public static func sampleRows(_ transforms: [TCTransform] = transforms) -> [TCRow] {
    transforms.map { TCRow(title: $0.name, subtitle: preview($0.apply(sample)), icon: $0.id, id: $0.id) }
  }
}

/// Lua's string functions and pattern classes in the C locale, over bytes.
enum TCBytes {
  static func isLower(_ c: UInt8) -> Bool { c >= 0x61 && c <= 0x7A }
  static func isUpper(_ c: UInt8) -> Bool { c >= 0x41 && c <= 0x5A }
  static func isAlpha(_ c: UInt8) -> Bool { isLower(c) || isUpper(c) }
  static func isAlnum(_ c: UInt8) -> Bool { isAlpha(c) || (c >= 0x30 && c <= 0x39) }
  /// %s, the space and \t \n \v \f \r.
  static func isSpace(_ c: UInt8) -> Bool { c == 0x20 || (c >= 0x09 && c <= 0x0D) }
  static func upper(_ c: UInt8) -> UInt8 { isLower(c) ? c - 0x20 : c }
  static func lower(_ c: UInt8) -> UInt8 { isUpper(c) ? c + 0x20 : c }
  static func toggle(_ c: UInt8) -> UInt8 { isLower(c) ? c - 0x20 : lower(c) }

  static func map(_ s: String, _ f: (UInt8) -> UInt8) -> String {
    String(decoding: s.utf8.map(f), as: UTF8.self)
  }

  /// gsub("(%l)(%u)", "%1 %2"), then gsub("(%u+)(%u%l)", "%1 %2").
  static func humps(_ s: [UInt8]) -> [UInt8] {
    var a: [UInt8] = []
    a.reserveCapacity(s.count + 8)
    var i = 0
    while i < s.count {
      if i + 1 < s.count, isLower(s[i]), isUpper(s[i + 1]) {
        a += [s[i], 0x20, s[i + 1]]
        i += 2
      } else { a.append(s[i]); i += 1 }
    }
    var b: [UInt8] = []
    b.reserveCapacity(a.count + 8)
    i = 0
    while i < a.count {
      var n = 0
      while i + n < a.count, isUpper(a[i + n]) { n += 1 }
      if n >= 2, i + n < a.count, isLower(a[i + n]) {
        b += a[i..<(i + n - 1)]
        b += [0x20, a[i + n - 1], a[i + n]]
        i += n + 1
      } else { b.append(a[i]); i += 1 }
    }
    return b
  }

  /// gsub("%s+", " ") and one space trimmed from each end, the preview's and humanize's last steps.
  static func folded(_ s: [UInt8]) -> [UInt8] {
    var out: [UInt8] = []
    out.reserveCapacity(s.count)
    for c in s {
      if isSpace(c) { if out.last != 0x20 { out.append(0x20) } } else { out.append(c) }
    }
    return trimmed(out)
  }

  static func trimmed(_ s: [UInt8]) -> [UInt8] {
    var lo = 0, hi = s.count
    if lo < hi, s[lo] == 0x20 { lo += 1 }
    if lo < hi, s[hi - 1] == 0x20 { hi -= 1 }
    return Array(s[lo..<hi])
  }

  /// humanize: humps, a run of _ and - a space, whitespace folded, one space trimmed from each end.
  static func humanize(_ s: String) -> [UInt8] {
    let h = humps(Array(s.utf8))
    var d: [UInt8] = []
    d.reserveCapacity(h.count)
    var inRun = false
    for c in h {
      if c == 0x5F || c == 0x2D {
        if !inRun { d.append(0x20) }
        inRun = true
      } else { d.append(c); inRun = false }
    }
    var f: [UInt8] = []
    f.reserveCapacity(d.count)
    var inSpace = false
    for c in d {
      if isSpace(c) {
        if !inSpace { f.append(0x20) }
        inSpace = true
      } else { f.append(c); inSpace = false }
    }
    return trimmed(f)
  }

  /// words: humps, then every run of %w lowered.
  static func words(_ s: String) -> [[UInt8]] {
    var out: [[UInt8]] = []
    var w: [UInt8] = []
    for c in humps(Array(s.utf8)) {
      if isAlnum(c) { w.append(lower(c)) } else if !w.isEmpty { out.append(w); w = [] }
    }
    if !w.isEmpty { out.append(w) }
    return out
  }

  static func cap(_ w: [UInt8]) -> [UInt8] {
    guard let first = w.first else { return w }
    return [upper(first)] + w.dropFirst()
  }

  static func string(_ b: [UInt8]) -> String { String(decoding: b, as: UTF8.self) }

  static func title(_ s: String) -> String {
    var b = humanize(s)
    var i = 0
    while i < b.count {
      if isAlpha(b[i]) {
        b[i] = upper(b[i])
        i += 1
        while i < b.count, isAlpha(b[i]) { b[i] = lower(b[i]); i += 1 }
      } else { i += 1 }
    }
    return string(b)
  }

  static func firstLetterUp(_ b: inout [UInt8]) {
    if let i = b.firstIndex(where: isAlpha) { b[i] = upper(b[i]) }
  }

  static func sentence(_ s: String) -> String {
    var b = humanize(s).map(lower)
    firstLetterUp(&b)
    return string(b)
  }

  static func capitalize(_ s: String) -> String {
    var b = humanize(s)
    firstLetterUp(&b)
    return string(b)
  }

  static func camel(_ s: String) -> String {
    let ws = words(s)
    guard let first = ws.first else { return "" }
    return string(first + ws.dropFirst().flatMap(cap))
  }

  static func pascal(_ s: String) -> String { string(words(s).flatMap(cap)) }

  static func joined(_ s: String, _ sep: Character) -> String {
    string(Array(words(s).joined(separator: Array(String(sep).utf8))))
  }
}
