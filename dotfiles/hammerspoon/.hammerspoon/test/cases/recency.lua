-- Unit case for Olm.spoon/lib/recency.lua, the lift to front ordering
-- service every caller with a remembered order asks its own instance from.
-- The runner reaches this file with a dofile call carrying an absolute path,
-- so this file in turn locates itself the same way, through debug.getinfo,
-- and derives the module path from there. No absolute path is ever written
-- down here, and the module under test is only loaded, never edited.
--
-- Each check prints one line, PASS or FAIL followed by a plain description,
-- and the runner counts and reports from those lines alone, the same
-- convention cases/storage.lua and cases/match.lua already follow.
--
-- Every block below uses a scratch settings key of its own rather than a
-- real caller's key, and clears it both before and after its assertions with
-- hs.settings.clear, so no run touches real data and a failed run leaves
-- nothing behind for the next one to trip over.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local modulePath = caseDir .. "/../../Spoons/Olm.spoon/lib/recency.lua"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  else
    if detail then
      print("FAIL " .. description .. ", " .. detail)
    else
      print("FAIL " .. description)
    end
  end
end

local function freshModule()
  local chunk, err = loadfile(modulePath)
  if not chunk then
    error("could not load Olm.spoon/lib/recency.lua, " .. tostring(err))
  end
  return chunk()
end

-- A missing opts.settingsKey raises a readable error rather than failing
-- later inside hs.settings with a generic one, the same proof cases/storage.lua
-- already makes for a builder called before configure.
do
  local M = freshModule()
  local calledOk, err = pcall(function() return M.new({}) end)
  check(
    "M.new without opts.settingsKey raises a readable error",
    calledOk == false and type(err) == "string" and #err > 0,
    "pcall returned ok=" .. tostring(calledOk) .. " err=" .. tostring(err)
  )
end

-- Touching, leading, and moving rather than duplicating, on one instance and
-- one scratch key.
do
  local scratchKey = "Olm.test.recency.touch"
  hs.settings.clear(scratchKey)

  local M = freshModule()
  local r = M.new({ settingsKey = scratchKey })

  r.touch("alpha")
  check("a touched key leads the order", r.rankOf("alpha") == 1)

  r.touch("beta")
  check("a second touch of another key takes the front", r.rankOf("beta") == 1)
  check("the earlier key drops to second rather than being dropped", r.rankOf("alpha") == 2)

  r.touch("alpha")
  check("touching an existing key moves it to the front", r.rankOf("alpha") == 1)
  check("the moved key does not duplicate, the other key still sits second", r.rankOf("beta") == 2)

  check("rankOf answers nil for a key never touched", r.rankOf("gamma") == nil)

  hs.settings.clear(scratchKey)
end

