# Step 8.6, the bars, the panes, the cheat sheets and the held keys in the app

Step 8.6 of `docs/PLAN-STANDALONE.md`. Written on 2026-12-08, after 8.4 and 8.5. Milos added the held
leader keys to this step on 2026-12-08.

## What it is today

Three things the app shows are still laid out by Hammerspoon, and one thing it needs is still done
by Hammerspoon.

- **The bottom bar, the info pane, the actions pane and a list's field keys.** At every load the
  bridge writes `~/.olm/run/<tool>keys.json` for each list, from `lib/hints.lua`'s `appShare`. That is
  the bar model, `bottomBarModel`, at rest and with the actions pane open, flattened by the swift
  view's `barShare`, plus the pane's rows, `rowsFor`, and every key the list's own field answers.
  The bindings it reads are the plan's contexts: each manifest's `surface` block built by
  `lib/surface.lua` over Olm's own list keys, `keymap.listDefaults`, with the person's `lists`
  section laid over them by `keymap.applyLists`. The app reads the file in `Bars.read`, in
  `OlmCore/Bars.swift`. A plugin installed from outside has its bar laid out by the app,
  `Plugins.bars`, from the launcher's file.
- **The cheat sheets.** Hammerspoon decides when a sheet shows, builds its content with
  `host/leadersheet` over `hints.sheetRows`, lays it out with `lib/cheatsheet.lua`, and sends the
  drawn elements to the app, which only puts them on glass, `OlmCore/SheetHost.swift`, while
  `sheetsInApp` is on.
- **The held leader keys.** Hammerspoon remaps Caps Lock and Right Option to F18 and F16 with
  `hidutil`, `lib/keyremap.lua`, and its ChordKey tap, `lib/chordkey.lua`, holds them: a tap of
  Caps Lock toggles it, a hold shows the sheet, a chord runs or passes on. The app claims only the
  modifier combinations of its own rows through Carbon, `OlmKeys/KeyOwner.swift`.

## Parity, what must not be lost

1. Every bar, both floating panes and every field key, word for word and key for key, for every list
   in both halves, the person's `lists` section and `roles` included.
2. A key moved in `keymap.toml` or saved in Olm Settings moves in the bar, the info pane, the actions
   pane and the sheet at the next open, as a reload does today.
3. Each sheet's rows, groups, headings, icons, running and dormant apps, gates and layout.
4. The tap of Caps Lock, the hold delay, the sheet only over no open list, driven repeat on META,
   passthrough of a free chord, and the remap cleared when the holder quits.
5. Hammerspoon's Olm keeps all of this for itself while it runs alone. Only one side may hold a
   physical key at a time, so the app holds them only while it serves them, and Hammerspoon stands
   aside then, the rule every served tool follows.

## The pieces

- **8.6a, the pure half.** `keymap.applyLists`, `nav.fieldKeys`, `hints.bottomBarModel`,
  `hints.rowsFor` and `hints.actionKinds` ported, the list keys in
  `OlmKeys/ListKeys.swift` beside the keymap they come from, the bar in a new target, held to the recorded cases: 7 `applyLists`, 7 `fieldKeys` and 23 `bottomBarModel`,
  with `rowsFor` recorded fresh. The swift view's `barShare`, which flattens the model into the
  file the app reads, is held by 8.6b's shadow against every real `<tool>keys.json`, since its one
  recorded call is an empty bar.
- **8.6b, each list's keys worked out by the app, in shadow.** Every list's `surface` block written
  out of the manifests once, as `CorePlugins` was, held to a case recorded from every manifest. The
  app builds each list's contexts with `lib/surface.lua`'s rules over `listDefaults`, lays the
  person's `lists` section over them, and compares the document it would read with
  `<tool>keys.json` whenever that file changes, in `~/.olm/log/shadow-bars.jsonl`.
- **8.6c, the flip of the bars.** `barsInApp` in `migration.toml`. `Bars.read` asks the app's own
  answer first, and the external plugins' bars are built the same way, no longer from the launcher's
  file.
