// Clipboard History's pure half in Swift, the port of plugins/clipboard/model.lua, step 6.5a of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CLIPBOARD.md. olm-fixtures holds every function here to
// test/fixtures/clipboard/model.json, recorded from the Lua by test/clipboard-record.lua, so the
// labels, the keys, every change to the history list, the kind words, the rows, Manage History and
// the colour literals answer exactly as Hammerspoon's list does.
//
// The Lua reads text as bytes and its character classes are ASCII, so this file does the same:
// whitespace is space, tab, newline, vertical tab, form feed and return, a letter is A to Z, and
// upper and lower case touch ASCII alone. The clock and the date format are always arguments.

import Foundation

/// One file of a file entry, as history.json keeps it. Fields this port does not know are kept.
public struct CBFile {
  public var path: String
  public var size: Int?
  public var isDir: Bool?
  /// The frozen copy's path, nil where the file is only linked.
  public var stored: String?
  public var prev: String?
  public var extra: [String: Any] = [:]

  public init(path: String, size: Int? = nil, isDir: Bool? = nil, stored: String? = nil, prev: String? = nil) {
    self.path = path
    self.size = size
    self.isDir = isDir
    self.stored = stored
    self.prev = prev
  }

  static let known: Set<String> = ["path", "size", "isDir", "stored", "prev"]

  public init(json d: [String: Any]) {
    path = d["path"] as? String ?? ""
    size = CBEntry.int(d["size"])
    isDir = d["isDir"] as? Bool
    stored = d["stored"] as? String
    prev = d["prev"] as? String
    extra = d.filter { !Self.known.contains($0.key) }
  }

  public var json: [String: Any] {
    var d = extra
    d["path"] = path
    d["size"] = size
    d["isDir"] = isDir
    d["stored"] = stored
    d["prev"] = prev
    return d
  }
}

/// One history entry, the shape history.json keeps and the Lua store writes, with every field it
/// does not know carried in `extra` so a write from either side loses nothing.
public struct CBEntry {
  public var kind: String
  public var text: String?
  public var ts: Int?
  public var title: String?
  public var preview: String?
  public var size: Int?
  public var chars: Int?
  public var sourceApp: String?
  public var w: Int?
  public var h: Int?
  public var full: String?
  public var thumb: String?
  public var prev: String?
  public var files: [CBFile]?
  /// The copied paths of a raw file entry, before the media layer turns them into `files`.
  public var paths: [String]?
  /// The dedupe identity, recomputed on every read.
  public var key: String?
  public var extra: [String: Any] = [:]

  public init(kind: String) { self.kind = kind }

  static let known: Set<String> = ["kind", "text", "ts", "title", "preview", "size", "chars", "sourceApp", "w", "h",
    "full", "thumb", "prev", "files", "_paths", "_key"]

  static func int(_ v: Any?) -> Int? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.intValue
  }

  public init(json d: [String: Any]) {
    kind = d["kind"] as? String ?? ""
    text = d["text"] as? String
    ts = Self.int(d["ts"])
    title = d["title"] as? String
    preview = d["preview"] as? String
    size = Self.int(d["size"])
    chars = Self.int(d["chars"])
    sourceApp = d["sourceApp"] as? String
    w = Self.int(d["w"])
    h = Self.int(d["h"])
    full = d["full"] as? String
    thumb = d["thumb"] as? String
    prev = d["prev"] as? String
    files = (d["files"] as? [Any])?.compactMap { ($0 as? [String: Any]).map(CBFile.init(json:)) }
    paths = (d["_paths"] as? [Any])?.compactMap { $0 as? String }
    key = d["_key"] as? String
    extra = d.filter { !Self.known.contains($0.key) }
  }

  public var json: [String: Any] {
    var d = extra
    d["kind"] = kind
    d["text"] = text
    d["ts"] = ts
    d["title"] = title
    d["preview"] = preview
    d["size"] = size
    d["chars"] = chars
    d["sourceApp"] = sourceApp
    d["w"] = w
    d["h"] = h
    d["full"] = full
    d["thumb"] = thumb
    d["prev"] = prev
    d["files"] = files?.map(\.json)
    d["_paths"] = paths
    d["_key"] = key
    return d
  }
}

/// A history row's words, its icon and its bonus. `picture` names a picture of the entry's own,
/// thumb, file or chip, where `icon` is nil.
public struct CBRow: Equatable {
  public var title: String?
  public var subtitle: String
  public var filterText: String?
  public var names: [String]
  public var bonus: Double
  public var icon: String?
  public var picture: String?
  public var badge: String?
}

