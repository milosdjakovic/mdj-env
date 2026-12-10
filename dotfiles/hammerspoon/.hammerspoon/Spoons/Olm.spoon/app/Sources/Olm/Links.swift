// A web link handed to Olm as the default browser, docs/DESIGN-BROWSER-SWITCHER.md. Receiving it
// is the app's, and the Browser Switcher plugin the app runs picks the browser. A link no plugin
// takes opens in Safari, which every Mac has, and is logged.
//
// Olm never opens a link through the default browser, since that is Olm, so the fallback names
// Safari's bundle outright.

import AppKit
import OlmKit
import OlmSettings

enum Links {
  static func isWeb(_ url: URL) -> Bool { url.scheme == "http" || url.scheme == "https" }

  /// The app that sent the open, read off the Apple Event being handled, so call it from inside
  /// application(_:open:).
  @MainActor static func sender() -> NSRunningApplication? {
    guard let event = NSAppleEventManager.shared().currentAppleEvent,
      let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value, pid > 0,
      pid != ProcessInfo.processInfo.processIdentifier else { return nil }
    return NSRunningApplication(processIdentifier: pid)
  }

  @MainActor static func fallback(_ url: URL) {
    guard let safari = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari") else {
      NSLog("Olm: a link had nowhere to open, %@", url.absoluteString)
      return
    }
    NSWorkspace.shared.open([url], withApplicationAt: safari, configuration: NSWorkspace.OpenConfiguration())
  }
}
