--- The store core, the reusable engine.
---
--- An ordered deduped list of entries, newest first, persisted as one json file. It
--- decides nothing about how media is stored or when entries are evicted. It gates what
--- kinds it accepts, dedupes, persists, and after each add runs its injected retention
--- policies. The media lifecycle is an injected optional layer, see media.lua, and
--- eviction is an injected list of policies, see retention.lua. A text only store is
--- this file with no media layer and a count policy, the clipboard is this file with the
--- media layer and count plus bytes.
---
--- Public API, unchanged from before the split so the monitor and the ui do not care
--- that the internals moved: configure, load, all, add, moveToFront, replaceText,
--- removeEntry, removeWhere, clear, and save. save is public because the media layer
--- re-persists after an async preview render resolves. removeWhere is the bulk counterpart of
--- removeEntry, taking the caller's own rule for what goes, so a slice of history is one pass
--- and one write rather than one of each per entry. replaceText is the one way an entry's content changes
--- after capture, so the key recompute that keeps dedupe honest lives in a single place.
---
--- The file has a second writer, Olm.app, which reads and writes the same history.json once it
--- serves the clipboard and, before that, when Delete or Manage History is used in its own list,
--- docs/DESIGN-APP-CLIPBOARD.md. So the list is read again whenever the file's modification time,
--- size or inode has moved since this store last read or wrote it, the rule the Workspaces store
--- follows, the inode added because the app writes atomically and so always leaves a new one. Every
--- change here is written at once, so there is never an unwritten change for a read to drop. A file
--- that is there and will not parse, or holds another schema, is moved aside under a stamped name
--- rather than written over, since it is the only copy of everything copied.

local S = {}

local log = hs.logger.new("ClipboardStore", "info")

local SCHEMA = 2 -- bump to reset an incompatible on-disk store rather than migrate

local cfg = nil      -- injected config, see configure
local accepts = nil  -- set of allowed kinds, the accept gate
local retention = {} -- ordered list of policies run after each add, an or
local media = nil    -- optional media layer, nil for a text only store
local history = {}   -- newest first
local stamp = nil    -- the file as this store last read or wrote it, see stampNow
local loaded = false -- whether load has run, so nothing is read again before the first load
local sealed = false -- a bad file that could not be moved aside, so nothing is written over it

--------------------------------------------------------------------------------
-- Persistence
--------------------------------------------------------------------------------

local function ensureDirs()
  for _, d in ipairs({ cfg.cacheParent, cfg.dataDir }) do
    if d and not hs.fs.attributes(d) then
      hs.fs.mkdir(d)
    end
  end
end

-- What the file on disk is now, its modification time, size and inode as one string, nil when it
-- is not there.
local function stampNow()
  local a = cfg and cfg.storePath and hs.fs.attributes(cfg.storePath)
  if not a then return nil end
  return tostring(a.modification) .. "/" .. tostring(a.size) .. "/" .. tostring(a.ino)
end

--- S.save() - write the history to disk under a schema envelope, pretty printed and
--- replacing the existing file. Public so the media layer can re-persist after a late
--- async render mutates an entry.
function S.save()
  if sealed then return end
  hs.json.write({ schema = SCHEMA, items = history }, cfg.storePath, true, true)
  stamp = stampNow()
end

-- Move the file aside under a stamped name and say where it went, so the next save starts a fresh
-- one beside it rather than over it.
local function setAside(why)
  local base = cfg.storePath .. ".corrupt." .. os.date("%Y%m%d%H%M%S")
  local aside, n = base, 1
  while hs.fs.attributes(aside) do
    n = n + 1
    aside = base .. "-" .. n
  end
  if os.rename(cfg.storePath, aside) then
    log.w(why .. ", so " .. cfg.storePath .. " was moved to " .. aside)
  else
    sealed = true
    log.e(why .. ", and " .. cfg.storePath .. " could not be moved aside, so nothing is written over it "
      .. "and this session's copies are lost on reload")
  end
