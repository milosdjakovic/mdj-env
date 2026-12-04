-- Records test/fixtures/textcase/model.json from plugins/textcase/transforms.lua and
-- plugins/textcase/model.lua, the Text Case list's pure half, docs/DESIGN-APP-TEXT-CASE.md. Each case
-- is plain values in and what the Lua answered out: every transform over a spread of texts, ASCII,
-- identifiers, prose, whitespace and non ASCII, the preview's folding and its cut at a character's
-- start, the rows with and without a selection, in a reordered catalog too, and the sample rows.
-- Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/textcase-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local transforms = assert(loadfile(here .. "../plugins/textcase/transforms.lua"))()
local M = assert(loadfile(here .. "../plugins/textcase/model.lua"))()

local cases = {}
local function add(c) cases[#cases + 1] = c end

local texts = {
  "hello world", "Hello World", "fooBar", "FooBarBaz", "XMLParser", "HTTPServerError", "utf8Encoding",
  "iPhone", "ABC", "A", "x", "ABc", "aBC", "a1b2 C3d", "snake_case_name", "kebab-case-name",
  "CONSTANT_CASE", "dot.case.name", "__private__", "--flag-name", "a_B_c", "one-two_three four.five",
  "path/to/some_file.txt", "  leading and trailing  ", "multi\nline\ttext\r\nend",
  "Hello, world! How are you?", "already Title Case. And a second, sentence!", "café au lait",
  "Ünïcödé façade", "émoji 😀 mixed CamelCase", "naïveApproach", "日本語 text", "123 456", "!!!",
  "", "   ", "\t\n",
  string.rep("abcdefghij ", 12),
  string.rep("a", 78) .. "éèêë and more after the cut",
  string.rep("a", 77) .. "😀😀 after",
  string.rep("word ", 16),
}
for _, text in ipairs(texts) do
  local results = {}
  for _, t in ipairs(transforms) do results[t.id] = t.fn(text) end
  add({ kind = "transforms", text = text, expect = results })
end
for _, text in ipairs(texts) do
  add({ kind = "preview", text = text, expect = M.preview(text) })
end
for _, text in ipairs({ "hello world", "fooBar baz", "", "  ", "café XMLParser", string.rep("long Text ", 12) }) do
  add({ kind = "rows", text = text, expect = M.rows(text, transforms) })
end
local reordered = { transforms[9], transforms[3], transforms[1] }
for i, t in ipairs(transforms) do if i ~= 9 and i ~= 3 and i ~= 1 then reordered[#reordered + 1] = t end end
local order = {}
for i, t in ipairs(reordered) do order[i] = t.id end
add({ kind = "rows", name = "reordered", text = "Some Selected text", order = order,
      expect = M.rows("Some Selected text", reordered) })
add({ kind = "sample", expect = M.sampleRows(transforms) })
add({ kind = "sample", name = "reordered", order = order, expect = M.sampleRows(reordered) })
add({ kind = "catalog", expect = (function()
  local out = {}
  for i, t in ipairs(transforms) do out[i] = { id = t.id, name = t.name } end
  return out
end)() })
add({ kind = "constants", expect = { sample = M.SAMPLE, detail = M.DETAIL, detailNoSelection = M.DETAIL_NO_SELECTION,
  previewMax = M.PREVIEW_MAX } })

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
local doc = '{\n  "kind": "textcase.model",\n  "about": "Every Text Case transform over a spread of texts, the preview, the rows and the sample rows, recorded from plugins/textcase/transforms.lua and model.lua by test/textcase-record.lua, docs/DESIGN-APP-TEXT-CASE.md.",\n  "cases": [\n' ..
  table.concat(out, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/textcase"')
local f = assert(io.open(here .. "fixtures/textcase/model.json", "wb"))
f:write(doc)
f:close()
print("textcase, recorded " .. #cases .. " case(s)")
