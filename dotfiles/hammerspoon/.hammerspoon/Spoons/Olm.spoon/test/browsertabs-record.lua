-- Records test/fixtures/browsertabs/model.json from plugins/browsertabs/model.lua, the Browser tabs
-- list's pure half, docs/DESIGN-APP-BROWSERTABS.md. Each case is plain values in and what the Lua
-- answered out, wrapped as { value } or { none = true } so an answer of nothing is recorded too.
-- Every address, window and title is invented. Rerun after a change made on purpose, and read every
-- changed case.
--
-- "$OLM_LUA" test/browsertabs-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/browsertabs/model.lua"))()
local calls = assert(loadfile(here .. "browsertabs-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

local SAFARI, CHROME, OTHER = "com.apple.Safari", "com.example.Chrome", "org.example.Other"
local function tab(bundle, browser, wid, idx, title, url, active)
  return { bundleID = bundle, browser = browser, windowID = wid, windowIndex = 1, tabIndex = idx, title = title,
    url = url, active = active == true }
end

-- A tab's key, host and title.
add("keyFor", "browser and address", { bundleID = SAFARI, url = "https://garden.example/beds" })
add("keyFor", "no address", { bundleID = SAFARI })
add("keyFor", "nothing", {})
for _, u in ipairs({ "https://www.garden.example/beds?x=1#top", "http://ledger.example:8080/a", "file:///Users/sam/a.html",
  "about:blank", "", "not a url", "https://sub.www.example.org/", "chrome-extension://abc/page.html",
  "HTTPS://WWW.Upper.example/" }) do
  add("hostOf", u == "" and "empty" or u, { url = u })
end
add("hostOf", "nil", {})
add("titleOf", "its title", { tab = { title = "Seed list", url = "https://garden.example" } })
add("titleOf", "no title, the address", { tab = { title = "", url = "https://garden.example" } })
add("titleOf", "no title, no address", { tab = { title = "", url = "" } })
add("titleOf", "nothing at all", { tab = {} })
add("titleOf", "a title of one space stands", { tab = { title = " ", url = "x" } })

-- A script's answer.
add("listing", "the answer", { data = {
  { windowID = "9536", windowIndex = 1, tabIndex = 1, active = true, title = "Beds", url = "https://garden.example/beds" },
  { windowID = 206, windowIndex = "2", tabIndex = "3", active = "yes", title = 7, url = false },
  "not a tab",
  { },
} })
add("listing", "not a list", { data = "nope" })
add("listing", "empty", { data = {} })

-- The order.
local tabs = {
  tab(CHROME, "Chrome", "1200000002", 2, "Ledger", "https://ledger.example/q3"),
  tab(SAFARI, "Safari", "9536", 2, "Seeds", "https://garden.example/seeds"),
  tab(SAFARI, "Safari", "206", 1, "Beds", "https://garden.example/beds", true),
  tab(OTHER, "Other", "5", 1, "Elsewhere", "https://other.example/"),
  tab(SAFARI, "Safari", "9536", 1, "Paths", "https://garden.example/paths", true),
  tab(CHROME, "Chrome", "1200000002", 1, "Budget", "https://ledger.example/budget", true),
  tab(CHROME, "Chrome", "abc", 1, "Lettered", "https://ledger.example/letters"),
  tab(CHROME, "Chrome", "1200000001", 1, "Older window", "https://ledger.example/old", true),
  tab(SAFARI, "Safari", "206", 1, "Beds twin", "https://garden.example/beds"),
}
local rank = { [SAFARI] = 1, [CHROME] = 2 }
add("resting", "browsers, windows by id, tabs, arrival", { tabs = tabs, browserRank = rank })
add("resting", "chrome named first", { tabs = tabs, browserRank = { [CHROME] = 1, [SAFARI] = 2 } })
add("resting", "no ranks at all", { tabs = tabs })
add("resting", "empty", { tabs = {}, browserRank = rank })
local ranks = {
  [M.keyFor(CHROME, "https://ledger.example/budget")] = 1,
  [M.keyFor(SAFARI, "https://garden.example/beds")] = 2,
  [M.keyFor(SAFARI, "https://garden.example/closed")] = 3,
  [M.keyFor(OTHER, "https://other.example/")] = 5,
}
add("ordered", "the opened ones lead, the last first", { tabs = tabs, browserRank = rank, ranks = ranks })
add("ordered", "nothing opened", { tabs = tabs, browserRank = rank, ranks = {} })
add("ordered", "two tabs on one address share a place", { tabs = { tabs[3], tabs[9], tabs[2] }, browserRank = rank,
  ranks = ranks })
add("signature", "identity and title in order", { tabs = { tabs[2], tabs[1] } })
add("signature", "empty", { tabs = {} })

-- The rows.
add("tabRows", "bonus among the opened ones listed", { tabs = M.ordered(tabs, rank, ranks), ranks = ranks })
add("tabRows", "none opened", { tabs = { tabs[1], tabs[2] }, ranks = {} })
add("tabRows", "one opened", { tabs = { tabs[6], tabs[2] }, ranks = ranks })
add("tabRows", "no host, no title", { tabs = { tab(SAFARI, "Safari", "1", 1, "", "about:blank"),
  tab(SAFARI, "Safari", "1", 2, "", ""), tab(CHROME, "Chrome", "2", 1, "Plain", "not a url") }, ranks = {} })

local function st(name, bundle, enabled, installed, running)
  return { name = name, bundleID = bundle, enabled = enabled, installed = installed, running = running }
end
local both = { st("Safari", SAFARI, true, true, true), st("Chrome", CHROME, true, true, false) }
add("emptyRows", "reading", { loading = true, statuses = both })
add("emptyRows", "a refused browser named", { statuses = both, errors = { [SAFARI] = "notPermitted" } })
add("emptyRows", "two refused, olm", { statuses = { st("Safari", SAFARI, true, true, true), st("Chrome", CHROME, true, true, true) },
  errors = { [SAFARI] = "notPermitted", [CHROME] = "notPermitted" }, voice = "olm" })
add("emptyRows", "another failure is no refusal", { statuses = both, errors = { [SAFARI] = "the browser did not answer" } })
add("emptyRows", "none switched on", { statuses = { st("Safari", SAFARI, false, true, true), st("Chrome", CHROME, true, false, false) } })
add("emptyRows", "none switched on, from the launcher", { statuses = { st("Safari", SAFARI, false, true, true) },
  where = "with Browsers in Browser Tabs" })
add("emptyRows", "none open", { statuses = { st("Safari", SAFARI, true, true, false) } })
add("emptyRows", "no open tabs", { statuses = both })
add("emptyRows", "no browsers at all", { statuses = {} })

for _, s in ipairs({ st("Safari", SAFARI, true, false, false), st("Safari", SAFARI, false, true, true),
  st("Safari", SAFARI, true, true, true), st("Safari", SAFARI, true, true, false) }) do
  for _, perm in ipairs({ "granted", "notDetermined", "denied", "notRunning", "noTarget", "unknown", "odd" }) do
    add("statusText", (s.installed and "" or "not installed ") .. (s.enabled and "on " or "off ") ..
      (s.running and "open " or "closed ") .. perm, { status = s, perm = perm })
  end
end
add("statusText", "on, open, not read yet", { status = st("Safari", SAFARI, true, true, true) })

local four = { st("Safari", SAFARI, true, true, true), st("Chrome", CHROME, true, true, false),
  st("Other", OTHER, true, true, true), st("Off", "org.example.Off", false, true, true),
  st("Absent", "org.example.Absent", true, false, false) }
add("permissionRows", "each state, hammerspoon", { statuses = four, perms = { [SAFARI] = "notDetermined",
  [CHROME] = "notDetermined", [OTHER] = "denied", ["org.example.Off"] = "denied", ["org.example.Absent"] = "denied" } })
add("permissionRows", "each state, olm", { statuses = four, voice = "olm", perms = { [SAFARI] = "unknown",
  [CHROME] = "granted", [OTHER] = "noTarget" } })
add("permissionRows", "notRunning asks nothing", { statuses = four, perms = { [SAFARI] = "notRunning" } })
add("permissionRows", "nothing read yet", { statuses = four })

add("listRows", "permission rows lead the tabs", { statuses = both, perms = { [SAFARI] = "notDetermined" },
  tabs = { tabs[2], tabs[5] }, ranks = ranks })
add("listRows", "permission rows lead the reason", { statuses = both, perms = { [SAFARI] = "denied" }, voice = "olm" })
add("listRows", "reading", { statuses = both, loading = true })

add("choices", "each browser", { statuses = four, perms = { [SAFARI] = "granted", [CHROME] = "notDetermined" } })
add("choices", "none", { statuses = {} })

add("isEnabled", "a stored on", { stored = { [OTHER] = true }, defaults = {}, bundleID = OTHER })
add("isEnabled", "a stored off beats the default", { stored = { [SAFARI] = false }, defaults = { SAFARI }, bundleID = SAFARI })
add("isEnabled", "the default", { stored = {}, defaults = { SAFARI, CHROME }, bundleID = CHROME })
add("isEnabled", "neither", { stored = {}, defaults = { SAFARI }, bundleID = OTHER })

-- What the scripts and the probe say.
for _, e in ipairs({ "execution error: Not authorized to send Apple events to Safari. (-1743)",
  "Error: Not authorised", "The operation is not permitted", "  \n  ", "", "\n  something broke  \n",
  "-1728 can't get object" }) do
  add("readError", e == "" and "empty" or e, { stderr = e })
end
add("readError", "nil", {})
for _, code in ipairs({ 0, -1744, -1743, -600, -1728, -50, 1 }) do add("stateOf", tostring(code), { status = code }) end
add("activateArgs", "a tab", { bundleID = SAFARI, tab = tabs[2] })
add("activateArgs", "an empty tab", { bundleID = CHROME, tab = {} })

local wins = { { id = "9536", title = "Garden — Seeds" }, { id = "206", title = "Seeds and Beds" },
  { id = "77", title = "Ledger - Google Chrome - Work" } }
add("windowFor", "by id", { windows = wins, windowID = "206", windowName = "Seeds", tabTitle = "Seeds" })
add("windowFor", "by name, one match", { windows = wins, windowID = "1200000002", windowName = "Ledger", tabTitle = "Seeds" })
add("windowFor", "the name twice, then the title", { windows = wins, windowID = "x", windowName = "Seeds", tabTitle = "Garden" })
add("windowFor", "the name elided, the title once", { windows = wins, windowID = "x", windowName = "Led…ger", tabTitle = "Google Chrome" })
add("windowFor", "nothing single", { windows = wins, windowID = "x", windowName = "Seeds", tabTitle = "e" })
add("windowFor", "nothing to match on", { windows = wins })
add("windowFor", "no windows", { windows = {}, windowID = "206", windowName = "Seeds", tabTitle = "Seeds" })
add("windowFor", "a pattern character is plain", { windows = { { id = "1", title = "a.b (x)" }, { id = "2", title = "axb" } },
  windowID = "", windowName = "a.b (x)" })

-- The switches in a file.
add("browsersFrom", "a map", { v = { [SAFARI] = true, [CHROME] = false } })
add("browsersFrom", "empty", { v = {} })
add("browsersFrom", "a value not on or off", { v = { [SAFARI] = "yes" } })
add("browsersFrom", "a list", { v = { true, false } })
add("browsersFrom", "not a table", { v = "on" })
add("browsersFrom", "nothing", {})
add("seedBrowsers", "a map", { v = { [SAFARI] = false, [OTHER] = true } })
add("seedBrowsers", "a bad entry costs only itself", { v = { [SAFARI] = true, [CHROME] = 1, [OTHER] = "on" } })
add("seedBrowsers", "not a table", { v = 7 })
add("seedBrowsers", "nothing", {})

local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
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
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ": " .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "browsertabs.model",\n  "about": "The Browser tabs list pure half, the order, the rows, the choices and how a script or the probe reads, recorded from plugins/browsertabs/model.lua by test/browsertabs-record.lua, docs/DESIGN-APP-BROWSERTABS.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/browsertabs"')
local f = assert(io.open(here .. "fixtures/browsertabs/model.json", "wb"))
f:write(doc)
f:close()
print("browsertabs, recorded " .. #cases .. " case(s)")
