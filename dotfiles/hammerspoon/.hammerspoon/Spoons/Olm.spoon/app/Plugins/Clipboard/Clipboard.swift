// Clipboard History, a core list built into Olm.app, step 6.5d of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-CLIPBOARD.md, the port of plugins/clipboard/manager/ui.lua. Every row, word and
// fact is CBModel's, held to the fixtures the Lua model records, so this file joins the rows, the
// history file, the preview pane and the paste.
//
// - The list: every entry newest first, a kind word, img, url, file or txt, keeping one kind and
//   the rest of the query ranked by the shared search over the title and the entry's body or names.
// - Return pastes into the app in front once the list has hidden, the batch in its order where one
//   was collected, each entry pasted floated to the top. Copy writes it and pastes nothing.
// - Append to Batch marks a row with its place in the batch, Delete takes the row or the batch.
// - Manage History is a list pushed over this one, ClipboardPrune, so Backspace on its empty field,
//   its placeholder and its keys are the stage's own push and pop.
//
// The history is ~/.olm/data/clipboard/history.json, the Lua store's, read again only when its time,
// size or inode moved and written through CBStore, which Hammerspoon's store reads again when it
// moves. Until the flip only olm://clipboard opens this list, and Hammerspoon captures.

import AppKit
import OlmKit

