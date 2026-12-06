--- === Speedtest.runner ===
---
--- One measurement, from flags to a finished record, plus the live figures that arrive while it
--- is still being taken. It owns the task, the timeout, and the parse, and it knows nothing
--- about lists, panes, or history. The list asks it to start and is told as it goes and once at
--- the end.
---
--- THE RUN OUTLIVES THE LIST, deliberately. A measurement takes ten to twenty seconds and nobody
--- stands in front of a picker for that long, so the task lives here rather than on the surface,
--- and closing the window leaves it running.
---
--- THE TOOL IS RUN UNDER A PTY AND THAT IS THE WHOLE REASON THERE IS A LIVE GRAPH. networkQuality
--- decides whether to report progress by asking whether its output is a terminal. Piped, which is
--- what a task gives it, it prints nothing at all until it finishes and then emits everything at
--- once, which is what an earlier version of this file measured and wrongly concluded was the
--- tool's only behaviour. Given a terminal it prints a downlink figure, an uplink figure and a
--- responsiveness figure about four times a second for the whole run. `script` is what provides
--- that terminal, and it exists for exactly this, running a program with a pty attached.
---
--- The final numbers still come from the machine readable JSON rather than from those progress
--- lines, because the progress lines carry three figures and the JSON carries twenty seven,
--- including the idle latency, the latency samples taken under load, the endpoint, the protocol
--- and the L4S state. The tool will write that JSON to a FILE while still printing progress to
--- its terminal, which is what lets this have both at once, and the flag has to be written
--- attached to its value, -cPATH, since the spaced form is read as a missing argument and prints
--- usage instead of running anything.

local runnerPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(runnerPath .. "model.lua"))()

local M = {}

local cfg = {}

local task = nil        -- the live task, nil when nothing is running
local startedAt = nil   -- os.time when the current run began
local guard = nil       -- the timeout that terminates a run that never answers
local pendingNet = nil  -- the network the current run started on
local listener = nil    -- who to tell when a run lands
local watcher = nil     -- who to tell as figures arrive
local samples = nil     -- the live trail, one entry per progress line
local jsonPath = nil    -- where this run is writing its machine readable answer

-- How far past the tool's own maximum runtime a run may go before it is killed. The tool bounds
-- its measuring phases with -M but has setup either side of them, so a bound equal to -M would
-- kill healthy runs. This is a backstop against a task that never returns at all.
local GRACE_SECONDS = 25

local function log(message)
  if cfg.log and cfg.log.e then cfg.log.e(message) end
end

-- Where this run writes its machine readable answer, resolved on first use and kept. Guarded
-- rather than trusted, since a storage module that was never configured raises by design, and a
-- run that cannot reach a cache directory should still take a measurement rather than refuse.
local resolvedDir = nil
local function workDir()
  if resolvedDir then return resolvedDir end
  if cfg.storage then
    local ok, dir = pcall(function()
      return cfg.storage.ensure(cfg.storage.cacheDir("speedtest"))
    end)
    if ok and dir then
      resolvedDir = dir
      return resolvedDir
    end
  end
  resolvedDir = "/tmp"
  return resolvedDir
end

--- runner.configure(opts)
--- opts.path      where networkQuality is, resolved by the root through the deps adapter.
--- opts.pty       where script is, the program that gives the tool a terminal. Without it a run
---                still happens and still lands, with no live figures at all, so it degrades to
---                exactly what this plugin did before the graph existed.
--- opts.storage   lib/storage.lua, asked for a cache directory on the first run rather than at
---                configure, see this plugin's own init.lua for why the timing matters.
--- opts.util      the shared formatting and sampling helpers.
--- opts.log       the shared logger.
function M.configure(opts)
  for k, v in pairs(opts or {}) do cfg[k] = v end
  return M
end

--- runner.isAvailable() -> whether a run can be started at all.
function M.isAvailable()
  return cfg.path ~= nil
end

--- runner.isLive() -> whether a run can report figures while it is being taken.
--- False means no pty, so the graph has nothing to draw and the list says elapsed time instead.
function M.isLive()
  return cfg.pty ~= nil
end

--- runner.isRunning() -> whether a measurement is in flight right now.
function M.isRunning()
  return task ~= nil
end

--- runner.elapsed() -> whole seconds since the current run began, zero when idle.
function M.elapsed()
  if not startedAt then return 0 end
  return os.time() - startedAt
end

--- runner.samples() -> the live trail so far, oldest first, or nil when nothing is running.
--- Each entry carries down and up in Mbps and rpm, exactly the three figures the tool prints.
function M.samples()
  return samples
end

