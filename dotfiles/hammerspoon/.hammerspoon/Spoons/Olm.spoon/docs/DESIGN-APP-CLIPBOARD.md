# Clipboard History in Olm.app, step 6.5

Clipboard History becomes a core plugin built into Olm.app. It ports `plugins/clipboard` the way
Workspaces was ported in 6.4, the monitor and the store moving together. Everything a person can
do today stays:

- every copy recorded, whether text, url, image or files;
- the list with its preview pane and the kind words `img`, `url`, `file` and `txt`;
- Paste, Copy, Append to Batch and Delete;
- the preview pane scrolling on d and u;
- the Manage History page with its rungs, its spans and its counts;
- Append Copy and Paste Next on Control and Option with C and V.

Nothing new is added on the way, so the flip changes nothing a person can see. Written 2026-12-04.
The Rejected section of `decisions/olm-clipboard-source-app.md` stands, so a row still shows the
app that was frontmost when the copy landed.

## The one rule that shapes everything: one capturer at a time

The clipboard differs from every tool ported so far: it records on its own, all day, into a
file. If both Hammerspoon and the app watched the pasteboard, each copy would land twice, and the
two writers would undo each other's writes. So exactly one side captures, and it is the side that
serves the clipboard, the same rule keep awake follows for its hold:

- **`clipboard` in `serves`** (in `migration.toml`, on a machine whose olmapp piece is on):
  - The app captures, owns the history file and runs the keys.
  - Hammerspoon's monitor and its Command and V watch are not started.
  - The app reads `serves` itself, as it does for keep awake and Workspaces, so it needs nothing
    from Hammerspoon to know this.
- **Anything else:** Hammerspoon captures exactly as today. Before the flip, the app watches in
  shadow only (6.5c) and writes nothing.
- **Hammerspoon alone, with no Olm.app:** works as before, since nothing on its side changes until
  `serves` names the clipboard.

## Where the history lives

The history stays in the same files, so the flip moves nothing and a flip back loses nothing:

- **The history:** `~/.olm/data/clipboard/history.json`, schema 2.
- **Images:** `img-<ts>-<n>.png` beside it.
- **Downscaled previews:** `prev-<ts>-<n>.png` beside it.
- **Row thumbnails:** `thumbs/thumb-<ts>-<n>.png`.
- **Frozen copies of files:** `files/<id>/<basename>`, and a copied file's preview `files/prev-<id>.png`.
- **Files staged for a paste into a folder:** `stage/`.

The app writes every field the Lua store writes and keeps any field it does not know:

- `kind`, `ts`, `title`, `preview`, `size`, `sourceApp`;
- for text, `text` and `chars`;
- for an image, `w`, `h`, `full`, `prev` and `thumb`;
- for files, `files` with each file's `path`, `size`, `isDir` and `stored`, the frozen copy's path, plus `prev` where one was drawn.

Two rules from the Lua store carry over:

- `_key` is recomputed on every read, so a key written by either side is never trusted.
- A file that will not parse is moved aside under a stamped name rather than written over, as
  Workspaces does.

Hammerspoon's store loads the file again when its modification time or size moves, as the
Workspaces store learned to. This matters for one case: after a flip back, Hammerspoon must not
write over what the app added. Because its monitor is off while the app serves, it has no other
reason to write.

## Settings

The numbers stay the Lua defaults: 1000 entries, files frozen up to 10 MB, 2 GB of frozen bytes,
a 64 px thumbnail, a 500 px preview, a 0.5 s poll, the newline separator, a 10 s idle reset for
the paste walk, a 0.25 s drain, and the three concealed types. None is in `~/.config/olm` today,
so the app reads none and the folder watcher is still not needed.

`[clipboard.data.shortcut]` in `plugins.toml` is the generic provider that hands Hyper and X to an
outside manager. No provider chain is wired in the composition root, so the key always opens
Olm's own list. The app carries only that list. The provider files stay in the Lua plugin.

## What moves, piece by piece

