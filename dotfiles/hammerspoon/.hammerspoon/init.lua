-- Hammerspoon configuration.
--
-- This file holds this person's own data and one call into Olm. It names no atom, no
-- wiring order, and no plugin's collaborators. All of that lives inside Olm.spoon now, in
-- root/compose.lua, because Olm is portable and this file is not, so anything a second
-- person would also need belongs on that side of the line. TerminalHandler.spoon used to
-- be the one tool kept outside that line, its own placement mechanism reaching in through
-- Olm's escape hatches, and it is gone now, absorbed into AppToggler as a plain per entry
-- field any toggle may declare, so this file has nothing left to load outside Olm at all.
--
-- Everything below is either a value only this machine could know or a preference that
-- differs from what Olm ships. Delete any of it and Olm still comes up working.

hs.loadSpoon("Olm")

-- Olm's config is the TOML in ~/.config/olm, linked from dotfiles/olm, and Olm reads it into the
-- table its start takes, docs/DESIGN-APP-CONFIG.md. A file missing there says so in one console
-- line and Olm runs on what it ships for it. This machine's own app keys, display profiles and
-- pieces are machine/ in that folder, or the Lua copies src/setup-hammerspoon-apps.sh writes beside
-- this file on a machine not yet converted.
local opts = spoon.Olm.lib.config.load({
  dir = os.getenv("HOME") .. "/.config/olm",
  legacyMachineDir = hs.configdir,
})

local olm = spoon.Olm:start(opts)

print(olm:report())

require("hs.ipc")