/// What a Manage History row deletes: a span of time, recent or older, a count, newest or trim,
/// all of it, or nothing, a hint.
public struct CBPruneItem: Equatable {
  public var side: String
  public var secs: Int?
  public var count: Int?
  public var span: String?
  public init(side: String, secs: Int? = nil, count: Int? = nil, span: String? = nil) {
    self.side = side
    self.secs = secs
    self.count = count
    self.span = span
  }
}

public struct CBPruneRow: Equatable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var enabled: Bool
  public var item: CBPruneItem
}

public struct CBFacts: Equatable {
  public var kind: String?
  public var details: [String]
  public var time: String?
  public var marks: [String]
  public init(kind: String?, details: [String] = [], time: String? = nil, marks: [String] = []) {
    self.kind = kind
    self.details = details
    self.time = time
    self.marks = marks
  }
}

public struct CBColor: Equatable {
  public var r: Double, g: Double, b: Double, a: Double
}

public enum CBSpan: Equatable {
  case secs(Int)
  case count(Int)
}

public enum CBModel {
  public static let kindLabel = ["text": "Text", "url": "URL", "file": "File", "image": "Image"]
  public static let kindPrefix = ["img": "image", "image": "image", "url": "url", "link": "url", "file": "file",
    "files": "file", "txt": "text", "text": "text"]
  public static let placeholderHistory = "Search clipboard"
  public static let placeholderPrune = "Duration or count, 4d12h or 100"

  // MARK: Bytes, as the Lua reads them

  static func isSpace(_ b: UInt8) -> Bool { b == 0x20 || (b >= 0x09 && b <= 0x0D) }
  static func isDigit(_ b: UInt8) -> Bool { b >= 0x30 && b <= 0x39 }
  static func isLetter(_ b: UInt8) -> Bool { (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) }
  static func isAlnum(_ b: UInt8) -> Bool { isDigit(b) || isLetter(b) }
  static func isHex(_ b: UInt8) -> Bool { isDigit(b) || (b >= 0x41 && b <= 0x46) || (b >= 0x61 && b <= 0x66) }
  static func lower(_ b: UInt8) -> UInt8 { (b >= 0x41 && b <= 0x5A) ? b + 32 : b }
  static func upper(_ b: UInt8) -> UInt8 { (b >= 0x61 && b <= 0x7A) ? b - 32 : b }
  static func str(_ bytes: some Sequence<UInt8>) -> String { String(decoding: Array(bytes), as: UTF8.self) }
  static func asciiLower(_ s: String) -> String { str(s.utf8.map(lower)) }
  static func asciiUpper(_ s: String) -> String { str(s.utf8.map(upper)) }
  static func trimmed(_ b: [UInt8]) -> ArraySlice<UInt8> {
    var lo = 0, hi = b.count
    while lo < hi && isSpace(b[lo]) { lo += 1 }
    while hi > lo && isSpace(b[hi - 1]) { hi -= 1 }
    return b[lo..<hi]
  }

  /// The longest prefix of at most n bytes that ends on a whole UTF-8 character.
  static func utf8Cut(_ s: [UInt8], _ n: Int) -> Int {
    if n >= s.count { return s.count }
    if n <= 0 { return 0 }
    var i = n
    while i > 0 {
      let b = s[i - 1]
      if b < 0x80 { return i }
      if b >= 0xC0 {
        let len = b >= 0xF0 ? 4 : (b >= 0xE0 ? 3 : 2)
        return i + len - 1 <= n ? i + len - 1 : i - 1
      }
      i -= 1
    }
    return 0
  }

  // MARK: Text helpers

  /// Every run of whitespace one space, trimmed, cut to n bytes with an ellipsis on a character
  /// boundary.
  public static func oneLine(_ s: String, _ n: Int) -> String {
    var out: [UInt8] = []
    var inSpace = false
    for b in s.utf8 {
      if isSpace(b) {
        if !inSpace { out.append(0x20) }
        inSpace = true
      } else {
        out.append(b)
        inSpace = false
      }
    }
    let t = Array(trimmed(out))
    if t.count > n { return str(t[0..<utf8Cut(t, n - 1)]) + "…" }
    return str(t)
  }

  public static func basename(_ path: String) -> String {
    var b = Array(path.utf8)
    if b.last == 0x2F { b.removeLast() }
    guard let last = b.last, last != 0x2F else { return path }
    let start = (b.lastIndex(of: 0x2F) ?? -1) + 1
    return str(b[start...])
  }

