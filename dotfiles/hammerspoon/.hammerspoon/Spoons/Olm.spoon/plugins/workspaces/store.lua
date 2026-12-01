--- === Workspaces.store ===
---
--- The layouts a person took, one JSON file this plugin alone writes. It holds a list of
--- layouts, each a name, the display topology it was taken under, when it was taken, and one
--- entry per app carrying every window that app had open at the time. It knows nothing about
--- screens, windows, or the chooser. The plugin composition root in init.lua gives it a path
--- and everything else reaches it through the api that root builds.
---
--- The shape on disk.
---
---     {
---       "version": 2,
---       "layouts": [
---         {
---           "id": "…", "name": "Dev", "taken": "2026-09-15 21:10",
---           "topology": { "internal": true, "externals": 1 },
---           "apps": [
---             { "bundle": "com.mitchellh.ghostty", "name": "Ghostty", "excluded": false,
---               "windows": [ { "title": "…", "display": "external",
---                              "unit": { "x": 0, "y": 0, "w": 0.5, "h": 1 } } ] }
---           ]
---         }
---       ]
---     }
---
--- A window is remembered by the display it was on, named by role rather than by monitor, and
--- by its frame as a fraction of that display's visible frame. That is what lets a layout taken
--- in front of one external monitor apply in front of another of a different size.
---
--- The file lives under the olm data root in the home directory, layouts.json in this plugin's
--- own directory there, beside the speed test history and away from the config tree. A layout
--- is this machine's own record of its desk and its apps, taken by hand but personal all the
--- same, so it is not configuration and never reaches git. It was inside the config tree for
--- one evening, and the earlier automatic store sat there git ignored for two weeks before
--- that, so the lesson is that a store a plugin writes belongs under the storage root however
--- it is written.
---
--- An app that was removed from a layout stays in the file with excluded set, keeping its
--- windows, so an update does not resurrect it and including it again does not need a fresh
--- snapshot to have anything to place.
---
--- The table is read once and cached, every mutation lands on the cache, and the composition
--- root flushes after each one, since every write here is a person's own act rather than a burst
--- of events worth coalescing. The cache is read again whenever the file's modification time or
--- size has moved since this store last read or wrote it, since Olm Settings renames and deletes
--- layouts in the same file, and a list writing from a stale copy would undo what it did,
--- docs/DESIGN-APP-WORKSPACES.md.
---
--- Being outside the config tree, a write here never touches the pathwatcher, so nothing about
--- the auto reload ignore list applies to this file.

local S = {}
S.__index = S

local log = hs.logger.new("Workspaces", "info")

-- The pure half, every change to the table, shared with Olm.app's port through
-- test/fixtures/workspaces.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "model.lua"))()
local VERSION = model.VERSION

--- store.new(opts)
--- opts.storage  lib/storage.lua, which owns the roots and the join, so nothing here assembles
---               a path from a root by hand.
--- opts.dir      this plugin's own directory name under the durable root.
--- opts.file     the file name inside it.
--- Without storage every read answers empty and every write is a no op, which is how the
--- plugin degrades to a list that forgets everything on reload rather than failing.
function S.new(opts)
  opts = opts or {}
  return setmetatable({ storage = opts.storage, dirName = opts.dir, file = opts.file,
                        dir = nil, path = nil, cache = nil, stamp = nil, dirty = false, sealed = false }, S)
end

-- The directory and the file, joined on first use rather than at configure. The storage lib
-- refuses to answer before the composition root has configured its roots, and the dry gate
-- loads and configures this plugin under a stub where nothing has, so a store that asked at
-- configure would read as a plugin the gate cannot check. Asking on the first read or write
-- keeps configure pure and the gate answering.
function S:_resolve()
  if self.path or not self.storage then return end
  self.dir = self.storage.dataDir(self.dirName)
  self.path = self.dir .. "/" .. self.file
end

-- Move the file aside under a stamped name that can never collide with an earlier rescue, and
-- say where it went. When even that fails the store seals itself, reading as empty for the rest
-- of the session and refusing every write, because a memory that stops working is recoverable
-- and one that was overwritten is not.
function S:_setAside(why, suffix)
  local aside = self.path .. "." .. suffix .. "." .. os.date("%Y%m%d%H%M%S")
  if os.rename(self.path, aside) then
    log.w(why .. ", so " .. self.path .. " was moved to " .. aside .. " and a fresh one will be written")
  else
    self.sealed = true
    log.e(why .. ", and " .. self.path .. " could not be moved aside either, so nothing will be "
      .. "written over it and this session's layouts are lost on reload")
  end
