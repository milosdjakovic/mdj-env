-- Records test/fixtures/capture/model.json from plugins/capture/model.lua, Capture's pure half,
-- docs/DESIGN-APP-CAPTURE.md. Each case is plain values in and what the Lua answered out, wrapped as { value } or
-- { none = true } so an answer of nothing is recorded too. Rerun after a change made on purpose, and read every
-- changed case.
--
-- "$OLM_LUA" test/capture-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/capture/model.lua"))()
local calls = assert(loadfile(here .. "capture-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

local actions = { "ocrArea", "captureArea", "captureAreaClipboard", "recordArea", "nothing" }
local providers = { "macshot", "native", "macocr", "other" }

add("chain", "none given", {})
add("chain", "empty", { names = {} })
add("chain", "shipped", { names = { "macshot", "native", "macocr" } })
add("chain", "native first", { names = { "native", "macshot", "macocr" } })
add("chain", "macshot dropped", { names = { "native", "macocr" } })
add("chain", "an unknown kept out", { names = { "macshot", "screenshotter", "native" } })
add("chain", "only unknown", { names = { "screenshotter" } })
add("chain", "repeated", { names = { "native", "native" } })

for _, p in ipairs(providers) do
  for _, a in ipairs(actions) do add("supports", p .. " " .. a, { provider = p, action = a }) end
end
for _, a in ipairs(actions) do
  add("url", a, { action = a })
  add("chord", a, { action = a })
end

local id = "com.sw33tlie.macshot.macshot"
add("macshotReason", "nothing", {})
add("macshotReason", "not installed", { state = { installed = false, handler = id, running = true, open = true } })
add("macshotReason", "no handler", { state = { installed = true, running = true, open = true } })
add("macshotReason", "another handler", { state = { installed = true, handler = "com.example.other", running = true, open = true } })
add("macshotReason", "handler in another case", { state = { installed = true, handler = "COM.SW33TLIE.MACSHOT.MACSHOT", running = true, open = true } })
add("macshotReason", "not running", { state = { installed = true, handler = id, running = false, open = true } })
add("macshotReason", "no open", { state = { installed = true, handler = id, running = true, open = false } })
add("macshotReason", "usable", { state = { installed = true, handler = id, running = true, open = true } })

local shipped = { "macshot", "native", "macocr" }
local downs = {
  { name = "all up", r = {} },
  { name = "macshot down", r = { macshot = "not running" } },
  { name = "macocr down", r = { macocr = "not installed" } },
  { name = "all down", r = { macshot = "not running", native = "x", macocr = "not installed" } },
}
for _, d in ipairs(downs) do
  for _, a in ipairs(actions) do
    add("pick", d.name .. ", " .. a, { action = a, chain = shipped, reasons = d.r })
  end
end
add("pick", "native first", { action = "captureArea", chain = { "native", "macshot" }, reasons = {} })
add("pick", "empty chain", { action = "captureArea", chain = {}, reasons = {} })
add("pick", "no macocr in the chain", { action = "ocrArea", chain = { "macshot", "native" }, reasons = {} })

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
local doc = '{\n  "kind": "capture.model",\n  "about": "Capture pure half, the chain, what each backend supports, the macshot URLs and reasons, the native chords and the pick, recorded from plugins/capture/model.lua by test/capture-record.lua, docs/DESIGN-APP-CAPTURE.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/capture"')
local f = assert(io.open(here .. "fixtures/capture/model.json", "wb"))
f:write(doc)
f:close()
print("capture, recorded " .. #cases .. " case(s)")
