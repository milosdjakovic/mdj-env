-- Olm's config, read from ~/.config/olm, docs/DESIGN-APP-CONFIG.md, step 8.2 of
-- docs/PLAN-STANDALONE.md. The files are TOML in the subset lib/toml.lua reads, the same files
-- Olm.app reads through OlmConfig, and this module turns them into exactly the table Hammerspoon's
-- init.lua hands spoon.Olm:start, so nothing past it learns the files moved.
--
-- The files hold data alone. What the Lua config used to work out in its own files lives here:
-- this machine's app keys laid under keymap.toml's, its bundle ids laid over apps.toml, the paths of
-- the themes, the typography and the icons found beside settings.toml, and each plugin handed the
-- files it reads. test/config.sh holds the result to test/config.golden, which the Lua config wrote.
--
-- This machine's files are machine/apps.toml, machine/displays.toml and machine/pieces.toml in the
-- config folder, written by src/setup-hammerspoon-apps.sh. A machine whose setup still writes the
-- Lua copies beside Hammerspoon's init.lua is read from those, docs/DESIGN-APP-CONFIG.md.
--
-- Pure Lua with no hs, so it loads in plain Lua for the golden.

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"
local toml = assert(loadfile(here .. "toml.lua"))()

local M = {}

local function exists(path)
  local f = io.open(path, "rb")
  if f then f:close() return true end
  return false
end

local function tableOr(v) return type(v) == "table" and v or {} end

--- M.read(path, say) -> table, the file read, or {} when it is missing or does not read, said once.
function M.read(path, say)
  if not exists(path) then
    say("Olm config, no " .. path .. ", so Olm runs on what it ships for it")
    return {}
  end
  local ok, value = pcall(toml.read, path)
  if not ok then
    say("Olm config, " .. tostring(value) .. ", so the file is read as empty and Olm runs on what it ships for it")
    return {}
  end
  return value
end

