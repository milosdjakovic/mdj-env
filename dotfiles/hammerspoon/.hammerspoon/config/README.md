# config

Where a plugin keeps a store a person is meant to read, edit and commit, one JSON file per plugin,
`<name>.json`, written by the plugin through the `storePath` the composition root hands it in
`Spoons/Olm.spoon/root/compose.lua`. Display Profiles' captured profiles are the one today, and none
has been captured, so nothing but this file is here.

Olm's configuration is not here. It is the TOML in `~/.config/olm`, from the `dotfiles/olm`
package, which `dotfiles/olm/AGENTS.md` describes. The Lua files that held it until step 8.2 of
`Spoons/Olm.spoon/docs/PLAN-STANDALONE.md` were removed on 2026-11-30, `decisions/olm-standalone.md`.
