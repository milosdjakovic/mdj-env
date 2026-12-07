# Browser tabs in Olm.app

Step 7.10 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/browsertabs` ported as a core list,
taken up by Claude on 2026-12-07 after Obsidian, on Milos's word to go on. The plugin's own record is
`plugins/browsertabs/AGENTS.md` and `decisions/olm-browsertabs.md`, and every measured rule there
carries over. Four steps: the pure half, the state in files, the list in the app, and the flip.

## What the Lua does, and what the app keeps

Everything below is kept. Nothing is dropped.
- **Opening:** the launcher row Browser Tabs, the `rectangle.stack` mark, Hyper and W, the aliases
  `t` and `tabs`, and the `t ` scope in the launcher, which lists the tabs alone and says "with
  Browsers in Browser Tabs" where the list says "with Browsers in Actions".
- **The browsers:** Safari, and Chrome through the shared Chromium dictionary with the bundle id
  `plugins.toml` hands in, in that order, both on by default. The Browsers action in the actions
  pane switches each one on or off where it stands, each choice saying installed, open and allowed,
  a browser not installed dimmed with a warning.
- **Never scripted:** a browser switched off, not installed, or not running, so asking for tabs never
  launches one and a switched off one costs no Apple Event and raises no prompt.
- **The listing:** every tab of every window, titles and addresses fetched in bulk per window through
  JXA, the browsers asked at once, a Safari window with no document skipped. A browser that fails
  does not fail the list, and a refused Apple Event, -1743, reads as refused.
- **The order:** each browser in the order named, its windows by id, oldest first, each window's tabs
  along its tab bar, and the tabs opened here leading, the last opened first. Nothing is observed,
  so the order moves only when a tab is opened here. Identity is the bundle id and the address.
- **The rows:**
  - A tab's title is the page's, or its address, or Untitled. Its subtitle is the browser and the
    host, `www.` dropped. It is searched by its title, its host and address as names, and its
    browser as a keyword. Its icon is the browser's application icon.
  - A tab opened here carries a bonus by its place among the opened tabs in the listing, which only
    orders equally good matches.
  - A switched on, installed browser whose permission asks something gets one pinned row leading
    the list: Ask, while it runs and macOS has not asked; Open it first, while it is closed; Open
    Automation settings, once refused; or its permission cannot be read. Nothing for a granted one.
  - An empty list says why, pinned: reading, a refused browser named, no browser switched on, none
    open, or no open tabs.
- **Opening a tab:** the browser selects the tab, trusting its position only while the address still
  agrees and otherwise looking the address up, restores a minimized window and puts it first, and
  answers the window's name. Then the tab's own window is focused: by its window number among the
  browser's windows, else by the window's name contained in a window title, else by the tab's title,
  else the browser is raised. 0.15 seconds later, if the browser is not in front, the same raise is
  asked once more. The tab is remembered, never a blank address.
- **Permissions:** read on every open without ever prompting, and asked only from the Ask row, the
  list staying up while macOS asks and reading the tabs at once on a grant. Open Automation settings
  opens the pane and closes the list.
- **Painting:** a reopen paints the last listing at once in today's order, and the fresh answer
  redraws only when what it lists differs. Two asks while one is in flight share it.
- **The icons:** `browsers`, `warn`, `permission`, `ask`, `reading`, `none` and the list's own, as the
  manifest declares them.

The words change in one place: a refused browser reads "Olm may not read Safari" in the app, since
the grant is Olm.app's.

Not carried, with reasons. The integration harness's hooks, `live`, `leaderHeld`, `lastClose` and the
test agent, and `explainOrder`, belong to Hammerspoon's list, which stays and keeps them. The app's
list is checked by `olm-fixtures` over a stand-in instead. The Swift probe helper is not built,
since the app calls `AEDeterminePermissionToAutomateTarget` in its own process.

## The grant

Olm.app sends the Apple Events, so each browser needs an Automation grant for Olm.app, apart from
Hammerspoon's. It already holds such grants for Finder and System Events, through `osascript`
children, so nothing new is declared in the bundle beyond widening `NSAppleEventsUsageDescription`.
macOS asks the first time a browser is read, the first open that lists it, as it does for Hammerspoon's
list, or from the Ask row. Corrected on 2026-12-07: this said only from the Ask row, which overlooked
that the listing itself sends the Apple Event.

## The pure half, 7.10a

`plugins/browsertabs/model.lua`, everything between the scripts' answers and the rows:
- the key, the host, the title;
- the resting order and the order with the remembered ranks, handed in as a plain map;
- the tab rows with their bonus, the permission rows, the empty rows and the Browsers choices;
- the status line, the listing's signature, an osascript failure read, and the probe's status read.

The JXA moves out of the Lua strings into `plugins/browsertabs/scripts/`, the prelude, Safari's and
Chromium's listing and activation, so the app runs the same text, copied into the bundle as the
emoji data is. `test/browsertabs-record.lua` records the cases, every address and window invented,
the dry gate replays them, and `app/Plugins/BrowserTabs/Model.swift` passes them in `olm-fixtures`.

**As built, 2026-12-07.** The model takes a voice, Hammerspoon's or Olm's, the one wording that
differs. It also holds `listing`, a script's decoded answer as tabs, and `windowFor`, the three ways
a chosen tab's window is found, which the engine now calls over the windows it reads. `jxa.lua`
reads the prelude from `scripts/prelude.js` and gives the providers `readScript`, and each provider
reads its listing and activation from `scripts/<provider>-list.js` and `-activate.js`. 110 cases,
every address and window invented. An empty Lua table reaches the JSON as `[]`, so the Swift
listing reads an empty array as an empty tab, as Lua keeps it. The live list read its 55 tabs
through the model after a reload, each with its browser's picture.

## The state in files, 7.10b

- The remembered order: `needs.lib.recency.file = true`, so it lives in
  `~/.olm/data/browserTabs/recency.json`, limit 2000 kept.
- The switches: `~/.olm/data/browserTabs/browsers.json`, a map from bundle id to on, the setting
  `BrowserTabs.enabledBrowsers` carried once. Both hold nothing on this machine today.

**As built, 2026-12-07.** `plugins/browsertabs/state.lua` keeps the switches, read again when the
file's time, size or inode moved, a file that will not read moved aside, and the setting written
into the file only when it holds something. The file's shape is `model.browsersFrom`, an empty map
read from an empty list too, and the setting's is `model.seedBrowsers`, a bad entry costing only
itself, both recorded and passed by the Swift port. The live config resolved the path and read both
default browsers as on, and wrote no file, since there was nothing to carry.

## The list in the app, 7.10c

`app/Plugins/BrowserTabs/`, under `olm://browserTabs`: the scripts through `osascript` with arguments,
concurrent and bounded, the permission through Apple Events in process, the window focus through
Accessibility as `OlmApps` already reads it, the Automation pane by its URL. Checks over a stand-in
browser set in `olm-fixtures`.

