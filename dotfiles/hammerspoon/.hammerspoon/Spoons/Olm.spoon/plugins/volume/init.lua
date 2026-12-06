--- === Volume ===
---
--- The output volume of the current default device, read and set from one typed field that
--- shows a single row, its subtitle always saying what the volume is now. A whole number from
--- 0 to 100 sets the volume to that percentage. The words mute and unmute are matched by their
--- start and never fuzzily, so m, mu, mut and mute all mean mute and only mute, and u through
--- unmute mean unmute. Anything else is a disabled row saying what the field accepts, so Return can
--- never apply a value that is out of range or not a number.
---
--- Setting a number above zero also unmutes, since a person asking for a level wants to hear
--- it, and a muted device holding a new level would sound exactly as it did before.

local M = { name = "Volume", version = "1.0", author = "Milos Djakovic", license = "MIT" }

local cfg = {}

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(here .. "model.lua"))()

-- The device sound goes to right now, read on every call, since headphones or a display can
-- take over between two openings.
local function device()
  return hs.audiodevice.defaultOutputDevice()
end

-- The device as the plain { name, volume, muted } the model takes, nil when there is none.
local function plain(dev)
  if not dev then return nil end
  return { name = dev:name(), volume = dev:outputVolume(), muted = dev:outputMuted() and true or false }
end

-- One row rather than a status line above an action, since this field has no highlight to
-- move and a disabled first row would hold Return on a row that does nothing.
local function rows(query)
  return { model.row(query, plain(device())) }
end

local function select(sel)
  local dev = device()
  if not (dev and model.level(dev:outputVolume())) then return end
  for _, step in ipairs(model.steps(sel)) do
    if step.what == "volume" then dev:setOutputVolume(step.level) else dev:setOutputMuted(step.on) end
  end
end

function M.show()
  if cfg.stagePresent then cfg.stagePresent("volume") end
end

M.rows = rows
M.select = select

function M.placeholder()
  return model.PLACEHOLDER
end

function M:configure(opts)
  cfg = opts or {}
  return M
end

return M
