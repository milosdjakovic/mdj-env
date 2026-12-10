// Every manifest's declared icons, written out of Hammerspoon's manifests once on 2026-12-09, step
// 9.2b3c of docs/PLAN-STANDALONE.md, so the launcher's rows wear their icons with no Lua. Generated
// from the icons test/fixtures/launcher/catalog.json records, which olm-fixtures compares this table
// with, so an icon changed in a manifest and not here fails. A spec is read as host/bridge's icons
// method read it, the SF Symbol where one is declared and the emoji otherwise. Olm.app's own
// icons are AppOwn's, laid over these in declared.

import OlmKit
import OlmKeys

public enum CatalogIcons {
  public struct Spec: Sendable, Equatable {
    public let sf: String?
    public let emoji: String?
    public init(sf: String? = nil, emoji: String? = nil) {
      self.sf = sf
      self.emoji = emoji
    }
    public var icon: Icon? { sf.map(Icon.symbol) ?? emoji.map(Icon.emoji) }
  }

  /// The icon an owner's manifest declares under a key, nil for one it does not.
  public static func icon(_ owner: String, _ key: String) -> Icon? { declared[owner]?[key]?.icon }

  /// Each owner's table, a key to its icon.
  public static func table(_ owner: String) -> [String: Icon] {
    (declared[owner] ?? [:]).compactMapValues(\.icon)
  }

  /// Every owner's icons, the recorded ones and Olm.app's own, AppOwn.
  public static let declared: [String: [String: Spec]] = recorded.merging([AppOwn.identity: AppOwn.icons.mapValues {
    Spec(sf: $0["sf"] as? String, emoji: $0["emoji"] as? String)
  }]) { $1 }

