--- === Audio ===
---
--- Every sound output and every input this Mac can use right now, as one searchable list,
--- outputs first. The device in use on each side carries a check. Choosing a row makes that
--- device the default for its side, and the list stays open with the check moved, so an
--- output and an input can both be switched in one visit.
---
--- The list is what CoreAudio reports, so a Bluetooth device that is paired but not connected
--- is not in it, since the system has nothing to route sound to until it connects.

local M = { name = "Audio", version = "1.0", author = "Milos Djakovic", license = "MIT" }

local cfg = {}

-- How long a read of the devices stays good for the launcher scope, which is asked on every
-- keystroke and has no onPresent to read them once.
local FRESH = 2

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(here .. "model.lua"))()

local held = {}
local readAt = 0

-- hs.audiodevice's devices as the plain { uid, name } the model takes.
local function plain(devices)
  local out = {}
  for _, dev in ipairs(devices or {}) do out[#out + 1] = { uid = dev:uid(), name = dev:name() } end
  return out
end

local function uidOf(dev) return dev and dev:uid() or nil end

local function read()
  held = model.list(plain(hs.audiodevice.allOutputDevices()), plain(hs.audiodevice.allInputDevices()),
    uidOf(hs.audiodevice.defaultOutputDevice()), uidOf(hs.audiodevice.defaultInputDevice()))
  readAt = hs.timer.secondsSinceEpoch()
end

-- The model's rows as the stage's, the device's side and uid on the item.
local function rows()
  local out = {}
  for _, r in ipairs(model.rows(held)) do
    if r.none then
      out[#out + 1] = { title = r.title, subTitle = r.subTitle, icon = r.icon, enabled = false, pinned = true,
                        item = { id = "none" } }
    else
      out[#out + 1] = { title = r.title, subTitle = r.subTitle, icon = r.icon, chosen = r.chosen,
                        filterText = r.filterText, item = { id = "device", kind = r.kind, uid = r.uid, name = r.title } }
    end
  end
  return out
end

-- Makes the chosen device the default for its side. Looked up again by uid rather than kept
-- from the read, since a device can disappear between the read and the choice.
local function switch(item)
  if not (item and item.id == "device") then return false end
  local dev = hs.audiodevice.findDeviceByUID(item.uid)
  if not dev then return false end
  if item.kind == "output" then
    return dev:setDefaultOutputDevice()
  end
  return dev:setDefaultInputDevice()
end

function M.show()
  if cfg.stagePresent then cfg.stagePresent("audio") end
end

function M.onPresent()
  read()
end

M.rows = rows

function M.scopeRows()
  if hs.timer.secondsSinceEpoch() - readAt > FRESH then read() end
  return rows()
end

-- The launcher scope path, which has no intercept, so choosing there switches and closes.
function M.select(item)
  switch(item)
end

-- The tool's own list. Answering stay rebuilds the rows with the check on the row just
-- chosen and keeps the highlight there.
function M.intercept(item)
  if not (item and item.id == "device") then return false end
  switch(item)
  read()
  return "stay"
end

function M.placeholder()
  return model.PLACEHOLDER
end

function M:configure(opts)
  cfg = opts or {}
  return M
end

return M
