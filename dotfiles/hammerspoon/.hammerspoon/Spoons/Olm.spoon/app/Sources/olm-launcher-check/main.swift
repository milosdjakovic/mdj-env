// Step 6.1's check, docs/DESIGN-APP-LAUNCHER.md. The catalog built in the app against the rules of
// host/launcher/init.lua: applications running first and then by name, one the scan missed listed
// only with a place in the Dock, every row picked before above every row never picked, the most
// recent first, a kind that ignores usage keeping its natural place and taking no bonus, a gated
// row hidden when its gate is shut or unknown, and an application's subtitle with its chord.
//
//   olm-launcher-check            exits 0 when every case held, 1 otherwise
//   olm-launcher-check --live     also builds the catalog from this machine's share and applications
//     --dump F                    and writes its resting order to F, a key, a title and a subtitle a line

import Foundation
import OlmBridge
import OlmKit
import OlmLauncher
import OlmKeys

var failures = 0
var checks = 0
func check(_ ok: Bool, _ what: String) {
  checks += 1
  if !ok {
    failures += 1
    print("  FAIL \(what)")
  }
}

// The applications.
do {
  let listed = AppScan.listed(
    installed: [("com.apple.Safari", "Safari"), ("com.apple.mail", "Mail"), ("com.apple.Maps", "maps"),
      ("com.apple.Notes", "Notes")],
    running: [("com.apple.Notes", "Notes", true), ("com.example.helper", "Helper", false),
      ("com.example.Docked", "Docked", true)])
  check(listed.map(\.bundleID) == ["com.example.Docked", "com.apple.Notes", "com.apple.mail", "com.apple.Maps", "com.apple.Safari"],
    "running first then by name, case aside, a docked app the scan missed listed, a helper not, \(listed.map(\.bundleID))")
  check(listed[0].running && listed[1].running && !listed[2].running, "running marked")
}

// The catalog.
let shareJSON = """
{"version":1,"self":"org.hammerspoon.Hammerspoon","appWord":"Application","appOpen":"Application · Open",
 "ignoreUsage":["Olm"],"recency":["special:clipboard","app:com.apple.mail","special:settings"],
 "apps":{"com.apple.Safari":{"closed":"Application · Hyper S","open":"Application · Open · Hyper S"}},
 "rows":[
  {"key":"special:clipboard","title":"Clipboard History","subtitle":"Plugin · Hyper V","word":"Plugin","item":{"kind":"special","name":"clipboard"},"icon":{"owner":"clipboard","key":"clipboard"}},
  {"key":"special:settings","title":"Olm Settings","subtitle":"Olm","word":"Olm","item":{"kind":"special","name":"settings"}},
  {"key":"window:nextDisplay","title":"Next Display","subtitle":"Window","word":"Window","when":"multipleDisplays","item":{"kind":"window","name":"nextDisplay"}},
  {"key":"window:other","title":"Other","subtitle":"Window","word":"Window","when":"somethingNew","item":{"kind":"window","name":"other"}},
  {"title":"Never Remembered","subtitle":"Plugin","word":"Plugin","item":{"kind":"x","name":"y","remember":false}}
 ]}
"""
let share = CatalogShare.parse(Data(shareJSON.utf8))!
let apps = [ScannedApp(bundleID: "com.apple.Safari", name: "Safari", running: true),
  ScannedApp(bundleID: "com.apple.mail", name: "Mail", running: false)]
