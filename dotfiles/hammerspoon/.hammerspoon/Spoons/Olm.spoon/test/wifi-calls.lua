-- How a case of test/fixtures/wifi/model.json calls plugins/wifi/model.lua, shared by
-- test/wifi-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runWifi is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "readable" then return wrap(M.readable(i.name)) end
  if kind == "associated" then return wrap(M.associated(i.details)) end
  if kind == "strength" then return wrap(M.strength(i.rssi)) end
  if kind == "security" then return wrap(M.security(i.modes)) end
  if kind == "reduce" then return wrap(M.reduce(i.found)) end
  if kind == "sighting" then return wrap(M.sighting(i.prior, i.entry, i.now)) end
  if kind == "fresh" then return wrap(M.fresh(i.sighting, i.now)) end
  if kind == "landed" then
    local list, withheld = M.landed(i.found, i.current)
    return wrap({ list = list, withheld = withheld })
  end
  if kind == "judge" then return wrap(M.judge(i.withheld, i.current, i.details)) end
  if kind == "savedNames" then return wrap(M.savedNames(i.out)) end
  if kind == "stale" then return wrap(M.stale(i.now, i.scannedAt)) end
  if kind == "currentRow" then return wrap(M.currentRow(i.details, i.current)) end
  if kind == "networkRow" then return wrap(M.networkRow(i.n, i.saved, i.joining)) end
  if kind == "order" then return wrap(M.order(i.list, i.saved)) end
  if kind == "rows" then return wrap(M.rows(i)) end
  if kind == "scoped" then return wrap(M.scoped(i.rows)) end
  if kind == "choice" then return wrap(M.choice(i.item, i.saved, i.joining)) end
  if kind == "joinArgs" then return wrap(M.joinArgs(i.device, i.name, i.password)) end
  if kind == "joinOutcome" then
    local outcome, said = M.joinOutcome(i.code, i.out, i.err, i.password, i.retried)
    return wrap({ outcome = outcome, said = said })
  end
  if kind == "constants" then
    return wrap({ SCAN_TIMEOUT = M.SCAN_TIMEOUT, SCAN_FRESH = M.SCAN_FRESH, SEEN_FOR = M.SEEN_FOR })
  end
  error("unknown kind " .. tostring(kind))
end

return C
