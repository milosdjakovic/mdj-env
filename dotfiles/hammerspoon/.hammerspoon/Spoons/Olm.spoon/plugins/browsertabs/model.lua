--- === BrowserTabs.model ===
---
--- The pure half, step 7.10a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BROWSERTABS.md. Everything
--- between what the scripts answer and the rows a list shows: the key a tab is remembered by, the
--- order, every row, the Browsers choices, a listing's signature, how a failure reads and where a
--- tab's window is found. No hs, so test/browsertabs-record.lua records it and Olm.app's
--- app/Plugins/BrowserTabs/Model.swift is held to the same answers.
---
--- The reasons behind each rule are in the AGENTS.md beside this file and stay there.

local M = {}

M.PLACEHOLDER = "Search open tabs"

-- The Automation pane, the only route left once a browser has been refused.
M.SETTINGS_URL = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"

-- The failure worth naming, a refused Apple Event.
M.notPermitted = "notPermitted"

M.states = {
  granted = "granted",
  notDetermined = "notDetermined",
  denied = "denied",
  notRunning = "notRunning",
  noTarget = "noTarget",
  unknown = "unknown",
}

-- What a permission state means, as plain wording for a subtitle.
M.PERMISSION_TEXT = {
  granted = "allowed",
  notDetermined = "not asked yet",
  denied = "refused",
  notRunning = "cannot be checked while it is closed",
  noTarget = "not answering",
  unknown = "unknown",
}

-- Who holds the grant and where the detail is said, the one wording that differs between
-- Hammerspoon's list and Olm.app's.
M.HAMMERSPOON = { who = "Hammerspoon", log = "see the Hammerspoon console" }
M.OLM = { who = "Olm", log = "see Olm's log" }

--------------------------------------------------------------------------------
-- A tab
--------------------------------------------------------------------------------

--- M.keyFor(bundleID, url) - what a tab is remembered by, the browser and the address.
function M.keyFor(bundleID, url)
  return (bundleID or "") .. "\0" .. (url or "")
end

--- M.hostOf(url) - the host for a subtitle, www. dropped, the whole string when it is no URL.
function M.hostOf(url)
  local host = (url or ""):match("^%a[%w+.-]*://([^/?#]+)")
  if not host then return url or "" end
  return (host:gsub("^www%.", ""))
end

--- M.titleOf(t) - the page's title, its address when it has none, else Untitled.
function M.titleOf(t)
  local title = t.title
  if title == nil or title == "" then title = t.url or "Untitled" end
  if title == "" then title = "Untitled" end
  return title
end

--- M.listing(data) - a script's decoded answer as tabs, each field the type the rest expects, an
--- entry that is no table dropped.
function M.listing(data)
  local out = {}
  if type(data) ~= "table" then return out end
  for _, e in ipairs(data) do
    if type(e) == "table" then
      out[#out + 1] = {
        title = type(e.title) == "string" and e.title or "",
        url = type(e.url) == "string" and e.url or "",
        windowID = e.windowID ~= nil and tostring(e.windowID) or "",
        windowIndex = tonumber(e.windowIndex) or 0,
        tabIndex = tonumber(e.tabIndex) or 0,
        active = e.active == true,
      }
    end
  end
  return out
end

--------------------------------------------------------------------------------
-- The order
--------------------------------------------------------------------------------

-- Windows by id, numerically when both are numbers, since both browsers hand out ascending ids.
local function windowBefore(a, b)
  local na, nb = tonumber(a), tonumber(b)
  if na and nb then
    if na ~= nb then return na < nb end
    return nil
  end
  if a ~= b then return a < b end
  return nil
end

