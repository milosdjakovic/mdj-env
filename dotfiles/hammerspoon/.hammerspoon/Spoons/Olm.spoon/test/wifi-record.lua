-- Records test/fixtures/wifi/model.json from plugins/wifi/model.lua, the Wi-Fi plugin's pure half,
-- docs/DESIGN-APP-WIFI.md. Each case is plain values in and what the Lua answered out, wrapped as
-- { value } or { none = true } so an answer of nothing is recorded too: a withheld name, the signal
-- words, the security reading, a scan reduced, the sightings, what a landed scan says about the
-- grant, the saved networks, every row of the list, what a choice asks for and a join's outcome.
-- Every network name is invented. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/wifi-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/wifi/model.lua"))()
local calls = assert(loadfile(here .. "wifi-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

add("constants", "the scan's bounds", {})

add("readable", "a name", { name = "Harbor Lane" })
add("readable", "spaces, a name withheld", { name = "     " })
add("readable", "empty", { name = "" })
add("readable", "nothing", {})
add("readable", "a name with spaces around it kept whole", { name = " Cedar 5G " })

add("associated", "on and moving data", { details = { power = true, transmitRate = 866 } })
add("associated", "on and idle", { details = { power = true, transmitRate = 0 } })
add("associated", "on, no rate", { details = { power = true } })
add("associated", "off", { details = { power = false, transmitRate = 866 } })

for _, r in ipairs({ -45, -60, -61, -70, -71, -80, -81, -95, 0 }) do
  add("strength", tostring(r), { rssi = r })
end
add("strength", "nothing", {})

add("security", "none", { modes = { "None" } })
add("security", "no modes", { modes = {} })
add("security", "nothing", {})
add("security", "personal", { modes = { "WPA2 Personal", "WPA3 Personal" } })
add("security", "enterprise among others", { modes = { "WPA2 Personal", "Enterprise" } })

add("reduce", "one per name, the strongest kept, the nameless left out", { found = {
  { ssid = "Harbor Lane", rssi = -72, security = { "WPA2 Personal" } },
  { ssid = "   ", rssi = -40, security = { "None" } },
  { ssid = "Library Free", rssi = -66, security = { "None" } },
  { ssid = "Harbor Lane", rssi = -51, security = { "WPA2 Personal" } },
  { ssid = "Harbor Lane", rssi = -80, security = { "WPA2 Personal" } },
  { ssid = "Corp Secure", rssi = -77, security = { "Enterprise" } },
} })
add("reduce", "a first sighting with no signal, a later one with it", { found = {
  { ssid = "Cedar 5G", security = {} },
  { ssid = "Cedar 5G", rssi = -58, security = {} },
} })
add("reduce", "nothing", {})

add("sighting", "a first", { entry = { name = "Harbor Lane", rssi = -60, kind = "personal" }, now = 1000 })
add("sighting", "the current network, its kind kept from before", { prior = { name = "Harbor Lane", rssi = -70, kind = "open", at = 900 },
  entry = { name = "Harbor Lane", rssi = -55 }, now = 1000 })
add("sighting", "no signal said, the prior one kept", { prior = { name = "Harbor Lane", rssi = -70, kind = "open", at = 900 },
  entry = { name = "Harbor Lane" }, now = 1000 })
add("sighting", "nothing known of its kind", { entry = { name = "Cedar 5G" }, now = 1000 })

add("fresh", "just seen", { sighting = { name = "a", at = 1000 }, now = 1000 })
add("fresh", "at the bound", { sighting = { name = "a", at = 1000 }, now = 1120 })
add("fresh", "past it", { sighting = { name = "a", at = 1000 }, now = 1121 })

add("landed", "names found", { found = { { ssid = "Harbor Lane", rssi = -60, security = { "WPA2 Personal" } } }, current = "     " })
add("landed", "nameless, the current one named, says nothing", { found = { { ssid = " ", rssi = -60 } }, current = "Harbor Lane" })
add("landed", "nameless, the current one nameless too", { found = { { ssid = " ", rssi = -60 } }, current = "  " })
add("landed", "nameless, nothing joined", { found = { { ssid = " ", rssi = -60 } } })
add("landed", "nothing found", { found = {}, current = "  " })

add("judge", "a name read", { withheld = true, current = "Harbor Lane", details = { power = true, transmitRate = 400 } })
add("judge", "joined with no name", { withheld = false, details = { power = true, transmitRate = 400 } })
add("judge", "not joined, what was known stands", { withheld = true, details = { power = true, transmitRate = 0 } })
add("judge", "off, what was known stands", { withheld = false, details = { power = false } })

add("savedNames", "the heading skipped", { out = "Preferred networks on en0:\n\tHarbor Lane\n\tCedar 5G  \n\tGuest Hall\n" })
add("savedNames", "none saved", { out = "Preferred networks on en0:\n" })
add("savedNames", "an error sentence", { out = "en9 is not a Wi-Fi interface.\n" })
add("savedNames", "nothing", {})

add("stale", "fresh", { now = 1030, scannedAt = 1000 })
add("stale", "stale", { now = 1031, scannedAt = 1000 })
add("stale", "never scanned", { now = 1000, scannedAt = 0 })

add("currentRow", "off", { details = { power = false } })
add("currentRow", "joined, name hidden", { details = { power = true, transmitRate = 400, rssi = -50 } })
add("currentRow", "not connected", { details = { power = true, transmitRate = 0 } })
add("currentRow", "joined with its signal", { details = { power = true, transmitRate = 400, rssi = -65 }, current = "Harbor Lane" })
add("currentRow", "joined, no signal read", { details = { power = true, transmitRate = 400, rssi = 0 }, current = "Harbor Lane" })

local saved = { ["Harbor Lane"] = true, ["Corp Secure"] = true }
add("networkRow", "saved", { n = { name = "Harbor Lane", rssi = -55, kind = "personal" }, saved = saved })
add("networkRow", "joining", { n = { name = "Harbor Lane", rssi = -55, kind = "personal" }, saved = saved, joining = "Harbor Lane" })
add("networkRow", "open", { n = { name = "Library Free", rssi = -75, kind = "open" }, saved = saved })
add("networkRow", "secured", { n = { name = "Cedar 5G", rssi = -85, kind = "personal" }, saved = saved })
add("networkRow", "enterprise, inert", { n = { name = "Campus Wide", rssi = -62, kind = "enterprise" }, saved = saved })
add("networkRow", "enterprise but saved, usable", { n = { name = "Corp Secure", rssi = -62, kind = "enterprise" }, saved = saved })
add("networkRow", "no signal", { n = { name = "Cedar 5G", kind = "personal" }, saved = {} })

local near = {
  { name = "Cedar 5G", rssi = -58, kind = "personal", at = 1 },
  { name = "Library Free", rssi = -66, kind = "open", at = 1 },
  { name = "Harbor Lane", rssi = -70, kind = "personal", at = 1 },
  { name = "Guest Hall", rssi = -58, kind = "personal", at = 1 },
  { name = "Quiet Room", kind = "personal", at = 1 },
}
add("order", "saved first, then signal, then name", { list = near, saved = { ["Harbor Lane"] = true } })
add("order", "nothing", { list = {}, saved = {} })

local on = { power = true, transmitRate = 400, rssi = -52 }
add("rows", "no hardware", { hardware = false })
add("rows", "off", { hardware = true, details = { power = false }, nearby = near, saved = {}, scannedOnce = true, app = "Olm" })
add("rows", "withheld, the Allow row names the app", { hardware = true, details = { power = true, transmitRate = 400 },
  withheld = true, nearby = {}, saved = {}, scannedOnce = true, app = "Olm" })
add("rows", "withheld under Hammerspoon", { hardware = true, details = { power = true, transmitRate = 0 },
  withheld = true, nearby = {}, saved = {}, app = "Hammerspoon" })
add("rows", "joined, the rest listed, the current one left out", { hardware = true, details = on, current = "Harbor Lane",
  nearby = { near[3], near[1], near[2], near[4] }, saved = { ["Harbor Lane"] = true, ["Guest Hall"] = true },
  scannedOnce = true, app = "Olm" })
add("rows", "a join under way", { hardware = true, details = { power = true, transmitRate = 0 },
  nearby = { near[1], near[2] }, saved = {}, joining = "Cedar 5G", scannedOnce = true, app = "Olm" })
add("rows", "still looking, never scanned", { hardware = true, details = on, current = "Harbor Lane",
  nearby = { near[3] }, saved = {}, app = "Olm" })
add("rows", "still looking, a scan in flight", { hardware = true, details = on, current = "Harbor Lane",
  nearby = {}, saved = {}, scanning = true, scannedOnce = true, app = "Olm" })
add("rows", "nothing else in range", { hardware = true, details = on, current = "Harbor Lane",
  nearby = {}, saved = {}, scannedOnce = true, app = "Olm" })

add("scoped", "the state rows pinned", { rows = M.rows({ hardware = true, details = { power = true, transmitRate = 0 },
  nearby = { near[2] }, saved = {}, scannedOnce = true, app = "Olm" }) })
add("scoped", "nothing to list", { rows = M.rows({ hardware = true, details = on, current = "Harbor Lane",
  nearby = {}, saved = {}, scannedOnce = true, app = "Olm" }) })

add("choice", "disconnect", { item = { id = "disconnect", name = "Harbor Lane" }, saved = {} })
add("choice", "locate", { item = { id = "locate" }, saved = {} })
add("choice", "power", { item = { id = "power" }, saved = {} })
add("choice", "a state row", { item = { id = "none" }, saved = {} })
add("choice", "nothing", { saved = {} })
add("choice", "saved joins", { item = { id = "join", name = "Harbor Lane", kind = "personal" }, saved = { ["Harbor Lane"] = true } })
add("choice", "open joins", { item = { id = "join", name = "Library Free", kind = "open" }, saved = {} })
add("choice", "secured asks", { item = { id = "join", name = "Cedar 5G", kind = "personal" }, saved = {} })
add("choice", "a join already under way", { item = { id = "join", name = "Library Free", kind = "open" }, saved = {}, joining = "Cedar 5G" })

add("joinArgs", "no password", { device = "en0", name = "Harbor Lane" })
add("joinArgs", "a password", { device = "en0", name = "Cedar 5G", password = "correct horse" })

add("joinOutcome", "joined", { code = 0, out = "", err = "" })
add("joinOutcome", "joined, blank lines only", { code = 0, out = "\n  \n" })
add("joinOutcome", "a sentence with exit zero, no password yet", { code = 0, out = "Could not find network Cedar 5G.\n" })
add("joinOutcome", "a failure after the password", { code = 0, out = "Failed to join network Cedar 5G.\nError: -3900  The operation couldn't be completed.\n",
  password = "wrong", retried = true })
add("joinOutcome", "a failed exit, asked already", { code = 4, err = "  Error: no interface\n", retried = true })
add("joinOutcome", "nothing said, a failed exit", { code = 1 })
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
local doc = '{\n  "kind": "wifi.model",\n  "about": "The Wi-Fi plugin\'s pure half, the withheld names, the signal and security words, the scans and sightings, every row of the list and a join\'s outcome, recorded from plugins/wifi/model.lua by test/wifi-record.lua, docs/DESIGN-APP-WIFI.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/wifi"')
local f = assert(io.open(here .. "fixtures/wifi/model.json", "wb"))
f:write(doc)
f:close()
print("wifi, recorded " .. #cases .. " case(s)")
