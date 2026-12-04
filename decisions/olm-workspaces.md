# Olm workspaces

Status. Layouts are snapshots a person takes and applies by hand, keyed by display role and
unit frame, stored under the olm data root in the home directory. Nothing automatic remains.

## Now

The workspaces plugin in `dotfiles/hammerspoon/.hammerspoon/Spoons/Olm.spoon/plugins/workspaces`
records a snapshot of every window on the current Space when asked, under a name, and places the
windows of whatever apps are open when the layout is applied. Closed apps stay closed and the
report on the shared overlay says so per app. Olm.app's Workspaces, since step 6.4e on 2026-12-02,
opens them first unless the layout's page in Olm Settings turns that off, see the log entry of
that date. A window is remembered by the role of its display,
built in or the first, second, or third external counted left to right, and by its frame as a
fraction of that display's visible frame, never by monitor identity and never in points. A
layout is available when every display it needs is attached. The layouts are
`layouts.json` in the plugin's own directory under the olm data root, `~/.olm/data/workspaces`,
reached through `lib/storage.lua` by `store.lua`, written only when a person acts and not tracked.
The plugin's own `AGENTS.md` holds the design record and the hammerspoon module `AGENTS.md` holds
what crosses the config, each with a `CLAUDE.md` beside it that only imports it.

## Rejected

- **Automatic capture and restore, a watcher recording every window move under a geometry
  fingerprint and putting windows back after a dock or a wake.** 2026-08-29 to 2026-09-15,
  bc6e8ad until this change. It ran, and it was engineered hard, quiescence detection, a retry
  campaign for slow displays, a readback per placement, a grace on capture, a session layer and
  a persistent layer. It was replaced because remembering on its own meant remembering whatever
  macOS or an app last did, the file filled with frames nobody chose, and the surface for
  correcting that was a chore nobody wanted. Milos asked for it to go outright rather than be
  tuned further.
- **Keying a layout on the point geometry of the attached screens.** Same span. Exact and
  stable for one desk, and useless in front of any other monitor, since a different size is a
  different fingerprint and the frames are absolute points anyway. Replaced by display roles
  and unit rects, which was the request, remember whether a window was on the built in or the
  external display and nothing about which external.
- **Keying a layout on monitor identity, serial or UUID.** Considered 2026-08-29 and turned down
  then for the geometry key, and turned down again 2026-09-15 for roles, for the same reason on
  both dates, a window does not belong to a panel, and a person who buys a different monitor
  should not lose every layout.
- **Ignoring `config/workspaces.json` in git.** 2026-09-12, 966abd0, and right on that date, since
  the plugin wrote the file itself after every window move and two machines could never merge
  one. Reopened 2026-09-15 for one evening, then moot from 2026-09-16, since the file left the
  config tree altogether.
- **Tracking the layouts in git as configuration.** 2026-09-15, dd18d5c, for one evening. The
  reasoning was that a hand taken snapshot holding roles and fractions belongs to no one
  machine and so travels. Milos turned it down the same night, a layout named after his laptop
  is his own record and not configuration, and the tree already has a place for a plugin's own
  data, `lib/storage.lua`'s durable root in the home directory, which is where speedtest keeps
  its runs. The file lives there now and nothing of it is in the tree.
- **Exact topology match for availability.** Considered 2026-09-15 and turned down. A layout
  taken on the built in display alone would read as unavailable the moment an external was
  plugged in, though the built in display is still there. Availability asks whether every display
  the layout needs is attached, and the list says what a layout that is not available would need.
- **Removing an app from a layout by deleting its entry.** Considered 2026-09-15 and turned down.
  Update snapshot replaces the record with what is open now, and a deleted app would come back on
  every update. The app stays with `excluded` set and keeps its windows, so updates keep the
  removals and Include again has something to place.
- **Applying a layout on its own when a display is connected or disconnected.** Asked about and
  turned down by Milos on 2026-11-30 while planning step 6.4 of the Olm.app migration, "abandon
  this". It brings back the settling and retrying the automatic plugin carried before 2026-09-15,
  for something one press does, and choosing which layout a new desk means is the person's call.
