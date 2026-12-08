# Step 8.5, the look in the app

Step 8.5 of `docs/PLAN-STANDALONE.md`. Written on 2026-12-08.

## What it is today

Olm.app draws every list, pane, bar and sheet with one document, `~/.olm/run/chooser.json`, which
Hammerspoon writes on every load. The document comes from `look` in
`lib/chooser/providers/swift/init.lua`. That function builds a chooser engine over a view that only
records, and asks it to describe each half. The app reads the document in one place,
`Look.document()` in `app/Sources/OlmCore/Look.swift`, and nothing in the app writes a colour, a
font or a size of its own. That is rule 9 of the plan.

The document has five parts:

- **style**, each half: the eight colours as the swift view turns them into its fields (text,
  textDim, sub, subDim, highlight, number, background, caption, badge, keycap), the five fonts and
  their sizes, the key cap fonts, the row shortcut glyphs, the symbol weight, the surface radius and
  the highlighted row's radius.
- **layout**: the engine's layout, `geometry.DEFAULT_LAYOUT` with the inset, the inner padding, the
  row and field heights from the type roles' cap heights, the icon size, the shortcut column's width
  measured from the key caps, and the bar's height.
- **metrics**: what `place` sends besides the rectangles, the bar's paddings, gaps and key cap sizes.
- **motion**: the kit's motion tokens with `settings.toml`'s `motion` block laid over them.
- **pane**: each half's preview pane tokens, `SwiftPane.tokens`, with the interior's inset and radius.

The inputs are:

- `settings.toml`: `surface` (cornerRadius, borderWidth), `spacing` (outer, inner, bar) and `motion`.
- `typography.toml`, with the fonts and sizes saved in Olm Settings laid over it.
- The colours. When the glass serves, these are the swift provider's palette,
  `lib/chooser/providers/swift/palette/glass.toml`, with the saved highlight choice over it. That
  choice is the palette's own wash or the macOS accent, which is read live. When the canvas serves,
  the colours are the canvas theme saved in `~/.config/olm/themes`.
- Two measurements, which only a font answers: each type role's cap height, and the width of the
  widest row shortcut drawn as bare key caps.

## Parity, what must not be lost

1. Every value of the five parts, for both halves, equal to what Hammerspoon writes today.
2. A change in `settings.toml`, `typography.toml` or the palette reaches the app on its next read,
   as a Hammerspoon reload does today.
3. A font, a size or the highlight changed in Olm Settings reaches the app at once, as it does now.
   Today that happens through Hammerspoon's reload and rewrite.
4. The macOS accent changed in System Settings reaches a look that follows it at once. Hammerspoon
   watches `AppleColorPreferencesChangedNotification` for this today.
5. The light and dark halves both stay in the document, so the app follows the system by itself.
6. Hammerspoon's own choosers, the canvas and the swift one, keep their look as they are. Only the
   app stops reading Hammerspoon's file.

## The pieces

- **8.5a, the pure look in Swift.** Ported into a new target, `OlmLookModel`:
  - the kit's token builder, `lib/ui/style.lua`'s `_build`, with its shipped colours, typography,
    space, radius, stroke, alpha, icon sizes, motion and badge rules;
  - `loadTypography`'s checks;
  - `root/uispec.lua`'s spec;
  - the glass appearance, the palette with a highlight choice over it and the accent;
  - the engine's derived layout, `rowHeight.heights` and the shortcut column;
  - the swift view's `restyle` and `place` fields;
  - `SwiftPane.tokens`;
  - the bar's height and padding.

  It answers the whole document from the inputs, with the two measurements handed in. A recorder,
  `test/look-record.lua`, writes `test/fixtures/look/look.json`. It runs read-only inside the running
  Hammerspoon, as the pane recorder does, since only there do the fonts measure as they draw. For
  each case it records the inputs, every measurement asked for and the document `look` answers. The
  cases are the shipped values, this machine's files, each spacing and surface value moved, fonts
  and sizes moved, both highlight choices with an accent, and a motion block with `show` alone.
  `olm-fixtures` replays them with the recorded measurements, so the port is held exactly.

- **8.5b, the app works out its look, in shadow.** The app builds the document from
  `~/.config/olm`, the saved values and the palette, measuring with `NSFont`. Each time
  `chooser.json` changes it compares the two, part by part, and writes every difference to
  `~/.olm/log/shadow-look.jsonl`. `olm://look?do=shadow` runs the check with no window. The app
  still draws from `chooser.json`. A measurement that differs from Hammerspoon's shows up here first.

