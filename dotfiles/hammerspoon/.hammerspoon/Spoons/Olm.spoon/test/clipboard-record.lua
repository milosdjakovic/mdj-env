-- theme-exempt, clipboard text that happens to be a colour, recorded as data and never drawn
-- Records test/fixtures/clipboard/model.json from plugins/clipboard/model.lua, the pure half of
-- Clipboard History, docs/DESIGN-APP-CLIPBOARD.md, the way test/workspaces-record.lua records
-- Workspaces'. Each case is plain values in and what the Lua answered out, the labels, the entries
-- the readers make, the dedupe key, every change the store makes to its list, the kind words, the
-- rows, the Manage History page and the colour literals, so Olm.app's port is held to the very
-- answers Hammerspoon's list gives. The clock is fixed and a date is formatted as @ and its
-- seconds, so the file reads the same in every time zone. Rerun after a change made on purpose,
-- and read every changed case.
--
-- "$OLM_LUA" test/clipboard-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/clipboard/model.lua"))()

local NOW = 1796400000
local function stamp(ts) return "@" .. ts end

local cases = {}
local function add(c) cases[#cases + 1] = c end

local function deep(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deep(x) end
  return out
end

-- Text helpers.
local lines = {
  { "plain", "hello world", 100 },
  { "whitespace runs and ends", "  two\n\nlines\tand  tabs  ", 100 },
  { "cut ascii", "abcdefghijklmnopqrstuvwxyz", 10 },
  { "exactly n", "abcdefghij", 10 },
  { "cut inside a two byte letter", "ééééééé", 6 },
  { "cut inside a four byte emoji", "ab😀😀😀", 6 },
  { "cut after a whole emoji", "ab😀😀😀", 7 },
  { "only whitespace", " \n\t ", 10 },
  { "empty", "", 10 },
  { "a long path", "/Users/someone/Library/Application Support/Some App/very/deep/folder/file name.txt", 40 },
}
for _, l in ipairs(lines) do add({ kind = "oneLine", name = l[1], text = l[2], n = l[3], expect = M.oneLine(l[2], l[3]) }) end

for _, p in ipairs({ "/a/b/c.txt", "/a/b/folder/", "plain", "/x/.hidden", "/x/archive.tar.GZ", "/x/no-ext", "/x/a.b.c", "/" }) do
  add({ kind = "path", name = p, path = p, expect = { basename = M.basename(p), ext = M.fileExt(p) } })
end

for _, d in ipairs({ 0, 1, 59, 60, 61, 3599, 3600, 3661, 86399, 86400, 90000, 864000, -5 }) do
  add({ kind = "age", name = tostring(d), ts = NOW - d, now = NOW,
    expect = { text = M.relTime(NOW - d, NOW), changes = M.relTimeChanges(NOW - d, NOW) } })
end
add({ kind = "age", name = "no time", now = NOW, expect = { text = M.relTime(nil, NOW), changes = M.relTimeChanges(nil, NOW) } })

for _, n in ipairs({ 0, 1023, 1024, 1536, 1048575, 1048576, 5 * 1048576 + 1234 }) do
  add({ kind = "size", name = tostring(n), n = n, expect = M.humanSize(n) })
end
add({ kind = "size", name = "none", expect = M.humanSize(nil) })

-- Entries, as the readers make them.
local texts = {
  { "a word", "hello" },
  { "a bare https address", "https://example.com/a?b=c" },
  { "an address padded", "  http://localhost:3000/x \n" },
  { "an address in a sentence", "see https://example.com now" },
  { "a scheme alone", "https://" },
  { "ftp stays text", "ftp://example.com" },
  { "whitespace only", "  \n\t" },
  { "multibyte", "Привет, мир 😀" },
  { "a long paragraph", string.rep("lorem ipsum dolor sit amet ", 8) },
  { "lines", "first line\nsecond line\n\nthird" },
}
for _, t in ipairs(texts) do
  add({ kind = "readText", name = t[1], text = t[2], now = NOW, expect = M.readText(t[2], NOW) })
end
add({ kind = "readText", name = "nothing", now = NOW, expect = M.readText(nil, NOW) })
add({ kind = "textEntry", name = "an address stays text", text = "https://example.com", now = NOW, expect = M.textEntry("https://example.com", NOW) })
add({ kind = "urlEntry", name = "an address", text = "https://example.com/" .. string.rep("x", 120), now = NOW,
  expect = M.urlEntry("https://example.com/" .. string.rep("x", 120), NOW) })
add({ kind = "urlEntry", name = "empty", text = "", now = NOW, expect = M.urlEntry("", NOW) })
local pathSets = {
  { "one file", { "/Users/someone/Documents/report.pdf" } },
  { "three files", { "/a/one.txt", "/a/two.txt", "/b/three.txt" } },
  { "a folder", { "/Users/someone/Projects" } },
  { "none", {} },
}
for _, p in ipairs(pathSets) do
  add({ kind = "fileEntry", name = p[1], paths = p[2], now = NOW, expect = M.fileEntry(p[2], NOW) })
end
for _, i in ipairs({ { "sized", 1537.6, 634.2 }, { "named", 800, 600, "Screen Shot 2026-12-04 at 10.00.00.png" }, { "empty", 0, 0 } }) do
  add({ kind = "imageEntry", name = i[1], w = i[2], h = i[3], imageName = i[4], now = NOW,
    expect = M.imageEntry(i[2], i[3], i[4], NOW) })
end
add({ kind = "appendText", name = "newline", old = "one", piece = "two", sep = "\n", expect = M.appendText("one", "two", "\n") })
add({ kind = "appendText", name = "no separator given", old = "one", piece = "two", expect = M.appendText("one", "two", nil) })
add({ kind = "appendText", name = "a space", old = "a", piece = "b", sep = " ", expect = M.appendText("a", "b", " ") })

-- A history, newest first, as it would be read from history.json.
local function text(s, ts, extra)
  local e = M.textEntry(s, ts)
  for k, v in pairs(extra or {}) do e[k] = v end
  e._key = M.key(e)
  return e
end
local function url(s, ts)
  local e = M.urlEntry(s, ts)
  e._key = M.key(e)
  return e
end
local function image(n, ts, w, h)
  local e = M.imageEntry(w, h, nil, ts)
  e.full = "/data/img-" .. n .. ".png"
  e.thumb = "/data/thumbs/thumb-" .. n .. ".png"
  e.prev = "/data/prev-" .. n .. ".png"
  e.size = w * h
  return e
end
local function files(paths, ts, stored)
  local e = M.fileEntry(paths, ts)
  e._paths = nil
  e.files = {}
  for i, p in ipairs(paths) do
    e.files[i] = { path = p, size = 100 * i, stored = stored and stored[i] and ("/data/files/id" .. i .. "/" .. M.basename(p)) or nil }
  end
  e.size = 100
  e._key = M.key(e)
  return e
end
local history = {
  text("#ff8800", NOW - 30, { sourceApp = "com.apple.Safari" }),
  url("https://example.com/docs", NOW - 120),
  image(1, NOW - 600, 1200, 800),
  files({ "/Users/someone/Documents/report.pdf" }, NOW - 3000, { true }),
  text("rgba(10, 20, 30, 0.5)", NOW - 4000),
  files({ "/a/one.txt", "/a/missing.txt", "/b/three.txt" }, NOW - 7200, { true }),
  text("the quick brown fox\njumps over the lazy dog", NOW - 40000),
  text("hsl(210, 50%, 40%)", NOW - 90000),
  image(2, NOW - 200000, 64, 64),
  text("ancient", nil),
  text("a week and a bit old", NOW - 8 * 86400),
  url("http://localhost:8080/", NOW - 9 * 86400),
}

for _, e in ipairs(history) do
  add({ kind = "key", name = e.title, entry = e, expect = M.key(e) or false })
end
add({ kind = "key", name = "raw file entry", entry = M.fileEntry({ "/a/x", "/a/y" }, NOW), expect = M.key(M.fileEntry({ "/a/x", "/a/y" }, NOW)) })

-- Every change the store makes to its list. A step names an entry by its place in the list as it
-- stands, and the step hands the model a copy, as a chooser does.
local function storeCase(name, start, steps)
  local list = deep(start)
  local answers = {}
  for i, s in ipairs(steps) do
    local a = {}
    if s.op == "add" then
      local stored, new = M.add(list, deep(s.entry))
      a = { title = stored.title, new = new }
    elseif s.op == "moveToFront" then
      a = { moved = M.moveToFront(list, deep(s.entry or list[s.at]), s.now) }
    elseif s.op == "replaceText" then
      local h, dropped = M.replaceText(list, deep(s.entry or list[s.at]), M.textEntry(s.text, s.now))
      local titles = {}
      for j, d in ipairs(dropped) do titles[j] = d.title end
      a = { title = h and h.title or false, dropped = titles }
    elseif s.op == "removeWhere" then
      local removed = M.removeWhere(list, M.prunePredicate(s.item, NOW))
      local titles = {}
      for j, d in ipairs(removed) do titles[j] = d.title end
      a = { removed = titles }
    elseif s.op == "reapCount" then
      local removed = M.reapCount(list, s.max)
      local titles = {}
      for j, d in ipairs(removed) do titles[j] = d.title end
      a = { removed = titles }
    elseif s.op == "dedupe" then
      local removed = M.dedupe(list)
      local titles = {}
      for j, d in ipairs(removed) do titles[j] = d.title end
      a = { removed = titles }
    end
    answers[i] = a
  end
  add({ kind = "store", name = name, now = NOW, start = start, steps = steps, expect = { answers = answers, list = list } })
end

local small = { history[1], history[2], history[3], history[4] }
storeCase("a new text goes first", small, { { op = "add", entry = M.textEntry("brand new", NOW) } })
storeCase("a copy of an older text moves it up with the new time and keeps its source", small,
  { { op = "add", entry = M.textEntry("#ff8800", NOW + 5) } })
storeCase("an address copied again moves up", small, { { op = "add", entry = M.urlEntry("https://example.com/docs", NOW + 9) } })
storeCase("the same file copied again moves up", small,
  { { op = "add", entry = M.fileEntry({ "/Users/someone/Documents/report.pdf" }, NOW + 3) } })
storeCase("an image is never deduped", small, { { op = "add", entry = (function()
  local e = M.imageEntry(1200, 800, nil, NOW + 1)
  e.full = "/data/img-1.png"
  return e
end)() } })
storeCase("a pasted entry moves to the front", small, { { op = "moveToFront", at = 3, now = NOW + 60 } })
storeCase("an entry no longer there does not move", small, { { op = "moveToFront", entry = M.textEntry("gone", NOW), now = NOW + 60 } })
storeCase("an image matched by its full path", small, { { op = "moveToFront", entry = { kind = "image", full = "/data/img-1.png" }, now = NOW + 7 } })
storeCase("growing the newest entry", small, { { op = "replaceText", at = 1, text = "#ff8800\nmore", now = NOW + 2 } })
storeCase("growing an address demotes it to text", small, { { op = "replaceText", at = 2, text = "https://example.com/docs\nnote", now = NOW + 2 } })
storeCase("growing into a copy of an older entry drops the older", {
  text("abc", NOW - 1), text("ab", NOW - 2), text("abc\nd", NOW - 3),
}, { { op = "replaceText", at = 1, text = "abc\nd", now = NOW } })
storeCase("growing an entry not there", small, { { op = "replaceText", entry = M.textEntry("gone", NOW), text = "x", now = NOW } })
for _, item in ipairs({
  { side = "recent", secs = 3600 }, { side = "older", secs = 86400 }, { side = "newest", count = 3 },
  { side = "trim", count = 5 }, { side = "all" }, { side = "recent", secs = 60 },
}) do
  storeCase("remove " .. item.side .. " " .. tostring(item.secs or item.count or ""), history, { { op = "removeWhere", item = item } })
end
storeCase("count keeps the newest", history, { { op = "reapCount", max = 5 } })
storeCase("count under the cap", small, { { op = "reapCount", max = 10 } })
storeCase("loading collapses older copies and recomputes keys", {
  text("dup", NOW - 1), text("other", NOW - 2), (function() local e = text("dup", NOW - 3); e._key = "stale"; return e end)(),
  image(5, NOW - 4, 10, 10), image(5, NOW - 5, 10, 10), (function() local e = text("x", NOW - 6); e._key = nil; return e end)(),
}, { { op = "dedupe" } })
storeCase("a run of copies and pastes", small, {
  { op = "add", entry = M.textEntry("one", NOW + 1) },
  { op = "add", entry = M.textEntry("two", NOW + 2) },
  { op = "add", entry = M.textEntry("one", NOW + 3) },
  { op = "moveToFront", at = 5, now = NOW + 4 },
  { op = "reapCount", max = 4 },
})

-- The kind words and what is searched.
for _, q in ipairs({ "", "cat", "img cat", "IMG: cat", "file report", "files:", "url", "url ", "link github",
  "txt hello world", "text:x", "image  dogs", "imgcat", "pdf report", "img:", " img cat", "1 2" }) do
  local kind, rest = M.parseQuery(q)
  add({ kind = "query", name = q, query = q, expect = { kind = kind or false, rest = rest,
    search = M.searchText(q, "history"), prune = M.searchText(q, "prune") } })
end

-- Rows.
local function exists(path) return path ~= "/a/missing.txt" end
local existing = { "/Users/someone/Documents/report.pdf", "/a/one.txt", "/b/three.txt" }
for i, e in ipairs(history) do
  add({ kind = "row", name = e.title, entry = e, at = i, count = #history, now = NOW, existing = existing,
    expect = M.row(e, i, #history, NOW, nil, nil, M.fileBadge(e, exists)) })
end
add({ kind = "row", name = "queued third", entry = history[1], at = 1, count = #history, now = NOW, pos = 3,
  existing = existing, expect = M.row(history[1], 1, #history, NOW, 3, nil, nil) })
add({ kind = "row", name = "queued twelfth", entry = history[2], at = 2, count = #history, now = NOW, pos = 12,
  existing = existing, expect = M.row(history[2], 2, #history, NOW, 12, nil, nil) })
add({ kind = "row", name = "the accumulator", entry = history[7], at = 7, count = #history, now = NOW, pieces = 4,
  existing = existing, expect = M.row(history[7], 7, #history, NOW, nil, 4, nil) })
local linked = files({ "/gone/a.txt", "/gone/b.txt" }, NOW - 10, nil)
add({ kind = "row", name = "linked and deleted", entry = linked, at = 1, count = 1, now = NOW, existing = {},
  expect = M.row(linked, 1, 1, NOW, nil, nil, M.fileBadge(linked, function() return false end)) })
local kept = files({ "/k/a.txt" }, NOW - 10, { true })
add({ kind = "row", name = "kept file", entry = kept, at = 1, count = 1, now = NOW, existing = {},
  expect = M.row(kept, 1, 1, NOW, nil, nil, M.fileBadge(kept, function() return false end)) })
local linkedHere = files({ "/k/here.txt" }, NOW - 10, nil)
add({ kind = "row", name = "linked and there", entry = linkedHere, at = 1, count = 1, now = NOW, existing = { "/k/here.txt" },
  expect = M.row(linkedHere, 1, 1, NOW, nil, nil, "Linked") })
add({ kind = "row", name = "an image with no thumbnail", entry = { kind = "image", title = "Image 1x1", ts = NOW }, at = 1, count = 2, now = NOW,
  existing = {}, expect = M.row({ kind = "image", title = "Image 1x1", ts = NOW }, 1, 2, NOW, nil, nil, nil) })

-- Manage History.
local spans = { "", "  ", "1h", "90m", "4d12h", "12h4d", "4d4d", "1w2d3h4m", "3W", "100", "1", "0", "007", "4d1",
  "4d12", "1y", "h", "1h30", "1 h", "abc", "0h", "1h0m", "60m", "25h", "10000d" }
for _, q in ipairs(spans) do
  local value, status = M.parseSpan(q)
  add({ kind = "span", name = q, query = q, expect = { value = value or false, status = status or false,
    label = value and value.secs and M.spanLabel(value.secs) or false } })
end
for _, q in ipairs({ "", "1h", "1d", "1w", "3", "100", "1", "4d1", "nope", "20000d" }) do
  add({ kind = "pruneRows", name = q, query = q, now = NOW, history = history, expect = M.pruneRows(history, q, NOW) })
end
add({ kind = "pruneRows", name = "empty history", query = "", now = NOW, history = {}, expect = M.pruneRows({}, "", NOW) })
local previewItems = {
  { "recent hour", { side = "recent", secs = 3600, span = "1h" } },
  { "older than a day", { side = "older", secs = 86400, span = "1d" } },
  { "newest three", { side = "newest", count = 3, span = "the newest 3 items" } },
  { "all but the newest five", { side = "trim", count = 5, span = "all but the newest 5 items" } },
  { "everything", { side = "all", span = "all of it" } },
  { "nothing in a minute", { side = "recent", secs = 1, span = "0m" } },
  { "a hint", { side = "hint" } },
  { "trim the newest one, ancient kept", { side = "trim", count = 9, span = "all but the newest 9 items" } },
}
for _, p in ipairs(previewItems) do
  local facts, body = M.prunePreview(p[2], history, NOW, stamp)
  add({ kind = "prunePreview", name = p[1], item = p[2], now = NOW, history = history,
    expect = { facts = facts or false, body = body or false } })
end
local many = {}
for i = 1, 40 do many[i] = text("entry " .. i, NOW - i * 10) end
local mf, mb = M.prunePreview({ side = "older", secs = 5, span = "5s" }, many, NOW, stamp)
add({ kind = "prunePreview", name = "past the rows the pane lists", item = { side = "older", secs = 5, span = "5s" }, now = NOW,
  history = many, expect = { facts = mf, body = mb } })
for _, m in ipairs({
  { { side = "all" }, 12, 0 }, { { side = "all" }, 1, 0 }, { { side = "recent", span = "1h" }, 0, 12 },
  { { side = "recent", span = "1h" }, 3, 9 }, { { side = "older", span = "1d" }, 1, 11 },
  { { side = "newest", span = "x" }, 1, 11 }, { { side = "newest", span = "x" }, 3, 9 },
  { { side = "trim", span = "x" }, 7, 5 },
}) do
  add({ kind = "pruneMessage", name = m[1].side .. " " .. m[2], item = m[1], removed = m[2], left = m[3],
    expect = M.pruneMessage(m[1], m[2], m[3]) })
end

-- Colour literals.
for _, c in ipairs({ "#f80", "#F80A", "#ff8800", "#FF880080", "#ff880", "#gg0000", "  #abc  ", "rgb(255, 136, 0)",
  "rgba(255,136,0,0.5)", "rgb(100% 50% 0% / 50%)", "rgb(1 2 3 / 0.25)", "rgb(1, 2)", "rgb(1, 2, x)", "RGB(10,20,30)",
  "hsl(210, 50%, 40%)", "hsla(210deg, 50%, 40%, 0.3)", "hsl(0, 0%, 100%)", "hsl(-30, 100%, 50%)", "hsl(400, 100%, 50%)",
  "rgb(300, -5, 128)", "rgb(1.5.2, 2, 3)", "rgb(1e2, 2, 3)", "hsl(1, 2, 3, 4, 5)", "#ff8800 is orange", "", "rgb()",
  "rgb(10%, 20%, 30%, 40%)", "rgba(0,0,0,0)" }) do
  local col = M.parseColor(c)
  add({ kind = "color", name = c, text = c, expect = { color = col or false, reps = col and M.colorReps(col) or false } })
end

-- The preview pane's facts line.
for _, f in ipairs({
  { "text", { kind = "Text", details = { "12 chars" }, time = "3m ago", marks = {} } },
  { "image", { kind = "Image", details = { "1200 × 800", "1.2 MB" }, time = "1h ago", marks = { "#2 Appended" } } },
  { "empty parts", { kind = "File", details = { "", "x" }, time = "" } },
  { "nothing", {} },
}) do
  add({ kind = "facts", name = f[1], facts = f[2], expect = M.factsText(f[2]) })
end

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
  for _, k in ipairs(keys) do parts[#parts + 1] = '"' .. k .. '": ' .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "clipboard.model",\n  "about": "Clipboard History labels, entries, keys, every change to the history list, the kind words, rows, Manage History and colour literals, recorded from plugins/clipboard/model.lua by test/clipboard-record.lua, docs/DESIGN-APP-CLIPBOARD.md. theme-exempt, the hex values here are clipboard text and colour literals under test, not a tool\'s look.",\n  "now": ' ..
  NOW .. ',\n  "cases": [\n' .. table.concat(out, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/clipboard"')
local f = assert(io.open(here .. "fixtures/clipboard/model.json", "wb"))
f:write(doc)
f:close()
print("clipboard, recorded " .. #cases .. " case(s)")
