-- How a case of test/fixtures/capture/model.json calls plugins/capture/model.lua, shared by
-- test/capture-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runCaptureModel is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "chain" then return wrap(M.chain(i.names)) end
  if kind == "supports" then return wrap(M.supports(i.provider, i.action)) end
  if kind == "url" then return wrap(M.url(i.action)) end
  if kind == "chord" then return wrap(M.chord(i.action)) end
  if kind == "macshotReason" then return wrap(M.macshotReason(i.state)) end
  if kind == "pick" then return wrap(M.pick(i.action, i.chain, i.reasons)) end
  error("capture-calls: no kind " .. tostring(kind))
end

return C