  public static func fileExt(_ path: String) -> String {
    let b = Array(path.utf8)
    var i = b.count
    while i > 0 && isAlnum(b[i - 1]) { i -= 1 }
    guard i < b.count, i > 0, b[i - 1] == 0x2E else { return "" }
    return str(b[i...].map(lower))
  }

  static func floorDiv(_ a: Int, _ b: Int) -> Int { Int((Double(a) / Double(b)).rounded(.down)) }

  public static func relTime(_ ts: Int?, now: Int) -> String {
    let d = now - (ts ?? 0)
    if d < 60 { return "\(d)s ago" }
    if d < 3600 { return "\(floorDiv(d, 60))m ago" }
    if d < 86400 { return "\(floorDiv(d, 3600))h ago" }
    return "\(floorDiv(d, 86400))d ago"
  }

  public static func relTimeChanges(_ ts: Int?, now: Int) -> Int {
    let ts = ts ?? 0
    let d = now - ts
    if d < 60 { return ts + d + 1 }
    if d < 3600 { return ts + (floorDiv(d, 60) + 1) * 60 }
    if d < 86400 { return ts + (floorDiv(d, 3600) + 1) * 3600 }
    return ts + (floorDiv(d, 86400) + 1) * 86400
  }

  public static func humanSize(_ n: Int?) -> String {
    guard let n else { return "?" }
    if n < 1024 { return "\(n) B" }
    if n < 1024 * 1024 { return String(format: "%.1f KB", Double(n) / 1024) }
    return String(format: "%.1f MB", Double(n) / (1024 * 1024))
  }

  // MARK: Entries, as the readers make them

  /// The trimmed string when the whole of it is one http or https address, else nil.
  public static func urlLike(_ s: String) -> String? {
    let t = trimmed(Array(s.utf8))
    guard !t.isEmpty, !t.contains(where: isSpace) else { return nil }
    let u = str(t)
    for scheme in ["http://", "https://"] where u.utf8.count > scheme.utf8.count && u.hasPrefix(scheme) { return u }
    return nil
  }

  public static func urlEntry(_ u: String?, now: Int?) -> CBEntry? {
    guard let u, !u.isEmpty else { return nil }
    var e = CBEntry(kind: "url")
    e.text = u
    e.ts = now
    e.title = oneLine(u, 100)
    e.preview = "URL"
    e.size = u.utf8.count
    return e
  }

  public static func textEntry(_ s: String, now: Int?) -> CBEntry {
    let chars = s.unicodeScalars.count
    var e = CBEntry(kind: "text")
    e.text = s
    e.ts = now
    e.title = oneLine(s, 100)
    e.preview = "\(chars) chars"
    e.size = s.utf8.count
    e.chars = chars
    return e
  }

  /// What the text reader records: a url entry for a bare address, a text entry otherwise, and nil
  /// for nothing or only whitespace.
  public static func readText(_ s: String?, now: Int) -> CBEntry? {
    guard let s, s.utf8.contains(where: { !isSpace($0) }) else { return nil }
    if let u = urlLike(s) { return urlEntry(u, now: now) }
    return textEntry(s, now: now)
  }

  public static func fileEntry(_ paths: [String], now: Int) -> CBEntry? {
    guard let first = paths.first else { return nil }
    var title = oneLine(basename(first), 80)
    if paths.count > 1 { title += "  +\(paths.count - 1)" }
    var e = CBEntry(kind: "file")
    e.paths = paths
    e.ts = now
    e.title = title
    e.preview = paths.count == 1 ? oneLine(first, 160) : "\(paths.count) files"
    return e
  }

  public static func imageEntry(w: Double, h: Double, name: String?, now: Int) -> CBEntry {
    let w = Int(w.rounded(.down)), h = Int(h.rounded(.down))
    var e = CBEntry(kind: "image")
    e.w = w
    e.h = h
    e.ts = now
    e.title = name.map { oneLine($0, 80) } ?? "Image \(w)x\(h)"
    e.preview = "image"
    return e
  }

  public static func appendText(_ old: String, _ piece: String, separator: String?) -> String {
    old + (separator ?? "\n") + piece
  }

  // MARK: The store's list, newest first

  static let keySeparator = "\u{1F}"

