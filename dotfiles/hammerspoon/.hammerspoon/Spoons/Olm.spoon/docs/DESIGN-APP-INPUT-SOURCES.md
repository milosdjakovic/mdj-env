# Input sources in Olm.app

Step 6.8 of `docs/PLAN-STANDALONE.md`, the port of `plugins/inputsources` into Olm.app as a core
plugin. Taken up by Claude on 2026-12-04 after 6.6, on Milos's word to do what moves Olm.app toward
standing alone. Today the app's launcher shows the Lua list through the bridge, a hosted list, the
Globe key cycles it in the app through `olm://tool?name=inputsources&cycle=1`, and Previous Input
Source is a launcher row Hammerspoon runs. After the flip all three are the app's own, and
Hammerspoon's list stays as it is for a machine without Olm.app.

## What it keeps from the Lua plugin

Nothing is dropped, the plan's rule that no flip loses a feature.

- The list: every enabled keyboard layout, then every enabled input method, each named as System
  Settings names it, the one in use first and the rest by when each was last used, as Command and
  Tab orders apps. A row's subtitle is In use for the source in force, which wears the filled ring,
  `chosen`, and Keyboard layout or Input method for the rest, its icon the layout or method symbol.
  With none enabled a single inert row says so. The list fits its rows, `fit`.
- Return switches to the row's source, quietly, and remembers it.
- The Globe key cycles the list, shown bare with the next source highlighted, each further press
  stepping on, the source chosen when the key rests, the stage's cycle of step 3.9.
- The launcher row, its typed words `kb ` and `input `, its keywords, and Previous Input Source,
  which switches to the source used before this one and says its name on the toast.
- The placeholder, Search input sources.

## The order, one file both read

The order is `lib/recency` over an `hs.settings` key today, which only Hammerspoon can read, touched
with the source in use on every read and with the chosen one on every switch. It moves into
`~/.olm/data/inputsources/recency.json`, a list of source ids newest first, read and written by both
sides, the emoji memory's call, so the order follows a person across the flip and back. `lib/recency`
gains a file store beside its settings key, written once from the key the first time no file is
found, the key left in place, so any later plugin moving its order out of Hammerspoon takes the same
door. A file that will not read is moved aside, never written over.

Rejected: each side keeping its own order, which would make the Globe key step to a different source
on each side of the flip. Asking macOS for the order, which keeps none.

## Reading and switching on the app's side

The app asks Text Input Sources directly, `TISCreateInputSourceList` over the enabled, selectable
keyboard input sources, a layout being `kTISTypeKeyboardLayout` and a method
`kTISTypeKeyboardInputMode`, named by `kTISPropertyLocalizedName`, the same calls `hs.keycodes`
makes, and switches with `TISSelectInputSource`. Nothing runs a program, and nothing waits on
Hammerspoon.

## Build order

1. **6.8a, the pure half.** The rows and the recency order move into `plugins/inputsources/model.lua`,
   which the Lua plugin calls. `test/inputsources-record.lua` records cases into
   `test/fixtures/inputsources/model.json`, the rows of a spread of source lists with and without a
   current one and an empty one, and the order over a sequence of touches with a limit, replayed by
   the dry gate and passed by `app/Plugins/InputSources/Model.swift` under `olm-fixtures`.
   **As built, 2026-12-04.** `plugins/inputsources/model.lua` holds `sources`, `leadCurrent`, `rows`
   and the placeholder, and `init.lua` keeps the reading through `hs.keycodes`, the recency and the
   switch. The order stays `lib/recency.lua`'s, recorded straight from it over a stand-in for
   `hs.settings` rather than copied into the plugin, so the fixture holds the lib every plugin uses.
   Eleven cases, six source lists, an empty one and a nameless source among them, and five sequences
   of touches, a limit and a repeated stored key among them. `ISModel` and `ISRecency` pass all
   eleven, `ISRecency` comparing keys by their bytes as the emoji port learned to.
2. **6.8b, the order in a file.** `lib/recency` takes a file, the Lua plugin hands it one under the
   olm data root, filled once from its settings key.
   **As built, 2026-12-04.** `lib/recency.new` takes `opts.file`, a function answering the path,
   asked on first use, with `ensure` and `say`. With a file the order is read again whenever the
   file's time, size or inode moved, once per `order` call and once per memo of `rankOf`, so a
   keystroke costs one look rather than one per row, and every touch reads first, so the app's
   last switch is never written over. A missing file takes the setting's order when it holds a key
   and the setting stays, a file that will not read or is not a list of strings is moved aside.
   A plugin opts in from its manifest, `needs.lib.recency.file = true`, and `lib/services.lua`
   hands it `storage.dataDir(<plugin>)/recency.json`. Input Sources is the only one so far. On
   this machine the order moved into the file on the first reload, the same three layouts.
   Thirteen unit cases in `test/cases/recency.lua`.
3. **6.8c, the list in the app.** `InputSources.swift` under `olm://inputsources`, its rows from Text
   Input Sources, Return switching and touching the order, Previous Input Source under
   `olm://inputsources?do=previous`, and the generic `olm://<tool>` path taking `cycle=1`, so a list
   of the app's own cycles as a hosted one does.
   **As built, 2026-12-04.** `app/Plugins/InputSources/InputSources.swift` reads through `ISSystem`,
   `ISTextInput` on a live Mac, the enabled keyboard sources a person can select split by type as
   `hs.keycodes` splits them, and `Order.swift`'s `ISOrderFile` is the file store's twin, written
   atomically, a file that will not read moved aside, a missing one an empty order since only the
   Lua side seeds it. The sources are read on each open, the one in use touched first, as the Lua
   read does. The ring is the actions pane's `circle.inset.filled`, the other rows the manifest's
   `character.textbox` and `character.bubble`. Previous says the name through Hammerspoon's toast
   until stage 8, as clipboard does, and a toast that fails is logged rather than dropped.
   `Stage.cycling` answers whether a tool's cycle is up, so a further press steps it. Twenty
   checks in `olm-fixtures`' `runInputSourcesList` over a stand-in system, among them a switch the
   system refused not being remembered and the other side's file read again. In 6.9b `ISRecency` and
   `ISOrderFile` moved into OlmKit as `Recency` and `RecencyFile`, shared with Text Case,
   `docs/DESIGN-APP-TEXT-CASE.md`.
4. **6.8d, the flip.** `inputsources` joins `serves` and the app's natives, the app running its cycle
   key and Previous Input Source itself while it serves, as it runs a served tool's open key, and
   Hammerspoon's bridge sending both to the app while it runs. Taking it out of `serves` is the way
   back.
   **As built, 2026-12-04.** `inputsources` joined `serves` and the natives. Previous Input Source
   is marked `inApp`, so `servesAction` sends it to the app while it runs. The Globe key stays
   Hammerspoon's to hear: no key without a leader is run by the app yet, and the app binding it
   beside Hammerspoon would count each press twice. So the bridge's `cycleInApp` still posts
   `olm://tool?name=inputsources&cycle=1`, and the app's `tool` branch opens its own list for a tool
   `serves` names before asking the hosted way, a further press arriving as `cycleStep`. Handing
   plain keys to the app belongs to the keys work. `kb` and `input` joined the launcher's
   hand-overs by themselves. Tried by Claude the same day: one Globe press showed the app's list
   bare on Serbian (Latin) and chose it at rest, Previous from its launcher row switched back to
   ABC through the app with the toast, `kb ` handed the launcher over to the app's list, and the
   layout and the order file were put back.
