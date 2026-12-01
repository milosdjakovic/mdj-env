-- Records test/fixtures/workspaces/model.json from plugins/workspaces/model.lua, the pure half of
-- Workspaces, docs/DESIGN-APP-WORKSPACES.md, the way test/menusearch-record.lua records Menu
-- Search's. Each case is plain values in and what the Lua answered out, roles, words, availability,
-- unit rects, landing, pairing, apply statuses, the report, every change to the layouts file, the
-- summaries and every row, so Olm.app's port is held to the very answers Hammerspoon's list gives.
-- Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/workspaces-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/workspaces/model.lua"))()

local cases = {}
local function add(c) cases[#cases + 1] = c end

local function deep(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deep(x) end
  return out
end

-- Displays and roles.
local SILICON = M.BUILTIN_UUID
local function screen(id, uuid, name, x, y) return { id = id, uuid = uuid, name = name, x = x, y = y } end
local screenSets = {
  { "built in alone", { screen(1, SILICON, "Built-in Retina Display", 0, 0) } },
  { "built in and one external", { screen(1, SILICON, "Built-in Retina Display", 0, 0), screen(2, "A", "DELL U2723QE", 1512, -400) } },
  { "two externals left and right of the panel", { screen(3, "B", "LG", 1512, 0), screen(1, SILICON, "Color LCD", 0, 0), screen(2, "A", "DELL", -2560, 0) } },
  { "externals stacked share an x", { screen(1, SILICON, "x", 0, 0), screen(4, "C", "Top", 1512, -1440), screen(5, "D", "Bottom", 1512, 0) } },
  { "lid closed", { screen(2, "A", "DELL", 0, 0) } },
  { "Intel panel by name", { screen(7, "INTEL-UUID", "Built-in Liquid Retina Display", 0, 0), screen(8, "E", "Studio Display", 1440, 0) } },
  { "Color LCD by name", { screen(7, "INTEL-UUID", "Color LCD", 0, 0) } },
  { "two panels, the first is internal", { screen(1, SILICON, "Built-in", 0, 0), screen(9, "F", "Built-in Retina Display", 2000, 0) } },
  { "no display", {} },
}
for _, s in ipairs(screenSets) do
  add({ kind = "roles", name = s[1], screens = s[2], expect = M.roles(s[2]) })
end
for _, t in ipairs({ { true, 0 }, { true, 1 }, { true, 2 }, { true, 3 }, { false, 0 }, { false, 1 }, { false, 2 }, { false, 4 } }) do
  local topo = { internal = t[1], externals = t[2] }
  add({ kind = "topology", name = tostring(t[1]) .. " " .. t[2], topology = topo, expect = M.topologyLabel(topo) })
end
for _, r in ipairs({ "internal", "external", "external2", "external3", "external4", "external5", "external1", "elsewhere", "" }) do
  add({ kind = "role", name = r, role = r, expect = M.roleLabel(r) })
end

-- Olm's own apps are never recorded or placed.
for _, b in ipairs({ "org.hammerspoon.Hammerspoon", "local.olm.Olm", "com.apple.Safari", "", "local.olm.OlmX" }) do
  add({ kind = "recordable", name = b, bundle = b, expect = M.recordable(b) })
end

-- Availability.
local function win(title, display, x, y, w, h)
  return { title = title, display = display, unit = { x = x or 0, y = y or 0, w = w or 0.5, h = h or 1 } }
end
local function app(bundle, name, windows, excluded)
  return { bundle = bundle, name = name, windows = windows, excluded = excluded or false }
end
local availability = {
  { "built in only", { apps = { app("a", "A", { win("x", "internal") }) } } },
  { "external", { apps = { app("a", "A", { win("x", "external") }) } } },
  { "second external", { apps = { app("a", "A", { win("x", "internal"), win("y", "external2") }) } } },
  { "excluded app needs nothing", { apps = { app("a", "A", { win("x", "external3") }, true), app("b", "B", { win("y", "internal") }) } } },
  { "nothing recorded", { apps = {} } },
  { "external1 counts as one", { apps = { app("a", "A", { win("x", "external1") }) } } },
  { "unknown role needs nothing", { apps = { app("a", "A", { win("x", "projector") }) } } },
}
local attachedSets = { { true, 0 }, { true, 1 }, { false, 1 }, { true, 2 }, { false, 0 } }
for _, a in ipairs(availability) do
  for _, at in ipairs(attachedSets) do
    local attached = { internal = at[1], externals = at[2] }
    local ok, reason = M.availability(a[2], attached)
    add({ kind = "availability", name = a[1] .. ", attached " .. tostring(at[1]) .. " " .. at[2],
      layout = a[2], attached = attached, expect = { available = ok, reason = reason } })
  end
end

-- Frames.
local frames = {
  { "left half", { x = 0, y = 38, w = 756, h = 944 }, { x = 0, y = 38, w = 1512, h = 944 } },
  { "an external to the left", { x = -2560, y = 25, w = 1280, h = 1415 }, { x = -2560, y = 25, w = 2560, h = 1415 } },
  { "a third, rounded", { x = 1512 + 853, y = -400 + 25, w = 853, h = 1415 }, { x = 1512, y = -400 + 25, w = 2560, h = 1415 } },
  { "off by a pixel", { x = 101, y = 63, w = 1000.5, h = 701 }, { x = 0, y = 38, w = 1512, h = 944 } },
  { "past the edge", { x = 1400, y = 900, w = 600, h = 300 }, { x = 0, y = 38, w = 1512, h = 944 } },
}
for _, f in ipairs(frames) do
  add({ kind = "unit", name = f[1], frame = f[2], visible = f[3], expect = M.unitRect(f[2], f[3]) })
end
for _, u in ipairs({ { 0, 0, 0.5, 1 }, { 0.3333, 0, 0.3333, 1 }, { 0.0669, 0.0265, 0.6617, 0.7426 }, { 0.5, 0.5, 0.5, 0.5 } }) do
  local unit = { x = u[1], y = u[2], w = u[3], h = u[4] }
  for _, v in ipairs({ { x = 0, y = 38, w = 1512, h = 944 }, { x = 1512, y = -375, w = 2560, h = 1415 } }) do
    add({ kind = "place", name = table.concat(u, " ") .. " on " .. v.w, unit = unit, visible = v, expect = M.fromUnit(unit, v) })
  end
end
local desk = { { id = 1, x = 0, y = 0, w = 1512, h = 982 }, { id = 2, x = 1512, y = -400, w = 2560, h = 1440 } }
local landed = {
  { "exact", { x = 0, y = 38, w = 756, h = 944 }, { x = 0, y = 38, w = 756, h = 944 } },
  { "within five", { x = 4, y = 33, w = 760, h = 940 }, { x = 0, y = 38, w = 756, h = 944 } },
  { "snapped on the same display", { x = 0, y = 38, w = 742, h = 930 }, { x = 0, y = 38, w = 756, h = 944 } },
  { "pushed to the other display", { x = 1600, y = 0, w = 756, h = 944 }, { x = 0, y = 38, w = 756, h = 944 } },
  { "wanted nowhere", { x = 0, y = 38, w = 756, h = 944 }, { x = 9000, y = 9000, w = 10, h = 10 } },
  { "edge belongs to the right", { x = 1100, y = 0, w = 600, h = 300 }, { x = 1300, y = 0, w = 600, h = 300 } },
}
for _, l in ipairs(landed) do
  add({ kind = "landed", name = l[1], after = l[2], wanted = l[3], screens = desk, expect = M.landed(l[2], l[3], desk) })
end

-- Pairing.
local pairings = {
  { "titles first", { "Docs", "Mail" }, { "Mail", "Docs" } },
  { "order when titles changed", { "a", "b" }, { "c", "d" } },
  { "an empty title pairs by order", { "", "Docs" }, { "Docs", "x" } },
  { "more recorded than live", { "a", "b", "c" }, { "b" } },
  { "more live than recorded", { "a" }, { "z", "y", "a" } },
  { "duplicate titles", { "Untitled", "Untitled" }, { "Untitled", "Untitled", "Untitled" } },
  { "nothing live", { "a" }, {} },
  { "nothing recorded", {}, { "a" } },
  { "mixed", { "x", "Docs", "y" }, { "Docs", "q", "r" } },
}
for _, p in ipairs(pairings) do
  add({ kind = "pair", name = p[1], recorded = p[2], live = p[3], expect = M.pair(p[2], p[3]) })
end

-- Statuses and what each says.
local statuses = {
  { "not running", { running = false, live = 0, placed = 0, recorded = 2, missing = 0, refused = 0 } },
  { "no window", { running = true, live = 0, placed = 0, recorded = 1, missing = 0, refused = 0 } },
  { "one placed", { running = true, live = 1, placed = 1, recorded = 1, missing = 0, refused = 0 } },
  { "three placed", { running = true, live = 3, placed = 3, recorded = 3, missing = 0, refused = 0 } },
  { "partial", { running = true, live = 1, placed = 1, recorded = 3, missing = 0, refused = 0 } },
  { "no display", { running = true, live = 2, placed = 0, recorded = 2, missing = 2, refused = 0 } },
  { "refused", { running = true, live = 1, placed = 0, recorded = 1, missing = 0, refused = 1 } },
  { "missing beats refused", { running = true, live = 2, placed = 0, recorded = 2, missing = 1, refused = 1 } },
  { "nothing recorded yet running", { running = true, live = 1, placed = 0, recorded = 0, missing = 0, refused = 0 } },
  { "live but nothing paired", { running = true, live = 1, placed = 0, recorded = 2, missing = 0, refused = 0 } },
}
for _, s in ipairs(statuses) do
  local status = M.status(s[2])
  add({ kind = "status", name = s[1], counts = s[2],
    expect = { status = status, detail = M.statusDetail({ status = status, placed = s[2].placed, recorded = s[2].recorded }) } })
end
local function rep(bundle, name, status, placed, recorded)
  return { bundle = bundle, name = name, status = status, placed = placed, recorded = recorded }
end
local reports = {
  { "everything placed", { rep("a", "Ghostty", "placed", 2, 2), rep("b", "Safari", "placed", 1, 1) } },
  { "one closed", { rep("a", "Ghostty", "placed", 2, 2), rep("b", "Mail", "notOpen", 0, 1) } },
  { "every kind", { rep("a", "A", "partial", 1, 3), rep("b", "B", "notOpen", 0, 1), rep("c", "C", "noWindow", 0, 1),
    rep("d", "D", "noDisplay", 0, 2), rep("e", "E", "refused", 0, 1), rep("f", "F", "placed", 1, 1) } },
  { "nothing to report", {} },
}
for _, r in ipairs(reports) do
  add({ kind = "report", name = r[1], layout = "Dev", rows = r[2], expect = M.report("Dev", r[2]) })
end

-- The layouts file, a run of changes each with its answer and the file after.
local snapA = { topology = { internal = true, externals = 1 }, apps = {
  { bundle = "com.mitchellh.ghostty", name = "Ghostty", windows = { win("zsh", "external", 0, 0, 0.5, 1), win("nvim", "external", 0.5, 0, 0.5, 1) } },
  { bundle = "com.apple.Safari", name = "Safari", windows = { win("Docs", "internal", 0, 0, 1, 1) } },
  { bundle = "com.apple.mail", name = "Mail", windows = { win("Inbox", "internal", 0.1, 0.1, 0.8, 0.8) } },
} }
local snapB = { topology = { internal = true, externals = 0 }, apps = {
  { bundle = "com.apple.Safari", name = "Safari", windows = { win("News", "internal", 0, 0, 0.5, 1) } },
  { bundle = "com.mitchellh.ghostty", name = "Ghostty", windows = { win("zsh", "internal", 0.5, 0, 0.5, 1) } },
} }
local start = { version = 2, keep = "a field this side does not know", layouts = {
  { id = "L1", name = "Home", taken = "2026-11-01 09:00", topology = { internal = true, externals = 0 }, note = "kept",
    apps = { app("com.apple.Safari", "Safari", { win("x", "internal") }) } },
} }
local steps = {
  { op = "add", name = "  Dev  ", snapshot = snapA, id = "L2", taken = "2026-11-30 21:10" },
  { op = "add", name = "Dev", snapshot = snapA, id = "L3", taken = "2026-11-30 21:11" },
  { op = "add", name = "   ", snapshot = snapA, id = "L4", taken = "2026-11-30 21:12" },
  { op = "add", name = "Bad", snapshot = { apps = {} }, id = "L5", taken = "2026-11-30 21:13" },
  { op = "setExcluded", id = "L2", bundle = "com.apple.mail", excluded = true },
  { op = "setExcluded", id = "L2", bundle = "com.mitchellh.ghostty", excluded = true },
  { op = "setExcluded", id = "L2", bundle = "com.nope", excluded = true },
  { op = "setExcluded", id = "L9", bundle = "com.apple.mail", excluded = true },
  { op = "update", id = "L2", snapshot = snapB, taken = "2026-12-01 08:00" },
  { op = "update", id = "L9", snapshot = snapB, taken = "2026-12-01 08:01" },
  { op = "setExcluded", id = "L2", bundle = "com.mitchellh.ghostty", excluded = false },
  { op = "rename", id = "L2", name = "home" },
  { op = "rename", id = "L2", name = "Home" },
  { op = "rename", id = "L2", name = " home " },
  { op = "rename", id = "L2", name = "" },
  { op = "rename", id = "L1", name = "Home" },
  { op = "rename", id = "L9", name = "Other" },
  { op = "remove", id = "L1" },
  { op = "remove", id = "L1" },
}
local file = deep(start)
local answers = {}
for i, s in ipairs(steps) do
  local a, b
  if s.op == "add" then a, b = M.add(file, s.name, deep(s.snapshot), s.id, s.taken)
  elseif s.op == "update" then a, b = M.update(file, s.id, deep(s.snapshot), s.taken)
  elseif s.op == "setExcluded" then a, b = M.setExcluded(file, s.id, s.bundle, s.excluded)
  elseif s.op == "rename" then a, b = M.rename(file, s.id, s.name)
  elseif s.op == "remove" then a, b = M.remove(file, s.id) end
  answers[i] = { ok = a ~= nil and a ~= false, value = type(a) == "string" and a or nil, message = b }
end
add({ kind = "store", name = "a run of changes", file = start, steps = steps, expect = { answers = answers, file = file } })

for _, v in ipairs({ { "a list", { layouts = {} } }, { "no layouts", { version = 2 } }, { "layouts not a list", { layouts = "x" } } }) do
  add({ kind = "valid", name = v[1], read = v[2], expect = M.validFile(v[2]) })
end

-- What the lists read.
local many = { version = 2, layouts = {
  { id = "a", name = "studio", taken = "t1", topology = { internal = true, externals = 2 },
    apps = { app("x", "X", { win("1", "external2") }), app("y", "Y", {}, true) } },
  { id = "b", name = "Dev", taken = "t2", topology = { internal = true, externals = 1 },
    apps = { app("x", "X", { win("1", "external") }), app("z", "Z", { win("1", "internal") }) } },
  { id = "c", name = "Couch", taken = "t3", topology = { internal = true, externals = 0 },
    apps = { app("x", "X", { win("1", "internal"), win("2", "internal") }) } },
  { id = "d", name = "Lid shut", taken = "t4", topology = { internal = false, externals = 1 },
    apps = { app("x", "X", { win("1", "external") }) } },
  { id = "e", name = "dev", taken = "t5", topology = { internal = true, externals = 0 }, apps = {} },
  "not a layout",
  { name = "no id" },
} }
for _, at in ipairs({ { true, 0 }, { true, 1 }, { false, 1 }, { true, 2 } }) do
  local attached = { internal = at[1], externals = at[2] }
  add({ kind = "summaries", name = "attached " .. tostring(at[1]) .. " " .. at[2], file = many, attached = attached,
    expect = M.summaries(deep(many), attached) })
end
local appsLayout = { apps = {
  app("com.b", "beta", { win("1", "internal"), win("2", "external"), win("3", "internal") }),
  app("com.a", "Alpha", { win("1", "external2") }, true),
  app("com.c", "Gamma", {}),
  app("com.d", "alpha", { win("1", "external") }),
  { bundle = "com.e", windows = { win("1", "external3") } },
} }
add({ kind = "apps", name = "a mixed layout", layout = appsLayout, expect = M.apps(appsLayout) })
add({ kind = "apps", name = "no layout", expect = M.apps(nil) })

-- Rows.
local sums = M.summaries(deep(many), { internal = true, externals = 1 })
add({ kind = "rows", name = "top", level = "top", persists = true, here = "the built in display and one external display",
  summaries = sums, expect = M.topRows(true, "the built in display and one external display", sums) })
add({ kind = "rows", name = "top with nothing taken", level = "top", persists = true, here = "the built in display only",
  summaries = {}, expect = M.topRows(true, "the built in display only", {}) })
add({ kind = "rows", name = "top with no file", level = "top", persists = false, here = "", summaries = {},
  expect = M.topRows(false, "", {}) })
add({ kind = "rows", name = "scope", level = "scope", persists = true, summaries = sums, expect = M.scopeRows(true, sums) })
add({ kind = "rows", name = "scope with nothing taken", level = "scope", persists = true, summaries = {}, expect = M.scopeRows(true, {}) })
add({ kind = "rows", name = "scope with no file", level = "scope", persists = false, summaries = {}, expect = M.scopeRows(false, {}) })
local names = { "Dev", "Couch" }
local function exists(n) for _, x in ipairs(names) do if x == n then return true end end return false end
for _, q in ipairs({ "   ", "Desk", "  Desk  ", "Dev" }) do
  add({ kind = "rows", name = "top typed '" .. q .. "'", level = "top", persists = true, here = "the built in display only",
    summaries = sums, query = q, names = names, expect = M.topRows(true, "the built in display only", sums, q, exists) })
end
for _, q in ipairs({ "", "   ", "Desk", "  Desk  ", "Dev", "dev" }) do
  add({ kind = "rows", name = "new '" .. q .. "'", level = "new", query = q, names = names, expect = M.newRows(q, exists) })
  add({ kind = "rows", name = "rename Dev '" .. q .. "'", level = "rename", current = "Dev", query = q, names = names,
    expect = M.renameRows("Dev", q, exists) })
end
local appsSum = M.apps(appsLayout)
add({ kind = "rows", name = "apps", level = "apps", apps = appsSum, expect = M.appsRows(appsSum, nil) })
add({ kind = "rows", name = "apps of an empty layout", level = "apps", apps = {}, expect = M.appsRows({}, nil) })
add({ kind = "rows", name = "app included", level = "app", app = "Ghostty", excluded = false, expect = M.appRows("Ghostty", false) })
add({ kind = "rows", name = "app excluded", level = "app", app = "Ghostty", excluded = true, expect = M.appRows("Ghostty", true) })
add({ kind = "placeholder", name = "rename Dev", layout = "Dev", expect = M.renamePlaceholder("Dev") })
add({ kind = "placeholder", name = "rename a layout gone", expect = M.renamePlaceholder(nil) })

-- JSON, keys sorted, integers plain and other numbers exact.
local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2 ^ 53 then return string.format("%d", v) end
    return string.format("%.17g", v)
  end
  if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
  if #v > 0 or next(v) == nil then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = encode(x) end
    return "[" .. table.concat(parts, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = '"' .. k .. '": ' .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local lines = {}
for i, c in ipairs(cases) do lines[i] = "    " .. encode(c) end
local out = '{\n  "kind": "workspaces.model",\n  "about": "Workspaces roles, words, availability, frames, pairing, statuses, the report, the layouts file and every row, recorded from plugins/workspaces/model.lua by test/workspaces-record.lua, docs/DESIGN-APP-WORKSPACES.md.",\n  "cases": [\n' ..
  table.concat(lines, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/workspaces"')
local f = assert(io.open(here .. "fixtures/workspaces/model.json", "wb"))
f:write(out)
f:close()
print("workspaces, recorded " .. #cases .. " case(s)")