end

--------------------------------------------------------------------------------
-- Dedupe identity
--------------------------------------------------------------------------------

-- A stable identity for dedupe: same text, same url, or the same ordered list of file
-- paths. Images have no cheap identity, so they are never deduped. It works on both
-- entry shapes, the raw one at capture (paths in _paths) and the stored one loaded from
-- disk (paths in the files array), so a key recomputed on load matches one computed for
-- a fresh copy.
--
-- The separator is the Unit Separator (0x1F), not a NUL byte. hs.json does not
-- round-trip an embedded NUL, it rewrites it to U+2205, so a NUL-keyed entry read back
-- from disk never matched a freshly computed NUL key and dedupe silently broke for
-- everything loaded from disk. 0x1F survives the round-trip and is just as unlikely to
-- appear in copied content.
-- The key itself is the pure model's, model.key in plugins/clipboard/model.lua.

--------------------------------------------------------------------------------
-- Retention
--------------------------------------------------------------------------------

-- Run every retention policy over the live list. Each owns its own eviction, and
-- together they are an or, an entry leaves when any policy drops it.
local function reap()
  for _, p in ipairs(retention) do
    p.reap({ history = history, media = media })
  end
end

-- Read the file again when another writer moved it since this store last read or wrote it.
local function refresh()
  if loaded and stampNow() ~= stamp then S.load() end
end

--------------------------------------------------------------------------------
-- History
--------------------------------------------------------------------------------

--- S.add(entry) -> entry or nil
--- Persist a raw entry from a reader and put it at the front. A kind this store does not
--- accept is refused at the gate and returns nil. A duplicate moves the existing entry
--- to the front instead, at no copy cost, and returns it.
function S.add(entry)
  if not accepts[entry.kind] then
    return nil
  end
  refresh()
  -- The list's own change is the pure model's, plugins/clipboard/model.lua. A duplicate moves
  -- the entry already there to the front with the new time and keeps where it first came from.
  local model = cfg.util.model
  local key = model.key(entry)
  if key then
    for i = 1, #history do
      if history[i]._key == key then
        local stored = model.add(history, entry)
        S.save()
        return stored
      end
    end
  end

  -- The media layer turns a raw image or file entry into its stored form and stamps its
  -- size. A text only store has no media layer, so text and url just go in as they are.
  if media then media.ingest(entry) end

  model.add(history, entry)
  reap()
  S.save()
  return entry
end

-- Locate the live history element for an entry that may be a foreign copy. The chooser
-- bridges its choices out through Objective C and hands its completion callback a freshly
-- rebuilt Lua table, so the entry that comes back from a paste is a value copy, not the
-- stored reference. Reference equality would miss it and the move would silently do
-- nothing, so match on a stable field first, the dedupe _key for text, url, and file, or
-- the unique full image path, and fall back to identity.
-- The match itself is the pure model's, model.indexOf in plugins/clipboard/model.lua.

--- S.moveToFront(entry) - float a used entry to the top and refresh its recency, the
--- same treatment a duplicate copy gets, so a just pasted item reads as the most recent.
--- Accepts a foreign copy of the entry, matched by stable field, see indexOf, so a paste
--- coming back through the chooser callback still moves.
function S.moveToFront(entry)
  refresh()
  if cfg.util.model.moveToFront(history, entry, os.time()) then
    S.save()
  end
end

--- S.replaceText(entry, fresh) -> entry or nil
--- Swap an entry's content in place, leaving its position in the list alone. This is the
--- seam the append accumulator grows an entry through, so nothing else has to know that an
--- entry's content can change after capture.
---
--- `fresh` is a freshly built text entry, see readers.textEntry, and only its content
--- fields cross over, so how text is labelled stays owned by the readers and this function
--- decides only identity and persistence. The kind crosses too, so appending onto a url
--- entry correctly demotes it to text. Everything else on the live entry is left alone, the
--- source app above all, since the row icon marks where the content first came from.
---
--- The dedupe key is recomputed from the new content rather than left stale, which matters
--- because every other path here trusts _key. Growing an entry into an exact copy of an
--- older row would otherwise leave two rows sharing one identity, so any other row that now
--- collides is dropped and the edited one kept. No media is released, because a text key can
--- only ever collide with another text row and those carry none.
function S.replaceText(entry, fresh)
  refresh()
  local h = cfg.util.model.replaceText(history, entry, fresh)
  if not h then return nil end
  S.save()
  return h
