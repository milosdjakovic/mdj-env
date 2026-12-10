-- The Audio list's pure half, step 7.5a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md. Every
-- answer here takes plain values, so Olm.app's port, olm/Plugins/Audio/Model.swift, is held to the
-- same answers by test/fixtures/audio/model.json, which test/audio-record.lua records.

local M = {}

M.PLACEHOLDER = "Search audio devices"

--- M.side(devices, currentUID, kind) -> list
--- One side's devices, each { uid, name, kind, current }, the device in use first, then the rest by
--- name, so the answer to what is playing now sits at the top of its side. devices are { uid, name }.
function M.side(devices, currentUID, kind)
  local out = {}
  for _, dev in ipairs(devices or {}) do
    out[#out + 1] = { uid = dev.uid, name = dev.name, kind = kind, current = currentUID ~= nil and dev.uid == currentUID }
  end
  table.sort(out, function(a, b)
    if a.current ~= b.current then return a.current end
    local la, lb = a.name:lower(), b.name:lower()
    if la ~= lb then return la < lb end
    return a.uid < b.uid
  end)
  return out
end

--- M.list(outputs, inputs, currentOutput, currentInput) -> list
--- Outputs first, then inputs, each side ordered by M.side.
function M.list(outputs, inputs, currentOutput, currentInput)
  local list = {}
  for _, d in ipairs(M.side(outputs, currentOutput, "output")) do list[#list + 1] = d end
  for _, d in ipairs(M.side(inputs, currentInput, "input")) do list[#list + 1] = d end
  return list
end

--- M.rows(list) -> rows
--- A row per device, { title, subTitle, icon, chosen, filterText, kind, uid }, the side said in the
--- subtitle and searched, so typing input narrows to inputs, or one inert row when there are none.
function M.rows(list)
  local out = {}
  for _, d in ipairs(list or {}) do
    local label = d.kind == "output" and "Output" or "Input"
    out[#out + 1] = {
      title = d.name,
      subTitle = label .. (d.current and ", in use" or ""),
      icon = d.kind == "output" and "output" or "input",
      -- The device in use wears Olm's filled ring, the others keep the picture of their side.
      chosen = d.current or nil,
      filterText = d.name .. " " .. label,
      kind = d.kind,
      uid = d.uid,
    }
  end
  if #out == 0 then
    out[1] = { title = "No audio devices", subTitle = "CoreAudio reported none", icon = "warn", none = true }
  end
  return out
end

return M
