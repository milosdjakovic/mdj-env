# Plan, Olm as an app of its own

Written 2026-11-05. The goal is the one Milos stated. Olm becomes a native macOS app that needs
no Hammerspoon, with a launcher that runs no Lua and never lets a search hold up typing, leader
keys built in so kanata and Karabiner are no longer needed, built in plugins written natively and
extensions beside them on a plugin API comparable to Raycast's. It gets there in small steps.
Olm.app is built first and runs beside Hammerspoon, kanata and the Karabiner driver, and each step
moves one responsibility across. The decision record is `decisions/olm-standalone.md` at the
repository root.

The end is two independent products, stated by Milos on 2026-12-01. Olm.app works with no
Hammerspoon, and Hammerspoon's Olm keeps working on its own, on a machine running either or both.
Either may take a key or a list from the other, as any two apps that want the same shortcut do, but
neither ever starts, quits or opens a window in the other. Hammerspoon stopped starting Olm.app the
same day.

Olm.app is built out of the spoon, and the spoon stays fully working all the way through and after,
stated by Milos on 2026-12-02. Once everything is extracted, Olm.app moves to a repository of its
own, and the spoon stays here as a standalone, self sufficient package that needs nothing from the
app and carries nothing for it. Hammerspoon's Olm works as it did before this project began. It is
managed through its files and has no settings window. Its four settings lists, Olm Chooser, Olm
Placement, Olm Theme and Olm Plugins, are back in its launcher since 2026-12-02, ⌘, does nothing in
its lists, and the Quit Olm App and Olm Settings rows show only in Olm.app's own launcher.

The route has a resting point, the end of stage 3, where Olm.app is its own thing. It owns every
list a person opens, the typing, the search and the navigation, on threads of its own, and it
reaches Hammerspoon as a dependency for keys, app switching, window management and every plugin
not moved yet, while kanata and the Karabiner driver stay as they are. Work can stop there for as
long as wanted, and everything after it is optional and taken at any pace.

## Progress

**Closed on 2026-12-11.** Olm.app lives in its own repository since 2026-12-10, step 9.4, and its
work is recorded there by the project flow: `flow status` in that checkout, the backlog in its
GitHub issues. The steps still open below were carried there as inbox issues #1 to #7 on
2026-12-11. This file is the record of the migration and is no longer updated.

This list is the one place progress is kept, so any session on any machine starts here. A step is
ticked in the same commit that finishes it, with the date and the short hash of that commit after
it, and the Next line moves to the step after. A step started and not finished stays unticked and
gets one line under it saying where it stands and on which branch. A decided open question is
ticked with what was decided, and the decision goes into `decisions/olm-standalone.md` in the same
commit.

Next, as of 2026-11-29. The order Milos agreed on 2026-11-29: 8.1 and 8.2 first, so every tool still to port reads its settings from the config the app owns rather than from a share Hammerspoon writes for it, which would be wired once per tool now and again after 8.2. Then the rest of stage 6, 6.4 Workspaces, 6.5 the clipboard, 6.6 emoji, 6.8 input sources, 6.9 text case and 6.11 System Settings panes, then stage 7, display profiles first, and 8.3 to 8.7 last, as the steps that let Hammerspoon be switched off in stage 9. 8.1 is decided, `docs/DESIGN-APP-CONFIG.md`, and 8.2 is done but for the watcher, Hammerspoon and the app reading `~/.config/olm` and the Lua config removed on 2026-11-30, the watcher built with the first setting the app reads once rather than on each open. 6.4 Workspaces is done 2026-12-04, `docs/DESIGN-APP-WORKSPACES.md`, served by the app since 2026-12-02, with opening closed apps on apply, plugin descriptions, and Remove on a layout's page excluding the app. Next in stage 6: 6.5 the clipboard, designed and 6.5a built on 2026-12-04, 6.5b the store and the media built on 2026-12-04, 6.5c the monitor in shadow built on 2026-12-04 and logging, 6.5d the list, the preview pane and the paste built on 2026-12-04, 6.5e Append Copy and Paste Next built on 2026-12-04 and waiting on Milos's trial, 6.5f the flip built and tried on 2026-12-04. 6.6 emoji designed, 6.6a the pure half, 6.6b the pick memory in a file and 6.6c the list in the app and 6.6d the flip built and tried on 2026-12-04, committed `c8b48482`. 6.7 menu search was done on 2026-11-29. 6.8 input sources designed, built to its flip and tried on 2026-12-04. 6.9 text case designed and 6.9a the pure half built on 2026-12-04, 6.9b the order in a file built on 2026-12-05, 6.9c the list in the app built on 2026-12-05, 6.9d the flip built and tried on 2026-12-05, so 6.9 is done. 6.11 System Settings panes built and tried on 2026-12-05, so stage 6's steps are all built. Stage 7 began on 2026-12-05 with display profiles, designed, 7.1a to 7.1d built and the store moved into `~/.config/olm`, Milos's trial at a desk with a monitor waiting. Tmux sessions is skipped on purpose, so VPN is next, designed and 7.3a, the pure half, 7.3b, the state in files, 7.3c, the list in the app, and 7.3d, the flip, built and tried on 2026-12-05, so 7.3 is done. Wi-Fi is done on 2026-12-06, 7.4a to 7.4d built and tried, with Olm's own keychain copy of typed passwords and the Data page in Olm Settings. Audio and volume is done on 2026-12-06, 7.5a to 7.5c built and tried, `docs/DESIGN-APP-AUDIO.md`. Dock auto hide is done on 2026-12-06, 7.6a to 7.6c built and tried, `docs/DESIGN-APP-DOCK.md`. Speed test is done on 2026-12-07, 7.7a to 7.7c built, flipped and tried, `docs/DESIGN-APP-SPEEDTEST.md`. Processes is designed on 2026-12-07, `docs/DESIGN-APP-PROCESSES.md`, and 7.8a, the pure half, built; 7.8a to 7.8c built and tried on 2026-12-07, so Processes is done, `docs/DESIGN-APP-PROCESSES.md`. Obsidian is designed on 2026-12-07, `docs/DESIGN-APP-OBSIDIAN.md`, flipped to the app and tried by Milos on 2026-12-07, so Obsidian is done. Browser tabs is designed on 2026-12-07, `docs/DESIGN-APP-BROWSERTABS.md`, and 7.10a, the pure half, 7.10b, the state in files, and 7.10c, the list in the app, built, and 7.10d, the flip, done; Milos's trial is next. Screen Capture is designed, built and flipped on 2026-12-07, 7.11, `docs/DESIGN-APP-CAPTURE.md`, and tried by Milos the same day, OCR working. Color Picker, the last of stage 7, is designed, built and flipped on 2026-12-07, 7.12, `docs/DESIGN-APP-EYEDROPPER.md`, and tried by Milos on 2026-12-08, so every tool of stage 7 is built. 8.4 began on 2026-12-08, 8.4a the pure half and 8.4b the app's settings in shadow built, then 8.5 the look, then 8.4d the flip and 8.4c Hammerspoon's own store after it, `docs/DESIGN-APP-SETTINGS.md` under Step 8.4. 8.3 is done, the keymap in the app, and 8.4 is decided, two settings stores, and waits for the tools. Waiting on Milos's trial: 5.1, 5.2, 5.3 the plain combinations, 6.2 and 6.2b, and Olm Settings from S.2. Done most recently: 6.7 menu search, 6.10a to 6.10d.

Stage 0, contracts
- [x] 0.1 The decision record, 2026-11-05
- [x] 0.5 Gather LuaSkin into one Swift file, 2026-11-06
- [x] 0.2 Fixtures for ranking, 2026-11-07
- [x] 0.4 The bridge protocol, on paper, with its adversarial review, 2026-11-07
- [x] 0.6 A data source protocol in front of the library, and the package build, 2026-11-07
- [x] 0.3a Fixtures for the file search grammar, 2026-11-07
- [x] 0.3b Fixtures for the bottom bar model, 2026-11-07
- [x] 0.3c Fixtures for keymap resolution, 2026-11-07
- [x] 0.3d Fixtures for `KeyRemap.allocate`, 2026-11-07
- [x] 0.3e Fixtures for list keys, 2026-11-07

Stage 1, the file search pilot
- [x] 1.1 The app shell, 2026-11-07
- [x] 1.2 The trigger, 2026-11-07
- [x] 1.3 Search, open and reveal, shadow then flip, in six parts, its flip landing as 1.5's, 2026-11-12
  - [x] 1.3a The file search grammar in Swift, its fixtures passing, 2026-11-07
  - [x] 1.3b Ranking in Swift, `match.lua` and `rank.lua`, the rule and corpus fixtures passing, 2026-11-07
  - [x] 1.3c The index in the app, the helper's sources searching on background work, 2026-11-07
  - [x] 1.3d The app's own list, rows ranked as typed, open and reveal, in the swift chooser's own look, 2026-11-08
  - [x] 1.3e The shadow, both sides answering each query and the differences logged, every one explained and fixed, 2026-11-09
  - [x] 1.3f The three timings against the Lua file search, and a trial, with no flip, 2026-11-08
  - [x] 1.3g The app's structure, `docs/DESIGN-APP.md`, file search moved onto it with nothing a person can see changed, 2026-11-08
- [x] 1.4a Preview pane, with its scroll keys, the keys themselves carried by 1.4f, 2026-11-08
- [x] 1.4b Thumbnails, the pane never stale and a picture on its way shown by the system spinner, 2026-11-09
- [x] 1.4c Quick Look, 2026-11-10
  - Its design note is agreed, `docs/DESIGN-APP-QUICK-LOOK.md`. The first build, the Lua helper's panel opened in the app's own process, went to its trial on 2026-11-10, where Milos asked for an Olm glass pane in the core instead. The note was revised and agreed the same day, and the Quick Look pane is built on branch `olm-app-quicklook` in the swift chooser's shared library for both lists, following the highlight. It passed its hand trial on 2026-11-10 in the app and in the Lua native list, with the header one actions pane line tall, the close the circled xmark symbol and the Return key cap at the inset's edge on the pane's corner radius, Milos's asks in that trial.
- [x] 1.4d Frecency, one owner, the history read but not yet owned, 2026-11-11
  - Its design note is agreed, `docs/DESIGN-APP-FRECENCY.md`. Built on branch `olm-app-frecency`, the store ported to `Frecency.swift` in the app's state folder, the bonus on every row, the float on the plain recent list, a use noted on every action but the `..` row's, USED in the preview pane, the Lua history handed over through the root's new history share and taken when it holds a newer use, and the shadow comparing the recent list with frecency left out on both sides. Its hand trial is next.
  - In that trial on 2026-11-10 Milos asked that the files you have used lead the list you land on by when you last used them, not how much. Built on branch `olm-filesearch-recent-order`, from `olm-app-frecency`, in both lists at once, the store naming two orders, `use` and `lastUse`, and `config/filesearch.lua` saying which leads with `recentFloatOrder`, read by both lists from the same share. It joins 1.4d's hand trial, `decisions/olm-filesearch.md` has it.
  - It passed its hand trial on 2026-11-11 in the app and in the Lua native list, the store taking the Lua history and keeping every use across a quit, Copy Path and Copy File noted, the new order leading in both. The trial found two faults in the Lua list, both fixed on the same branch and confirmed by Milos. Reveal in Finder, Copy Path and Copy File left it open, its manifest never having declared `stageHide`, and the file just used moved up only after the list appeared, now floated again in memory as the use is noted. A blank half width pane once lingered after the app's list closed and was gone before it could be read, open.
- [x] 1.4e Folder search, the scope, the folder aliases, Into Folder and Up a Level
  - Its design note is agreed, `docs/DESIGN-APP-FOLDER-SEARCH.md`. Built on branch `olm-app-folders`, a browse through `/bin/ls` with the `..` row, a search beneath a folder through fd as `walk.lua` runs it, fd's path handed over by the root's new tools share, the folder aliases and the prune list in the file search share, Into Folder and Up a Level through a `setQuery` effect, and the shadow comparing a browse. It passed its hand trial on 2026-11-10 in the app and in the Lua native list.
- [x] 1.4f The bottom bar, the actions pane, the info pane, Copy Path, and the person's list keys, the preview pane's scroll keys among them, 2026-11-10
  - Its design note is agreed, `docs/DESIGN-APP-LIST-KEYS.md`. Piece 1, the keys, is built on branch `olm-app-list-keys` and passed its hand trial on 2026-11-09, with the preview scroll moved to Hyper and D or U in both lists and every list's Delete on Hyper and R, asking first where the verb declares confirm, and merged. Piece 2, the bar, the info pane and the field keys from the share, passed its hand trial on 2026-11-09, with every pane closing on a key that acts on the list and on a scroll or a press behind it, and merged. Piece 3, the actions pane, passed its hand trial on 2026-11-09 and merged, its rows Open, Reveal in Finder and Copy Path, with Quick Look left to 1.4c and Into Folder and Up a Level to 1.4e. The actions pane's own search field at its foot followed, in every list, Milos's ask in that trial, passed its hand trial on 2026-11-10 and merged. Piece 4, Command and a digit checked against the Lua list, passed its hand trial on 2026-11-10 on branch `olm-app-digits`, with a pane closed by the key that also closes the list now going down whole with it, in the app and in the Lua native list.
- [x] 1.4g Short queries, file search answering from the first letter on both sides, 2026-11-09
- [x] 1.4h A type naming a bundle, `.app` listing every app rather than Safari alone, in both file searches
  - Built on branch `olm-app-bundles`, the helper's `recent` keeping a folder whose name ends in a type asked for. It passed its hand trial on 2026-11-10 in the app and in the Lua native list, and merged.
- [x] 1.4i Files iCloud has not downloaded, a Download action and the preview pane naming its shortcut, after 1.4f, 2026-11-11
  - Its design note is agreed, `docs/DESIGN-APP-DOWNLOAD.md`, Hyper and G and the list staying up. Built on branch `olm-app-download`, Download declared in the Lua manifest with a gate the Lua list always answers no, the app answering it over a placeholder, asking iCloud through `CloudFiles`, the pane pending until the stat flag clears and then reading the file, a new `refreshPreview` effect asking the pane again, and the body's `shortcut` the stage spells from the keys share.
  - It passed its hand trial on 2026-11-11 in the app and in the Lua native list. Milos found the spinner alone looked like nothing was happening, so the download now shows how far it has come, the bytes in the preview's words and `kit.meter` under its heading, a new component of the shared UI kit, a light grey track filled black, or with the macOS accent when the highlight follows it.
- [x] 1.4j Folder permissions asked up front on file search's first open, asked again from the list, and kept across rebuilds, 2026-11-09
- [x] 1.4k Copy File and Copy Folder in file search, both lists, the file itself put on the clipboard as Finder's Copy puts it, beside Copy Path, asked by Milos on 2026-11-10, after 1.4c
  - Built on branch `olm-app-copyfile`, Hyper and C, its word Copy Folder over a folder through the presentation's labels member by action name, which the bottom bar, the info pane and the actions pane all read, and in the app through the source's label. It passed its hand trial on 2026-11-10 in the app and in the Lua native list, and merged.
- [x] 1.5 Parity, every feature of the Lua file search checked in the app, then the flip, 2026-11-12
  - The written list is `docs/PARITY-FILESEARCH.md`, on branch `olm-app-parity`, read from the code on 2026-11-11. It found four gaps, the index never rebuilt while the app serves, which blocks the flip, the subtitle not fitted to the row, the empty states as a plain line rather than rows, and `pruneLocal` missing from a scoped walk. Closing them is next, then the hand check of every line.
  - All five gaps are closed on the same branch, a help screen on a question mark found as the fourth was ported, Milos choosing on 2026-11-11 that the list that serves owns the index. The hand check of every line of the list is next, then the flip.
  - Every line of the list but the launcher's two, which stay on the Lua side until stage 3, was tried by hand and ticked on 2026-11-12, and the first open is warmed while the list is hidden. At the flip's design Milos chose on 2026-11-12 that going back is the piece and that it carries the app's uses back, so the history merges both ways, `docs/DESIGN-APP-FRECENCY.md`'s revision. The flip and a tried back out are next.
  - Open: a first open after the app sat idle a long while answers its first keys late, traced on 2026-11-12, the rows landing 380 ms after the open, the first key's highlight 515 ms after it, and then 1.1 seconds of nothing before five keys landed together, while every open after it was quick. App Nap was ruled out, `NSAppSleepDisabled` set anyway as Hammerspoon sets it. Milos asked that it be prewarmed in the background, the recent list, its icons and the first row's preview made ready while the list is closed, which waits for a later step, measured first.
  - Built the same morning on the same branch, since Milos still found the first open sluggish, a source's `prepare` and the stage warming the recent list, its icons and the top row's preview while hidden, at launch, after every close and every ten minutes, for the tools the bridge's `serves` share names.
  - The flip, on 2026-11-12. `config/plugins.lua` serves file search from the app where the olmapp piece is on, the shadow line kept. Going back was tried the same day with Milos, the piece turned off and a reload opening the Lua list with the use just made in the app leading it, and on again the app with the Lua list's use leading. The stutter left in a first open's first seconds was traced to the index rebuild on a loaded Mac, the Lua list stuttering the same during its own, and the app's rebuild now runs at background priority.

Stage 2, the bridge, read only
- [x] 2.1 Probe the transport, a Unix socket the app listens on, each message framed by its length, 2026-11-13
- [x] 2.2 `host/bridge` serves, read only, the launcher over the socket, off by the `socket` setting, 2026-11-13
- [x] 2.3 Shadow ranking for the launcher, built and live, its gate carried to 3.5, 2026-11-13
  - Its design note is agreed, `docs/DESIGN-APP-BRIDGE.md`, the socket setting committed on and the Lua answer told over the socket. Built on branch `olm-bridge-shadow`, the app listening on `~/.olm/run/bridge.sock` in a new target `OlmBridge`, the launcher Hammerspoon serves held as a bridged source with the memory as its bonus, `lib/queryassoc.lua` ported into `OlmSearch` and pinned by the memory fixtures, and the Lua launcher's every settled answer sent as the notification `shadow`. Live on 2026-11-13, fourteen queries logged same. The gate, the log at `~/.olm/log/shadow-launcher.jsonl` empty of differences over a few days of Milos's own use, is next.
  - Milos chose on 2026-11-13 not to hold the plan on the days the gate asks. 2.3 is ticked as built, the shadow keeps logging, its log is read at every step from here, and an empty log is a condition of 3.5, the flip of Hyper and Space, the first step a person relies on.

Stage 3, every list in the app
- [x] 3.1 Choosing a row over the bridge, 2026-11-13
  - Built on branch `olm-bridge-choose`, `choose` served by `host/bridge/serve.lua` through a new `Launcher:bridgeChoose`, the launcher's own promote, memory and run path, a row that becomes another list answering `unserved` until 3.3, a row its supplier no longer shows for the request's query answering `requery`, and the run waiting behind `after hidden` for the app's `hidden` or a 1 s fallback, `_runItem` taking `now` so nothing waits twice. The transcript grew a choose case and `test/bridgecheck.sh` a `--choose TITLE`. Live on 2026-11-13 with Milos watching, `bridgecheck.sh calc --choose Calculator` answered hide and after hidden in 1.7 ms and Calculator opened, the pick remembered under calc. It found the transport ignoring the app's listening note while it believed itself connected, which left it on a dead connection for good, fixed by reconnecting on every note.
- [x] 3.2 The app's launcher on a trial key, 2026-11-15
  - Its design note is agreed, `docs/DESIGN-APP-LAUNCHER.md`, the trial key Hyper and 0 and tool rows held in place until 3.3. Built on branch `olm-app-launcher` on 2026-11-13, the bridge host's action `bridge.launcher` opening `olm://launcher` where the olmapp piece and the socket are on, the app showing a second bridged launcher with a level for each show, Return through `choose` with `hidden` sent before the level's close, `requery` searching again, `unserved` held and logged, icons of every shape the launcher sends, and `metrics` after hello. `olm-bridge-check` 61 checks. The live trial by hand, with the three timings, is next.
  - Trial on 2026-11-13 with Milos. App rows, the calculator, a tool row held in place and Escape behaved, and Hyper and 0 felt snappier than Hyper and Space. Left Half moved Olm.app's fading list rather than the window in front, since `hidden` went out as the fade began. Fixed by closing the source once the panel's fade ends. The window actions to be tried again.
  - Tried again on 2026-11-15, Left Half and Right Half moved the Herdr window and Safari came to the front, Milos calling it good. The shadow log stood at 26 lines and no difference. The trial key stays until 3.5 gives the app Hyper and Space.
