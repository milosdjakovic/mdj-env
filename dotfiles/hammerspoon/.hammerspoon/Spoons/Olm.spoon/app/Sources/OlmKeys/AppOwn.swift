// Olm.app's own rows and list, which no plugin of the spoon declares, so nothing is recorded for them
// from Lua. Until 2026-12-10 the spoon's bridge module declared them, its manifest the source every
// table below was written out of. The bridge is gone, decisions/olm-standalone.md, and the app holds
// what was its alone here, under its own identity, olmapp. Every public table that is a recording of
// the spoon's, CoreSurfaces, CatalogIcons and CatalogDeclarations, lays this over its recorded part,
// and olm-fixtures holds only the recorded part to the spoon, so a row here never fails a fixture.

public enum AppOwn {
  /// The owner the app's own rows and list are filed under, an action id's first word, olmapp.quit.
  public static let identity = "olmapp"
  /// What an owner name reads as, the key page's and the actions pane's.
  public static let title = "Olm App"

  /// The icons the rows wear, a key to its SF Symbol and emoji.
  public static var icons: [String: [String: Any]] { [
    "quit": ["sf": "xmark.circle", "emoji": "🛑"],
    "settings": ["sf": "gearshape", "emoji": "⚙️"],
  ] }

  /// The list an external plugin's rows are shown in, its actions answered by the app.
  public static let pluginContext = "olmAppPlugin"
  public static var surfaces: [String: [String: Any]] { [
    pluginContext: ["context": pluginContext, "actionsInApp": true,
                    "primary": ["action": "insertSelected", "description": "Open"]],
  ] }

  /// The actions a key may name, olmapp.quit and olmapp.settings, as a manifest's descriptors read.
  public static var descriptors: [String: Any] { [
    "quit": ["description": "Quit Olm App", "when": "inOlmApp"],
    "settings": ["description": "Olm Settings", "when": "inOlmApp"],
  ] }

  /// The launcher rows, as a supplier answers them, in the Olm group, which never reorders by use.
  public static var launcherRows: [[String: Any]] { [
    ["iconOwner": identity, "keywords": "olm.app, stop, exit", "title": "Quit Olm App", "when": "inOlmApp",
     "group": "Olm", "icon": "quit", "item": ["name": "quit", "kind": identity, "owner": identity] as [String: Any]],
    ["iconOwner": identity, "keywords": "preferences, options, configure, theme, placement, chooser, plugins",
     "title": "Olm Settings", "when": "inOlmApp", "group": "Olm", "icon": "settings",
     "item": ["name": "settings", "kind": identity, "owner": identity] as [String: Any]],
  ] }
}
