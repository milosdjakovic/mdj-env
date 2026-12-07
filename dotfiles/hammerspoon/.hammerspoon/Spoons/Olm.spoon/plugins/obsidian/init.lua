--- === Obsidian ===
---
--- Searches the notes in every vault Obsidian knows about and opens the chosen one in
--- Obsidian. Typing filters by note name and folder through the shared search, a query
--- that matches nothing still offers to create a note with those words as its name, and a
--- trailing row hands the words to Obsidian's own search for the one thing a filename
--- match cannot do, finding words inside a note.
---
--- Vaults come from Obsidian's own registry file rather than from any list here, so a
--- vault opened in Obsidian tomorrow appears on its own. Notes come from reading the
--- vault directories directly, the way the Raycast extension does it, rather than from
--- asking Obsidian, so the list is fresh on every open and works while Obsidian is not
--- running. Opening goes through the obsidian url scheme with the vault id rather than
--- the vault name, since two vaults may share a name and the id cannot.
---
--- The vault's own excluded files setting is respected by ranking, a note under an
--- excluded prefix still appears, since hiding it entirely would make it unreachable
--- from here, but it is tier one, so it sorts after every other match and never crowds
--- out a real one.

local M = {}

local log = hs.logger.new("Obsidian", "info")

-- The pure half, step 7.9a of docs/PLAN-STANDALONE.md: the vaults, the notes, the rows and the URLs,
-- docs/DESIGN-APP-OBSIDIAN.md. This file keeps the reads, the walk, the recency instance and the
-- launch.
local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = assert(loadfile(here .. "model.lua"))()

-- The one concretion this plugin owns. The manifest declares the same id as the tool
-- locator, so the two must agree and a rename fails visibly in both places.
local BUNDLE = "md.obsidian"

-- Obsidian's own vault registry. The path is fixed by Obsidian itself on macOS, keyed
-- off the home directory rather than written absolute.
local REGISTRY = os.getenv("HOME") .. "/Library/Application Support/obsidian/obsidian.json"

-- How long a scan stays fresh, in seconds. A rescan walks every vault directory, which
-- costs a few milliseconds per thousand notes, so once per present is affordable and
-- keeps a note created seconds ago visible, the staleness both Alfred integrations
-- accept and this one does not have to.
local RESCAN_AFTER = 30

-- Injected via configure.
local recency = nil          -- shared lift to front instance, notes opened here lead
local stagePresent = nil     -- the door from the launcher row to the shared stage
local redrawPresented = nil  -- repaint the staged list when a rescan lands
local redraw = nil           -- repaint a launcher hosted list when a rescan lands

-- Owned state.
local vaults = nil        -- { { id, path, name, ignore }, ... } from the registry read
local notes = nil         -- flat list over every vault, rebuilt when the scan goes stale
local scannedAt = 0
local resting = nil       -- the note rows in resting order, built once per scan and pick
local launchTimer = nil   -- held so a deferred url outlives the function that made it
local rescanTimer = nil   -- held for the same reason, the deferred rescan behind a present
local warmTimer = nil     -- the one scan configure schedules so the first open is warm

-- The registry read, and each vault's own settings, handed to the model, which keeps the vaults
-- whose folder exists, in a stable order. Obsidian only lists vaults opened at least once, which is
-- the honest set.
local function readVaults()
  local reg = hs.json.read(REGISTRY)
  local apps, dirs = {}, {}
  if type(reg) == "table" and type(reg.vaults) == "table" then
    for _, v in pairs(reg.vaults) do
      if type(v) == "table" and type(v.path) == "string" and hs.fs.attributes(v.path, "mode") == "directory" then
        dirs[v.path] = true
        apps[v.path] = hs.json.read(v.path .. "/.obsidian/app.json")
      end
    end
  end
  return model.vaults(reg, apps, dirs)
end

