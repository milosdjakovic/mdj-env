-- Records test/fixtures/speedtest/model.json from plugins/speedtest/model.lua, the Speed Test plugin's
-- pure half, docs/DESIGN-APP-SPEEDTEST.md. Each case is plain values in and what the Lua answered out,
-- wrapped as { value } or { none = true } so an answer of nothing is recorded too. Every network name
-- and every run is invented. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/speedtest-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/speedtest/model.lua"))()
local calls = assert(loadfile(here .. "speedtest-calls.lua"))()

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(M, kind, input) }
end

add("constants", "the placeholders, the graph heights and the defaults", {})

for _, bits in ipairs({ 86165632, 999999, 100000000, 0 }) do add("rate", "bits " .. bits, { bits = bits }) end
add("rate", "nothing", {})
add("mbpsText", "under a hundred", { value = 81.14 })
add("mbpsText", "a hundred and over", { value = 412.6 })
for _, rpm in ipairs({ 69, 100, 449, 450, 1200 }) do add("rating", "rpm " .. rpm, { rpm = rpm }) end
add("rating", "nothing", {})
add("loadedMs", "69 RPM", { rpm = 69 })
add("loadedMs", "zero", { rpm = 0 })
add("summarise", "an odd count", { samples = { 40, 10, 30, 20, 50 } })
add("summarise", "one", { samples = { 7 } })
add("summarise", "none", { samples = {} })
add("downsample", "fewer than the buckets", { samples = { 1, 2, 3 }, buckets = 12 })
add("downsample", "more than the buckets", { samples = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, buckets = 4 })
add("downsample", "none", { samples = {}, buckets = 4 })
add("median", "an even count", { values = { 4, 1, 3, 2 } })
add("peak", "a list", { values = { 3, 9.5, 2 } })
add("peak", "none", { values = {} })

local NOW = 1790000000
for _, d in ipairs({ 10, 60, 100, 150, 3000, 3700, 7300, 90000, 200000, 700000 }) do
  add("relative", d .. " seconds ago", { at = NOW - d, now = NOW })
end

add("settings", "nothing saved", {})
add("settings", "some saved, one not owned", { saved = { maxSeconds = 20, direction = "down", sequential = false, colour = "red" } })
add("ownsSetting", "cap", { key = "cap" })
add("ownsSetting", "not one", { key = "interface" })
local DEF = M.settings(nil)
add("describeRun", "the defaults", { settings = DEF })
add("describeRun", "upload, h3, relay, thirty", { settings = { direction = "up", sequential = false, protocol = "h3",
  privateRelay = true, maxSeconds = 30 } })
add("describeRun", "download, no runtime", { settings = { direction = "down" } })
for _, verb in ipairs({ "setDirection", "setMeasurement", "setRuntime", "setProtocol", "setRelay", "setCap" }) do
  add("choices", verb .. " over the defaults", { verb = verb, settings = DEF })
end
add("choices", "setRuntime with none saved", { verb = "setRuntime", settings = {} })
add("choices", "not a verb", { verb = "nameNetwork", settings = DEF })
add("choiceValue", "a direction", { verb = "setDirection", ref = "up" })
add("choiceValue", "a boolean", { verb = "setRelay", ref = "true" })
add("choiceValue", "a number", { verb = "setCap", ref = "200" })
add("choiceValue", "not offered", { verb = "setCap", ref = "7" })

local NAMES = { ["wifi:aaaa1111"] = "Hilltop Cafe", ["wifi:bbbb2222"] = "   " }
add("nameOf", "named", { names = NAMES, netId = "wifi:aaaa1111" })
add("nameOf", "blank", { names = NAMES, netId = "wifi:bbbb2222" })
add("label", "a fallback", { names = NAMES, netId = "wifi:cccc3333", fallback = "Wi-Fi cccc" })
add("label", "nothing at all", { names = NAMES })
add("network", "nothing connected", {})
add("network", "wired", { found = { iface = "en7", wifi = false } })
add("network", "Wi-Fi with its name", { found = { iface = "en0", wifi = true, profile = "dddd4444eeee", ssid = "Harbour Guest" } })
add("network", "Wi-Fi with a blank name", { found = { iface = "en0", wifi = true, profile = "dddd4444eeee", ssid = "  " } })
add("network", "Wi-Fi with no profile", { found = { iface = "en0", wifi = true } })