do {
  let built = Catalog.build(share, apps: apps, gate: { $0 == "multipleDisplays" ? false : nil }, icon: { _ in nil })
  let keys = built.rows.map(\.key)
  check(keys.first == "special:clipboard" && keys[1] == "app:com.apple.mail",
    "the rows picked before lead, the most recent first, \(keys)")
  check(!keys.contains("window:nextDisplay"), "a shut gate hides its row")
  check(!keys.contains("window:other"), "an unknown gate hides its row, as the Lua catalog does")
  check(keys.firstIndex(of: "special:settings")! > keys.firstIndex(of: "app:com.apple.Safari")!,
    "a kind that ignores usage keeps its natural place though it was picked")
  check(keys.contains(where: { $0.hasPrefix("olm:unremembered:") }), "a row never remembered is listed")
  check(!built.remembered.contains(where: { $0.hasPrefix("olm:unremembered:") }), "and not remembered")
  let safari = built.rows.first { $0.key == "app:com.apple.Safari" }
  let mail = built.rows.first { $0.key == "app:com.apple.mail" }
  check(safari?.subtitle == "Application · Open · Hyper S", "a running app with a chord wears it open, \(safari?.subtitle ?? "")")
  check(mail?.subtitle == "Application", "an app with no chord, closed, \(mail?.subtitle ?? "")")
  check(safari?.icon == .app("com.apple.Safari"), "an app wears its own icon")
  check(built.items["app:com.apple.mail"]?["bundleID"].string == "com.apple.mail", "an app's item names its bundle")
  check(built.items["special:clipboard"]?["name"].string == "clipboard", "a row's item as the share carried it")
  let bonus = Catalog.withBonus(built, memory: ["ol": ["special:settings", "special:clipboard"]], query: "ol")
  check(bonus.first { $0.key == "special:settings" }?.bonus == 0, "a kind that ignores usage takes no bonus")
  check((bonus.first { $0.key == "special:clipboard" }?.bonus ?? 0) > 0, "a remembered row takes its bonus")
  check(Catalog.withBonus(built, memory: ["ol": ["special:clipboard"]], query: "").allSatisfy { $0.bonus == 0 },
    "no bonus on an empty query")
  check(share.inApp == false, "a share that does not say inApp leaves the launcher on Hammerspoon's whole list")
  let switched = CatalogShare.parse(Data(shareJSON.replacingOccurrences(of: "\"version\":1,", with: "\"version\":1,\"inApp\":true,").utf8))
  check(switched?.inApp == true, "the launcherCatalog switch read from the share")
  let open = Catalog.build(share, apps: apps, gate: { _ in true }, icon: { _ in nil })
  check(open.rows.contains { $0.key == "window:nextDisplay" }, "an open gate shows its row")
}

// The apps' subtitles the app builds itself, step 9.2d4, as host/launcher's catalogShare spells them.
do {
  let chords: [String: CatalogBuild.Chord] = ["apptoggler.Safari": .init(leader: "hyper", key: "s"),
    "apptoggler.Mail": .init(leader: "hyper", key: "m"), "apptoggler.Mailbox": .init(leader: nil, key: "m", mods: ["alt", "ctrl"]),
    "systemsettings.General": .init(leader: "hyper", key: ","), "apptoggler.Gone": .init(leader: "hyper", key: "g"),
    "clipboard.open": .init(leader: "hyper", key: "x")]
  let apps = CatalogBuild.ownApps(chords: chords, ids: ["Safari": "com.apple.Safari", "Mail": "com.apple.mail", "Mailbox": "com.apple.mail"])
  check(apps["com.apple.Safari"]?.closed == "Application · " + CatalogBuild.spell(.init(leader: "hyper", key: "s")), "ownApps: an app toggled on a leader")
  check(apps["com.apple.Safari"]?.open == "Application · Open · " + CatalogBuild.spell(.init(leader: "hyper", key: "s")), "ownApps: and its open subtitle")
  check(apps["com.apple.mail"]?.closed == "Application · " + CatalogBuild.spell(.init(leader: nil, key: "m", mods: ["alt", "ctrl"])), "ownApps: a plain combination wins")
  check(apps["com.apple.systempreferences"] != nil, "ownApps: System Settings' General pane names its app")
  check(apps.count == 3, "ownApps: an app with no id and a tool's key name none, \(apps.keys.sorted())")
  let own = CatalogShare.own(entries: [], apps: apps, ignoreUsage: ["Olm"], selfBundle: "local.olm.Olm", gate: nil)
  check(own.inApp && own.recency.isEmpty && own.appOpen == "Application · Open", "CatalogShare.own: the app's own catalog")
}