- [x] 3.3 Hosted lists, one tool per step, each tool added here when it is started
  - [x] Caffeinate, 2026-11-15, `docs/DESIGN-APP-HOSTED.md`. Built in `55bf6aaa`, the config's `hosts` beside `serves` naming it, the launcher's row asking `lib/rowintercept.lua`'s `presentationFor` and answering `push`, a level of its own in `serve.lua` for its rows, Return and Backspace, `redrawPresented` recorded by `host/bridge/facade.lua` or sent as the `effects` notification, and the app's stage parking the launcher with its text, highlight, rows and height. `olm-bridge-check` 87 checks. The first trial left "keep" in the field, fixed in `7d24149c`, the input field validating its editor's text into its cell. Tried again by Milos on 2026-11-15, all eight steps good, the Lua launcher's field included. The shadow log stood at 50 lines and no difference.
  - [x] Volume, 2026-11-15, `docs/DESIGN-APP-HOSTED.md` under Volume. Nothing to grow, the config's `hosts` naming it beside Caffeinate, and `test/bridgeserve.lua` driving the real plugin over a fake output device, its push, its disabled rows answering nothing, Return setting the level and closing, and back declined. Tried by Milos on 2026-11-15, all eight steps good. The shadow log stood at 62 lines and no difference.
  - [x] 3.3a Open and close, 2026-11-15, `docs/DESIGN-APP-HOSTED.md` under 3.3a. A hosted level told its presentation's `onPresent` as it opens and `onClose` as it closes, under the facade, and every level closed on a new session or a socket that went. `hosts` gains Audio, Wi-Fi and Input Sources, and Dock Auto Hide needs nothing. `test/bridgeserve.lua` 75 checks. Tried by Milos on 2026-11-15, all seven steps good. Audio and Wi-Fi keep their full height, since neither declares `fit`, the same as the Lua list. The shadow log stood at 69 lines and no difference.
  - [x] 3.3b The actions pane, 2026-11-15, `docs/DESIGN-APP-HOSTED.md` under 3.3b. `actions`, `choices` and `run` served for a hosted level through the tool's own rows and surface, the pushed level naming its actions, and the app's actions pane opening a level for a verb with choices or a confirm. `hosts` gains Tmux Sessions and VPN. `test/bridgeserve.lua` 87 checks, `olm-bridge-check` 101. Tried by Milos on 2026-11-15 and called good. Tmux's own list shows nothing when there is no session, as the Lua list does. VPN's first open once stayed on its waiting row until reopened, not seen again in a traced cold open, where the redraw landed 55 ms after the list. The shadow log stood at 71 lines and no difference.
  - [x] 3.3c The stage words, 2026-11-15, `docs/DESIGN-APP-HOSTED.md` under 3.3c. The words a hosted list's code calls answered from the request or recorded as its effects, `pop` and `setQuery` applied by the app, and a hosted row keyed by its value so an unchanged row is never sent again. `hosts` gains Emoji and Browser Tabs. `test/bridgeserve.lua` 95 checks, `test/bridge.lua` 109, `olm-bridge-check` 105. Milos's trial good on 2026-11-16, with the Browser Tabs rework and the launcher's keys reaching the app brought forward from 3.4.
  - [x] 3.3d The preview pane, 2026-11-16, `docs/DESIGN-APP-HOSTED.md` under 3.3d. Speed Test's pane drawn in Lua and sent as `paneDrawn` through a bridge backend the root routes to per plugin, the app telling `positioned` and `highlight`, placing the window again for a pushed list's pane, and drawing the elements in the file search pane's view. A stage word outside a request answers the app's row. `hosts` gains `speedtest`. `test/bridgeserve.lua` 125 checks, `olm-bridge-check` 128. Checked live with screenshots on 2026-11-16, the trend, a finished run, a live run and the actions pane. Milos's trial good the same day, the shadow log at 82 lines and no difference. Open: once, leaving Speed Test with Backspace during a run and coming back showed an empty pane, not seen again in his trial or in two tries of mine.
  - [x] 3.3e File search and the typed word, built 2026-11-17, `docs/DESIGN-APP-HOSTED.md` under 3.3e. File Search's launcher row answers `native` and the app pushes its own file search over the launcher. A launcher claim that hands its list over carries `handOver`, the app's own source for File Search and a hosted level for Speed Test, pushed while the text is still the field's. The app stage keeps the typed word in the field as the level's prefix and gives the launcher back on a delete into it. `test/bridgeserve.lua` 134 checks, `olm-bridge-check` 145, a shared fixture `stage.prefix` in both runners. Checked live with the guarded driver and screenshots the same day. Milos's trial good on 2026-11-17, once File Search's empty field said Search files and folders, set in `config/filesearch.lua`.
- [x] 3.4 List keys reach the app, 2026-11-17, `docs/DESIGN-APP-LIST-KEYS.md` under step 3.4. Most of it landed earlier, 1.4f for a served tool's list, 3.3c for the launcher and 3.3 for a hosted list. What was left is a served tool's own list pushed over the launcher, File Search since 3.3e, whose Hyper keys fell through to their global meaning. The app stage now tells that list up and the launcher down while it is on top, and the launcher up again on a pop, from the serves share `main.swift` hands it. Checked live the same day. The keys golden is unchanged. Milos's trial good on 2026-11-17, after the preview pane in a pushed list was made to land before the window finishes widening and fade in over `paneContent`, `docs/DESIGN-APP-LIST-KEYS.md` under step 3.4's trial. The shadow log stood at 86 lines and no difference. Left: a slight stutter as the window widens, the window server drawing the glass and its shadow at each new size, accepted on 2026-11-06.
- [x] 3.5 The flip of Hyper and Space
  - Built 2026-11-17, `docs/DESIGN-APP-LAUNCHER.md` under step 3.5. Hyper and Space opens the app's launcher while its socket is up and the Lua launcher otherwise, asked at every press, through the bridge's `launcherOpen` swapped in by compose. The trial key Hyper and 0 is gone. `test/bridge.lua` 132 checks. Checked live the same day, the app's launcher opened and closed on the key, and with the app quit the Lua launcher. The shadow log stood at 89 lines and no difference.
  - Held off on 2026-11-17 on Milos's trial. In the app's launcher a row leading to a tool the app does not show yet did nothing, Clipboard History first, and Menu Search, Display Profiles, Workspaces, Obsidian, Processes and Olm's own pages the same. The flip stays built behind `launcherFlip` in `config/plugins.lua`, now false, and Hyper and 0 is back. It goes on again once every tool the launcher leads to is shown in the app, which 3.6 and the remaining 3.3 tools are now for. A Quit Olm App row was added on his ask, shown while the app runs.
  - On again on 2026-11-18, `launcherFlip = true`, once 3.6 showed every tool in the app and 3.7 gave it one look. The shadow log stood at 101 lines and no difference. Milos's trial on Hyper and Space is next.
  - Milos's trial good on 2026-11-18. The Quit Olm App row's eject mark found wrong and given Processes' quit mark, `xmark.circle`.
- [x] 3.6 Every plugin's own list, each tool added here when it is started
  - Built 2026-11-17, `docs/DESIGN-APP-HOSTED.md` under 3.6. Every launcher row that leads to a list asked live, 13 answering `unserved`. `hosts` gains Clipboard History, Display Profiles, Obsidian, Text Case, Workspaces, Local Servers, the four Olm pages and Olm Keys. A row that seeds a word answers `setQuery` and a scope row that acts runs and answers `rows`, through `lib/rowintercept.lua`'s new `inPlace`. Nothing in the app changed. `test/cases/launcher-bridgechoose.lua` 13 checks, `test/rootmechanism.lua` 68. Milos's trial on Hyper and 0 is next, then 3.5's flip.
  - Milos's trial good on 2026-11-18, after the info icon beside ⌘? was found white on a light screen and fixed, `378d4d12`.
- [x] 3.7 One look for every picture and every word, `docs/DESIGN-APP-HOSTED.md` under 3.7
  - Asked by Milos on 2026-11-18, after the white info icon: no picture or word may keep a look of its own, every icon and font follows one global set.
  - Built 2026-11-18, `ff7afcad`. Every one colour picture drawn in the ink where it stands, the symbol weight `stroke.symbol`, and `test/drygate-swiftlook.lua` refusing a font, a colour or a weight written by hand in the Swift files. A light and dark switch while the list is up restyles it in place, `28850c47`, found in the trial. Milos's trial good on 2026-11-18.

- [x] 3.8 A tool's own key opens its list in the app, `docs/DESIGN-APP-HOSTED.md` under 3.8
  - Found on 2026-11-18 while checking the resting point. 3.6's line named a tool's own chord, and what was built covered the launcher's rows only, so the first condition of the resting point did not hold. Every tool's own key still opened Hammerspoon's list. The note routes `stagePresent`, the one door every tool shows its list through, to the app behind a new switch `keysFlip`. Its design note waits on Milos's go.
  - Built 2026-11-18, `0719baf4`, with four fixes from its trial the same day: a list opened alone is its own host for its pane and keys, `9f9b93ba` and `ea3edb92`, every stage word that changes a list reaches the app, `bc742c0d`, and a hosted list runs every verb the app does not, `bfb723c5`. Milos's trial good on 2026-11-18, every tool's own key, the fallback after quitting the app and a list opened over a password field.
  - Left after it, a list stepped through with one repeated key, Input Sources' cycle, since the app has no bare mode yet.

- [x] 3.9 Input Sources' cycle in the app, `docs/DESIGN-APP-HOSTED.md` under 3.9
  - Written on 2026-11-19. The cycle key asks the bridge first as `stagePresent` does, the app shows the list bare in the panel's existing bare posture and owns the idle completion, Hammerspoon sends `step` for each further press and posts the retyped key. Milos's go the same day.
  - Built 2026-11-19. The further presses take the list verb road as `cycleStep`, and a hosted level says `hidden` before it closes when asked. `test/bridge.lua` 181 checks, `test/bridgeserve.lua` 151, `olm-bridge-check` 171. Milos's trial good on 2026-11-19, every step of the six, the fallback after quitting the app among them.

Olm Settings, the app's own window, asked by Milos on 2026-11-19 while the timings record
- [ ] S.1 to S.4, `docs/DESIGN-APP-SETTINGS.md`. One Olm Settings window in Olm.app, a sidebar with search and native controls, opened by ⌘, from any Olm window, its values saved on this Mac over the config files, and the four launcher rows Olm Chooser, Olm Placement, Olm Theme and Olm Plugins removed. Hammerspoon declares every setting and applies it, the app draws the window. Milos said go on 2026-11-20 with no trim. S.1, the store and the declarations, is built and tried. S.2, the window read only, is built, see As built there.

The resting point
- [x] All five conditions of the resting point hold, checked on every machine whose `olmapp` piece is on, called reached by Milos on 2026-11-20

Stage 4, the plugin runner, `docs/DESIGN-APP-PLUGINS.md`. After 4.1, stage 5 and 6.1 come first, Milos's call on 2026-11-20, and 4.2 to 4.5 follow with keep awake
- [x] 4.1 The runner, the sandbox and a test plugin, proved on this machine, 2026-11-24, `6e94a185`. Built and checked on 2026-11-20, `test/olmplugins.sh`, and proved by Browser Switcher running under it, confirmed by Milos on 2026-11-24.
- [x] 4.2 `OlmPluginKit`, the `olm` command and the test harness, 2026-11-27, `8bccdd48`. The kit came with Browser Switcher on 2026-11-24, `6e94a185`, and `olm plugin` with list, log, test, new, dev, install and remove on 2026-11-27, tried by Milos.
- [x] 4.3 Installing from Olm Settings and asking once, 2026-11-27, `aaedf4d1`. The install page, Allow and Uninstall from 2026-11-25, `7cf5eff5` on, and a sandbox's block offered with a switch on the plugin's page on 2026-11-27, each tried by Milos.
- [x] 4.4 Keep awake, shadowed and flipped, a core plugin built into the app since Milos's call on 2026-11-28
  - Browser Switcher became the first external plugin of ours instead, on 2026-11-24, `6e94a185`, its Lua copy deleted in `bfa3326c`. Keep awake is still to move.
  - On 2026-11-28 Milos asked that every plugin of ours be core, and Browser Switcher moved into the app, `app/Plugins/BrowserSwitcher`, waiting on his trial. External plugins stay for everyone else's.
  - Built and flipped on 2026-11-28, `app/Plugins/KeepAwake`, tried by Milos on 2026-11-28. The Lua grammar moved into `plugins/caffeinate/rows.lua`, pure, and `test/keepawake-record.lua` records 63 cases from it into `test/fixtures/keepawake/rows.json`, which the Swift port and the Lua both pass in `suite.sh dry`. That fixture is the shadow, since the row is a pure function of the field, the session and the clock. `serves` names `caffeinate`, so its key, its launcher row and its typed word open the app's list, and the app holds the display idle assertion, its session in `~/.olm/state/caffeinate`, taking over and removing the one Hammerspoon kept.
- [x] 4.5 The skill for writing an external plugin in any folder, 2026-11-27, `48ad40c9`. `olm-app-plugin`, tried by Milos from another session, and `olm plugin test` ranking rows with Olm's own search.

Stage 5, keys
- [x] 0.3f Fixtures for the chord engine's timing, recorded at 5.3 on 2026-11-20, the driven repeat, `test/fixtures/keys/repeat.json`
- [ ] 5.1 The app hears the leaders in shadow. Built on 2026-11-20, `test/olmkeys.sh`, see As built in `docs/DESIGN-APP-KEYS.md`, waiting on Milos's trial
- [ ] 5.2 Cheat sheets in the app. Built and flipped on 2026-11-20 behind `sheetsInApp`, `docs/DESIGN-APP-KEYS.md` 5.2, the layout still Lua's. Waits on Milos's look at a held Hyper and META
- [x] 5.3 Key ownership, META. Built and flipped on 2026-11-20 behind `appKeys`, `docs/DESIGN-APP-KEYS.md` 5.3. Tried by Milos on 2026-11-20, META working inside a password field
- [x] 5.3 Key ownership, Hyper. Built and flipped on 2026-11-23 behind `appKeys`, its list keys run by Hammerspoon's list pass, `docs/DESIGN-APP-KEYS.md` 5.3 Hyper. Tried by Milos on 2026-11-23
- [ ] 5.3 Key ownership, the plain combinations. Built and flipped on 2026-11-23 behind `appKeys` as `plain`, `docs/DESIGN-APP-KEYS.md` 5.3. Waits on Milos's trial
- [ ] 5.4 The key daemon, optional, kanata kept until then

Stage 6, the core in the app, one per step
- [ ] 6.1 The launcher's catalog and its recency. The catalog in the app is built and flipped on 2026-11-20 behind `launcherCatalog`, `docs/DESIGN-APP-LAUNCHER.md` step 6.1, its shadow logging beside it. Recency, the memory and choosing move later
- [ ] 6.2 The app toggler. Built and flipped on 2026-11-20 behind `appToggler`, `docs/DESIGN-APP-APPS.md`, on branch `olm-6.2-apptoggler` merged to main. Waits on Olm.app's Accessibility grant and a day of the shadow. The presses run in the app, while the catalog, each app's style and action and the keys still come from Hammerspoon. Moving those into the app is what lets the Applications page give every application a mode and a shortcut, Milos's order of 2026-11-23, with a recorder that offers each leader, Hyper, META and SUPER, any set of modifiers, and the leaders that arrive as function keys F13 to F20, each choice saying its caveat on the page, `docs/DESIGN-APP-SETTINGS.md` the seventh round. Until then only the applications Hammerspoon knows have a key. 6.2b, the catalog, each app's key, mode and place in Olm's table, claimed and run in the app and changed live, built and flipped on 2026-11-24 behind `appCatalog`, waiting on Milos's trial
  - Each application's Customize sheet built on 2026-11-23, its mode and its place, the display, the position and the size, run by the app, `docs/DESIGN-APP-APPS.md` under Where a shown window goes. Waits on Milos's trial.
- [x] 6.3 The window manager and window size, `docs/DESIGN-APP-WINDOWS.md`. 6.3a, the geometry as one pure function in Lua and in Swift held to 72 recorded fixtures, done on 2026-11-23. 6.3b, the app placing the window: its shadow built on 2026-11-23, every META window key read in the app before Hammerspoon runs it and compared, the settings in Olm's config the same day, and the flip on 2026-11-23 behind `windowsInApp`, every META window key and Hide Others run in the app, tried by Milos on 2026-11-23, 31 frames placed and none refused. The window rows the launcher chooses and an exact size typed there run in Hammerspoon until the launcher's choosing moves, as 6.2 left app rows
- [x] 6.4 Workspaces
  - 6.4a built 2026-12-01, `docs/DESIGN-APP-WORKSPACES.md`. The Lua plugin's pure half moved into `plugins/workspaces/model.lua`, `test/workspaces-record.lua` records 142 cases into `test/fixtures/workspaces/model.json`, replayed by the dry gate and passed by `app/Plugins/Workspaces/Model.swift` in `olm-fixtures`. Next 6.4b, the app's list, then 6.4c the Workspaces page in Olm Settings, 6.4d the flip and Milos's trial, 6.4e opening closed apps on apply, and plugin notes as a step of their own. On 2026-12-01 a typed name matching no layout saves from the list, through the shared search's new `fallback` row, the fixture now 146 cases. 6.4c built 2026-12-01 ahead of 6.4b, at Milos's ask: the Workspaces plugin's page in Olm Settings lists the layouts, each renamed, deleted or looked at on its own page, through `WSStore`, with the Lua store reading the file again when it moves. Waiting on Milos's trial. 6.4b built 2026-12-02, `app/Plugins/Workspaces/Workspaces.swift` and `Windows.swift`, the app's list with its levels, verbs and confirm, the snapshot and the apply through Accessibility, the report over the bridge's new `report`, and the shared `dimmed` row, opened by `olm://workspaces` alone until the flip, held by `olm-fixtures` and `test/bridgeserve.lua`. 6.4d done 2026-12-02, tried by Milos: `workspaces` joined `serves` and the app's `natives`, so the launcher row and the words ws and layout open the app's list, and on Milos's asks a layout's page in Olm Settings gained Delete under the name, a rename saved only when confirmed, and Remove on each app, taking it and its windows out of the layout after a confirm. Next 6.4e, opening closed apps on apply, then plugin notes. 6.4e built 2026-12-02, an apply opening the apps that are not running in the background and waiting up to six seconds for their windows, a switch on each layout's page, tried and confirmed by Milos on 2026-12-03. 6.4f built 2026-12-03, plugin notes, a manifest's `notes` shown under Good to know on the plugin's page in Olm Settings, never in the info pane, Workspaces the first. Reworked 2026-12-04 at Milos's call: the notes are gone, every plugin has a short description and may have a long one in markdown, `about.details`, shown in a box on its page, Workspaces the first with both, confirmed by Milos on 2026-12-04. Remove on a layout's page marks the app excluded since 2026-12-04, a new snapshot keeping it out, Include taking it back. 6.4 done 2026-12-04.
- [ ] 6.5 The clipboard, the monitor and the store together
  - Designed 2026-12-04, `docs/DESIGN-APP-CLIPBOARD.md`, one capturer at a time, the side that serves the clipboard, the history kept in its files, a day of shadow before the flip. 6.5a built 2026-12-04: the Lua plugin's pure half moved into `plugins/clipboard/model.lua`, `test/clipboard-record.lua` records 220 cases into `test/fixtures/clipboard/model.json`, replayed by the dry gate and passed by `app/Plugins/Clipboard/Model.swift` in `olm-fixtures`. 6.5b built 2026-12-04: `app/Plugins/Clipboard/Store.swift` reads and writes `history.json` as the Lua store does, keeping every field it does not know and moving a bad file aside, and `Media.swift` stores images and files where the Lua layer does with previews drawn by ImageIO, Core Graphics and AVFoundation, both held by `olm-fixtures` over a scratch folder and a copy of the real history; the Lua store reads the file again when it moves and moves a bad file aside too, `test/cases/clipboard-store.lua`. 6.5c built 2026-12-04: `Readers.swift`, `Monitor.swift` and `Shadow.swift` in `app/Plugins/Clipboard`, the app reading every copy beside Hammerspoon while it serves the clipboard and logging how each compares with what Hammerspoon stored to `~/.olm/log/shadow-clipboard.jsonl`, with its counts in `shadow-clipboard-count.json`, read later and never waited on. 6.5d built 2026-12-04: `Clipboard.swift` the list under `olm://clipboard` with Manage History pushed over it, `OlmKit.Preview.Sheet` the clipboard pane, `OlmCore/Paste.swift` the paste and `Pasting.swift` a pasted file's name and staging, waiting on Milos's trial. 6.5e built 2026-12-04: `Session.swift` Append Copy and Paste Next under `olm://clipboard?do=`, `Paster` with the restore, the direct insertion and the selection read, waiting on Milos's trial. 6.5f built 2026-12-04: `clipboard` in `serves` and the app's `natives`, the app capturing through `CBSession.captured` while Hammerspoon's monitor stands aside whenever the app serves and runs, the root word `appServes`, the three actions marked `inApp` sent to the app by `host/bridge`'s `servesAction` and run in Lua while the app is quit, Manage History opened by `do=manageHistory`, and the Universal Clipboard spool unreadable to both readers, tried by Claude 2026-12-04 with Manage History's bar now saying Delete, the iPhone copy left to the fixture.
