// What the swift chooser's field already reads, step 8.6 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. The chooser engine's own keys, lib/chooser/engine/init.lua's uses, then
// the native field's, lib/chooser/providers/swift/fieldkeys.lua's table, ported so the app hands
// ListKeys.applyLists the same fieldUses the root hands lib/keymap.lua's, and a list chord the
// field already reads is refused with the same words. Held to every key code under every set of
// modifiers in test/fixtures/chooser/fielduses.json.

import Foundation

public enum FieldUses {
  /// The native field's keys, a key code and its modifiers in cmd, alt, ctrl, shift order, to its op.
  static let entries: [(Int, String, String)] = [
    (123, "", "moveLeft"), (124, "", "moveRight"), (123, "alt", "moveWordLeft"), (124, "alt", "moveWordRight"),
    (123, "cmd", "moveToStart"), (124, "cmd", "moveToEnd"), (115, "", "moveToStart"), (119, "", "moveToEnd"),
    (123, "shift", "moveLeftExtend"), (124, "shift", "moveRightExtend"),
    (123, "alt+shift", "moveWordLeftExtend"), (124, "alt+shift", "moveWordRightExtend"),
    (123, "cmd+shift", "moveToStartExtend"), (124, "cmd+shift", "moveToEndExtend"),
    (115, "shift", "moveToStartExtend"), (119, "shift", "moveToEndExtend"),
    (51, "", "deleteBackward"), (117, "", "deleteForward"), (51, "alt", "deleteWordBackward"),
    (117, "alt", "deleteWordForward"), (51, "cmd", "deleteToLineStart"),
    (0, "cmd", "selectAll"), (8, "cmd", "copy"), (7, "cmd", "cut"), (9, "cmd", "paste"),
    (6, "cmd", "undo"), (6, "cmd+shift", "redo"),
    (0, "ctrl", "moveToStart"), (14, "ctrl", "moveToEnd"), (11, "ctrl", "moveLeft"), (3, "ctrl", "moveRight"),
    (2, "ctrl", "deleteForward"), (4, "ctrl", "deleteBackward"), (40, "ctrl", "deleteToLineEnd"),
  ]
  static let digits: Set<Int> = [18, 19, 20, 21, 23, 22, 26, 28, 25]

  /// fieldkeys.lua's resolve.
  public static func fieldOp(_ code: Int, _ mods: Set<String>) -> String? {
    let sig = ["cmd", "alt", "ctrl", "shift"].filter { mods.contains($0) }.joined(separator: "+")
    return entries.first { $0.0 == code && $0.1 == sig }?.2
  }

  /// The engine's uses over the field's table, the words a refusal gives, nil for a key it leaves.
  public static func uses(_ code: Int, _ mods: [String]) -> String? {
    let m = Set(mods)
    if code == 53 { return "Escape closes the list" }
    if code == 36 || code == 76, m.isDisjoint(with: ["shift", "ctrl", "alt", "cmd"]) { return "Return chooses the row" }
    if code == 126 || code == 125 { return "the arrow moves the highlight" }
    if digits.contains(code), m.contains("cmd") { return "Command and a digit choose one of the first nine rows" }
    if let op = fieldOp(code, m) { return "the field's own " + op }
    return nil
  }

  /// The fieldUses applyLists takes, a key name through the key table.
  public static func forKeys(_ keycodes: KeymapReader.Keycodes?) -> (String, [String]) -> String? {
    { key, mods in keycodes?.byName[key].flatMap { uses($0, mods) } }
  }
}
