--- === Workspaces.engine ===
---
--- The mechanism, three questions and nothing else. Which displays are attached and what role
--- each plays. What is open right now, as a snapshot worth storing. And where each recorded
--- window goes when a layout is applied. It watches nothing, holds no state, and never launches,
--- closes, or hides anything. An app that is not running when a layout is applied is reported as
--- not open and left that way, which is the whole contract, a layout says where windows go and
--- never which windows should exist.
---
--- The earlier engine here was a watcher, recording every window move under a fingerprint of the
--- attached screens and putting windows back on its own after a dock or a wake. It was replaced
--- because remembering on its own meant remembering whatever macOS or an app last did, and the
--- correction surface for that was a chore nobody wanted. This one remembers only what a person
--- asked it to, when they asked.
---
--- DISPLAYS ARE NAMED BY ROLE, NEVER BY MONITOR. A display is the built in panel or an external
--- one, and externals are numbered left to right by position. So a layout knows a window was on
--- the external display, not that it was on one particular Dell, and the same layout applies in
--- front of any external monitor. The built in panel is recognised by the display UUID Apple
--- gives every Apple silicon built in panel, which is a constant rather than a per machine
--- value, with the display name as the fallback for an Intel machine, where the UUID differs and
--- the name is the only signal Hammerspoon exposes. hs.screen has no built in flag of its own.
---
--- FRAMES ARE FRACTIONS OF THE DISPLAY, NEVER POINTS. A window's frame is stored as a unit rect
--- of the visible frame of the display it sat on, so a layout taken in front of a 27 inch monitor
--- lands sensibly in front of a 24 inch one, and a different dock size or menu bar height moves
--- nothing off the display.

local E = {}

-- The pure half, shared with Olm.app's port through test/fixtures/workspaces.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "model.lua"))()

--------------------------------------------------------------------------------
-- Displays and roles
--------------------------------------------------------------------------------

E.externalRole = model.externalRole
E.topologyLabel = model.topologyLabel
E.roleLabel = model.roleLabel

local function rect(f) return { x = f.x, y = f.y, w = f.w, h = f.h } end

