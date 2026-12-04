-- Records test/fixtures/emoji/model.json from plugins/emoji/model.lua, the Emoji picker's pure half,
-- docs/DESIGN-APP-EMOJI.md, the way test/clipboard-record.lua records the clipboard's. Each case is
-- plain values in and what the Lua answered out: the rows of a spread of entries, keyword phrases, the
-- pick memory over sequences of picks, the resting order, the dataset's count and digest, and lines
-- in data.lua's shape read by Lua's own loader, escapes included, which the app's reader has to match.
-- Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/emoji-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/emoji/model.lua"))()
local data = assert(loadfile(here .. "../plugins/emoji/data.lua"))()

local cases = {}
local function add(c) cases[#cases + 1] = c end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

-- Rows, the first forty entries, every hundred and fiftieth after, the last, and every entry whose
-- name carries an ampersand, a colon or an apostrophe.
local picked, seen = {}, {}
local function pick(i)
  if data[i] and not seen[i] then
    seen[i] = true
    picked[#picked + 1] = i
  end
end
for i = 1, 40 do pick(i) end
for i = 41, #data, 150 do pick(i) end
pick(#data)
for i, e in ipairs(data) do
  if e.n:find("[&:’']") and #picked < 260 then pick(i) end
end
table.sort(picked)
for _, i in ipairs(picked) do
  add({ kind = "row", name = data[i].n, entry = data[i], expect = M.row(data[i]) })
end

-- Keywords over entries written for the rules.
for _, e in ipairs({
  { name = "emoji, name and aliases taken off", entry = { e = "x", n = "Grinning Face", a = "grinning big", k = "grinning face grinning big smile happy smileys & emotion", t = "e" } },
  { name = "symbol keeps its synonym line", entry = { e = "x", n = "euro sign", a = "euro money", k = "euro sign euro money currency symbols", t = "s" } },
  { name = "a name k does not start with", entry = { e = "x", n = "odd", a = "", k = "other words here", t = "e" } },
  { name = "a repeated word kept once", entry = { e = "x", n = "a", a = "", k = "a food food & drink food", t = "e" } },
  { name = "a leading ampersand", entry = { e = "x", n = "a", a = "", k = "a & b c", t = "s" } },
  { name = "a trailing ampersand", entry = { e = "x", n = "a", a = "", k = "a b &", t = "s" } },
  { name = "two ampersands", entry = { e = "x", n = "a", a = "", k = "a b & c & d", t = "s" } },
  { name = "nothing after the name", entry = { e = "x", n = "a", a = "", k = "a", t = "e" } },
  { name = "no k", entry = { e = "x", n = "a", t = "e" } },
  { name = "aliases on a symbol stay keywords", entry = { e = "x", n = "a", a = "b c", k = "a b c d", t = "s" } },
}) do
  add({ kind = "keywords", name = e.name, entry = e.entry, expect = { keywords = M.keywords(e.entry), names = M.aliases(e.entry) } })
end

-- The pick memory over sequences of picks, each step answering the memory and the recents. known is
-- the glyphs the dataset holds, so a remembered glyph it no longer carries is skipped.
local function memCase(name, start, picks, known)
  local mem = copy(start)
  local set = {}
  for _, g in ipairs(known) do set[g] = true end
  local steps = {}
  for _, g in ipairs(picks) do
    M.promote(mem, g)
    steps[#steps + 1] = { mem = copy(mem), recent = M.recent(mem, function(x) return set[x] == true end) }
  end
  add({ kind = "memory", name = name, start = start, picks = picks, known = known, expect = steps })
end
local abc = { "😀", "😂", "👍", "🎉", "❤️", "🔥", "✅", "→", "€", "⌘", "🙂", "🙃", "😉", "😊" }
memCase("first picks", { n = 0, g = {} }, { "😀", "😂", "😀", "👍" }, abc)
memCase("a stale favourite overtaken",
  { n = 3, g = { ["🔥"] = { v = 9.5, k = 3 } } },
  { "✅", "✅", "✅", "✅", "✅", "✅", "✅", "✅", "✅", "✅", "✅", "✅" }, abc)
memCase("pruned under the floor",
  { n = 10, g = { ["→"] = { v = 0.06, k = 10 }, ["€"] = { v = 2, k = 9 } } },
  { "⌘", "⌘", "⌘" }, abc)
memCase("more than twelve, ties to the later pick", { n = 0, g = {} }, abc, abc)
memCase("a glyph the dataset dropped", { n = 2, g = { ["🦖"] = { v = 5, k = 2 }, ["😀"] = { v = 1, k = 1 } } }, { "😂" }, abc)
memCase("an empty pick changes nothing", { n = 1, g = { ["😀"] = { v = 1, k = 1 } } }, { "" }, abc)
memCase("a memory with no tick", { g = { ["😀"] = { v = 1 } } }, { "😂" }, abc)

-- The resting order, recents first and then the dataset with them removed.
local small = {}
for i = 1, 6 do small[i] = data[i] end
for _, c in ipairs({
  { name = "no memory", mem = { n = 0, g = {} } },
  { name = "two recents", mem = { n = 4, g = { [data[5].e] = { v = 3, k = 4 }, [data[2].e] = { v = 1, k = 2 } } } },
  { name = "a recent outside the data", mem = { n = 1, g = { ["🦖"] = { v = 1, k = 1 } } } },
}) do
  add({ kind = "order", name = c.name, data = small, mem = c.mem, expect = M.order(small, c.mem) })
end

-- The dataset as Lua reads it, its count and digest, which the app's reader of the same file meets.
add({ kind = "dataset", name = "plugins/emoji/data.lua", path = "plugins/emoji/data.lua",
  expect = { count = #data, digest = M.digest(data), first = data[1], last = data[#data] } })

-- Lines in data.lua's shape read by Lua's own loader, the escapes %q writes included.
local function q(s) return string.format("%q", s) end
for _, c in ipairs({
  { name = "plain", fields = { "😀", "grinning face", "grinning", "grinning face grinning", "e" } },
  { name = "a quote and a backslash", fields = { "\"", "quotation mark \\ reverse solidus", "", "quotation mark", "s" } },
  { name = "a control byte", fields = { "x", "bell\7here", "", "bell", "s" } },
  { name = "a digit after an escape", fields = { "x", "tab\t1", "", "tab", "s" } },
  { name = "an apostrophe and a curly one", fields = { "x", "it's ’ok’", "", "it's", "s" } },
}) do
  local f = c.fields
  local text = "return {\n{e=" .. q(f[1]) .. ",n=" .. q(f[2]) .. ",a=" .. q(f[3]) .. ",k=" .. q(f[4]) ..
    ",t=" .. q(f[5]) .. "},\n}\n"
  local read = assert(load(text))()
  add({ kind = "reader", name = c.name, text = text, expect = read })
end
add({ kind = "reader", name = "a line that is not an entry", text = "return {\n{e=\"a\",n=\"b\",a=\"\",k=\"b\",t=\"e\"},\nnonsense\n}\n",
  expect = { { e = "a", n = "b", a = "", k = "b", t = "e" } }, skipped = 1 })

-- The JSON writer, sorted keys so a rerun diffs only on a real change.
local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2 ^ 53 then return string.format("%d", v) end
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
local doc = '{\n  "kind": "emoji.model",\n  "about": "Emoji rows, keywords, the pick memory, the resting order, the dataset count and digest and data.lua lines as Lua reads them, recorded from plugins/emoji/model.lua by test/emoji-record.lua, docs/DESIGN-APP-EMOJI.md.",\n  "cases": [\n' ..
  table.concat(out, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/emoji"')
local f = assert(io.open(here .. "fixtures/emoji/model.json", "wb"))
f:write(doc)
f:close()
print("emoji, recorded " .. #cases .. " case(s)")
