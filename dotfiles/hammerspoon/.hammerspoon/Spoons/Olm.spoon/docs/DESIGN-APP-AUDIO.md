# Audio Devices and Volume in Olm.app

Step 7.5 of `docs/PLAN-STANDALONE.md`. Two Lua plugins, `plugins/audio` and `plugins/volume`, ported
as two core lists that share one CoreAudio layer. Both are small, keep no state and run no watch, so
the port follows VPN's and Wi-Fi's order with nothing in between: the pure half, the list in the app,
then the flip.

## What the Lua does, and what the app keeps

**Audio Devices.**
- Every output, then every input, from `hs.audiodevice`. On each side the device in use is first,
  then the rest by name, case aside.
- A row's title is the device's name. Its subtitle is Output or Input, with ", in use" on the one
  in force, and that word is searched, so typing input narrows to inputs.
- The device in use wears Olm's filled ring, `chosen`. The others keep the picture of their side,
  `speaker.wave.3` or `mic`.
- Choosing a row makes it the default for its side and the list stays up with the ring moved, so an
  output and an input can be set in one visit.
- With no device at all, one inert pinned row, No audio devices.
- Opened from the launcher row and from `au` or `audio` and a space.

**Volume.**
- One row that follows the field, `fit`, ranked by nothing since the field is a value.
- An empty field says the level, with ", muted" when muted, and inert.
- A whole number from 0 to 100 sets the level. One above 0 also unmutes, since a person asking for
  a level wants to hear it. 0 keeps the mute as it was.
- The start of mute or unmute, case aside, a prefix and never a fuzzy match.
- Anything else is an inert row saying what is wrong, above 100, below 0, not a whole number, or
  not a volume, with the level now leading the subtitle. Return never applies a bad value.
- A device with no volume control of its own, some displays and digital outputs, says so and
  points at Sound settings.
- Opened from the launcher row and from `vol` and a space.

Nothing is dropped. Two small changes, both in the shared model so both Olms take them:
- Two devices of one name sort by uid, where the Lua left them in whatever order `table.sort` gave.
- With no output device at all, the row reads No output device, where it read "No output device has
  no volume control".

## The pure half

`plugins/audio/model.lua` and `plugins/volume/model.lua`, called by each `init.lua`, so no rule is
written twice. The Lua plugins keep only `hs.audiodevice`.

Recorded by `test/audio-record.lua` and `test/volume-record.lua` into
`test/fixtures/audio/model.json` and `test/fixtures/volume/model.json`, through
`test/audio-calls.lua` and `test/volume-calls.lua`, replayed by the dry gate, and passed by
`app/Plugins/Audio/Model.swift` and `app/Plugins/Volume/Model.swift` under `olm-fixtures`. Device
names are invented. Text is compared as Lua compares it: ASCII lowering for the name sort and the
mute prefix, Lua's `%s` for trimming.

## CoreAudio

`app/Plugins/Audio/Devices.swift`, behind `AUSystem`, so `olm-fixtures` drives both lists over a
stand-in. Every call reads afresh, since headphones or a display can take over at any moment.
- A device is an output or an input when it has streams in that scope, as `hs.audiodevice` decides.
- The defaults are `kAudioHardwarePropertyDefaultOutputDevice` and `DefaultInputDevice`, set by
  the device looked up again by uid at the moment of the choice.
- The level is the virtual main volume where the device has one, as `hs.audiodevice` reads it, else
  the main element's scalar, else none. Mute is `kAudioDevicePropertyMute` in the output scope.

No grant is needed. Setting the default device and the volume are open to any app.

## Build order

1. **7.5a, the pure half.** Both models, their recorders and the replays.
2. **7.5b, the lists in the app.** `Audio.swift` and `Volume.swift` over `AUSystem`, opened by
   `olm://audio` and `olm://volume`.
3. **7.5c, the flip.** `audio` and `volume` in `migration.toml`'s `serves` and the app's natives.
   Then a trial.

## As built

**2026-12-06, 7.5a to 7.5c in one go, since neither list keeps state or a watch.**
- 10 audio cases and 41 volume cases recorded. `olm-fixtures` replays all 51 and drives each list
  over `FakeAudio`, 19 checks in `runAudioList` and `runVolumeList`.
- Volume acts only when the picked key still matches what the field means, so a pick that raced a
  keystroke does nothing.
- `audio` and `volume` joined `serves`, `config.golden` refreshed for the two lines.
- Tried by Claude on 2026-12-06 at Milos's word, every step of the trial good and read back through
  `hs.audiodevice`. There was one output on the Mac, so the switch was tried on the inputs.
