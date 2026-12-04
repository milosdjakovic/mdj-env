// The windows and displays Workspaces reads and places, step 6.4b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-WORKSPACES.md, plugins/workspaces/engine.lua's half that touches the machine. Every
// decision is WSModel's, held to the fixtures, so this file only reads and writes.
//
// - The displays are NSScreen.screens, hs.screen.allScreens()'s order, each by its display id, its
//   uuid, its name and CGDisplayIsBuiltin, its full frame for the roles and for where a window
//   landed, and its visible frame, hs.screen:frame(), for a window's place as a fraction of it, all
//   in the top left space Accessibility uses.
// - A snapshot is every regular running app's Accessibility windows, the current Space's only, as
//   hs.window's are, a window counted when it has a window number, is a standard window and is
//   neither minimised nor full screen, engine.lua's placeable. Its display is the one its frame
//   overlaps most, hs.window:screen()'s. Olm's own two processes are never recorded, WSModel.recordable.
// - A window is placed as WindowRun places one, size, position and size again, then read back.
//
// Accessibility calls wait on the app they ask, so everything runs on a queue of its own, each call
// bounded to a second. What only AppKit answers, the displays and the running apps, is read on the
// main thread in one short hop.

import AppKit
import ApplicationServices
import Foundation

@_silgen_name("_AXUIElementGetWindow")
private func wsWindowID(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

/// One display as Workspaces reads it.
struct WSDisplay: Sendable {
  var screen: WSScreen
  /// hs.screen:frame(), the frame less the menu bar and the Dock, top left.
  var visible: WSRect
}

/// One running application's identity.
struct WSRunning: Sendable {
  var pid: pid_t
  var bundle: String
  var name: String
}

enum WSWindows {
  static let queue = DispatchQueue(label: "local.olm.workspaces.windows")

  // MARK: AppKit, on the main thread

  @MainActor static func displays() -> [WSDisplay] {
    let screens = NSScreen.screens
    guard let primary = screens.first?.frame else { return [] }
    func flip(_ r: NSRect) -> WSRect { WSRect(x: r.origin.x, y: primary.maxY - r.origin.y - r.height, w: r.width, h: r.height) }
    return screens.map { s in
      let number = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
      let display = CGDirectDisplayID(number)
      var uuid: String?
      if let id = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue() { uuid = CFUUIDCreateString(nil, id) as String? }
      return WSDisplay(screen: WSScreen(id: Int(number), uuid: uuid, name: s.localizedName,
        builtin: CGDisplayIsBuiltin(display) != 0, frame: flip(s.frame)), visible: flip(s.visibleFrame))
    }
  }

  /// The regular running apps Workspaces may record, hs.application kind 1, in launch order.
  @MainActor static func running(bundle: String? = nil) -> [WSRunning] {
    NSWorkspace.shared.runningApplications.compactMap { app in
      guard app.activationPolicy == .regular, let b = app.bundleIdentifier, WSModel.recordable(b),
        bundle == nil || bundle == b else { return nil }
      return WSRunning(pid: app.processIdentifier, bundle: b, name: app.localizedName ?? b)
    }
  }

  // MARK: Accessibility, on the queue

  struct Window {
    var element: AXUIElement
    var title: String
    var frame: WSRect
  }

  static func copy(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value
  }

  static func frame(_ window: AXUIElement) -> WSRect? {
    guard let p = copy(window, kAXPositionAttribute), let z = copy(window, kAXSizeAttribute) else { return nil }
    var point = CGPoint.zero, size = CGSize.zero
    guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(z as! AXValue, .cgSize, &size) else { return nil }
    return WSRect(x: point.x, y: point.y, w: size.width, h: size.height)
  }

  /// An app's placeable windows, front to back as Accessibility lists them.
  static func windows(_ pid: pid_t) -> [Window] {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 1.0)
    guard let list = copy(app, kAXWindowsAttribute) as? [AXUIElement] else { return [] }
    var out: [Window] = []
    for w in list {
      AXUIElementSetMessagingTimeout(w, 1.0)
      var id: CGWindowID = 0
      guard wsWindowID(w, &id) == .success, id != 0 else { continue }
      guard (copy(w, kAXSubroleAttribute) as? String) == (kAXStandardWindowSubrole as String) else { continue }
      if (copy(w, kAXMinimizedAttribute) as? Bool) == true { continue }
      if (copy(w, "AXFullScreen") as? Bool) == true { continue }
      guard let f = frame(w) else { continue }
      out.append(Window(element: w, title: copy(w, kAXTitleAttribute) as? String ?? "", frame: f))
    }
    return out
  }

  /// The display a frame overlaps most, by full frame, the first on a tie, none when it overlaps none.
  static func display(of f: WSRect, _ displays: [WSDisplay]) -> WSDisplay? {
    var best: (area: Double, index: Int)?
    for (i, d) in displays.enumerated() {
      let s = d.screen.frame
      let w = min(f.x + f.w, s.x + s.w) - max(f.x, s.x)
      let h = min(f.y + f.h, s.y + s.h) - max(f.y, s.y)
      let area = w > 0 && h > 0 ? w * h : 0
      if area > (best?.area ?? 0) { best = (area, i) }
    }
    return best.map { displays[$0.index] }
  }

  /// Writes a frame as WindowRun does, size, position and size again, and answers the frame it reads
  /// back.
  static func place(_ window: AXUIElement, _ f: WSRect) -> WSRect? {
    var size = CGSize(width: f.w, height: f.h)
    var point = CGPoint(x: f.x, y: f.y)
    if let v = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, v) }
    if let v = AXValueCreate(.cgPoint, &point) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, v) }
    if let v = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, v) }
    return frame(window)
  }

  // MARK: What Workspaces asks

  /// The displays attached now, read on the main thread.
  static func attached() async -> [WSDisplay] {
    await MainActor.run { displays() }
  }

  /// Where every window sits now, engine.lua's snapshot, as the layouts file holds one.
  static func snapshot() async -> WSValue {
    let (displays, apps) = await MainActor.run { (Self.displays(), Self.running()) }
    return await withCheckedContinuation { done in
      queue.async { done.resume(returning: read(displays, apps)) }
    }
  }

  static func read(_ displays: [WSDisplay], _ apps: [WSRunning]) -> WSValue {
    let roles = WSModel.roles(displays.map(\.screen))
    var roleOf: [Int: String] = [:]
    for (role, id) in roles.byRole { roleOf[id] = role }
    var entries: [(bundle: String, name: String, windows: [WSValue])] = []
    var at: [String: Int] = [:]
    for app in apps {
      for w in windows(app.pid) {
        guard let d = display(of: w.frame, displays), let role = roleOf[d.screen.id] else { continue }
        let unit = WSModel.unitRect(w.frame, in: d.visible)
        let window = WSValue.object(["title": .string(w.title), "display": .string(role),
          "unit": .object(["x": .number(unit.x), "y": .number(unit.y), "w": .number(unit.w), "h": .number(unit.h)])])
        if let i = at[app.bundle] {
          entries[i].windows.append(window)
        } else {
          at[app.bundle] = entries.count
          entries.append((app.bundle, app.name, [window]))
        }
      }
    }
    // By name, then bundle, model.lua's sortApps.
    entries.sort { a, b in
      let la = WSModel.lowerBytes(a.name), lb = WSModel.lowerBytes(b.name)
      if la != lb { return WSModel.less(la, lb) }
      return WSModel.less(a.bundle, b.bundle)
    }
    return .object([
      "topology": .object(["internal": .bool(roles.builtIn), "externals": .number(Double(roles.externals))]),
      "apps": .array(entries.map { .object(["bundle": .string($0.bundle), "name": .string($0.name), "windows": .array($0.windows)]) }),
    ])
  }

  /// How long an apply waits for the apps it opened to show their windows, all of them at once.
  static let openWait: TimeInterval = 6

  /// One app of an apply, its running processes and whether the apply opened it.
  struct Work: Sendable {
    var app: WSValue
    var running: [WSRunning]
    var opened = false
  }

  /// Puts a layout's windows back, engine.lua's apply, answering each app it tried. An app that is
  /// not running is opened first while the layout says so, step 6.4e, in the background and every one
  /// at once, and its windows waited for, until each has as many as were recorded or openWait passes.
  static func apply(_ layout: WSValue) async -> [WSApplied] {
    let displays = await attached()
    let opens = WSModel.opensClosed(layout)
    var work: [Work] = []
    var waiting: [Int] = []
    for app in layout["apps"].array ?? [] where !app["excluded"].truthy && WSModel.recordable(app["bundle"].string) {
      let bundle = app["bundle"].string ?? ""
      let now = await MainActor.run { running(bundle: bundle) }
      if now.isEmpty, opens, await MainActor.run(body: { open(bundle) }) { waiting.append(work.count) }
      work.append(Work(app: app, running: now, opened: false))
    }
    for i in waiting { work[i].opened = true }
    let deadline = Date().addingTimeInterval(openWait)
    while !waiting.isEmpty, Date() < deadline {
      try? await Task.sleep(for: .milliseconds(250))
      var still: [Int] = []
      for i in waiting {
        let bundle = work[i].app["bundle"].string ?? ""
        work[i].running = await MainActor.run { running(bundle: bundle) }
        let wanted = max(1, WSModel.recorded(work[i].app).count)
        if await liveCount(work[i].running) < wanted { still.append(i) }
      }
      waiting = still
    }
    let all = work
    return await withCheckedContinuation { done in
      queue.async { done.resume(returning: place(all, displays)) }
    }
  }

  /// Opens an app in the background, false when it is not on this Mac.
  @MainActor static func open(_ bundle: String) -> Bool {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return false }
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = false
    configuration.addsToRecentItems = false
    NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    return true
  }

  /// How many placeable windows an app's processes show now, read on the queue.
  static func liveCount(_ running: [WSRunning]) async -> Int {
    guard !running.isEmpty else { return 0 }
    return await withCheckedContinuation { done in
      queue.async { done.resume(returning: running.reduce(0) { $0 + windows($1.pid).count }) }
    }
  }

  static func place(_ work: [Work], _ displays: [WSDisplay]) -> [WSApplied] {
    let roles = WSModel.roles(displays.map(\.screen))
    let screens = displays.map(\.screen)
    var out: [WSApplied] = []
    for item in work {
      let app = item.app, running = item.running
      let bundle = app["bundle"].string ?? ""
      let recorded = WSModel.recorded(app)
      var placed = 0, missing = 0, refused = 0
      let live = running.flatMap { windows($0.pid) }
      if !running.isEmpty && !live.isEmpty {
        for (r, l) in WSModel.pair(recorded: recorded.map(\.title), live: live.map(\.title)) {
          let rec = recorded[r], win = live[l]
          guard let id = roles.byRole[rec.display], let d = displays.first(where: { $0.screen.id == id }) else {
            missing += 1
            continue
          }
          let wanted = WSModel.fromUnit(rec.unit, in: d.visible)
          if WSModel.sameFrame(win.frame, wanted) {
            placed += 1
          } else if let after = Self.place(win.element, wanted), WSModel.landed(after, wanted: wanted, screens: screens) {
            placed += 1
          } else {
            refused += 1
          }
        }
      }
      let status = WSModel.status(WSCounts(running: !running.isEmpty, live: live.count, placed: placed,
        recorded: recorded.count, missing: missing, refused: refused, opened: item.opened))
      out.append(WSApplied(bundle: bundle, name: app["name"].string ?? bundle, status: status, placed: placed,
        recorded: recorded.count))
    }
    return out
  }
}