- **8.6d, the sheets laid out by the app.** Hammerspoon lays each sheet out and sends it as drawn
  canvas elements in the `sheet` notification, which the app only paints. Four pieces, each its own
  commit. d1, the model: `host/leadersheet`'s `ownSections` and the show's `sections`, its blocks,
  sections, fades, app grid and gate, ported to `SheetModel` and held to recorded sheets. d2, the
  rows: what `hints.sheetRows` reads, kept by the app, the manifests' order, each plugin's
  `cheatSheetOrder`, each descriptor's group and a tool's detail, over the app's keymap with the
  keys Hammerspoon still binds for it, `AppKeyDefaults.listed`, and the app keys from the app's own
  catalog. d3, the grid: `lib/cheatsheet.lua`'s arithmetic and the kit nodes it places, answering
  the same elements the notification carries, so the app paints them as it does now and nothing on
  screen changes, held to recorded sheets with every measurement stated by the case. A picture is
  compared by its place and what it stands for, an app's bundle, never by its bytes. d4, the shadow
  and the flip: the notification names its leader, the app compares its own sheet with each one it
  is sent, in `~/.olm/log/shadow-sheets.jsonl`, and `sheetsLaidInApp` in `migration.toml` draws the
  app's own. Hammerspoon still says when.
- **8.6e, the held keys.** The remap through `hidutil` from the app, `KeyAllocation` already ported, a
  tap that swallows, with ChordKey's hold, tap, chord and passthrough ported and held to recorded
  timelines, the sheet's timing with it. `leadersInApp` in `migration.toml`, Hammerspoon's held
  triggers standing aside while the app serves them, as `appServes` does for a tool. It needs the
  Accessibility grant the app already asks for and Input Monitoring.

Each piece is its own commit, and none changes what a person sees before its flip.

## As built

**8.6a, first half, 2026-12-08.** `app/Sources/OlmKeys/ListKeys.swift` ports `keymap.applyLists`, with
`navigationProblems`, and the keys half of `nav.fieldKeys`, over the same tables the Lua reads.
`olm-fixtures` replays the 7 recorded `applyLists` cases, comparing the problems, the notes and every
list's bindings after the call, and the 7 `fieldKeys` cases. All 14 pass. The watcher half of
`fieldKeys`, what a key down runs, is the app's already, `Bars.verb`.

**8.6a, the bar model, 2026-12-08.** `app/Sources/OlmKeys/Kbd.swift` ports `lib/kbd.lua`'s
vocabulary, the keys, `named`, `leader`, `binding`, `modifiers`, `physical` and a chord's text and
wire shape. It is the one other file the dry gate's key rule skips, `test/drygate-kbd.lua`, since
the app will spell every chord it lays out itself. `app/Sources/OlmKeys/BarModel.swift` ports
`bottomBarModel` with `chordFor`, `labelFor`, the info pane's badges and `actionKinds`, every
collaborator a closure, and answers the Lua's table with `Chord` values. `actionKinds` reads the
lists in name order where the Lua reads them in `pairs` order, which only matters for an action two
lists class differently. `olm-fixtures` replays the 23 recorded cases, reading `$key` and `$chord`
back as keys and chords and writing the answer the recorder's way. All pass, and one word changed in
the port failed 4 of them, so the comparison holds.

**8.6a, the actions pane, 2026-12-08.** `BarModel.rows` ports `rowsFor` and `sectioned`, the hosted
verbs and their closes included. `test/fixtures-record.sh` now records `rowsFor` beside
`bottomBarModel` from `test/keymap-person.lua`, 7 cases, and the 23 bar cases came out of the new
recording unchanged. All 30 pass. 8.6a is done.

**8.6b, the lists built by the app, 2026-12-08.** `app/Sources/OlmKeys/CoreSurfaces.swift` holds
every list's `surface` block, 24 of them keyed by context name, and Olm's own list keys,
`keymap.listDefaults`, written out of a recorded root run, as `CorePlugins` was.
`app/Sources/OlmKeys/Surfaces.swift` ports `surface.context`, and `Surfaces.contexts()` builds
every list's bindings before the person's lists section. `test/fixtures-record.sh` records
`test/fixtures/keys/surfaces.json` from the keymap fixture's root run, every call the resolver makes
into `surface.context`. `olm-fixtures` replays the 24 cases and holds the app's data to the blocks
and the all layer the root handed in, so a manifest changed on one side fails there. Nothing in the
root answers a binding's `needs`, so no binding is dropped in a real load, and the app passes
nothing either. All 24 pass, and a changed word failed all 24. The shadow of the whole document is
next.

