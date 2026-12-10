-- The content of a drawn panel as plain tables, the shape test/sheetgridfixture.lua and the toast
-- fixtures record for Olm.app's SheetGrid and ToastLayout ports to be held to.
--
-- Pure. What only Hammerspoon can do, a picture written to a file, a styled text read and a colour
-- converted, is handed in.

local M = {}

-- The element attributes kept, each of which the app's reader reads. Anything else is left out, the
-- mouse tracking ones among them.
local KEEP = {
  type = true, action = true, frame = true, strokeWidth = true, strokeCapStyle = true,
  strokeJoinStyle = true, roundedRectRadii = true, coordinates = true, closed = true,
  imageAlpha = true, imageAlignment = true, imageScaling = true, textFont = true, textSize = true,
  textAlignment = true, textLineBreak = true,
}
local COLORS = { fillColor = true, strokeColor = true, textColor = true }

-- A plain copy of a frame, a point list or a radii table, numbers and percent strings alike.
local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

--- M.encode(elements, deps) -> the elements as plain tables.
--- deps.color(c) -> { red, green, blue, alpha } or nil, a colour of hs.canvas's.
--- deps.text(styled) -> a Text, { string, font, size, color, alignment, lineBreak, lineHeight,
---                      tight }, or nil, for an hs.styledtext.
--- deps.picture(image) -> a Picture, { path }, or nil, for an hs.image.
--- An element whose text or picture cannot be encoded is left out, and named in the second answer.
function M.encode(elements, deps)
  local out, dropped = {}, {}
  for _, el in ipairs(elements or {}) do
    if type(el) == "table" then
      local e, ok = {}, true
      for k, v in pairs(el) do
        if KEEP[k] then
          e[k] = copy(v)
        elseif COLORS[k] then
          e[k] = deps.color(v)
        elseif k == "text" then
          if type(v) == "string" then e.text = v else e.text = deps.text(v); ok = e.text ~= nil end
        elseif k == "image" then
          e.image = deps.picture(v)
          ok = e.image ~= nil
        end
      end
      if ok then out[#out + 1] = e else dropped[#dropped + 1] = tostring(el.type) end
    end
  end
  return out, dropped
end

return M
