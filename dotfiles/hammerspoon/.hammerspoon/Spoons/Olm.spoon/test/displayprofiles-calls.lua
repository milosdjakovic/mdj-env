-- How a case of test/fixtures/displayprofiles/model.json calls plugins/displayprofiles/model.lua,
-- shared by test/displayprofiles-record.lua, which records the answers, and test/fixtures.lua, which
-- replays them, so the two can never call it two ways. An answer is { value = ... }, or
-- { none = true } where the model answered nothing. olm-fixtures' runDisplayProfiles is its twin.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

function C.answer(M, kind, i)
  if kind == "commandIds" then return wrap(M.commandIds(i.command)) end
  if kind == "parseDisplays" then return wrap(M.parseDisplays(i.command)) end
  if kind == "args" then return wrap(M.args(i.command)) end
  if kind == "signature" then return wrap(M.signature(i.ids)) end
  if kind == "attached" then return wrap(M.attached(i.output)) end
  if kind == "currentCommand" then return wrap(M.currentCommand(i.output)) end
  if kind == "prepare" then
    local prepared, ignored = M.prepare(i.profiles)
    return wrap({ prepared = prepared, ignored = ignored })
  end
  if kind == "match" then
    local prepared = M.prepare(i.profiles)
    return wrap(M.match(prepared, i.ids, i.count))
  end
  if kind == "checkName" then return wrap(M.checkName(i.newName, i.names, i.oldName)) end
  if kind == "trim" then return wrap(M.trim(i.text)) end
  if kind == "topRows" then return wrap(M.topRows(i.profiles, i.active)) end
  if kind == "displaysRows" then return wrap(M.displaysRows(i.profile)) end
  if kind == "renameRows" then return wrap(M.renameRows(i.name, i.query, i.profiles)) end
  if kind == "captureRows" then return wrap(M.captureRows(i.query, i.profiles)) end
  if kind == "backRow" then return wrap(M.backRow()) end
  error("unknown kind " .. tostring(kind))
end

return C
