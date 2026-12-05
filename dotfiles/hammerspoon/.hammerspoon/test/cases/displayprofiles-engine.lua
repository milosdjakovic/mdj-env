-- Unit case for plugins/displayprofiles' engine and store, the parts step 7.1 of
-- docs/PLAN-STANDALONE.md changed, docs/DESIGN-APP-DISPLAY-PROFILES.md. The engine stands aside while
-- Olm.app serves the tool, forgetting what it applied so taking over again applies whatever matches,
-- and a failed displayplacer run is forgotten too, so the next change tries again. The store refuses
-- to write over a file it cannot read, the only copy of every captured profile. hs.execute is swapped
-- for a stand-in for the run and put back however it ends, so nothing touches the displays. The runner
-- reaches this file with a dofile call carrying an absolute path, so it locates itself by path.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local plugin = caseDir .. "/../../Spoons/Olm.spoon/plugins/displayprofiles/"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  elseif detail then
    print("FAIL " .. description .. ", " .. detail)
  else
    print("FAIL " .. description)
  end
end

local engine = assert(loadfile(plugin .. "engine.lua"))()
local store = assert(loadfile(plugin .. "store.lua"))()

-- The stand-in Mac: one display attached, every other command recorded and answered as told.
local runs, failing = {}, false
local LIST = "Persistent screen id: P1\nSerial screen id: s1\n\ndisplayplacer \"id:P1 res:1x1 origin:(0,0)\"\n"
local realExecute = hs.execute
hs.execute = function(command)
  if command:match('" list$') then return LIST, true, "exit", 0 end
  runs[#runs + 1] = command
  if failing then return "", nil, "exit", 1 end
  return "", true, "exit", 0
end

local ok, err = pcall(function()
  local serving = false
  engine:configure({
    binary = "tools/bin/displayplacer",
    profiles = { { name = "Desk", command = 'displayplacer "id:P1 res:1x1 origin:(0,0)"' } },
    standAside = function() return serving end,
  })

  engine:reconcile()
  check("the matching profile is applied", #runs == 1 and engine._lastApplied ~= nil, tostring(#runs))
  engine:reconcile()
  check("and not again on the next change", #runs == 1)

  failing = true
  engine:reconcile(true)
  check("a failed run is forgotten", #runs == 2 and engine._lastApplied == nil)
  failing = false
  engine:reconcile()
  check("so the next change tries again", #runs == 3 and engine._lastApplied ~= nil)

  serving = true
  engine:reconcile(true)
  check("nothing runs while Olm.app serves the tool, forced or not", #runs == 3)
  check("and what was applied is forgotten", engine._lastApplied == nil)
  serving = false
  engine:reconcile()
  check("taking over again applies what matches", #runs == 4)
end)
hs.execute = realExecute
check("the engine case ran to its end", ok, tostring(err))

-- The store over a scratch file that does not read.
local dir = os.tmpname()
os.remove(dir)
hs.fs.mkdir(dir)
local path = dir .. "/displayProfiles.json"
local f = io.open(path, "w")
f:write("{ not json")
f:close()
local s = store.new({ path = path, host = "ThisMac" })
local added, why = s:add("Desk", 'displayplacer "id:P1"')
f = io.open(path, "r")
local after = f:read("a")
f:close()
check("an unreadable file is not written over", added == false and after == "{ not json", tostring(why))
check("and the refusal says why", type(why) == "string" and why:find("could not be read") ~= nil, tostring(why))
check("it lists nothing rather than failing", #s:list() == 0)
os.remove(path)
os.remove(dir)