  /// The dedupe identity, nil for an image, which is never deduped.
  public static func key(_ e: CBEntry) -> String? {
    switch e.kind {
    case "text", "url": return e.kind + keySeparator + (e.text ?? "")
    case "file": return "file" + keySeparator + (e.paths ?? (e.files ?? []).map(\.path)).joined(separator: keySeparator)
    default: return nil
    }
  }

  /// Where an entry stands, matched by its key, or by its full image path.
  public static func indexOf(_ history: [CBEntry], _ entry: CBEntry) -> Int? {
    history.firstIndex { h in
      guard h.kind == entry.kind else { return false }
      if let a = h.key, let b = entry.key { return a == b }
      return h.kind == "image" && h.full == entry.full
    }
  }

  /// A duplicate moves the entry already there to the front with the new time and keeps its
  /// source, and a new one goes in at the front with its key. Answers the stored entry and whether
  /// it is new.
  @discardableResult
  public static func add(_ history: inout [CBEntry], _ entry: CBEntry) -> (CBEntry, Bool) {
    let k = key(entry)
    if let k, let i = history.firstIndex(where: { $0.key == k }) {
      var h = history.remove(at: i)
      h.ts = entry.ts
      history.insert(h, at: 0)
      return (h, false)
    }
    var e = entry
    e.key = k
    history.insert(e, at: 0)
    return (e, true)
  }

  @discardableResult
  public static func moveToFront(_ history: inout [CBEntry], _ entry: CBEntry, now: Int) -> Bool {
    guard let i = indexOf(history, entry) else { return false }
    var h = history.remove(at: i)
    h.ts = now
    history.insert(h, at: 0)
    return true
  }

  /// The entry with fresh's content in place, and the other entries now sharing its key, which
  /// leave the list, in the order they stood.
  public static func replaceText(_ history: inout [CBEntry], _ entry: CBEntry, _ fresh: CBEntry) -> (CBEntry?, [CBEntry]) {
    guard let i = indexOf(history, entry) else { return (nil, []) }
    var h = history[i]
    h.kind = fresh.kind
    h.text = fresh.text
    h.ts = fresh.ts
    h.title = fresh.title
    h.preview = fresh.preview
    h.size = fresh.size
    h.chars = fresh.chars
    h.key = key(h)
    history[i] = h
    var dropped: [CBEntry] = []
    var j = history.count - 1
    var at = i
    while j >= 0 {
      if j != at, let k = h.key, history[j].key == k {
        dropped.insert(history.remove(at: j), at: 0)
        if j < at { at -= 1 }
      }
      j -= 1
    }
    return (h, dropped)
  }

  /// The entries that left, oldest first. pred is asked with the entry and its place, 1 based,
  /// newest first.
  public static func removeWhere(_ history: inout [CBEntry], _ pred: (CBEntry, Int) -> Bool) -> [CBEntry] {
    var removed: [CBEntry] = []
    for i in stride(from: history.count - 1, through: 0, by: -1) where pred(history[i], i + 1) {
      removed.append(history.remove(at: i))
    }
    return removed
  }

  public static func reapCount(_ history: inout [CBEntry], max: Int) -> [CBEntry] {
    var removed: [CBEntry] = []
    while history.count > max { removed.append(history.removeLast()) }
    return removed
  }

  /// Every key recomputed, and every older copy of an entry above it dropped.
  public static func dedupe(_ history: inout [CBEntry]) -> [CBEntry] {
    var seen = Set<String>(), removed: [CBEntry] = []
    var i = 0
    while i < history.count {
      let k = key(history[i])
      history[i].key = k
      if let k, seen.contains(k) {
        removed.append(history.remove(at: i))
      } else {
        if let k { seen.insert(k) }
        i += 1
      }
    }
    return removed
  }

  // MARK: Rows

  /// The kind a leading word names and the rest, or nil and the whole query.
  public static func parseQuery(_ q: String) -> (kind: String?, rest: String) {
    let b = Array(q.utf8)
    var i = 0
    while i < b.count && isLetter(b[i]) { i += 1 }
    guard i > 0, i < b.count, b[i] == 0x3A || isSpace(b[i]) else { return (nil, q) }
    let word = asciiLower(str(b[0..<i]))
    guard let kind = kindPrefix[word] else { return (nil, q) }
    var j = i + 1
    while j < b.count && isSpace(b[j]) { j += 1 }
    return (kind, str(b[j...]))
  }

  public static func searchText(_ q: String, prune: Bool) -> String {
    prune ? "" : parseQuery(q).rest
  }

