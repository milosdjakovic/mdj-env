-- How a case of test/fixtures/vpn/model.json calls plugins/vpn/model.lua, shared by
-- test/vpn-record.lua, which records the answers, and test/fixtures.lua, which replays them, so the
-- two can never call it two ways. An answer is { value = ... }, or { none = true } where the model
-- answered nothing. olm-fixtures' runVpn is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "mullvadStatus" then return wrap(M.mullvadStatus(i.data)) end
  if kind == "mullvadSelected" then return wrap(M.mullvadSelected(i.out)) end
  if kind == "mullvadRelays" then return wrap(M.mullvadRelays(i.out)) end
  if kind == "mullvadConnect" then return wrap(M.mullvadConnect(i.target)) end
  if kind == "ivpnStatus" then return wrap(M.ivpnStatus(i.out, i.ok, i.byHost)) end
  if kind == "ivpnFailure" then return wrap(M.ivpnFailure(i.out)) end
  if kind == "ivpnServers" then return wrap(M.ivpnServers(i.out)) end
  if kind == "ivpnConnect" then return wrap(M.ivpnConnect(i.target)) end
  if kind == "validateLocations" then
    local ok, index, gap = M.validateLocations(i.list)
    return wrap({ ok = ok, index = index, gap = gap })
  end
  if kind == "statusText" then return wrap(M.statusText(i.name, i.status)) end
  if kind == "connectedLabel" then return wrap(M.connectedLabel(i.status)) end
  if kind == "targetLabel" then return wrap(M.targetLabel(i.target, i.cache)) end
  if kind == "flag" then return wrap(M.flag(i.cc)) end
  if kind == "recentTarget" then return wrap(M.recentTarget(i.cache, i.order)) end
  if kind == "targetFrom" then return wrap(M.targetFrom(i.read, i.stored, i.recent)) end
  if kind == "actionRow" then return wrap(M.actionRow(i.current, i.target, i.cache, i.name)) end
  if kind == "providerChoices" then return wrap(M.providerChoices(i.entries, i.activeId)) end
  if kind == "unavailableRow" then return wrap(M.unavailableRow(i.name, i.note)) end
  if kind == "waitingRow" then return wrap(M.waitingRow()) end
  if kind == "refusedRow" then return wrap(M.refusedRow(i.name)) end
  if kind == "rows" then return wrap(M.rows(i)) end
  if kind == "stateFrom" then return wrap(M.stateFrom(i.v)) end
  if kind == "seedState" then return wrap(M.seedState(i.provider, i.targets)) end
  if kind == "stateEmpty" then return wrap(M.stateEmpty(i.state)) end
  if kind == "storedTarget" then return wrap(M.storedTarget(i.state, i.id)) end
  if kind == "rememberTarget" then return wrap(M.rememberTarget(i.state, i.id, i.loc)) end
  if kind == "withProvider" then return wrap(M.withProvider(i.state, i.id)) end
  error("unknown kind " .. tostring(kind))
end

return C
