# Screen Capture in Olm.app

Step 7.11 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/capture`, four actions on a key each
and no list, ported as actions the app runs, the way the clipboard's Append Copy and Paste Next were.
It keeps no state and runs no watch, so the pure half, the app's side and the flip are one step, as
Dock's were.

## What the Lua does, and what the app keeps

- Four actions, each a launcher row and a key: OCR, Screenshot, Screenshot to Clipboard and Record
  Screen, on Hyper and 2 to 5 as `defaults.bindings` suggests.
- Each key runs only once its leader is released, `afterRelease`, so a keystroke posted for the
  native shortcuts is not swallowed by the held leader and an overlay hears Escape.
- A chain of three backends tried in the order `settings.toml`'s `capture.providers` names, the
  shipped order macshot, native, macocr when it names none it knows. A name nothing answers to is
  said and skipped.
- For an action, the first backend that supports it and is usable now runs it. Usability is read on
  every press, never cached.
- **macshot** supports the two screenshots and the recording, by its `macshot://` URLs, `capture`,
  `quick-capture` and `record`, sent through `/usr/bin/open -g` so macshot is not brought forward.
  It stands aside when it is not installed, when its scheme has no handler or another app's, or when
  it is not running, each with its own reason.
- **native** supports the same three by posting the macOS shortcuts, Command Shift 4, Command Control
  Shift 4 and Command Shift 5. Always usable, so it is the tail of the chain.
- **macocr** supports OCR alone, by running the `ocr` tool with no arguments, which lets a person drag
  a region and copies the text. It stands aside when the tool is not installed.
- A backend's reason is logged when it changes, and once more when it comes back. Nothing handling
  an action is logged too.

Nothing is dropped. One thing changes in the app, OCR is done by Olm.app itself, below.

## How the app runs each

The four descriptors say `inApp`, so while the app serves `capture` and runs, their keys and launcher
rows send `olm://capture?do=<action>` through `host/bridge`'s `servesAction`, after the release wait
Hammerspoon still keeps, and while it does not, the Lua chain runs them as before.

`app/Plugins/Capture/System.swift`, behind `CPSystem`:
- **Installed and running:** `NSWorkspace`'s application for macshot's bundle id, and the running
  applications with it.
- **The scheme's handler:** `NSWorkspace.urlForApplication(toOpen:)` over a `macshot://` URL, its
  bundle's id, Launch Services' registration as `hs.urlevent.getDefaultHandler` reads it.
- **Sending a URL:** `/usr/bin/open -g` with the URL as its argument, never a shell.
- **The shortcuts:** key down and up posted through Core Graphics to the system, with their flags,
  as `hs.eventtap.keyStroke` posts them. Olm.app already holds Accessibility for its paste.
- **OCR, the app's own:** macOS's area selection, `/usr/sbin/screencapture -i -x` into a temporary
  image, read by Vision's `VNRecognizeTextRequest` and the lines put on the clipboard. So the app
  needs no `ocr` tool and its macocr backend is always usable. It needs Screen Recording for
  Olm.app, read with `CGPreflightScreenCaptureAccess` before each run, and when it is missing macOS
  is asked, which lists Olm in System Settings, and the person is told where to turn it on.

Every outcome is said on Olm's message toast through the bridge's `notify`: the text copied and how
many lines, no text found, an area Vision could not read, Screen Recording missing, and nothing able
to run an action. A cancelled selection says nothing. Each chain line is also kept in
`~/.olm/log/capture.log`.

Rejected:
- **`screencapture -i` in place of the shortcuts.** It writes where it is told rather than where the
  person set screenshots to go, and it has no recording toolbar, so the native backend would differ.
- **`NSWorkspace.open` for macshot's URLs.** It brings macshot forward, which is what `open -g` avoids,
  the reason the Lua took `open`.

## The pure half

`plugins/capture/model.lua`, called by the engine and the providers: the chain from the person's
names, which backend supports an action, macshot's URL and its reason for standing aside, the native
chord, and which backend a press picks. Recorded by `test/capture-record.lua` into
`test/fixtures/capture/model.json`, replayed by the dry gate and passed by
`app/Plugins/Capture/Model.swift` under `olm-fixtures`.

## As built

**2026-12-07, 7.11 in one go.** The model and its 69 cases, the chain in the app with its run checks
in `olm-fixtures`' `runCaptureRun`, and `capture` in `migration.toml`'s `serves`.

**2026-12-07, OCR made the app's own.** In Milos's first trial Hyper and 2 asked for Screen
Recording, since the `ocr` tool reads the screen and macOS asks the app that started it, and after
the grant and a second Allow it still did nothing, with no word anywhere, its output thrown away.
Milos asked that OCR work wherever the plugin is installed, with nothing else to install. The app
now selects, reads and copies itself, and says every outcome.

Every step of the app's OCR writes a line to `~/.olm/log/capture.log`: the selection started, no area chosen, no text found, the lines copied. The last picture read is kept as `~/.olm/log/capture-last.png`, replacing the one before, so a run that found nothing can be looked at. `olm://capture?do=check` reads the whole screen the same way with nothing on screen and only logs whether Olm may read the screen and how many lines Vision found. A screen that macOS hands over as wallpaper alone reads none, and macOS does that when the grant is not in force.
