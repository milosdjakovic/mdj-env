# Step 8.3, the keymap in the app

Written 2026-12-02 for Milos to read before anything is built. `docs/PLAN-STANDALONE.md` 8.3 is the
step, and the goal paragraph there is the rule it serves: two independent Olms, neither starting,
quitting or opening a window in the other, either free to take a key from the other.

## Where the keys are today

Olm.app holds every Hyper, META and plain chord while it runs, `appKeys = ["meta", "hyper", "plain"]`
in `migration.toml`, and none of it is the app's own.

1. **Hammerspoon compiles the keymap.** `lib/keymap.lua` reads `keymap.toml`, the machine's
   `apps.toml` and every plugin's `defaults.bindings`, and `lib/keyshare.lua` writes the result to
   `~/.olm/run/keymap.json`, 54 rows on this machine. The app reads that file, `OlmKeys/Keymap.swift`.
2. **Hammerspoon lends the keys.** When a session opens the app asks `releaseKeys` for whole leaders,
   Hammerspoon lets go of their combinations, and takes them back the moment the socket goes.
3. **Hammerspoon runs most of them.** The app runs an app toggle and a window key itself, 34 of the
   54 rows. The other 20, capture, the clipboard, emoji, VPN, the colour picker, input sources, System
   Settings panes and the open keys of the lists Hammerspoon still runs, go back as `runKey`.
4. **The list keys come back too.** A Hyper list key pressed over an app list is answered by
   Hammerspoon's list pass, `listKey`, and the bar and field keys of each app list are read from
   `~/.olm/run/<tool>keys.json`, which is 8.6.

So with Hammerspoon quit, Olm.app has no keys at all, and with the app quit Hammerspoon has all of
them back. That is the dependency this step removes from the app's side.

## What 8.3 builds

**8.3a The reader in Swift.** `keymap.toml`, the `leaders`, `roles` and `lists` sections and
`machine/apps.toml` read by the app, with the same problem lines. Held to `test/fixtures/keys/rules.json`
and the keymap fixtures `olm-fixtures` already replays, so the port and the Lua cannot disagree.

**8.3b The app's own defaults.** Each plugin the app runs declares its default bindings in its Swift
manifest, the values its Lua manifest holds today. While both exist, a dry gate check compares the
two, so a default changed on one side and not the other is a finding, not a drift.

**8.3c The build in Swift.** The app's rows built from 8.3a over 8.3b, with the collision checks
and the leaders' policy, and compared with `keymap.json` at every load while Hammerspoon still
writes it, each difference one log line, as every shadow before it. Nothing changes for a person
here.

**8.3d The flip.** The app binds from its own rows and stops reading `keymap.json`. It binds only
the chords whose action it runs itself. A chord whose action is still Hammerspoon's is not bound by
the app at all, so `runKey` retires, and Hammerspoon keeps that key whether or not the app runs.
As more plugins move into the app, stages 6 and 7, their keys move with them.

## Decisions for Milos

1. **How the two meet on one chord.** Today Hammerspoon lets go of a leader when the app asks.
   That is the app overriding Hammerspoon, which the goal allows, but it is still a handshake over
   the bridge, and it goes when the bridge goes, so the end state needs an answer without one.
   - **A, recommended.** Each side binds what its own config says and nothing tells the other. A
     chord both want is settled the way it is between any two apps, by turning it off on one side,
     a `false` in that side's keymap. Until the bridge goes, the handshake stays as it is, narrowed
     to the chords the app runs, so nothing changes for a person during 8.3.
   - **B.** Keep the handshake for good. It ends with the bridge, so Olm.app in its own repository
     would carry a protocol only Hammerspoon's Olm speaks.
2. **One keymap file or two.** Both read `~/.config/olm/keymap.toml` today, so under A a `false`
   written there turns the chord off on both sides.
   - **Recommended,** a section of the same file naming its side, `[app]` read by Olm.app alone and
     `[hammerspoon]` by Hammerspoon's Olm alone, each laid over the shared keys, so one file still
     holds every key a person sets and either side can be turned off per chord.
   - Or two files, which suits two repositories but splits what a person sets in two.
3. **The leader keys on a machine without kanata.** Hyper as Caps Lock is a `hidutil` remap that
   Hammerspoon applies and clears on quit. This machine runs kanata, which sends the real modifiers
   both sides already hear, so nothing is needed here. On a machine without kanata the app would
   need its own remap, which is `lib/keyremap.lua` ported, and is left to 5.4 unless you want it in
   this step.

## Decided

Milos answered on 2026-12-02. One, A: each side binds what its own config says and a chord both want
is turned off on one side, the handshake kept until the bridge goes, narrowed to the chords the app
runs. Two, one file with two sections, `[app]` and `[hammerspoon]` in `keymap.toml`, each read by its
own side alone and laid over the shared keys. Three was not asked and stays with 5.4.

## Order and gates

8.3a, 8.3b and 8.3c each land on their own with the dry suite, the units, `olm-fixtures` and
`swift build --product Olm`, and change nothing a person sees. 8.3d is the flip, tried by Milos
before its box is ticked, backed out by `appKeys` as today.

## As built

