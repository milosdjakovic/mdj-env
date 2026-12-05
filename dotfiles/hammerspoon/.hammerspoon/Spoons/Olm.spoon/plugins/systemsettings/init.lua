--- === SystemSettings ===
---
--- The reusable mechanism for reaching macOS System Settings. It owns all the
--- System Settings domain knowledge and nothing about how it is surfaced, so the
--- launcher can consume it without either side learning the other. This is the same
--- split apps.lua already uses, pure data on one side, the mechanism
--- on the other, wired together only in the composition root.
---
--- It does four things. It turns an injected pane catalog into serializable row
--- descriptors the launcher can render, and runs the ones a person chooses there. It
--- opens a pane by building the x-apple.systempreferences URL for that pane's id. It
--- answers one action per pane, systemsettings.General, which a person puts on a key in
--- keymap.toml, the way Hyper and comma reaches General. And it focuses the System
--- Settings search field through Accessibility, so a single row can drop the user into
--- Apple's own per setting search for everything the pane list does not reach.
---
--- The catalog is injected, never read from disk here, so the spoon names no config
--- file and stays reusable. init.lua names config/settingsPanes and passes it in.
---
--- This is the olm side copy of SystemSettings, phase six of the olm build plan, and the
--- original this was copied from lived at Spoons/SystemSettings.spoon.

local obj = {}
obj.__index = obj

obj.name = "SystemSettings"
obj.version = "1.0"
obj.author = "Milos Djakovic"
obj.license = "MIT"

local log = hs.logger.new("SystemSettings", "info")

-- The one piece of fixed domain knowledge, the URL scheme every pane shares. A
-- pane's id from the catalog is appended to open it, so General and the extension
-- based panes all open through the same call.
local SCHEME = "x-apple.systempreferences:"

-- The bundle id of the System Settings app itself, used to launch it and to read
-- its Accessibility tree when focusing the search field.
local SETTINGS_BUNDLE = "com.apple.systempreferences"

function obj:init()
  self.panes = self.panes or {}
  return self
end

--- SystemSettings:configure(opts)
--- Method
--- Injects the pane catalog. opts.panes is the list from config/settingsPanes, each
--- entry a table with name, id, icon, and keywords. opts.deps is the scoped dependency
--- adapter, granted because the manifest declares open under needs.tools, and it is what
--- open below resolves the pane launcher against rather than a path named in this file.
--- Called once from the composition root. Returns self so it can chain after loadSpoon.
function obj:configure(opts)
  opts = opts or {}
  self.panes = opts.panes or {}
  self._deps = opts.deps
  self._searchRow = opts.searchRow
  self._appFocus = opts.appFocus
  self._appRun = type(opts.appRun) == "function" and opts.appRun or nil
  self._actions = self:_buildActions()
  return self
end

--- SystemSettings.actionName(paneName) -> string
--- The name a pane's action is reached by, its catalog name with every character that is not a
--- letter or a digit taken out, so General is systemsettings.General and Wi-Fi is
--- systemsettings.WiFi, a word a person writes in keymap.toml without quoting trouble.
function obj.actionName(paneName)
  return (tostring(paneName):gsub("[^%w]", ""))
end

--- SystemSettings:_buildActions() -> descriptors
--- Method
--- One action per pane, declared through provides.actions. Running one toggles System Settings
--- onto that pane, see paneToggle. A second press of a pane's key while System Settings shows
--- that pane hides the app, which is what Hyper and comma did as an app toggle before phase 6 of
--- the keymap plan, and a press while it shows another pane goes to this one instead.
---
--- Every descriptor names System Settings in app, so its chord shows on the launcher's System
--- Settings row and it is never a launcher row of its own. The pane rows the launcher lists are
--- launcherRows below, which open a pane and never hide the app, since a row picked from the
--- launcher while System Settings is in front must still navigate, and the toggle would hide it.
--- Same pane, two behaviours, so the row is not the action. A pane whose name leaves no word is
--- skipped.
function obj:_buildActions()
  local out = {}
  local self_ref = self
  for _, p in ipairs(self.panes or {}) do
    local name = obj.actionName(p.name)
    if name ~= "" and type(p.id) == "string" then
      local url = SCHEME .. p.id
      out[#out + 1] = {
        name = name,
        description = tostring(p.name) .. " settings",
        app = SETTINGS_BUNDLE,
        run = function() self_ref:paneToggle(url) end,
      }
    end
  end
  return out
