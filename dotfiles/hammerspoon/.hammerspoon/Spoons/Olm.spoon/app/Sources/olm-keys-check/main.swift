// Step 5.1's check, docs/DESIGN-APP-KEYS.md. The resolver against the rules of lib/leader.lua's
// _resolve and its three triggers, case by case, and the shadow's pairing driven through a keymap
// written to a folder of its own, a press and a run paired, each alone logged, a held key's repeats
// taken as one press and a press while a list is up left to the list. It hears no keyboard.
//
//   olm-keys-check            exits 0 when every case held, 1 otherwise
//   olm-keys-check --live F   also resolves, for every row of the keymap share F, the press that
//                             reaches it, ~/.olm/run/keymap.json as this machine's Hammerspoon wrote it

import Foundation
import OlmConfig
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

let hyperMods: Set<Mod> = [.shift, .ctrl, .alt, .cmd]
let metaMods: Set<Mod> = [.shift, .ctrl, .alt]
let hyper = KeyLeader(name: "hyper", held: true, keyCode: 79, mods: hyperMods, ranked: true)
let meta = KeyLeader(name: "meta", held: true, keyCode: 106, mods: metaMods, ranked: false)
let A = 0, J = 38, LEFT = 123, FOUR = 21, BACKTICK = 50

func ran(_ r: Resolution?) -> String? {
  if case .runs(let row) = r { return row.id }
  return nil
}

// The triggers.
do {
  let keymap = Keymap(leaders: [hyper, meta], rows: [
    KeyRow(id: "apptoggler.Safari", leader: "hyper", key: "a", keyCode: A, mods: []),
    KeyRow(id: "capture.copy", leader: "hyper", key: "4", keyCode: FOUR, mods: [.shift]),
    KeyRow(id: "windowmanager.leftHalf", leader: "meta", key: "left", keyCode: LEFT, mods: nil, repeats: true),
    KeyRow(id: "apptoggler.Ghostty", leader: nil, key: "`", keyCode: BACKTICK, mods: [.alt]),
  ])
  let r = Resolver(keymap: keymap)
  let open: (String) -> Bool = { _ in true }
  check(ran(r.resolve(code: A, mods: [], held: [79], gate: open)) == "apptoggler.Safari", "Hyper held as F18 and A")
  check(ran(r.resolve(code: A, mods: hyperMods, held: [], gate: open)) == "apptoggler.Safari", "Hyper as four modifiers and A")
  check(r.resolve(code: A, mods: [], held: [], gate: open) == nil, "A alone passes through")
  check(r.resolve(code: A, mods: [.cmd], held: [], gate: open) == nil, "Command and A passes through")
  check(ran(r.resolve(code: FOUR, mods: [.shift], held: [79], gate: open)) == "capture.copy", "F18, Shift and 4")
  check(r.resolve(code: FOUR, mods: hyperMods, held: [], gate: open) == nil,
    "the four modifiers and 4 leave Hyper and Shift and 4 to the held key, since Shift is in the set")
  check(ran(r.resolve(code: LEFT, mods: metaMods, held: [], gate: open)) == "windowmanager.leftHalf", "META as modifiers, a catch all")
  check(r.resolve(code: LEFT, mods: metaMods.union([.cmd]), held: [], gate: open) == nil,
    "a catch all on a leader of modifiers is claimed on the set alone")
  check(ran(r.resolve(code: LEFT, mods: [.cmd], held: [106], gate: open)) == "windowmanager.leftHalf",
    "a catch all under a held key fires with any modifiers")
  check(ran(r.resolve(code: BACKTICK, mods: [.alt], held: [], gate: open)) == "apptoggler.Ghostty", "a plain combo")
  check(r.resolve(code: BACKTICK, mods: [.alt, .shift], held: [], gate: open) == nil, "a plain combo is exact")
  check(r.resolve(code: 79, mods: [], held: [79], gate: open) == nil, "the leader's own key resolves nothing")
}

// The two tier rules and the gates.
do {
  let ranked = KeyLeader(name: "r", held: true, keyCode: 80, mods: nil, ranked: true)
  let first = KeyLeader(name: "f", held: true, keyCode: 90, mods: nil, ranked: false)
  func rows(_ leader: String) -> [KeyRow] {
    [
      KeyRow(id: "\(leader).shiftJ", leader: leader, key: "j", keyCode: J, mods: [.shift], gate: "off"),
      KeyRow(id: "\(leader).anyJ", leader: leader, key: "j", keyCode: J, mods: nil),
      KeyRow(id: "\(leader).plainA1", leader: leader, key: "a", keyCode: A, mods: [], priority: 0),
      KeyRow(id: "\(leader).plainA2", leader: leader, key: "a", keyCode: A, mods: [], priority: 5),
      KeyRow(id: "\(leader).any1", leader: leader, key: "left", keyCode: LEFT, mods: nil),
      KeyRow(id: "\(leader).any2", leader: leader, key: "left", keyCode: LEFT, mods: nil),
      KeyRow(id: "\(leader).gated", leader: leader, key: "4", keyCode: FOUR, mods: [], gate: "off"),
    ]
  }
  let r = Resolver(keymap: Keymap(leaders: [ranked, first], rows: rows("r") + rows("f")))
  let gate: (String) -> Bool = { $0 != "off" }
  check(ran(r.resolve(code: J, mods: [.shift], held: [80], gate: gate)) == "r.anyJ",
    "ranked, an exact row gated off leaves the catch all to answer")
  check(r.resolve(code: J, mods: [.shift], held: [90], gate: gate) == .swallowed,
    "first exact, an exact row gated off is swallowed there")
  check(ran(r.resolve(code: A, mods: [], held: [80], gate: gate)) == "r.plainA2", "ranked, the higher priority wins")
  check(ran(r.resolve(code: A, mods: [], held: [90], gate: gate)) == "f.plainA1", "first exact, the first bound wins")
  check(ran(r.resolve(code: LEFT, mods: [], held: [80], gate: gate)) == "r.any1", "ranked, the first catch all among equals")
  check(ran(r.resolve(code: LEFT, mods: [], held: [90], gate: gate)) == "f.any2", "first exact, the last catch all")
  check(r.resolve(code: FOUR, mods: [], held: [80], gate: gate) == .swallowed, "ranked, every row gated off swallows")
  check(r.resolve(code: FOUR, mods: [], held: [90], gate: gate) == .swallowed, "first exact, every row gated off swallows")
  check(r.resolve(code: 1, mods: [], held: [80], gate: gate) == nil, "a key nothing binds passes through")
}

