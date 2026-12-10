--- === Speedtest.model ===
---
--- The pure half of Speed Test, step 7.7a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SPEEDTEST.md.
--- Plain values in and plain values out, no hs, no clock, no files, so Olm.app's port,
--- olm/Plugins/SpeedTest/Model.swift, is held to the same answers by test/speedtest-record.lua.
---
--- It holds the settings and their words, every row of every level and what choosing one does,
--- the tool's progress lines and its finished record, the history's arithmetic, and every view of
--- the pane as a page, plain data that pane-nodes.lua turns into kit nodes and the app draws through
--- its Preview.Page. The time a run is shown at is the one thing handed in, a stamp function, since
--- a date in local time is each side's own business.
---
--- Every rule here was in chooser.lua, runner.lua, store.lua, util.lua or pane-nodes.lua, where
--- each one's reason is still written. What changed in the move is said where it changed.

local M = {}

--------------------------------------------------------------------------------
-- Figures
--------------------------------------------------------------------------------

function M.mbps(bits)
  if type(bits) ~= "number" then return nil end
  return bits / 1000000
end

function M.rate(bits)
  local mbps = M.mbps(bits)
  if not mbps then return nil end
  if mbps >= 100 then return string.format("%.0f", mbps) end
  return string.format("%.1f", mbps)
end

-- A throughput already in Mbps, worded the way rate words one in bits.
function M.mbpsText(value)
  if value >= 100 then return string.format("%.0f", value) end
  return string.format("%.1f", value)
end

function M.rating(rpm)
  if type(rpm) ~= "number" then return nil end
  if rpm < 100 then return "Low" end
  if rpm < 450 then return "Medium" end
  return "High"
end

function M.loadedMs(rpm)
  if type(rpm) ~= "number" or rpm <= 0 then return nil end
  return 60000 / rpm
end

function M.percentile(sorted, p)
  local n = #sorted
  if n == 0 then return nil end
  local idx = math.ceil(p * n)
  if idx < 1 then idx = 1 end
  if idx > n then idx = n end
  return sorted[idx]
end