  public static func namesOf(_ e: CBEntry) -> [String] {
    if e.kind == "file" { return (e.files ?? []).map { basename($0.path) } }
    if let t = e.text, !t.isEmpty { return [t] }
    return []
  }

  /// "Deleted" when a linked file is gone, "Linked" when one is linked, nil when all are kept.
  public static func fileBadge(_ e: CBEntry, exists: (String) -> Bool) -> String? {
    var anyLink = false, anyMissing = false
    for f in e.files ?? [] where f.stored == nil {
      anyLink = true
      if !exists(f.path) { anyMissing = true }
    }
    if anyMissing { return "Deleted" }
    return anyLink ? "Linked" : nil
  }

  public static func subtitle(_ e: CBEntry, now: Int, pieces: Int?, badge: String?) -> String {
    var parts = [kindLabel[e.kind] ?? e.kind, relTime(e.ts, now: now)]
    if let pieces { parts.append("\(pieces) pieces") }
    if e.kind == "file" {
      let n = e.files?.count ?? 0
      if n > 1 { parts.append("\(n) files") }
      if let badge { parts.append(badge) }
    }
    return parts.joined(separator: "  ·  ")
  }

  public static func queuedIcon(_ pos: Int) -> String { pos <= 9 ? "queued\(pos)" : "queuedMore" }

  /// The icon a row wears, or nil and which picture of its own it shows.
  public static func rowIcon(_ e: CBEntry, pos: Int?) -> (icon: String?, picture: String?) {
    if let pos { return (queuedIcon(pos), nil) }
    switch e.kind {
    case "image": return (nil, e.thumb != nil ? "thumb" : nil)
    case "file": return (nil, (e.files ?? []).isEmpty ? nil : "file")
    case "url": return ("url", nil)
    default: return parseColor(e.text) != nil ? (nil, "chip") : ("text", nil)
    }
  }

  public static func row(_ e: CBEntry, at i: Int, count: Int, now: Int, pos: Int?, pieces: Int?, badge: String?) -> CBRow {
    let (icon, picture) = rowIcon(e, pos: pos)
    return CBRow(title: e.title, subtitle: subtitle(e, now: now, pieces: pieces, badge: badge), filterText: e.title,
      names: namesOf(e), bonus: Double(count - i + 1) / Double(count), icon: icon, picture: picture,
      badge: pos.map(String.init))
  }

  // MARK: Manage History

  static let unitSecs: [UInt8: Int] = [0x6D: 60, 0x68: 3600, 0x64: 86400, 0x77: 604800]
  static let unitOrder: [(String, Int)] = [("w", 604800), ("d", 86400), ("h", 3600), ("m", 60)]
  public static let presets: [(secs: Int, title: String)] = [
    (3600, "Last Hour"), (12 * 3600, "Last 12 Hours"), (24 * 3600, "Last 24 Hours"), (2 * 86400, "Last 2 Days"),
    (7 * 86400, "Last 7 Days"),
  ]
  public static let examples = "90m, 4d12h, 3w2d in any order, or a plain 100 for a count"
  public static let previewRows = 30

  /// A span or a count, or nil and "empty", "incomplete" or "bad".
  public static func parseSpan(_ q: String) -> (CBSpan?, String?) {
    let b = q.utf8.filter { !isSpace($0) }.map(lower)
    if b.isEmpty { return (nil, "empty") }
    if b.allSatisfy(isDigit) {
      guard let n = Int(str(b)), n >= 1 else { return (nil, "bad") }
      return (.count(n), nil)
    }
    var total = 0, pos = 0
    while pos < b.count {
      var d = pos
      while d < b.count && isDigit(b[d]) { d += 1 }
      guard d > pos, d < b.count, isLetter(b[d]) else {
        return b[pos...].allSatisfy(isDigit) && pos < b.count ? (nil, "incomplete") : (nil, "bad")
      }
      guard let secs = unitSecs[b[d]], let num = Int(str(b[pos..<d])) else { return (nil, "bad") }
      total += num * secs
      pos = d + 1
    }
    return total > 0 ? (.secs(total), nil) : (nil, "bad")
  }

  public static func spanLabel(_ secs: Int) -> String {
    var parts: [String] = [], left = secs
    for (name, size) in unitOrder {
      let n = floorDiv(left, size)
      if n > 0 {
        parts.append("\(n)\(name)")
        left -= n * size
      }
    }
    return parts.isEmpty ? "0m" : parts.joined(separator: " ")
  }

