--- === Vpn.model ===
---
--- The pure half of the VPN plugin, step 7.3a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-VPN.md.
--- Everything here takes plain values and answers plain values, with no hs, so
--- test/vpn-record.lua records it under plain Lua into test/fixtures/vpn/model.json, the dry gate
--- replays it, and Olm.app's port, olm/Plugins/Vpn/Model.swift, is held to the same answers.
---
--- What lives here: each backend's reading of its CLI's output and the arguments it connects with,
--- the location contract, and the list's policy, the status words, the labels, the target's rungs,
--- the action row, the provider choices and every row the list shows. init.lua, contract.lua and the
--- providers call it, so the two sides answer alike. The runs, the fetch round, the generation and
--- the stored state stay where they are.

local M = {}

local function trimCell(s) return (s:match("^%s*(.-)%s*$")) end

--------------------------------------------------------------------------------
-- Mullvad
--------------------------------------------------------------------------------

--- M.mullvadStatus(data) -> status. data is what `mullvad status -j` printed, decoded, or nil when
--- the run failed or the output was not JSON.
function M.mullvadStatus(data)
  if type(data) ~= "table" then return { state = "unavailable" } end
  local s = { state = type(data.state) == "string" and data.state or "unknown" }
  local loc = type(data.details) == "table" and data.details.location or nil
  if type(loc) == "table" then
    if type(loc.country) == "string" then s.country = loc.country end
    if type(loc.city) == "string" then s.city = loc.city end
    if type(loc.hostname) == "string" then s.hostname = loc.hostname end
  end
  return s
end

--- M.mullvadSelected(out) -> { countryCode, cityCode } or nil. The Location line `mullvad relay get`
--- prints, a city or a country alone.
function M.mullvadSelected(out)
  if type(out) ~= "string" then return nil end
  local rest = out:match("Location:%s*(.-)\n")
  if not rest then return nil end
  local city, country = rest:match("^city%s+(%S+),%s*(%a%a)")
  if city and country then return { countryCode = country, cityCode = city } end
  local c = rest:match("^country%s+(%a%a)")
  if c then return { countryCode = c } end
  return nil
end

--- M.mullvadRelays(out) -> locations. `mullvad relay list`: a country line, `Albania (al)`, then
--- its cities one tab in, `\tTirana (tia) @ ...`, each relay two tabs in and skipped.
function M.mullvadRelays(out)
  local list, country, ccode = {}, nil, nil
  for line in ((out or "") .. "\n"):gmatch("(.-)\n") do
    if line:match("^\t\t") then
      -- a relay of the city above, not a place of its own
    elseif line:match("^\t") then
      local city, code = line:match("^\t(.-)%s+%((%a%a%a)%)")
      if city and country then
        list[#list + 1] = {
          id = ccode .. "/" .. code,
          label = city .. ", " .. country,
          country = country, countryCode = ccode,
          city = city, cityCode = code,
          detail = ccode .. " " .. code,
          terms = { code, ccode },
        }
      end
    else
      local c, cc = line:match("^(.-)%s+%((%a%a)%)%s*$")
      if c then country, ccode = c, cc end
    end
  end
  return list
end