-- Every attached display as the model reads one, and the hs.screen behind each id.
local function screens()
  local list, byId = {}, {}
  for _, s in ipairs(hs.screen.allScreens()) do
    local f = s:fullFrame()
    list[#list + 1] = { id = s:id(), uuid = s:getUUID(), name = s:name(), x = f.x, y = f.y, w = f.w, h = f.h }
    byId[s:id()] = s
  end
  return list, byId
end

--- E.attached() -> { internal = bool, externals = n, byRole = { role = hs.screen }, screens }
--- The displays attached right now, the built in panel under "internal" and every other one
--- under an external role in left to right order. Read fresh on every call, since a snapshot and
--- an apply are each one person's key press and a cached answer could only ever be stale.
function E.attached()
  local list, byId = screens()
  local roles = model.roles(list)
  local byRole = {}
  for role, id in pairs(roles.byRole) do byRole[role] = byId[id] end
  return { internal = roles.internal, externals = roles.externals, byRole = byRole, screens = list }
end

--- E.availability(layout, attached) -> available, reason
--- Whether every display a layout places a window on is attached right now, model.availability.
function E.availability(layout, attached)
  return model.availability(layout, attached or E.attached())
end

--------------------------------------------------------------------------------
-- Windows
--------------------------------------------------------------------------------

-- A window worth recording or placing, standard and neither minimized nor fullscreen. Whose it
-- is, never Olm's own, is asked of the app before its windows are read. The id is asked for
-- first because a window object that outlived its window answers nil to everything.
local function placeable(win)
  if win == nil or not win:id() then return false end
  if not win:isStandard() then return false end
  if win:isMinimized() or win:isFullScreen() then return false end
  return true
end

--- E.snapshot() -> { topology = { internal, externals }, apps = { { bundle, name, windows } } }
--- What is open right now on the current Space, grouped by app and sorted by app name, each
--- window as the role of the display it sits on and its frame as a unit rect of that display's
--- visible frame. Each app's windows keep the order it answers them in, front to back, which is
--- the order apply falls back to when titles do not match.
---
--- Only regular apps are asked, the ones with a Dock icon, never every background process.
--- hs.window.allWindows asks every running process in turn, 138 of them here on 2026-12-01, and
--- took 1.66 seconds with Hammerspoon blocked throughout, where asking the 19 regular apps took
--- 0.07 and found the same windows bar Hammerspoon's own console.
function E.snapshot()
  local attached = E.attached()
  local roleOf = {}
  for role, s in pairs(attached.byRole) do roleOf[s:id()] = role end
  local byBundle, apps = {}, {}
  local windows = {}
  for _, app in ipairs(hs.application.runningApplications()) do
    if app:kind() == 1 and model.recordable(app:bundleID()) then
      for _, win in ipairs(app:allWindows() or {}) do windows[#windows + 1] = win end
    end
  end
  for _, win in ipairs(windows) do
    if placeable(win) then
      local app = win:application()
      local bundle = app and app:bundleID()
      local screen = win:screen()
      local role = bundle and screen and roleOf[screen:id()]
      if role then
        local entry = byBundle[bundle]
        if not entry then
          entry = { bundle = bundle, name = app:name() or bundle, windows = {} }
          byBundle[bundle] = entry
          apps[#apps + 1] = entry
        end
        entry.windows[#entry.windows + 1] = {
          title = win:title() or "",
          display = role,
          unit = model.unitRect(rect(win:frame()), rect(screen:frame())),
        }
      end
    end
  end
  model.sortApps(apps)
  return { topology = { internal = attached.internal, externals = attached.externals }, apps = apps }
end

-- Set a frame and read it back, landed as model.landed says.
local function place(win, f, list)
  if model.sameFrame(rect(win:frame()), f) then return true end
  win:setFrame(hs.geometry.rect(f.x, f.y, f.w, f.h), 0)
  return model.landed(rect(win:frame()), f, list)
end

-- The standard windows of every running instance of a bundle, front to back, and whether the
-- bundle is running at all, since an app with no window and an app that is closed are two
-- different answers on the report and one lookup answers both.
local function liveWindows(bundle)
  local out = {}
  local running = hs.application.applicationsForBundleID(bundle) or {}
  for _, app in ipairs(running) do
    for _, win in ipairs(app:allWindows() or {}) do
      if placeable(win) then out[#out + 1] = win end
    end
  end
  return out, #running > 0
end

--- E.apply(layout) -> report
--- Place every included app's windows where the layout recorded them and say what happened to
--- each app. The report is a list, in the layout's own order, of
---   { bundle, name, status, placed, recorded }
--- with status as model.status names it. Excluded apps are not in the report at all, since the
--- layout does not speak for them.
function E.apply(layout)
  local attached = E.attached()
  local report = {}
  for _, app in ipairs(layout.apps or {}) do
    -- A layout taken before Olm's own windows were left out may still name them, and they are
    -- passed over as if excluded, never moved.
    if not app.excluded and model.recordable(app.bundle) then
      local recorded = model.recorded(app)
      local row = { bundle = app.bundle, name = app.name or app.bundle, placed = 0, recorded = #recorded }
      local live, running = liveWindows(app.bundle)
      local missing, refused = 0, 0
      if running and #live > 0 then
        local titles, liveTitles = {}, {}
        for i, r in ipairs(recorded) do titles[i] = r.title or "" end
        for i, w in ipairs(live) do liveTitles[i] = w:title() or "" end
        for _, p in ipairs(model.pair(titles, liveTitles)) do
          local r, win = recorded[p[1]], live[p[2]]
          local screen = attached.byRole[r.display]
          if not screen then
            missing = missing + 1
          elseif place(win, model.fromUnit(r.unit, rect(screen:frame())), attached.screens) then
            row.placed = row.placed + 1
          else
            refused = refused + 1
          end
        end
      end
      row.status = model.status({ running = running, live = #live, placed = row.placed,
        recorded = #recorded, missing = missing, refused = refused })
      report[#report + 1] = row
    end
  end
  return report
end

return E