- [ ] 6.6 Emoji
  - Designed 2026-12-04, `docs/DESIGN-APP-EMOJI.md`: the app's own list over the same `data.lua`, copied into the bundle and read by a reader of the generator's fixed shape, the pick memory moved into `~/.olm/data/emoji/recency.json` for both sides, the glyph pasted through `Paster`, the macos and custom backends not carried. 6.6a built 2026-12-04: the row build and the pick memory's arithmetic moved into `plugins/emoji/model.lua`, which the Lua backend calls, `test/emoji-record.lua` records 287 cases into `test/fixtures/emoji/model.json`, replayed by the dry gate and passed by `app/Plugins/Emoji/Model.swift` in `olm-fixtures`, its reader giving the same count and digest over the real `data.lua` as Lua's loader. 6.6b built 2026-12-04: `plugins/emoji/memory.lua` keeps the pick memory in `~/.olm/data/emoji/recency.json`, read again when it moves, filled once from `emojiRecency`, which moved here with the same two glyphs, pinned by `test/cases/emoji-memory.lua`. 6.6c built 2026-12-04: `app/Plugins/Emoji/Emoji.swift` under `olm://emoji`, the dataset copied into the bundle, Return pasting through `Paster` and remembering, Copy a plain write, the memory read and written through `Memory.swift`, glyphs keyed by their bytes so the dataset's six canonically equivalent pairs stay apart, driven by `olm-fixtures`' `runEmojiList`, tried by Claude 2026-12-04 in two rounds, the first finding Return left the glyph on the clipboard, fixed by a `pasteText` effect. 6.6d built 2026-12-04: `emoji` in `migration.toml`'s serves and the app's natives, so Hyper and J, the launcher row and `e `, `em ` and `emoji ` open the app's list, tried by Claude 2026-12-04. Next 6.8.
- [x] 6.7 Menu search, 2026-11-29, `35b00286`
  - Built on 2026-11-29 ahead of 6.3 to 6.6 on Milos's ask, after a cold `m ` over Safari waited on `getMenuItems` walking the whole tree. A core list in Swift, `app/Plugins/MenuSearch`, with a streamed read, `docs/DESIGN-APP-MENU-SEARCH.md`, breadth first through the accessibility API on a thread of its own, one request per item, each menu's items on screen as it is read. Its rows, keys, run order and file names are held to 25 cases recorded from `plugins/menusearch/rows.lua` and `lib/recency.lua` in `test/fixtures/menusearch/rows.json`, and shortcuts are spelled from the `kbd` share `kbd.vocabulary()` writes. `menuSearch` joined `serves`. Milos found Safari, Chrome, VS Code and Herdr super fast cold, first rows in 20 to 60 ms. An item is pressed once the list's window is down, which VS Code needed. Confirmed by Milos on 2026-11-29.
- [ ] 6.8 Input sources
  - Designed 2026-12-04, `docs/DESIGN-APP-INPUT-SOURCES.md`: the app's own list from Text Input Sources, the recency order moved into `~/.olm/data/inputsources/recency.json` through a file store in `lib/recency`, the Globe key's cycle and Previous Input Source run by the app. 6.8a built 2026-12-04: the source list and rows in `plugins/inputsources/model.lua`, 11 cases with `lib/recency`'s order recorded by `test/inputsources-record.lua` into `test/fixtures/inputsources/model.json`, replayed by the dry gate and passed by `app/Plugins/InputSources/Model.swift`. 6.8b, the order in `~/.olm/data/inputsources/recency.json` through a file store in `lib/recency`, 6.8c, the app's own list over Text Input Sources, and 6.8d, the flip, built and tried by Claude on 2026-12-04. The Globe key is still heard by Hammerspoon and handed to the app, until plain keys move to the app.
- [x] 6.9 Text case
  - Designed 2026-12-04, `docs/DESIGN-APP-TEXT-CASE.md`: the app's own list over a byte for byte port of the twelve cases, the selection read through the covered app's accessibility element and by Command C where it cannot be, the recency order moved into `~/.olm/data/textCase/recency.json` through the file store 6.8b added, and a live subtitle for the launcher row. 6.9a built 2026-12-04: the preview and the rows in `plugins/textcase/model.lua`, the preview's cut moved to a character's start, 93 cases with every transform recorded by `test/textcase-record.lua` into `test/fixtures/textcase/model.json`, replayed by the dry gate and passed by `app/Plugins/TextCase/Model.swift`. 6.9b built 2026-12-05: the order in `~/.olm/data/textCase/recency.json` through `needs.lib.recency.file`, and the app's recency twin moved into OlmKit as `Recency` and `RecencyFile`, Input Sources on them unchanged. 6.9c built 2026-12-05: `app/Plugins/TextCase/TextCase.swift` under `olm://textCase`, the selection read before the list shows when opened by its URL, the sample read at the choice when handed over, and the subtitle of the launcher row read by the app at each open through `live` in the catalog share. 6.9d built 2026-12-05: `textCase` in `serves` and the app's natives, its launcher row, `tc` and `case` handing over to the app's list, tried the same day. Done.
- [ ] 6.10 The calculator and convert, with window size and the typed words, the typed rows in the app, asked by Milos on 2026-11-28 so typing in the launcher never asks Hammerspoon
  - 6.10a, the calculator in the app and the gate, built on 2026-11-28, tried by Milos the same day. `app/Sources/OlmLauncher/Arithmetic.swift` is Lua 5.4's arithmetic over the plugin's whitelist, held to 117 cases recorded from `plugins/arithmetic` into `test/fixtures/arithmetic/rows.json`. `TypedGate.swift` asks Hammerspoon only for a typed word and its space, a query with a digit and `to` or `->`, or a digit and an x, held to `test/fixtures/launcher/typedgate.json`, every query convert, window size or the scope answers asked and plain words never, `test/typedrows-record.lua` recording both. The catalog share carries the live words and the wired sources as `typed`, and a share without it asks for every query as before.
  - 6.10b, convert run by the app, built on 2026-11-28 after Milos's trial of 6.10a showed a conversion stuck on Converting until a key, since Hammerspoon's late answer redraws only its own list and never reached the app's. `app/Sources/OlmLauncher/Convert.swift` runs `qalc` with the plugin's flags off the main thread, five seconds at most, retries a mixed unit answer, keeps every answer for the session, and its gate is held to `test/fixtures/convert/parts.json`. The placeholder lands as the answer through `rowsLanded` 80 ms after typing pauses, and the minus form of a mixed unit answer runs beside the plain one, about 130 ms from the last key where Hammerspoon took about 350. Where `qalc` is installed the gate no longer asks for a conversion. Tried by Milos on 2026-11-28.
  - 6.10c, window size from the app's own window plan, built on 2026-11-29. `app/Sources/OlmLauncher/WindowSize.swift` is `plugins/windowsize`'s grammar, its floor and the window manager's `exactSizePlan` over the focused window's screen, held to 35 cases recorded from the plugin into `test/fixtures/windowsize/rows.json`, and choosing the row runs the window plan's `exactSize` through the app's `WindowRun`. The app answers a size only while it runs the window manager, the windowsInApp switch on and Accessibility given, and asks Hammerspoon otherwise, the floor reaching it as the share's `typed.smallestEdge`. Tried by Milos on 2026-11-29.
  - 6.10d, a typed word for a tool the app serves opened in the app without asking, built on 2026-11-29. The share's `typed.handOvers` names each word whose list the app shows itself, the list a scope hands over to or the scope's own tool, and the app pushes that list with the word kept as the prefix and the rest as its text, no round trip. File search's `/` took the same push through Hammerspoon before, and keep awake's `k` and `awake` answered Hammerspoon's own rows, so choosing one started Hammerspoon's hold rather than the app's, which this ends. The split is held to the scope's own `rest` in `test/fixtures/launcher/typedgate.json`. A word for a list Hammerspoon still draws, menu search's `m`, is asked as before, and its late rows now redraw the app's launcher through the `launcherRedraw` notification, and the app's launcher opens record the app beneath them so `m` reads its menus. Tried and confirmed by Milos on 2026-11-29.
- [x] 6.11 System Settings panes
  - Built 2026-12-05, `docs/DESIGN-APP-SYSTEM-SETTINGS.md`: opening a pane, a pane key's toggle and Search Settings run by Olm.app, `app/Plugins/SystemSettings`, handed over by `host/bridge`'s `runInApp` as `olm://systemsettings?do=` with the pane's url while the app serves `systemsettings` and runs, the plugin doing it itself otherwise. The pane catalog, the rows and the keys stay Hammerspoon's until the launcher's choosing moves. Tried by Claude the same day.

Stage 7, our other plugins, one per step, each a core plugin built into the app since Milos's call on 2026-11-28
- [x] Browser Switcher, 2026-11-24, `6e94a185`, ahead of this stage as stage 4's first plugin, external until it moved into the app on 2026-11-28
- [ ] Display profiles
  - Designed 2026-12-05, `docs/DESIGN-APP-DISPLAY-PROFILES.md`. The app applies only while it serves `displayProfiles` and runs, and Hammerspoon's engine stands aside through `appServes`. The attached displays are read through Core Graphics, the apply still runs displayplacer, with arguments and never a shell, and the captured store moved on 2026-12-05 to `~/.config/olm/displayProfiles.json`, tracked in `dotfiles/olm`, so the app reads it with no Hammerspoon folder in its way. 7.1a built 2026-12-05: the reads, the match, the argument split, the name check and the rows of every level in `plugins/displayprofiles/model.lua`, 112 cases recorded by `test/displayprofiles-record.lua` into `test/fixtures/displayprofiles/model.json`, replayed by the dry gate and passed by `app/Plugins/DisplayProfiles/Model.swift`. 7.1b built 2026-12-05: `app/Plugins/DisplayProfiles/Displays.swift`, the attached displays read through Core Graphics and logged beside `displayplacer list` at launch and after each settled screen change, to `~/.olm/log/shadow-displays.jsonl`. The first live read was the same, 1 ms against 21. A dock is read when one happens. 7.1c built 2026-12-05: `DisplayProfiles.swift`, `Store.swift` and `Engine.swift` beside them, the list with its Capture, Rename and Displays levels and its verbs under `olm://displayprofiles`, the store over the same file as the Lua's, written through the link and never over a file it cannot read, and the engine on a screen watch it shares with the shadow, which says what it would apply and applies nothing until `serves` names the tool. 45 checks in `olm-fixtures`' `runDisplayProfilesList` over a stand-in Mac. 7.1d built 2026-12-05: `displayProfiles` in `migration.toml`'s `serves` and the app's natives, so its launcher row opens the app's list and the app applies, Hammerspoon's engine standing aside through `appServes` and each side forgetting its last apply while the other applies. Checked live: the bridge answers that the app serves the tool and Hammerspoon's console says it stands aside. Next Milos's trial at a desk with a monitor, a dock and an undock applying the profile once.
- [-] Tmux sessions, skipped on purpose, Milos's call on 2026-12-05. It stays Hammerspoon's, hosted in the app's launcher as it is now, and is not ported.
- [x] VPN
  - Designed 2026-12-05, `docs/DESIGN-APP-VPN.md`. Nothing is dropped. The state moves out of `hs.settings` into `~/.olm/data/vpn/`, the CLIs run with arguments and a time limit, and since the list keeps no background watch the flip is `serves` alone. 7.3a built 2026-12-05: both backends' readings of their CLIs and their connect arguments, the location contract, the status words, the labels, the flags, the target's rungs, the action row, the Provider choices and every row of the list in `plugins/vpn/model.lua`, which `init.lua`, `contract.lua` and both providers call. 123 cases are recorded by `test/vpn-record.lua` into `test/fixtures/vpn/model.json`, over text shaped like each CLI's with invented hosts, replayed by the dry gate and passed by `app/Plugins/Vpn/Model.swift`. Checked live: the list reads the same, a waiting row and then 85 rows on this Mac. 7.3b built 2026-12-05: the provider and the per-backend target in `~/.olm/data/vpn/state.json` through `plugins/vpn/state.lua`, its shape the model's and 30 more fixture cases, and the order in `recency.json` through the recency service's `file = true`, each filled once from the settings, which stay. 7.3c built 2026-12-05: `app/Plugins/Vpn/Vpn.swift` under `olm://vpn`, its rows the model's, an open reading the status, the selection and the places at once with each CLI run with arguments for five seconds at most, `Cli.swift`, and the places landing through `rowsLanded`, Provider switching on a new generation, and `state.json` and `recency.json` read and written through `Store.swift` and the shared `RecencyFile`. 56 checks in `olm-fixtures`' `runVpnList` over stand-in `mullvad` and `ivpn` scripts. 7.3d built 2026-12-05: `vpn` in `migration.toml`'s `serves` and the app's natives, so its key, its launcher row, `v` and `vpn` open the app's list, `config.golden` refreshed. Checked live: Hammerspoon's console says the key opens Olm.app. Tried by Claude on 2026-12-05 at Milos's word: a connect to Gothenburg, the list following it, Disconnect, Provider and `vpn ` in the launcher, all the app's list, and Hammerspoon's store reading what the app wrote. The trial found the app's actions pane drawing no ring on the choice in force, fixed in the stage for every list of the app's own.
- [x] Wi-Fi
  - Designed 2026-12-05, `docs/DESIGN-APP-WIFI.md`. CoreWLAN for the reads and the scan off the main thread, `networksetup` with arguments for joining and the saved networks, the password in a system secure field. Olm.app needs a Location Services grant of its own to read network names, Milos's question before 7.4b. 7.4a built 2026-12-06: the withheld names, the signal and security words, a scan reduced, the sightings, what a landed scan says about the grant, the saved networks, every row, what a choice asks for and a join's outcome in `plugins/wifi/model.lua`, which `init.lua` calls, 93 cases recorded by `test/wifi-record.lua` into `test/fixtures/wifi/model.json`, replayed by the dry gate and passed by `app/Plugins/Wifi/Model.swift`. Networks of one signal now list by name rather than in whatever order the sightings table held them. 7.4b built 2026-12-06, Milos taking the grant: the usage string in `app/Info.plist`, `app/Plugins/Wifi/Location.swift` reading and asking for the grant through Core Location, a Location Services row on Olm Settings' Permissions page, `location` in `grants.json`, and `olmapp-location` declared, mapped and answered by the module's `grants-probe`. 7.4c built 2026-12-06: `app/Plugins/Wifi/Wifi.swift` and `Radio.swift`, the list under `olm://wifi` with every row WFModel's, CoreWLAN behind `WFRadio` with the scan off the main thread, `networksetup` with arguments, the password in an `NSAlert` with a secure field, a failed join said on the toast, 23 checks in `olm-fixtures`' `runWifiList`, and the list seen live without the grant showing the Allow row. Milos gave the grant on 2026-12-06. 7.4d built 2026-12-06: `wifi` in `migration.toml`'s `serves` and the app's natives, tried by Claude: the names, the scan and Disconnect good, the rejoin not settled since the trial's fallback join ran beside the app's. Tried by Milos on 2026-12-06: joins by the app alone through CoreWLAN, the password dialog over the list, the list kept up with the row turning until macOS names the joined network, the joined row held through a switch, and Olm's own keychain copy of a typed password so a saved WPA3 network switches without asking, `docs/DESIGN-APP-STORAGE.md`, which also gave every core plugin a `Stored` declaration, a Data page in Olm Settings and Remove All. `wi ` in the launcher opens the same list and was not tried separately. 7.4 done 2026-12-06.
- [x] Audio and volume
  - Designed and built 2026-12-06, `docs/DESIGN-APP-AUDIO.md`. 7.5a: the device order, the rows, the one Volume row a typed value means and what choosing it does in `plugins/audio/model.lua` and `plugins/volume/model.lua`, which each `init.lua` calls, 10 and 41 cases recorded by `test/audio-record.lua` and `test/volume-record.lua`, replayed by the dry gate and passed by each `Model.swift`. 7.5b: `app/Plugins/Audio/Audio.swift` and `app/Plugins/Volume/Volume.swift` over CoreAudio behind `AUSystem`, `Devices.swift`, 19 checks over a stand-in. 7.5c: `audio` and `volume` in `migration.toml`'s `serves` and the app's natives. Tried by Claude on 2026-12-06 at Milos's word, through `olm://audio` and `olm://volume` with guarded keys: the order and the rings, typing input narrowing to the inputs, a switch to the other input and back with the ring following and the list kept up, 40, mu, u and an inert 140, each read back through `hs.audiodevice`. 7.5 done 2026-12-06.
- [x] Dock auto hide
  - Designed and built 2026-12-06, `docs/DESIGN-APP-DOCK.md`. 7.6a: the two readings of `defaults`, the rows and what choosing one does in `plugins/dockautohide/model.lua`, which `init.lua` calls, 26 cases recorded by `test/dockautohide-record.lua`, replayed by the dry gate and passed by `app/Plugins/Dock/Model.swift`. 7.6b: `app/Plugins/Dock/Dock.swift` and `System.swift`, the Dock's preferences through CFPreferences, hiding told to the running Dock through System Events and the Dock restarted where that is refused, the delay restarting it, 8 checks over a stand-in. 7.6c: `dockAutoHide` in `migration.toml`'s `serves` and the app's natives. Tried by Claude on 2026-12-06 at Milos's word, through `olm://dockAutoHide` with guarded keys: the delay row absent to 0 and back, the Dock restarting each time, and the hiding row on, off and on, each through System Events with the Dock not restarted, read back through `defaults` and System Events' own live value. 7.6 done 2026-12-06.
- [x] Speed test
  - Designed 2026-12-06, `docs/DESIGN-APP-SPEEDTEST.md`. 7.7a built 2026-12-06: the settings and their choices, every row of every level, the tool's progress lines and its record, the history's arithmetic and every view of the pane as a page in `plugins/speedtest/model.lua`, which the plugin's files call, 127 cases recorded by `test/speedtest-record.lua`, replayed by the dry gate and passed by `app/Plugins/SpeedTest/Model.swift`, the pane's unit case unchanged. 7.7b built 2026-12-07: the list under `olm://speedtest`, `app/Plugins/SpeedTest/SpeedTest.swift` and `System.swift`, the run held on the list's actor, the network from the dynamic store and CoreWLAN, the shared history file, the three levels and the actions pane; the pane's `Preview.Page` in OlmKit with a stroked line and a symbol among the pane's items, the kit's stroke widths handed to the app; 28 checks over a stand-in tool and network and 5 over the page laid out. 7.7c flipped 2026-12-07: `speedtest` in `migration.toml`'s `serves` and the app's natives. Tried by Claude through the app's list: Run test on the first row, the pane drawing the live figures and three curves as the Stop row counted, the run landing in the shared history as the newest row and the trend redrawn as bars. Milos tried it on 2026-12-07 and it works.
- [x] Processes
  - Designed 2026-12-07, `docs/DESIGN-APP-PROCESSES.md`. 7.8a built 2026-12-07: the tool output read, the rows each source builds, the merge, a stop's verdict, the sampler, the icons and their labels, the list's rows and the pane's text in `plugins/processes/model.lua`, which the plugin's files call, 179 cases recorded by `test/processes-record.lua` into `test/fixtures/processes/model.json`, replayed by the dry gate and passed by `app/Plugins/Processes/Model.swift`. A merge tie is settled by key, and both process sources stop a group through one `util.stopGroup`. Milos chose a glyph icon kind in OlmKit for the icons on 2026-12-07, so 7.8b is next.
  - 7.8b built 2026-12-07: the list in `app/Plugins/Processes/`, scanning on open, sampling from open to close, stopping a group with Darwin's signals and the confirm as a level of its own, 32 checks over a stand-in system. OlmKit gained `Icon.glyph`, drawn by the stage and refused outside the lists `test/drygate-glyph.lua` declares, a `live` preview the stage keeps asking, three page items, `spark`, `code` and `rest`, and `Tool.run`, VPN's runner moved into the kit. 7.8c, the flip, is next.
  - 7.8c built 2026-12-07: `processes` in `migration.toml`'s serves and the app's natives, `test/config.golden` refreshed, a stop's outcome said on Hammerspoon's toast through the bridge until stage 8. Milos's trial is next.
  - Milos's trial on 2026-12-07: Hyper and O did nothing in the list. The cause was no list's: `test/bridge.lua`, in the dry gate, wrote the real `~/.olm/run/serves.json` with file search alone, so the app told Hammerspoon of no other list pushed over its launcher and none had its Hyper keys until a reload. The test writes into a folder of its own now. The actions pane is read from the list's manifest, a mismatch with the keys share is logged and refused offline by `test/drygate-actions.lua`, which found Rescan as refreshList against the share's refresh, now refresh, and a dropped verb or an unkeyed pushed list is logged. Milos's trial again is next.
  - Tried by Milos on 2026-12-07, the keys and the actions pane working, so 7.8 is done. Obsidian is next.
