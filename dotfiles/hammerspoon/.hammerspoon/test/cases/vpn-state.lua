-- Unit case for plugins/vpn/state.lua, the provider and the targets in a file, step 7.3b,
-- docs/DESIGN-APP-VPN.md. Olm.app's list will read and write the same state.json, so a choice made
-- there has to be seen here and never written over by a stale copy. The store runs over a scratch
-- directory, the settings it moves from are values this file hands in, and the other writer is this
-- file writing the JSON itself, atomically as the app does. The runner reaches this file with a
-- dofile call carrying an absolute path, so it locates itself through debug.getinfo.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local vpn = caseDir .. "/../../Spoons/Olm.spoon/plugins/vpn/"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  elseif detail then
    print("FAIL " .. description .. ", " .. detail)
  else
    print("FAIL " .. description)
  end
end

local stateFile = assert(loadfile(vpn .. "state.lua"))()
local model = assert(loadfile(vpn .. "model.lua"))()

local dir = os.tmpname()
os.remove(dir)
hs.fs.mkdir(dir)
local path = dir .. "/vpn/state.json"
local lines = {}

local function make(provider, targets, opts)
  opts = opts or {}
  local where = nil
  if not opts.noPath then where = function() return path end end
  return stateFile.new({
    model = model,
    path = where,
    ensure = function(d) hs.fs.mkdir(d) end,
    seed = function() return provider, targets end,
    keep = opts.keep,
    say = function(l) lines[#lines + 1] = l end,
  })
end

local function show(s)
  if not s then return "nil" end
  local out = { "provider=" .. tostring(s.provider) }
  local ids = {}
  for id in pairs(s.targets or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local t = s.targets[id]
    out[#out + 1] = id .. "=" .. tostring(t.countryCode) .. "/" .. tostring(t.cityCode) .. "/" .. tostring(t.label)
  end
  return table.concat(out, ",")
end

local got = { countryCode = "se", cityCode = "got", label = "Gothenburg, Sweden" }

-- The settings move into the file the first time no file is found.
local s = make("mullvad", { mullvad = got })
local read = s:read()
check("the settings fill a missing file", show(read) == "provider=mullvad,mullvad=se/got/Gothenburg, Sweden", show(read))
check("and the file is written", show(model.stateFrom(hs.json.read(path))) == show(read), show(model.stateFrom(hs.json.read(path))))
check("the move says so once", #lines == 1 and lines[1]:find("moved from the settings", 1, true) ~= nil, table.concat(lines, " | "))

-- A change reads fresh, changes and writes.
s:change(function(st) return model.rememberTarget(st, "ivpn", { countryCode = "nl", label = "Netherlands" }) end)
check("a remembered target is written", show(model.stateFrom(hs.json.read(path))):find("ivpn=nl/nil/Netherlands", 1, true) ~= nil,
  show(model.stateFrom(hs.json.read(path))))

-- The other side writes atomically, within the same second, so only the inode tells.
local tmp = path .. ".other"
hs.json.write({ provider = "ivpn", targets = { mullvad = { countryCode = "us", cityCode = "chi" } } }, tmp, true, true)
os.rename(tmp, path)
read = s:read()
check("a write by the other side is seen", show(read) == "provider=ivpn,mullvad=us/chi/nil", show(read))
s:change(function(st) return model.withProvider(st, "mullvad") end)
check("a change here lands on top of it", show(model.stateFrom(hs.json.read(path))) == "provider=mullvad,mullvad=us/chi/nil",
  show(model.stateFrom(hs.json.read(path))))
check("the stored target reads back", model.storedTarget(s:read(), "mullvad").cityCode == "chi")

-- A second store over the same file reads what the first wrote, and leaves the settings alone.
local other = make("ivpn", { ivpn = { countryCode = "de" } })
check("a file already there wins over the settings", show(other:read()) == "provider=mullvad,mullvad=us/chi/nil", show(other:read()))

-- A file that will not read is moved aside, never written over, and so is one of the wrong shape.
for _, body in ipairs({ "{ not json", '{ "provider": 7 }' }) do
  local f = io.open(path, "w")
  f:write(body)
  f:close()
  lines = {}
  local bad = make("mullvad", { mullvad = got })
  read = bad:read()
  check("a bad file reads as an empty state, " .. body, model.stateEmpty(read), show(read))
  local aside = 0
  for name in hs.fs.dir(dir .. "/vpn") do if name:find("^state%.json%.corrupt%.") then aside = aside + 1; os.remove(dir .. "/vpn/" .. name) end end
  check("and is moved aside, " .. body, aside == 1 and hs.fs.attributes(path) == nil, "aside " .. aside)
end

-- Empty settings write no file until the first choice.
os.remove(path)
local empty = make(nil, nil)
empty:read()
check("empty settings write no file", hs.fs.attributes(path) == nil)
empty:change(function(st) return model.withProvider(st, "ivpn") end)
check("the first choice writes it", show(model.stateFrom(hs.json.read(path))) == "provider=ivpn", show(model.stateFrom(hs.json.read(path))))

-- An empty targets table written by Lua as [] reads back as a state.
os.remove(path)
hs.json.write({ targets = {} }, path, true, true)
check("an empty targets list reads as a state", make(nil, nil):read() ~= nil and model.stateEmpty(make(nil, nil):read()))

-- Without a path the state stays in the settings.
local kept
local nopath = make("mullvad", { mullvad = got }, { noPath = true, keep = function(st) kept = st end })
check("no path reads the settings", show(nopath:read()) == "provider=mullvad,mullvad=se/got/Gothenburg, Sweden", show(nopath:read()))
nopath:change(function(st) return model.withProvider(st, "ivpn") end)
check("and writes back to them", kept and kept.provider == "ivpn" and kept.targets.mullvad.cityCode == "got", show(kept))

-- Clean up the scratch directory.
for name in hs.fs.dir(dir .. "/vpn") do
  if name ~= "." and name ~= ".." then os.remove(dir .. "/vpn/" .. name) end
end
hs.fs.rmdir(dir .. "/vpn")
hs.fs.rmdir(dir)