end

-- What the file on disk is now, its modification time and size as one string, nil when it is not
-- there, so a write from Olm Settings is seen whatever second it lands in.
function S:_stampNow()
  local a = self.path and hs.fs.attributes(self.path)
  if not a then return nil end
  return tostring(a.modification) .. "/" .. tostring(a.size)
end

-- The whole table, read from disk the first time and held after that, until the file moves under
-- it. A missing file starts from empty, which is what a first run looks like. The file is stat'd
-- first, since hs.json.read logs a noisy error on a missing file. Changes not flushed yet are never
-- dropped for a read.
function S:_all()
  self:_resolve()
  if self.cache and (self.dirty or self:_stampNow() == self.stamp) then return self.cache end
  local all = { version = VERSION, layouts = {} }
  if self.path and hs.fs.attributes(self.path) then
    local read = hs.json.read(self.path)
    if not model.validFile(read) then
      -- A FILE THAT IS THERE AND WILL NOT PARSE, OR IS NOT THIS SHAPE, IS NEVER SILENTLY
      -- REPLACED, it is the only copy of every layout a person ever took.
      self:_setAside("could not read the layouts file", "corrupt")
    else
      all = read
      if type(all.version) ~= "number" then all.version = VERSION end
    end
  end
  self.cache = all
  self.stamp = self:_stampNow()
  return all
end

--- S:flush()
--- Write the cached table back, pretty printed so a hand edit or a git diff reads cleanly.
--- Does nothing when nothing changed or when there is no path, and answers whether a write
--- actually happened.
function S:flush()
  if not self.dirty then return true end
  self:_resolve()
  if self.sealed or not self.path then
    self.dirty = false
    return false
  end
  -- The directory is made on the first write rather than at configure, since a fresh machine
  -- has no olm root yet and a plugin that never stores anything should leave none behind.
  self.storage.ensure(self.dir)
  local ok = hs.json.write(self:_all(), self.path, true, true) == true
  if ok then
    self.dirty = false
    self.stamp = self:_stampNow()
  else
    log.e("could not write " .. tostring(self.path))
  end
  return ok
end

--- S:list()
--- Every layout, sorted by name so two reads answer the same order. The live tables rather than
--- copies, since the engine reads windows off them and the chooser reads only through the api.
function S:list()
  return model.list(self:_all())
end

--- S:get(id)
--- One layout by id, or nil.
function S:get(id)
  return model.get(self:_all(), id)
end

--- S:all()
--- The whole table, for the model's summaries.
function S:all()
  return self:_all()
end

--- S:nameExists(name)
--- Whether any layout already goes by this name, so a rename or a new snapshot never produces
--- two rows a person cannot tell apart.
function S:nameExists(name)
  return model.nameExists(self:_all(), name)
end

-- Every change below is the model's, on the cached table, marked dirty when it succeeded so the
-- composition root's flush writes it.
local function change(self, ok, err)
  if ok then self.dirty = true end
  return ok, err
end

local function now() return os.date("%Y-%m-%d %H:%M") end

--- S:add(name, snapshot)
--- A new layout named by the person and filled from a snapshot the engine took. Returns the new
--- layout's id, or nil plus a message when the name is empty, already used, or the snapshot is
--- not one.
function S:add(name, snapshot)
  return change(self, model.add(self:_all(), name, snapshot, hs.host.uuid(), now()))
end

--- S:update(id, snapshot)
--- Replace what a layout records with a fresh snapshot, keeping its name and its exclusions,
--- model.update.
function S:update(id, snapshot)
  return change(self, model.update(self:_all(), id, snapshot, now()))
end

--- S:setExcluded(id, bundle, excluded)
--- Mark one app as left out of a layout, or bring it back.
function S:setExcluded(id, bundle, excluded)
  return change(self, model.setExcluded(self:_all(), id, bundle, excluded))
end

--- S:rename(id, newName)
--- Give a layout a different name, refused when empty or already used.
function S:rename(id, newName)
  return change(self, model.rename(self:_all(), id, newName))
end

--- S:remove(id)
--- Delete a layout for good.
function S:remove(id)
  return change(self, model.remove(self:_all(), id))
end

return S
