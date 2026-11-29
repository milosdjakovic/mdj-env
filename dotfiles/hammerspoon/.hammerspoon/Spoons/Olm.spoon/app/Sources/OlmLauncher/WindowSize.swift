// Window size, the port of plugins/windowsize, step 6.10c of docs/PLAN-STANDALONE.md. Two whole
// numbers with an x, a capital X or the multiplication sign between them and nothing else in the
// field are a size, and the row says the size that will land, raised to the smallest edge first and
// then trimmed to the screen the focused window is on, as the window manager's exactSizePlan answers.
// The resize itself is the window plan's exactSize, run by the app's WindowRun. Held to
// test/fixtures/windowsize/rows.json, recorded from the plugin by test/typedrows-record.lua.
// plugins/windowsize/init.lua has why the grammar is this narrow.

import Foundation

public enum WindowSize {
  public struct Answer: Sendable, Equatable {
    public var title: String
    public var subtitle: String
    /// The size the action is handed, raised to the smallest edge and never trimmed, since the
    /// action trims against the screen it finds.
    public var width: Double, height: Double
    public init(title: String, subtitle: String, width: Double, height: Double) {
      self.title = title
      self.subtitle = subtitle
      self.width = width
      self.height = height
    }
  }

  /// Lua's %s, ASCII whitespace.
  static func isSpace(_ c: UInt8) -> Bool { c == 32 || (c >= 9 && c <= 13) }
  static func isDigit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }

  /// The width and the height typed, nil for anything that is not a whole pair.
  public static func parse(_ query: String) -> (width: Double, height: Double)? {
    var b = Array(query.utf8)
    while let f = b.first, isSpace(f) { b.removeFirst() }
    while let l = b.last, isSpace(l) { b.removeLast() }
    // The multiplication sign, U+00D7, two bytes, made the letter as the Lua gsub does.
    var q: [UInt8] = []
    var i = 0
    while i < b.count {
      if b[i] == 0xC3, i + 1 < b.count, b[i + 1] == 0x97 {
        q.append(120)
        i += 2
      } else {
        q.append(b[i])
        i += 1
      }
    }
    // ^(%d+)%s*[xX]%s*(%d+)$
    var j = 0
    while j < q.count, isDigit(q[j]) { j += 1 }
    guard j > 0 else { return nil }
    let w = q[0..<j]
    while j < q.count, isSpace(q[j]) { j += 1 }
    guard j < q.count, q[j] == 120 || q[j] == 88 else { return nil }
    j += 1
    while j < q.count, isSpace(q[j]) { j += 1 }
    let start = j
    while j < q.count, isDigit(q[j]) { j += 1 }
    guard j > start, j == q.count else { return nil }
    guard let width = Double(String(decoding: w, as: UTF8.self)),
      let height = Double(String(decoding: q[start..<j], as: UTF8.self)) else { return nil }
    return (width, height)
  }

  /// The row for a query, nil where it is not a size. screen is the visible frame's size of the
  /// focused window's screen, smallest the plugin's smallestEdge, app the covered app's name when it
  /// has a focused window.
  public static func answer(_ query: String, screen: (w: Double, h: Double), smallest: Double, app: String?) -> Answer? {
    guard let (w, h) = parse(query) else { return nil }
    let floored = w < smallest || h < smallest
    let fw = max(w, smallest), fh = max(h, smallest)
    // exactSizePlan, to whole pixels, trimmed to the screen.
    guard fw > 0, fh > 0 else { return nil }
    let fitW = min(fw, screen.w).rounded(.down), fitH = min(fh, screen.h).rounded(.down)
    let clamped = fitW < fw || fitH < fh
    var subtitle = whole(fitW) + " x " + whole(fitH)
    if floored {
      subtitle += ", size limit"
    } else if clamped {
      subtitle += ", display limit"
    }
    return Answer(title: app.map { "Resize " + $0 } ?? "Resize window", subtitle: subtitle, width: fw, height: fh)
  }

  static func whole(_ v: Double) -> String {
    if let i = Int(exactly: v) { return String(i) }
    return String(format: "%.14g", v)
  }
}
