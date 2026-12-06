-- Records test/fixtures/audio/model.json from plugins/audio/model.lua, the Audio plugin's pure half,
-- docs/DESIGN-APP-AUDIO.md. Each case is plain values in and what the Lua answered out, wrapped as { value } or
-- { none = true } so an answer of nothing is recorded too. Every device name is invented. Rerun after
-- a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/audio-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/audio/model.lua"))()
local calls = assert(loadfile(here .. "audio-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

add("constants", "the placeholder", {})

local outs = {
  { uid = "BuiltInSpeakerDevice", name = "MacBook Pro Speakers" },
  { uid = "AA-BB-CC:output", name = "Studio Cans" },
  { uid = "display-1", name = "desk display" },
  { uid = "display-2", name = "Desk Display" },
}
local ins = {
  { uid = "BuiltInMicrophoneDevice", name = "MacBook Pro Microphone" },
  { uid = "AA-BB-CC:input", name = "Studio Cans" },
}
add("side", "the one in use first, the rest by name, case aside, a tie by uid", { devices = outs, current = "display-2", kind = "output" })
add("side", "none in use", { devices = outs, kind = "output" })
add("side", "the one in use is not listed", { devices = ins, current = "gone", kind = "input" })
add("side", "nothing", { kind = "input" })
add("list", "outputs then inputs", { outputs = outs, inputs = ins, currentOutput = "AA-BB-CC:output", currentInput = "BuiltInMicrophoneDevice" })
add("list", "inputs only", { inputs = ins, currentInput = "AA-BB-CC:input" })
add("rows", "every row, the ones in use chosen", { list = calls.answer(M, "list", { outputs = outs, inputs = ins,
  currentOutput = "BuiltInSpeakerDevice", currentInput = "AA-BB-CC:input" }).value })
add("rows", "no devices", { list = {} })
add("rows", "nothing", {})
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
local doc = '{\n  "kind": "audio.model",\n  "about": "The Audio plugin pure half, the devices of each side in order, the list and its rows, recorded from plugins/audio/model.lua by test/audio-record.lua, docs/DESIGN-APP-AUDIO.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/audio"')
local f = assert(io.open(here .. "fixtures/audio/model.json", "wb"))
f:write(doc)
f:close()
print("audio, recorded " .. #cases .. " case(s)")