- [x] Obsidian
  - Designed 2026-12-07, `docs/DESIGN-APP-OBSIDIAN.md`. 7.9a built 2026-12-07: the vaults from the registry, the excluded paths, the note a file makes, the resting rows over the remembered ranks, the list's rows and the three URLs in `plugins/obsidian/model.lua`, which `init.lua` calls, 56 cases recorded by `test/obsidian-record.lua` into `test/fixtures/obsidian/model.json`, replayed by the dry gate and passed by `app/Plugins/Obsidian/Model.swift`. Two vaults of one name and two notes of one time and path are settled by id. 7.9b, the order in a file and the list in the app, is next.
  - 7.9b built 2026-12-07: `needs.lib.recency.file = true`, the remembered notes in `~/.olm/data/obsidian/recency.json`, and the list in `app/Plugins/Obsidian/`, the walk behind `OBSystem`, the 30 second freshness, a stale scan landed in place, the URLs with the launch first, 24 checks over an invented machine. 7.9c, the flip, is next.
  - 7.9c flipped 2026-12-07: `obsidian` in `migration.toml`'s `serves` and the app's natives, `config.golden` refreshed by its one serves line. Milos's trial is next.
  - Tried by Milos on 2026-12-07, so 7.9 is done. Browser tabs is next.
- [ ] Browser tabs
  - Designed 2026-12-07, `docs/DESIGN-APP-BROWSERTABS.md`. 7.10a built 2026-12-07: the key, the host, the title, the listing, the resting order and the order over the remembered ranks, the tab rows with their bonus, the permission rows, the empty rows, the Browsers choices, the status line, the signature, an osascript failure, the probe status and which window a tab lives in, in `plugins/browsertabs/model.lua`, which the chooser, `init.lua`, the engine and `jxa.lua` call. The JXA moved into `plugins/browsertabs/scripts/`. 110 cases recorded by `test/browsertabs-record.lua` into `test/fixtures/browsertabs/model.json`, replayed by the dry gate and passed by `app/Plugins/BrowserTabs/Model.swift`. A refused browser reads "Olm may not read" in the app's voice.
  - 7.10b built 2026-12-07: `needs.lib.recency.file = true`, the remembered tabs in `~/.olm/data/browserTabs/recency.json`, and the switches in `~/.olm/data/browserTabs/browsers.json` through `plugins/browsertabs/state.lua`, the setting carried once, its shape `model.browsersFrom` shared with the app. Both held nothing on this machine, so nothing was carried.
  - 7.10c built 2026-12-07: the list in `app/Plugins/BrowserTabs/`, the scripts run through `osascript` children bounded at ten seconds and read as they write, the permission read in process and asked only from the Ask row, the tab's window focused through Accessibility by its number and the raise checked once, the Browsers switches in the shared `browsers.json`. The bundle carries the scripts, and the usage string names the browsers. 29 checks in `olm-fixtures` over a stand-in machine.
  - 7.10d flipped 2026-12-07: `browserTabs` in `migration.toml`'s `serves` and the app's natives, Chrome's bundle id read from `plugins.toml` through `apps.toml` as the Lua config reads it, `config.golden` refreshed by its one serves line. Milos's trial is next.
- [x] Capture
  - Designed 2026-12-07, `docs/DESIGN-APP-CAPTURE.md`. 7.11 built and flipped 2026-12-07 in one go, as Dock was: the chain, what each backend supports, macshot's URLs and reasons, the native chords and the pick in `plugins/capture/model.lua`, which the providers call, 69 cases recorded by `test/capture-record.lua` into `test/fixtures/capture/model.json`, replayed by the dry gate and passed by `app/Plugins/Capture/Model.swift`. `Capture.swift` and `System.swift` beside it run the chain in the app, 16 checks in `olm-fixtures`' `runCaptureRun` over a stand-in machine. The four descriptors say `inApp`, and `capture` joined `migration.toml`'s `serves`, so their keys and launcher rows send `olm://capture?do=` once the leader is released, `config.golden` refreshed by its one serves line. Milos's trial is next.
- [x] Eyedropper
  - Designed, built and flipped 2026-12-07, 7.12, `docs/DESIGN-APP-EYEDROPPER.md`: macOS's colour sampler shown by Olm.app itself, no compiler, the colour copied as #RRGGBB and shown on Hammerspoon's colour toast through the bridge's new `color` request, the key through `serves` and the launcher row through the registry's new `serveOpen`, every step in `~/.olm/log/colorpicker.log`, `colorPicker` in `migration.toml`'s serves. Tried by Milos on 2026-12-08, working.

Stage 8, Olm's own config and settings, added on 2026-11-28, asked by Milos
- [x] 8.1 The config's format and home decided, open question 7, with Milos, 2026-11-29
  - Its design note is written, `docs/DESIGN-APP-CONFIG.md`, on 2026-11-29. Recommended TOML in a stated subset with a reader on each side held to shared fixtures, `~/.config/olm/` from a new `dotfiles/olm` package kept a real directory, the bridge's switches in a `migration.toml` of their own, and other machines' files converted only on their own machine. Milos took every recommendation on 2026-11-29.
- [ ] 8.2 The config read by the app, every file under `config/`, Hammerspoon reading the same files until it goes
  - Begun on 2026-11-29. Hammerspoon reads `~/.config/olm` live, from the new `dotfiles/olm` package, through `lib/config.lua` and `lib/toml.lua`, and the Lua files under `config/` are read only when that folder is not there, the way back. `test/config.sh` holds the table `init.lua` hands Olm to `test/config.golden`, the Lua files, the TOML and `init.lua`'s branch agreeing at 553 lines since the four settings plugins went on 2026-11-30, and the TOML subset is held to 59 cases in `test/fixtures/config/toml.json` that `OlmConfig/TOML.swift` passes too. A plugin's wiring is data, `from` and `merge` in `plugins.toml`. Since 2026-11-30 `src/setup-hammerspoon-apps.sh` writes this machine's files as TOML into `~/.config/olm/machine/`, the default and `Jelenas-MacBook-Pro`'s converted by hand and each read to the same table as its Lua twin, `--capture` converting a machine's own Lua files on that machine, and Hammerspoon reads them live, `decisions/machine-profiles.md`, their Lua twins removed with Milos's word the same day. Olm.app reads `filesearch.toml` itself through OlmConfig on every open since 2026-11-30, `PluginContext.config` naming the folder, the share read only where the file is missing or refused, held by `test/fixtures/config/filesearch.json` on both sides, so an edit reaches the next open with no reload and needs no watcher. Milos's trial good the same day, a placeholder edited in the file showing on the next open. Since 2026-11-30 every console line names the TOML file, `keymap.toml`, `plugins.toml`, `apps.toml` and this machine's displays file, and the module `AGENTS.md`, the spoon's, the plugin guides, the `olm-plugin` skill and the stow lists point at `~/.config/olm`, a note in each mapping the `config/*.lua` names left in their text, which go with the Lua files. The way back tried by Milos on 2026-11-30, `~/.config/olm` moved aside and Hammerspoon reloaded onto the Lua `config/` with no problem line, the Hyper app keys, the Hyper sheet, the launcher and a META window key all working, and file search's placeholder back to Hammerspoon's own, then the folder put back. The Lua files under `config/` removed with Milos's word the same evening, with the themes, typography and icons copied beside them, `init.lua` reading `~/.config/olm` alone, `test/config.sh` comparing three ways, the tests that loaded them reading the TOML, and the docs naming the TOML files, `config/` keeping only Display Profiles' store. Left: the watcher, built with the first setting the app reads once rather than on each open.
- [x] 8.3 The keymap compiled in the app, `lib/keymap.lua` ported, shadowed against `keymap.json` and flipped
  - Designed 2026-12-02, `docs/DESIGN-APP-KEYMAP.md`, in four pieces, 8.3a the reader, 8.3b the app's own defaults, 8.3c the build in shadow, 8.3d the flip. Milos chose each side binding its own keys with a chord turned off on one side, and `[app]` and `[hammerspoon]` sections in `keymap.toml`. The sections built on Hammerspoon's side the same day, `lib/keymap.lua`'s `forSide`, held by `test/keymap-person.lua`. 8.3a built the same day, `OlmKeys/KeymapReader.swift` and `OlmKeys/KeyAllocation.swift`, `readConfig`, `forSide`, `parseChord`, `modsText` and `lib/keyremap.lua`'s `allocate` ported line for line, held by `olm-fixtures` to every call the root and `test/keymap-person.lua` make into them, `test/fixtures/keys/reader.json` recorded for the second, and each `readConfig` replayed again with the app's own allocation. 8.3b built the same day, `OlmKeys/AppKeyDefaults.swift`, the 21 default keys of the plugins the app has, the launcher's open and lock, the open keys of file search, menu search and keep awake and the window manager's sixteen, held by `olm-fixtures` both ways to the defaults every recorded `build` answered. An app key has no default, each a line in the machine's `apps.toml`. 8.3c built the same day, `OlmKeys/KeymapBuild.swift` porting `build`, the collision checks, `leadersInUse` and `refusePluginKeys`, held by `olm-fixtures` to all 28 recorded `build` calls, a source that raises included, `OlmKeys/KeyCodeTable.swift` the key names `hs.keycodes.map` gives, through the layout in use, held by `olm-keys-check` to `test/fixtures/keys/keycodes.lua` both ways on an ABC or US layout, and `OlmKeys/AppKeymap.swift` the app's keymap, its defaults under `keymap.toml` read from the `[app]` side, the machine's app keys and the keys and leaders saved in Olm Settings, compared with `keymap.json` each time the app takes the keys, a difference a line in `~/.olm/log/shadow-keymap.jsonl`. On this machine's files the 21 keys match. Building it found `lib/config.lua` dropping the `[hammerspoon]` and `[app]` sections, fixed and held by `test/config-sides.lua`. 8.3d built the same day, the app claiming from its own keymap only the chords whose action it runs, its window keys, its app keys and the open keys of the launcher and the lists it serves, `releaseKeys` naming those chords and Hammerspoon letting go of them alone, `runKey` retired, held by `olm-keys-check`, `test/leaders.lua` and `test/bridge.lua`. Tried by Milos on 2026-12-02, Olm.app quit and opened again and every key working, the app holding META's 16 and Hyper's 22, and the box ticked.
- [x] 8.4 Settings decided by the app, the declarations, the checks and the store, one store per product
  - Decided 2026-12-02 by Milos, two stores: Olm.app's `~/.olm/settings.json`, filled once from `~/.olm/state/settings.json` and written by the app alone, and Hammerspoon's Olm's `~/.hammerspoon/olm/settings.json`, written only by its four settings lists, which stops applying what Olm Settings saved. Built after stages 6 and 7, since most settings the window shows belong to Lua plugins until they move, Milos's call the same day.
  - Begun on 2026-12-08, in four pieces, `docs/DESIGN-APP-SETTINGS.md` under Step 8.4. 8.4a built the same day: the sections, the fixed declarations, the old keys, every check and a manifest's settings read into declarations, ported to `app/Sources/OlmSettingsModel/Declarations.swift`, 178 cases recorded by `test/settings-record.lua` into `test/fixtures/settings/model.json`, replayed by the dry gate and passed by `olm-fixtures`. 8.4b built the same day: the store and the instance ported into `OlmSettingsModel`, held to 17 instance cases, the app's own list of its plugins held to a catalog case recorded from every manifest, `AppSettings.build` reading every default from `~/.config/olm`, and the app's share compared with Hammerspoon's each time the window reads it, in `~/.olm/log/shadow-settings.jsonl`, with no difference on this machine outside the look. The order is now 8.5, then the flip 8.4d, then 8.4c, Hammerspoon's own store: until the flip the app reads `~/.olm/state/settings.json` itself for the placement, the saved keys, the fn cycle's wait and the settle delay, all saved there by Hammerspoon through the window, so Hammerspoon cannot leave that file before the app has its own. 8.5 is next, designed on 2026-12-08, `docs/DESIGN-APP-LOOK.md`, in three pieces, the pure look in Swift held to a recording, the app's look in shadow against `chooser.json`, and the flip. 8.5a built the same day: `OlmLookModel` answers the whole document, held to 16 cases recorded inside Hammerspoon by `test/look-record.lua`, replayed by the dry gate in Lua and passed by `olm-fixtures`. 8.5b built the same day, the app's own look compared with `chooser.json` in `~/.olm/log/shadow-look.jsonl`, 373 values and no difference on this machine. 8.5c, the flip, done the same day, `lookInApp = true`, the app drawing with its own look and `chooser.json` kept only for the shadow and the way back. 8.5 is done. 8.4d, the settings flip, is next, then 8.4c. 8.4d's parity list, written the same day in `docs/DESIGN-APP-SETTINGS.md`, found that most rows steer work Hammerspoon still does for the app, so the flip waited on Milos's choice. On 2026-12-08 Milos chose one store, told on, the glass look alone for the app, and the held leader keys in 8.6. 8.4d1 built the same day: the app answers every row of the window, the look's rows, the Applications and Window Management lists and every plugin's shortcuts, with no difference from Hammerspoon's share on this machine. 8.4d2, the flip, done the same day, `settingsInApp = true`, the app's store `~/.olm/settings.json` the truth and every change told to Hammerspoon until 9.2; Milos's look at the window is next. 8.4c folded into 9.2 on 2026-12-08, Claude's call on Milos's word to judge: the two stores already stand apart, and moving Hammerspoon's to `~/.hammerspoon/olm/settings.json` now would have the app reading inside `~/.hammerspoon` for its catch-up while it still tells Hammerspoon each change. 8.4 is done. 8.6 is next.
- [x] 8.5 The look owned by the app, the theme, the type, the tokens and the motion, `chooser.json` no longer Hammerspoon's
- [ ] 8.6 The bars, the actions pane, the info pane and the cheat sheets laid out in the app, no `*keys.json`, and the held leader keys
  - Begun on 2026-12-08, in five pieces, `docs/DESIGN-APP-BARS.md`. 8.6a's first half built the same day: the person's `lists` section and each list's field keys worked out by the app, 14 recorded cases passing, then the key vocabulary and the bar model, 23 more. `rowsFor` recorded fresh and ported, 7 more, which finishes 8.6a. 8.6b begun: every list's surface block and the all layer kept in the app and built by its port of `surface.context`, 24 recorded cases. Then the shadow: every list's keys document worked out by the app and compared with each `<tool>keys.json`, 19 lists and no difference at launch, on request and after a reload, then the three owed before the flip closed the same day: the field's own keys, FieldUses over 2048 recorded cases, the icons from every manifest, and the title decided as the app's own version. 8.6c flipped the same day: `barsInApp` on, every list's bar, actions pane and field keys laid out by the app, 24 lists, external plugins' bars from the app's launcher document, the keys files still written and compared in shadow. 8.6d begun the same day in four pieces: d1, the sheet model, `host/leadersheet`'s sections ported to `SheetModel` and held to ten recorded sheets. d2 the same day: each leader's rows, its heading and layout and its app keys worked out by the app from its keymap, the recorded plan and its own catalog, held to the three recordings and equal on this machine to every sheet Hammerspoon's host shows. d3 the same day: each sheet laid out by the app's port of `lib/cheatsheet.lua` into the elements the sheet notification carries, held to ten recorded sheets and equal on this machine to the live renderer's. d4 the same day: the notification names its leader and the app compares its own sheet with each one it is sent, in `~/.olm/log/shadow-sheets.jsonl`, the probe of both leaders through the real panel equal, with `sheetsLaidInApp` off until the shadow has read held sheets. The flip the same day, a held Hyper sheet equal through the bridge, so the app draws every cheat sheet from its own layout. 8.6e, the held keys, begun the same day in four pieces: e1, when a hold of a leader of modifiers shows its sheet, decided by the app, built and switched on, `sheetHoldInApp`; e2, ChordKey's timelines recorded; e3, the held function keys, the remap and the tap in the app, `leadersInApp`; e4, rows that wait for release and the secure input notice. e2 done the same day: `test/chordclock.lua` drives the real `lib/chordkey.lua` through its tap on a virtual clock, and `test/chordtiming.lua` records 26 timelines into `test/fixtures/keys/chord.json`, the kind `keys.chord`, run by the dry gate and counted as not ported by olm-fixtures until e3's port answers it. e3 built the same day and shipped off, `leadersInApp`: `ChordEngine` answers all 26 timelines, the app serves the held keys through a tap of its own, routes each press to its own row or Hammerspoon's, and merges the key remap beside any other tool's. Its flip waits on a trial with kanata stopped. e4 built the same day: the rows that wait for release and the Lua lists' keys came with e3, and the secure input notice moved, the app claiming each held key it serves as a hotkey while secure input is on and naming the holder from the IORegistry, Hammerspoon's notice leaving those keys alone. 8.6 is built through e4, its last flip, `leadersInApp`, waiting on a physical key. 8.7 is next.
- [x] 8.7 Messages drawn by the app, the message, colour and report toasts, `notify` no longer crossing the bridge
  - Built on 2026-12-08, `docs/DESIGN-APP-TOASTS.md`: `ToastLayout` ports lib/hints.lua's three toasts, held to ten recorded cases, `ToastHost` shows them on the cheat sheet's window, and `Messages` routes every message the app says, migration.toml's `toastsInApp`, on, with Hammerspoon's toast as the fallback. The report's Dismiss click waits on a person. 8.8 is next.
- [x] 8.8 The repository's side, machine files, theme emitter, dependencies, grants and gates naming Olm.app rather than Hammerspoon
  - Done on 2026-12-08. `dotfiles/olmapp` is Olm.app's own module, never stowed: its `DEPENDENCIES`, written by hand since the app's tools are Swift, declares the app, its three grants and the tools its own tools run, and its `grants-probe` reads `~/.olm/state/app/grants.json`, both moved out of the hammerspoon module, so `src/setup-grants.sh` walks them wherever the olmapp piece is on. `setup.sh`'s `step_if_any` runs the machine files and the macOS shortcuts steps where either Olm is on. The theme emitter already sat in the `olm` package. The gates needed no move: every app check already runs in `suite.sh dry` beside the Lua ones, and the Lua checks stay, since they test Hammerspoon's Olm, which stays a product of its own. 9.1 is next.

Stage 9, Olm alone, stage 8 until 2026-11-28
- [x] 9.1 The first run through the permissions
  - Done on 2026-12-08, `app/Sources/OlmKit/FirstRun.swift`: the first launch on a Mac that finds Accessibility or Input Monitoring missing opens Olm Settings on its Permissions page, through `olm://settings?page=permissions`, once, marked by `~/.olm/state/app/first-run`. A launch with both given marks the Mac silently, so a later revoke is no first run. The kanata driver and daemon stay the repository's `src/setup-kanata.sh`, since they take an administrator. Held by ten checks in `olm-launcher-check`. 9.2 is next.
