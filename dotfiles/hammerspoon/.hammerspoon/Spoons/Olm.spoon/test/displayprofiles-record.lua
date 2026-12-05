-- Records test/fixtures/displayprofiles/model.json from plugins/displayprofiles/model.lua, Display
-- Profiles' pure half, docs/DESIGN-APP-DISPLAY-PROFILES.md. Each case is plain values in and what the
-- Lua answered out, wrapped as { value } or { none = true } so an answer of nothing is recorded too:
-- the ids a command names, the signature, a profile list prepared, `displayplacer list` read for the
-- attached ids and the current command, the match, a command's screens, the arguments the app runs
-- displayplacer with, the name check and the rows of every level. Rerun after a change made on
-- purpose, and read every changed case.
--
-- "$OLM_LUA" test/displayprofiles-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/displayprofiles/model.lua"))()
local calls = assert(loadfile(here .. "displayprofiles-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

local P1 = "4A1C9E70-5B3D-4F2E-8C6A-1D2E3F405162"
local P2 = "1E6E43E2-2C35-4B1C-9A51-5C0B4A3B7D11"
local P3 = "9A0F2C44-71B2-4E7A-8D3C-0B5E6F7A8C99"

local commands = {
  { "two screens", 'displayplacer "id:' .. P1 .. ' res:1512x982 hz:120 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0" "id:s1234567 res:2560x1440 hz:60 color_depth:8 enabled:true scaling:off origin:(-2560,-200) degree:0"' },
  { "one screen unquoted", "displayplacer id:" .. P1 .. " res:1920x1080 origin:(0,0)" },
  { "the same id twice", 'displayplacer "id:s1 res:800x600 origin:(0,0)" "id:s1 res:800x600 origin:(800,0)"' },
  { "empty", "" },
  { "no id", "displayplacer list" },
  { "mirrored", 'displayplacer "id:' .. P1 .. "+" .. P2 .. ' res:1920x1080 hz:60 origin:(0,0) degree:0" "id:s99 res:1280x800 origin:(1920,0) degree:90"' },
  { "a path to the tool", 'tools/bin/displayplacer "id:' .. P3 .. ' res:800x600 origin:(0,0)"' },
  { "a second command after a semicolon", 'displayplacer "id:s1 res:1x1 origin:(0,0)" ; rm -rf ~' },
  { "single quotes", "displayplacer 'id:s1 res:1024x768 origin:(0,0)'" },
  { "a substitution inside double quotes", 'displayplacer "id:s1 res:$(whoami) origin:(0,0)"' },
  { "a backtick", "displayplacer `id:s1`" },
  { "another program", 'echo "id:s1 res:1x1 origin:(0,0)"' },
  { "a quote left open", 'displayplacer "id:s1 res:1x1' },
  { "the tool alone", "displayplacer" },
  { "quoted parts joined", 'displayplacer id:"s1 res:1x1"\' degree:0\'' },
  { "tabs and newlines between", 'displayplacer\t"id:s1 res:1x1 origin:(0,0)"\n  "id:s2 res:2x2 origin:(1,0)"' },
  { "no hz, rotated", 'displayplacer "id:s5 res:1920x1080 scaling:on origin:(1920,0) degree:90"' },
  { "a pipe", 'displayplacer "id:s1 res:1x1" | cat' },
  { "a backslash", 'displayplacer id:s1\\ res:1x1' },
  { "a name ending in the tool", 'notdisplayplacer "id:s1 res:1x1"' },
}
for _, c in ipairs(commands) do
  add("commandIds", c[1], { command = c[2] })
  add("parseDisplays", c[1], { command = c[2] })
  add("args", c[1], { command = c[2] })
end

for _, ids in ipairs({ {}, { "b", "a" }, { P2, "s9", P1 }, { "s10", "s9", "s1" } }) do
  add("signature", table.concat(ids, ","), { ids = ids })
end

local function screen(persistent, contextual, serial, kind, res, origin, main)
  return "Persistent screen id: " .. persistent .. "\nContextual screen id: " .. contextual
    .. "\nSerial screen id: " .. serial .. "\nType: " .. kind .. "\nResolution: " .. res
    .. "\nHertz: 60\nColor Depth: 8\nScaling: on\nOrigin: " .. origin .. (main and " - main display" or "")
    .. "\nRotation: 0 - rotate internal screen example (may crash computer, but will be rotated after rebooting): `displayplacer \"id:"
    .. persistent .. " degree:90\"`\nEnabled: true\nResolutions for rotation 0:\n  mode 0: res:1920x1080 hz:60 color_depth:8\n  mode 1: res:1280x720 hz:60 color_depth:8 <-- current mode\n"
end
local tail = "\nExecute the command below to set your screens to the current arrangement. If screen ids are switching, please run `displayplacer --help` for info on using contextual or serial ids instead of persistent ids.\n\n"
local outputs = {
  { "the panel alone", screen(P1, "1", "s3000000001", "MacBook built in screen", "1512x982", "(0,0)", true) .. tail
    .. 'displayplacer "id:' .. P1 .. ' res:1512x982 hz:120 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0"\n' },
  { "the panel and a monitor", screen(P1, "1", "s3000000001", "MacBook built in screen", "1512x982", "(0,0)", true)
    .. "\n" .. screen(P2, "2", "s16843009", "27 inch external screen", "2560x1440", "(1512,-300)", false) .. tail
    .. 'displayplacer "id:' .. P1 .. ' res:1512x982 origin:(0,0) degree:0" "id:' .. P2 .. ' res:2560x1440 origin:(1512,-300) degree:0"' },
  { "three screens, trailing spaces", screen(P1, "1", "s1", "a", "1x1", "(0,0)", true) .. "\n"
    .. screen(P2, "2", "s2", "b", "1x1", "(1,0)", false) .. "\n" .. screen(P3, "3", "s3", "c", "1x1", "(2,0)", false) .. tail
    .. 'displayplacer "id:' .. P1 .. ' origin:(0,0)" "id:' .. P2 .. ' origin:(1,0)" "id:' .. P3 .. ' origin:(2,0)"   \n\n' },
  { "no command at the end", screen(P1, "1", "s1", "a", "1x1", "(0,0)", true) },
  { "nothing", "" },
  { "a serial shared by two screens", screen(P1, "1", "s0", "a", "1x1", "(0,0)", true) .. "\n"
    .. screen(P2, "2", "s0", "b", "1x1", "(1,0)", false) .. tail .. 'displayplacer "id:' .. P1 .. '" "id:' .. P2 .. '"' },
}
for _, o in ipairs(outputs) do
  add("attached", o[1], { output = o[2] })
  add("currentCommand", o[1], { output = o[2] })
end

local profiles = {
  { name = "Laptop", command = 'displayplacer "id:' .. P1 .. ' res:1512x982 origin:(0,0)"' },
  { name = "Nothing named", command = "displayplacer list" },
  { name = "Desk", command = 'displayplacer "id:' .. P1 .. ' res:1512x982 origin:(0,0)" "id:s16843009 res:2560x1440 origin:(1512,-300)"' },
  { name = "Desk, serials", command = 'displayplacer "id:s3000000001 origin:(0,0)" "id:s16843009 origin:(1512,0)"' },
  { name = "Three", command = 'displayplacer "id:s1 origin:(0,0)" "id:s2 origin:(1,0)" "id:s3 origin:(2,0)"' },
}
add("prepare", "a list with one naming nothing", { profiles = profiles })
add("prepare", "nothing", { profiles = {} })

local matches = {
  { "the panel alone", { P1, "s3000000001" }, 1 },
  { "the panel and the monitor by its serial", { P1, P2, "s16843009", "s3000000001" }, 2 },
  { "serials only", { "s16843009", "s3000000001", "x", "y" }, 2 },
  { "a monitor nothing names", { P1, P2, "s3000000001", "s777" }, 2 },
  { "one screen more than any profile", { "s1", "s2", "s3", "s4" }, 4 },
  { "three", { "s1", "s2", "s3" }, 3 },
  { "nothing attached", {}, 0 },
}
for _, m in ipairs(matches) do
  add("match", m[1], { profiles = profiles, ids = m[2], count = m[3] })
end
add("match", "an empty list", { profiles = {}, ids = { P1 }, count = 1 })

local names = { "Laptop", "Desk", "Desk 2" }
for _, n in ipairs({
  { "a new name", "Home", nil }, { "empty", "", nil }, { "spaces only", "   ", nil },
  { "used", "Desk", nil }, { "used once trimmed", "  Desk  ", nil }, { "its own name on a rename", "Desk", "Desk" },
  { "another's name on a rename", "Laptop", "Desk" }, { "case differs", "desk", nil },
}) do
  add("checkName", n[1], { newName = n[2], names = names, oldName = n[3] })
end
add("trim", "both sides", { text = "  a b \t\n" })
add("trim", "nothing", { text = "" })

local merged = {
  { name = "Laptop", command = profiles[1].command, editable = false },
  { name = "Desk", command = profiles[3].command, editable = false },
  { name = "Captured", command = 'displayplacer "id:s9 res:1x1 origin:(0,0)"', editable = true },
}
add("topRows", "none in force", { profiles = merged })
add("topRows", "the desk in force", { profiles = merged, active = "Desk" })
add("topRows", "one display in force", { profiles = merged, active = "Laptop" })
add("topRows", "no profile", { profiles = {} })
add("displaysRows", "the desk", { profile = merged[2] })
add("displaysRows", "mirrored and rotated", { profile = { name = "M", command = commands[6][2] } })
add("displaysRows", "gone", {})
for _, q in ipairs({ { "nothing typed", "" }, { "spaces", "  " }, { "a new name", " Home desk " },
  { "its own name", "Desk" }, { "another's", "Laptop" } }) do
  add("renameRows", q[1], { name = "Desk", query = q[2], profiles = merged })
end
for _, q in ipairs({ { "nothing typed", "" }, { "a new name", "Office" }, { "used", "Captured" } }) do
  add("captureRows", q[1], { query = q[2], profiles = merged })
end
add("backRow", "back", {})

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
local doc = '{\n  "kind": "displayprofiles.model",\n  "about": "Display Profiles\' pure half, the command and list parsing, the match, the arguments, the name check and the rows, recorded from plugins/displayprofiles/model.lua by test/displayprofiles-record.lua, docs/DESIGN-APP-DISPLAY-PROFILES.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/displayprofiles"')
local f = assert(io.open(here .. "fixtures/displayprofiles/model.json", "wb"))
f:write(doc)
f:close()
print("displayprofiles, recorded " .. #cases .. " case(s)")
