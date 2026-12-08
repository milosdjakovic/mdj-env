// Every list's surface block and Olm's own list keys, step 8.6b of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-BARS.md. Each manifest's surface declaration, keyed by its context name, and
// lib/keymap.lua's listDefaults, written out of a recorded root run once on 2026-12-08 and kept here,
// so the app lays out every list's keys with no Lua. While both exist, olm-fixtures holds this data
// to the surface.context cases of test/fixtures/keys/surfaces.json, which test/fixtures-record.sh
// records from the root, so a block changed in a manifest and not here fails.

import Foundation

public enum CoreSurfaces {
  /// A context name to its manifest's surface block.
  public static var surfaces: [String: [String: Any]] { parsed.surfaces }
  /// Olm's own all layer, a shared verb to the key or keys it sits on.
  public static var listDefaults: [String: Any] { parsed.listDefaults }

  nonisolated(unsafe) static let parsed: (surfaces: [String: [String: Any]], listDefaults: [String: Any]) = {
    let doc = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any] ?? [:]
    return (doc["surfaces"] as? [String: [String: Any]] ?? [:], doc["listDefaults"] as? [String: Any] ?? [:])
  }()

  static let json = #"""
{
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
  "olmAppPlugin": {
   "actionsInApp": true,
   "context": "olmAppPlugin",
   "member": "_pluginSurface",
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