--- runner.latest() -> the most recent live reading, or nil.
function M.latest()
  return samples and samples[#samples] or nil
end

--- runner.network() -> the network the run in flight started on, nil when idle.
function M.network()
  return pendingNet
end

--------------------------------------------------------------------------------
-- Flags
--------------------------------------------------------------------------------

-- The tool's arguments are the model's, where -u and -d, which read backwards, are named.
local function toolArgs(settings, outPath)
  return model.args(settings, outPath)
end

-- The whole command, either wrapped in a pty or not. -q keeps script's own session chatter out,
-- and the typescript it insists on writing goes to /dev/null since the output this cares about is
-- the one flowing through the terminal it just created.
local function commandFor(settings, outPath)
  local args = toolArgs(settings, outPath)
  if not M.isLive() then
    return cfg.path, args
  end
  local wrapped = { "-q", "/dev/null", cfg.path }
  for _, arg in ipairs(args) do wrapped[#wrapped + 1] = arg end
  return cfg.pty, wrapped
end

--------------------------------------------------------------------------------
-- Reading the live figures
--------------------------------------------------------------------------------

-- One progress line looks like
--   Downlink: 15.465 Mbps, 138 RPM - Uplink: 29.262 Mbps, 138 RPM
-- redrawn in place, and the model matches the figures rather than splitting the chunk, see
-- model.readProgress.

--- runner.readProgress(chunk) -> a list of readings, oldest first, possibly empty.
function M.readProgress(chunk)
  return model.readProgress(chunk)
end

--------------------------------------------------------------------------------
-- Reading the finished run
--------------------------------------------------------------------------------

--- runner.parse(text, net, settings, trail) -> record or nil, reason. What the record holds and how
--- each field is read from the tool's JSON is the model's, model.parse.
function M.parse(text, net, settings, trail)
  if type(text) ~= "string" or text:match("^%s*$") then
    return nil, "the tool wrote no result"
  end
  local ok, parsed = pcall(hs.json.decode, text)
  return model.parse(ok and parsed or nil, net, settings, trail, os.time())
end

--------------------------------------------------------------------------------
-- Running
--------------------------------------------------------------------------------

local function readAndRemove(path)
  if not path then return nil end
  local file = io.open(path, "r")
  local text = nil
  if file then
    text = file:read("a")
    file:close()
  end
  os.remove(path)
  return text
end

-- Everything that has to happen exactly once when a run ends, however it ended. Held in one place
-- because there are several ways out, a clean finish, a bad exit, a launch that never happened,
-- the timeout, and a stop, and each of them has to leave this file idle and tell whoever asked.
local function finish(record, reason)
  if guard then
    guard:stop()
    guard = nil
  end
  task = nil
  startedAt = nil
  pendingNet = nil
  samples = nil
  watcher = nil
  if jsonPath then
    os.remove(jsonPath)
    jsonPath = nil
  end
  local tell = listener
  listener = nil
  if tell then tell(record, reason) end
end

--- runner.start(settings, net, cb, onProgress) -> whether a run actually began.
--- cb(record) on a finished run, cb(nil, reason) on anything else, called exactly once on the
--- main thread. onProgress is optional and is called with no arguments each time fresh figures
--- land, so a caller can read runner.samples() and redraw whatever it is showing.
function M.start(settings, net, cb, onProgress)
  if task then return false end
  if not M.isAvailable() then
    if cb then cb(nil, "networkQuality is not on this machine") end
    return false
  end

  settings = settings or {}
  listener = cb
  watcher = onProgress
  startedAt = os.time()
  pendingNet = net
  samples = {}
  jsonPath = workDir() .. "/run-" .. tostring(startedAt) .. ".json"

  local program, args = commandFor(settings, jsonPath)
  local mine = jsonPath

  task = hs.task.new(program, function(code)
    -- A terminated run has already been reported by whoever terminated it, so this callback has
    -- nothing left to say and must not report a second time.
    if not task then return end
    local trail = samples
    local text = readAndRemove(mine)
    jsonPath = nil
    if not text then
      log("Speedtest run exited " .. tostring(code) .. " and wrote no result")
      finish(nil, "the run did not finish")
      return
    end
    local record, reason = M.parse(text, net, settings, trail)
    if not record then
      log("Speedtest could not read a finished run, " .. tostring(reason))
      finish(nil, reason)
      return
    end
    finish(record)
  end, function(_, stdout)
    if not task then return false end
    for _, reading in ipairs(M.readProgress(stdout)) do
      samples[#samples + 1] = reading
    end
    if watcher then watcher() end
    return true
  end, args)

  -- start answers nil rather than raising when a task never actually launches, so a caller that
  -- trusts the object it was handed would wait forever for a callback that can never come.
  if not task:start() then
    task = nil
    finish(nil, "the run could not be started")
    return false
  end

  local limit = (settings.maxSeconds or 10) + GRACE_SECONDS
  guard = hs.timer.doAfter(limit, function()
    if not task then return end
    local dying = task
    task = nil
    dying:terminate()
    finish(nil, "the run gave no answer in " .. limit .. " seconds")
  end)

  return true
end

--- runner.stop() - end a run in flight, telling whoever asked for it that it was stopped.
--- A stopped run is never kept, since a half measurement drawn into a trend is a low point that
--- was never about the network.
function M.stop()
  if not task then return false end
  local dying = task
  task = nil
  dying:terminate()
  finish(nil, "stopped")
  return true
end

return M
