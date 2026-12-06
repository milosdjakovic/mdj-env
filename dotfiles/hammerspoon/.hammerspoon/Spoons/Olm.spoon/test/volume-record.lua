-- Records test/fixtures/volume/model.json from plugins/volume/model.lua, the Volume plugin's pure half,
-- docs/DESIGN-APP-AUDIO.md. Each case is plain values in and what the Lua answered out, wrapped as { value } or
-- { none = true } so an answer of nothing is recorded too. Every device name is invented. Rerun after
-- a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/volume-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/volume/model.lua"))()
local calls = assert(loadfile(here .. "volume-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

add("constants", "the words", {})

for _, v in ipairs({ 0, 0.4, 0.5, 49.5, 62.25, 100, -1 }) do add("level", tostring(v), { volume = v }) end
add("level", "nothing", {})

local dev = { name = "Studio Cans", volume = 62.4, muted = false }
local muted = { name = "Studio Cans", volume = 30, muted = true }
for _, q in ipairs({ "", "  ", "40", " 40 ", "0", "100", "101", "007", "m", "mu", "MUTE", "mutes", "u", "unm", "unmute",
  "-5", "4.5", "4,", ".", "loud", "40%" }) do
  add("row", "'" .. q .. "'", { query = q, dev = dev })
end
add("row", "empty and muted", { query = "", dev = muted })
add("row", "a level while muted", { query = "55", dev = muted })
add("row", "no volume control", { query = "40", dev = { name = "Desk Display", muted = false } })
add("row", "no output", { query = "mute" })

add("steps", "mute", { item = { id = "mute" } })
add("steps", "unmute", { item = { id = "unmute" } })
add("steps", "a level unmutes", { item = { id = "set", level = 40 } })
add("steps", "zero stays muted as it was", { item = { id = "set", level = 0 } })
add("steps", "out of range", { item = { id = "set", level = 140 } })
add("steps", "a state row", { item = { id = "none" } })
add("steps", "nothing", {})
local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
    return string.format("%.17g", v)
  end
  if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
  if #v > 0 or next(v) == nil then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = encode(x) end
    return "[" .. table.concat(parts, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ": " .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end



local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "volume.model",\n  "about": "The Volume plugin pure half, the level, the one row a typed value means and what choosing it does, recorded from plugins/volume/model.lua by test/volume-record.lua, docs/DESIGN-APP-AUDIO.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/volume"')
local f = assert(io.open(here .. "fixtures/volume/model.json", "wb"))
f:write(doc)
f:close()
print("volume, recorded " .. #cases .. " case(s)")
