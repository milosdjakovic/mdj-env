// What a core plugin keeps on this Mac, declared once beside the plugin, so Olm Settings can say
// where each thing is and remove it, and nothing Olm writes is left where a person cannot see it,
// Milos's call on 2026-12-06, docs/DESIGN-APP-STORAGE.md.

import Foundation
import Security

/// One thing a plugin keeps, what it is, what it holds and where.
public struct Stored: Sendable, Equatable, Identifiable {
  public enum Place: Sendable, Equatable {
    /// A folder under the home folder, written with a leading ~/.
    case folder(String)
    /// A file under the home folder, written with a leading ~/.
    case file(String)
    /// Items in the login keychain under one service, OlmKeychain's.
    case keychain(service: String)
  }

  /// The plugin's id, then a dot and the thing's own name.
  public var id: String { plugin + "." + key }
  public var plugin: String
  public var key: String
  public var title: String
  /// What it holds, one sentence a person reads.
  public var holds: String
  public var place: Place
  /// The Hammerspoon Olm reads and writes it too, so removing it takes it from that one as well.
  public var shared: Bool

  public init(plugin: String, key: String, title: String, holds: String, place: Place, shared: Bool = false) {
    self.plugin = plugin
    self.key = key
    self.title = title
    self.holds = holds
    self.place = place
    self.shared = shared
  }

  /// Where it is, in words.
  public var whereText: String {
    switch place {
    case .folder(let p), .file(let p): return p
    case .keychain(let service): return "Login keychain, items named \u{201C}\(service): name\u{201D}"
    }
  }

  /// The path on disk, nil for a keychain.
  public func url(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    switch place {
    case .folder(let p), .file(let p):
      return p.hasPrefix("~/") ? home.appendingPathComponent(String(p.dropFirst(2))) : URL(fileURLWithPath: p)
    case .keychain: return nil
    }
  }

  /// How much is there now, in words, nil where there is nothing.
  public func amount(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
    switch place {
    case .keychain(let service):
      let n = OlmKeychain.accounts(service: service).count
      return n == 0 ? nil : (n == 1 ? "1 item" : "\(n) items")
    case .folder, .file:
      guard let url = url(home: home), let bytes = Self.size(url) else { return nil }
      return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
  }

  /// Removes it, true where nothing of it is left.
  @discardableResult
  public func remove(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
    switch place {
    case .keychain(let service):
      OlmKeychain.removeAll(service: service)
      return OlmKeychain.accounts(service: service).isEmpty
    case .folder, .file:
      guard let url = url(home: home) else { return false }
      if !FileManager.default.fileExists(atPath: url.path) { return true }
      return (try? FileManager.default.removeItem(at: url)) != nil
    }
  }

  /// The bytes a file or a folder holds, nil where it is not there.
  static func size(_ url: URL) -> Int? {
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return nil }
    if !isDir.boolValue { return (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0 }
    var total = 0
    let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey])
    while let f = walk?.nextObject() as? URL {
      let v = try? f.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
      if v?.isRegularFile == true { total += v?.fileSize ?? 0 }
    }
    return total
  }
}

extension Stored {
  /// The plugin id Olm's own items are filed under, ahead of every plugin's.
  public static let olmPlugin = "olm"

  /// What Olm.app keeps for itself rather than for one plugin.
  public static let olm: [Stored] = [
    Stored(plugin: olmPlugin, key: "settings", title: "Settings",
      holds: "What is set in Olm Settings, the placement, the look, the leaders and more",
      place: .file("~/.olm/settings.json")),
    Stored(plugin: olmPlugin, key: "settingsHammerspoon", title: "Settings Hammerspoon keeps",
      holds: "Hammerspoon's copy of what is set in Olm Settings, told each change until it applies nothing for Olm.app",
      place: .file("~/.olm/state/settings.json"), shared: true),
    Stored(plugin: olmPlugin, key: "plugins", title: "Installed plugins",
      holds: "The plugins installed from outside Olm, and the data each keeps", place: .folder("~/.olm/plugins")),
    Stored(plugin: olmPlugin, key: "pluginSwitches", title: "Plugin switches",
      holds: "Which installed plugins are switched off", place: .file("~/.olm/state/plugins.json")),
    Stored(plugin: olmPlugin, key: "pluginHistory", title: "Plugin history",
      holds: "Which installed plugins Olm stopped, and why", place: .file("~/.olm/state/plugin-history.json")),
    Stored(plugin: olmPlugin, key: "pluginRecords", title: "Plugin records",
      holds: "What each installed plugin was allowed and what Olm built for it", place: .file("~/.olm/state/plugin-records.json")),
    Stored(plugin: olmPlugin, key: "grants", title: "Permissions seen",
      holds: "Which macOS permissions Olm was last found to hold, and a mark that its first run showed them", place: .folder("~/.olm/state/app")),
    Stored(plugin: olmPlugin, key: "launcherMemory", title: "Launcher memory",
      holds: "What the launcher was last used for, and what each search has come to mean, so a list opens and ranks as it was used",
      place: .file("~/.olm/state/launcher-memory.json")),
    Stored(plugin: olmPlugin, key: "appsSeeded", title: "Applications listed",
      holds: "A mark that Olm Settings listed the applications once", place: .file("~/.olm/state/apps-seeded")),
    Stored(plugin: olmPlugin, key: "signing", title: "Signing key",
      holds: "The key Olm.app is signed with on this Mac, made by setup, so macOS keeps trusting a rebuilt Olm",
      place: .folder("~/.olm/state/signing")),
    Stored(plugin: olmPlugin, key: "logs", title: "Logs",
      holds: "What Olm wrote while it ran, for finding faults, menu search's timings among them", place: .folder("~/.olm/log"), shared: true),
    Stored(plugin: olmPlugin, key: "perf", title: "Timing log",
      holds: "How long lists took to draw, for measuring", place: .file("~/.olm/cache/perf.log")),
  ]

