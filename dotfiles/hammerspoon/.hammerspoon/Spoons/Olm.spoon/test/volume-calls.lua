-- How a case of test/fixtures/volume/model.json calls plugins/volume/model.lua, shared by
-- test/volume-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runVolume is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "constants" then return wrap({ ACCEPTS = M.ACCEPTS, PLACEHOLDER = M.PLACEHOLDER }) end
  if kind == "level" then return wrap(M.level(i.volume)) end
  if kind == "row" then return wrap(M.row(i.query, i.dev)) end
  if kind == "steps" then return wrap(M.steps(i.item)) end
  error("volume-calls: no kind " .. tostring(kind))
end

return C