if CommandLine.arguments.contains("--live") {
  let url = URL(fileURLWithPath: NSHomeDirectory() + "/.olm/run/launchercatalog.json")
  if let data = try? Data(contentsOf: url), let live = CatalogShare.parse(data) {
    let t = Date()
    let installed = AppScan.installed()
    let scan = Date().timeIntervalSince(t) * 1000
    let listed = AppScan.listed(installed: installed, running: AppScan.running())
    let built = Catalog.build(live, apps: listed, gate: { _ in true }, icon: { _ in nil })
    print(String(format: "live: %d applications scanned in %.0f ms, %d other rows, %d in all, recency %d",
      installed.count, scan, live.entries.count, built.rows.count, live.recency.count))
    print("live: first ten, " + built.rows.prefix(10).map(\.title).joined(separator: ", "))
    if let i = CommandLine.arguments.firstIndex(of: "--dump"), i + 1 < CommandLine.arguments.count {
      let lines = built.rows.map { "\($0.key)\t\($0.title)\t\($0.subtitle)" }.joined(separator: "\n") + "\n"
      try? lines.write(toFile: CommandLine.arguments[i + 1], atomically: true, encoding: .utf8)
    }
    checks += 1
  } else {
    check(false, "live: no catalog share at \(url.path)")
  }
}

// The first run, step 9.1: the Permissions page opens once, and only when a needed one is missing.
check(FirstRun.due(shown: false, missing: ["inputMonitoring"]), "a first launch missing Input Monitoring opens the page")
check(FirstRun.due(shown: false, missing: ["accessibility", "location"]), "and one missing Accessibility")
check(!FirstRun.due(shown: false, missing: ["location", "fullDiskAccess"]), "a missing permission only a part asks for opens nothing")
check(!FirstRun.due(shown: true, missing: ["accessibility"]), "a Mac already shown it is not asked again")
let marker = FileManager.default.temporaryDirectory.appendingPathComponent("olm-first-run-\(getpid())/first-run")
check(FirstRun.check(marker: marker, missing: ["accessibility"]), "the first check opens the page")
check(!FirstRun.check(marker: marker, missing: ["accessibility"]), "the second does not")
try? FileManager.default.removeItem(at: marker.deletingLastPathComponent())
check(!FirstRun.check(marker: marker, missing: []), "a launch with everything given opens nothing")
check(!FirstRun.check(marker: marker, missing: ["accessibility"]), "and marks the Mac, so a later revoke is no first run")
try? FileManager.default.removeItem(at: marker.deletingLastPathComponent())

