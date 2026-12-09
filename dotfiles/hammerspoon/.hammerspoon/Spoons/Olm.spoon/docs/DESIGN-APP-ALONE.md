# Olm.app alone, step 9.2

Step 9.2 of `docs/PLAN-STANDALONE.md`: Olm.app needing nothing from Hammerspoon. Written on
2026-12-08 from an inventory of everything the app still receives from Hammerspoon. This note says
what is left and the order it goes in. Each piece keeps every feature on this machine while both Olms
run, and the last piece retires the bridge.

The goal stands as written at the top of the plan. The two Olms are independent and a machine may run
either or both. Either may take a key the other wants, as any two apps do, and neither starts, quits
or opens a window in the other. So the app claims its keys itself, and Hammerspoon's Olm keeps working
as before this project.

## What is left

Already the app's own, a switch on and the Hammerspoon read kept only for a shadow: the look, the
bottom bars, Olm Settings and its store, the toasts, the app table, the window keys' runs, the sheets'
layout, every served list.

Still Hammerspoon's, by size:

1. **Keys.** The app claims no global key until Hammerspoon's `releaseKeys` answer names it
   (`KeyOwner.take`), so with no Hammerspoon the app has no hotkeys. The held leaders, Caps Lock and
   Right Option, are Hammerspoon's while `leadersInApp` is off, and the flip still reads
   `keymap.json`'s `shared` and asks `releaseHeld`. Hyper's list verbs on the app's own lists come as
   the `verb` notification. The Globe key, capture, the clipboard's Control and Option C and V, and the
   System Settings pane keys arrive as `olm://` links that Hammerspoon's keys send. The cheat sheet of a
   held leader is shown when Hammerspoon's `sheet` notification says so, at its frame.
2. **The launcher's catalog.** `launchercatalog.json` is written by Hammerspoon and no Swift builder
   exists. Choosing any catalog row goes back as `chooseItem`, apps and actions included. Its icons
   are asked of Hammerspoon by owner and key, and its query memory comes from Hammerspoon's `memory`
   notification. Typed rows for a scope word or an alias are Hammerspoon's `rows`.
3. **Lists only Hammerspoon has.** The Aliases row, the Olm Keys page, the query scope and Tmux
   Sessions are Hammerspoon's levels hosted over the bridge. Olm Theme, Olm Placement, Olm Chooser and
   Olm Plugins are Hammerspoon's own settings lists, which Olm Settings already covers for the app.
   The System Settings pane rows are Hammerspoon's.
4. **Small reads.**
   - `run/kbd.json`: Menu Search spells shortcuts from it, while `OlmKeys/Kbd.swift` already ports it.
   - `run/filesearchtools.json`: file search's `fd` path.
   - `run/serves.json`: the stage's warm lists.
   - `keymap.json`: Olm Settings' Applications page and each plugin's Shortcuts card show the key
     Hammerspoon bound.
   - The bridge's own rows, Quit Olm App and Olm Settings, which Hammerspoon runs.
5. **Shadows and telling.**
   - Twelve shadow logs: launcher, file search, look, bars, settings, keymap, keys, sheets, apps,
     windows, clipboard and displays.
   - The telling of every settings change.
   - The one-time seeds from Hammerspoon's store and keymap.

## The order

Each piece is built, then checked live against Hammerspoon where a shadow can compare, then flipped by
a `migration.toml` switch, the way stage 8 went. A piece Milos tries by hand is said as numbered steps
with what to expect.

- **9.2a The small reads.**
  - Menu Search spells through `Kbd.swift`.
  - File search finds `fd` through `Tool.find`, declared in `dotfiles/olmapp/DEPENDENCIES`.
  - The stage's warm lists come from `serves`.
  - The Applications page and the Shortcuts cards read the app's own keymap.
  - No switch, since each answers the same today.
- **9.2b The launcher's catalog in Swift.**
  - `NativeLauncher` builds its rows from the app's own plugins, actions, the app table and the
    installed applications, in Hammerspoon's order rules, `docs/DESIGN-APP-LAUNCHER.md`.
  - Choosing a row runs it in the app.
  - Icons come from the app's own icon names.
  - The query memory is kept in the app's store.
  - Held to a recorded catalog fixture and compared with `launchercatalog.json` in the launcher shadow,
    then flipped by a `catalogInApp` switch.
- **9.2c Hammerspoon's lists in the app.**
  - The Aliases row, the Olm Keys page and the query scope are ported as the app's levels, the Olm Keys
    page from the app's keymap.
  - Tmux Sessions is not ported and stays Hammerspoon's alone, Milos's call of 2026-12-05, restated
    on 2026-12-09. The app never takes it up.
  - The System Settings pane rows come from the systemsettings tool the app already serves.
  - Quit Olm App and Olm Settings become the app's own rows.
  - The four Hammerspoon settings lists stay Hammerspoon's, since Olm Settings is the app's.
