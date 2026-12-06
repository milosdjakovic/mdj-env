--- Processes live metrics.
---
--- Samples CPU and memory for the rows the picker is showing, for exactly as long as
--- it is showing them. It knows nothing about the chooser and nothing about the
--- engine's sources. It is handed a supplier of targets, it samples, it keeps a short
--- history per target, and it hands the readings back. Dot called, like util and the
--- sources.
---
--- Nothing here runs while the picker is closed, and that is the shape of the module
--- rather than a detail of it. This config is always loaded, so a background poller
--- would burn battery every minute of every day to have numbers ready for the few
--- seconds the picker is actually open. So start and stop are the public lifecycle,
--- the surface owns them, and no sample is ever taken outside that window.
---
--- The CPU figure is a true instantaneous one, not the lifetime average ps prints in
--- its %cpu column. That column is total CPU time over total elapsed time since
--- launch, so a server that pinned a core during a build six hours ago still reports a
--- comfortable looking number, and one thrashing right now barely moves it. The only
--- honest reading is a difference, so two snapshots of cumulative CPU time are taken
--- and the delta is divided by the wall clock between them, which is what top does and
--- why top needs a moment before its first figure means anything.
---
--- Readings are aggregated over the process GROUP rather than the listening pid, for
--- the same reason a stop signals the group. A dev server is a supervisor chain and the
--- work rarely happens in the leaf holding the socket, the build worker beside it is
--- what pins a core, so a per pid figure would read as nearly idle for a tree busy
--- compiling. The group is also exactly the set a stop would take down, so the numbers
--- answer what you would reclaim. Summing resident memory across a group does double
--- count the pages its members share, overstating by roughly one runtime binary, and
--- that is the cheaper error than reporting one process out of five.

local metricsPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local util = loadfile(metricsPath .. "util.lua")()

local M = {}

local PS = "/bin/ps"

-- A plain ps with no command lines is a couple of tens of kilobytes and a dozen
-- milliseconds, and unlike the docker CLI it has no way to hang, so the timeout here
-- is a formality rather than the load bearing guard the scan timeout is. It stays a
-- constant instead of a knob because there is nothing to tune about it.
local SAMPLE_TIMEOUT = 4

-- Fallback policy, used when the composition root injects none. The weights in
-- particular are policy and belong in the config file, these values only keep the
-- module working on its own rather than standing in for a decision.
local model = util.model

M._cfg = {}
for k, v in pairs(model.METRIC_DEFAULTS) do M._cfg[k] = v end

M._running = false
M._timer = nil
M._targets = nil    -- injected supplier, called fresh on every tick
M._onTick = nil     -- injected, fired after each sample lands
M._state = { history = {}, samples = 0 } -- the previous snapshot, the histories and the count, see model.sample
M._readings = {}    -- key -> { cpu, rss, score, at }

-- Overrides from the person's config, merged over the defaults so a partial table
-- changes only what it names.
function M.configure(opts)
  for k, v in pairs(opts or {}) do
    if v ~= nil then M._cfg[k] = v end
  end
  return M
end

-- One sample taken now laid over the last, the delta, the group sums, the score and the bounded
-- histories all the model's, on the monotonic clock so an NTP step cannot make an interval negative.
local function apply(out)
  local snap = model.snapshot(out, hs.timer.absoluteTime() / 1e9)
  M._readings = model.sample(M._state, snap, M._targets and M._targets() or {}, M._cfg)
end

local tick

-- Chained rather than hs.timer.doEvery, for two reasons that both matter. A sample is
-- an asynchronous shellout, so a fixed period timer could fire again while one is
-- still in flight and the deltas would be taken against a baseline that has already
-- moved. And because the next tick is only ever armed once the last one has landed,
-- a stop can never leave a timer behind, whichever point of the cycle it arrives at.
local function schedule()
  local delay = model.nextDelay(M._state.samples, M._cfg)
  M._timer = hs.timer.doAfter(delay, tick)
end

tick = function()
  M._timer = nil
  if not M._running then return end
  util.run(PS, model.SAMPLE_ARGS, SAMPLE_TIMEOUT, function(out)
    -- The picker can close while the shellout is in flight, and everything after this
    -- line is work for a surface that no longer exists.
    if not M._running then return end
    if out then
      apply(out)
      if M._onTick then M._onTick() end
    end
    if M._running then schedule() end
  end)
end

--------------------------------------------------------------------------------
-- Public surface (dot-called)
--------------------------------------------------------------------------------

--- metrics.start(targets, onTick)
--- targets  supplier function() -> list of { key, pid, pgid }, called fresh on every
---          tick so a rescan that replaces the rows needs no restart here
--- onTick   optional, fired after each sample lands so the surface can redraw
---
--- Idempotent. Calling it again while running only re-points the two collaborators,
--- which is what a rescan wants, since restarting would throw away the baseline and
--- blank every CPU figure for a tick.
function M.start(targets, onTick)
  M._targets = targets
  M._onTick = onTick
  if M._running then return M end
  M._running = true
  M._state = { history = {}, samples = 0 }
  tick()
  return M
end

--- metrics.stop() - end sampling and forget everything.
---
--- The history goes with it deliberately. Sampling only happens while the picker is
--- open, so keeping a trail across a close would leave a hole in the middle of it that
--- a sparkline has no way to draw honestly, and the last readings would be minutes
--- stale by the next open while still looking live.
function M.stop()
  M._running = false
  if M._timer then
    M._timer:stop()
    M._timer = nil
  end
  M._state = { history = {}, samples = 0 }
  M._readings = {}
  return M
end

--- metrics.reading(key) -> { cpu, rss, score, at } or nil
--- The latest reading for a target. cpu is nil until two snapshots exist, rss is a
--- group total in kilobytes, score is the blended figure the heat ordering sorts on.
function M.reading(key)
  return key and M._readings[key] or nil
end

--- metrics.history(key) -> list of readings, oldest first, or nil
--- The recent trail for a target, bounded by historySamples. Only readings carrying a
--- CPU figure are in it, so it is safe to plot without holes.
function M.history(key)
  return key and M._state.history[key] or nil
end

--- metrics.isRunning() -> boolean
-- Every latest reading, by row key, for the list's rows and a load sort.
function M.readings()
  return M._readings
end

function M.isRunning()
  return M._running
end

return M
