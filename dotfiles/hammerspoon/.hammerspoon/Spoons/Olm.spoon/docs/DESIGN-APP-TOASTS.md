# Olm.app's toasts, step 8.7

The message, colour and report toasts the app says things with, drawn by the app itself rather than
handed to Hammerspoon over the bridge. Part of stage 8 of `docs/PLAN-STANDALONE.md`.

## As built, 2026-12-08

**The layout.** `app/Sources/OlmCore/ToastLayout.swift` ports `lib/hints.lua`'s `toast.message`,
`toast.color` and `toast.list` over the pane tokens Hammerspoon writes to `~/.olm/run/chooser.json`.
It answers the elements `host/bridge/pane.lua` encodes, the shape a cheat sheet is drawn from, so the
app paints a toast through `PaneElements` exactly as it paints a sheet. The pane tokens gained what
only the toasts read: the report's row icon and the colour's swatch (`icon.sheet`, `icon.swatch`), the
report's fade for a row naming something that was not there (`muted`) and the Dismiss chip
(`badge.button`). Both `lib/chooser/providers/swift/pane.lua` and the app's own `LookModel` build them,
and `test/fixtures/look/look.json` holds the two to one answer.

**Held to the Lua.** `test/fixtures-toast-record.lua` records `test/fixtures/toasts/toasts.json` in
the running Hammerspoon, read only: ten toasts, the three kinds, both halves, a countdown at zero, a
report of no rows and a row too long for its room. Each case holds every width and font metric the
Lua measured and the elements it drew. `test/fixtures.lua` lays every case out again through the Lua,
and `olm-fixtures` through `ToastLayout` with the app's own measurer, frames within half a point.

**On screen.** `app/Sources/OlmCore/ToastHost.swift` puts each toast on the swift chooser's panel
window, `PanePanel`, the window a cheat sheet stands in. That gives a toast the same glass, level and
motion, never key. It is centred in the visible frame of the screen Olm's placement picks, as a sheet
is, with one window per kind, reused, so a burst replaces what is on screen. Each kind keeps
`root/compose.lua`'s timing:

- **Message:** stays 1.2 seconds.
- **Colour:** stays 1.1 seconds.
- **Report:** stays five seconds, its countdown redrawn every second. Its Dismiss chip carries the
  click id `dismiss` and takes it down early, the one toast a click lands on.

**Routing.** `app/Sources/Olm/Messages.swift` is the one door every message the app says goes
through, `say`, `color` and `report`. That covers capture, the colour picker, the clipboard, input
sources, Wi-Fi, local servers, workspaces, external plugins and the held key notice.

- **`toastsInApp` on:** the app draws the toast itself.
- **`toastsInApp` off:** the toast goes to Hammerspoon's over the bridge, as every one went before
  this step.

A toast the app cannot lay out goes to Hammerspoon's, so no message is lost. Hammerspoon's own
plugins keep Hammerspoon's toasts until stage 9.

**Tried.** With the switch on, `open -g olm://nosuchplugin` said "Olm has no plugin called
nosuchplugin". While it showed, the only window on screen from Olm.app or Hammerspoon was Olm.app's,
at the cheat sheet's level, and it was gone after its 1.2 seconds. The colour and report toasts were
not seen on screen. Both stand in the same window and are held by the fixture. The report's Dismiss
click is the one part only a person can try.
