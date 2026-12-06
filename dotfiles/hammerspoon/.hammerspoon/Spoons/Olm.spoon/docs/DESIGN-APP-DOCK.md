# The Dock page in Olm.app

Step 7.6 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/dockautohide`, a page of two rows,
ported as a core list. It keeps no state and runs no watch, so the pure half, the list and the flip
are one step, as Audio and Volume were.

## What the Lua does, and what the app keeps

- One launcher row, Dock, with the aliases `d` and `dock`, opening a page of two rows.
- The hiding row reads Turn Dock Hiding On or Off, and applies right away.
- The delay row reads Make the Dock Instant or Restore the Default Dock Delay, and restarts the Dock.
- Each row is titled by what choosing it does, never by the state. Choosing one flips it and the page
  stays up with both rows read again.
- The delay's default is an absent key, so restoring it deletes `autohide-delay` rather than writing
  a number. `autohide-time-modifier` is never touched.

Nothing is dropped and nothing changes.

## How the app applies each setting

`app/Plugins/Dock/System.swift`, behind `DKSystem`.
- **Reading and writing:** `CFPreferences` on the `com.apple.dock` domain, synchronised before each
  read, in place of the Lua's `defaults`. Olm.app is not sandboxed, so it may.
- **Hiding:** written, then the running Dock is told through System Events by `/usr/bin/osascript`, run as a child so the
  app stays responsive while macOS asks, the one lever it has,
  `plugins/dockautohide/AGENTS.md` has the measurement. That is an Apple Event, so macOS asks Olm.app
  once for Automation over System Events, as it asked about Finder for the clipboard. If the event is
  refused, the Dock is restarted instead, so the change still shows, with the Dock's flicker.
- **Delay:** written or deleted, then the Dock is restarted with `/usr/bin/killall Dock`, run with
  arguments.

Rejected:
- **CoreDock's private functions**, such as `CoreDockSetAutoHideEnabled`, which would need no grant.
  The app carries no private API, the same reason display profiles keeps displayplacer.
- **Restarting the Dock for hiding as well**, which needs no grant but flickers on every change, where
  the Lua applies hiding with none.

## The pure half

`plugins/dockautohide/model.lua`, called by `init.lua`: the two readings of `defaults`, the rows and
what choosing one does. 26 cases recorded by `test/dockautohide-record.lua` into
`test/fixtures/dockautohide/model.json`, replayed by the dry gate and passed by
`app/Plugins/Dock/Model.swift` under `olm-fixtures`.

## As built

**2026-12-06, 7.6a to 7.6c in one go.**
- 7.6a, the model and its 26 cases.
- 7.6b, `app/Plugins/Dock/Dock.swift` and `System.swift`, opened by `olm://dockAutoHide`, with 8 checks
  in `runDockList` over a stand-in Dock.
- 7.6c, `dockAutoHide` in `migration.toml`'s `serves` and the app's natives, `config.golden`
  refreshed for the line.