**8.6b, the shadow, 2026-12-08.** `app/Sources/OlmKeys/ListShare.swift` answers each list's keys
document as `root/compose.lua`'s call of `appShare` writes it. The lists are built from
`CoreSurfaces`, the person's `lists` section is laid over them with the leaders and roles
`AppKeymap` reads, Actions is dropped where the pane would repeat the bar, `dropIdleActionsPanes`
with the root's four kind overrides, and the bar at rest, the bar over the actions pane, the pane's
rows and the field's keys are flattened as the swift view's `barShare` and `actionsShare` flatten
them, with `navMethodFor`'s three renames. The share is a snapshot taken at load with no list open,
so every live gate answers false, the stage shows nothing and Backspace leaves nothing, which is why
the clipboard's pane in the file holds Manage History alone. The app answers the same. Pictures are
not compared, since the app will draw an icon from its name.

`shadowBars` in `main.swift` runs at launch, on `olm://bars?do=shadow`, and on the look's
half-minute timer whenever `launcherkeys.json` has moved, which every load rewrites. Each check is
one line in `~/.olm/log/shadow-bars.jsonl`. `olm-keys-check --bars` runs the same compare from the
command line and fails on a difference. A file older than the launcher's by more than a minute is
skipped and named stale. On this machine the four Hammerspoon settings lists left such files, which
no load writes any more. The first checks, at launch, on request and after a Hammerspoon reload,
compared 19 lists with no difference, and a changed rename failed in all three places it shows.

Owed before 8.6c, each named so the flip loses nothing:

1. **The field's own keys**, done the same day. `app/Sources/OlmKeys/FieldUses.swift` ports the
   engine's `uses` over `fieldkeys.lua`'s table, and `ListShare.inputs` hands it to `applyLists`, so
   a list chord the field already reads is refused with the same words. `test/fielduses-record.lua`
   writes `test/fixtures/chooser/fielduses.json`, the answer for every key code from 0 to 127 under
   every set of the four modifiers, 2048 cases, which `olm-fixtures` holds the port to and
   `test/fixtures.lua` replays in plain Lua.
2. **The icons**, done the same day. `test/surfacedata.lua --record` reads every manifest for each
   list's owner and its `icons`, the actions pane's own among them, into
   `test/fixtures/keys/surfacedata.json`, and `CoreSurfaces` keeps the same data, held to the file
   by `olm-fixtures` while `test/fixtures.lua` holds the file to the manifests, so a manifest
   changed without recording again fails the dry gate. `ListShare.icon` reads a row's key against
   its owner, the spec's SF Symbol under the sf set of `icons.toml` or the saved store and its
   emoji otherwise, for the actions pane's rows and the info icon. The shadow now compares the
   symbols and leaves out only the pictures, which the app will draw from the emoji. Forcing the
   emoji set made all 19 lists differ.
3. **The title**, Olm's name and version over the info pane, which the shadow takes from
   Hammerspoon's launcher file. Decided on 2026-12-08: after the flip the app's info pane names the
   app's own version, `CFBundleShortVersionString`, 0.1 today where the spoon is 0.2, since each Olm
   names itself under the two products rule.

**8.6c, the flip, 2026-12-08.** `barsInApp` in `migration.toml`, on. `AppBars.docs` in
`OlmCore/Bars.swift` is the one seam: the app's root answers it with every list's keys document,
`appBarDocs` in `main.swift`, by the list's name in lower case, and nil while the switch is off.
`Bars.read` takes the app's document first then, and Hammerspoon's file otherwise, an external
plugin's own document either way. The documents are built on first use and again only when
`keymap.toml`, `machine/apps.toml`, `icons.toml` or the settings store in use has a new modification
time, so a moved list key reaches the next list opened. Each build is one line in
`~/.olm/log/bars-app.jsonl`: the first on this machine laid out 24 lists with no problem, every list
Hammerspoon writes a file for among them. An external plugin's bar takes the leader legend, the
shared keys and the actions pane's chord from the app's launcher document in place of
`launcherkeys.json`. Under the emoji set the app draws a row's or the info icon's emoji itself, with
the stage's `emojiImage`, the 72 point picture the emoji source draws, and under the sf set it names
the symbol, as before. The info pane's header reads the app's own name and version, Olm 0.1.
Hammerspoon still writes every keys file, and the shadow goes on comparing them, so turning the
switch off is the way back with nothing to rebuild.

