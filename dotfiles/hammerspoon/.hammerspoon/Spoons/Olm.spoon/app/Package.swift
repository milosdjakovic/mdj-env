// swift-tools-version:6.0
// Olm.app, the app of its own docs/PLAN-STANDALONE.md moves Olm into, built in the layers
// docs/DESIGN-APP.md names, so a dependency the other way does not build. build.sh beside this file
// wraps the executable into a bundle.
//
//   OlmKit       the vocabulary every part speaks and the ListSource every list answers through
//   OlmSearch    the shared search, ported from lib/chooser/match.lua and rank.lua
//   OlmLook      where a chooser stands, ported from the Lua geometry
//   OlmChooser   the swift chooser's own panel, the package beside the Lua side
//   OlmCore      the stage, the searcher, the look and the shadow
//   OlmBridge    the socket Hammerspoon connects to and the lists it serves, step 2.3
//   OlmSettings  the Olm Settings window and the share it draws, docs/DESIGN-APP-SETTINGS.md
//   OlmLauncher  the launcher's catalog built in the app, step 6.1, docs/DESIGN-APP-LAUNCHER.md
//   OlmKeys      the keys heard and resolved against the keymap Hammerspoon compiled, docs/DESIGN-APP-KEYS.md
//   OlmApps      bringing an app forward, focus or cycle, show or hide and placement, step 6.2, docs/DESIGN-APP-APPS.md
//   OlmPlugins   the runner for external plugins, a sandboxed process each, docs/DESIGN-APP-PLUGINS.md
//   plugins      one module each under Plugins/, depending on OlmKit alone, Olm's core plugins
//   Olm          the composition root
//
// The new layers build in Swift 6's language mode, so the compiler checks which thread each piece
// runs on, rule 8 of the plan. The ported search and geometry and the check programs keep Swift 5's,
// since they hold no state across threads and the fixtures pin them.

