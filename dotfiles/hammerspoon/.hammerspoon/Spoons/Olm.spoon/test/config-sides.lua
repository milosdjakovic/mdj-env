-- keymap.toml's two side sections reach cfg.keymap, docs/DESIGN-APP-KEYMAP.md. lib/config.lua once
-- built the keymap from the five shared sections alone, so [hammerspoon] and [app] never reached
-- forSide on a real load while keymap-person.lua, which hands forSide a table, passed. Offline, run by
-- test/config.sh.
--
-- "$OLM_LUA" test/config-sides.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local config = dofile(here .. "../lib/config.lua")
local dir = os.tmpname()
os.remove(dir)
assert(os.execute('mkdir -p "' .. dir .. '/machine"'))
local f = assert(io.open(dir .. "/keymap.toml", "w"))
f:write('[keys]\n"meta+E" = "vpn.open"\n\n[hammerspoon.keys]\n"hyper+v" = false\n\n[app.lists.launcher]\n"hyper+n" = "selectNext"\n')
f:close()
local cfg = config.load({ dir = dir, say = function() end })
os.execute('rm -rf "' .. dir .. '"')

local failed = 0
local function check(ok, what)
  if not ok then failed = failed + 1 print("config sides, FAIL " .. what) end
end
local keymap = cfg.keymap or {}
check((keymap.keys or {})["meta+E"] == "vpn.open", "the shared keys are read")
check(type(keymap.hammerspoon) == "table" and keymap.hammerspoon.keys and keymap.hammerspoon.keys["hyper+v"] == false,
  "the hammerspoon section reaches cfg.keymap")
check(type(keymap.app) == "table" and keymap.app.lists and keymap.app.lists.launcher
  and keymap.app.lists.launcher["hyper+n"] == "selectNext", "the app section reaches cfg.keymap")
if failed > 0 then os.exit(1) end
print("config sides, both side sections reach cfg.keymap")
