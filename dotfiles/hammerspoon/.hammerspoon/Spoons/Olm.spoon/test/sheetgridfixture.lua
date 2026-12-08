-- A leader's cheat sheet laid out by lib/cheatsheet.lua over the Lua UI kit, for
-- test/fixtures/keys/sheetgrid.json, step 8.6d3 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md.
-- Two callers share it, so the fixture can never be recorded one way and checked another.
--
--   test/fixtures-sheetgrid-record.lua, run inside the live Hammerspoon, measures with the real fonts
--   and writes the fixture, what was measured with it.
--   test/fixtures.lua, the dry gate's runner, answers every measure from what the fixture recorded and
--   checks each case still lays out to what it expects.
--
-- A case is the sections a leader's sheet shows, as SheetModel and host/leadersheet's sections answer
-- them in test/fixtures/keys/sheets-*.json, the renderer fields the leader's layout states, and the
-- half. It goes through lib/cheatsheet.lua's _build, the arithmetic and the kit nodes a show draws,
-- with lib/ui's kit, keycap, layout and measurer loaded fresh in an environment of its own. Three
-- things stand in. The measurer's two system calls, hs.styledtext.new, which keeps the string and its
-- attributes as a table, and the icon engine, which answers a marker naming the app a row's icon
-- stands for, so a picture is compared by what it stands for and never by its bytes. The elements are
-- encoded by host/bridge/pane.lua's encode, the very wire the sheet notification carries.
--
-- The tokens are the shape lib/chooser/providers/swift/pane.lua hands Olm.app, so the app is checked
-- against the very tokens it is handed.

local M = {}

-- The fields of a leader's layout the renderer takes, host/leadersheet's RENDERER_FIELDS.
M.RENDERER_FIELDS = { "columns", "colWidth", "iconSize", "gap", "groupGap", "badgeWidth" }

local function copy(t)
  local out = {}
  for k, v in pairs(t or {}) do out[k] = type(v) == "table" and copy(v) or v end
  return out
end

