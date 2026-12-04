-- Unit case for plugins/clipboard/manager/store.lua reading history.json again once it moved under
-- it, docs/DESIGN-APP-CLIPBOARD.md. Olm.app writes the same file, Delete and Manage History in its own
-- list first and every copy once it serves the clipboard, and a store that kept its first read would
-- write that stale copy back on its next change, undoing what the app did. The store runs over a
-- scratch directory with no media layer, and the other writer is this file writing the JSON itself,
-- atomically as the app does. The runner reaches this file with a dofile call carrying an absolute
-- path, so it locates itself through debug.getinfo and loads by path.

local source = debug.getinfo(1, "S").source
local herePath = source:match("^@(.*)$") or source
local caseDir = herePath:match("^(.*)/[^/]+$")
local manager = caseDir .. "/../../Spoons/Olm.spoon/plugins/clipboard/manager/"

local function check(description, ok, detail)
  if ok then
    print("PASS " .. description)
  elseif detail then
    print("FAIL " .. description .. ", " .. detail)
  else
    print("FAIL " .. description)
  end
end

local util = assert(loadfile(manager .. "util.lua"))()
local store = assert(loadfile(manager .. "store.lua"))()

local dir = os.tmpname()
os.remove(dir)
hs.fs.mkdir(dir)
local path = dir .. "/history.json"

store.configure({ util = util, accepts = { text = true, url = true }, storePath = path, dataDir = dir })

local function text(s, ts)
  local e = util.model.textEntry(s, ts)
  e._key = util.model.key(e)
  return e
end

-- The other writer, a temporary file renamed over the history, as Olm.app's atomic write leaves it.
local function writeOther(items, schema)
  local tmp = path .. ".other"
  hs.json.write({ schema = schema or 2, items = items }, tmp, true, true)
  os.rename(tmp, path)
end

local function titles()
  local t = {}
  for _, e in ipairs(store.all()) do t[#t + 1] = e.text end
  return table.concat(t, ",")
end

check("no file starts empty", #store.load() == 0)
store.add(text("one", 100))
store.add(text("two", 101))
check("adds are written", titles() == "two,one", titles())

-- The app deletes "one" and adds "three", within the same second, so only the inode tells.
writeOther({ text("three", 102), text("two", 101) })
check("a write by the other side is seen", titles() == "three,two", titles())

-- A change here now lands on top of what the other side wrote.
store.add(text("four", 103))
local back = hs.json.read(path)
local names = {}
for _, e in ipairs(back.items or {}) do names[#names + 1] = e.text end
check("a change here keeps what the other side did", table.concat(names, ",") == "four,three,two",
  table.concat(names, ","))
check("its own write reads back as itself", titles() == "four,three,two", titles())

-- An entry held from before the other side's write is still found to delete.
local held = store.all()[2]
writeOther({ text("four", 103), text("three", 102), text("two", 101) })
store.removeEntry(held)
check("an entry read before the file moved is still deleted", titles() == "four,two", titles())

-- A file of another schema is moved aside, never reset and written over. A file that will not parse
-- takes the same path, and is left out here only because hs.json.read writes an error line to the
-- console for it, which the console gate would read as a failure.
writeOther({ text("old", 1) }, 1)
check("a file of another schema starts empty", #store.load() == 0)
local aside = nil
for name in hs.fs.dir(dir) do
  if name:match("^history%.json%.corrupt%.") then aside = dir .. "/" .. name end
end
check("and is moved aside", aside ~= nil and hs.fs.attributes(path) == nil)
if aside then
  local kept = hs.json.read(aside)
  check("with what it held", kept and kept.items and kept.items[1] and kept.items[1].text == "old")
  os.remove(aside)
end
store.add(text("fresh", 200))
check("and a fresh file is written beside it", titles() == "fresh", titles())

os.remove(path)
os.remove(dir)
