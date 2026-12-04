-- The Emoji picker's pure half, step 6.6a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-EMOJI.md.
--
-- Everything here takes plain values and answers plain values, no hs, no file and no clock, so
-- test/emoji-record.lua can record what it answers and Olm.app's port, app/Plugins/Emoji/Model.swift,
-- is held to the same answers. providers/hammerspoon.lua keeps the dataset's load, the settings and
-- the paste, and calls these. The reasons behind each rule are in AGENTS.md beside this file.

local M = {}

-- How many of the most used glyphs lead the empty field.
M.RECENTS_MAX = 12
-- The pick memory's decay a pick and the score under which an entry is dropped, see AGENTS.md under
-- Recents. A glyph picked constantly converges to 1 / (1 - DECAY).
M.DECAY = 0.9
M.PRUNE_FLOOR = 0.05

-- An emoji's shortcode aliases, each a further name of the row. A symbol has none, its a field is a
-- synonym line or its category, which stay keywords.
function M.aliases(entry)
  local out = {}
  if entry.t ~= "e" then return out end
  for alias in (entry.a or ""):gmatch("%S+") do out[#out + 1] = alias end
  return out
end

-- The words the generator folded into k after the name and, for an emoji, after its aliases, as comma
-- separated phrases, an ampersand joining its neighbours into one, a word repeated kept once.
function M.keywords(entry)
  local k = entry.k or ""
  local name = (entry.n or ""):lower() .. " "
  if k:sub(1, #name) == name then k = k:sub(#name + 1) end
  if entry.t == "e" and entry.a and entry.a ~= "" then
    local aliases = entry.a:lower() .. " "
    if k:sub(1, #aliases) == aliases then k = k:sub(#aliases + 1) end
  end
  local phrases, join = {}, false
  for w in k:gmatch("%S+") do
    if w == "&" and #phrases > 0 then
      phrases[#phrases] = phrases[#phrases] .. " &"
      join = true
    elseif join then
      phrases[#phrases] = phrases[#phrases] .. " " .. w
      join = false
    else
      phrases[#phrases + 1] = w
    end
  end
  local out, seen = {}, {}
  for _, ph in ipairs(phrases) do
    if not seen[ph] then
      seen[ph] = true
      out[#out + 1] = ph
    end
  end
  return table.concat(out, ", ")
end

-- One entry to a row, the glyph its icon and its item, every emoji tier zero and every symbol one.
function M.row(entry)
  return {
    title = entry.n,
    subTitle = entry.a,
    names = M.aliases(entry),
    keywords = M.keywords(entry),
    tier = entry.t == "e" and 0 or 1,
    icon = { emoji = entry.e },
    item = entry.e,
  }
end

-- An entry's score decayed to the tick now.
local function decayed(rec, n)
  return (rec.v or 0) * (M.DECAY ^ (n - (rec.k or 0)))
end

-- The remembered glyphs that lead the empty field, the highest decayed score first and the later pick
-- breaking a tie, at most RECENTS_MAX, a glyph has(glyph) does not know skipped. mem is
-- { n = tick, g = { [glyph] = { v = score, k = tick } } }.
function M.recent(mem, has)
  local n = mem.n or 0
  local ranked = {}
  for glyph, rec in pairs(mem.g or {}) do
    if has(glyph) then
      ranked[#ranked + 1] = { glyph = glyph, eff = decayed(rec, n), k = rec.k or 0 }
    end
  end
  table.sort(ranked, function(x, y)
    if x.eff ~= y.eff then return x.eff > y.eff end
    if x.k ~= y.k then return x.k > y.k end
    return x.glyph < y.glyph
  end)
  local out = {}
  for i = 1, math.min(M.RECENTS_MAX, #ranked) do out[#out + 1] = ranked[i].glyph end
  return out
end

-- A pick into the memory, changed in place and answered: the tick moves on, the picked glyph decays
-- to it and gains one, and any other glyph whose decayed score fell under PRUNE_FLOOR is dropped.
function M.promote(mem, glyph)
  if not glyph or glyph == "" then return mem end
  mem.g = mem.g or {}
  local n = (mem.n or 0) + 1
  mem.n = n
  local rec = mem.g[glyph]
  if rec then
    rec.v = decayed(rec, n) + 1
  else
    rec = { v = 1 }
    mem.g[glyph] = rec
  end
  rec.k = n
  for g, r in pairs(mem.g) do
    if g ~= glyph and decayed(r, n) < M.PRUNE_FLOOR then mem.g[g] = nil end
  end
  return mem
end

-- The resting order, the recents first and then every other entry in the dataset's order, as glyphs.
function M.order(data, mem)
  local byGlyph = {}
  for _, e in ipairs(data) do byGlyph[e.e] = true end
  local out, seen = {}, {}
  for _, glyph in ipairs(M.recent(mem, function(g) return byGlyph[g] == true end)) do
    out[#out + 1] = glyph
    seen[glyph] = true
  end
  for _, e in ipairs(data) do
    if not seen[e.e] then out[#out + 1] = e.e end
  end
  return out
end

-- FNV-1a over every entry's five fields, the unit separator between fields and the record separator
-- after each entry, as eight hex digits, which the app's reader of data.lua has to match.
function M.digest(data)
  local h = 0x811c9dc5
  local function feed(s)
    for i = 1, #s do h = ((h ~ s:byte(i)) * 0x01000193) & 0xffffffff end
  end
  for _, e in ipairs(data) do
    feed(e.e or "") feed("\31") feed(e.n or "") feed("\31") feed(e.a or "") feed("\31")
    feed(e.k or "") feed("\31") feed(e.t or "") feed("\30")
  end
  return string.format("%08x", h)
end

return M
