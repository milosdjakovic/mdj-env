-- Records the launcher's query memory into test/fixtures/launcher/memory.json, step 9.2b3a of
-- docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md. Run inside Hammerspoon for its JSON,
-- hs -q -c "return dofile('<spoon>/test/launcher-memory-record.lua')". It drives the real
-- lib/queryassoc.lua through a fixed run of picks, its settings store a table of its own so nothing
-- Hammerspoon keeps is touched, and records every query's order after each pick and the queries held
-- at the end, so the app's port, OlmLauncher's QueryAssoc, is held to the same answers.
local spoonDir = debug.getinfo(1, "S").source:sub(2):match("(.*/)test/")

local function fresh(opts)
  local held = {}
  local env = setmetatable({ hs = { settings = {
    get = function(k) return held[k] end,
    set = function(k, v) held[k] = v end,
  } } }, { __index = _G })
  local M = assert(loadfile(spoonDir .. "lib/queryassoc.lua", "t", env))()
  opts.settingsKey = "fixture"
  return M.new(opts)
end

-- A small generator of its own, so the run is the same on every recording.
local seed = 12345
local function nextInt(n)
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed % n + 1
end

local QUERIES = { "m", "ma", "mail", "maps", "saf", "safari", "s", "w", "win", "window left",
  "lo", "lose", "loes", "local servers", "č", "čaj", "a very long query past twelve" }
local KEYS = { "app:com.apple.mail", "app:com.apple.Maps", "app:com.apple.Safari", "window:leftHalf",
  "special:lock", "special:fileSearch", "settingsPane:x-apple.systempreferences:General", "app:local.servers" }

local function run(policy, count)
  local store = fresh({ decay = policy.decay, margin = policy.margin, maxQueries = policy.maxQueries,
    maxPrefix = policy.maxPrefix, minPrefix = policy.minPrefix, floor = policy.floor })
  local steps = {}
  for _ = 1, count do
    local q = QUERIES[nextInt(#QUERIES)]
    -- A habit, most picks of a query going to one key, so leaders settle and get overturned.
    local k = KEYS[(nextInt(4) == 1) and nextInt(#KEYS) or ((#q % #KEYS) + 1)]
    store.note(q, k)
    local orders = {}
    for _, probe in ipairs(QUERIES) do
      local o = store.orderFor(probe)
      if #o > 0 then orders[probe] = o end
    end
    steps[#steps + 1] = { note = { q, k }, orders = orders }
  end
  return { policy = policy, steps = steps, queries = store.queries() }
end

local doc = {
  kind = "launcher.memory",
  about = "lib/queryassoc.lua driven through a fixed run of picks, each query's order after each and the queries held at the end, recorded by test/launcher-memory-record.lua, for the app's QueryAssoc.",
  cases = {
    run({ decay = 0.8, margin = 0.6, maxQueries = 400, maxPrefix = 12, minPrefix = 2, floor = 0.05 }, 120),
    run({ decay = 0.5, margin = 0.2, maxQueries = 6, maxPrefix = 4, minPrefix = 2, floor = 0.2 }, 80),
  },
}
local out = spoonDir .. "test/fixtures/launcher/memory.json"
local f = assert(io.open(out, "w"))
f:write(hs.json.encode(doc, true))
f:close()
return "wrote " .. out
