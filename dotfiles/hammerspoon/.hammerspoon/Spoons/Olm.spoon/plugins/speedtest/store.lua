--- === Speedtest.store ===
---
--- The history, the network names a person has given, and the run settings, all in one JSON
--- file under the olm data root. Durable rather than cached, because a run cannot be
--- recreated once its moment has passed, so deleting this file loses something real.
---
--- Nothing here expires by age, deliberately. A run from months ago is the most useful
--- record in the file the day something changes, since it is the only evidence of what this
--- network used to do. The bound is a count per network instead, which caps the file without
--- ever throwing away the one thing that makes a trend worth having.
---
--- The cap is per network rather than overall for the same reason the trend is per network.
--- One busy week on a hotel connection must not push a year of home readings out of the file.
---
--- State is read once and held, since every read here happens while a list is on screen and
--- rereading a file per keystroke would be the one expensive thing in an otherwise instant
--- list. Every write goes straight to disk, since a run is worth losing nothing over.

local storePath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(storePath .. "model.lua"))()

local M = {}

local cfg = {}
local state = nil

-- What a settings page starts from, and every rule below that is arithmetic over the file, are the
-- model's, plugins/speedtest/model.lua, where the reasons for the defaults are kept.
local DEFAULTS = model.DEFAULTS
M.DEFAULTS = DEFAULTS

local function log(message)
  if cfg.log and cfg.log.e then cfg.log.e(message) end
end

local function dir()
  return cfg.storage.dataDir("speedtest")
end

local function path()
  return dir() .. "/history.json"
end

-- An empty table encodes as an empty JSON object and decodes back as an empty table, so the
-- three slots survive a round trip whether or not anything has been written into them yet.
local function blank()
  return { runs = {}, names = {}, settings = {} }
end

local function load()
  if state then return state end
  state = blank()
  local file = io.open(path(), "r")
  if not file then return state end
  local raw = file:read("a")
  file:close()
  local ok, decoded = pcall(hs.json.decode, raw)
  if not ok or type(decoded) ~= "table" then
    -- A file this cannot read is left exactly where it is rather than overwritten, so a
    -- person still has whatever is in it. The next write replaces it, which is the only
    -- honest outcome once the contents cannot be understood.
    log("Speedtest could not read its history file, starting from nothing")
    return state
  end
  state.runs = type(decoded.runs) == "table" and decoded.runs or {}
  state.names = type(decoded.names) == "table" and decoded.names or {}
  state.settings = type(decoded.settings) == "table" and decoded.settings or {}
  return state
end

local function save()
  local current = load()
  cfg.storage.ensure(dir())
  local encoded = hs.json.encode(current, true)
  local file = io.open(path(), "w")
  if not file then
    log("Speedtest could not write its history file at " .. path())
    return false
  end
  file:write(encoded)
  file:close()
  return true
end

--- store.configure(opts)
--- opts.storage  lib/storage.lua itself, for the one data directory this plugin owns.
--- opts.log      the shared logger, used only for a disk failure a person would otherwise
---               never learn about.
function M.configure(opts)
  for k, v in pairs(opts or {}) do cfg[k] = v end
  state = nil
  return M
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

--- store.settings() -> the run settings, every key present, defaults filled in.
function M.settings()
  return model.settings(load().settings)
end

--- store.setSetting(key, value) - write one setting, ignoring a key this does not own.
function M.setSetting(key, value)
  if not model.ownsSetting(key) then return false end
  load().settings[key] = value
  return save()
end

--------------------------------------------------------------------------------
-- Names
--------------------------------------------------------------------------------

--- store.nameOf(netId) -> the name a person gave this network, or nil.
function M.nameOf(netId)
  return model.nameOf(load().names, netId)
end

--- store.setName(netId, name) - name a network, or clear the name when handed nothing.
function M.setName(netId, name)
  if not netId then return false end
  if type(name) ~= "string" or name:match("%S") == nil then
    load().names[netId] = nil
  else
    load().names[netId] = name
  end
  return save()
end

--- store.label(netId, fallback) -> what to call a network on screen.
--- A name the person gave wins over everything, since they chose it against exactly this
--- identity. The fallback is whatever the caller already knows, the live label for the
--- network in use and the stored snapshot for one that is not.
function M.label(netId, fallback)
  return model.label(load().names, netId, fallback)
end

--- store.names() -> every name a person gave, by network id.
function M.names()
  return load().names
end

--- store.runs() -> every run kept, in the file's order.
function M.runs()
  return load().runs
end

--------------------------------------------------------------------------------
-- Runs
--------------------------------------------------------------------------------

--- store.add(record) - keep a finished run, newest first, capped per network.
function M.add(record)
  if type(record) ~= "table" or not record.net then return false end
  load().runs = model.add(load().runs, record, M.settings().cap)
  return save()
end

--- store.forNetwork(netId) -> that network's runs, newest first.
function M.forNetwork(netId)
  return model.forNetwork(load().runs, netId)
end

--- store.byId(at) -> one run by its timestamp, which is its identity, since only one run is taken at
--- a time and each takes many seconds.
function M.byId(at)
  return model.byId(load().runs, at)
end

--- store.networks() -> every network with runs, newest activity first.
function M.networks()
  return model.networks(load().runs)
end

--- store.clear(netId) - forget one network's runs, or every run when handed nothing. A name a person
--- gave is left alone either way.
function M.clear(netId)
  load().runs = model.clear(load().runs, netId)
  return save()
end

return M
