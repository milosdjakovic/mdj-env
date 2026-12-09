-- The Lua runner for the language neutral fixtures, step 0.2 of docs/PLAN-STANDALONE.md.
--
-- A fixture is a JSON file under test/fixtures/<area>/, an input and the answer expected for it,
-- written so that a second implementation can read the same file. Olm.app's search is the one
-- that will, through `swift test`, and a behaviour moves into the app only when its fixtures pass
-- there. This runner keeps every fixture true of the Lua code, so the two can never drift apart
-- without one of them failing. The dry gate runs it, with no Hammerspoon and no test lock.
--
-- Every file names its kind at the top, and the kind says how a case is read.
--
--   rank.order     rows, a query and an optional rowLimit, through lib/chooser/rank.lua's
--                  apply with the shared fuzzy matcher of lib/chooser/match.lua. It expects the
--                  titles in order, and with more, what the limit cut.
--   rank.corpus    one list of rows and many queries, each expecting the 1 based places of the
--                  rows shown, in order. A corpus records what the code answered on the day it
--                  was written, rather than a rule, and its file says so.
--   queryassoc     steps over lib/queryassoc.lua, the launcher's learned memory.
--   launcher       the same steps plus the launcher's own, run through host/launcher's supplier
--                  and rank.apply exactly as the stage does.
--   filesearch.parse    a typed query through plugins/filesearch/query.lua's parse, with the
--                  file's own types table, expecting each field named, a field left out unchecked.
--   filesearch.narrows  two typed queries, expecting sameShape and narrows between their parses.
--   chooser.geometry  a screen frame, a previewPaneWidth and layout fields over the file's layout,
--                  through lib/chooser/providers/default/geometry.lua's resolve, expecting every
--                  rectangle it answers, the row count and the rows the viewport holds.
--   chooser.pane   a file search row and what the helper's peek found, through the preview pane's
--                  own Lua files over the widths the fixture measured, test/panefixture.lua,
--                  expecting every element the pane drew and its height.
--   stage.prefix   a level's prefix and its field's text through host/stage's _strip, expecting the
--                  query the source is asked or leave, a delete into the word.
--   bridge.transcript  a conversation over host/bridge's socket, each step a message sent and the
--                  answers expected, against a fake launcher the case describes, test/bridgereplay.lua.
--   calls          calls an existing test made into a module, recorded by fixtures-record.lua,
--                  each replayed and its answer compared, see fixtures-encode.lua for the shape.
--
-- A step is an object whose one name says what it does, see STEPS below. null in a fixture is
-- json.null and means absent, so a lead of null expects no leader.
--
-- Run it.
--   lua test/fixtures.lua            every fixture
--   lua test/fixtures.lua ranking    one area
--   lua test/fixtures.lua --record   write what the Lua answers now into every corpus, see record

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local spoon = here .. "../"
local json = assert(loadfile(here .. "json.lua"))()
local null = json.null

-- The whole of the application these modules need, the same four fields test/ranking.lua
-- stubs and for the same reasons, see its header.
local defaults, running = {}, {}
hs = {
  settings = {
    get = function(key) return defaults[key] end,
    set = function(key, value) defaults[key] = value end,
  },
  processInfo = { bundleID = "org.hammerspoon.Hammerspoon" },
  logger = {
    new = function()
      return setmetatable({}, { __index = function() return function() end end })
    end,
  },
  application = { runningApplications = function() return running end },
}

local fuzzy = assert(loadfile(spoon .. "lib/chooser/match.lua"))().fuzzy
local rank = assert(loadfile(spoon .. "lib/chooser/rank.lua"))()
local Q = assert(loadfile(spoon .. "lib/queryassoc.lua"))()
local Launcher = assert(loadfile(spoon .. "host/launcher/init.lua"))()
local fsquery = assert(loadfile(spoon .. "plugins/filesearch/query.lua"))()
local geometry = assert(loadfile(spoon .. "lib/chooser/providers/default/geometry.lua"))()
local Stage = assert(loadfile(spoon .. "host/stage/init.lua"))()
local enc = assert(loadfile(here .. "fixtures-encode.lua"))()
enc.use(json, assert(loadfile(spoon .. "lib/kbd.lua"))())

local SETTINGS_KEY = "fixtures.queryassoc"


