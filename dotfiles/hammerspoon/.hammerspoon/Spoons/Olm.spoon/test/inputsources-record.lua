-- Records test/fixtures/inputsources/model.json from plugins/inputsources/model.lua, the Input
-- Sources list's pure half, and from lib/recency.lua, the order it is shown in,
-- docs/DESIGN-APP-INPUT-SOURCES.md. Each case is plain values in and what the Lua answered out: the
-- source list and its rows over a spread of layouts and methods with and without one in use, and the
-- recency order over sequences of touches, read through a stand-in for hs.settings. Rerun after a
-- change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/inputsources-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/inputsources/model.lua"))()
local recencyLib = assert(loadfile(here .. "../lib/recency.lua"))()

local cases = {}
local function add(c) cases[#cases + 1] = c end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

local abc = { ids = { "com.apple.keylayout.ABC", "com.apple.keylayout.Serbian-Latin", "com.apple.keylayout.Serbian" },
              names = { "ABC", "Serbian - Latin", "Serbian" } }
local jp = { ids = { "com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese", "com.apple.inputmethod.SCIM.ITABC" },
             names = { "Hiragana", "Pinyin - Simplified" } }
local rowsCases = {
  { name = "layouts only, one in use", layouts = abc, methods = { ids = {}, names = {} }, current = "com.apple.keylayout.Serbian" },
  { name = "layouts and methods, a method in use", layouts = abc, methods = jp, current = "com.apple.inputmethod.SCIM.ITABC" },
  { name = "none in use", layouts = abc, methods = jp, current = "com.apple.keylayout.Missing" },
  { name = "a source with no name", layouts = { ids = { "x.one", "x.two" }, names = { "One" } }, methods = { ids = {} }, current = "x.two" },
  { name = "none enabled", layouts = { ids = {} }, methods = { ids = {} }, current = "x" },
  { name = "a name with a quote and an ampersand", layouts = { ids = { "q" }, names = { "U.S. \"Intl\" & more" } }, methods = { ids = {} }, current = "q" },
}
for _, c in ipairs(rowsCases) do
  local list = M.sources(copy(c.layouts), copy(c.methods), c.current)
  local led = M.leadCurrent(copy(list))
  add({ kind = "rows", name = c.name, layouts = c.layouts, methods = c.methods, current = c.current,
        expect = { sources = list, led = led, rows = M.rows(led) } })
end

-- The order, lib/recency over a stand-in for hs.settings, a step a touch and the order of the items.
local items = { "a", "b", "c", "d", "e" }
local orderCases = {
  { name = "from nothing", start = {}, touches = { "c", "a", "c", "e" } },
  { name = "a key no item has", start = { "z", "b" }, touches = { "d", "z" } },
  { name = "a limit of three", start = {}, touches = { "a", "b", "c", "d", "b" }, limit = 3 },
  { name = "touching the first again", start = { "b", "a" }, touches = { "b", "b" } },
  { name = "a repeated key in the stored order", start = { "c", "a", "c" }, touches = { "e" } },
}
for _, c in ipairs(orderCases) do
  local store = { k = copy(c.start) }
  hs = { settings = { get = function() return store.k end, set = function(_, v) store.k = v end } }
  local r = recencyLib.new({ settingsKey = "k", limit = c.limit })
  local steps = { { order = copy(store.k), ordered = r.order(copy(items), function(x) return x end) } }
  for _, t in ipairs(c.touches) do
    r.touch(t)
    steps[#steps + 1] = { order = copy(store.k), ordered = r.order(copy(items), function(x) return x end) }
  end
  add({ kind = "recency", name = c.name, start = c.start, touches = c.touches, limit = c.limit, items = items, expect = steps })
end
hs = nil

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
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ': ' .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "inputsources.model",\n  "about": "Input source lists, their rows and lib/recency\'s order over touches, recorded from plugins/inputsources/model.lua and lib/recency.lua by test/inputsources-record.lua, docs/DESIGN-APP-INPUT-SOURCES.md.",\n  "cases": [\n' ..
  table.concat(out, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/inputsources"')
local f = assert(io.open(here .. "fixtures/inputsources/model.json", "wb"))
f:write(doc)
f:close()
print("inputsources, recorded " .. #cases .. " case(s)")
