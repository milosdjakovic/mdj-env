-- How a case of test/fixtures/audio/model.json calls plugins/audio/model.lua, shared by
-- test/audio-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runAudio is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "constants" then return wrap({ PLACEHOLDER = M.PLACEHOLDER }) end
  if kind == "side" then return wrap(M.side(i.devices, i.current, i.kind)) end
  if kind == "list" then return wrap(M.list(i.outputs, i.inputs, i.currentOutput, i.currentInput)) end
  if kind == "rows" then return wrap(M.rows(i.list)) end
  error("audio-calls: no kind " .. tostring(kind))
end

return C
