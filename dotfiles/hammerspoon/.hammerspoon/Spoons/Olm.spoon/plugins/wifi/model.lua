--- === Wifi.model ===
---
--- The pure half of the Wi-Fi plugin, step 7.4a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WIFI.md.
--- Everything here takes plain values and answers plain values, with no hs, so
--- test/wifi-record.lua records it under plain Lua into test/fixtures/wifi/model.json, the dry gate
--- replays it, and Olm.app's port, olm/Plugins/Wifi/Model.swift, is held to the same answers.
---
--- What lives here: reading a name macOS may have withheld, the signal words, how a network is
--- joined, one entry per name from a scan, the sightings and how long they last, what a landed scan
--- says about the grant, the saved networks networksetup lists, every row of the list, what
--- choosing a row asks for and what a join's run answered. init.lua keeps hs.wifi, the scan in
--- flight, its waiters and timers, the task runs and the dialog.

local M = {}

-- How long a scan may take before it is given up on. A cold scan measured about eight seconds.
M.SCAN_TIMEOUT = 20
-- How long a landed scan counts as current for the launcher scope.
M.SCAN_FRESH = 30
-- How long a network stays listed after it was last seen.
M.SEEN_FOR = 120

--- M.readable(name) -> name or nil. Without Location Services macOS answers a string of spaces
--- rather than nil, so an all blank string counts as no name.
function M.readable(name)
  if type(name) ~= "string" or not name:find("%S") then return nil end
  return name
end

--- M.associated(details) -> bool. Joined to something, whether or not its name was given.
function M.associated(details)
  return details.power == true and (details.transmitRate or 0) > 0
end

--- M.strength(rssi) -> words or nil.
function M.strength(rssi)
  if type(rssi) ~= "number" or rssi == 0 then return nil end
  if rssi >= -60 then return "strong signal" end
  if rssi >= -70 then return "good signal" end
  if rssi >= -80 then return "fair signal" end
  return "weak signal"
end

local function has(list, word)
  for _, v in ipairs(list or {}) do
    if v == word then return true end
  end
  return false
end

--- M.security(modes) -> "open", "personal" or "enterprise". Open needs nothing, personal needs a
--- password, and enterprise needs a login networksetup cannot give.
function M.security(modes)
  if has(modes, "Enterprise") then return "enterprise" end
  if has(modes, "None") or #(modes or {}) == 0 then return "open" end
  return "personal"
end

