-- Bringing an app forward, lib/appfocus.lua, and the app toggler's runs over it, in plain Lua. It pins
-- the one decision acting and the plan that answers it, focus or cycle and show or hide, and which of
-- the two each toggler run asks for and with what placement.
--
-- It needs no Hammerspoon and no lock, a fake hs standing in for the apps.
--
-- Run it.
--   lua test/appfocus.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")

local failures, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    failures = failures + 1
    print(string.format("  FAIL  %s, wanted %s, got %s", what, tostring(want), tostring(got)))
  end
end

-- The world: apps by bundle id, each with windows, which one is in front and which window has focus.
local world, did = {}, {}
local function window(id, opts)
  opts = opts or {}
  return { _id = id, id = function(w) return w._id end,
    isStandard = function() return opts.standard ~= false end,
    isMinimized = function() return opts.minimized == true end,
    focus = function(w) did[#did + 1] = "focus " .. w._id end }
end
local function app(bid, windows, front)
  world.apps[bid] = { _bid = bid, _windows = windows, _front = front,
    isFrontmost = function(a) return a._front end,
    allWindows = function(a) return a._windows end,
    focusedWindow = function(a)
      for _, w in ipairs(a._windows) do if w == world.focused then return w end end
    end,
    mainWindow = function() return nil end,
    hide = function(a) did[#did + 1] = "hide " .. a._bid end }
end
local function reset()
  world = { apps = {}, focused = nil }
  did = {}
end
reset()

_G.hs = {
  logger = { new = function() return { w = function() end, i = function() end } end },
  application = {
    get = function(bid) return world.apps[bid] end,
    launchOrFocusByBundleID = function(bid) did[#did + 1] = "launch " .. bid end,
  },
  window = { focusedWindow = function() return world.focused end },
  timer = { doAfter = function() return { stop = function() end } end },
}

local appfocus = assert(loadfile(here .. "../lib/appfocus.lua"))()

-- The decision, as the plan answers it.
reset()
eq(appfocus.plan("a.b", false).outcome, "launched", "an app not running launches")
app("a.b", {}, true)
eq(appfocus.plan("a.b", false).outcome, "focused", "an app in front with no window is focused")
local w1, w2, w3 = window(30), window(10), window(20, { minimized = true })
app("a.b", { w1, w2, w3 }, false)
eq(appfocus.plan("a.b", false).outcome, "focused", "an app behind is focused")
world.apps["a.b"]._front = true
world.focused = w2
local p = appfocus.plan("a.b", false)
eq(p.outcome, "cycled", "an app in front with windows cycles")
eq(p.window, 30, "to the next window by id, the minimized one left out")
world.focused = w1
eq(appfocus.plan("a.b", false).window, 10, "and wraps to the first")
world.focused = nil
eq(appfocus.plan("a.b", false).window, 10, "and with no focused window starts at the first")
eq(appfocus.plan("a.b", true).outcome, "hidden", "the show and hide form hides an app in front with a window")
world.apps["a.b"]._front = false
eq(appfocus.plan("a.b", true).outcome, "focused", "and focuses one behind")
eq(#did, 0, "the plan changes nothing")

-- Acting, with no forwarder.
world.apps["a.b"]._front = true
world.focused = w2
eq(appfocus.focusOrCycle("a.b"), "cycled", "focus or cycle answers its outcome")
eq(did[1], "focus 30", "and focuses the window the plan named")
did = {}
eq(appfocus.toggle("a.b"), "hidden", "toggle hides an app in front")
eq(did[1], "hide a.b", "through the app")
did = {}
eq(appfocus.toggle("x.y"), "launched", "toggle launches one not running")
eq(did[1], "launch x.y", "through launch or focus")

-- Round robin with the system's focus elsewhere. On 2026-11-23 Chrome's two windows swapped once
-- and then every press reached the first by number again, since the press was read while the
-- system answered no focused window of Chrome's although Chrome's own focused window was right.
-- So a cycle steps from the app's own focused window, or from its main window when the focused
-- one is not a window a cycle walks, and each press walks every window and wraps.
reset()
local owner = { _bid = "c.c", _front = true }
local function ringWindow(id, standard)
  local w = window(id, { standard = standard })
  w.focus = function(self) owner._focused = self; did[#did + 1] = "focus " .. self._id end
  return w
end
local r10, r20, r30, popup = ringWindow(10), ringWindow(20), ringWindow(30), ringWindow(5, false)
owner._windows = { r30, popup, r10, r20 }
owner.isFrontmost = function(a) return a._front end
owner.allWindows = function(a) return a._windows end
owner.focusedWindow = function(a) return a._focused end
owner.mainWindow = function(a) return a._main end
world.apps["c.c"] = owner
world.focused = nil
owner._focused = r20
local ring = {}
for _ = 1, 4 do
  appfocus.focusOrCycle("c.c")
  ring[#ring + 1] = tostring(owner._focused and owner._focused._id)
end
eq(table.concat(ring, " "), "30 10 20 30", "each press walks to the next window by number and wraps, the system's focus elsewhere")
owner._focused, owner._main = popup, r20
eq(appfocus.plan("c.c", false).window, 30, "a focused window a cycle does not walk steps from the main window")
owner._focused, owner._main = nil, nil
eq(appfocus.plan("c.c", false).window, 10, "and with neither the cycle starts at the first")

-- The toggler's runs, each press watched through a focus that records what it was asked for and
-- the placement the run then sets up.
local sent = {}
local spy = setmetatable({
  focusOrCycle = function(b) sent[#sent + 1] = { bundle = b, hides = false }; return "focused" end,
  toggle = function(b) sent[#sent + 1] = { bundle = b, hides = true }; return "focused" end,
}, { __index = appfocus })
local function runsOf(t)
  t._setupPlacement = function(_, b, p)
    for i = #sent, 1, -1 do if sent[i].bundle == b then sent[i].placement = p; break end end
  end
  local out = {}
  for _, a in ipairs(t:actions()) do out[a.name] = a.run end
  return out
end
local toggler = assert(loadfile(here .. "../plugins/apptoggler/init.lua"))()
local placeFn = function(box) return box end
toggler:configure({ apps = { Ghostty = "g.g", Safari = "s.s", Fn = "f.f" }, appFocus = spy,
  styles = { popup = { hides = true, placement = { width = 100, height = 50 } } },
  toggles = { { app = "Ghostty", style = "popup" },
    { app = "Fn", placement = placeFn } } })
local runs = runsOf(toggler)
runs.Ghostty()
eq(sent[1].bundle, "g.g", "a styled press reaches its app")
eq(sent[1].hides, true, "with its hides")
eq(sent[1].placement and sent[1].placement.width, 100, "and its placement table")
runs.Safari()
eq(sent[2].bundle, "s.s", "a plain press reaches its app")
eq(sent[2].hides, false, "as focus or cycle")
runs.Fn()
eq(sent[3].placement, placeFn, "a placement written as a function is set up as it is")

-- The mode an app key takes where nothing says, Olm Settings' App Keys. Under show and hide an
-- unstyled app shows and hides, a style stating hides keeps it, and an entry saying hides false
-- still cycles.
sent = {}
local moded = assert(loadfile(here .. "../plugins/apptoggler/init.lua"))()
moded:configure({ apps = { Ghostty = "g.g", Safari = "s.s", Chrome = "c.c" }, appFocus = spy, mode = "hides",
  styles = { popup = { hides = true }, sized = { placement = { width = 100, height = 50 } } },
  toggles = { { app = "Ghostty", style = "popup" }, { app = "Chrome", style = "sized", hides = false } } })
local modeRuns = runsOf(moded)
modeRuns.Safari()
eq(sent[1] and sent[1].hides, true, "under show and hide an unstyled app shows and hides")
modeRuns.Chrome()
eq(sent[2] and sent[2].hides, false, "an entry saying hides false still cycles")
modeRuns.Ghostty()
eq(sent[3] and sent[3].hides, true, "a style stating hides keeps it")
local cycling = assert(loadfile(here .. "../plugins/apptoggler/init.lua"))()
cycling:configure({ apps = { Safari = "s.s" }, appFocus = spy, mode = "cycle",
  styles = { sized = { placement = { width = 100, height = 50 } } }, toggles = { { app = "Safari", style = "sized" } } })
runsOf(cycling).Safari()
eq(sent[4] and sent[4].hides, false, "under cycle a style saying nothing of hides cycles")

-- The Applications page, each application's own mode over its style's and an application added
-- from outside the catalog.
sent = {}
local paged = assert(loadfile(here .. "../plugins/apptoggler/init.lua"))()
paged:configure({ apps = { Herdr = "h.h", Safari = "s.s" }, appFocus = spy, mode = "cycle",
  styles = { popup = { hides = true, placement = { width = 10, height = 10 } } },
  toggles = { { app = "Herdr", style = "popup" } },
  overrides = { ["s.s"] = { mode = "hides" }, ["h.h"] = { mode = "cycle" },
    ["z.added"] = { name = "Zed Editor", path = "/Volumes/x/Zed Editor.app", mode = "hides" } } })
local pagedRuns = runsOf(paged)
pagedRuns.Safari()
eq(sent[1] and sent[1].hides, true, "an application's own mode wins over the global one")
pagedRuns.Herdr()
eq(sent[2] and sent[2].hides, false, "and over its style's")
eq(sent[2] and sent[2].placement and sent[2].placement.width, 10, "keeping the style's placement")
eq(type(pagedRuns.ZedEditor), "function", "an application added by name has an action of its letters")
pagedRuns.ZedEditor()
eq(sent[3] and sent[3].bundle, "z.added", "under that name")
eq(sent[3] and sent[3].hides, true, "with its own mode")
local byBundle = {}
for _, e in ipairs(paged:catalog()) do byBundle[e.bundle] = e end
eq(byBundle["h.h"] and byBundle["h.h"].style, "popup", "the catalog names an application's style")
eq(byBundle["h.h"] and byBundle["h.h"].hides, true, "and the hides it states")
eq(byBundle["h.h"] and byBundle["h.h"].placed, true, "and whether it is placed")
eq(byBundle["h.h"] and byBundle["h.h"].mode, "cycle", "and its own mode")
eq(byBundle["s.s"] and byBundle["s.s"].hides, nil, "an application with no style states no hides")
eq(byBundle["z.added"] and byBundle["z.added"].added, true, "an added application says so")
eq(byBundle["h.h"] and byBundle["h.h"].placement and byBundle["h.h"].placement.width, 10,
  "the catalog carries the style's placement for the Customize sheet")

-- An application's own place, set in its Customize sheet, over its style's placement, as much of it
-- as Lua can do, a centred window at a size in points.
sent = {}
local placed = assert(loadfile(here .. "../plugins/apptoggler/init.lua"))()
local summon = { display = "pointer", center = true, size = { width = 2400, height = 1350, unit = "points" },
  padding = { x = 40, y = 20 } }
placed:configure({ apps = { Herdr = "h.h", Rex = "r.r", Safari = "s.s" }, appFocus = spy, mode = "cycle",
  styles = { popup = { hides = true, placement = { width = 10, height = 10 } } },
  toggles = { { app = "Herdr", style = "popup" }, { app = "Rex", style = "popup" } },
  overrides = { ["h.h"] = { place = summon }, ["r.r"] = { place = { display = "was" } },
    ["s.s"] = { place = { display = "active" } } } })
local placedRuns = runsOf(placed)
placedRuns.Herdr()
eq(sent[1] and sent[1].placement and sent[1].placement.width, 2400, "an own place is placed at its size")
eq(sent[1] and sent[1].placement and sent[1].placement.padding, summon.padding, "with its padding")
eq(sent[1] and sent[1].hides, true, "keeping the style's hides")
placedRuns.Rex()
eq(sent[2] and sent[2].placement, nil, "a place asking for nothing takes the style's placement away")
placedRuns.Safari()
eq(sent[3] and sent[3].placement, nil, "a place naming only a display is the app's alone")
eq(byBundle["z.added"] and byBundle["z.added"].path, "/Volumes/x/Zed Editor.app", "with its path")

print(string.format("appfocus: %d checks, %d failures", checks, failures))
os.exit(failures == 0 and 0 or 1)
