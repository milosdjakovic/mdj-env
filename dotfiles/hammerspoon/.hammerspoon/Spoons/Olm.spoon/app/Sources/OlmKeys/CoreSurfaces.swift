// Every list's surface block, its owner, the owners' icons and Olm's own list keys, step 8.6b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. Each manifest's surface declaration, keyed by its context name, and
// lib/keymap.lua's listDefaults, written out of a recorded root run once on 2026-12-08 and kept here,
// so the app lays out every list's keys with no Lua. Olm.app's own list, rows and icons are AppOwn's,
// laid over these at the accessors. While both exist, olm-fixtures holds this data
// to the surface.context cases of test/fixtures/keys/surfaces.json, which test/fixtures-record.sh
// records from the root, so a block changed in a manifest and not here fails.

import Foundation

public enum CoreSurfaces {
  /// A context name to its manifest's surface block, Olm.app's own list laid over them, AppOwn.
  public static var surfaces: [String: [String: Any]] { parsed.surfaces.merging(AppOwn.surfaces) { $1 } }
  /// Olm's own all layer, a shared verb to the key or keys it sits on.
  public static var listDefaults: [String: Any] { parsed.listDefaults }
  /// A context name to the plugin that owns it, root/compose.lua's contextOwners, and Olm.app's own.
  public static var owners: [String: String] { parsed.owners.merging([AppOwn.pluginContext: AppOwn.identity]) { $1 } }
  /// A plugin to the icons its manifest declares, a key to its spec, sf and emoji, the actions pane's
  /// own among them, and Olm.app's own.
  public static var icons: [String: [String: [String: Any]]] { parsed.icons.merging([AppOwn.identity: AppOwn.icons]) { $1 } }
  /// Every plugin in plan order with its identity, the tools in registration order and each owner's
  /// cheatSheetOrder, what a leader's sheet orders its rows by, step 8.6d2, Olm.app's own last.
  public static var sheetPlan: [String: Any] {
    var plan = sheetPlanDoc
    var descriptors = plan["descriptors"] as? [String: Any] ?? [:]
    descriptors[AppOwn.identity] = AppOwn.descriptors
    plan["descriptors"] = descriptors
    plan["order"] = (plan["order"] as? [Any] ?? []) + [["directory": AppOwn.identity, "identity": AppOwn.identity]]
    return plan
  }

  /// What was recorded from the spoon alone, without Olm.app's own, which olm-fixtures holds to
  /// test/fixtures/keys/surfacedata.json and the plan test/sheets-record.lua writes.
  public static var recordedOwners: [String: String] { parsed.owners }
  public static var recordedIcons: [String: [String: [String: Any]]] { parsed.icons }
  public static var recordedSheetPlan: [String: Any] { sheetPlanDoc }

  nonisolated(unsafe) static let sheetPlanDoc: [String: Any] = {
    ((try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any])?["sheetPlan"] as? [String: Any] ?? [:]
  }()