--- M.mullvadConnect(target) -> a list of argument lists, run in order, each only after the one before
--- it succeeded. A target writes the location constraint first, then connects. No target connects
--- to the constraint already held.
function M.mullvadConnect(target)
  if not (type(target) == "table" and type(target.countryCode) == "string" and target.countryCode ~= "") then
    return { { "connect" } }
  end
  local set = { "relay", "set", "location", target.countryCode }
  if type(target.cityCode) == "string" and target.cityCode ~= "" then set[#set + 1] = target.cityCode end
  return { set, { "connect" } }
end

--------------------------------------------------------------------------------
-- IVPN
--------------------------------------------------------------------------------

M.IVPN_STATE = {
  CONNECTED = "connected",
  CONNECTING = "connecting",
  RECONNECTING = "connecting",
  DISCONNECTED = "disconnected",
  DISCONNECTING = "disconnecting",
}

--- M.ivpnStatus(out, ok, byHost) -> status. `ivpn status` names its state on a `VPN : WORD` line and,
--- while a tunnel is up, the server on an unlabelled `gateway [host], City (CC), Country` line under
--- it, or a `Server :` field on a build that prints one. byHost maps a gateway to the location the
--- last `servers` listing named it, so the exit can be named with no second call. No state word
--- is a daemon that did not answer, never a guess at disconnected.
function M.ivpnStatus(out, ok, byHost)
  if not ok or type(out) ~= "string" or out == "" then return { state = "unavailable" } end
  local word = out:match("VPN%s*:%s*(%u+)")
  if not word then return { state = "unavailable" } end
  local s = { state = M.IVPN_STATE[word] or "unknown" }
  local host = out:match("Server%s*:%s*(%S+)") or out:match("[\r\n]%s*([%w%.%-]+)%s*%[")
  if host then
    s.hostname = host
    local known = type(byHost) == "table" and byHost[host] or nil
    if known then
      s.city = known.city
      s.country = known.country
    end
  end
  return s
end

--- The sentences IVPN's CLI prints for a failed connect while still exiting zero.
M.IVPN_FAILURES = {
  "No servers found",
  "Please specify server more correctly",
  "Not logged in",
  "Failed to connect to service",
}

--- M.ivpnFailure(out) -> the failure sentence out holds, or nil.
function M.ivpnFailure(out)
  if type(out) ~= "string" or out == "" then return nil end
  for _, sentence in ipairs(M.IVPN_FAILURES) do
    if out:find(sentence, 1, true) then return sentence end
  end
  return nil
end

--- M.ivpnServers(out) -> locations. `ivpn servers` is a table of `|` cells, protocol, gateway host,
--- `City (CC)` and country, and only WireGuard rows are places.
function M.ivpnServers(out)
  local list = {}
  for line in ((out or "") .. "\n"):gmatch("(.-)\n") do
    local fields = {}
    for cell in line:gmatch("([^|]+)") do fields[#fields + 1] = trimCell(cell) end
    local protocol, host, cityCell, country = fields[1], fields[2], fields[3], fields[4]
    if protocol == "WireGuard" and host and cityCell and country then
      local city, code = cityCell:match("^(.-)%s*%((%a%a)%)$")
      if city and code then
        local cc = code:lower()
        list[#list + 1] = {
          id = host,
          label = city .. ", " .. country,
          country = country, countryCode = cc,
          city = city, cityCode = host,
          detail = host,
          terms = { host:match("^[^.]+"), cc },
        }
      end
    end
  end
  return list
end

--- M.ivpnConnect(target) -> arguments. The gateway host when the target names one, the country when
--- it names only that, else the last used parameters.
function M.ivpnConnect(target)
  local host = type(target) == "table" and target.cityCode or nil
  if type(host) == "string" and host ~= "" then return { "connect", "-l", host } end
  local country = type(target) == "table" and target.countryCode or nil
  if type(country) == "string" and country ~= "" then return { "connect", "-cc", country } end
  return { "connect", "-last" }
end

--------------------------------------------------------------------------------
-- The location contract
--------------------------------------------------------------------------------

M.requiredLocationStrings = { "id", "label", "detail", "countryCode", "cityCode" }

--- M.validateLocation(loc) -> true, or false and the gap.
function M.validateLocation(loc)
  if type(loc) ~= "table" then return false, "the location is not a table" end
  for _, name in ipairs(M.requiredLocationStrings) do
    if type(loc[name]) ~= "string" then
      return false, name .. " is not a string"
    end
    if loc[name] == "" and name ~= "detail" then
      return false, name .. " is empty"
    end
  end
  if not loc.countryCode:match("^%l%l$") then
    return false, "countryCode is not two lower case letters"
  end
  if type(loc.terms) ~= "table" then return false, "terms is not a table of strings" end
  local count = 0
  for key in pairs(loc.terms) do
    if type(key) ~= "number" then return false, "terms is not a table of strings" end
    count = count + 1
  end
  if count ~= #loc.terms then return false, "terms is not a sequence" end
  for _, term in ipairs(loc.terms) do
    if type(term) ~= "string" then return false, "terms is not a table of strings" end
    if term == "" then return false, "a term is empty" end
    if term:find("%s") then return false, "a term holds whitespace" end
  end
  return true
end

--- M.validateLocations(list) -> true, or false, the index of the first entry that breaks the
--- contract and the gap.
function M.validateLocations(list)
  if type(list) ~= "table" then return false, 0, "the listing is not a table" end
  for index, loc in ipairs(list) do
    local ok, gap = M.validateLocation(loc)
    if not ok then return false, index, gap end
  end
  return true
end

--------------------------------------------------------------------------------
-- The list's policy
--------------------------------------------------------------------------------

M.STATE_WORD = {
  connected = "Connected",
  connecting = "Connecting",
  disconnecting = "Disconnecting",
  disconnected = "Disconnected",
}

--- M.statusText(name, s) -> the action row's subtitle, the state and the backend.
function M.statusText(name, s)
  name = name or "VPN"
  if type(s) ~= "table" or s.state == "unavailable" then return name .. " is not responding" end
  return (M.STATE_WORD[s.state] or tostring(s.state)) .. " (" .. name .. ")"
end

--- M.connectedLabel(s) -> where a tunnel that is up exits, the city and country, else the host,
--- else nil.
function M.connectedLabel(s)
  if s.city and s.country then return s.city .. ", " .. s.country end
  return s.hostname
end

--- M.targetLabel(t, cache) -> the words for where a connect goes, nil for nowhere named. A city
--- target is its location's label, a country target the country, both read from the loaded
--- locations, falling back to the label the target carries and then its codes.
function M.targetLabel(t, cache)
  if not t then return nil end
  for _, loc in ipairs(cache or {}) do
    if loc.countryCode == t.countryCode and (not t.cityCode or loc.cityCode == t.cityCode) then
      if t.cityCode then return loc.label end
      return loc.country or t.label or t.countryCode
    end
  end
  if t.label then return t.label end
  if t.cityCode then return t.cityCode .. ", " .. t.countryCode end
  return t.countryCode
end

--- M.flag(cc) -> the flag emoji of a two letter lower case country code, or nil.
function M.flag(cc)
  if type(cc) ~= "string" or #cc ~= 2 then return nil end
  local base, a = 0x1F1E6, string.byte("a")
  local c1, c2 = cc:sub(1, 1):byte() - a, cc:sub(2, 2):byte() - a
  if c1 < 0 or c1 > 25 or c2 < 0 or c2 > 25 then return nil end
  return utf8.char(base + c1, base + c2)
end

--- M.recentTarget(cache, order) -> the target of the loaded location chosen most recently, or nil.
--- order is the remembered ids, newest first, so only a place this backend listed can answer.
function M.recentTarget(cache, order)
  if type(cache) ~= "table" or #cache == 0 or type(order) ~= "table" then return nil end
  local rank = {}
  for i, id in ipairs(order) do
    if rank[id] == nil then rank[id] = i end
  end
  local best, bestRank
  for _, loc in ipairs(cache) do
    local r = rank[loc.id]
    if r and (not bestRank or r < bestRank) then best, bestRank = loc, r end
  end
  if not best then return nil end
  return { countryCode = best.countryCode, cityCode = best.cityCode, label = best.label }
end

--- M.targetFrom(read, stored, recent) -> where a connect goes, the backend's own selection first,
--- then the place this tool last connected to, then the most recent loaded place.
function M.targetFrom(read, stored, recent)
  if read then return read end
  if type(stored) == "table" and stored.countryCode then return stored end
  return recent
end

-- The state file, ~/.olm/data/vpn/state.json since step 7.3b, read and written by Hammerspoon and
-- Olm.app alike: { provider = a provider's file stem, targets = { [stem] = { countryCode,
-- cityCode, label } } }. These answer on plain values, so the app reads the file by the same rule.