  /// The icons recorded from the spoon's manifests alone, which olm-fixtures holds to the catalog fixture.
  public static let recorded: [String: [String: Spec]] = [
    "actionspane": [
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "cancel": Spec(sf: "xmark", emoji: "✖️"),
      "checked": Spec(sf: "checkmark.square", emoji: "☑️"),
      "chosen": Spec(sf: "circle.inset.filled", emoji: "🔘"),
      "keys": Spec(sf: "info.circle", emoji: "ℹ️"),
      "more": Spec(sf: "ellipsis", emoji: "…"),
      "none": Spec(sf: "play", emoji: "▶️"),
      "notChosen": Spec(sf: "circle", emoji: "⚪"),
      "primary": Spec(sf: "play", emoji: "▶️"),
      "says": Spec(sf: "text.alignleft", emoji: "📝"),
      "secondary": Spec(sf: "command", emoji: "⌘"), // kbd-exempt, an icon copied from its manifest, not a key
      "unchecked": Spec(sf: "square", emoji: "⬜"),
    ],
    "arithmetic": [
      "arithmetic": Spec(sf: "plusminus", emoji: "🧮"),
    ],
    "audio": [
      "audio": Spec(sf: "headphones", emoji: "🎧"),
      "input": Spec(sf: "mic", emoji: "🎙️"),
      "output": Spec(sf: "speaker.wave.3", emoji: "🔊"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "browserTabs": [
      "ask": Spec(sf: "lock.open", emoji: "🔓"),
      "browsers": Spec(sf: "macwindow.on.rectangle", emoji: "🗂️"),
      "browsertabs": Spec(sf: "rectangle.stack", emoji: "📑"),
      "none": Spec(sf: "nosign", emoji: "🚫"),
      "permission": Spec(sf: "hand.raised", emoji: "✋"),
      "reading": Spec(sf: "clock", emoji: "⏳"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "caffeinate": [
      "caffeinate": Spec(sf: "cup.and.saucer", emoji: "☕"),
      "clock": Spec(sf: "clock", emoji: "🕒"),
      "duration": Spec(sf: "timer", emoji: "⏳"),
      "error": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
      "hint": Spec(sf: "keyboard", emoji: "⌨️"),
      "off": Spec(sf: "moon.zzz", emoji: "💤"),
      "on": Spec(sf: "sun.max", emoji: "☀️"),
    ],
    "capture": [
      "ocr": Spec(sf: "text.viewfinder", emoji: "🔤"),
      "record": Spec(sf: "video", emoji: "🎥"),
      "screenshot": Spec(sf: "camera", emoji: "📸"),
    ],
    "clipboard": [
      "append": Spec(sf: "plus", emoji: "➕"),
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "clipboard": Spec(sf: "clipboard", emoji: "📋"),
      "copy": Spec(sf: "doc.on.doc", emoji: "📋"),
      "delete": Spec(sf: "trash", emoji: "🗑️"),
      "everything": Spec(sf: "trash", emoji: "🗑️"),
      "hint": Spec(sf: "keyboard", emoji: "⌨️"),
      "older": Spec(sf: "clock.arrow.circlepath", emoji: "🕰️"),
      "pasteNext": Spec(sf: "forward", emoji: "⏩"),
      "queued1": Spec(sf: "1.circle", emoji: "1️⃣"),
      "queued2": Spec(sf: "2.circle", emoji: "2️⃣"),
      "queued3": Spec(sf: "3.circle", emoji: "3️⃣"),
      "queued4": Spec(sf: "4.circle", emoji: "4️⃣"),
      "queued5": Spec(sf: "5.circle", emoji: "5️⃣"),
      "queued6": Spec(sf: "6.circle", emoji: "6️⃣"),
      "queued7": Spec(sf: "7.circle", emoji: "7️⃣"),
      "queued8": Spec(sf: "8.circle", emoji: "8️⃣"),
      "queued9": Spec(sf: "9.circle", emoji: "9️⃣"),
      "queuedMore": Spec(sf: "ellipsis.circle", emoji: "🔟"),
      "sweep": Spec(sf: "wind", emoji: "🧹"),
      "text": Spec(sf: "doc.text", emoji: "📝"),
      "trim": Spec(sf: "scissors", emoji: "✂️"),
      "url": Spec(sf: "link", emoji: "🔗"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "colorPicker": [
      "eyedropper": Spec(sf: "eyedropper", emoji: "🎨"),
    ],
    "convert": [
      "convert": Spec(sf: "arrow.left.arrow.right", emoji: "📐"),
    ],
    "displayProfiles": [
      "apply": Spec(sf: "checkmark.circle", emoji: "✅"),
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "capture": Spec(sf: "plus", emoji: "➕"),
      "delete": Spec(sf: "trash", emoji: "🗑️"),
      "displays": Spec(sf: "rectangle", emoji: "📺"),
      "hint": Spec(sf: "keyboard", emoji: "⌨️"),
      "no": Spec(sf: "arrow.uturn.backward", emoji: "↩️"), // kbd-exempt, an icon copied from its manifest, not a key
      "profile": Spec(sf: "rectangle.on.rectangle", emoji: "🖥️"),
      "reapply": Spec(sf: "arrow.triangle.2.circlepath", emoji: "🔄"),
      "rename": Spec(sf: "pencil", emoji: "✏️"),
      "save": Spec(sf: "square.and.arrow.down", emoji: "💾"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "dockAutoHide": [
      "delay": Spec(sf: "timer", emoji: "⏱️"),
      "dockautohide": Spec(sf: "dock.rectangle", emoji: "🗄️"),
    ],
    "emoji": [
      "copy": Spec(sf: "doc.on.doc", emoji: "📋"),
      "emoji": Spec(sf: "face.smiling", emoji: "😀"),
    ],
    "fileSearch": [
      "bang": Spec(sf: "exclamationmark.circle", emoji: "❗"),
      "blocked": Spec(sf: "nosign", emoji: "🚫"),
      "browse": Spec(sf: "arrow.right.circle", emoji: "📂"),
      "combine": Spec(sf: "puzzlepiece", emoji: "🧩"),
      "copy": Spec(sf: "doc.on.doc", emoji: "📋"),
      "download": Spec(sf: "icloud.and.arrow.down", emoji: "⬇️"),
      "emptyFolder": Spec(sf: "tray", emoji: "📭"),
      "filesearch": Spec(sf: "doc.text.magnifyingglass", emoji: "🗂️"),
      "folder": Spec(sf: "folder", emoji: "📁"),
      "hidden": Spec(sf: "eye.slash", emoji: "👻"),
      "home": Spec(sf: "house.lodge", emoji: "🏠"),
      "keyboard": Spec(sf: "keyboard", emoji: "⌨️"),
      "loading": Spec(sf: "clock", emoji: "⏳"),
      "peek": Spec(sf: "eye", emoji: "👁️"),
      "search": Spec(sf: "magnifyingglass", emoji: "🔍"),
      "searchInside": Spec(sf: "text.magnifyingglass", emoji: "🔎"),
      "shrug": Spec(sf: "questionmark.circle", emoji: "🤷"),
      "tag": Spec(sf: "tag", emoji: "🏷️"),
      "timeout": Spec(sf: "clock", emoji: "⌛"),
      "up": Spec(sf: "arrow.up", emoji: "⬆️"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "inputsources": [
      "inputsources": Spec(sf: "keyboard", emoji: "⌨️"),
      "layout": Spec(sf: "character.textbox", emoji: "🔤"),
      "method": Spec(sf: "character.bubble", emoji: "💬"),
    ],
    "launcher": [
      "aliases": Spec(sf: "tag", emoji: "🏷️"),
      "apps": Spec(sf: "square.grid.2x2", emoji: "🚀"),
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "keys": Spec(sf: "info.circle", emoji: "ℹ️"),
      "launcher": Spec(sf: "paperplane", emoji: "🚀"),
      "lock": Spec(sf: "lock", emoji: "🔒"),
      "settingsPanes": Spec(sf: "gearshape", emoji: "⚙️"),
      "sleep": Spec(sf: "zzz", emoji: "🌙"),
      "windows": Spec(sf: "macwindow", emoji: "🪟"),
    ],
    "menuSearch": [
      "menusearch": Spec(sf: "filemenu.and.selection", emoji: "📋"),
      "reading": Spec(sf: "clock", emoji: "⏳"),
    ],
    "obsidian": [
      "new": Spec(sf: "plus", emoji: "➕"),
      "note": Spec(sf: "doc.text", emoji: "📝"),
      "obsidian": Spec(sf: "diamond", emoji: "💎"),
      "search": Spec(sf: "magnifyingglass", emoji: "🔍"),
    ],
    "olmchooser": [
      "choose": Spec(sf: "checkmark.circle", emoji: "✅"),
      "chooser": Spec(sf: "rectangle.stack", emoji: "🗂️"),
    ],
    "olmplacement": [
      "placement": Spec(sf: "macwindow.and.cursorarrow", emoji: "🪟"),
    ],
    "olmplugins": [
      "plugins": Spec(sf: "puzzlepiece.extension", emoji: "🧩"),
    ],
    "olmtheme": [
      "theme": Spec(sf: "paintpalette", emoji: "🎨"),
    ],
    "processes": [
      "empty": Spec(sf: "nosign", emoji: "🚫"),
      "keep": Spec(sf: "arrow.uturn.backward", emoji: "↩️"), // kbd-exempt, an icon copied from its manifest, not a key
      "processes": Spec(sf: "powerplug", emoji: "🔌"),
      "rescan": Spec(sf: "arrow.triangle.2.circlepath", emoji: "🔄"),
      "sortByLoad": Spec(sf: "flame", emoji: "🔥"),
      "stop": Spec(sf: "xmark.circle", emoji: "🛑"),
      "stopForced": Spec(sf: "xmark.octagon", emoji: "⛔"),
    ],
    "speedtest": [
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "clear": Spec(sf: "trash", emoji: "🗑️"),
      "download": Spec(sf: "arrow.down", emoji: "⬇️"),
      "empty": Spec(sf: "chart.bar", emoji: "📊"),
      "name": Spec(sf: "pencil", emoji: "✏️"),
      "networks": Spec(sf: "globe", emoji: "🌐"),
      "problem": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
      "result": Spec(sf: "chart.line.uptrend.xyaxis", emoji: "📈"),
      "run": Spec(sf: "speedometer", emoji: "📶"),
      "settings": Spec(sf: "gearshape", emoji: "⚙️"),
      "speedtest": Spec(sf: "speedometer", emoji: "📶"),
      "stop": Spec(sf: "nosign", emoji: "🚫"),
      "upload": Spec(sf: "arrow.up", emoji: "⬆️"),
    ],
    "systemsettings": [
      "accessibility": Spec(sf: "accessibility", emoji: "♿"),
      "appearance": Spec(sf: "sun.max", emoji: "🌗"),
      "appleAccount": Spec(sf: "person", emoji: "🍎"),
      "battery": Spec(sf: "battery.0percent", emoji: "🔋"),
      "bluetooth": Spec(sf: "dot.radiowaves.left.and.right", emoji: "📡"),
      "dateTime": Spec(sf: "clock", emoji: "🕐"),
      "desktopDock": Spec(sf: "dock.rectangle", emoji: "🪟"),
      "deviceManagement": Spec(sf: "checklist", emoji: "📋"),
      "displays": Spec(sf: "rectangle", emoji: "🖥️"),
      "family": Spec(sf: "person.3", emoji: "👨‍👩‍👧"),
      "focus": Spec(sf: "scope", emoji: "🎯"),
      "gameCenter": Spec(sf: "gamecontroller", emoji: "🎮"),
      "gameControllers": Spec(sf: "arcade.stick.console", emoji: "🕹️"),
      "general": Spec(sf: "gearshape", emoji: "⚙️"),
      "internetAccounts": Spec(sf: "at", emoji: "📧"),
      "keyboard": Spec(sf: "keyboard", emoji: "⌨️"),
      "language": Spec(sf: "globe.europe.africa", emoji: "🌍"),
      "lockScreen": Spec(sf: "lock", emoji: "🔐"),
      "loginItems": Spec(sf: "power", emoji: "🚀"),
      "menuBar": Spec(sf: "menubar.rectangle", emoji: "📊"),
      "mouse": Spec(sf: "computermouse", emoji: "🖱️"),
      "network": Spec(sf: "globe", emoji: "🌐"),
      "notifications": Spec(sf: "bell", emoji: "🔔"),
      "printers": Spec(sf: "printer", emoji: "🖨️"),
      "privacy": Spec(sf: "hand.raised", emoji: "🛡️"),
      "screenTime": Spec(sf: "clock", emoji: "⏳"),
      "search": Spec(sf: "magnifyingglass", emoji: "🔍"),
      "sharing": Spec(sf: "square.and.arrow.up", emoji: "📡"),
      "siri": Spec(sf: "apple.intelligence", emoji: "🧠"),
      "softwareUpdate": Spec(sf: "arrow.triangle.2.circlepath", emoji: "🔄"),
      "sound": Spec(sf: "speaker.wave.3", emoji: "🔊"),
      "spotlight": Spec(sf: "magnifyingglass", emoji: "🔦"),
      "startupDisk": Spec(sf: "internaldrive", emoji: "💽"),
      "storage": Spec(sf: "externaldrive", emoji: "💾"),
      "systemsettings": Spec(sf: "gearshape", emoji: "⚙️"),
      "timeMachine": Spec(sf: "clock.arrow.circlepath", emoji: "⏰"),
      "touchId": Spec(sf: "touchid", emoji: "👆"),
      "trackpad": Spec(sf: "rectangle.and.hand.point.up.left", emoji: "🖲️"),
      "users": Spec(sf: "person.2", emoji: "👥"),
      "wallpaper": Spec(sf: "mountain.2", emoji: "🖼️"),
      "wifi": Spec(sf: "wifi", emoji: "📶"),
    ],
    "textCase": [
      "apply": Spec(sf: "checkmark.circle", emoji: "✅"),
      "camel": Spec(sf: "curlybraces", emoji: "🐫"),
      "capitalize": Spec(sf: "textformat.abc", emoji: "🔤"),
      "constant": Spec(sf: "megaphone", emoji: "📢"),
      "copy": Spec(sf: "doc.on.doc", emoji: "📋"),
      "dot": Spec(sf: "ellipsis", emoji: "🔹"),
      "kebab": Spec(sf: "minus", emoji: "🍢"),
      "lower": Spec(sf: "characters.lowercase", emoji: "🔡"),
      "none": Spec(sf: "nosign", emoji: "🚫"),
      "pascal": Spec(sf: "curlybraces.square", emoji: "🔺"),
      "sentence": Spec(sf: "text.alignleft", emoji: "✍️"),
      "snake": Spec(sf: "underline", emoji: "🐍"),
      "textcase": Spec(sf: "textformat", emoji: "🔠"),
      "title": Spec(sf: "textformat.size", emoji: "🔤"),
      "toggle": Spec(sf: "arrow.up.arrow.down", emoji: "🔁"),
      "upper": Spec(sf: "characters.uppercase", emoji: "🔠"),
    ],
    "tmuxSessions": [
      "terminal": Spec(sf: "apple.terminal", emoji: "💻"),
      "tmuxsessions": Spec(sf: "terminal", emoji: "🗂️"),
      "window": Spec(sf: "macwindow", emoji: "🪟"),
    ],
    "volume": [
      "loud": Spec(sf: "speaker.wave.3", emoji: "🔊"),
      "muted": Spec(sf: "speaker.slash", emoji: "🔇"),
      "quiet": Spec(sf: "speaker.wave.1", emoji: "🔈"),
      "volume": Spec(sf: "speaker.wave.3", emoji: "🔊"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "vpn": [
      "connect": Spec(sf: "lock", emoji: "🔐"),
      "disconnect": Spec(sf: "lock.open", emoji: "🔓"),
      "loading": Spec(sf: "clock", emoji: "⏳"),
      "settings": Spec(sf: "gearshape", emoji: "⚙️"),
      "vpn": Spec(sf: "globe", emoji: "🌐"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
    ],
    "wifi": [
      "connected": Spec(sf: "wifi", emoji: "📶"),
      "loading": Spec(sf: "clock", emoji: "⏳"),
      "network": Spec(sf: "antenna.radiowaves.left.and.right", emoji: "📡"),
      "off": Spec(sf: "wifi.slash", emoji: "📴"),
      "permission": Spec(sf: "hand.raised", emoji: "✋"),
      "saved": Spec(sf: "star", emoji: "⭐"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
      "wifi": Spec(sf: "wifi", emoji: "📡"),
    ],
    "windowmanager": [
      "windows": Spec(sf: "macwindow", emoji: "🪟"),
    ],
    "windowsize": [
      "windowsize": Spec(sf: "ruler", emoji: "📐"),
    ],
    "workspaces": [
      "app": Spec(sf: "macwindow", emoji: "🪟"),
      "apply": Spec(sf: "macwindow", emoji: "🪟"),
      "apps": Spec(sf: "shippingbox", emoji: "📦"),
      "available": Spec(sf: "rectangle.3.group", emoji: "🗂️"),
      "back": Spec(sf: "chevron.left", emoji: "⬅️"),
      "delete": Spec(sf: "trash", emoji: "🗑️"),
      "hint": Spec(sf: "keyboard", emoji: "⌨️"),
      "include": Spec(sf: "checkmark.circle", emoji: "✅"),
      "new": Spec(sf: "camera", emoji: "📸"),
      "no": Spec(sf: "arrow.uturn.backward", emoji: "↩️"), // kbd-exempt, an icon copied from its manifest, not a key
      "remove": Spec(sf: "nosign", emoji: "🚫"),
      "rename": Spec(sf: "pencil", emoji: "✏️"),
      "save": Spec(sf: "square.and.arrow.down", emoji: "💾"),
      "unavailable": Spec(sf: "rectangle.dashed", emoji: "➖"),
      "update": Spec(sf: "arrow.triangle.2.circlepath", emoji: "🔄"),
      "warn": Spec(sf: "exclamationmark.triangle", emoji: "⚠️"),
      "workspaces": Spec(sf: "rectangle.3.group", emoji: "🪟"),
    ],
  ]
}
