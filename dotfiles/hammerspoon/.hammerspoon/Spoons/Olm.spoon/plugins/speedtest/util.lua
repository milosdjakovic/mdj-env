--- === Speedtest.util ===
---
--- Stateless formatting and the one question of which network this is. Dot called, no
--- policy, no state, so both the list and the pane can read it without either owning it.
---
--- Naming a network is the awkward part and it is worth saying why rather than leaving the
--- next reader to rediscover it. macOS stopped handing out the SSID to an application that
--- does not hold Location Services, and it does not refuse, it answers a string of spaces,
--- so a plain check for nil reads a blank name as a real one. Hammerspoon on this machine
--- has never been asked for that permission, so the honest position is that the name may
--- simply not be knowable.
---
--- What is always knowable is the AirPort ProfileID, a stable hash of the network profile
--- that survives reconnecting and needs no permission at all, so identity keys on that and
--- the readable name is a separate question layered on top. That split is what lets the
--- history stay correctly separated per network even when every one of them has to be shown
--- under a made up label, and it is why a person can rename one without anything moving.

local utilPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(utilPath .. "model.lua"))()

local M = {}

-- The figures and the relative time are the model's, plugins/speedtest/model.lua, so the app's port
-- gives the same answers. They are named here too, since the list and the pane read them from util.
M.mbps, M.rate, M.rating, M.loadedMs = model.mbps, model.rate, model.rating, model.loadedMs
M.percentile, M.summarise, M.downsample, M.median = model.percentile, model.summarise, model.downsample, model.median

--- util.stamp(at) -> "1 Sep 15:48", in local time.
function M.stamp(at)
  if type(at) ~= "number" then return "" end
  local text = os.date("%d %b %H:%M", at)
  return (tostring(text):gsub("^0", ""))
end

--- util.relative(at, now) -> "2 minutes ago", the stamp past a week.
function M.relative(at, now)
  return model.relative(at, now or os.time(), M.stamp)
end

--- util.currentNetwork() -> { id, label, kind, iface, named }, see this file's header. What the system
--- answers is read here, and the model makes the identity and the label of it.
function M.currentNetwork()
  local iface = hs.network.primaryInterfaces()
  if not iface then return model.network(nil) end
  local details = hs.network.interfaceDetails(iface) or {}
  local air = details.AirPort
  if not air then return model.network({ iface = iface, wifi = false }) end
  -- A redacted name is blank or spaces rather than nil, so the second source is asked when the first
  -- shows nothing.
  local ssid = hs.wifi.currentNetwork()
  if type(ssid) ~= "string" or not ssid:match("%S") then ssid = air.SSID_STR end
  return model.network({ iface = iface, wifi = true, profile = air.ProfileID, ssid = ssid })
end

return M