- **A pinned Save row trailing the layouts a typed name matches.** Built and turned down by Milos
  on 2026-12-01 the same afternoon. A row offering to save under a name a layout already answers
  to is noise, and after a save it lingered as a greyed Name already used. The row is a fallback,
  shown only when nothing matches.

## Log

### 2026-08-29 11:43

bc6e8ad. The automatic plugin lands, replacing DisplayMemory and WindowMemory, which had never
been started. Geometry keyed configurations, two layers of memory, restore on quiescence.

### 2026-08-30 22:12

`config/workspaces.json` is committed so layouts can travel between machines. That commit
touched nothing but the file, so purging the file from history on 2026-09-16 removed the commit
itself and it has no hash to cite.

### 2026-09-03 15:58

118cb16. An unplug and a replug left Chrome on the built in panel and the file showed a frame
recorded under the wrong geometry. Three weaknesses fixed, then six more from a second review.
The engine is at its most elaborate here.

### 2026-09-12 16:09

966abd0. The file is taken out of git, forty one lines grown to a hundred and sixty six in twelve
days with nothing typed by a person.

### 2026-09-15 20:54

Milos asks for the automatic recognition, the monitor detection, and the restore to go, and for
layouts to be snapshots taken by hand, listed with their apps and icons, pruned per app, applied
on request with closed apps left closed and a panel saying which were not open, remembered by
built in versus external display rather than by monitor, and marked available or not for the
displays attached. The rewrite lands in this change. The engine goes from twelve hundred lines of
watching to a few hundred of reading displays, taking a snapshot, and placing, with no start step
and no watcher. The built in display is recognised by the Apple silicon built in UUID with the
display name as the Intel fallback, since `hs.screen` has no built in flag and `getInfo` answers
nil on this machine. The report goes out through a new `report` root word drawn by a new
`toast.list` in `lib/hints.lua`, the same seam as `notify`.
Corrected 2026-09-16, see below, on where the file lives.

### 2026-09-15 23:40

Tried live under the devlock. The first report listed every app in the layout with placed
beside most of them, and Milos asked for it to be the size of the Hyper cheat sheet, to list
only the apps that could not be placed, and to carry a footer with a five second countdown and
a Dismiss button. So an apply where everything landed shows nothing, the windows moving being
the feedback, and the panel exists for the closed apps alone. The Dismiss chip is the first
clickable thing on a CanvasPanel, so the atom gained an optional `onClick` on its content
rather than the plugin or the root reading the mouse. Merged to main the same evening.
Corrected 2026-09-16, see below, on where the file lives.

### 2026-09-16 00:05

The merge landed `config/workspaces.json` in git with the `macbook-pro-13` layout in it, and
Milos asked why a machine's own layout was committed when Olm already keeps per plugin data
under a root in the home directory. It does, `lib/storage.lua` with `dataDir`, configured to
`~/Olm` in `config/settings.lua`, and speedtest already writes there. The tracking decision was
wrong for the reason the earlier ignore decision was right, a record of one desk is not
configuration whoever wrote it. The plugin now declares the storage lib and writes
`~/Olm/workspaces/layouts.json`, the file is removed from git, and the layout taken during
testing was moved to the new path by hand rather than retaken.

### 2026-09-16 00:22

Three improvements were offered after the move and two were taken. `ws` and a space in the
launcher lists the layouts and choosing one applies it, which needed both `provides` and
`registry.scope`, since the queryscope host enrols a plugin by asking who provides rows and
select and the scope block is what the word then runs, and a manifest with only the second
registered a scope nobody could type. Apply asks whether an app is running once rather than
twice. Restoring focus after an apply was offered and measured unnecessary, `setFrame` moves a
window without raising it and the focused window id was the same before and after a full apply.
Storing fractions as whole numbers to hide float noise was dropped once the file left git, and
enumerating windows on other Spaces stays open, since `hs.spaces` is not reliable enough to
build on without measuring first.