--- M.reduce(found) -> { { name, rssi, kind } }. One entry per name, in the order first seen,
--- keeping the strongest sighting, since a network with several access points answers once per
--- access point. found is a scan's networks, each { ssid, rssi, security }.
function M.reduce(found)
  local byName, out = {}, {}
  for _, n in ipairs(found or {}) do
    local name = M.readable(n.ssid)
    if name then
      local seen = byName[name]
      if not seen then
        seen = { name = name, rssi = n.rssi, kind = M.security(n.security) }
        byName[name] = seen
        out[#out + 1] = seen
      elseif (n.rssi or -999) > (seen.rssi or -999) then
        seen.rssi = n.rssi
      end
    end
  end
  return out
end

--- M.sighting(prior, entry, now) -> the sighting kept for entry's name. What a sighting does not
--- say, its signal or its kind, the prior one does, and a kind nobody said is personal.
function M.sighting(prior, entry, now)
  return {
    name = entry.name,
    rssi = entry.rssi or (prior and prior.rssi),
    kind = entry.kind or (prior and prior.kind) or "personal",
    at = now,
  }
end

--- M.fresh(sighting, now) -> whether it is still listed.
function M.fresh(sighting, now)
  return now - sighting.at <= M.SEEN_FOR
end

--- M.landed(found, current) -> list, withheld. What a landed scan leaves. list is the named
--- networks it found. withheld is false when it found names, true when it found only nameless
--- networks while the current network is nameless too, and nil where it says nothing, since a scan
--- soon after another answers from a cache with every name stripped even with the grant held.
function M.landed(found, current)
  local list = M.reduce(found)
  if #list > 0 then return list, false end
  if #(found or {}) > 0 and not M.readable(current) then return list, true end
  return list, nil
end

--- M.judge(withheld, current, details) -> withheld. What the interface says about the grant as the
--- rows are drawn: a name read means it is held, joined with no name means it is not, and
--- otherwise what was known stands.
function M.judge(withheld, current, details)
  if current then return false end
  if details.power and M.associated(details) then return true end
  return withheld
end

--- M.savedNames(out) -> { [name] = true }. What `networksetup -listpreferredwirelessnetworks`
--- printed, its heading line skipped since only the names are indented.
function M.savedNames(out)
  local names = {}
  for line in (out or ""):gmatch("[^\n]+") do
    local name = line:match("^%s+(.-)%s*$")
    if name and name ~= "" then names[name] = true end
  end
  return names
end

--- M.stale(now, scannedAt) -> whether the launcher scope should scan again.
function M.stale(now, scannedAt)
  return now - scannedAt > M.SCAN_FRESH
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

--- M.currentRow(details, current) -> the first row, the state of the interface.
function M.currentRow(details, current)
  if not details.power then
    return { title = "Wi-Fi is off", subTitle = "Turn it on",
             icon = "off", item = { id = "power" } }
  end
  if not current then
    -- Joined but nameless means the name was withheld, not that nothing is joined.
    if M.associated(details) then
      return { title = "Connected", subTitle = "Name hidden, choose to disconnect",
               icon = "connected", item = { id = "disconnect" } }
    end
    return { title = "Not connected", subTitle = "Pick a network below",
             icon = "network", enabled = false, item = { id = "none" } }
  end
  local signal = M.strength(details.rssi)
  return { title = current, subTitle = "Connected" .. (signal and (", " .. signal) or "") .. ", choose to disconnect",
           icon = "connected", item = { id = "disconnect", name = current } }
end

--- M.networkRow(n, saved, joining) -> a network's row. saved is a set of names, joining the name
--- a join is under way for.
function M.networkRow(n, saved, joining)
  local parts = {}
  if joining == n.name then
    parts[#parts + 1] = "joining"
  elseif saved[n.name] then
    parts[#parts + 1] = "saved"
  elseif n.kind == "open" then
    parts[#parts + 1] = "open"
  elseif n.kind == "enterprise" then
    parts[#parts + 1] = "enterprise, join it in System Settings"
  else
    parts[#parts + 1] = "secured"
  end
  parts[#parts + 1] = M.strength(n.rssi)
  local sub = table.concat(parts, ", ")
  sub = sub:sub(1, 1):upper() .. sub:sub(2)
  local usable = saved[n.name] or n.kind ~= "enterprise"
  return { title = n.name, subTitle = sub, icon = saved[n.name] and "saved" or "network",
           enabled = usable and true or false,
           item = { id = "join", name = n.name, kind = n.kind } }
end

--- M.order(list, saved) -> list sorted, saved networks first, then the stronger, then by name, so
--- two networks of one signal keep one order.
function M.order(list, saved)
  local out = {}
  for i, n in ipairs(list) do out[i] = n end
  table.sort(out, function(a, b)
    local sa, sb = saved[a.name] and 1 or 0, saved[b.name] and 1 or 0
    if sa ~= sb then return sa > sb end
    local ra, rb = a.rssi or -999, b.rssi or -999
    if ra ~= rb then return ra > rb end
    return a.name < b.name
  end)
  return out
end

--- M.rows(view) -> the list. view is { hardware, details = { power, transmitRate, rssi }, current,
--- withheld, nearby, saved, joining, scanning, scannedOnce, app }: whether there is an interface,
--- what it reports, the readable current name, the judged grant, the fresh sightings, the saved
--- names, the name being joined, whether a scan is in flight, whether one ever landed, and the app
--- whose Location Services switch the Allow row names.
function M.rows(view)
  if not view.hardware then
    return { { title = "No Wi-Fi hardware", subTitle = "This Mac reports no wireless interface",
               icon = "warn", enabled = false, pinned = true, item = { id = "none" } } }
  end
  local details, current, saved = view.details or {}, view.current, view.saved or {}
  local out = { M.currentRow(details, current) }

  if view.withheld then
    out[#out + 1] = { title = "Allow Location Services",
      subTitle = "macOS hides network names without it. If nothing asks, turn " .. view.app .. " on in " ..
                 "System Settings, Privacy and Security, Location Services",
      icon = "permission", pinned = true, item = { id = "locate" } }
    return out
  end

  if not details.power then return out end

  local list = {}
  for _, n in ipairs(view.nearby or {}) do
    if n.name ~= current then list[#list + 1] = n end
  end
  for _, n in ipairs(M.order(list, saved)) do out[#out + 1] = M.networkRow(n, saved, view.joining) end

  -- An empty list says whether a scan is still coming, since a list showing only the current
  -- network reads as finished.
  if #list == 0 then
    if view.scanning or not view.scannedOnce then
      out[#out + 1] = { title = "Looking for networks", subTitle = "One moment",
                        icon = "loading", enabled = false, pinned = true, item = { id = "none" } }
    else
      out[#out + 1] = { title = "No other networks in range", icon = "network",
                        enabled = false, pinned = true, item = { id = "none" } }
    end
  end
  return out
end

--- M.scoped(rows) -> rows, the launcher scope's: every row that says a state rather than acting is
--- pinned, so the matcher cannot rank away the only rows there are. The rows handed in are left as
--- they were.
function M.scoped(rows)
  local out = {}
  for i, r in ipairs(rows) do
    if r.item and r.item.id == "none" then
      local c = {}
      for k, v in pairs(r) do c[k] = v end
      c.pinned = true
      r = c
    end
    out[i] = r
  end
  return out
end

--------------------------------------------------------------------------------
-- Acting
--------------------------------------------------------------------------------

--- M.choice(item, saved, joining) -> what choosing a row asks for: "disconnect", "locate", "power",
--- "join" with no password, "ask" for a password first, or nil for nothing.
function M.choice(item, saved, joining)
  if not item then return nil end
  if item.id == "disconnect" or item.id == "locate" or item.id == "power" then return item.id end
  if item.id == "join" then
    if joining then return nil end
    if saved[item.name] or item.kind == "open" then return "join" end
    return "ask"
  end
  return nil
end

--- M.joinArgs(device, name, password) -> networksetup's arguments.
function M.joinArgs(device, name, password)
  local args = { "-setairportnetwork", device, name }
  if password then args[#args + 1] = password end
  return args
end

--- M.joinOutcome(code, out, err, password, retried) -> "joined", "ask" or "failed", and what was
--- said. networksetup prints nothing when the join worked and a sentence when it did not, and
--- exits zero either way, so any output at all is the failure. A join with no password that failed
--- asks for one once rather than failing on a password the person could simply type.
function M.joinOutcome(code, out, err, password, retried)
  local said = ((out or "") .. (err or "")):gsub("^%s+", ""):gsub("%s+$", "")
  if code == 0 and said == "" then return "joined", said end
  if not password and not retried then return "ask", said end
  return "failed", said
end

return M
