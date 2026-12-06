--- === Wifi ===
---
--- The current Wi-Fi network and every network in range, as one list. The first row is the
--- network this Mac is on, and choosing it disconnects. Every row below it is a network a
--- scan found, saved ones first, and choosing one joins it. A saved network joins with the
--- password the system already holds, and an unsaved secured one asks for its password first.
---
--- Reading is hs.wifi and joining is networksetup through a task. hs.wifi can join too, but
--- it holds the main thread for as long as the association takes, which is seconds, and every
--- key on the machine would wait with it.
---
--- A scan takes several seconds, so it runs in the background each time the list is shown and
--- the previous scan stays on screen until it lands. Names need Location Services, and without
--- that grant macOS answers blanks rather than refusing, so a blank is read as no name. Whether
--- the grant is held is judged from those answers rather than asked, because
--- hs.location.authorizationStatus says undefined in a fresh process until location updates
--- have been started once, however long ago the grant was given.

local M = { name = "Wifi", version = "1.0", author = "Milos Djakovic", license = "MIT" }

local cfg = {}

-- The pure half, every rule the rows and the scans follow, held to the fixtures Olm.app's port is
-- held to, step 7.4a of docs/PLAN-STANDALONE.md. This file keeps hs.wifi, the scan in flight, the
-- task runs and the dialog.
local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(here .. "model.lua"))()

-- How long a scan may take, how long a landed scan counts as current for the launcher scope, which
-- is asked for rows on every keystroke and so cannot start a scan each time, and how long a network
-- stays listed after it was last seen, since a scan reports only part of what is in range. The
-- numbers are model.lua's.
local SCAN_TIMEOUT = model.SCAN_TIMEOUT

-- Every network seen recently, one entry per name, each stamped with when it was last seen.
local sightings = {}
-- Whether any scan has landed yet, so the list can say it is still looking.
local scannedOnce = false
-- The names this Mac has saved, read alongside each scan.
local saved = {}
local scanning = false
-- When the last scan landed, for the freshness check above.
local scannedAt = 0
-- Redraw callbacks waiting on the scan in flight, from the launcher scope.
local waiting = {}
-- The network a join is under way for, so its row can say so and a second pick is refused.
local joining = nil
-- Set once an answer came back without names, joined with no name or a scan of nameless
-- networks, which is how a missing Location Services grant shows itself.
local withheld = false

--------------------------------------------------------------------------------
-- Reading the interface
--------------------------------------------------------------------------------

local function iface()
  local all = hs.wifi.interfaces()
  return all and all[1] or nil
end

local readable = model.readable

local function has(list, word)
  for _, v in ipairs(list or {}) do
    if v == word then return true end
  end
  return false
end

--------------------------------------------------------------------------------
-- Scanning
--------------------------------------------------------------------------------

local function settle()
  scanning = false
  if cfg.redrawPresented then cfg.redrawPresented("wifi") end
  local callbacks = waiting
  waiting = {}
  for _, fn in ipairs(callbacks) do fn() end
end

local function sight(entry)
  sightings[entry.name] = model.sighting(sightings[entry.name], entry, hs.timer.secondsSinceEpoch())
end

