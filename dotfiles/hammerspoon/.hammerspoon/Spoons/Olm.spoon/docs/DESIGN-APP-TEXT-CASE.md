# Text Case in Olm.app

Step 6.9 of `docs/PLAN-STANDALONE.md`, the port of `plugins/textcase` into Olm.app as a core plugin.
Taken up by Claude on 2026-12-04 after 6.8, on Milos's word to go ahead with 6.9. Today the app's
launcher shows its row from the catalog Hammerspoon shares, with the subtitle Hammerspoon worked out
when it last wrote the share, and `tc ` and `case ` open the Lua scope through the bridge. After the
flip the list, its scope and its row's subtitle are the app's own, and Hammerspoon's list stays as it
is for a machine without Olm.app.

## What it keeps from the Lua plugin

Nothing is dropped, the plan's rule that no flip loses a feature.

- Twelve cases, in the catalog's order: UPPER, lower, Title, Sentence, Capitalize, tOGGLE, camel,
  Pascal, snake, CONSTANT, kebab and dot. Each row's title is written in its own case, its subtitle
  is the selection in that case, whitespace folded and cut to 80 bytes, and its icon is the case's
  own symbol. The cases applied before lead, most recent first.
- The transforms are ASCII, as Lua's patterns are: an accented letter separates words in the
  reshaping cases and is left alone by upper and lower. The port keeps that, byte for byte, rather
  than quietly recasing more than Hammerspoon does.
- Return pastes the chosen case over the selection, the clipboard put back, and remembers it.
  Command and Return copies it instead, a copy the history records, and remembers it too.
- With nothing selected, one inert row says so. Where the app in front cannot report its selection
  through accessibility, the rows preview a sample phrase and the selection is read by a Command C
  put back once the list has gone, then recased and pasted.
- The launcher row's subtitle says whether there is a selection to recase in the app the launcher
  opened over, read at the open, and `tc ` and `case ` hand the launcher over to the list.

## Reading the selection

The app reads the selection of the app in front, the one Olm's panel sits over, through that app's
own accessibility element, `lib/paste.lua`'s `selectedTextOf`, so the read works while the panel
holds the keyboard. Asking the system wide focused element would ask the panel itself. An empty
answer is no selection, no answer is unknown. When unknown and the list is opened by its own URL,
the panel not yet up, the selection is read by `Paster.copySelection` before the list shows, the Lua
`enter`. From the launcher, where the panel is up and a Command C would reach it, the rows preview the
sample and the read waits for the choice, the Lua scope.

## The order

The same file store as input sources, `needs.lib.recency.file = true`, so the order moves into
`~/.olm/data/textCase/recency.json` and both sides share it. `ISRecency` and `ISOrderFile` move into
OlmKit as the app's one twin of `lib/recency`, rather than a second copy.

## Build order

1. **6.9a, the pure half.** The preview and the row building move into `plugins/textcase/model.lua`,
   beside `transforms.lua`. `test/textcase-record.lua` records every transform over a spread of
   texts, ASCII, identifiers, prose, whitespace and non ASCII, the preview's folding and cut, and the
   rows with and without a selection, into `test/fixtures/textcase/model.json`, replayed by the dry
   gate and passed by `app/Plugins/TextCase/Model.swift` under `olm-fixtures`.
   **As built, 2026-12-04.** `plugins/textcase/model.lua` holds `preview`, `rows`, `sampleRows`, the
   sample phrase and the two launcher subtitles, and `init.lua` keeps the reads, the recency order and
   the paste. One change to the Lua: the preview's cut moves back to the start of a character, so a
   long non ASCII selection no longer ends in half of one. 93 cases, all twelve transforms over 41
   texts, the preview over the same texts, six row sets, the reordered catalog and the sample rows.
   `TCModel` works on bytes with the character classes Lua's patterns use in the C locale, and the
   runner compares answers by their JSON bytes, since Swift's string equality is canonical
   equivalence.
