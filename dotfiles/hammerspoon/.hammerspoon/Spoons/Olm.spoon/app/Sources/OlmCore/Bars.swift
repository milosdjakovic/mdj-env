// The bottom bar a list shows in the app, step 1.4f, docs/DESIGN-APP-LIST-KEYS.md piece 2. The app lays
// out each list's document itself, ListShare, step 8.6c, held to what lib/hints.lua's bottomBarModel
// answers for the tool's context with the person's lists section laid over it, flattened as the swift
// view flattens it for Hammerspoon's panel. So the words and the key caps under the app's list are the
// ones under the Lua list, read through the bar's one reader in Fields.swift. Each action is already
// the verb the app runs, lib/nav.lua's name for it.

import CoreGraphics
import Foundation
@preconcurrency @testable import OlmChooser

/// The bar of each list a plugin the app runs shows, laid out by the app from the plugin's manifest,
/// docs/DESIGN-APP-PLUGINS.md. The same shape as a core list's document.
public enum ExternalBars {
  nonisolated(unsafe) public static var docs: [String: [String: Any]] = [:]
}

/// Step 8.6c, docs/DESIGN-APP-BARS.md. Every list's keys document the app works out itself, by the
/// list's name in lower case, answered by the app's root, the only bars the app reads since step 9.2e7e.
public enum AppBars {
  nonisolated(unsafe) public static var docs: (() -> [String: [String: Any]])?
}

// What the share holds for one tool, the bar, the actions pane's rows and the keys the list's own
// field answers.
struct Bars {
  // A key the open list's field answers, by virtual key code and the modifiers it is pressed with
  // exactly, and the verb it runs, Command and Return Reveal in Finder, Command and ? the info pane.
  struct FieldKey {
    let code: Int64
    let mods: Set<String>
    let verb: String
  }
  // A row of the actions pane, piece three, drawn as the Lua pane draws it, with the verb it runs,
  // the applies gate the source answers over the row the pane opened on, and whether the verb asks
  // first or offers choices, the levels the Lua pane opens.
  struct ActionRow {
    var row: Row
    let verb: String
    let applies: String?
    let confirm: Bool
    let choices: Bool
  }
  var bar: BottomBar?
  // The same bar while the actions pane is open, its Return label empty for the lit row's title.
  var panelBar: BottomBar?
  var actions: [ActionRow] = []
  // Every row of the list with its gate left open, from the app's own document, so a row the share
  // gated off when it was written still has its icon and chord.
  var allActions: [ActionRow] = []
  var fieldKeys: [FieldKey] = []

  // The app's own document for the tool, a symbol named or an emoji drawn by the app, else an external
  // plugin's, else nothing, so the list shows no bar rather than a wrong one and its field answers no
  // key it was not told of.
  static func read(_ tool: String) -> Bars {
    let name = tool.lowercased()
    guard let doc = AppBars.docs?()[name] ?? ExternalBars.docs[name] else { return Bars() }
    func bottomBar(_ d: [String: Any]) -> BottomBar {
      var bar = BottomBar(JSONFields(d))
      if bar.keysImage == nil, bar.keysSymbol == nil, let e = d["keysEmoji"] as? String { bar.keysImage = Stage.emojiImage(e) }
      return bar
    }
    var out = Bars()
    if let bar = doc["bar"] as? [String: Any] { out.bar = bottomBar(bar) }
    if let bar = doc["panelBar"] as? [String: Any] { out.panelBar = bottomBar(bar) }
    func actionRows(_ items: Any?) -> [ActionRow] {
      (items as? [[String: Any]] ?? []).compactMap { item in
        guard let verb = item["action"] as? String else { return nil }
        var row = Row(JSONFields(item))
        if row.image == nil, row.symbol == nil, let e = item["emoji"] as? String { row.image = Stage.emojiImage(e) }
        return ActionRow(row: row, verb: verb, applies: item["applies"] as? String,
          confirm: item["confirm"] as? Bool ?? false, choices: item["choices"] as? Bool ?? false)
      }
    }
    out.actions = actionRows(doc["actions"])
    out.allActions = actionRows(doc["allActions"])
    for item in doc["fieldKeys"] as? [[String: Any]] ?? [] {
      guard let code = (item["code"] as? NSNumber)?.int64Value, let verb = item["verb"] as? String else { continue }
      out.fieldKeys.append(FieldKey(code: code, mods: Set(item["mods"] as? [String] ?? []), verb: verb))
    }
    return out
  }

  // The verb a key down answers, its modifiers compared exactly on the four real ones.
  func verb(code: Int64, flags: CGEventFlags) -> String? {
    var held: Set<String> = []
    if flags.contains(.maskCommand) { held.insert("cmd") }
    if flags.contains(.maskShift) { held.insert("shift") }
    if flags.contains(.maskAlternate) { held.insert("alt") }
    if flags.contains(.maskControl) { held.insert("ctrl") }
    return fieldKeys.first { $0.code == code && $0.mods == held }?.verb
  }
}
