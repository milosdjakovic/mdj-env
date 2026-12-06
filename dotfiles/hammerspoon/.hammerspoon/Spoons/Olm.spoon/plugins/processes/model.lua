-- Processes' pure half, step 7.8a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-PROCESSES.md. Every
-- rule that turns what ps, lsof and docker print, the person's policy and the sampler's readings into
-- rows, labels, a stop's verdict and the pane's text, with no hs anywhere, so it loads in plain Lua.
-- The plugin's files call it, test/processes-record.lua records it into
-- test/fixtures/processes/model.json, and app/Plugins/Processes/Model.swift passes the same cases.
-- The why of each rule is in AGENTS.md beside this file. The clock, the home directory and the pids
-- that may never be signalled are handed in.

local M = {}

M.COMMAND_MAX = 120
M.SUBTITLE_MAX = 150
M.CPU_FLOOR = 5
M.WARMUP_SECONDS = 0.4
M.METRIC_DEFAULTS = {
  intervalSeconds = 1.5,
  historySamples = 60,
  cpuWeight = 0.7,
  memWeight = 0.3,
  memReferenceMb = 1024,
}
M.PLACEHOLDER = "Search project, port, runtime"

-- Time, size and paths

function M.etimeSeconds(s)
  if not s then return 0 end
  s = s:gsub("%s", "")
  local d, h, m, sec = s:match("^(%d+)%-(%d+):(%d+):(%d+)$")
  if d then return d * 86400 + h * 3600 + m * 60 + sec end
  h, m, sec = s:match("^(%d+):(%d+):(%d+)$")
  if h then return h * 3600 + m * 60 + sec end
  m, sec = s:match("^(%d+):(%d+)$")
  if m then return m * 60 + sec end
  return 0
end

function M.humanDuration(seconds)
  seconds = math.floor(tonumber(seconds) or 0)
  if seconds < 60 then return seconds .. "s" end
  if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
  if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
  return math.floor(seconds / 86400) .. "d"
end

function M.humanBytes(kb)
  kb = tonumber(kb) or 0
  if kb < 1024 then return string.format("%d KB", kb) end
  if kb < 1024 * 1024 then return string.format("%d MB", math.floor(kb / 1024 + 0.5)) end
  return string.format("%.1f GB", kb / 1024 / 1024)
end

function M.basename(path)
  if not path or path == "" then return nil end
  return (path:gsub("/+$", ""):match("([^/]+)$"))
end

function M.dirname(path)
  if not path or path == "" then return nil end
  return (path:gsub("/+$", ""):match("^(.*)/[^/]+$"))
end

-- Whitespace runs folded to one space and the ends trimmed, cut to max bytes with an ellipsis.
function M.elide(s, max)
  if not s then return nil end
  s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if max and #s > max then s = s:sub(1, max - 1) .. "…" end
  return s
end

local function lines(s)
  return (s or ""):gmatch("[^\r\n]+")
end

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- The process table

-- `ps -Ao pid=,ppid=,pgid=,rss=,etime=,args=` read into a table by pid and the members of each
-- group in the order ps printed them.
function M.parseProcs(out)
  local byPid, byPgid = {}, {}
  for line in lines(out) do
    local pid, ppid, pgid, rss, etime, args =
      line:match("^%s*(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%S+)%s*(.*)$")
    if pid then
      local p = {
        pid = tonumber(pid), ppid = tonumber(ppid), pgid = tonumber(pgid),
        rss = tonumber(rss), uptime = M.etimeSeconds(etime), args = args,
      }
      byPid[p.pid] = p
      byPgid[p.pgid] = byPgid[p.pgid] or {}
      table.insert(byPgid[p.pgid], p)
    end
  end
  return byPid, byPgid
end

-- A group as a pre order walk, roots and children each by pid, with a depth and a one line label.
function M.orderGroup(members, commandMax)
  local inGroup, children, roots = {}, {}, {}
  for _, p in ipairs(members) do inGroup[p.pid] = p end
  for _, p in ipairs(members) do
    if inGroup[p.ppid] then
      children[p.ppid] = children[p.ppid] or {}
      table.insert(children[p.ppid], p)
    else
      table.insert(roots, p)
    end
  end
  table.sort(roots, function(a, b) return a.pid < b.pid end)
  local ordered = {}
  local function walk(p, depth)
    ordered[#ordered + 1] = {
      pid = p.pid, ppid = p.ppid, depth = depth,
      label = M.elide(p.args, commandMax) or "?",
    }
    local kids = children[p.pid] or {}
    table.sort(kids, function(a, b) return a.pid < b.pid end)
    for _, kid in ipairs(kids) do walk(kid, depth + 1) end
  end
  for _, root in ipairs(roots) do walk(root, 0) end
  return ordered
end

-- The policy