- **8.5c, the flip.** `lookInApp = true` in `migration.toml`. `Look.document()` answers the app's
  own document. The app rebuilds it when a config file changes, through the watcher 8.2 built, and
  when a look setting is saved. It also watches the accent notification itself. False is the way
  back, to `chooser.json`. Hammerspoon keeps writing `chooser.json` until stage 9 removes the
  bridge, so going back costs nothing. The palette moves into the app as its own copy, held to
  `glass.toml` by the fixture while both exist.

## The look comes before the settings flip

8.4d, the settings flip, comes after 8.5c. Once the app owns its look, a font, a size or the
highlight saved in the app's own store is read by the app's own look, and the wiring that would
have told Hammerspoon each value is never written. `docs/DESIGN-APP-SETTINGS.md` under 8.4 has the
order.

## The canvas themes, decided

Milos decided on 2026-12-08 that the app always takes the glass look with its highlight choice, the
recommendation below. The canvas themes stay Hammerspoon's canvas chooser's alone.

1. **The canvas themes.** When Hammerspoon serves the canvas chooser, `chooser.json` carries the
   canvas theme's colours, and the app draws them on its glass today. The app's own chooser is the
   glass one, so the recommendation is that the app always takes the glass look with its highlight
   choice. A canvas theme would then stay Hammerspoon's canvas chooser's alone. The other way is for
   the app to offer the canvas themes too, the `theme` setting beside `highlight`. This machine
   serves the glass, so 8.5a and 8.5b do not wait on the answer. The shadow skips the colours when
   Hammerspoon serves the canvas, and says so.

## As built

**8.5a, 2026-12-08.** `app/Sources/OlmLookModel/LookModel.swift` answers the whole document from the
inputs with the two measurements handed in. It reuses `OlmSettingsModel`'s instance to lay the saved
fonts and sizes over `typography.toml`, as the settings store does in Hammerspoon.
`test/look-record.lua` recorded 16 cases inside the running Hammerspoon. Its case of this machine's
files equals the `chooser.json` Hammerspoon wrote, value for value, which shows the recorder wires
the look as `root/compose.lua` does. Each case keeps only the distinct measurements: three type
roles' metrics and four glyph widths. `olm-fixtures` passes all 16. The dry gate replays them in
plain Lua through the recorder's own `replay`, with every measurement answered from the case. So a
change to the kit, the engine or the view that is not recorded again fails there, and the Swift port
cannot drift from the Lua unseen. The one rule the first port missed was the bar's region: the
layout's `bottomBarH` is the swift view's own, `View:bottomBarHeight`, the bar's row with its
padding, that padding again around the group, and the pad below it. The view metrics' `barPillH` is
the row alone.

**8.5b, 2026-12-08.** `shadowLook` in `main.swift` builds the app's document from
`~/.config/olm`, the saved values and the app's own glass palette. The palette is
`LookModel.glassPalette`, held to the palette the look was recorded with. The fonts are measured
with `NSFont`, and the accent is `controlAccentColor` in sRGB, rounded to bytes as the root's
`systemAccent` does. Both are in `LookSource.swift`, which the look rule leaves alone, since the look
is made there. The shadow compares the document with `chooser.json` value by value and writes
one line to `~/.olm/log/shadow-look.jsonl`, with how many values it compared and every difference.
It runs at launch, on `olm://look?do=shadow`, and whenever `chooser.json`'s modification time has
moved, read every half minute. On this machine the first check compared 373 values, with the colours
included since the glass serves, and found no difference. So AppKit measures the fonts exactly as
Hammerspoon does.

**8.5c, 2026-12-08.** `lookInApp = true` in `migration.toml`, declared in the bridge's manifest beside
the other switches. `Look.document()` asks the app's own source first, `useOwnLook` set at launch,
and reads `chooser.json` only while the source answers nothing, so false is the way back with no
restart. `ownLook` in `main.swift` builds the document again only when its key moves. The key is
the times of `settings.toml`, `typography.toml`, `migration.toml` and the saved settings, plus the
accent. So a list open costs four stats, a font or size saved in Olm Settings reaches the next list,
and so does an accent changed in System Settings. Bug found on the flip: the config files are stow
links, and `attributesOfItem` reads a link's own time, which never moves. So the switch turned on
and the app went on reading `chooser.json`. Each file is now timed where its link points. Each
shadow line says which look is in use, and turning the switch off and on again moved it both ways
with no restart. Hammerspoon keeps writing `chooser.json`, and the shadow keeps comparing.

**Fixed after 8.5c, 2026-12-08.** The saved corner radius, border, padding and motion are laid over
`settings.toml`'s in `LookModel.document`, as `root/compose.lua` lays them over the policy. The
first port laid only the fonts and sizes. The recorder now runs the same overlay, and its 17th case
saves every one of those values, so the gap is held by the fixture.
