// The launcher's query scopes, written out of Hammerspoon's host/queryscope once on 2026-12-09, step
// 9.2c1 of docs/PLAN-STANDALONE.md, so the app knows which typed word leads where with no share.
// Generated from test/fixtures/launcher/catalog.json, which olm-fixtures compares this list with. A
// scope's aliases are its shipped ones, the person's in keymap.toml laid over them by name.

public enum CatalogScopes {
  public struct Scope: Sendable, Equatable {
    public let name: String
    public let aliases: [String]
    /// The list a scope hands over to, where it names one, otherwise the scope's own tool.
    public let handsTo: String?
    public init(name: String, aliases: [String], handsTo: String? = nil) {
      self.name = name
      self.aliases = aliases
      self.handsTo = handsTo
    }
  }

  /// Every scope in the order host/queryscope registers them, which decides a word two claim.
  public static let declared: [Scope] = [
    Scope(name: "audio", aliases: ["au", "audio"]),
    Scope(name: "browserTabs", aliases: ["t", "tabs"]),
    Scope(name: "caffeinate", aliases: ["k", "awake"]),
    Scope(name: "dockAutoHide", aliases: ["d", "dock"]),
    Scope(name: "emoji", aliases: ["e", "em", "emoji"]),
    Scope(name: "inputsources", aliases: ["kb", "input"]),
    Scope(name: "menuSearch", aliases: ["m", "menu"]),
    Scope(name: "obsidian", aliases: ["ob", "obsidian"]),
    Scope(name: "textCase", aliases: ["tc", "case"]),
    Scope(name: "tmuxSessions", aliases: ["u", "tmux"]),
    Scope(name: "volume", aliases: ["vol"]),
    Scope(name: "vpn", aliases: ["v", "vpn"]),
    Scope(name: "wifi", aliases: ["wi", "wifi"]),
    Scope(name: "workspaces", aliases: ["ws", "layout"]),
    Scope(name: "fileSearch", aliases: ["/"], handsTo: "fileSearch"),
    Scope(name: "speedtest", aliases: ["st", "speed"], handsTo: "speedtest"),
    Scope(name: "apps", aliases: ["a", "app"]),
    Scope(name: "windowActions", aliases: ["w", "window"]),
    Scope(name: "aliasDirectory", aliases: ["?"]),
  ]
}
