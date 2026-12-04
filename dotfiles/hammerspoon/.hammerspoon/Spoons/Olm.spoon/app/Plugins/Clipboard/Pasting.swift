// What a paste out of the history puts on the clipboard, step 6.5d, docs/DESIGN-APP-CLIPBOARD.md.
// The port of lib/paste.lua's writtenFilePaths, manager/media.lua's resolveForPaste and
// manager/finder-target.lua.
//
// A file is pasted from its frozen copy while that copy is there, else from where it was copied,
// and always under the name it was copied with, since a receiving app names the pasted file after
// the path it is handed. A name that differs from the content's own is made real by staging, a hard
// link where it can be, which costs nothing whatever the size, and a copy for a file within the
// frozen limit, in a slot of its own under stage/, the newest twenty slots kept. Pasted into a
// Finder window that already holds the name, it takes Finder's own numbering, report 2.txt, in place
// of Finder's prompt, which dies unanswered after a few seconds and loses the paste. A folder is
// never staged, and a file that cannot be is passed as it is.

import AppKit
import OlmKit

public enum CBPasting {
  /// How many staging slots are kept, media.lua's STAGE_SLOTS.
  public static let slots = 20

  /// What pasting the entry writes, nil where nothing of it is left. folder is where a Finder paste
  /// lands, nil for any other app.
  public static func pasted(_ e: CBEntry, media: CBMedia, folder: String?) -> Pasted? {
    switch e.kind {
    case "image":
      guard let full = e.full, FileManager.default.fileExists(atPath: full) else { return nil }
      return .image(full)
    case "file":
      let paths = filePaths(e, media: media, folder: folder)
      return paths.isEmpty ? nil : .files(paths)
    default:
      return .text(e.text ?? "")
    }
  }

  /// writtenFilePaths, each file's bytes paired with the name it was copied under and resolved.
  public static func filePaths(_ e: CBEntry, media: CBMedia, folder: String?) -> [String] {
    let fm = FileManager.default
    var items: [(content: String, name: String)] = []
    for f in e.files ?? (e.paths ?? []).map({ CBFile(path: $0) }) {
      let content = f.stored.flatMap { fm.fileExists(atPath: $0) ? $0 : nil } ?? (fm.fileExists(atPath: f.path) ? f.path : nil)
      if let content { items.append((content, CBModel.basename(f.path))) }
    }
    return resolve(items, folder: folder, stageDir: media.stageDir, maxCopy: media.limits.maxFileSnapshot)
  }

  /// resolveForPaste, one path per item, a staged one wherever the name had to change.
  public static func resolve(_ items: [(content: String, name: String)], folder: String?, stageDir: URL,
                             maxCopy: Int) -> [String] {
    guard !items.isEmpty else { return [] }
    let fm = FileManager.default
    let existing = folder.map { Set((try? fm.contentsOfDirectory(atPath: $0)) ?? []) }
    var used: Set<String> = []
    var desired: [String] = []
    for item in items {
      var name = item.name
      if used.contains(name) || existing?.contains(name) == true { name = freeName(name, existing ?? [], used) }
      used.insert(name)
      desired.append(name)
    }
    var slot: URL??
    var out: [String] = []
    for (i, item) in items.enumerated() {
      if desired[i] == CBModel.basename(item.content) {
        out.append(item.content)
        continue
      }
      if slot == nil {
        evict(stageDir)
        let dir = stageDir.appendingPathComponent("\(Int(Date().timeIntervalSince1970))-\(Int.random(in: 1...100000))")
        slot = (try? fm.createDirectory(at: dir, withIntermediateDirectories: true)) != nil ? dir : nil
      }
      var staged: String?
      if let dir = slot ?? nil {
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: item.content, isDirectory: &isDir), !isDir.boolValue {
          let dest = dir.appendingPathComponent(desired[i]).path
          let size = (try? fm.attributesOfItem(atPath: item.content)[.size] as? Int) ?? nil
          if (try? fm.linkItem(atPath: item.content, toPath: dest)) != nil {
            staged = dest
          } else if (size ?? 0) <= maxCopy, (try? fm.copyItem(atPath: item.content, toPath: dest)) != nil {
            staged = dest
          }
        }
      }
      out.append(staged ?? item.content)
    }
    return out
  }

  /// media.lua's freeName, the first of name 2.ext, name 3.ext and on that neither the folder nor
  /// this paste holds.
  public static func freeName(_ base: String, _ existing: Set<String>, _ used: Set<String>) -> String {
    var stem = base, ext: String?
    if let dot = base.lastIndex(of: "."), dot != base.startIndex, base.index(after: dot) != base.endIndex {
      stem = String(base[..<dot])
      ext = String(base[base.index(after: dot)...])
    }
    var n = 2
    while true {
      let candidate = ext.map { "\(stem) \(n).\($0)" } ?? "\(stem) \(n)"
      if !existing.contains(candidate), !used.contains(candidate) { return candidate }
      n += 1
    }
  }

  /// The oldest slots past the newest twenty removed, only ever inside the staging folder.
  static func evict(_ stageDir: URL) {
    let fm = FileManager.default
    guard let names = try? fm.contentsOfDirectory(atPath: stageDir.path) else { return }
    let slots = names.compactMap { name -> (URL, Date)? in
      let url = stageDir.appendingPathComponent(name)
      guard let a = try? fm.attributesOfItem(atPath: url.path), a[.type] as? FileAttributeType == .typeDirectory else { return nil }
      return (url, a[.modificationDate] as? Date ?? .distantPast)
    }.sorted { $0.1 < $1.1 }
    for (url, _) in slots.prefix(max(0, slots.count - Self.slots)) where url.deletingLastPathComponent().path == stageDir.path {
      try? fm.removeItem(at: url)
    }
  }

  /// Where a paste lands while Finder is in front, Finder's insertion location, nil for any other
  /// app or no answer within a second. Asked through osascript, off the main thread, so the first
  /// ask raises macOS's Automation prompt for Olm and Finder.
  public static func finderFolder() -> String? {
    guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return nil }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", "tell application \"Finder\" to POSIX path of (insertion location as alias)"]
    let out = Pipe()
    p.standardOutput = out
    p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return nil }
    let deadline = Date().addingTimeInterval(1)
    while p.isRunning, Date() < deadline { usleep(10_000) }
    if p.isRunning {
      p.terminate()
      return nil
    }
    guard p.terminationStatus == 0,
      var path = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty else { return nil }
    while path.count > 1, path.hasSuffix("/") { path.removeLast() }
    return path
  }
}
