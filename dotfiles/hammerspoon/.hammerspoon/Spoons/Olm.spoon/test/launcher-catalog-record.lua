-- Records the launcher's catalog into test/fixtures/launcher/catalog.json, step 9.2b of
-- docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md. Run inside Hammerspoon,
-- hs -q -c "return dofile('<spoon>/test/launcher-catalog-record.lua')". It writes what
-- host/launcher's _buildActionRows reads, the registry's rows in order, every supplier's rows, its
-- own special rows and its order, each chord resolved to a leader's name, and the rows catalogShare
-- answers from them, so the app's port, OlmLauncher's CatalogBuild, is held to the same rows.
local spoonDir = debug.getinfo(1, "S").source:sub(2):match("(.*/)test/")
local L = spoon.Olm:module("launcher")

local function leaderOf(role)
  if role == false then return false end
  local k = L:_leaderName(role)
  return type(k) == "table" and k.name or tostring(k)
end
local function chordOf(c)
  if type(c) ~= "table" or c.key == nil then return nil end
  local mods = {}
  for i, m in ipairs(c.mods or {}) do mods[i] = m end
  return { leader = leaderOf(c.leader), key = c.key, mods = #mods > 0 and mods or nil }
end
local function plain(v)
  if type(v) ~= "table" then return type(v) ~= "function" and v or nil end
  local o = {}
  for k, x in pairs(v) do if type(x) ~= "function" then o[k] = plain(x) end end
  return o
end

local listing = {}
for _, e in ipairs(L._registry.listing()) do
  local row = L._registry.rowFor(e.name)
  if row then
    listing[#listing + 1] = { name = e.name, tool = e.tool or e.name, title = row.title or row.description,
      prefix = row.prefix, detail = type(row.detail) == "string" and row.detail or nil,
      detailLive = type(row.detail) == "function" or nil, keywords = row.keywords, icon = row.icon, bundle = row.bundle,
      chord = chordOf(L._chordOf and L._chordOf(e.name)), hint = L._aliasHint(e.name) }
  end
end
local suppliers = {}
for _, s in ipairs(L._rowSuppliers or {}) do
  local ok, rows = pcall(s)
  local list = {}
  for _, r in ipairs(ok and rows or {}) do
    local copy = plain(r)
    copy.chord = chordOf(r.chord)
    list[#list + 1] = copy
  end
  suppliers[#suppliers + 1] = list
end
local special = {}
for i, r in ipairs(L._specialRows or {}) do
  special[i] = plain(r)
  special[i].hint = L._aliasHint(r.name)
end
local share = L:catalogShare()
-- Every manifest's declared icons, sf and emoji alone,
-- for the app's own CatalogIcons, step 9.2b3c.
local icons = {}
for owner, manifest in pairs(spoon.Olm._composed.manifests or {}) do
  local table_ = {}
  for key, spec in pairs(type(manifest.icons) == "table" and manifest.icons or {}) do
    if type(key) == "string" and type(spec) == "table" then
      table_[key] = { sf = type(spec.sf) == "string" and spec.sf or nil,
        emoji = type(spec.emoji) == "string" and spec.emoji or nil }
    end
  end
  if next(table_) then icons[owner] = table_ end
end
-- The query scope's scopes in registration order, each with the aliases it asked for and the list
-- it hands over to, the tools the app serves, and the typed table the launcher share carries, for the
-- app's own TypedGate, step 9.2c1.
local scopes = {}
for _, sc in ipairs(spoon.Olm._composed.modules.queryscope._scopes or {}) do
  local aliases = {}
  for i, a in ipairs(sc.aliases or {}) do aliases[i] = tostring(a) end
  -- With its title and icon, what the alias directory lists it by, step 9.2c3.
  scopes[#scopes + 1] = { name = sc.name, aliases = aliases, title = sc.title, icon = sc.icon,
    iconOwner = sc.iconOwner or sc.name,
    handsTo = sc.handOver and type(sc.handOverTo) == "table" and sc.handOverTo.name or nil }
end
-- The alias directory's rows as its scope answers them, before any ranking, step 9.2c3.
local directory = {}
for _, sc in ipairs(spoon.Olm._composed.modules.queryscope._scopes or {}) do
  if sc.name == "aliasDirectory" and type(sc.rows) == "function" then
    for _, r in ipairs(sc.rows() or {}) do
      directory[#directory + 1] = { title = r.title, subTitle = r.subTitle, icon = r.icon,
        iconOwner = r.iconOwner, item = r.item }
    end
  end
end
-- serves and typed are the app's typed gate's inputs, written by the bridge's share until it went on
-- 2026-12-10. Hammerspoon has neither now, so they are carried over from the committed fixture as
-- they were last recorded, for olm-fixtures to go on replaying the gate against them.
local serves, typed = {}, nil
local kept = io.open(spoonDir .. "test/fixtures/launcher/catalog.json")
if kept then
  local old = hs.json.decode(kept:read("a")) or {}
  kept:close()
  local case = (old.cases or {})[1] or {}
  serves, typed = case.serves or {}, case.typed
end

local doc = {
  kind = "launcher.catalog",
  about = "The launcher's rows that are not applications, from what host/launcher's _buildActionRows reads, recorded by test/launcher-catalog-record.lua, for the app's CatalogBuild.",
  cases = { { name = "this load", listing = listing, suppliers = suppliers, special = special,
    order = L._launcherOrder, rows = share.rows, icons = icons,
    scopes = scopes, serves = serves, typed = typed, directory = directory } },
}
local f = assert(io.open(spoonDir .. "test/fixtures/launcher/catalog.json", "w"))
f:write(hs.json.encode(doc, true))
f:close()
return "recorded " .. #share.rows .. " rows"