**8.6d1, the sheet model, 2026-12-08.** `app/Sources/OlmKeys/SheetModel.swift` ports
`LeaderSheet.ownSections`, its blocks by each owner's `cheatSheetOrder` with a row of no number
last, its sections in the order a title first appears with every faded one after, an app section
as an icon grid ordered by key with letters and digits first, an app this machine lacks left off,
and a label spelled from the action where no description is stated, and `LeaderSheet:sections`,
each live block asked again as `buildLive` takes it and a row whose gate is false left out.
`test/sheets-record.lua`, a view of the dry composition run, records each leader's `sheetRows`
answer and the sections built from it over three fixture keymaps into
`test/fixtures/keys/sheets-*.json`, with one more case built by hand for what no fixture keymap
reaches, several apps running and dormant, symbol keys, titled, word and faded groups and a
missing app. An app's name and icon are stated by the recorder, so a case is pure data.
`olm-fixtures` holds the port to all ten and `test/fixtures.lua` holds the recording to the Lua.
Running dormant first failed the three built cases on the Swift side, and a fade of 0.5 failed them
on the Lua side.

**8.6d2, the rows, 2026-12-08.** `SheetModel.rows` ports `hints.sheetRows`: a leader's global rows,
the tools first in registration order, then each plugin in plan order, its host key and then its
bindings, a chord listed once. It reads `AppKeymap.buildForSheets`, the app's own defaults and
`AppKeyDefaults.listed` with the person's keymap laid over both and never bound, where an action of
a plugin the app does not have yet takes its words and gate from the recorded descriptors.
`SheetModel.withAppKeys` ports `withAppKeyRows`, every app toggler row left out and the app's own
catalog keys on that leader in their place, each asked at every show whether its app runs, and
`sheetHeading`, `sheetLayout` and `leaders` port which leaders show a sheet and how it is headed and
laid out. The order these read, every plugin in plan order with its identity, the tools in
registration order, each owner's `cheatSheetOrder` and each plugin's action descriptors, is written
by `test/sheets-record.lua` beside each fixture's keymap and key table, from `record.actions`, which
the root now publishes, and kept in `CoreSurfaces.sheetPlan`, held equal to the recording.
`olm-fixtures` holds every leader's rows, which leaders have a sheet and their layouts to the three
recordings, the app toggler's rows aside. Listing bindings before host keys failed three cases.
Live, `olm://sheets?do=dump` writes every leader's sheet as the app works it out, its gates asked,
to `~/.olm/log/sheets-app.txt` as `SheetModel.lines`, and `test/sheets-lines.lua` writes the same
lines from Hammerspoon's host. On this machine the two were the same, every leader, section, row,
label, icon and gate, once the app toggler's rows from `machine/apps.toml` were left out and the
descriptors carried the words of `bridge.launcher` and `systemsettings.General`. The app's sheets
assume `appCatalog` on, since with it off the app toggler's rows are the sheet's apps and the app
has no descriptor for them, so d4 switches only with it on.

**8.6d3, the grid, 2026-12-08.** `app/Sources/OlmCore/SheetGrid.swift` ports `lib/cheatsheet.lua`'s
`_build`, the widest section's width, each section's rows filled across its columns, the title band,
the trims to the ink at the top and the bottom, and the kit nodes it places, the key chip of
`lib/ui/keycap.lua`, a text through the app's `PaneLayoutEngine` and an icon, answering the very
elements the sheet notification carries as `host/bridge/pane.lua` encodes them, so the app paints its
own sheet through `PaneElements` as it paints Hammerspoon's. A picture is `{ app = bundle }`, which
`PaneElements` now draws from the app's own icon. The pane tokens in `~/.olm/run/chooser.json` carry
what a sheet needs beside a pane's, the cheat chip, its fill from `keycapColor` and the surface
radius, from `lib/chooser/providers/swift/pane.lua` and `OlmLookModel` alike, `test/fixtures/look`
recorded again for them. `test/sheetgridfixture.lua` lays a sheet out through the real
`lib/cheatsheet.lua` and kit over measured fonts, `test/fixtures-sheetgrid-record.lua` records ten
cases in the live Hammerspoon from the sections already in `test/fixtures/keys/sheets-*.json`, so no
machine data is written, into `test/fixtures/keys/sheetgrid.json`, and both runners hold to it, frames
within half a point. A glyph moved down a point failed all ten. Live, `olm://sheets?do=dump` also
writes each leader's sheet as the app lays it out into `~/.olm/log/sheets-app-grid.json`, and it
equalled the live renderer's own build of the same sheets on this machine, 122 elements on Hyper and
43 on Meta, pictures by their place. That comparison found the bridge marking every text tight, since
`asTable` reads Apple's default as 0, now decided by whether the font is fixed pitch.

