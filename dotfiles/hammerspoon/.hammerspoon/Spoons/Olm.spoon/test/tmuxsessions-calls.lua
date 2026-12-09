-- How a case of test/fixtures/tmuxsessions/model.json is answered by plugins/tmuxsessions, shared by
-- test/tmuxsessions-record.lua and the dry fixtures runner, step 9.2c4, docs/DESIGN-APP-TMUX.md. The
-- plugin has no pure half, so its real engine, list and terminal backends run over a stand in hs,
-- set only while a case is answered and put back after: tmux answers what the case says, and every
-- command, script, shell line and raise is recorded.

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local dir = here .. "../plugins/tmuxsessions/"

local M = {}

local SESSIONS = "list-sessions -F '#{session_name}|#{session_attached}'"
local WINDOWS = "list-windows -a -F '#{session_name}|#{window_index}|#{window_name}|#{window_active}'"
local CLIENTS = "list-clients -F '#{client_tty}'"
local TMUX = "/stand/in/tmux"

local machine
local function standIn()
  return {
    logger = { new = function() return { w = function() end, i = function() end, e = function() end } end },
    settings = { get = function(k) return machine.settings[k] end, set = function(k, v) machine.settings[k] = v end },
    timer = { absoluteTime = function() machine.clock = (machine.clock or 0) + 1e10; return machine.clock end },
    execute = function(cmd)
      if cmd:sub(1, 1) == '"' then
        local args = cmd:gsub('^"[^"]*" ', "")
        machine.asked[#machine.asked + 1] = args
        for prefix, answer in pairs(machine.tmux) do
          if args:sub(1, #prefix) == prefix then
            if answer == false then return "", false end
            return answer, true
          end
        end
        return "", false
      end
      machine.shells[#machine.shells + 1] = cmd
      return "", true
    end,
    application = {
      pathForBundleID = function(id) return machine.installed[id] and ("/Applications/" .. id .. ".app") or "" end,
      applicationsForBundleID = function(id) return machine.running[id] and { {} } or {} end,
      launchOrFocusByBundleID = function(id) machine.activated[#machine.activated + 1] = id end,
    },
    osascript = { applescript = function(s) machine.scripts[#machine.scripts + 1] = s; return true, nil, nil end },
  }
end

local loaded
local function load()
  if loaded then return loaded end
  local recencyLib = assert(loadfile(here .. "../lib/recency.lua"))()
  local plugin = assert(loadfile(dir .. "init.lua"))()
  plugin:init()
  plugin:configure({ deps = { path = function(n) return n == "open" and "/usr/bin/open" or nil end } })
  loaded = { recencyLib = recencyLib, plugin = plugin }
  return loaded
end

local function set(list)
  local out = {}
  for _, id in ipairs(list or {}) do out[id] = true end
  return out
end

local function plainRows(rows)
  local out = {}
  for i, r in ipairs(rows) do
    out[i] = { title = r.title, subTitle = r.subTitle, icon = r.icon, enabled = r.enabled, pinned = r.pinned or false,
      chosen = r.chosen or false, go = r.item and r.item.go, label = r.item and r.item.label }
  end
  return out
end

local function answer(kind, input)
  local L = load()
  local engine, chooser = L.plugin.engine, L.plugin.chooser
  machine = { tmux = {}, installed = set(input.installed), running = set(input.running),
    settings = { ["TmuxSessions.terminal"] = input.stored or nil }, asked = {}, scripts = {}, shells = {}, activated = {} }
  if kind == "read" then
    machine.tmux[SESSIONS] = input.sessions
    machine.tmux[WINDOWS] = input.windows
  elseif kind == "jump" then
    machine.tmux[CLIENTS] = input.clients or ""
    machine.tmux["switch-client"] = not input.switchFails and ""
  end
  local recency = L.recencyLib.new({ settingsKey = "tmux.recency" })
  engine:configure({ deps = { path = function(n) return n == "tmux" and TMUX or nil end }, recency = recency })
  engine:invalidate()

  if kind == "read" then
    local order = input.order or {}
    for i = #order, 1, -1 do recency.touch(order[i]) end
    local sessions = engine:sessions()
    local windows = engine:windows()
    local valid = {}
    for _, s in ipairs(sessions) do for _, w in ipairs(s.windows) do valid[#valid + 1] = s.name .. ":" .. w.index end end
    engine:pruneRecency()
    local kept = {}
    for _, k in ipairs(machine.settings["tmux.recency"] or {}) do kept[#kept + 1] = k end
    return { sessions = sessions, windows = windows, rows = plainRows(chooser.rows()),
      scope = plainRows(chooser.scopeRows()), valid = valid, kept = kept }
  elseif kind == "terminal" then
    local choices = {}
    for i, c in ipairs(chooser:terminalChoices()) do
      choices[i] = { title = c.title, subtitle = c.subtitle, value = c.value, current = c.current, enabled = c.enabled }
    end
    return { current = engine:currentProviderName() or false, choices = choices }
  elseif kind == "jump" then
    local ok, err = engine:goTo(input.target)
    return { ok = ok == true, err = err or false, asked = machine.asked, activated = machine.activated,
      scripts = machine.scripts, shells = machine.shells, touched = machine.settings["tmux.recency"] or {} }
  end
  error("no such kind " .. tostring(kind))
end

--- M.answer(kind, input) -> what the plugin answers, with hs the stand in only meanwhile.
function M.answer(kind, input)
  local saved = rawget(_G, "hs")
  hs = standIn()
  local ok, got = pcall(answer, kind, input)
  hs = saved
  if not ok then error(got, 0) end
  return got
end

return M