| Lua | Olm.app | How |
|---|---|---|
| `manager/readers.lua` | `Readers.swift` | `NSPasteboard` directly. File over image over url over text, the Universal Clipboard spool rule, a bare http(s) url promoted from text |
| `manager/monitor.lua` | `Monitor.swift` | `changeCount` every 0.5 s on a timer; concealed types skipped before any read; the frontmost app's bundle id stamped. The Command and V watch becomes a listen-only `CGEventTap` |
| `manager/store.lua`, `retention.lua` | `Store.swift` | Same order, dedupe, count and bytes policies, and the same `removeWhere` |
| `manager/media.lua`, `preview.lua` | `Media.swift` | ImageIO for thumbnails, raster previews and an icns, Core Graphics for a pdf's first page, and AVFoundation for a video frame and its length, so the app needs neither ffmpeg, ffprobe nor sips. Frozen versus linked, the byte budget and the file badges stay as they are |
| `manager/prune.lua` | `Model.swift` | Pure, held to fixtures |
| `manager/ui.lua` rows, `pane.lua` | `Clipboard.swift`, `Pane.swift` | Rows from the model; the preview pane drawn with the file search pane's parts |
| `manager/session.lua` | `Session.swift` | Append Copy and Paste Next, with their four endings |
| `lib/paste.lua` | `OlmCore/Paste.swift` | Shared, since emoji (6.6) and text case (6.9) need the same insertion |
| `finder-target.lua` | in `Paste.swift` | Finder's insertion location asked through `NSAppleScript` off the main thread, only on a file paste while Finder is in front |

### The insertion engine

The insertion engine in the app is `lib/paste.lua`'s measured behaviour, not a new design. The
AGENTS.md Paste section is its spec:

- **Text** goes straight into the focused field through `AXSelectedText`. Where the field refuses,
  it falls back to a real paste.
- **A real paste** writes the pasteboard and posts Command and V to the frontmost app's pid, never
  to the system. It waits `pasteDelay` before the stroke, and `copyDelay` before a Command and C
  that reads a selection.
- **Restoring the clipboard:** one snapshot per burst, put back once the burst has been quiet for
  `sequenceDrainDelay`. Before restoring, `pasteboardStillOurs` checks the count and then the
  content signature.
- **The self-capture guard:** the change count is accounted for at write, and recent content
  signatures are kept for apps that write the pasteboard again with the same content. The monitor
  asks both before it records anything.

## The pure half, held on both sides

Following 6.4a, everything that decides an answer from plain values moves into
`plugins/clipboard/model.lua`. The manager calls into it; behaviour stays the same:

- the kind prefix grammar and what is searched (`parseQuery`, `searchText`, `namesOf`);
- a row's title, subtitle and bonus, its icon name, the `queued` keycap and the batch badge;
- `oneLine`, `relTime` with the moment it next changes, `textEntry` and the url promotion;
- the dedupe key;
- the store's changes as functions over a list: add with dedupe, move to front, replace text,
  remove where, and the count policy;
- the prune grammar (`parse`, `label`), its rows, what each row would take, and the message
  afterwards;
- colour literal parsing (hex, rgb, hsl) and its representations;
- the preview pane's facts line and the file badge rule;
- the append separator rule and the paste walk's step order.

`test/clipboard-record.lua` records `test/fixtures/clipboard/model.json` from the model, with a
fixed clock. The dry gate replays it against the Lua, and `olm-fixtures` holds
`app/Plugins/Clipboard/Model.swift` to the same file. Pasteboard reads, media, the insertion and
the keys are the shadow's and the trial's to prove.

## The shadow

Capture runs all day, and a reader that differs is otherwise found only weeks later in a row that
looks wrong. So, before the flip, the app's monitor runs beside Hammerspoon's and writes nothing.
For each copy it logs the kind, title, size, key and source it would have stored, one line in
`~/.olm/log/shadow-clipboard.jsonl`. A check compares those lines with what Hammerspoon's store
gained, matched by key, or by time and size for an image. A day of ordinary copying with no
difference is the gate for the flip, as 6.2's shadow was.

## The flip and the way back

`clipboard` joins `serves` and the app's `natives`. The open key, the launcher row, Append Copy,
Paste Next and Manage History then run in the app, and the app claims Control and Option with C
and V through `AppKeyDefaults`. Hammerspoon's monitor stops. Taking `clipboard` out of `serves` is
the way back: Hammerspoon's monitor starts on the next reload and reads the same file.

## Build order

