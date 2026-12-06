// Menu Search, a core list built into Olm.app, the port of plugins/menusearch with a streamed read,
// docs/DESIGN-APP-MENU-SEARCH.md. The rows are the menu items of the app in front as the list opens,
// the saved copy shown at once and the fresh read's items added at the end as each menu is read, so
// the first rows are up within a few tens of milliseconds and nothing on screen moves as more come.

import AppKit
import Foundation
import OlmKit

public actor MenuSearch: ListSource {
  public static let id = "menusearch"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [
    Stored(plugin: "menuSearch", key: "cache", title: "Menu cache",
      holds: "The menus of apps read before, so they list at once, read again when needed", place: .folder("~/.olm/cache/menusearch-app")),
    Stored(plugin: "menuSearch", key: "state", title: "Menu memory",
      holds: "The menu items chosen most often", place: .folder("~/.olm/state/filesearch/menusearch")),
  ]
  static let reading = "Reading the menus"
  static let noApp = "No app to search"
  static let noAccess = "Olm needs Accessibility"
  public nonisolated let manifest = Manifest(name: MenuSearch.id, title: "Menu Search", statuses: [
    MenuSearch.noApp: StatusLook(title: MenuSearch.noApp, detail: "Bring an app forward and open this again",
      symbol: "filemenu.and.selection"),
    MenuSearch.noAccess: StatusLook(title: MenuSearch.noAccess,
      detail: "Turn Olm on in System Settings, Privacy and Security, Accessibility", symbol: "hand.raised"),
  ], statusFallback: StatusLook(title: MenuSearch.reading, symbol: "clock"))
  public nonisolated var runsEveryVerb: Bool { false }

  /// How long a whole read may take, the Lua plugin's READ_TIMEOUT.
  static let readLimit = 5.0
  static let recencyLimit = 50
  static let staleDays = 60.0

  private let cacheDir: URL
  private let stateDir: URL
  private let vocabularyFile: URL
  private let timingsFile: URL
  private let ownBundle: String?

  // The open in front, the app it reads and what is on screen for it.
  private struct Open {
    var pid: pid_t
    var bundle: String
    var name: String
    var rows: [Row] = []
    var shownKeys: Set<String> = []
    var fresh: [MenuItem] = []
    var keyer = MenuModel.Keyer()
    var refs: [String: ElementRef] = [:]
    var paths: [String: [String]] = [:]
    var reading = true
    var stop = ReadFlag()
  }
  private var current: Open?
  private var status: String?
  private var version = 0
  private var answered = 0
  private var swept = false
  private var pendingPress: (ElementRef?, pid_t, [String])?

  public init(context: PluginContext, ownBundle: String? = Bundle.main.bundleIdentifier) {
    cacheDir = context.cache.appendingPathComponent("menusearch-app")
    stateDir = context.store.appendingPathComponent("menusearch")
    vocabularyFile = context.run.appendingPathComponent("kbd.json")
    timingsFile = context.run.deletingLastPathComponent().appendingPathComponent("log/menusearch.jsonl")
    self.ownBundle = ownBundle
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    current?.stop.raise()
    current = nil
    status = nil
    version += 1
    let front = await MainActor.run { () -> (pid_t, String?, String?)? in
      guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
      return (app.processIdentifier, app.bundleIdentifier, app.localizedName)
    }
    guard let (pid, bundleID, name) = front, bundleID != ownBundle else {
      status = Self.noApp
      return Level(placeholder: "Search menu items")
    }
    guard AXIsProcessTrusted() else {
      status = Self.noAccess
      return Level(placeholder: "Search menu items")
    }
    let bundle = bundleID ?? "noBundle:\(pid)"
    var o = Open(pid: pid, bundle: bundle, name: name ?? "this app")
    // The saved copy, in the order the items were last run, shown at once.
    let saved = MenuModel.keyed(loadCopy(bundle))
    for k in MenuModel.ordered(saved, recent: loadRecent(bundle)) {
      o.rows.append(MenuModel.row(k, bundle: bundleID))
      o.shownKeys.insert(k.key)
      o.paths[k.key] = k.item.path
    }
    current = o
    startRead(o, bundleID: bundleID)
    return Level(placeholder: "Search menu items")
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    answered = version
    return answer()
  }

  /// The rows again once a menu landed or the read ended, coalesced to what landed since.
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    while true {
      guard let o = current, o.reading || version != answered else { return version != answered ? take() : nil }
      if version != answered { return take() }
      try await Task.sleep(nanoseconds: 30_000_000)
    }
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let o = current, let path = o.paths[pick.key],
      o.rows.first(where: { $0.key == pick.key }).map({ !$0.inert }) ?? false else { return [] }
    saveRecent(o.bundle, MenuModel.touched(loadRecent(o.bundle), pick.key, limit: Self.recencyLimit))
    let ref = o.refs[pick.key], pid = o.pid
    // Pressed in close, which the stage calls once the window is ordered out, so the app the list was
    // read from has its own window back as the key one. An app that acts on its focused window, VS
    // Code and every Electron app, ignored a press made while the list was still fading out and
    // held the keyboard, found by Milos on 2026-11-29.
    pendingPress = (ref, pid, path)
    return [.hide]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }
  public func actions(on pick: Pick) async -> [String: String]? { [:] }

  public func close() async {
    current?.stop.raise()
    guard let (ref, pid, path) = pendingPress else { return }
    pendingPress = nil
    Task.detached(priority: .userInitiated) {
      try? await Task.sleep(nanoseconds: 20_000_000)
      if let ref, MenuReader.press(ref) { return }
      _ = MenuReader.press(pid: pid, path: path)
    }
  }

  // MARK: The read

  private func take() -> RowsAnswer {
    answered = version
    return answer()
  }

  private func answer() -> RowsAnswer {
    if let status { return RowsAnswer(rows: [], status: status) }
    guard let o = current else { return RowsAnswer(rows: []) }
    if o.rows.isEmpty {
      return o.reading ? RowsAnswer(rows: [], status: "\(o.name), one moment", pending: true)
        : RowsAnswer(rows: [], status: "\(o.name) has no menu items")
    }
    return RowsAnswer(rows: o.rows, emptyStatus: o.reading ? "\(o.name), one moment" : nil, pending: o.reading)
  }

  private nonisolated func startRead(_ o: Open, bundleID: String?) {
    let pid = o.pid, stop = o.stop, file = vocabularyFile
    // The walk runs on a thread of its own, since every request blocks it, and its menus come back
    // through a stream in the order they were read, which the keys depend on.
    let (stream, sink) = AsyncStream.makeStream(of: [(MenuItem, ElementRef)].self)
    let ending = EndBox()
    Thread.detachNewThread {
      let vocabulary = (try? Data(contentsOf: file)).flatMap(KeyVocabulary.parse)
      ending.end = MenuReader.read(pid: pid, within: MenuSearch.readLimit, stop: stop) { leaves in
        sink.yield(leaves.map { (MenuItem(path: $0.path, shortcut: vocabulary?.spell($0.char, mods: $0.mods)), $0.ref) })
      }
      sink.finish()
    }
    let started = DispatchTime.now(), name = o.bundle, timings = timingsFile
    Task(priority: .userInitiated) { [weak self] in
      var first: Double?, count = 0
      func ms() -> Double { Double(DispatchTime.now().uptimeNanoseconds - started.uptimeNanoseconds) / 1_000_000 }
      for await items in stream {
        if first == nil { first = ms() }
        count += items.count
        await self?.landed(items, stop: stop, bundleID: bundleID)
      }
      // One line a read in ~/.olm/log/menusearch.jsonl, how soon its first menu landed and how long
      // the whole took, since the system log keeps the app's own lines private.
      MenuSearch.note(timings, ["at": ISO8601DateFormatter().string(from: Date()), "app": name,
        "firstMs": first.map { ($0 * 10).rounded() / 10 } ?? -1, "items": count, "totalMs": (ms() * 10).rounded() / 10,
        "end": String(describing: ending.end)])
      await self?.ended(ending.end, stop: stop, bundleID: bundleID)
    }
  }

  // A menu read, its new items added at the end, so nothing already on screen moves.
  private func landed(_ items: [(MenuItem, ElementRef)], stop: ReadFlag, bundleID: String?) {
    guard var o = current, o.stop === stop else { return }
    for (item, ref) in items {
      let key = o.keyer.key(item)
      o.fresh.append(item)
      o.refs[key] = ref
      o.paths[key] = item.path
      if !o.shownKeys.contains(key) {
        o.shownKeys.insert(key)
        o.rows.append(MenuModel.row(KeyedItem(item: item, key: key), bundle: bundleID))
      }
    }
    current = o
    version += 1
  }

  // The read finished. Once it is whole, an item it did not find is dimmed in place and the read is
  // saved, a read with no item saving nothing.
  private func ended(_ end: MenuReader.End, stop: ReadFlag, bundleID: String?) {
    guard var o = current, o.stop === stop else { return }
    o.reading = false
    // A read the limit cut short is saved only where there was no copy, so a big app's first read
    // is kept and a whole copy is never replaced by part of one.
    if end == .stopped, !stop.isRaised, !o.fresh.isEmpty, loadCopy(o.bundle).isEmpty { saveCopy(o.bundle, o.fresh) }
    if end == .done, !o.fresh.isEmpty {
      let found = Set(o.refs.keys)
      for i in o.rows.indices where !found.contains(o.rows[i].key) { o.rows[i].inert = true }
      saveCopy(o.bundle, o.fresh)
      let recent = loadRecent(o.bundle)
      let pruned = recent.filter { found.contains($0) }
      if pruned != recent { saveRecent(o.bundle, pruned) }
    }
    current = o
    version += 1
    if !swept {
      swept = true
      sweep()
    }
  }

  // MARK: What is kept

  private func copyURL(_ bundle: String) -> URL { cacheDir.appendingPathComponent(MenuModel.fileName(bundle) + ".json") }
  private func recentURL(_ bundle: String) -> URL { stateDir.appendingPathComponent(MenuModel.fileName(bundle) + ".json") }

  private struct Copy: Codable {
    var version: Int
    var items: [MenuItem]
  }

  private func loadCopy(_ bundle: String) -> [MenuItem] {
    guard let data = try? Data(contentsOf: copyURL(bundle)),
      let copy = try? JSONDecoder().decode(Copy.self, from: data), copy.version == 1 else { return [] }
    return copy.items
  }

  private func saveCopy(_ bundle: String, _ items: [MenuItem]) {
    try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    if let data = try? JSONEncoder().encode(Copy(version: 1, items: items)) {
      try? data.write(to: copyURL(bundle), options: .atomic)
    }
  }

  private func loadRecent(_ bundle: String) -> [String] {
    guard let data = try? Data(contentsOf: recentURL(bundle)) else { return [] }
    return (try? JSONDecoder().decode([String].self, from: data)) ?? []
  }

  private func saveRecent(_ bundle: String, _ keys: [String]) {
    try? FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
    if let data = try? JSONEncoder().encode(keys) { try? data.write(to: recentURL(bundle), options: .atomic) }
  }

  // The copies of apps no longer installed, or not opened in sixty days, removed once a launch, the
  // Lua plugin's sweep. A copy is rewritten on every read, so its date is the last open.
  private func sweep() {
    let fm = FileManager.default
    guard let names = try? fm.contentsOfDirectory(atPath: cacheDir.path) else { return }
    let cutoff = Date().addingTimeInterval(-Self.staleDays * 86400)
    for name in names where name.hasSuffix(".json") {
      let url = cacheDir.appendingPathComponent(name)
      guard let bundle = MenuModel.bundle(fromFileName: String(name.dropLast(5))) else { continue }
      let date = (try? fm.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? Date()
      let installed = !bundle.hasPrefix("noBundle:")
        && NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) != nil
      if !installed || date < cutoff {
        try? fm.removeItem(at: url)
        try? fm.removeItem(at: recentURL(bundle))
      }
    }
  }
}

extension MenuSearch {
  static func note(_ file: URL, _ line: [String: Any]) {
    guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
    data.append(0x0A)
    try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let handle = try? FileHandle(forWritingTo: file) {
      handle.seekToEndOfFile()
      handle.write(data)
      try? handle.close()
    } else {
      try? data.write(to: file)
    }
  }
}

// How the walk ended, written by its thread before the stream finishes and read after it.
final class EndBox: @unchecked Sendable {
  var end: MenuReader.End = .stopped
}
