// Olm.app's own rules that need no list on screen, checked with no Hammerspoon: the cycle's rules on
// the stage, step 3.9, the Olm Settings share as the window reads it, docs/DESIGN-APP-SETTINGS.md
// step S.2, and the application scan. Kept from olm-bridge-check when the bridge left the app in step
// 9.2e7 of docs/PLAN-STANDALONE.md. test/olmappcheck.sh builds and runs it. Exit 0 when every check passed.

import AppKit
import Foundation
import OlmBridge
import OlmCore
import OlmKit
import OlmSettings

var failures = 0, checks = 0
func ok(_ cond: Bool, _ what: String) {
  checks += 1
  if !cond { failures += 1; print("  FAIL  \(what)") }
}

// The cycle's own rules on the app's stage, step 3.9, as the Lua stage keeps them. The first press
// lands one row down from the top, each further one more, wrapping, and presses owed before the rows
// landed are taken at once. The vertical arrows are the list's, Return and keypad Enter complete it,
// and every other key completes it and is typed again with its modifiers, fn left out.
ok(Stage.cycleRow(after: 1, from: 1, count: 3) == 2, "a cycle's first press lands on the row used before")
ok(Stage.cycleRow(after: 1, from: 3, count: 3) == 1, "a press on the last row wraps to the first")
ok(Stage.cycleRow(after: 4, from: 1, count: 3) == 2, "presses owed before the rows landed are taken together")
ok(Stage.cycleRow(after: 1, from: 1, count: 1) == 1, "a list of one stays on it")
ok(Stage.cycleRow(after: 1, from: 1, count: 0) == 0, "and an empty list has no row")
ok(Stage.cycleKeyKind(125) == .list && Stage.cycleKeyKind(126) == .list, "the vertical arrows are the list's own")
ok(Stage.cycleKeyKind(36) == .complete && Stage.cycleKeyKind(76) == .complete, "Return and keypad Enter complete it")
ok(Stage.cycleKeyKind(0) == .retype && Stage.cycleKeyKind(49) == .retype && Stage.cycleKeyKind(48) == .retype,
  "any other key completes it and is typed again")
ok(Stage.retypeMods([.maskShift, .maskCommand, .maskSecondaryFn]) == ["shift", "cmd"],
  "with the modifiers held, by their names, fn left out")


