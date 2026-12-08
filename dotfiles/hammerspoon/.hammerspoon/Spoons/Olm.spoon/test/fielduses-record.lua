-- Records test/fixtures/chooser/fielduses.json, what the swift chooser's field already reads, step
-- 8.6 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md. The swift provider's uses answers the
-- chooser engine's own keys, lib/chooser/engine/init.lua's uses, and then the native field's,
-- lib/chooser/providers/swift/fieldkeys.lua's resolve, and root/compose.lua hands it to
-- lib/keymap.lua's applyLists as fieldUses, so a list chord the field already reads is refused.
-- Every key code from 0 to 127 under every set of the four modifiers is asked, and the answer, or
-- none, written, so Olm.app's FieldUses is held to all of them by olm-fixtures. Plain Lua with no
-- Hammerspoon, run from the spoon: "$OLM_LUA" test/fielduses-record.lua.
local Engine = dofile("lib/chooser/engine/init.lua")
local fieldKeys = dofile("lib/chooser/providers/swift/fieldkeys.lua")

local MODS = { "shift", "ctrl", "alt", "cmd" }
local function quote(s)
  return '"' .. tostring(s):gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
end

local lines = {}
for code = 0, 127 do
  for set = 0, 15 do
    local mods = {}
    for i, m in ipairs(MODS) do
      if set & (1 << (i - 1)) ~= 0 then mods[#mods + 1] = m end
    end
    local uses = Engine.uses(code, mods, fieldKeys.resolve)
    local spelled = {}
    for i, m in ipairs(mods) do spelled[i] = quote(m) end
    lines[#lines + 1] = '  { "code": ' .. code .. ', "mods": [' .. table.concat(spelled, ", ") .. "]"
      .. (uses and (', "uses": ' .. quote(uses)) or "") .. " }"
  end
end

local out = assert(io.open("test/fixtures/chooser/fielduses.json", "w"))
out:write('{ "kind": "chooser.fielduses",\n')
out:write('"about": "Recorded by test/fielduses-record.lua, what the swift chooser\'s field reads for every key code and set of modifiers, the engine\'s uses over fieldkeys.lua. Record it again after a change to either.",\n')
out:write('"cases": [\n' .. table.concat(lines, ",\n") .. "\n] }\n")
out:close()
print("recorded " .. #lines .. " cases into test/fixtures/chooser/fielduses.json")
