// The clipboard in shadow before its flip, step 6.5c, docs/DESIGN-APP-CLIPBOARD.md. While Hammerspoon
// serves the clipboard the app's monitor runs beside it and stores nothing. Each copy the app read is
// matched, a few seconds later, against what Hammerspoon's store holds, and the outcome is one line
// in ~/.olm/log/shadow-clipboard.jsonl, with ~/.olm/log/shadow-clipboard-count.json saying how many
// copies were read and how each came out, so an empty log is read beside the copies it covers.
//
// A text, url or file entry is matched by its dedupe key, an image by its size and a time within a
// few seconds, since an image has no key. The key is never written to the log, only a short hash of
// it, so the log holds no more of what was copied than the history's own titles. The history is read
// and never written or moved, since the file is Hammerspoon's until the flip.
//
// Outcomes. same, the entry Hammerspoon stored reads as the app's does. differs, it stored one whose
// fields differ, each named with both values. stale, an entry with that key is there and was not
// refreshed by this copy, which is what Hammerspoon's own paste or clipboard restore looks like, since
// it hides its writes from its monitor and the app cannot until 6.5d. missing, nothing matches.

import CryptoKit
import Foundation

public final class CBShadow: @unchecked Sendable {
  public struct Counts: Sendable, Equatable {
    public var copies = 0, same = 0, differs = 0, stale = 0, missing = 0, skipped = 0, nothing = 0
  }

  public enum Outcome: Equatable {
    case same
    case differs([String: [String]])
    case stale(Int?)
    case missing
  }

  private let queue = DispatchQueue(label: "local.olm.clipboard.shadow")
  private let logURL: URL?
  private let countURL: URL?
  private let store: CBStore
  private let delays: [Double]
  private var counts = Counts()

  /// log is the folder, ~/.olm/log for the app, nil keeping the counts only, for the check. delays are
  /// the seconds after a copy the history is read, a later one only when an earlier found no match.
  public init(log: URL?, store: CBStore = CBStore(), delays: [Double] = [3, 10]) {
    logURL = log?.appendingPathComponent("shadow-clipboard.jsonl")
    countURL = log?.appendingPathComponent("shadow-clipboard-count.json")
    self.store = store
    self.delays = delays.isEmpty ? [0] : delays
    if let log { try? FileManager.default.createDirectory(at: log, withIntermediateDirectories: true) }
  }

  public var current: Counts { queue.sync { counts } }

  /// A copy the app's monitor read, at the time the app stamped on it.
  public func copied(_ capture: CBCapture, sourceApp: String?, count: Int) {
    switch capture {
    case .skipped(let mark):
      queue.async {
        self.counts.skipped += 1
        self.write(["outcome": "skipped", "mark": mark, "source": sourceApp ?? NSNull(), "count": count])
        self.writeCounts()
      }
    case .nothing(let kind):
      queue.async {
        self.counts.nothing += 1
        self.write(["outcome": "nothing", "kind": kind ?? NSNull(), "source": sourceApp ?? NSNull(), "count": count])
        self.writeCounts()
      }
    case .entry(var e, _):
      e.sourceApp = sourceApp
      let entry = e
      queue.async { self.counts.copies += 1 }
      check(entry, count: count, attempt: 0)
    }
  }

  private func check(_ e: CBEntry, count: Int, attempt: Int) {
    let wait = delays[attempt] - (attempt > 0 ? delays[attempt - 1] : 0)
    queue.asyncAfter(deadline: .now() + max(0, wait)) {
      let outcome: Outcome
      if let history = self.store.peek() {
        outcome = Self.match(e, in: history)
      } else {
        outcome = .missing
      }
      let settled: Bool
      switch outcome {
      case .same, .differs: settled = true
      case .stale, .missing: settled = attempt + 1 >= self.delays.count
      }
      guard settled else { return self.check(e, count: count, attempt: attempt + 1) }
      self.record(e, outcome, count: count)
    }
  }

  /// How a copy the app read compares with the history Hammerspoon's store holds.
  public static func match(_ e: CBEntry, in history: [CBEntry]) -> Outcome {
    let at = e.ts ?? 0
    let found: CBEntry
    if let key = CBModel.key(e) {
      guard let h = history.first(where: { ($0.key ?? CBModel.key($0)) == key }) else { return .missing }
      // A copy refreshes the time of the entry it lands on, so an older one was not this copy's.
      if (h.ts ?? 0) < at - 2 { return .stale(h.ts) }
      found = h
    } else {
      let near = history.filter { $0.kind == e.kind && abs(($0.ts ?? 0) - at) <= 5 }
      guard let h = near.first(where: { $0.w == e.w && $0.h == e.h }) ?? near.first else { return .missing }
      found = h
    }
    var fields: [String: [String]] = [:]
    func compare(_ name: String, _ a: Any?, _ b: Any?) {
      let x = a.map { "\($0)" } ?? "nil", y = b.map { "\($0)" } ?? "nil"
      if x != y { fields[name] = [x, y] }
    }
    compare("kind", e.kind, found.kind)
    compare("title", e.title, found.title)
    compare("preview", e.preview, found.preview)
    compare("w", e.w, found.w)
    compare("h", e.h, found.h)
    // A file or an image is sized by the store, after the reader.
    if e.kind == "text" || e.kind == "url" { compare("size", e.size, found.size) }
    compare("chars", e.chars, found.chars)
    return fields.isEmpty ? .same : .differs(fields)
  }

  /// A short hash of the dedupe key, so two lines can be matched with no copied text in the log.
  public static func keyHash(_ e: CBEntry) -> String? {
    guard let key = CBModel.key(e) else { return nil }
    return SHA256.hash(data: Data(key.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
  }

  // Used on the queue alone.
  private func record(_ e: CBEntry, _ outcome: Outcome, count: Int) {
    var line: [String: Any] = ["kind": e.kind, "title": e.title ?? NSNull(), "size": e.size ?? NSNull(),
      "key": Self.keyHash(e) ?? NSNull(), "source": e.sourceApp ?? NSNull(), "count": count, "ts": e.ts ?? NSNull()]
    if e.kind == "image" { line["w"] = e.w; line["h"] = e.h }
    switch outcome {
    case .same:
      counts.same += 1
      line["outcome"] = "same"
    case .differs(let fields):
      counts.differs += 1
      line["outcome"] = "differs"
      line["fields"] = fields
    case .stale(let ts):
      counts.stale += 1
      line["outcome"] = "stale"
      line["storedTs"] = ts ?? NSNull()
    case .missing:
      counts.missing += 1
      line["outcome"] = "missing"
    }
    write(line)
    writeCounts()
  }

  // Used on the queue alone, since a formatter is not safe across threads.
  private let stamp: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
  }()

  private func write(_ line: [String: Any]) {
    guard let logURL else { return }
    var line = line
    line["at"] = stamp.string(from: Date())
    guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
    data.append(0x0A)
    if let h = try? FileHandle(forWritingTo: logURL) {
      h.seekToEndOfFile()
      h.write(data)
      try? h.close()
    } else {
      try? data.write(to: logURL)
    }
  }

  private func writeCounts() {
    guard let countURL else { return }
    let o: [String: Any] = ["copies": counts.copies, "same": counts.same, "differs": counts.differs, "stale": counts.stale,
      "missing": counts.missing, "skipped": counts.skipped, "nothing": counts.nothing, "updated": stamp.string(from: Date())]
    if let data = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]) {
      try? data.write(to: countURL, options: .atomic)
    }
  }
}