end

--- S.removeEntry(entry) - delete one entry and its media. The entry may be one read before the file
--- was read again, so it is found by its stable field when it is no longer the same table.
function S.removeEntry(entry)
  refresh()
  local found = false
  for i = #history, 1, -1 do
    if history[i] == entry then
      table.remove(history, i)
      found = true
    end
  end
  if not found then
    local i = cfg.util.model.indexOf(history, entry)
    if i then table.remove(history, i) end
  end
  if media then media.release(entry) end
  S.save()
end

--- S.removeWhere(pred) -> how many left the list.
--- Delete every entry the predicate answers true for, releasing each one's media, in a single
--- backward pass with a single save at the end. The predicate is called with the entry and its
--- position in the list, newest first, so a rule about where a line falls in the order can be
--- expressed without a second deletion path. The pass runs backward, and removing at a position
--- never shifts anything above it, so each position handed over is the one the entry held when
--- the pass began. removeEntry exists for one row and walks the
--- whole list and writes the file each time, so a slice of four hundred entries through it
--- would be four hundred scans and four hundred json writes on a keypress. This is the same
--- deletion, asked once.
---
--- The engine decides nothing about what makes an entry go. The predicate is the caller's,
--- which is what lets an age slice, and anything else later, be policy sitting outside this
--- file rather than another branch inside it.
function S.removeWhere(pred)
  refresh()
  local removed = cfg.util.model.removeWhere(history, pred)
  if media then
    for _, e in ipairs(removed) do media.release(e) end
  end
  if #removed > 0 then S.save() end
  return #removed
end

--- S.clear() - wipe history and all media.
function S.clear()
  refresh()
  if media then
    for _, e in ipairs(history) do
      media.release(e)
    end
  end
  history = {}
  S.save()
end

--- S.all() - the live history list, newest first, read again first when the file moved.
function S.all()
  refresh()
  return history
end

--- S.load() - read history from disk. No file starts empty, and a file that will not parse or holds
--- another schema is moved aside and the history starts empty beside it.
function S.load()
  loaded = true
  history = {}
  if hs.fs.attributes(cfg.storePath) then
    local data = hs.json.read(cfg.storePath)
    if type(data) == "table" and data.schema == SCHEMA and type(data.items) == "table" then
      history = data.items
    elseif type(data) == "table" and data.schema ~= nil and data.schema ~= SCHEMA then
      setAside("the history file holds schema " .. tostring(data.schema))
    else
      setAside("the history file could not be read")
    end
  end
  stamp = stampNow()

  -- Recompute every key from the entry's own content rather than trusting the value on
  -- disk, so dedupe is immune to any serialization quirk, see model.key. Then collapse
  -- exact-key duplicates the earlier NUL-separator bug let accumulate, keeping the newest
  -- of each (history is newest-first, so the first seen wins) and reclaiming the dropped
  -- copies' media. Images carry no key, so they are left alone, matching the rule that
  -- images are never deduped.
  local dropped = cfg.util.model.dedupe(history)
  if media then
    for _, e in ipairs(dropped) do media.release(e) end
  end
  local removed = #dropped > 0
  if removed then S.save() end

  return history
end

--- S.configure(c) - inject the accept set, the retention policy list, the optional media
--- layer, and the paths. Creates the store dir.
function S.configure(c)
  cfg = c
  accepts = c.accepts
  retention = c.retention or {}
  media = c.media
  ensureDirs()
  return S
end

return S