// Running a chosen catalog row in the app, step 9.2b3b, over every row of the recorded catalog.
do {
  let here = CatalogRun.Here(serves: ["filesearch", "caffeinate", "clipboard", "capture", "colorpicker", "systemsettings",
      "inputsources", "workspaces"],
    lists: { ["filesearch", "caffeinate", "clipboard", "workspaces"].contains($0) },
    window: { $0 != "screenRecording" }, apps: true)
  func plan(_ o: [String: Any]) -> CatalogRun.Plan { CatalogRun.plan(OlmBridge.JSON(o), here: here) }
  check(plan(["kind": "special", "name": "fileSearch"]) == .list("filesearch"), "a served tool with a list of the app's is pushed")
  check(plan(["kind": "special", "name": "colorPicker"]) == .url("olm://colorpicker"), "a served tool with no list opens by its URL")
  // The URL a key of the app's own runs, step 9.2d2, as host/bridge's servesAction and runInApp send it.
  let served: Set<String> = ["capture", "clipboard", "systemsettings"]
  check(CatalogRun.keyURL("capture.captureArea", serves: served, screen: "cursor") == "olm://capture?do=captureArea&screen=cursor",
    "keyURL: an inApp action with the placement")
  check(CatalogRun.keyURL("clipboard.pasteNext", serves: served, screen: nil) == "olm://clipboard?do=pasteNext", "keyURL: with none")
  check(CatalogRun.keyURL("systemsettings.General", serves: served, screen: "cursor")
    == "olm://systemsettings?do=toggle&url=x-apple.systempreferences%3Acom.apple.systempreferences.GeneralSettings",
    "keyURL: a pane's action toggles its pane, \(CatalogRun.keyURL("systemsettings.General", serves: served, screen: nil) ?? "none")")
  check(CatalogRun.paneURLs["WiFi"] == "x-apple.systempreferences:com.apple.wifi-settings-extension", "keyURL: Wi-Fi's action is WiFi")
  check(CatalogRun.keyURL("capture.captureArea", serves: ["clipboard"], screen: nil) == nil, "keyURL: an unserved tool has none")
  check(CatalogRun.keyURL("inputsources.cycle", serves: ["inputsources"], screen: "cursor")
    == "olm://tool?screen=cursor&name=inputsources&query=&cycle=1", "keyURL: the Globe key's cycle as cycleInApp opens it")
  check(CatalogRun.keyURL("clipboard.open", serves: served, screen: nil) == nil
    && CatalogRun.keyURL("systemsettings.Nowhere", serves: served, screen: nil) == nil, "keyURL: nor an open key or an unknown pane")
  check(plan(["kind": "special", "name": "tmuxSessions"]) == .hammerspoon("tmuxSessions is not served by the app"), "an unserved tool is Hammerspoon's")
  check(plan(["kind": "special", "name": "lock", "owner": "launcher"]) == .url("olm://launcher?do=lock"), "lock is the app's, 9.2e2")
  check(plan(["kind": "special", "name": "sleep", "owner": "launcher"]) == .url("olm://launcher?do=sleep"), "sleep is the app's, 9.2e2")
  check(CatalogRun.keyURL("launcher.lock", serves: [], screen: nil) == "olm://launcher?do=lock", "keyURL: the lock key needs no served tool")
  check(plan(["kind": "special", "name": "appendCopy", "owner": "clipboard"]) == .url("olm://clipboard?do=appendCopy"), "an inApp action is sent as servesAction sends it")
  check(plan(["kind": "capture", "name": "ocrArea", "owner": "capture"]) == .url("olm://capture?do=ocrArea"), "capture's")
  check(plan(["kind": "inputsources", "name": "previous", "owner": "inputsources"]) == .url("olm://inputsources?do=previous"), "the previous input source")
  check(plan(["kind": "settingsPane", "owner": "systemsettings", "name": "General", "key": "x-apple.systempreferences:com.apple.General"])
    == .url("olm://systemsettings?do=open&url=x-apple.systempreferences%3Acom.apple.General"), "a pane by its url, encoded as runInApp encodes it")
  check(plan(["kind": "special", "name": "searchSettings", "owner": "systemsettings"]) == .url("olm://systemsettings?do=search"), "the settings search")
  check(plan(["kind": "window", "name": "leftHalf", "owner": "windowmanager"]) == .window("leftHalf"), "a window action the app runs")
  check(plan(["kind": "app", "bundleID": "com.apple.Safari"]) == .app("com.apple.Safari"), "an app")
  check(plan(["kind": "olmapp", "name": "quit", "owner": "olmapp"]) == .quit && plan(["kind": "olmapp", "name": "settings", "owner": "olmapp"]) == .url("olm://settings"),
    "the app's own two rows")
  check(plan(["kind": "special", "name": "keys"]) == .hammerspoon("the app has no Olm Keys page"), "Olm Keys stays Hammerspoon's where the app has no page")
  var withKeys = here
  withKeys.lists = { $0 == "keys" }
  check(CatalogRun.plan(OlmBridge.JSON(["kind": "special", "name": "keys"]), here: withKeys) == .list("keys"), "the app's own Olm Keys page, step 9.2c2b")
  check(CatalogRun.disagreement(.list("keys"), effects: ["push:level7"]) == nil
    && CatalogRun.disagreement(.list("keys"), effects: ["hide"]) != nil, "Hammerspoon's own keys page agrees with the app's")
  var off = here
  off.apps = false
  off.serves = []
  check({ if case .hammerspoon = CatalogRun.plan(OlmBridge.JSON(["kind": "app", "bundleID": "a.b"]), here: off) { return true }; return false }(),
    "an app is Hammerspoon's while the app may not bring one forward")
  check(CatalogRun.disagreement(.list("filesearch"), effects: ["push:native:filesearch"]) == nil, "a list agrees with its push")
  check(CatalogRun.disagreement(.url("olm://colorpicker"), effects: ["hide"]) == nil, "a run agrees with a hide")
  check(CatalogRun.disagreement(.list("filesearch"), effects: ["hide"]) != nil, "and not with a hide")
  // Every recorded row has a plan, and the ones the app runs are the kinds it has runners for.
  // Found beside this source, so the check reads it from any folder the gate runs it in.
  let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../../test/fixtures/launcher/catalog.json").standardized
  let doc = (try? Data(contentsOf: fixture))
    .flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
  let rows = ((doc?["cases"] as? [Any])?.first as? [String: Any])?["rows"] as? [[String: Any]] ?? []
  check(rows.count == 98, "the recorded catalog read, \(rows.count) rows")
  var tally: [String: Int] = [:]
  for r in rows {
    let p = plan(r["item"] as? [String: Any] ?? [:])
    let word: String
    switch p {
    case .list: word = "list"
    case .url: word = "url"
    case .window: word = "window"
    case .app: word = "app"
    case .quit: word = "quit"
    case .query: word = "query"
    case .hammerspoon: word = "hammerspoon"
    }
    tally[word, default: 0] += 1
  }
  // Olm.app's own rows are AppOwn's and recorded nowhere, their plans checked above.
  check(tally == ["list": 4, "url": 52, "window": 22, "hammerspoon": 20],
    "the recorded rows' plans, \(tally.sorted { $0.key < $1.key })")
}

