# config

Nothing Olm reads or writes lives here now. Olm's configuration is the TOML in `~/.config/olm`, from
the `dotfiles/olm` package, which `dotfiles/olm/AGENTS.md` describes. The Lua files that held it
until step 8.2 of `Spoons/Olm.spoon/docs/PLAN-STANDALONE.md` were removed on 2026-11-30, and the one
plugin store kept here, Display Profiles' captured profiles, moved to
`~/.config/olm/displayProfiles.json` on 2026-12-05, so Olm.app reads it with no Hammerspoon folder in
its way, `decisions/olm-standalone.md`.
