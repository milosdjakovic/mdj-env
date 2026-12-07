--- === BrowserTabs.providers.safari ===
---
--- The Safari backend. Safari has its own dictionary rather than the Chromium one, so it is
--- its own file, and it owns its bundle identifier the way a provider owns knowledge of its
--- own backend. Three differences from Chromium shape the code. A tab's title is `name`, not
--- `title`. A window names its selected tab through `current tab`, an object, rather than an
--- active tab index, so the index is read back off that object. And a minimized window is
--- `miniaturized` here and `minimized` there.
---
--- Safari tabs carry no id at all, which is the reason tab identity across this whole spoon
--- is the bundle id plus the URL rather than a browser tab id. The consequence and its cost
--- are recorded in the spoon's AGENTS.md.

local spoonPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local function loadShared(name)
  local chunk, err = loadfile(spoonPath .. "../" .. name)
  if not chunk then
    error("BrowserTabs.providers.safari: failed to load " .. name .. ": " .. tostring(err))
  end
  return chunk()
end

local jxa = loadShared("jxa.lua")
local apps = loadShared("apps.lua")

local BUNDLE_ID = "com.apple.Safari"

-- Every tab of every window, names and URLs fetched in bulk so the cost is one Apple Event
-- per property per window. The running guard keeps a listing from ever launching Safari.
--
-- A window with no document is skipped. Safari keeps at least one window in its dictionary that
-- is not on screen at all, a leftover carrying a single Start Page tab, and it is invisible to
-- the accessibility layer, so a row offered for it can be chosen and then nothing happens, which
-- is one of the ways this tool looked like it was failing. The test is the document rather than
-- the `visible` flag, because a minimized window is not visible either, and neither is any window
-- of an application hidden with Command H, so filtering on that would throw away real tabs. A
-- window genuinely showing the Start Page still has a document, so this only ever drops the
-- phantom, all three cases measured rather than assumed.
local LIST = jxa.readScript("safari-list.js")  -- the JXA in scripts/, shared with Olm.app, step 7.10a

-- Select a tab and bring its window forward. The window is addressed by id through the shared
-- `windowById`, never by its position, for the reason recorded in jxa.lua, that both of the
-- writes below reorder the window list and a positional specifier would then be pointing at
-- another window. Raising the application is the caller's job.
--
-- A minimized window is restored, since raising the application leaves it in the Dock and the
-- whole thing then looks like it did nothing at all. Safari calls that state `miniaturized`, the
-- Standard Suite spelling, where the Chromium dictionary says `minimized`, which is the third
-- difference that earns this file its own copy of the activation. Ordering between the restore
-- and the reorder was measured both ways on this browser too, and neither is better once the
-- window is addressed by id.
--
-- The window's own name is read back afterwards and returned, since the caller has to find this
-- same window at the accessibility layer. Safari's window ids happen to be the window server's own
-- so the caller usually matches on those, but the name is what covers a window it cannot. Safari
-- names a window after its tab group as well as the selected tab, which is exactly why the tab's
-- title cannot stand in for this.
local ACTIVATE = jxa.readScript("safari-activate.js")  -- the JXA in scripts/, shared with Olm.app, step 7.10a

local P = { name = "Safari", bundleID = BUNDLE_ID }

function P.available()
  local path = hs.application.pathForBundleID(BUNDLE_ID)
  return path ~= nil and path ~= ""
end

function P.running()
  return apps.isRunning(BUNDLE_ID)
end

function P.listTabs(cb)
  jxa.run(LIST, { BUNDLE_ID }, cb)
end

function P.activate(tab, cb)
  local argv = { BUNDLE_ID, tostring(tab.windowID), tostring(tab.tabIndex), tostring(tab.url or "") }
  jxa.run(ACTIVATE, argv, function(data, err)
    if err then cb(false, err) return end
    cb(type(data) == "table" and data.ok == true, nil, type(data) == "table" and data or nil)
  end)
end

return P
