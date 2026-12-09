-- Records test/fixtures/tmuxsessions/model.json from plugins/tmuxsessions, the Tmux Sessions list,
-- step 9.2c4 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TMUX.md. The plugin has no pure half, so its
-- real engine, list and terminal backends run here over a stand in hs: tmux answers what a case
-- says, every command it is asked is recorded, and every script and command a terminal is handed.
-- Every session and window name is invented. Rerun after a change made on purpose, and read every
-- changed case.
--
-- "$OLM_LUA" test/tmuxsessions-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local calls = assert(loadfile(here .. "tmuxsessions-calls.lua"))()

local GHOSTTY, TERMINAL, ITERM, ALACRITTY, WEZTERM =
  "com.mitchellh.ghostty", "com.apple.Terminal", "com.googlecode.iterm2", "org.alacritty", "com.github.wez.wezterm"

local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = input, expect = calls.answer(kind, input) }
end

-- The read, what tmux printed for the sessions and the windows, the order remembered, and what the
-- list, the launcher's scope and the prune make of it.
local function read(name, sessionsOut, windowsOut, order)
  add("read", name, { sessions = sessionsOut or false, windows = windowsOut or false, order = order or {} })
end
read("three sessions, one attached",
  "work|1\nnotes|0\nplay|0\n",
  "work|1|zsh|0\nwork|2|nvim|1\nnotes|1|zsh|1\nplay|0|htop|1\nplay|3|logs|0\n")
read("remembered windows lead, a gone one is pruned",
  "work|1\nnotes|0\n",
  "work|1|zsh|1\nwork|2|nvim|0\nnotes|1|zsh|1\n",
  { "notes:1", "gone:4", "work:2" })
read("no server running", false, false)
read("sessions with no windows listed", "solo|0\n", "")
read("a window of a session not listed, and a blank line", "a|0\n", "a|1|one|1\n\nb|1|two|1\n")
read("a name with spaces and a dot, an empty window name", "my proj.v2|1\n", "my proj.v2|1||1\nmy proj.v2|2|run tests|0\n")
read("a pipe inside a window name splits as Lua splits it", "x|0\n", "x|1|a|b|1\n")
read("a session listed twice", "dup|0\ndup|1\n", "dup|1|w|1\n")
read("an attached session whose active window is first", "s|2\n", "s|0|first|1\ns|1|second|0\n")

-- Which terminal a fresh attach opens into: the stored choice when it is installed, else the first
-- installed in the plugin's order, and the Terminal action's choices.
local function terminal(name, installed, stored)
  add("terminal", name, { installed = installed, stored = stored or false })
end
terminal("Ghostty and Terminal, nothing stored", { GHOSTTY, TERMINAL })
terminal("Terminal stored", { GHOSTTY, TERMINAL }, "Terminal")
terminal("a stored terminal no longer installed", { TERMINAL }, "Ghostty")
terminal("a stored name no backend has", { ITERM }, "Kitty")
terminal("nothing installed", {})
terminal("every terminal", { GHOSTTY, TERMINAL, ITERM, ALACRITTY, WEZTERM }, "WezTerm")

-- A jump: a client already attached is retargeted and a terminal raised, the one running when only
-- one is, else the chosen one; with none attached the chosen terminal opens a fresh attach.
local function jump(name, target, m)
  add("jump", name, { target = target, installed = m.installed or {}, running = m.running or {}, stored = m.stored or false,
    clients = m.clients or "", switchFails = m.switchFails or false })
end
jump("attached, one terminal running", "work:2", { installed = { GHOSTTY, TERMINAL }, running = { TERMINAL }, clients = "/dev/ttys004\n/dev/ttys007\n" })
jump("attached, two running, the chosen raised", "notes:1", { installed = { GHOSTTY, TERMINAL }, running = { GHOSTTY, TERMINAL }, stored = "Terminal", clients = "/dev/ttys004\n" })
jump("attached, none running, the first installed raised", "a:1", { installed = { GHOSTTY }, clients = "/dev/ttys001\n" })
jump("attached, the switch refused", "gone:9", { installed = { GHOSTTY }, running = { GHOSTTY }, clients = "/dev/ttys001\n", switchFails = true })
jump("a quote in the target", "it's:1", { installed = { GHOSTTY }, running = { GHOSTTY }, clients = "/dev/ttys001\n" })
jump("nothing attached, Ghostty opens it", "work:1", { installed = { GHOSTTY, TERMINAL } })
jump("nothing attached, Terminal opens it", 'say "hi":2', { installed = { TERMINAL } })
jump("nothing attached, iTerm opens it", "a\\b:1", { installed = { ITERM } })
jump("nothing attached, Alacritty opens it", "it's:3", { installed = { ALACRITTY } })
jump("nothing attached, WezTerm opens it", "w:0", { installed = { WEZTERM } })
jump("nothing attached, no terminal", "w:0", { installed = {} })

local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
    return string.format("%.17g", v)
  end
  if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
  if #v > 0 or next(v) == nil then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = encode(x) end
    return "[" .. table.concat(parts, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ": " .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "tmuxsessions.model",\n  "about": "The Tmux Sessions list, the read, the rows, the terminal and the jump, recorded from plugins/tmuxsessions by test/tmuxsessions-record.lua over a stand in tmux, docs/DESIGN-APP-TMUX.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
local f = assert(io.open(here .. "fixtures/tmuxsessions/model.json", "wb"))
f:write(doc)
f:close()
print("tmuxsessions, recorded " .. #cases .. " case(s)")