public actor Clipboard: ListSource {
  public static let id = "clipboard"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [
    Stored(plugin: "clipboard", key: "history", title: "Clipboard history",
      holds: "Everything copied while Olm watched, its text, pictures and files, the history the list shows",
      place: .folder("~/.olm/data/clipboard"), shared: true),
    Stored(plugin: "clipboard", key: "previews", title: "Clipboard previews",
      holds: "Small pictures of copied images and files, made again when needed", place: .folder("~/.olm/cache/clipboard-app")),
  ]
  public nonisolated let manifest = Manifest(name: Clipboard.id, title: "Clipboard History", actions: Clipboard.actions,
    previewPane: PreviewPane(emptyText: ""))
  static let actions = [
    Action(id: "copySelected", title: "Copy"),
    Action(id: "appendSelected", title: "Append to Batch"),
    Action(id: "deleteSelected", title: "Delete"),
    Action(id: "manageHistory", title: "Manage History"),
    Action(id: "leaveManageHistory", title: "Back to History"),
  ]

  /// The Lua manifest's icons, by the key a row names, their sf entries.
  static let symbols = ["copy": "doc.on.doc", "url": "link", "text": "doc.text", "queued1": "1.circle", "queued2": "2.circle",
    "queued3": "3.circle", "queued4": "4.circle", "queued5": "5.circle", "queued6": "6.circle", "queued7": "7.circle",
    "queued8": "8.circle", "queued9": "9.circle", "queuedMore": "ellipsis.circle", "sweep": "wind",
    "older": "clock.arrow.circlepath", "trim": "scissors", "everything": "trash", "hint": "keyboard",
    "warn": "exclamationmark.triangle", "clipboard": "clipboard", "append": "plus", "delete": "trash", "back": "chevron.left"]

  /// How much of a text file the pane reads, and how much of any text it draws, the Lua config's
  /// fileReadCap and ui.lua's TEXT_DISPLAY_CAP.
  static let fileReadCap = 256 * 1024
  static let displayCap = 20000

  let store: CBStore
  let cache: URL
  let notify: @Sendable (String) async -> Void
  let folder: @Sendable () -> String?
  let accumulator: @Sendable () async -> (key: String, pieces: Int)?
  private var batch: [String] = []
  private var cached: (stamp: [Int], items: [CBEntry])?

  /// cache is where the app's icons and the colour chips are drawn, notify says a message on the
  /// toast, and folder answers where a paste lands in Finder.
  public init(store: CBStore = CBStore(), cache: URL, notify: @escaping @Sendable (String) async -> Void = { _ in },
              folder: @escaping @Sendable () -> String? = { CBPasting.finderFolder() },
              accumulator: @escaping @Sendable () async -> (key: String, pieces: Int)? = { nil }) {
    self.accumulator = accumulator
    self.store = store
    self.cache = cache.appendingPathComponent("clipboard-app")
    self.notify = notify
    self.folder = folder
  }

  // MARK: The history

  /// The history, newest first, read again only when the file moved.
  func history() -> [CBEntry] {
    let a = try? FileManager.default.attributesOfItem(atPath: store.url.path)
    let stamp = [Int(((a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000), a?[.size] as? Int ?? -1,
      a?[.systemFileNumber] as? Int ?? -1]
    if let cached, cached.stamp == stamp { return cached.items }
    switch store.read() {
    case .success(let items):
      cached = (stamp, items)
      return items
    case .failure(let f):
      NSLog("Olm clipboard: %@", f.description)
      cached = nil
      return []
    }
  }

  /// What a row is known by, the dedupe key, or an image's file.
  static func rowKey(_ e: CBEntry) -> String { e.key ?? CBModel.key(e) ?? "image:" + (e.full ?? "\(e.ts ?? 0)") }

  func entry(_ key: String) -> CBEntry? { history().first { Self.rowKey($0) == key } }

  static func now() -> Int { Int(Date().timeIntervalSince1970) }

  // MARK: Rows

  static func icon(_ row: CBRow, _ e: CBEntry, chip: (CBColor) -> String?) -> Icon {
    switch row.picture {
    case "thumb": if let t = e.thumb { return .picture(t) }
    case "file": if let f = e.files?.first ?? e.paths?.first.map({ CBFile(path: $0) }) { return .file(f.stored ?? f.path) }
    case "chip": if let c = CBModel.parseColor(e.text), let path = chip(c) { return .picture(path) }
    default: break
    }
    return .symbol(row.icon.flatMap { symbols[$0] } ?? symbols["text"]!)
  }

  public func open(query: String) async -> Level {
    Level(placeholder: CBModel.placeholderHistory, rowLimit: 200)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let all = history()
    let kind = CBModel.parseQuery(query.text).kind
    let now = Self.now()
    // The entry Append Copy is growing says its pieces, session.lua's isAccumulator.
    let growing = await accumulator()
    var rows: [Row] = []
    for (i, e) in all.enumerated() where kind == nil || e.kind == kind {
      let key = Self.rowKey(e)
      let pos = batch.firstIndex(of: key).map { $0 + 1 }
      let badge = e.kind == "file" ? CBModel.fileBadge(e, exists: { FileManager.default.fileExists(atPath: $0) }) : nil
      let r = CBModel.row(e, at: i + 1, count: all.count, now: now, pos: pos, pieces: growing?.key == key ? growing?.pieces : nil, badge: badge)
      rows.append(Row(key: key, title: r.title ?? "", subtitle: r.subtitle, icon: Self.icon(r, e, chip: chip),
        filterText: r.filterText, bonus: r.bonus, names: r.names))
    }
    return RowsAnswer(rows: rows, rankText: CBModel.searchText(query.text, prune: false))
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    let keys = batch.isEmpty ? [pick.key] : batch
    let entries = keys.compactMap(entry)
    guard !entries.isEmpty else { return [] }
    let where_ = entries.contains { $0.kind == "file" } ? folder() : nil
    let media = store.media
    var pasted: [Pasted] = []
    for e in entries {
      guard let p = CBPasting.pasted(e, media: media, folder: where_) else { continue }
      pasted.append(p)
      _ = store.moveToFront(e, now: Self.now())
    }
    batch = []
    return pasted.isEmpty ? [] : [.hide, .paste(pasted)]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    switch action {
    case "copySelected":
      guard let e = entry(pick.key),
        let p = CBPasting.pasted(e, media: store.media, folder: e.kind == "file" ? folder() : nil) else { return [] }
      _ = store.moveToFront(e, now: Self.now())
      return [.hide, .copy(p)]
    case "appendSelected":
      if let i = batch.firstIndex(of: pick.key) { batch.remove(at: i) } else if entry(pick.key) != nil { batch.append(pick.key) }
      return [.rows(hold: true), .refreshPreview]
    case "deleteSelected":
      let keys = batch.isEmpty ? [pick.key] : batch
      batch = []
      for e in keys.compactMap(entry) { _ = store.remove(e) }
      return [.rows(hold: true)]
    case "manageHistory":
      return [.push(ClipboardPrune.token)]
    default:
      return []
    }
  }

  public func pushed(_ token: String) async -> (any ListSource)? {
    token == ClipboardPrune.token ? ClipboardPrune(store: store, notify: notify) : nil
  }

  public func applies(_ gate: String, on pick: Pick) async -> Bool {
    gate != "clipboardManagingHistory"
  }

  public func close() async {
    batch = []
  }

  // MARK: The preview pane

  public func preview(_ pick: Pick) async -> OlmKit.Preview? {
    guard let e = entry(pick.key) else { return nil }
    let now = Self.now()
    var marks = batch.firstIndex(of: pick.key).map { ["#\($0 + 1) Appended"] } ?? []
    func sheet(_ kind: String, _ details: [String], _ blocks: [OlmKit.Preview.Sheet.Block], marks m: [String]? = nil) -> OlmKit.Preview {
      let facts = CBModel.factsText(CBFacts(kind: kind, details: details, time: CBModel.relTime(e.ts, now: now), marks: m ?? marks))
      let (name, icon) = source(e.sourceApp)
      return OlmKit.Preview(name: e.title ?? "", sheet: OlmKit.Preview.Sheet(source: name, sourceIcon: icon, facts: facts, blocks: blocks))
    }
    let label = CBModel.kindLabel[e.kind] ?? e.kind
    switch e.kind {
    case "file":
      let files = e.files ?? (e.paths ?? []).map { CBFile(path: $0) }
      var details: [String] = []
      if files.count != 1 { details.append("\(files.count) items") }
      if let size = e.size, size > 0 { details.append(CBModel.humanSize(size)) }
      if let badge = CBModel.fileBadge(e, exists: { FileManager.default.fileExists(atPath: $0) }) { marks.insert(badge, at: 0) }
      var blocks: [OlmKit.Preview.Sheet.Block] = [.paths(files.map(\.path))]
      if files.count != 1 {
        for f in files { if let p = f.prev, FileManager.default.fileExists(atPath: p) { blocks.append(.picture(.init(path: p))) } }
      } else {
        blocks.append(fileBody(files[0]))
      }
      return sheet(label, details, blocks)
    case "image":
      var details: [String] = []
      if let t = e.title, let r = t.range(of: "[0-9]+x[0-9]+", options: .regularExpression) { details.append(String(t[r])) }
      if let size = e.size { details.append(CBModel.humanSize(size)) }
      let body: OlmKit.Preview.Sheet.Block = e.prev.flatMap { FileManager.default.fileExists(atPath: $0) ? .picture(.init(path: $0)) : nil }
        ?? .note("No preview.")
      return sheet(label, details, [body])
    case "url":
      return sheet(label, [], [.text(Self.capped(e.text ?? ""))])
    default:
      if e.kind == "text", let c = CBModel.parseColor(e.text) {
        return sheet("Color", [], [.text(CBModel.colorReps(c).joined(separator: "\n")),
          .swatch(red: c.r, green: c.g, blue: c.b, alpha: c.a)])
      }
      let details = e.kind == "text" && e.chars != nil ? ["\(e.chars!) chars"] : []
      return sheet(label, details, [.text(Self.capped(e.text ?? ""))])
    }
  }

  static func capped(_ text: String) -> String {
    text.utf8.count > displayCap ? String(decoding: text.utf8.prefix(displayCap), as: UTF8.self) + "\n\n… truncated" : text
  }

  // ui.lua's FILE_BODIES, the first that matches says what one file shows.
  func fileBody(_ f: CBFile) -> OlmKit.Preview.Sheet.Block {
    let fm = FileManager.default
    if f.isDir == true { return .note(fm.fileExists(atPath: f.path) ? "Folder." : "Folder no longer exists.") }
    if let prev = f.prev {
      return fm.fileExists(atPath: prev) ? .picture(.init(path: prev)) : .note("Generating preview…")
    }
    guard let path = f.stored.flatMap({ fm.fileExists(atPath: $0) ? $0 : nil }) ?? (fm.fileExists(atPath: f.path) ? f.path : nil) else {
      return .note("File no longer exists.")
    }
    let ext = CBModel.fileExt(f.path)
    if CBMedia.rasterExt.contains(ext) { return .picture(.init(path: path)) }
    if CBMedia.videoExt.contains(ext) { return .note("No video preview.") }
    guard let h = FileHandle(forReadingAtPath: path) else { return .note("Cannot read file.") }
    defer { try? h.close() }
    var data = (try? h.read(upToCount: Self.fileReadCap + 1)) ?? Data()
    if data.contains(0) { return .note("Binary file, no text preview.") }
    var truncated = data.count > Self.fileReadCap
    if truncated { data = data.prefix(Self.fileReadCap) }
    var text = String(decoding: data, as: UTF8.self)
    if text.utf8.count > Self.displayCap {
      text = String(decoding: text.utf8.prefix(Self.displayCap), as: UTF8.self)
      truncated = true
    }
    return .text(truncated ? text + "\n\n… truncated" : text)
  }

  // MARK: Pictures the plugin writes

  /// The app a copy came from, its name and a picture of its icon, drawn once into the cache.
  func source(_ bundle: String?) -> (String?, String?) {
    guard let bundle, let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return (nil, nil) }
    let name = FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
    let path = cache.appendingPathComponent("apps/\(bundle).png")
    if !FileManager.default.fileExists(atPath: path.path) {
      let icon = NSWorkspace.shared.icon(forFile: app.path)
      var rect = NSRect(x: 0, y: 0, width: 64, height: 64)
      if let cg = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
        try? FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: path, options: .atomic)
      }
    }
    return (name, FileManager.default.fileExists(atPath: path.path) ? path.path : nil)
  }

  /// A chip of a copied colour, ui.lua's colorChip, drawn once into the cache.
  func chip(_ c: CBColor) -> String? {
    let hex = [c.r, c.g, c.b, c.a].map { String(format: "%02x", Int(($0 * 255).rounded())) }.joined()
    let path = cache.appendingPathComponent("chips/\(hex).png")
    if FileManager.default.fileExists(atPath: path.path) { return path.path }
    let side = 64
    guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let rect = CGRect(x: 4, y: 4, width: side - 8, height: side - 8)
    // look-exempt, a copied colour drawn as content, never a colour of the look
    ctx.setFillColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil))
    ctx.fillPath()
    guard let img = ctx.makeImage() else { return nil }
    try? FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard (try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: path, options: .atomic)) != nil
    else { return nil }
    return path.path
  }
}

