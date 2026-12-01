-- Unit case for plugins/workspaces/store.lua reading the layouts file again once it moved under it,
-- docs/DESIGN-APP-WORKSPACES.md. Olm Settings renames and deletes layouts in the same file, and a
-- store that kept its first read for the whole load would write that stale copy back on its next
-- change, undoing what Settings did. The store runs over a scratch directory through a fake storage,
-- and the other writer is this file writing the JSON itself. The runner reaches this file with a
-- dofile call carrying an absolute path, so it locates itself through debug.getinfo and loads by path.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local olm = caseDir .. "/../../Spoons/Olm.spoon/"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  elseif detail then
    print("FAIL " .. description .. ", " .. detail)
  else
    print("FAIL " .. description)
  end
end

local store = assert(loadfile(olm .. "plugins/workspaces/store.lua"))()

local dir = os.tmpname()
os.remove(dir)
hs.fs.mkdir(dir)
local path = dir .. "/layouts.json"
local storage = {
  dataDir = function() return dir end,
  ensure = function() end,
}

local function layout(id, name)
  return { id = id, name = name, taken = "2026-12-01 17:00", topology = { internal = true, externals = 0 }, apps = {} }
end

hs.json.write({ version = 2, layouts = { layout("a", "Desk"), layout("b", "Dev") } }, path, true, true)

local s = store.new({ storage = storage, dir = "workspaces", file = "layouts.json" })
check("the store reads the file", s:get("a") and s:get("a").name == "Desk")

-- Another writer renames a layout and deletes the other, a second later so the time moves too.
hs.timer.usleep(1100000)
hs.json.write({ version = 2, layouts = { layout("a", "Couch") } }, path, true, true)

check("a rename written by another reader is seen", s:get("a") and s:get("a").name == "Couch",
  tostring(s:get("a") and s:get("a").name))
check("a delete written by another reader is seen", s:get("b") == nil)

-- A change here now writes on top of what the other writer left, not over it.
local ok = s:rename("a", "Sofa")
s:flush()
local back = hs.json.read(path)
local names = {}
for _, l in ipairs(back.layouts or {}) do names[#names + 1] = l.name end
check("a change here keeps what the other writer did", ok and table.concat(names, ",") == "Sofa",
  table.concat(names, ","))

-- A write of its own is not mistaken for another writer's.
check("its own write reads back as itself", s:get("a").name == "Sofa")

os.remove(path)
os.remove(dir)
