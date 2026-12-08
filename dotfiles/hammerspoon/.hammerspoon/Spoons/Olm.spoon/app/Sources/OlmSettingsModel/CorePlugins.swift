// Olm.app's own plugins as Olm Settings lists them, step 8.4b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-SETTINGS.md under 8.4. Each plugin's identity, title, description, the details its
// page shows and its manifest's settings list, written out of the Lua manifests once on 2026-12-08 and
// kept here, so the app's window needs no Lua. While both exist, olm-fixtures holds this list to the
// catalog case of test/fixtures/settings/model.json, which test/settings-record.lua records from every
// plugins/*/manifest.lua, so a description or a setting changed on one side and not the other fails.
// Hammerspoon's four settings lists and Tmux Sessions are Hammerspoon's alone and are not here.

import Foundation

public struct CorePlugin: @unchecked Sendable {
  public var identity: String
  public var title: String
  public var description: String
  public var details: String?
  /// The manifest's settings list, read into declarations by SettingsModel.fromManifest.
  public var settings: [[String: Any]]?

  public init(_ identity: String, _ title: String, _ description: String, details: String? = nil,
    settings: [[String: Any]]? = nil) {
    self.identity = identity
    self.title = title
    self.description = description
    self.details = details
    self.settings = settings
  }
}

public enum CorePlugins {
  /// The plugins only Hammerspoon's Olm has, which the app's window does not list.
  public static let hammerspoonOnly: Set<String> = ["olmchooser", "olmplacement", "olmplugins", "olmtheme", "tmuxSessions"]