  /// The one rule a row both counts and deletes by, over an entry and its place, newest first,
  /// 1 based. An entry with no time counts as ancient.
  public static func prunePredicate(_ item: CBPruneItem, now: Int) -> (CBEntry, Int) -> Bool {
    switch item.side {
    case "all": return { _, _ in true }
    case "newest": return { _, i in i <= (item.count ?? 0) }
    case "trim": return { _, i in i > (item.count ?? 0) }
    default:
      let cutoff = now - (item.secs ?? 0)
      if item.side == "older" { return { e, _ in (e.ts ?? 0) < cutoff } }
      return { e, _ in (e.ts ?? 0) >= cutoff }
    }
  }

  public static func pruneMatches(_ history: [CBEntry], _ item: CBPruneItem, now: Int) -> [CBEntry] {
    let pred = prunePredicate(item, now: now)
    return history.enumerated().filter { pred($0.element, $0.offset + 1) }.map(\.element)
  }

  static func sliceRow(_ history: [CBEntry], now: Int, _ item: CBPruneItem, _ title: String, _ icon: String) -> CBPruneRow {
    let total = history.count
    let n = pruneMatches(history, item, now: now).count
    let sub = total == 0 ? "history is empty" : (n == 0 ? "nothing to delete" : "\(n) of \(total) items  ·  keeps \(total - n)")
    return CBPruneRow(title: title, subtitle: sub, icon: icon, enabled: n > 0, item: item)
  }

  static func hintRow(_ title: String, _ icon: String) -> CBPruneRow {
    CBPruneRow(title: title, subtitle: examples, icon: icon, enabled: false, item: CBPruneItem(side: "hint"))
  }

  public static func pruneRows(_ history: [CBEntry], query: String, now: Int) -> [CBPruneRow] {
    let (value, status) = parseSpan(query)
    switch value {
    case .secs(let secs):
      let span = spanLabel(secs)
      return [
        sliceRow(history, now: now, CBPruneItem(side: "recent", secs: secs, span: span), "Delete the last " + span, "sweep"),
        sliceRow(history, now: now, CBPruneItem(side: "older", secs: secs, span: span), "Delete older than " + span, "older"),
      ]
    case .count(let n):
      let many = "\(n)" + (n == 1 ? " item" : " items")
      return [
        sliceRow(history, now: now, CBPruneItem(side: "newest", count: n, span: "the newest " + many), "Delete the newest " + many, "sweep"),
        sliceRow(history, now: now, CBPruneItem(side: "trim", count: n, span: "all but the newest " + many),
          "Delete all but the newest " + many, "trim"),
      ]
    case nil:
      if status == "empty" {
        return presets.map { sliceRow(history, now: now, CBPruneItem(side: "recent", secs: $0.secs, span: spanLabel($0.secs)), $0.title, "sweep") }
          + [sliceRow(history, now: now, CBPruneItem(side: "all", span: "all of it"), "Everything", "everything")]
      }
      if status == "incomplete" { return [hintRow("Keep typing", "hint")] }
      return [hintRow("Not a duration or a count", "warn")]
    }
  }

  static func pad3(_ n: Int) -> String {
    let s = String(n)
    return String(repeating: " ", count: max(0, 3 - s.count)) + s
  }

  /// The facts and the body the pane shows for a row, nil for a hint. stamp formats a time.
  public static func prunePreview(_ item: CBPruneItem?, _ history: [CBEntry], now: Int, stamp: (Int) -> String) -> (CBFacts, String)? {
    guard let item, item.side != "hint" else { return nil }
    let hits = pruneMatches(history, item, now: now)
    let total = history.count
    func when(_ e: CBEntry?) -> String { e?.ts.map(stamp) ?? "at an unknown time" }
    let facts: CBFacts
    if item.side == "all" {
      facts = CBFacts(kind: "Everything", details: ["\(total) items"])
    } else {
      let counts = ["\(hits.count) of \(total)"]
      switch item.side {
      case "older": facts = CBFacts(kind: "Older than " + (item.span ?? ""), details: counts)
      case "trim": facts = CBFacts(kind: "All but the newest \(item.count ?? 0)", details: counts)
      case "newest": facts = CBFacts(kind: "The newest \(item.count ?? 0)", details: counts)
      default: facts = CBFacts(kind: "Last " + (item.span ?? ""), details: counts)
      }
    }
    var lines: [String] = []
    if hits.isEmpty {
      lines.append("Nothing falls in this slice, so this row does nothing.")
    } else {
      if let secs = item.secs {
        lines.append("Cutting at " + stamp(now - secs))
      } else if item.side == "newest" {
        lines.append("Oldest one going, copied " + when(hits.last))
      } else if item.side == "trim" {
        lines.append("Newest one going, copied " + when(hits.first))
      }
      lines.append("\(total - hits.count) of \(total) items stay")
      lines.append("")
      lines.append("What goes, newest first")
      for (i, e) in hits.prefix(previewRows).enumerated() { lines.append(pad3(i + 1) + "  " + (e.title ?? "")) }
      if hits.count > previewRows { lines.append("     … and \(hits.count - previewRows) more") }
    }
    return (facts, lines.joined(separator: "\n"))
  }

