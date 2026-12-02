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
  ]

  /// The owners whose defaults this list holds.
  public static var owners: Set<String> { Set(all.map(\.owner)) }
}