1. **6.5a, the pure model.** `model.lua` taken out of the manager, the recorder, the fixtures and
   `CBModel` in Swift held to them. Nothing a person sees changes.
   **As built, 2026-12-04.** `plugins/clipboard/model.lua` holds the labels, the entries the
   readers make, the dedupe key, every change the store makes to its list, the kind words, the
   rows, the file badge, Manage History's grammar, rows, pane and message, the colour literals
   and the facts line. `util.lua`, `readers.lua`, `store.lua`, `prune.lua`, `ui.lua`, `pane.lua`
   and `media.lua` call into it, and the 2190 unit assertions pass unchanged.
   `test/clipboard-record.lua` records 220 cases with the clock fixed and a date written as @
   and its seconds. `CBEntry` in `app/Plugins/Clipboard/Model.swift` keeps every field it does
   not know, ready for 6.5b. Two answers changed, both for the better: a title cut at its byte
   limit no longer splits a character, and a colour's numbers are read by one written rule, so
   a percentage that is no number is refused rather than raising.
2. **6.5b, the store and the media in Swift.** The history file read and written compatibly,
   thumbnails and previews native. Held by `olm-fixtures` over a scratch folder, which includes a
   round trip of a copy of the real file that changes nothing in it.
   **As built, 2026-12-04.** `CBStore` in `Store.swift` reads the file fresh for every change and
   writes it whole and atomically, sorted and pretty printed, an add following the Lua order:
   a duplicate moves at no copy cost, a new entry has its media stored outside the read and write,
   then the count and the frozen bytes are trimmed. `CBMedia` in `Media.swift` names every file as
   the Lua layer does, draws a pdf's first page with Core Graphics rather than Quick Look, boxes a
   video's frame to the edge where ffmpeg capped its width, and never deletes a path outside the
   store. The Lua store now reads the file again when its modification time, size or inode moved,
   and moves a bad file, or one of another schema, aside rather than starting empty and writing
   over it, `test/cases/clipboard-store.lua`. Staging a file for a paste into a folder is 6.5d's,
   with the paste. JSONL and SQLite were considered and turned down, `decisions/olm-standalone.md`.
3. **6.5c, the monitor and the readers, in shadow.** The app's monitor logging what it would
   store, and the comparison. Runs a day on the side, never waited on.
   **As built, 2026-12-04.** `CBReaders` in `Readers.swift` reads a pasteboard handed to it with the
   calls `hs.pasteboard` makes, `readObjects(forClasses:)` and `canReadObject(forClasses:)`, so the
   shadow compares readers and not two ways of reading, and refuses a concealed, transient or
   generated copy before reading anything. A Finder reference url takes the path at the same place
   in `NSFilenamesPboardType`, with Foundation's `filePathURL` only where that list has none. An
   image's PNG bytes are read only when asked, and the shadow does not ask. `CBMonitor` in
   `Monitor.swift` polls the change count every 0.5 s on the main run loop and stamps the app in
   front, with an `ignore` hook for the insertion engine's own writes, which 6.5d fills. `CBShadow`
   in `Shadow.swift` matches each copy against Hammerspoon's history 3 s later, and again at 10 s
   when nothing matched, read through `CBStore.peek`, which parses and never writes, drops or moves
   the file. It compares the kind, title, preview, image size, character count and, for text and a
   url, the byte size, and logs one line per copy, `same`, `differs` with each field's two values,
   `stale` for an entry with that key not refreshed by the copy, which is what Hammerspoon's own
   paste and clipboard restore look like until the app shares its paste guards in 6.5d, `missing`,
   `skipped` or `nothing`. The key is logged as a 16 hex character hash, so the log holds no more
   of a copy than the history's own title. The app starts it at launch while `clipboard` is not in
   `serves`. `olm-fixtures` reads a named pasteboard of its own, never the general one.