  public static func pruneMessage(_ item: CBPruneItem, removed: Int, left: Int) -> String {
    if removed == 0 { return "Nothing to delete" }
    let what = "\(removed)" + (removed == 1 ? " item" : " items")
    switch item.side {
    case "all": return "Cleared clipboard history, \(what) gone"
    case "newest": return "Deleted the \(removed)" + (removed == 1 ? " newest item, " : " newest items, ") + "\(left) left"
    case "trim": return "Deleted \(what), kept the newest \(left)"
    case "older": return "Deleted \(what) older than \(item.span ?? ""), \(left) left"
    default: return "Deleted \(what) from the last \(item.span ?? ""), \(left) left"
    }
  }

  // MARK: Colour literals

  static func clamp01(_ x: Double) -> Double { x < 0 ? 0 : (x > 1 ? 1 : x) }

  static func trimNum(_ x: Double) -> String {
    var s = String(format: "%.2f", x)
    if s.contains(".") {
      while s.hasSuffix("0") { s.removeLast() }
      if s.hasSuffix(".") { s.removeLast() }
    }
    return s
  }

  static func hslToRgb(_ h: Double, _ s: Double, _ l: Double) -> (Double, Double, Double) {
    let h = (h - 360 * (h / 360).rounded(.down)) / 360
    if s == 0 { return (l, l, l) }
    func hue(_ p: Double, _ q: Double, _ t: Double) -> Double {
      var t = t
      if t < 0 { t += 1 }
      if t > 1 { t -= 1 }
      if t < 1.0 / 6 { return p + (q - p) * 6 * t }
      if t < 1.0 / 2 { return q }
      if t < 2.0 / 3 { return p + (q - p) * (2.0 / 3 - t) * 6 }
      return p
    }
    let q = l < 0.5 ? l * (1 + s) : l + s - l * s
    let p = 2 * l - q
    return (hue(p, q, h + 1.0 / 3), hue(p, q, h), hue(p, q, h - 1.0 / 3))
  }

  static func rgbToHsl(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
    let mx = max(r, g, b), mn = min(r, g, b)
    let l = (mx + mn) / 2
    if mx == mn { return (0, 0, l) }
    let d = mx - mn
    let s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
    let h: Double
    if mx == r { h = (g - b) / d + (g < b ? 6 : 0) } else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
    return (h * 60, s, l)
  }

  /// A decimal number, a sign, digits with at most one point and an exponent.
  static func decimal(_ tok: String) -> Double? {
    var b = Array(tok.utf8)[...]
    if let f = b.first, f == 0x2B || f == 0x2D { b = b.dropFirst() }
    var mant = b
    if let e = b.firstIndex(where: { $0 == 0x65 || $0 == 0x45 }) {
      mant = b[..<e]
      var exp = b[(e + 1)...]
      if let f = exp.first, f == 0x2B || f == 0x2D { exp = exp.dropFirst() }
      guard !exp.isEmpty, exp.allSatisfy(isDigit) else { return nil }
    }
    guard mant.contains(where: isDigit), mant.filter({ $0 == 0x2E }).count <= 1,
      mant.allSatisfy({ isDigit($0) || $0 == 0x2E }) else { return nil }
    return Double(tok)
  }

  static func parseHex(_ s: String) -> CBColor? {
    var b = Array(s.utf8)
    guard b.first == 0x23 else { return nil }
    b.removeFirst()
    guard !b.isEmpty, b.allSatisfy(isHex) else { return nil }
    if b.count == 3 || b.count == 4 { b = b.flatMap { [$0, $0] } }
    guard b.count == 6 || b.count == 8 else { return nil }
    func comp(_ i: Int) -> Double { Double(Int(str(b[i..<(i + 2)]), radix: 16) ?? 0) / 255 }
    return CBColor(r: comp(0), g: comp(2), b: comp(4), a: b.count == 8 ? comp(6) : 1)
  }

