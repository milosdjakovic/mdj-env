-- Records test/fixtures/look/look.json, the look Olm.app draws with, step 8.5a of
-- docs/PLAN-STANDALONE.md, docs/DESIGN-APP-LOOK.md. Each case builds the kit, the glass appearance
-- and the swift provider's look from fresh copies of this checkout's files, as root/compose.lua
-- wires them, over the inputs the case states, and records the inputs, every measurement the kit
-- asked for and the document look answered. OlmLookModel is held to it by olm-fixtures, which
-- answers each measurement from the case.
--
-- It runs inside the running Hammerspoon, since only there do the fonts measure as they draw, and
-- it is read only: it shows nothing, reloads nothing and changes nothing the running config holds.
-- Run it through hs with the spoon and the file to write, from a script of one line,
--   return dofile(SPOON .. "test/look-record.lua").record(SPOON, OUT)
-- and copy OUT over the fixture once it says it recorded, reading every changed line.

local M = {}

local function readFile(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

local function fresh(spoon, rel)
  local chunk = assert(loadfile(spoon .. rel))
  return chunk()
end

-- The measurer the kit asks, the real one, each distinct question kept once with its answer. Its methods are
-- replaced on the instance itself, since the kit and the key caps hold their own reference to it.
local function recording(real, list)
  local class = getmetatable(real).__index
  local seen = {}
  local into = setmetatable({}, { __newindex = function(_, _, m)
    local key = m.op .. "\0" .. tostring(m.str) .. "\0" .. m.font .. "\0" .. m.size
    if not seen[key] then seen[key] = true; list[#list + 1] = m end
  end })
  function real.metrics(self, font, size)
    local m = class.metrics(self, font, size)
    into[#into + 1] = { op = "metrics", font = font, size = size,
      answer = { ascender = m.ascender, descender = m.descender, capHeight = m.capHeight } }
    return m
  end
  function real.exact(self, str, font, size)
    local w = class.exact(self, str, font, size)
    into[#into + 1] = { op = "exact", str = str, font = font, size = size, answer = w }
    return w
  end
  function real.width(self, str, font, size)
    local w = class.width(self, str, font, size)
    into[#into + 1] = { op = "width", str = str, font = font, size = size, answer = w }
    return w
  end
end

-- The look for one case. answer, when given, replaces the measurer's three methods with answers
-- from a recording, which is how test/fixtures.lua replays a case with no fonts to ask.
local function one(spoon, case, answer)
  local measures = {}
  local ui = fresh(spoon, "lib/ui/init.lua")
  if answer then
    for _, op in ipairs({ "metrics", "exact", "width" }) do
      ui.measure[op] = function(_, a, b, c) return answer(op, a, b, c) end
    end
  else
    recording(ui.measure, measures)
  end
  local settingsLib = fresh(spoon, "lib/settings.lua")
  local uispec = fresh(spoon, "root/uispec.lua")
  local appearanceLib = fresh(spoon, "lib/ui/appearance.lua")
  local themesLib = fresh(spoon, "lib/ui/themes.lua")
  local panel = fresh(spoon, "lib/panel.lua")
  local swift = fresh(spoon, "lib/chooser/providers/swift/init.lua")
  local quiet = { w = function() end, i = function() end, e = function() end }

  -- The saved values in a store held in memory.
  local saved = {}
  for k, v in pairs(case.saved or {}) do saved[k] = v end
  local store = settingsLib.store({ path = "/memory", read = function() return "given" end,
    write = function() return true end, decode = function() return { values = saved } end,
    encode = function(t) return t end, log = quiet })
  local settings = settingsLib.new({ store = store, log = quiet })

  local typography = ui.loadTypography(case.typography and "/typography.toml" or nil,
    function() return case.typography end, quiet)
  settings.overlay("typography", typography, ui.shippedTypography())

  local declared = swift.appearance
  local palette = themesLib.new({ dir = "/palette", default = declared.paletteName,
    list = function() return { declared.paletteName .. ".toml" } end,
    read = function() return case.palette end, log = quiet })
  local function id(key) return (settingsLib.LEGACY[key] or {}).id or key end
  local appearance = appearanceLib.new({ declared = declared, palette = palette,
    store = { get = function(key) return settings.store.get(id(key)) end, set = function() end },
    accent = function() return case.accent end, log = quiet })

  -- Copies, since the saved values are laid over the policy in place, as root/compose.lua does.
  local function copy(t) local out = {} for k, v in pairs(t or {}) do out[k] = v end return out end
  local policy = { surface = copy(case.surface), spacing = copy(case.spacing), motion = copy(case.motion) }
  settings.overlay("policy", policy)
  ui.configure({ spec = uispec.spec(policy, appearance.colors(), typography),
    surfaceInterior = function(w, h) return panel.surfaceInterior(w, h, policy.surface) end })
  swift.configure({ ui = ui, fallback = {}, log = quiet })
  local look, why = swift.look({ bottomBar = function() return nil end })
  assert(look, "look answered nothing, " .. tostring(why))
  return measures, look
end

-- Every case states only what it moves, the rest the shipped values.
local function cases(spoon)
  local palette = readFile(spoon .. "lib/chooser/providers/swift/palette/glass.toml")
  local home = os.getenv("HOME")
  local typography = readFile(home .. "/.config/olm/typography.toml")
  local settingsToml = readFile(home .. "/.config/olm/settings.toml")
  local toml = fresh(spoon, "lib/toml.lua")
  local machine = settingsToml and toml.parse(settingsToml) or {}
  local out = {}
  local function add(name, c)
    c.palette = c.palette or palette
    out[#out + 1] = { name = name, input = c }
  end
  add("the shipped values", {})
  add("this machine's files", { typography = typography, surface = machine.surface, spacing = machine.spacing,
    motion = machine.motion })
  add("a rounder surface and a thicker border", { surface = { cornerRadius = 22, borderWidth = 2 } })
  add("a square surface", { surface = { cornerRadius = 0, borderWidth = 0 } })
  add("each padding moved", { surface = { cornerRadius = 16 }, spacing = { outer = 12, inner = 10, bar = 4 } })
  add("motion show alone", { motion = { show = 0.3 } })
  add("motion every key", { motion = { show = 0.2, open = 0.1, close = 0.05, rise = 6, scale = 0.95, paneOpen = 0.3,
    paneClose = 0.2, paneFade = 0.02, reshape = 0.25, paneContent = 0.1 } })
  add("motion refused values", { motion = { show = -1, rise = "high", scale = 2 } })
  add("typography moved", { typography = "[fonts]\nui = \"Helvetica Neue\"\nmono = \"Menlo\"\n\n[sizes]\ntitle = 26\n"
    .. "body = 18\ncaption = 13\nsection = 12\ncode = 15\n" })
  add("typography refused values", { typography = "[fonts]\nui = \"\"\n\n[sizes]\ntitle = -4\nbody = \"big\"\n" })
  add("fonts and sizes saved", { saved = { ["font.ui"] = "Avenir Next", ["size.body"] = 17, ["size.title"] = 22 } })
  add("surface, padding and motion saved", { surface = { cornerRadius = 16, borderWidth = 1 },
    saved = { cornerRadius = 20, borderWidth = 2, ["spacing.outer"] = 11, ["spacing.inner"] = 7, ["spacing.bar"] = 5,
      ["motion.show"] = 0.25, ["motion.reshape"] = 0.3, ["motion.rise"] = 8, ["motion.scale"] = 0.9 } })
  add("the macOS highlight", { saved = { highlight = "macos" }, accent = "#007aff" })
  add("the macOS highlight with no accent", { saved = { highlight = "macos" } })
  add("the default highlight with an accent", { saved = { highlight = "olm" }, accent = "#ff2d55" })
  add("a highlight not offered", { saved = { highlight = "neon" }, accent = "#ff2d55" })
  add("a palette missing roles", { palette = "[dark]\nforeground = \"#ffffff\"\n\n[light]\nhighlight = \"#00000022\"\n" })
  return out
end

--- M.replay(spoon, case) -> the look the Lua answers now for a recorded case, every measurement
--- answered from the case, and the questions the case never recorded.
function M.replay(spoon, case)
  local byKey, unasked = {}, {}
  for _, m in ipairs(case.measures or {}) do
    byKey[m.op .. "\0" .. tostring(m.str) .. "\0" .. m.font .. "\0" .. string.format("%g", m.size)] = m.answer
  end
  local function answer(op, a, b, c)
    local str, font, size = nil, a, b
    if op ~= "metrics" then str, font, size = a, b, c end
    local hit = byKey[op .. "\0" .. tostring(str) .. "\0" .. tostring(font) .. "\0" .. string.format("%g", size)]
    if hit == nil then
      unasked[#unasked + 1] = op .. " " .. tostring(str) .. " " .. tostring(font) .. " " .. tostring(size)
      return op == "metrics" and { ascender = size, descender = 0, capHeight = size } or 0
    end
    return hit
  end
  local _, look = one(spoon, case.input, answer)
  return look, unasked
end

function M.record(spoon, outPath)
  local recorded = {}
  for _, c in ipairs(cases(spoon)) do
    local measures, look = one(spoon, c.input)
    recorded[#recorded + 1] = { kind = "look", name = c.name, input = c.input, measures = measures,
      expect = { value = look } }
  end
  local f = assert(io.open(outPath, "w"))
  f:write(hs.json.encode({ kind = "look", about = "The look Olm.app draws with, the document Hammerspoon writes into "
    .. "~/.olm/run/chooser.json, recorded from the kit, the glass appearance and the swift provider's look by "
    .. "test/look-record.lua inside the running Hammerspoon with every font measurement it asked for, step 8.5a of "
    .. "docs/PLAN-STANDALONE.md, docs/DESIGN-APP-LOOK.md.", cases = recorded }, true))
  f:close()
  return "look, recorded " .. #recorded .. " case(s)"
end

return M