local function validTargets(t)
  if type(t) ~= "table" then return false end
  for k, v in pairs(t) do
    if type(k) ~= "string" or type(v) ~= "table" then return false end
  end
  return true
end

--- M.stateFrom(v) -> the state a file's decoded value holds, its targets always a table and each
--- target only its three text fields, or nil when the value is not a state, which the store reads
--- as a file that will not read.
function M.stateFrom(v)
  if type(v) ~= "table" then return nil end
  if v.provider ~= nil and type(v.provider) ~= "string" then return nil end
  if v.targets ~= nil and not validTargets(v.targets) then return nil end
  local function text(x) return type(x) == "string" and x or nil end
  local targets = {}
  for k, t in pairs(v.targets or {}) do
    targets[k] = { countryCode = text(t.countryCode), cityCode = text(t.cityCode), label = text(t.label) }
  end
  return { provider = v.provider, targets = targets }
end

--- M.seedState(provider, targets) -> the state the two settings the plugin kept before the file
--- make, each part kept only when it is the right shape, so one bad setting costs only itself.
function M.seedState(provider, targets)
  return {
    provider = type(provider) == "string" and provider or nil,
    targets = M.stateFrom({ targets = validTargets(targets) and targets or nil }).targets,
  }
end

--- M.stateEmpty(state) -> whether a state holds nothing worth writing.
function M.stateEmpty(state)
  return state.provider == nil and next(state.targets) == nil
