# Workspaces in Olm.app, step 6.4

Workspaces becomes a core list built into Olm.app, the port of `plugins/workspaces`, the way Menu
Search became one in 6.7. Everything a person can do today stays: take a snapshot, apply a layout,
update it, prune its apps and take them back, rename it, delete it, and the `ws` / `layout` typed
word. Nothing automatic is added. The Rejected section of `decisions/olm-workspaces.md` stands as it
is, and nothing below reopens it. Two changes Milos asked for come after the port, as steps of their
own, so the flip itself changes nothing a person can see: management moves to a Workspaces page in
Olm Settings, and an app a layout names that is not running is opened when the layout is applied.

## What it keeps from the Lua plugin

The list, its levels and the words on every row are the Lua plugin's, held to fixtures recorded
from the Lua side (below).

- **Top level.** New snapshot pinned first ("Record where every window sits on the built in
  display and one external display"), then every layout, available ones first, then by name. An
  available layout reads "Applies here, 3 apps, taken on …", one that is not reads "Not here, it
  needs an external display, taken on …" with the dashed icon. Return applies.
- **New snapshot**, a level whose field is the name: no row until something is typed, then
  "Save as 'Dev'" or a dimmed "Name already used". Save takes the snapshot and goes back to the list,
  where the new layout is listed. Backspace on the empty field leaves.
- **Actions pane on a layout**, the same four verbs with no key: Update Snapshot, Apps, Rename,
  Delete. Delete asks first, Keep leading. New snapshot offers none of them.
- **Apps**, Back first, each app with its own icon, "2 windows on the external display", excluded
  apps last as "Excluded, this layout leaves it alone". Choosing an app opens its level, Back and
  Remove 'X' or Include 'X' again, which returns to the apps list.
- **Rename**, the same field level as New snapshot, placeholder "New name for 'Dev'".
- **Apply** hides the list, places the windows, and when any app was not placed in full shows the
  report toast "Dev, not placed" listing each app with its icon and one phrase (not open, open, no
  window, 1 of 3 windows placed, its display is not attached, would not move), not open dimmed.
  Everything placed shows nothing. One console line per app as today.
- **What a layout means**: displays by role (internal, external, external2… left to right), frames
  as fractions of the display's visible frame rounded to four places, availability as "every role
  its included windows sit on is attached", windows paired by exact title first and then front to
  back, nothing launched, closed, hidden or minimised, Update keeps exclusions and carries an
  excluded app that is not open now, Olm's own windows never recorded.

## The typed word

Once `workspaces` is in `serves`, the launcher hands `ws ` and `layout ` to the app's own list with
no round trip, as `m ` reaches Menu Search (step 6.10d's `handOvers`). The hand over opens the list
above with the rest of the text as its query. The Lua scope listed layouts only. The app's list is
the same layouts with New snapshot pinned last under a typed query, so `ws dev` Return still
applies Dev. Decided by Milos on 2026-11-30, for now.

## Where layouts live

The same file, `~/.olm/data/workspaces/layouts.json`, version 2, so both sides read and write one
set of layouts and the flip moves nothing. The app reaches it beside `context.run`, the way Menu
Search reaches the log folder, since `PluginContext.store` is `~/.olm/state` and layouts are data.

- Read fresh on every open, so a layout taken on either side is listed at once.
- Written whole on each change, atomically, keeping any field it does not know.
- A file that will not parse or is not this shape is moved aside under a stamped name
  (`layouts.json.corrupt.20261130…`) and never written over, as the Lua store does.
- Ids are a fresh UUID, `taken` is local `YYYY-MM-DD HH:MM`, as now.

Today the file holds no layouts, so the trial starts by taking one.

One small Lua change keeps the two sides from ever overwriting each other: the Lua store reads the
file again when its modification time has moved since its last read or write, rather than caching
it for the whole load. Without it, a layout the app took could be lost if the Lua list wrote from a
stale copy later in the same session, for example during a flip back.

## Settings and the watcher

Workspaces has no settings in `~/.config/olm`. It has nothing in `plugins.toml`, its words are
`keymap.toml`'s aliases (which the launcher already reads), and it has no key. So it reads nothing
from OlmConfig, and the folder watcher is still not needed. It waits for the first setting the app
reads only once.

## The windows, reusing 6.3

- **Screens**: `WindowRead`'s screen reading, flipped to top-left points with the visible frame and
  `CGDisplayIsBuiltin`. That's the flag `hs.screen` lacks, and the reason the Lua side falls back to
  the Apple silicon UUID and the panel's name. The roles are the same: the built-in panel, then
  externals sorted by x, then y.
- **Snapshot**: every regular running app's Accessibility windows, which, like `hs.window`, are the
  current Space only. Standard windows only, no minimised or full-screen ones, and Olm.app's own
  bundle left out where the Lua side leaves out Hammerspoon's. Each app's windows are kept in the
  order Accessibility gives them, front to back, as `hs.window` does. Apps are sorted by name.
- **Apply**: `WindowRun`'s writer, which sets size, then position, then size again, then reads the
  frame back. Each Accessibility call is bounded to a second, and everything runs on its own queue
  after the list has hidden. "Landed" means the same as in Lua: within 5 points, or, if the app
  snapped the window to its own grid, on the display that was asked for.
- No `WindowPlan` geometry is needed. A layout is a unit rect placed in a visible frame, one line of
  arithmetic, and the fixtures hold it.

## The report

The app has no toast of its own yet, and every message it shows goes through Hammerspoon's
(`notify`, used by the plugin host). The report goes the same way: a new bridge method, `report`,
carries `{ title, rows: [{ bundle, label, detail, dim }] }`. `host/bridge/serve.lua` hands it to the
root's existing `report` word, turning each bundle into its app icon. The toast looks exactly as it
does now. It moves with every other toast in stage 8.

## Fixtures, held on both sides

These follow 6.3a's and 6.7's pattern. Every pure part of the Lua plugin lives in
`plugins/workspaces/model.lua`, which the engine, the store, the chooser and the root call: roles
and their words, availability, unit rects and their rounding, landing, pairing, apply statuses and
their phrases, the report, every change to the layouts file, the summaries and every row.
`test/workspaces-record.lua` records `test/fixtures/workspaces/model.json` from it, `test/fixtures.lua`
replays it against the Lua in the dry gate, and `olm-fixtures` holds `app/Plugins/Workspaces/Model.swift`
to the same file. The parts that touch real windows are the trial's to prove.

Moving the parts changed two answers that were never fixed before, both for the better. An excluded
app that Update carries over because it is not open now is carried in the layout's own order rather
than Lua's table order, and every sort breaks a tie on the exact name, then the id or the bundle, so
"Dev" and "dev" stand in one order on both sides.

## The flip and the way back

`workspaces` joins `serves` in `migration.toml`. That gives the app the launcher row, the
`ws`/`layout` hand over, and the list. Taking it out is the way back, and the Lua plugin serves
again from the same file. There's no shadow: every act is a deliberate press on one shared file, so
the fixtures and the hand trial are the check.

## Build order

1. **6.4a, the pure model.** `model.lua`, the fixtures, `WSModel` held to them. Built 2026-12-01.
2. **6.4b, the app's list.** The source, its levels and verbs, the layouts file, the Accessibility
   snapshot and apply, the bridge `report`, the `dimmed` row, and the Lua store's re-read.
3. **6.4c, the Settings page.** A Workspaces page in Olm Settings listing the layouts, each opening a
   page with Back: its name with undo, a switch per app, where its windows sit, Update from open
   windows and Delete behind a confirm, all written to `layouts.json`. The chooser keeps Apply, New
   snapshot, Update and Edit, which opens the layout's page.
   **As built, 2026-12-01, ahead of 6.4b.** Milos narrowed it to renaming, deleting and seeing what
   a layout holds, its displays and its apps, so the switch per app, Update from open windows and
   Edit in the list are left out, and the list keeps every verb it has. Built from 6.4b: `WSStore`,
   the Swift side of the layouts file, held by nine checks in `olm-fixtures`, and the Lua store's
   re-read when the file's time or size moves, held by `test/cases/workspaces-store.lua`.
   **As built, 2026-12-02.** `app/Plugins/Workspaces/Workspaces.swift` is the list, every row from
   `WSModel` keyed by what choosing it does, its levels each a list pushed over it, New snapshot and
   Rename whose field is the name, Apps and one app's Include or Remove, each popping back once it
   saved. Delete opens a confirm through the source's own choices, Cancel first, and the actions
   pane's rows and their applies gate come from `workspaceskeys.json` as every list's do until 8.6.
   `app/Plugins/Workspaces/Windows.swift` reads the displays and every regular app's standard,
   unminimised, non full screen windows through Accessibility, a window's display the one it
   overlaps most and its place a fraction of that display's visible frame, and places a window as
   `WindowRun` does, size, position and size, then reads it back, on a queue of its own with each
   call bounded to a second. An apply runs once the list has hidden, says one console line per app
   and sends the report over the bridge's new `report`, which `host/bridge/serve.lua` hands to the
   root's report toast with each app's icon. `Row.dimmed` is the shared part: drawn as an inert row,
   chosen by nothing, its actions pane still opening. The list opens by `olm://workspaces` alone,
   since joining `serves` is 6.4d. `olm-fixtures` holds the list over a scratch file, its rows,
   dimmed, the confirm, Rename and Remove, 21 checks, and `test/bridgeserve.lua` the report.
4. **6.4d, the flip.** `serves`, Milos's trial, the plan and the decision logs. As built
   2026-12-02, tried by Milos the same day: `workspaces` joined `serves` in `migration.toml` and
   the `natives` of `Sources/Olm/main.swift`, so the launcher row and the typed words ws and
   layout open the app's list, Hammerspoon's bridge answering the row as the app's own. Return on
   the row first did nothing, which an Olm.app older than the build explained, every step tracing
   through once it was restarted. On Milos's asks during the trial, a layout's page in Olm Settings
   has Delete under its name, a rename saved only by Return or the Rename button, the old name back
   when the field is left unconfirmed, and Remove on each app, asked first, which takes the app and
   its windows out of the layout for good, `WSModel.removeApp`, the app's alone and held by
   `olm-fixtures`. A switch per app, the list's Remove and Include on the page, was built first and
   replaced the same hour, Milos wanting a real removal there. On 2026-12-04 Milos chose to have
   Remove mark the app excluded after all, the list's own Remove, so a new snapshot keeps it out:
   the confirm stays, the app stays on the page faded with an Include button, and
   `WSModel.removeApp` is gone, `WSStore.setExcluded` held by `olm-fixtures` in its place.
5. **6.4e, opening closed apps.** On apply, an app the layout names that is not running is opened
   in the background, its windows waited for, a few seconds at most and every app at once, then
   placed as usual. The report says "opened, 1 of 3 windows placed" or "opened, no window yet".
   Each layout has a switch on its page, "Open apps that aren't running", on by default. As built
   2026-12-02: `WSWindows.apply` opens each included app that is not running through
   `NSWorkspace.openApplication` without activating it, then polls every quarter second until each
   opened app shows as many placeable windows as were recorded, six seconds at most for all of
   them, and places as before. An opened app placed in full reads as placed and is not reported,
   one placed in part reads "opened, 1 of 3 windows placed" and one with no window "opened, no
   window yet". The switch is the layout's `openClosed`, absent meaning on, which Hammerspoon's list
   writes back untouched since it keeps each layout as it read it, and Hammerspoon's own apply still
   leaves closed apps closed. `olm-fixtures` holds the statuses, the words and the switch.
6. **Then, as a step of its own, plugin notes.** A plugin declares short notes on what it does not
   do, once, in its manifest, and Olm shows them in two places: an always visible "Good to know"
   section on the plugin's page in Olm Settings, and the bottom of that list's info pane. Workspaces
   is the first, "Only windows on the current Space are recorded" and "Minimised and full screen
   windows are left out". As built 2026-12-03, step 6.4f: `Manifest.notes` in OlmKit, a list of
   short lines, empty by default, shown only on the plugin's page under `Manifest.notesHeading`,
   Good to know. They were drawn at the foot of the info pane too for a day and taken out on
   2026-12-04, Milos's call: the info pane lists keys and nothing else. The composition root hands each built in plugin's notes to
   Olm Settings as `PluginNotes.byPlugin`, and a plugin's page shows them in a Good to know card
   under its switch whenever there are any. Workspaces says "Only windows on the current Space are
   recorded" and "Minimized and full screen windows are left out", in American spelling as macOS
   writes it. Hammerspoon's list shows no notes, since it stays as it was. An external plugin's
   `olm-plugin.json` carries none yet. `olm-fixtures` holds the Workspaces notes.
   Replaced on 2026-12-04, Milos's call: no rows of notes and no Good to know heading. Every plugin
   has a short description, `about.description`, at most 90 characters, the line under its name in
   Plugins, and may have a long one, `about.details`, markdown, and its page draws a box under the
   header holding the long one, or the short one where there is none, in the window's grey. The
   switch on its own page reads Enabled, since the header names the plugin. An external plugin's
   `olm-plugin.json` takes `details` beside `description`. Workspaces is the first with both.

## Decided by Milos, 2026-11-30

1. **The typed word** hands over to the full list, New snapshot included, for now.
2. **A layout that cannot apply here is greyed out**, for now, to be looked at again later. Return
   on it does nothing and the list stays up, but the actions pane still opens on it, so Update,
   Apps, Rename and Delete keep working. The app's `inert` row cannot do that, since the stage
   refuses the actions pane on an inert row (`toggleActions` in `OlmCore/Stage.swift`), so the
   row model gains one flag, `dimmed`. A dimmed row is drawn as an inert row is, Return on it runs
   nothing, and the actions pane opens on it as usual. It's a shared part, so any list can use it
   later. The Lua list stays as it is, as the way back.

## Decided by Milos, 2026-11-30, second round

3. **Closed apps are opened on apply.** This replaces the "nothing is launched" contract and is
   recorded in `decisions/olm-workspaces.md` when built. Each layout gets a switch, on by default,
   on its Settings page. Built as 6.4e.
4. **Auto-apply on a display change is abandoned**, and added to the Rejected section with the
   reason: the cost of settling and retrying that the old version carried, for a press a person
   can make.
5. **Limits are said in the UI.** A plugin says what it does not do in its long description, shown
   on its page in Olm Settings and never in the info pane, as the build order's last step says.
6. **Management moves to an Olm Settings page**, 6.4c. The chooser keeps Apply, New snapshot, Update
   and Edit.
7. **The order above**, agreed by Milos on 2026-12-01.