- [ ] 9.2 Olm.app needing nothing from Hammerspoon, the bridge serving nothing, every flip switch and shadow retired, Hammerspoon's Olm kept as a product of its own, managed through its files and its four settings lists
  - Designed on 2026-12-08, `docs/DESIGN-APP-ALONE.md`, in five pieces, 9.2a to 9.2e, with Milos's call that the keys stay handed over while Hammerspoon is connected. Tmux Sessions is not ported, Milos's call of 2026-12-05, restated on 2026-12-09. 9.2a done the same day: Menu Search spells shortcuts from `Kbd.swift`, held to lib/kbd.lua's recorded vocabulary, file search finds `fd` through `Tool.find`, declared in `dotfiles/olmapp/DEPENDENCIES`, the stage's warm lists come from migration.toml's `serves`, and Olm Settings shows each action's key from the app's own keymap, `AppKeymap.chords`, so `kbd.json`, `filesearchtools.json`, `serves.json` and `keymap.json` are no longer read for them. 9.2b1 done the same day: `OlmLauncher/CatalogBuild.swift` ports `_buildActionRows`, held to `test/fixtures/launcher/catalog.json`, 101 rows recorded by `test/launcher-catalog-record.lua` and replayed through both the port and the real Lua. 9.2b2 done the same day: the app builds the same 101 rows from `CatalogDeclarations` and its own keymap, and the catalog shadow, `olm://catalog?do=shadow`, reads 0 differences against Hammerspoon's share. 9.2b3 is split in three: 9.2b3a done the same day, the launcher's recency and query memory kept in the app, `OlmLauncher/LauncherMemory.swift`, held to `test/fixtures/launcher/memory.json` recorded from `lib/queryassoc.lua`, seeded once and exactly through the bridge's `memoryStore`, and compared with Hammerspoon's in the memory shadow, `olm://catalog?do=memory`, 0 differences. 9.2b3b done on 2026-12-09: `OlmLauncher/CatalogRun.swift` runs a chosen catalog row in the app by the door Hammerspoon already hands it back through, behind the `catalogInApp` switch, off, with each pick's plan logged beside Hammerspoon's answer in the run shadow, `~/.olm/log/shadow-run.jsonl`. 9.2b3c done the same day: the launcher's icons from `OlmLauncher/CatalogIcons.swift`, every manifest's icons written out of the recording and held to it by `olm-fixtures`, the bridge asked only for an owner the table lacks. 9.2c is split: 9.2c1 done the same day, the typed scopes' words and hand overs worked out by the app, `TypedGate.own` over `OlmLauncher/CatalogScopes.swift`, held to the recording and compared live in the catalog shadow, 0 differences. 9.2c2a done the same day: the Olm Keys page's words worked out by the app, `OlmKeys/KeyPage.swift` over its own keymap and every list's keys, held to the entries test/sheets-record.lua writes and compared live with the page Hammerspoon hands over as `~/.olm/run/keypage.json`, 259 entries, 0 differences, same order. 9.2c2b done the same day: `OlmLauncher/KeysList.swift` shows the page in the app's launcher, the Olm Keys row planned as that list behind `catalogInApp`. 9.2c3 done the same day: `OlmLauncher/AliasDirectory.swift` is the alias directory, the Olm Aliases row planned as the directory's word seeded into the field and the `?` word answered by the app, both behind `catalogInApp`, the System Settings rows, Quit Olm App and Olm Settings already planned by 9.2b3b, and the four Hammerspoon settings lists staying Hammerspoon's by the design, not part of 9.2c, and Tmux Sessions staying Hammerspoon's, never ported. 9.2c is done. `catalogInApp` switched on the same day, after a driven round of 17 shadowed picks with no disagreement, the app then running each pick itself. `leadersInApp` switched on the same day after Milos's physical trial. 9.2d1 built the same day: with `keysAlone` the app claims its own keys and held keys while Hammerspoon's process is not running, shipped off. `keysAlone` switched on the same day after a trial with Hammerspoon quit, apps and held keys served alone, the launcher not yet, its catalog still Hammerspoon's. 9.2d2 built the same day: the served tools' open keys, capture, the clipboard's two combinations and System Settings' pane keys are the app's own rows, run by the olm:// URL Hammerspoon's key sent. 9.2d3 built the same day: Hyper's list keys answered on the app's own lists with no Hammerspoon running, and the Globe key's cycle the app's own key. 9.2d3 checked live the same day with Hammerspoon quit, both halves of Hyper and the Globe key. 9.2d4 built the same day: with `catalogInApp` the launcher's whole catalog is the app's own, `ownShare`, the rows, the apps' subtitles, the usage kinds and the typed gate, 0 differences in the catalog shadow, and the launcher opened alone with Hammerspoon's share moved aside. 9.2e1 built the same day: the launcher's catalog scopes answered in the app. 9.2e planned call by call on 2026-12-10 in `docs/DESIGN-APP-ALONE.md`, and 9.2e2 built the same day: Lock Screen and Sleep run by the app, and the rows it cannot run, Hammerspoon's four settings lists, App Launcher and Tmux Sessions, leave its catalog. 9.2e3 built on 2026-12-10: the keys always the app's with keysAlone, the watch of Hammerspoon's process gone, and on Milos's call this Mac's hammerspoon piece off and Hammerspoon quit, Olm.app running alone. 9.2e4 built on 2026-12-10: every migration switch settled on in code. The same morning Milos began the hands-on pass with Hammerspoon quit and kanata stopped, and asked for key conflicts to be shown, never silent, `docs/DESIGN-APP-KEYCONFLICTS.md`, built before 9.4. 9.2e5 built on 2026-12-10: Olm Settings the app's alone, nothing told to Hammerspoon and nothing read from its store. 9.2e6 and 9.2e7a built the same day: the app holds no bridge. The launcher is answered by the app alone, `NativeLauncher` over its own lists, with no Hammerspoon launcher inside it and every shadow gone, a row it cannot run said on a toast. The held keys, the key owner's words, links, toasts, plugin requests and the apps notices answer in the app, and the bridge's socket is no longer opened. External plugins keep `BridgedLevel`, `Frame`, `Listener` and `JSON`. 9.2e7b built the same day: `Bridge`, `BridgedLauncher`, the socket's `Listener`, the key shadow, `olm-bridge-check` and `test/bridgecheck.sh` gone from the app, the check's app-only part kept as `olm-app-check`, run by `test/olmappcheck.sh`. 9.2e7c built the same day: every shadow log gone from the app, the app's and the window manager's refused placements said in the log, the parity checks the check programs run against the Lua side kept. 9.2e7d built on 2026-12-10: `host/bridge` and every hook into it out of the spoon, `lib/keyshare.lua`, the release and serve machinery of the key engine, the `inApp` field and the shares gone, so Hammerspoon runs as it did before Olm.app. Its own settings store stays, `~/.olm/state/settings.json`, apart from the app's. The rows and the list the bridge module declared for the app, Quit Olm App, Olm Settings and the external plugins' list, are the app's own, `OlmKeys/AppOwn.swift`, under the identity `olmapp`, laid over the recorded tables and never held to a recording. 9.2e7e built the same day: every migration switch and the off path it kept gone from the app, Hammerspoon's `chooser.json`, keys files, `keymap.json` and settings share no longer read, `migration.toml` gone, the app catalog seeded from Olm's own keymap, and the sheet on a modifier hold named again at each take. The key conflicts built the same day, `docs/DESIGN-APP-KEYCONFLICTS.md`: a plugin's keys are proposals, a displaced or clashing one unbound and shown red in Olm Settings, a switched off plugin's keys laid out not at all. The pass again on 2026-12-10, by Claude on Milos's go ahead, through accessibility: the conflicts shown as designed, and Remove found leaving its conflict, fixed. 9.4 done the same day, the app moved to `~/Development/personal/olm`, see below. The olm repository went to GitHub the same evening, private, `milosdjakovic/olm`, MIT licensed, with install steps and `release.sh`, and its first release, v0.1, an ad hoc signed zip, not notarized by Milos's choice. The separation is finished. Next: Milos's own pass on the app built from there, then kanata started again, both Milos's to start.
- [ ] 9.3 Signing and notarization, when Olm goes to another person
- [x] 9.4 Olm.app moved to a repository of its own, decided by Milos on 2026-12-02, the spoon staying here self sufficient. Done on 2026-12-10 with Milos's four calls of that day: the olm repository, `../olm` beside this one, starts from one commit and carries its own copies of the chooser library, `Match.swift`, the emoji dataset, the browser scripts, the index helper and the fixtures, frozen there as its own regression tests, and `olm-gate`, the dry gate's Swift rules ported. `src/setup-olmapp.sh` builds that checkout, skipping with a note where it is missing. `~/.config/olm` stays the `olm` package here. `app/` and its runners left the spoon, which keeps `lib/chooser/Match.swift` for file search's helper, `test/fileindex.sh` building it, and the `DESIGN-APP` notes as the record.

Open questions
- [x] 1 Where Olm.app lives, in this repository until Olm is decoupled, 2026-11-07
- [x] 2 Unix socket or local HTTP, a Unix socket, 2026-11-13
- [x] 3 What extensions are written in, Swift at first in a sandboxed process, 2026-11-20
- [ ] 4 Leaders in a password field
- [ ] 5 The calculator
- [ ] 6 Lua after Hammerspoon
- [x] 7 The config's format and home, TOML in a stated subset in `~/.config/olm/`, 2026-11-29

## Open measurements

Rule 10. What is running on the side and where it gathers, read at the start of a session and acted
on as part of that session's work. A line is struck through with the date once it is answered, and
never deleted.

- **The keys in shadow, 5.1.** `~/.olm/log/shadow-keys.jsonl`, each difference, and
  `~/.olm/log/shadow-keys-count.json`, how many presses were heard and paired. Waits on Olm.app's
  Input Monitoring grant, asked of Milos on 2026-11-20. Also answers whether the tap hears what
  Hammerspoon swallows, docs/DESIGN-APP-KEYS.md open question 1.
- **The launcher's catalog, 6.1.** `~/.olm/log/shadow-launcher.jsonl`, the launcher in use against the
  catalog the app builds, every line `same` when they agree.
- **The app toggler, 6.2.** `~/.olm/log/shadow-apps.jsonl`, each press where the app decided other
  than Lua would have, a placement a window refused and a wait that ran out, and
  `~/.olm/log/shadow-apps-count.json`, how many presses ran and agreed. Waits on Olm.app's
  Accessibility grant, asked of Milos on 2026-11-20. Answers docs/DESIGN-APP-APPS.md open question 1.
- **The window manager, 6.3b.** Answered on 2026-11-23, no difference while in shadow and, since the
  flip, 31 frames placed and none refused. `~/.olm/log/shadow-windows-count.json` keeps counting
  placed and refused frames, and `shadow-windows.jsonl` holds a line for each refused one.
- **File search's rows,** 171 ms median from one open at the resting point, 2026-11-20.
- **The app's main thread,** a 57 ms stall per open at the resting point, 2026-11-20.
- **The plugin runner's budgets, 4.1,** first guesses, docs/DESIGN-APP-PLUGINS.md open question 1, set
  from what the first external plugin shows in use.

## Ledger

Kept at Milos's request, 2026-11-07, as the running account of each step. It says what went wrong
along the way, what fixed it, and what was left open. Each entry is a few lines and names its
commit. The reasoning behind a decision goes into `decisions/olm-standalone.md`, and this ledger
only points there. An entry is added in the same commit as the work it describes, and an item that
gets closed later is marked closed with the date. It is never deleted.

**Before 1.1, the file search freeze, `b08d43cf`, 2026-11-07.** This was not a plan step, and rule
7 welcomes it. Typing in file search froze because the preview pane stat-ed, read or listed the
highlighted path on the main thread on every keystroke. That took 1643 ms of one 1728 ms stall.
Fixed: reads go through `fileindex peek` in the helper, after the highlight has rested for
`preview.settleMs`. Issue: the first live trial ran on the fallback chooser, because a new build
serves only after a reload. Fixed: the Hammerspoon `AGENTS.md` now says to check
`providers.swift.serving()` before a trial. Result: the worst stall fell to 169 ms, median 43 ms.
Open:
- The trial lasted only about 20 s.
- These stalls were measured before the fix and not since:
  - `stage._show` up to 161 ms
  - `view.redraw` up to 27 ms
  - `native show` 47 ms
  - `native update` 28 ms, much of it the bottom bar's layout
  - thumbnails decoded on the main thread
  - `rowsOf` 55 ms per 2000 index lines

**0.5, `a0dcde27`, 2026-11-06.** Issue: the plan named too little. The plan listed seven lines of
`Pane.swift`, but all of `PaneReader` reads Lua, and so do five initialisers in `Model.swift`.
Fixed: all of them moved into `Lua.swift`.

**0.2, `178e05f1`, 2026-11-07.**
- Issue: the dry gate has no `hs.json`. Fixed: a reader of its own, `test/json.lua`.
- Issue: the ranking rules alone are about 60 cases, which is too few to check a Swift port of the
  matcher. Fixed: a recorded corpus of 74 queries.
- Issue: cases that use a hand-written matcher have no JSON form. Left: they stay in Lua tests.
- Open: `test/swiftpane.sh` failed once inside `suite.sh dry`, and it passed every run since. The
  output was not kept. If it fails again, keep the output.

**0.3a, `38781569`, 2026-11-07.** Issue: the grammar had no test of its own. Fixed: its cases are
taken from the rules in `query.lua`'s header. Issue: five comments claimed that `~/dev .js foo`
ranks by foo, which is false. Fixed: they now say `.js ~/dev/ foo`. Open, for Milos: should a
type after the scope filter? Today it does not, and `parse.json` pins that.

**0.4, `672d0bdc`, 2026-11-07.** Issue: the first adversarial review found 14 problems, 2 of them
critical. One of them: a single counter raised by typing starved the previews. The second review
found 9 more. Fixed: every one of them is answered in the text, and the designs turned down are
under Rejected in the decisions file. Left to the step that serves each tool:
- plugins that defer work and read the stage words later
- Clipboard's paste behind a nonactivating panel
- suppliers that build fresh item tables on every call
- fixed-header painters lagging on scroll

**0.6, `a7ac1b76` and `06c2f32f`, 2026-11-07.**
- Issue: SwiftPM in the command line tools fails with "Could not initialize build system". Fixed:
  the gate passes `--build-system native`, which is deprecated.
- Issue: the tools ship neither XCTest nor Swift Testing. Fixed: the smoke test is an executable.
- Issue: the package could not find `Perf`. Fixed: the probe moved out of `Entry.swift` into
  `Perf.swift`.
- Issue: `test/swiftpane.swift` still used the old initialiser. Fixed: it uses `NoSource`.
- Check: the live load served the swift chooser, and the console was clean.

**0.3b to 0.3e, `b74821b8`, 2026-11-07.** Issue: lifting these by hand meant transcribing a
1900-line module's tests. Fixed: `test/fixtures-record.lua` records the calls the existing tests
make. The recorder had these bugs:
- `dofile` was not hooked.
- The sandbox refused `io.open`.
- The module changes the tables it is handed, and copies broke that. Fixed: recorders are swapped
  in place and put back.
- The keycode proxies were not faithful, and the chords were hidden behind protected metatables.
- A callback that raised left no record.
- The dry gate's stand-in keycode table invents codes. Fixed: a table dumped from Hammerspoon,
  `test/fixtures/keys/keycodes.lua`.

Issue: two recordings differed between runs, because `lib/resolve.lua` filled its lists in `pairs`
order. Fixed: they are sorted. Result: 276 cases. Open: the live Hammerspoon has not been reloaded
since that sort. Recordings take 2.4 MB.

**1.1, the app shell, 2026-11-07.** Built:
- `app/` in the spoon, a Swift package with one executable, `Olm`, that depends on the swift
  chooser's package, so a change there that breaks the app fails its build.
- `app/build.sh` wraps it into `Olm.app`, signed ad hoc. The app has no Dock icon
  (`LSUIElement` until 2026-11-23, the accessory activation policy since), keeps one instance, and answers `olm://ping?nonce=N` by writing N to
  `~/.olm/run/ping`. Any other URL is logged and dropped.
- The `olmapp` machine piece, off by default. Where it is on, `src/setup-olmapp.sh` builds the
  app into `/Applications` (into `~/.olm/app` until 2026-11-23) and registers it for `olm://`. Its tools are declared in
  `src/DEPENDENCIES`.
- `test/olmapp.sh`, eight checks.

Issues:
- The swift chooser's package passes unsafe flags. SwiftPM accepts that from a local path
  dependency, so nothing had to change.
- The release build takes about 56 s the first time.
- The test's check that Hammerspoon still answers failed at first, because `hs` read commands
  from a stdin that is no terminal and waited on it. Fixed: stdin is closed for it, and the
  Hammerspoon `AGENTS.md` now says so. This is probably also why `hs -q` seemed to print nothing
  earlier in the session.

Decided: the app's checks are programs, not `swift test`, so every machine with the command line
tools runs them.

Result: all eight checks pass. Quitting the app leaves Hammerspoon answering.

Open: `src/setup-olmapp.sh` has not run with the piece on, since switching it on for a machine
is Milos's call. It first runs at 1.2.

**1.2, the trigger, `9d531b5e`, 2026-11-07.** Built:
- `host/bridge`, a host with one question, `serves(identity)`. Where this machine's `olmapp` piece
  is on, the app is built and `open` resolved, it answers the function a served tool's open key
  runs instead, `open -g -a ~/.olm/app/Olm.app olm://filesearch?query=`, run as a task with its
  handle kept.
- The root swaps only that function on the keymap's open rows, after the keymap is built and
  before the binder binds, so the chord, the cheat sheet, the launcher row and every golden read
  the same. The composed record lists the swapped tools as `servedByApp`.
- How the machine's piece reaches Hammerspoon, decided in this step:
  `src/setup-hammerspoon-apps.sh` writes `~/.hammerspoon/machine-pieces.lua` from
  `src/machine.sh`, `config/machine.lua` reads it, and `config/plugins.lua` hands it to the
  bridge with the list of served tools, `{ "fileSearch" }`. There is no per machine keymap.
- Olm.app answers `olm://filesearch?query=TEXT` by showing the swift chooser's own panel with the
  text in its input field and an empty list, which says that search arrives with 1.3. It hides on
  Escape, on a press outside and when it loses key. Its layout is fixed in the app until 1.3.
- `test/bridge.lua`, 14 checks, in the dry suite.

Issues:
- `root/compose.lua`'s main function is at Lua's limit of 200 locals, so the first try failed to
  load under the dry gate. Fixed: the list is kept on the keymap table rather than in a new local.
- The dry gate refuses a host that names a plugin. Fixed: the served tools are a list in
  `config/plugins.lua`, and the URL is the identity lowercased.
- The rename proof found that the bridge asked about the piece only for a tool it served, so
  renaming plugins changed what was asked. Fixed: it asks about the piece first.
- The app reaches the panel's internal types through `@testable import`. Open: 1.3 makes the
  panel's API public.

Result: the dry suite and the goldens pass unchanged, the unit cases pass, the dependency check
passes, and a live reload on main with the piece off has a clean console, nothing served and
swift serving.

Trial, by Milos with the piece on. Hyper and `;` showed the app's glass chooser, and Escape and a
press outside closed it. It showed no files, which is expected, since search arrives with 1.3.
File search in the launcher, typed `/`, still searched on the Lua side. Back out: with the piece off
again the same key opened the Lua file search. Both verdicts: it works.

Issue: the first reload with the piece on came up on the fallback chooser, because the swift
library rebuilt itself in the background, and a second reload brought swift back. Why it rebuilt
with no Swift source changed is not known. Open: watch for it at the next reload.

Left on this machine: `~/.olm/app/Olm.app` stays built and registered for `olm://`, since switching
a piece off removes nothing. The machine's pieces file has no `olmapp` row, so it takes the default,
off.

**1.3a, the grammar in Swift, 2026-11-07.** Built:
- `app/Sources/OlmSearch/Query.swift`, the port of `plugins/filesearch/query.lua`. It reads the
  query as UTF-8 bytes, the way Lua does: Lua's six whitespace characters, ASCII-only lowercasing,
  and lengths and prefixes in bytes. So a word with an accent stays exactly as typed.
- `app/Sources/olm-fixtures`, the Swift side of the shared fixtures. It reads the same JSON files
  `test/fixtures.lua` reads, runs each kind the app has ported, and counts the rest as not ported
  yet, never as passed.
- `test/olmfixtures.sh` builds and runs it, and `suite.sh dry` runs it after `swiftpackage.sh`.

Result: all 45 grammar cases pass in Swift, 29 parse and 16 narrows. Broken copies of both files
failed 7 cases, and the runner exited nonzero. No issues. The 231 cases of the other kinds are
reported as not ported.

**1.3c, the index in the app, 2026-11-07.** Built:
- `app/build.sh` compiles the file search plugin's own `sources/fileindex.swift` into the app's
  bundle, so the app and the Lua side ask the same program. The plugin is unchanged.
- `app/Sources/OlmSearch/Index.swift`, `FileIndex`. It builds the same arguments `index.lua`'s
  `argsFor` builds, runs the helper on a queue of its own and answers on the main queue. A newer
  ask ends the older one's process, and drops its answer by generation.
- The app reads the index the Lua side builds, `~/.olm/cache/filesearch/file-index.txt`, and
  never builds one. So the index keeps one owner until a later step moves it.
- `test/olmindex.sh` and `olm-index-check`, 18 checks over a small folder, in the dry suite.
  `test/olmapp.sh` also checks the bundle carries the helper.

Issues:
- The command line tools' `swiftc` could not find the standard library when run directly. Fixed:
  it is given the SDK, `-sdk $tools/SDKs/MacOSX.sdk`.
- Two of the check's own expectations were wrong at first: "report" matches `Reports.app` too,
  since the helper ignores case. The test was fixed, not the code.
