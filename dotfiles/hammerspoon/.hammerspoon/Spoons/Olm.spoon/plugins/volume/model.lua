-- The Volume field's pure half, step 7.5a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md.
-- Every answer here takes plain values, so Olm.app's port, olm/Plugins/Volume/Model.swift, is held to
-- the same answers by test/fixtures/volume/model.json, which test/volume-record.lua records.

local M = {}

M.ACCEPTS = "Type a number from 0 to 100, mute, or unmute"
M.PLACEHOLDER = "Volume"

--- M.level(volume) -> number or nil
--- The level rounded to a whole percentage, nil when the device has no volume control of its own,
--- which is how some displays and digital outputs answer.
function M.level(v)
  if type(v) ~= "number" then return nil end
  return math.floor(v + 0.5)
end

-- The level now, worn by every row as its subtitle lead.
local function now(dev)
  return "Now " .. M.level(dev.volume) .. "%" .. (dev.muted and ", muted" or "")
end

local function invalid(title, dev)
  return { title = title, subTitle = now(dev) .. ". " .. M.ACCEPTS, icon = "warn", enabled = false, item = { id = "none" } }
end

--- M.row(query, dev) -> row
--- The one row the typed text means. dev is { name, volume, muted }, volume nil where the device has
--- no volume control, and dev nil where there is no output. Digits alone are a level, and only a
--- whole number from 0 to 100 acts. A word acts only while it is the start of mute or of unmute, a
--- prefix and never a fuzzy match. Anything else is a disabled row saying what the field accepts.
function M.row(query, dev)
  local q = (query or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not dev then
    return { title = "No output device", subTitle = "Choose an output in Sound settings",
             icon = "warn", enabled = false, item = { id = "none" } }
  end
  if not M.level(dev.volume) then
    return { title = dev.name .. " has no volume control", subTitle = "Choose another output in Sound settings",
             icon = "warn", enabled = false, item = { id = "none" } }
  end
  if q == "" then
    return { title = "Volume " .. M.level(dev.volume) .. "%" .. (dev.muted and ", muted" or ""),
             subTitle = M.ACCEPTS, icon = dev.muted and "muted" or "loud", enabled = false, item = { id = "none" } }
  end
  if q:match("^%d+$") then
    local n = tonumber(q)
    if n > 100 then return invalid(q .. " is above 100", dev) end
    return { title = "Set Volume to " .. n .. "%", subTitle = now(dev), icon = n == 0 and "quiet" or "loud",
             item = { id = "set", level = n } }
  end
  local word = q:lower()
  if ("mute"):sub(1, #word) == word then
    return { title = "Mute", subTitle = now(dev), icon = "muted", item = { id = "mute" } }
  end
  if ("unmute"):sub(1, #word) == word then
    return { title = "Unmute", subTitle = now(dev), icon = "loud", item = { id = "unmute" } }
  end
  if q:match("^%-%d") then return invalid(q .. " is below 0", dev) end
  if q:match("^%d*[.,]%d*$") then return invalid(q .. " is not a whole number", dev) end
  return invalid("Not a volume", dev)
end

--- M.steps(item) -> list
--- What choosing a row does, in order, each { what = "mute", on = bool } or { what = "volume",
--- level = n }. A level above zero also unmutes, since a person asking for a level wants to hear it.
function M.steps(item)
  if not item then return {} end
  if item.id == "mute" then return { { what = "mute", on = true } } end
  if item.id == "unmute" then return { { what = "mute", on = false } } end
  if item.id == "set" and type(item.level) == "number" and item.level >= 0 and item.level <= 100 then
    local out = { { what = "volume", level = item.level } }
    if item.level > 0 then out[2] = { what = "mute", on = false } end
    return out
  end
  return {}
end

return M
