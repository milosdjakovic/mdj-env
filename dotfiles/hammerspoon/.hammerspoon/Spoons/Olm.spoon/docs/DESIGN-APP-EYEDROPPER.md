# Color Picker in Olm.app

Step 7.12 of `docs/PLAN-STANDALONE.md`, the last of stage 7. The Lua plugin `plugins/eyedropper`,
known as `colorPicker`, one open key and one launcher row and no list, ported as a tool the app runs
itself. It keeps no state and runs no watch, so the app's side and the flip are one step, as
Capture's were.

## What the Lua does, and what the app keeps

- Hyper and 1 opens it, as `defaults.bindings` suggests, and the launcher's Color Picker row opens it.
- It shows macOS's own colour sampler, `NSColorSampler`, the magnifier loupe the system colour
  pickers use.
- A click copies the pixel's colour as `#RRGGBB`, sRGB, two upper case hex digits a channel, rounded.
- The picked colour is shown on Olm's colour toast, its hex over a swatch, drawn by Hammerspoon on
  the display the overlay policy picks, for 1.1 seconds.
- Escape copies nothing and says nothing.
- A press while the sampler is up does nothing.
- A sampler that cannot run says so, "Color Picker unavailable", where the Lua's compile failed.

## How the app runs it

- The app shows `NSColorSampler` itself, so it needs no `swiftc` and no helper binary, Milos's rule
  that a tool works once installed. The sampler needs no Screen Recording grant, macOS draws the
  loupe and hands over the one colour.
- Hammerspoon's open key and its launcher row both send `olm://colorpicker` while the app serves
  colorPicker and runs, and run the Lua sampler while it does not. The key goes through the bridge's
  `serves`, as every served tool's open key does. The row is the registry's open for the tool, so the
  root swaps that open for the same function, for a served tool with no list of its own.
- The colour goes on the clipboard and is shown through a new bridge request, `color`, with the hex,
  drawn on the same colour toast. Every step writes a line to `~/.olm/log/colorpicker.log`.

## Rejected

- Keeping the Swift helper and running it from the app, which still needs a compiler on the machine
  for what the app can show itself.
- Making the pick an `inApp` action like Capture's, which would rename the key's action from
  `colorPicker.open` and move every keymap golden for no gain.

## As built

Built on 2026-12-07. `app/Plugins/ColorPicker/ColorPicker.swift` holds `ColorPicker`, its hex and its
one sampler at a time, over `EPSystem`, the sampler and the clipboard, and olm-fixtures'
`runColorPickerRun` holds the hex, the second press, the copy, the toast and Escape over a fake
sampler. `lib/registry.lua`'s `serveOpen` swaps a lone tool's open, which the root calls beside the
key's own swap, with four unit cases. The bridge answers the app's `color` request with the root's
`showColor`. The same change passes `report` to the bridge's requests, which it never did, so
Workspaces' report from the app was refused. `colorPicker` is in `migration.toml`'s serves.
