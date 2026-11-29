-- Records test/fixtures/menusearch/rows.json from plugins/menusearch/rows.lua and lib/recency.lua,
-- docs/DESIGN-APP-MENU-SEARCH.md, the way test/keepawake-record.lua records keep awake's. Each case is
-- a menu read, items with their shortcut's character and modifier names as accessibility reads them,
-- and what the Lua answers is written as its expect, the row and the key of each item, the order a
-- remembered run puts them in and the file name of a bundle id, so Olm.app's port is checked against
-- the very rows Hammerspoon's list shows. lib/kbd.lua's vocabulary is written beside the cases, as
-- the bridge shares it. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/menusearch-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local kbd = assert(loadfile(here .. "../lib/kbd.lua"))()
local Rows = assert(loadfile(here .. "../plugins/menusearch/rows.lua"))()

-- lib/recency.lua keeps its order through hs.settings, held here in a table.
local stored = {}
hs = { settings = { get = function(k) return stored[k] end, set = function(k, v) stored[k] = v end } }
local Recency = assert(loadfile(here .. "../lib/recency.lua"))()

local function item(path, char, mods)
  return { path = path, char = char, mods = mods or {} }
end

-- One read, the shapes a real menu bar hands over, a duplicate leaf, a shifted slash, the named
-- question mark, deep submenus and an item with no shortcut.
local read = {
  item({ "Safari", "Settings\u{2026}" }, ",", { "cmd" }),
  item({ "File", "New Window" }, "N", { "cmd" }),
  item({ "File", "New Private Window" }, "N", { "cmd", "shift" }),
  item({ "File", "Print\u{2026}" }, "P", { "cmd", "alt" }),
  item({ "File", "Open Recent", "report.pdf" }),
  item({ "Edit", "Find", "Find Next" }, "G", { "cmd" }),
  item({ "Edit", "Slash" }, "/", { "cmd", "shift" }),
  item({ "View", "Enter Full Screen" }, "F", { "ctrl", "cmd" }),
  item({ "Format", "Bigger" }, "+", { "cmd" }),
  item({ "Window", "Documents" }),
  item({ "Window", "Documents" }),
  item({ "Help", "Safari Help" }, "?", { "cmd" }),
  item({ "Bookmarks", "Favourites", "Work", "Tracker \u{2014} Board" }, "1", { "ctrl", "alt", "shift", "cmd" }),
}

local list = {}
for i, r in ipairs(read) do list[i] = { path = r.path, shortcut = Rows.shortcut(kbd, r.char, r.mods) } end
local keyed = Rows.keyedList(list)

local cases = {}
for i, r in ipairs(read) do
  local row = Rows.buildRow(keyed[i], nil, nil)
  cases[#cases + 1] = { kind = "row", path = r.path, char = r.char or "", mods = r.mods,
    expect = { key = keyed[i].key, title = row.title, subtitle = row.subTitle, filterText = row.filterText,
      keywords = row.keywords } }
end

-- The order an open shows after runs, newest first, and the remembered list after them.
local function orderCase(name, touches, limit)
  stored = {}
  local rec = Recency.new({ settingsKey = "case", limit = limit })
  local touchedKeys = {}
  for _, i in ipairs(touches) do
    rec.touch(keyed[i].key)
    touchedKeys[#touchedKeys + 1] = keyed[i].key
  end
  local order = {}
  for j, k in ipairs(rec.order(keyed, function(x) return x.key end)) do order[j] = k.key end
  cases[#cases + 1] = { kind = "order", name = name, touches = touchedKeys, limit = limit or 0,
    expect = { order = order, recent = stored.case or {} } }
end
orderCase("nothing run", {})
orderCase("one run", { 6 })
orderCase("runs newest first", { 2, 9, 12 })
orderCase("a run again moves to the front", { 2, 9, 2 })
orderCase("the second of two duplicates", { 11 })
orderCase("a limit drops the oldest", { 1, 2, 3, 4 }, 3)

for _, bundle in ipairs({ "com.apple.Safari", "dev.herdr.app", "a/b..c", "noBundle:4242", "caf\u{E9}.app", "x y_z-1" }) do
  local name = Rows.encodeBundleId(bundle)
  cases[#cases + 1] = { kind = "file", bundle = bundle, expect = { name = name, back = Rows.decodeBundleId(name) } }
end

local function encode(v)
  local t = type(v)
  if t == "boolean" then return tostring(v) end
  if t == "number" then return string.format("%d", v) end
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
  for _, k in ipairs(keys) do parts[#parts + 1] = '"' .. k .. '": ' .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local lines = {}
for i, c in ipairs(cases) do lines[i] = "    " .. encode(c) end
local out = '{\n  "kind": "menusearch.rows",\n  "about": "Menu Search rows, keys, the order runs give and bundle file names, recorded from plugins/menusearch/rows.lua and lib/recency.lua by test/menusearch-record.lua, docs/DESIGN-APP-MENU-SEARCH.md.",\n  "vocabulary": ' ..
  encode(kbd.vocabulary()) .. ',\n  "cases": [\n' .. table.concat(lines, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/menusearch"')
local f = assert(io.open(here .. "fixtures/menusearch/rows.json", "wb"))
f:write(out)
f:close()
print("menusearch, recorded " .. #cases .. " case(s)")