- `test/olmapp.sh` failed two checks because the installed app from the 1.2 trial was still
  running. It shares the bundle id, so LaunchServices handed it the test's URLs. Fixed: the test
  stops with exit 2 and names the other copy. The leftover was quit. Worth knowing: the app stays
  running after its panel closes, as an accessory app should.

Decided: the helper is reused as a program, not as a library. Its source is one file with
top-level code, which a package library cannot compile, and splitting it would have changed the
Lua plugin's build in a step that should leave the plugin alone.

Measured: a search of the real index, 170,196 entries, takes about 10 ms including the process
start.

**1.3b, ranking in Swift, `6770799f`, 2026-11-07.** Done by an agent in a worktree of its own
while 1.3c was built, then checked and cherry-picked onto main. Built:
- `app/Sources/OlmSearch/Match.swift`, the shared fuzzy matcher as `Fuzzy`.
- `app/Sources/OlmSearch/Rank.swift`, `RankRow` and `Rank.apply`, which answers the order as
  indices into the rows, plus the cut for the row of more.
- The `rank.order` and `rank.corpus` runners in `olm-fixtures`.

Details that mattered:
- JSON booleans are told apart from numbers by their Core Foundation type. Otherwise
  `"bonus": 1` reads as true and `"pinned": true` as 1, and the Lua checks depend on the
  difference.
- The sort ends on the row's place in the supplier's list. That makes it a total order, so
  Swift's sort answers the same as Lua's unstable `table.sort`.
- Numbers are doubles, added in Lua's order and grouping.
- `RankCut.at` is 0-based in Swift, where Lua's is 1-based.

Result:
- All 100 ranking cases pass, 26 order and 74 corpus, so `olm-fixtures` passes 145, with 131
  not ported, the launcher's and the calls kinds.
- A broken corpus case failed when checked by hand.
- The agent also compared 5176 generated queries over 77 hard rows against the Lua answers, and
  all agreed. The rows covered long fields, separators, camel humps, accents and symbol words.

Left imperfect:
- The long-field memo is not ported, so a field over 256 bytes is folded again on every call.
  Results are the same, only slower. The clipboard will want it.
- `Fuzzy` keeps per-instance caches and is not thread-safe, so the search queue owns one.
- A `searchText` that raises, and the `substring` and `words` strategies, are not ported, and
  nothing in the app needs them.

**1.3d, the app's own list, 2026-11-07, waiting for the hand trial.** Built:
- `app/Sources/OlmSearch/FileSearch.swift`, `FileSearchEngine`, the counterpart of
  `plugins/filesearch/engine.lua` for the unscoped search and the recent list.
  - It parses with the grammar, asks the index on its queue and ranks on a queue of its own,
    with the file name as the one searched field, as the Lua rows set `filterText`.
  - It narrows as the Lua engine does, so a grown text over the same files asks the index
    nothing.
  - Below `minChars` it ranks the recent list by the text typed so far.
  - A newer query drops an older answer.
- The app's chooser lists what the engine answers, with each file's icon fetched as its row
  comes on screen. Return opens the highlighted file, Command and Return shows it in Finder, and
  either closes the list.
- The bridge writes what the app reads of the config, file search's types and limits, to
  `~/.olm/run/filesearch.json`, only where the piece is on. The app reads it on every show, so
  `config/filesearch.lua` stays the one owner.
- 8 engine checks in `olm-index-check`, and 3 share checks in `test/bridge.lua`.

Not in this part:
- A scoped query, a folder walk on the Lua side, says it comes later.
- Frecency is 1.4d, so every bonus is zero.
- The preview pane is 1.4a.
- The row of more is not drawn.

Decided: the panel's API stays reached through `@testable import`. The package compiles it with
testing enabled, which a release build accepts, and making some forty types public would touch
every file of the swift chooser that Hammerspoon loads, for no behaviour. It comes back when
signing in stage 6 needs it.

Result: the dry suite, the unit cases, `test/olmapp.sh` and the dependency check pass. A live
reload with the piece off has a clean console, nothing served, and no share written.

Trial, 2026-11-08, with the piece on. Typing listed results as it went and Return opened the
file. Two findings.
- Every icon flickered on each keystroke, even when the results did not change. The app sent
  each row without its icon, and the list fetched icons only once the row was on screen, so every
  answer drew a frame of blank icons. Fixed: the app keeps each file's icon in a cache and sends
  it with the row, and an answer with the same files in the same order redraws nothing.
- The window has no preview pane, which is 1.4a. Milos stated rule 9 from this, that no feature is
  lost as the plan moves. 1.3f no longer flips, and 1.4e, 1.4f and 1.5 were added.

Second trial, 2026-11-08. The icons stayed steady, and Command and Return showed the file in
Finder. Milos asked why the window looked different, and said he does not want to see a
difference in the core's UI. The app had drawn on sizes, fonts and a corner typed into
`main.swift` by guess. Built next, the shared look:
- `look` on the swift provider builds an engine over a view whose native table only records, and
  asks it to describe each half through `Engine:describe`, the restyle and the place a show runs,
  with nothing shown. So what the app is handed is the very style and size tables the Lua view
  sends Hammerspoon's panel, never a second description of them. The kit gained `tokensFor(half)`
  for it.
- The bridge writes it to `~/.olm/run/chooser.json` through the new `share`, built only where the
  piece is on.
- `native/Fields.swift` is the one list of field names a style, a placement and the motion are
  read by. Hammerspoon's panel reads them off the Lua stack through `LuaFields` and the app out of
  the JSON through `JSONFields`, so the two cannot read a look two ways.
- `OlmLook` ports `geometry.resolve`, pinned by `test/fixtures/chooser/geometry.json`, 16 cases
  recorded from the Lua answer and checked by both runners. A copy with one value changed fails
  14 of them in Swift.
- The open key's URL carries Olm's placement choice at the press, `screen=activeWindow` or
  `screen=cursor`, since the Placement page changes it with no reload. The app finds the active
  window's screen through the window list, which needs no grant.
- The app now shows the row numbers and the Return key cap the Lua list shows. Command and a digit
  opens that row. A typed query with no rows says No results. The placeholder is file search's,
  shared with its settings, which is empty today, as the Lua list's is.

Still different, each one its own step: the preview pane, 1.4a. The bottom bar, 1.4f. The app
keeps the bar's height so its window is the Lua one's size, with its rows running on where the
bar will stand.

Result: the dry suite, 2124 unit cases, every Swift check and the dependency check pass. Two
reloads, the first building the changed library while the default chooser served, then swift
serving with a clean console. A live call of `look` answered both halves, the motion and a layout
of 480 by rows of 47 with a bar of 56.

Open: the trial of the shared look.
Closed 2026-11-08, the trial passed, below.

**The app's design, before 1.4, 2026-11-08.** Milos asked whether there is a plan for the app's
own architecture, better than the Lua Olm's. There was none, and the pilot lives in one
`main.swift`. `docs/DESIGN-APP.md` is that design now. It keeps the Lua Olm's principles, a
composition root, a plugin handed its whole world, a manifest as data and a plugin that never
draws, and lets the compiler hold them, each plugin a module that can import only the vocabulary,
the contract a protocol, and the threads checked by Swift 6's strict concurrency. Every list is
answered through one protocol, so a plugin going native is a second source under the same name
and the shadow is written once. Step 1.3g moves the pilot onto it before 1.4a.

Open: the design is on paper. 1.3g is the first time it meets code.

**1.3d ticked, the look trial, 2026-11-08.** With the piece on, Milos compared the app's file
search with the Lua one and found it good, the only difference the preview pane, which is 1.4a.
The swift library rebuilt itself once after the lock relaunched Hammerspoon, so the first reload
served the fallback and a second one served swift, as the Hammerspoon `AGENTS.md` warns. Then the
piece was switched off again, the app quit and the lock released, and Hammerspoon is on main.

**1.3e built, the shadow, 2026-11-08.** The plan had the app ask Lua through the command line.
Milos chose to keep the Lua file search as the daily one while the shadow runs, rule 9, so the
asking runs the other way. Each answer the Lua list settles on is ranked as the stage ranks it and
handed to the app, through `~/.olm/run/filesearchshadow.json` and `olm://shadow`. The app answers
it with an engine of its own and logs one line per query to `~/.olm/log/shadow-filesearch.jsonl`.
`serves` is empty while it runs, so file search's key opens the Lua list, and a trial adds the tool
back for the trial alone. A search leaves out frecency's bonus on both sides, and the recent list
and a folder search are logged as skipped, steps 1.4d and 1.4e.
Issue: the dry gate refused the shadow's `rank.apply` in `root/compose.lua`. Fixed: it ranks only
to compare and shows nothing, so both lines carry a search-exempt reason.
Result: the dry suite, 2124 unit cases and 40 bridge checks pass. A live check, with no screen
and no key, ran the Lua engine headless: `report` gave the same 155 files in the same order on
both sides, `invoice` nothing on both, and the empty query was skipped.
Open: a few days of real use. Then the log is read, and every line that is not `same` is a bug
fixed before 1.3e is ticked.

**1.3g built, the app's structure, 2026-11-08.** The pilot is on `docs/DESIGN-APP.md`'s layers.
`OlmKit` holds the vocabulary and `ListSource`. `OlmCore` holds the stage, which took the
highlight, the slots, the keys, the icon cache and the redraw that skips an unchanged answer out of
`main.swift`, the searcher that ranks every list on an actor of its own, the look and the shadow,
now written once for any source. File search is the module `FileSearchPlugin` under
`app/Plugins/FileSearch`, its grammar, its index and its source, depending on `OlmKit` alone, and
it answers rows unranked, the stage ranking them, and Return and reveal as effects. `main.swift` is
the composition root alone. The new layers build in Swift 6's language mode, the ported search,
the geometry and the check programs in Swift 5's.
Issue: a superseded index ask never answered, which an async ask cannot do without leaking its
continuation. Fixed: a cancelled ask ends the helper and throws, and the stage cancels the task
before it on every keystroke.
Issue: the shadow's headless check stopped writing lines. Cause: with no list open, the Lua stage
refreshes file search with its own empty query right after a search started from the console, so
the test, not the code, lost its query. The app half was checked with a request written by hand
instead, `report` answered with 155 files as before, and a folder query skipped.
One change a person can see: a long file name now loses its middle rather than its end, the
`truncateMiddle` the Lua file search declares, which the pilot never read.
Result: the dry suite, 161 fixtures, 24 index and source checks, and the dependency check pass.
Open: the trial by hand.

**1.3g ticked, 2026-11-08.** The trial by hand passed, with the app serving file search's key for
the trial alone. Typing, steady icons, a long name cut in the middle, Return opening, Command and
Return revealing and Command and a digit opening its slot all worked, and Milos called it good.
Its key went back to the Lua file search after, and the shadow runs on.

**1.3f built, the three timings, 2026-11-08.** The swift chooser's panel times itself,
`native/Timings.swift`, so the Lua file search inside Hammerspoon and Olm.app's are measured by the
same code on the same clock. Echo is a key down to the commit that draws the field with it, rows a
key down to the commit that draws the first rows sent after it, settled to the last rows sent
before the next key, and stall the longest gap on the main thread while the list is open. A key
whose rows did not change sends none, so it has no rows time. It runs only while
`~/.olm/run/timings` exists, each open writes one line to `~/.olm/log/timings.jsonl`, and
`test/timings.lua` reads it as a table per process and list.
Result: the dry suite, 2124 unit cases, the swift pane and package checks, 161 fixtures and the
index check pass, and the reader was checked on lines written by hand.
Open: the trial by hand, the same searches typed in each, large result sets among them.
Issue: in the trial, file search opened by its own key showed no rows for anything typed, while
the launcher's route to it worked. Cause: the shadow of 1.3e ran `open` to hand each answer to the
app, and running it while that list was up emptied it. The headless check of 1.3g that stopped
writing lines was the same fault, not the test. Fixed: the bridge starts the app once when the
shadow is wired and tells it each answer by a distributed notification, so nothing runs `open`
while a list is up. Milos checked file search by its own key with the shadow on.
Issue: with the app serving the key in round 2 of the trial, the key took focus and no list was
drawn. Cause: the bridge starts the app with `open -j`, hidden, and a hidden app's panel takes key
but is never drawn. Fixed: the stage unhides the app as it opens a list, checked by starting the
app hidden and Milos opening file search by its key.

**1.3f ticked, 2026-11-08.** The trial by hand ran the same searches in each, five lists in the
Lua file search and two with typing in the app, which is a first look rather than a large sample.
In milliseconds, median, 95th percentile and worst. Echo, Lua 46, 90 and 99, the app 28, 39 and
39. First rows, Lua 46, 90 and 99, the app 67, 172 and 172, since Lua draws its rows in the key's
own turn and the field waits for them. Settled, Lua 57, 198 and 9133, the app 67, 172 and 172.
Stall, Lua 58 and 95, the app 48 and 71, likely the window opening and not measured further.
Typing in the app never waited on the search, and Milos called it good. Short queries became 1.4g.

**1.4a built, the preview pane, 2026-11-08.** File search's manifest has a preview pane, so the
app's window opens as wide as the Lua one, the window, the list and the pane's region placed as
`windowRects` in `view.lua` places them. The highlight resting for `settleMs` asks the source's new
`preview`, which reads the row in process, the helper's own stat, folder scan and head read, on a
thread of its own and bounded by `peekSeconds`, and answers a `Preview`, the header's facts and a
body, ported from `sidepanel.lua`'s describers. OlmCore lays it out with a port of the parts of
`lib/ui` a pane uses, `measure.lua`, `tabs.lua`, `layout.lua` and `sidepanel-nodes.lua`, off the main
thread, along `previewpane.lua`'s native scroll path, so the header scrolls with the body as it does
under the swift chooser. The elements are drawn by the swift chooser's own `PanePanel`, in the
chooser's window. No row, or a status in its place, shows the empty state. Command and J or K
scroll it by 120 points, a scroll over it is the view's own.
- The bridge hands what the app lacked. `chooser.json` has a `pane` section, each half's type roles,
  colours, spaces, pad, nested radius and the interior's inset and radius, from
  `providers/swift/pane.lua`'s `tokens`. `filesearch.json` has the `preview` block.
- A width is NSString's size with the font alone, which is what `hs.drawing.getTextDrawingSize`
  answers, equal to the last bit for every role's font on this machine.
- `test/fixtures/chooser/pane.json`, 19 cases recorded from the live Hammerspoon read only by
  `test/fixtures-pane-record.lua`: wrapped lines and tabs, a long word, a carriage return, a head
  past its budget, two cut by the read cap, an empty file, three folders, a bundle, a gone path, two
  picture types, a binary, a read that never answered, a dotfile, a deep folder, and the empty state,
  both halves. `test/fixtures.lua` lays them out again through the Lua files over the recorded
  widths, and `olm-fixtures` through the app's port with its own measurer, frames within half a
  point. `olm-index-check` checks the in process read against the helper's peek.

Not in this part:
- Pictures are 1.4b. A type the thumbnail chain draws shows PREVIEW and "no preview", the words
  the Lua pane shows when no generator answers.
- The USED fact is frecency, 1.4d.
- What reaches the app for the scroll keys is believed and not seen. The list's leader is held in
  Hammerspoon, and with no Lua list open Hyper with Command and J is unbound there, so ChordKey's
  passthrough posts the leader's key and then Command and J, which is what the app reads.

Result: the dry suite, `olm-fixtures` with 20 pane checks, `olm-index-check` and a release build of
the app pass. `test/units.sh` was not run, since it runs through the live Hammerspoon on main.

**1.4a ticked, 2026-11-08.** Committed as `b987dafd`, then the trial by hand. Milos found the pane
good and the open slow, a blank window, then the list, then the preview, and the scroll keys dead.
- Issue: the slow open. Cause: three steps of fifty to a hundred milliseconds each, `open` handing
  the key to the app, measured at 55 ms a round trip, the window shown before its first rows, and the
  first preview waiting out the settle. Fixed: host/bridge tells a running app by the distributed
  notification `local.olm.Olm.open` and starts one not running with `open`, the stage holds the
  window until its first rows land and the first row is described, at most 150 ms, and that first
  row skips the settle, as the Lua pane's first dock does. Milos saw it open in one go.
- Issue: Hyper with J or K, and with Command and J or K, reach nothing in the app's list. Cause: the
  leader is held in Hammerspoon, which with no Lua list open swallows the list keys whose list is
  closed and runs Hyper and J's global binding, so the passthrough the build believed in never
  happens. Open: the list keys over the bridge, 1.4f, the scroll keys among them. The arrows and the
  trackpad work.
- Seen, not a fault of this step: `.app` lists Safari alone in both file searches, since the helper's
  recent list skips folders and Safari's bundle is the one the index does not mark as one.
Open: the trial by hand, after a reload writes the new run files.

**1.4b built, thumbnails, 2026-11-08.** File search's pane draws the picture the Lua pane draws for
every type `thumbs.lua` covers. `Thumbs.swift` in the plugin ports the chain, a raster or an icon
set no larger than `nativeMaxBytes` drawn from the file, everything else the chain covers, a larger
raster among it, rendered by `qlmanage -t -s imageEdge -o SCRATCH FILE`, the Lua invocation, so
both panes are handed the same pixels, checked at 72 dpi and 600 pixels on the larger edge. A
plugin hands a path, `Preview.Body.picture` in `OlmKit`, never an image. A render not made yet
answers PREVIEW and "rendering" with the preview `pending`, and the stage then asks
`previewLanded` on the same generation and repaints where the pane is scrolled, the picture or
"no preview", as `sidepanel.lua`'s `_image` repaints. A raster the system cannot read says no
preview at once. OlmCore's `PanePicture` reads the file through NSImage, the size `hs.image`
reports, and decodes it once into a bitmap at the pixels it is shown at, on the task the pane is
laid out on, so the main thread draws decoded pixels. `PaneLayout` ports `kit.image` and
`imageFit`, the slot's width or the picture's own with upscale false, the nested radius clip and
the layout's own clip put back after it.
- The renders keep one owner each, rule 1. The app writes its own under
  `~/.olm/cache/filesearch/previews-app`, named and swept as the Lua side names and sweeps its own,
  and only reads the Lua side's `cacheDir`, so a file rendered there is not rendered twice.
- A render is bounded at 20 s, two asks for one file join one render, and the last row to stop
  waiting ends it, which is not remembered as a failure. A failure is remembered for the open.
- `pane.json` gains six picture cases, wide, tall past the pane so it scrolls, smaller than the
  pane, rendering, a render landing after the first paint, and wide on the light half, recorded
  read only from the live Hammerspoon, the old cases unchanged. `olm-index-check` pins the
  cache name against one the Lua side made, the Quick Look arguments, the chain's choice, a real
  raster, a real svg rendered into its own folder, a cancelled wait, and the decode's size.

Not in this part:
- The Lua pane holds a picture for the open, the app decodes it again on each return to a row.

Result: the dry suite, `olm-fixtures` with 26 pane checks, `olm-index-check` and a release build of
the app into a scratch folder pass. `test/units.sh` was not run, since it runs through the live
Hammerspoon on main.
Open: the trial by hand.

**1.4b ticked, 2026-11-09.** The build was `0ea03917`, then the trial by hand, in three rounds.
- Milos found the pane stale. Moving from a row whose picture was rendering left the old row up
  until the render finished, and then the pane jumped. A trace was added to find the hold and could
  not be read, since the unified log redacts an NSLog argument, so the cause is not known. What
  holds it is a rule rather than a fix, Milos's, that the pane never shows a row the highlight has
  left. `Stage` clears it after 150 ms, `staleMs`, to the row's name over a spinner, whatever the
  read waits on, and a row cleared is read again on a return.
- A picture on its way is drawn with the system's spinning `NSProgressIndicator`, centred and
  floating over the scrolled content, in place of the word rendering, which the Lua pane still
  shows, so the two panes differ there by Milos's call. The stage asks `previewLanded` again while
  an answer is still pending.
- The second round found PDFs in `~/Documents` showing only the spinner. They were iCloud
  placeholders, `dataless` in the stat flags, and reading the head downloaded the file first. The
  pane now reads the stat alone for such a file, draws the heading and the facts, and says in
  iCloud, not downloaded, never downloading it, Milos's call. A Download action is 1.4i.
- The third round passed, ten numbered checks, placeholders, rendered PDFs, a small PNG, a video,
  fast arrows, typing and Escape during a render, Return on a placeholder, flicking between drawn
  rows.

Result: the dry suite with 317 fixture cases, and `test/units.sh` with 2124 passing.
Open: the Lua pane keeps downloading a placeholder on a preview, rule 7.

**1.4j built, folder permissions, 2026-11-09.** Three parts, as the step says.
- `app/build.sh` signs ad hoc with `--identifier local.olm.Olm` and the designated requirement
  `identifier "local.olm.Olm"`, so `codesign -d -r-` no longer names the build's hash. Whether the
  privacy system keeps a grant across a rebuild for such a requirement is known only live, so the
  trial checks it first. A certificate made once on the machine is the fallback.