4. **6.5d, the list, the preview pane and the insertion engine.** Opened by `olm://clipboard`
   alone, against the real file, read-only until the flip except for Delete and Manage History,
   which Hammerspoon's store picks up through its reload on change.
   **As built, 2026-12-04.** `Clipboard` in `app/Plugins/Clipboard/Clipboard.swift` is the list,
   registered under `olm://clipboard` only, its rows, words and facts all `CBModel`'s, the history
   read again only when the file's time, size or inode moved. Return pastes the row, or the batch
   in its order, each entry floated to the top, Copy writes it, Append to Batch marks a row with
   its place, Delete takes the row or the batch, and Manage History is `ClipboardPrune`, a list
   pushed over the history, so Backspace, its placeholder and its keys are the stage's push and
   pop rather than a mode inside one list, and Return there deletes the slice, stays, and says
   what went on Hammerspoon's toast. The pane is a new shape of `OlmKit.Preview`, `Sheet`, the app's
   icon and name with the facts flush right over text, paths, notes, pictures or a colour's swatch,
   laid out by `PanePainter` with the kit's roles, pane.lua's compose. `OlmCore/Paste.swift` is the
   insertion engine's paste half, `Paster`, a write, `pasteDelay`, Command and V posted to the pid in
   front, `settleDelay`, and a batch's text runs joined by newlines, carried by two new effects,
   `paste` and `copy`, applied after the hide. Every write is marked
   `org.nspasteboard.AutoGeneratedType`, which Hammerspoon's monitor already skips, so a paste from
   the app is never recorded again under a frozen file's stored path. `CBPasting` in `Pasting.swift`
   pastes a file under the name it was copied with, staged under `stage/` where the name changes,
   Finder's numbering where Finder's insertion location already holds it, asked through `osascript`,
   which raises macOS's Automation prompt for Olm and Finder once. The restore, the direct insertion
   and the selection read wait for 6.5e, their only callers.
5. **6.5e, Append Copy and Paste Next** in the app, behind the same `olm://` door.
   **As built, 2026-12-04.** `CBSession` in `app/Plugins/Clipboard/Session.swift` is
   `session.lua`, reached by `olm://clipboard?do=appendCopy` and `?do=pasteNext` until the flip, the
   keys staying Hammerspoon's. It holds the policy and no pasteboard, the engine handed in through
   `CBInserting`, which `Paster` answers, so the fixtures drive it over a fake. `Paster` gained what
   the two stand on, a snapshot and a marked restore guarded as `pasteboardStillOurs` guards it, a
   paste that restores once quiet and calls back at its settle, `insertText` and `readSelection`
   through the focused element's `AXSelectedText`, and `copySelection`, a Command and C whose copy
   is put back. A walk ends on the app in front changing and ten idle seconds, read at the press, a
   genuine copy, told by the app's monitor, and a plain Command and V, told by the app's key tap
   with the engine's own pastes ignored. The list's row of the growing entry says its pieces. One
   gap until 6.5f: the Command and C fallback is the one write the app cannot mark, so while
   Hammerspoon captures, its poll landing in the few milliseconds before the restore records the
   selection. It is met only where the focused element does not answer `AXSelectedText`.
6. **6.5f, the flip.** `serves`, the keys, Hammerspoon's monitor stopping, Milos's trial, the plan
   and the decision logs.
   **As built, 2026-12-04.** `clipboard` joined `serves` and the app's `natives`, so the open key,
   the launcher row and the hosted list open the app's list. Two things were built otherwise than
   written above, both for the rule that neither Olm starts the other and Hammerspoon alone works as
   before. Hammerspoon's monitor is started as always and stands aside, counting each change and
   reading none, only while `host/bridge`'s `servesNow` says the app serves the clipboard and runs,
   handed to the plugin as the root word `appServes`, so quitting the app hands capture back with
   the next copy and nothing is reloaded. And the keys stay bound by Hammerspoon, the way a served
   open key is: Append Copy, Paste Next and Manage History say `inApp` on their descriptors, a new
   field, and the root swaps their run for `servesAction`, which sends `olm://clipboard?do=<action>`
   to the running app and runs the Lua action while it is not, the key and the launcher row alike.
   `AppKeyDefaults` holds only leader keys with no modifiers of their own, so claiming Control and
   Option there would have needed a new kind of default for two keys the bridge already carries.
   The app captures through `CBSession.captured`, `CBStore.add` with the image, ignoring the engine's
   selection read, its own writes being marked. `do=manageHistory` opens the list with its Manage
   History level pushed, `Stage.open(push:)`. The shadow's one real difference, a Universal Clipboard
   copy recorded by the app as a file in the spool the app may open and Hammerspoon may not, is
   settled by both readers treating the spool as unreadable, so both store such a copy as its image.
   The gap 6.5e left, Hammerspoon recording the Command and C fallback's copy, closes with the flip,
   since Hammerspoon reads no change while the app serves.