/// Manage History, deleting by age or count, pushed over the history, manager/prune.lua. Its field is
/// a duration or a count rather than a search, so its rows keep their order, and Return deletes the
/// slice and stays, the message on the toast.
public actor ClipboardPrune: ListSource {
  static let token = "prune"
  public nonisolated let manifest = Manifest(name: Clipboard.id, title: "Manage History", actions: Clipboard.actions,
    previewPane: PreviewPane(emptyText: ""))

  let store: CBStore
  let notify: @Sendable (String) async -> Void
  private var items: [String: CBPruneItem] = [:]

  init(store: CBStore, notify: @escaping @Sendable (String) async -> Void) {
    self.store = store
    self.notify = notify
  }

  static func key(_ item: CBPruneItem) -> String {
    "prune:\(item.side):\(item.secs ?? -1):\(item.count ?? -1)"
  }

  func history() -> [CBEntry] { (try? store.read().get()) ?? [] }

  public func open(query: String) async -> Level {
    Level(placeholder: CBModel.placeholderPrune, ranking: .source)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    let rows = CBModel.pruneRows(history(), query: query.text, now: Clipboard.now())
    items = Dictionary(rows.map { (Self.key($0.item), $0.item) }, uniquingKeysWith: { a, _ in a })
    return RowsAnswer(rows: rows.map { r in
      Row(key: Self.key(r.item), title: r.title, subtitle: r.subtitle,
        icon: .symbol(Clipboard.symbols[r.icon] ?? "wind"), inert: !r.enabled)
    })
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let item = items[pick.key], item.side != "hint" else { return [] }
    var removed = 0
    if item.side == "all" {
      removed = (try? store.clear().get()) ?? 0
    } else {
      removed = (try? store.removeWhere(CBModel.prunePredicate(item, now: Clipboard.now())).get()) ?? 0
    }
    let left = history().count
    await notify(CBModel.pruneMessage(item, removed: removed, left: left))
    return [.rows(hold: true), .refreshPreview]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    action == "manageHistory" || action == "leaveManageHistory" ? [.pop] : []
  }

  public func applies(_ gate: String, on pick: Pick) async -> Bool {
    gate != "clipboardHistoryList"
  }

  public func label(_ verb: String, on pick: Pick) async -> String? {
    verb == "insertSelected" ? "Delete" : nil
  }

  public func close() async {}

  public func preview(_ pick: Pick) async -> OlmKit.Preview? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "EEE dd MMM, HH:mm"
    guard let item = items[pick.key], let (facts, body) = CBModel.prunePreview(item, history(), now: Clipboard.now(),
      stamp: { f.string(from: Date(timeIntervalSince1970: TimeInterval($0))) }) else { return nil }
    return OlmKit.Preview(name: facts.kind ?? "", sheet: OlmKit.Preview.Sheet(facts: CBModel.factsText(facts), blocks: [.text(body)]))
  }
}
