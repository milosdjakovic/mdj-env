-- Unit case for plugins/emoji/memory.lua, the pick memory's file, step 6.6b, docs/DESIGN-APP-EMOJI.md.
-- Olm.app's list will read and write the same recency.json, so a pick made there has to be seen here
-- and never written over by a stale copy. The memory runs over a scratch directory, the setting it
-- moves from is a table this file hands in, and the other writer is this file writing the JSON
-- itself, atomically as the app does. The runner reaches this file with a dofile call carrying an
-- absolute path, so it locates itself through debug.getinfo and loads by path.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local emoji = caseDir .. "/../../Spoons/Olm.spoon/plugins/emoji/"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  elseif detail then
    print("FAIL " .. description .. ", " .. detail)
  else
    print("FAIL " .. description)
  end
end

local memoryFile = assert(loadfile(emoji .. "memory.lua"))()
local model = assert(loadfile(emoji .. "model.lua"))()

local dir = os.tmpname()
os.remove(dir)
hs.fs.mkdir(dir)
local path = dir .. "/emoji/recency.json"
local lines = {}

local function make(seed, opts)
  opts = opts or {}
  local where = nil
  if not opts.noPath then where = function() return path end end
  return memoryFile.new({
    path = where,
    ensure = function(d) hs.fs.mkdir(d) end,
    seed = function() return seed end,
    keep = opts.keep,
    say = function(l) lines[#lines + 1] = l end,
  })
end

local function scores(mem)
  local out = {}
  for g, r in pairs(mem.g or {}) do out[#out + 1] = g .. "=" .. string.format("%.3f", r.v or 0) end
  table.sort(out)
  return table.concat(out, ",")
end

-- The setting moves into the file the first time no file is found.
local seed = { n = 2, g = { ["😀"] = { v = 1.9, k = 2 } } }
local m = make(seed)
local read = m:read()
check("the setting fills a missing file", scores(read) == "😀=1.900" and read.n == 2, scores(read))
local onDisk = hs.json.read(path)
check("and the file is written", onDisk and scores(onDisk) == "😀=1.900", onDisk and scores(onDisk) or "no file")
check("the move says so once", #lines == 1 and lines[1]:find("moved from the setting", 1, true) ~= nil, table.concat(lines, " | "))

-- A pick reads fresh, promotes and writes.
m:pick("😂", model.promote)
onDisk = hs.json.read(path)
check("a pick is written", onDisk.n == 3 and onDisk.g["😂"] ~= nil, scores(onDisk))

-- The other side writes atomically, within the same second, so only the inode tells.
local tmp = path .. ".other"
hs.json.write({ n = 7, g = { ["👍"] = { v = 3, k = 7 } } }, tmp, true, true)
os.rename(tmp, path)
read = m:read()
check("a write by the other side is seen", read.n == 7 and scores(read) == "👍=3.000", scores(read))
m:pick("👍", model.promote)
onDisk = hs.json.read(path)
check("a pick here lands on top of it", onDisk.n == 8 and scores(onDisk) == "👍=3.700", scores(onDisk))

-- A second memory over the same file reads what the first wrote, and leaves the setting alone.
local other = make({ n = 99, g = { ["🦖"] = { v = 5, k = 99 } } })
check("a file already there wins over the setting", scores(other:read()) == "👍=3.700", scores(other:read()))

-- A file that will not read is moved aside, never written over.
local f = io.open(path, "w")
f:write("{ not json")
f:close()
lines = {}
local bad = make(nil)
read = bad:read()
check("a bad file reads as a fresh memory", read.n == 0 and next(read.g) == nil, scores(read))
local aside = 0
for name in hs.fs.dir(dir .. "/emoji") do if name:find("^recency%.json%.corrupt%.") then aside = aside + 1 end end
check("and is moved aside", aside == 1 and hs.fs.attributes(path) == nil, "aside " .. aside)

-- An empty setting writes no file until the first pick.
os.remove(path)
local empty = make({ n = 0, g = {} })
empty:read()
check("an empty setting writes no file", hs.fs.attributes(path) == nil)
empty:pick("✅", model.promote)
check("the first pick writes it", hs.json.read(path) and hs.json.read(path).g["✅"] ~= nil)

-- Without a path the memory stays in the setting.
local kept
local nopath = make({ n = 1, g = { ["€"] = { v = 1, k = 1 } } }, { noPath = true, keep = function(mm) kept = mm end })
check("no path reads the setting", scores(nopath:read()) == "€=1.000", scores(nopath:read()))
nopath:pick("€", model.promote)
check("and writes back to it", kept and kept.n == 2 and scores(kept) == "€=1.900", kept and scores(kept) or "nothing kept")

-- Clean up the scratch directory.
for name in hs.fs.dir(dir .. "/emoji") do
  if name ~= "." and name ~= ".." then os.remove(dir .. "/emoji/" .. name) end
end
hs.fs.rmdir(dir .. "/emoji")
hs.fs.rmdir(dir)
