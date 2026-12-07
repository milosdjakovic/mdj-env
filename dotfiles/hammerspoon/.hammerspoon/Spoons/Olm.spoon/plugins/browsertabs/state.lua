-- The switches' file, step 7.10b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BROWSERTABS.md.
--
-- browsers.json under this plugin's data directory holds which browsers are switched on, a map
-- from bundle id to on, so Olm.app's list reads and writes the same one. It is read again whenever
-- the file's time, size or inode moved, the inode because the app writes atomically and always
-- leaves a new one, so a switch flipped in the app is never written over by a stale copy here. The
-- shape is model.lua's browsersFrom, which the app's port shares.
--
-- The first time no file is found, the setting the plugin kept until now fills it, and it is left
-- where it is, since nothing here deletes what a person has. A file that is there and will not
-- read is moved aside under a stamped name rather than written over. Without a path the switches
-- stay in the setting, read from and written to it as before.

local M = {}
local Store = {}
Store.__index = Store

--- M.new(opts)
--- opts.model     plugins/browsertabs/model.lua, the shape and the seed
--- opts.path      a function answering the file's path, asked on first use, or nil for none
--- opts.ensure    a function making a directory, the storage lib's ensure
--- opts.seed      a function answering the map as the setting holds it
--- opts.keep      a function writing a map where no path is, into the setting
--- opts.say       a function taking one console line
function M.new(opts)
  return setmetatable({ opts = opts or {} }, Store)
end

function Store:_path()
  if self.path == nil and self.opts.path then
    local ok, p = pcall(self.opts.path)
    self.path = ok and p or false
  end
  return self.path or nil
end

function Store:_stampNow()
  local a = hs.fs.attributes(self.path)
  if not a then return nil end
  return tostring(a.modification) .. "/" .. tostring(a.size) .. "/" .. tostring(a.ino)
end

function Store:_say(line)
  if self.opts.say then self.opts.say(line) end
end

function Store:_seeded()
  return self.opts.model.seedBrowsers(self.opts.seed and self.opts.seed() or nil)
end

--- Store:read() -> the switches, read again only when the file moved.
function Store:read()
  local model = self.opts.model
  local path = self:_path()
  if not path then
    if not self.cache then self.cache = self:_seeded() end
    return self.cache
  end
  local stamp = self:_stampNow()
  if self.cache and stamp == self.stamp then return self.cache end
  if stamp then
    local map = model.browsersFrom(hs.json.read(path))
    if map then
      self.cache = map
    else
      local aside = path .. ".corrupt." .. os.date("%Y%m%d%H%M%S")
      if os.rename(path, aside) then
        self:_say("BrowserTabs: could not read " .. path .. ", moved it to " .. aside .. " and starting afresh")
      else
        self.sealed = true
        self:_say("BrowserTabs: could not read " .. path .. " or move it aside, so it is left alone and nothing is kept")
      end
      self.cache = {}
    end
    self.stamp = self:_stampNow()
    return self.cache
  end
  -- No file yet, the first run of 7.10b on this machine or a fresh one.
  self.cache = self:_seeded()
  if next(self.cache) ~= nil then
    self:write(self.cache)
    self:_say("BrowserTabs: the switches moved from the setting into " .. path)
  end
  self.stamp = self:_stampNow()
  return self.cache
end

--- Store:write(map) -> whether it was written
function Store:write(map)
  self.cache = map
  local path = self:_path()
  if not path then
    if self.opts.keep then self.opts.keep(map) end
    return true
  end
  if self.sealed then return false end
  if self.opts.ensure then self.opts.ensure(path:match("^(.*)/[^/]+$")) end
  local ok = hs.json.write(map, path, true, true) == true
  if not ok then self:_say("BrowserTabs: could not write " .. path) end
  self.stamp = self:_stampNow()
  return ok
end

return M
