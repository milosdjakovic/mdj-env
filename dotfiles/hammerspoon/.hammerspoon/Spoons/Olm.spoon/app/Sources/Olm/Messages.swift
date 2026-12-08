// Every message, colour and report the app says, step 8.7 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TOASTS.md. migration.toml's toastsInApp says whether the app draws them on its own
// toasts, ToastHost, or hands them to Hammerspoon's over the bridge, notify, color and report, as every
// one went until this step. A toast the app could not lay out goes to Hammerspoon's, so no message is
// lost, and one Hammerspoon could not take is written to the app's log.
//
// Callable from any thread. The bridge is set once as the app starts, and the host on the main thread.

import AppKit
import OlmBridge
import OlmCore

enum Messages {
  nonisolated(unsafe) static var bridge: Bridge?
  @MainActor static var host: ToastHost?

  /// Whether the app draws its own toasts, migration.toml's toastsInApp.
  nonisolated static func inApp() -> Bool {
    AppDelegate.configTOML("migration.toml")?["toastsInApp"] as? Bool == true
  }

  /// A line of text, on the message toast.
  nonisolated static func say(_ text: String) {
    Task { @MainActor in
      if inApp(), host?.message(text) == true { return }
      await send("notify", .object(["text": .string(text)]), text)
    }
  }

  /// A colour a pick copied, #RRGGBB, on the colour toast.
  nonisolated static func color(_ hex: String) {
    Task { @MainActor in
      if inApp(), host?.color(hex) == true { return }
      await send("color", .object(["hex": .string(hex)]), hex)
    }
  }

  /// A titled list, a line per thing an action touched, on the report toast.
  nonisolated static func report(title: String, rows: [ToastLayout.Row]) {
    Task { @MainActor in
      if inApp(), host?.report(title: title, rows: rows) == true { return }
      let wire: [JSON] = rows.map { r in
        .object(["bundle": .string(r.bundle ?? ""), "label": .string(r.label), "detail": .string(r.detail), "dim": .bool(r.dim)])
      }
      await send("report", .object(["title": .string(title), "rows": .array(wire)]), title)
    }
  }

  private static func send(_ method: String, _ params: JSON, _ what: String) async {
    guard let bridge else { return NSLog("Olm messages: %@ was not said, no bridge", what) }
    do { _ = try await bridge.request(method, params) } catch {
      NSLog("Olm messages: %@ was not said on Hammerspoon's %@ toast, %@", what, method, String(describing: error))
    }
  }
}
