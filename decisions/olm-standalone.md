# Olm as an app of its own

Status. Under way. Olm moves to a native macOS app in small steps beside Hammerspoon, by
`dotfiles/hammerspoon/.hammerspoon/Spoons/Olm.spoon/docs/PLAN-STANDALONE.md`, whose Progress
section is the one record of which steps are done. Stages 0 to 2 are done, file search is the app's
since 1.5's flip on 2026-11-12, and stage 3 is under way, 3.3d built and checked live and waiting on
Milos's own trial, as that section stood on 2026-11-16.

## Now

The goal is a native app that needs no Hammerspoon, whose launcher runs no Lua and never lets a
search hold up typing, with leader keys built in so kanata and Karabiner are no longer needed, and
with built in plugins written natively beside extensions on a plugin API comparable to Raycast's,
though not compatible with Raycast's extensions. Every plugin of ours is built in, since 2026-11-28,
and extensions are everyone else's. Olm.app is built first and runs beside
Hammerspoon, kanata and the Karabiner driver. A bridge between the two processes is the one seam,
and each step moves one responsibility across it, a shadow comparison first and a flip that one
switch takes back, until nothing is left on the Hammerspoon side. Behaviour that moves is pinned
first as language neutral fixtures both sides run. No flip drops a feature. The app becomes the
daily path for a list only when every feature of the Lua one works in it, checked against a written
list, and until then that list stays on Lua. File search crossed that line on 2026-11-12 and is served by the
app where the olmapp piece is on, with turning the piece off as the way back. The launcher on Hyper
and Space is still Hammerspoon's, and the app's own launcher, which reaches Hammerspoon over the
bridge socket, runs on the trial key Hyper and 0 until step 3.5 gives it Hyper and Space.

## Rejected

- **Embedding Lua in the app to run today's core and plugins.** 2026-11-05 14:37. It was the first
  shape proposed in this conversation, a Swift app hosting Lua with the `hs` calls replaced by ports
  the app implements. Milos does not want the launcher on Lua, and a launcher whose rows and ranking
  are Lua calls on one thread is the stall this move exists to end. Lua may still run in places
  during the move, behind the bridge, and possibly later as a scripting runtime in an extension
  process.
- **Cutting over in one move.** 2026-11-05 14:37. It is the rewrite `decisions/olm-swift-chooser.md`
  turned down on 2026-10-27, every Hammerspoon module rebuilt before one plugin works, and it breaks
  everything at once. Milos asked for steps that break as little as possible.
- **Flipping file search to the app at the end of 1.3, before the rest of it.** 2026-11-08 00:23.
  The plan as first written flipped at 1.3f, with the preview pane, thumbnails, Quick Look,
  frecency and the folder search still to come in 1.4. Milos turned it down, every feature must be
  kept as the plan moves.
- **Writing the app's chooser look again in Swift.** 2026-11-08 00:58. The 1.3d window was drawn on
  sizes and fonts typed into the app by guess, and Milos saw the difference at once. A second copy
  of the look, however carefully matched, drifts the first time a setting, the theme or the
  typography changes. The app is handed the Lua view's own tables instead, until the app owns the
  look outright in a later stage.
- **Loading compiled Swift plugins while the app runs.** 2026-11-08 01:40. Milos asked whether a
  plugin could be Swift code dropped in. Loading it as a bundle is possible and fragile, since every
  plugin must match the app's Swift and build exactly, macOS signing refuses a library it did not
  see signed, and a fault in one takes the launcher down with it. A native plugin is built into the
  app, one rerun of `src/setup-olmapp.sh`, and a plugin someone else hands over is an extension in
  a process of its own, `docs/DESIGN-APP.md` in the spoon.
- **An app picker provider beside default, swift and legacy.** 2026-11-05 14:37. It would keep the
  Lua engine and put the view in another process, which is the helper process
  `decisions/olm-swift-chooser.md` turned down on 2026-10-27, since the picker contract asks
  synchronous questions a pipe answers only with a shadow copy of the panel's state. In this plan the
  app owns the engine and the view together and only plugin rows cross, asynchronously, so that
  rejection does not reach it.
- **Converting the manifests and the config to TOML first.** 2026-11-05 14:37. The bridge serves
  descriptors and the compiled keymap as JSON, so the app never needs to read a Lua manifest, and
  converting them would move every reader of a manifest, `dependencies-collect` among them, for no
  gain the app needs yet. It can come later for files the app reads itself.
- **One generation for the typed query and the highlight together.** 2026-11-07, the bridge
  protocol's first draft. Every arrow key made an in flight rows answer stale, so a list arrowed
  through while a slow supplier answered was never refreshed. The second draft then raised the
  highlight's on every keystroke too, which dropped every preview drawn while typing over one row.
  `docs/PROTOCOL-BRIDGE.md` keeps two, `q` per change of the input field and `h` per change of the
  highlighted row.
- **The Lua side acting on the highlight it last heard of.** 2026-11-07, the first draft. A Hyper
  chord heard by Hammerspoon and the app's highlight report travel on two channels nothing orders,
  so a delete could land on the row above. Every request that acts on a row names it, and a list key
  Hammerspoon hears is forwarded to the app, which owns the highlight.
- **A describe request answered with a preview per highlight.** 2026-11-07, the first draft. No
  plugin has such a member, each draws its preview pane itself from `onHighlight` and
  `onPositioned`, so the bridge is a backend of the shared preview pane instead.
- **One outcome word for what choosing did.** 2026-11-07, the first draft. The launcher's
  `intercept` answers true for a seeded query, a pushed tool and an action alike, and a plugin may
  pop and redraw in one handler, so the answer is the ordered list of stage effects the handler
  caused, recorded by a facade of the `Stage` the composition root hands out.
- **The app reading Hammerspoon's defaults domain for the frecency history.** 2026-11-10 17:05.
  It would put a second copy of the `hs.settings` key and of Hammerspoon's bundle id in the app.
  The root writes the history into a share for a served list instead, from the plugin's own word.
- **The app taking the Lua frecency history once ever.** 2026-11-10 17:05. Every trial is a flip
  and a back out, so the first trial would freeze the history and the real flip in 1.5 would miss
  every use made in the Lua list since.

- **Letting a plugin name the application and arguments `open` starts.** 2026-11-25. Built that way on
  2026-11-24. Olm starts the program itself, outside the plugin's sandbox, so a plugin could run
  anything, and without arguments too, by writing a script into its data folder and opening it in
  Terminal. Found by reading, never demonstrated.
- **Allow moving a blocked door into What it was allowed, with undo to take it back.** 2026-11-27.
  Built that way the same morning. Undo removed the line, and it came back only at the next block, so
  Milos found it lost. One row a door now stays where it is with a switch, kept across a relaunch.
  Plus and minus were turned down too, since they read as adding doors a plugin never asked for.
- **Our own plugins as external ones, beyond the lists reached constantly.** 2026-11-28. Settled on
  2026-11-20 15:50 so the format carried real plugins from the first day and a stranger's worked
  exactly as ours, and Browser Switcher ran that way from 2026-11-24. Milos asked that anything he
  develops be core, accepting that a core plugin cannot be killed or sandboxed. Ours are built into
  the app, and external plugins stay for everyone else's.

- **The config kept in Lua, or moved to JSON, YAML or a property list.** 2026-11-29, 8.1. Lua would
  have the app embed a Lua runtime only to read its config, and the files are code a reader other
  than Lua cannot see into. JSON has no comments, which these files are mostly made of. YAML has no
  Swift reader either and reads a mistyped value as another. A property list is not edited by hand.
  `docs/DESIGN-APP-CONFIG.md`.
- **TOMLKit for the app's TOML.** 2026-11-29, 8.1. It wraps the C++ toml++ library, would be the
  app's first package from outside this repository, and would still leave the Lua side a reader that
  has to agree with it. A stated subset read by one reader on each side, held to shared fixtures, was
  chosen instead.
- **The config in `~/.olm/config/` or kept in `~/.hammerspoon/config/`.** 2026-11-29, 8.1. `~/.olm` is
  this machine's state and none of it is in git, so a tracked folder there mixes the two. The
  Hammerspoon folder goes with Hammerspoon.

## Log

- 2026-11-05 14:37. The route was settled with Milos in one conversation. Three read only sweeps
  of the spoon found about 1150 `hs` references in 180 files, 595 of them in plugins, the pure core
  libs the registry, keymap, binder, wiring, ranking, matching and geometry, the picker, preview
  pane and panel already behind backends the Swift library draws, and that library linking LuaSkin
  in three files. Milos asked first for no Lua in the launcher and leader keys built in, then for
  the move to be staged with Olm.app beside Hammerspoon, kanata and the Karabiner driver, then for
  a written plan with testing and the smallest blast radius per step, which is
  `docs/PLAN-STANDALONE.md` in the spoon.
- 2026-11-05 14:37. Two claims of those sweeps were checked and were wrong. FileSearch calls no
  `hs.execute` and no plugin calls `hs.alert`, every match was a comment. What the sweeps found
  that does hold is blocking `hs.execute` in dockautohide, tmuxsessions, the mullvad and ivpn
  providers, displayprofiles and the browsertabs permission check, and blocking
  `hs.osascript.applescript` in three tmuxsessions providers and the clipboard's Finder target.
- 2026-11-05 15:40, estimated from the conversation. The plan was reshaped at Milos's request
  around a resting point, the end of a stage in which Olm.app draws, searches and navigates every
  list on threads of its own and reaches Hammerspoon as a dependency for keys, app switching,
  window management and the plugins not yet native, with kanata and the Karabiner driver as they
  are. Everything after it is optional. File search was put first as a pilot, because its paints
  measured about 380 milliseconds on Hammerspoon's main thread, which stalls every leader key, and
  because its index is already Swift, so the pilot needs only an `olm://` URL and no socket
  bridge. Stage 0 keeps every step, reordered so the LuaSkin step runs first and the file search
  grammar fixtures come before the pilot.
- 2026-11-06 16:57. Step 0.5's scope was corrected before it was finished. The plan named seven lines of
  `native/Pane.swift`, and the whole of `PaneReader` reads Lua, as do five initialisers in
  `native/Model.swift` it did not name, which take a `LuaReader`. All of them moved into
  `native/Lua.swift`, so a file outside the seam touches no LuaSkin and no Lua. `LuaValue` is still
  named by `Panel.swift`'s `Ask`, a plain enum with no Lua in it, left for 0.6's data source protocol.
- 2026-11-07 10:51. Step 0.2 was finished. The fixtures are JSON under the spoon's
  `test/fixtures/<area>/`, read in Lua by `test/fixtures.lua` with a JSON reader of its own,
  `test/json.lua`, since the dry gate has no `hs.json`, and the dry gate runs them. Two sorts are
  kept apart. A rule fixture states the answer a rule gives and is never recorded. A corpus records
  what the Lua answered, 74 queries over one launcher shaped list using every field of the row
  vocabulary, because the rule cases alone are about 60 and the Swift port of the 878 line matcher
  needs to be checked far wider than that. It is refreshed with `--record` after a change made on
  purpose. Only the shared fuzzy matcher is pinned, since the rule cases written with a hand made
  matcher in `test/cases/rankvocabulary.lua` have no language neutral form, and the case with a
  150 character title in `test/ranking.lua` is covered by the bonus rule rather than copied.
  `test/ranking.lua` stays beside the fixtures. A broken rule case and a broken memory case each
  failed the gate, and bad JSON is refused with its offset.
- 2026-11-07 10:51. `test/swiftpane.sh` failed once inside `suite.sh dry` on the 0.2 worktree and
  passed on the next suite run and on three runs alone, with no Swift changed. The failing output
  was not kept, so the cause is not known. Recheck it if it fails again, keeping the output.
- 2026-11-07 11:13. Step 0.3a was finished, `test/fixtures/filesearch/`, the grammar of
  `plugins/filesearch/query.lua` as 29 parse cases and 16 cases of when a query narrows the held
  rows, each with a types table of its own so a change to `config/filesearch.lua` never moves them.
  The grammar had no test of its own, so the cases are its header's rules rather than a lifted test.
  A broken case failed the gate.
- 2026-11-07 11:10. Open question 1 was decided by Milos. Olm.app's code lives in this repository
  until Olm is decoupled, the resting point at the end of stage 3, in his words keep everything
  here until it is completely decoupled. A repository of its own, which the plan recommended, is
  not rejected, only deferred to after the resting point. The folder is chosen at step 1.1.
- 2026-11-07 11:24. Step 0.4 was finished, `docs/PROTOCOL-BRIDGE.md` in the spoon, after two rounds of
  adversarial review by a reviewer reading the code, who found fourteen problems in the first draft,
  two critical, and nine more in the second, three of them high. Every one was answered in the text,
  and the four designs turned down are under Rejected. The ones that held were checked against the
  code before being accepted, `root/compose.lua`'s `run` ignoring the row, `stageTextBudget` being
  pixels, the launcher's exclusive query sources and its own calls on `_stage`. What the protocol
  leaves to the step that serves each tool is said there, among it a plugin that defers work of its
  own and reads the stage words later, Clipboard History's paste behind a nonactivating panel, and
  how a supplier that builds fresh item tables on every call costs once rows are sent as changes.
- 2026-11-07 11:31. Step 0.6 was built, waiting only for its live load. The panel tells its driver through
  `ChooserSource` in the new `native/Source.swift`, with `PanelValue` in place of `LuaValue`, and
  Entry.swift answers it for Lua. The main thread probe moved out of Entry.swift into
  `native/Perf.swift`, since the drawing code calls it and the package has no Entry.swift.
  `Package.swift` beside `native/` builds every file but `Lua.swift`, `Entry.swift` and `bridge.h`,
  and `test/swiftpackage.sh`, run by `suite.sh dry`, builds it and runs `olm-chooser-smoke`, a list
  from a fake source with no window. Two facts about macOS 27's command line tools shaped it. Their
  SwiftPM's default build system fails to start, `Could not initialize build system`, and the older
  native one, deprecated, works, so the gate passes `--build-system native`. And they ship neither
  XCTest nor Swift Testing, so the check is an executable, and `swift test` for the app, which the
  plan names, works only with a full Xcode, which this machine has. Whether the app's tests need
  Xcode or stay executables is for step 1.1 to decide.
- 2026-11-07 11:43. Step 0.6's live load passed. Through the test lock the worktree's library built
  in the background, the fallback served until the reload as it should, and after it the swift
  chooser served the new image with the probe answering, and the console held no error, only the
  five warnings this machine always has, IVPN absent, a screen with no display profile and two keys
  the layout lacks.
- 2026-11-07 12:04. Steps 0.3b to 0.3e were finished together, and stage 0 with them. Lifting the bottom bar,
  keymap resolution, the remap and the list keys by hand meant transcribing a 1900 line module's
  tests, so they were lifted mechanically instead. `test/fixtures-record.lua` runs an existing test
  with a module's functions wrapped and writes each call it makes and the answer as kind `calls`,
  a function handed in recorded with its whole dialogue, and `fixtures.lua` replays them, 276 cases
  in all. Four things had to be learned to make a recording faithful. A module changes the tables
  it is handed, so it is called with the real tables, recorders swapped in place and back, and the
  arguments after the call are kept when they changed. A table inheriting through `__index`, the
  keycodes, is read through its chain, and one whose `__index` is a function is carried as lazy,
  raising on replay if read. A `kbd` key or chord is a typed value. And the dry gate's stand in
  keycode table invents codes as names are asked, so the recordings use a real table dumped from
  Hammerspoon into `test/fixtures/keys/keycodes.lua`, and each composition run under the recorder
  is checked against its keymap's golden. Two recordings then differed, because `lib/resolve.lua`
  filled `plan.obligations` and each `degraded` list in pairs order, which changes per run, so both
  are now sorted once filled, which changes nothing but their order and makes the plan the same on
  every load. The bottom bar is recorded from `keymap-person.lua`, the only plain test that calls it,
  so it moves with the person's keymap as `keys.golden` does, and `goldens.sh --update` records the
  fixtures again. They take 2.4 MB, nearly all of it the plan each fixture keymap's run builds.
- 2026-11-07 12:21. Step 1.1 was finished. Olm.app's code is `app/` inside the spoon, beside the
  Lua it replaces piece by piece, so the spoon stays the one thing that is Olm, and its package
  depends on the swift chooser's by path. It is built into `~/.olm/app`, beside Olm's data and out
  of the Applications folder, since it is a part of Olm rather than an app a person opens, by
  `src/setup-olmapp.sh` where the `olmapp` piece is on, off by default. Its bundle id is
  `local.olm.Olm`, a placeholder until signing in stage 6 needs a real one. The app's checks are
  programs, `test/olmapp.sh` today, rather than `swift test`, because the command line tools ship
  no test framework and a check only a full Xcode can run would leave the other machines
  unchecked. `hs` was found to wait on a stdin that is no terminal, which made a captured call look
  as if it printed nothing.
- 2026-11-07 20:30. Step 1.2 was built, waiting for its hand trial. A machine's piece reaches the
  running config as `~/.hammerspoon/machine-pieces.lua`, written by `src/setup-hammerspoon-apps.sh`
  from `src/machine.sh` beside the two machine files it already copies, since Hammerspoon cannot
  ask `machines/` and a difference between machines is a piece, never a branch. The open key is
  taken by swapping the function its keymap row runs, in the root between the keymap and the
  binder, rather than by a keymap entry naming the chord, which would have had to repeat file
  search's chord on that machine and drift from it. So the keymap, the cheat sheets and the goldens
  are the same with the piece on or off. Which tools the app serves is a list in
  `config/plugins.lua`, since the dry gate keeps a host from naming a plugin. The key opens the app
  with `open -g`, which does not bring the app forward, since its chooser is a nonactivating panel.
- 2026-11-07 20:50. Step 1.2 was finished. Milos tried it with the olmapp piece on, and file
  search's key showed the app's chooser, which closed on Escape and on a press outside, while the
  launcher's file search scope still searched in Lua. With the piece off again the key opened the
  Lua file search, so the back out holds. The first reload with the piece on came up on the fallback
  chooser, the swift library rebuilding itself with no Swift source changed, cause not known.
- 2026-11-07 20:53. Step 1.3 was split into six parts in the plan, since it ports the grammar, the
  ranking and the index and also moves a list, each of which has its own gate. 1.3a was finished:
  the grammar is `app/Sources/OlmSearch/Query.swift`, read in UTF-8 bytes as Lua reads it, and
  `olm-fixtures` runs the shared JSON fixtures in Swift from the dry suite. A kind not ported yet
  is reported, never counted as a pass.
- 2026-11-07 20:58. Step 1.3c was finished. The app searches file search's index by running the
  plugin's own helper, `fileindex.swift` compiled into the app's bundle, rather than by compiling
  that source into the app as a library. The file has top level code, which a library target cannot
  hold, and splitting it would have changed how the Lua plugin builds its helper in a step meant to
  leave the plugin alone. The app reads the index the Lua side builds and never builds one, so the
  index has one owner. A search of the real index, 170,196 entries, measured about 10 milliseconds
  with the process start. The ranking port, step 1.3b, runs in parallel in a worktree of its own.
- 2026-11-07 21:04. Step 1.3b was finished, the shared ranking ported to Swift as `Match.swift` and
  `Rank.swift` in `OlmSearch`, by an agent in a worktree and checked here before it was taken. Every
  rank.order and rank.corpus case passes, and 5176 generated queries over 77 hard rows agreed with
  the Lua answers. The JSON reader tells a boolean from a number by its Core Foundation type, since
  `"bonus": 1` and `"pinned": true` otherwise read as each other and the engine's checks depend on
  the difference. The long field memo was left out, which costs time on a body over 256 bytes and
  changes no answer.
- 2026-11-07 21:10. Step 1.3d was built, waiting for its hand trial. The app's file search engine
  narrows, ranks and answers off the main thread over the index, and the app's chooser lists it.
  What the app reads of the config, file search's types and limits, the bridge writes to
  `~/.olm/run/filesearch.json` where the piece is on, so the Lua config stays its one owner and the
  app holds a copy it never edits. The panel's types stay reached through a testable import rather
  than made public, since making them public touches every file Hammerspoon loads for no behaviour.
- 2026-11-08 00:23. The 1.3d trial, with the piece on. Typing listed results and Return opened the
  file. Every icon flickered on each keystroke, since the app sent each row without its icon and the
  list fetched icons only once a row was on screen. Fixed: the app caches each file's icon and sends
  it with the row, and an answer with the same files in the same order redraws nothing. The window
  having no preview pane led Milos to state that all functionality must be preserved as the plan
  moves. That is rule 9 of the plan now. 1.3f keeps its timings and trial and loses the flip,
  1.4e adds the folder search, 1.4f the bottom bar, the actions and info panes and the remaining
  keys, and 1.5 checks every feature against a written list before the flip.
- 2026-11-08 00:58. The 1.3d second trial passed, the icons steady and Command and Return revealing
  the file. Milos said he does not want to see a difference in the core's UI, so the look is part
  of rule 9. The app's chooser now draws with the swift chooser's own style and sizes, which the
  swift provider's look builds by running the Lua view's restyle and place against a recording
  native table for each half, and the bridge writes to `~/.olm/run/chooser.json`. Both
  Hammerspoon's panel and the app read those tables through one field list, `native/Fields.swift`,
  and the app places them with a port of `geometry.resolve` pinned by a recorded fixture. Writing
  the look again in Swift was not done, since two descriptions of one look drift. The open key's
  URL now carries Olm's placement choice, since it changes with no reload.
- 2026-11-08 01:40. Milos asked for the app's structure to be designed before more of file search
  lands in it, and better than the Lua Olm's. `docs/DESIGN-APP.md` in the spoon is that design.
  Every plugin Olm ships becomes Swift, each a module that can import only the shared vocabulary,
  and JavaScript is kept for extensions someone else writes, only if wanted. Every list, native or
  bridged, answers through one `ListSource` protocol shaped like the bridge's requests, so a
  plugin's flip is which source the registry hands the stage. Step 1.3g moves the pilot onto it
  before 1.4a.
- 2026-11-08 08:05. The look trial of 1.3d passed. Milos found the app's file search matching the
  Lua one apart from the preview pane, step 1.4a, so handing the app the swift chooser's own
  tables holds, and 1.3d is ticked.
- 2026-11-08 08:45. The shadow of 1.3e runs from the Lua side. The plan had the app ask Lua for
  each query, which needs the app to be the list a person types into for those days. Milos chose to
  keep the Lua file search as the daily one, rule 9, so the Lua list hands each settled answer to
  the app, `olm://shadow`, and the app answers it with an engine of its own and logs the
  difference. While it runs, the bridge serves no key, and a trial adds file search back for the
  trial alone.
- 2026-11-08 09:10. Step 1.3g put the pilot on docs/DESIGN-APP.md's structure. Two choices came
  out of the code rather than the design. Opening a file and revealing it are effects the stage
  performs after hiding, not services a plugin calls, so the work never lands in Olm.app's window
  and a plugin is checked with no AppKit. And the index ask is cancelled with its task rather than
  superseded by a generation, since an async ask that never answers leaks its continuation. The
  design file was corrected in the same change.
- 2026-11-08 12:30. The three timings of step 1.3f are measured inside the swift chooser's panel,
  `native/Timings.swift`, not by signposts on the app's stage as docs/DESIGN-APP.md had it. The
  Lua file search inside Hammerspoon and Olm.app draw through the same panel, so one piece of code
  on one clock times both, which is what makes the numbers comparable. A signpost on the stage
  would have timed the app alone. It is off unless `~/.olm/run/timings` exists, so neither process
  pays for it outside a trial. The design file was corrected in the same change.
- 2026-11-08 17:40. Corrected. The entry of 08:45 had the bridge hand each settled answer to the
  app through `open -g` and `olm://shadow`. Running `open` while the Lua file search was up, opened
  by its own key, left that list with no rows for anything typed, while the same list reached
  through the launcher worked, found in the 1.3f trial and narrowed live, the shadow off and then
  only its open left out. The mechanism inside AppKit was not traced. The bridge now starts the app
  once, hidden, when the shadow is wired, and tells it each answer by the distributed notification
  `local.olm.Olm.shadow`. The note of 09:10 under 1.3g blaming a test for the same symptom was this
  fault too.
- 2026-11-08 21:30. Found. The one hidden start of 17:40, `open -g -j`, left the app hidden, and a
  hidden app's panel takes key but is never drawn, so with the app serving file search's key the
  key took focus and showed nothing. The stage now unhides the app as it opens a list, so the
  hidden start stays and a list is drawn however the app was started.
- 2026-11-08 21:45. Step 1.3f is ticked on its trial, the app's echo steadier and its worst
  settle 172 ms against the Lua file search's 9 s. The three character minimum on an unscoped
  file search is kept for now and became step 1.4g, since the shadow of 1.3e compares both sides
  and a limit lowered on one side would log every short query as a difference.
- 2026-11-08 22:35. Step 1.4a ports the parts of the Lua UI kit a preview pane uses into the app,
  `measure.lua`, `tabs.lua`, `layout.lua` and `sidepanel-nodes.lua`, rather than having Hammerspoon
  lay the pane out and hand the app its elements, since the app describes rows Hammerspoon never
  sees and rule 8 keeps that work off any main thread but the app's own. The tokens are not ported,
  they come from the kit through the bridge, `chooser.json` under `pane`, so the look keeps one
  owner as rule 9 asks. A width is NSString's size with the font alone, which equals
  `hs.drawing.getTextDrawingSize` to the last bit for every role's font, so the two sides break a
  line at the same character. The fixture `test/fixtures/chooser/pane.json` records every width the
  Lua layout asked for with what it drew, so the Lua runner checks the Lua code offline and the
  Swift runner checks the port and its measurer against the same answers. The read is the helper's
  peek done in process on a thread of its own, checked against the helper by `olm-index-check`.
- 2026-11-08 23:55. Step 1.4a is ticked on its trial. A served key reaches a running app by the
  distributed notification `local.olm.Olm.open` rather than `open`, some fifty milliseconds sooner,
  and `open` stays for an app not running. The stage shows a window only once its first rows and
  first preview are drawn, capped at 150 ms. The pane's scroll keys move to 1.4f with every other
  list key, since Hammerspoon holds the leader and no Hyper chord reaches the app's list today.
- 2026-11-08 23:40. Step 1.4h is added at Milos's request. `.app` listing Safari alone, seen in the
  1.4a trial, is the shared helper's `recent` skipping every folder, so a folder named with the type
  asked for is kept. It changes the helper both file searches ask, so both move in one step.
- 2026-11-08 23:45. Step 1.4b, built and not yet tried by hand. Olm.app's file search keeps its
  Quick Look renders in a directory of its own, `~/.olm/cache/filesearch/previews-app`, named and
  swept as `thumbs.lua` names and sweeps its own, and only reads the Lua side's `cacheDir`, rather
  than sharing one directory. Rule 1 asks one owner per store, and the Lua side's scratch folder
  for a render is named after the render, so a second writer running the same render would rename
  the result out from under the first, and two sweeps would each count the other's files. Reading
  costs nothing and saves a second render of a file the Lua side already drew, and a file swept
  between the look and the read is only a miss. The renders are `qlmanage -t -s imageEdge`, the Lua
  invocation, rather than `QLThumbnailGenerator`, so both panes are handed the same pixels, 72 dpi
  and 600 on the larger edge, and the same type answers the same way. A raster within
  `nativeMaxBytes` is drawn from its own file as on the Lua side, though the app has no main thread
  reason for the cap, since a picture through Quick Look is 600 pixels and one drawn from its file
  is its own size, and keeping the cap is what keeps the two panes alike. Unlike the Lua side a
  render is bounded at 20 s and ended once no row waits on it.
- 2026-11-09 10:10. Step 1.4b ticked after a trial by hand in three rounds. The app's preview pane
  never shows a row the highlight has left, Milos's rule. Past 150 ms without the highlighted row
  drawn, the pane shows that row's name over the system spinner, whatever the read waits on. Fixing
  the one hold he saw was tried first, by a trace through NSLog, and could not be read, since the
  unified log redacts an NSLog argument, so a rule that covers every hold was chosen over a fix for
  one. A picture on its way shows the spinner in place of the word rendering, so the app's pane
  differs from the Lua one there, by his call over rule 9's look.
- 2026-11-09 10:10. A file iCloud holds as a placeholder, `dataless` in its stat flags, is never read
  by the app's pane, Milos's call, since reading its head or rendering it downloads it, which held
  the whole pane on the download. It is described from its stat, heading and facts, and said to be
  in iCloud and not downloaded. Downloading it on the preview, as the Lua pane does, was rejected.
  A Download action with its shortcut named in the pane is step 1.4i, after the actions pane of
  1.4f. The Lua side is left downloading, rule 7.
- 2026-11-09 10:10. Every trial handed to Milos is written out as a numbered list of actions with
  what each should show, a few scenarios that might hold a hiccup, and what to report, his rule,
  in the plan's How we test.
- 2026-11-09 10:25. Found while planning 1.4j. Olm.app is signed ad hoc, `codesign -d -r-` answers
  `designated => cdhash H"..."`, so the privacy system takes every build for a new app and forgets
  its folder grants on each `setup-olmapp.sh`, which is why the prompts kept coming back during the
  1.4b trial. Asking up front is worthless until the identity holds across builds, so 1.4j fixes
  that first, by a designated requirement naming the bundle id or a certificate made once on the
  machine, chosen by which one macOS is seen to keep a grant for.
- 2026-11-09 10:40. Step 1.4j built, not yet tried by hand. The app is signed ad hoc with a
  designated requirement naming its bundle id, so a rebuild is meant to keep its folder grants, which
  only a live rebuild can show. A signing certificate made on the machine was kept as the fallback,
  since it needs a keychain step a person takes. File search asks for Desktop, Documents and
  Downloads from one pinned row on its first open, rather than a window of its own, since a row in
  the list is how every Olm choice is offered, and its preview says why. Asking at the app's launch
  was turned down, since the shadow starts the app hidden and a prompt nobody expects would arrive
  then. The answers live in the plugin's store, `~/.olm/state/filesearch`.
- 2026-11-09 11:40. Step 1.4j ticked after a trial by hand in three rounds. The designated
  requirement naming the bundle id keeps a folder grant across a rebuild, seen live, so the
  certificate fallback is not needed. A refused folder is asked again from the list, Ask Again,
  which resets the app's own answer with `tccutil` and touches the folder, rather than sending the
  person to System Settings, where Milos could not find the switch. Saying a refusal once was
  rejected, since the row was gone before he could use it, and the row now stays while a folder is
  refused. Both rows wear ✅, his rule that a row wears its intent and never its state.
- 2026-11-09 14:45. Step 1.4f's design note agreed, `docs/DESIGN-APP-LIST-KEYS.md` in the spoon.
  While Olm.app's file search is up, the app tells the bridge so by a distributed notification,
  `lib/listopen.lua` answers that list open through a question the root hands in, and every list
  key routed to it is posted to the app as a verb the app runs on its own highlight, step 3.4's
  shape on 1.2's notifications. Milos left the three open choices to whatever best keeps speed and
  consistency. The bridge marks the list open the moment its key posts the open note, dropped if
  the app has not confirmed within a second, so a list key typed straight after the open key never
  runs the global binding. The words for the bar and both floating panes are a share written at
  load from the same plan, since nothing then crosses per keystroke and file search has no live
  gate, a live bar model being stage 2's. The app's plain Command and J or K scroll goes, since the
  Lua list answers only Hyper with Command and J or K.
- 2026-11-09 16:20. Piece one of step 1.4f passed Milos's hand trial, every step but the preview
  scroll, whose key he turned down. Hyper with Command and J or K read as no key at all, a second
  modifier under a leader that is held, so both lists with a preview pane, file search and the
  clipboard, now scroll it on Hyper and D or U, down and up, Vim's Control and D or U. Keeping
  Command and J or K was rejected for that reason. Moving only file search was rejected, since the
  two lists would then scroll on different keys. The clipboard's Delete, which held D, moved to
  Hyper and Backspace, Milos's pick over Hyper and R. Hyper and U opens tmux sessions with no list
  open, and the open list's own key wins over it, as Hyper and J does over the emoji picker.
- 2026-11-09 18:05. Corrects the entry of 16:20 on the clipboard's Delete. Hyper and Backspace
  never reached macOS on this machine. A key watcher below Hammerspoon's hotkeys saw nothing for
  a physical press while a synthetic one arrived, so the press is lost under the system, kanata or
  its driver, and kanata's own log says nothing. Delete now sits on Hyper and R, for remove, in
  every list that has one, the clipboard, Display Profiles and Workspaces, Milos's pick over
  Hyper with Shift and D and over looking into kanata first. A key on a verb that declares
  confirm now asks first, the actions pane opening straight on that verb's Cancel and confirm
  rows, so the key and the pane ask the same question. Running the verb immediately was rejected
  as deleting a profile or a layout with no question. The same trial found the actions pane
  drawing the list on row one between giving the query back and putting the row back, a flicker
  through the first row's preview on every verb chosen there, so the row now comes back in the
  same turn and a chosen verb answers stay.
- 2026-11-09 19:10. Piece two of step 1.4f built, the bar, the info pane and the field keys of a
  list Olm.app serves, from a share the bridge writes at load, `<tool>keys.json`, as the design
  note decided. The bar is read in Swift through the shared field protocol, so Hammerspoon's panel
  and the app read it alike, rather than a second JSON reader beside the Lua one. The info icon
  crosses as a PNG data URL drawn by the Lua resolver, rather than an SF Symbol name the app would
  draw, since a person whose icon set is emoji would then see a different icon in the app. The
  app's own Command and Return lookup is gone, the share's field keys answering it.
- 2026-11-09 21:57. Piece two's trial found Escape over the app's info pane closing the whole list,
  since the app's stage hid on dismiss without asking the pane. Milos then stated the rule for both
  panes. A key that acts on the list closes an open info pane or actions pane and still does what it
  does, a move, typing, the preview pane's scroll or a verb, since a pane left open over a list the
  keys go on changing is not natural. Escape closes only the pane, and a shortcut that closes the
  list, a Hyper key opening another tool, closes everything as before. The app's info pane now
  closes on Escape, typing, a move by key, Backspace and every verb but its own, and a pointer
  passing over a row leaves it open. In the Lua lists the info pane already did all of this. The
  actions pane keeps its own keys, moving, Return, typing to filter and its toggle, and any other
  list key closes it first through the root's claim. The app's actions pane is piece three and
  takes the same rule.
- 2026-11-09 22:20. Milos asked, during the same trial, that the pointer follow the rule too. While
  the info pane or the actions pane is open the list behind it takes no hover, so its highlight
  and its preview hold, a scroll anywhere but on the pane closes the pane and moves nothing, and a
  press behind the actions pane closes it and chooses nothing, as a press behind the info pane
  already did. The bar keeps its own presses. One engine word, closePanes, closes whichever pane is
  open, asked by the Lua canvas, the native panel through the swift view and the app's stage alike.
- 2026-11-09 23:05. Piece three of step 1.4f built, the actions pane in the app's file search. Its
  rows and its open bar come from the same share as the bar, rowsFor and bottomBarModel with the pane
  open, rather than a second list of verbs written in Swift, so the words, icons and keys are the Lua
  pane's. A row the app cannot run is left out rather than shown dead, which keeps Quick Look until
  1.4c and Into Folder and Up a Level until 1.4e off the app's pane, written down so the parity list
  of 1.5 asks for them. The applies gates are answered by the source through a new ListSource word,
  as the Lua surface answers them through its colon methods.
- 2026-11-09 23:52. Piece three passed its hand trial and merged. Milos asked in it that the actions
  pane's search leave the list's input field, in every list. The pane carries its own search field
  as its bottom line, at the size of the pane's rows, its placeholder Search Actions, and the caret
  moves into it while the pane is open, so the list's field keeps its text and nothing has to be
  given back on close. Both fields derive from one base field made customizable, rather than a
  second text field written beside the first. Built next, before Command and a digit.
- 2026-11-10 00:40. The actions pane's own input field built, in the swift chooser, the canvas
  chooser and Olm.app alike. Both fields come from one, `native/InputField.swift` in Swift and
  `field/render.lua` on the canvas, rather than a second text field written beside the first. The
  engine keeps its one text and the pane still clears and restores it, rather than the engine
  growing a second query, since the views drawing the held text in the list's field and the live
  one at the pane's foot gives what Milos asked for with no change to how any key is decided.
- 2026-11-10 00:15. Milos placed the pane's field in its trial. Its text starts exactly at the left
  edge of the rows' icons rather than under the labels, and no rule stands above it, so it reads as
  one more line of the pane. Typing that filters out every row shows one dimmed line, No results,
  the list's own words, left aligned where the first row would be, rather than an empty pane.
- 2026-11-10 00:55. Piece four of step 1.4f, Command and a digit held against the Lua list. Over an
  open actions pane the Lua list chose the pane's row in that place, though the pane's rows carry no
  number, and the app closed the pane and chose the list's row. Milos chose the app's answer, the
  pane rule applied to the digits, so the Lua engine closes the pane before choosing the slot. The
  app now also chooses whether or not the list shows numbers and moves the highlight first, as the
  Lua list does.
- 2026-11-10 08:28. Piece four's trial found a pane closed by the key that also closes the list,
  Command and a digit or an action chosen in the actions pane, starting its fold onto the bar and
  the list's fade then cutting the fold halfway. Such a pane now goes down whole with the list, the
  way the list closing over an open pane looks. The app leaves both panes standing until the row's
  answer is back and closes them only when the answer keeps the list up, and the swift panel takes
  back a fold that has drawn no frame yet when it hides, which is the Lua engine closing the pane
  and the list in one turn. Milos confirmed it in the app. The clipboard list he tried was the
  canvas chooser, so the panel's take back has no hand trial in a Lua native list yet.
- 2026-11-10 08:40. The panel's take back was then tried by hand in the Lua native list, file
  search served by Hammerspoon again, and Milos confirmed it, so piece four passed and step 1.4f is
  done.
- 2026-11-10 09:10. Step 1.4c, Quick Look in the app, design note `docs/DESIGN-APP-QUICK-LOOK.md`
  agreed by Milos. The app opens the Lua helper's own panel, `viewers/quicklook.swift`, in its own
  process, `OlmCore/QuickLook.swift`, rather than compiling and starting the helper per file, so
  the two lists look the same. The source answers a `quickLook` effect for its `peekPreview`
  action, the Lua verb's name, and the stage owns the panel and the list's rules, Escape closing
  it first, the list closing it with itself and a press on it not counting as outside the list.
  The panel refuses key, since in the app's process it would take key from the list, which closes
  on resigning it. The use Quick Look notes for frecency is left to 1.4d, and the app offers Quick
  Look without the Lua list's `askedPreview` gate, having no helper to compile.
- 2026-11-10 10:05. Step 1.4c's first trial. Milos asked that Quick Look be one Olm glass pane
  following Olm's radius, paddings, fonts and colours rather than macOS's panel, with a top line
  of close disc, file name and an Open in button carrying the Return key cap, the content in a
  rounded inset below, and that it live in the core for every plugin and both lists. He chose the
  header and the core placement, and agreed that the pane follows the highlight, which the Lua
  helper never did only because a process per arrow key was too slow, and which keeps the Return
  key cap honest. Built as `native/QuickLook.swift` in the swift chooser's shared library, owned
  by the panel, which keeps Escape, closing with the list and a press on it, and reached from Lua
  by a root word `quickLook(path, follow)`. The note had the helper move into the core as the
  word's fallback for the canvas chooser. In the build it stayed in file search instead, run only
  where the word answers false, the same behaviour with no dependency moved. The app's own
  `OlmCore/QuickLook.swift` from the first build was removed.
- 2026-11-10 12:16. Step 1.4c's look, from Milos in the app's trial. The header is one actions
  pane line tall with its paddings, the close is the `xmark.circle.fill` symbol at the info pane's
  icon size in the dim text colour, and the Open button's Return key cap ends at the inset's right
  edge. He asked for the cap to round on the pane's corner. A top right corner of its own was
  built first and he rejected rounding one corner alone, so a key cap keeps one radius for all four
  corners, nested in its holder's as before, and a host may drive it instead, which only the Quick
  Look pane does, at the glass's radius less the padding.
- 2026-11-10 12:40. Step 1.4c's hand trial passed in the Lua native list too, file search served
  by Hammerspoon again, Milos confirming every step, the pane's look, following the highlight,
  Escape closing the pane alone, a press on the pane, Return and the Open button opening the file
  shown, and the pane closing with the list. Step 1.4c is done, and 1.4k is next.
- 2026-11-10 13:30. Step 1.4k, Copy File and Copy Folder, built, Milos having asked for it and
  then for the build. One verb, `copyFile` on Hyper and C, puts the file or folder itself on the
  clipboard as a file URL, the way Finder's Copy does, in the Lua list through
  `hs.pasteboard.writeObjects` and in the app through a `copyFile` effect. Two verbs sharing c,
  one per kind, was turned down, since the keymap refuses two actions on one slot. Its word over a
  folder comes from the presentation's existing `labels` member, which now answers any verb by its
  action name beside `primary` and `secondary`, so the bottom bar, the info pane and the actions
  pane read one answer, and the app's source answers the same through a new `label` call. The
  app's info pane now opens once the source has given its lines their words, so a line never
  changes under the eye.
- 2026-11-10 13:55. Step 1.4k's hand trial passed in the app and in the Lua native list, Milos
  confirming the word over a file and a folder in the actions pane and the info pane and a paste
  in Finder copying the file and the folder, and he asked for the merge. Step 1.4k is done.
- 2026-11-10 14:20. Step 1.4h built. The helper's `recent` keeps a folder when a type is asked
  for and the folder's name ends in it, a bundle such as an app, and leaves every folder out of
  the untyped recent list as before. Both file searches ask the one helper, so both change, and a
  bundle's row and preview pane stay a folder's, as the plan has it.
- 2026-11-10 14:40. Step 1.4h's hand trial passed in the app and in the Lua native list, Milos
  confirming `.app` listing every app, an app opening on Return, the plain recent list keeping
  files only and another type unchanged. Step 1.4h is done.
- 2026-11-10 15:20. Step 1.4e, folder search in the app, design note
  `docs/DESIGN-APP-FOLDER-SEARCH.md` agreed and built. The app runs the Lua side's own tools, a
  browse through `/bin/ls` and a search through fd with walk.lua's arguments, so gitignore and the
  bang mean the same in both lists. Milos chose how the app finds fd, the root writing each served
  list's declared tools as the door resolved them into a `<tool>tools.json` share, so fd stays
  declared once and resolved once, over the app looking for it itself, which would be a second
  resolver. He chose too that the shadow compares a browse, which ls orders, and keeps skipping a
  search beneath a folder, which fd answers in no fixed order and cuts at its cap. Into Folder, Up
  a Level and the `..` row write a query into the field through a new `setQuery` effect. The note
  had shared fixtures pin the resolution, and since the Lua resolver asks `hs.fs`, which the
  fixture runner cannot stand in for, the Swift port is pinned by the index check instead.
- 2026-11-10 15:50. Step 1.4e's hand trial passed in the app and in the Lua native list, Milos
  confirming a browse with its `..` row going up in place, Into Folder and Up a Level, a search
  beneath a folder, a hidden one, a folder that is not there, an empty folder, and an unscoped
  search unchanged. Step 1.4e is done.
- 2026-11-10 17:05. Step 1.4d, frecency in the app, design note `docs/DESIGN-APP-FRECENCY.md`
  agreed and built. The app keeps a port of `frecency.lua` in its own state folder, gives every row
  its use as a bonus, floats the paths used most to the top of the plain recent list, notes a use
  on every action but the `..` row's, and shows USED in the preview pane. Milos chose the history
  reaching the app through a `<tool>history.json` share the root writes for a served list from the
  plugin's `history` word, and the app taking it whenever it holds a use newer than the newest it
  took last time, so each flip carries the latest Lua history over and a reload while the app
  serves takes nothing. The shadow now compares the recent list, frecency left out on both sides,
  the Lua engine handing its dates before the float and the shadow's own source keeping no store.
- 2026-11-11 12:30. Step 1.4i, Download in the app, design note `docs/DESIGN-APP-DOWNLOAD.md`
  agreed and built. Milos chose Hyper and G, and the list staying up while the file comes down. The
  verb is declared once, in the Lua manifest the app reads its actions and keys from, behind an
  `isPlaceholder` gate the Lua list always answers no, since its preview downloads the file anyway.
  The app asks iCloud with `startDownloadingUbiquitousItem`, the pane says downloading and stays
  pending until the stat flag clears, then reads the file. The pane names Download's shortcut by
  verb and the stage spells it, so no source writes a key.

- 2026-11-11 15:14. Step 1.4i, the download shows how far it has come. Milos found the spinner
  alone looked like nothing was happening. macOS publishes a file's download progress, the one
  Finder's pie reads, through `Progress.addSubscriber(forFileURL:)`, measured here on a 6 MB
  placeholder at about four answers a second with no entitlement. `CloudFiles.watch` follows it,
  the preview carries `progress`, its words say the bytes, and the pane draws a meter under the
  heading, edge to edge, in place of the spinner. A floating AppKit bar in the pane's centre came
  first and was replaced the same hour at Milos's ask, by `kit.meter`, a component of the shared
  kit in our own colours, `decisions/olm-colour-roles.md` 15:14. `OLM_DEMO_DOWNLOAD=0.6` launches
  the app with Download standing still at that fraction, to look at the meter.
- 2026-11-11 15:30. Step 1.4i passed its hand trial in the app and in the Lua native list, the
  meter included, and is ticked. 1.5 parity is next.
- 2026-11-11 16:30. Step 1.5, the parity list `docs/PARITY-FILESEARCH.md` found five gaps and all
  five are built on `olm-app-parity`. The index never moved while the app served, since only the
  Lua list's open rebuilt it, and Milos chose that the list that serves owns it, as frecency's
  owner was chosen in 1.4d. `IndexBuild.swift` warms it on an open as `index.lua` does, and an
  answer while it runs is pending, a new `rowsLanded` the stage asks the way it asks
  `previewLanded`. The helper's temporary file is now its run's own, since a Lua build from the
  launcher's slash scope can run beside the app's until stage 3. The folder under a row is fitted
  by `PathFit`, a port of `elideDir`, the empty states are rows through a manifest's `statuses`, a
  question mark shows the grammar, found while porting the statuses, and `pruneLocal` reaches the
  app through the share. A status and a help line are inert rows, never chosen, previewed or acted
  on, the Lua row's enabled false.
- 2026-11-12 10:05. In 1.5's hand check Milos found the list slow to answer its first keys after
  the app had sat idle, keys doing nothing and then arriving together. Sampled live during the
  lag, both apps' main threads were idle and Olm's was sampled at half the rate Hammerspoon's
  was, so the app was being throttled, not busy. The index build that ran at the same time was
  measured and ruled out, the list's own asks taking 14 to 89 ms beside it. Olm.app is a
  background agent idle between opens, which App Nap throttles, and its Info.plist never said
  otherwise, while Hammerspoon's carries `NSAppSleepDisabled`. Olm's now carries it too, since an
  app that answers a key has to answer at once.
- 2026-11-12 10:40. The slow first open, traced the same morning, is answered rather than left for
  a later step, Milos finding it still sluggish after the App Nap change. While the list is hidden
  the stage now reads what a first open reads, a source's new `prepare`, file search's recent
  list, and the icons and the top row's preview of the rows a screen shows, at launch, a second
  after every close and every ten minutes, for the tools the bridge's new `serves` share names.
  Nothing is drawn and a warm never checks the folder permissions, so it can raise no prompt. It
  does not rebuild the index, which stays on an open, since a crawl every ten minutes while idle
  costs more than a stale index the next open replaces.
- 2026-11-12 15:20. The warm made the first open fast, and Milos still felt a stutter in its first
  seconds. A trace of both processes on one clock found Hammerspoon handing each Hyper J on within
  2 ms and the app's main thread mostly idle, sampled at 86 percent waiting, while its timers and
  frames ran 40 to 370 ms late. So the app was not doing too much, it was not given the machine.
  During those seconds the window server sat near 90 percent, the Mac had 75 MB free with 3.8 GB in
  swap, and the index rebuild an open starts was crawling beside it. The Lua list, opened the same
  way with the index aged, stuttered the same until its rebuild finished, Hammerspoon's own main
  thread held 30 to 210 ms at a time, so the app is no worse and this is not a flip blocker. The
  app's rebuild now runs at background priority, `qualityOfService = .background` on the helper,
  so the crawl takes CPU and disk only when nothing else wants them. Ruled out, the icon lookup,
  the row fit, the preview's layout and draw, each under 15 ms and off the main thread where heavy.
- 2026-11-12 15:45. The flip's design, with Milos. Going back is the olmapp piece turned off and a
  reload, as the plan says, rather than the serves line, which would be a config edit. He chose
  that going back carries the app's uses to the Lua list. Reading for it found that 1.4d's import,
  the app taking the Lua history whole whenever it holds a newer use, would lose uses after the
  flip, since the launcher's slash scope stays on the Lua side until stage 3 and records there, and
  one such use would replace every use the app had made. Rejected, keeping the replace and adding
  the same on the Lua side, for that loss. Chosen, both sides merge, each path keeping whichever
  side used it last, the app on an open and the Lua plugin on every load through the bridge's
  `appState` and its `takeHistory` word. The shadow line stays in `config/plugins.lua` at the flip,
  revising the plan's note that the shadow ends there, since it compares nothing while the app
  serves and resumes by itself after a back out. Found beside it, a config with no serves line left
  the last load's serves share in place, so the app went on warming a tool taken back. The bridge
  now writes an empty list then.
- 2026-11-12 16:30. The flip of step 1.5. `config/plugins.lua` commits `serves = { "fileSearch" }`,
  so Hyper and semicolon opens Olm.app's file search wherever the olmapp piece is on, today only
  Jelenas-MacBook-Pro. Going back was tried with Milos before the commit, as rule 2 asks. The piece
  turned off and a reload opened the Lua list, with the file he had just revealed in the app
  leading its recent list, and turned on again the app opened with the file he revealed in the Lua
  list leading. A piece turned off leaves the serves share as the app last read it, since the bridge
  writes no share where the piece is off, which is harmless, the app warming a list nothing opens.
- 2026-11-13 11:10. Step 2.1, the transport probe, open question 2. A scratch echo in the live
  Hammerspoon, nothing in the config changed, answered a compiled Swift client over a Unix socket
  under `~/.olm/run` and over `hs.httpserver` on localhost, decoding and encoding the JSON as the
  bridge will. Round trips, median, socket read to a newline against HTTP: 200 B 0.34 ms and
  1.65 ms, 10 KB 1.2 and 4.1, 100 KB 9.6 and 4.8, 1 MB 219 and 35, 4 MB 3130 and 84. The socket
  read to a newline grows far faster than its size, inside `hs.socket` off the main thread, which
  was held at most 82 ms, the JSON. Reading a length sent first instead, 200 B 0.67 ms, 100 KB 4.4,
  1 MB 22, 4 MB 85, in step with size. Found besides. An `hs.socket` server writes every message to
  every client connected and cannot tell them apart, tried with two clients. It cannot check its
  peer. The socket is created mode 0755 in a `run` folder of 0755. `connected()` answers a boolean.
  `hs.httpserver` 1.1.1 has no `setMaxBodySize`. Chosen by Milos, a Unix socket, the app listening
  and the Lua side connecting, so the app holds one private connection and checks its peer, and
  each message its length on a line and then the JSON. Rejected, the socket as 0.4 wrote it, the
  Lua side listening and a newline ending each message, for the broadcast, the missing peer check
  and the slow large read. Rejected, local HTTP, which carries only the app's requests, so the Lua
  side could send nothing unasked without polling or a second server, and which needs a token and
  Origin and Host checks. `docs/PROTOCOL-BRIDGE.md` is revised to it.
- 2026-11-13 11:45. Step 2.2, the bridge serving the launcher read only over the socket 2.1
  chose. Four files under `host/bridge`, the framing, the routing, the methods and the
  connection, the first three pure and replayed in the dry gate, so only `transport.lua` meets
  `hs.socket`. It serves `hello`, `metrics`, `catalog`, `icons`, `open` for the launcher, `rows` and
  a `close` the protocol had named and not written, and every other method, `choose` among them,
  answers -32601, so nothing can be run. The rows are the launcher's own supplier through a new
  `bridgeRows`, which also answers whether a scope claimed the query, `exclusive`, so the app's
  launcher and the Lua one cannot list different rows. A row's key is its memory key where it has
  one, recencyKey, and is minted per item table otherwise, so a launcher row keeps its key across
  answers. A superseded `rows` is answered stale on the next turn of the run loop, since
  Hammerspoon hands one message per read and the turn is how the bridge sees what else had come.
  The changes a row needs are found by a signature with its keys sorted, since hs.json need not
  keep an order and every row would read as changed. While no socket file is there the connection
  tries nothing and says nothing. Off by `socket = false` in `config/plugins.lua`. Live, a command
  line client in the app's place, `test/bridgecheck.sh`, had Hammerspoon connect within moments of
  its listening note, its peer this user, hello in 1.2 ms, the catalog of 219 rows in 37 ms, the
  launcher's rows in 16.5 ms and an unchanged answer in about 5 ms, and the console said connected
  and went and nothing else.
- 2026-11-13 13:46. Step 2.3, the launcher's shadow, its design note `docs/DESIGN-APP-BRIDGE.md`
  agreed with Milos. He chose the socket setting committed as true, since the olmapp piece already
  keeps the bridge to this Mac, over a per machine row, a second switch for the same thing, and the
  Lua launcher's settled answer told over the socket as a new notification, `shadow`, over file
  search's road of a file and a distributed notification, which would leave two roads to retire at
  3.2's flip. The app listens from launch in a new target, `OlmBridge`, on its own queue, and holds
  the launcher as a bridged source, its rows patched by each answer's changes and its bonus worked
  out from the memory the open sent and each `memory` notification moves, the Lua row's own bonus
  not read. `lib/queryassoc.lua` is ported into `OlmSearch` only so `olm-fixtures` runs
  `memory.json` whole and the eight `launcher.json` cases that do not step through the launcher's
  own supplier, through the same lookup the app reads the sent memory with. The shadow ranks a
  launcher level's `rows`, the road 3.2 takes, rather than `catalog`, which 2.2 served for it. Found
  while building. `limits.rowLimit` was 200 where the Lua stage cuts a list naming no limit at
  `chooser.rowLimit`, 50, so it is that setting now and the protocol's text naming the engine's
  `ROW_LIMIT` was wrong. The memory keeps a pick's spellings cut by bytes, so a query of letters
  outside ASCII can leave a spelling that is not UTF-8, which would have failed the JSON of the
  whole open answer, so `serve.lua` leaves such a spelling out. `metrics` waits for 3.2, since
  nothing asks for a width before the app has a list. The check program first hung, its blocking
  read on the main thread while the shadow it drove ran on the main actor, a fault of the check and
  not of the app. Result: `olm-bridge-check` 29 checks, `test/bridgeserve.lua` 34, the dry suite
  and the unit cases clean. Live with the lock, Hammerspoon connected moments after it loaded and
  fourteen queries through the launcher's supplier, an empty one, one letter cut at the row limit, a
  calculator answer, a capital and a claimed scope among them, all logged same, the console clean.
  Open: the gate, the log empty over a few days of Milos's own use.
- 2026-11-13 17:12. Step 2.3's gate moved, Milos's call. He did not want the plan held on the days
  of use the gate asks for, so 2.3 is ticked as built and live, the shadow keeps logging, its log is
  read at every step from here, and an empty log is a condition of 3.5, the flip of Hyper and Space,
  the first step a person relies on. The 13:46 entry above says the `shadow` notification retires
  at 3.2's flip, which was wrong, the flip is 3.5 and 3.2 is a trial key. Corrected in the design
  note and the protocol.
- 2026-11-13 17:12. Step 3.1, `choose` over the bridge, as the protocol's Running anything section
  wrote it, with no design note of its own since the protocol had settled the shape. It runs the row
  through a new `Launcher:bridgeChoose`, which does what onSelect does for the stage, the promote,
  the memory under the request's query and the run, so app switching and every command still run in
  Hammerspoon. No stage facade yet. A row whose intercept would make the list another list, a tool,
  an alias or a scope's word, is the only path that touches the stage, and it answers `unserved`
  without being asked to act until 3.3 serves hosted lists, so the facade joins there. The run waits
  behind `after hidden`, the app's `hidden` or a 1 s fallback, and `_runItem` gained `now` so the
  launcher's own 0.1 s wait is not added on top. A row its supplier no longer shows for the
  request's query answers `requery`, and a disabled row answers no effects. Found while building,
  an empty expected list in a transcript step accepts any answer, so the strict cases are pinned in
  `test/bridgeserve.lua` beside it.
- 2026-11-13 17:41. Step 3.1 live, Milos watching. `test/bridgecheck.sh calc --choose Calculator`
  with the lock on the branch answered `hide` and `after hidden` in 1.7 ms, the client sent
  `hidden`, and Calculator opened, the pick remembered under `calc` in the real memory, as Return in
  the Lua launcher would have done. Three things were found on the way. The first run's client read
  the `memory` notification, which the pick sends before the answer, as the answer and stopped, the
  run going through the 1 s fallback instead, which is the protocol working and the client wrong, so
  the client now says and passes a notification. Editing a file in the worktree while its config was
  live reloaded Hammerspoon mid run, and that load's shadow wiring started Olm.app, which took the
  socket's path back from the client, so a live check edits nothing in the live tree. And the
  transport ignored the app's listening note while it believed itself connected, while
  `hs.socket`'s `connected()` kept answering true for a peer that had died, so the bridge sat on a
  dead connection and never reached the new listener. A listening note now always reconnects, since
  it means a listener has just bound the path. Closing the level after the choose took 1.7 s, the
  run launching Calculator cold on Hammerspoon's thread as the Lua launcher does. The app sends
  nothing it waits on there, so it costs the app's list nothing.
- 2026-11-13 18:31. Step 3.2's design note agreed with Milos, `docs/DESIGN-APP-LAUNCHER.md`, the
  trial key Hyper and 0 and tool rows held in place, both as proposed. The key is the bridge host's
  action `bridge.launcher`, bound in this machine's keys file alone, since rule 9 puts a machine's own
  key there, and gated on a predicate of the piece, the app and the socket, so its launcher row shows
  nowhere else. A chord with Shift beside Hyper was ruled out, since this Mac sends Hyper as four
  modifiers through kanata and such a chord answers only on Caps Lock. Closing the app's list to open
  the Lua launcher on a tool row was turned down, the close and reopen one list becoming another
  forbids. Built the same hour. The shown launcher is a second bridged source beside the shadow's,
  as file search keeps its shadow apart, with a level for each show. Return's `after hidden` needed
  no effect of its own, since the stage already closes its source as it hides, so `hidden` goes out
  from that close, and the next open waits for it. The note first said `fromURL` would be served on
  the Lua side, and building showed nothing to hold back yet, since the launcher hands a list over
  only while the Lua stage shows it, corrected in the note and the protocol. The three timings are
  1.3f's, not a new log.
- 2026-11-13 23:38. Step 3.2's trial, Milos at the keys. Opening, typing, an app row, the
  calculator, the VPN row held in place and Escape all did what the steps said, and Hyper and 0 felt
  snappier than Hyper and Space. Return on Left Half moved Olm.app's own list to the left rather than
  the Herdr window. The stage told its source the list was closed, and so sent `hidden`, the moment
  it called the panel's hide, while the swift panel stays key through its fade, so the window action
  Hammerspoon ran on `hidden` found the fading list the focused window. The note and the build had
  read "hidden once `panel.hide()` returns" as enough, which the protocol never said, it says once
  the window is ordered out. The panel now reports the end of its fade, `onDown`, and the stage waits
  for it before closing the source, woken early by a new show and capped at 1 s. The shadow log stood
  at 23 lines and no difference after the trial.
- 2026-11-15 12:01. Step 3.2 verified. Milos tried the window actions again after the fade fix,
  Left Half and Right Half moved the Herdr window and an app row brought Safari to the front, and
  called it good. Ticked. The shadow log stood at 26 lines and no difference. The timing log was
  switched off again, `~/.olm/run/timings` removed. Hyper and 0 stays as the way into the app's
  launcher until 3.5.
- 2026-11-15 15:33. Step 3.3 built, Keep Awake shown inside the app's launcher on Hyper and 0,
  docs/DESIGN-APP-HOSTED.md in the spoon. One change from the note's first draft. The note had the
  root wrap the row intercept's `push` so a bridged choose would record it. Built that way, a
  bridged Return would have to run the row's whole intercept, and an alias row's seed or a scope's
  act run on the way would act on the hidden Lua stage. So the launcher asks
  `lib/rowintercept.lua`'s new `presentationFor` what the row would push and runs nothing, and only
  `redrawPresented` is recorded by the facade. The config's `hosts` beside `serves` names the hosted
  tools, `{ "caffeinate" }`, and taking a name out is the way back. Not yet tried live.
- 2026-11-15 20:58. Step 3.3's first tool verified. Milos ran the eight step trial of Keep Awake
  inside the app's launcher on Hyper and 0, opening it, a duration, Backspace back with the
  highlight, a timed session's redraw, `k 2h` fitting, Escape closing every level, and the Lua
  launcher's field after the shared input field's fix, and called it all good. Caffeinate ticked
  under 3.3, which stays open for the other tools. The shadow log stood at 50 lines and no
  difference.
- 2026-11-15 21:10. Volume is 3.3's second hosted tool, Milos's choice. Its note, a section of
  docs/DESIGN-APP-HOSTED.md, found nothing to grow, one typed row that fits with no stage word but
  its own open, so the config's `hosts` gains `volume` and nothing else changes. The note said the
  bridge fixture would gain a Volume case. It did not, since that case would replay the Caffeinate
  one over the same fake, and `test/bridgeserve.lua` drives the real plugin instead. Not yet tried
  live.
- 2026-11-15 21:14. Volume verified. Milos ran the eight step trial inside the app's launcher on Hyper and 0,
  the disabled rows answering nothing, a level, mute and unmute, Backspace back with the
  highlight, `vol 40` fitting and Escape, and called it all good. Ticked under 3.3, which stays
  open for the other tools. The shadow log stood at 62 lines and no difference.
- 2026-11-15 22:04. 3.3 is finished in five steps, Milos's go: open and close, the actions pane,
  the stage words, the preview pane, and file search answered by the app's own list. A survey of
  the ten tools left showed each needs one piece the bridge lacks, so a step adds one piece and
  hosts the tools that needed only it. The cycle keys stay with 3.6, a tool's own chord. The
  launcher's own actions pane on Hyper and 0, absent since `actions` was never served, joins
  3.3b, since it would block 3.5. 3.3a built: a hosted level is told its presentation's
  `onPresent` and `onClose` as the Lua stage tells them, under the facade, and a new session or a
  socket that went closes every level. Audio, Wi-Fi and Input Sources join `hosts`. Dock Auto
  Hide's row only toggles and needs nothing. Not yet tried live.
- 2026-11-15 23:13. 3.3a verified. Milos ran the seven step trial of Audio, Wi-Fi and Input Sources inside the
  app's launcher on Hyper and 0 and called it good. He asked why Audio and Wi-Fi keep their full
  height while a search leaves fewer rows. Neither declares `fit`, the only lever a list has, so
  both stay full height in the Lua list too, and nothing was changed. The shadow log stood at 69
  lines and no difference.
- 2026-11-15 23:23. A correction to the entry of 22:04, which said the launcher's own actions pane
  on Hyper and 0 was absent and would block 3.5. It is not absent. The launcher's only action
  would repeat Run, so `hints.dropIdleActionsPanes` gives the Lua launcher no Actions either, and
  there is nothing to bring over. 3.3b built: `actions`, `choices` and `run` served for a hosted
  level. The verbs are run on the owning tool's surface by its owner, not through the dispatch
  table, since that routes by the list showing and the list showing is the app's. A confirm's level
  is answered by `choices` too, Cancel and then the confirm row, so the app holds no confirm title,
  a small widening of the protocol written into its 3.3b section. The app's actions pane opens a
  level for a verb with choices or a confirm. Tmux Sessions and VPN join `hosts`. Not yet tried
  live.
- 2026-11-15 23:45. 3.3b verified, Milos's trial of Tmux Sessions and VPN with their actions pane levels inside
  the app's launcher. Two reports. Tmux's own list shows nothing with no session and nothing typed,
  the same as the Lua list, since its "No tmux sessions" row is answered only for the launcher's
  scope, left as it is. VPN's first open after a reload once stayed on "Reading the locations"
  until closed and opened again. Traced on both sides with a debug build never merged: the Lua side
  sends the redraw to the open level and its rows come back whole, and a traced cold open drew the
  locations 55 ms after the list. The app holds a pushed level before it first asks its rows, so a
  fetch landing after that answer reaches it and one landing before makes that answer whole, and
  no drop was found by reading. Believed a slow or timed out first fetch, which would hold the Lua
  list the same way, not proven. The debug build is reinstalled when it is seen again. The shadow
  log stood at 71 lines and no difference.
- 2026-11-15 23:54. 3.3c built. The stage words a hosted list's code calls are answered from the request's own
  row and query or recorded as its effects, through the bridge host's `hostedWord`, which the
  root's words ask first. The helper sits at the root file's own scope, since the root's function
  is at the 200 locals Lua allows and one more refused to compile. Measuring Emoji before the trial
  found every keystroke sending all 5648 rows, 0.9 MB, since a hosted row was keyed by its item's
  table and a glyph is a string. A hosted row is keyed now by the key it states, else by a plain
  item's value, and a keystroke sends 56 bytes, the first open still sending them all once. Emoji
  and Browser Tabs join `hosts`. Not yet tried live.
- 2026-11-16 11:05. Milos's 3.3c trial passed for Emoji and Browser Tabs open and select. In the
  Browser Tabs rework he found Hyper and O in the app's launcher opening Obsidian. The app's launcher
  was never a list Lua counted open, since only the serves share's tools were, so none of its keys
  reached it. Brought forward from 3.4 for the launcher: the bridge counts the socket's launcher
  open while the app says it is up, and a hosted list on top of it, `hostedTop` in the serve side,
  has its own context's keys live, posted to the launcher, whose stage runs them on the level on
  top. A hosted list is asked apart from served, `hosting`, since counting it served first sent
  the actions pane's own calls into the tool, its choices among them, to the app as keys. The rest
  of 3.4 stands, a tool's own verbs on its chords still reach only the shared ones the app's stage
  knows.
- 2026-11-16 11:54. 3.3c ticked, Milos's trial good, Emoji and Browser Tabs inside the app's launcher,
  and the round above with them, Hyper and O on a hosted list, the icons and the Browsers checkboxes.
  The shadow log stood at 77 lines and no difference. Found on the way and not fixed, an open
  problem: restarting Olm.app while Hammerspoon runs left the bridge connected, dropped a second
  later and never connected again, so the app's launcher showed no row at all, and a Hammerspoon
  reload alone did not bring it back while the app kept that session. Restarting the app and then
  reloading Hammerspoon did. It predates this round, and it matters before 3.5's flip, when the app
  answers Hyper and Space.
  Corrected 2026-11-16 12:06, the cause was not a restart, see the entry of that time.
- 2026-11-16 12:06. The bridge that never reconnected, corrected. Restarting the app was not the cause, a restart
  read again reconnected within the second. `test/bridgecheck.sh` was, run as one of the gates before
  the merge while Olm.app listened. It stands in for the app on the same socket path, so it removed the
  app's file, bound its own, took Hammerspoon's connection, and removed its file as it ended, which left
  the app listening on a path nobody could reach. That was the "went", "connected", "went" of 11:05:17,
  and why a Hammerspoon reload did not help and an app restart did. The live check's header said to
  relaunch the app afterwards, and it was run as if it were offline. Fixed in the app, Milos's go: the
  listener watches its run folder and binds again a quarter second after its file is gone, leaving the
  path to a program that bound its own meanwhile and taking it back once that one's file goes, so the
  live check can run beside the app. The launcher a person opens with no session shows a status row,
  Hammerspoon is not connected, and asks again at each query. The live check says it stands in for the
  app and is no offline gate. `olm-bridge-check` 115 checks, the five on the file going failing with
  the watch taken out.
- 2026-11-16 15:52. 3.3d built, Speed Test's preview pane in the app, Milos's go. The plugin is
  unchanged. The bridge is one more drawing backend of `lib/previewpane.lua`, sending what the pane
  drew as `paneDrawn`, a styled text as a Text, a picture as a cached file path, a colour as its
  values, and a router per plugin picks it while the app shows that plugin's list hosted and the
  backend the root chose before otherwise, which needed the pane grant made per plugin. The app tells
  the level `positioned` and `highlight`, draws the elements in the pane view the file search pane
  uses, and drops a drawing made for a highlight it has since left. A stage word asked outside any
  request answers the app's highlighted row, the open question 3.3c left, which Speed Test's ticks
  read. Found while building: a list pushed over the launcher kept the launcher's placement, so a
  hosted list with a pane had nowhere to draw it, and the window is now placed again on a push and a
  pop when the pane changes. Not sent, against the first draft: `scrolled`, since under a native
  scroll the Lua view's offset is always zero, and the empty form of `paneDrawn`, the Lua pane's
  empty state crossing as elements like any paint. Checked live with screenshots: the trend, a
  finished run with its curves and arrows, a run drawn live as it ticked, the trend after it ended
  and the actions pane over a run. Also found live, a rebuilt row keeping its key with a new item was
  never told to the pane again, which the Lua chooser's refresh does, fixed and pinned.
  `bridgeserve.lua` 125 checks, `olm-bridge-check` 128, units 2167.
- 2026-11-16 15:52. A screen drive went wrong. While checking 3.3d live, a Delete, a typed word and
  Return went into Milos's own Claude Code pane, since the app's launcher had closed between two of
  my keys while he was typing. The drive now checks before every key that the bridge says the
  launcher is up and stops otherwise.
- 2026-11-16 15:59. Status was out of date. It said Planned, while the plan's Progress section
  shows stages 0 to 2 done, file search served by the app since the flip of 2026-11-12, and stage 3
  under way with 3.1 and 3.2 ticked, and Caffeinate, Volume and 3.3a to 3.3c ticked under 3.3, and 3.3d waiting on Milos's trial. Status now
  says so, and Now gained what is true today, which list the app serves and on which key its
  launcher runs. Found by an audit against the repo on 2026-11-16.
- 2026-11-16 16:09. 3.3d ticked, Milos's trial good. The shadow log stood at 82 lines and no
  difference. Open: once, leaving Speed Test with Backspace while a run was going and coming back
  showed an empty pane. Not seen again in his trial, and not reproduced in two tries of mine, the
  second stopped by the guard before any key since the list had closed. The likeliest cause, not
  confirmed, is a Speed Test paint landing in a moment the app said its list was not up, which the
  pane router then draws through Hammerspoon's own backend.
- 2026-11-17 11:05. 3.3e built on Milos's go. File Search's launcher row and its typed word open
  the app's own file search, answered `native` over the bridge, since the app has served File
  Search since 1.5's flip and a Lua list of it inside the app would be the old one. A typed word
  that hands its list over, `/ ` or `st `, now crosses as the launcher's `handOver`, which the Lua
  launcher dropped because its own hand over runs only while it is on screen. The app stage keeps
  the word in the field as the level's prefix, as the Lua stage does. Rejected: running the Lua
  hand over and recording its push, since the push lands on the hidden Lua stage and not on the
  app's.
- 2026-11-17 11:55. 3.3e ticked, Milos's trial good, after one finding: File Search's empty field
  had no placeholder, on its own key as well, since the plugin's default is empty and the config set
  none. The config now says Search files and folders. That closes 3.3. 3.4 is next.
- 2026-11-17 12:40. 3.4 built on Milos's go. Its design note found most of it already done, by 1.4f,
  3.3c and 3.3, and one gap left: File Search pushed over the launcher since 3.3e kept the launcher
  told up, so File Search's Hyper keys were never bound and some fell through to their global
  meaning, Hyper and F opening its app and Hyper and U Tmux Sessions. The app stage now tells a
  served tool's list up while it is pushed on top. A hosted Lua level keeps the launcher up, since
  its keys already go through it.
- 2026-11-17 16:15. 3.4 ticked, Milos's trial good, after Piece B of the trial note: the preview pane
  in a pushed list lands before the window finishes widening and fades in over `paneContent`, which
  he found better, with a slight stutter left. The shadow log stood at 86 lines and no difference.
  The stutter left is the window server drawing the glass and its shadow at each new size, which the
  2026-11-06 12:55 entry of `olm-swift-chooser.md` measured and Milos judged good then. A proposal
  of mine the same hour, drawing the window at full width and revealing the pane's region, is the
  mask over glass that file rejected on 2026-11-06 10:55, so it was withdrawn before a note was
  written. 3.5 is next.
- 2026-11-17 17:42. 3.5 built on Milos's go, as its design note proposed. Hyper and Space opens
  Olm.app's launcher while the bridge's socket is up and the Lua launcher otherwise, asked at every
  press, and the fallback never starts the app, so quitting it is the back out. The launcher is
  not added to `serves`, since that share also warms a list and names what the launcher hands over
  natively, so the bridge answers `launcherOpen` and compose swaps that run in. The trial key Hyper
  and 0 was removed from this machine's keys file. Checked live, the app's launcher, its close on
  the same key, and the Lua launcher with the app quit. The app's launcher's keystroke timings were
  recorded for the first time, echo 23 to 45 ms and rows 66 to 112 ms, and its key to list and
  Return to app times are still not recorded.
- 2026-11-17 18:50. 3.5 held off on Milos's trial. Clipboard History did nothing when chosen in the app's
  launcher, since a row leading to a tool not in `hosts` answers `unserved`, held in place by design
  since 3.2. My design note for 3.5 missed that the flip makes every such row dead, Clipboard
  History, Menu Search, Display Profiles, Workspaces, Obsidian, Processes and Olm's own pages among
  them, a feature loss the plan's rules forbid. Milos chose to hold the flip: it stays built behind
  `launcherFlip` in `config/plugins.lua`, false, and Hyper and 0 is back. Rejected: closing the
  app's launcher to open the tool's Lua list, the close and reopen the rules forbid. The flip goes
  on again once no launcher row answers `unserved`. A Quit Olm App row was added on his ask.
- 2026-11-17 20:02. 3.6 built on Milos's go to complete the phase. The rows that still answered
  `unserved` were found by asking the live launcher what Return on each row would do in the app,
  with nothing on screen, rather than from the list in the 18:50 entry. That list was close but not
  exact. Menu Search has no launcher row, its `m ` rows already run. Text Case, Olm Keys, Olm
  Aliases and the Dock's `d ` switches were missing from it. Each of the ten tools was then pushed as
  a hosted level inside the running bridge and asked for its rows. All answered, so they joined
  `hosts` with nothing grown. Olm Aliases and the Dock's switches are rows that change the list in
  place without showing another, so the launcher now answers them `setQuery` and `rows`, effects the
  app already applied. Rejected: renaming the Olm Keys page away from `launcher` so `hosts` reads
  better, since the page carries the launcher's name for its icons and its keys, and a host named
  `launcher` costs nothing.

### 2026-11-18 08:45, the info icon white in Olm.app's bar on a light screen

Milos saw the info icon beside ⌘? white under Hyper and 0 while the words around it followed the
light half. The bridge draws that picture once at load in the foreground of that moment, the share
of 20:02 the evening before, and the bar recoloured a one colour picture only when its item was lit,
so the app kept the half it was drawn in. The bar now draws it in the text colour at rest too,
`Bar.swift`, which in Hammerspoon's own panel is the colour it was already drawn in.

### 2026-11-18 10:03, one look for every picture and word, step 3.7

Milos tried 3.6 good, and of the white info icon said no such isolated case should be allowed,
every icon and font must follow one global set. The survey found the hole is the ink's rule, a one
colour picture recoloured only on the highlight, which leaves every picture drawn ahead of time in
the half it was drawn in, the actions pane's icons in the app as well. It also found the symbol
weight written in three places and no check over the Swift files. Step 3.7's note in
`docs/DESIGN-APP-HOSTED.md` has the fix. Patching each icon as it is found was turned down, since
that is the isolated case he named.


### 2026-11-18 11:31, step 3.7 built

`Ink.icon` is never nil, the text colour at rest and the lit text on a solid highlight, and the
list, the floating panes and the bar all redraw a one colour picture in it, so the bar's own case
from `378d4d12` is the shared rule again. The symbol weight is `stroke.symbol` in
`lib/ui/style.lua`, handed to the sf source through the root and to the swift list and Olm.app as
the style's `symbolWeight`. A key cap's symbol takes the key cap font's weight, read from the font's
traits. The weight joined the sf source's file names, `w0.3` where `semibold` was, so every symbol
is drawn once more on the first load after the change, one background run. `test/drygate-swiftlook.lua`
refuses a font built by hand, a colour literal and a weight in the Swift files outside the readers.
Its first run found eight lines. InputField's defaults now come from `Style`, and the masks in
`Motion.swift` and `Surface.swift` and the emoji canvas in `Stage.swift` carry `look-exempt`.
`test/swiftpane.swift` pins a picture drawn white coming out in the text colour at rest in the
list, the floating pane and the bar, and a picture not marked one colour keeping its own.

### 2026-11-18 14:41, a light and dark switch while the list is up

Milos found that switching macOS between light and dark while Olm.app's list was up left the
text and icons on the half it opened on while the glass and the panes followed. Both hosts read
the half only at an open, `Look.style()` in the app and `Engine:_selectTheme` in Hammerspoon,
which the picker contract stated as a choice. The shared native panel now watches
`NSApp.effectiveAppearance` and asks `appearance` while it is up. The app's stage applies the new
half's style, pane tokens and row symbols and draws the preview pane again, and Hammerspoon's
engine answers through `Engine:followAppearance`, reselecting the theme, restyling and telling the
highlight again. One watch in the panel both hosts share, rather than one per host.
`test/swiftview.lua` pins the restyle in place with the highlight kept. The canvas provider, which
serves only as the fallback, has no such watch yet.

### 2026-11-18 15:10, step 3.5's flip on again

`launcherFlip` is true again in `config/plugins.lua`, so Hyper and Space opens Olm.app's
launcher while its socket is up and the Lua launcher otherwise, and Hyper and 0 is gone. It was
held off on 2026-11-17 because rows leading to tools the app did not show did nothing. 3.6 showed
every such tool and Milos tried it good on 2026-11-18, and 3.7 gave the app one look, tried good
the same day. The shadow log stood at 101 lines and no difference. Setting it false is the way back.

### 2026-11-18 15:32, step 3.5 ticked, stage 3 done

Milos tried Hyper and Space on Olm.app's launcher and called it good, so 3.5 is ticked and stage 3
is done. He found the Quit Olm App row's eject mark wrong, and it now wears `xmark.circle`, the
mark Processes quits an app with.

### 2026-11-18 17:04, the resting point checked, and stage 3 not done after all

Checking the five conditions of the resting point found the first one false. Every tool's own key
still opened Hammerspoon's list, since 3.6 built the launcher's rows only while its line in the
plan named a tool's own chord. The entry at 14:41 above that called stage 3 done was wrong on
that, and step 3.8 is added for the missing half, its design note in
`docs/DESIGN-APP-HOSTED.md`. The route chosen is the one door every plugin already shows its list
through, `stagePresent`, asking the bridge first, rather than swapping each tool's open key the
way `serves` and `launcherOpen` do, so a tool added to `hosts` gets its key in the app with no
further edit. A cycle list stays Hammerspoon's until the app has a bare mode. The second
condition is open too, the app's launcher rows measured at about 82 ms median against about 40 in
the Lua launcher on 2026-11-17, not yet explained.

### 2026-11-18 17:27, step 3.8 built

A tool's own key opens its list in Olm.app. The root's `stagePresent` asks the bridge host's
`presentInApp` first, which takes the list while `keysFlip` is on, the config hosts the tool and
the app's socket is up, and posts `olm://tool?name=<name>`. The app asks `open` for that tool,
which the bridge now serves as the hosted level a launcher row pushes, the only level, and opens
it. The app's own host for it, rather than a field on `olm://launcher`, because the stage reads a
list's manifest as it opens, so the level has to be asked first. The stage's Backspace on an empty
field asks a list with nothing under it for its `back` too, as the Lua stage does. `keysFlip`
ships true, and false is the way back. `test/bridge.lua` 150, `test/bridgeserve.lua` 140,
`olm-bridge-check` 150. `stagePresent` itself has no offline test, and the trial checks it.

### 2026-11-18 17:34, 3.8's trial, Clipboard History's pane drawn in a window of Hammerspoon's

Clipboard History opened by its own key showed its preview pane in a window of Hammerspoon's beside
the app's, which reserved the pane's room and drew nothing there. The bridge host decides whether a
hosted tool's pane, keys and verbs go to the app by asking which list of the app's it sits in,
`_hostOf`, and that knew only the launcher and a served tool. A list opened alone sat in neither, so
the pane went to the Lua backend and its keys stayed in Lua. 3.8 had added a second road into the
app and left the bridge's one rule for which hosted list is up as it was. A hosted list opened alone
is now its own host, so the same rule answers it as it answers one inside the launcher, and
`test/bridge.lua` pins it.

### 2026-11-18 17:48, 3.8's trial, a list opened by its own key took no Hyper key

Hyper and J, K and O did nothing in Clipboard History opened by its own key. A list key reaches the
app through the root's surface adapter and `servedOpen`, which asked only whether the app shows a
tool's own list, a served one or the launcher. A hosted list was left to the Lua stage, which shows
nothing. Inside the launcher that never showed, since the launcher's own keys answered first. Both
now ask `listopen.inApp`, served or hosted, and the bridge's verb sends a hosted list's key to the
list it sits in, the launcher or itself. `test/rootmechanism.lua` pins it.

### 2026-11-18 17:59, 3.8's trial, Manage History did not change its page in the app

Clipboard History's Manage History changes its page through three stage words, the placeholder,
the field's text and a redraw. The protocol has said since 3.3c that every stage word crosses to
the app inside a request and outside one alike, and only the redraw was built. `setPlaceholder`
was neither recorded nor applied, and outside a request `setQuery` and `hide` stayed on the Lua
stage. Now all three cross to the hosted level on top either way, the app applies `setPlaceholder`
and the effects notification carries every effect, and a placeholder set while a tool's own key is
still opening its list goes with that list's `open`. Inside the launcher it was the same gap, unseen
because nobody had opened Manage History there. `test/bridge.lua` 164, `test/bridgeserve.lua` 142,
`olm-bridge-check` 152.

### 2026-11-18 18:20, 3.8's trial, Hyper and M did nothing, and a hosted action could go round

Hyper and M, Manage History, did nothing in Clipboard History opened by its key. Two faults. The
app ran a list verb only when the list named it among its actions, and Manage History is a page and
no action, so the app dropped it. And since ea3edb92 the adapter that runs a hosted list's action in
Lua, asked by the app's `run`, saw the list in the app and sent the action back to it as a verb, a
road that could go round. The app now hands a hosted list every verb it does not run itself,
`runsEveryVerb`, and the root's hosted `run` closes the adapter's road to the app while it runs, so
the tool's own code answers on the app's row.

### 2026-11-18 19:17, step 3.8 ticked

Milos tried every step of 3.8 and called it good, every tool's own key opening its list in the app,
Hammerspoon's list after quitting the app, and a list opened over a password field in Safari taking
typing in the app. So a list opened over a secure field needs no exception. Left before the resting
point, Input Sources' cycle, which the app cannot show bare yet, and the timings of its second condition.

### 2026-11-18 19:27, a row's own picture reaches the app

Milos reported image rows in Clipboard History drawn with no icon in Olm.app. The protocol has had a
row `picture` since it was written, but the bridge's rows never sent one and the app never read it,
so every row whose only icon was an `hs.image`, a clipboard thumbnail, a file type's icon and a
colour chip alike, crossed with none. The rows now send it through the same `pictureOf` the preview
pane uses, and the app draws it as `Icon.picture`, keeping its own colours. It crosses only where
the row names no icon the app resolves itself, since every launcher app row also carries its icon
as a picture and encoding those would write hundreds of files for nothing.

### 2026-11-19 20:50, step 3.9, Input Sources' cycle in the app

Built on Milos's go. The cycle key asks the bridge first as every tool key has since 3.8, and the
app shows the list bare through the panel's existing bare posture, laid out as the Lua engine's
`_shapedLayout`, with the idle completion, the hand move that stops it and the keys its own. A
further press takes the list verb road as `cycleStep` rather than a new socket notification, since
that road already reaches the stage's own highlight, and a press heard while the list is still
opening is owed and taken when the rows land. A key typed over it is posted again by Hammerspoon
after the app says `hidden`, since Olm.app holds no Accessibility grant to post one, and a hosted
level learned to say `hidden`, which only the launcher's did. The idle is the Lua stage's
`CYCLE_IDLE`, now published and sent with the level, so the two cycles share one number.

### 2026-11-19 20:55, step 3.9 ticked

Milos tried all six steps of 3.9 and called it good, one tap, fast taps, an arrow then Return,
Escape, a letter typed straight after the taps landing in the new layout, and Hammerspoon's bare
list once the app was quit. Every list a person opens is now drawn by Olm.app while it runs. Left
before the resting point, the timings its second condition asks for.

### 2026-11-19 21:50, Olm Settings as a window of the app

Milos asked, while the timings record, for one Olm Settings entry replacing the four launcher rows,
opened by ⌘, from any Olm window as a real window, a sidebar with search and native controls, its
values saved on this Mac over the config files. The 2026-10-27 split of the Olm Settings plugin
does not stand against it, since that was a list opening as a second window and this is a window
opened as one. Olm Keys stays its own row, the 2026-10-21 decision. Hammerspoon declares and applies
every setting and the app draws the window, the line this session drew. `docs/DESIGN-APP-SETTINGS.md`.

### 2026-11-20 00:37, Olm Settings S.1, the store and the declarations

Milos said go with no trim, so the whole table stands and a reload setting applies when the window
closes. Built `lib/settings.lua` and one store, `~/.olm/state/settings.json`, which takes over the
five keys Hammerspoon's own settings held, moved once and removed there. A saved value is laid over
the policy, the typography, the icons and the stage as each loads, so no reader changed, and the
share `settings.json` is written at load. Window Management was first declared in the library, and
the dry gate refused it, since core may not name the window manager, and the rename proof showed the
overlay making an empty `windowSizing` group in its data. Both were right. The overlay no longer
makes a group a file leaves out, and the window manager declares its own settings through its
manifest in S.4. The icon sources' names and the kit's font names were refused the same way, so the
sources carry a title and the kit answers its shipped typography. On this Mac none of the five keys
was set, so the first load moves nothing.

### 2026-11-20 01:17, Olm Settings S.2, the window read only

Milos tried S.1 and said go. The window is SwiftUI in an NSWindow, in a module of its own,
`OlmSettings`, since a sidebar, a search and a grouped form of system controls is what SwiftUI draws
as System Settings does, and the chooser's look is not wanted here. `@State` does not build with the
command line tools, which ship no SwiftUI macro plugins, so the window owns an `ObservableObject`.
The launcher row is the bridge host's own action, not a plugin's, since the bridge is the host that
opens the app, and it is shown wherever the app is built, starting it when it is not running.

### 2026-11-20 09:14, Olm Settings S.2 trial, three faults and the corrected belief about the app's look

Milos found the window in the look from before Liquid Glass, opened behind the app in front, and
missing from Command Tab. The belief that Olm.app drew with the running system's look was wrong.
Its binary recorded SDK 14.0, the deployment target, because the build named no SDK, and macOS draws
an app linked against an SDK older than 26 in the old look, every window of it, the list panels
included. The build now passes `SDKROOT` and records SDK 27, beside Hammerspoon's 26. The window is
built on glass, with each glass falling back to the regular material before macOS 26. Olm Settings
is always handed to `open` in the foreground rather than told by notification, since a notified app
can only ask to come forward and the app in front declines. While the window is open the app is a
regular app with a Dock icon, Command Tab and a menu bar, and an accessory again once it closes.

### 2026-11-20 10:02, Olm Settings layout after the glass trial

Milos asked for a larger window, a wider sidebar, the search nearer the top with the app's name and
version beside it in the style of System Settings' account row, and no band across the top of the
pane. The window is 1000 by 700 with a 270 point sidebar, the toolbar compact with its background
and separator hidden, and an Olm row with the bundle's version under the search. The frame autosave
name changed, since the saved frame would otherwise keep the old size.

### 2026-11-20 10:34, Olm Settings S.3, changing a setting, and live narrowed to three

The design note listed most settings as live. Reading the readers showed that only the placement,
the theme and the highlight have a word that applies them without a reload. The row limit, the
type, the corners, the paddings, the motion, the hold delay and the fn cycle's wait are all copied
as Olm loads, into list configs, the look's tokens, the leaders and the app's serve. Making each
live would mean a rebuild path per reader, so they declare reload instead, and the window reloads
once when it closes if any of them changed. A change goes over the bridge as `setting`, checked and
saved by `lib/settings.lua`'s `change`, and is answered with the whole share so the window draws
what Hammerspoon holds. Olm.app gained its icon, drawn by a script and committed as `app/Olm.icns`,
since the build has no Xcode to compile an asset catalogue, and the window opens centred under the
pointer.

**2026-11-20 11:57, the settings sidebar width set on AppKit's split view.** The belief at 10:34,
that `navigationSplitViewColumnWidth(min: 300, ideal: 320)` gives a 320 point sidebar, was wrong.
Milos's screenshot showed about 140 points, the same as before the 270 and 320 changes, so the
modifier is not honoured in a window made by hand around an `NSHostingController`, and no saved
split position was to blame, since the app's defaults hold only window frames. The window now
finds the `NSSplitView` after it is shown, gives its first item 300 to 400 points when a split view
controller owns it, and moves the divider to 320 when the sidebar is narrower, logging the width.

**2026-11-20 12:26, the settings sidebar a fixed 480 points on AppKit's own split, and one gap
round the page.** The 11:57 fix, forcing a width onto the split view NavigationSplitView builds,
was wrong too. Milos found it flickered as the window resized, since SwiftUI kept laying the column
out again, and that dragging the divider left collapsed the sidebar. He asked for a 480 point
sidebar that does not resize. The window's content is now an `NSSplitViewController` of two
hosting controllers, the sidebar a sidebar item, so it is glass on macOS 26, with 480 as both its
minimum and maximum, no collapse, and a divider that takes no drag. The search moved into the
sidebar as the system's search field, since `.searchable` lives with NavigationSplitView. The page
in the pane was 28 points from the left but about 52 from the top and capped at 820 wide, and Milos
asked for one gap on all four sides, so it is 28 everywhere, measured from the window's top edge.

**2026-11-20 12:51, the settings sidebar 280 points, and no toolbar.** Milos asked for 280 rather
than 480, so the sidebar stays fixed and undraggable at 280 and the window opens at 1100 by 740
again. With the pointer at the top of the pane the empty toolbar drew a band with a line under it
over the page, so the window has no toolbar now, its title bar see-through and without a separator,
and the page still meets the window's top edge.

**2026-11-20 13:30, the settings sidebar drawn by Olm as a floating glass panel.** AppKit's sidebar
split from 12:26 drew the sidebar flat grey, with no glass, and Milos asked for the glass back. The
window is now one SwiftUI view with no split view of any kind: the wash fills the whole window and
the sidebar is a 280 point panel over it, `glassEffect` on a rounded rectangle inset 8 points from
the window's edges, with the window's buttons sitting on it as System Settings draws on macOS 26.
The search is a glass capsule of its own. Since the width is the panel's frame, it cannot be
dragged, collapse or flicker, which closes the two split view attempts.

**2026-11-20 13:42, the settings sidebar back to the system's own, since macOS 27 left the floating
glass panel.** The 13:30 entry was built on a wrong belief, that the floating Liquid Glass sidebar
of macOS 26 is how a sidebar looks on this machine. This machine runs macOS 27, which abandoned that
panel, and the flat sidebar AppKit's sidebar split drew at 12:51 was the system's own look rather
than a fault. Milos asked for it back, so the window is again an `NSSplitViewController` with a
fixed 280 point sidebar item, no drag, no collapse and no toolbar, as at 12:51. Rejected for good:
a sidebar Olm draws itself as a glass panel, since it copies a look the running system dropped
instead of taking whatever the system draws.

**2026-11-20 13:58, S.4 of Olm Settings, ⌘, and one way in.** ⌘, opens Olm Settings from every list,
as a list key of Olm's own all layer beside the info pane's, so both the Lua lists and Olm.app's
take it with no code per list, and it is reserved, refused in the keymap's lists section and in a
manifest's surface. The four launcher rows Olm Chooser, Olm Placement, Olm Theme and Olm Plugins are
removed and their lists kept, opened only by a key a person gives their open action, since a
machine without Olm.app has no window and still needs a way to change these. A manifest may now
declare `settings`, read by `lib/settings.lua`'s `fromManifest`, and the window manager declares its
steps and sizes there, laid over its own data before configure, which is how a plugin's setting
reaches the window without the core naming the plugin. Considered and not taken: declaring the
window manager's settings in `lib/settings.lua`, refused because the dry gate fails any file outside
plugins that names a plugin.

**2026-11-20 14:29, the four launcher rows actually removed, and the settings window opens built.** The 13:58
entry said the rows Olm Chooser, Olm Placement, Olm Theme and Olm Plugins were removed, and they
were not. The script that edited the four manifests built the change and then wrote back the file
it started from, so only a comment moved, and the gates passed because nothing they check names
those rows. Milos found them still in the launcher. They are removed now, and the launcher goldens
lose exactly those four rows. Milos also found the window slow to open and flickering. Each
NSHostingController sized the window once SwiftUI had measured its views, after the window was up,
so both now have no sizing options, and the app builds the window hidden two seconds after it
starts, so the first open shows a window already laid out. The search is a Liquid Glass capsule 36
points tall above the sections, and the window has an empty unified toolbar over a see-through
title bar, as Finder has, so the buttons sit lower and further in, with the search and the app's
row starting where the close button does, read off the window.

**2026-11-20 14:38, the settings window on one spacing scale with no layout shift.** Milos found the sidebar's
highlights out of line with the search and badly spaced, the pane blue though he never asked for it,
and the line about applying on close pushing the card down when it appeared. The window now takes
every gap from five tokens, edge, group, pad, related and row, written in the design's Layout section
with the rules for no layout shift. The sidebar draws its own rows, since a sidebar List places its
highlight and symbols where the system decides and they did not line up with anything else, the
accent wash is gone, and the note sits in a fixed slot at the header's right. Rejected: keeping
List for the sections, since its insets cannot be set to match the search and the window's buttons.

**2026-11-20 14:51, Command and comma in Olm.app's lists opens the window through LaunchServices.** Milos found
that Command and comma in the launcher closed it and showed no window. In a list Olm.app draws, the
verb hid the list and showed the window from inside the app, but the panel never makes the app
active, and since macOS 14 an app may only ask to come forward, so the window opened behind the app
in front. It is the S.2 fault again, and it has the S.2 answer: the app hands olm://settings to
LaunchServices with activates set, the same route Hammerspoon's Olm Settings row takes with open.

**2026-11-20 15:33, the resting point called reached.** Milos asked why wait for days of timings when the Lua Olm
works in full and the app is the thing being built, and called it reached. The timings since
2026-11-19 19:55 UTC hold 62 opens of the app's launcher and 233 keystrokes. A key reaches the field
in 26 ms median and 62 at the 95th, whatever the rows do, so typing never waits on Hammerspoon. Rows
come in 73 ms median and 133 at the 95th, a round trip to Hammerspoon, which computes the launcher's
rows until stage 4 moves the catalog. The belief that the app's rows took about 82 ms against about
40 ms in the Lua launcher compared unlike lists, since every Lua sample is of another list, input
sources and the calculator, and none is of the launcher. Left as follow ups and not conditions: file
search's rows at 171 ms median from one open, and a main thread stall of 57 ms median once an open,
the app's own. Recording is switched off by removing ~/.olm/run/timings.

**2026-11-20 15:50, external plugins, a process each, run by the app.** After the resting point Milos settled the
end state, Hammerspoon out of the picture entirely, the core built into the app in Swift, and every
other plugin, display profiles, tmux sessions, VPN and the like, an external plugin anyone can write
and install without a build of Olm, ours in Swift as well, and Claude able to develop one in any
folder. He asked that plugins never clog the app and how they are run. The design note is
`docs/DESIGN-APP-PLUGINS.md` in the spoon. A runner actor inside the app starts one process per
plugin and speaks the bridge protocol to it over its pipes, every request to a budget, a plugin
that breaks one killed and one that keeps failing switched off, started only when needed and at a
lower priority than the app. Swift source is compiled on install with the command line tools.
Rejected there: a plugin in the app's own process in any form, one host process for every plugin,
and a socket per plugin. It answers the plan's open question 3 for our own plugins, Swift, with
JavaScriptCore kept for later. It waits on Milos's go.

**2026-11-20 16:10, external plugins sandboxed, asked once, Swift only for now.** Milos wanted plugins sandboxed
rather than run directly, asked whether that still lets a plugin run caffeinate, mullvad and the
IVPN command, and asked that it not be too limiting and that switching a plugin on ask for its
permissions at once. Tinycast, which he named, runs its extensions in JavaScriptCore inside the app
with no sandbox, trusting them once extensions are switched on, which is rejected here. Each plugin
now runs under macOS's sandbox engine with rules written from its manifest, in four groups a person
reads, programs, files, network and services, the programs a plugin runs sandboxed with it so the
services they use are asked for too. Files are granted as whole places a person recognises. One
sheet at install or switching on asks once, an update shows only what is new, our own plugins are
allowed by their install, and a block in use is offered as one line with Allow, the same denial
line that tells an author what to declare. Apple's App Sandbox was rejected, since it stops a plugin
running tools like tmux or mullvad at all. The sandbox's rule language is deprecated and the
disclaim flag private, so step 1 proves both here before anything leans on them. Swift is the one
language at first, other languages a later step.

**2026-11-20 16:15, the route to Olm alone written into the plan.** Milos asked for the plan written down. Stages 4
to 6 of `docs/PLAN-STANDALONE.md`, plugins native, keys and the system plugins, all optional, are
replaced by five stages and a checklist: 4 the plugin runner, the design note's steps with keep awake
as the first external plugin, 5 keys as before with the key daemon optional since kanata can keep
remapping, 6 the core in the app one plugin per step with the launcher's catalog first, 7 our
external plugins one per step with display profiles first, and 8 Olm alone, the first run,
Hammerspoon switched off, signing, and where Olm lives asked again. Open question 3 is answered,
Swift at first in a sandboxed process. The order may change a step at a time.

**2026-11-20 17:25, step 4.1 built, the sandbox and the disclaim proved on macOS 27.0.1.** Milos said
go. A probe ran a child under `sandbox-exec` with written rules, and caffeinate and `mullvad status`
ran while an undeclared program, `~/.zshrc`, `~/Documents` and the internet were refused. The
disclaim flag works: without it the child read the Accessibility grant of the program that started
it, with it none. `app/Sources/OlmPlugins` holds the runner, a plugin process each, and
`ExternalSource`, which is the bridge's own hosted level over a new `LevelPeer`, so a plugin and
Hammerspoon read the protocol one way. `test/olmplugins.sh` checks 40 things against a plugin
built to misbehave, and the main thread stayed within 5 ms at p99 through all of it.

Three beliefs were corrected while building it. The `ping` the design planned for a stuck plugin
was dropped for a cancel and a grace, since a plugin answering pings on one thread while another
spins would never be caught. A processor cap was added, a core kept 90 percent busy for 10 s, since
a plugin spinning in the background breaks no request's limit, and the first version of that cap
never fired, because readings were dropped at exactly the window's age and none was ever old
enough to judge by. And Foundation's `resolvingSymlinksInPath` strips `/private`, so rules written
from it named `/var/run/mullvad-vpn` while the sandbox matches `/private/var/run/mullvad-vpn`, and
mullvad was refused its daemon until every path went through `realpath`.

**2026-11-20 17:41, keys and the launcher's catalog before the rest of stage 4, and 5.1 built.** Milos
said go to the order proposed once 4.1 was done: stage 5, keys, then 6.1, the launcher's catalog,
then 4.2 to 4.5 with keep awake, since Hammerspoon cannot be switched off while it binds the keys
and serves the core lists, and installing and the permission sheet move nothing towards that.
`docs/DESIGN-APP-KEYS.md` is the design. The keymap stays compiled in Lua until stage 8 and is
handed to the app as `keymap.json`, and the app ports only the engine that turns a press into an
action. It hears through a listen only tap at the HID level, which needs Input Monitoring, Olm.app's
first grant. 0.3f, the chord engine's timing, moves into 5.3, since a shadow times nothing.
Rejected: porting `lib/keymap.lua` now, Hammerspoon forwarding every key event, which would shadow
the resolver and never the hearing, IOHIDManager, which reads before hidutil's remap, and claiming a
modifier chord with an active tap, since Carbon's hotkey needs no grant and is believed to fire
under secure input. 5.1 is built, waiting on Milos's trial, whose empty log with keys pressed also
answers whether the tap hears what Hammerspoon swallows.

**2026-11-20 19:06, step 6.1, the launcher's catalog built in the app, in shadow.** The app finds the
applications itself and reads every other row from a share the launcher host writes after a load and
after each pick, and asks Hammerspoon per keystroke only for the typed rows, waiting 50 ms at most and
merging later ones when they land. Choosing, recency and the memory stay Hammerspoon's in 6.1, since
cycling an app's windows needs Accessibility and moving the stores would mean keeping two in step.
Found while wiring it: the launcher's shadow had logged nothing since the flip of Hyper and Space on
2026-11-18, because it compared against what the Lua launcher settled on and the Lua launcher is no
longer the one opened. The comparison now runs against the launcher in use, through a tee in the app.
`docs/DESIGN-APP-LAUNCHER.md` step 6.1 has the design and its rejections.

**2026-11-20 19:16, the app's catalog matched Hammerspoon's on this machine.** Compared directly, the two
resting orders differed in eleven applications, because the app named a bundle by the name Finder
shows and Hammerspoon by its `CFBundleName`, Google Chrome against Chrome. With the bundle's own
name both list the same 218 rows in the same order with the same titles and subtitles.

**2026-11-20 19:43, development never waits on a measurement.** Milos does not want Olm's development to stop
because a measurement wants time, a shadow's log, a day of use or a trial's numbers. Every
measurement is set running on the side and read in the sessions that follow, and the next step starts
at once. Rule 3 of `docs/PLAN-STANDALONE.md`, which held a flip until a shadow's log had stayed
empty over real use, is revised to a shadow running beside the flip, and rule 10 states the rule.
The belief corrected is that a flip had to be earned by time, which is how the resting point waited
on days of timings and 6.1's flip on a day of launcher use.

**2026-11-20 19:53, step 6.1 flipped.** The launcher Milos opens builds its catalog in the app since today, behind
`launcherCatalog` in `config/plugins.lua`, without waiting for a day of the shadow's log, by the rule
written an hour earlier. Off, it asks Hammerspoon for the whole list as before. The shadow now
compares the launcher in use with Hammerspoon's whole list. Going back is the switch and a reload,
which was not tried live, since trying it means opening the launcher on the screen, and the check
pins that the switch is read.

**2026-11-20 21:00, step 6.2, the app toggler, built and flipped.** Focus or cycle, show and hide and placement
run in Olm.app, behind `appToggler` in `config/plugins.lua`, `docs/DESIGN-APP-APPS.md`. Hammerspoon
still binds the keys and the launcher still chooses in Lua, so both reach the app through one seam in
`lib/appfocus.lua`, which hands a press over as `appRun` while the app has said with `appsReady` that
it holds Accessibility, and runs it in Lua otherwise. So the flip costs nothing before the grant is
given. Lua's own decision travels beside each press for the shadow, and the decision is now one
function in Lua that acting and the plan share. A placement written as a Lua function stays in Lua,
since it cannot cross, and `config/toggles.lua` writes none. The app's Accessibility calls run on a
queue of their own bounded to a second each, where Hammerspoon's run on its main thread with macOS's
six second default, so a hung app stalls its own press and nothing else. Running the launcher's app
rows straight from the app on Return was put off, since recency and the memory are still Lua's and
Return goes there regardless, until they move.

**2026-11-20 21:00, the toggler's placement wait never stopped.** `plugins/apptoggler/init.lua` calls
`hs.timer.waitUntil` with a fourth argument, twenty attempts, which that function does not take, so a
placement waited every quarter second for as long as the app was not ready, and a window could be
placed long after the press, the next time a person brought that app forward some other way. The
belief corrected is that the wait gave up after five seconds. The app's port stops at twenty attempts
as the code meant and logs a wait that ran out. Lua's wait is left as it is, since it goes with the
shadow.

**2026-11-20 21:49, a Permissions page in Olm Settings.** Milos asked for every permission's status and a way
to turn each on or off. The app cannot switch its own permission, so each row's button opens the
list in System Settings, asking macOS first where it was never asked. Found while he gave
Accessibility for 6.2: on macOS 27 that list is named Device Control and Data Access, which the
setup's grant guidance in `DEPENDENCIES.map` now says. And a reset of Olm's entry with `tccutil`
while he was turning it on cleared his switch, so a grant is never reset while a person is in that
list.

**2026-11-20 21:56, step 5.2, the cheat sheets drawn by the app, built and flipped.** A held leader's sheet is
drawn by Olm.app behind `sheetsInApp`, while Hammerspoon still decides when it shows and lays it
out. The seam is the panel's drawing backend, which a panel may now carry for itself, so only the
cheat sheet's panel goes to the app and every other panel stays where it was. Porting the sheet's
grid to Swift now was turned down, since its tokens and its sections are Lua's until stage 8 and its
elements already cross for the preview pane, so the app draws the very sheet with nothing to keep in
step. `docs/DESIGN-APP-KEYS.md` 5.2 has it.

**2026-11-20 22:11, step 5.3, META's keys claimed by the app, built and flipped.** The app claims META's modifier
combinations through Carbon behind `appKeys`, resolves each press itself and runs the row in
Hammerspoon with `runKey`. Hammerspoon lets go first, `releaseKeys`, since two processes cannot hold
one combination, and takes them back when the socket goes. META's held key and its sheet stay
Hammerspoon's. Resolving in Lua with the app only catching the key was turned down, since the engine
is the app's from 5.1 and would have nothing left to move. 0.3f, the driven repeat's timing, was
recorded from `lib/chordkey.lua` and the app's repeat answers it. Whether a Carbon hotkey fires under
secure input is still believed, not measured, and is asked of Milos with this step's trial.
`docs/DESIGN-APP-KEYS.md` 5.3 has it.

**2026-11-20 22:26, META and H hid the system's own interface and froze for a second and a half.** Found in
Milos's trial of 5.3, though the action predates it. It walked every window of every application and
hid each one's application, which took 1649 ms with a dozen apps open, on Hammerspoon's main thread,
and hid the menu bar agent and Notification Center's interface, since they own windows too. It now
hides the applications a person switches to, the ones in the Dock, other than the focused one's, as
macOS's Hide Others does, read from the running applications in 33 ms. META worked inside a
browser's password field in the same trial, so a Carbon hotkey does fire under secure input on macOS
27, DESIGN-APP-KEYS.md open question 2 answered.

**2026-11-23 09:12, no cheat sheet showed once 5.2 drew them in the app, and the 5.2 check never saw it.**
Milos noticed neither META's nor Hyper's sheet appeared. The bridge turned a whole JSON number into a
Swift Int, and the sheet host read its frame with `as? Double`, which refuses an Int, so every sheet,
whose frame is whole points, was dropped before drawing and nothing said so. The 5.2 verification
counted the elements that crossed on the Lua side and never asked whether a window came up, which
is the gap. The same read lost an app placement's whole-number padding and every window number app
focus was handed. The bridge now hands each number over as an NSNumber, which reads as Double always
and as Int when whole, and olm-bridge-check holds both readings.

**2026-11-23 09:20, a cheat sheet moved only after the first list had opened.** Milos saw the first
few sheets after the fix above appear and vanish at once, and the later ones move. The app took the
motion tokens from the look only when a list opened, Stage reading Look.read, so until the first one
every WindowMotion played with a duration of zero. The sheets already came and went through the same
PanePanel and WindowMotion as the launcher's own panes, so nothing about the motion was duplicated,
only its tokens arrived late. Look.applyMotion now applies them for every surface as the app starts
and as each session opens, and a list still applies them as it opens.

**2026-11-23 09:23, the commit above did not build, and was pushed.** Look is internal to OlmCore and
main.swift is another target, so the Olm product failed to compile. The checks run before it build
the check products, never the Olm product, and test/olmapp.sh, which would have, declined since
Olm.app was running. Fixed with a public applySharedMotion beside Look. Before committing a change to
app/Sources/Olm, build that product itself, swift build --product Olm.

**2026-11-23 09:33, Hyper's modifier combinations go to the app, its list keys still resolved in Hammerspoon.**
Hyper differs from META in holding about a hundred and twenty list keys, each gated on whether its
list is open, and four captures that wait for release, and the release refused both. The app now
claims the list keys' combinations too, handed back with the release, and sends a press on one to
Hammerspoon's list pass first, which runs it only while a list is open and otherwise answers no, the
app then running the global row. Porting the list layer into the app's share was turned down, since
its gates are Lua predicates only Hammerspoon answers. A release wait waits in Hammerspoon through
runKey, on the leader's isActive, which reads the live modifiers whoever claims them.

**2026-11-23 09:40, Milos tried Hyper in the app and the cheat sheets, and called both working.** The app
keys, the list keys over the launcher and the clipboard with their repeat, an app key over a list,
a capture waiting for release, the password field and the sheet's motion. 5.3's META and Hyper are
done, the plain combos left.

**2026-11-23 09:44, the plain combinations go to the app, the last of 5.3's keys.** Three rows, the
clipboard's append and paste next on Control and Option and Input Sources' cycle on the Globe key.
The plain leader was refused by the release on purpose, an empty base set reading as no modifiers,
so it is now released only when the bridge names it plain, and the app claims each of its rows on
the row's own modifiers.

**2026-11-23 10:03, macOS's own input source picker showed beside Olm's cycle once the app held the
Globe key.** Milos's report. Hammerspoon's hs.hotkey registers every key with
kEventHotKeyExclusive, measured by binding one from the running config and seeing a second
exclusive registration of the same combination refused with -9878, and freed again once it was
deleted. The app registered with no option, so macOS answered the key too. The app now claims
exclusively. The belief of 2026-11-20 that Carbon lets a second process claim a combination
another holds was true only of a claim that is not exclusive, corrected here. Milos asked that
showing macOS's picker too be a choice in Olm Settings, so it is the switch macOS Picker on the Globe
Key, off as shipped, which leaves the Globe key's claim not exclusive.

**2026-11-23 10:15, 6.3a, the window manager's geometry stated once.** Every placement moved into
plugins/windowmanager/plan.lua, one pure function the plugin's methods call, and pinned by 72 cases
recorded from it, which the Swift port in OlmApps answers the same. Porting method by method was
turned down, since the geometry carries a dozen decisions two copies would let drift. The one trap
found was Lua's floored modulo, which wraps the previous screen to the last where Swift's truncating
one would not. The unit case for the hold step loads the plugin in a sandbox and was given loadfile
and the screen and window ids the plugin now reads, its checks unchanged.

**2026-11-23 11:01, an app key cycled once and then stood still.** Milos's report, Hyper and C on
Chrome swapping its windows once and then answering nothing new. The cycle stepped from the system's
focused window, which at a press answered none of Chrome's, so every press after the first started
again at the first window. It steps from the app's own focused window now, or its main window when
the focused one is a popup or a sheet, in Lua and in the app alike, and both tests walk three
windows round and wrap. Written by another session and left uncommitted, taken over here at
Milos's word after review.

**2026-11-23 11:07, app keys gain a global mode in Olm Settings.** Milos asked for two modes, show and
hide as Herdr's popup has it, and cycling round an app's windows, the second the default, with one
global setting and an app overriding it. The override was already a style's hides. App Keys, under
Behaviour, is the global one, Cycle through windows as shipped, and an app whose style and entry
leave hides unsaid takes it, so hides false keeps an app cycling under a show and hide default. A
plugin's own setting could be a number or a switch only, and a choice reads truer than a switch
named for one of two modes, so lib/settings.lua's fromManifest reads a choice too, its choices
checked and carried to the window.

**2026-11-23 11:19, an Applications page in Olm Settings.** Milos asked for every application listed
with Olm's settings for it, a mode of its own over the global one, Herdr shown overridden, and a way
to add one kept outside the Applications folders, with no helper apps pulled in. It is one setting of
the app toggler's, a table by bundle id, and the page draws it with the toggler's catalog, handed to
the share through a member the manifest names, so the plugin never learns the window exists. The
scan reads each Applications folder at its top only, which keeps a suite's helpers out, and leaves
out an app with no Dock icon. An application's own mode wins over its style's, and an added one gets
an action of its own.

**2026-11-23 11:51, app shortcuts and the whole config travel in Olm's store.** Milos asked for each
app's shortcut on the Applications page. Keys have lived in one file since the keymap plan, and app
keys in this machine's file since the machine profiles, so where a key set in the window is saved was
asked. He chose this machine's file first, then said the aim is one Olm config exported and imported,
with Hammerspoon behind the bridge until its behaviour moves, and chose Olm's store for the keys too.
So keys is a core setting, an action to its chord, laid over the keymap before it is read, the machine
file untouched until behaviour migrates. Editing the machine file from the window was turned down
once the aim was said, since an export would leave the keys behind. Export and Import carry the whole
store, Import through the window's own checked change. The page's stutter was an icon read per row as
it scrolled and a glass card under every list, both removed.

**2026-11-23 12:14, the Applications page's rows drawn rather than AppKit controls, and Command Tab.**
Milos found the page still far from smooth after the icons were drawn ahead and the glass card went,
so the belief of 11:51 that those two were the stutter is corrected: they were part of it. Every row
also carried a pop-up button and a push button, a few hundred AppKit controls in one scrolled
SwiftUI stack. The mode and the key are drawn by SwiftUI now, a press opening the same menu a pop-up
button would. That this is what remained is reasoned, not measured, since the screen was not driven;
his scroll is the check. The name column stretches and the mode and the key stand at the right, the
key flush with the edge, as he asked. Olm Settings sat last in Command Tab once another app came in
front: the app was activated in the same turn it became an ordinary app, and macOS never counted it
as the app in front. It is activated a turn later now, also reasoned, checked by `lsappinfo
visibleProcessList` after his trial. Escape closes the window, after a search's text is cleared.

**2026-11-23 12:17, the Applications page's override inline.** Milos asked that an override
show on its row rather than in a card of its own, and that a set key stand out as well. The
Overridden card is gone, the 12:14 entry's layout otherwise kept. A set mode and a set key share one
look, the accent text on a light tint with an outline, and a default mode and no key are muted.

**2026-11-23 12:27, the Applications page is the scan, with Hammerspoon's catalog laid over it.**
Milos saw Zed and Yomu listed, Not installed. They came from config/apps.lua, a catalog every machine
shares. He said there are no Olm applications: the page is what the scan finds and what is added,
with what Hammerspoon has shown over the temporary bridge, kept apart so it can be plucked out once
the app switcher is in Olm.app. So one list, the catalog shown only for apps this Mac has, in one
enum, `HammerspoonCatalog`. The two cards of the 12:17 entry, Olm's Applications and Other
Applications, are gone.

**2026-11-23 12:44, a mode and a shortcut for every application waits for the app switcher.**
Milos: the focus is moving Hammerspoon's functions into Olm.app, and once app switching is there every
application gets an override and a shortcut. The recorder then offers Hyper, META and SUPER, several
modifiers, and the function key leaders F13 to F20, with each caveat explained on the page. Until then
the Applications page keys only what Hammerspoon's catalog knows. Making an action for any scanned
application now, through Hammerspoon, was the alternative and is not taken, since it would build in
Lua what is about to move. The presses already run in the app, 22 of 22 agreeing since its start;
what moves next for app switching is the catalog, the actions and the keys.

**2026-11-23 13:04, 6.3b's shadow at the press.** Milos said META is good after 6.3a and to
proceed. The app already claims META's keys, so the shadow reads the window in the app before it
hands the row to Hammerspoon, rather than behind a forwarder the way 6.2's did, since after the row
runs the window has moved. Hammerspoon's window actions answer what they read and planned through
runKey, and the app compares both reads and both plans. Sharing the window settings for the flip was
left as a question, since the obvious answer adds five settings to Olm Settings and that is his.
Reading the window in Hammerspoon and only comparing plans was turned down, since the reads are what
the flip risks, the plan being held to 72 fixtures already.

**2026-11-23 13:08, a reclaim's second pass raced a quick relaunch.** Reading the console
after 6.3b's load found 57 RegisterEventHotKey -9878 errors at each of two quick relaunches of
Olm.app earlier that day, none at the load itself. When the socket goes, Hammerspoon reclaims the
keys at once and again a second later, and an app back within that second had already claimed them
exclusively, so the second pass failed on each. Keys kept working, the app holding them. releaseKeys
now stops the pending pass.

**2026-11-23 13:43, the window settings are Olm's.** Milos agreed that Olm's settings are the
window manager's one source, ported from Hammerspoon's config. Five values joined the eight in the
manifest, seven rows since two are sizes of two numbers, each shipping the value config/settings.lua
had, and that file's gap and windowSizing were deleted. The default width and height shipped 1800 and
1200 against the file's 2400 and 1350, so the file's became the shipped ones and nothing on screen
moved. A plugin setting's shipped value now fills a key the config leaves out, since only a saved
value reached the data before and a removed file key would have fallen to the code's own numbers.
Olm.app reads the settings from the share and its shadow plans with them. Rejected: keeping the
values in config/settings.lua and the app reading Hammerspoon's per press, which leaves the app
needing Hammerspoon and the export missing them.

**2026-11-23 13:52, window layouts stepping round robin.** Milos asked for halves both ways,
thirds, fourths and quarters, each stepping to the next tile on a second press, with no keys. One
rule, a grid and its tiles, answers all six, two thirds added as the common one beside them, so a new
layout is one line in each language. A window's tile is found by a few points of place and a
terminal's cell of size, 4 and 24, since a terminal snaps its size to whole cells and would otherwise
always start over. Rejected: remembering the last tile per window, since a window moved by hand
would then step from where it no longer is.

**2026-11-23 14:33, a setting row's value stood nearer the right edge than its title the left.**
Milos saw it on Window Management. The control column was 300 points and a number's content, its
reset, slider and value with pads, 316, so the value overflowed the column centred, 8 points past the
card's padding. The column is now built from its parts, Space.control, the reset given its width, so
every page's rows share one inset either side. Repeats before the held step became Small steps
before speeding up with a line under it, since its title said nothing to him, and a plugin's setting
may now carry that line, detail.

**2026-11-23 15:06, the Window Management page, named sizes and their keys.** Milos asked where
his layouts, his named sizes, Recording among them, and their keys are, and agreed to a page of its
own. Every window action is listed from the plugin's catalog with a recorder, META implied, through
the same keys setting the Applications page writes, so keys did not wait for META to move. Small and
Recording became the first two named sizes, keeping their action names and so Z, the four numbers
they had removed. A size is points or a percent of the screen, one of nine anchors and one of four
displays. Rejected: a key recorder taking META itself, since Olm.app claims every META combination
and the press would run the action; and a size id typed by the person, since it names an action and
is made from the name instead.

**2026-11-23 15:20, 6.3b flipped.** Milos said the Window Management page works and to flip.
The shadow log held no difference and no unanswered press since it started, though its counts only
cover the app's last launch, since each relaunch resets them; the log file survives them. META's
window keys now run in the app behind windowsInApp, on, and Hammerspoon is told keyRan so the sheet
goes down. The frame is always written size, position, size, rather than Lua's plain write first and
the workaround only on a miss, since an Accessibility write is cheap and one path is simpler to hold;
a visible step on a display move is the risk, and his trial answers it. Rejected: running a launcher
row in the app too, since the launcher chooses in Lua until recency moves, as 6.2 left app rows.

**2026-11-23 15:22, 6.3 done.** Milos tried the flipped window keys, every action, held
steps, the layouts, a named size, Hide Others and the sheet, and said all good. The log counted 31
frames placed and none refused, so the always size, position, size write showed no step worth a
word. What stays in Hammerspoon from 6.3 is a window row chosen in the launcher and an exact size
typed there, until the launcher's choosing moves.
- **2026-11-23 15:30, Olm.app lives in `/Applications`.** Asked by Milos. This corrects the
  2026-11-07 12:21 entry, which kept it in `~/.olm/app` as a part of Olm rather than an app a person
  opens. It has Olm Settings now and is becoming what replaces Hammerspoon, so it sits where apps
  do. `src/setup-olmapp.sh` builds it there and the bridge opens it there. A copy an older run left
  in `~/.olm/app` shares the bundle id, so the step unregisters it from LaunchServices, keeping
  `olm://` on the new copy, and leaves it on disk with a closing note, since nothing here removes
  what a machine has. The signature's requirement names only the bundle id, so the move is expected
  to keep the permissions already given.
- **2026-11-23 15:34, the old copy removed on this machine.** With Milos's go-ahead to move
  the app, `~/.olm/app/Olm.app` and its folder were deleted here by hand, once, after
  `/Applications/Olm.app` was built, started and connected to the bridge. Units ran 2180 of 2180
  and the console showed no error.
- **2026-11-23 17:30, an application's own place, the Customize sheet.** Asked by Milos. Each
  Applications row has a Customize button in place of its mode menu, opening a sheet with the mode
  and the place: the display (where it was, active, under the pointer), the position (kept or
  centred) and the size (kept, or points or percent with a least, a most and the padding). It is
  saved as `place` in the app's entry of `apptoggler.apps`, so it travels in Olm's config, and the
  toggler hands it to the app as the press's placement. Built-in, external and primary were offered
  first and turned down by Milos as choices for an app's window. Where it was is the default because
  a window moved by hand should show again where it was put. The padding wins over the least, so the
  window never reaches the display's edge, Claude's call, not asked. Ghostty, Herdr and Rex keep
  their popup style from `config/toggles.lua` as the sheet's starting point until the catalog and
  the styles move into the app with the rest of 6.2, since removing the file now would take the
  popup away from the other machines that read it. A press Lua runs, the app down or without its
  grant, places only a centred window at a size in points, and the rest is the app's alone.
- **2026-11-23 20:23, Olm Settings listed last by the app switcher, a belief corrected.** Reported
  by Milos: Olm opened, Command comma, then any other app, and Olm stood last in the switcher. The
  earlier fix, activating a run loop turn after turning the app ordinary, held that the order came
  from activating too early. It did not cover this. Since macOS 14 `NSApp.activate` is only a
  request, and one made while a nonactivating panel of Olm's own or the bridge started the window
  is turned down, so the window took key and looked in front while macOS never counted Olm as
  used. The window now also opens Olm through Launch Services, `NSWorkspace.openApplication` on its
  own bundle with `activates`, when the app is still not active, which is how the Dock asks.
  Reasoned rather than measured, a read only log of the front app runs while Milos tries it.
- **2026-11-23 20:27, the switcher's order, the cause found, the entry above corrected.**
  Launch Services did not help, Milos found Olm last again. The front app log showed why: while
  Olm was in front, `lsappinfo visibleProcessList`, the order macOS keeps of apps used, did not
  hold it at all. Olm.app's Info.plist carried `LSUIElement`, and macOS keeps an app declared a UI
  element out of that order for its whole life, whatever policy it takes at run time, so the
  switcher could only append it. The flag is gone. The app still has no Dock icon at rest, since
  `main.swift` sets the accessory policy before it runs, and lsappinfo reads it as a UI element
  from that policy. The Launch Services fallback stays, harmless, for an activation turned down.

- 2026-11-24 00:10, bug found. Olm.app crashed when Herdr's padding was changed from 4 to 20 and the
  Customize sheet closed (Olm-2026-11-24-000715 and -000742, a nil unwrap in
  `CustomizeSheet.bind`). Done saved the sheet as it was drawn and set `customizing` to nil while
  the number field was still editing. The field then committed into a binding whose value was gone,
  and the number typed was never in what was saved. Done now ends the edit first and saves what the
  sheet holds on the next turn, and a binding read after the sheet has closed answers the value it
  was drawn with. Reported by Milos.

- 2026-11-24 00:16, decision. Every setting applies while the Settings window stays open,
  with no reload and no restart, once its owner is in the app, Milos's call after a Customize save
  reloaded Hammerspoon on the window's close. Rule 11 of `docs/PLAN-STANDALONE.md` lists the
  reloads left and the step that ends each.

- 2026-11-24 02:13, step 6.2b, the app catalog in the app, built and flipped. Asked by Milos after rule 11.
  Each app's key, mode and place live in `apptoggler.apps` in Olm's store, seeded once from what
  Hammerspoon binds and styles, 18 keys and the popup style of Ghostty, Herdr and Rex on this Mac,
  Herdr's padding of 20 kept. The app claims every app key from that table and runs it, and a change
  on the Applications page is taken again at once, the setting declared live through `liveWhen`.
  The app sends `appsChanged` after every take, so the Hyper sheet and the launcher's app rows
  follow with no reload. Behind `appCatalog` in `config/plugins.lua`, false the way back.
  `config/apps.lua`, `config/toggles.lua` and this machine's keys file stay as Hammerspoon's
  fallback and what other machines read, rule 6. Considered and not taken: Hammerspoon rebuilding
  its keymap on a change, which is Lua work the bridge retires, rule 7, and the app drawing the
  Hyper sheet's app section itself, the grid's port being stage 8's. Not yet: Olm Keys still lists
  Hammerspoon's app keys, and the recorder offers Hyper only.
- 2026-11-24 02:13, bug found. `plugins/apptoggler/init.lua` called `luaPlacement` above the line that
  defined it, so a press Lua ran itself for an app with a place of its own raised, seen in the
  console at 00:14. Both helpers now sit above their first use.
- 2026-11-24 08:28, bug found, reported by Milos. On the Applications page Caps Lock and Y recorded
  nothing while Command and Y or Option and Y recorded as Hyper and Y. Two causes. The recorder is a
  local key monitor, and the app claims Hyper and Y through Carbon as File Search's list key, so the
  press never reached the window. And the recorder ignored the modifiers held and wrote Hyper for any.
  Now the key owner suspends every Carbon claim while a recorder listens and claims them again after,
  `KeyRecording.hold`, and the recorder reads the modifiers, four as Hyper, shift ctrl alt as META,
  any other set but Shift alone as a plain combination. Considered and rejected: a session event tap
  for the recorder, since suspending the claims is the smaller change and needs no new grant path.

**2026-11-24 09:43, three Settings window changes, asked by Milos.** An Applications row showed an
undo and a minus side by side. It keeps only the undo, the key's reset, and removing an added
application moved to the row's right click menu beside Back to the Default. macOS Picker on the
Globe Key, the switch of 2026-11-23 10:03, is gone. Milos's call is that Input Sources disables
macOS's picker by owning the Globe key, so with the plugin on the claim is exclusive and with it off
nothing binds the key and macOS answers it; `systemKeys` stays in the share, always empty. The
sidebar's search no longer narrows the sections. It searches everything the window holds, every
setting and each choice of a menu, every application, window layout and size, and every permission,
in a dropdown under the field, and choosing a result opens its section, scrolls to its row and
lights it for a moment. Considered and rejected: keeping the narrowing beside the dropdown, since two
answers to one query disagree about where a result is.

2026-11-24 11:36, a plugin's own settings page, asked by Milos. A plugin declares simple settings in
its manifest, a number, a switch, a checkbox, a text or a choice, and one naming no section is drawn
on the plugin's own page inside Plugins, opened by a gear after its switch, Back at the top left.
Olm draws every control, so a plugin still builds no surface. The olm-plugin skill said settings
earned a row and never a page of its own, which this replaces, since the page is Olm's and not the
plugin's. A text's draft is kept on the model rather than in the view, since the command line tools
the app builds with ship no SwiftUI macros. DisplayProfiles' settle delay is the first page.

### 2026-11-24 15:29, Olm Settings built from one set of parts, asked by Milos

Applications' Customize button and its sheet are replaced by the gear plugins use, opening the app's
page inside the window with Back at its top left, saved as it is left. Every row's right group is
undo, gear, control in that order, Applications having had its undo last. The parts live in
`app/Sources/OlmSettings/Components.swift` and the rules under Parts in
`docs/DESIGN-APP-SETTINGS.md`. A sheet for a row's details is turned down, since a plugin's page
and an application's would then open two ways. He preferred pages.

### 2026-11-24 17:47, plugins hold no macOS permission, Olm lends them by ability, planned with Milos

Planned, nothing built. Every plugin runs disclaimed and sandboxed and holds no permission of
macOS's. What one needs, it asks Olm for as an ability from Olm's own list, and Olm does it with its
own permission when the plugin declared it, the person allows it and Olm holds it. The Permissions
page becomes an accordion per permission listing the plugins using it, each with a switch, and a
plugin's page lists its abilities with the same switch. Turned down: plugins inheriting Olm's
permissions, since every plugin would hold all of them and macOS's questions would name Olm, and each
plugin holding its own, since a person would add each to each list by hand and a plugin built from
source loses them when signed afresh. `docs/DESIGN-APP-PLUGINS.md` has the plan and five questions.

### 2026-11-24 18:15, the five questions of plugin permissions answered by Milos

A plugin switched on is allowed every ability it declares, with nothing asked, and any one is
turned off afterwards. An ability not on Olm's list is refused, so no plugin ever holds a permission
of macOS's as itself, which turned down the alternative of letting it, flagged on its page.
Automation is switched per app under each plugin, since macOS grants it per app. Several permission
rows may be open at once. Each plugin's switch under a permission turns it off for that plugin alone
while Olm and the other plugins keep it, possible because the plugin only asks Olm, and the
permission row keeps no switch for all plugins, since macOS's own switch already does that.
`docs/DESIGN-APP-PLUGINS.md` has it. Nothing built.

### 2026-11-24 18:53, abilities step 1 built, asked by Milos

A plugin's manifest lists `abilities`, checked against Olm's list in `lib/abilities.lua`, and each is
a switch on the plugin's page and under its permission, on until turned off. Receive Links and
Browser Profiles are refused for real, since Olm performs both, the root before handing a link and
Olm.app before reading profiles. The rest wait for the runner. Default Browser joined Olm's
permissions, since Receive Links rides on it. The permission id for the clipboard gate is
`pasteboard`, since the dry gate refuses the plugin's name in core code. Not built: when each was
last used, and search opening a permission's row.

### 2026-11-24 19:08, Olm.app signed with a certificate made on this Mac, asked by Milos

The 2026-11-09 entry kept the certificate as a fallback that was not needed, since a requirement
naming the bundle id kept the grants across rebuilds, and it still does. The reason now is that such
a requirement is matched by any program signed as local.olm.Olm, which needs no key, and Olm.app
holds Full Disk Access for its plugins. So `src/lib/olm-signing.sh` makes a self signed code signing
certificate once into a keychain of Olm's own, `~/.olm/state/signing`, with a random password in a
file beside it, and `app/build.sh` signs with it. The login keychain was turned down, since giving
codesign its key without a dialog needs the login password, so setup would need a person, and a
program running as this account can use either keychain's key through codesign alike. A trust
setting was turned down as unneeded, codesign signs with the certificate untrusted and the privacy
system compares its hash. Found while testing: codesign over a locked keychain opens a password
dialog and waits, so the build unlocks first and stops when it cannot. Full Disk Access held across
the switch and a rebuild, seen live. A grant given before today stores the old requirement, the
bundle id alone, until it is removed and given again.

### 2026-11-24 20:00, Browser Switcher runs in Olm.app as the first external plugin, asked by Milos

Milos chose Browser Switcher as the first plugin of ours and, asked, chose the kit, the loading and
the plugin now with the install page and the `olm` command next, and Olm.app owning an app run
plugin's settings over Hammerspoon reading its manifest, so each settings file has one writer,
`~/.olm/state/plugins.json` for the app's plugins. The plugin holds no sandbox permission: Olm reads
the profiles and opens the link for it, by the same `open` request any plugin has. Shadow before the
flip, the plan's rule, was skipped, since a link goes to one handler and the two cannot answer the
same click. The Lua plugin is switched off in config/plugins.lua and kept until Milos's trial. The
app has no toast, so a plugin's line goes to Hammerspoon's over the bridge for now.

### 2026-11-25 09:52, a plugin no longer names what Olm starts, asked by Milos

Asked whether `open` is allowed or prevented, Milos took the narrowing proposed. A plugin sends an
http or https link and an id Olm gave it for a browser or profile, and Olm looks up the program and
arguments itself. Requests are answered only when the manifest's `needs` names them, and a link only
within 5 s of a row chosen or an action run, one for each, since a plugin with no network could carry
data out in links. Files and other apps' schemes are refused until a plugin needs them, since a
permission is easier added than taken back. Found in the same reading and not fixed yet: a folder put
in `~/.olm/plugins` is built and loaded at the next launch with every ability allowed and nothing asked.
The full check failed once on its main thread timing, p99 14 ms in a one second scenario, and that
scenario passed four runs of four alone, under 4.1 ms.

### 2026-11-25 10:23, nothing runs before Allow, step 1 of the install plan, asked by Milos

Milos confirmed the narrowed `open` live, a profile opened in a running Chrome among it. The gate of
`docs/DESIGN-APP-PLUGINS.md` As built. Found while building it and closed in it: a folder could bring
its own program in bin and Olm ran it, a link named data widened what the plugin may write, and a
plugin granted the home folder could write its own allowance and read the signing key under `~/.olm`.
Recording the allowance in plugins.json was turned down, since a plugin's setting key or an import
could have written it. Asking again whenever the sources change was turned down, the 2026-11-20 rule
is that the same list is never asked twice. The gate keeps a folder nobody allowed from running. It
does not stop a program already running as this account, which can write the records itself.

### 2026-11-25 11:37, the install page, step 2 of the install plan, asked by Milos

Milos confirmed step 1 live and agreed that the page lists the abilities with no switches, and that
Remove, a later step, keeps the data folder unless a box is ticked. The page of
`docs/DESIGN-APP-PLUGINS.md` As built. Corrected: step 1 left abilities out of what is allowed, so an
update could have added one unasked, and they are recorded now. Found and closed, missed by step 1's
symlink fix: a plugin could replace its own data folder, or a place it was granted, with a link between
two starts and be given what the link leads to, since Olm resolves links as it starts one. A pipe among
the sources would have held Olm's launch. A list left open could have started a plugin again on the
manifest it had before. Unpacking with unzip's own path rules alone was turned down, an archive may
hold a link and then a file through it, so ditto runs in a sandbox of its own. Opening the window by
itself when a folder appears was turned down, a row with Review is there when the person looks.

### 2026-11-25 11:54, Uninstall and a place to drop, asked by Milos after the install page's trial

Milos confirmed the page, the update, the failed build and the folder followed, and asked for a clear
place to drop and a way to uninstall, a gear on every plugin. Uninstall was brought forward from step
3. It moves to the Trash rather than deleting, so no confirmation is asked. Browser Switcher has none,
since setup puts it back, and a Lua plugin has none, being part of the spoon.

### 2026-11-25 12:43, Uninstall asks, and one look for every list in Olm Settings, asked by Milos

Corrected: the entry before this asked no confirmation, since the Trash can give the plugin back. Milos
wants the dialog, with the data box in it. The gear is muted everywhere, no accent for a page holding a
set value. A row keeps no room for a line that may come. Every list is one glass card, the Applications
list among them, which had a plain fill since 2026-11-23 because glass was thought to redraw its blur
under every row as it scrolled. The rows have since lost their AppKit controls and draw their icons
once, and whether it scrolls smoothly on glass is for his trial. Size editing is still a sheet.

### 2026-11-25 13:00, numbers are typed and no page has a slider, asked by Milos

Asked of Motion and Behaviour, done for every number, since a slider on one page and a field on another
is the one off the parts rule ends. Seconds are typed in milliseconds. What is stored has not changed.
Clamping a number out of range was turned down, the header says the range instead.

### 2026-11-25 16:16, step 2 and the one look of Olm Settings confirmed by Milos

The install page, Uninstall, the lists in one look and the typed numbers all work live. Step 3 asked for.

### 2026-11-25 16:24, the log, the last use and why a plugin is off, step 3, asked by Milos

As built in `docs/DESIGN-APP-PLUGINS.md`. Found while building it. The log stood in the plugin's folder
and was opened through a link, so a folder put there by hand with a link named log had Olm write the
plugin's words wherever it led, a shell's startup file among them, once the plugin was allowed. It is
Olm's folder now and no link is followed. A plugin that closed its output and then went was read from
a descriptor already closed, and a program it left running could hold Olm's reader, both closed. A
plugin Olm had switched off ran again after a restart of Olm, and is kept off now. Using the person's
own switch for that was turned down, since turning it back on could not be told from their choice.
Clearing the log from its page was turned down, it is bounded and nobody asked.

### 2026-11-25 17:02, an olm:// link to a plugin that is not there says so, reported by Milos

`olm://misbehave` did nothing, Misbehave not being installed, and only the system log said it.

### 2026-11-25 17:09, one right edge and plugins by name in Olm Settings, asked by Milos

A unit ends where every control does. The column of a fixed width was what left it further from the edge
than the words are from theirs. Moving the unit inside the field was turned down, it changes the field
unasked. Plugins Olm.app runs stood after the Lua ones, and all are by name now.

### 2026-11-25 18:17, a button outside a card ends at the card's edge, asked by Milos

Add Size stood at the inset of the controls inside the cards. Only bare words outside a card are held in
now, a shape reaches the edge, rule 20 of DESIGN-APP-SETTINGS.md.

### 2026-11-25 18:33, Allow stays in the plugin, asked by Milos

Allow went back to Plugins with the row lit. Milos did not like being put out of the screen. The page now
becomes the plugin's own, as any allowed plugin's. Three crashes of the allowed Misbehave switched it off.

### 2026-11-26 21:52, a plugin's page says what it was allowed, asked by Milos

Misbehave asks only for its sandbox, so once allowed its page showed nothing of what was agreed. A card of
the install page's lines now stands on every plugin's page, read only. Its abilities stay on the
Permissions card, since a second list of them without switches would say the same thing twice.

### 2026-11-27 09:25, the olm command, step 4 of the install plan, asked by Milos

`olm plugin list, log, test, new, dev, install, remove`, the As built of docs/DESIGN-APP-PLUGINS.md.
Install and remove ask the window rather than act, so Allow and Uninstall stay a click. A request
carried in the olm:// link itself, a path or an id, was turned down, since any web page can open an
olm:// link and would then raise an install page or the Uninstall dialog, so the link names a file
only a program on this Mac can write. Linking a folder into ~/.olm/plugins for `dev` was turned down,
the gate refuses a folder that is a link, so `dev` copies on every change instead. The command sits in
the app's Resources, since a file named olm in MacOS is the app's own Olm on a file system ignoring case.

### 2026-11-27 11:17, the Uninstall dialog from the olm command, found in the trial

`olm plugin remove` first opened Olm Settings in the background, so no window was key and the Uninstall dialog never showed, and the plugin page was chosen before the window settled. The request link now opens without `-g`, so Olm comes in front, the dialog is handed the Settings window itself, and the page is chosen a moment after the window shows. Tried with Milos the same day, dev rebuilding Greeter on a change, remove showing the dialog on its page, and Uninstall taking the folder to the Trash since it held no data.

### 2026-11-27 16:31, a sandbox's block offered with a switch, step 5 of the install plan, asked by Milos

The As built of docs/DESIGN-APP-PLUGINS.md has it. Every refusing rule names the plugin through
`with message`, the tag on the report's last line so a path cannot forge it. Following the log cost
3.7% of a core and 1.2% with `--process 0`, so it runs only while a plugin does. A write to a missing
file offers its folder. Peek, a scratch plugin reading a note it was never given, was blocked, allowed
and read it in Milos's trial. The first page moved an allowed door to What it was allowed with an undo,
and the line was lost on undo, so each door is one row with a switch now, saved with what was allowed.

### 2026-11-27 16:31, the plugin check's timing failures are the machine

Several runs failed main thread limits, p99 under 8 ms, the baseline with no plugin running among them,
under a load average up to 28. The same scenarios with the log follower patched out still showed
spikes to 22 ms, and back to back runs pass. Starting `log` was moved off the main thread anyway.

### 2026-11-27 16:31, a control never waits frozen, asked by Milos

The block switch stayed put while the plugin stopped, since stopping slept its whole grace even after
the plugin had gone. Stop returns once the process has ended, and every setting in Olm Settings now
draws its new value at once and greys while it applies, rule 22 of DESIGN-APP-SETTINGS.md, for every
control and not only this one.

### 2026-11-27 17:12, the skill for Claude, step 6 of the install plan, asked by Milos

`olm-app-plugin` in the claude package, stowed so it is there in every folder. It routes to the kit and
Browser Switcher inside Olm.app and to `olm plugin new`, since a folder outside this repository has
neither the spoon's docs nor its sources. A copy of the API inside the skill was turned down, it would
drift from the kit the plugin is compiled with. It carries the rule never to propose a plugin, since
the repository's AGENTS.md is not read in another folder.

### 2026-11-27 17:49, `olm plugin test` ranks as Olm does, found in the skill's trial

A Claude session in ~/olm-try built Emoji Copy from the skill alone. Its typed cases failed because
`test` printed the plugin's rows unranked, so it filtered by hand against the skill's rule, and the
scaffold's template did the same. `test` now ranks through the app's `Searcher`, the one search, rather
than a copy of it in the command, and the template hands every row. The skill also said `new ID DIR`
as if DIR were the plugin's folder, and the session got `emojicopy/emojicopy`. `dev` names what a
plugin asks for in words, copy to the clipboard, show a message, not `need:copy`.

### 2026-11-28 11:42, every plugin of ours is core, Browser Switcher moved into the app

Asked by Milos after stage 4 was ticked, keep awake and the rest of stage 6 both core and anything he
develops core. Asked, he chose Browser Switcher moving in too, external plugins staying for everyone
else's, and a core plugin's page keeping a switch with no Uninstall. A core plugin is a module under
`app/Plugins` with a `ListSource` and an `olm-plugin.json` for its page, read from the bundle's
`CorePlugins`. Browser Switcher keeps its id, so its settings and abilities carried over, and its
external folder goes to the Trash on Olm's start with its data moved to `~/.olm/state/browserswitcher`.
The skill's worked example was Browser Switcher inside the app, so it now routes to the kit and the
scaffold. `docs/DESIGN-APP-PLUGINS.md` has the shape and the split, and the plan's 4.4 and stage 7
became core steps.

### 2026-11-28 12:17, stage 8 added for Olm's own config and settings, Olm alone renumbered 9

Milos asked how far Olm is from standing without Hammerspoon. Reading what Hammerspoon writes into
`~/.olm/run` showed a layer no step of the plan moved: the config files under `config/` read by
`init.lua` alone, the keymap compiled into `keymap.json`, the settings declared, checked and stored
by `lib/settings.lua`, the look as `chooser.json`, each list's bar as a `*keys.json`, the cheat
sheets' layout, and every message, which the app sends Hammerspoon to draw. Asked to add it with
whatever else standing alone needs, it became stage 8 in eight steps, the format and home first as
open question 7, TOML in a folder of its own recommended, then the config, the keymap, settings, the
look, the bars and sheets, messages and the repository's side, and stage 9 Olm alone, whose 9.2 now
also retires every flip switch, every shadow and the bridge. `docs/DESIGN-APP-KEYS.md` already named
stage 8 as where the keymap leaves Lua, which the new numbering keeps true.

### 2026-11-28 14:05, keep awake built into the app and flipped, checked by a fixture rather than a shadow

Step 4.4 is built, `app/Plugins/KeepAwake`, and `config/plugins.lua` serves `caffeinate`, so its
key, its launcher row and its typed word open the app's list, the same hand over file search took.
The Lua grammar moved into `plugins/caffeinate/rows.lua`, pure, with the clock handed in, and 63
recorded cases in `test/fixtures/keepawake/rows.json` are passed by the Swift port and the Lua alike
in `suite.sh dry`. A live shadow was not built, since the row is a pure function of the field, the
session and the clock, so a fixture at a fixed moment in UTC checks the same words and the day
boundaries a shadow would, with no log to read. The app holds macOS's display idle assertion, the
one hs.caffeinate's displayIdle takes, its session in `~/.olm/state/caffeinate/session.json`. On its
first start it took over the session Hammerspoon kept in hs.settings and removed that key, so
Hammerspoon's engine finds nothing to hold on a load and the two never hold at once. Waiting on
Milos's trial.

### 2026-11-28 19:13, keep awake tried by Milos, stage 4 done

Milos tried 4.4 and said it works, the toggle, a typed span and clock, the hold in the launcher's
scope, the assertion released on stop and an indefinite hold restored after Olm was quit and opened
again. That relaunch first failed with error -600, since `pkill` returns before Olm has quit and
`open` reached the process still going away, so a relaunch waits for the old one to be gone,
`pkill -x Olm; while pgrep -qx Olm; do sleep 0.1; done; env -i open -g /Applications/Olm.app`. With
4.4 ticked, stage 4 is done.

### 2026-11-28 19:32, the typed rows in the app begin, the calculator and a gate so plain typing never asks Hammerspoon

Moving only the calculator would have changed nothing, since the app asked Hammerspoon once per
keystroke for every row made from the typed text, the scope, the calculator, convert and window
size together. So Milos agreed to move the four as one step, 6.10, in four parts. The first is
built. The calculator is ported to Swift as Lua 5.4's own arithmetic, since the Lua plugin hands a
whitelisted expression to `load`, so integers wrap and stay integers through + - * // and %, / and
^ give floats, and a name of any kind fails, and 117 cases recorded from the plugin hold the two
alike. A gate decides when the app still asks, a typed word with its space, a digit with `to` or
`->`, a digit with an x, each wider than the Lua test it stands for and never narrower, since a
needless ask costs a round trip and a missed one loses a row, and a source the gate does not know
makes it ask for everything. The share Hammerspoon writes carries the live words and the wired
sources. When the gate does not ask, the app answers the calculator alone and claims nothing, so
the launcher's shadow, which compares claims, would show a missed scope. Waiting on Milos's trial.

### 2026-11-28 19:55, convert run by the app, since its late answer never reached the app's launcher

Milos tried 6.10a. `10 km to miles` and `11 eur to rsd` sat on Converting until an arrow key or
another key asked again. The cause is older than 6.10a: convert answers a placeholder first and
announces the real answer through the root's `redraw`, which `service.redraws` sends only to a
hosted presentation's level, never to a launcher level, so the app was never told. Rather than
teach the bridge a redraw for launcher levels, convert moved into the app as 6.10b, planned next
anyway. `Convert.swift` keeps the plugin's gate, flags, retry, minus and cache, runs `qalc` off the
main thread with a five second limit, and lands the answer through `rowsLanded` a quarter second
after typing pauses, the plugin's debounce. Checked against `qalc` run directly, about 50 ms a run,
and its gate against 31 cases recorded from the plugin. Waiting on Milos's trial.

### 2026-11-28 20:10, Hyper and Space opened nothing after Olm was killed with its launcher up

After 6.10b was deployed, Hyper and Space opened nothing. Olm heard the presses, its main thread
was idle and its socket was up, so a trace was added along the open. With the trace in, after a
Hammerspoon reload, the launcher opened at once, which placed the cause in Hammerspoon. The bridge
keeps which of the app's lists are up from the app's up and down notes and drops that record only
when the app answers not running. Olm had been killed while its launcher was up and relaunched
straight away, so the record outlived it, and Hammerspoon read Hyper and Space as the open list's
close. The record is now dropped when the socket goes, `_forgetLists`, held by `test/bridge.lua`,
and the trace is gone. Not caused by 6.10a or 6.10b. Any relaunch of Olm without a Hammerspoon
reload could hit it.

### 2026-11-28 20:20, a conversion lands about 130 ms after the last key, down from about 350

Milos found a conversion sluggish, in Hammerspoon before 6.10b as well. Measured, a `qalc` run is
about 50 ms and a mixed unit answer such as `10 km to miles` takes two, behind the plugin's quarter
second debounce, so about 350 ms from the last key. The debounce was there so Hammerspoon did not
start a process per keystroke. In the app a run is off the list's path and the stage cancels the
wait on a newer keystroke, so the pause is 80 ms, and the minus form runs beside the plain one,
kept only where the plugin's retry would keep it. The same answers, checked against the earlier
run, `10 km to miles` 74 ms in place of 107. A qalc kept running and fed lines was not taken, since
an unknown unit is told apart by the exit status a one shot run gives.

### 2026-11-28 20:25, 6.10a and 6.10b tried by Milos

Milos tried both and said everything works and conversion is much faster: sums and conversions
answered in the app, typed words, sizes and the rest still asked of Hammerspoon, and Hyper and
Space opening after a relaunch. 6.10c, window size from the app's own window plan, is next.

### 2026-11-29 10:48, 6.10c built, a typed size answered and run by the app

Window size moved into the app the way the calculator did. The row is the Lua plugin's grammar,
floor and wording over the window manager's `exactSizePlan`, ported to
`app/Sources/OlmLauncher/WindowSize.swift` and held to 35 cases recorded from the plugin, and
choosing it runs `exactSize` through the app's `WindowRun`, which took a size for it. The app answers
a size only while it runs the window keys itself, since a size it showed but could not run would be a
row that lies, so with windowsInApp off or Accessibility missing the gate still asks Hammerspoon. The
floor is read off whichever wired source carries one rather than by the plugin's name, since the dry
gate refuses the root naming a plugin. With no focused window the screen is the first one, where the
Lua plan reads the main screen, which differ only on a desk of unequal screens and only in the
trimmed wording. Waiting on Milos's trial.

### 2026-11-29 10:55, 6.10c tried by Milos

Milos tried a typed size in the app's launcher and said it works. 6.10d, a typed word for a tool
the app serves opened in the app without asking, is next.

### 2026-11-29 11:24, 6.10d built, a served tool's typed word pushed by the app

Reading what Hammerspoon answered for `k 2h` showed the gap was larger than a round trip. File
search's `/` came back as a hand over the app pushed, but keep awake's scope has no preview pane, so
its word answered the Lua plugin's own rows, and choosing one ran the Lua engine's hold while the app
holds the session since 4.4, the two holding at once. The share now names, for each word, the list
the app shows itself, the scope's hand over or the scope's own tool where `serves` names it, and the
app pushes that list straight away with the word as the prefix and the rest as its text. The split is
the scope's own grammar, held to the `rest` the Lua resolve answers in the gate fixture. Menu search's
`m` is not served by the app, so it is asked as before and its late rows are left to its own step.
Waiting on Milos's trial.

### 2026-11-29 11:52, menu search's m in the app's launcher read no app

Milos found `m ` in the app's launcher answering No match while Hyper and E listed Herdr's menus.
The scope reads the covered app through the Lua launcher's `coveredApp`, which only Hammerspoon's own
`show` recorded, so after a reload it was nil and the scope answered no rows. Every show of the app's
launcher opens a bridge level, so `host/bridge/serve.lua` now calls the launcher's `bridgeOpened` there,
recording the frontmost app, never Hammerspoon or Olm.app, and a new open id, the panel taking no
focus. A menu read that lands late still waits for the next keystroke in the app's launcher, left to
menu search's own move. That Menu Search has no launcher row is its manifest's design, a discovery
opener found through its words and the alias directory, unchanged here.

### 2026-11-29 18:56, menu search's late read now redraws the app's launcher

Milos tried `m ` over Safari, whose menus had not been read yet. The reading row stayed until they
typed, and then the items showed. The read finished in the background as designed, but its
`refreshLauncher` redrew only Hammerspoon's own launcher, and the app's launcher asks for rows only
on a keystroke. This was the limit the 11:52 entry left for later, and it is closed now rather than
left to menu search's own move, since it shows on every app read for the first time.
`refreshLauncher` now also calls the bridge's `launcherRedraw`, which sends a `launcherRedraw`
notification naming each launcher level open. Outside a request only, since inside one the answer
being built is already the redraw. The app redraws its launcher, highlight held, only when the level
named is the one its shown launcher holds, and `Stage.redraw` does nothing unless that list is up.
The pause before the reading row appeared is the first read of Safari's menus, which is large. Hyper
and E pays the same on a first read.

### 2026-11-29 19:30, 6.10d and menu search's m in the app's launcher confirmed

Milos tried 6.10d and `m ` in the app's launcher, cold and warm, and confirmed both work. They found
the first read of a big app's menus slow, which is the read itself, `getMenuItems` handing back the
whole tree at once. Menu search moves into Olm.app next with a streamed read, rows sent to the list as
each menu is read, and a watcher in Hammerspoon to prewarm copies was turned down by Milos in favour
of that.

### 2026-11-29 20:06, menu search moved into Olm.app with a streamed read

Built on Milos's ask after the cold `m ` over Safari, step 6.7 ahead of the steps before it. Olm.app
reads the menus itself, breadth first, one `AXUIElementCopyMultipleAttributeValues` per item, a
quarter second timeout on every element, and sends each menu's items to the list through the
stage's pending loop as it is read, so the top level menus land before the deep submenus. A warm
open shows the saved copy at once and adds new items at the end, dimming only after the read is
whole, since before that an item may only not have been read yet. A read the five second limit cuts
short is saved only where there was no copy. Milos tried Safari, Chrome, VS Code and Herdr cold and
found them super fast. The app's own NSLog lines read as private in the system log, so each read's
timing goes to `~/.olm/log/menusearch.jsonl`. Rejected on the way, a Hammerspoon watcher prewarming
copies on app switch and polling reads until three matched, both turned down by Milos for this.
The saved copies are the app's own, `~/.olm/cache/menusearch-app`, so going back to the Lua plugin
finds its own cache untouched.

### 2026-11-29 21:09, a menu item is pressed once the list's window is down

Milos found every app ran a chosen menu item except VS Code. The press went 40 ms after Return,
while the list was still fading out and still held the keyboard, and an Electron app runs a menu
command against its focused window, which it then had none of, so it dropped it. The press now
waits in `choose` and runs in `close`, which the stage calls only once the window is ordered out,
so every app is pressed with its own window key again, the moment a click in its menu bar would
reach it. Confirmed by Milos for VS Code.

### 2026-11-29 21:28, 8.1 and 8.2 before the remaining tools

Milos asked what to do next once menu search moved, and agreed to this order. Every tool still to
port has settings in `config/`, and a Swift tool today reads them through a share Hammerspoon writes
for it, as menu search's `kbd` share and file search's tool paths do. Porting the tools first would
wire one such share per tool, about eighteen, and rewire each after 8.2. So 8.1, the config's format
and home, and 8.2, the app reading the config itself, come first, then the rest of stages 6 and 7,
then 8.3 to 8.7, which are each served well by their shares until then. Doing all of stage 8 first
was turned down, since 8.3's keymap port is large and holds every tool back for little gain.

### 2026-11-29 22:12, the config's format and home decided, 8.1

Milos took every recommendation of `docs/DESIGN-APP-CONFIG.md`, which closes open question 7. The
config becomes TOML in a stated subset, comments, tables, arrays of tables, quoted keys, strings,
numbers, booleans, arrays and inline tables, read by a Swift reader in the app and by
`lib/ui/toml.lua` grown to the same subset, both held to one set of fixtures. It lives in
`~/.config/olm/`, linked from a new `dotfiles/olm` package and kept a real directory through its
`NO-FOLD`, with this machine's copies in `machine/` inside it. What the Lua files compute moves into
the readers and `root/compose.lua`. The bridge's flip switches go to a `migration.toml` of their own,
retired at 9.2. Another machine's files are converted only on that machine, through `--capture`,
with `src/setup-hammerspoon-apps.sh` reading both forms meanwhile. The settings store and the plugin
manifests are left as they are. 8.2 is next.

### 2026-11-29 22:42, 8.2 begun, Hammerspoon reads ~/.config/olm, held to a golden of what Olm receives

The resolved config is recorded first, `test/config.golden` in the spoon, by running `init.lua`
itself with `hs` stubbed and keeping the table it hands `spoon.Olm:start`, this machine's files
replaced by made up ones in `test/config-machine/` so the golden is every machine's. The TOML reader
was written twice, `lib/toml.lua` and `OlmConfig/TOML.swift`, and 59 cases recorded from the Lua into
`test/fixtures/config/toml.json` pass on both sides, the Swift one on its first build.

The files were written by hand rather than by a converter, since a converter writes values and
these files are mostly comments, which had to be carried and reworded for their new names. The
golden is what proves the values, four ways that must agree, the Lua files, the TOML, the TOML with
this machine's files still the Lua copies, and `init.lua`'s own TOML branch. They agree at 557 lines.
The only lines the move drops are `overlayModes` and `chooserProviders`, two constant tables the Lua
`settings.lua` exported and nothing read.

The wiring the Lua `plugins.lua` did, a plugin handed a table of another file, went into
`lib/config.lua` first, and the dry gate refused it, since only plugins and the person's config may
name a plugin. So it is data in `plugins.toml` again, `from` mapping a name in a plugin's data to a
path into another file of the folder and `merge` laying a whole file into it, the bridge taking
`migration.toml` that way. `lib/config.lua` resolves paths and names no plugin.

`init.lua` reads `~/.config/olm` through `spoon.Olm.lib.config` when the folder is there and the Lua
files otherwise, which is the way back until they are removed. `dotfiles/olm` is stowed wherever the
hammerspoon or the olmapp piece is on, `~/.config/olm` kept real by its `NO-FOLD`, and the theme map
and emitter moved into it with the theme they write. Live on this machine the same evening, the
console's warnings the same as the load before and the units 2180 of 2180. This machine's own files
are still the Lua copies in `~/.hammerspoon`, until `src/setup-hammerspoon-apps.sh` writes TOML.


### 2026-11-30 11:28, the four settings plugins removed, Olm Settings the one place

Olm Chooser, Olm Placement, Olm Theme and Olm Plugins are deleted, with Milos's word on 2026-11-30
after he asked why Olm still listed Olm Theme as a plugin. Olm Settings took their launcher rows on
2026-11-20 and they were kept only so a Mac without Olm.app could reach the same choices through a
key in the keymap, and the plan already said they are not carried into Olm.app. The root words only
they read went with them, `overlayPlacementMode`, `setOverlayPlacementMode`, `themeName`,
`themeNames`, `setTheme`, `themeLabel`, `chooserName`, `chooserNames`, `setChooser`,
`pluginCatalog`, `pluginCascade` and `stagePluginSwitch`, and so did the staged plugin switch only
Olm Plugins fed, held in memory and applied when the stage closed, with `lib/pluginswitch.lua`'s
`stage`, `save`, `cascade`, `preview`, `proposed`, `changes` and `appliedLine`. Olm Settings writes
the saved set itself and keeps its catalog. The four leave the bridge's hosts in `migration.toml`
and in the Lua way back alike, so the config golden still agrees all four ways. The cost is that a
machine without Olm.app changes the chooser, the theme, the placement and the plugin switches only
by editing config. The units went from 2180 to 2106 assertions, the 74 being the deleted cases.

### 2026-11-30 18:08, Olm.app reads filesearch.toml itself

Step 8.2's first file read by the app. File search's settings come from `~/.config/olm/filesearch.toml`
through OlmConfig, the folder handed to every plugin as `PluginContext.config`, nil for a check so it
reads only what it was handed. The table is turned into the very form the share carried,
`TOMLTable.foundation`, and read by the same code, so the two cannot drift, and
`test/fixtures/config/filesearch.json` holds both sides to it, the shipped file read by `lib/toml.lua`
to exactly the share Hammerspoon wrote and by the app to equal settings. A file missing or refused,
said once in the app's log, falls back to the share, the way back while Hammerspoon writes it. No
watcher was added, since file search reads its settings on every open, so an edit reaches the next
open with no reload. Considered and turned down: reading the file from a fixed home path inside the
plugin, which would have had every check that builds a source read this machine's config.

### 2026-11-30 18:35, the console and the docs name ~/.config/olm

Every console line, problem and lock that named a `config/*.lua` file names the TOML file a person
edits now, `keymap.toml`, `plugins.toml`, `apps.toml`, and this machine's `hammerspoon-displays.toml`
for Display Profiles, so Olm Settings' locked rows read set in plugins.toml. The tests and the
`keys/rules.json` fixture that recorded the words were changed with them. The docs that name the Lua
files in passing, dozens of lines in the module `AGENTS.md` and the plugin guides, were not rewritten
line by line, since those files are still the way back. Each carries one note mapping a
`config/<name>.lua` name to `<name>.toml` in `~/.config/olm`, the way the module `AGENTS.md` already
maps `init.lua` to `compose.lua`, and the line by line rewrite goes with the Lua files. The module
`AGENTS.md`'s file list describes `~/.config/olm` now, which also dropped its stale
`config/workspaces/` line, and the olm package joined the stow lists.


### 2026-11-30 21:10, the way back of 8.2 tried

`~/.config/olm` was moved aside and Hammerspoon reloaded onto the Lua files under `config/`, the
branch `init.lua` takes when the folder is missing. The console said no problems, and Milos tried
the Hyper app keys, the Hyper sheet, the launcher, a META window key and file search, all working,
file search's placeholder back to the one Hammerspoon hands over. The folder was put back the same
evening and the console read the TOML again. The trial turned up one fault outside 8.2, a rebuild of
the file index hiding a real No matches behind Updating index, fixed on both sides,
`decisions/olm-filesearch.md`. A glass pane was once seen lingering after Escape closed file search
and could not be made to come back, so it is noted here and not chased.

### 2026-11-30 21:25, the Lua config removed

With the way back tried, Milos said to remove it. `config/*.lua` under the Hammerspoon package went,
with the theme files, `typography.toml` and `icons.toml` that sat beside them, which only the Lua
branch read and whose twins live in `dotfiles/olm`. `init.lua` now hands `lib/config.lua`'s table to
Olm whatever is there, a missing file saying so in one console line and Olm running on what it ships
for it, rather than falling back to a second copy that had stopped being edited on 2026-11-29 and
would have run on stale values. `test/config.sh` compares three ways, the TOML, the TOML with this
machine's Lua copies and `init.lua`, against the same golden the Lua files wrote. The unit case for
the leader sheets and the parity library read the TOML. Every living doc and comment names the TOML
file, and the mapping notes added at 18:35 became one line saying where the files are. `config/`
stays for the one thing still written there, Display Profiles' captured store, with a README saying
so. git keeps the files, so going back is a checkout.

### 2026-12-01 08:57, 6.4a Workspaces' pure model

Milos agreed the order for 6.4 on 2026-12-01, `docs/DESIGN-APP-WORKSPACES.md`: the pure model, the
app's list, a Workspaces page in Olm Settings, the flip, then opening closed apps on apply, and plugin
notes as a step of their own after. 6.4a is built. `plugins/workspaces/model.lua` holds the Lua
plugin's pure half, `test/fixtures/workspaces/model.json` records 142 cases from it, and
`app/Plugins/Workspaces/Model.swift`, the new `WorkspacesPlugin` target, passes all of them in
`olm-fixtures`. The model works on the layouts file as a JSON value, as the Lua works on its table, so
a field the app does not know survives every change. Nothing is wired into the app yet, so
`swift build --product Olm` is unchanged. `decisions/olm-workspaces.md` has the two orders that
became fixed.

### 2026-12-01 17:45, Olm.app's launcher hid Quit Olm App and Olm Settings

Found by Milos, who typed quit olm into the app's launcher and got No results. The catalog share
carries host/bridge's rows gated on `olmAppRunning` and `olmAppReady`, and the app's launcher shows
a gated row only for a gate it answers itself, which was `multipleDisplays` alone, so both rows
were hidden as unknown gates and logged once. The app answers them now, true, since its own
launcher being open means it runs, and `olmAppLauncher` false, since App Launcher opens the same
launcher. Choosing either still runs the Lua action over the bridge, as before.

### 2026-12-01 18:00, quitting from Olm Settings, asked first

Milos asked to quit Olm.app from Olm Settings with a confirmation. A power button at the foot of the
sidebar and the Olm menu's Quit Olm… on Command Q both ask, Cancel the default. Two rounds of his
trial found the quit itself. Terminate asked from the sheet's own completion did not quit, so it is
asked on the next turn of the run loop, and the window is ordered out at once on Quit, since the
app's close of the bridge on the way out may hold the window up for half a second, which read as
the app hanging. A standard quit Apple Event quit it all along, which placed the fault in the button.

A third round showed the app quit and came straight back with Olm Settings open and a flicker
over it. A trace of every open Hammerspoon made and every URL the app took found two causes, neither
in the button. Hyper and Space asked only whether the bridge's socket was up, which is heard a
moment after a quit, so the press in that moment ran open on a quit app and started it again. It
now asks whether the app runs too. And macOS put the Settings window back on that start, since it
was open when the app quit, so the window is no longer restorable.

A fourth report, ⌘, from a Hammerspoon list with the app quit, showed the window's top left jump
as it opened. The search and the header line up with the close buttons, measured only after the
window was ordered front, so a cold start drew one frame on the defaults. They are measured before
the window shows as well. That the app then served the lists was by design, and led to the next
entry.

### 2026-12-01 23:58, two independent Olms, neither starting the other

Opening Olm Settings with ⌘, from a Hammerspoon list started Olm.app, which then took every list,
and Milos found that confusing. Asked where the route ends, he set it. Olm.app and Hammerspoon's Olm
are independent products. Olm.app works with no Hammerspoon, Hammerspoon's Olm works with no Olm.app,
and a machine may run either or both. Either may take a key or a list from the other, as any two apps
wanting one shortcut do, but neither ever starts, quits or opens a window in the other.

That replaces the stage 9 this plan had, Hammerspoon switched off on every machine with the app, so
9.2 is now Olm.app needing nothing from Hammerspoon, with Hammerspoon's Olm kept and owing a way to
change its own settings. Olm.app never started Hammerspoon. Hammerspoon started Olm.app in three
places, and none does now. The shadow started it hidden once per load, so a reload brought back an
app just quit, which it no longer does, comparing only while the app happens to run. A served tool's
open key ran open on a quit app, and now runs its own Lua list, the root handing the key's run to
`serves` as the fallback, the trial row doing nothing. ⌘, and the Olm Settings row opened the window
of a quit app, and now act only while it runs, the row gated on `olmAppRunning`. Pinned by
`test/bridge.lua`. Both Olms reading `~/.config/olm` is kept, a shared file rather than one starting
the other.

### 2026-12-02 10:45, Hammerspoon's Olm as before the project, its four settings lists back, and Olm.app to a repository of its own

Corrects the entry above in two places. Its line that Hammerspoon's Olm owed a way to change its own
settings was wrong, and ⌘, and the Olm Settings row acting while the app runs still reached into the
app from Hammerspoon.

With the app quit, ⌘, in a Hammerspoon list closed the list and opened nothing, since the seam closed
the list before asking the bridge, which now refused a quit app. Milos then set the end state.
Hammerspoon's Olm gets no settings window like Olm.app's. It stays a Hammerspoon plugin, managed
through its files, and works the way it did before the Olm.app project began. Olm.app is built out of
the spoon while the spoon stays working, and once everything is extracted Olm.app moves to a
repository of its own and the spoon stays here as a standalone, self sufficient package. That answers
open question 1 and step 9.4.

So the four settings lists deleted on 2026-11-30 are restored, Olm Chooser, Olm Placement, Olm Theme
and Olm Plugins, with the root words only they read and the staged plugin switch, and with the
launcher rows taken from them on 2026-11-20. They write the same settings store Olm.app's window
does. ⌘, does nothing over a list Hammerspoon draws and the list stays open, and its bottom bar and
info pane leave it out, through `omitShared` on `lib/hints.lua`'s `bottomBarModel`. The keymap still
holds the shared verb and the keys the bridge writes for a list Olm.app draws keep it, since the app
reads its list keys from that file today and would otherwise lose ⌘,. Quit Olm App and Olm Settings
are gated on `inOlmApp`, false in Hammerspoon and true in the app's own launcher, so they show only
there. Both of those dependencies of the app on Hammerspoon move into the app at 9.2. Restoring the
switch helpers took `obj.run` past Lua 5.4's two hundred locals, so they are one `switches` table.

### 2026-12-02 11:20, the keymap in the app, each side binding its own keys

Reading the app for 8.3 showed that with Hammerspoon quit Olm.app has no keys at all. It reads the
keymap Hammerspoon compiles, borrows whole leaders from it with `releaseKeys`, and hands 20 of the 54
rows back as `runKey`. Milos chose the end for that, `docs/DESIGN-APP-KEYMAP.md`. Each side binds what
its own config says and nothing tells the other, a chord both want being turned off on one side, as
between any two apps. The handshake stays until the bridge goes, narrowed to the chords the app runs
itself. Keeping the handshake for good was turned down, since it ends with the bridge and would leave
Olm.app carrying a protocol only Hammerspoon's Olm speaks. The person's keys stay in one
`keymap.toml`, with an `[app]` section read by Olm.app alone and a `[hammerspoon]` section read by
Hammerspoon's Olm alone, each laid over the shared keys. Two files were turned down, since they split
what a person sets in two.

### 2026-12-02 15:30, the keymap's side sections never reached the root

Believed at 11:20, when the `[hammerspoon]` and `[app]` sections were built, that Hammerspoon read
its own. It did not. `lib/config.lua` builds `cfg.keymap` from the five shared sections by name and
left both side sections out, so `forSide` never saw them on a real load, and `test/keymap-person.lua`
passed because it hands `forSide` a table rather than a file. Found while building the app's side of
8.3c. `lib/config.lua` carries both sections now, as written, and `test/config-sides.lua`, run by
`test/config.sh` inside the goldens, reads a real `keymap.toml` through it and fails without the fix.
Nothing had used a side section yet, so no key moved.

### 2026-12-02 16:50, the flip of the keymap, the app claiming only what it runs

8.3d built, to be tried by Milos before its box is ticked. The app takes its keys from its own
keymap, 8.3c's build over its defaults, `keymap.toml`'s `[app]` side, the machine's app keys and Olm
Settings' keys and leaders, plus its app catalog, and reads its switches from `migration.toml` itself
rather than from `keymap.json`. It claims only the chords whose action it runs: the window keys while
`windowsInApp` is on and it may act, its app keys while it may act, the launcher's open key while
`launcherFlip` is on, and the open key of each list `serves` names. `releaseKeys` carries those chords
and Hammerspoon lets go of those combinations alone, so every other chord of Hyper, META and plain,
the launcher's lock, capture, the clipboard, emoji and the rest, stays bound and runs in Hammerspoon
whether or not the app runs. `runKey` is gone from both sides, and with it the app's comparison of a
window key it handed to Hammerspoon, 6.3b's shadow, since it hands none. A release naming no chord is
refused, so an app built before 8.3d claims nothing and Hammerspoon keeps every key, which the reload
on this machine showed while the old build ran. One difference from before is deliberate: a toggler
key on a chord the app's catalog does not use was claimed by the app and did nothing, and is now
Hammerspoon's and runs its toggler, as two independent apps would have it.

### 2026-12-02 17:20, two settings stores, and 8.4 after the tools

Milos decided where settings live once 8.4 moves Olm Settings into the app. Two stores, one per
product. Olm.app keeps its own at `~/.olm/settings.json`, directly in `~/.olm` with no
subdirectory, filled once from today's `~/.olm/state/settings.json` and written by the app alone.
Hammerspoon's Olm keeps its own at `~/.hammerspoon/olm/settings.json`, written only by its four
settings lists, its config watcher skipping that folder, and it stops applying what Olm Settings
saved. The plan as written, one store the app writes and Hammerspoon reads, was turned down, since
it keeps Hammerspoon depending on the app. One store both write was turned down as the coupling the
goal removes. The old file is left in place for Milos to remove, read by neither.

Reading `lib/settings.lua` to build it showed that most of what Olm Settings shows belongs to Lua
plugins: each plugin's switch, each manifest's own settings, the abilities, the window sizes and
the Applications page's catalog. Their choices and defaults come from Lua manifests and files only
Hammerspoon reads at load, so the app cannot own them until stages 6 and 7 move those plugins.
Milos chose the agreed order of 2026-11-29 again, 6.4b next, the rest of stage 6 and stage 7, then
8.4 to 8.7. Building the app's own store now for the settings already its own alone, every other
setting sent over the bridge until its plugin moves, was turned down, since the split would be
rewired as each plugin moved. 8.3 went early because the app already ran every action its keys
reach, which 8.4's settings do not meet.

### 2026-12-02 19:10, Workspaces served by the app, 6.4d

Workspaces joined `serves` and the app's own lists, and Milos tried it: the launcher row, ws and
layout open the app's list, and snapshot, apply, rename, Apps and delete work there. Return on the
launcher row did nothing at first. Hammerspoon answered the row as the app's own list and the app's
code read right, and a traced build showed every step passing once Olm.app was restarted, so the
Olm.app that was running was older than the build. Restart Olm.app after every install before a
trial.

On a layout's page in Olm Settings, Milos asked for Delete near the top, a rename that saves only
when confirmed, and a way to drop apps. A switch per app, the list's leave alone and include again,
was built first and turned down the same hour: Milos wanted the app gone from the layout. Remove now
takes the app and its windows out after a confirm, a new snapshot being the only way back, and the
list's Remove stays the leave alone switch it was.

**2026-12-02 22:10, the install restarts a running Olm.app.** A trial on 2026-12-02 failed because
the app still running was older than the one just installed, and every trial began with Milos
quitting and reopening it by hand. Milos asked that whatever a test needs, a restart or a reinstall,
be done for them. src/setup-olmapp.sh now quits a running Olm.app with the plain quit Apple event,
which asks nothing, kills it after three seconds, and opens the new build in the background without
focus. An app that was not running stays closed, since opening Olm.app is a person's choice and a
fresh machine's setup.sh must not start it. For about a second Hammerspoon answers the keys, which
the 2026-11-23 13:08 fix made safe. Olm Settings closes with the restart.

**2026-12-02 22:10, no ellipsis and no late button.** Milos asked why a button read Remove… and why
Remove arrived after Keep in its confirm. Every title in Olm Settings and the Olm menu lost its
ellipsis, and the confirms of Remove, Delete and Uninstall lost hasDestructiveAction, the red
styling believed to draw the button late, not yet seen on screen. The safe button stays the
default. Milos: always snappy and simple, no ellipsis.

**2026-12-03 09:00, both confirmed by Milos.** The Remove confirm showed Keep and Remove together
once the red styling was gone, so hasDestructiveAction was the cause the entry above believed. 6.4e
opened the closed apps of a layout on apply, and the switch kept them closed.

**2026-12-03 09:30, plugin notes, step 6.4f.** A plugin says once, in its manifest, what it does not
do, and Olm.app shows it in two places, at the foot of the list's info pane and on the plugin's page
in Olm Settings, both under Good to know. The info pane takes the notes as lines with no key, so the
floating pane, which Hammerspoon's swift chooser shares, needed no change. The settings page reads
them through `PluginNotes.byPlugin`, filled by the composition root, since Olm Settings holds no
source. Hammerspoon's list shows none, as it stays what it was. Workspaces is the first.

**2026-12-04, plugin notes leave the info pane.** The 09:30 entry of 2026-12-03 put the notes at the
foot of the info pane as well as on the plugin's page. Milos turned that down: the info pane has its
own purpose, the keys a list answers, and notes belong on the plugin's page in Olm Settings alone.
They are now shown only there. Rejected: notes or any other prose in the info pane.

**2026-12-04 08:35, plugin descriptions in place of notes.** Milos turned down the Good to know card
of 2026-12-03, rows of short notes under a bold heading, and the notes API with it. In their place
every plugin has two descriptions. The short one, `about.description` in a Lua manifest and
`description` in `olm-plugin.json`, at most 90 characters, refused past that, is the line under the
plugin's name in Plugins. The long one, `about.details` or `details`, optional and in markdown, is
drawn in a box under the header of the plugin's own page, the short one taking its place when there
is none. Both are the window's grey, since Olm Settings has two colours of text, the label colour
and the grey. The header names the plugin, so its switch there reads Enabled rather than the name
a second time. Workspaces is the first with both, every other plugin keeps its short one only.
`Manifest.notes`, `notesHeading` and `PluginNotes` are removed. Rejected: notes as rows under a
heading, and a plugin's name repeated on its own switch.

**2026-12-04 09:00, the long description scrolls past 15.5 lines.** A long description may be as
long as a plugin needs, and its box grows to 15.5 lines of its text and scrolls the rest, the half
line cut at the edge showing that there is more below, Milos's call. The cap is one line of the
box's own text measured in the same layout pass, `LinesCap` in `Components.swift`, so the box is
drawn at its height on the first frame rather than corrected on a second.

**2026-12-04 10:20, step 6.5 designed, and 6.5a, the clipboard's pure half.** Milos asked for the
rest of the move to be carried on toward an Olm.app that stands alone, the best decisions taken on
the way. `docs/DESIGN-APP-CLIPBOARD.md` is the clipboard's design. Its one rule is that exactly one
side watches the pasteboard, the side that serves the clipboard, as keep awake holds its assertion,
since two monitors would record every copy twice and undo each other's writes to one history
file. The history stays in `~/.olm/data/clipboard/` in the Lua store's shape, so the flip moves
nothing. The app draws its thumbnails and previews with ImageIO, Quick Look and AVFoundation
rather than through ffmpeg, ffprobe and sips. The insertion engine goes into `OlmCore`, since emoji
and text case need it too. Before the flip the app's monitor runs a day in shadow, logging what it
would record, since a reader that differs is otherwise found weeks later. The external reveal
providers, Raycast, Spotlight and a shortcut, are not carried, since the composition root wires
none and the key always opens Olm's own list. 6.5a moved every pure answer of the Lua plugin into
`plugins/clipboard/model.lua`, which the manager now calls, recorded 220 cases from it into
`test/fixtures/clipboard/model.json` and ported it as `CBModel` in `app/Plugins/Clipboard`, held
by `olm-fixtures`. Two answers changed, both for the better. A title cut at its byte limit no longer
splits a character in half, and a colour literal reads its numbers by one written rule on both
sides, so a percentage that is no number, `rgb(1.5.2%, 2, 3)`, is refused rather than raising.

**2026-12-04 10:55, 6.5b, the clipboard's store and media in Swift.** Asked whether the history
should move to JSONL or SQLite first, the answer was neither, and Milos went ahead on it. The file
is 1.1 MB at its cap of 1000 entries and a whole write takes milliseconds, the 489 MB beside it are
image and file copies that stay files in any design, search runs over the list in memory through
the shared engine, and both sides must read one format so a flip back loses nothing. Rejected:
SQLite now, since it solves size, row writes and several writers, none of which this file has, and
would mean rewriting the working Lua store mid move; JSONL, since a move to the front, a delete, the
count and Manage History all rewrite the file anyway. SQLite is worth it once the cap is lifted for
good or once Hammerspoon no longer reads the history, as a one time import. `CBStore` in
`app/Plugins/Clipboard/Store.swift` reads the file fresh for every change and writes it whole and
atomically, every field it does not know kept, a bad file or one of another schema moved aside under
a stamped name. `CBMedia` in `Media.swift` stores images and files where the Lua layer does and
draws previews with ImageIO, Core Graphics for a pdf's first page, which needs no Quick Look, and
AVFoundation for a video, its frame boxed to the edge where ffmpeg capped only the width. It never
deletes a path outside the store, whatever an entry says. The Lua store changed in two ways. It
reads the file again when its modification time, size or inode moved, the inode because the app's
atomic write always leaves a new one, and it moves a bad file or one of another schema aside, where
it used to start empty and write over it on the next copy, which would have lost the whole history
to one bad read. `olm-fixtures` holds the Swift side over a scratch folder and a copy of the real
history written back unchanged, and `test/cases/clipboard-store.lua` the Lua side.

**2026-12-04 11:17, 6.5c, the clipboard's readers and monitor in shadow.** Milos said to proceed.
`CBReaders` reads a pasteboard with the very calls `hs.pasteboard` makes, so a difference the
shadow finds is a reader's and not a second way of asking, and `CBMonitor` polls the change count as
the Lua monitor does. While Hammerspoon serves the clipboard the app reads every copy beside it,
stores nothing, and matches each against Hammerspoon's history a few seconds later, one line in
`~/.olm/log/shadow-clipboard.jsonl` per copy. The comparison lives in the app, as the apps and
windows shadows do, rather than in a script run over two logs afterwards, since the app holds both
sides at the moment that matters. The history is read through `CBStore.peek`, which never writes,
drops a duplicate or moves a bad file, because until the flip the file is Hammerspoon's and a shadow
that could change it would no longer be one. The copied text itself never reaches the log: the key
is written as a short hash and the title, which the history already holds, is the most of a copy
the log carries. Rejected: logging the key itself, which would copy every clipboard body into a
second file; and carrying the paste guards into 6.5c, since they belong to the insertion engine
that arrives in 6.5d, so until then Hammerspoon's own pastes and restores show as `stale` lines,
counted apart from a real difference.

**2026-12-04 11:49, 6.5d, the clipboard's list, its pane and the paste in the app.** Milos said go
ahead. Four calls. First, Manage History became a list pushed over the history rather than a mode
inside it, as the Lua page is, since the stage's push and pop already give Backspace, the
placeholder and the keys a level needs, and a mode would have needed a way for a source to change
its own placeholder on a back, which the stage does not have. Second, the clipboard pane is a new
shape of `OlmKit.Preview`, `Sheet`, rather than file search's name, facts and body bent to fit,
since the clipboard's header carries the app's icon and name with the facts beside them and its
blocks are text, paths, notes, several pictures and a swatch, none of which the body holds; the
core lays it out with the kit's roles, so the plugin still holds no font or colour, and a copied
colour's swatch is content, marked as such. Third, every write of the app's paste carries
`org.nspasteboard.AutoGeneratedType`. The Lua engine hides its own writes from its own monitor by
the change count and a content signature, which cannot reach across two processes, and without
that a file pasted from the app would be recorded again by Hammerspoon under its frozen copy's
path, a second entry for the same file. Hammerspoon already skips the mark, and so will the app's
monitor once it captures. Rejected: sharing the signatures with Hammerspoon over the bridge, a
second channel for what one pasteboard type says. Fourth, Finder's insertion location is asked
through `osascript` off the main thread, which raises macOS's Automation prompt for Olm and
Finder once, the price of keeping Finder's numbering on a paste into a folder that already holds
the name, a feature the Lua side has. Not yet done: a fixture recorded from the Lua clipboard
pane, which would hold the sheet's layout to the point as file search's pane is, so until then
the trial is what says the two panes look the same.

**2026-12-04 12:06, an empty glass window left after Escape.** Milos saw the Clipboard History
window stay on screen as bare glass after Escape, gone on the next open, and said it recurs now and
then, the same sighting noted at 21:10 on 2026-11-30 and not chased. Read, not measured: the swift
library's `WindowMotion.hide` takes the window down only in the fade's Core Animation completion,
which returns early when the fade's animation is no longer on the layer, and with `closing` left
true every later close returns at once, so the window stands until the next show, which matches
both sightings. What takes the animation off is not known. So the close now has a backstop, a beat
after the fade should have ended, that takes the same close down if its completion never came and
logs one line saying so, `Olm motion: a close ended by its backstop`, so the next sighting names the
path. Both Olm.app and Hammerspoon's swift chooser carry it, the library being shared. The cause is
still to find from that line.

**2026-12-04 12:10, 6.5e, Append Copy and Paste Next in the app.** Milos said go ahead. Three calls.
The session holds the policy and takes the engine as a protocol, `CBInserting`, rather than the
plugin depending on OlmCore, since a plugin depends on OlmKit alone and the fixtures need a fake
engine to walk a history without a pasteboard or a keyboard. A restore is marked like every other
write, because while Hammerspoon captures, putting the user's clipboard back unmarked reads to its
monitor as a fresh copy of an old entry and floats it to the top, which the Lua engine avoids in one
process by its change count. And the Command and C fallback of the selection read is left as the
one write the app cannot mark: until 6.5f a Hammerspoon poll landing in its few milliseconds before
the restore records the selection. Rejected: telling Hammerspoon's monitor over the bridge to look
away during a read, a Lua change and a second channel for a gap the flip closes, and one met only
where the focused element does not answer `AXSelectedText`.

### 2026-12-04 13:06, the clipboard served by the app, 6.5f

`clipboard` joined `serves`. Decided against the design's own wording in two places. Hammerspoon's
monitor is not stopped, it stands aside while the app serves the clipboard and runs, asked of the
bridge at each poll, so a quit app hands capture back with the next copy, Milos's rule that
Hammerspoon alone works as before. And the Control and Option keys are not claimed by the app:
their descriptors say `inApp` and the bridge sends each press to the running app, as a served open
key is sent. Rejected: claiming them through `AppKeyDefaults`, which holds leader keys with no
modifiers of their own and would need a new kind of default for two keys the bridge already
carries; and a list of the app's actions in `host/bridge`, which the dry gate refuses since a host
may not name a plugin, so the plugin says it on its descriptors.

The shadow ran from 10:35 to 12:02, 88 copies: 64 same, 15 missing, 4 skipped, 4 nothing, 1
differs. Every missing one was a Universal Clipboard copy, a file in
`group.com.apple.coreservices.useractivityd/shared-pasteboard` the app may open and Hammerspoon
may not, so the app would have kept a file the spool soon deletes where Hammerspoon kept the image.
Both readers now count the spool unreadable and keep the image. The skipped ones were the app's own
marked writes in the 6.5e trial and the differs one that trial's restored screenshot. Of the
nothing lines three were changes Hammerspoon stored nothing for either, and one, at 10:55:07, an
image Hammerspoon stored as Image 858x178 that the app read as nothing, two changes landing in one
poll. Left to watch rather than chased, since it is one case in 88.

**2026-12-04 15:12, 6.5f tried by Claude.** Milos asked Claude to run the trial. A copy in
TextEdit went in once under the app, a screenshot as its image, Ctrl+Opt C pressed through
Hammerspoon started and grew an entry, Ctrl+Opt V walked the history with the clipboard kept,
Manage History opened on the slice page, and with Olm.app quit Hammerspoon recorded the next copy
and Hyper X opened the Lua list, with no reload. Two findings. A press after an image in a walk
lands at the start of a TextEdit document or not at all, because TextEdit turns an autosaved rtf
into rtfd when a picture arrives and puts the caret back at zero; the Lua engine does the same, so
it is TextEdit's and not a loss. And the app's Manage History bar says Paste on Return, where the
Lua page's live label says Delete, a gap left by 6.5d and not yet closed. The iPhone copy needs a
phone and stays with the fixture. The history was written back from a copy taken first and the
clipboard restored marked.

**2026-12-04 15:24, the Manage History bar closed.** Milos asked for the fix with the commit. The
stage now asks a level's source what Return is called, `label("insertSelected")` over an empty
pick, each time it reads that level's bar, on open, push and pop, and lays the word over the
share's. That is the question the actions pane already asked, so `ClipboardPrune`'s Delete now
reaches the bar too, and it is asked of the level rather than a row because the Lua live label is
the context's. Rejected: a `returnLabel` field on `Level`, a second answer to a question the
source already answered. Seen in the app, Delete on the page and Paste on the list.

**2026-12-04 16:15, 6.6 designed and 6.6a built, emoji.** Milos said go ahead with 6.6.
`docs/DESIGN-APP-EMOJI.md`. Three calls. The app reads the same `data.lua`, copied into the bundle,
with a reader of the generator's fixed line shape, held to Lua's own loader by a count and an FNV-1a
digest over every entry. Rejected: a JSON copy written beside it by `regenerate.sh`, two artifacts
of one dataset that drift, and reading the spoon's file at runtime, which ties Olm.app to where
Hammerspoon's files live. The pick memory moves from `hs.settings`' `emojiRecency` into
`~/.olm/data/emoji/recency.json`, read and written by both sides, as the clipboard's history is, so
a favourite survives the flip and the way back. Rejected: a memory per side, which splits one
person's habits at the flip. The facade's macos and custom backends are not carried, since the root
wires none and the key has only ever opened Olm's list, left for Milos's review with the clipboard's
reveal providers. 6.6a moved the pure half into `plugins/emoji/model.lua`, 287 recorded cases that
the dry gate replays and `EMModel` and `EMData` pass. `recent` now breaks a tie of score and tick by
the glyph's bytes on both sides, where the Lua left it to the sort.

**2026-12-04 16:45, 6.6b, the emoji pick memory in a file.** Milos said go ahead. The memory moved
from `hs.settings`' `emojiRecency` into `~/.olm/data/emoji/recency.json` through
`plugins/emoji/memory.lua`, read again when the file's time, size or inode moves, so a pick the app
makes once it serves emoji is seen here and never written over. The setting fills a missing file
once and is left in place, nothing here deleting what a person has, and stays the memory's home
where no storage is handed in. A file that will not read is moved aside, the workspaces and
clipboard stores' rule. Rejected: writing the file on every load whether or not it moved, which
would race the app's writes; and dropping the setting after the move, which would make the way back
before 6.6b lose the memory. On this machine two glyphs at tick 2 moved and match.

**2026-12-04 17:00, 6.6c, the emoji list in the app.** Milos said go ahead. `Emoji.swift` under
`olm://emoji`, the dataset copied into the bundle, Return pasting through `Paster` with the clipboard
put back, Copy the plain `copyText` write the history records, both as the Lua plugin does. Found on
the way: Swift's `String` equality is canonical equivalence, and `data.lua` holds six canonically
equal pairs, Å the letter and Å the Ångström sign among them, so a glyph dictionary keyed by String
listed 5642 rows where Lua lists 5648, and a memory keyed so would fold two picks into one and write
one back over the Lua side's two. Rows are keyed by bytes and the memory by `EMGlyph`, equal only to
the same bytes, read and written through `NSDictionary`. Rejected: dropping the pairs from the
dataset, which would lose a symbol Hammerspoon's list shows.

**2026-12-04 17:13, the 6.6c trial, first round.** Run by Claude with Milos's go-ahead, in a TextEdit
file in the scratchpad. The list opened with the two remembered glyphs first and the bar reading
Insert and Copy. Opened by a plain `open olm://emoji` the app came to the front and kept it after
hiding, so the paste landed nowhere; Hammerspoon opens these URLs in the background, and opened so
the glyph landed and the pick was remembered. Found: Return used the `paste` effect, the clipboard
list's batch paste, which leaves its entry on the clipboard by design, so the glyph stayed there,
marked, where the Lua plugin's `pasteText` puts the clipboard back. Fixed with a `pasteText` effect,
`Paster`'s single paste with a snapshot restored once it settles. Two genuine copies Milos made
meanwhile are in the history and were left there, the clipboard put back to the latest of them,
marked, and the pick memory to its state before the trial.

**2026-12-04 17:21, the 6.6c trial, second round.** Run by Claude with Milos's go-ahead, the list opened
in the background as Hammerspoon opens it. Return on pizza pasted 🍕 into TextEdit, the clipboard was
back to Milos's text once the paste settled, the history unchanged, and the pick remembered. Command and
Return on star put ⭐ on the clipboard unmarked, recorded by the history with TextEdit as its source,
the memory unchanged, and focus back on TextEdit. The guard stopped one attempt before its first key
when Milos was in another app. The ⭐ entry was taken out of the history, the clipboard put back marked
and the pick memory restored to its state before the trial.

**2026-12-04 17:27, 6.6d, emoji served by Olm.app.** Milos said proceed. `emoji` joined
`migration.toml`'s serves and the app's natives, kept in hosts as clipboard and workspaces are, the
generic key path, `runsItself` and the bridge's served key, needing no emoji of its own. Taking it
out of serves and restarting the app is the way back. Refreshing the goldens also recorded 6.5f's
clipboard `inApp` flags into seven key fixtures, left unrecorded by that commit, which the dry
gate's replay had tolerated.

**2026-12-04 17:43, 6.6d tried by Claude.** Milos asked Claude to run it, in the scratchpad's TextEdit
file. Hyper and J, posted as the four modifiers kanata sends, opened Olm.app's list with TextEdit
still in front. Return on heart pasted ❤️ with the clipboard back and marked, the history unchanged
and the pick remembered. Command and Return on check put ✔️ on the clipboard unmarked, recorded from
TextEdit, the memory unchanged. In the launcher `e smile` handed over in place to the app's list,
the share's handOvers naming emoji for e, em and emoji, and choosing the Emoji & Symbol Picker row
opened it in place with ❤️ leading. One slip of the driver's own: Return on "symbol" chose SF Symbols,
ranked first, and launched it, quit again at once. The ✔️ entry, the clipboard and the pick memory
were put back.

**2026-12-04 18:14, 6.8 designed and 6.8a built, input sources.** Milos asked Claude to do what moves
Olm.app toward standing alone, so after committing 6.6c and 6.6d as one commit, their hunks being
interleaved in the same files, Claude took the next open step, 6.7 having been done on 2026-11-29.
`docs/DESIGN-APP-INPUT-SOURCES.md`: the app reads and switches through Text Input Sources, the calls
`hs.keycodes` makes, and the recency order moves into one file both sides read, through a file store
added to `lib/recency` so the next plugin takes the same door. Rejected: an order per side, which
would make the Globe key step to a different source across the flip, and asking macOS for the
order, which keeps none. 6.8a moved the list and rows into `plugins/inputsources/model.lua` and
recorded `lib/recency`'s order straight from the lib, 11 cases passed by `ISModel` and `ISRecency`.

**2026-12-04 22:40, 6.8b to 6.8d built and tried, input sources served by Olm.app.** Milos said to proceed
toward the goal, and the commit of 6.8a was refused without their explicit word, so 6.8a to 6.8d
wait uncommitted for it. 6.8b gave `lib/recency` a file store a plugin opts into from its
manifest, `needs.lib.recency.file = true`, the order read again when the file moves and a touch
reading first. 6.8c is the app's list over Text Input Sources and `ISOrderFile`. 6.8d served it.
One call made here: the Globe key stays Hammerspoon's to hear, since the app runs no key without a
leader yet and binding Globe on both sides would count each press twice, so the hosted cycle's URL
is routed to the app's own list for a served tool. Rejected for now: the app binding Globe itself,
which waits for the keys work to hand plain keys over. The trial: one Globe press, Previous from
its launcher row with the toast, and `kb ` handed over, the layout and the order put back. The
first captures missed the toast and read as a gap until a series of captures showed it.

**2026-12-04 23:41, 6.9 designed and 6.9a built, text case.** Milos said to commit 6.8 one commit a
step and go ahead with 6.9. `docs/DESIGN-APP-TEXT-CASE.md`: the app ports the twelve cases byte for
byte, ASCII as Lua's patterns are, rather than recasing more than Hammerspoon does, so a case
answers the same on both sides of the flip. The selection is read through the covered app's own
accessibility element as `lib/paste.lua` does, and by Command C only where the panel is not yet up,
the launcher scope previewing the sample phrase as the Lua scope does. The order takes the file
store input sources opened. Rejected: Unicode recasing in the port, which would split behaviour at
the flip, and a second copy of the recency twin, `ISRecency` and `ISOrderFile` moving into OlmKit
in 6.9b instead. One change to the Lua in 6.9a: the preview cut 80 bytes wherever they fell, which
could split a character, and a Swift string built from such bytes shows a replacement character, so
both sides now move the cut back to the character's start.

**2026-12-05 00:19, 6.9b built, text case's order in a file.** Milos said to commit 6.9a and go
ahead with 6.9b. Text case opted into the file store, its setting empty on this machine, so nothing
was carried. The app's twin of `lib/recency`, built for input sources alone in 6.8c, moved into
OlmKit as `Recency` and `RecencyFile` with the list's name passed in for its log lines, rather than
text case taking a second copy or reaching into the input sources target. Rejected: a typealias
keeping the old names, which would leave two names for one thing.

**2026-12-05 08:35, 6.9c built, text case's list in the app.** Milos said to commit 6.9b and go
ahead with 6.9c. The stage starts the panel before it asks a list for its level, so a Command C
in `open` would come after the list is up. So `olm://textCase` calls the list's `enter()` before
`stage.open`, the Lua enter, and a hand over from the launcher reads through accessibility alone,
the Lua scope. The launcher row's subtitle was the words Hammerspoon read when it last wrote the
share, so it could say "no text selected" over a selection. The share now carries `live`, the words
around a live detail, and the app's launcher reads the detail itself once an open. Rejected: the app
recognising the two known detail sentences inside the share's subtitle and swapping them, which
would tie the launcher to one plugin's wording; and passing the stage's state into the plugin to
tell the two opens apart, which a plugin may not see.

**2026-12-05 09:07, 6.9c tried.** Milos said to run the trial. The first open, by a plain `open` from a terminal,
showed No text selected over a real selection, since `open` brings Olm.app forward and the read
asked Olm itself. host/bridge opens with `open -g`, which the trial then used, and the rows came up
right. The same look found that host/bridge names the URL by the identity lowercased,
`olm://textcase`, which the route matched only as `textCase`, so the route compares the host in any
case now. Paste, clipboard, history and the live launcher subtitle behaved as designed.

**2026-12-05 09:16, 6.9d built, text case served by Olm.app.** Milos said to commit 6.9c and go ahead with 6.9d.
`textCase` joined `serves` and the app's natives. The app had named the list `textCase`, the plugin's
identity, but every list of its own is named lowercased and host/bridge's native push lowercases the
identity, so a hand over would have found no source. The list is `textcase` in the app now, and its
order file keeps Hammerspoon's folder, `textCase`. Rejected: looking the natives up without regard
to case, which would leave one list named two ways.

**2026-12-05 09:37, 6.9d tried, text case done.** Milos said to run the trial. `tc ` in the app's launcher and
the launcher's Text Case row both became the app's own list over the selection read through
accessibility, Return pasted the case with the clipboard and history unchanged, and the case used
led the next open.

**2026-12-05 09:55, 6.11 built, System Settings' work in Olm.app.** Milos said to proceed after 6.9. Opening a
pane, a pane key's toggle and Search Settings run in the app, handed over by a new `runInApp` on the
bridge with the pane's url, while `serves` names `systemsettings` and the app runs. The pane catalog,
the launcher rows and the keys stay Hammerspoon's until the launcher's choosing moves, as 6.2 left the
app rows. Rejected: the pane actions marked `inApp`, since `servesAction` carries only an action's
name and the app would need its own copy of the catalog to find a pane's url. The first dry run's
`swiftpane` failed once and passed three runs alone after, code this step does not touch.

**2026-12-05 10:02, 6.11 tried.** Milos said to run the trial. A pane row opened its pane, Hyper and comma went to
General, hid it on the second press and brought it back on the third, and Search Settings focused
the search field, every one through the app, a probe through `appRun` answering true and reaching
the app. The trial script's guard refuses a key unless an Olm list is in front, so the pane keys were
posted directly, over System Settings.

**2026-12-05 11:38, 7.1 designed and 7.1a built, display profiles.** Milos said to do what comes next, which
after 6.11 is stage 7, display profiles first. `docs/DESIGN-APP-DISPLAY-PROFILES.md`:
- **One applier:** only one side applies, the side that serves `displayProfiles`. Hammerspoon's
  engine keeps its watcher and stands aside through `appServes`, the clipboard's rule.
- **Reads:** the app reads the attached displays through Core Graphics.
- **Apply:** still runs displayplacer, with the profile's specs as arguments and never through a
  shell.
- **Store:** the captured store stays the file Hammerspoon writes, and whether it moves before stage
  8.8 is left to Milos.

7.1a moved the reads, the match, the argument split, the name check and the rows into
`plugins/displayprofiles/model.lua`, recorded in 112 cases and passed by `DPModel`. Hammerspoon was
reloaded on it with a clean console. The first recording used this Mac's own display ids, and they
were replaced by invented ones before anything was committed.

Rejected, both on 2026-12-05:
- **Applying through Core Graphics' display configuration.** Rotation and enabling a display are
  not public API, so the app would lose a feature or carry private API.
- **Running a profile's command through a shell, as the Lua does.** The app splits it with `args`,
  which refuses anything a shell would read as more than one displayplacer run.

**2026-12-05 11:58, display profiles' store moved into Olm's config folder.** Milos said to move it now
rather than at 8.8.
- **New home:** `~/.config/olm/displayProfiles.json`, shipped by the `dotfiles/olm` package as `{}`
  and linked by stow. The root's `storePath` now names Olm's config folder, which `lib/config.lua`
  hands it as `policy.config.dir`, so Olm.app reads the file without reaching into
  `~/.hammerspoon`.
- **Writes:** `store.lua` writes to the file the link names, so a capture stays tracked. Hammerspoon
  does not watch that folder, so the reload exception the store needed in `~/.hammerspoon/config`
  is no longer needed.
- **Checked live:**
  - The plugin was handed the new path.
  - A throwaway capture through the plugin's own api reached the tracked file with the link intact
    and was the profile in use.
  - Delete took it out, and the file was put back to `{}`.
- **Golden:** `config-golden.lua` now writes the config folder itself as `<config>`, so the golden
  names no machine's path.
- **Nothing moved:** no profile had been captured anywhere.

Rejected: keeping the file in `~/.hammerspoon/config` until 8.8. That would have had the app read
Hammerspoon's folder in 7.1c, and it would have meant two moves.

**2026-12-05 12:10, 7.1b built, the display reads in shadow.** Milos said to proceed as Claude sees fit.
- **The reads:** Olm.app reads the attached displays through Core Graphics, the UUID of each online
  display and `s` with its serial number. It logs them beside a parse of `displayplacer list` at
  launch and after each settled screen change, to `~/.olm/log/shadow-displays.jsonl`.
- **Results so far:**
  - `olm-fixtures` compared the two on this Mac and they agreed.
  - The installed app's first read at launch was `same`, 1 ms against displayplacer's 21.
  - A dock or an undock has not been read yet. The log has it when one happens, and nothing waits
    on it.
- **When it runs:** the shadow starts whether or not the app serves the tool, since it applies
  nothing.

Rejected: changing a display's resolution to set off a screen change for the log, which would
drive the screen for a reading that comes on its own with the next dock.

**2026-12-05 13:41, 7.1c built, Display Profiles' list, store and engine in the app.** Milos said to
proceed with the best decisions and to improve what turns up along the way.
- **The list:** `olm://displayprofiles` opens it, with Capture, Rename and Displays as levels and
  Delete behind a confirm. It is not among the launcher's natives yet, which is the flip.
- **The engine:** matches on the Core Graphics read and runs displayplacer with arguments. Until
  `serves` names the tool it applies nothing and says which profile it would have applied. Return on
  the profile in force applies it from the list, since a person asked and the arrangement is the
  one already in force.
- **The watch:** one `DPWatch` serves the engine, the shadow and a list on screen. The shadow's own
  observer is gone.
- **Two faults found in the Lua while porting, fixed on both sides:**
  - **Store:** an unreadable profiles file read as empty, so the next capture would have replaced
    every profile in it. Now the write is refused.
  - **Engine:** a failed displayplacer run was remembered as applied, so no later screen change
    retried it. Now it is forgotten.
- **Checked:** 45 `olm-fixtures` checks over a stand-in Mac. The dry gate, units and dependencies
  pass. Hammerspoon reloaded clean. Olm.app was reinstalled and logged its launch read.

Rejected: caching the attached displays in the app, as the Lua engine caches displayplacer's
answer. The Core Graphics read takes a millisecond, so a cache would only add a way to go stale.

**2026-12-05 13:54, 7.1d built, Display Profiles served by Olm.app.** Milos said to verify and go on.
- **The screen check before it:** the app's list opened under `olm://displayprofiles`, showing the
  pinned Capture row, since this Mac has no profile. The guarded drive into Capture stopped before
  its first key, because Milos was clicking in another window and the list had closed. Nothing was
  typed, and Claude drove no further while Milos was at the machine. The fixtures cover the levels.
- **The flip:**
  - `displayProfiles` joined `serves` and the app's natives.
  - Hammerspoon's engine asks `appServes` at each reconcile and runs nothing while the app serves
    the tool.
  - Each side forgets its last apply while the other applies, so a hand-back applies whatever
    matches rather than skipping a profile it remembers.
- **Checked live:** the bridge answers that the app serves the tool, and Hammerspoon's console says
  it stands aside. A new unit case pins the stand-aside, and `config.golden` gained `serves`' new
  entry.
- **Still open:** an apply after a real dock. It waits for Milos's trial at a desk with a monitor.

Rejected: quitting Olm.app to watch the hand-back live, which would take Milos's running app away
mid-session for a path the unit case and the fixtures already pin.

**2026-12-05 14:09, Tmux sessions skipped, VPN designed and 7.3a built.** Milos said Tmux sessions is
deliberately skipped, so stage 7 goes on with VPN.
- **Tmux sessions:** stays Hammerspoon's, hosted in the app's launcher as it is now, and is not
  ported. The plan marks it skipped rather than open, so it is never taken for a step left behind.
- **VPN's design:** `docs/DESIGN-APP-VPN.md`. Nothing is dropped. The order, the provider choice and
  the per-backend target move out of `hs.settings` into `~/.olm/data/vpn/`. The CLIs run with
  arguments and a five second limit. The list keeps no background watch, so the flip needs no
  stand-aside.
- **7.3a, the pure half:** moved into `plugins/vpn/model.lua`, which the plugin's files call.
  - 123 cases are recorded over text shaped like each CLI's, with every host invented.
  - The dry gate replays them and `app/Plugins/Vpn/Model.swift` passes them in `olm-fixtures`.
  - The live list reads as before, a waiting row and then the places.

Rejected: porting the Lua patterns to Swift regular expressions. Lua's `.-` and its greedy classes
backtrack in their own order, and a regex engine's answer differs on the edges the fixture holds,
such as the Location value crossing a line break. So each pattern is a small byte reader that gives
Lua's match.

**2026-12-05 16:00, VPN 7.3b, the state in files.** The provider choice and the last place per backend moved
into `~/.olm/data/vpn/state.json`, and the order of places into `recency.json` beside it.
- **The store:** `plugins/vpn/state.lua`, on the emoji memory's rules.
  - It reads the file again when the file's time, size or inode moved.
  - It fills a missing file once from `olm.vpn.provider` and `olm.vpn.target`, leaving both
    settings in place.
  - It moves a bad file aside, and keeps the state in the settings where no storage is handed in.
- **The shape:** the model's, so the app reads the file by the same rule. 30 more fixture cases,
  which `VPModel` passes.
- **A correction made while porting:** the first `stateFrom` kept each target table as it was
  read. The typed Swift port would have dropped unknown or non-text fields, so a file written by
  one side could have read differently on the other. Each target now keeps only its three text
  fields on both sides.
- **The order:** the recency service's `file = true`, the shared lib's own move.
- **Checked live:** this Mac's settings and order were empty, so the first load wrote no file and
  the list reads as before. `test/cases/vpn-state.lua` pins the seed, the other side's atomic
  write and the move aside, 17 checks.

Noted, not done: the stamped file store is now written three times, the emoji memory, the recency
service's file mode and this one. One shared store under `lib/` would hold the rule once. It is
left for a step of its own, since folding the other two in touches emoji, input sources and text
case, all already flipped and tried, and it changes no behaviour this step needs.

**2026-12-05 18:14, VPN 7.3c, the list in the app.** `app/Plugins/Vpn/Vpn.swift` under `olm://vpn`,
`Cli.swift` for the runs and `Store.swift` for `state.json`, the rows all `VPModel`'s.
- **Disabled rows are dimmed, not inert.** The app's inert row offers no actions pane, and the Lua
  list lets Provider be switched from any row, the missing tool row included, which is that row's
  way out. A dimmed row is drawn the same, chosen by nothing, and keeps its actions pane.
- **The target is decided once the read is whole.** The Lua sets it as the selection lands and
  fills it from the recency rung when the places land after. Here all three answers are in first,
  so the recency rung always ranks the places just read rather than the last open's.
- **The app never fills a missing `state.json`.** Only the Lua side may read the two old settings,
  and its first load after 7.3b already moved any that were set. A missing file is read as nothing
  chosen and written by the first choice.
- **Checked:** 56 checks in `olm-fixtures` over stand-in CLIs, the dry gate, the unit cases, the
  build and the dependency check, and the app reinstalled. Nothing opens it yet but its URL, so the
  live list waits for 7.3d's trial.

Found, not caused here: `test/swiftpane.sh`'s "a closing floating pane shrinks toward its group"
fails about one run in three on an unchanged checkout, a timing check under load. The dry gate
passed on the rerun. Worth giving that check more room as a step of its own.

**2026-12-05 18:46, VPN 7.3d, the flip.** `vpn` joined `migration.toml`'s `serves` and the app's
natives, so its key, its launcher row, `v` and `vpn` open the app's list. Like Text Case's, the flip
is `serves` alone, since the list keeps no watch and nothing on Hammerspoon's side has to stand aside.
- **Checked:** the dry gate but the swiftpane flake below, the unit cases, the build and the
  dependency check. `config.golden` gained `serves[11] = "vpn"` and nothing else. After the reload
  Hammerspoon's console says the VPN key opens Olm.app.
- **Waiting on Milos's trial:** connect to a place, disconnect, and switch the provider.

The swiftpane flake noted at 7.3c failed twice in a row in the full gate here and one run in three
alone, on files this step does not touch. It is getting in the way of a clean gate and should be
the next small fix.

**2026-12-05 18:54, VPN 7.3d tried, and the choice marks in the app.** Milos asked Claude to run
the trial. Over the real Mullvad CLI the app's list connected to Gothenburg, followed it on the next
open, disconnected, listed Provider, and took over `vpn ` in the launcher. Hammerspoon's list read
no place the whole time, and its store read the app's `state.json` and `recency.json` as written.
Mullvad's selection went back to `city chi, us` and the trial's files were removed.
- **Found:** the actions pane drew the provider in use with the play icon. The app's stage drew a
  choice's own icon only. The Lua pane's marks, a filled ring on the choice in force, an empty ring
  on a choice with no picture and the checkbox pair on a switch, reached the app only on choices
  the bridge had already stamped, so every list of the app's own lost them.
- **Fixed in the rule:** `Choice.marked` in OlmKit is the Lua pane's rule, and the stage draws it for
  every choice. A bridged choice arrives marked and is given the same mark again. Three checks in
  `olm-fixtures`.
- **The swiftpane flake** failed the gate twice more today and stops it before the fixtures run, so
  a red gate hides whether anything else broke.

**2026-12-05 19:05, the swiftpane flake, a wrong belief corrected.** At 7.3c and 7.3d this log
called "a closing floating pane shrinks toward its group" a timing check that ran past its close
under load. That was wrong. Lengthening the close made it fail every run, which showed the other
direction: the mask starts past the pane's edges by the room its shadow takes and shrinks inward,
so an early look finds it still wider than the pane. The check compared it with the pane's width
and passed only when the close had already gone far enough. It now compares the mask with where the
close started it, the pane still shown, over a one second close, and waits for the hide by
condition. Six runs alone and two full dry gates passed.

Corrected 2026-12-05 19:53: the entry above was written at 19:52, not 19:05 as its heading says.

**2026-12-06 09:42, Wi-Fi 7.4a, the pure half.** Milos said proceed after the design. The grant
question does not touch this step, so it was built first. `plugins/wifi/model.lua` holds every rule
that decides a row or reads an answer, `init.lua` calls it, and `app/Plugins/Wifi/Model.swift` passes
the 93 recorded cases. One behaviour changed on purpose: the Lua sorted networks of one signal in the
order `pairs` gave, so two such networks could swap between opens, and they now list by name.

**2026-12-06 09:51, Wi-Fi 7.4b, Olm.app's own Location Services grant.** Milos asked why the grant
is needed and then took it. macOS treats a Wi-Fi network's name as location and hands it only to an
app holding Location Services, so without its own grant the app's list could name no network, and
asking Hammerspoon for names would make the app depend on it.
- **A change from the design:** the app reads its grant from Core Location, not from withheld names.
  The design followed the Lua, whose `hs.location` answers undefined in a fresh process. The app holds
  one `CLLocationManager` for its life. This is to be confirmed once the grant is given.
- **Rejected:** asking at launch. The prompt comes from the Permissions page or the Wi-Fi list, when
  a person asks.

**2026-12-06 11:09, Wi-Fi 7.4d, the flip and a first trial.** Milos gave the grant, and the app read
it from Core Location at once, which settles 7.4b's changed belief. `wifi` joined `serves`. Claude's
trial showed the names and a working Disconnect. The rejoin is not settled.
- **Finding, the trial's own fault:** reading the network through `hs` from a backgrounded call that
  is killed after three seconds gave a wrong answer once. The fallback join then ran while a join
  was already under way, so the run cannot say whose join brought the network back. A trial that
  takes the network away should read it with one call per step and wait for an answer, never a
  kill race.
- **Rejected for the trial:** a second network to join. None other was saved in range, and an
  unknown one would need a password Claude does not have.

**2026-12-06 17:12, Wi-Fi's first open lists macOS's last scan.** Milos found the app's list slow on its first
open. A cold scan measured 3.4 s, so the app now fills that open from CoreWLAN's
`cachedScanResults()` and reads the saved networks before answering. Hammerspoon has no such API
and needs none, since it keeps its sightings across days. That is a gain in the app, not a loss in
the Lua.
- **Finding, a trial's own fault again:** `ipconfig getsummary` answers the joined network as the
  literal `<redacted>` to a process without Location Services, and `networksetup
  -getairportnetwork` says not associated. So a trial reads association from the link rate,
  which needs no grant, and never from a name.

**2026-12-06 17:16, Wi-Fi rejoin of a saved network fails on macOS 27, in both lists.** Claude's trial disconnected
from a saved network through the app's list, macOS did not rejoin on its own, and choosing the
network again ran `networksetup -setairportnetwork en0 <name>` with no password. airportd refused
it at once: "Missing password for upper auth 4096", -3900. The Lua list runs the same command, so
this is not a regression of the flip, and the feature was already lost in Hammerspoon on this
macOS. The Mac was offline for about two minutes, and macOS rejoined on its own. Two more trial
findings:
- In an earlier round macOS joined the other saved network 0.3 s after the app's disconnect, so a
  disconnect alone proves nothing about a rejoin.
- A trial's backup join must keep the name in a variable it never overwrites. This one reread it
  while offline, got an empty name, and its last join had no name.
- **Open:** how a saved WPA3 network joins with no prompt. Neither candidate is tried yet:
  CoreWLAN's `associate(to:password:)` with no password, or reading the saved password, which
  needs the System keychain. Each needs a disconnect, so Milos's go-ahead and a quiet moment.

**2026-12-06 17:26, Wi-Fi joins say Joining at once and let macOS finish a refused one.** This follows Milos's report
that choosing a network showed nothing until a password dialog appeared. The log showed macOS's
auto-join completing each refused join 0.3 to 0.6 s later, so a dialog asked for a password macOS
already had. The app now says Joining on the toast, and gives macOS 4 s before asking.
- **Rejected for now: joining through CoreWLAN's `associate(to:password:)` with no password.** A
  probe without the Location grant was refused with the same -3900, so it was not built. With the
  grant it may differ, and it is untried.
- The Lua list keeps the old behaviour. Olm.app gains here, and no feature is lost.

**2026-12-06 17:54, Wi-Fi's password dialog comes forward, and joins go through CoreWLAN.** Claude's
trial found the dialog behind the app in front. `NSApp.activate(ignoringOtherApps:)` from an app
behind does nothing on macOS 27. The dialog now takes key as a nonactivating panel, as the list
does. A join of a network a scan kept goes through CoreWLAN and answers in about a second, against
networksetup's 4 to 6 s scan first. The earlier rejection of CoreWLAN joining is corrected: the probe
was refused for want of a name, and inside the app it behaves as networksetup does, minus the scan.
- **Measured:** a saved WPA3 network still cannot join without its password from an app on macOS 27.
  Auto-join prefers one network and joins only that one, so a switch to the other asks for the
  password, now within about 2 s.

**2026-12-06 18:30, Wi-Fi's list stays up while a network joins.** Milos's call: closing at once and waiting in
silence read as broken. The chosen row turns a spinner and says Joining until the join ends, and a
row's `busy` is a shared part of OlmKit and the swift list rather than Wi-Fi's own drawing.

**2026-12-06 18:49, NSAlert's runModal resets its window level.** Measured with a probe: a level set before
`runModal` reads 8, the modal panel level, inside the session, and a level set inside it holds. So
Wi-Fi's password dialog sets its level, one above the list's pop up menu level, once the session
runs. A level set beforehand, tried first, left the dialog under the list, as Milos saw.

**2026-12-06 21:14, Olm.app keeps typed Wi-Fi passwords and shows everything it keeps.** Milos's
call. Control Center's signature carries the private Wi-Fi entitlements an app would need to join with
the password macOS saved, so Olm keeps its own copy of a password typed into its dialog in the login
keychain, one labelled item per network, used next time. Each core plugin now declares what it keeps
as `Stored`. Olm Settings shows those items on the plugin's page and on a new Data page, together with
anything under `~/.olm` that nothing declares, and Remove All asks for a typed phrase,
docs/DESIGN-APP-STORAGE.md.
- **Rejected: reading the saved password from the System keychain.** macOS asks for an admin password
  on every read, which is worse than typing the Wi-Fi password.
- **Rejected: pressing the menu bar's own Wi-Fi row through Accessibility.** The menu flashes open,
  and it breaks when Apple changes the menu.
- **Changed from what was proposed:** a source scan that matched every path in code to a declaration
  was planned, but paths are composed across files, so the check would have guessed. In its place:
  - the Data page lists every entry under `~/.olm` that no declaration covers, so nothing goes unseen
    even when a declaration drifts;
  - the fixtures check that no item holds another's. That check found Olm's logs folder holding menu
    search's timings file.
- **Rejected: an `olm uninstall` command.** Milos's call: Remove All in Settings is enough.

**2026-12-06 21:50, Wi-Fi's list waits for macOS to name a joined network, and says Joined only when closed.**
Milos reported that the list showed the old network until reopened. A join answers before the
interface reports the new network, and the list stopped redrawing between the two. The joined row now
keeps turning until the interface names the network, up to five seconds. The Joined toast follows the
Joining rule: it is said only while the list is closed, since the row says it otherwise.

**2026-12-06 22:05, Audio Devices and Volume ported to Olm.app and flipped, step 7.5.** Neither list
keeps state or runs a watch, so the pure half, the lists and the flip landed as one step, 7.5a to
7.5c, `docs/DESIGN-APP-AUDIO.md`. CoreAudio is read directly, behind `AUSystem`: a device counts as
an output or an input when it has streams in that scope, and the level is the virtual main volume
where the device has one, as `hs.audiodevice` reads them. Two changes, both in the shared model:
devices of one name sort by uid, and the row for no output device reads No output device. The
launcher scope differs in one way. The Lua scope switched and closed, and the app's list stays up
after a switch wherever it is opened, as the Lua's own list did. Milos's trial is next.

**2026-12-06 22:15, Audio and volume tried and done.** Driven by Claude at Milos's word through the app's
own lists with guarded keys, each result read back from `hs.audiodevice`: the order and rings, an
input switched and back with the list kept up, a level set, mute, unmute and an inert 140. 7.5 done.

**2026-12-06 22:19, the Dock page ported to Olm.app and flipped, step 7.6.** `docs/DESIGN-APP-DOCK.md`.
The app reads and writes the Dock's preferences through CFPreferences. It tells the running Dock about
a hiding change through System Events, as the Lua does, which costs Olm.app one Automation prompt for
System Events. Where macOS refuses that, the app restarts the Dock so the change still shows. The delay
always restarts the Dock, as before.

Rejected, both on 2026-12-06:
- **CoreDock's private functions**, which need no grant. The app carries no private API, as decided
  for display profiles.
- **Restarting the Dock for hiding too.** It needs no grant but flickers on every change.

**2026-12-06 23:31, the Dock page tried and done.** Driven by Claude at Milos's word through the app's
own list with guarded keys. The delay row set 0 and cleared it, restarting the Dock each time. The first
hiding press raised the Automation prompt for System Events, which Milos allowed. After that, hiding
went on, off and on, each change taken by the running Dock at once with no restart, read back through
`defaults` and System Events' own live value. 7.6 done, Speed test next.

**2026-12-06 23:48, Speed Test designed, step 7.7, and its pure half built, 7.7a.** `docs/DESIGN-APP-SPEEDTEST.md`.
The app's preview pane had no graphs, so the model now describes each of the pane's four views as a
page, plain data, which `pane-nodes.lua` turns into kit nodes and the app will draw through a new
`Preview.Page`. The pane's unit case passed unchanged, so Hammerspoon's pane draws as before. Two
changes in the shared model: a tie among the tool's counted facts, and among runs or networks of one
moment, is settled by name, where Lua's table order settled it, so both sides agree. The note about a
made-up network name names the app lacking Location Services rather than always Hammerspoon.

Rejected, on 2026-12-06:
- **A layout for Speed Test alone**, as Clipboard History's sheet is. A page of headings, figures,
  curves and bars is general, so the next port with graphs draws through it too.
- **Drawing the Lua pane through the bridge**, as step 3.3d did. The app has to run Speed Test with
  Hammerspoon switched off.

**2026-12-07 00:04, Speed Test's list built in Olm.app, 7.7b.** The pane gained a page, `Preview.Page` in
OlmKit, sections of headings, figures, lines, curves and bars, drawn by `PanePainter` with two new
items, a stroked line and a symbol drawn as a glyph of the text beside it. The kit's stroke widths
now reach the app with the pane tokens. The run is held on the list's actor so it outlives the list,
and the tool runs under `script` with a piped input, checked to give 19 live readings in five seconds.

Rejected, on 2026-12-07:
- **A layout of Speed Test's own in the painter**, as Clipboard History's sheet is. The page carries
  no Speed Test word, so the next list with graphs draws through it.
- **Drawing the arrows as pictures**, as the Lua pane does through the icon engine. A symbol beside
  text is a glyph of that text, the look's rule since 2026-11-19.

**2026-12-07 00:09, Speed Test flipped to Olm.app, 7.7c.** `speedtest` joined `serves`, so its launcher row, st
and speed open the app's list. One run taken through it by Claude landed in the shared history file
beside the ten Hammerspoon had kept, and both the live page and the trend drew in the app's pane.
Taking it out of `serves` and restarting the app is the way back.

**2026-12-07 00:24, Speed Test tried and done.** Milos tried the app's list and it works. Processes is next.

**2026-12-07 00:46, Processes designed, 7.8a built.** `docs/DESIGN-APP-PROCESSES.md`. The pure half is `plugins/processes/model.lua`, 179 cases passed by the Swift port. Two changes so both sides agree: each source walks its pids in order, and a merge tie of one tier, start and title is settled by key. The two process sources now share one group stop. The tinted Nerd Font glyphs are the one open question before 7.8b: a glyph icon kind in OlmKit is recommended over SF Symbols, which would lose the framework marks.

**2026-12-07 00:48, Processes' icons in the app.** Milos chose a glyph icon kind in OlmKit: the glyph, a tint for each half, drawn in the Nerd Font, emoji where none is installed, held to a rule and a check rather than left a one off. SF Symbols alone was turned down, since the framework marks would be lost.

**2026-12-07 01:06, Processes 7.8b, the list in the app.** `docs/DESIGN-APP-PROCESSES.md`. The glyph icon is `Icon.glyph` in OlmKit, drawn by the stage as `icons.lua` draws it and refused by `test/drygate-glyph.lua` in any Swift file outside the lists it declares, Local Servers the only one. A preview may say `live`, so the stage keeps asking for it with no spinner, which the sampler needed. The page gained `spark`, `code` and `rest`, the last cutting the tree to the room left in the painter, so no list measures its own pane. VPN's process runner moved into OlmKit as `Tool.run`, one copy for both. One wording changes: a failed signal says the system's reason where the Lua said what `kill` printed, since the app signals with Darwin's `kill` and `killpg` rather than running a command.

**2026-12-07 01:16, Processes 7.8c, the flip.** `processes` joined `migration.toml`'s serves and the app's natives, its policy read from `processes.toml`, a stop's outcome said on Hammerspoon's toast through the bridge, as Wi-Fi says its own. Taking it out of serves and restarting the app is the way back.

**2026-12-07 09:30, the app's actions pane read from the list's manifest, and a test that wrote the real run folder.** Milos tried Local Servers in the app and Hyper and O did nothing, and asked that a plugin declaring actions simply has them in Olm.app's core. A live round found the app opening the pane when sent the verb, and the bridge counting the list as up when opened by its link. The break was `serves.json`: `test/bridge.lua` configured bridges with no run folder, so the dry gate wrote `{"tools":["filesearch"]}` into the real `~/.olm/run`, and a list pushed over the app's launcher is told to Hammerspoon only when that file names it. Every served list but file search lost its Hyper keys after each dry gate run until the next reload, which looked like one plugin's fault each time. The test writes into a folder of its own, and a dry gate run was checked to leave `~/.olm/run` untouched. The stage now builds the actions pane from the source's manifest, wearing the share's row for each action, rather than filtering the share by the manifest, and logs a share row no action declares. `test/drygate-actions.lua` refuses a Lua list action its Swift twin does not declare under the method name a key sends; it found Local Servers' Rescan declared as refreshList where the share and the key send refresh. A verb for a list not up and a pushed list `serves.json` leaves out are each logged once. Moving the list keys into the app itself stays stage 8's.

**2026-12-07 09:58, Processes done.** Milos tried Local Servers in the app after the serves.json fix and said it works, Hyper and O opening the actions pane and the list keys reaching the list. Obsidian is next in stage 7.

**2026-12-07 10:04, Obsidian 7.9a, the pure half.** `docs/DESIGN-APP-OBSIDIAN.md`. `plugins/obsidian/model.lua` holds everything between the reads and the URL sent, and `init.lua` keeps the registry read, the walk, the recency instance and the launch. The remembered notes reach the model as a plain map from key to place, built from the instance's `rankOf`, so the app can hand it the same map from `recency.json`. One change, two vaults of one name and openness, and two notes of one time and path, settled by id where Lua's sort left them unordered. The live plugin listed the same 391 notes across 2 vaults after the change.

**2026-12-07 10:14, Obsidian 7.9b, the order in a file and the list in the app.** The remembered notes move to `~/.olm/data/obsidian/recency.json` through `needs.lib.recency.file`, nothing to carry from the setting here. The app's list walks the vaults with `stat`, following links as the Lua does but walking a folder reached twice once, since the Lua walk would loop on a link cycle. A stale scan answers pending and owes its rows, so they land even when the scan finishes before the stage asks for them, a race `olm-fixtures` caught on the first run.

**2026-12-07 10:31, Obsidian 7.9c, the flip.** `obsidian` joins `migration.toml`'s `serves` and the app's natives, so its launcher row, `ob` and `obsidian` open the app's list. Taking it out of `serves` and restarting the app is the way back. `config.golden` moved by the one serves line.

**2026-12-07 10:46, Obsidian done.** Milos tried the app's list and found it working. Browser tabs is next.

**2026-12-07 10:59, Browser tabs designed, 7.10a built.** `docs/DESIGN-APP-BROWSERTABS.md` lists everything the Lua does, all of it kept, with one wording change, a refused browser reading "Olm may not read" in the app since the grant is Olm.app's. The harness hooks and `explainOrder` stay with Hammerspoon's list, and the Swift probe helper is not carried, since the app can call `AEDeterminePermissionToAutomateTarget` in its own process. The pure half is `plugins/browsertabs/model.lua`, which the chooser, `init.lua`, the engine and `jxa.lua` now call, and the JXA moved out of Lua strings into `plugins/browsertabs/scripts/` so the app runs the same text. 110 cases passed by the Swift port. The live list read its tabs through the model after a reload.

**2026-12-07 11:06, Browser tabs 7.10b, the state in files.** The remembered tabs move to `~/.olm/data/browserTabs/recency.json` through `needs.lib.recency.file`, and the Browsers switches to `~/.olm/data/browserTabs/browsers.json` through a store beside the plugin, VPN's pattern, the old setting carried once and left in place. Neither held anything here, so no file was written. The list in the app, 7.10c, is next.

**2026-12-07 11:24, Browser tabs 7.10c, the list in the app.** `app/Plugins/BrowserTabs/`, the same JXA through `osascript` children so macOS asks Olm.app's grant, the permission in process with no helper, the window focused by its Accessibility number with the Lua's three fallbacks from `BTModel.windowFor` and its one repeated raise. The usage string now names the browsers. 29 checks over a stand-in. The flip is next, and macOS will ask once per browser whether Olm may control it, only from the Ask row.

**2026-12-07 11:30, Browser tabs 7.10d, the flip, and a belief corrected.** `browserTabs` joined `serves`, so Hyper and W, its launcher row, t and tabs open the app's list. Taking it out of `serves` and restarting the app is the way back. Corrected: the 10:59 and 11:21 entries said macOS asks Olm.app's grant only from the Ask row. The listing itself sends the Apple Event, so the first open that reads a browser macOS has not asked about raises the prompt, as it does for Hammerspoon's list, and the Ask row is the other way in. The design note says so now.

**2026-12-07 16:22, Olm Settings: Back and Forward, and each plugin's shortcuts on its page.** Milos asked where Browser Tabs went in Olm Settings. It had not gone: it is listed as Browser Tabs under Plugins, and its page held only its switch, as nearly every plugin's did. That led to the ask. A plugin says what it wants keys for, with a suggested key, and a person sees a clash and resolves it there. The declaring half already existed, `defaults.bindings` in each manifest, with `keymap.toml` over it and clashes said only in Hammerspoon's console. Now `lib/keymap.lua`'s `build` also answers `declared`, every global row before the person's keys, and the Swift port matches it. The root shares each plugin's list on its switch, and the plugin's page has a Shortcuts card. That card names the holder of a suggested key another action took and offers Record another or Remove. A recorded key another action holds is refused with its holder named. Keys go into the `keys` setting the Applications and Window Management pages already use. In the same change, at Milos's ask, the Back button that named its page became one glass capsule holding Back and Forward on every page, as System Settings draws it. It walks the places visited and answers Command [ and Command ]. Design rules 24 and 25.

Rejected, on 2026-12-07:

- **Writing a key recorded in the window into `keymap.toml`.** That file is written by hand. A key set in the window goes into the settings store with the rest of the window's values, travels with an export, and wins over the file at load, the way the leaders' keys already do.
- **Taking a recorded key from the action holding it, with a note.** The keymap would allow it, since a person's chord displaces a default. But the other action would lose its key without the person looking at it, which is the silent clash the ask was about. So the window refuses and names the holder.
- **Keeping the old Back next to the new arrows.** That is two ways back drawn side by side, so `BackButton` and `backBar` are gone. A page that is not a place keeps its leaving step through `leaves(to:)`.

**2026-12-07 16:42, Olm Settings: the page's title in the top bar, and the capsule made System Settings'.** On Milos's look at the capsule, each page's big picture and large title are gone. The title stands after Back and Forward in a top bar on the window's buttons' centre line, and the page's note sits at the bar's right. The line under a title stays on the page only where it says something, so the count of settings is dropped. The capsule is 36 points tall. An arrow under the pointer stands on a circle, and holding one opens a menu of the places that way, as Safari's does. Hover is kept on an object of its own so it redraws the capsule alone. Design rules 24 and 26.

Rejected, on 2026-12-07: a SwiftUI `Menu` with a primary action for the held arrow. Its label on macOS is drawn as the system's menu button, which drops the circle highlight, so the arrow is a view taking a click and a held press, and the menu is AppKit's own `NSMenu`.

**2026-12-07 17:31, Olm Settings: the held arrow's list drawn by Olm, a quarter second to open.** Milos found the menu under the capsule with no icons and almost no gap. The `NSMenu` items were given their section's symbol, and a test outside the app built the same image, but the menu drew none. The cause was not found. Milos asked for the list to be a small sidebar anyway, so it is `HistoryMenu` now: sidebar rows on a glass card, its own layer over the pane a related gap under the capsule, closed by Escape, a click outside or any move. The hold is 0.25 seconds, down from 0.4.

**2026-12-07 19:57, Screen Capture served by Olm.app, step 7.11.** Four actions and no list, so ported as the clipboard's Append Copy was: the descriptors say `inApp`, Hammerspoon still waits for the leader's release and then sends `olm://capture?do=<action>`, and the app runs the same chain of macshot, the macOS shortcuts and the `ocr` tool in `settings.toml`'s order, each backend read on every press. The shared pure half is `plugins/capture/model.lua`. `docs/DESIGN-APP-CAPTURE.md` has the parity list, nothing dropped.

Rejected, on 2026-12-07: `screencapture -i` for the native backend, which writes where it is told rather than where the person set screenshots to go and has no recording toolbar; and `NSWorkspace.open` for macshot's URLs, which brings macshot forward where `open -g` does not.

**2026-12-07 20:20, Screen Capture's OCR made Olm.app's own.** In Milos's trial of 7.11, Hyper and 2 asked for Screen Recording, because the `ocr` tool reads the screen and macOS asks the app that started it, now Olm.app. After the grant, a reopen and a second Allow it still did nothing, and nothing said why, since the chain logged only through NSLog and the tool's output was thrown away. The cause inside the tool was not found. Milos asked that OCR work wherever the plugin is installed, with nothing else to install, or at least say what is missing. So the app selects with macOS's own `screencapture -i`, reads the text with Vision and copies it, checks Screen Recording first and asks for it, and says every outcome on Olm's toast, the chain's lines kept in `~/.olm/log/capture.log`. Hammerspoon's chain keeps the `ocr` tool while the app is quit.

Rejected, on 2026-12-07: keeping the `ocr` tool in the app and only reporting its failures, which still asks a person to install a third party tool for what macOS does itself, against Milos's ask.


**2026-12-07 22:17, Screen Capture's OCR logs every step, and a quiet check reads the screen.** Milos tried the in-app OCR and it still did nothing. The macOS log showed the selection ran and saved its picture, but nothing reached the clipboard, and the app wrote no line, since the success and no text paths logged nothing. The Olm.app that was running had started before the Screen Recording grant. macOS applies the grant only once the app restarts, so the running app's grabs most likely held only the wallpaper, and Vision found no text. This was reasoned from the log, not measured, because the picture was deleted. Every step now logs, the last picture is kept in Olm's log folder, and `olm://capture?do=check` reads the whole screen with nothing shown. After the reinstall restarted Olm, the check read 56 lines, so the grant is in force.

Rejected, on 2026-12-07: telling a running app's stale grant apart from a real one before the selection, since `CGPreflightScreenCaptureAccess` answers yes in both, and the kept picture and the check say it after the fact.

**2026-12-07 23:40, Color Picker served by Olm.app, step 7.12, and the bridge's report fixed.** The app shows macOS's colour sampler, `NSColorSampler`, itself, so the tool needs no `swiftc` and no helper binary on the machine, Milos's rule that a tool works once installed. The colour is copied as `#RRGGBB` and shown on Hammerspoon's colour toast through a new bridge request, `color`. The open key goes to the app through the bridge's `serves`, like every served tool's key. The launcher row of a tool with no list of its own runs the registry's open, so the registry gained `serveOpen` and the root swaps that open beside the key's. Bug found: the bridge never passed the root's `report` to the app's requests, so Workspaces' report from the app was refused with "no report surface". It is passed now, with `color`. `docs/DESIGN-APP-EYEDROPPER.md`.

Rejected, on 2026-12-07: keeping the Swift helper and running it from the app, which still needs a compiler for what the app can show itself. Also rejected: making the pick an `inApp` action like Capture's, which renames the key's action and moves every keymap golden for no gain.

**2026-12-08 00:48, step 8.4 begun, the settings' pure half in the app, and the flip after the look.** Milos tried Color Picker and it works, so every tool of stage 7 is built, and Milos said to go on. 8.4 is split into four pieces, `docs/DESIGN-APP-SETTINGS.md` under Step 8.4: the pure half, the app's store and share in shadow, Hammerspoon's own store, and the flip. 8.4a is built. `lib/settings.lua`'s declarations, checks and manifest reading are ported to Swift and held to 178 cases recorded from the Lua. Reading what the window's settings reach showed that the theme, the type, the corners, the padding, the motion and the row limit reach Olm.app only through `chooser.json`, which Hammerspoon writes until 8.5. So the recommendation is to flip 8.4 after 8.5, which avoids sending each look value over the bridge and removing that wiring again in 8.5.

Rejected, on 2026-12-08: flipping every setting in 8.4 with the look values told to Hammerspoon over the bridge, wiring that 8.5 would remove. Also rejected: typed Swift structs for a declaration, since the share is JSON on both sides and a dictionary keeps the port line for line with the Lua.

**2026-12-08 01:10, 8.4b, the app's settings worked out with no Lua, in shadow.** The store, the instance and a list of the app's own plugins are ported to Swift and held to cases recorded from `lib/settings.lua` and every manifest. Each default is read from `~/.config/olm`, which needed `plugins.toml`'s `from` and `merge` ported. Each time the window reads its share, the app builds its own and compares it with Hammerspoon's. The first check on this machine found one difference: the app did not answer a plugin setting's `liveWhen`. It now reads the switch from `migration.toml`, and the check finds none. Bug found while recording: the recorder saved each case's input after the Lua had changed it in place, the store's saved table and a plugin's data, so two cases looked like port failures. Each case is now answered on a copy. Belief corrected: `~/.olm/settings.json` is not filled in 8.4b as first written, since a copy filled now would go stale while Hammerspoon still saves every change. It is filled at the flip.

Rejected, on 2026-12-08: reading each plugin's title, description and settings from the Lua manifests at run time, which keeps the app needing the spoon. Writing them into Swift by hand, which is slower and more error prone than generating them once and holding them to the manifests.

**2026-12-08 01:14, 8.4c moved after the flip.** Belief corrected: 8.4c, Hammerspoon moving its settings into `~/.hammerspoon/olm/settings.json`, was written as independent of the flip. It is not. Until 8.4d the app reads `~/.olm/state/settings.json` itself (`savedValues()` in `main.swift`) for the placement, the saved app keys, the fn cycle's wait and the settle delay, and Hammerspoon is what writes that file as the window saves through the bridge. If Hammerspoon left the file first, the app would read values that never change again. The order is 8.4a, 8.4b, 8.5, 8.4d, 8.4c.

Rejected, on 2026-12-08: pointing the app's readers at Hammerspoon's new file in the meantime, which gives the app a path into `~/.hammerspoon` that the two-Olms rule forbids, for the few weeks before the flip.

**2026-12-08 01:28, 8.5a, the look ported and held from both sides.** `OlmLookModel` works out the document Hammerspoon writes into `chooser.json`, held to 16 cases recorded inside the running Hammerspoon. The recorder only reads. The fonts are measured there because only there do they measure as they draw. The same cases are replayed in the dry gate in plain Lua, with the recorded measurements answering the kit. That makes the recording the one contract both sides answer to: a change to the Lua that is not recorded again fails the dry gate before it can leave the Swift port behind. Bug found while recording: the kit and the key caps keep their own reference to the measurer, so wrapping `ui.measure` recorded no glyph widths. The recorder now replaces the methods on the measurer instance itself.

Rejected, on 2026-12-08: recording the look in plain Lua with measurements made up by a fake, since the cap heights and the key cap widths are what the layout is built from, and a fake would hold the port to numbers no font gives. Answering the measurements in the app from a table copied out of the recording, since the app must measure the fonts a person sets.

**2026-12-08 01:40, 8.5b, the app's look in shadow.** The app builds its own look and compares it with `chooser.json` whenever that file changes. The first check on this machine compared 373 values and found no difference, including the font metrics and the key cap widths, which the app measures with `NSFont` where Hammerspoon uses `hs.styledtext` and `hs.drawing`. The glass palette is now the app's own copy, `LookModel.glassPalette`, held by `olm-fixtures` to the palette the look was recorded with, so editing `glass.toml` without recording again fails the gate.

Rejected, on 2026-12-08: running the shadow on every list open, where the stage reads `chooser.json`, which would build the whole look on each keypress that opens a list. A half-minute check of the file's modification time costs one stat while nothing changed.

**2026-12-08 01:50, 8.5c, the app draws with its own look.** `lookInApp = true`. The app works out the look from `~/.config/olm`, the saved values, its own palette and the accent, and builds it again only when one of them moves. `chooser.json` is now only the shadow's and the way back. Bug found on the flip: the switch turned on and nothing changed, because the app timed its config files with `attributesOfItem`, which reads a stow link's own time, and that never moves. Each file is now timed where its link points. The same trap waits for any app code that watches a file under `~/.config/olm` by its time.

Rejected, on 2026-12-08: building the look on every list open, which would measure the fonts on each open, and a file watcher on `~/.config/olm` just for the look, since the stage already reads the look on each open, and four stats there cost less than a second watcher.

**2026-12-08 02:02, bug found after 8.5c: the app's look ignored a saved corner radius, padding or motion.** `LookModel` laid the fonts and sizes saved in Olm Settings over `typography.toml`, but not the saved surface, spacing and motion over `settings.toml`. `root/compose.lua` lays both, through `overlay("policy")`. Nothing of the kind was saved on this machine, so the shadow compared 373 values with no difference, and the flip went live with the gap. Changing Corner radius in Olm Settings would have reached Hammerspoon's choosers and not the app. The cause was the 8.5a recorder: it wired the typography overlay from the root and missed the policy one, so no case could show the gap. The recorder now lays the policy over as the root does. It has a 17th case that saves every surface, padding and motion value, and `LookModel.document` does the same overlay. Lesson: a shadow over this machine's values only proves the values this machine has, and a recorder has to wire every overlay the root runs, not the ones the port remembered.

**2026-12-08 02:08, 8.4d's parity list.** Only the placement, the look, the fn cycle's wait and the display settle delay are applied by the app alone. The keys, the leaders, the applications, the window settings, the row limit, the icon set, the sheet delay and every plugin switch steer work Hammerspoon still does for the app. A store only the app reads would make them go dead. The recommendation is that the app's store becomes the truth and every change is also told to Hammerspoon over the bridge until 9.2, against saving each row by whoever applies it. It moves when 2026-12-02's split takes effect, so the flip waits for Milos. Also found: no step moves the held leader keys into the app, which 9.2 needs.

**2026-12-08 09:21, Milos's three answers after 8.5.** One store, told on: `~/.olm/settings.json` becomes the truth for every row of Olm Settings, the app checks, saves and applies what it runs, and each change is also sent to Hammerspoon over the bridge until 9.2, so 2026-12-02's split takes effect at 9.2 rather than at the flip. The app always takes the glass look with its highlight choice, and the canvas themes stay Hammerspoon's canvas chooser's. The held leader keys, the remap, the hold and tap and the sheet's timing join 8.6.

Rejected, on 2026-12-08: each row saved by whoever applies it, which leaves the window reading two stores and export and import covering both until 9.2. The app offering the canvas themes, a second look to port for a chooser the app never draws.

**2026-12-08 09:32, 8.4d1, the app answers every row of Olm Settings.** The rows the 8.4b shadow left out are the app's own now. The look's rows come from the look model, the Applications and Window Management lists are ported from the two plugins' `catalog`, and each plugin's Shortcuts card is built from the default keys. The plugins whose keys Hammerspoon still binds have their defaults in `AppKeyDefaults.listed`, which the app lists and never binds, held to the recorded keymap builds like the app's own. The first check compared every field, extra and shortcuts included, with no difference.

Rejected, on 2026-12-08: answering the Shortcuts card from the Lua's `keymap.json`, which keeps the window needing Hammerspoon. Adding the listed keys to `AppKeyDefaults.all`, which would make the app bind keys Hammerspoon still runs.

**2026-12-08 09:50, 8.4d2, the settings flip.** `settingsInApp = true`. Olm Settings draws the app's own share, and the app checks and saves each change in `~/.olm/settings.json`, filled once from Hammerspoon's store, then tells Hammerspoon. A change Hammerspoon misses leaves a catch-up owed, marked by a file, and the next window close, bridge open or import tells it every value that differs. Every reader in the app moved to the app's store: the placement, the fn cycle's wait, the settle delay, the keys and leaders, the look, the window manager's settings, the app catalog and export. Tried from the shell through a new `olm://settings?do=set` route, with both stores following every change and Hammerspoon's ending as it began. Known limit: while a catch-up is owed, a change made in one of Hammerspoon's own lists to a value the app also holds, the placement, is overwritten by the app's value, since the app's store is the truth.

Rejected, on 2026-12-08: comparing the two stores on every bridge open, which would undo every change made in Hammerspoon's own Placement list, and telling each change before saving it in the app, which makes the window wait on Hammerspoon again.

**2026-12-08 09:58, 8.4c folded into 9.2.** Milos asked Claude to judge the way on. 8.4c, moving Hammerspoon's store to `~/.hammerspoon/olm/settings.json`, was written for a split in which Hammerspoon stopped applying what Olm Settings saved at the flip. Under one store told on, Hammerspoon keeps applying until 9.2, and the app's catch-up compares its store with Hammerspoon's. Moving it now would leave the app reading inside `~/.hammerspoon`, which the two-Olms rule forbids, or would need a bridge method only to read a file. The stores already stand apart, so 8.4 is done and the move happens in 9.2, when the telling stops.

Rejected, on 2026-12-08: a bridge method answering Hammerspoon's saved values so 8.4c could go now, wiring that 9.2 would remove.

**2026-12-08 10:42, bug found, stale keys files.** Hammerspoon no longer writes `~/.olm/run/<tool>keys.json` for its four settings lists, olmchooser, olmplacement, olmplugins and olmtheme, but the files a load wrote before stay in `~/.olm/run`, still listing the primary as an actions pane row, which `rowsFor` stopped doing on 2026-12-01. Nothing reads them. The bars shadow of 8.6b skips a keys file older than the launcher's and names it stale, rather than deleting anything Hammerspoon wrote. Stage 9 removes the folder's shares with the bridge.

**2026-12-08 11:38, decided, barsInApp on.** Olm.app lays out every list's bottom bar, actions pane and field keys itself, step 8.6c, after its shadow compared 19 lists with Hammerspoon's keys files, pictures aside and symbols included, and found no difference at launch, on request and after a reload. The documents are built lazily and again when one of the four files they read changes, rather than on a timer, so a moved key reaches the next list opened. The info pane names Olm.app's own version, 0.1, where Hammerspoon's names the spoon's, since each Olm names itself. Rejected: deleting or no longer writing the keys files at the flip, since they are the shadow's reference and the switch's way back, and stage 9 removes the bridge's shares together.

**2026-12-08 12:41, decided, the sheets' rows assume the app catalog.** Step 8.6d2 works out each leader's sheet rows in Olm.app, and the app toggler's rows are left out whole, replaced by the app's own catalog keys, since the keys `machine/apps.toml` gives reach the app's keymap with no descriptor naming their app, and Hammerspoon with the catalog on leaves them out the same way. So the app's own sheets are switched on, in 8.6d4, only where `appCatalog` is on. Porting the app toggler's descriptors instead was turned down, since the catalog is how apps are keyed from 8.3 on and its off position is the way back, which keeps Hammerspoon's sheets.

**2026-12-08 13:49, bug found, every text crossed as tight.** The bridge's `textOf` set `tight` on a text whose paragraph read a `tighteningFactorForTruncation` of 0, the kit's mark for the mono font, but `hs.styledtext`'s `asTable` reads Apple's own default as 0 as well, so every text a preview pane or a cheat sheet sent Olm.app was drawn without tightening before truncation, found while comparing the app's own sheet layout, step 8.6d3, with the live renderer's. A text is tight now when its font is fixed pitch, `hs.styledtext.fontInfo`, asked once per font, which is the kit's rule as long as the mono font is a fixed pitch one. Only a line cut short draws differently.

**2026-12-08 13:58, decided, the sheets' shadow before the switch.** Step 8.6d4 lays every cheat sheet out in Olm.app beside the one Hammerspoon sends and compares the two, in `~/.olm/log/shadow-sheets.jsonl`, with `sheetsLaidInApp` in `migration.toml` off. A probe built both leaders' notifications through the live renderer and panel into a backend that draws nothing and found no difference, but a sheet a person holds is drawn through the bridge's own sending, so the switch waits for the shadow to read held sheets, as `barsInApp` waited for its shadow. Holding a leader, which posts keys, was not done by Claude, since driving the keyboard is asked for by round.

**2026-12-08 16:49, bug found, a list the app serves drew gated actions bare.** Milos saw Clipboard History's actions pane in Olm.app with Copy, Append to Batch and Delete drawn with no icon beside Manage History's, and Back to History listed on the history page. The bar document, Hammerspoon's keys file and the app's own alike, is written once with each row's `when` gate asked at that moment, when no list is open, so the history page's verbs were gated off in it, and the stage's `declared` then drew every manifest action the document lacked as a bare title, the secondary and a navigation verb included. The app's document now also carries `allActions`, every row with its gate open and its `when` riding as its `applies` gate, which the list's own source answers over the row, as the clipboard's two levels already did, and the stage takes a row's icon and chord from it, drops an action the bottom bar shows, and, with the app's own document, lists no action that is no pane row by `rowsFor`'s rule. The shadow leaves `allActions` out, since Hammerspoon writes none. Tried by Claude on both pages, the history page listing Append to Batch, Delete and Manage History with their icons and keys and the Manage History page Manage History alone. It dates from the clipboard's flip to the app, 6.5, not from `barsInApp`.

**2026-12-08 16:58, bug found, Olm.app crashed reading the keyboard layout off the main thread.** Olm.app quit at 16:49 with a trap in `dispatch_assert_queue` under `TSMGetInputSourceProperty`, called by `KeyCodeTable.live()` from the bars shadow on a background queue. macOS 27 answers Text Input Sources on the main thread alone, and the bars built at launch, the shadow's thirty second timer and `olm://bars?do=shadow` all asked from a background queue, which had worked until it did not, so it was latent since step 8.6b. The table is now asked on the main thread alone, kept there from launch and again whenever the layout in use changes, and a caller off the main thread reads what is kept, or with nothing kept yet asks the main thread with a two second bound, since it may hold the bars lock the main thread waits on. Five shadow runs on the new build kept the app up. A wait of the main thread on a background queue cannot reach the layout any more, which is the rule now: nothing off the main thread calls Text Input Sources.

**2026-12-08 17:00, decided, the cheat sheets drawn from the app's own layout.** `sheetsLaidInApp` is on. The shadow read one held Hyper sheet through the bridge's own sending equal, 122 elements, and the probe through the live renderer had both leaders equal, so Meta's first held sheet on the switch is read through the shadow rather than waited for, the path being the one Hyper took. Milos said proceed. Hammerspoon still says when a sheet shows and where its panel stands, until 8.6e.

**2026-12-08 17:20, decided, key chips rounded a little.** Milos asked that the key chips, in the chooser and the bigger ones on the cheat sheets, be rounded a bit. Every chip took the nested corner, the surface's less the padding it stands in, which reached 0 on a sheet, whose padding of 18 is past the corner of 17, and nearly 0 in the glass bar, nested twice. A key chip's corner is now its height times a share on its badge rule, a fifth, 4.6 on the bar's 23 and 6.8 on a sheet's 34, and 0 on a square surface, in `lib/ui/style.lua` and `keycap.lua` for the Lua side, the placement's `keycapRadius` for the glass `KeyCap`, and Olm.app's look and `SheetGrid` alike, held by `test/fixtures/look` and `test/fixtures/keys/sheetgrid.json` recorded again. A height share rather than a fixed point value so the two sizes read alike.

**2026-12-08 17:45, decided, the app decides when a modifier leader's sheet shows, 8.6e1.** Milos said build. The hold of a leader of modifiers, which is how both Hyper and META arrive on a kanata machine, is now timed by Olm.app from its listen only tap, with the sheet it lays out itself, and Hammerspoon's reveal stands aside for each leader the app holds. The hand over rides on the release of 5.3 rather than a switch Hammerspoon reads, so the socket going gives the hold back with the keys, and a hold never goes without a sheet while either program can show it. Hammerspoon is asked as each hold begins whether one of its lists is open, a request rather than a stream of list states, since the delay of 0.6 seconds leaves time for the answer and nothing else needs it. Shipped on, `sheetHoldInApp`, since what a person sees is the sheet already drawn from the app's layout. The held function keys follow in e3, after e2 records ChordKey's timelines.


**2026-12-08 17:54, decided, ChordKey recorded whole before the held key moves, 8.6e2.** The held key's engine is recorded through its real tap callback on a virtual clock rather than a model of it written from reading the code, so the port answers what the engine does, including what no comment states: a press of exactly the tap threshold is no tap, the watch for a lost key up ticks from the hold's start, a lost hold lets a passed leader up, and a key the machine posted passes even under the leader. A timeline line is the moment and what happened, a callback inside an event listed before the event's own answer, which is the order the tap returns in. The fixture is a kind of its own, `keys.chord`, beside `keys.repeat`, which it does not replace, since the repeat cases also time a slow handler.

**2026-12-08 18:20, decided, the held keys move to the app behind leadersInApp, off, 8.6e3.** Milos said proceed. The app's tap swallows and runs the engine on a thread of its own, deciding inside the event with a snapshot of the routes, since a swallowing tap must answer at once and the main thread may be busy. Presses go to the app's own rows or to Hammerspoon's resolver over the bridge, rather than the app learning every Lua row's action, since those move only as their plugins do. Milos asked mid build that the app define its own leaders while accepting the same leaders from kanata, Hyperkey.app or a tool like them, without knowing any of them. That is the composite leader's shape already, a held key and a set of modifiers, so the decision kept it: the modifier half stays the app's whatever the switch says, a leader defined by its modifiers alone is never remapped, and the remap is merged into macOS's table through IOKit rather than set whole, since setting it whole, as Hammerspoon's keyremap.lua still does through hidutil, takes away another tool's entries. Rejected: blocking the tap thread on a bridge answer to decide each key, since a slow Hammerspoon would then delay every key on the machine. Shipped off until a trial with kanata stopped.

**2026-12-08 18:45, found, a held key tried by posting needs its down and up from one process.** Milos asked for the e3 trial to be run for him. Posting F18 from the HID system source reaches the app's tap as the keyboard's key, so kanata did not need stopping. A hold posted as a down from one short lived process and an up from another never reached the tap, while the same hold posted from one process worth of time did, the sheet showing as it should, so the miss was the driver's and not the app's. Also found: META and H on this machine is the window manager's hide all except focused, not a move, so the trial hid every other app, put back at once. leadersInApp stays off until a physical key is tried.

**2026-12-08 19:39, decided, the secure input notice moves with the held keys, 8.6e4.** Built on Milos's proceed. The app claims a held key it serves as a hotkey only while secure input is on, as Hammerspoon's notice does, and Hammerspoon's notice now skips any key its engine has suspended, asked on every poll rather than told, since the app takes and gives keys back at its own moments and a stale answer would claim a key twice. The holder is read from the IORegistry in process rather than through ioreg, which the app has no dependency declaration for and Hammerspoon needed a streaming read to survive. Found: secure input enabled by a command line process is credited to the terminal application that runs it, Rex here, which is the name a person would look for.

**2026-12-08 20:06, decided, the app draws its own toasts, 8.7.** Built on Milos's proceed. Every message, colour and report the app says now goes through one door, `Messages`, which draws it on the app's own toast or, with `toastsInApp` off, hands it to Hammerspoon's as before. A toast the app could not lay out falls back to Hammerspoon's rather than being dropped, since an app tool must never fail silently. The layout is ported from lib/hints.lua and held to a fixture recorded from the live Lua rather than redesigned, so the two toasts read as one while both exist. Shipped on after a message toast was seen drawn by the app's window alone. Found: the bridge's pane encoder drops a click's id, so the recorder writes the Dismiss chip's id back by element index. Hammerspoon's JSON writer orders keys at random, so a re-recorded look fixture was merged into the old file's key order to keep its diff to the lines that changed. Also found: reloading Hammerspoon and restarting Olm.app leaves Hyper deaf for about twenty seconds, which Milos ran into mid trial, so a restart is announced before it is run.

## 2026-12-08 20:20, step 8.8, Olm.app's own module in the repository

Olm.app's grants were declared by the hammerspoon module and answered by its grants-probe, so a
machine with olmapp on and hammerspoon off would never have been asked for them, since
`src/setup-grants.sh` skips a module whose piece is off. They moved into `dotfiles/olmapp`, a module
named for the piece, never stowed, with a hand written `DEPENDENCIES` declaring the app, its three
grants and the tools its Swift tools run, and a grants-probe that reads the app's own
`~/.olm/state/app/grants.json` as before. Every tool already had a map line except four macOS ones,
screencapture, sandbox-exec, ditto and log, added. A tool both Olms run is declared twice, once per
consumer, accepted rather than collected from one place, since the hammerspoon module's manifest is
generated from Lua and the app's tools are not.

`setup.sh` gained `step_if_any`, a step run under the first of several pieces that is on, and the
machine files and macOS shortcuts steps run where hammerspoon or olmapp is on. The step count
pattern counts it, 26 steps as before.

Turned down: replacing the dry gate's Lua checks with app checks. The Lua checks test Hammerspoon's
Olm, which stays a product of its own after 9.2, and every app check already runs in `suite.sh dry`
beside them, so nothing was left reading Lua on the app's behalf.

## 2026-12-08 21:14, step 9.1, the first run is the Permissions page, once

Olm Settings already had a Permissions page listing each permission, read again every second, with a
button to where macOS gives it. So the first run is that page, opened by the first launch that finds
Accessibility or Input Monitoring missing, the two without which Olm does nothing a person sees. The
others, Location, Full Disk Access, a folder, are asked for by the part that uses them. It happens once
on a Mac, marked by `~/.olm/state/app/first-run`, and a launch with both given marks it too, so a person
who chose to go without one, or revoked one later, is not shown it at every launch.

Turned down: a walkthrough window of its own, a second place listing the same permissions, which the
uniform parts of Olm Settings rule out. And the kanata driver and daemon in the app, which take an
administrator and stay the repository's `src/setup-kanata.sh`.

## 2026-12-08 21:34, step 9.2 designed, and two calls of Milos's

`docs/DESIGN-APP-ALONE.md` lists what Olm.app still takes from Hammerspoon, found by an inventory of the
app's sources: its global keys, which it claims only once Hammerspoon's `releaseKeys` names them, the
launcher's catalog, which Hammerspoon writes and runs, four lists only Hammerspoon has, a few reads and
twelve shadows. The order is 9.2a the small reads, 9.2b the catalog, 9.2c the lists, 9.2d the keys and
9.2e retiring the bridge. Milos chose that while both Olms run the keys stay handed over while
Hammerspoon is connected, the app claiming everything only when it is not, and that Tmux Sessions is
ported into the app as a core plugin.

## 2026-12-08 21:44, step 9.2a, the small reads

Four reads of what Hammerspoon wrote for the app became the app's own.
- Menu Search spells shortcuts from `Kbd.swift`. A fixture check holds it to lib/kbd.lua's recorded
  vocabulary, which it matches exactly.
- File search finds `fd` through `Tool.find`, in the same directories Hammerspoon's door searches.
- The stage's warm lists read `migration.toml`'s `serves` directly, which `serves.json` only
  repeated, lowercased and sorted.
- Olm Settings' Applications page and Shortcuts cards show keys from `AppKeymap.chords` over the
  app's own build.

Found while checking, and not changed: the keymap shadow names two rows, `launcher.lock` and
`windowmanager.decreaseSize`, bound on different key codes by the two Olms on this keyboard layout,
`§` and `-`. Their chords agree by name. The keycode tables are compared only on an ABC or US layout,
so this layout's table is unchecked, and that belongs to 9.2d, when the app binds every key itself.
`test/swiftpane.sh` failed once inside `suite.sh dry` and passed alone and on the rerun.

## 2026-12-08 22:13, step 9.2b1, the catalog built in Swift, held to a recording

`OlmLauncher/CatalogBuild.swift` ports host/launcher's `_buildActionRows` and the rows `catalogShare`
hands the app. It is pure over what the Lua reads: each registered tool's row in order, every
supplier's rows, the launcher's own rows, a chord lookup and an alias hint.
`test/launcher-catalog-record.lua` records those inputs and the 101 rows they give into
`test/fixtures/launcher/catalog.json`. olm-fixtures runs the recording through the port and
`test/fixtures.lua` runs it through the real Lua, so both sides are held to one recording.

Found on the way: `Kbd.named` raised a key's name with Swift's `uppercased()`, which raises `č` to
`Č`, where Lua's `string.upper` raises only a to z. It now raises only a to z, so File Search's
`✦č` reads the same in both. The app's own inputs, the chords from its keymap and the declarations
written once in Swift, are 9.2b2, compared live with Hammerspoon's share before anything flips.

## 2026-12-08 22:19, step 9.2b2, the app's own catalog inputs and a live shadow

`OlmLauncher/CatalogDeclarations.swift` holds what the catalog is built from, written once out of
the recording: each tool's row with its shipped aliases, every supplier's rows and the launcher's own
two rows. olm-fixtures fails if it drifts from `test/fixtures/launcher/catalog.json`.
`CatalogBuild.own` builds the rows from it with each chord from the app's keymap,
`AppKeymap.chordParts`, a tool by `<tool>.open` and a contributed row by owner and name, and each
alias hint from `keymap.toml`'s aliases over the shipped ones. The app compares that with
Hammerspoon's `launchercatalog.json` ten seconds after launch and on `olm://catalog?do=shadow`, into
`~/.olm/log/shadow-catalog.jsonl` and `shadow-catalog-count.json`. Nothing reads the app's rows yet.

## 2026-12-08 22:24, step 9.2b2 checked live, 0 differences

The first live shadow named 14 rows, every one a subtitle's chord. Twelve were keys Hammerspoon still
binds for the app, `AppKeyDefaults.listed`, which the catalog now reads beside `all`, and
`AppKeymap.build` now carries a plain combination's own modifiers with leader false. Two, File
Search `;` against `č` and Increase Size `=` against `+`, were not a defect: Hammerspoon's share was
written at a load made under another input source, and each side names a key by the layout at its
build. After a reload under the same layout the shadow read 0 differences in 101 rows.

## 2026-12-08 23:49, step 9.2b3a, the launcher's memory kept in the app

9.2b3 is split in three, so each piece is checked before the next leans on it: 9.2b3a the memory,
9.2b3b running a chosen row in the app, 9.2b3c the icons, then the `catalogInApp` flip.

`OlmLauncher/LauncherMemory.swift` ports `lib/queryassoc.lua`, `QueryAssoc`, and host/launcher's
recency timeline, `Recency`, kept in `~/.olm/state/launcher-memory.json`. Both are held to
`test/fixtures/launcher/memory.json`, which `test/launcher-memory-record.lua` records from the real
Lua: 200 picks under two policies, every query's order after each pick. olm-fixtures runs it through
the port and `test/fixtures.lua` through the Lua again. A query cut inside a letter is left out of
the app's store. The bridge already leaves such a query out, and the app looks a query up only at
letter boundaries.

The app records each pick of a catalog row as host/launcher records it, by the effect the pick had.
A row that ran or showed a list is promoted and noted. One that typed a word or acted in place is
only promoted. Hammerspoon still runs every pick and keeps its own memory, so the two are kept side
by side and compared, at most once a minute off the open's path and on
`olm://catalog?do=memory`, into `~/.olm/log/shadow-memory.jsonl` and `shadow-memory-count.json`.

The seed is exact. Seeding from the orders the bridge sends would start each query with made-up
scores, and the first pick after it could change a leader where Hammerspoon's would not. So the
bridge answers a new `memoryStore`, the store whole as `queryassoc` keeps it, read once, and nothing
is seeded until Hammerspoon answers.

Found on the way: the bridged launcher has Hammerspoon's memory only once a level opened, so a
comparison read from it saw an empty memory and named 151 queries. The shadow reads `memoryStore`
instead, and read 0 differences on 167 queries and 46 recent rows. Nothing reads the app's memory
until the flip.

## 2026-12-09 00:09, step 9.2b3b, a chosen catalog row run in the app, behind catalogInApp

`OlmLauncher/CatalogRun.swift` plans what the app does with a chosen catalog row. Every plan the app
runs is work Hammerspoon already hands back to it today, through the same door:

- a served tool's list is pushed in place, as the bridge's native effect pushes it;
- a served tool with no list, Color Picker, opens by its olm:// URL, as its served key does;
- the clipboard's three actions, capture's four and the previous input source open by `do=`, as
  `servesAction` sends them;
- a System Settings pane and its search open by `do=open&url=` and `do=search`, as `runInApp`
  sends them;
- an app row is run as an app press, as `lib/appfocus.lua`'s forwarder sends it;
- a window row runs as the app's own window key runs it;
- Quit Olm App and Olm Settings are the app's own.

So running a row in the app changes who sends the work, never what is done. Anything else is still
chosen by Hammerspoon: its own lists (Aliases, Olm Keys, the four Olm settings lists, Tmux
Sessions), lock and sleep, and any tool the app does not serve. A URL plan goes through the app's
own URL handler with Olm's placement appended, as Hammerspoon's posts carry it. Every plan runs once
the launcher has hidden, from the launcher's close, as Hammerspoon's run waits for `hidden`.

The switch is `catalogInApp` in `migration.toml`, off. While it is off, each pick's plan is
logged beside what Hammerspoon answered, `~/.olm/log/shadow-run.jsonl` and `shadow-run-count.json`.
A list plan must meet a push of the same native list, a run plan a hide. While it is on, the
launcher orders by the app's own recency and query memory from 9.2b3a, read once per open, since
Hammerspoon then sees none of those picks. `olm-launcher-check` plans every row of the recorded
catalog and pins one row of each kind.

## 2026-12-09 10:24, step 9.2b3c, the launcher's icons carried by the app

The launcher's rows wore icons the app asked Hammerspoon for, the bridge's `icons` method reading
each owner's manifest. `OlmLauncher/CatalogIcons.swift` now carries every manifest's declared
icons, 33 owners and 241 icons, read as that method reads them, the SF Symbol where one is
declared and the emoji otherwise. `test/launcher-catalog-record.lua` records them beside the
catalog, and `olm-fixtures` fails when the table and the recording differ. The launcher wears the
app's table. It asks the bridge only for an owner the table does not carry, naming each such
owner once, so a plugin added later still has its icons while Hammerspoon is there. Once per run,
off the open's path, it compares Hammerspoon's answer with the table and says in the system log
whether they match, which is what catches a manifest's icon changed and not written out again.

Recording again on 2026-12-09 also changed two chords, File Search's `č` to `;` and Increase
Size's `+` to `=`. The input source in use was different, the keycode difference 9.2d settles.
Only the icons were taken from that recording, and the catalog's rows were kept as they were
recorded. The four icon lines whose emoji is also a key glyph, ↩️ and ⌘, carry a `kbd-exempt`
comment, since they are icons copied from manifests and not keys.

## 2026-12-09 10:53, step 9.2c1, the typed scopes' words worked out by the app

9.2c is split like 9.2b3. 9.2c1 is the query scope's word table. Until now the app learned from
Hammerspoon's launcher share which typed words scope the launcher (`scopeWords`) and which of them
hand over to a list the app shows itself (`handOvers`). `OlmLauncher/CatalogScopes.swift` now
carries host/queryscope's 19 scopes, written out of a recording, each with its shipped aliases and
the list it hands over to. `TypedGate.own` builds the table the way `root/compose.lua` does:
keymap.toml's aliases replace a scope's shipped ones, the first scope to claim a word keeps it as
host/queryscope's configure does, and a word hands over where migration.toml's `serves` names its
list. Window size's floor is read from plugins.toml, 200 as shipped.

The recording now also carries the scopes, the tools served and the share's typed table.
`olm-fixtures` fails when the scopes differ, or when the gate built from them differs from the
recorded one. The catalog shadow, `olm://catalog?do=shadow`, also compares the app's gate with
Hammerspoon's live, 0 differences.

Live, the first run differed for every camel-cased tool, menuSearch, browserTabs, textCase,
dockAutoHide and fileSearch. The app's switches hold `serves` lowercased, and the offline check
had passed with the recording's spelling. The port compares names lowercased now, and the check
runs both spellings. The launcher still uses Hammerspoon's table until the flip. What 9.2c1 adds is
the app's own table and the evidence that it matches.

## 2026-12-09 14:11, step 9.2c2a, the Olm Keys page's words worked out by the app

9.2c2 is split in two. 9.2c2a is the page's words, `OlmKeys/KeyPage.swift`, a port of
lib/hints.lua's keyEntries and lib/keypage.lua's subtitle and rows. It reuses what the app already
ports: the keymap build, the sheet rows of 8.6d2, and every list's keys as ListShare builds them,
handed to `AppKeymap.build` as its contexts, which until now took none. Plugins' names come from a
table written out of the recording. 9.2c2b, the page shown in the app's launcher, comes next.

Offline, test/sheets-record.lua now writes the entries the dry composition run's root holds, over
the three fixture keymaps, and olm-fixtures holds the port to them line for line. Live, Hammerspoon
hands its page to the app as `~/.olm/run/keypage.json`. The keys page shadow, `olm://catalog?do=keys`
and 10 s after launch, compares the app's own entries with it into `shadow-keypage.jsonl` and
`shadow-keypage-count.json`. On this machine: 259 entries, 0 differences, same order.

Three things found on the way:

- **Lua's list key order was not stable.** Info's two keys, Command slash and Command question
  mark, sit on one key with one action, and `table.sort` broke the tie differently between loads.
  keyEntries now breaks a tie by the modifiers, so both sides have one order.
- **The app's build dropped every app key of apps.toml once Finder's default was among its own.**
  It laid out only actions of owners it did not have, and the app toggler's actions are this
  machine's apps. An app toggler action without a default is laid out now.
- **An app key's words are the app's own name.** Hammerspoon names Chrome, iPhone Mirroring and
  VS Code by each bundle's name, "Chrome" and "Code", not by the action id spelled out. The app
  stamps each app toggler row with its bundle from apps.toml, whose keys are the apps, with the
  machine file's apps section over it. The first try read the app catalog, whose names have spaces,
  and then a section apps.toml does not have.

The first shadow wrote `shadow-keys*`, which belongs to the keys shadow of step 8.4. It was renamed,
and the 34 lines it wrote there were removed.

## 2026-12-09 14:33, step 9.2c2b, the Olm Keys page shown in the app's launcher

`OlmLauncher/KeysList.swift` is lib/keypage.lua's presentation as a list of the app's own: Back
first and pinned, then one row per key, each row KeyPage.rows over the app's own entries, asked at
each open. Choosing a key does nothing, so the page never closes under a person reading it, and Back
gives the launcher back. It wears the launcher's own icons, as the Lua page carries the launcher's
name. It joins the app's natives and its sources, so `olm://keys` opens it alone.

CatalogRun plans the launcher's Olm Keys row as that list, behind `catalogInApp` like every other
pick. Until the flip Hammerspoon still pushes its own page. In the run shadow that is a push of a
level of Hammerspoon's, never `push:native:keys`, so the disagreement rule accepts any push for
this one list.

Checked live with `olm://keys`. Olm had focus, and the accessibility tree read Back, then Browser
Tabs over ✦W, Keep Awake over ✦K, and so on. One Escape closed it. A first try through
`olm://tool?name=keys` opened nothing, since that door is only for a tool Hammerspoon serves.
olm-launcher-check holds the rows, the subtitles, the keywords, and what choosing a row does.

## 2026-12-09 15:32, step 9.2c3, the alias directory in the app

The Olm Aliases row and the `?` word are the app's own now, behind `catalogInApp`.
`OlmLauncher/AliasDirectory.swift` ports two pieces of Lua:

- host/queryscope's catalog. Each scope keeps its first live words, with the person's aliases from
  keymap.toml in place of the shipped ones. A word another scope claimed first is left out.
- lib/registrar.lua's aliasDirectory. Every other scope is listed, sorted by title, with its words
  in brackets and its own icon.

Choosing the row writes the directory's word into the field, a new plan `.query`, and the list
stays up, as Lua's rowIntercept seeds it. A directory row writes its own scope's word the same way.

`CatalogScopes` now carries each scope's title and icon. test/launcher-catalog-record.lua records
them, and it also records the directory's rows as Lua answers them. olm-fixtures holds the app to
both.

Corrected: my last report said "the Olm pages" were part of 9.2c. They are not. The four
Hammerspoon settings lists stay Hammerspoon's, per docs/DESIGN-APP-ALONE.md. The System Settings
rows, Quit Olm App and Olm Settings were already planned by 9.2b3b. That leaves Tmux Sessions as
the last of 9.2c.

## 2026-12-09 16:00, step 9.2c4, Tmux Sessions ported into the app

Tmux Sessions is now one of the app's own lists, `app/Plugins/TmuxSessions`, the last piece of 9.2c.
`docs/DESIGN-APP-TMUX.md` has what is kept and where the app's differs.

- The plugin had no pure half to record from, so `test/tmuxsessions-record.lua` runs its real engine,
  list and terminals in plain Lua over a stand in `hs`, tmux and machine. My first recording had the
  refused switch answering yes, a Lua `x and false or y` slip that always gives y. The Swift side
  caught it, and the recorder now says `not x and y`.
- Its jump order moved into `~/.olm/data/tmuxSessions/recency.json`, `file = true` in the manifest,
  so both Olms lift the same windows. The terminal choice stays each Olm's own.
- The storage entry is the terminal file alone and not the folder, so clearing it in Olm Settings
  never takes the shared order with it.
- Not served yet. migration.toml's `serves` gains `tmuxSessions` once the list has been seen live,
  which opens it on screen and so waits for Milos's go ahead.

## 2026-12-09 17:02, Tmux Sessions served by the app, seen live

Milos approved the screen round. A throwaway detached session, `olm-trial`, was started for it. The
accessibility tree read the following:

1. `olm://tmuxsessions` showed its one window over `olm-trial`, with Select and Actions in the bar.
2. One guarded Escape closed it.
3. `tmuxSessions` joined `serves` in migration.toml, and Hammerspoon was reloaded.
4. Running Hyper+U's own bound action opened the list in Olm, with Hammerspoon's stage presenting
   nothing, so it was the app's own list. Its window name, `[tmux]` by then, matched
   `tmux list-windows`.
5. A second guarded Escape closed it, and the session was killed.

Corrected: my trial steps said the trial window would wear the ring. It did not, and that was right.
The session was detached, and the ring marks only the window an attached session shows, which is the
Lua's rule too.

The dry suite failed once on "and is reached" and passed on both reruns, with nothing in that area
changed. It reads as a timing case and is noted here in case it comes back.

## 2026-12-09 17:09, Tmux Sessions port removed, never to be ported

Milos: "we do not port tmux, so leave it out and never come back to it, remove all existing traces."
This restates the call of 2026-12-05, plan line "Tmux sessions, skipped on purpose".

I was wrong to port it. I followed docs/DESIGN-APP-ALONE.md of 2026-12-08, which said it would be
ported, against that earlier call.

Steps 9.2c4 (28891706) and its serving (729184d5) are reverted whole:
- `app/Plugins/TmuxSessions`, its wiring and its storage entry are gone.
- `RecencyFile.replace` is gone, as are the recorder, the calls file, the fixture and the design note.
- The manifest's `file = true` is reverted, so its order is back in `hs.settings`. No order file
  had been written.
- `tmuxSessions` is out of `serves`.

The design note and the plan now say Tmux stays Hammerspoon's alone. It is still hosted in the app's
launcher as before, `hosts` in migration.toml. 9.2c is done without it.

Rejected for good: porting Tmux Sessions into Olm.app in any form.

## 2026-12-09 17:29, a key the layout does not type, found by the keys page shadow

The keys page shadow went from 0 differences to 6. Two causes, the first a defect.

**The defect.** The app's key table, `KeyCodeTable.make`, knew a key only by what the layout in use
types for it. On Serbian Latin no plain key types `;`, `=`, ``` or `\`. A layout asked offline with
`UCKeyTranslate` showed all four missing, so the app could not find:
- Hyper+; for File Search;
- Meta+= for Increase Size;
- Hyper+` for Rex;
- Hyper+\ for Activity Monitor.

Once 9.2d binds the app's own keys, those four would vanish on that layout with nothing said.
Hammerspoon's map still answers each one at its US key, 41, 24, 50 and 42, and spells it by what
the layout types there: č, +, < and ž.

The fix: `KeyCodeTable.usNames` gives each relocatable key its US name, and a name the layout does
not type falls back to it. The spelling stays the layout's. A name the layout does type stays where
the layout puts it, so German keeps z and y swapped. olm-keys-check holds both. On ABC and US
nothing changes, since every US name is typed there.

**The rest is timing.** Hammerspoon spells its page when it loads, and the app spells its own when
it compares, so a layout switched in between shows up as differences. Milos switched between Serbian
Latin and ABC during the session. The count file now says which layout the app spelled on.

## 2026-12-09 17:47, catalogInApp switched on after a driven round

Milos: "do tests however you need and proceed". I drove the launcher myself through a guarded
driver. Before every posted key it checked that Olm was focused, and before Return it checked that
the first row was the one meant. Only harmless rows were picked.

The run shadow went from 7 picks to 17, with 0 disagreements. Every kind of plan was seen except
Quit:
- lists pushed: Keep Awake, Emoji, VPN, Input Sources, Audio Devices, Clipboard and Olm Keys;
- the Olm Aliases word seeded;
- a System Settings pane by URL;
- Olm Settings by URL;
- apps brought forward: Finder, Safari, Handy;
- a window action;
- Olm Theme left to Hammerspoon.

The guards refused two picks safely. "input sources" and "audio devices" start with their tools'
typed words, so they scoped instead of matching the rows. They were retried as "sources" and
"devices".

With the switch on, the same picks ran in the app:
- Olm Keys showed the app's own page, File Search as ✦; on ABC, where Hammerspoon's page still says
  ✦č from its load under Serbian Latin.
- Olm Aliases showed the app's directory, and its Applications row seeded `a `.
- `? awake` narrowed the directory to Keep Awake, and a miss read "Aliases has nothing matching ...".
- Keep Awake opened and Finder came forward.
- No shadow line was written.

Turning `catalogInApp` off is the way back.

## 2026-12-09 18:17, leadersInApp switched on after a physical trial

Turning `leadersInApp` on was owed a trial with real keys, the posted trials of 2026-12-08 having
reached the app's tap only.

With the switch on and Hammerspoon reloaded, the bridge showed the app holding hyper and meta. Four
posted F18 holds with 0 followed:
- The first, a 150 ms hold seconds after the reload, opened nothing.
- The next three, at 450 ms and 150 ms, each opened the launcher.

The first is taken for the tap missing its first key after a reload, not for a timing rule. Lua's
ChordKey routes a key pressed under a hold whatever the time, and the app's port does too.

Milos then ran the physical trial with kanata on and reported all good:
- Hyper+0 opened the launcher.
- A held Caps Lock showed the sheet, and a tapped one toggled Caps Lock.
- A held Right Option showed META's sheet.
- An app key brought its app forward.
- Typing was unaffected.

On this machine kanata sends the modifiers, so the app's held key half is the fallback. The modifier
half was always the app's. Turning `leadersInApp` off is the way back.

## 2026-12-09 18:30, 9.2d1, the app's own keys while Hammerspoon is not running

Built on Milos's proceed. The app claimed a key only when Hammerspoon's releaseKeys answer named it,
so with Hammerspoon quit it had none. Now, behind `keysAlone`, off, it claims its own keymap itself
whenever Hammerspoon's process is not running:
- the combinations of every leader `appKeys` names, through the same `KeyOwner.take` with nothing
  asked;
- with `leadersInApp`, the held keys, its own keymap standing for Hammerspoon's shared one and its
  own allocation, already computed for the remap, merged as before.

The moment Hammerspoon starts, every claim is dropped, and its connection hands over what it hands
over, as Milos's call of 2026-12-08 keeps it.

Presence is Hammerspoon's process, read from NSWorkspace's launch and quit notifications, never the
socket. A reload drops the socket but keeps the process, so if the socket decided, a reload would
put the app's keys beside Hammerspoon's as it binds its own.

Rejected: claiming on the socket closing after a wait. The wait would have had to guess how long a
reload takes, and a slow load would still leave both Olms holding the same keys.

Shipped off until a trial with Hammerspoon quit.

## 2026-12-09 18:56, keysAlone switched on after a trial with Hammerspoon quit, three defects found

Milos said proceed to the round. I quit Hammerspoon five times, each for under a minute, and checked
with posted keys. The first four found three defects, in this order:

1. **The quit was not heard.** NSWorkspace's launch and quit notifications skip a menu bar only
   app, which Hammerspoon is, so the app never learned it had quit. Presence now watches
   `runningApplications` by key value observing and compares each change against what it last saw.
2. **A late notice undid the handover.** Hammerspoon's start can reach the app after its socket
   opened and keys were taken, so the drop on the start undid the handover. Hammerspoon kept
   every key, and nothing was lost. Keys are now taken again after a start as well as after a quit.
3. **No held keys alone.** The app's own keymap left every leader's function key empty, so
   `heldTake` found no held leader to serve without Hammerspoon's share. `AppKeymap.keymap` now
   fills it from the app's own allocation, F18 and F16 here.

Also guarded: the socket closing after a quit dropped the alone claims, so the close now takes
them again when Hammerspoon is gone.

The fifth round passed:
- With Hammerspoon quit the app held 22 Hyper and 16 META combinations and both held keys, the
  remap kept.
- Posted Hyper+F and a posted Caps Lock hold with F each brought Finder forward.
- Starting Hammerspoon handed the keys over as before.
- A reload logged no quit and handed over as before.

Found, not fixed here: Hyper+0 opened nothing with Hammerspoon quit. The launcher's catalog is
still written by Hammerspoon, listed as the second item in DESIGN-APP-ALONE.

Turning `keysAlone` off is the way back.

## 2026-12-09 19:32, 9.2d2, the served tools' keys are the app's own

Built on Milos's proceed. With Hammerspoon quit the app had no Clipboard, Emoji, Browser Tabs, Color
Picker or VPN key, no capture key and neither clipboard combination, though it serves every one of
them. Those keys sat in `AppKeyDefaults.listed`, the keys Hammerspoon binds for the app.

They move to the app's own list, `all`, and `CatalogRun.keyURL` runs each by the `olm://` URL
Hammerspoon's key sent:
- an `inApp` action as `servesAction` sends it, with Olm's placement;
- a System Settings pane's action as `runInApp` sends the toggle, the pane found in the catalog's
  declarations by `actionName`'s rule;
- `systemsettings` joins as an owner with no default whose `keymap.toml` keys the app binds,
  Hyper+, here.

Capture runs once its leader is released, as `lib/leader.lua`'s `afterRelease` does:
- on the held half, by the existing `heldAfter` queue;
- on the modifier half, by `KeyOwner` watching the claim's modifiers until none is down, at most
  three seconds.

olm-fixtures now compares the app's own defaults with their modifiers, as it did the listed ones.

Two stay Hammerspoon's:
- Tmux Sessions, never ported;
- the Globe key, whose cycle needs Hammerspoon to post the key typed over the list back into the
  app underneath. It is next.

## 2026-12-09 19:35, 9.2d2 checked live, and a first key missed after a restart, twice today

After the restart, with Hammerspoon running, the app held 32 Hyper combinations, 16 META and the two
plain ones. Hammerspoon had released all of them: a chord it refused would have handed the whole
leader back. Checked live:
- Hyper+, opened System Settings on General, and again hid it.
- Hyper+X opened the app's Clipboard list and Escape closed it, three times out of four.

The miss was the first posted key after Olm.app restarted. The same thing happened to the first
posted Caps Lock hold after Hammerspoon reloaded. Every later press landed.

A posted key is not a person's, so this is recorded rather than fixed. If Milos ever sees a first
key after a restart do nothing, start here.

## 2026-12-09 19:48, 9.2d3, Hyper's list keys on the app's own lists, and the Globe key

Built on Milos's proceed.

**List keys.** Over one of the app's lists, Hyper's list keys reached the app as a verb Hammerspoon
posted from its `listKey` answer, so with Hammerspoon quit Hyper+J would open Emoji instead of
moving down. With no Hammerspoon running:
- The take claims every held leader's list combinations from the lists the app builds itself,
  `ListShare.build`.
- A press is answered on the list that is up, `ownListKey`: the binding on that leader, key and
  modifiers, exact before a catch-all.
- It is sent to the stage as `lib/nav.lua` names its method, through `ListShare.methodFor`, the
  verb Hammerspoon posted.
- A repeat runs only a binding that repeats.

This covers the held half and the modifier half alike. While Hammerspoon runs, it answers as before.

**The Globe key.** It moves to the app's own keys. `CatalogRun.keyURL` opens it as
`host/bridge`'s `cycleInApp` does, `olm://tool?name=inputsources&cycle=1`, and the app steps
its own list on each further press, as it already did. It is claimed as Hammerspoon claims it, a
hotkey on code 179.

**Found, not new.** A key typed over a cycled list of the app's own is not typed again into the app
underneath. `Retype` reaches only a Hammerspoon-hosted level. This was so before 9.2d3, with
Hammerspoon running too.

**The disk filled mid-step.** Only 999 MB was free, the build failed with a disk I/O error, and one
edit never reached the disk. Milos had the four old side build folders deleted from
`~/.olm/cache`, olmapp-keys, olmapp-launcher, olmapp-runner and olmapp-flip, about 1.5 GB.
Space freed elsewhere since leaves 17 GB. One live unit failure during the full disk did not repeat.

## 2026-12-09 23:02, opening Olm.app again shows its settings

Milos opened Olm from Spotlight and saw nothing happen, since the app has no window, Dock icon or
menu bar item. It was running and held its keys all along. The app now shows its settings window
when it is opened again while running, `applicationShouldHandleReopen`. A launch with the app not
running still shows nothing, so a launch at login stays quiet.

Spotlight listed two Olms. Two stale bundles in `~/.olm/cache`, `olmapp-package/Olm.app` from
an older build.sh and `olmapp-test/Olm.app` from test/olmapp.sh, were unregistered and deleted.
The two entries remaining both point to `/Applications/Olm.app`, the only one Launch Services
holds. One is the app and one its "Search Olm" entry, Spotlight's own and not a copy.

## 2026-12-09 23:09, Olm's own repository, one commit and its history in the README

Milos's calls, building on 9.4's of 2026-12-02:
- **Where:** `~/Development/personal/olm`, beside mdj-env.
- **When:** once Olm.app needs nothing from Hammerspoon, so after 9.2, at 9.4.
- **How:** it starts from a single commit. mdj-env is private, so its history cannot come along.
- **The history:** the README tells how Olm came to be, and why one commit. It runs from
  Hammerspoon's `hs.chooser` to the canvas chooser, then the Olm spoon with its core and plugins,
  the swift chooser, and Olm.app leaning on Hammerspoon over the bridge, to Olm alone. It thanks
  Hammerspoon and links to it.

Drafted as `app/README.md` from the git history, so it moves with `app/`. It is written as of the
day the bridge is retired, so it is brought up to date at the move.

Spotlight still listing two Olms after the stale bundles went: Olm offers Spotlight nothing of its
own, and Launch Services holds one Olm. The second entry is Spotlight's memory of a deleted copy,
cleared by a reindex, which needs a password, so it is left to Milos.

## 2026-12-09 23:29, 9.2d3 checked live, and 9.2d4, the launcher's whole catalog built in the app

Run on Milos's "proceed with test yourself and developing features", with Hammerspoon quit.

**What the test drove.** A small Swift tool posted the keys and read Olm's windows through
accessibility, checking that the list was up before each key.
- Neither the list nor the preview pane exposes its highlight, so the app now logs each list key it
  answers alone: `~/.olm/log/held-keys.log`, giving the verb and where the highlight went.
- One false failure: the tool's held-key events carried modifier flags left from its own Hyper
  presses, so Caps Lock+J looked like Hyper+J and opened Emoji. A real Caps Lock press carries
  none. With clean flags, every key passed.

**Results:**
- Hyper's modifier half: Hyper+X opened Clipboard, and J, J, K moved the highlight to rows 2, 3, 2.
  X closed it.
- The held half, Caps Lock: the same keys gave the same results.
- The Globe key: it opened the input source list, which settled and switched to the previous
  layout. A second press switched back.

**9.2d4.** Built after the test. The launcher read its catalog from Hammerspoon's
`~/.olm/run/launchercatalog.json`, so it opened alone only because that file was still on disk.
With `catalogInApp` on, the app now builds the whole catalog itself, `ownShare`:
- the rows and the typed gate it already built;
- each app's subtitle, from the app toggler's keys and the bundle ids in `apps.toml` with this
  machine's ids laid over them, plus System Settings' General pane, `CatalogBuild.ownApps`;
- the usage kinds, from the launcher manifest's `ranking.ignoreUsage` unless `plugins.toml`
  moves it;
- its own bundle as the one never promoted.

The catalog shadow now compares the apps and the usage kinds too. It read 0 differences across 101
rows, 19 apps and the typed gate. With the file moved aside, the launcher opened alone with 226
rows, Finder wearing its Hyper key. The file was then put back.

**Found:**
- **This Mac's Spotlight index is read-only.** It never indexed `/Applications/Olm.app`, so it
  cannot drop the deleted copies either. That is why Spotlight lists two Olms. It is also why
  `check-dependencies.sh` now warns that olmapp is missing: it asks Spotlight by bundle id, and
  only the deleted cache copies had been indexed. `mdimport` does not help. `sudo mdutil -E /`
  rebuilds the index, Milos's to run.
- **A slow Hammerspoon start.** Started again with `env -i open`, it raised a window at launch and
  only created its Lua state a minute later. The keys were handed over once it loaded.

## 2026-12-09 23:38, 9.2e1, the launcher's catalog scopes answered in the app

With the catalog the app's own, 9.2d4, the only typed queries still asked of Hammerspoon were scope
words with no hand over:
- `?`, the alias directory, already the app's since 9.2c3;
- `u` and `tmux`, Tmux Sessions, staying Hammerspoon's by Milos's call;
- `a`/`app` and `w`/`window`, the launcher's own catalog scopes.

The catalog scopes are now answered in `NativeLauncher` from the rows this open built, filtered to
the kind each one narrows to, as Lua's `rowsOfKind`, while the app runs the picks. A pick inside
one is not remembered, as a Lua scope row is not.

Checked live against Hammerspoon's `bridgeTypedRows`: `a saf` gave Safari, and `w left` gave
Left Half, Move Left and Halves, Left and Right, the same rows in the same order.

System Settings' pane scope has no word by default and is not in the app's scope table, so a word
a person gives it in `keymap.toml` is still Hammerspoon's to answer.

Unit conversions and window sizes were already the app's, since 6.10. So typed rows need
Hammerspoon only for Tmux and a person's word for the pane scope.

## 2026-12-10 00:22, 9.2e planned call by call, and 9.2e2, every row the app lists it runs

The plan for retiring the bridge is in `docs/DESIGN-APP-ALONE.md`, under "9.2e call by call". It
counts 27 kinds of call to Hammerspoon, 9 kinds of notification from it and 7 files Hammerspoon
writes. They are split into 9.2e2 to 9.2e7, each checked live with Hammerspoon quit before the next.

**9.2e2.** The app's own catalog held rows only Hammerspoon could run:
- Lock Screen and Sleep, the launcher's actions, plus the Lock Screen key: now the app's.
  `SystemActions` calls what `hs.caffeinate` calls: `SACLockScreenImmediate` from the login
  framework, and IOKit's `IOPMSleepSystem`. A failure is said on a toast. They run as
  `olm://launcher?do=lock` and `do=sleep`, the launcher being an owner the app always runs,
  `CatalogRun.always`.
- Hammerspoon's four settings lists, Olm Theme, Olm Placement, Olm Chooser and Olm Plugins: leave
  the app's catalog, since Olm Settings covers each.
- The App Launcher row: leaves it too. Hammerspoon's launcher shows it for this one.
- Tmux Sessions, with its words `u` and `tmux`: leaves the catalog and the scope table, by Milos's
  call, `CatalogScopes.leftOut`. The fixtures hold the app to Hammerspoon's recording less it.

Checked live: `olm` in the launcher lists no settings list of Hammerspoon's, `tmux` finds nothing,
and Lock Screen is listed with its key. The two functions resolve on this macOS. Neither was run,
since running them locks or sleeps the Mac, so the first real press is Milos's.

The catalog shadow now reports these rows as differences, which is intended. The shadows go in 9.2e7.

## 2026-12-10 07:37, 9.2e3, the keys always the app's, and Hammerspoon's Olm off on this Mac

Milos's call on being asked how to roll it out: stop Hammerspoon's keys. Build 9.2e3, turn this
Mac's `hammerspoon` piece off, quit Hammerspoon, and run Olm.app alone from now on.

**9.2e3.** With `keysAlone` on, the app claims its keymap and held keys at launch and keeps them
whether or not Hammerspoon runs:
- `HammerspoonPresence`, the watch of Hammerspoon's process from 9.2d1, is gone.
- A socket closing drops none of the app's keys.
- A list key is answered on the app's own list whenever `keysAlone` is on.
- Off, Hammerspoon hands the keys over as before, the way back while the bridge remains.

**On this Mac:** `src/machine.sh set hammerspoon off`, and Hammerspoon quit. Its Olm stays in the
repository, untouched, and nothing was removed. The app then held hyper 37, meta 16 and plain 3.
Clipboard opened, moved and closed through both halves of Hyper.

**Left to Milos.** Hammerspoon is still a login item. Removing it from here was refused by the
session's permission check, so it is for Milos to remove, in System Settings, General, Login Items.
Otherwise it starts at the next login and competes for the keys.

**Gates.** `test/units.sh` runs through a live Hammerspoon, so it cannot run on this Mac any
more. This change is Swift alone. Until 9.2e7 settles what the Lua gates become, a change to the
spoon's Lua needs Hammerspoon started for its units, then quit again.

## 2026-12-10 07:49, 9.2e4 begun, the shadows that read Hammerspoon's files removed

Each file Hammerspoon writes that the app still read was read for one of two reasons:
- a shadow comparing the app's own answer with Hammerspoon's;
- a fallback used only while a `migration.toml` switch is off.

Every one of those switches is on, so this commit removes the shadows that read the files:
- the look, `chooser.json`;
- the settings, `run/settings.json`;
- the keymap, `keymap.json`;
- the bars, `<tool>keys.json`;
- the catalog, `launchercatalog.json`;
- the keys page, `keypage.json`.

Their timer and their `olm://` links go too. The fallbacks go with the switches in the next
commit. The ranking shadows of the launcher and File Search are fed over the bridge, so they go
with it in 9.2e7.

Asked by Milos the same morning: before the move to its own repository, a hands-on pass with
Hammerspoon quit and kanata stopped, over Hyper, Meta and Super. The app sets the key remap itself,
Caps Lock to F18 and Right Option to F16, so with kanata stopped the held keys still reach it. Super
binds nothing by default, so testing it needs a chord on it for the pass.

## 2026-12-10 08:07, 9.2e4, every migration switch settled on, migration.toml read no more

The app no longer reads `migration.toml`. Every switch it read is settled on in code:
- `settingsInApp`, `lookInApp`, `barsInApp`, `leadersInApp`, `sheetHoldInApp`,
  `sheetsLaidInApp`, `toastsInApp`;
- the key switches, `windowsInApp`, `appCatalog`, `launcherFlip`, `catalogInApp`,
  `appToggler` and `keysAlone`;
- `appKeys`, as meta, hyper and plain;
- `serves`, as the 21 tools it named, `AppDelegate.servedTools`.

A setting whose `liveWhen` names a switch is live. So none of the fallbacks to Hammerspoon's files
can run any more. Their code goes with the bridge in 9.2e7. The file stays in `dotfiles/olm` for
Hammerspoon's Olm until then.

Milos clarified the hands-on pass: it is due as soon as Olm.app works alone with Hammerspoon quit,
which it does, rather than after the bridge is gone. It is handed over after this commit, with the
window role on Super for the pass.

## 2026-12-10 08:15, two key bugs found preparing the hands-on pass, a role moved to Super

Preparing Milos's pass, the window role was put on Super for it, `window = "super"` in
`keymap.toml`. That edit is uncommitted and is reverted after the pass. The app then fell short of
Hammerspoon's Olm twice.

1. **The window keys were dropped from META and claimed nowhere.** `appKeys`, the leaders the app
   claims on, was the migration's fixed `meta, hyper, plain`. It is now every leader the keymap
   holds plus the plain one, so any role moved to any leader is claimed. After the fix the app held
   hyper 37, super 16, plain 3, and remapped Right Command to F17.
2. **META kept its held key and remap with no key on it, so Right Option stayed F16.** Hammerspoon
   serves and remaps only the leaders in use. Now the app does too:
   - It serves a held leader only when `KeymapBuild.leadersInUse` names it.
   - `HIDRemap.merge` takes out, exactly as written, the app's own entry for a leader it no longer
     serves. Another tool's entries stay.

After both fixes the table held Caps Lock to F18 and Right Command to F17 only.

## 2026-12-10 08:33, the hands-on pass, first findings

Milos's pass, with Hammerspoon quit and kanata stopped, found these.

1. **Hyper and W said "Olm has no plugin called browsertabs".** A key's URL lowercases the tool's
   name, and two tools are filed under ids with capitals, `browserTabs` and `dockAutoHide`. While
   Hammerspoon sent those keys it spelled the id. Now a URL's host and a `tool` URL's name are
   matched whatever their case, `AppDelegate.toolName`.
2. **The secure-input toast was long.** Milos wants only what is happening. It now reads
   "Safari holds secure input", or "Secure input is on" when the holder is unknown, the same for
   every leader. Super said it. Whether Hyper said it is to be checked on the next round.
3. **Globe did nothing.** The 2026-10-25 measurement of the Globe tap as code 179 was made through
   kanata. With kanata stopped, how the physical key reaches the app is unmeasured. A listen-only
   probe that records only codes 63 and 179 goes to the next round.
4. **Olm Settings "does not work".** The window opens and its service saves in the app. What fails
   is to be asked.
5. **Milos asked for the key conflict rule:**
   - a plugin's keys are proposals;
   - a key never points at a plugin that is not there;
   - keys in conflict are shown in red in Olm Settings, and none of them works until it is resolved.
   This differs from today's keymap rule, where the person's chord wins a default's slot with a
   routine line. To be designed before it is built.

The window role was moved back to Meta, `keymap.toml` as committed, for a Meta round.

## 2026-12-10 09:15, the hands-on pass, the Meta round

Milos, with Hammerspoon quit and kanata stopped:
- META on Right Option: its sheet and every window key worked.
- Globe cycled the input sources. The probe saw none of its presses, so how the key arrives without
  kanata is still unmeasured, and it works.
- Hyper and W, after the fix, and Command and comma: no fault reported.

Not yet confirmed is Hyper's toast under secure input.

## 2026-12-10 09:29, 9.2e5, Olm Settings the app's alone

Olm Settings' service saves every change in the app's own store, `~/.olm/settings.json`, and
applies it in the app. Gone:
- `SettingsTeller`, which told Hammerspoon each change, and with it `setting`, `settingsDone`
  and `settingsImport`;
- the `settingsInApp` switch;
- the one-time fill from `~/.olm/state/settings.json`, the store Hammerspoon's Olm keeps.

A new machine starts from the defaults, and an import reads a file the person chooses. The share,
the window settings and the look are built from the app's store alone.

Checked live: `olm://settings?do=set` for placement answered ok after a restart.

Moving Hammerspoon's store to `~/.hammerspoon/olm/settings.json` is Lua work, done with the
spoon's side of 9.2e7.

## 2026-12-10 09:39, 9.2e6 and 9.2e7a, the app holds no bridge

Olm.app no longer opens `~/.olm/run/bridge.sock` and asks Hammerspoon nothing. The launcher,
`NativeLauncher`, takes the app's own lists by name in place of the two Hammerspoon launchers it
wrapped: its catalog is `ownShare`, its typed rows are the app's, its icons are `CatalogIcons`
alone, its memory starts empty on a machine that has none rather than being seeded, and a row it
has no way to run is said on a toast and logged, never handed back. The launcher shadow, the file
search shadow, the run shadow and the memory shadow went with it, and `olm://tool` for a tool the
app holds no list for is explained by the plugin host. The held keys are the app's alone, a row
only Hammerspoon's Olm runs said on a toast. The key owner's release and reclaim answer locally.
Toasts never fall back to Hammerspoon: a colour or report toast that cannot show is said as a plain
message, and one that cannot show at all is logged. A web link no plugin takes opens in Safari. The
applications notices, `appsChanged` and `appsReady`, are gone. External plugins keep `BridgedLevel`,
`Frame`, `Listener` and `JSON`, so those stay in the OlmBridge module. The design said
`BridgedLevel` would go, and that no longer holds while the external plugins use it.

Checked: the app builds, olm-launcher-check 77 and olm-keys-check 133 with no failure, olm-fixtures
6388, the dry gate and the goldens clean. Restarted with Hammerspoon quit, Olm.app holds hyper 37,
meta 16 and plain 3. The launcher has no off screen door, so opening it and running rows is left to
Milos's hands-on pass. Hammerspoon was found running again at 09:39 and quit, as Milos asked.

## 2026-12-10 09:48, 9.2e7b, the bridge's files out of the app

`Bridge`, `BridgedLauncher` and the socket's `Listener` are deleted from the OlmBridge module. What
external plugins need stays there: `BridgedLevel`, `Frame` and `JSON`. `BridgeError` moves next to
`BridgedLevel`, and the plugin hello's protocol number is `PluginProtocol.version`. The key shadow, which
paired each press with what Hammerspoon ran and ran a half-second timer to do it, is gone from the
app. `olm-bridge-check` and `test/bridgecheck.sh` are deleted. The check's parts that tested the app
rather than the bridge, the cycle rules, the Olm Settings share and the application scan, are kept
as `olm-app-check`, 60 checks, run in the dry tier by `test/olmappcheck.sh`. Checked: the app builds,
olm-app-check 60, olm-launcher-check 77, olm-keys-check 133, olm-fixtures 6388, the dry gate and the
goldens clean. After a restart Olm.app holds hyper 37, meta 16 and plain 3, and no bridge.sock exists.
The other shadows, `AppShadow`, `WindowShadow`, `DPShadow` and `CBShadow`, still log beside work
the app does for real, and leave in their own step.

Hammerspoon was found running again, started at 09:43:51 by something the log does not name, and
was quit. It is not this repository's setup-olmapp.sh.

## 2026-12-10 10:26, 9.2e7c, the shadow logs out of the app

Every shadow that compared the app with Hammerspoon at run time is gone: `Shadow` and `ShadowTee`,
`KeyShadow`, `AppShadow`, `WindowShadow`, the clipboard's `CBShadow` and Display Profiles' `DPShadow`,
with the `~/.olm/log/shadow-*` files they wrote. The clipboard always captures in the app, since
`servedTools` names it, so its shadow branch could not run. What the app and window shadows logged
that is worth knowing alone, a window refusing the frame asked, a placing press whose window never
came forward, a press run without Accessibility, is now a plain log line. `WindowShadow.action`,
which routes a window key, moved to `WindowRun.action`. The parity checks the check programs run
against what the Lua side recorded, `KeymapShadow` and `ListShare.shadow`, stay, since they guard
against a feature lost between the two Olms. The test that the app's display read matches
displayplacer's stays, comparing the two directly.

Checked: olm-apps-check 98, olm-app-check 60, olm-launcher-check 77, olm-keys-check 128, olm-fixtures
6374, the dry gate, the goldens and check-dependencies clean. Olm.app restarted holds hyper 37, meta 16
and plain 3.

Found the same morning: Hammerspoon kept starting during Milos's pass because `runtime-probe` and
`test/swiftpane.sh` looked it up with AppleScript's `path to application id`, which launches it.
`decisions/lua-version-align.md` has the fix. The order of the last steps follows Milos's ask for the
most correct way: everything inside the app first with Hammerspoon kept quit, then the spoon's side in
one announced session, since its units need Hammerspoon running and Hammerspoon clears the key remap
as it quits, so Olm.app is restarted after it.

## 2026-12-10 10:50, 9.2e7d, the bridge out of the spoon

`host/bridge` is gone with every hook into it, so Hammerspoon's Olm runs as it did before Olm.app
existed: `lib/keyshare.lua`, the key engine's release, suspend and serve machinery, the `inApp`
manifest field, the list, bar, action and look shares, `served` in the secure notice, `forwardTo` in
the app focus lib, the file search history words, the window manager's run report, and the
`[bridge]` block of `plugins.toml`, which was the only reason Lua read `migration.toml`. The tests
of those, `test/bridge.lua`, `bridgeserve.lua`, `bridgereplay.lua`, `keyshare.lua` and the
transcript fixture, went with them. The pane encoder the sheet grid and toast fixtures record
through moved to `lib/paneencode.lua`, since those fixtures hold the app's ports to Lua.

Decided: Hammerspoon's settings store stays, `~/.olm/state/settings.json`, apart from the app's
`~/.olm/settings.json`. The plan's Next line named it as going, which was wrong: Hammerspoon Olm
keeps its own Olm Placement, Olm Theme and plugin switches, and the two Olms share no store.
`liveWhen` in the settings lib stays, a format the settings record still writes.

Decided: the rows and the list the bridge module declared for the app, Quit Olm App, Olm Settings
and the external plugins' list `olmAppPlugin`, are the app's own, `app/Sources/OlmKeys/AppOwn.swift`,
under the identity `olmapp` in place of `bridge`. CoreSurfaces, CatalogIcons, CatalogDeclarations
and the key page lay it over their recorded tables, and olm-fixtures holds only the recorded part,
`recordedOwners`, `recordedIcons`, `recordedSheetPlan` and `CatalogIcons.recorded`, since no
manifest declares it. The App Launcher row, Hammerspoon's door into the app and gated off in the
app, is gone. Renaming the kind loses no remembered pick, since the Olm group is in `ignoreUsage`.
Rejected: keeping a declaration-only Lua module for those rows, which would leave Hammerspoon
declaring Olm.app's rows.

Bug found: `apptoggler`'s own placement fell back to the raw place table where Lua could do none
of it, an `and/or` with a nil middle, so a place naming only a display reached the placement step
as a table. Fixed with an explicit branch, pinned by `test/appfocus.lua`.

Belief corrected: `actionsInApp` was put back on the Lua side for a moment as the app's surface
format. Nothing in the spoon declares it now, so it lives on `AppOwn`'s surface alone.

Checked offline: the dry gate, the goldens refreshed and read, every change a bridge row, list key
or key page entry leaving, fixtures 5107, olm-fixtures 6370, olm-app-check 60, olm-apps-check 87,
olm-keys-check 128, olm-launcher-check 77 with its counts moved to 98 recorded rows. olm-plugin-check's
timing cases failed with the load average at 13 and a simulator running, its no-plugin baseline
included, and nothing in `OlmPlugins` changed.

The live session, 10:50 to 10:55: Hammerspoon started, its console showed one keymap problem,
`hyper+0 = "bridge.launcher"` in this machine's `hammerspoon-apps.toml`, Hammerspoon's key for
Olm.app's launcher from step 3.2. It is gone with the bridge, the app never held it and opens its
own launcher on Hyper and Space, so the line left this machine's file and `setup-hammerspoon-apps.sh`
made it live. The units found four cases testing what this step removed, the launcher's
`bridgeChoose`, the registry's `serveOpen`, frecency's export and merge with the engine's `held`,
and Display Profiles standing aside, so `launcher-bridgechoose.lua` went, the others lost those
parts, and the launcher's and file search's `watch` and `held`, the shadow's readers, went with
nothing left calling them. After that the console read no problems, apart from the hotkeys Olm.app
already held, and the units ran 2227 assertions with none failing. The catalog recorded live
matched the hand-edited fixture, 98 rows, but for five values that follow the keyboard layout and
the selection at the moment of recording, so the hand-edited file was kept. Hammerspoon was quit
and Olm.app restarted: Caps Lock to F18 and Right Option to F16 remapped again, and the app holds
hyper 37, meta 16 and plain 3, as before.

## 2026-12-10 15:44, 9.2e7e, the migration switches out of the app, with migration.toml

Every switch of the move, settled on in code at 9.2e4, is gone from Olm.app with the path its off
side took: `KeySwitches`, `barsInApp`, `leadersInApp`, `sheetHoldInApp`, `sheetsLaidInApp`, the
keymap's `windowsInApp` and `appCatalog`, `WindowsSwitch`, the catalog share's `inApp`, and the
`alone` mode of `KeyOwner` with its release and reclaim words, so the owner claims what the app's
keymap names and nothing else. The files those paths read are no longer read: Hammerspoon's
`chooser.json` behind the look, every `<tool>keys.json` behind the bars and the external plugins'
bars, `keymap.json` behind the key take and the Applications page, the default `run/settings.json`
and `state/settings.json` of `SettingsShare`, and the sheet notification that `takeSheet` and
`olm://sheets?do=compare` compared, both gone. The one list the switches still meant, the tools the
app serves, is `AppDelegate.servedTools`. `migration.toml` left the `olm` package and this Mac's
`~/.config/olm`. No Lua read it.

Bug found: the app catalog's seed read Hammerspoon's `keymap.json`, so a Mac running only Olm.app
seeded no app key and Hyper opened no app at all. The seed reads the app keys Olm's own keymap gives
now, this machine's `machine/apps.toml` laid under `keymap.toml`, `keymapAppKeys`, with the styles
of `apps.toml` as before. This Mac was seeded on 2026-11-23, so its table is unchanged, and the new
seed is checked by reasoning and `olm-apps-check`'s seed cases, not on a fresh Mac.

Bug found: since 9.2e7a nothing named the leaders whose sheet the app shows on a hold of their
modifiers. The bridge's release had called `sheetHoldTaken` and the stand-in release did not, so a
leader reached as modifiers, kanata's Hyper and META, showed no sheet. Every take of the keys now
names them, `sheetHoldWant`, and `~/.olm/run/sheet-hold.json` reads hyper and meta after the
restart. Kanata is stopped for the hands-on pass, so the hold was not felt.

Belief corrected: 9.2e5 said nothing is read from Hammerspoon's store. Olm.app's plugin host still
took Browser Switcher's favourites from `~/.olm/state/settings.json` once, and its Data page listed
that file as its own row. The one-time take is gone, and the file is listed as what another Olm
wrote, which Remove All leaves alone.

Checked offline: the dry gate, fixtures 5107, olm-fixtures 6370, olm-app-check 60, olm-apps-check
87, olm-keys-check 126 and olm-launcher-check 75, each fewer by the checks of a field that left,
`swift build`, and the dependency check. The units were not run, since no Lua and nothing
Hammerspoon reads changed and Hammerspoon stays quit for the pass. Olm.app restarted on the build:
hyper 37, meta 16 and plain 3, both held keys served, as before.

## 2026-12-10 16:18, key conflicts built, docs/DESIGN-APP-KEYCONFLICTS.md

**The rule lives in Olm.app alone.** `KeymapBuild` stays the line-for-line port of `lib/keymap.lua`,
held to its fixtures, so Hammerspoon's rule is unchanged. `OlmKeys/KeyConflicts.swift` reads what
the build answered:
- **The proposals.** The same build with none of the person's keys.
- **What the full build binds.**

A proposal is a conflict in two cases:
- **Already used.** A person's key holds its slot, and the person did not give that action keys
  of their own.
- **In conflict.** Two proposals ask for one slot and no key of the person's holds it. Both are
  taken out of what is bound, so a key never answers by order.

A proposal the person moved or freed is not a conflict.

**Switched-off plugins.** `AppKeymap.build` lays out no proposal of a plugin switched off, by Olm
Settings' `plugins.off` or `plugins.toml`'s false. A person's key naming that plugin waits, with
one routine line. So a key never points at a plugin that is not there.

**Where conflicts show.** Each conflict is logged at every take. Olm Settings reads them through
`SettingsKeys.conflicts` and shows them:
- **The row.** On the plugin's Shortcuts card and on the Window Management page, red on a red
  fill. The mark is before the chord it proposes, and "Already used by" or "In conflict with" is
  under the title, with Remove.
- **The counts.** A mark and a count beside the plugin's name in Plugins and on each sidebar
  section.
- **The first page.** A Key Conflicts card on the window's first page, each row with a way to its
  page.

The parts are `ConflictFill`, `ConflictNote`, `ConflictChord`, `ConflictCount` and `CardList`'s
`conflicted`, in `Components.swift`.

**The red.** Asked of Milos first, since the design named a red role. The answer was macOS's own
system red, `Color.red`, which follows light and dark. No ninth role was added to the eight, and
the mark and the words carry the meaning without colour.

**Bug found.** The first build trapped at launch, `dispatch_assert_queue`. The reader of
`plugins.toml`'s switches was a closure made in `applicationDidFinishLaunching`, which Swift isolates
to the main actor even when marked `@Sendable`, and the bars build a keymap off the main thread. It
is a nonisolated static function now, `AppDelegate.offInPluginsFile`. The restart script said
"restarted" while the app was down, so after a restart the running process is checked, never the
script's line.

**Not done.**
- An app toggler proposal, Finder's, is counted and listed on the first page, but the Applications
  page draws no red row for it yet.
- A switched-off plugin's launcher rows and background work are not part of this rule, which is
  about keys.

**Checked offline.**
- olm-keys-check 136, ten new: the displaced proposal, a clash, a clash ended by moving one, the
  person taking a clashing chord, and a switched-off plugin with a waiting key.
- olm-app-check 60, olm-launcher-check 75 and olm-apps-check 87.
- `suite.sh dry`: fixtures 5107, olm-fixtures 6370, goldens match, dry gate 0 findings.

**Checked live.** Olm.app on the build: hyper 37, meta 16 and plain 3, as before, both held keys
served. Rough arithmetic over this Mac's files finds no proposal displaced, so its Settings shows
no conflict today. No screen was looked at. The units were not run, since no Lua changed.

### 2026-12-10 19:31, key conflicts tried live, and a saved none drops the proposal

Tried on this Mac by Claude, Milos's go ahead "do tests yourself", read through accessibility with
no key posted. A temporary `"hyper+p" = "caffeinate.open"` in keymap.toml, Olm.app restarted, gave
what the design says: the Key Conflicts card on General reading VPN · Open, Hyper P, Already used by
Keep Awake · Open, the sidebar's mark helped One key in conflict, its gear opening the VPN page,
whose Open row carried the same words and a Remove link.

**Bug found.** Remove saves `vpn.open = false` and the row turned to Suggested Hyper P, but the
conflict stayed in the sidebar and the card. `savedKeys`, the port of the root's, drops only the
chords the keymap file gives an action, so the plugin's proposal stayed laid out, displaced, and a
saved none could never clear a suggested key at all. `AppKeymap.build` now leaves out the proposals
of every action saved as none, Olm.app's alone, KeymapBuild still the port. Three checks in
olm-keys-check, 139. Live after the fix: no conflict, no mark, no card. The test line and the
settings store were put back, and Olm.app relaunched on Hyper 37, META 16 and 3 plain, as before.

**Noted, not changed.** Olm.app reads keymap.toml at launch and on a change saved in Olm Settings,
not when the file changes, so an edit to the file waits for the next launch.

### 2026-12-10 20:23, 9.4 done, Olm.app in a repository of its own

Milos's calls of 2026-12-10, asked when the step was planned, each the recommended one: the files the
app built from in the spoon are copied into the new repository at the move and owned there, the
Lua-recorded fixtures go with it frozen as its own regression tests, mdj-env installs it from a
local checkout beside it, `../olm`, skipping with a closing note where it is missing, and
`~/.config/olm` stays mdj-env's `olm` package.

**Done.** `~/Development/personal/olm`, one commit, `3bcb224`: the app's sources, the chooser
library as `Chooser/` without its Lua seam, `Resources/` for the emoji dataset, the browser
scripts and the index helper, `test/fixtures` and the check runners, `test/check.sh` running them,
the 41 design notes and an AGENTS.md. The spoon's dry gate rules that read Swift, look, motion,
kbd, glyph and names, are ported as `olm-gate`, proved against a probe file breaking each. The
Mullvad test data naming a city and one home path in a thumbnail check were replaced there, the
thumbnail's expected name recomputed by the same MD5. Every check passes there: olm-fixtures 6370,
keys 139, launcher 75, app 60, apps 87, the index, the gate 0 findings. `src/setup-olmapp.sh`
built Olm.app from it, signed with this Mac's certificate, and it runs on Hyper 37, META 16 and 3
plain.

**Left mdj-env.** `app/`, the eight `test/olm*.sh` runners and `test/pluginkit`, and the two gates
that only read the app, `drygate-actions.lua`, the Lua and Swift twins' parity, and
`drygate-glyph.lua`. The look and kbd gates read the spoon's own Swift alone.

**Kept.** Hammerspoon's file search compiles its index helper with the shared search's Swift copy,
which was the app's file, so the spoon has its own, `lib/chooser/Match.swift`, the root's
`matchsource`, and `test/fileindex.sh` builds the helper in `suite.sh dry`. The `DESIGN-APP` notes
stay as the record of the migration, cited by some 150 comments, the olm repository holding the
living copies. A path `olm/Sources/...` or `olm/Plugins/...` in the spoon names that repository's
file. The units were not run, Hammerspoon being quit on this Mac.

### 2026-12-10 20:31, the config followed by Olm.app

The gap noted at 19:31, Olm.app reading keymap.toml only at launch, closed in the olm repository,
`660d865`, `Sources/Olm/ConfigWatcher.swift`: the folder ~/.config/olm and every folder its
stow links resolve to are followed, a burst told once half a second after its last event, and a
change takes the keys again and redraws an open Olm Settings. Found on the way: the list bars' and
the leader sheets' caches stamped the keymap.toml link itself, whose time never moves, so an edit
never reached them before a restart. They are timed where the link points now, as the share and
the look already were. Tried live with no restart: the temporary Keep Awake line in keymap.toml took
the keys again and showed the conflict, and putting the file back cleared it in the open window.

### 2026-12-10 21:21, the separation finished

The olm repository is `milosdjakovic/olm` on GitHub, private, MIT licensed, its README carrying
install steps, and `release.sh` builds the zip a release carries, signed ad hoc by the bundle id so
a person's permissions survive an update, never with the certificate of the Mac that built it. Its
first release, v0.1, was downloaded back and its SHA-256 checked. Notarization, which needs an Apple
Developer ID, was turned down by Milos for now, so a first open needs Open Anyway.
`src/setup-olmapp.sh` names the repository's address where `../olm` is missing. The swift chooser's
`Package.swift` header no longer says Olm.app is built on it. The caches only the app's old home
used, `~/.olm/cache/olmapp-package`, `olmapp-package-port`, `olmapp-test`, `swiftchooser-package`
and `bridge`, the bridge's pictures for Hammerspoon's Olm.app connection, were removed, about
3.5 GB, the dry suite rebuilding `swiftchooser-package` as its own scratch.