end

--- M.storedTarget(state, id) -> the place this tool last connected to on backend id, or nil when
--- it never did or the record names no country, since a hand edited file is checked, not trusted.
function M.storedTarget(state, id)
  local t = type(state) == "table" and type(state.targets) == "table" and state.targets[id]
  if type(t) ~= "table" or type(t.countryCode) ~= "string" then return nil end
  return t
end

--- M.rememberTarget(state, id, loc) -> a new state with loc as backend id's target, its label
--- kept beside the codes since the codes alone cannot be worded before the locations land.
function M.rememberTarget(state, id, loc)
  local targets = {}
  for k, t in pairs(state.targets or {}) do targets[k] = t end
  targets[id] = { countryCode = loc.countryCode, cityCode = loc.cityCode, label = loc.label }
  return { provider = state.provider, targets = targets }
end

--- M.withProvider(state, id) -> a new state choosing backend id.
function M.withProvider(state, id)
  local targets = {}
  for k, t in pairs(state.targets or {}) do targets[k] = t end
  return { provider = id, targets = targets }
end

--- M.actionRow(current, target, cache, name) -> the row leading the list, Disconnect while the
--- tunnel is up or coming up and Connect otherwise, each naming where when it can.
function M.actionRow(current, target, cache, name)
  current = current or { state = "unavailable" }
  if current.state == "connected" or current.state == "connecting" then
    local where = M.connectedLabel(current)
    return {
      title = where and ("Disconnect from " .. where) or "Disconnect",
      subTitle = M.statusText(name, current),
      icon = "disconnect",
      item = { id = "disconnect" },
    }
  end
  local where = M.targetLabel(target, cache)
  return {
    title = where and ("Connect to " .. where) or "Connect",
    subTitle = M.statusText(name, current),
    icon = "connect",
    item = { id = "connect", target = target },
  }
end

--- M.providerChoices(entries, activeId) -> the Provider verb's choices. entries are
--- { id, name, usable } in roster order.
function M.providerChoices(entries, activeId)
  local out = {}
  for _, entry in ipairs(entries or {}) do
    local detail = "Not installed"
    if entry.id == activeId then
      detail = "In use"
    elseif entry.usable then
      detail = "Installed"
    end
    out[#out + 1] = {
      title = entry.name or entry.id,
      subtitle = detail,
      icon = (not entry.usable) and "warn" or nil,
      value = entry.id,
      current = entry.id == activeId,
      enabled = entry.usable == true,
    }
  end
  return out
end

--- M.unavailableRow(name, note) -> the one inert row of a list whose backend's CLI is missing.
function M.unavailableRow(name, note)
  return {
    title = (name or "VPN") .. " CLI not found",
    subTitle = note or "The provider CLI is not installed",
    icon = "warn",
    enabled = false,
    pinned = true,
    item = { id = "unavailable" },
  }
end

function M.waitingRow()
  return { title = "Reading the locations", subTitle = "One moment",
           icon = "loading", enabled = false, pinned = true, item = { id = "waiting" } }
end

function M.refusedRow(name)
  return { title = "The " .. (name or "VPN") .. " list breaks the contract", subTitle = "See the console",
           icon = "warn", enabled = false, pinned = true, item = { id = "refused" } }
end

--- M.locationRow(loc) -> a location's row, found by its label and the terms it declares.
function M.locationRow(loc)
  local flag = M.flag(loc.countryCode)
  return {
    title = loc.label,
    subTitle = loc.detail,
    icon = flag and { emoji = flag } or nil,
    item = loc,
    filterText = loc.label,
    names = loc.terms,
  }
end

--- M.rows(v) -> the list. v holds available, query, current, target, cache, refused, name and note.
--- The action row leads an empty field, then the waiting or refused row while there are no places,
--- then every place.
function M.rows(v)
  if not v.available then return { M.unavailableRow(v.name, v.note) } end
  local out = {}
  if (v.query or "") == "" then out[#out + 1] = M.actionRow(v.current, v.target, v.cache, v.name) end
  local cache = v.cache or {}
  if v.refused then
    out[#out + 1] = M.refusedRow(v.name)
  elseif #cache == 0 then
    out[#out + 1] = M.waitingRow()
  end
  for _, loc in ipairs(cache) do out[#out + 1] = M.locationRow(loc) end
  return out
end

return M