// The Olm Settings share, docs/DESIGN-APP-SETTINGS.md step S.2, read as the window reads it.
do {
  let text = """
  {"version":1,"sections":[
   {"id":"general","title":"General","symbol":"gearshape","settings":[
    {"id":"chooser","title":"Chooser","kind":"choice","applies":"reload","keywords":["glass","canvas"],
     "choices":[{"value":"default","title":"Canvas"},{"value":"swift","title":"Glass"}],"default":"swift","value":"default"},
    {"id":"rowLimit","title":"Rows per list","kind":"number","applies":"live","keywords":["limit"],
     "min":10,"max":500,"step":10,"unit":"rows","default":50,"value":50},
    {"title":"no id"}]},
   {"id":"plugins","title":"Plugins","symbol":"puzzlepiece.extension","settings":[
    {"id":"plugin.vpn","title":"VPN","detail":"Connect and disconnect","kind":"switch","applies":"reload",
     "keywords":["vpn","plugin"],"default":true,"value":false,"locked":"set in plugins.toml"}]}]}
  """
  let share = SettingsShare.parse(Data(text.utf8))
  ok(share != nil, "settings: a share is read")
  ok(share?.version == 1, "settings: with its version")
  ok(share?.sections.map(\.id) == ["general", "plugins"], "settings: its sections in order")
  ok(share?.sections.first?.settings.count == 2, "settings: a setting with no id is left out")
  let chooser = share?.sections.first?.settings.first
  ok(chooser?.kind == .choice && chooser?.choices.map(\.title) == ["Canvas", "Glass"], "settings: a choice and its titles")
  ok(chooser?.value == .text("default") && chooser?.defaultValue == .text("swift"), "settings: its value and default")
  ok(chooser?.differs == true && chooser?.needsReload == true, "settings: it differs and needs a reload")
  let rows = share?.sections.first?.settings.last
  ok(rows?.kind == .number && rows?.value == .number(50) && rows?.max == 500, "settings: a number and its range")
  ok(rows?.differs == false, "settings: a number at its default does not differ")
  let vpn = share?.sections.last?.settings.first
  ok(vpn?.kind == .switch && vpn?.value == .flag(false) && vpn?.defaultValue == .flag(true), "settings: a switch is a flag, not a number")
  ok(vpn?.locked == "set in plugins.toml" && vpn?.detail == "Connect and disconnect", "settings: its lock and detail")
  ok(share?.matching("").count == 2, "settings: an empty search is every section")
  ok(share?.matching("glass").map(\.id) == ["general"], "settings: a keyword finds its section")
  ok(share?.matching("glass").first?.settings.map(\.id) == ["chooser"], "settings: with only what it found")
  ok(share?.matching("PLUGINS vpn").first?.settings.map(\.id) == ["plugin.vpn"], "settings: every word, any case, a section title among them")
  ok(share?.matching("connect").first?.settings.map(\.id) == ["plugin.vpn"], "settings: the detail is searched")
  ok(share?.matching("nothing at all").isEmpty == true, "settings: no match is no section")
  ok(SettingsShare.parse(Data("[]".utf8)) == nil, "settings: a share that is not one is nil")
  ok(SettingFormat.number(0.15, step: 0.01, unit: "seconds") == "150", "settings: seconds are shown in milliseconds")
  ok(SettingFormat.value("150", step: 0.01, unit: "seconds") == 0.15, "settings: and typed in them, the very number shipped")
  ok(SettingFormat.value("123", step: 0.01, unit: "seconds") == 0.123 || SettingFormat.value("123", step: 0.01, unit: "seconds") == 123 / 1000.0, "settings: to the millisecond")
  ok(SettingFormat.number(1, step: 0.5, unit: "points") == "1" && SettingFormat.number(1.5, step: 0.5, unit: "points") == "1.5", "settings: a decimal only where it has one")
  ok(SettingFormat.value("1,5", step: 0.5, unit: "points") == 1.5, "settings: a comma is a point")
  ok(SettingFormat.number(50, step: 10, unit: "rows") == "50" && SettingFormat.value("55", step: 10, unit: "rows") == 55, "settings: any whole number, not only the step's")
  ok(SettingFormat.number(0.98, step: 0.01, unit: "times") == "98" && SettingFormat.value("98", step: 0.01, unit: "times") == 0.98, "settings: a share as a percent")
  ok(SettingFormat.value("", step: 1, unit: nil) == nil && SettingFormat.value("a", step: 1, unit: nil) == nil, "settings: what is no number is none")
  ok(Picks.arrange(["a", "b", "c", "d"], by: ["c", "gone", "a"]) == ["c", "a", "b", "d"], "picks: dragged first, new ones after")
  ok(Picks.lands(1, moved: 70, height: 32, count: 4) == 3 && Picks.lands(1, moved: -900, height: 32, count: 4) == 0, "picks: where a drag lands, inside the list")
  ok(Picks.lands(1, moved: 15, height: 32, count: 4) == 1, "picks: under half a row stays")
  ok(Picks.move(["a", "b", "c"], from: 0, to: 2) == ["b", "c", "a"] && Picks.move(["a", "b", "c"], from: 2, to: 0) == ["c", "a", "b"], "picks: a row moved")
  let decl = PluginDeclarations.parse(["id": "p", "title": "P", "settings": [["key": "order", "kind": "choice", "title": "Order", "default": "custom",
    "choices": [["value": "custom", "title": "Custom"]]], ["key": "f", "kind": "picks", "title": "F", "orderedBy": "order"]]])
  ok(decl?.settings.first?.choices.first?.title == "Custom" && decl?.settings.first?.standard == "custom", "external: a choice and its default are read")
  ok(decl?.settings.last?.orderedBy == "order", "external: a list ordered by hand is read")
  let then = Date(timeIntervalSince1970: 0)
  ok(SettingFormat.ago(then, then + 59) == "just now" && SettingFormat.ago(then, then + 61) == "1 minute ago", "settings: how long ago")
  ok(SettingFormat.ago(then, then + 7300) == "2 hours ago" && SettingFormat.ago(then, then + 90000) == "1 day ago", "settings: in one unit")
  ok(SettingFormat.font(".AppleSystemUIFont") == "System" && SettingFormat.font("Menlo") == "Menlo", "settings: a font's name")
  let live = SettingsShare.read(from: URL(fileURLWithPath: "/nonexistent/settings.json"))
  ok(live == nil, "settings: a missing share is nil")
}

