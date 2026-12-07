-- How a case of test/fixtures/browsertabs/model.json calls plugins/browsertabs/model.lua, shared by
-- test/browsertabs-record.lua, which records the answers, and test/fixtures.lua, which replays them,
-- so the two can never call it two ways. An answer is { value = ... }, or { none = true } where the
-- model answered nothing. olm-fixtures' runBrowserTabsModel is its twin.
--
-- A case names the voice, hammerspoon or olm, as a word, since a fixture holds no shared tables. A
-- row's item carries the whole tab, which the answer keeps.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

local function voiceOf(M, i)
  if i.voice == "olm" then return M.OLM end
  return M.HAMMERSPOON
end

function C.answer(M, kind, i)
  if kind == "keyFor" then return wrap(M.keyFor(i.bundleID, i.url)) end
  if kind == "hostOf" then return wrap(M.hostOf(i.url)) end
  if kind == "titleOf" then return wrap(M.titleOf(i.tab)) end
  if kind == "listing" then return wrap(M.listing(i.data)) end
  if kind == "resting" then return wrap(M.resting(i.tabs, i.browserRank or {})) end
  if kind == "ordered" then return wrap(M.ordered(i.tabs, i.browserRank or {}, i.ranks or {})) end
  if kind == "signature" then return wrap(M.signature(i.tabs)) end
  if kind == "tabRows" then return wrap(M.tabRows(i.tabs, i.ranks or {})) end
  if kind == "emptyRows" then
    return wrap(M.emptyRows({ loading = i.loading, statuses = i.statuses, errors = i.errors or {}, where = i.where,
      voice = voiceOf(M, i) }))
  end
  if kind == "statusText" then return wrap(M.statusText(i.status, i.perm)) end
  if kind == "permissionRows" then return wrap(M.permissionRows(i.statuses, i.perms or {}, voiceOf(M, i))) end
  if kind == "listRows" then
    return wrap(M.listRows({ loading = i.loading, statuses = i.statuses, errors = i.errors or {}, where = i.where,
      voice = voiceOf(M, i), tabs = i.tabs or {}, ranks = i.ranks or {}, perms = i.perms or {} }))
  end
  if kind == "choices" then return wrap(M.choices(i.statuses, i.perms or {})) end
  if kind == "isEnabled" then return wrap(M.isEnabled(i.stored or {}, i.defaults or {}, i.bundleID)) end
  if kind == "readError" then return wrap(M.readError(i.stderr)) end
  if kind == "stateOf" then return wrap(M.stateOf(i.status)) end
  if kind == "activateArgs" then return wrap(M.activateArgs(i.bundleID, i.tab)) end
  if kind == "windowFor" then return wrap(M.windowFor(i.windows, i.windowID, i.windowName, i.tabTitle)) end
  if kind == "browsersFrom" then return wrap(M.browsersFrom(i.v)) end
  if kind == "seedBrowsers" then return wrap(M.seedBrowsers(i.v)) end
  return { none = true, unknownKind = kind }
end

return C
