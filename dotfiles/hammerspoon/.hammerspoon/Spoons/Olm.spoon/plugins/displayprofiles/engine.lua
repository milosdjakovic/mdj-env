--- === DisplayProfiles.engine ===
---
--- The mechanism half of DisplayProfiles, the Context in the engine and provider layout.
--- It reads the attached displays, matches them against an injected list of profiles,
--- applies the winning one, and watches for screen changes to reapply. It knows how a
--- profile is shaped, a name plus a displayplacer command, and nothing else. It never
--- names a machine, a catalog, a store, or the chooser. The spoon composition root in
--- init.lua injects this machine's merged profile list and wires the rest.
---
--- A profile matches when the number of screens it names equals the number attached and
--- every id it names is currently attached. Ids may be persistent or serial, both are
--- compared, so a profile written with portable serial ids matches on any machine those
--- same monitors reach. The first match in the list wins.
---
--- Applying a layout changes resolution, which fires the watcher again, so a naive apply
--- would loop. The guard is that applying never changes the set of attached displays, only
--- their arrangement, so we skip when the matched profile is the one already applied. A
--- reload clears that memory, which is why saving a tweak reapplies at once.
---
--- The attached id set is read from displayplacer and cached, since the chooser row
--- supplier asks current() on every keystroke. The cache is cleared on each settled screen
--- change, the one event that can change what is attached, so a keystroke never shells out
--- and a real dock or undock is still seen.

local E = {}
E.__index = E

local log = hs.logger.new("DisplayProfiles", "info")

-- Configured state
E._profiles = nil     -- active list for this machine, each with precomputed ids and count
E._binary = nil       -- injected resolved displayplacer path, nil when it is not installed
E._settleDelay = nil  -- seconds to coalesce a burst of screen events
E._watcher = nil      -- hs.screen.watcher instance
E._debounce = nil     -- delayed timer that fires one reconcile per settled burst
E._lastApplied = nil  -- signature of the last profile applied, the loop guard
E._onChange = nil     -- injected, called after a settled screen change so a view can redraw
E._attachedCache = nil -- cached { ids, count } from displayplacer, cleared on a screen change
E._standAside = nil   -- injected, true while Olm.app serves the tool and applies in its place
E._stoodAside = false -- whether the last reconcile stood aside, so it is said once

-- The pure half, the parsing and the match, shared with Olm.app's port, model.lua beside this file.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "model.lua"))()

--- E:configure(opts)
--- opts.profiles    ordered list of { name, command }, the layouts for this machine,
---                  defaults to empty, which just means nothing is applied automatically.
--- opts.settleDelay seconds to wait for displays to settle after a change before applying,
---                  defaults to 1.5.
--- opts.binary      the resolved absolute path of the displayplacer command, injected by the
---                  composition root from the shared dependency resolver. This engine probes
---                  for nothing itself and names no way to install anything, so a nil here
---                  simply means the tool is absent and no arrangement is managed.
--- opts.onChange    optional, called after each settled screen change so a live view can
---                  redraw against the new arrangement.
--- Safe to call again after a store edit to swap the profile list in place.
function E:configure(opts)
  opts = opts or {}
  self._binary = opts.binary
  self._settleDelay = opts.settleDelay or 1.5
  if opts.onChange ~= nil then self._onChange = opts.onChange end
  if opts.standAside ~= nil then self._standAside = opts.standAside end
  local prepared, ignored = model.prepare(opts.profiles)
  for _, name in ipairs(ignored) do
    log.w("profile '" .. name .. "' names no id, ignored")
  end
  self._profiles = prepared
  return self
end

-- The raw output of the tool's list query, or an empty string when no tool was injected.
-- One place guards the absent case, so every reader below stays a plain parse and a caller
-- that runs before start, like a console capture, cannot fault on a missing tool.
function E:_list()
  if not self._binary then return "" end
  return hs.execute('"' .. self._binary .. '" list', true) or ""
end

-- Read the displays attached right now, cached until the next screen change. Returns the
-- union of persistent and serial ids as a sorted list, plus the screen count. Both id types go in
-- the set so a profile written with either kind matches.
function E:_attached()
  if not self._attachedCache then
    self._attachedCache = model.attached(self:_list())
  end
  return self._attachedCache.ids, self._attachedCache.count
end

-- The first profile whose screen count equals the attached count and all of whose ids are
-- attached, or nil.
function E:_match(attachedIds, attachedCount)
  local i = model.match(self._profiles, attachedIds, attachedCount)
  return i and self._profiles[i] or nil
end

-- Runs a profile's command and remembers it as the one applied, the loop guard. A run that fails
-- is said and forgotten, so the next settled change tries again rather than trusting an arrangement
-- that may be half made, as Olm.app's engine does.
function E:_run(p)
  local _, ok = hs.execute(p.command, true)
  if ok then
    self._lastApplied = p.signature
    log.i("applied '" .. p.name .. "'")
  else
    self._lastApplied = nil
    log.e("'" .. p.name .. "' was not applied, displayplacer failed")
  end