-- The person's policy as the sources read it, every name lowered and each dev root under home.
function M.policy(opts, home)
  opts = opts or {}
  local stop = opts.stop or {}
  local p = { runtimes = {}, ignore = {}, devRoots = {}, genericDirs = {},
    grace = stop.graceSeconds or 3, confirmAbove = stop.confirmAbove or 8,
    timeout = opts.scanTimeoutSeconds or 5 }
  for _, name in ipairs(opts.runtimes or {}) do p.runtimes[name:lower()] = true end
  for _, name in ipairs(opts.ignoreCommands or {}) do p.ignore[#p.ignore + 1] = name:lower() end
  for _, rel in ipairs(opts.devRoots or {}) do p.devRoots[#p.devRoots + 1] = (home or "") .. "/" .. rel end
  for _, d in ipairs(opts.genericDirs or {}) do p.genericDirs[d:lower()] = true end
  return p
end

-- Why a source cannot scan under this policy, nil when it can.
function M.unconfigured(source, policy)
  if source == "ports" then
    if not next(policy.runtimes) and #policy.devRoots == 0 then return "not configured, no runtimes or dev roots" end
  elseif source == "runtimes" then
    if not next(policy.runtimes) then return "not configured, no runtimes" end
    if #policy.devRoots == 0 then return "not configured, no dev roots" end
  end
  return nil
end

function M.ignored(policy, command)
  local c = (command or ""):lower()
  for _, prefix in ipairs(policy.ignore) do
    if c:sub(1, #prefix) == prefix then return true end
  end
  return false
end

function M.underDevRoot(policy, cwd)
  if not cwd then return false end
  for _, root in ipairs(policy.devRoots) do
    if cwd:sub(1, #root) == root then return true end
  end
  return false
end

-- The tool calls, as arguments. user may be nil.

function M.listenArgs(user)
  local args = { "-a", "-nP", "-iTCP", "-sTCP:LISTEN", "-Fpcn" }
  if user and user ~= "" then
    table.insert(args, 2, user)
    table.insert(args, 2, "-u")
  end
  return args
end

function M.cwdArgs(pids)
  local list = {}
  for i, pid in ipairs(pids) do list[i] = tostring(pid) end
  return { "-a", "-p", table.concat(list, ","), "-d", "cwd", "-Fpn" }
end

M.PROCS_ARGS = { "-Ao", "pid=,ppid=,pgid=,rss=,etime=,args=" }
M.GROUPS_ARGS = { "-Ao", "pid=,pgid=" }
M.SAMPLE_ARGS = { "-Ao", "pid=,pgid=,rss=,time=" }
M.DOCKER_FORMAT = "{{.ID}}|{{.Names}}|{{.Image}}|{{.Ports}}|{{.Status}}"
M.DOCKER_ARGS = { "ps", "--format", M.DOCKER_FORMAT }

function M.namesArgs(user)
  if user and user ~= "" then return { "-U", user, "-o", "pid=,ucomm=" } end
  return { "-Ao", "pid=,ucomm=" }
end

-- The parsers

-- `lsof -Fpcn` over listening sockets, each pid's command and its ports in the order seen, once each.
function M.parseListeners(out)
  local byPid, seen = {}, {}
  local pid
  for line in lines(out) do
    local tag, value = line:sub(1, 1), line:sub(2)
    if tag == "p" then
      pid = tonumber(value)
      if pid and not byPid[pid] then
        byPid[pid] = { pid = pid, ports = {} }
        seen[pid] = {}
      end
    elseif tag == "c" and pid then
      byPid[pid].command = value
    elseif tag == "n" and pid then
      local port = tonumber(value:match(":(%d+)$"))
      local entry = byPid[pid]
      if port and entry and not seen[pid][port] then
        seen[pid][port] = true
        entry.ports[#entry.ports + 1] = port
      end
    end
  end
  return byPid
end

-- `lsof -d cwd -Fpn`, each pid's working directory.
function M.parseCwds(out)
  local byPid = {}
  local pid
  for line in lines(out) do
    local tag, value = line:sub(1, 1), line:sub(2)
    if tag == "p" then
      pid = tonumber(value)
    elseif tag == "n" and pid then
      byPid[pid] = value
    end
  end
  return byPid
end

-- `ps -o pid=,ucomm=`, each pid's kernel name, which may hold a space.
function M.parseNames(out)
  local byPid = {}
  for line in lines(out) do
    local pid, name = line:match("^%s*(%d+)%s+(.-)%s*$")
    if pid and name and name ~= "" then byPid[tonumber(pid)] = name end
  end
  return byPid
end

-- The host ports of docker's Ports field, once each, in order.
function M.publishedPorts(field)
  local ports, seen = {}, {}
  for mapping in (field or ""):gmatch("[^,]+") do
    local hostPort = mapping:match("^%s*[%d%.%[%]:a-fA-F]-:(%d+)%->")
    local n = tonumber(hostPort)
    if n and not seen[n] then
      seen[n] = true
      ports[#ports + 1] = n
    end
  end
  table.sort(ports)
  return ports
end

-- The rows each source builds

local function rowOf(source, key, runtime, pid, proc, ports, cwd, tier, tree, now)
  return {
    source = source, key = key, runtime = runtime, pid = pid, pgid = proc.pgid, ports = ports, cwd = cwd,
    command = M.elide(proc.args, M.COMMAND_MAX), commandFull = proc.args,
    status = "up " .. M.humanDuration(proc.uptime), startedAt = now - proc.uptime,
    rss = proc.rss, tier = tier, tree = tree,
  }
end

-- The listeners worth a cwd read, ignored commands left out, by pid.
function M.listenerPids(listeners, policy)
  local out = {}
  for _, pid in ipairs(sortedKeys(listeners)) do
    if not M.ignored(policy, listeners[pid].command) then out[#out + 1] = pid end
  end
  return out
end

-- The ports source's rows: a listener whose runtime is listed or whose cwd is under a dev root.
function M.portRows(pids, listeners, procsByPid, procsByPgid, cwds, policy, now)
  local rows = {}
  for _, pid in ipairs(pids) do
    local entry, proc, cwd = listeners[pid], procsByPid[pid], cwds[pid]
    local runtime = (entry.command or ""):lower()
    if proc and (policy.runtimes[runtime] or M.underDevRoot(policy, cwd)) then
      local ports = {}
      for i, p in ipairs(entry.ports) do ports[i] = p end
      table.sort(ports)
      local members = procsByPgid[proc.pgid] or { proc }
      rows[#rows + 1] = rowOf("ports", "pid:" .. pid, entry.command, pid, proc, ports, cwd, 0,
        M.orderGroup(members, M.COMMAND_MAX), now)
    end
  end
  return rows
end

-- The runtimes source's candidates: a process of this user's on the runtime list, not ignored, by pid.
function M.runtimeCandidates(names, procsByPid, policy)
  local candidates, pids = {}, {}
  for _, pid in ipairs(sortedKeys(names)) do
    local name = names[pid]
    if procsByPid[pid] and policy.runtimes[name:lower()] and not M.ignored(policy, name) then
      candidates[pid] = name
      pids[#pids + 1] = pid
    end
  end
  return candidates, pids
end

-- The runtimes source's rows, one per group, its shallowest candidate under a dev root standing for it.
function M.runtimeRows(candidates, procsByPid, procsByPgid, cwds, policy, now)
  local groups = {}
  for pid in pairs(candidates) do groups[procsByPid[pid].pgid] = true end
  local rows = {}
  for _, pgid in ipairs(sortedKeys(groups)) do
    local ordered = M.orderGroup(procsByPgid[pgid] or {}, M.COMMAND_MAX)
    local rep
    for _, entry in ipairs(ordered) do
      if candidates[entry.pid] and M.underDevRoot(policy, cwds[entry.pid]) then
        rep = entry.pid
        break
      end
    end
    local proc = rep and procsByPid[rep]
    if proc then
      rows[#rows + 1] = rowOf("runtimes", "pgid:" .. pgid, candidates[rep], rep, proc, {}, cwds[rep], 2, ordered, now)
    end
  end
  return rows
end

-- The docker source's rows from `docker ps --format DOCKER_FORMAT`.
function M.containerRows(out)
  local rows = {}
  for line in lines(out) do
    local id, name, image, ports, status = line:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
    if id and id ~= "" then
      rows[#rows + 1] = {
        source = "docker", key = "container:" .. id, title = name, runtime = "docker",
        containerId = id, containerName = name, ports = M.publishedPorts(ports), command = image,
        status = status, startedAt = 0, tier = 1, tree = {},
      }
    end
  end
  return rows
end

-- The merge

-- A row's title: its own, else its cwd's name, walking up one level when the name is generic.
function M.label(row, genericDirs)
  if row.title and row.title ~= "" then return row.title end
  local base = M.basename(row.cwd)
  if base then
    if genericDirs[base:lower()] then
      local parent = M.basename(M.dirname(row.cwd))
      if parent then return parent .. " / " .. base end
    end
    return base
  end
  if row.runtime and row.pid then return row.runtime .. " " .. row.pid end
  return row.runtime or ("pid " .. tostring(row.pid))
end

local function tokensOf(row)
  local ports, pids = {}, {}
  for _, port in ipairs(row.ports or {}) do ports[#ports + 1] = port end
  if row.pid then pids[#pids + 1] = row.pid end
  for _, member in ipairs(row.tree or {}) do
    if member.pid then pids[#pids + 1] = member.pid end
  end
  return ports, pids
end

-- The sources' rows in claim order merged into one list, titled and sorted by tier, newest first,
-- then title, then key.
function M.merge(perSource, genericDirs)
  local claimedPorts, claimedPids, kept = {}, {}, {}
  for _, rows in ipairs(perSource) do
    for _, row in ipairs(rows) do
      local ports, pids = tokensOf(row)
      local suppressed
      if #ports > 0 then
        suppressed = true
        for _, port in ipairs(ports) do
          if not claimedPorts[port] then suppressed = false end
        end
      else
        suppressed = false
        for _, pid in ipairs(pids) do
          if claimedPids[pid] then suppressed = true end
        end
      end
      if not suppressed then
        for _, port in ipairs(ports) do claimedPorts[port] = true end
        for _, pid in ipairs(pids) do claimedPids[pid] = true end
        row.title = M.label(row, genericDirs)
        kept[#kept + 1] = row
      end
    end
  end
  table.sort(kept, function(a, b)
    if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) < (b.tier or 0) end
    if (a.startedAt or 0) ~= (b.startedAt or 0) then return (a.startedAt or 0) > (b.startedAt or 0) end
    if a.title ~= b.title then return tostring(a.title) < tostring(b.title) end
    -- Two rows of one title, two listeners of one project, settled by key so both sides agree.
    return tostring(a.key) < tostring(b.key)
  end)
  return kept
end

-- Stopping

function M.processCount(n)
  return string.format("%d process%s", n, n == 1 and "" or "es")
end

-- Why a row has no group to signal, nil when it has one.
function M.refuseTarget(row)
  local target = row.pgid or row.pid
  if not target or target <= 1 then return "refusing, no safe target" end
  return nil
end

-- What a stop does with the group read at the moment of the stop. protected is a list of
-- { pid, name } never to be signalled, the process asking among them. Answers
-- { done = true, message } when the group is gone, { refused = message } when it must not be
-- signalled, { confirm = message } when it is larger than confirmAbove and not confirmed, and
-- otherwise { signal = "TERM" or "KILL", target, label }, target the kill argument.
function M.stopVerdict(row, byPid, byPgid, opts, protected, confirmAbove)
  opts = opts or {}
  local members = row.pgid and byPgid[row.pgid] or (byPid[row.pid] and { byPid[row.pid] })
  if not members or #members == 0 then return { done = true, message = "already gone" } end
  for _, p in ipairs(members) do
    if p.pid == 1 then return { refused = "refusing, group contains launchd" } end
    for _, guard in ipairs(protected or {}) do
      if guard.pid and p.pid == guard.pid then return { refused = "refusing, group contains " .. guard.name } end
    end
  end
  if #members > confirmAbove and not opts.confirmed then
    return { confirm = string.format("%d processes, confirm to stop", #members) }
  end
  return { signal = opts.force and "KILL" or "TERM", target = row.pgid and ("-" .. row.pgid) or tostring(row.pid),
    label = M.processCount(#members) }
end

-- How many of `ps -Ao pid=,pgid=` are still in pgid.
function M.survivors(out, pgid)
  local n = 0
  for line in lines(out) do
    local _, g = line:match("^%s*(%d+)%s+(%d+)%s*$")
    if pgid and tonumber(g) == pgid then n = n + 1 end
  end
  return n
end

-- A signal's outcome said in words. step is killed, kill failed, stop failed, stopped, would not die
-- or forced, err the failure where there was one.
function M.stopMessage(step, label, err, grace)
  if step == "killed" then return "killed " .. label end
  if step == "killFailed" then return "kill failed, " .. tostring(err) end
  if step == "stopFailed" then return "stop failed, " .. tostring(err) end
  if step == "stopped" then return "stopped " .. label end
  if step == "wouldNotDie" then return "would not die, " .. tostring(err) end
  if step == "forced" then return string.format("forced after %ds, %s", grace, label) end
  return nil
end

-- docker's arguments to stop a container and the time it is given.
function M.dockerStop(row, force, grace, timeout)
  local id = row.containerId
  if not id then return nil end
  local args = force and { "kill", id } or { "stop", "--time", tostring(grace), id }
  return { args = args, budget = force and timeout or grace + timeout }
end

function M.dockerMessage(row, force, err)
  if err then return (force and "kill failed, " or "stop failed, ") .. err end
  return (force and "killed " or "stopped ") .. (row.containerName or row.containerId)
end

-- The live sampler

-- ps's cumulative cpu time, [[dd-]hh:]mm:ss.ss, in seconds.
function M.cpuSeconds(s)
  if not s then return nil end
  s = s:gsub("%s", "")
  local total = 0
  local days, rest = s:match("^(%d+)%-(.*)$")
  if days then
    total = tonumber(days) * 86400
  else
    rest = s
  end
  local fields = {}
  for field in rest:gmatch("[^:]+") do fields[#fields + 1] = field end
  if #fields == 0 then return nil end
  for i, field in ipairs(fields) do
    local n = tonumber(field)
    if not n then return nil end
    total = total + n * 60 ^ (#fields - i)
  end
  return total
end

-- `ps -Ao pid=,pgid=,rss=,time=` taken at the monotonic time at, in seconds.
function M.snapshot(out, at)
  local cpu, rss, group = {}, {}, {}
  for line in lines(out) do
    local pid, pgid, kb, time = line:match("^%s*(%d+)%s+(%d+)%s+(%d+)%s+(%S+)%s*$")
    if pid then
      pid, pgid = tonumber(pid), tonumber(pgid)
      cpu[pid] = M.cpuSeconds(time) or 0
      rss[pid] = tonumber(kb) or 0
      local members = group[pgid]
      if members then
        members[#members + 1] = pid
      else
        group[pgid] = { pid }
      end
    end
  end
  return { at = at, cpu = cpu, rss = rss, group = group }
end

local function cfgOf(cfg, k)
  local v = cfg and cfg[k]
  if v == nil then return M.METRIC_DEFAULTS[k] end
  return v
end

-- The score a load sort orders by, each side normalised to its unit before weighing.
function M.score(cpu, rssKb, cfg)
  local reference = cfgOf(cfg, "memReferenceMb") * 1024
  return cfgOf(cfg, "cpuWeight") * ((cpu or 0) / 100) + cfgOf(cfg, "memWeight") * ((rssKb or 0) / reference)
end

-- One sample laid over the state, { prev, history, samples }, the sampler keeps for an open list.
-- targets are { key, pid, pgid }. Answers the readings by key, { cpu, rss, score, at }, cpu absent
-- until a delta exists, and moves the state on: each history gains a reading with a cpu, bounded,
-- and a key no target names any more loses its history.
function M.sample(state, snap, targets, cfg)
  local prev = state.prev
  local elapsed = prev and (snap.at - prev.at) or 0
  local readings, seen = {}, {}
  state.history = state.history or {}
  for _, target in ipairs(targets or {}) do
    local key = target.key
    local members
    if key then
      if target.pgid and snap.group[target.pgid] then members = snap.group[target.pgid]
      elseif target.pid and snap.rss[target.pid] then members = { target.pid } end
    end
    if members then
      seen[key] = true
      local rss, cpuDelta, paired = 0, 0, false
      for _, pid in ipairs(members) do
        rss = rss + (snap.rss[pid] or 0)
        local before = prev and prev.cpu[pid]
        local after = snap.cpu[pid]
        if before and after then
          paired = true
          if after > before then cpuDelta = cpuDelta + (after - before) end
        end
      end
      local cpu = (paired and elapsed > 0) and (cpuDelta / elapsed * 100) or nil
      local reading = { cpu = cpu, rss = rss, score = M.score(cpu, rss, cfg), at = snap.at }
      readings[key] = reading
      if cpu then
        local ring = state.history[key] or {}
        state.history[key] = ring
        ring[#ring + 1] = reading
        local cap = cfgOf(cfg, "historySamples")
        while #ring > cap do table.remove(ring, 1) end
      end
    end
  end
  for key in pairs(state.history) do
    if not seen[key] then state.history[key] = nil end
  end
  state.prev = snap
  state.samples = (state.samples or 0) + 1
  return readings
end

-- How long until the next sample, quick until a delta exists.
function M.nextDelay(samples, cfg)
  if (samples or 0) < 2 then return M.WARMUP_SECONDS end
  return cfgOf(cfg, "intervalSeconds")
end

-- What the sampler watches, every row with a pid.
function M.targets(rows)
  local out = {}
  for _, row in ipairs(rows) do
    if row.key and row.pid then out[#out + 1] = { key = row.key, pid = row.pid, pgid = row.pgid } end
  end
  return out
end

-- The icons, a key per runtime or framework and the label a framework corrects the row's to

-- glyph, tint, and an optional font override. A nil font means the Nerd Font, and
-- "system" means draw it in the normal UI font, which is how a plain Unicode shape
-- gets in. Next has no glyph in any Nerd Font block but its actual mark is a filled
-- triangle, so the ordinary character is not a substitute, it is the right symbol.
-- theme-exempt, brand colours of the languages and frameworks these icons stand for, never the palette's
M.GLYPHS = {
  -- Runtimes.
  node       = { "\u{e718}", "#6CC24A" },
  -- Neither Bun nor Deno has a mark in the font, and both are JavaScript runtimes, so
  -- they share the language badge rather than borrowing Node's hexagon, which would
  -- say something untrue about what is running.
  bun        = { "\u{e781}", "#F2E4C8" },
  deno       = { "\u{e781}", "#A6C8FF" },
  python     = { "\u{e606}", "#4B8BBE" },
  ruby       = { "\u{e739}", "#E04A42" },
  php        = { "\u{e608}", "#8B92D4" },
  java       = { "\u{e738}", "#F89820" },
  go         = { "\u{e626}", "#00ADD8" },
  rust       = { "\u{e7a8}", "#E5A176" },
  perl       = { "\u{e67e}", "#B39DDB" },
  dotnet     = { "\u{f013}", "#B98EE0" },

  -- Containers.
  docker     = { "\u{e650}", "#2496ED" },
  compose    = { "\u{e64f}", "#2496ED" },

  -- Servers and stores, where the technology is the whole identity.
  web        = { "\u{f0ac}", "#22B455" },
  database   = { "\u{e64d}", "#7FB3D5" },

  -- Frameworks.
  next       = { "\u{25b2}", "#EDEDED", "system" },
  nuxt       = { "\u{e643}", "#00DC82" },
  vite       = { "\u{f0e7}", "#FFC848" },
  react      = { "\u{e625}", "#61DAFB" },
  vue        = { "\u{e6a0}", "#42B883" },
  angular    = { "\u{e753}", "#DD1B16" },
  svelte     = { "\u{e697}", "#FF3E00" },
  webpack    = { "\u{e7b2}", "#8DD6F9" },
  typescript = { "\u{e628}", "#3178C6" },
  rails      = { "\u{e604}", "#E0402B" },
  django     = { "\u{e606}", "#44B78B" },
  laravel    = { "\u{e73f}", "#F05340" },

  -- Neither a runtime nor a framework, the two ends of the range.
  terminal   = { "\u{e795}", "#9AA0A6" },
  fallback   = { "\u{f013}", "#9AA0A6" },
}

-- Tints that fail on a light chooser, and only those. The native chooser follows the
-- system appearance, so half the time these are drawn on near white rather than on the
-- dark row every brand palette assumes. Most of the colours above survive the swap and
-- are deliberately absent here, since duplicating a working value into a second table
-- would mean two places to keep in step for no gain. What does not survive is anything
-- pale, Next being the clearest case, a near white triangle on a near white row is an
-- empty slot. Vercel draws that mark black on light backgrounds, so this table is
-- following each brand's own guidance rather than inventing a second palette.
M.LIGHT = {
  next       = "#1A1A1A",
  bun        = "#8A7355",
  deno       = "#2B5EA8",
  vite       = "#C98A00",
  nuxt       = "#00A862",
  react      = "#0B96C2",
  webpack    = "#3D8FC7",
  node       = "#4E9635",
  database   = "#4A7FA5",
  php        = "#6B72B4",
  rust       = "#9C6644",
  java       = "#D97706",
}

-- The degradation path, used whole when no Nerd Font is installed. Deliberately not a
-- per key fallback, because a row of crisp glyphs with one stray emoji in it looks
-- worse than a consistent set of emoji.
M.EMOJI = {
  node = "🟩", bun = "🥟", deno = "🦕",
  python = "🐍", ruby = "💎", php = "🐘", java = "☕", go = "🐹",
  rust = "🦀", perl = "🐫", dotnet = "🟪",
  docker = "🐳", compose = "🐳",
  web = "🌐", database = "🗄️",
  next = "▲", nuxt = "⛰️", vite = "⚡", react = "⚛️", vue = "🟩",
  angular = "🅰️", svelte = "🟧", webpack = "📦", typescript = "🔷",
  rails = "💎", django = "🐍", laravel = "🐘",
  terminal = "⌨️", fallback = "⚙️",
}

-- Runtime names the sources actually report, folded onto a glyph key. The left side is
-- whatever ps or lsof printed, so the versioned and aliased spellings all belong here.
M.RUNTIME = {
  node = "node", nodejs = "node", ["node.js"] = "node",
  bun = "bun", deno = "deno",
  python = "python", python2 = "python", python3 = "python", pypy = "python",
  ruby = "ruby", irb = "ruby",
  php = "php", ["php-fpm"] = "php",
  java = "java", kotlin = "java", scala = "java",
  go = "go", golang = "go",
  rust = "rust", cargo = "rust",
  perl = "perl",
  dotnet = "dotnet",
  docker = "docker",
  nginx = "web", httpd = "web", apache2 = "web", caddy = "web", traefik = "web",
  postgres = "database", mysqld = "database", ["redis-server"] = "database",
  mongod = "database",
  bash = "terminal", zsh = "terminal", sh = "terminal", fish = "terminal",
}

--------------------------------------------------------------------------------
-- Framework detection
--------------------------------------------------------------------------------

-- An ordered chain, first match wins, and the order is the whole design. Every needle
-- is a plain substring rather than a pattern, so nothing here has to be escaped and a
-- stray dash or dot in a tool name cannot quietly become a wildcard.
--
-- The signals cost nothing, which is the reason this is worth doing at all. The full
-- argv and the working directory are already on the row from the scan, so classifying
-- is string work over data in hand, with no extra shellout, no file read, and no
-- second pass over the process table.
--
-- Needles are chosen to be things a tool prints about itself rather than things that
-- merely appear near it. Next and Puma rewrite their own process titles, so
-- "next-server" and "puma" are the tool announcing what it is. Where the only signal
-- is a path, the needle carries enough of the path to be unambiguous, which is why
-- Vite looks for "/vite" and not "vite", so a project directory named "invite" is not
-- suddenly a dev server.
--
-- An entry is { label, iconKey, needles }. A nil iconKey means the word is corrected
-- and the runtime's own icon is kept, which is the right answer whenever the font has
-- no mark for that framework.
M.RULES = {
  -- Node, most specific first, since half of these run through the same wrapper and a
  -- loose rule higher up would swallow the ones below it.
  { "next",       "next",       { "next-server", "/next/dist/bin", "next dev", "next start" } },
  { "nuxt",       "nuxt",       { "nuxt dev", "/nuxt/bin", "nuxi" } },
  { "vite",       "vite",       { "/vite", "vite.config", "vite dev", "vite build" } },
  { "astro",      nil,          { "/astro/", "astro dev" } },
  { "remix",      nil,          { "remix-serve", "remix vite" } },
  { "gatsby",     nil,          { "gatsby develop", "/gatsby/" } },
  { "storybook",  nil,          { "storybook" } },
  { "nest",       nil,          { "@nestjs", "nest start" } },
  { "angular",    "angular",    { "@angular/cli", "ng serve" } },
  { "vue",        "vue",        { "vue-cli-service", "@vue/cli" } },
  { "svelte",     "svelte",     { "svelte-kit", "sveltekit", "/svelte" } },
  { "react",      "react",      { "react-scripts" } },
  { "webpack",    "webpack",    { "webpack" } },
  { "ts-node",    "typescript", { "ts-node", "tsx watch" } },

  -- Ruby.
  { "rails",      "rails",      { "rails server", "bin/rails", "/rails" } },
  { "puma",       nil,          { "puma" } },
  { "sidekiq",    nil,          { "sidekiq" } },
  { "jekyll",     nil,          { "jekyll serve" } },

  -- Python.
  { "django",     "django",     { "manage.py runserver", "manage.py", "django" } },
  { "flask",      nil,          { "flask run" } },
  { "uvicorn",    nil,          { "uvicorn" } },
  { "gunicorn",   nil,          { "gunicorn" } },
  { "celery",     nil,          { "celery" } },

  -- PHP.
  { "laravel",    "laravel",    { "artisan serve", "artisan" } },
  { "symfony",    nil,          { "symfony serve", "bin/console" } },

  -- Everything else worth naming.
  { "hugo",       nil,          { "hugo server" } },
  { "spring",     nil,          { "spring-boot", "springboot" } },
  { "compose",    "compose",    { "docker-compose", "docker compose" } },
}

-- Everything the rules may look at, as one lowercased string. The full argv first
-- because that is where a tool names itself, then the working directory, which catches
-- a project laid out conventionally even when the invocation says nothing useful.
local function haystackFor(row)
  local parts = {}
  if row.commandFull and row.commandFull ~= "" then parts[#parts + 1] = row.commandFull end
  if row.command and row.command ~= "" then parts[#parts + 1] = row.command end
  if row.cwd and row.cwd ~= "" then parts[#parts + 1] = row.cwd end
  return table.concat(parts, " "):lower()
end

function M.classify(row)
  local hay = haystackFor(row)
  if hay == "" then return nil, nil end
  for _, rule in ipairs(M.RULES) do
    for _, needle in ipairs(rule[3]) do
      -- Plain find, the fourth argument, so the needle is text and never a pattern.
      if hay:find(needle, 1, true) then return rule[1], rule[2] end
    end
  end
  return nil, nil
end


-- A row's icon key, always one of GLYPHS, and the label it reads as, nil to keep the runtime. A
-- container never runs the rules, since its command is an image name.
function M.iconFor(row)
  local runtimeKey = M.RUNTIME[(row.runtime or ""):lower()]
  if runtimeKey == "docker" then
    if haystackFor(row):find("compose", 1, true) then return "compose", nil end
    return "docker", nil
  end
  local label, iconKey = M.classify(row)
  local key = iconKey or runtimeKey
  if not M.GLYPHS[key or ""] then key = "fallback" end
  return key, label
end

-- The list

function M.titleFor(row)
  local ports = row.ports or {}
  if #ports == 0 then return row.title end
  local parts = {}
  for _, p in ipairs(ports) do parts[#parts + 1] = ":" .. p end
  return row.title .. "   " .. table.concat(parts, " ")
end

function M.staticSubtitle(row, label)
  local bits = {}
  bits[#bits + 1] = label or row.runtime
  if row.pid then bits[#bits + 1] = "pid " .. row.pid end
  if row.status and row.status ~= "" then bits[#bits + 1] = row.status:lower() end
  if row.command and row.command ~= "" and row.command ~= row.title then
    bits[#bits + 1] = row.command
  end
  return table.concat(bits, " · ")
end

function M.formatCpu(pct)
  if pct < 0.05 then return "0%" end
  if pct < 10 then return string.format("%.1f%%", pct) end
  return string.format("%.0f%%", pct)
end

-- The live figures, the cpu once a delta exists and the memory, the scan's until a reading lands.
function M.liveSubtitle(row, reading)
  local bits = {}
  if reading and reading.cpu then bits[#bits + 1] = M.formatCpu(reading.cpu) end
  local kb = (reading and reading.rss) or row.rss
  if kb then bits[#bits + 1] = M.humanBytes(kb) end
  return table.concat(bits, " · ")
end

function M.subtitleFor(row, label, reading)
  local static, live = M.staticSubtitle(row, label), M.liveSubtitle(row, reading)
  if live == "" then return M.elide(static, M.SUBTITLE_MAX) end
  if static == "" then return M.elide(live, M.SUBTITLE_MAX) end
  return M.elide(live .. " · " .. static, M.SUBTITLE_MAX)
end

function M.keywordsFor(row, label)
  local out = {}
  local function add(v)
    if type(v) == "string" and v ~= "" then out[#out + 1] = v end
  end
  add(label)
  if row.runtime ~= label then add(row.runtime) end
  if row.command ~= row.title then add(row.command) end
  add(M.basename(row.cwd))
  add(row.containerName)
  return out
end

-- The list's rows over the rows in hand, places each row key's place in the scan's order and
-- readings the latest reading by key. Each answers its key, title, subtitle, icon key, filter text,
-- keywords and bonus. No rows is one inert row.
function M.listRows(rows, places, readings)
  if #rows == 0 then
    return { { title = "Nothing running", subtitle = "No development servers or containers found",
      icon = "empty", inert = true } }
  end
  local out, count = {}, #rows
  for _, row in ipairs(rows) do
    local title = M.titleFor(row)
    local iconKey, label = M.iconFor(row)
    local place = places and places[row.key]
    out[#out + 1] = {
      key = row.key, title = title, subtitle = M.subtitleFor(row, label, readings and readings[row.key]),
      glyph = iconKey, filterText = title, keywords = M.keywordsFor(row, label),
      bonus = place and (count - place + 1) / count or nil,
    }
  end
  return out
end

-- Each row's key to its place in this order.
function M.places(rows)
  local out = {}
  for i, row in ipairs(rows) do out[row.key] = i end
  return out
end

-- The two rows a stop awaiting confirmation shows, the safe one first.
function M.confirmRows(message)
  return {
    { title = "Keep It Running", subtitle = "", icon = "keep", confirm = false },
    { title = "Stop Anyway", subtitle = message or "", icon = "stop", confirm = true },
  }
end

-- The rows ordered by their latest score, highest first, a row with no reading last, ties in place.
function M.byLoad(rows, readings)
  local score, order, out = {}, {}, {}
  for i, row in ipairs(rows) do
    local reading = readings and readings[row.key]
    score[row] = reading and reading.score or -1
    order[row] = i
    out[i] = row
  end
  table.sort(out, function(a, b)
    if score[a] ~= score[b] then return score[a] > score[b] end
    return order[a] < order[b]
  end)
  return out
end

-- The preview pane

-- A history's values of one field, oldest first.
function M.trail(history, field)
  local out = {}
  for i, reading in ipairs(history or {}) do out[i] = reading[field] or 0 end
  return out
end

function M.extremes(values)
  if #values == 0 then return 0, 0 end
  local lo, hi = values[1], values[1]
  for _, v in ipairs(values) do
    if v < lo then lo = v end
    if v > hi then hi = v end
  end
  return lo, hi
end

-- The two live blocks, each its facts and its line's values and scale. CPU runs from zero to its peak
-- with a floor, memory across its own range. A peak is said only above the current figure.
function M.liveSpec(row, reading, history)
  local cpuTrail, memTrail = M.trail(history, "cpu"), M.trail(history, "rss")
  local facts = {}
  local cpu = reading and reading.cpu
  if cpu then facts[#facts + 1] = M.formatCpu(cpu) end
  local _, cpuPeak = M.extremes(cpuTrail)
  if cpuPeak > (cpu or 0) then facts[#facts + 1] = "peak " .. M.formatCpu(cpuPeak) end
  local cpuStrip = { facts = table.concat(facts, "   "), values = cpuTrail,
    lo = 0, hi = math.max(cpuPeak, M.CPU_FLOOR) }
  facts = {}
  local rss = (reading and reading.rss) or row.rss
  if rss then facts[#facts + 1] = M.humanBytes(rss) end
  local memLo, memHi = M.extremes(memTrail)
  if memHi > (rss or 0) then facts[#facts + 1] = "peak " .. M.humanBytes(memHi) end
  return { cpu = cpuStrip, mem = { facts = table.concat(facts, "   "), values = memTrail, lo = memLo, hi = memHi } }
end

local function tildePath(path, home)
  if home and home ~= "" and path:sub(1, #home) == home then return "~" .. path:sub(#home + 1) end
  return path
end

-- The static sections that have something to say, each a heading, its text and the colour role.
function M.sections(row, home)
  local out = {}
  local function add(heading, text, color)
    if text and text ~= "" then out[#out + 1] = { heading = heading, text = text, color = color } end
  end
  local ports = {}
  for _, port in ipairs(row.ports or {}) do ports[#ports + 1] = ":" .. port end
  add("PORTS", table.concat(ports, " · "), "foreground")
  add("DIRECTORY", row.cwd and tildePath(row.cwd, home), "subtext")
  add(row.containerId and "IMAGE" or "COMMAND", row.commandFull or row.command, "foreground")
  add("CONTAINER", row.containerId and row.containerId:sub(1, 12), "subtext")
  return out
end

-- The tree heading's facts.
function M.treeFacts(tree)
  local n = #(tree or {})
  return string.format("stops %d process%s", n, n == 1 and "" or "es")
end

-- The widest pid in the tree, in characters.
function M.pidWidth(tree)
  local widest = 0
  for _, member in ipairs(tree or {}) do widest = math.max(widest, #tostring(member.pid or "?")) end
  return widest
end

-- The tree as lines, every prefix unit three columns, a member's corner read from the walk.
function M.treeLines(tree, pidWidth)
  local out, prefix = {}, {}
  for i, member in ipairs(tree) do
    local depth = member.depth or 0
    local last = true
    for j = i + 1, #tree do
      local other = tree[j].depth or 0
      if other < depth then break end
      if other == depth then
        last = false
        break
      end
    end
    local drawn = table.concat(prefix, "", 1, depth)
    if depth > 0 then drawn = drawn .. (last and "└─ " or "├─ ") end
    prefix[depth + 1] = (depth > 0 and not last) and "│  " or "   "
    local pid = string.format("%-" .. pidWidth .. "s ", tostring(member.pid or "?"))
    out[#out + 1] = drawn .. pid .. (member.label or "")
  end
  return out
end

function M.moreLine(count)
  return string.format("… %d more", count)
end

return M
