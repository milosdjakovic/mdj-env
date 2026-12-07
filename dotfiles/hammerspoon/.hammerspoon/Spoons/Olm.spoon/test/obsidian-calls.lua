-- How a case of test/fixtures/obsidian/model.json calls plugins/obsidian/model.lua, shared by
-- test/obsidian-record.lua, which records the answers, and test/fixtures.lua, which replays them, so
-- the two can never call it two ways. An answer is { value = ... }, or { none = true } where the
-- model answered nothing. olm-fixtures' runObsidianModel is its twin.
--
-- A note names its vault by its place in the case's vaults, since a fixture holds no shared tables,
-- and is built by M.note, so every case that needs notes passes through it too. A vault in an
-- answer is written as its id.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

local function notesOf(M, i)
  local out = {}
  for _, s in ipairs(i.notes or {}) do
    local n = M.note(i.vaults[s.v], s.rel, s.mtime)
    if n then out[#out + 1] = n end
  end
  return out
end

local function plainNote(n)
  if not n then return nil end
  return { vault = n.vault.id, rel = n.rel, name = n.name, folder = n.folder, mtime = n.mtime, ignored = n.ignored }
end

function C.answer(M, kind, i)
  if kind == "vaults" then return wrap(M.vaults(i.registry, i.apps or {}, i.dirs or {})) end
  if kind == "ignored" then return wrap(M.ignored(i.rel, i.prefixes)) end
  if kind == "walks" then return wrap(M.walks(i.entry)) end
  if kind == "note" then return wrap(plainNote(M.note(i.vaults[1], i.rel, i.mtime))) end
  if kind == "resting" then return wrap(M.resting(notesOf(M, i), i.ranks or {}, #i.vaults)) end
  if kind == "rows" then
    local resting = #i.vaults > 0 and M.resting(notesOf(M, i), i.ranks or {}, #i.vaults) or {}
    return wrap(M.rows(i.query, resting, i.vaults))
  end
  if kind == "enc" then return wrap(M.enc(i.text)) end
  if kind == "url" then return wrap(M.url(i.item, i.vaults)) end
  error("obsidian-calls: no kind " .. tostring(kind))
end

return C