-- One of this machine's three files, the TOML in machineDir or else the Lua copy in legacyDir,
-- noting in `from` which one was read.
local function machineFile(kind, opts, say, from)
  local path = opts.machineDir .. "/" .. kind .. ".toml"
  if exists(path) then from[#from + 1] = kind .. ".toml"; return M.read(path, say) end
  if opts.legacyMachineDir then
    local lua = opts.legacyMachineDir .. "/machine-" .. kind .. ".lua"
    local chunk, loadError = loadfile(lua)
    if chunk then
      local ok, value = pcall(chunk)
      if ok and type(value) == "table" then from[#from + 1] = "machine-" .. kind .. ".lua"; return value end
      say("Olm config, " .. lua .. " does not return a table, so none, " .. tostring(value))
      return {}
    end
    if loadError and not loadError:match("No such file") then
      say("Olm config, " .. lua .. " does not load, so none, " .. loadError)
      return {}
    end
  end
  say("Olm config, no " .. path .. ", so none, src/setup-hammerspoon-apps.sh writes it")
  return {}
end

-- Sets a value at a dotted path inside a table, making each table on the way.
local function setPath(t, path, value)
  local parts = {}
  for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
  for i = 1, #parts - 1 do
    t[parts[i]] = tableOr(t[parts[i]])
    t = t[parts[i]]
  end
  t[parts[#parts]] = value
end

--- M.load(opts) -> the table init.lua hands spoon.Olm:start.
---   opts.dir               the config folder, ~/.config/olm
---   opts.machineDir        this machine's files, opts.dir .. "/machine" unless given
---   opts.legacyMachineDir  where the Lua copies sit while setup still writes them, or nil
---   opts.say               a function taking one console line, print unless given
function M.load(opts)
  opts = opts or {}
  local dir = assert(opts.dir, "Olm config, no folder given")
  opts.machineDir = opts.machineDir or (dir .. "/machine")
  local say = opts.say or print
  local function file(name) return M.read(dir .. "/" .. name .. ".toml", say) end

  local settings = file("settings")
  local keymapFile = file("keymap")
  local pluginsFile = file("plugins")

  local from = {}
  local machine = {
    apps = machineFile("apps", opts, say, from),
    displays = machineFile("displays", opts, say, from),
    pieces = machineFile("pieces", opts, say, from),
  }
  say("Olm config, read from " .. dir .. ", this machine's from " .. (#from > 0 and table.concat(from, ", ") or "nothing"))

  -- The paths beside settings.toml, which the Lua config worked out from its own file's place.
  settings.paths = tableOr(settings.paths)
  settings.paths.themes = dir .. "/themes"
  settings.paths.typography = dir .. "/typography.toml"
  settings.paths.icons = dir .. "/icons.toml"
  settings.chooser = tableOr(settings.chooser)

  -- The keymap, this machine's app keys under a chord the file writes for every machine.
  local keymap = {
    keys = tableOr(keymapFile.keys),
    leaders = tableOr(keymapFile.leaders),
    roles = tableOr(keymapFile.roles),
    aliases = tableOr(keymapFile.aliases),
    lists = tableOr(keymapFile.lists),
    -- Each side's own section, read by that side alone through lib/keymap.lua's forSide, kept as
    -- written so a section that is not a table is a problem line there, docs/DESIGN-APP-KEYMAP.md.
    hammerspoon = keymapFile.hammerspoon,
    app = keymapFile.app,
  }
  for chord, action in pairs(tableOr(machine.apps.keys)) do
    if keymap.keys[chord] == nil then keymap.keys[chord] = action end
  end

  -- The app catalog, apps.toml with this machine's ids laid over it.
  local apps = {}
  for name, id in pairs(file("apps")) do apps[name] = id end
  for name, id in pairs(tableOr(machine.apps.apps)) do apps[name] = id end

  -- What a plugin's entry in plugins.toml names under from and merge, read from the other files.
  -- A path's first part is a file of this folder, settings and apps as worked out above, or
  -- machine and one of this machine's three files, and the rest walks into it.
  local files = { settings = settings, apps = apps, machine = machine }
  local function source(path, where)
    local first, rest = path:match("^([%w_%-]+)%.?(.*)$")
    if not first then
      say("Olm config, plugins.toml " .. where .. " names " .. path .. ", which is not a path")
      return nil
    end
    if files[first] == nil then files[first] = file(first) end
    local v = files[first]
    for part in rest:gmatch("[^.]+") do
      if type(v) ~= "table" then v = nil break end
      v = v[part]
    end
    if v == nil then say("Olm config, plugins.toml " .. where .. " names " .. path .. ", which is not there") end
    return v
  end

  local plugins = {}
  for name, entry in pairs(pluginsFile) do
    if type(entry) == "table" and (entry.from ~= nil or entry.merge ~= nil) then
      local wired = {}
      for k, v in pairs(entry) do if k ~= "from" and k ~= "merge" then wired[k] = v end end
      wired.data = tableOr(wired.data)
      for _, path in ipairs(tableOr(entry.merge)) do
        for k, v in pairs(tableOr(source(path, name .. ".merge"))) do wired.data[k] = v end
      end
      for key, path in pairs(tableOr(entry.from)) do
        setPath(wired.data, key, source(path, name .. ".from." .. key))
      end
      entry = wired
    end
    plugins[name] = entry
  end

  return {
    shared = {},
    plugins = plugins,
    keymap = keymap,
    policy = {
      chord = { repeatTiming = settings.keyRepeat },
      surface = settings.surface,
      spacing = settings.spacing,
      motion = settings.motion,
      chooserProvider = settings.chooser.provider,
      chooserRowLimit = settings.chooser.rowLimit,
      cheatSheet = settings.cheatSheet,
      overlayDisplay = settings.overlayDisplay,
      storage = { cacheRoot = settings.paths.cacheRoot, olmRoot = settings.paths.olmRoot },
      -- The folder itself, where a plugin's store a person reads and commits sits, storePath.
      config = { dir = dir },
      themes = { dir = settings.paths.themes },
      typography = { file = settings.paths.typography },
      icons = { file = settings.paths.icons },
    },
  }
end

return M