**8.6d4, the shadow and the switch, 2026-12-08.** The sheet notification names its leader, the host
putting it on the model it shows and the bridge reading it off the renderer as it sends. The app
lays the same leader's sheet out from its cached model, the files it reads stamped, which apps run
asked at each show, and `SheetGrid.differences` compares the two, the panel's size, its corner and
every element, a picture by its place and fade, writing every difference and each leader's first
match to `~/.olm/log/shadow-sheets.jsonl`. With `sheetsLaidInApp` off Hammerspoon's sheet goes up
first and the app's is laid out after it, and with it on, only where `appCatalog` is on too, the app
draws its own, centred on the panel Hammerspoon placed, since Hammerspoon still says when and where.
`olm://sheets?do=compare` compares notifications written to `~/.olm/log/sheet-probe.json` and draws
nothing. Both leaders' notifications, built in the live Hammerspoon through a second renderer and
the real panel into a backend that only records, compared with no difference, and a moved element and
a different corner were each named. The switch stays off until the shadow has read sheets a person
held.

**8.6d, the flip, 2026-12-08.** A held Hyper sheet reached the shadow through the bridge's own sending,
122 elements and no difference, and `sheetsLaidInApp` is on, so every cheat sheet a leader shows is
the app's own layout, centred on the panel Hammerspoon placed, and the shadow keeps comparing each
show with what Hammerspoon sent. False is the way back.

**8.6e1, the hold that shows a sheet, 2026-12-08.** `app/Sources/OlmKeys/SheetHold.swift` ports the
reveal of `lib/leader/triggers/modifier.lua`: exactly a leader's set of real modifiers arms the hold
delay, 0.6 seconds, `policy.chord.holdDelay`, the delay passing with the set unchanged and no key
shows the sheet, any key or change of the set takes it down, and a quarter second poll of the live
modifiers takes down a sheet whose release the listener missed, held by sixteen checks in
`olm-keys-check`. The app feeds it from the listen only tap of 5.1, asks Hammerspoon as the hold
begins whether one of its lists is open, the request `sheetHold` answered by `lib/listopen.lua`, and
shows nothing over a list of its own either. It shows the sheet it lays out, centred in the visible
frame of the screen Olm's placement picks, `Look.screen`, as `lib/panel.lua` centres a panel. The
hand over rides on the release of 5.3: the app names the leaders whose sheet it shows in
`releaseKeys`, `sheets`, the modifier trigger's reveal stands aside for those, `test/leaders.lua`
holding it, and the reclaim when the socket goes gives the hold back, so a hold still shows a sheet
with the app down. The app writes the leaders it holds the sheet of to `~/.olm/run/sheet-hold.json`.
A held key, Caps Lock as F18 where kanata is off, keeps Hammerspoon's hold until e3. A sheet the app
shows itself never crosses the bridge, so the sheets' shadow of 8.6d4 reads only the held key's.
`sheetHoldInApp` in `migration.toml`, on, false the way back.

**8.6e2, the held key's timelines, 2026-12-08.** Before the held key moves, what ChordKey does is
written down as data the port must answer. `test/chordclock.lua` loads the real `lib/chordkey.lua`,
starts it, and hands its tap a script of keyboard events on a virtual clock, every timer, posted key
event, secure input and the tap's own switch a fake that writes a line. `test/chordtiming.lua` holds
26 cases, taps and the tap threshold's edge, the hold and its sheet, a key over the sheet waiting the
50 millisecond settle, passthrough and the order a release lets keys up, autorepeats swallowed, the
system's repeat and the driven one with its take over, and the three ways a key up is lost, secure
input and a tap the system switched off caught by the quarter second watch from the hold's start,
and the thirty second window, and records them into `test/fixtures/keys/chord.json`. The dry gate
checks the file both through the recorder and through `test/fixtures.lua`'s `keys.chord`, and
olm-fixtures counts the kind as not ported until e3.

**8.6e3, the held keys in the app, 2026-12-08.** `app/Sources/OlmKeys/ChordEngine.swift` ports
`lib/chordkey.lua` line for line, handed a clock and the world, and answers all 26 cases of
`keys.chord` in olm-fixtures on a virtual clock with the Lua harness's rules. `app/Sources/Olm/HeldKeys.swift`
runs it inside a session tap at the head that swallows, on a thread of its own with the engine's timers
on that thread's run loop, so a busy main thread never delays a key. An event a program posted passes,
read off its source state, and the engine posts its passthrough from a private source, so neither tap
takes the other's for the keyboard's. A tap macOS switches off goes straight back on with no hold
running and is left to the engine's watch during one, as ChordKey's is.

