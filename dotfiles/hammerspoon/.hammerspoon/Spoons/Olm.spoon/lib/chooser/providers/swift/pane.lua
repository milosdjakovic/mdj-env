--- === Swift pane backend ===
---
--- The preview pane's native drawing backend, the Lua half of native/Pane.swift. It keeps the
--- backend contract lib/previewpane.lua's header states, place, render, show, hide and destroy,
--- and it is a Humble Object over the same Swift library the chooser panel lives in, so the pane
--- and the panel are torn down together by that library's reload sentinel. It keeps no pane rule.
--- The pane hands it the surface and the content as hs.canvas element lists, exactly what the
--- canvas backend is handed, and it passes the content to Swift unchanged.
---
--- THE SURFACE BECOMES GLASS. The surface elements are a filled rounded rectangle and its
--- stroked border, and the fill drawn over glass would cover the glass, so the pane would read as
--- a painted card beside a glass panel rather than as one surface with it. So the surface is not
--- drawn, its corner radius is read off it and the pane's glass takes that radius. The radius is
--- the surface's own, so a theme that squares the surface squares the glass with it.
---
--- WHERE IT IS DRAWN is decided inside the library and never here, since a pane knows no chooser.
--- native/Pane.swift asks the seam in native/Entry.swift for the visible chooser panel whose
--- reported preview pane is the rect this pane is placed on, and draws into the pane's region of that
--- panel's own window, on the one shape of glass the list stands on, so the two are one surface
--- and come and go together. With no such panel it stands in a window of its own.
---
--- IT SCROLLS NATIVELY. It answers scrollsNatively, so the pane hands it a scrolling pane's
--- content at its full height with the height, the reset and the thumb, and native/Pane.swift
--- draws it in a scroll view that scrolls with the system's own momentum, Lua repainting only when
--- the content changes. scrollBy moves that view, for a key that pages the pane.
---
--- IT DRAWS A CANVASPANEL TOO. lib/panel.lua keeps the same contract and hands the factory its
--- window as a second argument, { level, onClick, activates }. The library then makes a window
--- that is never drawn into a chooser panel's, stands at that level, is ordered front on every
--- show as hs.canvas is, is click through unless onClick is given, and never activates
--- Hammerspoon whatever activates says. A click on it is hit tested in Swift against the elements
--- built with id and trackMouseUp, the topmost first as hs.canvas does, and onClick is told the
--- id, or _canvas_ when none is under the pointer, through a function the library holds for that
--- window alone and lets go of when it is deleted or its Lua state closes.
---
--- Whatever Swift could not draw comes back named, an element type, an action or a scaling it
--- does not know, or an attribute it does not draw, and is said once per name for the session,
--- since the same pane repaints whenever its content changes.
---
--- M.factory(native, log) -> function(frame, window) -> backend, native the loaded library, log
--- a logger with e, or nil for print. window is absent for a pane, see lib/previewpane.lua.

local M = {}

-- Every name already reported, so a repaint never says one twice.
local reported = {}

-- lib/ui/style.lua, for the one rule a key chip is filled by, keycapColor.
local styleLib = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../../../ui/style.lua"))()

-- The corner of the surface's fill, or of its stroke widened by half the stroke, which is how
-- lib/panel.lua nests the one inside the other. Zero for a surface with neither.
local function radiusOf(surface)
  for _, el in ipairs(surface or {}) do
    local radii = el.type == "rectangle" and el.roundedRectRadii
    if radii and el.action == "fill" then return radii.xRadius or 0 end
  end
  for _, el in ipairs(surface or {}) do
    local radii = el.type == "rectangle" and el.roundedRectRadii
    if radii and el.action == "stroke" then return (radii.xRadius or 0) + (el.strokeWidth or 1) / 2 end
  end
  return 0
end
M.radiusOf = radiusOf