  static func colorArgs(_ inner: String) -> [String] {
    var out: [String] = [], cur: [UInt8] = []
    for c in inner.utf8 {
      if c == 0x2C || c == 0x2F || isSpace(c) {
        if !cur.isEmpty { out.append(str(cur)); cur = [] }
      } else {
        cur.append(c)
      }
    }
    if !cur.isEmpty { out.append(str(cur)) }
    return out
  }

  static func percent(_ tok: String) -> String? { tok.utf8.count > 1 && tok.hasSuffix("%") ? String(tok.dropLast()) : nil }

  static func parseAlpha(_ tok: String?) -> Double {
    guard let tok else { return 1 }
    if let pct = percent(tok) { return decimal(pct).map { clamp01($0 / 100) } ?? 1 }
    return clamp01(decimal(tok) ?? 1)
  }

  static func functional(_ s: String, _ names: [String]) -> [String]? {
    for name in names where s.hasPrefix(name + "(") && s.hasSuffix(")") && s.utf8.count > name.utf8.count + 2 {
      let inner = String(s.dropFirst(name.count + 1).dropLast())
      let a = colorArgs(inner)
      return a.count >= 3 && a.count <= 4 ? a : []
    }
    return nil
  }

  static func parseRgb(_ s: String) -> CBColor? {
    guard let a = functional(s, ["rgba", "rgb"]), !a.isEmpty else { return nil }
    func chan(_ tok: String) -> Double? {
      if let pct = percent(tok) { return decimal(pct).map { clamp01($0 / 100) } }
      return decimal(tok).map { clamp01($0 / 255) }
    }
    guard let r = chan(a[0]), let g = chan(a[1]), let b = chan(a[2]) else { return nil }
    return CBColor(r: r, g: g, b: b, a: parseAlpha(a.count > 3 ? a[3] : nil))
  }

  static func parseHsl(_ s: String) -> CBColor? {
    guard let a = functional(s, ["hsla", "hsl"]), !a.isEmpty else { return nil }
    func strip(_ t: String, _ suffix: String) -> String { t.hasSuffix(suffix) ? String(t.dropLast(suffix.count)) : t }
    guard let h = decimal(strip(a[0], "deg")), let sat = decimal(strip(a[1], "%")), let lit = decimal(strip(a[2], "%")) else {
      return nil
    }
    let (r, g, b) = hslToRgb(h, clamp01(sat / 100), clamp01(lit / 100))
    return CBColor(r: r, g: g, b: b, a: parseAlpha(a.count > 3 ? a[3] : nil))
  }

  /// The colour when the trimmed text is exactly one literal, hex, rgb or hsl.
  public static func parseColor(_ text: String?) -> CBColor? {
    let t = trimmed(Array((text ?? "").utf8))
    guard !t.isEmpty, t.count <= 64 else { return nil }
    let s = str(t.map(lower))
    return parseHex(s) ?? parseRgb(s) ?? parseHsl(s)
  }

  public static func colorReps(_ c: CBColor) -> [String] {
    func byte(_ x: Double) -> Int { Int((x * 255 + 0.5).rounded(.down)) }
    let R = byte(c.r), G = byte(c.g), B = byte(c.b)
    let (hh, ss, ll) = rgbToHsl(c.r, c.g, c.b)
    let h = Int((hh + 0.5).rounded(.down)), s = Int((ss * 100 + 0.5).rounded(.down)), l = Int((ll * 100 + 0.5).rounded(.down))
    if c.a < 1 {
      let A = byte(c.a)
      return [
        String(format: "HEX   #%02X%02X%02X%02X", R, G, B, A),
        "RGB   rgba(\(R), \(G), \(B), \(trimNum(c.a)))",
        "HSL   hsla(\(h), \(s)%, \(l)%, \(trimNum(c.a)))",
      ]
    }
    return [String(format: "HEX   #%02X%02X%02X", R, G, B), "RGB   rgb(\(R), \(G), \(B))", "HSL   hsl(\(h), \(s)%, \(l)%)"]
  }

  // MARK: The preview pane's facts line

  public static func factsText(_ f: CBFacts) -> String {
    let parts = ([f.kind] + f.details.map(Optional.some) + [f.time] + f.marks.map(Optional.some))
      .compactMap { $0 }.filter { !$0.isEmpty }
    return asciiUpper(parts.joined(separator: "   "))
  }
}
