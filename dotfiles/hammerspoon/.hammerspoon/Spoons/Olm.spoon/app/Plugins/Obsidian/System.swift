// What Obsidian's list reads and does outside itself, step 7.9b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-OBSIDIAN.md, behind a protocol so a check hands in a stand in: the registry, each
// vault's settings, the walk, whether Obsidian runs, and the URL sent.

import AppKit
import Foundation

/// A file the walk found under a vault, its path relative to the vault and its modification time.
public struct OBFile: Sendable, Equatable {
  public var rel: String
  public var mtime: Double
  public init(rel: String, mtime: Double) {
    self.rel = rel
    self.mtime = mtime
  }
}

public protocol OBSystem: Sendable {
  /// Obsidian's registry, obsidian.json decoded, nil when there is none.
  func registry() -> Any?
  /// A vault's .obsidian/app.json decoded, nil when there is none.
  func appSettings(_ vault: String) -> Any?
  /// Whether a path is a directory, following a link as stat does.
  func isDirectory(_ path: String) -> Bool
  /// Every file under a vault the walk looks at, a dot entry and all below it skipped, the Lua walk.
  func files(_ vault: String, walks: (String) -> Bool) -> [OBFile]
  /// Whether Obsidian runs now.
  func running() -> Bool
  /// Launches Obsidian with no document.
  func launch()
  /// Hands a URL to Obsidian.
  func open(_ url: String)
}

/// The real machine.
public struct OBLiveSystem: OBSystem {
  public static let bundle = "md.obsidian"
  let home: String

  public init(home: String = NSHomeDirectory()) { self.home = home }

  static func json(_ path: String) -> Any? {
    guard let data = FileManager.default.contents(atPath: path) else { return nil }
    return try? JSONSerialization.jsonObject(with: data)
  }

  public func registry() -> Any? { Self.json(home + "/Library/Application Support/obsidian/obsidian.json") }

  public func appSettings(_ vault: String) -> Any? { Self.json(vault + "/.obsidian/app.json") }

  static func status(_ path: String) -> (dir: Bool, mtime: Double)? {
    var st = Darwin.stat()
    guard stat(path, &st) == 0 else { return nil }
    let mtime = Double(st.st_mtimespec.tv_sec)
    return ((st.st_mode & S_IFMT) == S_IFDIR, mtime)
  }

  public func isDirectory(_ path: String) -> Bool { Self.status(path)?.dir == true }

  // The walk reads directory entries and their metadata alone, never a file's contents, so it never
  // makes iCloud download an evicted note. A directory reached twice through links is walked once,
  // where the Lua walk would loop.
  public func files(_ vault: String, walks: (String) -> Bool) -> [OBFile] {
    var out: [OBFile] = []
    var seen: Set<String> = []
    func walk(_ dir: String, _ rel: String) {
      let real = (dir as NSString).resolvingSymlinksInPath
      guard seen.insert(real).inserted,
        let entries = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return }
      for entry in entries where walks(entry) {
        let full = dir + "/" + entry
        let childRel = rel.isEmpty ? entry : rel + "/" + entry
        guard let st = Self.status(full) else { continue }
        if st.dir { walk(full, childRel) } else { out.append(OBFile(rel: childRel, mtime: st.mtime)) }
      }
    }
    walk(vault, "")
    return out
  }

  public func running() -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundle).isEmpty
  }

  public func launch() {
    guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundle) else { return }
    NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
  }

  public func open(_ url: String) {
    guard let u = URL(string: url) else { return }
    NSWorkspace.shared.open(u)
  }
}
