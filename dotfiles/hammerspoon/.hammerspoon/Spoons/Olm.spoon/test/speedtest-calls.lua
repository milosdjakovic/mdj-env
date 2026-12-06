-- How a case of test/fixtures/speedtest/model.json calls plugins/speedtest/model.lua, shared by
-- test/speedtest-record.lua, which records the answers, and test/fixtures.lua, which replays them, so
-- the two can never call it two ways. An answer is { value = ... }, or { none = true } where the
-- model answered nothing. olm-fixtures' runSpeedTest is its twin.
--
-- A run's date and time is each side's own, in local time, so a case is given a stamp in UTC here,
-- the day without its leading zero, the month's short name, the hours and minutes, which the Swift
-- replay formats the same way.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
function C.stamp(at)
  local t = os.date("!*t", at)
  return string.format("%d %s %02d:%02d", t.day, MONTHS[t.month], t.hour, t.min)
end

local function ctx(i)
  local out = {}
  for k, v in pairs(i.ctx or {}) do out[k] = v end
  out.stamp = C.stamp
  return out
end

function C.answer(M, kind, i)
  if kind == "constants" then
    return wrap({ placeholder = M.PLACEHOLDER, networks = M.NETWORKS_PLACEHOLDER, naming = M.NAMING_PLACEHOLDER,
      graph = M.GRAPH_H, strip = M.STRIP_H, curvePoints = M.CURVE_POINTS, defaults = M.DEFAULTS })
  end
  if kind == "rate" then return wrap(M.rate(i.bits)) end
  if kind == "mbpsText" then return wrap(M.mbpsText(i.value)) end
  if kind == "rating" then return wrap(M.rating(i.rpm)) end
  if kind == "loadedMs" then return wrap(M.loadedMs(i.rpm)) end
  if kind == "summarise" then return wrap(M.summarise(i.samples)) end
  if kind == "downsample" then return wrap(M.downsample(i.samples, i.buckets)) end
  if kind == "median" then return wrap(M.median(i.values)) end
  if kind == "peak" then return wrap(M.peak(i.values)) end
  if kind == "relative" then return wrap(M.relative(i.at, i.now, C.stamp)) end
  if kind == "settings" then return wrap(M.settings(i.saved)) end
  if kind == "ownsSetting" then return wrap(M.ownsSetting(i.key)) end
  if kind == "describeRun" then return wrap(M.describeRun(i.settings)) end
  if kind == "choices" then return wrap(M.choices(i.verb, i.settings)) end
  if kind == "choiceValue" then
    local key, value = M.choiceValue(i.verb, i.ref)
    if key == nil then return wrap(nil) end
    return wrap({ key = key, value = value })
  end
  if kind == "nameOf" then return wrap(M.nameOf(i.names, i.netId)) end
  if kind == "label" then return wrap(M.label(i.names, i.netId, i.fallback)) end
  if kind == "network" then return wrap(M.network(i.found)) end
  if kind == "add" then return wrap(M.add(i.runs, i.record, i.cap)) end
  if kind == "forNetwork" then return wrap(M.forNetwork(i.runs, i.netId)) end
  if kind == "byId" then return wrap(M.byId(i.runs, i.at)) end
  if kind == "networks" then return wrap(M.networks(i.runs)) end
  if kind == "clear" then return wrap(M.clear(i.runs, i.netId)) end
  if kind == "readProgress" then return wrap(M.readProgress(i.chunk)) end
  if kind == "args" then return wrap(M.args(i.settings, i.outPath)) end
  if kind == "parse" then
    local record, why = M.parse(i.parsed, i.net, i.settings, i.trail, i.at)
    if record then return wrap({ record = record }) end
    return wrap({ why = why })
  end
  if kind == "runningSubtitle" then return wrap(M.runningSubtitle(i.elapsed, i.live, i.latest)) end
  if kind == "resultTitle" then return wrap(M.resultTitle(i.record)) end
  if kind == "summaryLine" then return wrap(M.summaryLine(i.record, i.label, C.stamp)) end
  if kind == "topRows" then return wrap(M.topRows(ctx(i))) end
  if kind == "networkRows" then return wrap(M.networkRows(ctx(i))) end
  if kind == "networkRunsRows" then return wrap(M.networkRunsRows(ctx(i), i.netId, i.label)) end
  if kind == "namingRows" then return wrap(M.namingRows(i.query, i.net, i.names)) end
  if kind == "help" then return wrap(M.help(i.which, i.app)) end
  if kind == "nameNote" then return wrap(M.nameNote(i.net, i.names, i.app)) end
  if kind == "runningPage" then return wrap(M.runningPage(i.state)) end
  if kind == "resultPage" then return wrap(M.resultPage(i.record, i.label, i.history)) end
  if kind == "trendPage" then return wrap(M.trendPage(i.history, i.label, i.note)) end
  if kind == "textPage" then return wrap(M.textPage(i.title, i.lines)) end
  if kind == "standing" then return wrap(M.standing(i.record, i.history)) end
  if kind == "linkLine" then return wrap(M.linkLine(i.record)) end
  if kind == "stateLine" then return wrap(M.stateLine(i.record)) end
  if kind == "series" then return wrap(M.series(i.history, i.field)) end
  error("speedtest-calls: no kind " .. tostring(kind))
end

return C
