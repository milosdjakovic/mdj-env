// System Settings panes, run by Olm.app, step 6.11 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-SYSTEM-SETTINGS.md, the work of plugins/systemsettings: opening a pane by its
// x-apple.systempreferences url, a pane key's toggle, and the cursor put in System Settings' own search
// field. Hammerspoon still owns the pane catalog, the launcher's pane rows and the pane keys' rows, and
// hands each of the three here as olm://systemsettings?do= while the app serves systemsettings and runs.
//
// - open(url) navigates System Settings to the pane, launching it if needed, the Lua open.
// - toggle(url) hides System Settings when it is in front with a window and the pane last opened here
//   is this url, and otherwise opens the pane, the Lua paneToggle, so a second press of a pane's key
//   hides it and a press while another pane shows goes to this one.
// - search() brings System Settings forward and polls its accessibility tree for the search field,
//   the Lua focusSearch.

import AppKit
import ApplicationServices

/// What the plugin asks of the Mac, the app's own on a live Mac, a stand-in in olm-fixtures.
public struct SSSystem: Sendable {
  /// Whether System Settings is the app in front with at least one window.
  public var frontWithWindow: @Sendable () async -> Bool
  public var hide: @Sendable () async -> Void
  public var open: @Sendable (URL) async -> Void
  /// Brings System Settings forward, launching it where it does not run.
  public var activate: @Sendable () async -> Void
  /// Puts the cursor in the search field once, true when it found one.
  public var focusField: @Sendable () async -> Bool
  public var sleep: @Sendable (Double) async -> Void

  public init(frontWithWindow: @escaping @Sendable () async -> Bool, hide: @escaping @Sendable () async -> Void,
              open: @escaping @Sendable (URL) async -> Void, activate: @escaping @Sendable () async -> Void,
              focusField: @escaping @Sendable () async -> Bool,
              sleep: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(nanoseconds: UInt64($0 * 1e9)) }) {
    self.frontWithWindow = frontWithWindow
    self.hide = hide
    self.open = open
    self.activate = activate
    self.focusField = focusField
    self.sleep = sleep
  }

  public static let bundle = "com.apple.systempreferences"

  static func running() -> NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first
  }

  /// The app's own, NSWorkspace and the accessibility API, as hs.application and hs.axuielement are.
  public static let live = SSSystem(
    frontWithWindow: {
      await MainActor.run {
        guard let app = running(), app.isActive else { return false }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.5)
        var windows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windows) == .success
        else { return false }
        return ((windows as? [AnyObject])?.count ?? 0) > 0
      }
    },
    hide: { await MainActor.run { _ = running()?.hide() } },
    open: { url in
      await MainActor.run {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open(url, configuration: config) { _, error in
          if let error { NSLog("Olm system settings: %@ did not open, %@", url.absoluteString, "\(error)") }
        }
      }
    },
    activate: {
      await MainActor.run {
        if let app = running() {
          app.unhide()
          app.activate()
        } else if let at = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
          NSWorkspace.shared.openApplication(at: at, configuration: NSWorkspace.OpenConfiguration())
        }
      }
    },
    focusField: {
      guard let pid = await MainActor.run(body: { running()?.processIdentifier }) else { return false }
      let app = AXUIElementCreateApplication(pid)
      AXUIElementSetMessagingTimeout(app, 0.5)
      guard let field = searchField(app, depth: 0) else { return false }
      AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
      return true
    })

  /// The Lua findSearchField: a search field or a text field, depth first, at most fourteen deep, an
  /// element that will not answer skipped.
  static func searchField(_ element: AXUIElement, depth: Int) -> AXUIElement? {
    guard depth <= 14 else { return nil }
    var role: CFTypeRef?
    if AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success,
      let role = role as? String, role == kAXTextFieldRole as String || role == "AXSearchField" {
      return element
    }
    var kids: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &kids) == .success,
      let children = kids as? [AXUIElement] else { return nil }
    for child in children {
      if let found = searchField(child, depth: depth + 1) { return found }
    }
    return nil
  }
}

public actor SystemSettings {
  public static let id = "systemsettings"
  /// The scheme every pane's url shares, the one url this plugin opens.
  public static let scheme = "x-apple.systempreferences:"

  let system: SSSystem
  /// The pane this side last opened, by a key or a row, the Lua _lastPaneURL.
  private(set) var lastPane: String?
  /// The search poll in flight, superseded by the next search.
  private var searching: Task<Void, Never>?

  public init(system: SSSystem = .live) { self.system = system }

  /// A pane's url, nil for anything that is not one, so a link cannot open something else.
  public static func pane(_ text: String?) -> URL? {
    guard let text, text.hasPrefix(scheme), text.count > scheme.count,
      !text.contains(where: { $0.isWhitespace }) else { return nil }
    return URL(string: text)
  }

  public func open(_ url: URL) async {
    lastPane = url.absoluteString
    await system.open(url)
  }

  /// The Lua paneToggle. Answers whether it hid.
  @discardableResult public func toggle(_ url: URL) async -> Bool {
    if lastPane == url.absoluteString, await system.frontWithWindow() {
      await system.hide()
      return true
    }
    await open(url)
    return false
  }

  /// The Lua focusSearch: forward, a quarter second, then a try every 0.15 s, 25 at most.
  public func search() {
    searching?.cancel()
    let system = system
    searching = Task {
      await system.activate()
      await system.sleep(0.25)
      for attempt in 1...25 {
        if Task.isCancelled { return }
        if await system.focusField() { return }
        if attempt < 25 { await system.sleep(0.15) }
      }
    }
  }

  /// The search in flight, for olm-fixtures to wait on.
  public func searchDone() async { await searching?.value }
}