2. **6.9b, the order in a file.** The manifest opts in, and the recency twin moves into OlmKit.
   **As built, 2026-12-05.** `needs.lib.recency.file = true` in the manifest, so `lib/services.lua`
   hands the plugin `~/.olm/data/textCase/recency.json`. The setting `olm.recency.textCase` held no
   case on this machine, so there was nothing to carry and the file is written on the first Apply or
   Copy. Tried live through the plugin's own store: two touches wrote the file and led the rows, a
   write standing in for the app's led them in its order on the next read, the setting stayed as it
   was, and the trial file was removed. On the app's side `ISRecency` and `ISOrderFile` became
   `Recency` and `RecencyFile` in `app/Sources/OlmKit/Recency.swift`, a file given its list's name for
   its log lines and its path by `RecencyFile.url(plugin:)`, the path lib/services.lua uses, and
   Input Sources moved onto them unchanged. Three checks join `olm-fixtures`: the path, a file in the
   shape the Lua writes read as it is, and a touch keeping the limit.
3. **6.9c, the list in the app.** `TextCase.swift` under `olm://textCase`, its reads, its paste and
   its copy, and a live subtitle for its launcher row.
   **As built, 2026-12-05.** `app/Plugins/TextCase/TextCase.swift` reads through `TCSystem`, the app
   in front's own accessibility element, with Olm.app itself in front answering unknown, and
   `Paster`'s Command C and paste handed in by the app. `olm://textCase` runs `enter()` before the
   stage opens the list, reading through accessibility and by Command C where the app cannot say, so
   the open shows rows that mean something. Any other open, a hand over from the launcher, reads
   through accessibility alone and lists the sample where the app cannot say. A row built from the
   selection pastes with `.pasteText` and copies with `.copyText`, and a sample row hides the list,
   reads by Command C, recases and pastes or copies, each touching the order. No placeholder, as the
   Lua presentation declares none. The launcher row: the catalog share now carries `live` beside a
   row whose detail a closure answers, the words before and after the detail, and the app's
   `NativeLauncher` takes `details`, a reader per tool asked once an open, so `Catalog.build` puts
   Text Case's `launcherDetail()` between them, the ordinary words unless the app in front
   affirmatively has no selection. Until then the app showed the words Hammerspoon read when it last
   wrote the share. 29 checks join `olm-fixtures`' `runTextCaseList` over a stand-in system, among
   them the sample read at the choice, `enter` preferring accessibility, a read that copies nothing
   pasting nothing, and the live subtitle with and without a reading. The route matches the URL's
   host in any case, since host/bridge names a tool's URL by its identity lowercased,
   `olm://textcase`. Tried by Claude the same day: `open -g olm://textcase` over "hello world"
   selected in TextEdit listed the twelve cases of it, ⌘9 pasted "hello_world" with the clipboard
   and its history as they were, and the launcher row read the ordinary words over a selection and
   "no text selected" over none, the order file and the scratch window removed after.
4. **6.9d, the flip.** `textCase` joins `serves` and the app's natives. Taking it out of `serves` is
   the way back.
   **As built, 2026-12-05.** `textCase` joined `serves` in `migration.toml` and the list joined the
   app's natives, so its launcher row and `tc ` and `case ` hand over to the app's list, the hand
   overs in the catalog share reading `textcase`. The app names the list `textcase`, lowercased as
   every list of its own is, since host/bridge's native push lowercases the identity, and its order
   file keeps the folder Hammerspoon names, `textCase`. Text Case has no key and no action of its
   own, so nothing is marked `inApp`. `config.golden` gained the one `serves` entry. Tried by
   Claude the same day over "hello world" selected in TextEdit: `tc ` in the app's launcher became
   the app's list with the twelve cases of it, Return pasted "HELLO WORLD" with the clipboard and its
   history as they were, and the launcher row handed over to the same list with UPPER CASE leading,
   the order file and the scratch window removed after.
