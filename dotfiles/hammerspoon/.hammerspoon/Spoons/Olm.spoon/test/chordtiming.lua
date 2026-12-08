-- The held key's whole timeline, step 8.6e2 of docs/PLAN-STANDALONE.md, recorded from lib/chordkey.lua
-- on the virtual clock of test/chordclock.lua, for Olm.app's port of the held key, step 8.6e3, to
-- answer the same. Each case is a held key's settings and a script of the keyboard, and its answer
-- every event's fate, every callback and every key event the engine posted, each at its time.
--
-- It needs no Hammerspoon and no lock. With --record it writes test/fixtures/keys/chord.json, and
-- without it checks the file still says what the engine does. test/fixtures.lua runs the same cases.
--
-- Run it.
--   lua test/chordtiming.lua [--record]

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local FILE = here .. "fixtures/keys/chord.json"
local clock = assert(loadfile(here .. "chordclock.lua"))()

-- Olm's policy, policy.chord in root/compose.lua, with each case's own laid over it.
local OLM = { holdDelay = 0.6, tapThreshold = 0.2, passthrough = true, repeatMode = "system" }
local DRIVEN = { holdDelay = 0.6, tapThreshold = 0.2, passthrough = true, repeatMode = "driven",
  repeatTiming = { delay = 0.3, interval = 0.1 } }
local L = "leader"

local CASES = {
  -- Taps.
  { name = "a quick tap toggles", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.1, up = L } } },
  { name = "a press as long as the tap threshold is no tap", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.2, up = L } } },
  { name = "a key between makes it no tap", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = L }, { at = 0.05, down = 4 }, { at = 0.08, up = 4 }, { at = 0.1, up = L } } },
  { name = "a leader with no tap does nothing on one", settings = OLM, callbacks = { onHold = true, onHoldEnd = true },
    script = { { at = 0, down = L }, { at = 0.1, up = L } } },
  { name = "two quick taps toggle twice", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.08, up = L }, { at = 0.15, down = L }, { at = 0.22, up = L } } },
  -- The hold and its sheet.
  { name = "a hold past the delay shows the sheet and the release hides it", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.5, down = L, auto = true }, { at = 0.583, down = L, auto = true },
      { at = 1.0, up = L } } },
  { name = "a bound key before the delay runs and no sheet shows", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = L }, { at = 0.3, down = 4 }, { at = 0.4, up = 4 }, { at = 1.0, up = L } } },
  { name = "a bound key over the sheet hides it and runs after the settle", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = L }, { at = 0.8, down = 4 }, { at = 0.9, up = 4 }, { at = 1.2, up = L } } },
  { name = "a second bound key under one hold runs too", settings = OLM, bound = { ["4"] = {}, ["5"] = {} },
    script = { { at = 0, down = L }, { at = 0.2, down = 4 }, { at = 0.25, up = 4 }, { at = 0.3, down = 5 },
      { at = 0.35, up = 5 }, { at = 0.5, up = L } } },
  { name = "a hold with no sheet callback shows nothing", settings = OLM, callbacks = { onTap = true },
    script = { { at = 0, down = L }, { at = 1.0, up = L } } },
  -- Keys the leader does not bind.
  { name = "an unbound key passes through as the leader and the key", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.2, down = 7, flags = { "shift" } }, { at = 0.3, up = 7, flags = { "shift" } },
      { at = 0.4, up = L } } },
  { name = "an unbound key still held at the release is let up first", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.2, down = 7 }, { at = 0.3, down = 8 }, { at = 0.4, up = L },
      { at = 0.5, up = 7 }, { at = 0.6, up = 8 } } },
  { name = "an unbound key without passthrough is swallowed", settings = { holdDelay = 0.6, tapThreshold = 0.2 },
    script = { { at = 0, down = L }, { at = 0.2, down = 7 }, { at = 0.3, up = 7 }, { at = 0.4, up = L } } },
  { name = "the autorepeat of an unbound passed key is swallowed", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.2, down = 7 }, { at = 0.7, down = 7, auto = true }, { at = 0.8, up = 7 },
      { at = 0.9, up = L } } },
  { name = "keys with no leader held pass", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = 4 }, { at = 0.1, up = 4 } } },
  { name = "a key the machine posted passes under the leader", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = L }, { at = 0.2, down = 9, posted = true }, { at = 0.21, up = 9, posted = true },
      { at = 0.3, up = L } } },
  -- Repeats.
  { name = "a bound key that repeats not runs once however long", settings = OLM, bound = { ["4"] = {} },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.6, down = 4, auto = true },
      { at = 0.683, down = 4, auto = true }, { at = 0.7, up = 4 }, { at = 0.8, up = L } } },
  { name = "a repeating key runs on every autorepeat of the system", settings = OLM, bound = { ["4"] = { repeats = true } },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.6, down = 4, auto = true },
      { at = 0.683, down = 4, auto = true }, { at = 0.766, down = 4, auto = true }, { at = 0.8, up = 4 }, { at = 0.9, up = L } } },
  { name = "a driven repeat runs on its own schedule and ignores the system's", settings = DRIVEN,
    bound = { ["4"] = { repeats = true } },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.6, down = 4, auto = true }, { at = 0.65, up = 4 },
      { at = 0.9, up = L } } },
  { name = "a second repeating key takes the driven repeat over", settings = DRIVEN,
    bound = { ["4"] = { repeats = true }, ["5"] = { repeats = true } },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.45, down = 5 }, { at = 0.5, up = 4 },
      { at = 0.8, up = 5 }, { at = 0.9, up = L } } },
  { name = "the leader going up ends a driven repeat", settings = DRIVEN, bound = { ["4"] = { repeats = true } },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.55, up = L }, { at = 0.8, up = 4 } } },
  { name = "a driven repeat with no timing of its own takes the system's", osRepeat = { delay = 0.25, interval = 0.05 },
    settings = { holdDelay = 0.6, tapThreshold = 0.2, passthrough = true, repeatMode = "driven" },
    bound = { ["4"] = { repeats = true } },
    script = { { at = 0, down = L }, { at = 0.1, down = 4 }, { at = 0.48, up = 4 }, { at = 0.6, up = L } } },
  -- A key up that never comes.
  { name = "secure input turned on mid hold releases the leader", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.8, secure = true }, { at = 1.5, secure = false }, { at = 1.6, down = 4 },
      { at = 1.7, up = 4 } } },
  { name = "a tap switched off by the system releases the leader and starts again", settings = OLM,
    script = { { at = 0, down = L }, { at = 0.3, tapOff = true }, { at = 0.7, down = 4 }, { at = 0.8, up = 4 } } },
  { name = "thirty seconds without a key down releases the leader", settings = OLM, stop = 31,
    script = { { at = 0, down = L }, { at = 0.2, down = 4 }, { at = 0.3, up = 4 } } },
  { name = "the leader's autorepeat keeps it believed held", settings = OLM, stop = 40,
    script = { { at = 0, down = L }, { at = 20, down = L, auto = true }, { at = 39, up = L } } },
}