--- M.new(spoon, measured) -> a runner. measured is { size = fn(str, style) -> { w, h },
--- info = fn(font) -> { ascender, descender, capHeight } }, the two calls measure.lua makes of hs.
function M.new(spoon, measured)
  local env = setmetatable({}, { __index = _G })
  local quiet = setmetatable({}, { __index = function() return function() end end })
  env.hs = {
    drawing = { getTextDrawingSize = measured.size },
    styledtext = {
      fontInfo = measured.info,
      new = function(str, attrs) return { styled = true, str = str, attrs = attrs } end,
    },
    logger = { new = function() return quiet end },
    screen = {},
    timer = { doAfter = function() return { stop = function() end } end },
  }
  env.loadfile = function(path, mode) return loadfile(path, mode or "t", env) end
  env.dofile = function(path) return assert(env.loadfile(path))() end
  local function load(rel) return assert(env.loadfile(spoon .. rel))() end

  local styleLib = load("lib/ui/style.lua")
  local kitLib = load("lib/ui/kit.lua")
  local keycapLib = load("lib/ui/keycap.lua")
  local layoutLib = load("lib/ui/layout.lua")
  local measure = load("lib/ui/measure.lua").new()
  local kbd = load("lib/kbd.lua")
  local pane = load("host/bridge/pane.lua")
  local engine = layoutLib.new({ measure = measure, icon = function(source) return { ["$app"] = source } end })

  local runner = {}

  -- The kit as lib/ui/init.lua answers it, over the tokens handed in rather than the style's own.
  local function kitOver(T)
    local ui = kitLib.new(styleLib.names)
    ui.measure = measure
    ui.tokens = function() return T end
    ui.layout = function(node, rect, opts) return engine.layout(node, rect, (opts or {}).tokens or T, opts or {}) end
    ui.nestedRadius = styleLib.nestedRadius
    ui.keycapColor = styleLib.keycapColor
    ui.keycapWidth = function(TT, chords, size, opts) return keycapLib.width(measure, TT, chords, size, opts) end
    return ui
  end

  -- The tokens the app is handed, made the resolved table the kit reads.
  local function tokensOf(t)
    local T = copy(t)
    T.icon = T.icon or {}
    T.radius = T.radius or {}
    T.badge = T.badge or {}
    T.badge.cheat = T.badge.cheat or {}
    T.badge.cheat.radius = T.badge.cheat.radius or "nested"
    -- The app is handed the chip's fill, keycapColor's answer, and the kit's chip asks the rule again,
    -- so the alpha it was made with is read back from it.
    if T.keycap and T.colors and T.colors.foreground and not T.alpha then
      T.alpha = { keycap = (T.keycap.alpha or 1) / (T.colors.foreground.alpha or 1) }
    end
    return T
  end

  -- A chord as the sheets fixtures write one, $chord over $key, built again with kbd.
  local function chordOf(v)
    local keys = {}
    for _, k in ipairs((v or {})["$chord"] or {}) do
      local key = kbd.named(k["$key"].name)
      if key.glyph ~= k["$key"].glyph then
        error("sheetgrid, the key " .. tostring(k["$key"].name) .. " spells " .. tostring(key.glyph)
          .. " where the fixture wrote " .. tostring(k["$key"].glyph))
      end
      keys[#keys + 1] = key
    end
    return kbd.of(table.unpack(keys))
  end

  local function styledOf(st)
    local a = st.attrs or {}
    local font, para = a.font or {}, a.paragraphStyle or {}
    local c = a.color or {}
    return { string = st.str, font = font.name, size = font.size,
      color = { red = c.red or 0, green = c.green or 0, blue = c.blue or 0, alpha = c.alpha or 1 },
      alignment = para.alignment, lineBreak = para.lineBreak,
      lineHeight = para.maximumLineHeight or para.minimumLineHeight,
      tight = para.tighteningFactorForTruncation == 0 or nil }
  end

  --- runner.run(case, tokens, padding) -> { w, h, elements }, the content the panel draws inside its
  --- padding, encoded for the wire.
  function runner.run(case, tokens, padding)
    local T = tokensOf(tokens)
    local CheatSheet = load("lib/cheatsheet.lua")
    local cs = setmetatable({}, CheatSheet)
    cs:init()
    cs:configure({ ui = kitOver(T), padding = padding })
    local sections = {}
    for i, s in ipairs(case.sections or {}) do
      local section = {}
      for k, v in pairs(s) do if k ~= "rows" then section[k] = v end end
      section.rows = {}
      for j, r in ipairs(s.rows or {}) do
        section.rows[j] = { badge = chordOf(r.badge), label = r.label, icon = r.icon }
      end
      sections[i] = section
    end
    local model = { sections = sections }
    for _, field in ipairs(M.RENDERER_FIELDS) do
      if (case.layout or {})[field] ~= nil then model[field] = case.layout[field] end
    end
    cs._model = model
    local built = cs:_build()
    local elements = pane.encode(built.els, {
      color = function(c) return { red = c.red or 0, green = c.green or 0, blue = c.blue or 0, alpha = c.alpha or 1 } end,
      text = function(v) return type(v) == "table" and v.styled and styledOf(v) or nil end,
      picture = function(v) return type(v) == "table" and v["$app"] and { app = v["$app"] } or nil end,
    })
    return { w = built.w, h = built.h, elements = elements }
  end

  -- A hex as the colour table compose.lua's colorOf makes of it, the swatch's fill.
  local function hexColor(hex)
    local r, g, b = tostring(hex or ""):gsub("^#", ""):match("^(%x%x)(%x%x)(%x%x)$")
    if not r then return { white = 0.5 } end
    return { red = tonumber(r, 16) / 255, green = tonumber(g, 16) / 255, blue = tonumber(b, 16) / 255, alpha = 1 }
  end

  --- runner.toast(case, tokens) -> { w, h, elements }, one toast of lib/hints.lua's, the message, the
  --- colour or the report, laid out over the tokens the app is handed, step 8.7. A report row's icon
  --- is the bundle its app stands for.
  function runner.toast(case, tokens)
    local T = tokensOf(tokens)
    T.alpha = T.alpha or {}
    T.alpha.muted = T.muted
    T.badge.button = T.badge.button or {}
    T.badge.button.radius = T.badge.button.radius or "nested"
    local hints = load("lib/hints.lua")
    local toast = hints.toast({ ui = kitOver(T) })
    local content
    if case.kind == "message" then
      content = toast.message({ text = case.text })
    elseif case.kind == "color" then
      content = toast.color({ hex = case.hex, color = hexColor(case.hex) })
    else
      local rows = {}
      for i, r in ipairs(case.rows or {}) do
        rows[i] = { icon = r.bundle, label = r.label, detail = r.detail, dim = r.dim }
      end
      content = toast.list({ title = case.title, rows = rows, secondsLeft = case.secondsLeft }, function() end)
    end
    local ps = content.preferredSize()
    local raw = content.draw(ps.w, ps.h)
    local elements = pane.encode(raw, {
      color = function(c) return { red = c.red or 0, green = c.green or 0, blue = c.blue or 0, alpha = c.alpha or 1 } end,
      text = function(v) return type(v) == "table" and v.styled and styledOf(v) or nil end,
      picture = function(v) return type(v) == "table" and v["$app"] and { app = v["$app"] } or nil end,
    })
    -- The wire drops a click's id, which the report's Dismiss chip carries, so it is written back.
    assert(#elements == #raw, "toast, the wire left out an element")
    for i, el in ipairs(raw) do
      if el.id ~= nil then elements[i].id, elements[i].trackMouseUp = el.id, true end
    end
    return { w = ps.w, h = ps.h, elements = elements }
  end

  return runner
end

return M