do {
  // A whole number from the bridge reads as Double and Int both, since a Swift Int was refused by
  // every `as? Double` and dropped each cheat sheet the app was sent, 2026-11-23.
  let o = JSON.decode(Data(#"{"x":200,"r":12.5}"#.utf8))?.any as? [String: Any]
  ok(o?["x"] as? Double == 200 && o?["x"] as? Int == 200, "json: a whole number reads as Double and Int")
  ok(o?["r"] as? Double == 12.5 && o?["r"] as? Int == nil, "json: a fraction reads as Double only")
}

do {
  // The Applications page, its table and its catalog read from the share, a change written back as
  // the same table, and the scan, each folder at its top only and an agent left out, 2026-11-23.
  let doc = #"{"version":1,"sections":[{"id":"applications","title":"Applications","settings":[{"id":"apptoggler.apps","title":"Applications","kind":"apps","applies":"reload","default":[],"value":{"com.x.zed":{"name":"Zed","path":"/Volumes/x/Zed.app","mode":"hides"}},"extra":[{"name":"Herdr","bundle":"h.h","style":"popup","hides":true,"placed":true,"added":false}]}]}]}"#
  let share = SettingsShare.parse(Data(doc.utf8))
  let apps = share?.sections.first?.settings.first
  ok(apps?.kind == .apps, "apps: the kind is read")
  ok(apps?.value.apps?["com.x.zed"]?.mode == "hides" && apps?.value.apps?["com.x.zed"]?.path == "/Volumes/x/Zed.app",
    "apps: the table by bundle id")
  ok(apps?.defaultValue.apps?.isEmpty == true, "apps: an empty table written as an empty list reads as empty")
  ok(apps?.catalog.first?.style == "popup" && apps?.catalog.first?.hides == true && apps?.catalog.first?.placed == true,
    "apps: the catalog, its style, hides and placement")
  let sent = (SettingValue.apps(["a.b": AppOverride(mode: "cycle")]).any as? [String: Any])?["a.b"] as? [String: Any]
  ok(sent?["mode"] as? String == "cycle" && sent?["path"] == nil, "apps: a change sends the table, nothing unset")
  let keysDoc = #"{"version":1,"sections":[{"id":"applications","title":"Applications","settings":[{"id":"keys","title":"Shortcuts","kind":"keys","default":[],"value":{"apptoggler.Chrome":"hyper+C","apptoggler.Mail":false}}]}]}"#
  let keySetting = SettingsShare.parse(Data(keysDoc.utf8))?.sections.first?.settings.first
  let keys = keySetting?.value ?? .none
  ok(keySetting?.kind == .keys, "apps: the keys kind is read")
  ok(keys.keys?["apptoggler.Chrome"] == .some("hyper+C") && keys.keys?["apptoggler.Mail"] == .some(nil),
    "apps: a key per action, a chord or none")
  let keysOut = keys.any as? [String: Any]
  ok(keysOut?["apptoggler.Mail"] as? Bool == false && keysOut?["apptoggler.Chrome"] as? String == "hyper+C",
    "apps: none is sent as false")
  ok(KeyName.words("hyper+C") == "Hyper C" && KeyName.words("hyper+space") == "Hyper Space", "apps: a chord in words")
  let calculator = AppScan.read(URL(fileURLWithPath: "/System/Applications/Calculator.app"))
  ok(calculator?.bundle == "com.apple.calculator", "apps: an application is read by its bundle id")
  let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("olm-appscan-\(getpid())")
  let nested = tmp.appendingPathComponent("Suite/Helper.app/Contents")
  let agent = tmp.appendingPathComponent("Agent.app/Contents")
  try? FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
  try? FileManager.default.createDirectory(at: agent, withIntermediateDirectories: true)
  func plist(_ dir: URL, _ o: [String: Any]) {
    if let data = try? PropertyListSerialization.data(fromPropertyList: o, format: .xml, options: 0) {
      try? data.write(to: dir.appendingPathComponent("Info.plist"))
    }
  }
  plist(nested, ["CFBundleIdentifier": "x.helper", "CFBundleName": "Helper", "CFBundlePackageType": "APPL"])
  plist(agent, ["CFBundleIdentifier": "x.agent", "CFBundleName": "Agent", "LSUIElement": true, "CFBundlePackageType": "APPL"])
  let plain = tmp.appendingPathComponent("Plain.app/Contents")
  try? FileManager.default.createDirectory(at: plain, withIntermediateDirectories: true)
  plist(plain, ["CFBundleIdentifier": "x.plain", "CFBundleName": "Plain", "CFBundlePackageType": "APPL"])
  let found = AppScan.scan([tmp]).map(\.bundle)
  ok(found == ["x.plain"], "apps: an application at the top of a folder is found, \(found)")
  ok(!found.contains("x.helper"), "apps: an application inside a folder is not looked for")
  ok(!found.contains("x.agent"), "apps: an agent with no Dock icon is left out")
  try? FileManager.default.removeItem(at: tmp)
}

print("olm-app-check, \(checks) checks, \(failures) failed")
exit(failures == 0 ? 0 : 1)