- `Info.plist` carries `NSDesktopFolderUsageDescription`, `NSDocumentsFolderUsageDescription` and
  `NSDownloadsFolderUsageDescription`, each saying file search reads the files it finds to preview
  them.
- `Access.swift` in the plugin keeps the answers in `~/.olm/state/filesearch/folder-access.json`,
  the store `docs/DESIGN-APP.md` names, through a new `store` on `PluginContext`. Until they are
  asked, the person's list answers one pinned row, Allow File Search to Read Your Folders, whose
  preview says why. Choosing it touches each folder in turn on a background thread and answers the
  new effect `reopen`. A refusal leads the next open with Turn On Documents in System Settings,
  once, which answers `openURL` with Files and Folders. A refused folder is tried again at each
  open, which raises no prompt. The shadow's source is built without asking.
- `olm-index-check` gains 13 checks, with macOS's answer handed in, so no prompt is raised.

Open: the trial by hand, a rebuild keeping the grants first.

**1.4j ticked, 2026-11-09.** The build was `44570926`, then the trial by hand, in three rounds.
- The first round allowed all three folders, so the refusal was not tried, and Milos asked for an
  icon on the row. It wore `hand.raised` ✋, Olm's symbol for a permission held back, and he read it
  as stop. His rule, a row a person chooses wears what choosing it does, never the state it is
  about, so both rows wear `checkmark.circle` ✅, Apply's, the lock being a VPN's alone. The rule is
  in the hammerspoon `AGENTS.md`, the olm-plugin skill and `decisions/olm-icons.md`.
- The second round refused Documents. The files there were still listed, since Hammerspoon builds
  the index, and the pane said nothing about the refusal. Turn On in System Settings was said once
  and gone, and System Settings gave no clear switch. Replaced by Ask Again for Documents, which
  stays while a folder is refused and resets the app's own answer for that folder alone with
  `tccutil reset SERVICE local.olm.Olm`, then touches it, so macOS asks once more. A failed reset
  opens Files and Folders. A file in a refused folder says so in the pane. `tccutil` is declared in
  file search's manifest beside `qlmanage` and mapped as shipping with macOS.
- The third round passed. The app was rebuilt and installed over the answers, and Desktop and
  Downloads previewed with no prompt, so the requirement naming the bundle id keeps a grant across
  a rebuild and no certificate is needed. Ask Again raised the prompt, Allow removed the row, and a
  file in Documents previewed.

Result: `olm-index-check` with 19 checks of the permissions, the dry suite and `test/units.sh`.
Open: nothing.

**1.3e read, the shadow's log, 2026-11-09.** 49 lines from 2026-11-08 to 2026-11-09, 25 skipped by
design, the recent list for 1.4d and a folder for 1.4e, 16 the same and 8 not.
- One, ids 900 and 901 with `/nonexistent/report.pdf`, is taken to be a made up answer written
  while the shadow was built, from its time and its path. Not traced to the command.
- Seven were one fault, on the Lua side. The helper kept a name only when it held every word
  whole, and the list ranks with the shared search, which keeps a word one edit away or spelled in
  pieces. Lua typed on over rows a shorter word brought back, so `repo` brought `repost.svg` and
  `report` kept it, while the app asked afresh for the settled query. The app's counts were a fresh
  helper search's exactly. Which files a query found hung on how it was typed.
- Fixed in the shared helper, so both sides. `fileindex.swift` is compiled with
  `app/Sources/OlmSearch/Match.swift`, handed to the plugin as the `matchsource` lib, and keeps a
  name exactly when the list would, behind a prefilter. A fresh `report` gives 156 as the narrow
  did. A search is 20 to 60 ms in its own process, one and two letters about 100 ms. Making the
  narrow as strict instead, and a third copy of the matcher, were rejected,
  `decisions/olm-filesearch.md`.
Result: the dry suite, `olm-index-check` with three new checks, a typo, a fresh search agreeing with
the narrow and an accent folded either way, and `test/units.sh`.
Open: Milos's trial on the Lua file search, then the shadow from line 50 on, and 1.3e is ticked
when that stays clean. A scoped search still hands its first word to fd as typed, for 1.4e.

**1.3e trial, round one, and 1.4g built, 2026-11-09.** Milos typed the queries on the Lua file
search. `report`, `hello`, `index.js` and `repo` were fine. `heelo` typed quickly led with
`HelloWorld.jsp` and typed slowly showed only the Heebo fonts. Cause: the engine asked nothing more
when a text only grew and ranked the held rows again, which is sound only for a substring. `hee`
gets no typo at three letters, so it never brought `HelloWorld.jsp`. Fixed: no narrow on either
side, the held rows shown with the searching row until the round trip after the debounce lands.
He asked too for the search to start on the first letter, which is 1.4g, so `minChars` is 1 in
`config/filesearch.lua`, `engine.lua` and `Source.swift`, both sides together as 1.4g said.
Result: the dry suite, `test/units.sh` with the typing on cases rewritten, `olm-index-check` with a
grown text asking again.
Open: round two of the trial, then the shadow from its next line, and 1.3e and 1.4g are ticked.

**1.3e and 1.4g ticked, 2026-11-09.** Round two of the trial passed, `heelo` quick and slow, one
letter, two, back to the recent list and a long query typed quickly. Before it, the Lua engine was
driven headless with no list open, six queries typed at once and one letter at a time a second
apart, `heelo`, `report`, `scre`, `index.js`, `hello` and `r`, and each ended on the same paths
both ways, 13, 156, 630, 9, 11 and 2000. The shadow after the second fix, from 12:21 UTC, is the
same on every search, and its one difference since line 50, `repo` at 12:15 UTC, was six minutes
before it, the two sides first apart at row 176, the narrow's fault. Its recent list is still
skipped, which 1.4d answers.
Result: the shadow clean, the dry suite, `test/units.sh` and `olm-index-check`.
Open: the shadow keeps running until 1.5. A scoped search hands its first word to fd as typed,
for 1.4e.

## Where the facts come from

The facts below were checked on 2026-11-05 by three read only sweeps of the spoon. Recheck any
citation before acting on it, since the spoon moves.

## The rules every step follows

These are what keep the blast radius small, and a step that cannot meet all of them is split
until it can.

1. **One owner per responsibility at every moment.** The chooser, each key, each plugin, the
   clipboard monitor, each store and each window action belong to exactly one process. A step
   moves one owner and never two.
2. **Off by default, and one switch to go back.** Every new path is off until it is turned on on
   one machine, through the `olmapp` machine piece or one setting. Going back is turning it off
   again, and the step is not finished until going back has been tried and shown to restore the
   old path.
3. **Shadow beside the flip, never in front of it.** Wherever the app takes over a decision the Lua
   side makes today, a ranking, a keymap, a list of rows, it computes the same answer beside the
   Lua one and logs every difference. The flip comes as soon as the step's own checks pass and a
   direct comparison on this machine agrees, behind the switch rule 2 asks for, and the shadow keeps
   logging after it, so a difference real use finds is read and fixed as the work goes on. Revised
   on 2026-11-20, see rule 10. Until then the flip waited for the log to stay empty over real use.
4. **Fixtures are the gate.** Behaviour that moves is pinned first as language neutral fixtures,
   input and expected output in JSON, that the Lua side and the Swift side both run. The Swift side
runs them from programs rather than `swift test`, decided at 1.1. A part moves
   only when its fixtures pass in Swift.
5. **Plugins do not learn they are bridged.** The Lua side of the bridge is one core host the
   composition root names, wrapping the registry and the stage presentations, so no plugin file
   changes for a step that serves it over the bridge.
6. **Nothing is removed by a step.** Switching the Lua path off is a switch. Deleting a Lua
   plugin, a lib or the Hammerspoon cask is a separate act with Milos's go ahead, after its
   replacement has run on every machine that uses it, as rule 4 of the root `AGENTS.md` says.
7. **No new Lua work that the bridge will retire.** No more work on the canvas chooser or the
   legacy provider. Work that helps Lua plugins while they are still served, such as moving a
   blocking call off the main thread, is welcome.
8. **Typing never waits.** In the app the main thread holds the input field and the list and
   nothing else. Ranking runs on a search actor cancelled by every keystroke, and indexing,
   walking, thumbnails and every answer from Hammerspoon arrive on background work and stream
   into the list. A step that puts other work on the main thread is not finished.
9. **Nothing is lost at a flip.** Stated by Milos on 2026-11-08. A person using the machine
   never loses a feature as the plan moves. The app may be tried with fewer features while the
   piece is on for a trial, but the app becomes the daily path only when every feature of what it
   replaces works in it, checked one by one against a written list of those features. A feature
   the app does not have yet keeps the Lua path, so a flip that would drop one waits. The core's
   look is a feature too, stated by Milos the same day. The app's chooser draws with the swift
   chooser's own style, sizes and placement, handed over by the bridge rather than written again
   in Swift, so the only difference a trial shows is a part not built yet, each named in its step.

10. **Development never waits on a measurement.** Stated by Milos on 2026-11-20. Nothing in this
   plan stops for a measurement taken over time, a shadow's log, a day of use, a timing or a trial's
   numbers. Whatever is to be measured is set running on the side, recorded where it will be read,
   and the next step starts at once. Each later session reads what has gathered, `~/.olm/log` and
   the list under Open measurements, and fixes what it shows as part of the work then. A
   step is finished when its checks pass, never when a measurement has run long enough. Something
   only a person can do, a grant or a look at the screen, is asked for once and the work goes on
   beside it.
11. **A setting applies while the window stays open.** Stated by Milos on 2026-11-24. A setting
   whose owner has moved into the app applies the moment it changes, with no reload of Hammerspoon,
   no restart of the app and the Settings window left open, so a step that moves an owner also
   turns its settings live. A reload stays only where Hammerspoon still owns the setting, and each
   one left is listed below with the step that ends it. The applications, their keys, the Globe
   key and the plugin switches, 6.2 and stage 4. The Leaders page, until the app owns the leaders. The chooser, the fonts and the icon set, which the
   Lua kit reads at load, once the app draws every list. A plugin's own settings, once its plugin
   is the app's.

## How we test

Five layers, each catching what the one before cannot.

**Fixtures.** One shared directory of JSON cases per behaviour, ranking, keymap resolution,
leader allocation, list keys, the bottom bar model and the file search grammar to begin with. A
Lua runner in the dry gate reads them, so they can never drift from the Lua behaviour they
describe, and `swift test` in the app reads the same files. A fixture is added in the commit that
changes the behaviour it pins.

**The existing gates, unchanged.** Every step that touches the spoon still passes
`test/drygate.sh`, `test/goldens.sh`, `test/units.sh` through the running Hammerspoon,
`test/swiftpane.sh` where the Swift library moves, the BrowserTabs suite where that plugin moves,
and the console gate after every load. The goldens are the strongest proof that a Lua side step
changed nothing, since they record every chord, the launcher catalog and each cheat sheet.

**Bridge transcripts.** A recorded set of requests and the replies the Lua side gave, written as
a golden. The Lua side replays it over fakes in the dry gate and the app replays it against a fake
bridge in `swift test`, so either side changing what it says fails offline before anything runs
live.

**Shadow logs.** Rule 3 above. Each shadow writes its differences to a file under the olm data
root, and a step reads that file before its flip. An unexplained difference blocks the flip.

**Live trials, by hand.** The Hammerspoon side through `bin/hs-devlock`, the app as a separate
process. Nothing drives the screen or the keyboard until Milos says start. Each trial includes the
back out, switching the new path off and checking that the old one answers.

Every trial handed to Milos is written out explicitly, stated by him on 2026-11-09. He is never
asked to work out what to try. The hand over is a numbered list, each line one thing to do and what
he should see when it is right, followed by a few scenarios that might hold a hiccup, each saying
what to do and what a fault would look like, and it ends with what to report back. Whatever needs
him outside a trial, a command, a setting, a password, is written the same way.

Performance is measured rather than felt. From stage 1 on, the app records the time from a key
down to the field showing it and to the first rows, and the longest main thread stall while a list
is open. A step that moves search or rows must not make any of the three worse.

## Stage 0, contracts, inside this repository

Nothing a person sees changes in this stage. The steps run in the order listed.

**0.5 Gather LuaSkin into one Swift file.** LuaSkin and the Lua C API are used in
`native/Entry.swift`, `native/Lua.swift`, `PaneReader` in `native/Pane.swift` and the five
initialisers in `native/Model.swift` that take a `LuaReader`. Those last two move into `Lua.swift`,
so the Lua facing code is two files commented as the seam, with no behaviour change. Test, `test/swiftpane.sh`, `test/swiftview.lua`, a live load with the swift
chooser serving and a clean console. Back out, revert the commit.

**0.1 The decision record.** Done 2026-11-05, `decisions/olm-standalone.md`.

**0.2 Fixtures for ranking.** The cases in `test/ranking.lua` are written as JSON in a fixtures
directory, and a Lua runner in the dry gate reads them. The old test stays until the runner covers
everything it did. Blast radius, test code only. Test, the runner and the old test agree on every
case, and a deliberately broken case fails the gate. Done as `test/fixtures.lua` and
`test/fixtures/ranking/`, rule cases for the rank engine, the launcher's memory and its ordering, and a
recorded corpus of 74 queries over one launcher shaped list, so the Swift port is checked beyond the
rules. Only the shared fuzzy matcher is pinned, since a hand written test matcher has no JSON form.

**0.4 The bridge protocol, on paper.** `docs/PROTOCOL-BRIDGE.md`. Line delimited JSON RPC. The
messages are the catalog, rows for a query tagged with a generation so a stale answer is
dropped, choose a row, run an action, the actions pane verbs, preview panes as the canvas element
lists `native/Pane.swift` already draws, icons as keys, pictures as paths and never `hs.image`
userdata, and surface state for the list keys. The row fields are the ones `rank.lua` already
states. It also names the `olm://` URLs the pilot uses. No code. It gets an adversarial review,
since everything after it stands on it.

**0.6 A data source protocol in front of the library.** The Swift sources compile a second way,
as a Swift package with no LuaSkin and no Lua, with the Lua entry as one adapter of that protocol.
The Hammerspoon build is unchanged. Test, both builds succeed, the Hammerspoon one passes 0.5's
tests, and the package build has a smoke test that shows a list from a fake data source with no
window.

**0.3 Fixtures for the rest, one area per step.** The file search grammar from
`plugins/filesearch/query.lua`, the bottom bar model, keymap resolution, `KeyRemap.allocate` and
list keys, each lifted from its existing plain Lua test and golden the same way as 0.2. The file
search grammar comes first, since stage 1 needs it. The chord engine's tap and hold timing waits
for stage 5, since it needs fixtures of a different shape, event traces with timestamps.

## Stage 1, the pilot, file search in the app

File search goes first because it is where Olm freezes today and because it needs almost nothing
from Hammerspoon. `plugins/filesearch/AGENTS.md` measured paints holding Hammerspoon's main thread
for about 380 milliseconds, and since Hammerspoon owns every leader key, a stall there is a stall
of the whole keyboard. Its index helper is already Swift, `sources/fileindex.swift`, and opening,
revealing and Quick Look are native APIs, so the pilot needs no socket bridge. Hammerspoon only
says show file search, through an `olm://` URL.

**1.1 The app shell.** Olm.app builds from the package 0.6 made, runs with no Dock icon, keeps one
instance, and answers `olm://` URLs. It is the machine piece `olmapp`, off by default, built on the
machine from source the way the swift chooser library is, with its toolchain declared like every
other tool. Test, it starts and answers a test URL, and quitting it changes nothing in
Hammerspoon. Where its code lives is open question 1, decided before this step. Done as `app/` in
the spoon, a package depending on the swift chooser's, wrapped into a bundle by `app/build.sh`,
built into `~/.olm/app` by `src/setup-olmapp.sh` where the piece is on, and checked by
`test/olmapp.sh`. Since 2026-11-23 it is built into `/Applications`, asked by Milos.

**1.2 The trigger.** A core action in `host/bridge` opens the app's file search through the URL,
and only where the `olmapp` piece is on. It takes file search's open key on that machine, how it
does so being decided in this step without a per machine copy of `config/keymap.lua`, since a
difference between machines is a piece and never a branch. The Lua file search stays exactly as
it is, reached by its launcher scope until the launcher moves in stage 3, which is a known second
route for that time. Test, the keys golden on a machine without the piece is unchanged, and on one
with it the chord opens the app. Back out, the piece.

**1.3 Search, open and reveal.** The app's file search on the threads rule 8 names, the index
built from the same Swift sources the helper uses, the walk on background work, ranking through
the Swift port of `rank.lua` and the file search grammar. Gate, the ranking and grammar fixtures
pass in Swift before the flip. Shadow, for a few days each query is answered by both, the Lua one
through a command line ask, and the differences are logged. Test, the three timings measured
against the Lua file search, and a live trial of a large result set while typing. There is no flip
in 1.3. The app still lacks the preview pane and the rest of 1.4, and rule 9 holds the flip until
1.5.

**1.3g The app's structure.** Written at Milos's request on 2026-11-08, before 1.4 adds most of
file search to the app. `docs/DESIGN-APP.md` is the design, the layers, one `ListSource` protocol
every list answers through, native or bridged, and a plugin as a module of its own. This step
moves the pilot onto it as that file's last section lists, with nothing a person can see changed.
Test, the fixtures, the index check and a trial by hand. Every step after it builds on that
structure and never grows `main.swift`.

**1.4 The rest of file search, one per step.** The preview pane, thumbnails, Quick Look and
frecency, each its own step and trial. Frecency is a store, so it has one owner. The app reads the
Lua history once at its flip and owns it from then on, and the Lua side keeps its copy so the back
out loses nothing that came before. Two more steps came out of rule 9 on 2026-11-08. 1.4e is
the folder search, the scope with a folder walk, the directory aliases from `config/filesearch.lua`,
Into Folder and Up a Level. 1.4f is the bottom bar, the actions pane and the info pane, Copy Path,
Reveal in Finder on its own key, Command and a digit, and the person's `lists` keys for file
search read over the bridge.

1.4f, where to start, written 2026-11-09 after 1.3e and 1.4g. Nothing is built yet. Its first piece
is a short design note, for Milos to agree before any code, on how a list key reaches the app's
list, since today none does. The leader is held in Hammerspoon, and with no Lua list open the leader
swallows a key whose list is closed and runs the global binding instead, Hyper and J for one, so
Hyper with J or K and with Command and J or K never reach the app, which the 1.4a trial found. The
arrows and the trackpad do, being the app's own. The shape to start from is 3.4's, brought forward
for file search alone. While the app's list is open the app is a surface to `lib/nav.lua`, its
`isShowing` answered from state the app pushes over the bridge and its verbs sent as bridge
messages, so a list key moves the app's list as it moves a Lua one and the keys golden is
unchanged. The facts it rests on. `host/bridge/init.lua` hands a served tool `olm://filesearch` and
talks to a running app by distributed notifications, `local.olm.Olm.open` and
`local.olm.Olm.shadow`, so a third note for a verb fits that, and the app needs a way to tell
Hammerspoon its list is up and down. File search's verbs are its manifest's `surface`, the primary
Open, the secondary Reveal in Finder on Command and Return, and the extras, scroll the preview pane
on Command and J and K, Quick Look on q, Into Folder on l, Up a Level on h, Reveal in Finder on f
and Copy Path on y, each with its `applies` or `needs`, and the person's `lists` section of
`config/keymap.lua` moves them. The app already compiles the swift chooser's own library,
`lib/chooser/providers/swift`, whose `native/Bar.swift` and `native/FloatingPane.swift` draw the
bar and both floating panes, so the look comes from there under rule 9 and the words from
`lib/hints.lua`'s `bottomBarModel`, handed across the way `chooser.json` hands the look. Then the
build, in pieces each with its trial, the keys first since the panes need them, then the bar and
the info pane, then the actions pane with Copy Path and Reveal in Finder, then Command and a digit.
Quick Look on q waits for 1.4c, Into Folder and Up a Level for 1.4e, and Download for 1.4i.

1.4g came out of the 1.3f trial on 2026-11-08. File search holds an unscoped query under three
characters on the recent list with a keep typing row, `minChars` in `plugins/filesearch/engine.lua`
and the app's copy in its `Source.swift`, a limit from when every search ran Spotlight and one
letter matched nearly every file. The app's index answers in memory, so it no longer needs it. It
waits for 1.3e, since a limit changed on one side only would log every short query as a
difference. Both sides then lower it together where the Lua side's Spotlight keeps up, measured
with the 1.3f timings, and otherwise the app alone once it serves file search for good.

