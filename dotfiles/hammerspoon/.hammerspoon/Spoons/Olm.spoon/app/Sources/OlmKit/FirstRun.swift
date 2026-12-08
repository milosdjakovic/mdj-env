// Olm.app's first run, step 9.1 of docs/PLAN-STANDALONE.md: the first launch that finds a permission
// Olm needs missing opens Olm Settings on its Permissions page, which lists each one with a button to
// where macOS gives it and reads them again every second. It happens once on a Mac, marked by a file
// beside grants.json, so a person who chose to go without a permission is not asked at every launch,
// and the page stays one Command and comma away. The kanata driver and daemon are the repository's
// setup, src/setup-kanata.sh, never the app's, since installing them takes an administrator.

import Foundation

public enum FirstRun {
  /// The permissions without which Olm does nothing a person would see, the keys and bringing an app
  /// forward. The others are asked for by the part that uses them.
  public static let needed = ["accessibility", "inputMonitoring"]

  /// Whether this launch opens the Permissions page: never shown before and a needed one missing.
  public static func due(shown: Bool, missing: [String]) -> Bool {
    !shown && missing.contains { needed.contains($0) }
  }

  /// What a launch does, and marks the Mac so it is done once: true when the page should open.
  /// A launch that found every needed permission marks it too, so a later revoke is not a first run.
  public static func check(marker: URL, missing: [String]) -> Bool {
    let shown = FileManager.default.fileExists(atPath: marker.path)
    guard !shown else { return false }
    try? FileManager.default.createDirectory(at: marker.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data(ISO8601DateFormatter().string(from: Date()).utf8).write(to: marker, options: .atomic)
    return due(shown: shown, missing: missing)
  }
}