local function nearby()
  local now, out = hs.timer.secondsSinceEpoch(), {}
  for name, n in pairs(sightings) do
    if model.fresh(n, now) then out[#out + 1] = n else sightings[name] = nil end
  end
  return out
end

local function readSaved(device, done)
  local tool = cfg.deps and cfg.deps.path("networksetup")
  if not tool then return done({}) end
  local task = hs.task.new(tool, function(_, out)
    done(model.savedNames(out))
  end, { "-listpreferredwirelessnetworks", device })
  if not task:start() then done({}) end
end

-- Starts a scan unless one is already running, and calls onDone once it lands or times out.
-- Every caller waiting on the same scan is called back, rather than the second one dropped.
local function scan(onDone)
  if onDone and not has(waiting, onDone) then waiting[#waiting + 1] = onDone end
  if scanning then return end
  local device = iface()
  if not device or not hs.wifi.interfaceDetails(device).power then
    scannedOnce = true
    return settle()
  end
  scanning = true

  local landed = false
  cfg.after(SCAN_TIMEOUT, function()
    if landed then return end
    landed = true
    settle()
  end)

  readSaved(device, function(names)
    saved = names
    hs.wifi.backgroundScan(function(found)
      if landed then return end
      landed = true
      -- A scan started soon after another answers from a cache with every name stripped,
      -- measured as dozens of nameless networks within milliseconds, even with the grant
      -- held. So a scan with no names never replaces a list that has them. It means the grant
      -- is missing only when the current network is nameless too.
      local list, said = model.landed(found, hs.wifi.currentNetwork(device))
      scannedAt = hs.timer.secondsSinceEpoch()
      scannedOnce = true
      for _, n in ipairs(list) do sight(n) end
      if said ~= nil then withheld = said end
      settle()
    end, device)
  end)
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

-- The rows are model.lua's. The current network counts as a sighting, since it is in range by
-- definition, and leaving it keeps it listed for as long as any other recent sighting.
local function rows()
  local device = iface()
  if not device then return model.rows({ hardware = false }) end
  local details = hs.wifi.interfaceDetails(device)
  local current = readable(hs.wifi.currentNetwork(device))
  if current then sight({ name = current, rssi = details.rssi }) end
  withheld = model.judge(withheld, current, details)
  return model.rows({ hardware = true, details = details, current = current, withheld = withheld,
    nearby = nearby(), saved = saved, joining = joining, scanning = scanning, scannedOnce = scannedOnce,
    app = "Hammerspoon" })
end

--------------------------------------------------------------------------------
-- Acting
--------------------------------------------------------------------------------

local function askPassword(name)
  hs.focus()
  -- surface-exempt, a password needs a secure field and the core has no secure input
  local button, text = hs.dialog.textPrompt("Join " .. name, "Enter the network password.",
    "", "Join", "Cancel", true)
  if button ~= "Join" or text == "" then return nil end
  return text
end

-- A failed join said on the core's shared message, never on a surface of this plugin's own.
local function say(text)
  if cfg.notify then cfg.notify(text) end
end

local function join(name, password, retried)
  local device = iface()
  local tool = cfg.deps and cfg.deps.path("networksetup")
  if not (device and tool) then
    say("Wi-Fi cannot join without networksetup")
    return
  end
  local args = model.joinArgs(device, name, password)
  joining = name
  local task = hs.task.new(tool, function(code, out, err)
    joining = nil
    -- networksetup exits zero either way, so model.lua reads any output as the failure, and a
    -- network the system could not find a password for gets asked once.
    local outcome, said = model.joinOutcome(code, out, err, password, retried)
    if outcome == "joined" then
      if cfg.redrawPresented then cfg.redrawPresented("wifi") end
      return
    end
    if outcome == "ask" then
      cfg.after(0, function()
        local typed = askPassword(name)
        if typed then join(name, typed, true) end
      end)
      return
    end
    cfg.log.w("joining " .. name .. " failed, " .. said)
    say("Could not join " .. name)
  end, args)
  if not task:start() then
    joining = nil
    say("Could not join " .. name)
  end
end

local function onSelect(sel)
  if not sel then return end
  local device = iface()
  local what = model.choice(sel, saved, joining)
  if what == "disconnect" then
    hs.wifi.disassociate(device)
  elseif what == "locate" then
    -- Starting location updates is what raises the prompt. Nothing here wants a location, so
    -- updates stop again once the prompt has had time to be answered, and the grant stays.
    hs.location.start()
    cfg.after(60, function() hs.location.stop() end)
  elseif what == "power" then
    hs.wifi.setPower(true, device)
    sightings, scannedOnce = {}, false
  elseif what == "join" then
    join(sel.name)
  elseif what == "ask" then
    -- Deferred so the list is gone before the prompt takes the screen.
    cfg.after(0, function()
      local typed = askPassword(sel.name)
      if typed then join(sel.name, typed, true) end
    end)
  end
end

--------------------------------------------------------------------------------
-- Public surface
--------------------------------------------------------------------------------

function M.show()
  if cfg.stagePresent then cfg.stagePresent("wifi") end
end

function M.onPresent()
  scan()
end

M.rows = rows
M.select = onSelect

function M.placeholder()
  return "Search Wi-Fi networks"
end

-- The launcher scope. A scan landing here redraws through the callback the launcher hands in,
-- since this is not the presentation redrawPresented knows about. The scope is asked again on
-- every keystroke and on that redraw too, so starting a scan whenever it is asked loops, each
-- landing asking for the next. A scan starts only when the last one is stale. The waiting rows
-- are pinned so the matcher cannot rank away the only rows there are. They are a status and not
-- made from what was typed, so pinned rather than fromQuery, and Not connected, which sits above
-- the networks, trails them under a typed query so Enter takes the network that matched.
function M.scopeRows(_, redraw)
  if model.stale(hs.timer.secondsSinceEpoch(), scannedAt) then scan(redraw) end
  return model.scoped(rows())
end

function M:configure(opts)
  cfg = opts or {}
  return M
end

return M
