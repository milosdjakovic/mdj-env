-- The VPN's state file, step 7.3b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-VPN.md.
--
-- state.json under the olm data root holds the chosen provider and the last place this tool
-- connected to on each backend, `{ "provider": stem, "targets": { stem: { countryCode, cityCode,
-- label } } }`, so Olm.app's list reads and writes the same one. It is read again whenever the
-- file's time, size or inode moved, the emoji memory's rule, the inode because the app writes
-- atomically and always leaves a new one, so a choice made in the app is never written over by a
-- stale copy here. The shape is model.lua's stateFrom, which the app's port shares.
--
-- The first time no file is found, the two settings the plugin kept until now fill it, and they
-- are left where they are, since nothing here deletes what a person has. A file that is there and
-- will not read is moved aside under a stamped name rather than written over. Without a path, no
-- storage handed in, the state stays in the settings, read from and written to them as before.

local M = {}
local Store = {}
Store.__index = Store

--- M.new(opts)
--- opts.model     plugins/vpn/model.lua, the shape and the seed
--- opts.path      a function answering the file's path, asked on first use, or nil for none
--- opts.ensure    a function making a directory, the storage lib's ensure
--- opts.seed      a function answering provider, targets as the settings hold them
--- opts.keep      a function writing a state where no path is, into the settings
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
  local provider, targets
  if self.opts.seed then provider, targets = self.opts.seed() end
  return self.opts.model.seedState(provider, targets)
end

--- Store:read() -> the state, read again only when the file moved.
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
    local state = model.stateFrom(hs.json.read(path))
    if state then
      self.cache = state
    else
      local aside = path .. ".corrupt." .. os.date("%Y%m%d%H%M%S")
      if os.rename(path, aside) then
        self:_say("Vpn: could not read " .. path .. ", moved it to " .. aside .. " and starting afresh")
      else
        self.sealed = true
        self:_say("Vpn: could not read " .. path .. " or move it aside, so it is left alone and nothing is kept")
      end
      self.cache = model.seedState()
    end
    self.stamp = self:_stampNow()
    return self.cache
  end
  -- No file yet, the first run of 7.3b on this machine or a fresh one.
  self.cache = self:_seeded()
  if not model.stateEmpty(self.cache) then
    self:write(self.cache)
    self:_say("Vpn: the provider and the targets moved from the settings into " .. path)
  end
  self.stamp = self:_stampNow()
  return self.cache
end

--- Store:write(state) -> whether it was written
function Store:write(state)
  self.cache = state
  local path = self:_path()
  if not path then
    if self.opts.keep then self.opts.keep(state) end
    return true
  end
  if self.sealed then return false end
  if self.opts.ensure then self.opts.ensure(path:match("^(.*)/[^/]+$")) end
  local ok = hs.json.write(state, path, true, true) == true
  if not ok then self:_say("Vpn: could not write " .. path) end
  self.stamp = self:_stampNow()
  return ok
end

--- Store:change(fn) -> whether it was written
--- The state read fresh, handed to fn, which answers the new one, and written back.
function Store:change(fn)
  return self:write(fn(self:read()))
end

return M
