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
  if kind == "catalog" then
    -- Every plugin's manifest as Olm Settings reads it, its identity, about and its settings read
    -- into declarations, by directory, from manifests the case hands over.
    local out = {}
    for _, m in ipairs(i.manifests or {}) do
      local decls, problems = M.fromManifest(m.identity, m.settings)
      out[m.identity] = { title = m.about.title, description = m.about.description, details = m.about.details,
        declared = decls, problems = problems }
    end
    return wrap(out)
  end
  if kind == "instance" then
    -- One instance over a store in memory, its saved values given, the fixed declarations or the
    -- ones the case lists, each step's answer in order, the lines it said and the values it saved.
    local saved = i.saved or {}
    local said = {}
    local store = M.store({ path = "/settings.json", read = function() return "given" end,
      write = function() return true end, decode = function() return { values = saved } end,
      encode = function(t) return t end, log = { w = function(line) said[#said + 1] = line end } })
    local declared = i.declared
    if declared == nil then declared = M.DECLARED end
    local s = M.new({ store = store, declared = declared, log = { w = function(line) said[#said + 1] = line end } })
    local on = {}
    for _, name in ipairs(i.on or {}) do on[name] = true end
    s.liveWhen(function(name) return on[name] == true end)
    local answers = {}
    for _, step in ipairs(i.steps or {}) do
      local a
      if step.op == "declare" then s.declare(step.id, step.fields or {}); a = true
      elseif step.op == "value" then a = s.value(step.id)
      elseif step.op == "saved" then a = s.saved(step.id)
      elseif step.op == "default" then a = s.default(step.id)
      elseif step.op == "applies" then a = s.applies(step.id)
      elseif step.op == "change" then a = verdict(s.change(step.id, step.value))
      elseif step.op == "reset" then a = verdict(s.change(step.id, nil))
      elseif step.op == "defaults" then
        -- overlay's reading of a default out of a table, the root's file, with nothing applied.
        local root = step.root or {}
        s.overlay(step.name, root, step.shipped, step.fill)
        a = true
      elseif step.op == "plugin" then
        -- A plugin's manifest settings declared and laid over its data, the data as it is handed on.
        local data = step.data or {}
        local problems = s.plugin(step.identity, step.specs, data)
        a = { problems = problems, data = data }
      elseif step.op == "share" then a = s.share()
      elseif step.op == "values" then a = store.values()
      else error("settings-calls: no step " .. tostring(step.op)) end
      answers[#answers + 1] = wrap(a)
    end
    return wrap({ answers = answers, said = said, values = store.values() })
  end
  error("settings-calls: no kind " .. tostring(kind))
end

return C