--- M.resting(tabs, browserRank) - a new list in resting order: each browser in the order named, a
--- browser not named after them, its windows by id, each window's tabs along its tab bar, arrival
--- breaking every remaining tie.
function M.resting(tabs, browserRank)
  local list = {}
  for i, t in ipairs(tabs or {}) do list[i] = { t = t, i = i } end
  table.sort(list, function(x, y)
    local a, b = x.t, y.t
    local ra = browserRank[a.bundleID] or math.huge
    local rb = browserRank[b.bundleID] or math.huge
    if ra ~= rb then return ra < rb end
    local w = windowBefore(a.windowID or "", b.windowID or "")
    if w ~= nil then return w end
    if (a.tabIndex or 0) ~= (b.tabIndex or 0) then return (a.tabIndex or 0) < (b.tabIndex or 0) end
    return x.i < y.i
  end)
  local out = {}
  for i, e in ipairs(list) do out[i] = e.t end
  return out
end

--- M.ordered(tabs, browserRank, ranks) - the resting order with the tabs opened here leading, the
--- last opened first, the rest in resting order. ranks maps a key to its place, one the newest.
function M.ordered(tabs, browserRank, ranks)
  local resting = M.resting(tabs, browserRank)
  ranks = ranks or {}
  local seen, rest = {}, {}
  for i, t in ipairs(resting) do
    local r = ranks[M.keyFor(t.bundleID, t.url)]
    if r then seen[#seen + 1] = { t = t, r = r, i = i } else rest[#rest + 1] = t end
  end
  table.sort(seen, function(a, b)
    if a.r ~= b.r then return a.r < b.r end
    return a.i < b.i
  end)
  local out = {}
  for _, e in ipairs(seen) do out[#out + 1] = e.t end
  for _, t in ipairs(rest) do out[#out + 1] = t end
  return out
end

--- M.signature(list) - what a listing is made of, identity and title in order, so an answer saying
--- the same is not redrawn.
function M.signature(list)
  local parts = {}
  for _, t in ipairs(list or {}) do
    parts[#parts + 1] = table.concat({ t.bundleID or "", t.url or "", t.title or "" }, "\0")
  end
  return table.concat(parts, "\1")
end

--------------------------------------------------------------------------------
-- The rows
--------------------------------------------------------------------------------

--- M.tabRow(t, bonus) - one tab, searched by its title, its host and address as names, its browser
--- as a keyword, wearing its browser's icon. A list adds the picture where it draws one.
function M.tabRow(t, bonus)
  local parts = { t.browser }
  local host = M.hostOf(t.url)
  if host ~= "" then parts[#parts + 1] = host end
  local title = M.titleOf(t)
  local names = {}
  if host ~= "" then names[#names + 1] = host end
  if t.url and t.url ~= "" and t.url ~= host then names[#names + 1] = t.url end
  return {
    title = title,
    subTitle = table.concat(parts, " · "),
    filterText = title,
    names = names,
    keywords = t.browser,
    bonus = bonus,
    icon = { app = t.bundleID },
    item = { kind = "tab", tab = t },
  }
end

--- M.tabRows(list, ranks) - every tab in the listing's order, a tab opened here carrying its place
--- among the opened tabs in this listing as a bonus, the newest at one.
function M.tabRows(list, ranks)
  ranks = ranks or {}
  local observed, count = {}, 0
  for i, t in ipairs(list or {}) do
    if ranks[M.keyFor(t.bundleID, t.url)] ~= nil then
      count = count + 1
      observed[i] = count
    end
  end
  local out = {}
  for i, t in ipairs(list or {}) do
    local position = observed[i]
    out[i] = M.tabRow(t, position and (count - position + 1) / count or nil)
  end
  return out
end

local function glyphRow(title, subTitle, icon, item, enabled)
  return { title = title, subTitle = subTitle, icon = icon, item = item, enabled = enabled, pinned = true }
end

--- M.emptyRows(state) - why there is nothing to list, pinned, the most actionable reason first.
--- state is { loading, statuses, errors, where, voice }, statuses each { name, bundleID, enabled,
--- installed, running }, errors a map from bundle id to the reason it did not answer.
function M.emptyRows(state)
  local where = state.where or "with Browsers in Actions"
  local voice = state.voice or M.HAMMERSPOON
  if state.loading then
    return { glyphRow("Reading tabs", "Asking the browsers that are open", "reading", { noop = true }, false) }
  end
  local errors = state.errors or {}
  local refused = {}
  for _, s in ipairs(state.statuses or {}) do
    if errors[s.bundleID] == M.notPermitted then refused[#refused + 1] = s.name end
  end
  if #refused > 0 then
    return { glyphRow(voice.who .. " may not read " .. table.concat(refused, ", "),
      "macOS is holding its tabs back", "permission", { noop = true }, false) }
  end
  local anyEnabled, anyRunning = false, false
  for _, s in ipairs(state.statuses or {}) do
    if s.enabled and s.installed then
      anyEnabled = true
      if s.running then anyRunning = true end
    end
  end
  if not anyEnabled then
    return { glyphRow("No browser is switched on", "Switch one on " .. where, "none", { noop = true }, false) }
  elseif not anyRunning then
    return { glyphRow("No browser is open", "Nothing to list until one is running", "none", { noop = true }, false) }
  end
  return { glyphRow("No open tabs", "The browsers that are open reported none", "none", { noop = true }, false) }
end

--- M.statusText(s, perm) - everything true of a browser now, for its Browsers choice.
function M.statusText(s, perm)
  if not s.installed then return "Not installed" end
  if not s.enabled then return "Off" end
  local parts = { "On", s.running and "open" or "closed" }
  if perm then parts[#parts + 1] = M.PERMISSION_TEXT[perm] or perm end
  return table.concat(parts, ", ")
end

--- M.attentionRow(s, perm, voice) - a browser's permission row when its permission asks something,
--- nil otherwise, pinned and keyed, naming the browser.
function M.attentionRow(s, perm, voice)
  voice = voice or M.HAMMERSPOON
  local key = s.bundleID .. ".permission"
  local function attention(title, subTitle, icon, item, enabled)
    item.key = key
    item.bundleID = s.bundleID
    return glyphRow(title, subTitle, icon, item, enabled)
  end
  if perm == M.states.notDetermined then
    if s.running then
      return attention("Ask " .. s.name .. " for permission",
        "macOS will ask whether " .. voice.who .. " may read " .. s.name, "ask", { act = "request" }, true)
    end
    return attention("Open " .. s.name .. " first", "Permission can only be asked while it runs", "warn",
      { noop = true }, false)
  elseif perm == M.states.denied then
    return attention("Open Automation settings for " .. s.name, "macOS never asks twice, so this is changed by hand",
      "permission", { act = "openSettings" }, true)
  elseif perm == M.states.unknown or perm == M.states.noTarget then
    return attention("Permission for " .. s.name .. " cannot be read", "The tab list still works, " .. voice.log,
      "warn", { noop = true }, false)
  end
  return nil
end

--- M.permissionRows(statuses, perms, voice) - every switched on, installed browser's permission row
--- that asks something, in the browsers' order.
function M.permissionRows(statuses, perms, voice)
  local out = {}
  for _, s in ipairs(statuses or {}) do
    if s.installed and s.enabled then
      local r = M.attentionRow(s, (perms or {})[s.bundleID], voice)
      if r then out[#out + 1] = r end
    end
  end
  return out
end

--- M.listRows(state) - the tab list as the tool shows it, the permission rows first, then every tab,
--- or with none the reason. state is emptyRows' plus tabs, ranks and perms.
function M.listRows(state)
  local out = M.permissionRows(state.statuses, state.perms, state.voice)
  local rest
  if #(state.tabs or {}) == 0 then rest = M.emptyRows(state) else rest = M.tabRows(state.tabs, state.ranks) end
  for _, r in ipairs(rest) do out[#out + 1] = r end
  return out
end

--- M.choices(statuses, perms) - the Browsers action's choices, each on or off, a browser not
--- installed dimmed with a warning.
function M.choices(statuses, perms)
  local out = {}
  for _, s in ipairs(statuses or {}) do
    local c = { title = s.name, subtitle = M.statusText(s, (perms or {})[s.bundleID]), value = s.bundleID,
      enabled = s.installed == true }
    if s.installed then c.on = s.enabled == true else c.icon = "warn" end
    out[#out + 1] = c
  end
  return out
end

--- M.isEnabled(stored, defaults, bundleID) - a stored choice wins, else whether the default set
--- names it.
function M.isEnabled(stored, defaults, bundleID)
  local v = (stored or {})[bundleID]
  if v ~= nil then return v == true end
  for _, id in ipairs(defaults or {}) do
    if id == bundleID then return true end
  end
  return false
end

--------------------------------------------------------------------------------
-- The switches in a file, step 7.10b
--------------------------------------------------------------------------------

--- M.browsersFrom(v) - the switches a file's decoded value holds, a map from bundle id to on, or
--- nil when the value is no such map, which the store reads as a file that will not read. An empty
--- map may arrive as an empty list, which is how an empty table is written.
function M.browsersFrom(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, on in pairs(v) do
    if type(k) ~= "string" or type(on) ~= "boolean" then return nil end
    out[k] = on
  end
  return out
end

--- M.seedBrowsers(v) - the switches the setting kept before the file, each entry kept only when it
--- is the right shape, so one bad entry costs only itself.
function M.seedBrowsers(v)
  local out = {}
  if type(v) ~= "table" then return out end
  for k, on in pairs(v) do
    if type(k) == "string" and type(on) == "boolean" then out[k] = on end
  end
  return out
end

--------------------------------------------------------------------------------
-- What the scripts and the probe say
--------------------------------------------------------------------------------

--- M.readError(stderr) - an osascript failure: a refused Apple Event as notPermitted, by its code
--- first since the wording moves between releases, else the trimmed text.
function M.readError(stderr)
  local why = stderr or ""
  local lower = why:lower()
  if why:find("-1743", 1, true) or lower:find("not authori", 1, true) or lower:find("not permitted", 1, true) then
    return M.notPermitted
  end
  why = why:gsub("^%s+", ""):gsub("%s+$", "")
  if why == "" then return "the browser did not answer" end
  return why
end

--- M.stateOf(status) - the state AEDeterminePermissionToAutomateTarget's status means.
function M.stateOf(status)
  if status == 0 then return M.states.granted end
  if status == -1744 then return M.states.notDetermined end
  if status == -1743 then return M.states.denied end
  if status == -600 then return M.states.notRunning end
  if status == -1728 then return M.states.noTarget end
  return M.states.unknown
end

--- M.activateArgs(bundleID, tab) - the activation script's arguments.
function M.activateArgs(bundleID, tab)
  return { bundleID, tostring(tab.windowID or ""), tostring(tab.tabIndex or ""), tostring(tab.url or "") }
end

--- M.windowFor(windows, windowID, windowName, tabTitle) - which of a browser's windows, each
--- { id, title }, a chosen tab lives in: by id, else the one whose title contains the window's
--- name, else the tab's title, each only when exactly one matches. { index, by } or { why } when
--- the browser itself is raised.
function M.windowFor(windows, windowID, windowName, tabTitle)
  local wid = tostring(windowID or "")
  for i, w in ipairs(windows or {}) do
    if wid ~= "" and tostring(w.id) == wid then return { index = i, by = "id" } end
  end
  local tried = 0
  for _, pair in ipairs({ { tostring(windowName or ""), "name" }, { tostring(tabTitle or ""), "title" } }) do
    local want, by = pair[1], pair[2]
    if want ~= "" then
      tried = tried + 1
      local found, count = nil, 0
      for i, w in ipairs(windows or {}) do
        if tostring(w.title or ""):find(want, 1, true) then
          found, count = i, count + 1
        end
      end
      if count == 1 then return { index = found, by = by } end
    end
  end
  if tried == 0 then return { why = "no id, no name and no title to match on" } end
  return { why = "no single window matched the name or the title" }
end

return M
