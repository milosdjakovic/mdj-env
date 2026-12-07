-- Obsidian's pure half, step 7.9a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-OBSIDIAN.md. Every
-- function from what the reads found to the rows and the URL sent, taken out of init.lua, which
-- keeps the walk, the registry read, the recency instance and the launch. No hs, so
-- test/obsidian-record.lua records it into test/fixtures/obsidian/model.json and
-- app/Plugins/Obsidian/Model.swift passes the same cases.

local M = {}

-- The row faces, keys declared in the manifest.
M.ICON_NOTE = "note"
M.ICON_NEW = "new"
M.ICON_SEARCH = "search"

M.PLACEHOLDER = "Search notes"

-- A row as the list takes it, plain data only.
local function row(title, subTitle, item, enabled, icon)
  return { title = title, subTitle = subTitle, icon = icon, item = item, enabled = enabled }
end

--- M.vaults(registry, apps, dirs) -> the vaults, { id, path, name, open, ignore }, in order.
--- registry is obsidian.json decoded, apps each vault path's .obsidian/app.json decoded, and dirs
--- the set of vault paths that are directories. A vault whose folder is gone is left out, since
--- Obsidian cannot open it either. The vault marked open leads, the rest by name, then by id.
function M.vaults(registry, apps, dirs)
  local out = {}
  if type(registry) ~= "table" or type(registry.vaults) ~= "table" then return out end
  for id, v in pairs(registry.vaults) do
    if type(id) == "string" and type(v) == "table" and type(v.path) == "string" and dirs[v.path] then
      local vault = { id = id, path = v.path, name = v.path:match("([^/]+)$") or v.path, open = v.open == true,
        ignore = {} }
      -- The vault's own excluded files. A regular expression, wrapped in slashes, is skipped rather
      -- than half honoured, since plain prefixes are the common case and the only one ranked.
      local app = apps[v.path]
      if type(app) == "table" and type(app.userIgnoreFilters) == "table" then
        for _, f in ipairs(app.userIgnoreFilters) do
          if type(f) == "string" and not f:match("^/.*/$") then vault.ignore[#vault.ignore + 1] = f end
        end
      end
      out[#out + 1] = vault
    end
  end
  table.sort(out, function(a, b)
    if a.open ~= b.open then return a.open end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  return out
end

--- M.ignored(rel, prefixes) -> whether a vault relative path sits under an excluded prefix.
function M.ignored(rel, prefixes)
  for _, p in ipairs(prefixes or {}) do
    if rel:sub(1, #p) == p then return true end
  end
  return false
end

--- M.walks(entry) -> whether the walk looks at a directory entry at all, no dot entry.
function M.walks(entry)
  return entry ~= "" and entry:sub(1, 1) ~= "."
end

--- M.note(vault, rel, mtime) -> the note a vault relative path makes, or nil for a file that is not
--- markdown.
function M.note(vault, rel, mtime)
  local entry = rel:match("([^/]+)$") or rel
  if entry:sub(-3) ~= ".md" then return nil end
  return { vault = vault, rel = rel, name = entry:sub(1, -4), folder = rel:match("^(.*)/[^/]+$") or "",
    mtime = mtime or 0, ignored = M.ignored(rel, vault.ignore) }
end

--- M.keyOf(note) -> the remembered key, the vault id and the vault relative path, so a note moved
--- between vaults reads as new.
function M.keyOf(n)
  return n.vault.id .. "/" .. n.rel
end

--- M.resting(notes, ranks, vaultCount) -> the note rows in resting order. ranks maps a remembered
--- key to its place, one being the most recent. Excluded notes last, then newest, then by path and
--- vault, and the remembered ones lead by their place, the rest keeping that order. A remembered
--- note carries a bonus from one for the most recent down to one over their count, and an excluded
--- note is tier one.
function M.resting(notes, ranks, vaultCount)
  ranks = ranks or {}
  local list = {}
  for i, n in ipairs(notes) do list[i] = n end
  table.sort(list, function(a, b)
    if a.ignored ~= b.ignored then return b.ignored end
    if a.mtime ~= b.mtime then return a.mtime > b.mtime end
    if a.rel ~= b.rel then return a.rel < b.rel end
    return a.vault.id < b.vault.id
  end)
  local seen, rest = {}, {}
  for i, n in ipairs(list) do
    local r = ranks[M.keyOf(n)]
    if r then seen[#seen + 1] = { n = n, r = r, i = i } else rest[#rest + 1] = n end
  end
  table.sort(seen, function(a, b)
    if a.r ~= b.r then return a.r < b.r end
    return a.i < b.i
  end)
  local ordered = {}
  for _, s in ipairs(seen) do ordered[#ordered + 1] = s.n end
  for _, n in ipairs(rest) do ordered[#ordered + 1] = n end
  local count = #seen
  local out = {}
  for i, n in ipairs(ordered) do
    local where = n.folder ~= "" and n.folder or n.vault.name
    if vaultCount > 1 and n.folder ~= "" then where = n.vault.name .. "  " .. n.folder end
    local r = row(n.name, where, { open = { vault = n.vault.id, rel = n.rel, key = M.keyOf(n) } }, nil, M.ICON_NOTE)
    if n.ignored then r.tier = 1 end
    if i <= count then r.bonus = (count - i + 1) / count end
    out[i] = r
  end
  return out
end

--- M.rows(query, resting, vaults) -> the list's rows: one pinned inert row with no vault, otherwise
--- the resting rows and, for words typed, the New note and Search notes rows pinned after them.
function M.rows(query, resting, vaults)
  local q = (query or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not vaults or #vaults == 0 then
    local r = row("Obsidian knows no vaults yet", "open a vault in Obsidian once and it appears here", nil, false)
    r.pinned = true
    return { r }
  end
  local rows = {}
  for i, r in ipairs(resting) do rows[i] = r end
  if q ~= "" then
    local v = vaults[1]
    local new = row(string.format("New note \"%s\"", q), "creates it in " .. v.name, { new = q }, nil, M.ICON_NEW)
    new.pinned = true
    rows[#rows + 1] = new
    local search = row(string.format("Search notes for \"%s\"", q), "full text search inside Obsidian", { search = q },
      nil, M.ICON_SEARCH)
    search.pinned = true
    rows[#rows + 1] = search
  end
  return rows
end

--- M.enc(s) -> percent encoded, everything but the unreserved set, a byte at a time.
function M.enc(s)
  return (s:gsub("[^%w%-%.%_%~]", function(c) return string.format("%%%02X", string.byte(c)) end))
end

--- M.url(item, vaults) -> the obsidian URL choosing a row's item sends, or nil. A note drops its
--- trailing .md, as Obsidian's own copied links read, and New and Search land in the first vault.
function M.url(item, vaults)
  if type(item) ~= "table" then return nil end
  if item.open then
    local rel = item.open.rel
    if rel:sub(-3) == ".md" then rel = rel:sub(1, -4) end
    return "obsidian://open?vault=" .. M.enc(item.open.vault) .. "&file=" .. M.enc(rel)
  end
  local v = vaults and vaults[1]
  if not v then return nil end
  if item.new then return "obsidian://new?vault=" .. M.enc(v.id) .. "&name=" .. M.enc(item.new) end
  if item.search then return "obsidian://search?vault=" .. M.enc(v.id) .. "&query=" .. M.enc(item.search) end
  return nil
end

return M