end

--- SystemSettings:paneToggle(url) -> outcome
--- Method
--- The one place a pane action decides between hiding and going. System Settings is hidden only
--- when it is in front with a window and the pane this plugin last opened is this url, so a
--- second press of one pane's key hides it, and a press while another pane shows goes to this
--- one. Otherwise the pane is opened through lib/appfocus.lua and remembered. What a person
--- clicks inside System Settings is not seen, so a press after clicking to another pane by hand
--- may hide rather than go, the one case the rule cannot know. Answers "hidden", or the outcome
--- appfocus answers, or nil with no appfocus to open through.
function obj:paneToggle(url)
  -- Olm.app decides it with its own memory of the pane it last opened while it serves this plugin,
  -- step 6.11, and this side remembers too, so a press after the app quits goes where it would.
  if self:_inApp("toggle", { url = url }) then
    self._lastPaneURL = url
    return "inApp"
  end
  local app = hs.application.get(SETTINGS_BUNDLE)
  if app and app:isFrontmost() and #app:allWindows() > 0 and self._lastPaneURL == url then
    app:hide()
    return "hidden"
  end
  if not self._appFocus then return nil end
  self._lastPaneURL = url
  return self._appFocus.openURL(SETTINGS_BUNDLE, url)
end

-- Whether Olm.app took the work, the root's appRun, so the app opens the pane, decides the toggle
-- or focuses the search field while it serves systemsettings and runs, step 6.11.
function obj:_inApp(action, params)
  if not self._appRun then return false end
  local ok, sent = pcall(self._appRun, "systemsettings", action, params)
  return ok and sent == true
end

--- SystemSettings:actions() -> descriptors
--- Method
--- The descriptors built in configure, declared as provides.actions.
function obj:actions()
  return self._actions or {}
end

--- SystemSettings:rows()
--- Method
--- Turns the injected catalog into launcher row descriptors. Each row is pure data,
--- title, subTitle, icon, keywords, and a serializable item carrying only the
--- pane's URL, never a function, so it survives the native chooser round trip the
--- launcher relies on. Drawing the icon, a key into this plugin's manifest icons, and matching the keywords is
--- the launcher's job, this only supplies the values.
function obj:rows()
  local out = {}
  for _, p in ipairs(self.panes) do
    out[#out + 1] = {
      title = p.name,
      icon = p.icon,
      keywords = p.keywords,
      item = { kind = "settingsPane", url = SCHEME .. p.id },
    }
  end
  return out
end

--- SystemSettings:open(url)
--- Method
--- Opens a pane by its x-apple.systempreferences URL, the url from a row's item.
--- Navigates System Settings straight to that pane, launching it if needed.
--- Dispatched through the open binary rather than hs.urlevent.openURL, which
--- rejects this scheme because it carries no :// authority. open handles it, and
--- passing the URL as a task argument needs no shell quoting.
---
--- open is optional, so an unresolved path leaves the pane unreached, and the one thing
--- this method can still do about it is name the pane that was asked for, since choosing a
--- row that quietly does nothing reads as the launcher itself being broken.
function obj:open(url)
  if not (url and url ~= "") then return end
  -- Remembered for paneToggle, so a pane key pressed after a pane row was picked goes to its own
  -- pane rather than hiding the one the row opened.
  self._lastPaneURL = url
  if self:_inApp("open", { url = url }) then return end
  local openPath = self._deps and self._deps.path("open")
  if not openPath then
    log.w("no open, could not open the System Settings pane at " .. url)
    return
  end
  hs.task.new(openPath, nil, { url }):start()
end