Where a press goes is `app/Sources/OlmKeys/HeldRoutes.swift`, two questions on two threads. On the
tap's, inside the event, whether the key is bound, any row of the leader or any list binding on it,
gates aside, which is exactly when the Lua leader swallows, and whether its autorepeat is handed on.
On the main thread, with the gates, which row runs: a list binding is asked of Hammerspoon first,
`heldKey` with `listOnly`, since only it knows whether its list is open, then the app's own row runs in
the app and any other is asked of Hammerspoon, `heldKey`, which resolves it with its own gates through
`Leader:runHeldKey`. A row marked `afterRelease` waits for the leader's key to come up, since
Hammerspoon's wait asks its own engine, which no longer holds the key. The app's own keys for apps
stand in for the toggler's rows as they do on the modifiers. Thirteen checks hold the routing.

The hand over is the release of 5.3 again. `releaseHeld` has Hammerspoon's engine let each named
leader's function key pass, `ChordKey:suspendKey`, ending a hold in progress with a line, and answers
every list binding of it, `Leader:heldListCombos`. `reclaimHeld` and the socket going take it back.
A quick tap of Caps Lock toggles it through IOKit, as `hs.hid.capslock.toggle` does. A hold shows the
leader's sheet from the app's own layout as e1's does, never over a list of either program's, asked as
the hold begins. The key remap is written through IOKit's event system client rather than hidutil, and
merged, `RemapTable`: an entry on a key the app remaps is replaced, every other tool's entry stays, so
Hyperkey.app or Karabiner keeping entries in the same table loses none. A leader's modifiers, what
kanata or such a tool sends, are served by 5.3 and e1 whatever this switch says, and a leader defined
by its modifiers alone has no held key, so it is never remapped and never served here. The app writes
the leaders it serves to `~/.olm/run/held-keys.json`.

`leadersInApp` in `migration.toml`, off. Tried with it on, on a machine whose kanata sends modifiers:
both sides agreed the app served Hyper's and Meta's held keys, the remap table kept its two entries,
and switching off gave both back. The keys themselves are tried with kanata stopped, the one thing
left before the flip.

Tried the same day with keyboard events posted from the HID system source, which the tap takes for the
keyboard's, so kanata stayed on: a quick tap of F18 toggled Caps Lock on and off, a hold showed the
Hyper sheet from the app's layout and the release took it down, Hyper and F ran the app's own Finder
key, Hyper and Space opened the app's launcher and two Hyper and J moved its selection two rows as a
passed key, and META and H ran the window manager's key in the app. Each is a line in
`~/.olm/log/held-keys.log`, where the app writes what it serves, every press under a held key and
where it went, and why a sheet stays down. Not tried by posting: an autorepeat and a key passed into
the app in front, both held by the recorded timelines. Left off, since `migration.toml` reaches every
machine and one without kanata would take the path a physical key has not yet been tried on.

**8.6e4, the rest of the held keys, 2026-12-08.** Two of its three parts came with e3: a row marked
`afterRelease` waits in the app for the leader's key to come up, and every list key under a held key
is asked of Hammerspoon first. The third, the notice under secure input, is `HeldNotice` in
`app/Sources/Olm/HeldKeys.swift` over `app/Sources/OlmKeys/SecureNotice.swift`, `lib/securenotice.lua`
ported: a quarter second poll of secure input, and while it is on each held key the app serves is
claimed as a hotkey, which fires where the tap is blind, its press naming the application holding
secure input through Hammerspoon's toast with `lib/securenotice.lua`'s words. The holder is the
window server's `kCGSSessionSecureInputPID` read from the IORegistry's `IOConsoleUsers` in the app,
with no `ioreg` run. Hammerspoon's notice asks `ChordKey:isSuspended` on each poll and leaves a key
the app serves unclaimed, so one press never says it twice, `test/securenotice.lua` holding it, and
five checks hold the words. Tried: with secure input turned on by a process run from Rex, the app's
notice claimed and let go with it, `~/.olm/log/held-keys.log`, and the registry named Rex as the
holder, the application macOS credits. A hotkey is not fired by a posted key, so the message itself is
seen on a real press over a password field.