-- One vault's notes, walked directly off disk. Dot entries are skipped, which covers
-- .obsidian and .trash both, and only markdown counts as a note. The walk reads
-- directory metadata alone, never a file's contents, so it cannot make iCloud download
-- an evicted note.
local function scanVault(vault, out)
  local function walk(dir, rel)
    local ok, iter, dirObj = pcall(hs.fs.dir, dir)
    if not ok then return end
    for entry in iter, dirObj do
      if entry ~= "." and entry ~= ".." and model.walks(entry) then
        local full = dir .. "/" .. entry
        local childRel = rel == "" and entry or (rel .. "/" .. entry)
        if hs.fs.attributes(full, "mode") == "directory" then
          walk(full, childRel)
        else
          local n = model.note(vault, childRel, hs.fs.attributes(full, "modification") or 0)
          if n then out[#out + 1] = n end
        end
      end
    end
  end
  walk(vault.path, "")
end

-- The scan itself, always a full rebuild. Around 120 milliseconds warm for this vault,
-- measured live, which is why nothing on the open path calls it directly.
local function rescan()
  vaults = readVaults()
  notes = {}
  for _, v in ipairs(vaults) do scanVault(v, notes) end
  scannedAt = hs.timer.secondsSinceEpoch()
  -- The rows were built from the list this scan just replaced, so they go with it.
  resting = nil
  log.f("scanned %d notes across %d vaults", #notes, #vaults)
end

-- The blocking form, only for a list that has never been built at all, the one case
-- where showing nothing would be worse than a beat of lag.
local function ensureScanned()
  if notes == nil then rescan() end
end

-- The open path's form. The list that is up, or about to be, shows the previous scan,
-- and a stale one is rebuilt a beat later with the landed result repainted onto
-- whichever surface is showing the rows, the stage or a launcher hosted scope. The
-- highlight is not reset, since the order rarely moves and the hand it would jump out
-- from under is the person's.
local function refreshSoon()
  local now = hs.timer.secondsSinceEpoch()
  if notes and (now - scannedAt) < RESCAN_AFTER then return end
  if rescanTimer then return end
  rescanTimer = hs.timer.doAfter(0.05, function()
    rescanTimer = nil
    rescan()
    if redrawPresented then redrawPresented("obsidian", false) end
    if redraw then redraw() end
  end)
end

-- The note rows in resting order, every note, for the shared search to filter and rank, built
-- once per scan and again after a pick, since the supplier hands every note over on every
-- keystroke and nothing else moves the order. The model orders them and words them, the remembered
-- notes handed in as their places, docs/DESIGN-APP-OBSIDIAN.md.
local function restingRows()
  if resting then return resting end
  local ranks = {}
  if recency then
    for _, n in ipairs(notes) do
      local key = model.keyOf(n)
      ranks[key] = recency.rankOf(key)
    end
  end
  resting = model.resting(notes, ranks, #vaults)
  return resting
end

function M.rows(query)
  ensureScanned()
  refreshSoon()
  return model.rows(query, (vaults and #vaults > 0) and restingRows() or {}, vaults)
end

-- Delivering a url to Obsidian. When the application is already running the url goes
-- straight out. When it is not, the url alone can leave Obsidian open with no vault,
-- a documented defect the Alfred integrations work around the same way, so the
-- application is launched first and the url follows once it has had time to come up.
local function fire(url)
  if hs.application.get(BUNDLE) then
    hs.urlevent.openURL(url)
    return
  end
  hs.application.launchOrFocusByBundleID(BUNDLE)
  launchTimer = hs.timer.doAfter(2, function()
    launchTimer = nil
    hs.urlevent.openURL(url)
  end)
end

function M.select(choice)
  if not choice or not choice.item then return end
  local it = choice.item
  if it.open and recency then
    recency.touch(it.open.key)
    -- The pick moved the remembered order, so the resting rows are built again.
    resting = nil
  end
  local url = model.url(it, vaults)
  if url then fire(url) end
end

function M.placeholder()
  return model.PLACEHOLDER
end

function M.onPresent()
  refreshSoon()
end

function M.show()
  if stagePresent then stagePresent("obsidian") end
end

-- A colon method deliberately, and the colon is load bearing. The wiring layer's default
-- call for configure is a method call, so a plain dot function here receives the module
-- table where opts belongs and every grant lands one argument to the right and is lost,
-- silently, which is the identical argument shift the authoring guide warns presentation
-- members about. This plugin shipped that defect for a day, every grant reading false
-- while the wiring report said no problems.
function M:configure(opts)
  opts = opts or {}
  if opts.recency ~= nil then recency = opts.recency end
  if opts.stagePresent ~= nil then stagePresent = opts.stagePresent end
  if opts.redrawPresented ~= nil then redrawPresented = opts.redrawPresented end
  if opts.redraw ~= nil then redraw = opts.redraw end
  -- One scan shortly after load, once the reload has settled, so the first human open
  -- of the session already has a list and pays nothing. Without it the first open
  -- inside the first few seconds falls back to the blocking scan, which still works.
  warmTimer = hs.timer.doAfter(3, function()
    warmTimer = nil
    ensureScanned()
  end)
  return M
end

return M
