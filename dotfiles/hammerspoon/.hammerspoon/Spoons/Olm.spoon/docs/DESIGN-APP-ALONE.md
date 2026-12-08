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
  - Tmux Sessions is ported as a core plugin of the app, like the others ported in stage 7. It is
    Olm's own plugin moving, not a new one.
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
- **9.2e Retiring.**
  - Every switch, every shadow, the telling and the seeds go.
  - The bridge goes, `OlmBridge`, `BridgedLauncher`, `BridgedLevel` and Hammerspoon's `host/bridge`,
    with the `~/.olm/run` shares Hammerspoon writes for the app.
  - Hammerspoon's store moves to `~/.hammerspoon/olm/settings.json`, filled once from
    `~/.olm/state/settings.json`, 8.4c's piece.
  - A check proves the app starts, lists, runs and takes its keys with Hammerspoon quit.

## Open questions for Milos

- **Where both Olms run, on this machine until the `hammerspoon` piece is switched off, both claim
  Hyper and Meta.** Today the bridge hands keys over, so only one answers. After 9.2e a key both
  claim answers in whichever claimed it last. The proposal is that 9.2d keeps the handover while
  Hammerspoon is connected and the app claims everything only when it is not, and 9.2e retires the
  handover with the bridge. After that, running both is a choice made knowing that they compete.
- **Tmux Sessions as a core plugin of the app,** or left Hammerspoon's alone. It is the one list only
  Hammerspoon has that is a tool rather than Olm's own page.