// The alias directory, step 9.2c3: the person's words replace a scope's, a word another scope
// claimed first is refused, the Olm Aliases row seeds the directory's word, and a seeded field is
// what Hammerspoon answers for it.
do {
  let live = AliasDirectory.live(aliases: ["browserTabs": ["bt", "K"], "aliasDirectory": ["??"]])
  check(AliasDirectory.queryFor("browserTabs", in: live) == "bt ", "the person's first word enters the scope")
  check(live.first { $0.scope.name == "browserTabs" }?.aliases == ["bt", "k"], "a person's word is lowercased")
  check(live.first { $0.scope.name == "caffeinate" }?.aliases == ["awake"], "a word another scope claimed first is refused")
  check(AliasDirectory.entries(live).allSatisfy { $0.item != AliasDirectory.name }, "the directory does not list itself")
  check(AliasDirectory.entries(live).first?.title == "Applications", "the directory sorted by title")
  var here = CatalogRun.Here(serves: [], lists: { _ in false }, window: { _ in false }, apps: false)
  here.queryFor = { AliasDirectory.queryFor($0, in: live) }
  let p = CatalogRun.plan(OlmBridge.JSON(["kind": "special", "name": "aliasDirectory"] as [String: Any]), here: here)
  check(p == .query("?? "), "the Olm Aliases row seeds the directory's word, \(p)")
  check(!p.afterHide, "seeding the word keeps the launcher up")
  check(CatalogRun.disagreement(p, effects: ["setQuery"]) == nil, "Hammerspoon seeding the field agrees")
  check(CatalogRun.disagreement(p, effects: ["hide"]) != nil, "anything else disagrees")
}

// The Olm Keys page, step 9.2c2b: Back first and pinned, a key row with its chord and owner said
// under its words, choosing a key doing nothing and Back giving the launcher back.
do {
  let entries = [KeyPage.Entry(chord: Kbd.binding("e", nil, leader: Kbd.leader("hyper")), description: "Menu Search", owner: "Menu Search"),
    KeyPage.Entry(chord: Kbd.binding("c", nil, leader: Kbd.leader("meta")), description: "Center", owner: "Window Manager"),
    KeyPage.Entry(chord: Kbd.binding("j", nil, leader: Kbd.leader("hyper")), description: "Move Down", owner: "VPN", list: "VPN")]
  let list = KeysList(rows: { KeyPage.rows(entries) })
  _ = await list.open(query: "")
  let rows = (try? await list.rows(Query(text: "", generation: 1)))?.rows ?? []
  check(rows.count == 4 && rows[0].key == "back" && rows[0].pinned && rows[0].title == "Back", "Back leads the keys page, pinned")
  check(rows[1].title == "Menu Search" && rows[1].subtitle == entries[0].chord.text && rows[1].keywords.isEmpty,
    "a tool's own key says only its chord")
  check(rows[2].subtitle == entries[1].chord.text + " · Window Manager" && rows[2].keywords == ["Window Manager"],
    "a key says its owner, which it is found by")
  check(rows[3].subtitle == entries[2].chord.text + " in VPN", "a list key says its list")
  let keyPick = await list.choose(Pick(key: rows[1].key, query: ""))
  let backPick = await list.choose(Pick(key: "back", query: ""))
  check(keyPick.isEmpty && backPick == [.pop], "a key does nothing and Back gives the launcher back")
}

print("olm-launcher-check, \(checks) checks, \(failures) failed")
exit(failures == 0 ? 0 : 1)
