-- Records test/fixtures/toasts/toasts.json, the message, colour and report toasts laid out by
-- lib/hints.lua's toast, step 8.7 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TOASTS.md. It runs inside
-- the live Hammerspoon, since only there do the fonts measure as they draw, and it is read only. It
-- loads this checkout's own files through test/sheetgridfixture.lua's runner, asks the running Olm's
-- measurer for every width and font metric, writes each answer into the fixture with what the layout
-- made of it, and shows nothing, reloads nothing and changes nothing the running config holds beyond
-- the measurer's cache.
--
-- Run it through hs with the spoon and the file to write, from a script of one line,
--   return dofile(SPOON .. "test/fixtures-toast-record.lua").record(SPOON, OUT)
-- and copy OUT over the fixture once it says it recorded, reading every changed line.

local M = {}

local ROWS = {
  { bundle = "com.apple.Safari", label = "Safari", detail = "placed", dim = false },
  { bundle = "com.apple.finder", label = "Finder", detail = "placed on the second display", dim = false },
  { bundle = "com.apple.Notes", label = "Notes", detail = "not open", dim = true },
}
local LONG = {
  { bundle = "com.apple.Safari", label = "An application whose name runs on far past what a report row has room for",
    detail = "placed", dim = false },
}

M.CASES = {
  { name = "a short message", half = "dark", kind = "message", text = "Copied" },
  { name = "a long message", half = "dark", kind = "message",
    text = "Safari holds secure input, so Hyper is not heard until its password field loses focus" },
  { name = "a message on the light half", half = "light", kind = "message", text = "2 of 4, file Screenshot.png" },
  { name = "a colour", half = "dark", kind = "color", hex = "#FF8800" },
  { name = "a dark colour on the light half", half = "light", kind = "color", hex = "#1E1E2E" },
  { name = "a report", half = "dark", kind = "report", title = "Desk applied", rows = ROWS, secondsLeft = 5 },
  { name = "a report counting down on the light half", half = "light", kind = "report", title = "Desk applied",
    rows = ROWS, secondsLeft = 3 },
  { name = "a report with nothing left to count", half = "dark", kind = "report", title = "Desk applied",
    rows = ROWS, secondsLeft = 0 },
  { name = "a report of no rows", half = "dark", kind = "report", title = "Nothing to place", rows = {}, secondsLeft = 5 },
  { name = "a report whose row is too long", half = "dark", kind = "report", title = "Desk applied",
    rows = LONG, secondsLeft = 5 },
}

function M.record(spoon, out)
  local harness = dofile(spoon .. "test/sheetgridfixture.lua")
  local sheets = dofile(spoon .. "test/fixtures-sheetgrid-record.lua")
  local enc = dofile(spoon .. "test/fixtures-encode.lua")
  local SwiftPane = dofile(spoon .. "lib/chooser/providers/swift/pane.lua")
  local ui = _G.spoon.Olm.lib.ui
  local live = ui.measure
  local sizes, fonts = {}, {}
  local measured = {
    size = function(str, style)
      local w
      if utf8.len(str) == 1 then w = live:width(str, style.font, style.size) else w = live:exact(str, style.font, style.size) end
      local k = sheets.sizeKey(style.font, style.size)
      sizes[k] = sizes[k] or {}
      sizes[k][str] = w
      return { w = w, h = 0 }
    end,
    info = function(f)
      local m = live:metrics(f.name, f.size)
      fonts[sheets.sizeKey(f.name, f.size)] = { ascender = m.ascender, descender = m.descender, capHeight = m.capHeight }
      return m
    end,
  }
  local runner = harness.new(spoon, measured)
  local interior = ui.interior(100, 100)
  local tokens = { dark = SwiftPane.tokens(ui.tokensFor("dark"), interior),
                   light = SwiftPane.tokens(ui.tokensFor("light"), interior) }

  local lines = {}
  for i, case in ipairs(M.CASES) do
    local got = runner.toast(case, tokens[case.half])
    local els = {}
    for j, el in ipairs(got.elements) do els[j] = "        " .. enc.text(el) end
    local c = {}
    for k, v in pairs(case) do c[k] = v end
    lines[#lines + 1] = "    { \"name\": " .. enc.text(case.name) .. ", \"case\": " .. enc.text(c)
      .. ",\n      \"expect\": { \"w\": " .. enc.text(got.w) .. ", \"h\": " .. enc.text(got.h)
      .. ", \"elements\": [\n" .. table.concat(els, ",\n") .. " ] } }" .. (i < #M.CASES and "," or "")
  end
  local about = "The message, colour and report toasts laid out by lib/hints.lua's toast over the Lua UI kit, which "
    .. "Olm.app ports as ToastLayout, step 8.7 of docs/PLAN-STANDALONE.md. A case is one toast, its kind, what it says "
    .. "and the half. The tokens are each half's as lib/chooser/providers/swift/pane.lua hands them to the app, "
    .. "measured holds every width and font metric the layout asked the system for, and the elements expected are the "
    .. "toast's content inside the panel's padding, encoded by host/bridge/pane.lua, a report row's picture written as "
    .. "the app it stands for, all recorded from the live Hammerspoon on " .. os.date("%Y-%m-%d")
    .. " by test/fixtures-toast-record.lua. test/fixtures.lua lays every case out again over the measured answers, "
    .. "and olm-fixtures lays it out with the app's own measurer, frames within half a point."
  local doc = table.concat({
    "{",
    "  \"kind\": \"toasts\",",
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
  return "recorded " .. #M.CASES .. " case(s)"
end

return M