-- One value as JSON, an object's keys sorted, so the file is written the same way every time.
local function encode(v)
  local t = type(v)
  if t == "string" then return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"') .. '"' end
  if t == "number" then
    if math.type(v) == "integer" or v == math.floor(v) then return string.format("%d", v) end
    return string.format("%.17g", v):gsub("(%d)0+$", "%1")
  end
  if t == "boolean" then return tostring(v) end
  if #v > 0 then
    local out = {}
    for _, x in ipairs(v) do out[#out + 1] = encode(x) end
    return "[" .. table.concat(out, ",") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = encode(tostring(k)) .. ":" .. encode(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

local ABOUT = "Recorded from lib/chordkey.lua's engine by test/chordtiming.lua on the virtual clock of "
  .. "test/chordclock.lua, step 8.6e2, each case a held key's settings and a script of the keyboard, and "
  .. "its timeline every event's fate, every callback and every key event posted, at milliseconds. Run "
  .. "by test/chordtiming.lua and test/fixtures.lua, and by Olm.app's port of the held key from step 8.6e3. "
  .. "Record it again with --record after a change made on purpose."

local lines = { "{", '  "kind": "keys.chord",', '  "about": "' .. ABOUT .. '",', '  "cases": [' }
for i, c in ipairs(CASES) do
  local copy = {}
  for k, v in pairs(c) do copy[k] = v end
  copy.timeline = {}
  for _, l in ipairs(clock.run(c)) do copy.timeline[#copy.timeline + 1] = l.at .. " " .. l.what end
  lines[#lines + 1] = "    " .. encode(copy) .. (i < #CASES and "," or "")
end
lines[#lines + 1] = "  ]"
lines[#lines + 1] = "}"
local text = table.concat(lines, "\n") .. "\n"

-- Olm.app taking the key mid hold and giving it back, step 8.6e3, Hammerspoon's side alone and so
-- outside the fixture the app answers: the hold ends with a line, the key passes whole while the app
-- serves it, and the next press after the reclaim is a hold here again.
do
  local got = clock.line(clock.run({ settings = OLM, script = { { at = 0, down = L }, { at = 0.1, suspend = true },
    { at = 0.2, up = L }, { at = 0.3, down = L }, { at = 0.4, down = 4 }, { at = 0.5, up = 4 }, { at = 0.6, up = L },
    { at = 0.7, resume = true }, { at = 0.8, down = L }, { at = 0.85, up = L } } }))
  local want = "0:down 79 swallow | 100:lost leader 79 was released without its key-up, because Olm.app took it over"
    .. " | 200:up 79 pass | 300:down 79 pass | 400:down 4 pass | 500:up 4 pass | 600:up 79 pass"
    .. " | 800:down 79 swallow | 850:up 79 swallow | 850:tap"
  if got ~= want then
    print("chordtiming, FAILED, a suspended key, wanted\n  " .. want .. "\ngot\n  " .. got)
    os.exit(1)
  end
end

if arg[1] == "--record" then
  local f = assert(io.open(FILE, "w"))
  f:write(text)
  f:close()
  print("chordtiming, recorded " .. #CASES .. " cases")
  return
end
local f = io.open(FILE, "r")
local held = f and f:read("a") or ""
if f then f:close() end
if held ~= text then
  print("chordtiming, FAILED, test/fixtures/keys/chord.json no longer says what lib/chordkey.lua does, record it again with --record")
  os.exit(1)
end
print("chordtiming, " .. #CASES .. " cases match the engine")
