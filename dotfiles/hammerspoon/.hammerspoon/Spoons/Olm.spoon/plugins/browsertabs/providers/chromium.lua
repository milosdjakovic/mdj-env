--- === BrowserTabs.providers.chromium ===
---
--- The Chromium family backend. Chrome, Brave, Edge, Vivaldi and Opera all ship the same
--- AppleScript dictionary, tabs carrying title and URL and a window carrying an active tab
--- index, so one implementation drives every one of them and five near identical files
--- would be copy paste rather than design.
---
--- That is why this file alone is a factory while the other providers are plain modules. A
--- provider owns knowledge of its own backend, and this backend is a dictionary shared by
--- many applications, so which application is genuinely a parameter. The composition root
--- names the concrete browsers by calling this once each. Nothing in here learns which
--- Chromium it is driving.

local spoonPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local function loadShared(name)
  local chunk, err = loadfile(spoonPath .. "../" .. name)
  if not chunk then
    error("BrowserTabs.providers.chromium: failed to load " .. name .. ": " .. tostring(err))
  end
  return chunk()
end

local jxa = loadShared("jxa.lua")
local apps = loadShared("apps.lua")

-- Every tab of every window, titles and URLs fetched in bulk so the cost is one Apple
-- Event per property per window rather than per tab. The running guard is belt and braces
-- over the engine's own check, because addressing a specifier on a quit app would launch
-- it, and being asked for its tabs must never start a browser. A window that throws is
-- skipped rather than failing the whole listing, so one bad window cannot hide the rest.
local LIST = jxa.readScript("chromium-list.js")  -- the JXA in scripts/, shared with Olm.app, step 7.10a

-- Select a tab and bring its window forward. The window is addressed by id through the shared
-- `windowById`, never by its position, for the reason recorded in jxa.lua, that both of the
-- writes below reorder the window list and a positional specifier would then be pointing at
-- another window. Raising the application is the caller's job, so this does not activate.
--
-- A minimized window is restored, since raising the application leaves it in the Dock and the
-- whole thing then looks like it did nothing at all. The Chromium dictionary calls that state
-- `minimized`, which is why restoring it belongs in each provider rather than in the engine,
-- Safari naming the same state something else. Ordering between the restore and the reorder was
-- measured both ways and neither is better once the window is addressed by id, so the reorder
-- goes last simply because the window order is the thing the raise then honours.
--
-- The window's own name is read back afterwards and returned, since the caller has to find this
-- same window at the accessibility layer and a Chromium window id means nothing there. It is read
-- after the tab switch so it names the tab that was asked for. Chrome elides a long one in the
-- middle with an ellipsis, which no accessibility title ever carries, so the caller cannot rely on
-- this alone and does not. That is measured, not assumed.
local ACTIVATE = jxa.readScript("chromium-activate.js")  -- the JXA in scripts/, shared with Olm.app, step 7.10a

--- The factory. opts.name is the human browser name and opts.bundleID its bundle
--- identifier, both required, since without them this file cannot know which Chromium the
--- root meant.
return function(opts)
  opts = opts or {}
  local name, bundleID = opts.name, opts.bundleID
  if type(name) ~= "string" or name == "" then
    error("BrowserTabs.providers.chromium: a name is required")
  end
  if type(bundleID) ~= "string" or bundleID == "" then
    error("BrowserTabs.providers.chromium: a bundleID is required")
  end

  local P = { name = name, bundleID = bundleID }

  function P.available()
    local path = hs.application.pathForBundleID(bundleID)
    return path ~= nil and path ~= ""
  end

  function P.running()
    return apps.isRunning(bundleID)
  end

  function P.listTabs(cb)
    jxa.run(LIST, { bundleID }, cb)
  end

  function P.activate(tab, cb)
    local argv = { bundleID, tostring(tab.windowID), tostring(tab.tabIndex), tostring(tab.url or "") }
    jxa.run(ACTIVATE, argv, function(data, err)
      if err then cb(false, err) return end
      cb(type(data) == "table" and data.ok == true, nil, type(data) == "table" and data or nil)
    end)
  end

  return P
end
