-- Records test/fixtures/vpn/model.json from plugins/vpn/model.lua, the VPN plugin's pure half,
-- docs/DESIGN-APP-VPN.md. Each case is plain values in and what the Lua answered out, wrapped as
-- { value } or { none = true } so an answer of nothing is recorded too: each backend's reading of its
-- CLI's output and the arguments it connects with, the location contract, the status words, the
-- labels, the flags, the target's rungs, the action row, the provider choices and every row of the
-- list. The CLI text is shaped like each CLI's output, every host invented and every address from
-- the documentation range. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/vpn-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/vpn/model.lua"))()
local calls = assert(loadfile(here .. "vpn-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

-- Mullvad
add("mullvadStatus", "no answer", {})
add("mullvadStatus", "disconnected", { data = { state = "disconnected", details = { locked_down = false } } })
add("mullvadStatus", "connected with its place", { data = { state = "connected", details = {
  location = { country = "Sweden", city = "Gothenburg", hostname = "se-got-wg-901", ipv4 = "192.0.2.7" } } } })
add("mullvadStatus", "connecting with a host alone", { data = { state = "connecting", details = { location = { hostname = "se-got-wg-902" } } } })
add("mullvadStatus", "no state", { data = { details = {} } })
add("mullvadStatus", "a state that is not a word", { data = { state = 7 } })
add("mullvadStatus", "a place field that is not text", { data = { state = "connected", details = { location = { city = 5, country = "Sweden" } } } })

local relayGet = "Generic constraints\n    Location:               city chi, us\n    Provider(s):            any\n    Ownership:              any\nWireGuard constraints\n"
add("mullvadSelected", "a city", { out = relayGet })
add("mullvadSelected", "a country", { out = "Generic constraints\n    Location:               country se\n" })
add("mullvadSelected", "anywhere", { out = "Generic constraints\n    Location:               any\n" })
add("mullvadSelected", "no line break after it", { out = "Location: city got, se" })
add("mullvadSelected", "nothing", {})
add("mullvadSelected", "empty", { out = "" })

local relayList = table.concat({
  "Albania (al)",
  "\tTirana (tia) @ 41.32795°N, 19.81902°W",
  "\t\tal-tia-wg-901 (192.0.2.1, 2001:db8::1) - hosted by Example (rented)",
  "\t\tal-tia-wg-902 (192.0.2.2, 2001:db8::2) - hosted by Example (rented)",
  "",
  "Sweden (se)",
  "\tGothenburg (got) @ 57.70887°N, 11.97456°W",
  "\t\tse-got-wg-901 (192.0.2.3, 2001:db8::3) - hosted by Example (owned)",
  "\tMalmö (mma) @ 55.60498°N, 13.00382°W",
  "\tTwo Letters (xy) @ 1°N, 1°W",
  "",
  "United States (us)",
  "\tSalt Lake City, UT (slc) @ 40.76078°N, -111.89105°W",
}, "\n") .. "\n"
add("mullvadRelays", "countries and cities, relays skipped", { out = relayList })
add("mullvadRelays", "a city before any country", { out = "\tOrphan (orp) @ 1°N, 1°W\nSweden (se)\n\tGothenburg (got) @ 1°N\n" })
add("mullvadRelays", "no trailing line break", { out = "Sweden (se)\n\tGothenburg (got) @ 1°N" })
add("mullvadRelays", "empty", { out = "" })
add("mullvadRelays", "nothing", {})

add("mullvadConnect", "no target", {})
add("mullvadConnect", "a country", { target = { countryCode = "se" } })
add("mullvadConnect", "a city", { target = { countryCode = "se", cityCode = "got", label = "Gothenburg, Sweden" } })
add("mullvadConnect", "an empty city", { target = { countryCode = "se", cityCode = "" } })
add("mullvadConnect", "an empty country", { target = { countryCode = "", cityCode = "got" } })
add("mullvadConnect", "a city with no country", { target = { cityCode = "got" } })

-- IVPN
local ivpnUp = "VPN         : CONNECTED\n    us-ca-sjc.wg.example.net [192.0.2.20], San Jose (US), United States\nProtocol    : WireGuard\n"
local byHost = { ["us-ca-sjc.wg.example.net"] = { city = "San Jose", country = "United States" } }
add("ivpnStatus", "connected, its place known", { out = ivpnUp, ok = true, byHost = byHost })
add("ivpnStatus", "connected, its place not listed yet", { out = ivpnUp, ok = true, byHost = {} })
add("ivpnStatus", "a labelled server field", { out = "VPN : CONNECTED\nServer : nl-ams.wg.example.net\n", ok = true, byHost = byHost })
add("ivpnStatus", "disconnected", { out = "VPN         : DISCONNECTED\nFirewall    : Disabled\n", ok = true })
add("ivpnStatus", "reconnecting reads as connecting", { out = "VPN : RECONNECTING\n", ok = true })
add("ivpnStatus", "a word it does not know", { out = "VPN : PAUSED\n", ok = true })
add("ivpnStatus", "no state line, a daemon not answering", { out = "Error: Failed to connect to service\n", ok = true })
add("ivpnStatus", "a failed run", { out = ivpnUp, ok = false })
add("ivpnStatus", "nothing", { ok = true })

add("ivpnFailure", "not logged in", { out = "Error: Not logged in\n" })
add("ivpnFailure", "no servers", { out = "No servers found by your query\n" })
add("ivpnFailure", "vague", { out = "Please specify server more correctly\n" })
add("ivpnFailure", "service", { out = "Failed to connect to service" })
add("ivpnFailure", "a success", { out = "Connected\n" })
add("ivpnFailure", "empty", { out = "" })
add("ivpnFailure", "nothing", {})

local servers = table.concat({
  "PROTOCOL   | LOCATION                    | CITY             | COUNTRY       ",
  "WireGuard  | us-ca-sjc.wg.example.net    | San Jose (US)    | United States ",
  "OpenVPN    | us-ca1.gw.example.net       | San Jose (US)    | United States ",
  "WireGuard  | nl-ams.wg.example.net       | Amsterdam (NL)   | Netherlands",
  "WireGuard  | broken.wg.example.net       | Nowhere          | Atlantis",
  "WireGuard  | short.wg.example.net        | Short (NL)",
}, "\n")
add("ivpnServers", "WireGuard rows only", { out = servers })
add("ivpnServers", "empty", { out = "" })
add("ivpnServers", "nothing", {})

add("ivpnConnect", "no target", {})
add("ivpnConnect", "a gateway", { target = { countryCode = "us", cityCode = "us-ca-sjc.wg.example.net" } })
add("ivpnConnect", "a country", { target = { countryCode = "nl" } })
add("ivpnConnect", "empty codes", { target = { countryCode = "", cityCode = "" } })

-- The location contract
local good = { id = "se/got", label = "Gothenburg, Sweden", detail = "se got", countryCode = "se", cityCode = "got", terms = { "got", "se" } }
local function with(over)
  local t = {}
  for k, v in pairs(good) do t[k] = v end
  for k, v in pairs(over) do t[k] = v end
  return t
end
add("validateLocations", "good", { list = { good, with({ id = "se/mma", detail = "" }) } })
add("validateLocations", "empty", { list = {} })
add("validateLocations", "not a list", { list = "x" })
add("validateLocations", "a location that is not a table", { list = { good, "x" } })
add("validateLocations", "no label", { list = { with({ label = false }) } })
add("validateLocations", "an empty id", { list = { good, with({ id = "" }) } })
add("validateLocations", "a number for an id", { list = { with({ id = 5 }) } })
add("validateLocations", "an upper case country", { list = { with({ countryCode = "SE" }) } })
add("validateLocations", "a three letter country", { list = { with({ countryCode = "swe" }) } })
add("validateLocations", "no terms", { list = { with({ terms = false }) } })
add("validateLocations", "no terms at all is a list", { list = { with({ terms = {} }) } })
add("validateLocations", "terms keyed by name", { list = { with({ terms = { a = "x" } }) } })
add("validateLocations", "an empty term", { list = { with({ terms = { "got", "" } }) } })
add("validateLocations", "a term with a space", { list = { with({ terms = { "go t" } }) } })
add("validateLocations", "a term that is a number", { list = { with({ terms = { 5 } }) } })

-- The list's policy
for _, s in ipairs({ "connected", "connecting", "disconnecting", "disconnected", "unavailable", "unknown" }) do
  add("statusText", s, { name = "Mullvad", status = { state = s } })
end
add("statusText", "no status", { name = "IVPN" })
add("statusText", "no name", { status = { state = "connected" } })

add("connectedLabel", "a city and a country", { status = { state = "connected", city = "Gothenburg", country = "Sweden", hostname = "h" } })
add("connectedLabel", "a host alone", { status = { state = "connected", hostname = "se-got-wg-901" } })
add("connectedLabel", "a city with no country", { status = { state = "connected", city = "Gothenburg", hostname = "h" } })
add("connectedLabel", "nothing", { status = { state = "connected" } })

local cache = M.mullvadRelays(relayList)
add("targetLabel", "no target", { cache = cache })
add("targetLabel", "a listed city", { target = { countryCode = "se", cityCode = "got" }, cache = cache })
add("targetLabel", "a listed country", { target = { countryCode = "se" }, cache = cache })
add("targetLabel", "a country listed with no country name", { target = { countryCode = "zz", label = "Carried" },
  cache = { { id = "zz/a", label = "A, Z", countryCode = "zz", cityCode = "a", detail = "", terms = {} } } })
add("targetLabel", "a country listed with no name and no label", { target = { countryCode = "zz" },
  cache = { { id = "zz/a", label = "A, Z", countryCode = "zz", cityCode = "a", detail = "", terms = {} } } })
add("targetLabel", "not listed, with its label", { target = { countryCode = "us", cityCode = "us-ca-sjc.wg.example.net", label = "San Jose, United States" }, cache = {} })
add("targetLabel", "not listed, a city", { target = { countryCode = "se", cityCode = "zzz" }, cache = cache })
add("targetLabel", "not listed, a country", { target = { countryCode = "de" }, cache = cache })

for _, cc in ipairs({ "se", "us", "al", "SE", "s", "sss", "a1", "zz", "" }) do add("flag", "'" .. cc .. "'", { cc = cc }) end
add("flag", "nothing", {})

add("recentTarget", "the most recent listed place", { cache = cache, order = { "de/ber", "se/mma", "al/tia" } })
add("recentTarget", "nothing remembered is listed", { cache = cache, order = { "de/ber" } })
add("recentTarget", "nothing listed", { cache = {}, order = { "se/mma" } })
add("recentTarget", "an id twice", { cache = cache, order = { "al/tia", "se/got", "al/tia" } })
add("recentTarget", "no order", { cache = cache })

local read, stored, recent = { countryCode = "us", cityCode = "chi" }, { countryCode = "se", cityCode = "got", label = "Gothenburg, Sweden" }, { countryCode = "al", cityCode = "tia", label = "Tirana, Albania" }
add("targetFrom", "the backend's own selection", { read = read, stored = stored, recent = recent })
add("targetFrom", "the remembered place", { stored = stored, recent = recent })
add("targetFrom", "a remembered place with no country", { stored = { cityCode = "got" }, recent = recent })
add("targetFrom", "the recent place", { recent = recent })
add("targetFrom", "nothing", {})

add("actionRow", "connected to a place", { current = { state = "connected", city = "Gothenburg", country = "Sweden" }, cache = cache, name = "Mullvad" })
add("actionRow", "connecting, nowhere named", { current = { state = "connecting" }, cache = cache, name = "Mullvad" })
add("actionRow", "disconnected with a target", { current = { state = "disconnected" }, target = stored, cache = cache, name = "Mullvad" })
add("actionRow", "disconnected with nowhere", { current = { state = "disconnected" }, cache = {}, name = "IVPN" })
add("actionRow", "not answering", { current = { state = "unavailable" }, target = { countryCode = "se" }, cache = cache, name = "Mullvad" })
add("actionRow", "no status", { cache = {}, name = "Mullvad" })

local entries = { { id = "mullvad", name = "Mullvad", usable = true }, { id = "ivpn", name = "IVPN", usable = false } }
add("providerChoices", "the active one installed", { entries = entries, activeId = "mullvad" })
add("providerChoices", "the active one missing", { entries = entries, activeId = "ivpn" })
add("providerChoices", "both installed, a name missing", { entries = { { id = "mullvad", name = "Mullvad", usable = true }, { id = "ivpn", usable = true } }, activeId = "ivpn" })
add("providerChoices", "none", { entries = {} })

add("unavailableRow", "with its note", { name = "IVPN", note = "The IVPN app provides the ivpn CLI." })
add("unavailableRow", "with nothing", {})
add("waitingRow", "the row", {})
add("refusedRow", "named", { name = "Mullvad" })
add("refusedRow", "unnamed", {})

local base = { available = true, current = { state = "disconnected" }, target = stored, cache = cache, name = "Mullvad" }
local function v(over)
  local t = {}
  for k, x in pairs(base) do t[k] = x end
  for k, x in pairs(over) do t[k] = x end
  return t
end
add("rows", "the whole list", v({ query = "" }))
add("rows", "a typed query drops the action row", v({ query = "got" }))
add("rows", "waiting for the places", v({ cache = {} }))
add("rows", "a refused listing", v({ cache = {}, refused = true }))
add("rows", "no CLI", v({ available = false, note = "The Mullvad VPN app provides the mullvad CLI." }))
add("rows", "IVPN's places", v({ cache = M.ivpnServers(servers), name = "IVPN", target = nil, current = { state = "connected", hostname = "us-ca-sjc.wg.example.net", city = "San Jose", country = "United States" } }))

-- The state file
local twoTargets = { mullvad = { countryCode = "se", cityCode = "got", label = "Gothenburg, Sweden" }, ivpn = { countryCode = "nl" } }
add("stateFrom", "a provider and targets", { v = { provider = "mullvad", targets = twoTargets } })
add("stateFrom", "a provider alone", { v = { provider = "ivpn" } })
add("stateFrom", "targets alone", { v = { targets = twoTargets } })
add("stateFrom", "an empty object", { v = {} })
add("stateFrom", "not an object", { v = "mullvad" })
add("stateFrom", "nothing", {})
add("stateFrom", "a provider that is not text", { v = { provider = 3 } })
add("stateFrom", "targets that are not an object", { v = { targets = "se" } })
add("stateFrom", "a target that is not an object", { v = { targets = { mullvad = "se" } } })
add("stateFrom", "a target with no country is kept", { v = { targets = { mullvad = { cityCode = "got" } } } })
add("stateFrom", "a target's fields that are not text dropped", { v = { targets = { mullvad = { countryCode = "se", cityCode = 7, label = false, extra = "x" } } } })
add("stateFrom", "unknown fields dropped", { v = { provider = "mullvad", extra = true } })
add("seedState", "both settings", { provider = "ivpn", targets = twoTargets })
add("seedState", "no settings", {})
add("seedState", "a provider that is not text", { provider = 5, targets = twoTargets })
add("seedState", "targets that are not an object", { provider = "mullvad", targets = "x" })
add("seedState", "a target that is not an object", { provider = "mullvad", targets = { mullvad = 4 } })
add("stateEmpty", "empty", { state = { targets = {} } })
add("stateEmpty", "a provider", { state = { provider = "mullvad", targets = {} } })
add("stateEmpty", "a target", { state = { targets = { ivpn = { countryCode = "nl" } } } })
add("storedTarget", "this backend's", { state = { targets = twoTargets }, id = "mullvad" })
add("storedTarget", "another backend's only", { state = { targets = { ivpn = { countryCode = "nl" } } }, id = "mullvad" })
add("storedTarget", "no country", { state = { targets = { mullvad = { cityCode = "got" } } }, id = "mullvad" })
add("storedTarget", "a country that is not text", { state = { targets = { mullvad = { countryCode = 4 } } }, id = "mullvad" })
add("storedTarget", "no targets", { state = {}, id = "mullvad" })
add("rememberTarget", "into an empty state", { state = { targets = {} }, id = "mullvad", loc = { id = "se/got", countryCode = "se", cityCode = "got", label = "Gothenburg, Sweden" } })
add("rememberTarget", "over this backend's, keeping the other", { state = { provider = "mullvad", targets = twoTargets }, id = "mullvad", loc = { countryCode = "us", cityCode = "chi", label = "Chicago, USA" } })
add("rememberTarget", "a country alone", { state = { targets = {} }, id = "ivpn", loc = { countryCode = "de", label = "Germany" } })
add("withProvider", "a first choice", { state = { targets = {} }, id = "mullvad" })
add("withProvider", "a switch, targets kept", { state = { provider = "mullvad", targets = twoTargets }, id = "ivpn" })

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
local doc = '{\n  "kind": "vpn.model",\n  "about": "The VPN plugin\'s pure half, each backend\'s reading of its CLI and its connect arguments, the location contract and the list\'s policy, recorded from plugins/vpn/model.lua by test/vpn-record.lua, docs/DESIGN-APP-VPN.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/vpn"')
local f = assert(io.open(here .. "fixtures/vpn/model.json", "wb"))
f:write(doc)
f:close()
print("vpn, recorded " .. #cases .. " case(s)")
