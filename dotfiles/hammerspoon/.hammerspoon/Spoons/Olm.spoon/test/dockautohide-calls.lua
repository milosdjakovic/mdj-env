-- How a case of test/fixtures/dockautohide/model.json calls plugins/dockautohide/model.lua, shared by
-- test/dockautohide-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runDock is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "hidingOn" then return wrap(M.hidingOn(i.out)) end
  if kind == "delayInstant" then return wrap(M.delayInstant(i.out)) end
  if kind == "rows" then return wrap(M.rows(i.hiding, i.instant)) end
  if kind == "act" then return wrap(M.act(i.kind, i.hiding, i.instant)) end
  error("dockautohide-calls: no kind " .. tostring(kind))
end

return C
