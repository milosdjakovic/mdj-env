// The keys Olm.app's own plugins ship, step 8.3b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-KEYMAP.md.
// The Lua manifests suggest the same keys in their defaults.bindings and the descriptors answer the
// repeat and the gate, so while both exist olm-fixtures holds this list to the rows lib/keymap.lua's
// build recorded in every test/fixtures/keys/keymap-fixture*.json, owner, action, key, role, repeat,
// gate and description alike, and a default changed on one side and not the other fails there. The
// app's own keymap is this list with keymap.toml laid over it, 8.3c. An app key has no default, since
// every one is a line in the machine's apps.toml.

import Foundation

public enum AppKeyDefaults {
  /// One default key, a chord on a role's leader with no modifiers of its own, a catch all as every
  /// default stating none is.
  public struct Binding: Equatable, Sendable {
    public var owner: String
    public var action: String
    /// The key as the keycode table spells it.
    public var key: String
    /// app, window or list, the role whose leader the key rides.
    public var role: String
    public var description: String
    public var repeats: Bool = false
    /// The gate, a predicate's name, nil for a key always live.
    public var when: String?
    /// Modifiers of its own, sorted, for a plain combination with no role.
    public var mods: [String] = []
    /// Whether it runs only once its leader is released, capture's, lib/leader.lua's afterRelease.
    public var afterRelease = false
    /// The id a keymap.toml entry names it by.
    public var id: String { owner + "." + action }
  }

  static func window(_ action: String, _ key: String, _ description: String, repeats: Bool = false,
    when: String? = nil) -> Binding {
    Binding(owner: "windowmanager", action: action, key: key, role: "window", description: description,
      repeats: repeats, when: when)
  }

  static func open(_ owner: String, _ key: String, _ description: String) -> Binding {
    Binding(owner: owner, action: "open", key: key, role: "app", description: description)
  }

  /// Every default key of a plugin the app has, in the order the Lua manifests list them.
  public static let all: [Binding] = [
    open("launcher", "space", "Launcher"),
    Binding(owner: "launcher", action: "lock", key: "§", role: "app", description: "Lock Screen"),
    open("fileSearch", ";", "File Search"),
    open("menuSearch", "e", "Menu Search"),
    open("caffeinate", "k", "Keep Awake"),
    window("previousDisplay", ",", "Previous Display", when: "multipleDisplays"),
    window("nextDisplay", ".", "Next Display", when: "multipleDisplays"),
    window("leftHalf", "left", "Left Half"),
    window("rightHalf", "right", "Right Half"),
    window("fullHeight", "up", "Full Height"),
    window("reasonableSize", "down", "Reasonable Size"),
    window("maximize", "return", "Maximize"),
    window("smallSize", "z", "Small"),
    window("increaseSize", "=", "Increase Size", repeats: true),
    window("decreaseSize", "-", "Decrease Size", repeats: true),
    window("moveLeft", "a", "Move Left", repeats: true),
    window("moveRight", "d", "Move Right", repeats: true),
    window("moveUp", "w", "Move Up", repeats: true),
    window("moveDown", "s", "Move Down", repeats: true),
    window("center", "c", "Center"),
    window("hideAllExceptFocused", "h", "Hide All Except Focused"),
    // The served tools' keys the app binds itself since step 9.2d2, run by the olm:// URL Hammerspoon's
    // key sent, CatalogRun.keyURL.
    open("browserTabs", "w", "Browser Tabs"),
    Binding(owner: "capture", action: "ocrArea", key: "2", role: "app", description: "OCR", afterRelease: true),
    Binding(owner: "capture", action: "captureArea", key: "3", role: "app", description: "Screenshot", afterRelease: true),
    Binding(owner: "capture", action: "captureAreaClipboard", key: "4", role: "app", description: "Screenshot to Clipboard",
      afterRelease: true),
    Binding(owner: "capture", action: "recordArea", key: "5", role: "app", description: "Record Screen", afterRelease: true),
    open("clipboard", "x", "Clipboard History"),
    Binding(owner: "clipboard", action: "appendCopy", key: "c", role: "", description: "Append Copy", mods: ["alt", "ctrl"]),
    Binding(owner: "clipboard", action: "pasteNext", key: "v", role: "", description: "Paste Next", mods: ["alt", "ctrl"]),
    open("colorPicker", "1", "Color Picker"),
    open("emoji", "j", "Emoji & Symbol Picker"),
    open("vpn", "p", "VPN"),
    // The Globe key's cycle of input sources, the app's own list stepped by each press, step 9.2d3.
    Binding(owner: "inputsources", action: "cycle", key: "globe", role: "", description: "Cycle Input Sources"),
  ]

  /// Owners with no default key whose keymap.toml keys the app may still bind, step 9.2d2: a System
  /// Settings pane, systemsettings.General on Hyper and comma.
  public static let keymapOnly: Set<String> = ["systemsettings"]

  /// Whether a row of this owner is among the app's own keys.
  public static func binds(_ owner: String) -> Bool { owners.contains(owner) || keymapOnly.contains(owner) }

  /// The owners whose defaults this list holds.
  public static var owners: Set<String> { Set(all.map(\.owner)) }

  /// The default keys of the plugins whose keys Hammerspoon still binds for the app, step 8.4d, listed
  /// on each plugin's Shortcuts card in Olm Settings and never bound by the app. A role of "" is a
  /// plain combination, its modifiers its own, and a description of "" is none. olm-fixtures holds
  /// them to the same recorded builds as all.
  public static let listed: [Binding] = [
    Binding(owner: "apptoggler", action: "Finder", key: "f", role: "app", description: ""),
    open("tmuxSessions", "u", "Tmux Sessions"),
  ]

  /// The owners listed holds.
  public static var listedOwners: Set<String> { Set(listed.map(\.owner)) }
}
