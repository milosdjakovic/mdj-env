-- Records test/fixtures/keys/sheetgrid.json, every leader's cheat sheet laid out by
-- lib/cheatsheet.lua, step 8.6d3 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md. It runs inside
-- the live Hammerspoon, since only there do the fonts measure as they draw, and it is read only. Its
-- cases are the sections already recorded in test/fixtures/keys/sheets-*.json, each leader of the
-- three fixture keymaps and the built case, so nothing of this machine's keymap or apps is written,
-- and the built case again on the light half and with a padding of its own. It loads this checkout's
-- own files through test/sheetgridfixture.lua, asks the running Olm's measurer for every width and
-- font metric, writes each answer into the fixture with what the layout made of it, and shows
-- nothing, reloads nothing and changes nothing the running config holds beyond the measurer's cache.
--
-- Run it through hs with the spoon and the file to write, from a script of one line,
--   return dofile(SPOON .. "test/fixtures-sheetgrid-record.lua").record(SPOON, OUT)
-- and copy OUT over the fixture once it says it recorded, reading every changed line.

local M = {}

M.FILES = { "sheets-keymap-fixture.json", "sheets-keymap-fixture-roles.json", "sheets-keymap-fixture-modhyper.json" }

local function sizeKey(font, size) return tostring(font) .. "|" .. string.format("%g", size) end
M.sizeKey = sizeKey

function M.record(spoon, out)
  local harness = dofile(spoon .. "test/sheetgridfixture.lua")
  local enc = dofile(spoon .. "test/fixtures-encode.lua")
  local SwiftPane = dofile(spoon .. "lib/chooser/providers/swift/pane.lua")
  local ui = _G.spoon.Olm.lib.ui
  local live = ui.measure
  local sizes, fonts = {}, {}
  local measured = {
    size = function(str, style)
      local w
      if utf8.len(str) == 1 then w = live:width(str, style.font, style.size) else w = live:exact(str, style.font, style.size) end
      local k = sizeKey(style.font, style.size)
      sizes[k] = sizes[k] or {}
      sizes[k][str] = w
      return { w = w, h = 0 }
    end,
    info = function(f)
      local m = live:metrics(f.name, f.size)
      fonts[sizeKey(f.name, f.size)] = { ascender = m.ascender, descender = m.descender, capHeight = m.capHeight }
      return m
    end,
  }
  local runner = harness.new(spoon, measured)
  local interior = ui.interior(100, 100)
  local tokens = { dark = SwiftPane.tokens(ui.tokensFor("dark"), interior),
                   light = SwiftPane.tokens(ui.tokensFor("light"), interior) }

  -- Every case, the leader's sections and layout from one recording.
  local cases = {}
  for _, name in ipairs(M.FILES) do
    local f = assert(io.open(spoon .. "test/fixtures/keys/" .. name, "rb"))
    local doc = hs.json.decode(f:read("a"))
    f:close()
    for _, c in ipairs(doc.cases or {}) do
      local label = name:gsub("^sheets%-", ""):gsub("%.json$", "") .. " " .. c.name
      if not (c.name == "built" and name ~= M.FILES[1]) then
        cases[#cases + 1] = { name = label, half = "dark", sections = c.sections, layout = c.layout }
        if c.name == "built" then
          cases[#cases + 1] = { name = label .. " on the light half", half = "light", sections = c.sections, layout = c.layout }
          cases[#cases + 1] = { name = label .. " with a padding of 28", half = "dark", padding = 28,
            sections = c.sections, layout = c.layout }
        end
      end
    end
  end

  local lines, notes = {}, {}
  for i, case in ipairs(cases) do
    local got = runner.run(case, tokens[case.half], case.padding)
    -- The same case over the full live tokens, a difference meaning the app is handed too little.
    local full = runner.run(case, ui.tokensFor(case.half), case.padding)
    if enc.text(full) ~= enc.text(got) then notes[#notes + 1] = case.name end
    local els = {}
    for j, el in ipairs(got.elements) do els[j] = "        " .. enc.text(el) end
    local layout = {}
    for _, field in ipairs(harness.RENDERER_FIELDS) do layout[field] = (case.layout or {})[field] end
    lines[#lines + 1] = "    { \"name\": " .. enc.text(case.name) .. ", \"half\": " .. enc.text(case.half)
      .. (case.padding and (", \"padding\": " .. enc.text(case.padding)) or "")
      .. ",\n      \"layout\": " .. enc.text(layout)
      .. ",\n      \"sections\": " .. enc.text(case.sections)
      .. ",\n      \"expect\": { \"w\": " .. enc.text(got.w) .. ", \"h\": " .. enc.text(got.h)
      .. ", \"elements\": [\n" .. table.concat(els, ",\n") .. " ] } }" .. (i < #cases and "," or "")
  end
  local about = "Every leader's cheat sheet laid out by lib/cheatsheet.lua over the Lua UI kit, which Olm.app ports "
    .. "as SheetGrid, step 8.6d3 of docs/PLAN-STANDALONE.md. A case is the sections a leader's sheet shows, from "
    .. "test/fixtures/keys/sheets-*.json, the renderer fields its layout states, the half and a padding where it "
    .. "states one, else twice the kit's pad. The tokens are each half's as lib/chooser/providers/swift/pane.lua "
    .. "hands them to the app, measured holds every width and font metric the layout asked the system for, and the "
    .. "elements expected are the content the sheet notification carries, encoded by host/bridge/pane.lua, a "
    .. "picture written as the app it stands for, all recorded from the live Hammerspoon on " .. os.date("%Y-%m-%d")
    .. " by test/fixtures-sheetgrid-record.lua. test/fixtures.lua lays every case out again over the measured "
    .. "answers, and olm-fixtures lays it out with the app's own measurer, frames within half a point."
  local doc = table.concat({
    "{",
    "  \"kind\": \"sheets.grid\",",
    "  \"about\": " .. enc.text(about) .. ",",
    "  \"tokens\": " .. enc.text(tokens) .. ",",
    "  \"measured\": { \"sizes\": " .. enc.text(sizes) .. ",",
    "    \"fonts\": " .. enc.text(fonts) .. " },",
    "  \"cases\": [",
    table.concat(lines, "\n"),
    "  ]",
    "}",
  }, "\n") .. "\n"
  local f = assert(io.open(out, "wb"))
  f:write(doc)
  f:close()
  return "recorded " .. #cases .. " case(s)" .. (#notes > 0 and (", the full tokens differ: " .. table.concat(notes, " | ")) or "")
end

return M
