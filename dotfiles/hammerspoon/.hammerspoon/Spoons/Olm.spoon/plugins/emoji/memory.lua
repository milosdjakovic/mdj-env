-- The pick memory's file, step 6.6b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-EMOJI.md.
--
-- The memory lives in recency.json under the olm data root, `{ "n": tick, "g": { glyph: { "v": score,
-- "k": tick } } }`, so Olm.app's list reads and writes the same one and a favourite follows a person
-- across the flip and back. It is read again whenever the file's time, size or inode moved, the
-- clipboard store's rule, the inode because the app writes atomically and always leaves a new one,
-- so a pick made in the app is never written over by a stale copy here.
--
-- The first time no file is found, the memory hs.settings kept until now, emojiRecency, is written
-- into it, and the setting is left where it is, since nothing here deletes what a person has. A file
-- that is there and will not read is moved aside under a stamped name rather than written over.
-- Without a path, no storage handed in, the memory stays where it always was, read from and written
-- to the setting, so the picker keeps its recents wherever storage is absent.

local M = {}
local Mem = {}
Mem.__index = Mem

--- M.new(opts)
--- opts.path      a function answering the file's path, asked on first use, or nil for none
--- opts.ensure    a function making a directory, the storage lib's ensure
--- opts.seed      a function answering the memory kept before the file, or nil
--- opts.keep      a function writing the memory where no path is, the setting
--- opts.say       a function taking one console line
function M.new(opts)
  return setmetatable({ opts = opts or {} }, Mem)
end

-- A memory read from anywhere, kept only when it is this shape.
local function valid(m)
  if type(m) ~= "table" then return false end
  if m.n ~= nil and type(m.n) ~= "number" then return false end
  if m.g ~= nil and type(m.g) ~= "table" then return false end
  for glyph, rec in pairs(m.g or {}) do
    if type(glyph) ~= "string" or type(rec) ~= "table" then return false end
  end
  return true
end
M.valid = valid

local function fresh() return { n = 0, g = {} } end

local function normal(m)
  m.n = m.n or 0
  m.g = m.g or {}
  return m
end

function Mem:_path()
  if self.path == nil and self.opts.path then self.path = self.opts.path() or false end
  return self.path or nil
end

function Mem:_stampNow()
  local path = self:_path()
  local a = path and hs.fs.attributes(path)
  if not a then return nil end
  return tostring(a.modification) .. "/" .. tostring(a.size) .. "/" .. tostring(a.ino)
end

function Mem:_say(line)
  if self.opts.say then self.opts.say(line) end
end

--- Mem:read() -> the memory
--- The memory as the file holds it now, read again only when the file moved.
function Mem:read()
  local path = self:_path()
  if not path then
    if not self.cache then
      local seeded = self.opts.seed and self.opts.seed()
      self.cache = valid(seeded) and normal(seeded) or fresh()
    end
    return self.cache
  end
  local stamp = self:_stampNow()
  if self.cache and stamp == self.stamp then return self.cache end
  if stamp then
    local read = hs.json.read(path)
    if valid(read) then
      self.cache = normal(read)
    else
      local aside = path .. ".corrupt." .. os.date("%Y%m%d%H%M%S")
      if os.rename(path, aside) then
        self:_say("Emoji: could not read " .. path .. ", moved it to " .. aside .. " and starting a fresh memory")
      else
        self.sealed = true
        self:_say("Emoji: could not read " .. path .. " or move it aside, so it is left alone and picks are not kept")
      end
      self.cache = fresh()
    end
    self.stamp = self:_stampNow()
    return self.cache
  end
  -- No file yet, the first run of 6.6b on this machine or a fresh one.
  local seeded = self.opts.seed and self.opts.seed()
  self.cache = valid(seeded) and normal(seeded) or fresh()
  if next(self.cache.g) ~= nil then
    self:write(self.cache)
    self:_say("Emoji: the pick memory moved from the setting into " .. path)
  end
  self.stamp = self:_stampNow()
  return self.cache
end

--- Mem:write(mem) -> whether it was written
function Mem:write(mem)
  self.cache = mem
  local path = self:_path()
  if not path then
    if self.opts.keep then self.opts.keep(mem) end
    return true
  end
  if self.sealed then return false end
  if self.opts.ensure then self.opts.ensure(path:match("^(.*)/[^/]+$")) end
  local ok = hs.json.write(mem, path, true, true) == true
  if not ok then self:_say("Emoji: could not write " .. path) end
  self.stamp = self:_stampNow()
  return ok
end

--- Mem:pick(glyph, promote)
--- A pick, read fresh, changed by promote and written back.
function Mem:pick(glyph, promote)
  local mem = self:read()
  promote(mem, glyph)
  return self:write(mem)
end

return M