// The share as Hammerspoon writes it.
do {
  let json = """
  {"version":1,"leaders":[{"name":"hyper","held":true,"keyCode":79,"mods":["shift","ctrl","alt","cmd"],"ranked":true}],
   "rows":[{"id":"apptoggler.Safari","leader":"hyper","key":"a","keyCode":0,"mods":[],"repeats":false},
           {"id":"windowmanager.leftHalf","leader":"meta","key":"left","keyCode":123,"repeats":true},
           {"id":"nokey.row","leader":"hyper","key":"globe"}]}
  """
  let k = try? Keymap.parse(Data(json.utf8))
  check(k?.leaders.first?.mods == hyperMods && k?.leaders.first?.ranked == true, "a leader read")
  check(k?.rows.count == 2, "a row with no keycode left out")
  check(k?.rows[0].mods == [] && k?.rows[1].mods == nil, "an exact row and a catch all told apart")
  check((try? Keymap.parse(Data(#"{"version":2}"#.utf8))) == nil, "another version refused")
}

// Every row of a real share reached by the press that should reach it, a leader's modifiers with
// the row's own, or its held key where the modifier half leaves the row to it, and a plain combo's
// own modifiers. Another row on the same chord answering is its tier rule, which the cases above
// pin, so only a press reaching nothing or a row on another chord is a failure.
if let i = CommandLine.arguments.firstIndex(of: "--live"), i + 1 < CommandLine.arguments.count {
  let url = URL(fileURLWithPath: (CommandLine.arguments[i + 1] as NSString).expandingTildeInPath)
  if let keymap = try? Keymap.read(url) {
    let r = Resolver(keymap: keymap)
    var reached = 0
    for row in keymap.rows {
      var mods = row.mods ?? []
      var held: Set<Int> = []
      if let name = row.leader, let leader = keymap.leaders.first(where: { $0.name == name }) {
        if let base = leader.mods, row.mods.map({ $0.isDisjoint(with: base) }) ?? true, !(leader.held && row.mods == nil) {
          mods = base.union(row.mods ?? [])
        } else if leader.held, let code = leader.keyCode {
          held = [code]
        }
      }
      let got = r.resolve(code: row.keyCode, mods: mods, held: held, gate: { _ in true })
      if case .runs(let other) = got, other.keyCode == row.keyCode, other.leader == row.leader {
        reached += 1
        if other.id != row.id { print("  note \(row.id) on its chord answers \(other.id), its tier rule") }
      } else {
        check(false, "live: \(row.id), \(row.leader ?? "plain") \(row.key) with \(mods.map(\.rawValue).sorted()) held \(held), got \(String(describing: got))")
      }
    }
    checks += 1
    print("live: \(reached) of \(keymap.rows.count) rows reached by their own press, on \(keymap.leaders.map(\.name).joined(separator: ", "))")
    // The app's own keymap over this machine's files, compared with the share, step 8.3c. Nothing is
    // written, the lines are printed.
    let config = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".config/olm")
    func toml(_ name: String) -> [String: Any]? { (try? TOML.read(config.appendingPathComponent(name)))?.foundation }
    let store = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".olm/state/settings.json")
    let values = ((try? JSONSerialization.jsonObject(with: Data(contentsOf: store))) as? [String: Any])?["values"] as? [String: Any]
    let outcome = KeymapShadow.compare(keymap: AppKeymap.config(keymapFile: toml("keymap.toml"), machineApps: toml("machine/apps.toml")),
      values: values ?? [:], share: keymap, keycodes: KeyCodeTable.live(), log: nil, say: { print("live: " + $0) })
    check(outcome.differences == 0, "live: the app's own keymap binds what Hammerspoon binds")
  } else {
    check(false, "live: no keymap share at \(url.path)")
  }
}

// Step 8.6b, every list's keys document worked out by the app over this machine's files, compared
// with each ~/.olm/run/<tool>keys.json Hammerspoon wrote, value for value, pictures aside. Nothing is
// written, every difference is printed.
if CommandLine.arguments.contains("--bars") {
  let home = URL(fileURLWithPath: NSHomeDirectory())
  let config = home.appendingPathComponent(".config/olm")
  func toml(_ name: String) -> [String: Any]? { (try? TOML.read(config.appendingPathComponent(name)))?.foundation }
  let store = home.appendingPathComponent(".olm/settings.json")
  let values = ((try? JSONSerialization.jsonObject(with: Data(contentsOf: store))) as? [String: Any])?["values"] as? [String: Any]
  let run = home.appendingPathComponent(".olm/run")
  let launcher = (try? JSONSerialization.jsonObject(with: Data(contentsOf: run.appendingPathComponent("launcherkeys.json")))) as? [String: Any]
  let inputs = ListShare.inputs(keymapFile: toml("keymap.toml"), machineApps: toml("machine/apps.toml"), values: values ?? [:],
    keycodes: KeyCodeTable.live(), title: (launcher?["bar"] as? [String: Any])?["title"] as? String, iconsFile: toml("icons.toml"))
  let shadow = ListShare.shadow(inputs, run: run)
  for name in shadow.differences.keys.sorted() { for line in shadow.differences[name]!.prefix(12) { print("bars: " + line) } }
  print("bars: \(shadow.compared.count) lists compared, \(shadow.differences.count) differ, Actions dropped in "
    + shadow.idle.joined(separator: ", ") + ", stale and skipped " + shadow.stale.joined(separator: ", "))
  check(shadow.differences.isEmpty && !shadow.compared.isEmpty, "bars: every list's keys document equals Hammerspoon's")
}

// The chord engine's repeat timing, fixture 0.3f, recorded from lib/chordkey.lua by
// test/repeattiming.lua, answered by the port the app repeats a claimed key on, step 5.3.
do {
  let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  let url = here.appendingPathComponent("../../../test/fixtures/keys/repeat.json").standardizedFileURL
  if let data = try? Data(contentsOf: url), let doc = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
    let cases = doc["cases"] as? [[String: Any]] {
    for c in cases {
      let got = KeyRepeat.schedule(delay: c["delay"] as! Double, interval: c["interval"] as! Double,
        hold: c["hold"] as! Double, handler: (c["handler"] as! NSNumber).doubleValue)
      let want = (c["runs"] as! [[String: Any]]).map { ((($0["at"] as! NSNumber).doubleValue * 1000).rounded(), $0["depth"] as! Int) }
      let mine = got.map { (($0.at * 1000).rounded(), $0.depth) }
      check(mine.count == want.count && zip(mine, want).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 },
        "repeat: \(c["name"] ?? ""), wanted \(want), got \(mine)")
    }
  } else {
    check(false, "repeat: no fixture at \(url.path)")
  }
}

// The combinations the app claims for a leader it holds, as the modifier trigger claims them, and
// the leaders the share hands it.
do {
  let base: Set<Mod> = [.shift, .ctrl, .alt]
  let meta = KeyLeader(name: "meta", held: true, keyCode: 106, mods: base, ranked: false)
  let km = Keymap(leaders: [meta], rows: [
    KeyRow(id: "w.left", leader: "meta", key: "left", keyCode: 123, mods: nil),
    KeyRow(id: "w.leftShift", leader: "meta", key: "left", keyCode: 123, mods: [.shift]),
    KeyRow(id: "w.leftCmd", leader: "meta", key: "left", keyCode: 123, mods: [.cmd]),
    KeyRow(id: "w.again", leader: "meta", key: "left", keyCode: 123, mods: nil),
    KeyRow(id: "h.a", leader: "hyper", key: "a", keyCode: 0, mods: nil),
  ])
  let combos = KeyOwner.combinations(km, leader: meta, base: base)
  check(combos.count == 2, "owner: one claim per combination, a row asking for a base modifier left to the held key, \(combos)")
  check(combos.contains { $0.code == 123 && $0.mods == base }, "owner: a catch all on the base set alone")
  check(combos.contains { $0.code == 123 && $0.mods == base.union([.cmd]) }, "owner: a row's own modifier added to the base set")
  // A list key's combinations join the global rows', one already claimed by a row not claimed twice,
  // and one asking for a base modifier left to the held key as a row's is.
  let lists = [KeyOwner.ListCombo(code: 38, mods: []), KeyOwner.ListCombo(code: 123, mods: []),
    KeyOwner.ListCombo(code: 38, mods: [.cmd]), KeyOwner.ListCombo(code: 40, mods: [.shift])]
  let withLists = KeyOwner.combinations(km, leader: meta, base: base, lists: lists)
  check(withLists.count == 4, "owner: list combinations join the rows', none twice, \(withLists)")
  check(withLists.contains { $0.code == 38 && $0.mods == base }, "owner: a list key on the base set alone")
  check(withLists.contains { $0.code == 38 && $0.mods == base.union([.cmd]) }, "owner: a list key's own modifier added")
  check(!withLists.contains { $0.code == 40 }, "owner: a list key asking for a base modifier is left to the held key")
  // The plain leader claims each row with no leader on exactly its own modifiers, and resolves it.
  let plainMap = Keymap(leaders: [meta], rows: [
    KeyRow(id: "clipboard.appendCopy", leader: nil, key: "c", keyCode: 8, mods: [.ctrl, .alt]),
    KeyRow(id: "inputsources.cycle", leader: nil, key: "globe", keyCode: 179, mods: []),
    KeyRow(id: "w.left", leader: "meta", key: "left", keyCode: 123, mods: nil),
  ])
  let plainCombos = KeyOwner.combinations(plainMap, leader: KeyLeader.plain, base: [])
  check(plainCombos.count == 2, "owner: the plain leader claims only the rows with no leader, \(plainCombos)")
  check(plainCombos.contains { $0.code == 8 && $0.mods == [.ctrl, .alt] }, "owner: a plain row on its own modifiers")
  check(plainCombos.contains { $0.code == 179 && $0.mods.isEmpty }, "owner: a bare key on none")
  let plainHit = Resolver(keymap: plainMap).resolve(code: 8, mods: [.ctrl, .alt], held: [], gate: { _ in true })
  check(plainHit == .runs(plainMap.rows[0]), "owner: a plain claim resolves to its row")
  let systemShare = #"{"version":1,"leaders":[],"rows":[],"systemKeys":[179]}"#
  check((try? Keymap.parse(Data(systemShare.utf8)))?.systemKeys == [179], "owner: the keys macOS answers too are read from the share")
  check((try? Keymap.parse(Data(#"{"version":1,"leaders":[],"rows":[]}"#.utf8)))?.systemKeys.isEmpty == true,
    "owner: and none by default, every claim exclusive")
  let share = #"{"version":1,"leaders":[],"rows":[],"appKeys":["meta"]}"#
  check((try? Keymap.parse(Data(share.utf8)))?.appKeys == ["meta"], "owner: the share names the leaders the app holds")
}

// The app's own keys in place of the keymap's app rows, step 6.2b.
do {
  let hyper = KeyLeader(name: "hyper", held: true, keyCode: 79, mods: [.shift, .ctrl, .alt, .cmd], ranked: true)
  let map = Keymap(leaders: [hyper], rows: [
    KeyRow(id: "apptoggler.Finder", leader: "hyper", key: "f", keyCode: 3, mods: nil),
    KeyRow(id: "launcher.open", leader: "hyper", key: "space", keyCode: 49, mods: nil),
  ])
  let own = [
    KeyRow(id: "app:com.apple.finder", leader: "hyper", key: "e", keyCode: 14, mods: nil),
    KeyRow(id: "app:com.apple.Notes", leader: "hyper", key: "space", keyCode: 49, mods: nil),
    KeyRow(id: "app:com.apple.mail", leader: "super", key: "m", keyCode: 46, mods: nil),
    KeyRow(id: "app:com.apple.Safari", leader: nil, key: "s", keyCode: 1, mods: nil),
  ]
  let made = map.replacing("apptoggler.", with: own)
  check(made.keymap.rows.map(\.id) == ["launcher.open", "app:com.apple.finder"],
    "catalog: the keymap's apptoggler rows leave, the catalog's take their place")
  check(made.clashes.map(\.id) == ["app:com.apple.Notes", "app:com.apple.mail", "app:com.apple.Safari"],
    "catalog: a key another action holds, a leader not in use and a plain key with no modifier are left out")
}

// The app's own key table and keymap, step 8.3c, docs/DESIGN-APP-KEYMAP.md.
do {
  // test/fixtures/keys/keycodes.lua, Hammerspoon's table read on an ABC layout, each line m[name] = code
  // or m[code] = "name", the name a Lua string.
  let spoon = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
  let text = (try? String(contentsOf: spoon.appendingPathComponent("test/fixtures/keys/keycodes.lua"), encoding: .utf8)) ?? ""
  func unquote(_ s: Substring) -> String {
    var out = "", it = s.makeIterator()
    while let c = it.next() {
      guard c == "\\" else { out.append(c); continue }
      var digits = ""
      while let d = it.next() {
        if d.isNumber { digits.append(d); if digits.count == 3 { break } } else {
          if digits.isEmpty { out.append(d) } else { out.append(Character(UnicodeScalar(UInt8(digits)!))); out.append(d) }
          digits = "-"; break
        }
      }
      if digits != "-" && !digits.isEmpty { out.append(Character(UnicodeScalar(UInt8(digits)!))) }
    }
    return out
  }
  var byName: [String: Int] = [:], byCode: [Int: String] = [:]
  for line in text.split(separator: "\n") where line.hasPrefix("m[") {
    guard let close = line.range(of: "] = ") else { continue }
    let key = line[line.index(line.startIndex, offsetBy: 2)..<close.lowerBound], value = line[close.upperBound...]
    if key.hasPrefix("\"") {
      byName[unquote(key.dropFirst().dropLast())] = Int(value)
    } else if let code = Int(key) {
      byCode[code] = unquote(value.dropFirst().dropLast())
    }
  }
  check(byName.count > 100 && byCode.count > 100, "keycodes: the recorded table is read")
  // On the layout it was recorded with, the table the app makes is Hammerspoon's, both ways.
  let layout = KeyCodeTable.layoutID() ?? "?"
  if ["com.apple.keylayout.ABC", "com.apple.keylayout.US"].contains(layout) {
    let live = KeyCodeTable.live()
    for (name, code) in byName where live.byName[name] != code { check(false, "keycodes: \(name) is \(code) in Hammerspoon's table, \(live.byName[name].map(String.init) ?? "none") here") }
    for (code, name) in byCode where live.byCode[code] != name { check(false, "keycodes: \(code) is \(name) in Hammerspoon's table, \(live.byCode[code] ?? "none") here") }
    check(live.byName.count == byName.count && live.byCode.count == byCode.count,
      "keycodes: the table holds no name Hammerspoon's does not, \(live.byName.count) and \(live.byCode.count) here")
  } else {
    print("  the keycode table is compared on an ABC or US layout, and this one is \(layout)")
  }
  // A layout that types none of ; = ` and \\, Serbian Latin's keys 41, 24, 50 and 42: each name is
  // still found at its US key and spelled by what the layout types, as Hammerspoon answers it.
  do {
    let serbian: [Int: String] = [41: "č", 24: "+", 50: "<", 42: "ž", 6: "z", 16: "y", 0: "a"]
    let t = KeyCodeTable.make { serbian[$0] }
    check(t.byName[";"] == 41 && t.byName["="] == 24 && t.byName["`"] == 50 && t.byName["\\"] == 42,
      "keycodes: a name the layout does not type is found at its US key")
    check(t.byCode[41] == "č" && t.byCode[24] == "+" && t.byCode[50] == "<" && t.byCode[42] == "ž",
      "keycodes: such a key is spelled by what the layout types")
    let german = KeyCodeTable.make { [6: "y", 16: "z"][$0] }
    check(german.byName["z"] == 16 && german.byName["y"] == 6, "keycodes: a name the layout types stays where the layout puts it")
  }
  check(KeyCodeTable.standalone("Globe") && KeyCodeTable.standalone(179 as NSNumber) && !KeyCodeTable.standalone("a"),
    "keycodes: the Globe key is standalone, by name or code, and a letter is not")

  // A keymap built over a recorded-shape table: the defaults alone, a [app] key moving one, a shared
  // false freeing one and an app key in apps.toml displacing one, against a share saying the same.
  let keycodes = KeymapReader.Keycodes(byName: byName, byCode: byCode)
  let config = AppKeymap.config(keymapFile: [
    "keys": ["hyper+k": false],
    "app": ["keys": ["meta+m": "windowmanager.maximize"]],
    "hammerspoon": ["keys": ["hyper+e": false]],
  ], machineApps: ["keys": ["hyper+;": "apptoggler.Notes"]])
  let made = AppKeymap.build(keymap: config, values: [:], keycodes: keycodes)
  let own = AppKeymap.ownRows(made.built, keycodes: keycodes)
  check(own.count == 31, "keymap: the app binds 31 of its 33 defaults here, maximize moved, \(own.count)")
  // The served tools' keys the app binds itself since 9.2d2: capture after its leader's release, the
  // clipboard's plain combinations with their own modifiers.
  check(own.contains("capture.captureArea hyper any 20 - - afterRelease"), "keymap: capture waits for the release")
  check(own.contains("clipboard.appendCopy - alt+ctrl 8 - - -"), "keymap: append copy is a plain combination, \(own.filter { $0.hasPrefix("clipboard.append") })")
  check(own.contains("clipboard.open hyper any 7 - - -") && own.contains("vpn.open hyper any 35 - - -"), "keymap: a served tool's open key is the app's")
  check(!own.contains { $0.hasPrefix("tmuxSessions.") }, "keymap: Tmux stays Hammerspoon's")
  check(own.contains { $0 == "inputsources.cycle -  179 - - -" }, "keymap: the Globe key is the app's, \(own.filter { $0.hasPrefix("inputsources") })")
  check(own.contains("windowmanager.maximize meta any 46 - - -"), "keymap: [app] moves maximize to meta+m")
  check(!own.contains { $0.hasPrefix("windowmanager.maximize meta any 36 ") }, "keymap: and its default goes")
  check(!own.contains { $0.hasPrefix("caffeinate.open ") }, "keymap: a shared false frees keep awake's key")
  check(!own.contains { $0.hasPrefix("fileSearch.open ") }, "keymap: an app key in apps.toml displaces file search's")
  check(own.contains("menuSearch.open hyper any 14 - - -"), "keymap: [hammerspoon] is not read by the app")
  check(own.contains("windowmanager.moveLeft meta any 0 - repeats -")
    && own.contains("windowmanager.nextDisplay meta any 47 multipleDisplays - -"), "keymap: repeats and gates come from the defaults")
  check(made.notes.contains { $0.contains("frees the chord, so caffeinate.open") }, "keymap: the freed chord is a note")
  check(made.problems.isEmpty, "keymap: no problem, \(made.problems)")
  // What Olm Settings shows of each action's key, step 9.2a, from the same build.
  let chords = AppKeymap.chords(made)
  check(chords["windowmanager.maximize"] == "meta+m", "chords: [app]'s move is shown, \(chords["windowmanager.maximize"] ?? "none")")
  check(chords["apptoggler.Notes"] == "hyper+;", "chords: an app key of apps.toml is shown")
  check(chords["caffeinate.open"] == nil, "chords: a freed key shows none")
  check(chords["menuSearch.open"] == "hyper+e", "chords: a default is shown, \(chords["menuSearch.open"] ?? "none")")

  // Key conflicts, docs/DESIGN-APP-KEYCONFLICTS.md: the proposal a person's key displaced is said,
  // a moved or freed one is not, and two proposals on one chord bind neither.
  check(made.conflicts == [KeyConflict(id: "fileSearch.open", chord: "hyper+;", kind: .taken, others: ["apptoggler.Notes"])],
    "conflicts: the app key displacing file search's is the one conflict, \(made.conflicts)")
  check(made.notes.contains { $0.hasPrefix("fileSearch.open proposes hyper+;") }, "conflicts: and a routine line says it")
  do {
    var twin = AppKeyDefaults.all.first { $0.id == "vpn.open" }!
    twin.owner = "caffeinate"
    let clash = AppKeymap.build(keymap: AppKeymap.config(keymapFile: [:], machineApps: nil), values: [:], keycodes: keycodes,
      defaults: AppKeyDefaults.all.filter { $0.owner != "caffeinate" } + [twin])
    let ids = Set(clash.conflicts.map(\.id)), mine = AppKeymap.chords(clash)
    check(ids == ["vpn.open", "caffeinate.open"] && clash.conflicts.allSatisfy { $0.kind == .clash },
      "conflicts: two proposals on one chord are both a clash, \(clash.conflicts)")
    check(clash.conflicts.first { $0.id == "vpn.open" }?.others == ["caffeinate.open"], "conflicts: each names the other")
    check(mine["vpn.open"] == nil && mine["caffeinate.open"] == nil, "conflicts: and neither is bound")
    let twins = AppKeyDefaults.all.filter { $0.owner != "caffeinate" } + [twin]
    let taken = AppKeymap.build(keymap: AppKeymap.config(keymapFile: ["keys": ["hyper+p": "vpn.open"]], machineApps: nil),
      values: [:], keycodes: keycodes, defaults: twins)
    check(AppKeymap.chords(taken)["vpn.open"] == "hyper+p" && taken.conflicts.map(\.id) == ["caffeinate.open"]
      && taken.conflicts.first?.kind == .taken, "conflicts: the person taking the chord for one leaves the other displaced, \(taken.conflicts)")
    let moved = AppKeymap.build(keymap: AppKeymap.config(keymapFile: ["keys": ["hyper+v": "vpn.open"]], machineApps: nil),
      values: [:], keycodes: keycodes, defaults: twins)
    check(AppKeymap.chords(moved)["vpn.open"] == "hyper+v" && AppKeymap.chords(moved)["caffeinate.open"] == "hyper+p"
      && moved.conflicts.isEmpty, "conflicts: moving one of two ends the clash, the other bound, \(moved.conflicts)")
    let freed = AppKeymap.build(keymap: AppKeymap.config(keymapFile: [:], machineApps: nil),
      values: ["keys": ["caffeinate.open": false]], keycodes: keycodes, defaults: twins)
    check(AppKeymap.chords(freed)["vpn.open"] == "hyper+p" && AppKeymap.chords(freed)["caffeinate.open"] == nil
      && freed.conflicts.isEmpty, "conflicts: setting one of two to none in Olm Settings ends the clash, \(freed.conflicts)")
  }
  do {
    // Remove on a displaced key, Olm Settings saving the action as none, drops its proposal too.
    let held = AppKeymap.build(keymap: AppKeymap.config(keymapFile: ["keys": ["hyper+p": "caffeinate.open"]], machineApps: nil),
      values: ["keys": ["vpn.open": false]], keycodes: keycodes)
    check(AppKeymap.chords(held)["vpn.open"] == nil && AppKeymap.chords(held)["caffeinate.open"] == "hyper+p"
      && held.conflicts.isEmpty, "conflicts: a displaced key removed is no conflict, \(held.conflicts)")
    let before = AppKeymap.build(keymap: AppKeymap.config(keymapFile: ["keys": ["hyper+p": "caffeinate.open"]], machineApps: nil),
      values: [:], keycodes: keycodes)
    check(before.conflicts.map(\.id) == ["vpn.open"], "conflicts: and before it is removed it is one, \(before.conflicts)")
  }
  do {
    let off = AppKeymap.build(keymap: AppKeymap.config(keymapFile: ["keys": ["hyper+n": "vpn.open"]], machineApps: nil),
      values: ["plugins.off": ["vpn"]], keycodes: keycodes)
    check(AppKeymap.chords(off)["vpn.open"] == nil, "switched off: a plugin's keys go with it, the person's too")
    check(off.conflicts.isEmpty && off.problems.isEmpty, "switched off: and nothing is a conflict or a problem, \(off.conflicts) \(off.problems)")
    check(off.notes.contains { $0.contains("vpn.open waits, since vpn is switched off") }, "switched off: the person's key waits, said")
  }
  let share = Keymap(leaders: [], rows: [
    KeyRow(id: "caffeinate.open", leader: "hyper", key: "k", keyCode: 40, mods: nil),
    KeyRow(id: "windowmanager.moveLeft", leader: "meta", key: "a", keyCode: 0, mods: nil, repeats: true),
    KeyRow(id: "apptoggler.Notes", leader: "hyper", key: ";", keyCode: 41, mods: nil),
  ])
  let diff = AppKeymap.differences(own: own, shared: AppKeymap.sharedRows(share))
  check(diff.filter { $0.side == "hammerspoon" }.map(\.row) == ["caffeinate.open hyper any 40 - - -"],
    "keymap: a row only Hammerspoon binds is a difference, an app toggle is not compared")
  check(diff.filter { $0.side == "app" }.count == 30, "keymap: and every row only the app binds, \(diff.count)")

  // The keymap the app binds, step 8.3d: the rows it runs and no other, on the leaders as read, and the
  // chords it names of each leader, its base set with the row's own.
  let windowsOnly = AppKeymap.keymap(made, keycodes: keycodes, runs: { $0.hasPrefix("windowmanager.") })
  check(windowsOnly.rows.count == 16 && windowsOnly.rows.allSatisfy { $0.leader == "meta" },
    "bind: only the rows the app runs, the window manager's sixteen on meta, \(windowsOnly.rows.count)")
  check(windowsOnly.rows.contains { $0.id == "windowmanager.maximize" && $0.keyCode == 46 },
    "bind: with the [app] side's move")
  check(windowsOnly.rows.contains { $0.id == "windowmanager.moveLeft" && $0.repeats }
    && windowsOnly.rows.contains { $0.id == "windowmanager.nextDisplay" && $0.gate == "multipleDisplays" },
    "bind: a row's repeat and gate carried")
  let metaLeader = windowsOnly.leaders.first { $0.name == "meta" }
  check(metaLeader?.composite == true && metaLeader?.mods == [.shift, .ctrl, .alt], "bind: META as shipped, a held key and its three modifiers")
  check(windowsOnly.leaders.first { $0.name == "hyper" }?.ranked == true, "bind: Hyper ranked as shipped")
  if let metaLeader, let base = metaLeader.mods {
    let chords = KeyOwner.combinations(windowsOnly, leader: metaLeader, base: base)
    check(chords.count == 16 && chords.allSatisfy { $0.mods == base }, "bind: one chord per row, each META's three modifiers, \(chords.count)")
  }
  let opens = AppKeymap.keymap(made, keycodes: keycodes, runs: { $0 == "launcher.open" || $0 == "menuSearch.open" })
  check(opens.rows.map(\.id).sorted() == ["launcher.open", "menuSearch.open"] && opens.rows.allSatisfy { $0.leader == "hyper" },
    "bind: an open key the app runs, and the lock it does not left out")

  // The Leaders page's values, a key moved and a sheet turned off, laid over the shipped leaders.
  let leaned = AppKeymap.savedLeaders(["leaders": [String: Any]()],
    ["leader.meta.key": "rightCommand", "leader.meta.sends": "fkey", "leader.hyper.sheet": false]) as? [String: Any]
  let leaders = leaned?["leaders"] as? [String: Any]
  check((leaders?["meta"] as? [String: Any])?["key"] as? String == "rightCommand", "leaders: a saved key and send become the entry")
  check((leaders?["hyper"] as? [String: Any])?["sheet"] as? Bool == false, "leaders: a saved sheet becomes the entry")
  check(leaders?["super"] == nil, "leaders: a leader saved as shipped is left alone")
  let kept = AppKeymap.savedLeaders(["leaders": ["meta": ["key": "f13"]]], ["leader.meta.key": "rightCommand"]) as? [String: Any]
  check(((kept?["leaders"] as? [String: Any])?["meta"] as? [String: Any])?["key"] as? String == "f13",
    "leaders: a leader keymap.toml names keeps the file's")
  let saved = AppKeymap.savedKeys(["keys": ["hyper+k": "caffeinate.open", "hyper+e": "menuSearch.open"]],
    ["keys": ["caffeinate.open": "hyper+j", "launcher.lock": "hyper+E"]])
  let savedKeys = (saved.0 as? [String: Any])?["keys"] as? [String: Any]
  check(savedKeys?["hyper+j"] as? String == "caffeinate.open" && savedKeys?["hyper+k"] == nil,
    "saved keys: a key set in Olm Settings replaces the file's")
  check(savedKeys?["hyper+E"] == nil && saved.1.count == 1, "saved keys: one another action holds in the file is left out with a line")
}

// Step 8.6e1, the hold that shows a modifier leader's sheet, lib/leader/triggers/modifier.lua's reveal.
do {
  let hyper: Set<Mod> = [.shift, .ctrl, .alt, .cmd], meta: Set<Mod> = [.shift, .ctrl, .alt]
  var h = SheetHold(leaders: ["hyper": hyper, "meta": meta])
  check(h.flags([.shift]) == [], "sheet hold: a set that is no leader's arms nothing")
  check(h.flags([.shift, .ctrl]) == [], "sheet hold: a part of a leader's set arms nothing")
  check(h.flags(meta) == [.arm("meta")], "sheet hold: exactly META's set arms META")
  check(h.flags(meta) == [], "sheet hold: the same set again, a change of fn or Caps Lock alone, is no change")
  check(h.flags(hyper) == [.disarm, .arm("hyper")], "sheet hold: a fourth modifier moves the arm to Hyper")
  check(h.fired("meta", live: hyper, allowed: true) == [], "sheet hold: a delay replaced by another shows nothing")
  check(h.fired("hyper", live: hyper, allowed: true) == [.show("hyper")], "sheet hold: the delay passing shows the sheet")
  check(h.keyDown() == [.hide], "sheet hold: a key down takes the sheet down")
  check(h.flags(hyper) == [], "sheet hold: a key does not reset the set heard")
  _ = h.flags([])
  check(h.flags(hyper) == [.arm("hyper")] && h.keyDown() == [.disarm], "sheet hold: a key before the delay disarms it")
  _ = h.flags([])
  _ = h.flags(hyper)
  check(h.fired("hyper", live: meta, allowed: true) == [], "sheet hold: a set no longer held when the delay passes shows nothing")
  _ = h.flags([])
  _ = h.flags(hyper)
  check(h.fired("hyper", live: hyper, allowed: false) == [], "sheet hold: no sheet over an open list")
  _ = h.flags([])
  _ = h.flags(hyper)
  _ = h.fired("hyper", live: hyper, allowed: true)
  check(h.poll(live: hyper) == [], "sheet hold: the poll leaves a held sheet up")
  check(h.poll(live: []) == [.hide] && h.lastSet == nil, "sheet hold: the poll takes down a sheet whose release the tap missed, and forgets the set")
  check(h.flags(hyper) == [.arm("hyper")], "sheet hold: after a missed release the next hold arms again")
  _ = h.fired("hyper", live: hyper, allowed: true)
  check(h.flags(meta) == [.hide, .arm("meta")], "sheet hold: a change of set takes the sheet down and arms the new leader")
}

// Step 8.6e3, the app's share of the remapping table, merged beside another tool's.
do {
  let caps = KeyAllocation.usage["capsLock"]!, f18 = KeyAllocation.usage["f18"]!
  let ropt = KeyAllocation.usage["rightOption"]!, f16 = KeyAllocation.usage["f16"]!
  let lctl = KeyAllocation.usage["leftControl"]!, lcmd = KeyAllocation.usage["leftCommand"]!
  let ours = RemapTable.entries(["remaps": [["name": "hyper", "key": "capsLock", "target": "f18"],
    ["name": "meta", "key": "rightOption", "target": "f16"]]])
  check(ours == [.init(src: caps, dst: f18), .init(src: ropt, dst: f16)], "remap: the allocation's remaps are the app's entries")
  check(RemapTable.entries(["remaps": [] as [Any]]).isEmpty, "remap: a leader of modifiers alone remaps nothing")
  let other = RemapTable.Entry(src: lctl, dst: lcmd)
  check(RemapTable.merged([other], ours) == [other] + ours, "remap: another tool's entry stays when the app merges")
  check(RemapTable.merged([.init(src: caps, dst: lctl), other], ours) == [other] + ours,
    "remap: an entry on a key the app remaps is replaced, never doubled")
  check(RemapTable.merged(ours, ours) == ours, "remap: merging again changes nothing")
  check(RemapTable.without([other] + ours, ours) == [other], "remap: taking the app's out leaves the other tool's")
  check(RemapTable.without([.init(src: caps, dst: lctl)], ours) == [.init(src: caps, dst: lctl)],
    "remap: an entry the app did not make is never taken out")
}

// Step 8.6e3, where a key pressed under a held leader goes.
do {
  let hyper = KeyLeader(name: "hyper", held: true, keyCode: 79, mods: [.shift, .ctrl, .alt, .cmd], ranked: true)
  let meta = KeyLeader(name: "meta", held: true, keyCode: 106, mods: [.shift, .ctrl, .alt], ranked: false)
  let shared = Keymap(leaders: [hyper, meta], rows: [
    KeyRow(id: "apptoggler.Finder", leader: "hyper", key: "f", keyCode: 3, mods: []),
    KeyRow(id: "capture.region", leader: "hyper", key: "4", keyCode: 21, mods: [], afterRelease: true),
    KeyRow(id: "clipboard.open", leader: "hyper", key: "v", keyCode: 9, mods: [], gate: "off"),
    KeyRow(id: "windowmanager.left", leader: "meta", key: "h", keyCode: 4, mods: [], repeats: true),
  ])
  let own = Keymap(leaders: [], rows: [
    KeyRow(id: "apps.com.apple.finder", leader: "hyper", key: "f", keyCode: 3, mods: []),
    KeyRow(id: "windowmanager.left", leader: "meta", key: "h", keyCode: 4, mods: [], repeats: true),
  ])
  let routes = HeldRoutes(own: own, shared: shared, replaced: "apptoggler.", serving: ["hyper", "meta"],
    lists: ["hyper": [KeyOwner.ListCombo(code: 38, mods: [])]])
  let gate: (String) -> Bool = { $0 != "off" }
  check(routes.leader(fkey: 79)?.name == "hyper" && routes.leader(fkey: 106)?.name == "meta" && routes.leader(fkey: 80) == nil,
    "held routes: each served leader by its function key")
  if case .app(let row)? = routes.target("hyper", code: 3, mods: [], gate: gate) {
    check(row.id == "apps.com.apple.finder", "held routes: the app's own key stands in for the toggler's row")
  } else { check(false, "held routes: the app's own key stands in for the toggler's row") }
  if case .hammerspoon(let row)? = routes.target("hyper", code: 21, mods: [], gate: gate) {
    check(row.afterRelease, "held routes: a row Hammerspoon runs goes there, its release wait with it")
  } else { check(false, "held routes: a row Hammerspoon runs goes there, its release wait with it") }
  check(routes.target("hyper", code: 9, mods: [], gate: gate) == .swallowed, "held routes: a row gated off is a no op")
  check(routes.bound("hyper", code: 9, mods: []) != nil, "held routes: and its key is still swallowed")
  check(routes.bound("hyper", code: 7, mods: []) == nil, "held routes: a key no row sits on passes on")
  check(routes.bound("hyper", code: 3, mods: [.shift]) == nil, "held routes: nor one with modifiers its row does not ask for")
  check(routes.bound("meta", code: 4, mods: [])?.repeats == true, "held routes: a repeating row's autorepeat is handed on")
  check(routes.bound("hyper", code: 3, mods: [])?.repeats == false, "held routes: a row that does not repeat swallows its autorepeat")
  check(routes.bound("hyper", code: 38, mods: [])?.list == true, "held routes: a list binding alone keeps its key")
  check(routes.target("hyper", code: 38, mods: [], gate: gate) == nil, "held routes: with no global row behind it")
  check(routes.target("hyper", code: 4, mods: [], gate: gate) == nil, "held routes: another leader's row is not this one's")
  let alone = HeldRoutes(own: own, shared: Keymap(leaders: [KeyLeader(name: "hyper", held: false, keyCode: nil,
    mods: [.shift, .ctrl, .alt, .cmd], ranked: true)], rows: shared.rows), serving: ["hyper"], lists: [:])
  check(alone.leaders.isEmpty, "held routes: a leader of modifiers alone, a key another tool sends, is never served")
}

// Step 8.6e4, what a held key says under secure input.
do {
  check(SecureNotice.holders([["kCGSSessionUserNameKey": "a"], ["kCGSSessionSecureInputPID": NSNumber(value: 412)]]) == [412],
    "secure notice: the holder is read from the session that records one")
  check(SecureNotice.holders([]).isEmpty, "secure notice: no session, no holder")
  check(SecureNotice.message(holder: "Safari", leader: "Hyper")
    == "Safari holds secure input", "secure notice: a known holder is named, in short, 2026-12-10")
  check(SecureNotice.message(holder: nil, leader: "Hyper")
    == "Secure input is on",
    "secure notice: an unknown one is not")
  check(SecureNotice.spelled("hyper") == Kbd.hyper.glyph + "\u{2009}Hyper" && SecureNotice.spelled("super2") == "Super2",
    "secure notice: a shipped leader is spelled with its symbol, a named one by its word")
}

print("olm-keys-check, \(checks) checks, \(failures) failed")
exit(failures == 0 ? 0 : 1)
