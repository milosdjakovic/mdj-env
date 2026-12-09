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
    /// What the alias directory lists it by, its title and its icon under its owner's manifest, step 9.2c3.
    public let title: String
    public let icon: String?
    public let iconOwner: String
    public init(name: String, aliases: [String], handsTo: String? = nil, title: String = "", icon: String? = nil,
                iconOwner: String? = nil) {
      self.name = name
      self.aliases = aliases
      self.handsTo = handsTo
      self.title = title
      self.icon = icon
      self.iconOwner = iconOwner ?? name
    }
  }

  /// Every scope in the order host/queryscope registers them, which decides a word two claim.
  /// The scopes Hammerspoon has and the app leaves out, step 9.2e2: Tmux Sessions, Hammerspoon's
  /// alone by Milos's call. The fixtures hold the app to the recording less these.
  public static let leftOut: Set<String> = ["tmuxSessions"]

  public static let declared: [Scope] = [
    Scope(name: "audio", aliases: ["au", "audio"], title: "Audio Devices", icon: "audio", iconOwner: "audio"),
    Scope(name: "browserTabs", aliases: ["t", "tabs"], title: "Browser Tabs", icon: "browsertabs", iconOwner: "browserTabs"),
    Scope(name: "caffeinate", aliases: ["k", "awake"], title: "Keep Awake", icon: "caffeinate", iconOwner: "caffeinate"),
    Scope(name: "dockAutoHide", aliases: ["d", "dock"], title: "Dock", icon: "dockautohide", iconOwner: "dockAutoHide"),
    Scope(name: "emoji", aliases: ["e", "em", "emoji"], title: "Emoji & Symbol Picker", icon: "emoji", iconOwner: "emoji"),
    Scope(name: "inputsources", aliases: ["kb", "input"], title: "Input Sources", icon: "inputsources", iconOwner: "inputsources"),
    Scope(name: "menuSearch", aliases: ["m", "menu"], title: "Menu Search", icon: "menusearch", iconOwner: "menuSearch"),
    Scope(name: "obsidian", aliases: ["ob", "obsidian"], title: "Obsidian", icon: "obsidian", iconOwner: "obsidian"),
    Scope(name: "textCase", aliases: ["tc", "case"], title: "Text Case", icon: "textcase", iconOwner: "textCase"),
    Scope(name: "volume", aliases: ["vol"], title: "Volume", icon: "volume", iconOwner: "volume"),
    Scope(name: "vpn", aliases: ["v", "vpn"], title: "VPN", icon: "vpn", iconOwner: "vpn"),
    Scope(name: "wifi", aliases: ["wi", "wifi"], title: "Wi-Fi", icon: "wifi", iconOwner: "wifi"),
    Scope(name: "workspaces", aliases: ["ws", "layout"], title: "Workspaces", icon: "workspaces", iconOwner: "workspaces"),
    Scope(name: "fileSearch", aliases: ["/"], handsTo: "fileSearch", title: "File Search", icon: "filesearch", iconOwner: "fileSearch"),
    Scope(name: "speedtest", aliases: ["st", "speed"], handsTo: "speedtest", title: "Speed Test", icon: "speedtest", iconOwner: "speedtest"),
    Scope(name: "apps", aliases: ["a", "app"], title: "Applications", icon: "apps", iconOwner: "launcher"),
    Scope(name: "windowActions", aliases: ["w", "window"], title: "Window Actions", icon: "windows", iconOwner: "launcher"),
    Scope(name: "aliasDirectory", aliases: ["?"], title: "Aliases", icon: "aliases", iconOwner: "launcher"),
  ]
}