  /// Every plugin built into Olm.app, by identity.
  public static var all: [CorePlugin] { [
    CorePlugin("apptoggler", "App Toggler", "Bring an app forward with its key, cycling its windows when it is already in front.",
      settings: [
        ["at": ["mode"], "choices": [["title": "Cycle through windows", "value": "cycle"] as [String: Any], ["title": "Show and hide", "value": "hides"] as [String: Any]], "key": "mode", "keywords": ["hyper", "toggle", "cycle", "hide", "show", "windows", "switch"], "kind": "choice", "section": "applications", "shipped": "cycle", "title": "App Keys"] as [String: Any],
        ["at": ["overrides"], "extra": "catalog", "key": "apps", "keywords": ["app", "toggle", "hyper", "cycle", "hide", "show", "add"], "kind": "apps", "liveWhen": "appCatalog", "section": "applications", "shipped": [Any](), "title": "Applications"] as [String: Any],
      ]),
    CorePlugin("arithmetic", "Arithmetic", "Answer a sum typed into the launcher with a copyable result."),
    CorePlugin("audio", "Audio Devices", "Switch the sound output and input devices."),
    CorePlugin("browserTabs", "Browser Tabs", "Find any open browser tab across your browsers and switch to it."),
    CorePlugin("caffeinate", "Keep Awake", "Keep the Mac awake, indefinitely, for a span or until a time."),
    CorePlugin("capture", "Screen Capture", "Take screenshots and recordings, and copy text read from the screen."),
    CorePlugin("clipboard", "Clipboard History", "Keep a history of what you copy and paste any of it back."),
    CorePlugin("colorPicker", "Color Picker", "Sample a colour anywhere on screen and copy its hex value."),
    CorePlugin("convert", "Convert", "Convert a typed unit or currency amount inside the launcher."),
    CorePlugin("displayProfiles", "Display Profiles", "Keep saved display arrangements applied whenever the same monitors are attached.",
      settings: [
        ["at": ["settleDelay"], "detail": "How long to wait after the displays change before arranging them.", "key": "settleDelay", "keywords": ["wait", "debounce", "monitor", "screen"], "kind": "number", "max": 5, "min": 0.2, "shipped": 1.5, "step": 0.1, "title": "Settle Delay", "unit": "seconds"] as [String: Any],
      ]),
    CorePlugin("dockAutoHide", "Dock", "Turn Dock auto hide on or off and switch its show delay."),
    CorePlugin("emoji", "Emoji & Symbol Picker", "Find an emoji or symbol by name and insert it."),
    CorePlugin("fileSearch", "File Search", "Find a file by name and open, reveal or copy it."),
    CorePlugin("inputsources", "Input Sources", "Switch between the keyboard layouts and input methods enabled on this Mac."),
    CorePlugin("menuSearch", "Menu Search", "Search the front app's menu bar and run any item."),
    CorePlugin("obsidian", "Obsidian", "Search the notes in your Obsidian vaults and open one."),
    CorePlugin("processes", "Local Servers", "Find the dev servers and containers left running and stop them."),
    CorePlugin("speedtest", "Speed Test", "Measure this connection and compare it with its own past readings."),
    CorePlugin("systemsettings", "System Settings", "Open any System Settings pane directly from the launcher."),
    CorePlugin("textCase", "Text Case", "Change the case of the selected text, previewed before it is pasted back."),
    CorePlugin("volume", "Volume", "Set or mute the output volume from a typed level."),
    CorePlugin("vpn", "VPN", "Connect the VPN to a chosen location or disconnect it."),
    CorePlugin("wifi", "Wi-Fi", "Join or leave a Wi-Fi network in range."),
    CorePlugin("windowmanager", "Window Manager", "Move, resize and send the focused window between halves and displays.",
      settings: [
        ["at": ["settings", "gap"], "key": "gap", "keywords": ["margin", "gutter", "spacing", "padding"], "kind": "number", "max": 100, "min": 0, "section": "windows", "shipped": 0, "step": 2, "title": "Gap", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "movePixels"], "key": "movePixels", "keywords": ["nudge", "distance", "arrow"], "kind": "number", "max": 200, "min": 5, "section": "windows", "shipped": 20, "step": 5, "title": "Move step", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "movePixelsHeld"], "key": "movePixelsHeld", "keywords": ["nudge", "repeat", "hold"], "kind": "number", "max": 400, "min": 5, "section": "windows", "shipped": 40, "step": 5, "title": "Move step while held", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "resizePixels"], "key": "resizePixels", "keywords": ["grow", "shrink", "size"], "kind": "number", "max": 200, "min": 5, "section": "windows", "shipped": 30, "step": 5, "title": "Resize step", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "resizePixelsHeld"], "key": "resizePixelsHeld", "keywords": ["grow", "shrink", "repeat", "hold"], "kind": "number", "max": 400, "min": 5, "section": "windows", "shipped": 50, "step": 5, "title": "Resize step while held", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "minWidth"], "key": "minWidth", "keywords": ["minimum", "shrink", "floor"], "kind": "number", "max": 2000, "min": 100, "section": "windows", "shipped": 400, "step": 10, "title": "Smallest width", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "minHeight"], "key": "minHeight", "keywords": ["minimum", "shrink", "floor"], "kind": "number", "max": 2000, "min": 100, "section": "windows", "shipped": 300, "step": 10, "title": "Smallest height", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "maxWidth"], "key": "maxWidth", "keywords": ["largest", "maximum", "default size"], "kind": "number", "max": 8000, "min": 400, "section": "windows", "shipped": 2400, "step": 50, "title": "Default width", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "maxHeight"], "key": "maxHeight", "keywords": ["largest", "maximum", "default size"], "kind": "number", "max": 5000, "min": 300, "section": "windows", "shipped": 1350, "step": 50, "title": "Default height", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "fullHeightMaxWidth"], "key": "fullHeightMaxWidth", "keywords": ["full height", "tall", "column"], "kind": "number", "max": 8000, "min": 400, "section": "windows", "shipped": 2400, "step": 50, "title": "Full height width", "unit": "pixels"] as [String: Any],
        ["at": ["settings", "windowSizing", "holdGrace"], "detail": "How many presses of a held move or resize key use the step before the held step takes over", "key": "holdGrace", "keywords": ["hold", "repeat", "grace", "speed"], "kind": "number", "max": 10, "min": 1, "section": "windows", "shipped": 1, "step": 1, "title": "Small steps before speeding up", "unit": "times"] as [String: Any],
        ["at": ["settings", "windowSizes"], "extra": "catalog", "key": "sizes", "keywords": ["size", "preset", "recording", "small"], "kind": "sizes", "section": "windows", "shipped": [["anchor": "center", "display": "current", "height": 800, "id": "small", "name": "Small", "unit": "points", "width": 700] as [String: Any], ["anchor": "center", "display": "external", "height": 1350, "id": "recording", "name": "Recording", "unit": "points", "width": 2400] as [String: Any]], "title": "Sizes"] as [String: Any],
      ]),
    CorePlugin("windowsize", "Window Size", "Size the focused window to typed dimensions and centre it."),
    CorePlugin("workspaces", "Workspaces", "Snapshot where your windows sit and put them back later.",
      details: "Take a **snapshot** of where your windows sit and keep it as a layout. Applying a layout puts each window back on the display it was on, at the same place and size, so a layout still fits when a different monitor stands in the same spot.\n\nA snapshot records only windows on the current Space. Minimized and full screen windows are left out.\n\nApps that are closed stay closed unless the layout says to open them."),
  ] }
}