end

--- E:reconcile(force)
--- Read the attached displays, pick the matching profile, and apply it. Skips when the
--- match is the profile already applied, so reapplying after our own change does not loop.
--- Pass force to apply regardless, which is what a manual fix invokes when nothing about
--- the displays changed. Logs the attached ids when nothing matches, so you can see what to
--- capture.
function E:reconcile(force)
  -- One applier at a time. While Olm.app serves the tool it applies, and this side forgets what it
  -- applied last, so taking over again applies whatever matches then rather than trusting a profile
  -- the app may have replaced. Said once each time it stands aside.
  if self._standAside and self._standAside() then
    self._lastApplied = nil
    if not self._stoodAside then log.i("Olm.app applies display arrangements while it serves displayProfiles") end
    self._stoodAside = true
    return self
  end
  self._stoodAside = false
  local attachedIds, attachedCount = self:_attached()
  local p = self:_match(attachedIds, attachedCount)
  if not p then
    log.w("no profile for " .. attachedCount
      .. " screens (" .. model.signature(attachedIds) .. ")")
    return self
  end
  if not force and self._lastApplied == p.signature then
    return self
  end
  self:_run(p)
  return self
end

--- E:current()
--- The name of the profile that matches the displays attached right now, or nil when none
--- matches. The read side of the same match reconcile uses, exposed so a view can ask which
--- arrangement is live. Uses the cached attached set, so it is cheap to call per keystroke.
function E:current()
  local attachedIds, attachedCount = self:_attached()
  local p = self:_match(attachedIds, attachedCount)
  return p and p.name or nil
end

--- E:apply(name)
--- Apply a named profile unconditionally, ignoring what is attached. Useful from the
--- console to force a specific layout.
function E:apply(name)
  for _, p in ipairs(self._profiles) do
    if p.name == name then
      self:_run(p)
      return self
    end
  end
  log.w("no profile named '" .. tostring(name) .. "'")
  return self
end

--- E:currentCommand()
--- The current arrangement as a displayplacer command string, ready to store as a new
--- profile, or nil when displayplacer prints none. This is the read half of the old capture
--- helper, now returning the string so the command policy decides what to do with it.
function E:currentCommand()
  return model.currentCommand(self:_list())
end

--- E:capture(toClipboard)
--- Print the current arrangement as a displayplacer command, and optionally copy it. Kept
--- for console use, the same helper displays.toml documents.
function E:capture(toClipboard)
  local command = self:currentCommand()
  if not command then
    print("DisplayProfiles: could not read a command from displayplacer list")
    return self
  end
  print(command)
  if toClipboard then
    hs.pasteboard.setContents(command)
    print("DisplayProfiles: copied to clipboard")
  end
  return self
end

--- E:parseDisplays(command)
--- Parse a displayplacer command into a list of per screen descriptors, so a view can list
--- a profile's monitors without re-detecting anything. Each entry is { id, res, hz, origin,
--- main }, where main is the screen at origin (0,0), which is how these commands place the
--- primary display. Returns an empty list for a command it cannot read.
function E:parseDisplays(command)
  return model.parseDisplays(command)
end

--- E:start()
--- Apply the matching profile once, then watch for screen changes and reapply on each
--- settled change. Screen events arrive in bursts, so they arm a delayed timer and one
--- reconcile runs once the burst stops. Each settled change clears the attached cache first,
--- since the set may have changed, then reconciles and notifies the injected onChange. With
--- no tool injected there is nothing this engine can read or apply, so it starts nothing and
--- says so, leaving the arrangement to macOS.
function E:start()
  -- The tool is resolved outside this engine and handed in, so there is no probe here. A nil
  -- means absent, which the shared summary line already reported by name, so this only states
  -- the consequence for displays. How to install anything is not this engine's business.
  if not self._binary then
    log.w("displayplacer is not available, display arrangements will not be managed")
    return self
  end
  log.i(string.format("managing %d display profile(s)", #self._profiles))
  self:reconcile()
  self._debounce = hs.timer.delayed.new(self._settleDelay, function()
    self._attachedCache = nil
    self:reconcile()
    if self._onChange then self._onChange() end
  end)
  self._watcher = hs.screen.watcher.new(function()
    self._debounce:start()
  end)
  self._watcher:start()
  return self
end

--- E:stop()
--- Stop watching. The current arrangement is left untouched, since the point is to keep a
--- layout, not to revert one.
function E:stop()
  if self._watcher then
    self._watcher:stop()
    self._watcher = nil
  end
  if self._debounce then
    self._debounce:stop()
    self._debounce = nil
  end
  return self
end

return E
