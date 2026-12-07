-- Records test/fixtures/obsidian/model.json from plugins/obsidian/model.lua, the Obsidian list's pure
-- half, docs/DESIGN-APP-OBSIDIAN.md. Each case is plain values in and what the Lua answered out,
-- wrapped as { value } or { none = true } so an answer of nothing is recorded too. Every vault, path
-- and id is invented. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/obsidian-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/obsidian/model.lua"))()
local calls = assert(loadfile(here .. "obsidian-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

-- The vaults.
local HOME = "/Users/sam"
local registry = { vaults = {
  aa11 = { path = HOME .. "/Notes/Garden", ts = 1 },
  bb22 = { path = HOME .. "/Work/Ledger", open = true },
  cc33 = { path = HOME .. "/Gone/Old" },
  dd44 = { path = HOME .. "/Archive/Garden" },
  ee55 = { path = HOME .. "/Odd" , open = "yes" },
  ff66 = "not a table",
  gg77 = { path = 42 },
} }
local dirs = { [HOME .. "/Notes/Garden"] = true, [HOME .. "/Work/Ledger"] = true, [HOME .. "/Archive/Garden"] = true,
  [HOME .. "/Odd"] = true }
local apps = {
  [HOME .. "/Notes/Garden"] = { userIgnoreFilters = { "Templates/", "/^tmp.*/", "Archive", 7 } },
  [HOME .. "/Work/Ledger"] = { userIgnoreFilters = "not a list" },
}
add("vaults", "four that exist, the open one first, two of one name by id", { registry = registry, apps = apps, dirs = dirs })
add("vaults", "no registry", { dirs = {} })
add("vaults", "a registry with no vaults table", { registry = { other = 1 }, dirs = {} })
add("vaults", "every folder gone", { registry = registry, apps = apps, dirs = {} })

-- Excluded paths and the walk.
for _, c in ipairs({
  { "Templates/daily.md", { "Templates/" } }, { "Templatesque.md", { "Templates/" } }, { "Archive/x.md", { "Templates/", "Archive" } },
  { "Archived.md", { "Archive" } }, { "a.md", {} }, { "a.md", nil }, { "", { "" } },
}) do add("ignored", string.format("%q under %d prefix(es)", c[1], #(c[2] or {})), { rel = c[1], prefixes = c[2] }) end
for _, e in ipairs({ ".obsidian", ".trash", ".DS_Store", "Daily", "note.md", "", "_drafts" }) do
  add("walks", string.format("%q", e), { entry = e })
end

local garden = { id = "aa11", path = HOME .. "/Notes/Garden", name = "Garden", ignore = { "Templates/", "Archive" } }
local ledger = { id = "bb22", path = HOME .. "/Work/Ledger", name = "Ledger", ignore = {} }
for _, c in ipairs({ "Inbox.md", "Projects/Fence.md", "Projects/2026/Q4 plan.md", "Templates/daily.md", "Archive.md",
  "photo.png", "README.MD", "notes.md.bak", ".md", "Café ☕.md" }) do
  add("note", string.format("%q", c), { vaults = { garden }, rel = c, mtime = 1000 })
end
add("note", "no time", { vaults = { garden }, rel = "Inbox.md" })

-- The resting order.
local notes = {
  { v = 1, rel = "Inbox.md", mtime = 500 },
  { v = 1, rel = "Projects/Fence.md", mtime = 900 },
  { v = 1, rel = "Templates/daily.md", mtime = 2000 },
  { v = 1, rel = "Projects/Gate.md", mtime = 900 },
  { v = 2, rel = "Inbox.md", mtime = 500 },
  { v = 2, rel = "Budget/2026.md", mtime = 1500 },
  { v = 1, rel = "Archive/old.md", mtime = 3000 },
  { v = 1, rel = "image.png", mtime = 9999 },
}
add("resting", "one vault, nothing remembered", { vaults = { garden }, notes = { notes[1], notes[2], notes[3], notes[4], notes[7] } })
add("resting", "two vaults, nothing remembered", { vaults = { garden, ledger }, notes = notes })
add("resting", "two vaults, three remembered", { vaults = { garden, ledger }, notes = notes,
  ranks = { ["bb22/Inbox.md"] = 1, ["aa11/Templates/daily.md"] = 2, ["aa11/Inbox.md"] = 3, ["zz/none.md"] = 4 } })
add("resting", "one remembered", { vaults = { garden }, notes = { notes[1], notes[2] }, ranks = { ["aa11/Projects/Fence.md"] = 1 } })
add("resting", "no notes", { vaults = { garden }, notes = {} })

-- The rows for a query.
for _, q in ipairs({ "", "   ", "fence", "  Q4 plan ", "a \"quoted\" word" }) do
  add("rows", string.format("%q, two vaults", q), { query = q, vaults = { ledger, garden }, notes = notes, ranks = { ["aa11/Inbox.md"] = 1 } })
end
add("rows", "no vault, empty", { query = "", vaults = {} })
add("rows", "no vault, typed", { query = "fence", vaults = {} })
add("rows", "nothing typed", { vaults = { garden }, notes = { notes[1] } })

-- The URLs.
for _, t in ipairs({ "plain", "two words", "Projects/2026/Q4 plan", "Café ☕", "a&b=c?d#e", "-._~", "" }) do
  add("enc", string.format("%q", t), { text = t })
end
add("url", "a note", { item = { open = { vault = "aa11", rel = "Projects/Fence.md", key = "aa11/Projects/Fence.md" } }, vaults = { garden } })
add("url", "a note in a folder with spaces", { item = { open = { vault = "aa11", rel = "Projects/2026/Q4 plan.md", key = "k" } }, vaults = { garden } })
add("url", "a new note", { item = { new = "Fence repair" }, vaults = { ledger, garden } })
add("url", "a search", { item = { search = "gate & hinge" }, vaults = { ledger, garden } })
add("url", "a new note with no vault", { item = { new = "x" }, vaults = {} })
add("url", "nothing", { vaults = { garden } })
add("url", "an item of nothing it knows", { item = { other = 1 }, vaults = { garden } })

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
local doc = '{\n  "kind": "obsidian.model",\n  "about": "The Obsidian list pure half, the vaults, the notes, the rows and the URLs, recorded from plugins/obsidian/model.lua by test/obsidian-record.lua, docs/DESIGN-APP-OBSIDIAN.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/obsidian"')
local f = assert(io.open(here .. "fixtures/obsidian/model.json", "wb"))
f:write(doc)
f:close()
print("obsidian, recorded " .. #cases .. " case(s)")