- **9.2d Keys of its own.** The app claims its whole keymap at launch from its own reading of
  `keymap.toml`, the held leaders included, so `leadersInApp` is flipped here and its physical trial is
  owed first. With it come:
  - Hyper's list verbs on the app's lists, from its own list keys;
  - the Globe key, capture, the clipboard keys and the System Settings pane keys as rows of its keymap;
  - the held sheets shown by its own hold.

  Where both Olms run, each claims what it can, and the shadows report the overlap.

  9.2d1, built 2026-12-09: behind `keysAlone`, off, the app claims its own keymap whenever Hammerspoon's
  process is not running, read from NSWorkspace, at launch and when it quits. Nothing is asked of
  Hammerspoon: every leader `appKeys` names is claimed, and with `leadersInApp` its held key too, the
  app's own keymap standing for the shared one and its own allocation for the remap. The moment
  Hammerspoon starts, every claim is dropped, and its connection hands keys over as before. A reload
  keeps the process, so the two never claim side by side. Still to come: the list keys, the Globe
  key, capture, the clipboard keys and the pane keys as the app's own rows, 9.2d2.
- **9.2e Retiring.**
  - Every switch, every shadow, the telling and the seeds go.
  - The bridge goes, `OlmBridge`, `BridgedLauncher`, `BridgedLevel` and Hammerspoon's `host/bridge`,
    with the `~/.olm/run` shares Hammerspoon writes for the app.
  - Hammerspoon's store moves to `~/.hammerspoon/olm/settings.json`, filled once from
    `~/.olm/state/settings.json`, 8.4c's piece.
  - A check proves the app starts, lists, runs and takes its keys with Hammerspoon quit.

## 9.2e call by call, planned on 2026-12-10

Before 9.2e the app still made 27 kinds of call to Hammerspoon over the bridge, received 9 kinds of
notification from it, and read 7 files Hammerspoon writes into `~/.olm/run`. 9.2d and 9.2e1 left
every one of them unused while Hammerspoon is quit, apart from what the pieces below name. Each
piece is built, checked live with Hammerspoon quit, and committed before the next.

- **9.2e2 The rows the app cannot run.**
  - Lock Screen and Sleep, the launcher's own actions, run in the app. Lock Screen's key comes with
    them.
  - App Launcher, the row Hammerspoon's launcher shows for the app's, leaves the app's catalog.
  - Olm Theme, Olm Placement, Olm Chooser and Olm Plugins leave it too. They are Hammerspoon's own
    settings lists, and Olm Settings covers each.
  - Tmux Sessions leaves it, with its words `u` and `tmux`, by Milos's call.
  - So every row the app lists, it runs.
- **9.2e3 Keys always the app's.**
  - The app claims its keymap and held keys at launch whether or not Hammerspoon runs. That is the
    `keysAlone` path, with `HammerspoonPresence` gone.
  - Gone: `releaseKeys`, `reclaimKeys`, `releaseHeld`, `reclaimHeld`, `listKey`, `heldKey`,
    `keyRan`, `sheetHold`, and the incoming `keyFired`, `keysReady`, `sheet`, `appRun` and
    `paneDrawn`.
  - A held press, a list key and a cheat sheet's hold are answered from the app's own keymap, its
    lists and the stage.
  - Running both Olms is then a choice made knowing they compete for keys, as decided on 2026-12-08.
- **9.2e4 The files Hammerspoon writes.** Each read in the app is replaced by the app's own source:
  - `chooser.json`, the look: the app's `LookModel`.
  - `run/settings.json`: the app's store.
  - `keymap.json`: the app's keymap.
  - `keypage.json`: `KeyPage`.
  - `browsers.json`: Browser Tabs' own file.
  - `launchercatalog.json`: `ownShare`.
- **9.2e5 Settings.**
  - Telling Hammerspoon each change goes: `setting`, `settingsDone`.
  - The one-time seeds go: `settingsImport` and `memoryStore`.
  - Hammerspoon's store moves to `~/.hammerspoon/olm/settings.json`, filled once from
    `~/.olm/state/settings.json`, 8.4c's piece, done on the Lua side.
- **9.2e6 The rest.**
  - Plugin links, `link`, are answered by the app's plugin host alone.
  - Toasts are the app's alone, with no Hammerspoon fallback: one the app cannot lay out is logged
    and shown as a plain message, never dropped.
  - The applications notices go: `appsChanged`, `appsReady`.
- **9.2e7 The bridge itself.**
  - Removed from the app: `Bridge`, `BridgedLauncher` and `BridgedLevel`, the levels Hammerspoon
    hosted, their 13 calls and the incoming `memory`, `launcherRedraw`, `effects` and `shadow`.
  - Removed from the spoon: `host/bridge`, so Hammerspoon's Olm runs as it did before Olm.app.
  - Every `migration.toml` switch and every shadow log goes.
  - A check proves that the app starts, lists, runs and takes its keys with Hammerspoon quit.

## Decided by Milos on 2026-12-08

- **Keys while both Olms run:** handed over while Hammerspoon is connected. In 9.2d the app claims its
  whole keymap only when Hammerspoon is not connected, and takes the handed-over keys when it is. 9.2e
  retires the handover with the bridge, and after that running both is a choice made knowing that they
  compete for keys.
- **Tmux Sessions is not ported.** It stays Hammerspoon's alone, Milos's call, and is not part of
  this migration.
