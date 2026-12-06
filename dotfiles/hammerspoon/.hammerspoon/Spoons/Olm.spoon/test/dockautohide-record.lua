-- Records test/fixtures/dockautohide/model.json from plugins/dockautohide/model.lua, the Dock page's pure half,
-- docs/DESIGN-APP-DOCK.md. Each case is plain values in and what the Lua answered out, wrapped as { value } or
-- { none = true } so an answer of nothing is recorded too. Rerun after
-- a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/dockautohide-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/dockautohide/model.lua"))()
local calls = assert(loadfile(here .. "dockautohide-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

for _, o in ipairs({ "1\n", "0\n", "", "The domain/default pair of (com.apple.dock, autohide) does not exist\n" }) do
  add("hidingOn", string.format("%q", o), { out = o })
end
add("hidingOn", "nothing", {})
for _, o in ipairs({ "0\n", "0", "0.0\n", "0.5\n", "", "The domain/default pair of (com.apple.dock, autohide-delay) does not exist\n" }) do
  add("delayInstant", string.format("%q", o), { out = o })
end
add("delayInstant", "nothing", {})
for _, h in ipairs({ false, true }) do
  for _, i in ipairs({ false, true }) do
    add("rows", "hiding " .. tostring(h) .. ", instant " .. tostring(i), { hiding = h, instant = i })
    for _, k in ipairs({ "hiding", "delay" }) do
      add("act", k .. ", hiding " .. tostring(h) .. ", instant " .. tostring(i), { kind = k, hiding = h, instant = i })
    end
  end
end
add("act", "another kind", { kind = "none", hiding = true, instant = true })
add("act", "nothing", {})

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
local doc = '{\n  "kind": "dockautohide.model",\n  "about": "The Dock page pure half, the two readings of defaults, the rows and what choosing one does, recorded from plugins/dockautohide/model.lua by test/dockautohide-record.lua, docs/DESIGN-APP-DOCK.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/dockautohide"')
local f = assert(io.open(here .. "fixtures/dockautohide/model.json", "wb"))
f:write(doc)
f:close()
print("dockautohide, recorded " .. #cases .. " case(s)")
