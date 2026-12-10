// Every message, colour and report the app says, step 8.7 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TOASTS.md, drawn on the app's own toasts, ToastHost. Since step 9.2e7 there is no
// Hammerspoon to hand one to: a colour or report toast the app could not lay out is said as a plain
// message, and one that cannot show at all is written to the log, never dropped silently.
//
// Callable from any thread. The host is set once on the main thread as the app starts.

import AppKit
import OlmCore

enum Messages {
  @MainActor static var host: ToastHost?

  /// A line of text, on the message toast.
  nonisolated static func say(_ text: String) {
    Task { @MainActor in
      if host?.message(text) == true { return }
      NSLog("Olm messages: the message toast could not show, %@", text)
    }
  }

  /// A colour a pick copied, #RRGGBB, on the colour toast.
  nonisolated static func color(_ hex: String) {
    Task { @MainActor in
      if host?.color(hex) == true { return }
      if host?.message(hex) == true { return }
      NSLog("Olm messages: the colour toast could not show, %@", hex)
    }
  }

  /// A titled list, a line per thing an action touched, on the report toast.
  nonisolated static func report(title: String, rows: [ToastLayout.Row]) {
    Task { @MainActor in
      if host?.report(title: title, rows: rows) == true { return }
      if host?.message(title) == true { return }
      NSLog("Olm messages: the report toast could not show, %@", title)
    }
  }
}