local function run(net, at, down, up, rpm, extra)
  local r = { net = net, at = at, down = down, up = up, rpm = rpm, label = "Old Label", kind = "wifi", iface = "en0" }
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end
local A, B, W = "wifi:aaaa1111", "wifi:dddd4444eeee", "iface:en7"
local RUNS = {
  run(A, NOW - 600, 86165632, 29991044, 341, { proto = "h2", l4s = "disabled", proxied = "not_proxied",
    endpoint = "edge-one", secs = 9.76, idleMs = 57.6, lat = { min = 40, med = 120, p95 = 300, max = 410 },
    strip = { 40, 80, 120, 300, 410 }, curve = { down = { 10, 60, 86 }, up = { 5, 20, 30 }, rpm = { 200, 300, 341 } } }),
  run(A, NOW - 90000, 40000000, 10000000, 80),
  run(B, NOW - 3000, 412600000, 120000000, 900, { label = "Harbour Guest" }),
  run(A, NOW - 800000, 55000000, nil, nil),
  run(W, NOW - 3000, 940000000, 900000000, 2000, { kind = "wired", iface = "en7", label = "en7" }),
}
add("add", "capped at two per network", { runs = RUNS, record = run(A, NOW, 90000000, 31000000, 350), cap = 2 })
add("add", "into nothing", { runs = {}, record = run(B, NOW, 1, 1, 1), cap = 50 })
add("forNetwork", "one network newest first", { runs = RUNS, netId = A })
add("forNetwork", "none", { runs = RUNS, netId = "wifi:none" })
add("byId", "found", { runs = RUNS, at = NOW - 3000 })
add("byId", "not found", { runs = RUNS, at = 5 })
add("networks", "newest first, a tie by id", { runs = RUNS })
add("clear", "one network", { runs = RUNS, netId = A })
add("clear", "everything", { runs = RUNS })

add("readProgress", "two lines with escapes and a partial one", { chunk =
  "\27[2K\rDownlink: 15.465 Mbps, 138 RPM - Uplink: 29.262 Mbps, 140 RPM\r\n\27[2KDownlink: 20.5 Mbps, 150 RPM - Uplink: 3.0 Mbps, 90 RPM\rDownlink: 22" })
add("readProgress", "nothing", { chunk = "hello" })
add("args", "the defaults", { settings = DEF, outPath = "/tmp/run-1.json" })
add("args", "everything set", { settings = { direction = "down", sequential = false, protocol = "h3", privateRelay = true,
  maxSeconds = 30 }, outPath = "/x.json" })
add("args", "upload only", { settings = { direction = "up", maxSeconds = 10 }, outPath = "/x.json" })

local NET = { id = A, label = "Hilltop Cafe", kind = "wifi", iface = "en0", named = true }
local TRAIL = {}
for k = 1, 50 do TRAIL[k] = { down = k * 2, up = k, rpm = 100 + k } end
add("parse", "a parallel run", { net = NET, settings = DEF, trail = TRAIL, at = NOW, parsed = {
  dl_throughput = 86165632, ul_throughput = 29991044, responsiveness = 341.7, base_rtt = 57.6,
  interface_name = "en0", test_endpoint = "edge-one.example.net",
  lud_foreign_h2_req_resp = { 50, 60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160, 170, 180 },
  dl_phase_duration = 9.7,
  other = { ["interface-type"] = { wifi = 3 }, protocols_seen = { h2 = 2, h3 = 2 }, l4s_enablement = { disabled = 4 },
    proxy_state = { not_proxied = 1 } } } })
add("parse", "a sequential run, per direction", { net = NET, settings = DEF, trail = {}, at = NOW, parsed = {
  dl_throughput = 1000000, ul_throughput = 2000000, dl_responsiveness = 300.4, ul_responsiveness = 150.6,
  lud_foreign_dl_h2_req_resp = { 10, 20 }, lud_foreign_ul_h2_req_resp = { 30 },
  dl_phase_duration = 5, ul_phase_duration = 4.5 } })
add("parse", "only the self samples", { net = NET, settings = DEF, at = NOW, parsed = {
  ul_throughput = 5, lud_self_dl_h2_req_resp = { 1 }, lud_self_ul_h2_req_resp = { 2, 3 } } })
add("parse", "nothing measured", { net = NET, settings = DEF, at = NOW, parsed = { base_rtt = 3 } })
add("parse", "not readable", { net = NET, settings = DEF, at = NOW })

add("runningSubtitle", "no terminal", { elapsed = 4, live = false })
add("runningSubtitle", "warming up", { elapsed = 1, live = true })
add("runningSubtitle", "figures", { elapsed = 6, live = true, latest = { down = 81.14, up = 12.5, rpm = 300 } })
add("resultTitle", "all three", { record = RUNS[1] })
add("resultTitle", "a fast link", { record = RUNS[3] })
add("resultTitle", "nothing", { record = {} })
add("summaryLine", "a run", { record = RUNS[1], label = "Hilltop Cafe" })
add("summaryLine", "no responsiveness", { record = RUNS[4], label = "Hilltop Cafe" })