-- Plain values for a message, a table as JSON like text.
local function show(v)
  if v == nil or v == null then return "null" end
  if type(v) == "string" then return string.format("%q", v) end
  if type(v) ~= "table" then return tostring(v) end
  local parts = {}
  if #v > 0 or next(v) == nil then
    for i = 1, #v do parts[i] = show(v[i]) end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do parts[#parts + 1] = show(tostring(k)) .. ":" .. show(v[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function same(a, b)
  if a == null then a = nil end
  if b == null then b = nil end
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- A row as a fixture writes it, JSON null fields dropped, so a supplier field is absent.
local function plain(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do if v ~= null then out[k] = plain(v) end end
  return out
end

local function titles(rows)
  local out = {}
  for i, row in ipairs(rows) do out[i] = row.title end
  return out
end

--------------------------------------------------------------------------------
-- rank.order and rank.corpus.
--------------------------------------------------------------------------------

local function runOrder(case)
  local rows = {}
  for i, r in ipairs(case.rows) do rows[i] = plain(r) end
  local search = case.rowLimit and { rowLimit = case.rowLimit } or nil
  local got, _, more = rank.apply(rows, case.query, fuzzy, search)
  local problems = {}
  if not same(titles(got), case.expect) then
    problems[#problems + 1] = "wanted " .. show(case.expect) .. ", got " .. show(titles(got))
  end
  if case.more ~= nil and not same(more, case.more) then
    problems[#problems + 1] = "cut wanted " .. show(case.more) .. ", got " .. show(more)
  end
  return problems
end

local function runCorpus(file)
  local rows = {}
  for i, r in ipairs(file.rows) do
    rows[i] = plain(r)
    rows[i]._place = i
  end
  local results = {}
  for _, case in ipairs(file.cases) do
    local got = rank.apply(rows, case.query, fuzzy)
    local places = {}
    for i, row in ipairs(got) do places[i] = row._place end
    local problems = {}
    if not same(places, case.expect) then
      problems[1] = "wanted " .. show(case.expect) .. ", got " .. show(places)
    end
    results[#results + 1] = { name = "query " .. show(case.query), problems = problems }
  end
  return results
end

--------------------------------------------------------------------------------
-- queryassoc and launcher, as steps.
--------------------------------------------------------------------------------

-- One world per case, a fresh store and, for a launcher case, the launcher reset the way
-- test/ranking.lua resets it.
local function newWorld(case, withLauncher)
  defaults, running = {}, {}
  if case.stored ~= nil then defaults[SETTINGS_KEY] = plain(case.stored) end
  local opts = plain(case.options or {})
  opts.settingsKey = SETTINGS_KEY
  local w = { assoc = Q.new(opts), opts = opts }
  if withLauncher then
    local l = Launcher
    l._assoc = w.assoc
    l._page = nil
    l._installedApps = nil
    l._predicates = {}
    l._queryProviders = {}
    l._orderedRowsCache = {}
    l._stage = nil
    w.launcher = l
  end
  return w
end

-- A catalog row as the launcher's _orderedRows holds it, see appRow in test/ranking.lua.
local function catalogRow(r)
  return { title = r.title, subTitle = r.subTitle or "", item = { kind = "app", bundleID = r.bundleID } }
end

local STEPS = {}

function STEPS.note(w, step)
  local q, key = step.note[1], step.note[2]
  for _ = 1, step.times or 1 do w.assoc.note(q, key) end
end

function STEPS.lead(w, step)
  local q, want = step.lead[1], step.lead[2]
  local got = w.assoc.orderFor(q)[1]
  if not same(got, want) then return "lead of " .. show(q) .. " wanted " .. show(want) .. ", got " .. show(got) end
end

function STEPS.order(w, step)
  local q, want = step.order[1], step.order[2]
  local got = w.assoc.orderFor(q)
  if not same(got, want) then return "order of " .. show(q) .. " wanted " .. show(want) .. ", got " .. show(got) end
end

-- prune hands the store the keys still present and a predicate claiming every key that starts
-- with claims, so a key the caller does not claim is left alone.
function STEPS.prune(w, step)
  local present, claims = plain(step.prune.present or {}), step.prune.claims or ""
  w.assoc.prune(present, function(key) return key:sub(1, #claims) == claims end)
end

function STEPS.reload(w)
  w.assoc = Q.new(w.opts)
  if w.launcher then w.launcher._assoc = w.assoc end
end

function STEPS.storedQueriesAtMost(w, step)
  local held = 0
  for _ in pairs(defaults[SETTINGS_KEY] or {}) do held = held + 1 end
  if held > step.storedQueriesAtMost then
    return "stored queries wanted at most " .. step.storedQueriesAtMost .. ", got " .. held
  end
end

local LAUNCHER = {}

function LAUNCHER.catalog(w, step)
  local rows = {}
  for i, r in ipairs(step.catalog) do rows[i] = catalogRow(r) end
  w.launcher._orderedRowsCache = rows
end

-- A query provider, the calculator or a hosted tool. It answers its rows when the query equals
-- when, or starts with prefix, and hosted says whether those rows replace the list.
function LAUNCHER.queryRows(w, step)
  local spec = step.queryRows
  local rows = plain(spec.rows)
  w.launcher._queryProviders = { { rows = function(_, q)
    local hit = (spec.when ~= nil and q == spec.when) or (spec.prefix ~= nil and q:sub(1, #spec.prefix) == spec.prefix)
    if not hit then return {} end
    local copy = {}
    for i, r in ipairs(rows) do copy[i] = plain(r) end
    return copy, spec.hosted == true
  end } }
end

function LAUNCHER.page(w, step)
  w.launcher._page = step.page ~= null and step.page or nil
end

function LAUNCHER.shown(w, step)
  local q, want = step.shown[1], step.shown[2]
  local got = titles(rank.apply(w.launcher:_commandRows(q), q, fuzzy))
  if not same(got, want) then return "shown for " .. show(q) .. " wanted " .. show(want) .. ", got " .. show(got) end
end

-- bonus expects the launcher's memory bonus for a query, every key named, null for none, and
-- nothing beyond the keys named.
function LAUNCHER.bonus(w, step)
  local q, want = step.bonus[1], step.bonus[2]
  local got = w.launcher:_memoryBonus(q)
  if not same(got, want) then return "bonus for " .. show(q) .. " wanted " .. show(want) .. ", got " .. show(got) end
end

-- supplierBonus expects the bonus the supplier hands over on the row at a place.
function LAUNCHER.supplierBonus(w, step)
  local q, at, want = step.supplierBonus[1], step.supplierBonus[2], step.supplierBonus[3]
  local row = w.launcher:_commandRows(q)[at]
  local got = row and row.bonus
  if not same(got, want) then return "supplier bonus at " .. at .. " wanted " .. show(want) .. ", got " .. show(got) end
end

-- pick is choosing a row with the query in the field, which is when the launcher records.
function LAUNCHER.pick(w, step)
  local q, item = step.pick[1], plain(step.pick[2])
  w.launcher._stage = { query = function() return q end }
  w.launcher:_noteAssociation(item)
end

function LAUNCHER.installed(w, step)
  local set = {}
  for _, id in ipairs(step.installed) do set[id] = true end
  w.launcher._installedApps = set
end

function LAUNCHER.running(_, step)
  running = {}
  for i, id in ipairs(step.running) do running[i] = { bundleID = function() return id end } end
end

function LAUNCHER.pruneApps(w)
  w.launcher:_pruneAssociations()
end

local function runSteps(case, withLauncher)
  local w = newWorld(case, withLauncher)
  local problems = {}
  for n, step in ipairs(case.steps) do
    local name = next(step)
    if name == "times" then name = next(step, name) end
    local fn = STEPS[name] or (withLauncher and LAUNCHER[name])
    if not fn then
      problems[#problems + 1] = "step " .. n .. " is not a step this kind knows, " .. show(name)
      break
    end
    local problem = fn(w, step)
    if problem then problems[#problems + 1] = "step " .. n .. ", " .. problem end
  end
  return problems
end

--------------------------------------------------------------------------------
-- Finding and running the files.
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- filesearch.parse and filesearch.narrows.
--------------------------------------------------------------------------------

local function runParse(case, file)
  local got = fsquery.parse(case.raw, plain(file.types))
  local problems = {}
  local names = {}
  for k in pairs(case.expect) do names[#names + 1] = k end
  table.sort(names)
  for _, k in ipairs(names) do
    if not same(got[k], case.expect[k]) then
      problems[#problems + 1] = k .. " wanted " .. show(case.expect[k]) .. ", got " .. show(got[k])
    end
  end
  return problems
end

local function runNarrows(case, file)
  local types = plain(file.types)
  local a, b = fsquery.parse(case.prev, types), fsquery.parse(case.next, types)
  local problems = {}
  local shape, narrows = fsquery.sameShape(a, b), fsquery.narrows(a, b)
  if shape ~= case.sameShape then problems[#problems + 1] = "sameShape wanted " .. show(case.sameShape) .. ", got " .. show(shape) end
  if narrows ~= case.narrows then problems[#problems + 1] = "narrows wanted " .. show(case.narrows) .. ", got " .. show(narrows) end
  return problems
end

-- chooser.fielduses, recorded by test/fielduses-record.lua, what the swift chooser's field reads for
-- one key code and set of modifiers, asked again of the engine over the field's table.
local fieldUsesEngine, fieldKeysTable
local function runFieldUses(case)
  fieldUsesEngine = fieldUsesEngine or dofile(spoon .. "lib/chooser/engine/init.lua")
  fieldKeysTable = fieldKeysTable or dofile(spoon .. "lib/chooser/providers/swift/fieldkeys.lua")
  local mods = {}
  for i, m in ipairs(case.mods or {}) do mods[i] = m end
  local got = fieldUsesEngine.uses(case.code, mods, fieldKeysTable.resolve)
  local want = case.uses
  if want == null then want = nil end
  if got ~= want then return { "uses wanted " .. tostring(want) .. ", got " .. tostring(got) } end
  return {}
end

-- surfaces.data, recorded by test/surfacedata.lua, each list's owner and its icons, read again from
-- the manifests, so a manifest changed without recording again fails here.
local surfaceData
local function runSurfaceData(case)
  surfaceData = surfaceData or dofile(spoon .. "test/surfacedata.lua")(spoon)
  local problems = {}
  if not same(surfaceData.owners, plain(case.owners)) then problems[#problems + 1] = "the owners differ from the manifests" end
  if not same(surfaceData.icons, plain(case.icons)) then problems[#problems + 1] = "the icons differ from the manifests" end
  return problems
end

-- sheets.model, recorded by test/sheets-record.lua, each leader's sheet rows handed to
-- host/leadersheet's ownSections again, every live group answering what was recorded.
local sheetHost, sheetKbd
local function sheetPlain(v)
  if v == null then return nil end
  if type(v) == "table" then
    local out = {}
    for k, x in pairs(v) do out[k] = sheetPlain(x) end
    return out
  end
  return v
end
-- A number spelled one way whether it arrived as 1 or 1.0.
local function sheetNum(v) return type(v) == "number" and string.format("%.6g", v) or tostring(v) end
local function runSheets(case)
  if not sheetHost then
    -- The host names hs.logger at load, and only its log lines need it.
    local saved = rawget(_G, "hs")
    _G.hs = saved or { logger = { new = function() return { w = function() end, i = function() end, e = function() end } end } }
    sheetHost = dofile(spoon .. "host/leadersheet/init.lua")
    sheetKbd = dofile(spoon .. "lib/kbd.lua")
    _G.hs = saved
  end
  local missing = {}
  for _, b in ipairs(sheetPlain(case.missing) or {}) do missing[b] = true end
  local rows = {}
  for i, r in ipairs(sheetPlain(case.rows) or {}) do
    local group = r.group
    if type(group) == "table" and group["$live"] ~= nil then
      local answer = group["$live"]
      if answer == false then answer = nil end
      group = function() return answer end
    end
    rows[i] = { key = r.key, mods = r.mods, action = r.action, description = r.description, when = r.when,
      group = group, app = r.app, owner = r.owner }
  end
  local orders = sheetPlain(case.orders) or {}
  local entries = sheetHost.ownSections(rows, {
    glyphFor = function(key, m) return sheetKbd.binding(key, m) end,
    layout = sheetPlain(case.layout) or {},
    appInfo = function(bundle)
      if missing[bundle] then return nil end
      return { name = "App " .. bundle, icon = bundle }
    end,
    orderOf = function(owner) local o = orders[owner]; if o == false then return nil end; return o end,
    ownOrder = sheetPlain(case.ownOrder),
  })
  local got = {}
  for _, entry in ipairs(entries) do
    local live = type(entry) == "function"
    for _, section in ipairs(live and entry() or { entry }) do
      local srows = {}
      for _, r in ipairs(section.rows or {}) do
        local names = {}
        for _, k in ipairs(r.badge.keys) do names[#names + 1] = k.name end
        srows[#srows + 1] = table.concat(names, "+") .. "|" .. tostring(r.label) .. "|" .. tostring(r.icon or "")
          .. "|" .. tostring(r.when or "")
      end
      got[#got + 1] = table.concat({ tostring(live), tostring(section.title), sheetNum(section.alpha),
        sheetNum(section.titleAlpha), tostring(section.icons), sheetNum(section.columns), sheetNum(section.colWidth),
        sheetNum(section.iconSize), table.concat(srows, ";") }, " ")
    end
  end
  local want = {}
  for _, section in ipairs(sheetPlain(case.sections) or {}) do
    local srows = {}
    for _, r in ipairs(section.rows or {}) do
      local names = {}
      for _, k in ipairs((r.badge or {})["$chord"] or {}) do names[#names + 1] = k["$key"].name end
      srows[#srows + 1] = table.concat(names, "+") .. "|" .. tostring(r.label) .. "|" .. tostring(r.icon or "")
        .. "|" .. tostring(r.when or "")
    end
    want[#want + 1] = table.concat({ tostring(section.live), tostring(section.title), sheetNum(section.alpha),
      sheetNum(section.titleAlpha), tostring(section.icons), sheetNum(section.columns), sheetNum(section.colWidth),
      sheetNum(section.iconSize), table.concat(srows, ";") }, " ")
  end
  local a, b = table.concat(got, "\n"), table.concat(want, "\n")
  if a ~= b then return { "sections differ, got\n" .. a .. "\nwanted\n" .. b } end
  return {}
end

local function runGeometry(case, file)
  local layout = plain(file.layout)
  for k, v in pairs(plain(case.layout) or {}) do layout[k] = v end
  local pp = case.previewPaneWidth
  if pp == null then pp = nil end
  local fit = case.fitRows
  if fit == null then fit = nil end
  local got = geometry.resolve(plain(case.screen), layout, pp, fit)
  local problems = {}
  local names = {}
  for k in pairs(case.expect) do names[#names + 1] = k end
  table.sort(names)
  for _, k in ipairs(names) do
    local want = case.expect[k]
    if want ~= null then want = plain(want) end
    if not same(got[k], want) then
      problems[#problems + 1] = k .. " wanted " .. show(case.expect[k]) .. ", got " .. show(got[k])
    end
  end
  return problems
end

-- chooser.pane, the file search preview pane laid out again by the Lua code over the widths and font
-- metrics the fixture recorded, test/panefixture.lua, one runner per file since it loads the pane's
-- files fresh. A width the recording never measured fails the case, since the layout then asked
-- something new and the fixture is to be recorded again, test/fixtures-pane-record.lua.
local paneHarness = assert(loadfile(here .. "panefixture.lua"))()
local paneRunners = {}
local function runPane(case, file)
  local runner = paneRunners[file]
  if not runner then
    local sizes, fonts = file.measured.sizes, file.measured.fonts
    local function key(font, size) return tostring(font) .. "|" .. string.format("%g", size) end
    runner = paneHarness.new(spoon, {
      size = function(str, style)
        local w = (sizes[key(style.font, style.size)] or {})[str]
        if w == nil then error("the recording never measured " .. show(str) .. " in " .. key(style.font, style.size), 0) end
        return { w = w, h = 0 }
      end,
      info = function(f)
        local m = fonts[key(f.name, f.size)]
        if m == nil then error("the recording holds no metrics for " .. key(f.name, f.size), 0) end
        return m
      end,
    }, { home = file.home, now = file.now })
    paneRunners[file] = runner
  end
  local spec = { frame = plain(file.frame), limits = plain(file.limits), emptyText = file.emptyText }
  local input = { path = case.path ~= null and case.path or nil, isDir = case.isDir == true,
    seen = paneHarness.plain(case.seen, null), picture = paneHarness.plain(case.picture, null) }
  local got = runner.run(input, paneHarness.plain(file.tokens[case.half], null), spec)
  return paneHarness.compare(paneHarness.plain(case.expect, null), got)
end

-- A leader's cheat sheet laid out again over the recorded measurements, step 8.6d3, every element
-- held to the one recorded, numbers within a millionth.
local gridHarness = assert(loadfile(here .. "sheetgridfixture.lua"))()
local gridRunners = {}
local function sameValue(want, got, at, out)
  if #out >= 5 then return end
  if type(want) == "number" and type(got) == "number" then
    if math.abs(want - got) > 1e-6 then out[#out + 1] = at .. " wanted " .. show(want) .. ", got " .. show(got) end
  elseif type(want) == "table" and type(got) == "table" then
    for k, v in pairs(want) do sameValue(v, got[k], at .. "." .. tostring(k), out) end
    for k, v in pairs(got) do
      if want[k] == nil then out[#out + 1] = at .. "." .. tostring(k) .. " not recorded, got " .. show(v) end
    end
  elseif want ~= got then
    out[#out + 1] = at .. " wanted " .. show(want) .. ", got " .. show(got)
  end
end
local function gridRunner(file)
  local runner = gridRunners[file]
  if not runner then
    local sizes, fonts = file.measured.sizes, file.measured.fonts
    local function key(font, size) return tostring(font) .. "|" .. string.format("%g", size) end
    runner = gridHarness.new(spoon, {
      size = function(str, style)
        local w = (sizes[key(style.font, style.size)] or {})[str]
        if w == nil then error("the recording never measured " .. show(str) .. " in " .. key(style.font, style.size), 0) end
        return { w = w, h = 0 }
      end,
      info = function(f)
        local m = fonts[key(f.name, f.size)]
        if m == nil then error("the recording holds no metrics for " .. key(f.name, f.size), 0) end
        return m
      end,
    })
    gridRunners[file] = runner
  end
  return runner
end
local function runSheetGrid(case, file)
  local runner = gridRunner(file)
  local c = plain(case)
  local got = runner.run(c, plain(file.tokens[case.half]), c.padding)
  local out = {}
  sameValue(c.expect, got, "sheet", out)
  return out
end
-- A toast laid out again over the recorded measurements, step 8.7, test/fixtures-toast-record.lua's.
local function runToast(case, file)
  local c = plain(case)
  local got = gridRunner(file).toast(c.case, plain(file.tokens[c.case.half]))
  local out = {}
  sameValue(c.expect, got, "toast", out)
  return out
end

--------------------------------------------------------------------------------
-- calls.
--------------------------------------------------------------------------------

-- A module named on a case, loaded once from the spoon.
local modules = {}
local function moduleAt(path)
  if modules[path] == nil then modules[path] = assert(loadfile(spoon .. path))() end
  return modules[path]
end

local function runCall(case)
  local m = moduleAt(case.module)
  local fn = type(m) == "table" and m[case.fn]
  if type(fn) ~= "function" then return { case.module .. " has no function " .. tostring(case.fn) } end
  local args = table.pack(enc.unpackTree(case.args))
  local returns = table.pack(fn(table.unpack(args, 1, args.n)))
  local got, want = enc.text(enc.encode(returns)), enc.text(case.returns)
  if got == want and case.after ~= nil then
    got, want = enc.text(enc.encode(args)), enc.text(case.after)
  end
  if got ~= want then
    local at = 1
    while at <= #want and got:sub(at, at) == want:sub(at, at) do at = at + 1 end
    local from = math.max(1, at - 60)
    return { "answer differs at character " .. at .. ", wanted ..." .. want:sub(from, at + 60)
      .. "... got ..." .. got:sub(from, at + 60) .. "..." }
  end
  return {}
end

-- The bridge's transcripts, step 2.2, replayed by their own module, loaded only when a file asks.
local replayModule
local function bridgeReplay()
  replayModule = replayModule or assert(loadfile(here .. "bridgereplay.lua"))()
  return replayModule
end

-- stage.prefix, the field of a level a typed word reached, through the stage's own _strip over a
-- stand in for the stack, which holds the case's prefix on its current level.
local function runPrefix(case)
  local prefix = case.prefix ~= "" and case.prefix or nil
  local got = Stage._strip({ _current = function() return "level" end,
    _prefixOf = function(_, p) return p == "level" and prefix or nil end }, case.field)
  if case.expect.leave == true then
    if got ~= nil then return { "wanted leave, got the query " .. show(got) } end
  elseif got ~= case.expect.query then
    return { "query wanted " .. show(case.expect.query) .. ", got " .. show(got) }
  end
  return {}
end

-- The chord engine's driven repeat, fixture 0.3f, run on the virtual clock test/repeattiming.lua
-- records it with, each run's start in milliseconds and its depth compared.
local function runRepeat(case)
  local got = assert(loadfile(here .. "repeatclock.lua"))().run(case)
  local function line(runs)
    local out = {}
    for _, r in ipairs(runs) do out[#out + 1] = math.floor(r.at * 1000 + 0.5) .. "ms:" .. r.depth end
    return table.concat(out, " ")
  end
  local want, mine = line(case.runs or {}), line(got)
  if want ~= mine then return { "wanted " .. want .. ", got " .. mine } end
  return {}
end

-- The held key's whole timeline, step 8.6e2, run on the virtual clock test/chordtiming.lua records
-- it with, every line compared in order.
local function runChord(case)
  local clock = assert(loadfile(here .. "chordclock.lua"))()
  local got = {}
  for _, l in ipairs(clock.run(case)) do got[#got + 1] = l.at .. " " .. l.what end
  local want = case.timeline or {}
  for i = 1, math.max(#want, #got) do
    if want[i] ~= got[i] then
      return { "line " .. i .. " wanted " .. tostring(want[i]) .. ", got " .. tostring(got[i]) }
    end
  end
  return {}
end

-- windows.plan, where a window action puts the focused window, plugins/windowmanager/plan.lua,
-- recorded by test/windowplan-record.lua. Numbers compare within a millionth.
local windowPlan = assert(loadfile(here .. "../plugins/windowmanager/plan.lua"))()
local function near(a, b)
  if a == null then a = nil end
  if b == null then b = nil end
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-6 end
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not near(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function runWindowPlan(case)
  local got = windowPlan.plan(case.action, plain(case.input))
  local want = case.expect ~= null and plain(case.expect) or nil
  if not near(got, want) then return { "wanted " .. show(case.expect) .. ", got " .. show(got) } end
  return {}
end

-- keepawake.rows, the keep awake row, plugins/caffeinate/rows.lua, recorded by
-- test/keepawake-record.lua, at the file's moment in UTC.
local keepAwakeRows = assert(loadfile(here .. "../plugins/caffeinate/rows.lua"))()
local function runKeepAwake(case, file)
  local status = plain(case.status)
  local row = keepAwakeRows.line(case.query, status, keepAwakeRows.utcClock(file.now))
  local got = { title = row.title, subtitle = row.subTitle, icon = row.icon, choice = row.item }
  if not near(got, plain(case.expect)) then return { "wanted " .. show(case.expect) .. ", got " .. show(got) } end
  return {}
end

-- menusearch.rows, Menu Search's rows, keys, the order runs give and bundle file names, replayed
-- against plugins/menusearch/rows.lua and lib/recency.lua, as test/menusearch-record.lua recorded them.
local menuRows = assert(loadfile(spoon .. "plugins/menusearch/rows.lua"))()
local menuKbd = assert(loadfile(spoon .. "lib/kbd.lua"))()
local menuRecency = assert(loadfile(spoon .. "lib/recency.lua"))()
local menuKeyed = setmetatable({}, { __mode = "k" })
local function runMenuSearch(case, file)
  local keyed = menuKeyed[file]
  if not keyed then
    local list = {}
    for _, c in ipairs(file.cases) do
      if c.kind == "row" then
        local char = c.char ~= "" and c.char or nil
        list[#list + 1] = { path = plain(c.path), shortcut = menuRows.shortcut(menuKbd, char, plain(c.mods)) }
      end
    end
    keyed = menuRows.keyedList(list)
    menuKeyed[file] = keyed
  end
  local got
  if case.kind == "row" then
    local at = 0
    for _, c in ipairs(file.cases) do
      if c.kind == "row" then at = at + 1 end
      if c == case then break end
    end
    local row = menuRows.buildRow(keyed[at], nil, nil)
    got = { key = keyed[at].key, title = row.title, subtitle = row.subTitle, filterText = row.filterText,
      keywords = row.keywords }
  elseif case.kind == "order" then
    local key = "fixtures.menusearch"
    hs.settings.set(key, nil)
    local rec = menuRecency.new({ settingsKey = key, limit = case.limit > 0 and case.limit or nil })
    for _, k in ipairs(case.touches) do rec.touch(k) end
    local order = {}
    for i, k in ipairs(rec.order(keyed, function(x) return x.key end)) do order[i] = k.key end
    got = { order = order, recent = hs.settings.get(key) or {} }
  else
    local name = menuRows.encodeBundleId(case.bundle)
    got = { name = name, back = menuRows.decodeBundleId(name) }
  end
  if not near(got, plain(case.expect)) then return { "wanted " .. show(case.expect) .. ", got " .. show(got) } end
  return {}
end

-- workspaces.model, Workspaces' pure half, replayed against plugins/workspaces/model.lua as
-- test/workspaces-record.lua recorded it, docs/DESIGN-APP-WORKSPACES.md.
local wsModel = assert(loadfile(spoon .. "plugins/workspaces/model.lua"))()
local function runWorkspaces(case)
  local c = plain(case)
  local got
  if c.kind == "roles" then got = wsModel.roles(c.screens)
  elseif c.kind == "topology" then got = wsModel.topologyLabel(c.topology)
  elseif c.kind == "role" then got = wsModel.roleLabel(c.role)
  elseif c.kind == "availability" then
    local ok, reason = wsModel.availability(c.layout, c.attached)
    got = { available = ok, reason = reason }
  elseif c.kind == "unit" then got = wsModel.unitRect(c.frame, c.visible)
  elseif c.kind == "place" then got = wsModel.fromUnit(c.unit, c.visible)
  elseif c.kind == "landed" then got = wsModel.landed(c.after, c.wanted, c.screens)
  elseif c.kind == "pair" then got = wsModel.pair(c.recorded, c.live)
  elseif c.kind == "status" then
    local status = wsModel.status(c.counts)
    got = { status = status, detail = wsModel.statusDetail({ status = status, placed = c.counts.placed, recorded = c.counts.recorded }) }
  elseif c.kind == "report" then got = wsModel.report(c.layout, c.rows)
  elseif c.kind == "valid" then got = wsModel.validFile(c.read)
  elseif c.kind == "recordable" then got = wsModel.recordable(c.bundle)
  elseif c.kind == "store" then
    local file, answers = c.file, {}
    for i, s in ipairs(c.steps) do
      local a, b
      if s.op == "add" then a, b = wsModel.add(file, s.name, s.snapshot, s.id, s.taken)
      elseif s.op == "update" then a, b = wsModel.update(file, s.id, s.snapshot, s.taken)
      elseif s.op == "setExcluded" then a, b = wsModel.setExcluded(file, s.id, s.bundle, s.excluded)
      elseif s.op == "rename" then a, b = wsModel.rename(file, s.id, s.name)
      elseif s.op == "remove" then a, b = wsModel.remove(file, s.id) end
      answers[i] = { ok = a ~= nil and a ~= false, value = type(a) == "string" and a or nil, message = b }
    end
    got = { answers = answers, file = file }
  elseif c.kind == "summaries" then got = wsModel.summaries(c.file, c.attached)
  elseif c.kind == "apps" then got = wsModel.apps(c.layout)
  elseif c.kind == "placeholder" then got = wsModel.renamePlaceholder(c.layout)
  elseif c.kind == "rows" then
    local function exists(n) for _, x in ipairs(c.names or {}) do if x == n then return true end end return false end
    if c.level == "top" then got = wsModel.topRows(c.persists, c.here, c.summaries, c.query, exists)
    elseif c.level == "scope" then got = wsModel.scopeRows(c.persists, c.summaries)
    elseif c.level == "new" then got = wsModel.newRows(c.query, exists)
    elseif c.level == "rename" then got = wsModel.renameRows(c.current, c.query, exists)
    elseif c.level == "apps" then got = wsModel.appsRows(c.apps, nil)
    elseif c.level == "app" then got = wsModel.appRows(c.app, c.excluded) end
  end
  local want = c.expect
  if (got == nil) ~= (want == nil) or (got ~= nil and not near(got, want)) then
    return { c.kind .. " " .. tostring(c.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- clipboard.model, Clipboard History's pure half, replayed against plugins/clipboard/model.lua as
-- test/clipboard-record.lua recorded it, docs/DESIGN-APP-CLIPBOARD.md.
local cbModel = assert(loadfile(spoon .. "plugins/clipboard/model.lua"))()
local function cbTitles(list)
  local out = {}
  for i, e in ipairs(list) do out[i] = e.title end
  return out
end
local function runClipboard(case)
  local c = plain(case)
  local got
  if c.kind == "oneLine" then got = cbModel.oneLine(c.text, c.n)
  elseif c.kind == "path" then got = { basename = cbModel.basename(c.path), ext = cbModel.fileExt(c.path) }
  elseif c.kind == "age" then got = { text = cbModel.relTime(c.ts, c.now), changes = cbModel.relTimeChanges(c.ts, c.now) }
  elseif c.kind == "size" then got = cbModel.humanSize(c.n)
  elseif c.kind == "readText" then got = cbModel.readText(c.text, c.now)
  elseif c.kind == "textEntry" then got = cbModel.textEntry(c.text, c.now)
  elseif c.kind == "urlEntry" then got = cbModel.urlEntry(c.text, c.now)
  elseif c.kind == "fileEntry" then got = cbModel.fileEntry(c.paths, c.now)
  elseif c.kind == "imageEntry" then got = cbModel.imageEntry(c.w, c.h, c.imageName, c.now)
  elseif c.kind == "appendText" then got = cbModel.appendText(c.old, c.piece, c.sep)
  elseif c.kind == "key" then got = cbModel.key(c.entry) or false
  elseif c.kind == "store" then
    local list, answers = c.start, {}
    for i, st in ipairs(c.steps) do
      local a = {}
      if st.op == "add" then
        local stored, new = cbModel.add(list, st.entry)
        a = { title = stored.title, new = new }
      elseif st.op == "moveToFront" then
        a = { moved = cbModel.moveToFront(list, plain(st.entry or list[st.at]), st.now) }
      elseif st.op == "replaceText" then
        local h, dropped = cbModel.replaceText(list, plain(st.entry or list[st.at]), cbModel.textEntry(st.text, st.now))
        a = { title = h and h.title or false, dropped = cbTitles(dropped) }
      elseif st.op == "removeWhere" then
        a = { removed = cbTitles(cbModel.removeWhere(list, cbModel.prunePredicate(st.item, c.now))) }
      elseif st.op == "reapCount" then a = { removed = cbTitles(cbModel.reapCount(list, st.max)) }
      elseif st.op == "dedupe" then a = { removed = cbTitles(cbModel.dedupe(list)) } end
      answers[i] = a
    end
    got = { answers = answers, list = list }
  elseif c.kind == "query" then
    local kind, rest = cbModel.parseQuery(c.query)
    got = { kind = kind or false, rest = rest, search = cbModel.searchText(c.query, "history"),
      prune = cbModel.searchText(c.query, "prune") }
  elseif c.kind == "row" then
    local there = {}
    for _, p in ipairs(c.existing or {}) do there[p] = true end
    local badge = c.entry.kind == "file" and cbModel.fileBadge(c.entry, function(p) return there[p] == true end) or nil
    got = cbModel.row(c.entry, c.at, c.count, c.now, c.pos, c.pieces, badge)
  elseif c.kind == "span" then
    local value, status = cbModel.parseSpan(c.query)
    got = { value = value or false, status = status or false, label = value and value.secs and cbModel.spanLabel(value.secs) or false }
  elseif c.kind == "pruneRows" then got = cbModel.pruneRows(c.history, c.query, c.now)
  elseif c.kind == "prunePreview" then
    local facts, body = cbModel.prunePreview(c.item, c.history, c.now, function(ts) return "@" .. ts end)
    got = { facts = facts or false, body = body or false }
  elseif c.kind == "pruneMessage" then got = cbModel.pruneMessage(c.item, c.removed, c.left)
  elseif c.kind == "color" then
    local col = cbModel.parseColor(c.text)
    got = { color = col or false, reps = col and cbModel.colorReps(col) or false }
  elseif c.kind == "facts" then got = cbModel.factsText(c.facts)
  else return { "unknown kind " .. tostring(c.kind) } end
  local want = c.expect
  if (got == nil) ~= (want == nil) or (got ~= nil and not near(got, want)) then
    return { c.kind .. " " .. tostring(c.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- emoji.model, the Emoji picker's pure half, replayed against plugins/emoji/model.lua as
-- test/emoji-record.lua recorded it, docs/DESIGN-APP-EMOJI.md.
local emModel = assert(loadfile(spoon .. "plugins/emoji/model.lua"))()
local function runEmoji(case)
  local c = plain(case)
  local got
  if c.kind == "row" then got = emModel.row(c.entry)
  elseif c.kind == "keywords" then got = { keywords = emModel.keywords(c.entry), names = emModel.aliases(c.entry) }
  elseif c.kind == "memory" then
    local mem, set, steps = c.start, {}, {}
    for _, g in ipairs(c.known) do set[g] = true end
    for _, g in ipairs(c.picks) do
      emModel.promote(mem, g)
      steps[#steps + 1] = { mem = plain(mem), recent = emModel.recent(mem, function(x) return set[x] == true end) }
    end
    got = steps
  elseif c.kind == "order" then got = emModel.order(c.data, c.mem)
  elseif c.kind == "dataset" then
    local data = assert(loadfile(spoon .. c.path))()
    got = { count = #data, digest = emModel.digest(data), first = data[1], last = data[#data] }
  elseif c.kind == "reader" then
    local ok, read = pcall(function() return assert(load(c.text))() end)
    if not ok then
      local kept = {}
      for line in c.text:gmatch("[^\n]+") do
        local f = load("return " .. line:gsub(",$", ""))
        local okLine, entry = pcall(function() return f and f() end)
        if okLine and type(entry) == "table" then kept[#kept + 1] = entry end
      end
      read = kept
    end
    got = read
  else return { "unknown kind " .. tostring(c.kind) } end
  if not near(got, c.expect) then
    return { c.kind .. " " .. tostring(c.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- inputsources.model, the Input Sources list's pure half and lib/recency's order, recorded by
-- test/inputsources-record.lua, docs/DESIGN-APP-INPUT-SOURCES.md, replayed against the same files,
-- the order through a stand-in for hs.settings put back after each case.
local isModel = assert(loadfile(spoon .. "plugins/inputsources/model.lua"))()
local isRecency = assert(loadfile(spoon .. "lib/recency.lua"))()
local function runInputSources(case)
  local c = plain(case)
  local got
  if c.kind == "rows" then
    local list = isModel.sources(c.layouts, c.methods, c.current)
    local led = isModel.leadCurrent(plain(list))
    got = { sources = list, led = led, rows = isModel.rows(led) }
  elseif c.kind == "recency" then
    local saved = rawget(_G, "hs")
    local store = { k = plain(c.start) }
    hs = { settings = { get = function() return store.k end, set = function(_, v) store.k = v end } }
    local r = isRecency.new({ settingsKey = "k", limit = c.limit })
    local function ordered() return r.order(plain(c.items), function(x) return x end) end
    got = { { order = plain(store.k), ordered = ordered() } }
    for _, t in ipairs(c.touches) do
      r.touch(t)
      got[#got + 1] = { order = plain(store.k), ordered = ordered() }
    end
    hs = saved
  else return { "unknown kind " .. tostring(c.kind) } end
  if not near(got, c.expect) then
    return { c.kind .. " " .. tostring(c.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- textcase.model, the Text Case list's pure half and every case's transform, recorded by
-- test/textcase-record.lua, docs/DESIGN-APP-TEXT-CASE.md, replayed against the same files.
local tcTransforms = assert(loadfile(spoon .. "plugins/textcase/transforms.lua"))()
local tcModel = assert(loadfile(spoon .. "plugins/textcase/model.lua"))()
local function tcOrdered(order)
  if not order then return tcTransforms end
  local byId, out = {}, {}
  for _, t in ipairs(tcTransforms) do byId[t.id] = t end
  for i, id in ipairs(order) do out[i] = byId[id] end
  return out
end
local function runTextCase(case)
  local c = plain(case)
  local got
  if c.kind == "transforms" then
    got = {}
    for _, t in ipairs(tcTransforms) do got[t.id] = t.fn(c.text) end
  elseif c.kind == "preview" then got = tcModel.preview(c.text)
  elseif c.kind == "rows" then got = tcModel.rows(c.text, tcOrdered(c.order))
  elseif c.kind == "sample" then got = tcModel.sampleRows(tcOrdered(c.order))
  elseif c.kind == "catalog" then
    got = {}
    for i, t in ipairs(tcTransforms) do got[i] = { id = t.id, name = t.name } end
  elseif c.kind == "constants" then
    got = { sample = tcModel.SAMPLE, detail = tcModel.DETAIL, detailNoSelection = tcModel.DETAIL_NO_SELECTION,
      previewMax = tcModel.PREVIEW_MAX }
  else return { "unknown kind " .. tostring(c.kind) } end
  if not near(got, c.expect) then
    return { c.kind .. " " .. tostring(c.name or c.text) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- displayprofiles.model, Display Profiles' pure half, recorded by test/displayprofiles-record.lua,
-- docs/DESIGN-APP-DISPLAY-PROFILES.md, replayed through the same calls.
local dpModel = assert(loadfile(spoon .. "plugins/displayprofiles/model.lua"))()
local dpCalls = assert(loadfile(here .. "displayprofiles-calls.lua"))()
local function runDisplayProfiles(case)
  local got = dpCalls.answer(dpModel, case.kind, plain(case.input))
  if not near(got, plain(case.expect)) then
    return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- vpn.model, the VPN plugin's pure half, recorded by test/vpn-record.lua, docs/DESIGN-APP-VPN.md,
-- replayed through the same calls.
local vpnModel = assert(loadfile(spoon .. "plugins/vpn/model.lua"))()
local vpnCalls = assert(loadfile(here .. "vpn-calls.lua"))()
local function runVpn(case)
  local got = vpnCalls.answer(vpnModel, case.kind, plain(case.input))
  if not near(got, plain(case.expect)) then
    return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- wifi.model, the Wi-Fi plugin's pure half, recorded by test/wifi-record.lua,
-- docs/DESIGN-APP-WIFI.md, replayed through the same calls.
local wifiModel = assert(loadfile(spoon .. "plugins/wifi/model.lua"))()
local wifiCalls = assert(loadfile(here .. "wifi-calls.lua"))()
local function runWifi(case)
  local got = wifiCalls.answer(wifiModel, case.kind, plain(case.input))
  if not near(got, plain(case.expect)) then
    return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- audio.model and volume.model, the Audio and Volume plugins' pure halves, recorded by
-- test/audio-record.lua and test/volume-record.lua, docs/DESIGN-APP-AUDIO.md, replayed through the
-- same calls.
local function replayer(name)
  local model = assert(loadfile(spoon .. "plugins/" .. name .. "/model.lua"))()
  local callsOf = assert(loadfile(here .. name .. "-calls.lua"))()
  return function(case)
    local got = callsOf.answer(model, case.kind, plain(case.input))
    if not near(got, plain(case.expect)) then
      return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
    end
    return {}
  end
end
local runAudio, runVolume, runDock = replayer("audio"), replayer("volume"), replayer("dockautohide")
-- speedtest.model, the Speed Test plugin's pure half, docs/DESIGN-APP-SPEEDTEST.md.
local runSpeedTest = replayer("speedtest")
-- processes.model, the Processes plugin's pure half, docs/DESIGN-APP-PROCESSES.md.
local runProcesses = replayer("processes")
-- obsidian.model, the Obsidian plugin's pure half, docs/DESIGN-APP-OBSIDIAN.md.
local runObsidian = replayer("obsidian")
-- tmuxsessions.model, Tmux Sessions run over a stand in hs, step 9.2c4, docs/DESIGN-APP-TMUX.md.
local tmuxCalls = assert(loadfile(here .. "tmuxsessions-calls.lua"))()
local function runTmux(case)
  local ok, got = pcall(tmuxCalls.answer, case.kind, plain(case.input))
  if not ok then return { case.kind .. " " .. tostring(case.name) .. " raised " .. tostring(got) } end
  if not near(got, plain(case.expect)) then
    return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end
-- browsertabs.model, the Browser tabs plugin's pure half, docs/DESIGN-APP-BROWSERTABS.md.
local runBrowserTabs = replayer("browsertabs")
-- capture.model, Screen Capture's pure half, docs/DESIGN-APP-CAPTURE.md.
local runCapture = replayer("capture")
-- settings.model, Olm Settings' pure half in lib/settings.lua, step 8.4a, docs/DESIGN-APP-SETTINGS.md.
local settingsModel = assert(loadfile(spoon .. "lib/settings.lua"))()
local settingsCalls = assert(loadfile(here .. "settings-calls.lua"))()
-- look, the look Olm.app draws with, recorded inside Hammerspoon by test/look-record.lua and
-- replayed here with every font measurement answered from the case, step 8.5a. The kit asks which
-- half the system is on for the motion, the same on both halves, and lib/panel.lua names hs.screen
-- as it loads, so those two are answered, laid over any hs another replay left in place.
local lookRecord = assert(loadfile(here .. "look-record.lua"))()
local function runLook(case)
  local before = rawget(_G, "hs")
  _G.hs = setmetatable({ host = { interfaceStyle = function() return "Dark" end }, screen = {} },
    { __index = before })
  local ok, got, unasked = pcall(lookRecord.replay, spoon, plain(case))
  _G.hs = before
  if not ok then return { tostring(case.name) .. ", " .. tostring(got) } end
  if #unasked > 0 then return { tostring(case.name) .. ", asked what the recording never did, " .. unasked[1] } end
  if not near(got, plain(case.expect.value)) then
    return { tostring(case.name) .. ", the Lua answers a look other than the one recorded, record it again with "
      .. "test/look-record.lua" }
  end
  return {}
end

local function runSettings(case)
  local got = settingsCalls.answer(settingsModel, case.kind, plain(case.input))
  if not near(got, plain(case.expect)) then
    return { case.kind .. " " .. tostring(case.name) .. ", wanted " .. show(case.expect) .. ", got " .. show(got) }
  end
  return {}
end

-- arithmetic.rows and launcher.typedgate, the typed rows in the app, recorded from the launcher's
-- typed sources by test/typedrows-record.lua, replayed against the same sources.
local typedSources = assert(loadfile(here .. "typedrows-sources.lua"))()
-- config.toml, the TOML subset of Olm's config, each text read by lib/toml.lua to its canonical
-- form or refused on its line, as test/config-toml-record.lua recorded it, docs/DESIGN-APP-CONFIG.md.
local configToml = assert(loadfile(spoon .. "lib/toml.lua"))()
local function runConfigToml(case)
  local ok, value = pcall(configToml.parse, case.text, "case")
  if case.expect.refusedOnLine then
    if ok then return { case.name .. ", read where it should be refused on line " .. case.expect.refusedOnLine } end
    local line = tonumber(tostring(value):match("^case, line (%d+), "))
    if line ~= case.expect.refusedOnLine then
      return { case.name .. ", refused on line " .. tostring(line) .. " where it should be line " .. case.expect.refusedOnLine .. ", " .. tostring(value) }
    end
    return {}
  end
  if not ok then return { case.name .. ", refused, " .. tostring(value) } end
  local got = configToml.canonical(value)
  if got ~= case.expect.canonical then return { case.name .. ", wanted\n" .. case.expect.canonical .. "\ngot\n" .. got } end
  return {}
end

-- config.filesearch, filesearch.toml read by lib/toml.lua to exactly the share Hammerspoon writes
-- of it, the twin of olm-fixtures' check that Olm.app reads the file to the settings the share
-- gives, step 8.2. A case expecting the share has a file the subset refuses, or none.
local function runConfigFilesearch(case)
  if case.toml == nil then return {} end
  local ok, value = pcall(configToml.parse, case.toml, "case")
  if case.expect == "share" then
    if ok then return { "read where the subset should refuse it" } end
    return {}
  end
  if not ok then return { "refused, " .. tostring(value) } end
  if not same(value, plain(case.share)) then return { "read to " .. show(value) .. ", the share is " .. show(case.share) } end
  return {}
end

local function runArithmetic(case)
  local got = typedSources.sum(case.query)
  if got ~= case.expect then return { "wanted " .. show(case.expect) .. ", got " .. show(got) } end
  return {}
end
local function runTypedGate(case, file)
  local answers, quiet, rest = typedSources.gate(case.query, plain(file.words))
  if answers ~= case.answers or quiet ~= case.quiet or rest ~= case.rest then
    return { "wanted answers " .. tostring(case.answers) .. " quiet " .. tostring(case.quiet) .. ", got " ..
      tostring(answers) .. " " .. tostring(quiet) }
  end
  return {}
end

local function runConvertParts(case)
  local got = typedSources.converts(case.query)
  if got ~= case.converts then return { "wanted " .. tostring(case.converts) .. ", got " .. tostring(got) } end
  return {}
end

local function runWindowSize(case)
  local got = typedSources.sized(case.query, plain(case.screen), case.smallest, case.app)
  local want = case.expect ~= nil and plain(case.expect) or nil
  if (got == nil) ~= (want == nil) or (got and not near(got, want)) then
    return { "wanted " .. show(want) .. ", got " .. show(got) }
  end
  return {}
end

-- launcher.catalog, step 9.2b: the recorded inputs through host/launcher's own _buildActionRows and
-- catalogShare, every row as recorded, the twin of OlmLauncher's CatalogBuild.
local catalogKbd = assert(loadfile(spoon .. "lib/kbd.lua"))()
local catalogLabels = assert(loadfile(spoon .. "lib/labels.lua"))()
local function runCatalog(c)
  local problems = {}
  local byName, hints = {}, {}
  for _, e in ipairs(c.listing or {}) do byName[e.name] = e; hints[e.name] = e.hint end
  for _, r in ipairs(c.special or {}) do hints[r.name] = r.hint end
  local function chord(v)
    if type(v) ~= "table" or v == null then return nil end
    local mods = (v.mods ~= null and v.mods) or nil
    return { leader = v.leader == null and false or v.leader, key = v.key, mods = mods }
  end
  local L = setmetatable({ _mru = {} }, { __index = Launcher })
  L._iconOwner = "launcher"
  L._kbd = catalogKbd
  L._chordLabel = catalogLabels.chordLabel()
  L._leaderNames = setmetatable({}, { __index = function(_, name) return catalogKbd.leader(name) end })
  L._registry = {
    listing = function()
      local out = {}
      for i, e in ipairs(c.listing or {}) do out[i] = { name = e.name, tool = e.tool } end
      return out
    end,
    rowFor = function(name)
      local e = byName[name]
      if not e then return nil end
      return { title = e.title, prefix = e.prefix, keywords = e.keywords, icon = e.icon,
        bundle = e.bundle ~= null and e.bundle or nil,
        detail = e.detailLive and function() return nil end or e.detail }
    end,
  }
  L._chordOf = function(name) return byName[name] and chord(byName[name].chord) end
  L._aliasHint = function(name) return hints[name] or "" end
  L._specialRows = c.special
  L._launcherOrder = c.order
  L._rowSuppliers = {}
  for i, list in ipairs(c.suppliers or {}) do
    L._rowSuppliers[i] = function()
      local out = {}
      for j, r in ipairs(list) do
        local copy = {}
        for k, v in pairs(r) do copy[k] = v end
        copy.chord = chord(r.chord)
        out[j] = copy
      end
      return out
    end
  end
  L._buildConfiguredApps = function() return {} end
  local savedImage = hs.image
  hs.image = { imageFromAppBundle = function() return {} end }
  local ok, share = pcall(L.catalogShare, L)
  hs.image = savedImage
  if not ok then return { "raised " .. tostring(share) } end
  local want = c.rows or {}
  if #share.rows ~= #want then problems[#problems + 1] = #share.rows .. " rows, recorded " .. #want end
  for i = 1, math.min(#share.rows, #want) do
    local b, w = share.rows[i], want[i]
    for _, field in ipairs({ "title", "word", "key", "when" }) do
      local wv = w[field] ~= null and w[field] or nil
      if b[field] ~= wv then problems[#problems + 1] = "row " .. i .. " " .. field .. " " .. show(b[field]) end
    end
    if (w.live == nil or w.live == null) and b.subtitle ~= w.subtitle then
      problems[#problems + 1] = "row " .. i .. " subtitle " .. show(b.subtitle)
    end
    if show(b.keywords) ~= show(w.keywords) then problems[#problems + 1] = "row " .. i .. " keywords" end
    if show(b.icon) ~= show(w.icon ~= null and w.icon or nil) then problems[#problems + 1] = "row " .. i .. " icon" end
    if show(b.item) ~= show(w.item) then problems[#problems + 1] = "row " .. i .. " item" end
  end
  return problems
end

-- launcher.memory, step 9.2b3a: lib/queryassoc.lua's recorded run of picks again, every query's
-- order after each pick and the queries held at the end, the twin of OlmLauncher's QueryAssoc.
local memoryCase = 0
local function runMemory(c)
  local problems = {}
  memoryCase = memoryCase + 1
  local p = c.policy or {}
  local opts = { settingsKey = "fixtureMemory" .. memoryCase, decay = p.decay, margin = p.margin, floor = p.floor,
    maxQueries = p.maxQueries, maxPrefix = p.maxPrefix, minPrefix = p.minPrefix }
  hs.settings.set(opts.settingsKey, nil)
  local store = Q.new(opts)
  local probes = {}
  for _, st in ipairs(c.steps or {}) do for q in pairs(st.orders or {}) do probes[q] = true end end
  for i, st in ipairs(c.steps or {}) do
    store.note(st.note[1], st.note[2])
    for q in pairs(probes) do
      local want = (st.orders or {})[q] or {}
      if show(store.orderFor(q)) ~= show(want) then
        problems[#problems + 1] = "step " .. i .. " " .. q .. " " .. show(store.orderFor(q))
      end
    end
  end
  if show(store.queries()) ~= show(c.queries or {}) then problems[#problems + 1] = "queries " .. #store.queries() end
  return problems
end

local KINDS = {
  ["windowsize.rows"] = runWindowSize,
  ["convert.parts"] = runConvertParts,
  ["config.toml"] = runConfigToml,
  ["config.filesearch"] = runConfigFilesearch,
  ["arithmetic.rows"] = runArithmetic,
  ["launcher.typedgate"] = runTypedGate,
  ["launcher.catalog"] = runCatalog,
  ["launcher.memory"] = runMemory,
  ["keepawake.rows"] = runKeepAwake,
  ["menusearch.rows"] = runMenuSearch,
  ["workspaces.model"] = runWorkspaces,
  ["clipboard.model"] = runClipboard,
  ["emoji.model"] = runEmoji,
  ["inputsources.model"] = runInputSources,
  ["textcase.model"] = runTextCase,
  ["displayprofiles.model"] = runDisplayProfiles,
  ["vpn.model"] = runVpn,
  ["wifi.model"] = runWifi,
  ["audio.model"] = runAudio,
  ["volume.model"] = runVolume,
  ["dockautohide.model"] = runDock,
  ["speedtest.model"] = runSpeedTest,
  ["processes.model"] = runProcesses,
  ["obsidian.model"] = runObsidian,
  ["tmuxsessions.model"] = runTmux,
  ["browsertabs.model"] = runBrowserTabs,
  ["capture.model"] = runCapture,
  ["settings.model"] = runSettings,
  look = runLook,
  ["windows.plan"] = runWindowPlan,
  ["keys.repeat"] = runRepeat,
  ["keys.chord"] = runChord,
  ["stage.prefix"] = runPrefix,
  calls = function(case) return runCall(case) end,
  ["filesearch.parse"] = runParse,
  ["filesearch.narrows"] = runNarrows,
  ["chooser.geometry"] = runGeometry,
  ["chooser.fielduses"] = runFieldUses,
  ["sheets.model"] = runSheets,
  ["surfaces.data"] = runSurfaceData,
  ["chooser.pane"] = runPane,
  ["sheets.grid"] = runSheetGrid,
  ["toasts"] = runToast,
  ["rank.order"] = function(case) return runOrder(case) end,
  queryassoc = function(case) return runSteps(case, false) end,
  launcher = function(case) return runSteps(case, true) end,
  ["bridge.transcript"] = function(case) return bridgeReplay().replay(case) end,
}

local function readFile(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("a")
  f:close()
  return text
end

local function listFiles(dir)
  local out = {}
  local p = io.popen('find "' .. dir .. '" -type f -name "*.json" | sort')
  for line in p:lines() do out[#out + 1] = line end
  p:close()
  return out
end

-- --record writes what the Lua answers now into the expect of every case of every rank.corpus
-- file, in place, one line per case, leaving the rest of the file as it was written. It is for a
-- change to the ranking made on purpose, the way test/goldens.sh --update is, and every changed
-- line is read before it is committed. A rule fixture is never recorded, since its answer is the
-- rule.
local function record(path, file)
  local results = {}
  local rows = {}
  for i, r in ipairs(file.rows) do
    rows[i] = plain(r)
    rows[i]._place = i
  end
  for i, case in ipairs(file.cases) do
    local places = {}
    for j, row in ipairs(rank.apply(rows, case.query, fuzzy)) do places[j] = tostring(row._place) end
    results[i] = "[" .. table.concat(places, ", ") .. "]"
  end
  local out, n = {}, 0
  for line in (readFile(path) .. "\n"):gmatch("(.-)\n") do
    if line:match('^%s*{ "query": .-, "expect": %[[^%]]*%] },?$') then
      n = n + 1
      line = line:gsub('"expect": %[[^%]]*%]', function() return '"expect": ' .. (results[n] or "[]") end)
    end
    out[#out + 1] = line
  end
  if n ~= #file.cases then
    error(path .. " holds " .. #file.cases .. " cases and " .. n .. " one line case(s), so it was not recorded")
  end
  if out[#out] == "" then out[#out] = nil end
  local f = assert(io.open(path, "wb"))
  f:write(table.concat(out, "\n"), "\n")
  f:close()
  return n
end

local recording = arg and arg[1] == "--record"
local area = arg and arg[recording and 2 or 1]
local root = here .. "fixtures/" .. (area or "")
local files = listFiles(root)
if #files == 0 then
  print("fixtures, found no fixture under " .. root)
  os.exit(2)
end

local cases, failed = 0, 0
for _, path in ipairs(files) do
  local short = path:sub(#here + 1)
  local ok, file = pcall(json.decode, readFile(path))
  if not ok then
    failed = failed + 1
    print("  FAIL  " .. short .. ", " .. tostring(file))
  elseif file.kind == "rank.corpus" and recording then
    print("  recorded " .. record(path, file) .. " case(s) into " .. short)
  elseif file.kind == "rank.corpus" then
    for _, r in ipairs(runCorpus(file)) do
      cases = cases + 1
      if #r.problems > 0 then
        failed = failed + 1
        print("  FAIL  " .. short .. ", " .. r.name .. ", " .. table.concat(r.problems, "; "))
      end
    end
  elseif KINDS[file.kind] then
    for _, case in ipairs(file.cases or {}) do
      cases = cases + 1
      local okRun, problems = pcall(KINDS[file.kind], case, file)
      if not okRun then problems = { "raised " .. tostring(problems) } end
      if #problems > 0 then
        failed = failed + 1
        print("  FAIL  " .. short .. ", " .. tostring(case.name) .. ", " .. table.concat(problems, "; "))
      end
    end
  else
    failed = failed + 1
    print("  FAIL  " .. short .. ", kind " .. show(file.kind) .. " is not one this runner knows")
  end
end

print(string.format("fixtures, %d case(s) in %d file(s), %d failed", cases, #files, failed))
os.exit(failed == 0 and 0 or 1)