**As built, 2026-12-07.** `System.swift` is `BTSystem` and its live half: whether a browser is
installed and running, a script of the bundle's `browsertabs` folder run through `osascript` with the
prelude before it, both pipes read as it writes since a listing can be more than a pipe holds, and
stopped after ten seconds, the permission through `AEDeterminePermissionToAutomateTarget` off the
actor's thread, a window focused through Accessibility by the number `_AXUIElementGetWindow` answers,
the browser brought forward, and which app is in front. `BrowserTabs.swift` is the actor. An open
starts one read of every switched on browser's permission and every queryable browser's tabs at once,
a second ask joining it, and answers at once with the last listing in today's order, or Reading tabs
on the first, pending. The landing redraws only when the tabs or the pinned rows say something new.
Choosing a tab closes the list, remembers it unless its address is blank, asks the browser to select
it and, once it says so, focuses the window `BTModel.windowFor` picks, or raises the browser, and
asks once more if the browser is not in front 0.15 seconds later. Ask waits on macOS with the list up
and reads again, Open Automation settings opens the pane and closes the list. The Browsers action's
choices are switches, and flipping one writes `browsers.json`, a file that will not read moved aside
as the Lua store does. The launcher's `t` reaches the list itself, as every alias of a list the app
serves does, so the empty list says "with Browsers in Actions" there too.

## The flip, 7.10d

`browserTabs` in `migration.toml`'s `serves` and the app's natives, `test/config.golden` refreshed,
then Milos's trial, where macOS asks once per browser whether Olm may control it.
