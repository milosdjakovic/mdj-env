-- lib/chordkey.lua's whole engine on a virtual clock, step 8.6e2 of docs/PLAN-STANDALONE.md, shared by
-- test/chordtiming.lua, which records test/fixtures/keys/chord.json, and test/fixtures.lua, which runs
-- the fixture's kind keys.chord, so Olm.app's port of the held key, step 8.6e3, answers the same.
--
-- A case is one held key's settings and a script of what the keyboard does. The engine is the real
-- file, started for real, its tap handed every scripted event, and everything it touches outside
-- itself is a fake that writes down what was asked of it: the timers run on the virtual clock, a
-- posted key event is a line, secure input and the tap being switched off are states the script sets.
--
-- A case:
--   leader       the held key's code, 79 for F18 if absent
--   settings     { holdDelay, tapThreshold, passthrough, repeatMode, repeatTiming = { delay, interval } }
--   callbacks    which of onTap, onHold, onHoldEnd the consumer gives, every one if absent
--   bound        { [code as a string] = { repeats = bool } }, the keys onKey answers a handler for
--   osRepeat     { delay, interval }, the machine's key repeat, for a timing that leaves one out
--   script       a list of steps, each with at, the seconds from the start, and one of
--                  down = code or "leader", up = code or "leader", with auto = true for an
--                  autorepeat, flags = { "shift", ... } and posted = true for an event not from the
--                  keyboard
--                  secure = bool, tapOff = true, suspend = true, resume = true
--   stop         when the clock stops, the last step's time plus a second if absent
--
-- Its answer is the timeline, every line { at, what } in the order it happened, at in milliseconds:
--   "down 4 swallow", "up 4 pass", the tap's answer to each event
--   "tap", "hold", "holdEnd", the consumer's callbacks
--   "run 4 0", a bound key's handler with its depth
--   "post 79 down", "post 4 up shift", a key event the engine posted
--   "lost", the engine releasing the key without its key up, and why
-- A callback run inside an event comes before that event's own line, since the tap answers only once
-- it returns, and a handler called with no depth, as an autorepeat of the system calls one, writes -.
-- The fake hs is set only while a case runs, so a runner with its own hs keeps it.

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = {}

local HID, POSTED = 1, 0
local TYPES = { keyDown = 10, keyUp = 11 }
local PROPS = { eventSourceStateID = 45, keyboardEventAutorepeat = 8 }

function M.run(c)
  local now, seq, queue, timeline = 0, 0, {}, {}
  local secure, tapEnabled = false, true
  local function note(what) timeline[#timeline + 1] = { at = math.floor(now * 1000 + 0.5), what = what } end
  local function schedule(wait, fn, every)
    seq = seq + 1
    local t = { due = now + wait, fn = fn, live = true, seq = seq, every = every }
    function t:stop() self.live = false end
    queue[#queue + 1] = t
    return t
  end
  local tap
  local osRepeat = c.osRepeat or { delay = 0.5, interval = 0.083 }
  local fake = {
    timer = {
      doAfter = function(wait, fn) return schedule(wait, fn) end,
      doEvery = function(every, fn) return schedule(every, fn, every) end,
      secondsSinceEpoch = function() return now end,
    },
    logger = { new = function() return { i = function() end, w = function(msg) note("lost " .. msg) end } end },
    eventtap = {
      keyRepeatDelay = function() return osRepeat.delay end,
      keyRepeatInterval = function() return osRepeat.interval end,
      isSecureInputEnabled = function() return secure end,
      new = function(_, fn)
        tap = { fn = fn }
        function tap:start() tapEnabled = true return self end
        function tap:stop() return self end
        function tap:isEnabled() return tapEnabled end
        return tap
      end,
      event = {
        types = TYPES,
        properties = PROPS,
        newKeyEvent = function(mods, code, isDown)
          return { post = function()
            local line = "post " .. tostring(code) .. (isDown and " down" or " up")
            if #mods > 0 then line = line .. " " .. table.concat(mods, "+") end
            note(line)
          end }
        end,
      },
    },
  }
  local saved = _G.hs
  _G.hs = fake
  local ChordKey = assert(loadfile(here .. "../lib/chordkey.lua"))()
  local engine = setmetatable({}, { __index = ChordKey })
  engine:init()
  engine:configure(c.settings or {})
  local leader = c.leader or 79
  local cb = c.callbacks or { onTap = true, onHold = true, onHoldEnd = true }
  local bound = c.bound or {}
  engine:addKey(leader, {
    onTap = cb.onTap and function() note("tap") end or nil,
    onHold = cb.onHold and function() note("hold") end or nil,
    onHoldEnd = cb.onHoldEnd and function() note("holdEnd") end or nil,
    onKey = function(code)
      local b = bound[tostring(code)]
      if not b then return nil end
      return function(depth) note("run " .. code .. " " .. (depth == nil and "-" or tostring(depth))) end, b.repeats == true
    end,
  })
  engine:start()

  -- Every timer due by the time given, earliest first and in the order made on a tie.
  local function runUntil(t)
    while true do
      local best, bi
      for i, q in ipairs(queue) do
        if q.live and q.due <= t and (not best or q.due < best.due or (q.due == best.due and q.seq < best.seq)) then
          best, bi = q, i
        end
      end
      if not best then break end
      table.remove(queue, bi)
      now = math.max(now, best.due)
      if best.every then
        best.due = best.due + best.every
        queue[#queue + 1] = best
      end
      best.fn()
    end
    now = math.max(now, t)
  end

  local function event(step, isDown)
    local which = isDown and step.down or step.up
    local code = which == "leader" and leader or which
    local flags = {}
    for _, m in ipairs(step.flags or {}) do flags[m] = true end
    local e = {
      getType = function() return isDown and TYPES.keyDown or TYPES.keyUp end,
      getKeyCode = function() return code end,
      getFlags = function() return flags end,
      getProperty = function(_, p)
        if p == PROPS.eventSourceStateID then return step.posted and POSTED or HID end
        if p == PROPS.keyboardEventAutorepeat then return step.auto and 1 or 0 end
      end,
    }
    if not tapEnabled or secure then return end
    local swallowed = tap.fn(e)
    note((isDown and "down " or "up ") .. tostring(code) .. (step.auto and " auto" or "")
      .. (swallowed and " swallow" or " pass"))
  end

  local last = 0
  for _, step in ipairs(c.script or {}) do
    runUntil(step.at)
    last = step.at
    if step.secure ~= nil then secure = step.secure end
    if step.tapOff then tapEnabled = false end
    -- Olm.app taking the key and giving it back, step 8.6e3, Hammerspoon's side alone.
    if step.suspend then engine:suspendKey(leader) end
    if step.resume then engine:resumeKey(leader) end
    if step.down ~= nil then event(step, true) end
    if step.up ~= nil then event(step, false) end
  end
  runUntil(c.stop or (last + 1))
  engine:stop()
  _G.hs = saved
  return timeline
end

--- M.line(timeline) -> one comparable string, "at:what" joined by " | ".
function M.line(timeline)
  local out = {}
  for _, l in ipairs(timeline) do out[#out + 1] = l.at .. ":" .. l.what end
  return table.concat(out, " | ")
end

return M