--- M.tokens(T, interior) -> the part of one half's tokens a preview pane is laid out with, the
--- shape Olm.app is handed in `~/.olm/run/chooser.json` under pane, docs/PLAN-STANDALONE.md step
--- 1.4a. T is a resolved table from lib/ui/style.lua and interior the kit's interior of any box,
--- whose inset and radius are the same for every size. The app lays the file search pane out with
--- these through its port of lib/ui/layout.lua, so its pane draws with the very fonts, sizes, line
--- heights, colours and spaces this one does, and test/fixtures/chooser/pane.json is laid out with
--- them too. Plain data, every colour already resolved for the half.
function M.tokens(T, interior)
  T = T or {}
  local text = {}
  for role, v in pairs(T.text or {}) do
    text[role] = { font = v.font, size = v.size, lineHeight = v.lineHeight, color = v.color }
  end
  local space = {}
  for name, v in pairs(T.space or {}) do space[name] = v end
  local colors = {}
  for name, c in pairs(T.colors or {}) do
    colors[name] = { red = c.red, green = c.green, blue = c.blue, alpha = c.alpha or 1 }
  end
  interior = interior or {}
  return {
    pad = T.pad or 0,
    space = space,
    radius = { nested = (T.radius and T.radius.nested) or 0, surface = (T.radius and T.radius.surface) or 0 },
    interior = { inset = interior.x or 0, radius = interior.radius or 0 },
    fonts = { mono = T.fonts and T.fonts.mono, ui = T.fonts and T.fonts.ui },
    text = text,
    colors = colors,
    -- kit.meter's thickness and the two colour roles it is drawn in.
    meter = T.meter and { height = T.meter.height, track = T.meter.track, fill = T.meter.fill } or nil,
    -- The outline and a graph line's widths, lib/ui/style.lua's stroke, so a graph the app draws
    -- is as heavy as the one drawn here.
    stroke = T.stroke and { border = T.stroke.border, graph = T.stroke.graph } or nil,
    -- The cheat sheet's key chip and its fill, lib/ui/style.lua's badge.cheat and keycapColor, so the
    -- app lays a sheet out with the chip lib/cheatsheet.lua draws, step 8.6d3.
    badge = T.badge and T.badge.cheat and { cheat = { height = T.badge.cheat.height, padX = T.badge.cheat.padX,
      gap = T.badge.cheat.gap or 0, text = T.badge.cheat.text, round = T.badge.cheat.round },
      -- The report toast's Dismiss chip, lib/ui/style.lua's badge.button, step 8.7.
      button = T.badge.button and { height = T.badge.button.height, padX = T.badge.button.padX,
        text = T.badge.button.text, minWidth = T.badge.button.minWidth } or nil } or nil,
    -- The toasts' two sizes no list shares, the report's row icon and the colour's swatch, and the
    -- report's fade for a row naming something that was not there, so Olm.app lays the message,
    -- colour and report toasts out as lib/hints.lua's toast does, step 8.7.
    icon = T.icon and { sheet = T.icon.sheet, swatch = T.icon.swatch } or nil,
    muted = T.alpha and T.alpha.muted or nil,
    keycap = (T.alpha and T.colors and T.colors.foreground) and (function()
      local c = styleLib.keycapColor(T)
      return { red = c.red, green = c.green, blue = c.blue, alpha = c.alpha or 1 }
    end)() or nil,
  }
end

local function report(log, names)
  for _, name in ipairs(names or {}) do
    if not reported[name] then
      reported[name] = true
      local line = "Olm swift pane, an element it cannot draw was left out, " .. tostring(name)
      if log then log.e(line) else print(line) end
    end
  end
end

function M.factory(native, log)
  -- The frame is not needed here, since a pane and a panel both place their backend before every
  -- render, and nothing is shown until then.
  return function(_, window)
    local id
    if window then
      -- A panel's window. onClick goes over only when it is a function, so the library holds
      -- nothing for a window that takes no click.
      id = native.paneNew({ panel = true, level = window.level,
        onClick = type(window.onClick) == "function" and window.onClick or nil })
    else
      id = native.paneNew()
    end
    local backend = {}

    function backend.place(rect)
      native.panePlace(id, rect)
    end

    function backend.scrollsNatively() return true end

    -- scroll is { height, visible, reset, thumb }, see lib/previewpane.lua's header.
    function backend.render(surface, content, scroll)
      report(log, native.paneDraw(id, radiusOf(surface), content, scroll))
    end

    function backend.scrollBy(points)
      return native.paneScrollBy(id, points) == true
    end

    function backend.show() native.paneShow(id) end
    function backend.hide() native.paneHide(id) end
    function backend.isShowing() return native.paneIsVisible(id) == true end
    function backend.destroy() native.paneDelete(id) end

    return backend
  end
end

return M