import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
  name: "OlmApp",
  platforms: [.macOS(.v14)],
  dependencies: [.package(path: "../lib/chooser/providers/swift")],
  targets: [
    .target(name: "OlmKit", path: "Sources/OlmKit"),
    // The app's search, ported from the Lua side one part at a time, each part checked against
    // the shared fixtures by olm-fixtures before the app uses it, step 1.3 of the plan.
    .target(name: "OlmSearch", path: "Sources/OlmSearch", swiftSettings: v5),
    // Where a chooser stands on a screen, ported from the Lua so the app's list stands where the
    // swift chooser's does, test/fixtures/chooser/geometry.json.
    .target(name: "OlmLook", path: "Sources/OlmLook", swiftSettings: v5),
    .target(
      name: "OlmCore",
      dependencies: ["OlmKit", "OlmSearch", "OlmLook", .product(name: "OlmChooser", package: "swift")],
      path: "Sources/OlmCore"
    ),
    // The app's end of the bridge, docs/PROTOCOL-BRIDGE.md, and the launcher Hammerspoon serves over it.
    .target(name: "OlmBridge", dependencies: ["OlmKit", "OlmSearch"], path: "Sources/OlmBridge"),
    // The Olm Settings window, drawn from the share Hammerspoon writes, docs/DESIGN-APP-SETTINGS.md.
    .target(name: "OlmSettings", dependencies: ["OlmApps", "OlmPlugins", "WorkspacesPlugin"], path: "Sources/OlmSettings"),
    // The launcher's catalog built in the app, its typed rows still Hammerspoon's, step 6.1.
    .target(name: "OlmLauncher", dependencies: ["OlmKit", "OlmBridge", "OlmSearch", "OlmKeys"], path: "Sources/OlmLauncher"),
    // Olm's config read by the app itself, the TOML subset of docs/DESIGN-APP-CONFIG.md and the
    // files in ~/.config/olm, step 8.2, held to test/fixtures/config like lib/toml.lua.
    .target(name: "OlmConfig", path: "Sources/OlmConfig"),
    // Olm Settings' pure half, the declarations and their checks ported from lib/settings.lua and held
    // to test/fixtures/settings, step 8.4a, so the app can decide its own settings.
    .target(name: "OlmSettingsModel", dependencies: ["OlmKeys"], path: "Sources/OlmSettingsModel"),
    .target(name: "OlmLookModel", dependencies: ["OlmSettingsModel"], path: "Sources/OlmLookModel"),
    // The keys, heard through a tap and resolved as the Lua leaders resolve them, step 5.1.
    .target(name: "OlmKeys", path: "Sources/OlmKeys"),
    // Bringing an app forward, the first thing the app does to another application, step 6.2.
    .target(name: "OlmApps", path: "Sources/OlmApps"),
    // External plugins, each its own sandboxed process the runner speaks the bridge protocol to,
    // docs/DESIGN-APP-PLUGINS.md, step 4.1.
    .target(name: "OlmPlugins", dependencies: ["OlmKit", "OlmBridge"], path: "Sources/OlmPlugins"),
    // File search, the first native plugin. Its grammar and its index are its own.
    .target(name: "FileSearchPlugin", dependencies: ["OlmKit", "OlmConfig"], path: "Plugins/FileSearch"),
    // Browser Switcher, a core plugin since 2026-11-28, its declarations beside it for Olm Settings.
    .target(name: "BrowserSwitcherPlugin", dependencies: ["OlmKit"], path: "Plugins/BrowserSwitcher",
      exclude: ["olm-plugin.json", "README.md"]),
    // Keep Awake, a core list since step 4.4, the port of plugins/caffeinate.
    .target(name: "KeepAwakePlugin", dependencies: ["OlmKit"], path: "Plugins/KeepAwake"),
    // Menu Search, a core list with a streamed read, the port of plugins/menusearch,
    // docs/DESIGN-APP-MENU-SEARCH.md.
    .target(name: "MenuSearchPlugin", dependencies: ["OlmKit", "OlmKeys"], path: "Plugins/MenuSearch"),
    // Workspaces, a core list that takes and applies window layouts, the port of plugins/workspaces,
    // docs/DESIGN-APP-WORKSPACES.md.
    .target(name: "WorkspacesPlugin", dependencies: ["OlmKit"], path: "Plugins/Workspaces"),
    // Clipboard History, the port of plugins/clipboard, docs/DESIGN-APP-CLIPBOARD.md. Its pure half,
    // step 6.5a, the store and the media, 6.5b, the readers and the monitor in shadow, 6.5c, and the
    // list, its preview pane and the paste, 6.5d.
    .target(name: "ClipboardPlugin", dependencies: ["OlmKit"], path: "Plugins/Clipboard"),
    // Emoji, the port of plugins/emoji, docs/DESIGN-APP-EMOJI.md. Its pure half and the reader of
    // data.lua, step 6.6a, and its list, its pick memory and its paste, step 6.6c.
    .target(name: "EmojiPlugin", dependencies: ["OlmKit"], path: "Plugins/Emoji"),
    // Input Sources, the port of plugins/inputsources, docs/DESIGN-APP-INPUT-SOURCES.md. Its pure half
    // and lib/recency's order, step 6.8a, and the list over Text Input Sources, step 6.8c.
    .target(name: "InputSourcesPlugin", dependencies: ["OlmKit"], path: "Plugins/InputSources",
      linkerSettings: [.linkedFramework("Carbon")]),
    // Text Case, the port of plugins/textcase, docs/DESIGN-APP-TEXT-CASE.md. Its pure half, step 6.9a,
    // and its list over the selection, step 6.9c.
    .target(name: "TextCasePlugin", dependencies: ["OlmKit"], path: "Plugins/TextCase"),
    // System Settings panes, the work of plugins/systemsettings, docs/DESIGN-APP-SYSTEM-SETTINGS.md,
    // step 6.11: opening a pane, a pane key's toggle and the search field.
    .target(name: "SystemSettingsPlugin", path: "Plugins/SystemSettings"),
    // Display Profiles, the port of plugins/displayprofiles, docs/DESIGN-APP-DISPLAY-PROFILES.md, step 7.1,
    // its pure half first, 7.1a, then the display reads in shadow, 7.1b, and
    // its list, its store and its engine, 7.1c, the apply held until the app serves the tool.
    .target(name: "DisplayProfilesPlugin", dependencies: ["OlmKit", "OlmConfig"], path: "Plugins/DisplayProfiles"),
    // VPN, the port of plugins/vpn, docs/DESIGN-APP-VPN.md, step 7.3, its pure half first, 7.3a, and
    // its list, the CLIs run with arguments and the state it shares with Hammerspoon, 7.3c.
    .target(name: "VpnPlugin", dependencies: ["OlmKit"], path: "Plugins/Vpn"),
    // Wi-Fi, the port of plugins/wifi, docs/DESIGN-APP-WIFI.md, step 7.4, its pure half first, 7.4a,
    // Olm.app's own Location Services grant, 7.4b, and the list, 7.4c.
    .target(name: "WifiPlugin", dependencies: ["OlmKit"], path: "Plugins/Wifi"),
    // Audio Devices and Volume, step 7.5 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md.
    .target(name: "AudioPlugin", dependencies: ["OlmKit"], path: "Plugins/Audio"),
    .target(name: "VolumePlugin", dependencies: ["OlmKit", "AudioPlugin"], path: "Plugins/Volume"),
    // Dock, step 7.6 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DOCK.md.
    .target(name: "DockPlugin", dependencies: ["OlmKit"], path: "Plugins/Dock"),
    // Screen Capture, step 7.11 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CAPTURE.md.
    .target(name: "CapturePlugin", path: "Plugins/Capture"),
    .target(name: "ColorPickerPlugin", path: "Plugins/ColorPicker"),
    .target(name: "SpeedTestPlugin", dependencies: ["OlmKit"], path: "Plugins/SpeedTest"),
    .target(name: "ProcessesPlugin", dependencies: ["OlmKit", "OlmConfig"], path: "Plugins/Processes"),
    .target(name: "ObsidianPlugin", dependencies: ["OlmKit"], path: "Plugins/Obsidian"),
    .target(name: "TmuxSessionsPlugin", dependencies: ["OlmKit"], path: "Plugins/TmuxSessions"),
    .target(name: "BrowserTabsPlugin", dependencies: ["OlmKit"], path: "Plugins/BrowserTabs"),
    .executableTarget(
      name: "Olm",
      dependencies: ["OlmKit", "OlmCore", "OlmBridge", "OlmSettings", "OlmKeys", "OlmLauncher", "OlmApps", "OlmPlugins", "OlmConfig",
        "FileSearchPlugin", "BrowserSwitcherPlugin", "KeepAwakePlugin", "MenuSearchPlugin", "ClipboardPlugin", "EmojiPlugin",
        "InputSourcesPlugin", "TextCasePlugin", "SystemSettingsPlugin", "DisplayProfilesPlugin", "VpnPlugin", "WifiPlugin",
        "AudioPlugin", "VolumePlugin", "DockPlugin", "SpeedTestPlugin", "ProcessesPlugin", "ObsidianPlugin", "TmuxSessionsPlugin", "BrowserTabsPlugin", "CapturePlugin", "ColorPickerPlugin", "OlmSettingsModel", "OlmLookModel"],
      path: "Sources/Olm"
    ),
    .executableTarget(name: "olm-fixtures", dependencies: ["OlmKit", "OlmSearch", "OlmLook", "OlmCore", "FileSearchPlugin", "OlmApps",
      "KeepAwakePlugin", "MenuSearchPlugin", "WorkspacesPlugin", "ClipboardPlugin", "EmojiPlugin", "InputSourcesPlugin", "TextCasePlugin", "SystemSettingsPlugin", "DisplayProfilesPlugin", "VpnPlugin", "WifiPlugin", "AudioPlugin", "VolumePlugin", "DockPlugin", "SpeedTestPlugin", "ProcessesPlugin", "ObsidianPlugin", "TmuxSessionsPlugin", "BrowserTabsPlugin", "CapturePlugin", "ColorPickerPlugin", "OlmLauncher", "OlmConfig", "OlmKeys", "OlmSettingsModel", "OlmLookModel", "OlmBridge"],
      path: "Sources/olm-fixtures", swiftSettings: v5),
    // The bridge checked over a socket of its own, a fake Hammerspoon answering it.
    .executableTarget(name: "olm-bridge-check", dependencies: ["OlmKit", "OlmCore", "OlmBridge", "OlmSettings"],
      path: "Sources/olm-bridge-check", swiftSettings: v5),
    // The launcher's catalog checked against host/launcher's order, step 6.1.
    .executableTarget(name: "olm-launcher-check", dependencies: ["OlmKit", "OlmBridge", "OlmLauncher", "OlmKeys"],
      path: "Sources/olm-launcher-check", swiftSettings: v5),
    // The keys' resolver checked against the Lua leader's rules, step 5.1.
    .executableTarget(name: "olm-keys-check", dependencies: ["OlmKeys", "OlmConfig"], path: "Sources/olm-keys-check", swiftSettings: v5),
    // Bringing an app forward checked against the toggler's rules and geometry, step 6.2.
    .executableTarget(name: "olm-apps-check", dependencies: ["OlmApps", "OlmSettings", "OlmPlugins"], path: "Sources/olm-apps-check", swiftSettings: v5),
    // The runner checked against a plugin that misbehaves on purpose, step 4.1.
    .executableTarget(name: "olm-plugin-check", dependencies: ["OlmKit", "OlmBridge", "OlmPlugins"],
      path: "Sources/olm-plugin-check", swiftSettings: v5),
    // The olm command, shipped inside the app, docs/DESIGN-APP-PLUGINS.md The olm command.
    .executableTarget(name: "olm-cli", dependencies: ["OlmKit", "OlmBridge", "OlmPlugins", "OlmCore"],
      path: "Sources/olm-cli", swiftSettings: v5),
    .executableTarget(name: "olm-index-check", dependencies: ["OlmKit", "OlmLook", "OlmCore", "FileSearchPlugin"],
      path: "Sources/olm-index-check", swiftSettings: v5),
  ]
)