-- order, remembered items leading in remembered order, the rest following
-- in arrival order, and two items sharing a key keeping their relative
-- order.
do
  local scratchKey = "Olm.test.recency.order"
  hs.settings.clear(scratchKey)

  local M = freshModule()
  local r = M.new({ settingsKey = scratchKey })

  r.touch("b")
  r.touch("a")
  -- The remembered order is now a, b, most recent first.

  local items = {
    { key = "c", label = "c1" },
    { key = "b", label = "b1" },
    { key = "d", label = "d1" },
    { key = "a", label = "a1" },
    { key = "b", label = "b2" },
  }
  local keyOf = function(item) return item.key end
  local ordered = r.order(items, keyOf)

  local labels = {}
  for _, item in ipairs(ordered) do labels[#labels + 1] = item.label end
  local gotLabels = table.concat(labels, ",")

  check(
    "order leads with remembered items in remembered order, leaves the rest in arrival order, and keeps a shared key's relative order",
    gotLabels == "a1,b1,b2,c1,d1",
    "got " .. gotLabels
  )

  hs.settings.clear(scratchKey)
end

-- A limit drops the oldest key past the cap.
do
  local scratchKey = "Olm.test.recency.limit"
  hs.settings.clear(scratchKey)

  local M = freshModule()
  local r = M.new({ settingsKey = scratchKey, limit = 2 })

  r.touch("one")
  r.touch("two")
  r.touch("three")

  check("a limit drops the oldest key past the cap", r.rankOf("one") == nil)
  check("the cap still keeps the newer keys in order", r.rankOf("two") == 2 and r.rankOf("three") == 1)

  hs.settings.clear(scratchKey)
end

-- A second instance created on the same settings key sees the persisted
-- order, since persistence is what lets a caller's order survive a reload.
do
  local scratchKey = "Olm.test.recency.persist"
  hs.settings.clear(scratchKey)

  local M = freshModule()
  local first = M.new({ settingsKey = scratchKey })
  first.touch("x")
  first.touch("y")

  local second = M.new({ settingsKey = scratchKey })
  check(
    "a second instance created on the same settings key sees the persisted order",
    second.rankOf("y") == 1 and second.rankOf("x") == 2
  )

  hs.settings.clear(scratchKey)
end

-- opts.file, step 6.8b, the order kept in a JSON file Olm.app shares. The setting written into a
-- missing file once and left in place, the file read again when another writer replaced it, a
-- file that will not read moved aside, and an empty setting writing no file until a touch.
do
  local scratchKey = "Olm.test.recency.file"
  hs.settings.set(scratchKey, { "b", "a" })
  local dir = os.tmpname()
  os.remove(dir)
  hs.fs.mkdir(dir)
  local path = dir .. "/sub/recency.json"
  local said = {}
  local function build()
    return freshModule().new({ settingsKey = scratchKey, file = function() return path end,
      ensure = function(d) hs.fs.mkdir(d) end, say = function(l) said[#said + 1] = l end })
  end
  local r = build()
  local ordered = r.order({ "a", "b", "c" }, function(x) return x end)
  check("a missing file takes the setting's order", table.concat(ordered, ",") == "b,a,c", table.concat(ordered, ","))
  local disk = hs.json.read(path)
  check("and writes it into the file", disk and table.concat(disk, ",") == "b,a")
  local kept = hs.settings.get(scratchKey)
  check("and leaves the setting in place", kept and table.concat(kept, ",") == "b,a")
  r.touch("c")
  disk = hs.json.read(path)
  check("a touch writes the file", disk and table.concat(disk, ",") == "c,b,a")
  kept = hs.settings.get(scratchKey)
  check("and not the setting", kept and table.concat(kept, ",") == "b,a")
  local tmp = path .. ".other"
  hs.json.write({ "a", "c" }, tmp, true, true)
  os.rename(tmp, path)
  ordered = r.order({ "a", "b", "c" }, function(x) return x end)
  check("and orders by it", table.concat(ordered, ",") == "a,c,b", table.concat(ordered, ","))
  r.touch("b")
  disk = hs.json.read(path)
  check("a touch builds on the other writer's order", disk and table.concat(disk, ",") == "b,a,c",
    disk and table.concat(disk, ","))
  local f = io.open(path, "w")
  f:write("{ not json")
  f:close()
  ordered = r.order({ "a", "b" }, function(x) return x end)
  local aside = 0
  for n in hs.fs.dir(dir .. "/sub") do if n:find("^recency%.json%.corrupt%.") then aside = aside + 1 end end
  check("a file that will not read is moved aside", aside == 1 and hs.fs.attributes(path) == nil and #said >= 2,
    "aside " .. aside)
  check("and the order starts afresh", table.concat(ordered, ",") == "a,b")
  local wrongShape = path
  hs.json.write({ x = 1 }, wrongShape, true, true)
  local r2 = build()
  r2.order({}, function(x) return x end)
  aside = 0
  for n in hs.fs.dir(dir .. "/sub") do if n:find("^recency%.json%.corrupt%.") then aside = aside + 1 end end
  check("a file of the wrong shape is moved aside too", aside >= 1 and hs.fs.attributes(path) == nil)
  hs.settings.clear(scratchKey)
  local r3 = build()
  r3.order({ "a" }, function(x) return x end)
  check("an empty setting writes no file", hs.fs.attributes(path) == nil)
  r3.touch("a")
  disk = hs.json.read(path)
  check("until the first touch", disk and disk[1] == "a")
  local nofile = freshModule().new({ settingsKey = scratchKey, file = function() return nil end })
  nofile.touch("z")
  kept = hs.settings.get(scratchKey)
  check("a file of nil keeps the order in the setting", kept and kept[1] == "z")
  hs.settings.clear(scratchKey)
  for n in hs.fs.dir(dir .. "/sub") do if n ~= "." and n ~= ".." then os.remove(dir .. "/sub/" .. n) end end
  hs.fs.rmdir(dir .. "/sub")
  hs.fs.rmdir(dir)
end