-- Walk the Accessibility tree for the search field. System Settings renders its
-- sidebar search field near the top of the tree, so a depth limited search finds it
-- quickly and never wanders the whole SwiftUI hierarchy. A text field or a search
-- field role both count, since the sidebar search reports as one of the two across
-- macOS versions. Every Accessibility call is guarded, the tree is built lazily and
-- a node can vanish mid walk, so an error on one branch must not abort the search.
local function findSearchField(el, depth)
  if not el or depth > 14 then return nil end
  local okRole, role = pcall(function() return el:attributeValue("AXRole") end)
  if okRole and (role == "AXSearchField" or role == "AXTextField") then
    return el
  end
  local okKids, kids = pcall(function() return el:attributeValue("AXChildren") end)
  if okKids and kids then
    for _, child in ipairs(kids) do
      local found = findSearchField(child, depth + 1)
      if found then return found end
    end
  end
  return nil
end

--- SystemSettings:focusSearch()
--- Method
--- Opens System Settings and puts the cursor in its own search field, so the user
--- types into Apple's native search and gets the per setting results the flat pane
--- list cannot produce. The field appears only after the window is built, so this
--- polls the Accessibility tree for a short while rather than assuming it is ready.
--- If the field never appears the app is at least open and focused, which is the
--- graceful fallback, open plus one manual click rather than nothing.
---
--- Each step of the poll is held in a field on the spoon, and that is what keeps the poll
--- alive. A Hammerspoon timer is userdata whose finalizer stops it, so a pending step
--- nothing refers to can be collected and the chain simply stops partway with the window
--- open and the cursor nowhere. A field on the spoon outlives this method, where a local
--- would be reachable only from the timer that holds the closure, which is a cycle the
--- collector is free to take. One step is pending at a time, so one field is enough, and a
--- second call supersedes an earlier poll rather than racing it.
function obj:focusSearch()
  if self:_inApp("search") then return end
  hs.application.launchOrFocusByBundleID(SETTINGS_BUNDLE)
  local attempts = 0
  local function try()
    attempts = attempts + 1
    local app = hs.application.get(SETTINGS_BUNDLE)
    if app then
      local ax = hs.axuielement.applicationElement(app)
      local field = ax and findSearchField(ax, 0)
      if field then
        pcall(function() field:setAttributeValue("AXFocused", true) end)
        return
      end
    end
    if attempts < 25 then self._searchRetry = hs.timer.doAfter(0.15, try) end
  end
  if self._searchRetry then self._searchRetry:stop() end
  self._searchRetry = hs.timer.doAfter(0.25, try)
end

-- The descriptor name of the search row, the word its item has always carried. It is part of
-- the launcher's recency key for that row, special then this name, so renaming it would make
-- the launcher forget every time a person picked it.
local SEARCH_ROW = "searchSettings"

--- SystemSettings:launcherRows() -> rows
--- Method
--- The rows this plugin adds to the launcher's own catalog, declared as
--- provides.launcherRows. The search row first, then one row per pane. Each pane row opens its
--- pane and never hides the app, which is why it is a row here rather than the pane's action, see
--- _buildActions.
---
--- Every row is plain data and never a function, because the launcher hands each row to
--- hs.chooser and a row holding a function is silently dropped. Each item keeps the kind and
--- the identifying string it has always been remembered by, settingsPane with its url as the
--- key and special with the search row's name, since the launcher persists what was picked
--- under the kind joined to that string.
---
--- The panes take this plugin's own place in the list, defaults.launcherOrder, which ships
--- after every command, where the panes have always sat, since a row that only navigates
--- somewhere reads better below the rows that do something. The search row states its own
--- order in defaults.searchRow, since it does something and sits among the commands.
function obj:launcherRows()
  local out = {}
  local s = self._searchRow
  if type(s) == "table" and s.title then
    out[#out + 1] = {
      title = s.title, detail = s.detail, icon = s.icon, order = s.order,
      item = { kind = "special", name = SEARCH_ROW },
    }
  end
  for _, row in ipairs(self:rows()) do
    row.item.key = row.item.url
    out[#out + 1] = row
  end
  return out
end

--- SystemSettings:launcherRun(item)
--- Method
--- Run a chosen launcher row, declared as provides.launcherRun. A pane row carries its url and
--- opens it, and the search row focuses the search field. The launcher calls this after its
--- chooser has closed, on the same short delay every row waits for.
function obj:launcherRun(item)
  if not item then return end
  if item.url then
    self:open(item.url)
  elseif item.name == SEARCH_ROW then
    self:focusSearch()
  end
end

return obj
