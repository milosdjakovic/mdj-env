# herdr-app install

Status. The Herdr desktop app is an optional piece, `herdr-app`, off by default, which turns herdr on with it, switches it to the mdj layout. The app itself is installed by hand, since 2026-12-07.

## Now

`machines/default/pieces` has a `herdr-app` row, off, and the piece is named like the module so
the reconciler skips the module wherever it is off. Where it is on, the stow step links the `herdr-app`
package. The step looks for the app by its bundle id, `dev.herdr.app`, and runs
`https://releases.herdr.dev/app/install.sh` only when there is none, since running the installer
again updates the app and a setup run never upgrades anything. The installer checks the archive
against the SHA-256 in Herdr's release manifest, puts `Herdr.app` in `~/Applications`, links
`herdr-app` into `~/.local/bin`, and installs herdr-core only when there is none. The app keeps
itself and the core current. The git, files and find popups run the herdr package's tools, so a machine
with this piece on takes `herdr` too. Where the piece is on, `setup.sh` also runs
`src/setup-herdr-app.sh` after stow, which switches the app to the `mdj` layout when it still
shows Herdr's untouched default, `main` or nothing chosen yet, opening the app in the background
when it is not running and quitting it again afterwards. A layout a person picked is left alone
with a note.

## Rejected

- 2026-11-12, the package riding on the `herdr` piece, which it did from 2026-11-09. A machine
  that wants the herdr multiplexer does not necessarily want a second terminal host app, and
  Milos asked for the app to be optional on its own.
- 2026-11-12, defaulting the piece on. Like Rex, it is an app a machine should ask for, and a
  machine that never opened it would carry its settings and mods for nothing.

## Log

### 2026-11-12 09:20

Milos installs the app with `curl -fsSL https://releases.herdr.dev/app/install.sh | sh` and asked
for it to be optional. The installer was downloaded and read before anything was wired, 149
lines: it reads `latest.json`, checks the checksum, keeps a certificate signed bundle untouched
and re-signs only an unsigned build ad hoc, moves `Herdr.app` into `~/Applications`, registers it
with Launch Services, and installs herdr-core through the core's own installer only when absent.
`DEPENDENCIES.map` had called the app a download by hand and now names the step. This machine,
Jelenas-MacBook-Pro, has the piece on through `machine.sh set`, and the step found its app and
did nothing.

### 2026-11-12 09:45

Milos asked for opting in to mean installed and configured. Two things changed. `src/machine.sh`
gained `NEEDS`, pairs of a piece and the piece it cannot work without, and `get` reads the needed
piece on while the other is on, whatever its own row says, so the stow step, `setup.sh` and the
reconciler all take herdr with the app and none of them knows why. And `src/setup-herdr-app.sh`
runs after stow and switches the app to `mdj`, which a fresh machine never had, since Herdr keeps
the chosen layout in its own `shared.json`. It switches only from `main` or from no choice yet,
opens the app in the background with `open -g` when it is not running, waits up to 30 seconds for
`herdr-app status`, and quits it again if it opened it. Checked on this machine with the app
running, from `mdj`, which it left, from `main`, which it switched, and from `terminals`, which it
left with a note. Opening the app from a stopped state was not tried here, since that meant
quitting the running window.

### 2026-11-16 15:59

Now still said switching a fresh machine to the `mdj` layout was a manual command in
`dotfiles/herdr-app/AGENTS.md`. `src/setup-herdr-app.sh` does it, run by `setup.sh` through
`step_if herdr-app on` after stow, and it switches only Herdr's untouched default. Now says so.
Found by an audit of this directory against the repository on this date.

### 2026-12-07

Milos asked for the app not to be installed by this repository any more, while its package,
settings, keys, mods, styles and the switch to the `mdj` layout stay. `src/install-herdr-app.sh`
and its step in `setup.sh` were removed, `DEPENDENCIES.map` calls the app installed by hand, and
`src/setup-herdr-app.sh` still leaves a note when the app is missing. The installer paragraph in
Now above describes what the step did, and is kept as history.
