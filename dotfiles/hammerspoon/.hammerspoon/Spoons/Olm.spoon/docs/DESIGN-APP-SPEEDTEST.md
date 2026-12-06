# Speed Test in Olm.app

Step 7.7 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/speedtest` ported as a core list. It
runs a tool for ten seconds or more, keeps a history file, and draws graphs in its preview pane while a
run is on. So it is three steps, as Wi-Fi was: the pure half, the list in the app, and the flip.

## What the Lua does, and what the app keeps

Everything below is kept. Nothing is dropped.
- **Opening:** a launcher row, Speed Test, and the aliases `st` and `speed`, which hand the typed word
  over to the list.
- **The top level:**
  - Run test, or Stop while a run is on. Its subtitle counts the seconds and shows the live figures.
  - A row saying why the last run did not finish, when one did not.
  - This network's runs, newest first.
  - Other networks, when more than one network has runs.
- **Return:**
  - On Run test, starts a run, and the list stays up.
  - On Stop, ends the run.
  - On a run, copies its one-line summary.
  - On Other networks, opens that level. Each network there opens its own runs.
- **The run outlives the list.** Closing the list leaves it running, and the result lands in the
  history either way. There is no announcement when it lands, as before.
- **The actions pane:**
  - Under Run: Direction, Measurement, Maximum Runtime, Protocol and iCloud Private Relay, each a
    pick of a few values with the one in force marked.
  - Under History: Keep per Network, Name This Network, Clear This Network and Clear Every Network.
    The two clears ask first, and each shows only when there is something to clear.
- **The preview pane follows the highlight**, in one of four views:
  - the run being taken, redrawn as figures arrive;
  - a finished run in full;
  - the network's trend, bars across its runs;
  - a block of explanation.
  It scrolls when it holds more than fits.
- **The history file is shared.** It is `~/.olm/data/speedtest/history.json`, the same shape, read
  and written by both sides, as Workspaces and Emoji share theirs. Whichever side `serves` names
  is the only writer. The app reads it again on each open, since the Lua's copy may have changed it.

Two changes, both in the shared model:
- **The tool's counted facts:** the protocol, the L4S state and the proxy state are each the value
  seen most often. A tie is now settled by name, where it was settled by Lua's table order, so both
  sides agree.
- **The note about a made-up network name** names the app that lacks Location Services, Hammerspoon
  or Olm, rather than always Hammerspoon. Olm.app has the grant since Wi-Fi, so it will rarely show.

## How the app runs a measurement

`app/Plugins/SpeedTest/System.swift`, behind `STTool`.
- `/usr/bin/script -q /dev/null /usr/bin/networkQuality -c<file> -M <seconds> ...`, run as a child
  `Process` with arguments. `script` gives the tool a terminal, which is the only way it reports
  progress while it runs. The final figures come from the JSON it writes to the file, as in the Lua.
- The progress lines are read from the pipe as they arrive and parsed by the model.
- A run that has not answered after its maximum plus 25 seconds is ended, as in the Lua.
- One run at a time, held by the list's actor, so it outlives the list.
- The tool's input is a pipe held open, as `hs.task` gives it, rather than the app's own. Checked on
  2026-12-06: under `script` with a piped input the tool printed 19 readings in a five second run and
  wrote its JSON.

## Which network this is

`app/Plugins/SpeedTest/System.swift`, behind `STNetworkReader`.
- **The primary interface:** `SCDynamicStore`'s `State:/Network/Global/IPv4`, as `hs.network` reads it.
- **Its identity:** the AirPort `ProfileID` under `State:/Network/Interface/<if>/AirPort`. It needs no
  permission. A wired link is `iface:<name>`, as in the Lua.
- **Its name:** CoreWLAN's SSID, which Olm.app may read since it holds Location Services. A name the
  person gave wins, as in the Lua.

## Live updates

- **Rows:** while a run is on, the rows answer pending. The stage then asks `rowsLanded`, which waits
  for the next second or the run's end, so the Stop row counts up and a finished run takes its place.
  This is the Lua's one-second ticker.
- **The pane:** while the Stop row is highlighted, its preview answers pending, with how far the run
  has come as its progress, so no spinner shows. `previewLanded` waits for the next figures, as the Lua
  repaints on each one. The scroll is kept.

## The pane's page

The app's pane has no graphs. So the model describes each view as a **page**, plain data, and both
sides draw it:
- The Lua's `pane-nodes.lua` turns a page into kit nodes.
- The app's `PanePainter` draws it through a new `Preview.Page` layout in OlmKit.

A page is a list of sections, set the gap `m` apart. A section's items are set the gap `xs` apart.
The items:
- `heading`: a label, with its facts flush right.
- `figures`: the download and the upload, each an arrow, the number in a fixed-width slot, and Mbps.
- `title`: words in the title role, optionally in subtext.
- `body`: a line in the body role.
- `meta`: a caption line, cut at the width.
- `paragraph`: a caption, wrapped.
- `curve`: values joined as a line, with a colour rank and a height.
- `bars`: values as bars, with a colour rank, a height, and whether the newest is marked.
- `spacer`.

For the app this adds two things:
- a stroked line among the pane's drawn items, for the curves and the baselines;
- a symbol among the pane's nodes, for the arrows, drawn as a glyph of the text beside it, as every
  symbol beside text is.

The pane is handed `stroke.border` and `stroke.graph` from the kit, beside the meter, so a graph the app
draws is as heavy as the Lua's.

Because the page is generic, a later port with graphs can draw through it too.

## The pure half

`plugins/speedtest/model.lua`, called by `chooser.lua`, `runner.lua`, `store.lua` and `pane-nodes.lua`:
- The settings, their defaults, and each setting's words and choices.
- What a run will do, a run's row title, its subtitle and its summary line.
- Every row of every level, and what choosing one does.
- The progress lines and a finished run's record, from the tool's decoded JSON.
- The history: adding with the cap, one network's runs, the networks, clearing.
- Every view of the pane, as a page.
- The relative time. The date-and-time stamp is formatted by each side and handed in.

Recorded by `test/speedtest-record.lua` into `test/fixtures/speedtest/model.json`, replayed by the dry
gate and passed by `app/Plugins/SpeedTest/Model.swift` under `olm-fixtures`.

## Steps

- **7.7a:** the model, the Lua moved onto it, the fixture, and the Swift port of the model.
- **7.7b:** the list in the app, under `olm://speedtest`: the runner, the network, the history file,
  the actions pane, Name This Network, and the page in the pane. Checks over a stand-in runner.
- **7.7c:** `speedtest` in `migration.toml`'s `serves` and the app's natives.