  /// The folders under ~/.olm whose entries are each somebody's, looked through for what no
  /// declaration claims. ~/.olm/run is left out, since it holds only what a running Olm makes for itself.
  public static let roots = ["~/.olm/data", "~/.olm/state", "~/.olm/cache", "~/.olm/log"]

  /// The entries of those folders no declaration covers, each as an item of its own, so nothing Olm's
  /// folder holds goes unseen.
  public static func unclaimed(_ declared: [Stored], home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [Stored] {
    let claimed = declared.compactMap { $0.url(home: home)?.standardizedFileURL.path }
    var out: [Stored] = []
    for root in roots {
      let dir = Stored(plugin: "", key: "", title: "", holds: "", place: .folder(root)).url(home: home)!
      // The root itself claimed covers every entry in it.
      if claimed.contains(dir.standardizedFileURL.path) { continue }
      let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
      for name in names.sorted() where !name.hasPrefix(".") {
        let path = dir.appendingPathComponent(name).standardizedFileURL.path
        // Claimed where a declaration is this entry, inside it or holds it.
        if claimed.contains(where: { $0 == path || $0.hasPrefix(path + "/") || path.hasPrefix($0 + "/") }) { continue }
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        let shown = root + "/" + name
        out.append(Stored(plugin: "", key: shown, title: name,
          holds: "No part of Olm.app declares it, so Olm for Hammerspoon, an installed plugin, setup or a build wrote it",
          place: isDir.boolValue ? .folder(shown) : .file(shown), shared: true))
      }
    }
    return out
  }
}

/// Olm's own items in the login keychain, generic passwords under one service, each labelled
/// "service: account" with a comment saying Olm saved it, so Keychain Access shows whose it is.
/// The app that adds an item is the one let read it without a prompt.
public enum OlmKeychain {
  static func base(_ service: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
  }

  /// Saves or replaces one item, true when it is in the keychain.
  @discardableResult
  public static func save(service: String, account: String, secret: String, comment: String) -> Bool {
    var match = base(service)
    match[kSecAttrAccount as String] = account
    let data = Data(secret.utf8)
    let attrs: [String: Any] = [kSecValueData as String: data, kSecAttrLabel as String: "\(service): \(account)",
      kSecAttrComment as String: comment]
    let updated = SecItemUpdate(match as CFDictionary, attrs as CFDictionary)
    if updated == errSecSuccess { return true }
    guard updated == errSecItemNotFound else { return false }
    return SecItemAdd(match.merging(attrs) { $1 } as CFDictionary, nil) == errSecSuccess
  }

  public static func read(service: String, account: String) -> String? {
    var q = base(service)
    q[kSecAttrAccount as String] = account
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  @discardableResult
  public static func remove(service: String, account: String) -> Bool {
    var q = base(service)
    q[kSecAttrAccount as String] = account
    let s = SecItemDelete(q as CFDictionary)
    return s == errSecSuccess || s == errSecItemNotFound
  }

  /// The accounts saved under the service, read from the items' attributes, never their secrets.
  public static func accounts(service: String) -> [String] {
    var q = base(service)
    q[kSecReturnAttributes as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitAll
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let items = out as? [[String: Any]] else { return [] }
    return items.compactMap { $0[kSecAttrAccount as String] as? String }.sorted()
  }

  public static func removeAll(service: String) {
    for account in accounts(service: service) { remove(service: service, account: account) }
  }
}
