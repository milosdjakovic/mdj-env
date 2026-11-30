-- The resolved config, everything Hammerspoon's init.lua hands Olm, written one leaf a line, so
-- step 8.2 of docs/PLAN-STANDALONE.md can show the config read the same before and after its files
-- moved to TOML, docs/DESIGN-APP-CONFIG.md. What is written is the table init.lua passes to
-- spoon.Olm:start, so what is compared is exactly what Olm receives, the merges with this machine's
-- files and the paths worked out beside a file included. Four ways of reading it must agree.
--
--   lua        init.lua run with hs stubbed and no ~/.config/olm, the Lua files under config/
--   toml       lib/config.lua over dotfiles/olm/.config/olm, this machine's files as TOML
--   toml-lua   the same with this machine's files as the Lua copies setup wrote until 8.2
--   init       init.lua run with a home whose .config/olm is that folder, its TOML branch
--
-- This machine's files are the made up ones in test/config-machine/, never the real copies, so the
-- golden is the same on every machine. The folder a path sits in is written <config>. Two names the
-- Lua settings file exported and nothing read, overlayModes and chooserProviders, are left out, since
-- the TOML has no constants. test/config.sh compares every way with test/config.golden.
--
-- "$OLM_LUA" test/config-golden.lua lua|toml|toml-lua|init

local mode = (arg and arg[1]) or "lua"
local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local function real(path)
  local p = io.popen('cd "' .. path .. '" 2>/dev/null && pwd -P')
  local out = p:read("l")
  p:close()
  return out
end
local hsDir = real(here .. "../../..") .. "/"
local packageDir = real(here .. "../../../../../olm/.config/olm")
local machineDir = real(here .. "config-machine")
local prefixes = { hsDir .. "config/", packageDir .. "/" }

package.path = hsDir .. "?.lua;" .. package.path
package.preload["hs.ipc"] = function() return {} end

local function runInit(home)
  local captured
  hs = { configdir = machineDir, loadSpoon = function() end,
    fs = { attributes = function(path)
      local f = io.open(path, "rb")
      if f then f:close() return { mode = "file" } end
      return nil
    end } }
  spoon = { Olm = { lib = { config = assert(loadfile(here .. "../lib/config.lua"))() }, start = function(_, opts)
    captured = opts
    return { report = function() return "" end }
  end } }
  local realGetenv = os.getenv
  os.getenv = function(name) if name == "HOME" then return home end return realGetenv(name) end
  -- init.lua and the config print routine lines, which are not part of the config.
  local realPrint = print
  print = function() end
  local ok, why = pcall(assert(loadfile(hsDir .. "init.lua")))
  print = realPrint
  os.getenv = realGetenv
  assert(ok, why)
  assert(captured, "init.lua never called spoon.Olm:start")
  return captured
end

local captured
if mode == "lua" then
  captured = runInit("/nonexistent-home-for-the-config-golden")
elseif mode == "init" then
  local home = os.tmpname()
  os.remove(home)
  assert(os.execute('mkdir -p "' .. home .. '/.config" && ln -s "' .. packageDir .. '" "' .. home .. '/.config/olm"'))
  prefixes[#prefixes + 1] = home .. "/.config/olm/"
  local ok, value = pcall(runInit, home)
  os.execute('rm -rf "' .. home .. '"')
  assert(ok, value)
  captured = value
else
  local config = assert(loadfile(here .. "../lib/config.lua"))()
  captured = config.load({
    dir = packageDir,
    machineDir = mode == "toml" and (machineDir .. "/machine") or (machineDir .. "/no-such-folder"),
    legacyMachineDir = mode == "toml-lua" and machineDir or nil,
    say = function() end,
  })
end

local settings = (((captured.plugins or {}).windowmanager or {}).data or {}).settings
if settings then settings.overlayModes, settings.chooserProviders = nil, nil end

local lines = {}
local function scalar(v)
  local t = type(v)
  if t == "string" then
    -- The folder the config files sit in is written as <config>, so a path beside a file reads
    -- the same wherever that folder is.
    for _, prefix in ipairs(prefixes) do v = v:gsub(prefix:gsub("%p", "%%%0"), "<config>/") end
    return string.format("%q", v):gsub("\\\n", "\\n")
  end
  if t == "number" then
    if math.type(v) == "integer" then return string.format("%d", v) end
    -- The shortest form that reads back as the same number, so 0.15 is not 0.14999999999999999.
    local text = string.format("%.15g", v)
    if tonumber(text) ~= v then text = string.format("%.17g", v) end
    return text .. " (decimal)"
  end
  if t == "boolean" then return tostring(v) end
  error("a " .. t .. " in the config, which no file format can hold")
end

local function keyText(k)
  if type(k) == "number" then return "[" .. k .. "]" end
  if k:match("^[%a_][%w_]*$") then return "." .. k end
  return "[" .. string.format("%q", k) .. "]"
end

local function walk(path, v, seen)
  if type(v) ~= "table" then
    lines[#lines + 1] = path .. " = " .. scalar(v)
    return
  end
  if next(v) == nil then
    lines[#lines + 1] = path .. " = {}"
    return
  end
  -- A table reached twice, settings handed whole to the window manager, is written again in
  -- full, since that is what the plugin receives. Only a table inside itself is refused.
  if seen[v] then error(path .. " holds itself") end
  seen[v] = true
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    if type(a) ~= type(b) then return type(a) == "number" end
    return a < b
  end)
  for _, k in ipairs(keys) do walk(path .. keyText(k), v[k], seen) end
  seen[v] = nil
end

walk("start", captured, {})
for _, line in ipairs(lines) do io.write(line, "\n") end
