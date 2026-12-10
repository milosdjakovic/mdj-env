# Olm.app's module

Olm.app is the native Olm, built from the olm repository, `git@github.com:milosdjakovic/olm.git`,
private, a checkout beside this one as `../olm`,
by `src/setup-olmapp.sh` wherever the `olmapp` piece is on, and skipped with a closing note where
that checkout is missing. It lived in the Olm spoon until step 9.4 moved it out on 2026-12-10. This module holds no configuration and is never stowed. The app reads Olm's
config from the `olm` package, stowed wherever either Olm is on. What is here is the app's
contract with the dependency layer:

- `DEPENDENCIES` declares the app itself, its three grants and the tools its own tools run.
- `grants-probe` answers for the grants.

## Why a module of its own

Until step 8.8 of the spoon's `docs/PLAN-STANDALONE.md` the app's grants were declared by the
hammerspoon module and answered by its probe. A machine running Olm.app without Hammerspoon would
then never have been asked for them, since `src/setup-grants.sh` skips a module whose piece is
off. The module is named for the `olmapp` piece, so the same question switches it on and off.

## Rules

- **`DEPENDENCIES` is written by hand.** The app's tools are Swift and declare nothing in Lua, so
  nothing is collected. A tool the app starts running is a line here in the same change, its
  consumer `olmapp/<tool>` as the app's `Plugins/` names the tool. The hammerspoon module's
  generated manifest keeps declaring what Hammerspoon's Olm runs, so a tool both run is declared
  twice, once per consumer.
- **A grant is answered from `~/.olm/state/app/grants.json`.** The app writes it at launch and on
  every change, since macOS answers a permission for the process asking. No file is an app that
  has not started yet, exit 2. A new grant is a key the app writes there, a line here, a case in
  `grants-probe` and a grant row in `DEPENDENCIES.map`.
