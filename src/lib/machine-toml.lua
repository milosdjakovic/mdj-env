-- Turns one of a machine's Lua files of rule 9 of the root AGENTS.md into the TOML Olm reads from
-- ~/.config/olm/machine/, for src/setup-hammerspoon-apps.sh --capture on a machine whose files are
-- still Lua. Run as `lua machine-toml.lua apps|displays FILE`, it prints the TOML and exits nonzero
-- on a file that does not load or holds something other than the shape below, naming what.
--
--   apps      keys, a chord to an action, and apps, a name to a bundle id, both strings to strings
--   displays  profiles, a list of { name, command }, both strings
--
-- The comments of the Lua file are not carried, since a converter carries values. The header it
-- writes says where the file came from, and a person reads the result before committing it.

local kind, path = arg[1], arg[2]
local function fail(message)
  io.stderr:write("machine-toml.lua: " .. message .. "\n")
  os.exit(1)
end
if (kind ~= "apps" and kind ~= "displays") or not path then
  fail("usage: lua machine-toml.lua apps|displays FILE")
end

local chunk, loadError = loadfile(path)
if not chunk then fail(loadError) end
local ok, value = pcall(chunk)
if not ok then fail(path .. " fails as it runs, " .. tostring(value)) end
if type(value) ~= "table" then fail(path .. " does not return a table") end

-- A TOML basic string, escaping what the subset's reader unescapes.
local function quote(s)
  return '"' .. s:gsub('[\\"]', "\\%0"):gsub("\n", "\\n"):gsub("\t", "\\t") .. '"'
end
local function key(s) return s:match("^[%w_-]+$") and s or quote(s) end

local function sortedStrings(t, label)
  if t == nil then return {} end
  if type(t) ~= "table" then fail(path .. " " .. label .. " is not a table") end
  local names = {}
  for k, v in pairs(t) do
    if type(k) ~= "string" or type(v) ~= "string" then
      fail(path .. " " .. label .. " holds " .. tostring(k) .. ", which is not a string naming a string")
    end
    names[#names + 1] = k
  end
  table.sort(names)
  return names
end

local out = { "# Converted from " .. path:match("[^/]*$") .. " by src/setup-hammerspoon-apps.sh --capture." }
if kind == "apps" then
  for _, section in ipairs({ "keys", "apps" }) do
    out[#out + 1] = ""
    out[#out + 1] = "[" .. section .. "]"
    local t = value[section]
    for _, name in ipairs(sortedStrings(t, section)) do
      out[#out + 1] = key(name) .. " = " .. quote(t[name])
    end
  end
else
  local profiles = value.profiles or {}
  if type(profiles) ~= "table" then fail(path .. " profiles is not a list") end
  if #profiles == 0 then
    out[#out + 1] = ""
    out[#out + 1] = "profiles = []"
  end
  for i, profile in ipairs(profiles) do
    if type(profile) ~= "table" or type(profile.name) ~= "string" or type(profile.command) ~= "string" then
      fail(path .. " profile " .. i .. " is not { name, command } of two strings")
    end
    out[#out + 1] = ""
    out[#out + 1] = "[[profiles]]"
    out[#out + 1] = "name = " .. quote(profile.name)
    out[#out + 1] = "command = " .. quote(profile.command)
  end
end
print(table.concat(out, "\n"))