### 2026-09-16 00:35

The store is purged from history as well, `git filter-repo` dropping
`config/workspaces.json` from every commit and main force pushed, since two spans of commits
still carried one machine's window titles. Every commit since 2026-08-30 has a new hash, so
every decisions file that cited one was rewritten to the new value in the same push, and the
one commit that held nothing but the file no longer exists.

### 2026-11-16 15:59

Now was out of date and contradicted its own Status. It said `config/workspaces.json` is written
and tracked, while `store.lua` writes `layouts.json` under the olm data root, as Status already
said, and no `config/workspaces.json` exists. It also pointed at the plugin's and the module's
`CLAUDE.md` for the design record, and both are now a bare `@AGENTS.md` import, so Now points at
the `AGENTS.md` files. Found by an audit against the repo on 2026-11-16.

### 2026-12-01 08:55, step 6.4 planned, Milos's decisions

Recorded the morning after, from the planning of step 6.4 on the evening of 2026-11-30, which moves
Workspaces into Olm.app, `docs/DESIGN-APP-WORKSPACES.md` in the spoon. Milos decided six things.
The `ws` and `layout` typed words hand over to the app's whole list, New snapshot included, for now.
A layout that cannot apply here is greyed out, for now, with its actions still offered. An app the
layout names that is not running is opened when the layout is applied, with a switch per layout on
by default, which ends the contract that nothing is launched once it is built, step 6.4e, and Now
says so then. Applying on a display change is abandoned, added to Rejected above. What a plugin
does not do, recording only the current Space here, is said in the UI, from notes a plugin declares
once. Managing layouts, renaming, pruning apps and deleting, moves to a Workspaces page in Olm
Settings, and the chooser keeps Apply, New snapshot, Update and a way to that page.

### 2026-12-01 08:56, the pure half moved into model.lua

Step 6.4a. Every pure part of the plugin moved into `plugins/workspaces/model.lua`, the engine, the
store, the chooser and the root calling it, and `test/workspaces-record.lua` records 142 cases from
it into `test/fixtures/workspaces/model.json`, which the dry gate and Olm.app's port both replay.
Two answers that had never been fixed became fixed. Update carries an excluded app that is not open
now in the layout's own order, where it was Lua's table order, and every sort breaks a tie on the
exact name and then the id or the bundle, so "Dev" and "dev" stand in one order. Nothing a person
sees changed otherwise, held by the unit cases and a reload with a clean console.

### 2026-12-01 10:05, Milos's trial of 6.4a, the freeze and Olm's own window

Milos took two layouts from Olm.app's launcher, which hosts this list, and found the list froze
after Save before the layout appeared. The snapshot read windows through `hs.window.allWindows`,
which asks every running process in turn, 138 here, and took 1.66 seconds with Hammerspoon blocked
throughout. It now asks only the regular apps, 19, in 0.10 seconds for the whole snapshot, the same
windows bar Hammerspoon's own console. Both layouts also held an app named Olm, Olm.app's launcher
window, since only Hammerspoon's own bundle was left out and the launcher is now Olm.app's. Both of
Olm's processes are now left out of a snapshot and passed over on apply, so a layout taken before
this does not move the launcher, `model.recordable`. Applying worked throughout. A Hyper and O that
did nothing during the trial has no cause found yet, nothing in the logs reaching back to it.

### 2026-12-01 15:10, a typed name saves straight from the list

Milos asked that a name typed over the layouts, matching none, offer saving it as a new layout
with a plus icon. The plugin cannot ask whether the search found nothing, since filtering is the
shared search's, so the row is pinned like New snapshot and takes its place once anything is
typed, Save as 'desk' with the plus. Pinned rows trail the matches and lead when nothing matched,
which gives exactly the asked behaviour, Enter on a matching name still applying that layout. A
name already used answers a disabled Name already used row instead. Choosing it takes the
snapshot through the top level's own intercept and keeps the list open, the field still holding
the name, so the new layout leads. New snapshot keeps its camera on an empty field, Milos's
choice. The row lives in `model.lua`'s `topRows`, so `test/fixtures/workspaces/model.json` now
records 146 cases, the four new ones typed queries, and Olm.app's port answers them too.