function M.summarise(samples)
  if type(samples) ~= "table" or #samples == 0 then return nil end
  local sorted = {}
  for i, v in ipairs(samples) do sorted[i] = v end
  table.sort(sorted)
  return { min = sorted[1], med = M.percentile(sorted, 0.5), p95 = M.percentile(sorted, 0.95),
    max = sorted[#sorted] }
end

function M.downsample(samples, buckets)
  if type(samples) ~= "table" or #samples == 0 then return nil end
  local n = #samples
  local out = {}
  if n <= buckets then
    for i, v in ipairs(samples) do out[i] = v end
    return out
  end
  for b = 1, buckets do
    local from = math.floor((b - 1) * n / buckets) + 1
    local to = math.floor(b * n / buckets)
    if to < from then to = from end
    local sum, count = 0, 0
    for i = from, to do
      sum = sum + samples[i]
      count = count + 1
    end
    out[b] = sum / count
  end
  return out
end

function M.median(values)
  local s = M.summarise(values)
  return s and s.med
end

function M.peak(values)
  local hi = 0
  for i, v in ipairs(values or {}) do
    if i == 1 or v > hi then hi = v end
  end
  return hi
end

--------------------------------------------------------------------------------
-- Time
--------------------------------------------------------------------------------

--- M.relative(at, now, stamp) -> "2 minutes ago", stamp(at) past a week.
function M.relative(at, now, stamp)
  if type(at) ~= "number" then return "" end
  local delta = now - at
  if delta < 45 then return "just now" end
  if delta < 90 then return "a minute ago" end
  local minutes = math.floor(delta / 60)
  if minutes == 1 then return "a minute ago" end
  if minutes < 60 then return minutes .. " minutes ago" end
  local hours = math.floor(delta / 3600)
  if hours < 24 then return hours == 1 and "an hour ago" or (hours .. " hours ago") end
  local days = math.floor(delta / 86400)
  if days == 1 then return "yesterday" end
  if days < 7 then return days .. " days ago" end
  return stamp(at)
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

M.DEFAULTS = { direction = "both", sequential = true, maxSeconds = 10, protocol = "auto",
  privateRelay = false, cap = 50 }
local KEYS = { "direction", "sequential", "maxSeconds", "protocol", "privateRelay", "cap" }

--- M.settings(saved) -> every key present, a saved value of a key this does not own ignored.
function M.settings(saved)
  local out = {}
  for _, k in ipairs(KEYS) do
    local v = nil
    if type(saved) == "table" then v = saved[k] end
    if v == nil then v = M.DEFAULTS[k] end
    out[k] = v
  end
  return out
end

function M.ownsSetting(key) return M.DEFAULTS[key] ~= nil end

function M.describeRun(settings)
  local parts = {}
  if settings.direction == "down" then
    parts[#parts + 1] = "download only"
  elseif settings.direction == "up" then
    parts[#parts + 1] = "upload only"
  else
    parts[#parts + 1] = "both directions"
  end
  if settings.sequential then parts[#parts + 1] = "one at a time" end
  if settings.protocol and settings.protocol ~= "auto" then parts[#parts + 1] = settings.protocol end
  if settings.privateRelay then parts[#parts + 1] = "private relay" end
  parts[#parts + 1] = (settings.maxSeconds or 20) .. "s"
  return table.concat(parts, ", ")
end

-- The actions pane's settings, each verb's ring of values, its key in the settings and its words.
local PROTOCOL_WORDS = { auto = "Automatic", h3 = "HTTP/3", h2 = "HTTP/2", noL4S = "Without L4S" }
local VERBS = {
  setDirection = { key = "direction", ring = { "both", "down", "up" }, fallback = "both",
    word = function(v)
      if v == "down" then return "Download only" end
      if v == "up" then return "Upload only" end
      return "Both directions"
    end },
  setMeasurement = { key = "sequential", ring = { false, true }, bool = true,
    word = function(v) return v and "One direction at a time" or "Both at once" end,
    sub = function(v) return v and "closer to capacity" or "like real use" end },
  setRuntime = { key = "maxSeconds", ring = { 10, 20, 30 }, fallback = 20,
    word = function(v) return v .. " seconds" end,
    sub = function(v) return v == 10 and "noisier" or nil end },
  setProtocol = { key = "protocol", ring = { "auto", "h3", "h2", "noL4S" }, fallback = "auto",
    word = function(v) return PROTOCOL_WORDS[v] or v end },
  setRelay = { key = "privateRelay", ring = { false, true }, bool = true,
    word = function(v) return v and "Through the relay" or "Directly" end },
  setCap = { key = "cap", ring = { 25, 50, 200 },
    word = function(v) return v .. " runs" end },
}

--- M.choices(verb, settings) -> { { ref, title, subtitle, current } }, or an empty list for a verb
--- with none. ref is the value as text, which M.choiceValue reads back.
function M.choices(verb, settings)
  local v = VERBS[verb]
  if not v then return {} end
  local current = settings[v.key]
  if v.bool then
    current = current == true
  elseif current == nil then
    current = v.fallback
  end
  local out = {}
  for _, value in ipairs(v.ring) do
    out[#out + 1] = { ref = tostring(value), title = v.word(value),
      subtitle = v.sub and v.sub(value) or nil, current = value == current }
  end
  return out
end

--- M.choiceValue(verb, ref) -> the setting's key and the value a choice stands for, or nil.
function M.choiceValue(verb, ref)
  local v = VERBS[verb]
  if not v then return nil end
  for _, value in ipairs(v.ring) do
    if tostring(value) == ref then return v.key, value end
  end
  return nil
end

--------------------------------------------------------------------------------
-- Names
--------------------------------------------------------------------------------

local function visible(text)
  return type(text) == "string" and text:match("%S") ~= nil
end

function M.nameOf(names, netId)
  if not netId or type(names) ~= "table" then return nil end
  local name = names[netId]
  if not visible(name) then return nil end
  return name
end

function M.label(names, netId, fallback)
  return M.nameOf(names, netId) or fallback or "Unknown network"
end

--- M.network(found) -> { id, label, kind, iface, named } from what the system answered: iface,
--- the primary interface or nil, wifi whether it is a Wi-Fi interface, profile its AirPort ProfileID
--- and ssid its name, either nil.
function M.network(found)
  local iface = found and found.iface
  if not iface then return { id = "none", label = "No network", kind = "none", named = false } end
  if not found.wifi then
    return { id = "iface:" .. iface, label = iface, kind = "wired", iface = iface, named = true }
  end
  local ssid = visible(found.ssid) and found.ssid or nil
  local profile = found.profile
  local label = ssid
  if not label then label = profile and ("Wi-Fi " .. tostring(profile):sub(1, 4)) or "Wi-Fi" end
  return { id = profile and ("wifi:" .. profile) or ("iface:" .. iface), label = label, kind = "wifi",
    iface = iface, named = ssid ~= nil }
end

--------------------------------------------------------------------------------
-- The history
--------------------------------------------------------------------------------

-- Newest first, and two runs of one moment by network, so the order is the same on both sides.
local function byNewest(a, b)
  if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
  return (a.net or "") < (b.net or "")
end

--- M.add(runs, record, cap) -> the runs kept, newest first, at most cap per network.
function M.add(runs, record, cap)
  local ordered = {}
  for i, r in ipairs(runs or {}) do ordered[i] = r end
  ordered[#ordered + 1] = record
  table.sort(ordered, byNewest)
  local seen, kept = {}, {}
  for _, r in ipairs(ordered) do
    local net = r.net or "unknown"
    seen[net] = (seen[net] or 0) + 1
    if seen[net] <= cap then kept[#kept + 1] = r end
  end
  return kept
end

function M.forNetwork(runs, netId)
  local out = {}
  for _, r in ipairs(runs or {}) do
    if r.net == netId then out[#out + 1] = r end
  end
  table.sort(out, byNewest)
  return out
end

function M.byId(runs, at)
  if type(at) ~= "number" then return nil end
  for _, r in ipairs(runs or {}) do
    if r.at == at then return r end
  end
  return nil
end

--- M.networks(runs) -> every network with runs, newest activity first, a tie by id.
function M.networks(runs)
  local index, order = {}, {}
  for _, r in ipairs(runs or {}) do
    local net = r.net or "unknown"
    local entry = index[net]
    if not entry then
      entry = { id = net, label = r.label, kind = r.kind, count = 0, latest = 0 }
      index[net] = entry
      order[#order + 1] = entry
    end
    entry.count = entry.count + 1
    if (r.at or 0) > entry.latest then
      entry.latest = r.at or 0
      entry.label = r.label or entry.label
    end
  end
  -- Changed in the move: a tie in latest is settled by id, where it was settled by pairs order.
  table.sort(order, function(a, b)
    if a.latest ~= b.latest then return a.latest > b.latest end
    return a.id < b.id
  end)
  return order
end

--- M.clear(runs, netId) -> the runs left, every one gone when netId is nil.
function M.clear(runs, netId)
  if not netId then return {} end
  local kept = {}
  for _, r in ipairs(runs or {}) do
    if r.net ~= netId then kept[#kept + 1] = r end
  end
  return kept
end

--------------------------------------------------------------------------------
-- The tool
--------------------------------------------------------------------------------

local PROGRESS = "Downlink:%s*([%d%.]+)%s*Mbps,%s*(%d+)%s*RPM%s*%-%s*Uplink:%s*([%d%.]+)%s*Mbps,%s*(%d+)%s*RPM"

function M.readProgress(chunk)
  local found = {}
  if type(chunk) ~= "string" then return found end
  for down, downRpm, up, upRpm in chunk:gmatch(PROGRESS) do
    found[#found + 1] = { down = tonumber(down) or 0, up = tonumber(up) or 0,
      rpm = math.max(tonumber(downRpm) or 0, tonumber(upRpm) or 0) }
  end
  return found
end

--- M.args(settings, outPath) -> networkQuality's arguments.
function M.args(settings, outPath)
  local args = { "-c" .. outPath, "-M", tostring(settings.maxSeconds or 10) }
  if settings.sequential then args[#args + 1] = "-s" end
  if settings.direction == "down" then args[#args + 1] = "-u" end
  if settings.direction == "up" then args[#args + 1] = "-d" end
  if settings.protocol and settings.protocol ~= "auto" then
    args[#args + 1] = "-f"
    args[#args + 1] = settings.protocol
  end
  if settings.privateRelay then args[#args + 1] = "-p" end
  return args
end

-- Changed in the move: a tie is settled by the smaller name, where it was settled by pairs order.
local function dominant(counted)
  if type(counted) ~= "table" then return nil end
  local best, bestCount = nil, -1
  for key, count in pairs(counted) do
    if type(count) == "number" and (count > bestCount or (count == bestCount and key < best)) then
      best, bestCount = key, count
    end
  end
  return best
end

local function shortEndpoint(host)
  if type(host) ~= "string" then return nil end
  return host:match("^([^.]+)") or host
end

local function nonEmpty(list) return type(list) == "table" and #list > 0 end

local function joined(a, b)
  local out = {}
  for _, v in ipairs(type(a) == "table" and a or {}) do out[#out + 1] = v end
  for _, v in ipairs(type(b) == "table" and b or {}) do out[#out + 1] = v end
  return out
end

local function loadedSamples(p)
  if nonEmpty(p.lud_foreign_h2_req_resp) then return p.lud_foreign_h2_req_resp end
  if nonEmpty(p.lud_foreign_dl_h2_req_resp) or nonEmpty(p.lud_foreign_ul_h2_req_resp) then
    return joined(p.lud_foreign_dl_h2_req_resp, p.lud_foreign_ul_h2_req_resp)
  end
  if nonEmpty(p.lud_self_h2_req_resp) then return p.lud_self_h2_req_resp end
  if nonEmpty(p.lud_self_dl_h2_req_resp) or nonEmpty(p.lud_self_ul_h2_req_resp) then
    return joined(p.lud_self_dl_h2_req_resp, p.lud_self_ul_h2_req_resp)
  end
  return nil
end

local function num(v) return type(v) == "number" and v or nil end

local function rpmOf(p)
  if num(p.responsiveness) then return p.responsiveness end
  local dl, ul = num(p.dl_responsiveness), num(p.ul_responsiveness)
  if not dl and not ul then return nil end
  return math.floor(math.min(dl or ul, ul or dl) + 0.5)
end

local function secsOf(p)
  local dl, ul = num(p.dl_phase_duration), num(p.ul_phase_duration)
  if not dl and not ul then return nil end
  return (dl or 0) + (ul or 0)
end

M.CURVE_POINTS = 40

local function curveOf(trail)
  if type(trail) ~= "table" or #trail == 0 then return nil end
  local down, up, rpm = {}, {}, {}
  for i, s in ipairs(trail) do down[i], up[i], rpm[i] = s.down, s.up, s.rpm end
  return { down = M.downsample(down, M.CURVE_POINTS), up = M.downsample(up, M.CURVE_POINTS),
    rpm = M.downsample(rpm, M.CURVE_POINTS) }
end

--- M.parse(parsed, net, settings, trail, at) -> record, or nil and why. parsed is the tool's JSON
--- decoded, nil when it could not be read. The caller says when the tool wrote nothing at all.
function M.parse(parsed, net, settings, trail, at)
  if type(parsed) ~= "table" then return nil, "the tool wrote something this could not read" end
  if not (parsed.dl_throughput or parsed.ul_throughput) then
    return nil, "the run finished without measuring anything"
  end
  local other = type(parsed.other) == "table" and parsed.other or {}
  local latency = loadedSamples(parsed)
  return {
    at = at, net = net.id, label = net.label,
    kind = dominant(other["interface-type"]) or net.kind,
    iface = parsed.interface_name or net.iface,
    down = parsed.dl_throughput, up = parsed.ul_throughput,
    rpm = rpmOf(parsed), idleMs = parsed.base_rtt,
    lat = M.summarise(latency), strip = M.downsample(latency, 12), curve = curveOf(trail),
    proto = dominant(other.protocols_seen), l4s = dominant(other.l4s_enablement),
    proxied = dominant(other.proxy_state), endpoint = shortEndpoint(parsed.test_endpoint),
    secs = secsOf(parsed), direction = settings.direction,
    sequential = settings.sequential and true or false,
  }
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

-- A row: title, subTitle, icon, enabled, and item, the plain table choosing it reads. key names
-- the row for the app, the same for the same row across a redraw.
local function row(title, subTitle, icon, item, enabled, key)
  return { title = title, subTitle = subTitle, icon = icon, item = item, enabled = enabled ~= false,
    key = key }
end

function M.backRow() return row("Back", nil, "back", { act = "back", pane = "none" }, true, "back") end

function M.runningSubtitle(elapsed, live, latest)
  local text = elapsed .. "s"
  if not live then return "running, " .. text .. ", no live figures without script" end
  if not latest then return "warming up, " .. text end
  return string.format("%.1f down, %.1f up, %.0f RPM, %s", latest.down, latest.up, latest.rpm or 0, text)
end

function M.resultTitle(record)
  local parts = {}
  local down, up = M.rate(record.down), M.rate(record.up)
  if down then parts[#parts + 1] = down .. " down" end
  if up then parts[#parts + 1] = up .. " up" end
  if record.rpm then parts[#parts + 1] = string.format("%.0f RPM", record.rpm) end
  if #parts == 0 then return "Nothing measured" end
  return table.concat(parts, "   ")
end

--- M.summaryLine(record, label, stamp) -> the one line Return on a run copies.
function M.summaryLine(record, label, stamp)
  local parts = {}
  local down, up = M.rate(record.down), M.rate(record.up)
  if down then parts[#parts + 1] = down .. " Mbps down" end
  if up then parts[#parts + 1] = up .. " Mbps up" end
  if record.rpm then
    parts[#parts + 1] = string.format("%.0f RPM", record.rpm)
    local loaded = M.loadedMs(record.rpm)
    if loaded then parts[#parts + 1] = string.format("%.0f ms under load", loaded) end
  end
  parts[#parts + 1] = label
  parts[#parts + 1] = stamp(record.at)
  return table.concat(parts, ", ")
end

local function resultRow(ctx, record)
  local label = M.label(ctx.names, record.net, record.label)
  return row(M.resultTitle(record), M.relative(record.at, ctx.now, ctx.stamp) .. ", " .. label, "result",
    { act = "result", pane = "result", rid = record.at }, true, "run:" .. tostring(record.at))
end

--- M.topRows(ctx) -> the top level. ctx holds available, running, live, elapsed and latest for the
--- runner, lastReason, settings, net, names, runs, now and stamp.
function M.topRows(ctx)
  local rows = {}
  local net = ctx.net
  local label = M.label(ctx.names, net.id, net.label)
  if not ctx.available then
    rows[#rows + 1] = row("networkQuality is not on this Mac", "the tool this measures with ships with macOS",
      "problem", { act = "none", pane = "help", help = "missing" }, false, "missing")
  elseif ctx.running then
    rows[#rows + 1] = row("Stop", M.runningSubtitle(ctx.elapsed or 0, ctx.live, ctx.latest), "stop",
      { act = "stop", pane = "running" }, true, "stop")
  else
    rows[#rows + 1] = row("Run test", M.describeRun(ctx.settings) .. ", on " .. label, "run",
      { act = "run", pane = "trend" }, true, "start")
  end
  if ctx.lastReason then
    rows[#rows + 1] = row("The last run did not finish", ctx.lastReason, "problem",
      { act = "none", pane = "none" }, false, "failed")
  end
  local history = M.forNetwork(ctx.runs, net.id)
  for _, record in ipairs(history) do rows[#rows + 1] = resultRow(ctx, record) end
  if #history == 0 and ctx.available then
    rows[#rows + 1] = row("No runs on " .. label .. " yet",
      "one reading says little, the second one is where this starts to be useful", "empty",
      { act = "none", pane = "trend" }, false, "none")
  end
  local networks = M.networks(ctx.runs)
  if #networks > 1 then
    rows[#rows + 1] = row("Other networks", (#networks - 1) .. " more with runs kept", "networks",
      { act = "networks", pane = "help", help = "networks" }, true, "networks")
  end
  return rows
end

--- M.networkRows(ctx) -> Other networks, Back first and each network with runs.
function M.networkRows(ctx)
  local rows = { M.backRow() }
  for _, entry in ipairs(M.networks(ctx.runs)) do
    local sub = entry.count .. (entry.count == 1 and " run, " or " runs, ")
      .. M.relative(entry.latest, ctx.now, ctx.stamp)
    if entry.id == ctx.net.id then sub = sub .. ", connected now" end
    rows[#rows + 1] = row(M.label(ctx.names, entry.id, entry.label), sub, "networks",
      { act = "network", netId = entry.id, pane = "trend" }, true, "net:" .. entry.id)
  end
  return rows
end

--- M.networkRunsRows(ctx, netId, label) -> one network's runs, Back first.
function M.networkRunsRows(ctx, netId, label)
  local rows = { M.backRow() }
  local runs = M.forNetwork(ctx.runs, netId)
  for _, record in ipairs(runs) do rows[#rows + 1] = resultRow(ctx, record) end
  if #runs == 0 then
    rows[#rows + 1] = row("Nothing kept for " .. label, nil, "empty", { act = "none", pane = "none" }, false, "none")
  end
  return rows
end

M.NAMING_PLACEHOLDER = "Type a name for this network"

--- M.namingRows(query, net, names) -> Name This Network's level, its field the name.
function M.namingRows(query, net, names)
  local rows = { M.backRow() }
  local typed = type(query) == "string" and query:match("^%s*(.-)%s*$") or ""
  if typed ~= "" then
    rows[#rows + 1] = row("Call it " .. typed, "every run already kept here keeps its place", "name",
      { act = "nameSet", name = typed, pane = "help", help = "name" }, true, "nameSet")
  else
    rows[#rows + 1] = row("Currently " .. M.label(names, net.id, net.label),
      net.named and "this is the network's real name" or "macOS is not telling this Mac the real name",
      "name", { act = "none", pane = "help", help = "name" }, false, "current")
  end
  if M.nameOf(names, net.id) then
    rows[#rows + 1] = row("Remove the name", "go back to whatever macOS answers", "clear",
      { act = "nameClear", pane = "help", help = "name" }, true, "nameClear")
  end
  return rows
end

M.PLACEHOLDER = "Measure this connection"
M.NETWORKS_PLACEHOLDER = "Networks measured from this Mac"

--------------------------------------------------------------------------------
-- Words the pane says about a row that is not a measurement
--------------------------------------------------------------------------------

--- M.help(which, app) -> { title, lines }, or nil. app names the program that would need Location
--- Services, Hammerspoon or Olm, changed in the move from always Hammerspoon.
function M.help(which, app)
  if which == "networks" then
    return { title = "Other networks", lines = {
      "Every network this Mac has measured, each with its own history kept separately.",
      "",
      "A trend drawn across two different networks would be a number about nowhere, which is why they never share a line.",
    } }
  elseif which == "name" then
    return { title = "Name This Network", lines = {
      "Wi-Fi network names are a location on modern macOS, so an app is only told one if it holds Location Services permission, and " .. app .. " has never asked for it. It is not refused outright either, the name simply comes back blank, which is why this shows a made up label instead.",
      "",
      "Nothing is lost by that. Readings are filed against the network profile itself, which needs no permission and does not change, so naming a network here only changes what it is called on screen. Every reading already kept stays exactly where it is.",
      "",
      "Granting " .. app .. " Location Services in System Settings would make the real names appear on their own.",
    } }
  elseif which == "missing" then
    return { title = "Nothing to measure with", lines = {
      "networkQuality ships with macOS and lives in /usr/bin. This Mac answers nothing there.",
      "",
      "The history already kept still opens and still reads.",
    } }
  end
  return nil
end

--- M.nameNote(net, names, app) -> the paragraph under a trend headed by a made up label, or nil.
function M.nameNote(net, names, app)
  if net.named then return nil end
  if M.nameOf(names, net.id) then return nil end
  return "This is a made up label. macOS treats a Wi-Fi name as a location and only tells an app "
    .. "that holds Location Services, which " .. app .. " has never been granted. Readings are filed "
    .. "against the network itself rather than its name, so nothing is mixed up by it. Name it "
    .. "from the actions pane, or grant the permission and real names appear on their own."
end

--------------------------------------------------------------------------------
-- The pane, as a page
--------------------------------------------------------------------------------
--
-- A page is a list of sections set the gap m apart, each a list of items set the gap xs apart. An
-- item is one of heading { label, facts }, figures { down, up }, title { text, muted }, body { text },
-- meta { text }, paragraph { text }, curve { values, color, height }, bars { values, color, height,
-- mark }, stack { items }, a column with no gap, and spacer. A colour is a rank, primary, secondary
-- or tertiary, and a height a number of points, see pane-nodes.lua for why the graphs differ.

M.GRAPH_H = 30
M.STRIP_H = 22

local function heading(label, facts) return { kind = "heading", label = label, facts = facts } end
local function meta(text) return { kind = "meta", text = text } end
local function paragraph(text) return { kind = "paragraph", text = text } end
local function curve(values, color, height)
  return { kind = "curve", values = values or {}, color = color, height = height or M.GRAPH_H }
end
local function bars(values, color, height, mark)
  return { kind = "bars", values = values or {}, color = color, height = height or M.GRAPH_H, mark = mark and true or false }
end

-- A heading, a graph and an optional line under it, every graph's block.
local function seriesBlock(label, facts, graph, line)
  local items = { heading(label, facts), graph }
  if line then items[#items + 1] = meta(line) end
  return items
end

local function throughput(down, up)
  local blocks = {}
  if down and #down > 0 then
    blocks[#blocks + 1] = seriesBlock("DOWNLOAD", "Peak " .. M.mbpsText(M.peak(down)) .. " Mbps", curve(down, "primary"))
  end
  if up and #up > 0 then
    blocks[#blocks + 1] = seriesBlock("UPLOAD", "Peak " .. M.mbpsText(M.peak(up)) .. " Mbps", curve(up, "secondary"))
  end
  return blocks
end

local function seriesOf(samples, field)
  local out = {}
  for i, s in ipairs(samples or {}) do out[i] = s[field] or 0 end
  return out
end

local function figures(down, up)
  if not down and not up then return nil end
  return { kind = "figures", down = down, up = up }
end

--- M.runningPage(state) -> the run being taken, state.samples, elapsed, limit and live.
function M.runningPage(state)
  local samples = state.samples or {}
  local latest = samples[#samples]
  local head = heading("MEASURING", state.elapsed .. "s of " .. state.limit .. "s")
  if not state.live then
    return { { head, { kind = "title", text = "Running." } },
      { paragraph("No figures while this runs. The tool only reports progress to a terminal, "
        .. "and script, which is what gives it one, is missing from this Mac.") } }
  end
  if not latest then
    return { { head, { kind = "title", text = "Warming up" } },
      { paragraph("The first figures land a second or two in, once the flows are open.") } }
  end
  local page = { { head, figures(string.format("%.1f", latest.down), string.format("%.1f", latest.up)) } }
  for _, block in ipairs(throughput(seriesOf(samples, "down"), seriesOf(samples, "up"))) do page[#page + 1] = block end
  local rating = M.rating(latest.rpm)
  if latest.rpm and latest.rpm > 0 then
    page[#page + 1] = seriesBlock("RESPONSIVENESS", rating, curve(seriesOf(samples, "rpm"), "tertiary", M.STRIP_H),
      string.format("%.0f RPM, %.0f ms under load", latest.rpm, M.loadedMs(latest.rpm) or 0))
  else
    page[#page + 1] = { heading("RESPONSIVENESS", rating), meta("Not measured yet") }
  end
  page[#page + 1] = { paragraph("These are live and still settling. The reading that gets "
    .. "kept is the tool's own final answer rather than the last of these.") }
  return page
end

function M.standing(record, history)
  if not (record and record.down and history) then return nil end
  local better, total = 0, 0
  for _, other in ipairs(history) do
    if other.at ~= record.at and other.down then
      total = total + 1
      if record.down > other.down then better = better + 1 end
    end
  end
  if total == 0 then return nil end
  return "Faster than " .. better .. " of the last " .. total .. " runs here"
end

function M.linkLine(record)
  local parts = {}
  local kind = record.kind == "wifi" and "Wi-Fi" or tostring(record.kind or "link")
  parts[#parts + 1] = kind:sub(1, 1):upper() .. kind:sub(2)
  if record.iface then parts[#parts + 1] = record.iface end
  if record.proto then parts[#parts + 1] = record.proto:upper() end
  return table.concat(parts, ", ")
end

function M.stateLine(record)
  local parts = {}
  if record.l4s then parts[#parts + 1] = "L4S " .. (record.l4s == "enabled" and "on" or "off") end
  if record.proxied then
    parts[#parts + 1] = record.proxied == "not_proxied" and "not proxied" or "proxied"
  end
  if #parts == 0 then return nil end
  return table.concat(parts, ", ")
end

--- M.resultPage(record, label, history) -> one finished run in full.
function M.resultPage(record, label, history)
  local page = {}
  page[#page + 1] = { figures(M.rate(record.down), M.rate(record.up))
    or { kind = "title", text = "Nothing measured", muted = true } }
  local shape = record.curve or {}
  for _, block in ipairs(throughput(shape.down, shape.up)) do page[#page + 1] = block end
  if record.rpm then
    local detail = { string.format("%.0f RPM", record.rpm) }
    local loaded = M.loadedMs(record.rpm)
    if loaded then detail[#detail + 1] = string.format("%.0f ms under load", loaded) end
    if record.idleMs then detail[#detail + 1] = string.format("%.0f ms idle", record.idleMs) end
    page[#page + 1] = { heading("RESPONSIVENESS", M.rating(record.rpm)), meta(table.concat(detail, ", ")) }
  end
  if record.strip and record.lat then
    local range = string.format("%.0f to %.0f ms", record.lat.min or 0, record.lat.max or 0)
    page[#page + 1] = seriesBlock("LATENCY UNDER LOAD", range, curve(record.strip, "tertiary", M.STRIP_H),
      record.lat.med and string.format("Median %.0f ms, 95th %.0f ms", record.lat.med,
        record.lat.p95 or record.lat.med) or nil)
  end
  local link = { meta(M.linkLine(record)) }
  local state = M.stateLine(record)
  if state then link[#link + 1] = meta(state) end
  local where = {}
  if record.endpoint then where[#where + 1] = record.endpoint end
  if record.secs then where[#where + 1] = string.format("%.0f s", record.secs) end
  if #where > 0 then link[#link + 1] = meta(table.concat(where, ", ")) end
  page[#page + 1] = { heading("LINK"), { kind = "stack", items = link } }
  local place = M.standing(record, history)
  if place then page[#page + 1] = { heading(string.upper(label or "THIS NETWORK")), meta(place) } end
  return page
end

--- M.series(history, field) -> one field's values, oldest first.
function M.series(history, field)
  local values = {}
  for i = #history, 1, -1 do
    local v = history[i][field]
    if v then values[#values + 1] = v end
  end
  return values
end

local function direction(label, values, color)
  local median = M.median(values)
  return seriesBlock(label, "Now " .. M.rate(values[#values]) .. ", best " .. M.rate(M.peak(values)) .. " Mbps",
    bars(values, color, nil, true), median and ("Median " .. M.rate(median) .. " Mbps") or nil)
end

--- M.trendPage(history, label, note) -> a network's own past, history newest first.
function M.trendPage(history, label, note)
  local page = { { heading("TREND", (#history > 0) and (#history .. " runs") or nil),
    { kind = "body", text = label or "This network" } } }
  local function addNote()
    if note then page[#page + 1] = { paragraph(note) } end
  end
  if #history == 0 then
    page[#page + 1] = { paragraph("No runs on this network yet. One takes about ten "
      .. "seconds and draws its own graph while it goes.") }
    addNote()
    return page
  end
  if #history == 1 then
    local only = history[1]
    page[#page + 1] = { paragraph("One reading so far, so this is its own shape rather than a trend.") }
    local shape = only.curve
    if shape and (shape.down or shape.up) then
      for _, block in ipairs(throughput(shape.down, shape.up)) do page[#page + 1] = block end
    else
      page[#page + 1] = { heading("THIS READING", (M.rate(only.down) or "?") .. " down, " .. (M.rate(only.up) or "?") .. " up"),
        paragraph("It was taken before the live figures were kept, so it has no shape of its own. The next one will.") }
    end
    addNote()
    return page
  end
  local downs, ups, rpms = M.series(history, "down"), M.series(history, "up"), M.series(history, "rpm")
  if #downs > 0 then page[#page + 1] = direction("DOWNLOAD", downs, "primary") end
  if #ups > 0 then page[#page + 1] = direction("UPLOAD", ups, "secondary") end
  if #rpms > 0 then
    local median = M.median(rpms)
    page[#page + 1] = seriesBlock("RESPONSIVENESS", median and string.format("Median %.0f RPM", median) or nil,
      bars(rpms, "tertiary", M.STRIP_H))
  end
  addNote()
  return page
end

--- M.textPage(title, lines) -> a block of explanation, an empty line standing for a gap.
function M.textPage(title, lines)
  local items = {}
  for _, str in ipairs(lines or {}) do
    items[#items + 1] = (str == "") and { kind = "spacer" } or paragraph(str)
  end
  return { { heading(string.upper(title or "")), { kind = "stack", items = items } } }
end

return M