  nonisolated(unsafe) static let parsed: (surfaces: [String: [String: Any]], listDefaults: [String: Any],
    owners: [String: String], icons: [String: [String: [String: Any]]]) = {
    let doc = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any] ?? [:]
    return (doc["surfaces"] as? [String: [String: Any]] ?? [:], doc["listDefaults"] as? [String: Any] ?? [:],
      doc["owners"] as? [String: String] ?? [:], doc["icons"] as? [String: [String: [String: Any]]] ?? [:])
  }()

  // Written with every character past ASCII escaped, so an emoji spec reads as no key glyph.
  static let json = #"""
{
 "icons": {
  "actionspane": {
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "cancel": {
    "emoji": "\u2716\ufe0f",
    "sf": "xmark"
   },
   "checked": {
    "emoji": "\u2611\ufe0f",
    "sf": "checkmark.square"
   },
   "chosen": {
    "emoji": "\ud83d\udd18",
    "sf": "circle.inset.filled"
   },
   "keys": {
    "emoji": "\u2139\ufe0f",
    "sf": "info.circle"
   },
   "more": {
    "emoji": "\u2026",
    "sf": "ellipsis"
   },
   "none": {
    "emoji": "\u25b6\ufe0f",
    "sf": "play"
   },
   "notChosen": {
    "emoji": "\u26aa",
    "sf": "circle"
   },
   "primary": {
    "emoji": "\u25b6\ufe0f",
    "sf": "play"
   },
   "says": {
    "emoji": "\ud83d\udcdd",
    "sf": "text.alignleft"
   },
   "secondary": {
    "emoji": "\u2318",
    "sf": "command"
   },
   "unchecked": {
    "emoji": "\u2b1c",
    "sf": "square"
   }
  },
  "audio": {
   "audio": {
    "emoji": "\ud83c\udfa7",
    "sf": "headphones"
   },
   "input": {
    "emoji": "\ud83c\udf99\ufe0f",
    "sf": "mic"
   },
   "output": {
    "emoji": "\ud83d\udd0a",
    "sf": "speaker.wave.3"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "browsertabs": {
   "ask": {
    "emoji": "\ud83d\udd13",
    "sf": "lock.open"
   },
   "browsers": {
    "emoji": "\ud83d\uddc2\ufe0f",
    "sf": "macwindow.on.rectangle"
   },
   "browsertabs": {
    "emoji": "\ud83d\udcd1",
    "sf": "rectangle.stack"
   },
   "none": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "permission": {
    "emoji": "\u270b",
    "sf": "hand.raised"
   },
   "reading": {
    "emoji": "\u23f3",
    "sf": "clock"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "caffeinate": {
   "caffeinate": {
    "emoji": "\u2615",
    "sf": "cup.and.saucer"
   },
   "clock": {
    "emoji": "\ud83d\udd52",
    "sf": "clock"
   },
   "duration": {
    "emoji": "\u23f3",
    "sf": "timer"
   },
   "error": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   },
   "hint": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "off": {
    "emoji": "\ud83d\udca4",
    "sf": "moon.zzz"
   },
   "on": {
    "emoji": "\u2600\ufe0f",
    "sf": "sun.max"
   }
  },
  "clipboard": {
   "append": {
    "emoji": "\u2795",
    "sf": "plus"
   },
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "clipboard": {
    "emoji": "\ud83d\udccb",
    "sf": "clipboard"
   },
   "copy": {
    "emoji": "\ud83d\udccb",
    "sf": "doc.on.doc"
   },
   "delete": {
    "emoji": "\ud83d\uddd1\ufe0f",
    "sf": "trash"
   },
   "everything": {
    "emoji": "\ud83d\uddd1\ufe0f",
    "sf": "trash"
   },
   "hint": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "older": {
    "emoji": "\ud83d\udd70\ufe0f",
    "sf": "clock.arrow.circlepath"
   },
   "pasteNext": {
    "emoji": "\u23e9",
    "sf": "forward"
   },
   "queued1": {
    "emoji": "1\ufe0f\u20e3",
    "sf": "1.circle"
   },
   "queued2": {
    "emoji": "2\ufe0f\u20e3",
    "sf": "2.circle"
   },
   "queued3": {
    "emoji": "3\ufe0f\u20e3",
    "sf": "3.circle"
   },
   "queued4": {
    "emoji": "4\ufe0f\u20e3",
    "sf": "4.circle"
   },
   "queued5": {
    "emoji": "5\ufe0f\u20e3",
    "sf": "5.circle"
   },
   "queued6": {
    "emoji": "6\ufe0f\u20e3",
    "sf": "6.circle"
   },
   "queued7": {
    "emoji": "7\ufe0f\u20e3",
    "sf": "7.circle"
   },
   "queued8": {
    "emoji": "8\ufe0f\u20e3",
    "sf": "8.circle"
   },
   "queued9": {
    "emoji": "9\ufe0f\u20e3",
    "sf": "9.circle"
   },
   "queuedMore": {
    "emoji": "\ud83d\udd1f",
    "sf": "ellipsis.circle"
   },
   "sweep": {
    "emoji": "\ud83e\uddf9",
    "sf": "wind"
   },
   "text": {
    "emoji": "\ud83d\udcdd",
    "sf": "doc.text"
   },
   "trim": {
    "emoji": "\u2702\ufe0f",
    "sf": "scissors"
   },
   "url": {
    "emoji": "\ud83d\udd17",
    "sf": "link"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "displayprofiles": {
   "apply": {
    "emoji": "\u2705",
    "sf": "checkmark.circle"
   },
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "capture": {
    "emoji": "\u2795",
    "sf": "plus"
   },
   "delete": {
    "emoji": "\ud83d\uddd1\ufe0f",
    "sf": "trash"
   },
   "displays": {
    "emoji": "\ud83d\udcfa",
    "sf": "rectangle"
   },
   "hint": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "no": {
    "emoji": "\u21a9\ufe0f",
    "sf": "arrow.uturn.backward"
   },
   "profile": {
    "emoji": "\ud83d\udda5\ufe0f",
    "sf": "rectangle.on.rectangle"
   },
   "reapply": {
    "emoji": "\ud83d\udd04",
    "sf": "arrow.triangle.2.circlepath"
   },
   "rename": {
    "emoji": "\u270f\ufe0f",
    "sf": "pencil"
   },
   "save": {
    "emoji": "\ud83d\udcbe",
    "sf": "square.and.arrow.down"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "emoji": {
   "copy": {
    "emoji": "\ud83d\udccb",
    "sf": "doc.on.doc"
   },
   "emoji": {
    "emoji": "\ud83d\ude00",
    "sf": "face.smiling"
   }
  },
  "filesearch": {
   "bang": {
    "emoji": "\u2757",
    "sf": "exclamationmark.circle"
   },
   "blocked": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "browse": {
    "emoji": "\ud83d\udcc2",
    "sf": "arrow.right.circle"
   },
   "combine": {
    "emoji": "\ud83e\udde9",
    "sf": "puzzlepiece"
   },
   "copy": {
    "emoji": "\ud83d\udccb",
    "sf": "doc.on.doc"
   },
   "download": {
    "emoji": "\u2b07\ufe0f",
    "sf": "icloud.and.arrow.down"
   },
   "emptyFolder": {
    "emoji": "\ud83d\udced",
    "sf": "tray"
   },
   "filesearch": {
    "emoji": "\ud83d\uddc2\ufe0f",
    "sf": "doc.text.magnifyingglass"
   },
   "folder": {
    "emoji": "\ud83d\udcc1",
    "sf": "folder"
   },
   "hidden": {
    "emoji": "\ud83d\udc7b",
    "sf": "eye.slash"
   },
   "home": {
    "emoji": "\ud83c\udfe0",
    "sf": "house.lodge"
   },
   "keyboard": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "loading": {
    "emoji": "\u23f3",
    "sf": "clock"
   },
   "peek": {
    "emoji": "\ud83d\udc41\ufe0f",
    "sf": "eye"
   },
   "search": {
    "emoji": "\ud83d\udd0d",
    "sf": "magnifyingglass"
   },
   "searchInside": {
    "emoji": "\ud83d\udd0e",
    "sf": "text.magnifyingglass"
   },
   "shrug": {
    "emoji": "\ud83e\udd37",
    "sf": "questionmark.circle"
   },
   "tag": {
    "emoji": "\ud83c\udff7\ufe0f",
    "sf": "tag"
   },
   "timeout": {
    "emoji": "\u231b",
    "sf": "clock"
   },
   "up": {
    "emoji": "\u2b06\ufe0f",
    "sf": "arrow.up"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "inputsources": {
   "inputsources": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "layout": {
    "emoji": "\ud83d\udd24",
    "sf": "character.textbox"
   },
   "method": {
    "emoji": "\ud83d\udcac",
    "sf": "character.bubble"
   }
  },
  "launcher": {
   "aliases": {
    "emoji": "\ud83c\udff7\ufe0f",
    "sf": "tag"
   },
   "apps": {
    "emoji": "\ud83d\ude80",
    "sf": "square.grid.2x2"
   },
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "keys": {
    "emoji": "\u2139\ufe0f",
    "sf": "info.circle"
   },
   "launcher": {
    "emoji": "\ud83d\ude80",
    "sf": "paperplane"
   },
   "lock": {
    "emoji": "\ud83d\udd12",
    "sf": "lock"
   },
   "settingsPanes": {
    "emoji": "\u2699\ufe0f",
    "sf": "gearshape"
   },
   "sleep": {
    "emoji": "\ud83c\udf19",
    "sf": "zzz"
   },
   "windows": {
    "emoji": "\ud83e\ude9f",
    "sf": "macwindow"
   }
  },
  "menusearch": {
   "menusearch": {
    "emoji": "\ud83d\udccb",
    "sf": "filemenu.and.selection"
   },
   "reading": {
    "emoji": "\u23f3",
    "sf": "clock"
   }
  },
  "obsidian": {
   "new": {
    "emoji": "\u2795",
    "sf": "plus"
   },
   "note": {
    "emoji": "\ud83d\udcdd",
    "sf": "doc.text"
   },
   "obsidian": {
    "emoji": "\ud83d\udc8e",
    "sf": "diamond"
   },
   "search": {
    "emoji": "\ud83d\udd0d",
    "sf": "magnifyingglass"
   }
  },
  "olmchooser": {
   "choose": {
    "emoji": "\u2705",
    "sf": "checkmark.circle"
   },
   "chooser": {
    "emoji": "\ud83d\uddc2\ufe0f",
    "sf": "rectangle.stack"
   }
  },
  "olmplacement": {
   "placement": {
    "emoji": "\ud83e\ude9f",
    "sf": "macwindow.and.cursorarrow"
   }
  },
  "olmplugins": {
   "plugins": {
    "emoji": "\ud83e\udde9",
    "sf": "puzzlepiece.extension"
   }
  },
  "olmtheme": {
   "theme": {
    "emoji": "\ud83c\udfa8",
    "sf": "paintpalette"
   }
  },
  "processes": {
   "empty": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "keep": {
    "emoji": "\u21a9\ufe0f",
    "sf": "arrow.uturn.backward"
   },
   "processes": {
    "emoji": "\ud83d\udd0c",
    "sf": "powerplug"
   },
   "rescan": {
    "emoji": "\ud83d\udd04",
    "sf": "arrow.triangle.2.circlepath"
   },
   "sortByLoad": {
    "emoji": "\ud83d\udd25",
    "sf": "flame"
   },
   "stop": {
    "emoji": "\ud83d\uded1",
    "sf": "xmark.circle"
   },
   "stopForced": {
    "emoji": "\u26d4",
    "sf": "xmark.octagon"
   }
  },
  "speedtest": {
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "clear": {
    "emoji": "\ud83d\uddd1\ufe0f",
    "sf": "trash"
   },
   "download": {
    "emoji": "\u2b07\ufe0f",
    "sf": "arrow.down"
   },
   "empty": {
    "emoji": "\ud83d\udcca",
    "sf": "chart.bar"
   },
   "name": {
    "emoji": "\u270f\ufe0f",
    "sf": "pencil"
   },
   "networks": {
    "emoji": "\ud83c\udf10",
    "sf": "globe"
   },
   "problem": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   },
   "result": {
    "emoji": "\ud83d\udcc8",
    "sf": "chart.line.uptrend.xyaxis"
   },
   "run": {
    "emoji": "\ud83d\udcf6",
    "sf": "speedometer"
   },
   "settings": {
    "emoji": "\u2699\ufe0f",
    "sf": "gearshape"
   },
   "speedtest": {
    "emoji": "\ud83d\udcf6",
    "sf": "speedometer"
   },
   "stop": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "upload": {
    "emoji": "\u2b06\ufe0f",
    "sf": "arrow.up"
   }
  },
  "textcase": {
   "apply": {
    "emoji": "\u2705",
    "sf": "checkmark.circle"
   },
   "camel": {
    "emoji": "\ud83d\udc2b",
    "sf": "curlybraces"
   },
   "capitalize": {
    "emoji": "\ud83d\udd24",
    "sf": "textformat.abc"
   },
   "constant": {
    "emoji": "\ud83d\udce2",
    "sf": "megaphone"
   },
   "copy": {
    "emoji": "\ud83d\udccb",
    "sf": "doc.on.doc"
   },
   "dot": {
    "emoji": "\ud83d\udd39",
    "sf": "ellipsis"
   },
   "kebab": {
    "emoji": "\ud83c\udf62",
    "sf": "minus"
   },
   "lower": {
    "emoji": "\ud83d\udd21",
    "sf": "characters.lowercase"
   },
   "none": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "pascal": {
    "emoji": "\ud83d\udd3a",
    "sf": "curlybraces.square"
   },
   "sentence": {
    "emoji": "\u270d\ufe0f",
    "sf": "text.alignleft"
   },
   "snake": {
    "emoji": "\ud83d\udc0d",
    "sf": "underline"
   },
   "textcase": {
    "emoji": "\ud83d\udd20",
    "sf": "textformat"
   },
   "title": {
    "emoji": "\ud83d\udd24",
    "sf": "textformat.size"
   },
   "toggle": {
    "emoji": "\ud83d\udd01",
    "sf": "arrow.up.arrow.down"
   },
   "upper": {
    "emoji": "\ud83d\udd20",
    "sf": "characters.uppercase"
   }
  },
  "tmuxsessions": {
   "terminal": {
    "emoji": "\ud83d\udcbb",
    "sf": "apple.terminal"
   },
   "tmuxsessions": {
    "emoji": "\ud83d\uddc2\ufe0f",
    "sf": "terminal"
   },
   "window": {
    "emoji": "\ud83e\ude9f",
    "sf": "macwindow"
   }
  },
  "volume": {
   "loud": {
    "emoji": "\ud83d\udd0a",
    "sf": "speaker.wave.3"
   },
   "muted": {
    "emoji": "\ud83d\udd07",
    "sf": "speaker.slash"
   },
   "quiet": {
    "emoji": "\ud83d\udd08",
    "sf": "speaker.wave.1"
   },
   "volume": {
    "emoji": "\ud83d\udd0a",
    "sf": "speaker.wave.3"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "vpn": {
   "connect": {
    "emoji": "\ud83d\udd10",
    "sf": "lock"
   },
   "disconnect": {
    "emoji": "\ud83d\udd13",
    "sf": "lock.open"
   },
   "loading": {
    "emoji": "\u23f3",
    "sf": "clock"
   },
   "settings": {
    "emoji": "\u2699\ufe0f",
    "sf": "gearshape"
   },
   "vpn": {
    "emoji": "\ud83c\udf10",
    "sf": "globe"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   }
  },
  "wifi": {
   "connected": {
    "emoji": "\ud83d\udcf6",
    "sf": "wifi"
   },
   "loading": {
    "emoji": "\u23f3",
    "sf": "clock"
   },
   "network": {
    "emoji": "\ud83d\udce1",
    "sf": "antenna.radiowaves.left.and.right"
   },
   "off": {
    "emoji": "\ud83d\udcf4",
    "sf": "wifi.slash"
   },
   "permission": {
    "emoji": "\u270b",
    "sf": "hand.raised"
   },
   "saved": {
    "emoji": "\u2b50",
    "sf": "star"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   },
   "wifi": {
    "emoji": "\ud83d\udce1",
    "sf": "wifi"
   }
  },
  "workspaces": {
   "app": {
    "emoji": "\ud83e\ude9f",
    "sf": "macwindow"
   },
   "apply": {
    "emoji": "\ud83e\ude9f",
    "sf": "macwindow"
   },
   "apps": {
    "emoji": "\ud83d\udce6",
    "sf": "shippingbox"
   },
   "available": {
    "emoji": "\ud83d\uddc2\ufe0f",
    "sf": "rectangle.3.group"
   },
   "back": {
    "emoji": "\u2b05\ufe0f",
    "sf": "chevron.left"
   },
   "delete": {
    "emoji": "\ud83d\uddd1\ufe0f",
    "sf": "trash"
   },
   "hint": {
    "emoji": "\u2328\ufe0f",
    "sf": "keyboard"
   },
   "include": {
    "emoji": "\u2705",
    "sf": "checkmark.circle"
   },
   "new": {
    "emoji": "\ud83d\udcf8",
    "sf": "camera"
   },
   "no": {
    "emoji": "\u21a9\ufe0f",
    "sf": "arrow.uturn.backward"
   },
   "remove": {
    "emoji": "\ud83d\udeab",
    "sf": "nosign"
   },
   "rename": {
    "emoji": "\u270f\ufe0f",
    "sf": "pencil"
   },
   "save": {
    "emoji": "\ud83d\udcbe",
    "sf": "square.and.arrow.down"
   },
   "unavailable": {
    "emoji": "\u2796",
    "sf": "rectangle.dashed"
   },
   "update": {
    "emoji": "\ud83d\udd04",
    "sf": "arrow.triangle.2.circlepath"
   },
   "warn": {
    "emoji": "\u26a0\ufe0f",
    "sf": "exclamationmark.triangle"
   },
   "workspaces": {
    "emoji": "\ud83e\ude9f",
    "sf": "rectangle.3.group"
   }
  }
 },
 "listDefaults": {
  "close": "x",
  "openActionsPane": "o",
  "openSettings": [
   {
    "key": ",",
    "leader": false,
    "mods": [
     "cmd"
    ]
   }
  ],
  "primary": "i",
  "secondary": [
   {
    "key": "return",
    "leader": false,
    "mods": [
     "cmd"
    ]
   },
   {
    "key": "padenter",
    "leader": false,
    "mods": [
     "cmd"
    ]
   }
  ],
  "selectNext": "j",
  "selectPrev": "k",
  "showInfo": [
   {
    "key": "/",
    "leader": false,
    "mods": [
     "cmd",
     "shift"
    ]
   },
   {
    "key": "/",
    "leader": false,
    "mods": [
     "cmd"
    ]
   }
  ]
 },
 "owners": {
  "audio": "audio",
  "browserTabs": "browsertabs",
  "caffeinate": "caffeinate",
  "clipboard": "clipboard",
  "displayProfiles": "displayprofiles",
  "emoji": "emoji",
  "fileSearch": "filesearch",
  "inputsources": "inputsources",
  "launcher": "launcher",
  "menuSearch": "menusearch",
  "obsidian": "obsidian",
  "olmchooser": "olmchooser",
  "olmplacement": "olmplacement",
  "olmplugins": "olmplugins",
  "olmtheme": "olmtheme",
  "processes": "processes",
  "speedtest": "speedtest",
  "textCase": "textcase",
  "tmuxSessions": "tmuxsessions",
  "volume": "volume",
  "vpn": "vpn",
  "wifi": "wifi",
  "workspaces": "workspaces"
 },
 "sheetPlan": {
  "descriptors": {
   "capture": {
    "captureArea": {
     "description": "Screenshot"
    },
    "captureAreaClipboard": {
     "description": "Screenshot to Clipboard"
    },
    "ocrArea": {
     "description": "OCR"
    },
    "recordArea": {
     "description": "Record Screen"
    }
   },
   "clipboard": {
    "appendCopy": {
     "description": "Append Copy"
    },
    "manageHistory": {
     "description": "Manage History"
    },
    "pasteNext": {
     "description": "Paste Next"
    }
   },
   "inputsources": {
    "previous": {
     "description": "Previous Input Source"
    }
   },
   "launcher": {
    "lock": {
     "description": "Lock Screen"
    },
    "sleep": {
     "description": "Sleep"
    }
   },
   "systemsettings": {
    "Accessibility": {
     "description": "Accessibility settings"
    },
    "Appearance": {
     "description": "Appearance settings"
    },
    "AppleAccount": {
     "description": "Apple Account settings"
    },
    "AppleIntelligenceSiri": {
     "description": "Apple Intelligence & Siri settings"
    },
    "Battery": {
     "description": "Battery settings"
    },
    "Bluetooth": {
     "description": "Bluetooth settings"
    },
    "DateTime": {
     "description": "Date & Time settings"
    },
    "DesktopDock": {
     "description": "Desktop & Dock settings"
    },
    "DeviceManagement": {
     "description": "Device Management settings"
    },
    "Displays": {
     "description": "Displays settings"
    },
    "Family": {
     "description": "Family settings"
    },
    "Focus": {
     "description": "Focus settings"
    },
    "GameCenter": {
     "description": "Game Center settings"
    },
    "GameControllers": {
     "description": "Game Controllers settings"
    },
    "General": {
     "description": "General settings"
    },
    "InternetAccounts": {
     "description": "Internet Accounts settings"
    },
    "Keyboard": {
     "description": "Keyboard settings"
    },
    "LanguageRegion": {
     "description": "Language & Region settings"
    },
    "LockScreen": {
     "description": "Lock Screen settings"
    },
    "LoginItemsExtensions": {
     "description": "Login Items & Extensions settings"
    },
    "MenuBar": {
     "description": "Menu Bar settings"
    },
    "Mouse": {
     "description": "Mouse settings"
    },
    "Network": {
     "description": "Network settings"
    },
    "Notifications": {
     "description": "Notifications settings"
    },
    "PrintersScanners": {
     "description": "Printers & Scanners settings"
    },
    "PrivacySecurity": {
     "description": "Privacy & Security settings"
    },
    "ScreenTime": {
     "description": "Screen Time settings"
    },
    "Sharing": {
     "description": "Sharing settings"
    },
    "SoftwareUpdate": {
     "description": "Software Update settings"
    },
    "Sound": {
     "description": "Sound settings"
    },
    "Spotlight": {
     "description": "Spotlight settings"
    },
    "StartupDisk": {
     "description": "Startup Disk settings"
    },
    "Storage": {
     "description": "Storage settings"
    },
    "TimeMachine": {
     "description": "Time Machine settings"
    },
    "TouchIDPassword": {
     "description": "Touch ID & Password settings"
    },
    "Trackpad": {
     "description": "Trackpad settings"
    },
    "UsersGroups": {
     "description": "Users & Groups settings"
    },
    "Wallpaper": {
     "description": "Wallpaper settings"
    },
    "WiFi": {
     "description": "Wi-Fi settings"
    }
   },
   "windowmanager": {
    "center": {
     "description": "Center"
    },
    "cycleFourths": {
     "description": "Fourths"
    },
    "cycleHalves": {
     "description": "Halves, Left and Right"
    },
    "cycleHalvesStacked": {
     "description": "Halves, Top and Bottom"
    },
    "cycleQuarters": {
     "description": "Quarters"
    },
    "cycleThirds": {
     "description": "Thirds"
    },
    "cycleTwoThirds": {
     "description": "Two Thirds"
    },
    "decreaseSize": {
     "description": "Decrease Size"
    },
    "exactSize": {
     "description": "Exact Size"
    },
    "fullHeight": {
     "description": "Full Height"
    },
    "hideAllExceptFocused": {
     "description": "Hide All Except Focused"
    },
    "increaseSize": {
     "description": "Increase Size"
    },
    "leftHalf": {
     "description": "Left Half"
    },
    "maximize": {
     "description": "Maximize"
    },
    "moveDown": {
     "description": "Move Down"
    },
    "moveLeft": {
     "description": "Move Left"
    },
    "moveRight": {
     "description": "Move Right"
    },
    "moveUp": {
     "description": "Move Up"
    },
    "nextDisplay": {
     "description": "Next Display",
     "when": "multipleDisplays"
    },
    "previousDisplay": {
     "description": "Previous Display",
     "when": "multipleDisplays"
    },
    "reasonableSize": {
     "description": "Reasonable Size"
    },
    "rightHalf": {
     "description": "Right Half"
    },
    "screenRecording": {
     "description": "Recording"
    },
    "smallSize": {
     "description": "Small"
    }
   }
  },
  "order": [
   {
    "directory": "actionspane",
    "identity": "actionspane"
   },
   {
    "directory": "apptoggler",
    "identity": "apptoggler"
   },
   {
    "directory": "arithmetic",
    "identity": "arithmetic"
   },
   {
    "directory": "audio",
    "identity": "audio"
   },
   {
    "directory": "browserTabs",
    "identity": "browserTabs"
   },
   {
    "directory": "caffeinate",
    "identity": "caffeinate"
   },
   {
    "directory": "capture",
    "identity": "capture"
   },
   {
    "directory": "clipboard",
    "identity": "clipboard"
   },
   {
    "directory": "colorPicker",
    "identity": "colorPicker"
   },
   {
    "directory": "convert",
    "identity": "convert"
   },
   {
    "directory": "displayProfiles",
    "identity": "displayProfiles"
   },
   {
    "directory": "dockAutoHide",
    "identity": "dockAutoHide"
   },
   {
    "directory": "emoji",
    "identity": "emoji"
   },
   {
    "directory": "fileSearch",
    "identity": "fileSearch"
   },
   {
    "directory": "inputsources",
    "identity": "inputsources"
   },
   {
    "directory": "systemsettings",
    "identity": "systemsettings"
   },
   {
    "directory": "windowsize",
    "identity": "windowsize"
   },
   {
    "directory": "menuSearch",
    "identity": "menuSearch"
   },
   {
    "directory": "obsidian",
    "identity": "obsidian"
   },
   {
    "directory": "textCase",
    "identity": "textCase"
   },
   {
    "directory": "tmuxSessions",
    "identity": "tmuxSessions"
   },
   {
    "directory": "volume",
    "identity": "volume"
   },
   {
    "directory": "vpn",
    "identity": "vpn"
   },
   {
    "directory": "wifi",
    "identity": "wifi"
   },
   {
    "directory": "workspaces",
    "identity": "workspaces"
   },
   {
    "directory": "olmchooser",
    "identity": "olmchooser"
   },
   {
    "directory": "olmplacement",
    "identity": "olmplacement"
   },
   {
    "directory": "olmplugins",
    "identity": "olmplugins"
   },
   {
    "directory": "olmtheme",
    "identity": "olmtheme"
   },
   {
    "directory": "processes",
    "identity": "processes"
   },
   {
    "directory": "speedtest",
    "identity": "speedtest"
   },
   {
    "directory": "launcher",
    "identity": "launcher"
   },
   {
    "directory": "leadersheet",
    "identity": "leadersheet"
   },
   {
    "directory": "queryscope",
    "identity": "queryscope"
   },
   {
    "directory": "stage",
    "identity": "stage"
   },
   {
    "directory": "windowmanager",
    "identity": "windowmanager"
   }
  ],
  "orders": {
   "apptoggler": 10
  },
  "ownOrder": 50,
  "tools": [
   "inputsources",
   "browserTabs",
   "caffeinate",
   "clipboard",
   "colorPicker",
   "emoji",
   "fileSearch",
   "menuSearch",
   "tmuxSessions",
   "vpn"
  ]
 },
 "surfaces": {
  "audio": {
   "context": "audio",
   "primary": {
    "action": "insertSelected",
    "description": "Use"
   }
  },
  "browserTabs": {
   "context": "browserTabs",
   "extra": [
    {
     "action": "toggleBrowser",
     "choices": "browserChoices",
     "description": "Browsers",
     "icon": "browsers"
    }
   ],
   "primary": {
    "action": "insertSelected",
    "description": "Select"
   }
  },
  "caffeinate": {
   "context": "caffeinate",
   "nav": false,
   "primary": {
    "action": "insertSelected",
    "description": "Confirm"
   }
  },
  "clipboard": {
   "context": "clipboard",
   "extra": [
    {
     "action": "scrollPreviewDown",
     "description": "Scroll Preview Down",
     "key": "d"
    },
    {
     "action": "scrollPreviewUp",
     "description": "Scroll Preview Up",
     "key": "u"
    },
    {
     "action": "appendSelected",
     "description": "Append to Batch",
     "icon": "append",
     "key": "a",
     "when": "clipboardHistoryList"
    },
    {
     "action": "deleteSelected",
     "description": "Delete",
     "icon": "delete",
     "key": "r",
     "when": "clipboardHistoryList"
    },
    {
     "action": "manageHistory",
     "description": "Manage History",
     "icon": "sweep",
     "key": "m"
    },
    {
     "action": "leaveManageHistory",
     "chord": false,
     "description": "Back to History",
     "icon": "back",
     "key": "delete",
     "when": "clipboardManagingHistory"
    }
   ],
   "previewPane": true,
   "primary": {
    "action": "insertSelected",
    "description": "Paste"
   },
   "secondary": {
    "action": "copySelected",
    "description": "Copy",
    "icon": "copy"
   }
  },
  "displayProfiles": {
   "context": "displayProfiles",
   "extra": [
    {
     "action": "showDisplays",
     "applies": "isProfile",
     "description": "Displays",
     "icon": "displays",
     "section": "Profile"
    },
    {
     "action": "renameProfile",
     "applies": "isCaptured",
     "description": "Rename",
     "icon": "rename",
     "section": "Manage"
    },
    {
     "action": "deleteProfile",
     "applies": "isCaptured",
     "confirm": "Delete this profile",
     "description": "Delete",
     "icon": "delete",
     "key": "r",
     "section": "Manage"
    }
   ],
   "primary": {
    "action": "insertSelected",
    "description": "Apply",
    "icon": "apply"
   }
  },
  "emoji": {
   "context": "emoji",
   "primary": {
    "action": "insertSelected",
    "description": "Insert"
   },
   "secondary": {
    "action": "copySelected",
    "description": "Copy",
    "icon": "copy"
   }
  },
  "fileSearch": {
   "context": "fileSearch",
   "extra": [
    {
     "action": "scrollPreviewDown",
     "description": "Scroll Preview Down",
     "key": "d",
     "needs": "scrollablePreview"
    },
    {
     "action": "scrollPreviewUp",
     "description": "Scroll Preview Up",
     "key": "u",
     "needs": "scrollablePreview"
    },
    {
     "action": "peekPreview",
     "applies": "isEntry",
     "description": "Quick Look",
     "icon": "peek",
     "key": "q",
     "needs": "askedPreview"
    },
    {
     "action": "browseInto",
     "applies": "isFolder",
     "description": "Into Folder",
     "icon": "browse",
     "key": "l"
    },
    {
     "action": "browseUp",
     "applies": "isBrowsing",
     "description": "Up a Level",
     "icon": "up",
     "key": "h"
    },
    {
     "action": "revealInFinder",
     "description": "Reveal in Finder",
     "icon": "search",
     "key": "f"
    },
    {
     "action": "copyPath",
     "applies": "isEntry",
     "description": "Copy Path",
     "icon": "copy",
     "key": "y"
    },
    {
     "action": "copyFile",
     "applies": "isEntry",
     "description": "Copy File",
     "icon": "copy",
     "key": "c"
    },
    {
     "action": "download",
     "applies": "isPlaceholder",
     "description": "Download",
     "icon": "download",
     "key": "g"
    }
   ],
   "previewPane": true,
   "primary": {
    "action": "insertSelected",
    "description": "Open"
   },
   "secondary": {
    "action": "revealInFinder",
    "applies": "isEntry",
    "description": "Reveal in Finder",
    "icon": "search"
   }
  },
  "inputsources": {
   "context": "inputsources",
   "primary": {
    "action": "insertSelected",
    "description": "Use"
   }
  },
  "launcher": {
   "close": {
    "key": "space"
   },
   "context": "launcher",
   "extra": [
    {
     "action": "leavePage",
     "chord": false,
     "description": "Go Back",
     "key": "delete",
     "when": "launcherHostingList"
    }
   ],
   "member": "_surface",
   "primary": {
    "action": "insertSelected",
    "description": "Run"
   }
  },
  "menuSearch": {
   "context": "menuSearch",
   "primary": {
    "action": "insertSelected",
    "description": "Run"
   }
  },
  "obsidian": {
   "context": "obsidian",
   "primary": {
    "action": "insertSelected",
    "description": "Open"
   }
  },
  "olmchooser": {
   "context": "olmchooser",
   "primary": {
    "action": "insertSelected",
    "description": "Choose",
    "icon": "choose"
   }
  },
  "olmplacement": {
   "context": "olmplacement",
   "primary": {
    "action": "insertSelected",
    "description": "Choose"
   }
  },
  "olmplugins": {
   "context": "olmplugins",
   "previewPane": true,
   "primary": {
    "action": "insertSelected",
    "description": "Switch"
   }
  },
  "olmtheme": {
   "context": "olmtheme",
   "primary": {
    "action": "insertSelected",
    "description": "Apply"
   }
  },
  "processes": {
   "context": "processes",
   "extra": [
    {
     "action": "sortByLoad",
     "description": "Sort by Load",
     "icon": "sortByLoad",
     "key": "s"
    },
    {
     "action": "stopForced",
     "description": "Force Stop",
     "icon": "stopForced",
     "key": "f"
    },
    {
     "action": "refreshList",
     "description": "Rescan",
     "icon": "rescan",
     "key": "r"
    }
   ],
   "previewPane": true,
   "primary": {
    "action": "insertSelected",
    "description": "Stop"
   }
  },
  "speedtest": {
   "context": "speedtest",
   "extra": [
    {
     "action": "setDirection",
     "choices": "directionChoices",
     "description": "Direction",
     "icon": "settings",
     "section": "Run"
    },
    {
     "action": "setMeasurement",
     "choices": "measurementChoices",
     "description": "Measurement",
     "icon": "settings",
     "section": "Run"
    },
    {
     "action": "setRuntime",
     "choices": "runtimeChoices",
     "description": "Maximum Runtime",
     "icon": "settings",
     "section": "Run"
    },
    {
     "action": "setProtocol",
     "choices": "protocolChoices",
     "description": "Protocol",
     "icon": "settings",
     "section": "Run"
    },
    {
     "action": "setRelay",
     "choices": "relayChoices",
     "description": "iCloud Private Relay",
     "icon": "settings",
     "section": "Run"
    },
    {
     "action": "setCap",
     "choices": "capChoices",
     "description": "Keep per Network",
     "icon": "settings",
     "section": "History"
    },
    {
     "action": "nameNetwork",
     "description": "Name This Network",
     "icon": "name",
     "section": "History"
    },
    {
     "action": "clearNetwork",
     "applies": "hasRuns",
     "confirm": "Forget every run on this network",
     "description": "Clear This Network",
     "icon": "clear",
     "section": "History"
    },
    {
     "action": "clearEverything",
     "applies": "hasHistory",
     "confirm": "Forget every run on every network",
     "description": "Clear Every Network",
     "icon": "clear",
     "section": "History"
    }
   ],
   "previewPane": true,
   "primary": {
    "action": "insertSelected",
    "description": "Confirm"
   }
  },
  "textCase": {
   "context": "textCase",
   "primary": {
    "action": "insertSelected",
    "description": "Apply",
    "icon": "apply"
   },
   "secondary": {
    "action": "copySelected",
    "description": "Copy",
    "icon": "copy"
   }
  },
  "tmuxSessions": {
   "context": "tmuxSessions",
   "extra": [
    {
     "action": "setTerminal",
     "choices": "terminalChoices",
     "description": "Terminal",
     "icon": "terminal"
    }
   ],
   "primary": {
    "action": "insertSelected",
    "description": "Select"
   }
  },
  "volume": {
   "context": "volume",
   "nav": false,
   "primary": {
    "action": "insertSelected",
    "description": "Confirm"
   }
  },
  "vpn": {
   "context": "vpn",
   "extra": [
    {
     "action": "switchProvider",
     "choices": "providerChoices",
     "description": "Provider",
     "icon": "settings"
    }
   ],
   "primary": {
    "action": "insertSelected",
    "description": "Confirm"
   }
  },
  "wifi": {
   "context": "wifi",
   "primary": {
    "action": "insertSelected",
    "description": "Confirm"
   }
  },
  "workspaces": {
   "context": "workspaces",
   "extra": [
    {
     "action": "updateLayout",
     "applies": "isLayout",
     "description": "Update Snapshot",
     "icon": "update",
     "section": "Layout"
    },
    {
     "action": "editApps",
     "applies": "isLayout",
     "description": "Apps",
     "icon": "apps",
     "section": "Layout"
    },
    {
     "action": "renameLayout",
     "applies": "isLayout",
     "description": "Rename",
     "icon": "rename",
     "section": "Manage"
    },
    {
     "action": "deleteLayout",
     "applies": "isLayout",
     "confirm": "Delete this layout",
     "description": "Delete",
     "icon": "delete",
     "key": "r",
     "section": "Manage"
    }
   ],
   "primary": {
    "action": "insertSelected",
    "description": "Apply",
    "icon": "apply"
   }
  }
 }
}
"""#
}