**8.3a, 2026-12-02.** `app/Sources/OlmKeys/KeymapReader.swift` ports `readConfig`, `forSide`,
`parseChord`, `mods`, `modsText` and `keyName` over Foundation values, so the TOML the app parses
and the JSON the fixtures record read alike, every problem and note word for word.
`app/Sources/OlmKeys/KeyAllocation.swift` ports `lib/keyremap.lua`'s allow list and `allocate`.
`olm-fixtures` gained a `calls` runner, which drives the Swift port with each recorded call and
answers a recorded function, `allocate` or `standalone`, from its own recording. It replays the seven
`readConfig` calls the root makes through the keymap fixtures, the 145 calls `test/keymap-person.lua`
makes into the reader, recorded as `test/fixtures/keys/reader.json`, the 17 of
`test/fixtures/keys/remap.json` and the four `modsText` cases, and each `readConfig` a second time
with the app's own allocation, 1165 passing in all. A table the recorder writes as `$map`, a number
key beside string ones, is read back as Lua keyed it. Nothing reads the port yet, which is 8.3c.

**8.3b, 2026-12-02.** `app/Sources/OlmKeys/AppKeyDefaults.swift` lists the 21 default keys of the
plugins the app has, the launcher's open and lock, the open keys of file search, menu search and keep
awake, and the window manager's sixteen, each with its role, repeat, gate and description. No Swift
manifest of a core plugin carried keys before, so the list is its own file rather than a field of
one. `olm-fixtures` holds it both ways to the rows `lib/keymap.lua`'s `build` recorded in every
`test/fixtures/keys/keymap-fixture*.json`: every default Lua shipped for those owners is in the list,
and every entry of the list is one some recorded build shipped, so a key changed on either side
fails, which a deliberate change of one key showed. An app key has no default, each a line in the
machine's `apps.toml`, which 8.3c reads.

**8.3c, 2026-12-02.** `app/Sources/OlmKeys/KeymapBuild.swift` ports `build`, `slotOf`, `chordText`,
`collisions`, `leadersInUse` and `refusePluginKeys` over the same Foundation values, a function a row
runs carried through as an opaque value. Each source is read on its own as Lua's `pcall` reads it, so
an injected function that throws drops that source's rows with the same problem line. `olm-fixtures`
replays all 28 recorded `build` calls, the 21 of `test/fixtures/keys/rules.json` and the seven keymap
fixtures', answering a recorded function from its recording, and two deliberate changes, one note's
wording and the composite check, failed three of them. `app/Sources/OlmKeys/KeyCodeTable.swift` builds
the table `hs.keycodes.map` holds, the keys that type a character named through `UCKeyTranslate` on the
layout in use and the rest by fixed names, with the Globe key, and `olm-keys-check` holds it both ways
to `test/fixtures/keys/keycodes.lua` on an ABC or US layout. `app/Sources/OlmKeys/AppKeymap.swift` is
the app's keymap: `lib/config.lua`'s keymap, the machine's app keys under the file's, read from the
`[app]` side, the root's `savedKeys` and `savedLeaders` laid over it from the settings store, read with
a copy of `SHIPPED_LEADERS` that `olm-fixtures` holds to the one every keymap fixture's `readConfig`
was handed, and built over the defaults of 8.3b. A keymap entry naming an action of a plugin the app
does not have yet is laid out as a row too, so its chord displaces a default as it does in
Hammerspoon. Each time the app takes the keys it compares its bound rows of its own plugins with the
rows `keymap.json` holds for them, id, leader, modifiers, key code, gate, repeat and release wait, and
a row on one side only is a line in `~/.olm/log/shadow-keymap.jsonl`, counted in
`shadow-keymap-count.json`. `olm-keys-check --live` runs the same comparison over this machine's files
and writes nothing; on 2026-12-02 the 21 keys matched. The list keys stay Hammerspoon's, 8.6.

Building it found that `lib/config.lua` built `cfg.keymap` from the five shared sections alone, so the
`[hammerspoon]` and `[app]` sections of the first piece never reached `forSide` on a real load, while
`test/keymap-person.lua`, which hands `forSide` a table, passed. `lib/config.lua` carries both now, and
`test/config-sides.lua`, run by `test/config.sh`, reads a real file through it and fails without the fix.

**8.3d, 2026-12-02, tried by Milos the same day, every key working with the app quit and opened again.** The app binds from its own keymap. `AppKeymap.keymap`
turns the 8.3c build into the `Keymap` the owner claims, the leaders as the reader settled them and
the bound rows of the app's own plugins whose action it runs now, and the app catalog's keys are laid
over it as before. Which actions it runs is `runsItself` in `Sources/Olm/main.swift`: a window key
while `windowsInApp` is on, it may act and `WindowRun` has the action, the launcher's open key while
`launcherFlip` is on, a list's open key while `serves` names the list, and an app key while it may
act. The launcher's lock is not among them and stays Hammerspoon's. The switches are read from
`migration.toml` by the app, and `keymap.json` only by the 8.3c shadow while Hammerspoon writes it.
`KeyOwner.take` names each leader's chords, its base set with each row's own modifiers, in
`releaseKeys`, and `lib/leader/triggers/modifier.lua`'s `release` disables those combinations alone,
the rest of the leader, its held key and its sheet staying Hammerspoon's, `test/leaders.lua` and
`test/bridge.lua`. A claimed chord a list key also sits on still asks `listKey` first, and every
other list key stays Hammerspoon's until 8.6. The app runs every press it claims, a window key on
`WindowRun`, an app key on `AppFocus`, an open key by opening the list as the URL Hammerspoon's served
key sent, with Olm's placement read at the press, and sends `keyRan` so the sheet goes down. `runKey`
retired on both sides. Accessibility given or taken takes the keys again, since which keys the app
runs follows it. `olm-keys-check` holds the bound keymap, only the rows run, the `[app]` move, the
repeat and gate carried, META and Hyper as shipped, and one chord per row on META's three modifiers.
Backed out by `appKeys = []`, Hammerspoon then keeping every key.