### 2026-12-01 16:25, the save row shows only when nothing matches, and saving clears the field

Corrects the 15:10 entry. Milos tried it and called it wrong. After saving "what is this" the list
showed the new layout and, below it, a greyed Name already used row, and with a layout matching
the typed text the Save row still trailed it. Wanted instead, the Save row only when no layout
matches, and the field cleared once it saves. A pinned row cannot give the first, since pinned
means always shown. So the shared search gained a fifth row field, `fallback`, in
`lib/chooser/rank.lua` and its Swift port `OlmSearch/Rank.swift`, a row never scored that shows
under a typed query only when no fromQuery and no ranked row does, ahead of the pinned rows, and
keeps its place on an empty query. `test/fixtures/ranking/order.json` holds five cases for it,
replayed by both. The bridge carries it on the wire, `host/bridge/serve.lua` to
`BridgedLevel.swift`, and the shadow comparisons leave it out like pinned and fromQuery. The Save
row and the Name already used row are fallback rows now, so the second never shows while the
matcher finds a layout of that name, and the intercept calls `stageSetQuery("")` after saving.

### 2026-12-01 16:45, the save row wears the camera

Milos asked why the Save row had changed to a plus when the camera was fine. The 15:10 entry read
his "use camera that's ok" as about New snapshot alone. Both rows take a snapshot, so Save as the
typed name wears New snapshot's camera too, and the plus icon the manifest gained for it is gone.

### 2026-12-01 17:20, the Settings page, built ahead of the app's list

Milos asked to move to the Workspaces page in Olm Settings next, and narrowed it to renaming,
deleting and seeing what a layout holds, its displays and apps. The switch per app, Update from
open windows and Edit… in the list, all in the 6.4c the design wrote, are left out, and the list
keeps Update, Apps, Rename and Delete, so nothing moved out of it. The page is the plugin's own
under Plugins, reached by a gear on its switch, `app/Sources/OlmSettings/WorkspacesPage.swift`,
and writes `layouts.json` through `WSStore`, the Swift half of the file 6.4b would have built,
pulled forward. With two writers on one file, the Lua store's cache for the whole load became a
way to lose a rename, so it now reads the file again when its time or size moved, as the design's
Where layouts live already asked for 6.4b. Found while building: `@State` cannot be used in Olm
Settings, since the command line tools have no SwiftUI macros, so the page's name field lives on
its model, the way SettingsModel says.

### 2026-12-02 19:30, Olm.app opens closed apps, and Remove deletes on its settings page

Olm.app's apply opens the apps a layout names that are not running, decided by Milos on
2026-11-30 and built as step 6.4e of the Olm.app migration. Each is opened in the background, its
windows waited for six seconds at most, every app at once, then placed, and a layout's page in Olm
Settings turns it off per layout. This replaces "closed apps stay closed" for Olm.app only.
Hammerspoon's Workspaces still leaves them closed, as the way back.

Remove on a layout's page in Olm Settings deletes the app and its windows from the layout, chosen
by Milos on 2026-12-02 in 6.4d. That is the approach rejected on 2026-09-15 above, and it was
recommended to him without naming that rejection, which was a miss. The cost stands: an Update
snapshot taken while that app is open records it again. Milos chose it knowing a new snapshot
brings it back, and the list's Remove stays the excluded flag, which an update keeps.

**2026-12-04 08:55, Remove on a layout's page excludes the app.** Milos chose to have Olm Settings'
Remove mark the app excluded, as the list's Remove does, so an Update snapshot keeps it out. The
confirm stays, the app stays on the page faded with an Include button, and its windows are kept.
This reverses the 2026-12-02 choice above and brings the page back in line with the rejection of
2026-09-15, deleting an app from a layout. `WSModel.removeApp` is removed. 6.4 is done.
