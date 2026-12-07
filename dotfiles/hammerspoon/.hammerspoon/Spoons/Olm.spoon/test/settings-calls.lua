-- How a case of test/fixtures/settings/model.json calls lib/settings.lua's pure half, shared by
-- test/settings-record.lua, which records the answers, and test/fixtures.lua, which replays them, so
-- the two can never call it two ways. An answer is { value = ... }, or { none = true } where the lib
-- answered nothing. olm-fixtures' runSettingsModel is its twin, step 8.4a of docs/PLAN-STANDALONE.md.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

-- A check's answer, ok and the reason in words when it is not.
local function verdict(ok, why)
  if ok then return { ok = true } end
  return { ok = false, why = why }
end

local function byId(M, id)
  for _, decl in ipairs(M.DECLARED) do
    if decl.id == id then return decl end
  end
  error("settings-calls: no declaration " .. tostring(id))
end

function C.answer(M, kind, i)
  if kind == "declared" then
    local legacy = {}
    for key, rule in pairs(M.LEGACY) do legacy[key] = rule.id end
    return wrap({ version = M.VERSION, sections = M.SECTIONS, declared = M.DECLARED, legacy = legacy })
  end
  if kind == "legacy" then
    local rule = M.LEGACY[i.key]
    if rule == nil then return wrap(nil) end
    local value = i.old
    if rule.from then value = rule.from(i.old) end
    return wrap({ id = rule.id, value = value })
  end
  if kind == "check" then
    local decl = i.decl or byId(M, i.id)
    return wrap(verdict(M.check(decl, i.value)))
  end
  if kind == "checkPlace" then return wrap(verdict(M.checkPlace(i.place))) end
  if kind == "fromManifest" then
    local decls, problems = M.fromManifest(i.identity, i.specs)
    return wrap({ declared = decls, problems = problems })
  end
  error("settings-calls: no kind " .. tostring(kind))
end

return C
