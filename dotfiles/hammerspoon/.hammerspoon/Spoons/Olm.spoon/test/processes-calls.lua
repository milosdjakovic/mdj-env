-- How a case of test/fixtures/processes/model.json calls plugins/processes/model.lua, shared by
-- test/processes-record.lua, which records the answers, and test/fixtures.lua, which replays them, so
-- the two can never call it two ways. An answer is { value = ... }, or { none = true } where the
-- model answered nothing. olm-fixtures' runProcessesModel is its twin.
--
-- A tool's output goes in as the text the tool prints, so a case pins the parse and what is built
-- from it together. A table the model keys by pid comes out as a list ordered by pid, since JSON
-- keys are strings.

local C = {}

local function wrap(v)
  if v == nil then return { none = true } end
  return { value = v }
end

local function byPid(t, field)
  local pids = {}
  for pid in pairs(t) do pids[#pids + 1] = pid end
  table.sort(pids)
  local out = {}
  for i, pid in ipairs(pids) do
    local v = t[pid]
    if field then out[i] = { pid = pid, [field] = v } else out[i] = v end
  end
  return out
end

local function setList(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local function procsOf(M, out)
  local procs, groups = M.parseProcs(out or "")
  return procs, groups
end

-- The readings by key as a list ordered by key.
local function readingList(readings)
  local keys = setList(readings)
  local out = {}
  for i, k in ipairs(keys) do
    local r = readings[k]
    out[i] = { key = k, cpu = r.cpu, rss = r.rss, score = r.score, at = r.at }
  end
  return out
end

local function readingsOf(list)
  local out = {}
  for _, r in ipairs(list or {}) do out[r.key] = { cpu = r.cpu, rss = r.rss, score = r.score, at = r.at } end
  return out
end

function C.answer(M, kind, i)
  if kind == "constants" then
    return wrap({ commandMax = M.COMMAND_MAX, subtitleMax = M.SUBTITLE_MAX, cpuFloor = M.CPU_FLOOR,
      warmup = M.WARMUP_SECONDS, defaults = M.METRIC_DEFAULTS, placeholder = M.PLACEHOLDER,
      procsArgs = M.PROCS_ARGS, groupsArgs = M.GROUPS_ARGS, sampleArgs = M.SAMPLE_ARGS, dockerArgs = M.DOCKER_ARGS,
      glyphs = M.GLYPHS, light = M.LIGHT, emoji = M.EMOJI, runtime = M.RUNTIME })
  end
  if kind == "etimeSeconds" then return wrap(M.etimeSeconds(i.s)) end
  if kind == "humanDuration" then return wrap(M.humanDuration(i.seconds)) end
  if kind == "humanBytes" then return wrap(M.humanBytes(i.kb)) end
  if kind == "basename" then return wrap(M.basename(i.path)) end
  if kind == "dirname" then return wrap(M.dirname(i.path)) end
  if kind == "elide" then return wrap(M.elide(i.s, i.max)) end
  if kind == "parseProcs" then
    local procs, groups = procsOf(M, i.out)
    local gl = {}
    for _, pgid in ipairs(setList(groups)) do
      local pids = {}
      for j, p in ipairs(groups[pgid]) do pids[j] = p.pid end
      gl[#gl + 1] = { pgid = pgid, pids = pids }
    end
    return wrap({ procs = byPid(procs), groups = gl })
  end
  if kind == "orderGroup" then
    local _, groups = procsOf(M, i.out)
    return wrap(M.orderGroup(groups[i.pgid] or {}, i.max))
  end
  if kind == "policy" then
    local p = M.policy(i.opts, i.home)
    return wrap({ runtimes = setList(p.runtimes), ignore = p.ignore, devRoots = p.devRoots,
      genericDirs = setList(p.genericDirs), grace = p.grace, confirmAbove = p.confirmAbove, timeout = p.timeout })
  end
  if kind == "unconfigured" then return wrap(M.unconfigured(i.source, M.policy(i.opts, i.home))) end
  if kind == "ignored" then return wrap(M.ignored(M.policy(i.opts, i.home), i.command)) end
  if kind == "underDevRoot" then return wrap(M.underDevRoot(M.policy(i.opts, i.home), i.cwd)) end
  if kind == "listenArgs" then return wrap(M.listenArgs(i.user)) end
  if kind == "cwdArgs" then return wrap(M.cwdArgs(i.pids)) end
  if kind == "namesArgs" then return wrap(M.namesArgs(i.user)) end
  if kind == "parseListeners" then return wrap(byPid(M.parseListeners(i.out))) end
  if kind == "parseCwds" then return wrap(byPid(M.parseCwds(i.out), "cwd")) end
  if kind == "parseNames" then return wrap(byPid(M.parseNames(i.out), "name")) end
  if kind == "publishedPorts" then return wrap(M.publishedPorts(i.field)) end
  if kind == "portScan" then
    local policy = M.policy(i.opts, i.home)
    local listeners = M.parseListeners(i.listenOut)
    local procs, groups = procsOf(M, i.procsOut)
    local pids = M.listenerPids(listeners, policy)
    return wrap({ pids = pids, rows = M.portRows(pids, listeners, procs, groups, M.parseCwds(i.cwdOut), policy, i.now) })
  end
  if kind == "runtimeScan" then
    local policy = M.policy(i.opts, i.home)
    local procs, groups = procsOf(M, i.procsOut)
    local candidates, pids = M.runtimeCandidates(M.parseNames(i.namesOut), procs, policy)
    return wrap({ pids = pids,
      rows = M.runtimeRows(candidates, procs, groups, M.parseCwds(i.cwdOut), policy, i.now) })
  end
  if kind == "containerRows" then return wrap(M.containerRows(i.out)) end
  if kind == "label" then
    local set = {}
    for _, d in ipairs(i.genericDirs or {}) do set[d] = true end
    return wrap(M.label(i.row, set))
  end
  if kind == "merge" then
    local set = {}
    for _, d in ipairs(i.genericDirs or {}) do set[d] = true end
    return wrap(M.merge(i.perSource, set))
  end
  if kind == "refuseTarget" then return wrap(M.refuseTarget(i.row)) end
  if kind == "stopVerdict" then
    local procs, groups = procsOf(M, i.procsOut)
    return wrap(M.stopVerdict(i.row, procs, groups, i.opts, i.protected, i.confirmAbove))
  end
  if kind == "survivors" then return wrap(M.survivors(i.out, i.pgid)) end
  if kind == "stopMessage" then return wrap(M.stopMessage(i.step, i.label, i.err, i.grace)) end
  if kind == "dockerStop" then return wrap(M.dockerStop(i.row, i.force, i.grace, i.timeout)) end
  if kind == "dockerMessage" then return wrap(M.dockerMessage(i.row, i.force, i.err)) end
  if kind == "cpuSeconds" then return wrap(M.cpuSeconds(i.s)) end
  if kind == "sample" then
    local state = { history = {}, samples = 0 }
    local steps = {}
    for j, step in ipairs(i.steps) do
      steps[j] = readingList(M.sample(state, M.snapshot(step.out, step.at), step.targets, i.cfg))
    end
    local history = {}
    for _, k in ipairs(setList(state.history)) do
      history[#history + 1] = { key = k, readings = state.history[k] }
    end
    return wrap({ steps = steps, history = history, samples = state.samples })
  end
  if kind == "score" then return wrap(M.score(i.cpu, i.rss, i.cfg)) end
  if kind == "nextDelay" then return wrap(M.nextDelay(i.samples, i.cfg)) end
  if kind == "targets" then return wrap(M.targets(i.rows)) end
  if kind == "classify" then
    local label, key = M.classify(i.row)
    return wrap({ label = label, key = key })
  end
  if kind == "iconFor" then
    local key, label = M.iconFor(i.row)
    return wrap({ key = key, label = label })
  end
  if kind == "titleFor" then return wrap(M.titleFor(i.row)) end
  if kind == "staticSubtitle" then return wrap(M.staticSubtitle(i.row, i.label)) end
  if kind == "formatCpu" then return wrap(M.formatCpu(i.pct)) end
  if kind == "liveSubtitle" then return wrap(M.liveSubtitle(i.row, i.reading)) end
  if kind == "subtitleFor" then return wrap(M.subtitleFor(i.row, i.label, i.reading)) end
  if kind == "keywordsFor" then return wrap(M.keywordsFor(i.row, i.label)) end
  if kind == "listRows" then
    return wrap(M.listRows(i.rows, M.places(i.scan or i.rows), readingsOf(i.readings)))
  end
  if kind == "confirmRows" then return wrap(M.confirmRows(i.message)) end
  if kind == "byLoad" then
    local keys = {}
    for j, row in ipairs(M.byLoad(i.rows, readingsOf(i.readings))) do keys[j] = row.key end
    return wrap(keys)
  end
  if kind == "extremes" then
    local lo, hi = M.extremes(i.values)
    return wrap({ lo = lo, hi = hi })
  end
  if kind == "liveSpec" then return wrap(M.liveSpec(i.row, i.reading, i.history)) end
  if kind == "sections" then return wrap(M.sections(i.row, i.home)) end
  if kind == "treeFacts" then return wrap(M.treeFacts(i.tree)) end
  if kind == "pidWidth" then return wrap(M.pidWidth(i.tree)) end
  if kind == "treeLines" then return wrap(M.treeLines(i.tree, i.width)) end
  if kind == "moreLine" then return wrap(M.moreLine(i.count)) end
  error("processes-calls: no kind " .. tostring(kind))
end

return C
