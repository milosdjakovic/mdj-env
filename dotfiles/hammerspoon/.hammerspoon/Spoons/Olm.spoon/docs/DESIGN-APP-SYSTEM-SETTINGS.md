# System Settings panes in Olm.app

Step 6.11 of `docs/PLAN-STANDALONE.md`, the work of `plugins/systemsettings` moved into Olm.app.
Taken up by Claude on 2026-12-05 after 6.9, on Milos's word to proceed. Before it, choosing a pane
row in the app's launcher, pressing a pane's key and choosing Search Settings all ran in
Hammerspoon, which opened the pane through `open`, decided the toggle and walked System Settings'
accessibility tree for its search field.

## What moves and what stays

The work moves, the three things that reach System Settings:

- **Opening a pane**, a launcher row, by its `x-apple.systempreferences` url, through `NSWorkspace`
  rather than `/usr/bin/open`, launching System Settings where it does not run.
- **A pane key's toggle**, Hyper and comma reaching General: System Settings is hidden when it is in
  front with a window and the pane last opened is this one, and otherwise the pane opens, so a second
  press hides it and a press while another pane shows goes to this one.
- **Search Settings**, System Settings brought forward and its accessibility tree searched for a
  search or text field, fourteen deep at most, a try every 0.15 s after a quarter second, 25 at most.

The pane catalog, the launcher's pane rows and the pane keys stay Hammerspoon's, as 6.2 left the
app rows and 6.3 the launcher's window rows, until the launcher's choosing moves. Hammerspoon hands
each of the three over as `olm://systemsettings?do=open|toggle|search`, the pane's url beside it,
while the app serves `systemsettings` and runs, and does it itself otherwise. The launcher still
learns from every choice, since the choice still reaches Hammerspoon.

Nothing is dropped. The one memory, the pane last opened, is kept on both sides, so a key pressed
after the app quits goes where it would have.

## How the work is handed over

`host/bridge`'s new `runInApp(identity, action, params)` posts the URL with each param percent
encoded and answers whether it was sent, false when the tool is not in `serves` or the app does not
run, so the caller does the work itself. The root hands it to a plugin as the data word `appRun`,
beside `appServes`. `servesAction`, the way the clipboard's and input sources' actions reach the
app, carries only an action's name, and a pane needs its url, so it could not serve here.

Rejected: marking the pane actions `inApp`, which would send `do=General` and leave the app needing
the pane catalog to find General's url, a second copy of the catalog for no gain while the rows stay
Hammerspoon's. The app taking the catalog is part of the launcher's choosing moving.

## On the app's side

`app/Plugins/SystemSettings/SystemSettings.swift`, the `SystemSettingsPlugin` target, an actor over
`SSSystem`, the Mac through `NSWorkspace` and the accessibility API on a live Mac, a stand-in under
`olm-fixtures`. `main.swift` routes `olm://systemsettings?do=` to it and opens only a pane's url, so
a link cannot open anything else. Twelve checks in `olm-fixtures`' `runSystemSettings`: only a pane
url is a pane, the toggle's four cases, a row never hiding and being remembered for the key, and the
search field found on a later try and given up after 25.

**As built, 2026-12-05.** `systemsettings` joined `serves`. `config.golden` gained the one entry.
Tried by Claude the same day, System Settings quit first: the Wi-Fi pane row chosen from the app's
launcher opened System Settings on Wi-Fi, Hyper and comma went to General, again hid it and a third
time brought it back on General, and Search Settings put the cursor in its search field. The plugin's
`appRun` answered true for a probe and the app logged refusing it, so the hand-over was live and
Hammerspoon did none of the work. System Settings was quit after.