1.4h came out of the 1.4a trial on 2026-11-08, asked for by Milos. A bare type token is the recent
list of that type, and the helper's `recent` in `plugins/filesearch/sources/fileindex.swift` skips
every folder, so `.app` lists only Safari, whose bundle the index does not mark as a folder, and
leaves out the sixty other apps in `/Applications`. A folder whose name ends in the type asked for is
a file to the person, a bundle, so `recent` keeps it when a type is given. The helper is the one
both file searches ask, so both change in the same step and the shadow of 1.3e sees no difference.
A bundle's row and its preview pane stay a folder's, KIND Application for an app.

1.4i came out of the 1.4b trial on 2026-11-09, asked for by Milos. A file in a synced Documents
folder can be a placeholder iCloud holds, `dataless` in its stat flags, and reading its head or
rendering its thumbnail downloads it first, so the pane waited on the download. Since 1.4b the
app's pane never reads such a file, it draws the heading and the facts from the stat and says the
file is in iCloud and not downloaded. 1.4i adds Download as a verb of file search's actions pane,
with a shortcut of its own in the manifest, the pane naming that shortcut beside not downloaded, and
the preview drawn once the download lands. It needs the actions pane and the list keys of 1.4f.
The Lua file search keeps downloading on a preview, rule 7, and the app alone carries this.

1.4j came out of the 1.4b trial on 2026-11-09, asked for by Milos. macOS asks once per protected
folder, Desktop, Documents, Downloads, iCloud Drive and a removable or network volume, the first
time the app touches a file there, so the prompts arrived one by one in the middle of a search as
a preview or the helper reached a folder. Worse, the app is signed ad hoc and its designated
requirement is its cdhash, so every build is a new app to the privacy system and a grant is
forgotten on each `setup-olmapp.sh`. Three parts, in order.
- One identity across builds. The app is signed with a designated requirement that names its
  bundle id rather than its hash, or with a signing certificate made once on the machine, whichever
  the trial shows macOS keeps a grant across a rebuild for. Test, grant Documents, rebuild, and
  open a file there with no prompt.
- The words macOS shows. `Info.plist` gains the usage descriptions for the folders file search
  reads, so each prompt says why.
- Asked up front. On the first open of file search, before any search, the list shows one pinned
  row asking to let file search read the protected folders among its roots, and choosing it
  touches each folder in turn, one prompt at a time, then shows the list. The answers are kept
  under the olm data root, so it is asked once. A folder refused is said once in the list, with a
  row that opens Files and Folders in System Settings, since macOS never asks a second time.

**1.5 Parity, then the flip.** A written list of every feature the Lua file search has, read from
its manifest, its README and `config/filesearch.lua`, each one tried in the app by hand and ticked.
Only when every line is ticked does the piece open the app as the daily path, and going back is
still the piece. The launcher's slash scope stays on the Lua file search until stage 3, as 1.2
says.

## Stage 2, the bridge, read only

**2.1 Probe the transport.** A scratch script checks whether `hs.socket` listens on a Unix
socket, and what one round trip costs. Nothing in the config changes. The answer decides between a
Unix socket and local HTTP, and goes into the decision record.

**2.2 `host/bridge` serves, read only and off by default.** The Lua side serves the catalog and
the launcher's rows for a query, and nothing else, so nothing can be run through it. Every reply
is computed on Hammerspoon's thread but sent without the app waiting on it, and a query the app
has moved past is dropped by its generation. Test, a unit case over fakes, the transcript golden,
and a live check with a command line client asking for the catalog. Back out, the setting.

**2.3 Shadow ranking for the launcher.** The app ranks every real launcher query beside the Lua
answer the bridge sends, and logs differences. Gate, the shadow log stays empty over a few days of
real use.

## Stage 3, the app shows every list, ending at the resting point

**3.1 Choosing a row over the bridge.** The bridge gains `choose`, which runs the row through the
Lua launcher's existing run path, so app switching, window actions and everything else still runs
in Hammerspoon. Only the test client calls it at first. Test, the transcript golden grows a choose
case, and a live choose from the client does what Return does today.

**3.2 The app's launcher on a trial key.** The app's launcher, opened by a trial chord set in this
machine's keymap. Hyper and Space still opens the Lua launcher, so nothing a person relies on
moves. Test, a live trial by hand, and the three timings recorded.

**3.3 Hosted lists, one tool per step.** A launcher row that leads to a tool's list replaces the
rows in place through the bridge, as the stage does today. Caffeinate first, since its list is
small and pure, then the others one at a time, file search answered by the app's own. Until a
tool is served, its row is held back in the app rather than closing the app and opening the Lua
chooser, since one list must become another in place.

**3.4 List keys reach the app.** Hammerspoon still owns Hyper. While the app's list is open the
app is a surface to `lib/nav.lua`, an adapter whose `isShowing` comes from state the app pushes
and whose verbs are bridge messages, so Hyper and J moves the app's list exactly as it moves a Lua
one. Test, the keys golden is unchanged, and a live trial of every shared verb.

**3.5 The flip.** Where the `olmapp` piece is on, Hyper and Space opens the app, and when the app
is not connected Hammerspoon opens the Lua launcher as before. Back out, quitting the app or
switching the piece off. Test, both paths live, including quitting the app mid session. Gate,
2.3's shadow log at `~/.olm/log/shadow-launcher.jsonl` holds no difference left unexplained,
carried here on 2026-11-13.

**3.6 Every plugin's own list.** A tool's own chord opens its list in the app over the bridge, one
tool per step, the same way the launcher's hosted lists do.

## The resting point, Olm decoupled

Stage 3 ends here, and the route can stop here. It is reached when all of these hold on a machine
whose `olmapp` piece is on.

1. Every list a person opens, the launcher, its scopes and every tool's own list, is drawn,
   searched and navigated by Olm.app.
2. Typing and moving through a list never wait on Hammerspoon, and the three timings are recorded
   for the launcher and for file search.
3. Hammerspoon does what remains, the leader keys and the cheat sheets, app switching, window
   management and every plugin not yet native, all reached through the bridge.
4. kanata and the Karabiner driver run as they do today.
5. On a machine whose `olmapp` piece is off, the Lua Olm runs in full, and quitting the app on a
   machine where it is on hands every list back to the Lua Olm, which never starts the app again.

What it does not yet give is worth saying, so the resting point is not mistaken for the end. A
bridged plugin still computes its rows on Hammerspoon's thread, so a slow plugin can still hold a
leader key there for that moment, though it can no longer hold up typing in the list. Moving that
plugin native in stage 4 is what ends it for that plugin.

## After the resting point, the route to Olm alone

Written on 2026-11-20, once Milos called the resting point reached and asked to go on until Olm
stands alone. The end is Olm.app with no Hammerspoon at all. What is reached constantly by key, or
touches windows, typing and the clipboard, is the **core**, Swift built into the app. Every other
plugin is **external**, a program of its own run by the app in a sandbox, ours in Swift and anyone
else's installed without a build of Olm, `docs/DESIGN-APP-PLUGINS.md`. The four plugins the settings
window replaced, Olm Chooser, Olm Placement, Olm Theme and Olm Plugins, are not carried over,
and were deleted from the spoon on 2026-11-30.

Every move keeps the rules of the stages before it. A plugin's new form runs beside the Lua one in
shadow where its rows can be compared, then a flip switches the Lua plugin off in
`config/plugins.lua` for that machine, and switching it back on is the way back. No flip drops a
feature. Each step ends with Milos's trial. The order below can change, a step at a time.

### Stage 4, the plugin runner

The way external plugins run is built first, since stage 7 stands on it and every plugin after it
lands faster for it. Its steps are the design note's.

**4.1 The runner, the sandbox and a test plugin.** `PluginRunner`, an actor in the app with one
child per plugin, `ExternalSource`, the third conformance of the `Source` protocol, and the bridge
protocol over each plugin's pipes. Budgets on every request, the kill, the restart and the switch
off after repeated failures. The sandbox is proved on this machine first, a plugin running
caffeinate and mullvad under rules written from its manifest and refused what it did not declare,
and the disclaim of Olm's own grants. Test, a plugin built to be slow, to spin, to leak and to crash,
each shown to leave typing untouched by the timings of 1.3f on the app's side.

**4.2 `OlmPluginKit`, the `olm` command and the test harness.** A plugin written, tested and run
from a folder outside this repository. `olm plugin new`, `dev`, `test`, `install`, `log`.

**4.3 Installing and asking once.** The Plugins section of Olm Settings takes a dropped plugin, shows
the one sheet of what it asks for, builds it and lists it with its grants, its log and its switch. A
block in use is offered with Allow.

**4.4 Keep awake, a core plugin.** Small and pure, rewritten in Swift, checked against the Lua and
flipped. It was to be the first external plugin until Milos made every plugin of ours core on
2026-11-28, so it is built into the app, `app/Plugins/KeepAwake`, its rows checked against
`plugins/caffeinate/rows.lua` by a recorded fixture rather than a live shadow, since the row is a
pure function of the field, the session and the clock. The app holds the session, and on its first
start takes over the one Hammerspoon kept. Back out, `caffeinate` taken out of `serves`.

**4.5 The skill.** A Claude Code skill for writing an external plugin in any folder, written once 4.2
and 4.3 have settled the commands.

### Stage 5, keys

Nothing stands alone while Hammerspoon binds the keys, so this comes before the core moves, and
since 2026-11-20 before 4.2 to 4.5 too. `docs/DESIGN-APP-KEYS.md` is the design.

**5.1 The app hears the leaders in shadow.** kanata and the driver keep remapping the physical
keys and Hammerspoon keeps every binding. The app reads the compiled keymap over the bridge,
listens for Hyper and META as the real modifiers kanata sends, and logs what it would have run
beside what the binder ran. Gate, the keys fixtures pass in Swift and the log stays empty.

**5.2 Cheat sheets in the app.** Drawn natively from the same keymap rows, while Hammerspoon still
binds the keys. Test, the sheets golden against what the app draws, then a live trial.

**5.3 Key ownership moves one leader at a time.** META first, since window management is one
plugin, then Hyper. The keymap names the owner of every row so the two processes never both bind
a chord. A key whose action is still Hammerspoon's is run over the bridge. Back out, the owner
setting.

**5.4 The key daemon, optional.** `olmkeyd`, a root daemon that seizes the keyboard and types
through the same Karabiner VirtualHIDDevice driver, replaces kanata on a machine whose `kanata` piece
is on, with a tap backend for a machine without the driver that behaves as Hammerspoon does now,
blind in a password field. It takes over the pairing in `dotfiles/kanata/DRIVER`. kanata stays
installed and can be started again until the daemon has run long enough to be trusted. Olm stands
alone without it, kanata doing the remapping as it does today.

### Stage 6, the core in the app

One plugin per step, each a Swift module built into the app on native APIs, in the stage 4 way of
the earlier plan, fixtures first, a native source answering in shadow beside the bridged Lua one,
then the flip. The order is by how much leans on it. The launcher's catalog first, so typing in the
launcher no longer asks Hammerspoon for rows, then the app toggler and the windows, the keys a person
presses most, then the clipboard, whose flip moves the monitor and the store together, its store read
by the app from the same files before the flip so no history is lost and the Lua side can take it
back, then the rest.

### Stage 7, our other plugins, core

Each of ours rewritten in Swift as a core plugin built into the app, on native APIs where one exists
rather than the command line tool it calls today, a program it still runs run off the main thread
with a timeout, run in shadow and flipped. Display profiles first, since it is the one that must run
in the background and proves that path. Written as external plugins on 2026-11-20 and made core by
Milos on 2026-11-28, `docs/DESIGN-APP-PLUGINS.md` The split.

### Stage 8, Olm's own config and settings

Added on 2026-11-28, asked by Milos, once reading what Hammerspoon still writes into `~/.olm/run`
showed a layer no step moved. The lists of stages 6 and 7 move the work. This stage moves what every
list stands on, which Hammerspoon still decides: the person's config, read from `config/*.lua` by
`init.lua` alone, the keymap compiled from it into `keymap.json`, the settings declared in
`lib/settings.lua` with their checks and their store, the look handed over as `chooser.json`, every
list's bar as a `*keys.json`, the cheat sheets' layout, and every message, which the app sends to
Hammerspoon to draw. Until it is done Olm.app draws and Hammerspoon decides, `docs/DESIGN-APP-SETTINGS.md`,
and stage 9 cannot start. It can run beside stages 6 and 7, each step on its own, and each follows
the plan's way, fixtures first, the app's answer compared with Hammerspoon's, then a flip one switch
takes back. Hammerspoon reads what the app now owns, never a second copy, until it goes.

Its order among the rest, agreed by Milos on 2026-11-29: 8.1 and 8.2 before the rest of stages 6 and 7,
since every tool still to port has settings in the config and would otherwise read them through a
share wired for it now and rewired after 8.2, and 8.3 to 8.7 after the tools, each one served well by
its share until then and nothing ported redone when it moves.

**8.1 The format and the home.** Open question 7, decided with Milos before anything is moved.
Converting the config to TOML first was turned down on 2026-11-05 for the bridge, which serves JSON,
and left for "files the app reads itself", which these become. `icons.toml` and `typography.toml`
already are. Recommended, TOML in a folder the app reads, linked by stow from a package of its own,
with the Lua side reading the same files through a small reader until it goes, and the machine
files of rule 9 of the repository's AGENTS.md beside them.

**8.2 The config read by the app.** `settings.lua`, `keymap.lua`, `plugins.lua`, `apps.lua`,
`displays.lua`, `toggles.lua`, `filesearch.lua`, `processes.lua` and `machine.lua`, each rewritten
once in the chosen format by a converter whose output is read in `git diff` before it is committed,
and every value the Lua side read before read the same afterwards, a golden of the resolved config
compared before and after. Nothing a person sees changes.

**8.3 The keymap in the app.** `lib/keymap.lua`'s reader, its build, `applyLists`, the collision
checks and the leaders' policy ported to Swift, held to the keymap fixtures of 0.3c and to
`keys.golden`, its answer compared with `keymap.json` at every load, then the app's taken. The keys
the app already owns stop asking Hammerspoon what they mean.

**8.4 Settings decided by the app.** The declarations of `lib/settings.lua` and the four providers
move to Swift, the window's change is checked, saved and applied by the app in its own store,
`~/.olm/settings.json`, and Hammerspoon's Olm keeps a store of its own, `~/.hammerspoon/olm/settings.json`,
written by its four settings lists alone, Milos's call on 2026-12-02. A setting that changes something
still Hammerspoon's is told to it over the bridge until that thing moves.

**8.5 The look in the app.** The palette, the type roles, the kit's tokens, the spacing and the
motion read by the app from the files `src/check-theme.sh` writes and `config/settings.lua` held,
rule 9 of this plan ending, `chooser.json` compared with what the app works out, then retired. The
canvas chooser and the Lua kit keep their copy only while a list is drawn by Lua.

**8.6 The bars and the cheat sheets.** `lib/hints.lua`'s bottom bar model, the info pane's rule, the
actions pane's rows and the cheat sheets' layout from `host/leadersheet` ported, held to the bar and
sheet goldens, each list's `*keys.json` then no longer read. The held leader keys come with them,
Milos's call on 2026-12-08: Caps Lock and Right Option remapped and held by the app, the hold and the
tap, and when a cheat sheet shows, so 9.2 needs nothing of Hammerspoon's ChordKey.

**8.7 Messages.** The message, colour and report toasts drawn by the app on its own glass, the
motion of the chooser's, every `notify` the app sends Hammerspoon today answered in place.

**8.8 The repository's side.** What this repository runs that names Hammerspoon for Olm: the machine
files `src/setup-hammerspoon-apps.sh` copies, the theme emitter for Olm, the plugins' declared tools
collected without Lua, a `grants-probe` for Olm.app's own Accessibility and Input Monitoring, and the
dry gate's and the goldens' checks that read Lua replaced by checks of the app. Each one keeps
working on a machine that still runs Hammerspoon. Done as Olm.app's own module, `dotfiles/olmapp`,
and `step_if_any` in `setup.sh`. The Lua checks were kept rather than replaced, since Hammerspoon's
Olm stays a product of its own and they are its checks, while the app's already run beside them.

### Stage 9, Olm alone

Stage 8 until 2026-11-28, renumbered when Olm's own config and settings became stage 8.

**9.1 The first run.** A first run that walks through what macOS asks of Olm, Accessibility, Input
Monitoring, and the driver and the daemon where they are used.

**9.2 Olm.app needing nothing from Hammerspoon.** When the bridge serves nothing, every flip
switch, `launcherCatalog`, `appKeys`, `sheetsInApp`, `appToggler` and the rest, and every shadow log
is retired, and the bridge with them, since nothing is left to cross it. Hammerspoon's Olm stays a
product of its own, the two independent as the goal above says, so a machine may still run it, and
switching a machine's `hammerspoon` piece off is the person's choice, never a step. Hammerspoon's
Olm gets no settings window. It is managed through its files and its four settings lists in the
launcher, as before this project, Milos's call on 2026-12-02. With the telling of 8.4d stopped here,
Hammerspoon's store moves to `~/.hammerspoon/olm/settings.json`, filled once from
`~/.olm/state/settings.json`, written by its four lists alone, the piece 8.4c held until 2026-12-08.
That call retired this step's earlier
line that it owed a way to change its own settings. Until 2026-12-01 this step switched Hammerspoon
off, revised by Milos's call that the two stay independent. Today Olm.app still reads its list keys
from Hammerspoon through `~/.olm/run/<tool>keys.json`, and its Quit Olm App and Olm Settings
launcher rows are the bridge's, so both move into the app here.

**9.3 Signing and notarization,** with a Developer ID, when Olm goes to another person.

**9.4 Where Olm lives.** Decided by Milos on 2026-12-02, Olm.app moves to a repository of its own
once everything is extracted, and the spoon stays in this repository as a standalone, self
sufficient package. What leaves with the app is `app/`, `host/bridge`, the `olmapp` piece and
`src/setup-olmapp.sh`. The swift chooser under `lib/chooser/providers/swift/native` is Hammerspoon's
own and stays. `~/.config/olm`, `~/.olm/state/settings.json` and the fixtures the app's Swift ports
are checked against each need an owner the other side only reads, or a copy on each side, settled
when this step is planned. Milos's calls of 2026-12-09: the repository is
`~/Development/personal/olm`, a folder beside this one, created when Olm.app needs nothing from
Hammerspoon, 9.2 done, and it starts from a single commit, since this repository is private and its
history cannot come along. `app/README.md` is that repository's README, drafted on 2026-12-09, and
its History section tells how Olm came to be: Hammerspoon's own chooser, the canvas chooser, the
Olm spoon with its core and plugins, the swift chooser, Olm.app leaning on Hammerspoon over the
bridge, and Olm alone, with thanks to Hammerspoon and a link to it. It is brought up to date at the
move, since it is written as of the day the bridge is retired.

## Open questions

1. Where Olm.app lives. A repository of its own was recommended, since it is a product rather than
   dotfiles, with this repository installing it as a piece. Decided 2026-11-07 by Milos, it lives
   in this repository until Olm is decoupled, the resting point, and the question of a repository
   of its own comes back after that. The folder is chosen at 1.1. Answered by Milos on 2026-12-02,
   a repository of its own once everything is extracted, see 9.4.
2. Unix socket or local HTTP for the bridge. Decided by 2.1 on 2026-11-13 with Milos, a Unix socket
   at `~/.olm/run/bridge.sock` that the app listens on and the Lua side connects to, each message
   its length on a line and then the JSON, `docs/PROTOCOL-BRIDGE.md` revised to it.
3. What extensions are written in. JavaScriptCore with shims, as Tinycast runs Raycast's, needs no
   bundled runtime. Decided on 2026-11-20 with Milos, Swift at first, a program of its own run in a
   sandbox, other languages later on the same protocol, `docs/DESIGN-APP-PLUGINS.md`.
4. Whether leaders work in a password field, through a bundled virtual HID driver, or the tap
   backend is accepted with its blind spot. Decided before 5.4.
5. The calculator. A native engine with a rates source this project chooses, rather than bundling
   the GPL library behind `qalc`. Decided when convert moves in stage 4.
6. Whether Lua survives as an optional scripting runtime in an extension process once Hammerspoon
   is gone. Decided in stage 6.
7. The config's format and home once the app reads it, TOML in a folder of its own recommended,
   with the Lua side reading the same files until it goes. Decided at 8.1, with Milos, added on
   2026-11-28. Decided 2026-11-29 by Milos, TOML in a stated subset read by one reader on each side
   held to shared fixtures, in `~/.config/olm/` from a `dotfiles/olm` package kept a real directory,
   `docs/DESIGN-APP-CONFIG.md`.