local CTX = { available = true, running = false, live = true, elapsed = 0, settings = DEF, net = NET,
  names = NAMES, runs = RUNS, now = NOW }
local function with(t)
  local out = {}
  for k, v in pairs(CTX) do out[k] = v end
  for k, v in pairs(t) do out[k] = v end
  return out
end
add("topRows", "idle with history and other networks", { ctx = CTX })
add("topRows", "running with figures and a failed last run", { ctx = with({ running = true, elapsed = 3,
  latest = { down = 20, up = 3, rpm = 150 }, lastReason = "the run did not finish" }) })
add("topRows", "no tool, unnamed network with no runs", { ctx = with({ available = false,
  net = { id = "wifi:ffff", label = "Wi-Fi ffff", named = false }, runs = {} }) })
add("topRows", "a network with no runs yet", { ctx = with({ net = { id = W .. "x", label = "en8", named = true }, runs = { RUNS[1] } }) })
add("networkRows", "every network", { ctx = CTX })
add("networkRunsRows", "one network", { ctx = CTX, netId = B, label = "Harbour Guest" })
add("networkRunsRows", "none kept", { ctx = CTX, netId = "wifi:none", label = "Gone Network" })
add("namingRows", "typed", { query = "  Hilltop Upstairs ", net = NET, names = NAMES })
add("namingRows", "empty, named by macOS, a name given", { query = "", net = NET, names = NAMES })
add("namingRows", "empty, a made up label", { net = { id = "wifi:ffff", label = "Wi-Fi ffff", named = false }, names = {} })
for _, which in ipairs({ "networks", "name", "missing", "other" }) do add("help", which, { which = which, app = "Olm" }) end
add("nameNote", "a made up label", { net = { id = "wifi:ffff", label = "Wi-Fi ffff", named = false }, names = {}, app = "Olm" })
add("nameNote", "named by the person", { net = { id = A, label = "Wi-Fi aaaa", named = false }, names = NAMES, app = "Olm" })
add("nameNote", "a real name", { net = NET, names = {}, app = "Olm" })

add("runningPage", "no terminal", { state = { samples = {}, elapsed = 3, limit = 10, live = false } })
add("runningPage", "warming up", { state = { samples = {}, elapsed = 1, limit = 10, live = true } })
add("runningPage", "live figures", { state = { samples = { { down = 40, up = 10, rpm = 0 }, { down = 81.14, up = 12.5, rpm = 300 } },
  elapsed = 4, limit = 10, live = true } })
add("runningPage", "no responsiveness yet", { state = { samples = { { down = 1, up = 1 } }, elapsed = 1, limit = 20, live = true } })
add("resultPage", "a full run among others", { record = RUNS[1], label = "Hilltop Cafe", history = RUNS })
add("resultPage", "a bare run", { record = { at = 1, kind = "other" }, label = nil, history = {} })
add("resultPage", "download only, alone", { record = RUNS[4], label = "Hilltop Cafe", history = { RUNS[4] } })
local HIST = M.forNetwork(RUNS, A)
add("trendPage", "three runs with a note", { history = HIST, label = "Hilltop Cafe", note = "A note." })
add("trendPage", "none", { history = {}, label = "Quiet Network" })
add("trendPage", "one with a shape", { history = { RUNS[1] }, label = "Hilltop Cafe" })
add("trendPage", "one with no shape", { history = { RUNS[2] }, label = "Hilltop Cafe", note = "A note." })
add("textPage", "with a gap", { title = "Other networks", lines = { "One.", "", "Two." } })
add("standing", "among others", { record = RUNS[1], history = RUNS })
add("standing", "alone", { record = RUNS[1], history = { RUNS[1] } })
add("linkLine", "Wi-Fi", { record = RUNS[1] })
add("linkLine", "wired with nothing else", { record = { kind = "wired" } })
add("stateLine", "both", { record = RUNS[1] })
add("stateLine", "proxied only", { record = { proxied = "proxied" } })
add("stateLine", "neither", { record = {} })
add("series", "downs oldest first, a missing one skipped", { history = HIST, field = "up" })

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
local doc = '{\n  "kind": "speedtest.model",\n  "about": "The Speed Test plugin pure half, its settings, rows, the tool output read, the history and every pane page, recorded from plugins/speedtest/model.lua by test/speedtest-record.lua, docs/DESIGN-APP-SPEEDTEST.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/speedtest"')
local f = assert(io.open(here .. "fixtures/speedtest/model.json", "wb"))
f:write(doc)
f:close()
print("speedtest, recorded " .. #cases .. " case(s)")
