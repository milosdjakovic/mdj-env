--- === Workspaces.model ===
---
--- The pure half of Workspaces, everything that decides an answer from plain values, with no hs,
--- no file and no window. Display roles and their words, what a layout needs and whether that is
--- attached, unit rects and their rounding, where a window lands and whether it counts as landed,
--- how recorded windows pair with live ones, what an apply says per app, every change to the
--- layouts file, and every row the lists show. engine.lua, store.lua, chooser.lua and init.lua
--- call it, so test/workspaces-record.lua records the fixture Olm.app's port is held to from the
--- code this plugin runs, docs/DESIGN-APP-WORKSPACES.md.
---
--- Names are compared lowercased byte by byte, the way string.lower and < compare them, and every
--- sort breaks a tie on something unique, so two implementations answer one order.

local M = {}

M.VERSION = 2
M.BUILTIN_UUID = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
M.TOLERANCE = 5

-- Olm's own two processes. Neither is ever recorded or placed, since a snapshot taken from the
-- launcher would otherwise record the launcher itself, and an apply would move it.
M.OWN_BUNDLES = { ["org.hammerspoon.Hammerspoon"] = true, ["local.olm.Olm"] = true }

--- M.recordable(bundle) -> bool
--- Whether an app's windows belong in a layout, any app but Olm's own.
function M.recordable(bundle)
  return type(bundle) == "string" and bundle ~= "" and not M.OWN_BUNDLES[bundle]
end

local function lower(s) return tostring(s or ""):lower() end

function M.trim(s)
  return ((s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function countLabel(n, one, many)
  return n .. " " .. (n == 1 and one or many)
end
M.countLabel = countLabel

--------------------------------------------------------------------------------
-- Displays and roles
--------------------------------------------------------------------------------

--- M.isBuiltin(uuid, name) -> bool
--- The built in panel, by the UUID every Apple silicon built in panel shares, or by its name on
--- an Intel machine, where the name is the only signal.
function M.isBuiltin(uuid, name)
  if uuid == M.BUILTIN_UUID then return true end
  name = name or ""
  return name:find("Built%-in") ~= nil or name == "Color LCD"
end

--- M.externalRole(i) -> string
--- The role name of the i-th external display counted left to right, "external" for the first
--- so the common single external case reads plainly in the file.
function M.externalRole(i)
  return i == 1 and "external" or ("external" .. i)
end

--- M.roles(screens) -> { internal = bool, externals = n, byRole = { role = id } }
--- screens is a list of { id, uuid, name, x, y }, x and y the full frame's origin. The first
--- built in panel is internal, every other display an external role counted left to right, then
--- top to bottom, then by id.
function M.roles(screens)
  local internal, externals = nil, {}
  for _, s in ipairs(screens or {}) do
    if not internal and M.isBuiltin(s.uuid, s.name) then internal = s else externals[#externals + 1] = s end
  end
  table.sort(externals, function(a, b)
    if a.x ~= b.x then return a.x < b.x end
    if a.y ~= b.y then return a.y < b.y end
    return tostring(a.id) < tostring(b.id)
  end)
  local byRole = {}
  if internal then byRole.internal = internal.id end
  for i, s in ipairs(externals) do byRole[M.externalRole(i)] = s.id end
  return { internal = internal ~= nil, externals = #externals, byRole = byRole }
end

--- M.topologyLabel(t) -> string
--- A topology in words, for a row's detail. t is { internal = bool, externals = n }.
function M.topologyLabel(t)
  t = t or {}
  local n = t.externals or 0
  local ext
  if n == 1 then ext = "one external display"
  elseif n == 2 then ext = "two external displays"
  elseif n > 2 then ext = n .. " external displays" end
  if t.internal and n == 0 then return "the built in display only" end
  if t.internal then return "the built in display and " .. ext end
  if n == 0 then return "no display" end
  return ext .. ", lid closed"
end

--- M.roleLabel(role) -> string
function M.roleLabel(role)
  if role == "internal" then return "the built in display" end
  if role == "external" then return "the external display" end
  local n = tonumber((role or ""):match("^external(%d+)$"))
  if n then
    local ordinal = ({ "second", "third", "fourth" })[n - 1] or (n .. "th")
    return "the " .. ordinal .. " external display"
  end
  return "an unknown display"
end

-- What a layout needs from the displays, the roles its included windows sit on.
local function rolesNeeded(layout)
  local needsInternal, externals = false, 0
  for _, app in ipairs(layout.apps or {}) do
    if not app.excluded then
      for _, w in ipairs(app.windows or {}) do
        if w.display == "internal" then needsInternal = true end
        local n = w.display == "external" and 1 or tonumber((w.display or ""):match("^external(%d+)$"))
        if n and n > externals then externals = n end
      end
    end
  end
  return needsInternal, externals
end

--- M.availability(layout, attached) -> available, reason
--- Whether every display a layout places a window on is attached, attached being
--- { internal = bool, externals = n }. The reason names what is missing.
function M.availability(layout, attached)
  local needsInternal, externals = rolesNeeded(layout)
  if needsInternal and not attached.internal then
    return false, "needs the built in display"
  end
  if externals > (attached.externals or 0) then
    if externals == 1 then return false, "needs an external display" end
    return false, "needs " .. externals .. " external displays"
  end
  return true
end

--------------------------------------------------------------------------------
-- Frames
--------------------------------------------------------------------------------

function M.round4(v)
  return math.floor((tonumber(v) or 0) * 10000 + 0.5) / 10000
end

--- M.unitRect(frame, visible) -> { x, y, w, h }
--- A window's frame as a fraction of its display's visible frame, rounded to four places, what
--- hs.screen:toUnitRect answers before the rounding.
function M.unitRect(f, v)
  return {
    x = M.round4((f.x - v.x) / v.w), y = M.round4((f.y - v.y) / v.h),
    w = M.round4(f.w / v.w), h = M.round4(f.h / v.h),
  }
end

--- M.fromUnit(unit, visible) -> { x, y, w, h }
--- Where a recorded window goes on a display, hs.screen:fromUnitRect's arithmetic.
function M.fromUnit(u, v)
  return { x = v.x + u.x * v.w, y = v.y + u.y * v.h, w = u.w * v.w, h = u.h * v.h }
end

function M.sameFrame(a, b)
  local t = M.TOLERANCE
  return math.abs(a.x - b.x) <= t and math.abs(a.y - b.y) <= t
    and math.abs(a.w - b.w) <= t and math.abs(a.h - b.h) <= t
end

--- M.screenAt(screens, x, y) -> id or nil
--- The display whose full frame holds a point, screens a list of { id, x, y, w, h }.
function M.screenAt(screens, x, y)
  for _, s in ipairs(screens or {}) do
    if x >= s.x and x < s.x + s.w and y >= s.y and y < s.y + s.h then return s.id end
  end
  return nil
end

--- M.landed(after, wanted, screens) -> bool
--- Whether a window read back after a move counts as placed. An app with a grid of its own, a
--- terminal snapping to cell boundaries or a window with a minimum size, never answers the exact
--- frame, so a readback off by more than the tolerance still counts as landed as long as it
--- landed on the display that was asked for. Only a window pushed onto some other display is a
--- refusal.
function M.landed(after, wanted, screens)
  if M.sameFrame(after, wanted) then return true end
  local w = M.screenAt(screens, wanted.x + wanted.w / 2, wanted.y + wanted.h / 2)
  local g = M.screenAt(screens, after.x + after.w / 2, after.y + after.h / 2)
  return w ~= nil and w == g
end

local function validUnit(u)
  if type(u) ~= "table" then return false end
  return type(u.x) == "number" and type(u.y) == "number" and type(u.w) == "number" and type(u.h) == "number"
end

--- M.recorded(app) -> list
--- The windows of an app a layout can place, a valid unit and a display named.
function M.recorded(app)
  local out = {}
  for _, w in ipairs(app.windows or {}) do
    if validUnit(w.unit) and type(w.display) == "string" then out[#out + 1] = w end
  end
  return out
end

--- M.pair(recordedTitles, liveTitles) -> { { r, l } }
--- Pair recorded windows with live ones by index. A title that matches exactly wins first, so
--- two Chrome windows go back to their own places rather than swapping, and whatever is left is
--- paired in order, front to back on both sides, since a title that changed with the tab is
--- still most likely the same window in the same place in the stack.
function M.pair(recorded, live)
  local out, usedLive, usedRec = {}, {}, {}
  for ri, title in ipairs(recorded) do
    for li, lt in ipairs(live) do
      if not usedLive[li] and (title or "") ~= "" and lt == title then
        out[#out + 1] = { ri, li }
        usedLive[li], usedRec[ri] = true, true
        break
      end
    end
  end
  local li = 1
  for ri in ipairs(recorded) do
    if not usedRec[ri] then
      while li <= #live and usedLive[li] do li = li + 1 end
      if li > #live then break end
      out[#out + 1] = { ri, li }
      usedLive[li] = true
    end
  end
  return out
end

--- M.status(c) -> string
--- What an apply did for one app, c = { running, live, placed, recorded, missing, refused }.
---   "placed"      every recorded window found a live one and landed,
---   "partial"     some did,
---   "notOpen"     the app is not running, and it is left that way,
---   "noWindow"    the app is running with no standard window to place,
---   "noDisplay"   its windows sit on a display that is not attached,
---   "refused"     macOS would not put the window where it was asked.
function M.status(c)
  if not c.running then return "notOpen" end
  if (c.live or 0) == 0 then return "noWindow" end
  if c.placed == c.recorded then return "placed" end
  if c.placed > 0 then return "partial" end
  if (c.missing or 0) > 0 then return "noDisplay" end
  if (c.refused or 0) > 0 then return "refused" end
  return "partial"
end

--- M.statusDetail(row) -> string
--- What each apply outcome says on the report, one short phrase per app.
function M.statusDetail(row)
  if row.status == "placed" then
    return row.recorded == 1 and "placed" or (row.recorded .. " windows placed")
  elseif row.status == "partial" then
    return row.placed .. " of " .. row.recorded .. " windows placed"
  elseif row.status == "notOpen" then
    return "not open"
  elseif row.status == "noWindow" then
    return "open, no window"
  elseif row.status == "noDisplay" then
    return "its display is not attached"
  elseif row.status == "refused" then
    return "would not move"
  end
  return ""
end

--- M.report(name, rows) -> { title, rows = { { bundle, label, detail, dim } } } or nil
--- The report an apply shows, only the apps not placed in full, nil when everything landed.
function M.report(name, rows)
  local out = {}
  for _, r in ipairs(rows) do
    if r.status ~= "placed" then
      out[#out + 1] = { bundle = r.bundle, label = r.name, detail = M.statusDetail(r), dim = r.status == "notOpen" }
    end
  end
  if #out == 0 then return nil end
  return { title = name .. ", not placed", rows = out }
end

--- M.sortApps(apps)
--- A snapshot's apps by name, then bundle.
function M.sortApps(apps)
  table.sort(apps, function(a, b)
    local la, lb = lower(a.name), lower(b.name)
    if la ~= lb then return la < lb end
    return tostring(a.bundle) < tostring(b.bundle)
  end)
  return apps
end

--------------------------------------------------------------------------------
-- The layouts file, every change as a function of the whole table
--------------------------------------------------------------------------------

--- M.validFile(read) -> bool
--- Whether what was read is this file's shape, a table with a layouts list.
function M.validFile(read)
  return type(read) == "table" and type(read.layouts) == "table"
end

local function byName(a, b)
  local la, lb = lower(a.name), lower(b.name)
  if la ~= lb then return la < lb end
  if tostring(a.name) ~= tostring(b.name) then return tostring(a.name) < tostring(b.name) end
  return tostring(a.id) < tostring(b.id)
end

--- M.list(all) -> list
--- Every layout with an id, by name.
function M.list(all)
  local out = {}
  for _, layout in ipairs(all.layouts) do
    if type(layout) == "table" and type(layout.id) == "string" then out[#out + 1] = layout end
  end
  table.sort(out, byName)
  return out
end

function M.get(all, id)
  if not id then return nil end
  for _, layout in ipairs(all.layouts) do
    if type(layout) == "table" and layout.id == id then return layout end
  end
  return nil
end

function M.nameExists(all, name)
  for _, layout in ipairs(all.layouts) do
    if type(layout) == "table" and layout.name == name then return true end
  end
  return false
end

local function validSnapshot(snapshot)
  return type(snapshot) == "table" and type(snapshot.topology) == "table" and type(snapshot.apps) == "table"
end

local function topologyOf(snapshot)
  return { internal = snapshot.topology.internal == true, externals = snapshot.topology.externals or 0 }
end

--- M.add(all, name, snapshot, id, taken) -> id or nil, message
--- A new layout named by the person, filled from a snapshot, its id and its moment handed in.
function M.add(all, name, snapshot, id, taken)
  name = M.trim(name)
  if name == "" then return nil, "name is empty" end
  if M.nameExists(all, name) then return nil, "name already used" end
  if not validSnapshot(snapshot) then return nil, "not a snapshot" end
  local layout = { id = id, name = name, taken = taken, topology = topologyOf(snapshot), apps = {} }
  for _, app in ipairs(snapshot.apps) do
    layout.apps[#layout.apps + 1] = { bundle = app.bundle, name = app.name, excluded = false, windows = app.windows }
  end
  all.layouts[#all.layouts + 1] = layout
  return id
end

--- M.update(all, id, snapshot, taken) -> true or false, message
--- Replace what a layout records with a fresh snapshot, keeping its name and its exclusions. An
--- app excluded before stays excluded, with the new windows when it is open now and the old ones
--- when it is not, carried at the end in the layout's own order, so an update never resurrects a
--- pruned app and including it again always has something to place. An app that was included
--- and is not open now leaves the layout, which is what replacing the record means.
function M.update(all, id, snapshot, taken)
  local layout = M.get(all, id)
  if not layout then return false, "layout not found" end
  if not validSnapshot(snapshot) then return false, "not a snapshot" end
  local excludedBefore, order = {}, {}
  for _, app in ipairs(layout.apps or {}) do
    if app.excluded and not excludedBefore[app.bundle] then
      excludedBefore[app.bundle] = app
      order[#order + 1] = app.bundle
    end
  end
  local apps, seen = {}, {}
  for _, app in ipairs(snapshot.apps) do
    seen[app.bundle] = true
    apps[#apps + 1] = { bundle = app.bundle, name = app.name,
      excluded = excludedBefore[app.bundle] ~= nil, windows = app.windows }
  end
  for _, bundle in ipairs(order) do
    if not seen[bundle] then apps[#apps + 1] = excludedBefore[bundle] end
  end
  layout.apps = apps
  layout.topology = topologyOf(snapshot)
  layout.taken = taken
  return true
end

function M.setExcluded(all, id, bundle, excluded)
  local layout = M.get(all, id)
  if not layout then return false, "layout not found" end
  for _, app in ipairs(layout.apps or {}) do
    if app.bundle == bundle then
      app.excluded = excluded == true
      return true
    end
  end
  return false, "that app is not in this layout"
end

function M.rename(all, id, newName)
  newName = M.trim(newName)
  if newName == "" then return false, "name is empty" end
  local layout = M.get(all, id)
  if not layout then return false, "layout not found" end
  if layout.name == newName then return true end
  if M.nameExists(all, newName) then return false, "name already used" end
  layout.name = newName
  return true
end

function M.remove(all, id)
  for i, layout in ipairs(all.layouts) do
    if type(layout) == "table" and layout.id == id then
      table.remove(all.layouts, i)
      return true
    end
  end
  return false, "layout not found"
end

--------------------------------------------------------------------------------
-- What the lists read
--------------------------------------------------------------------------------

--- M.summaries(all, attached) -> list
--- Every layout as a row reads it, available ones first, then by name.
function M.summaries(all, attached)
  local out = {}
  for _, layout in ipairs(M.list(all)) do
    local included, excluded = 0, 0
    for _, app in ipairs(layout.apps or {}) do
      if app.excluded then excluded = excluded + 1 else included = included + 1 end
    end
    local available, reason = M.availability(layout, attached)
    out[#out + 1] = {
      id = layout.id, name = layout.name, taken = layout.taken,
      topology = M.topologyLabel(layout.topology),
      apps = included, excluded = excluded, available = available, reason = reason,
    }
  end
  table.sort(out, function(a, b)
    if a.available ~= b.available then return a.available end
    return byName(a, b)
  end)
  return out
end

--- M.apps(layout) -> list
--- One layout's apps, each with its name, whether it is excluded, its window count and where
--- its windows sit, the included ones first and then by name.
function M.apps(layout)
  local out = {}
  for _, app in ipairs((layout or {}).apps or {}) do
    local displays, seen = {}, {}
    for _, w in ipairs(app.windows or {}) do
      if type(w.display) == "string" and not seen[w.display] then
        seen[w.display] = true
        displays[#displays + 1] = M.roleLabel(w.display)
      end
    end
    out[#out + 1] = {
      bundle = app.bundle, name = app.name or app.bundle, excluded = app.excluded == true,
      windows = #(app.windows or {}), displays = table.concat(displays, " and "),
    }
  end
  table.sort(out, function(a, b)
    if a.excluded ~= b.excluded then return b.excluded end
    local la, lb = lower(a.name), lower(b.name)
    if la ~= lb then return la < lb end
    return tostring(a.bundle) < tostring(b.bundle)
  end)
  return out
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

-- Every row searches its title alone. A subtitle here is a status, a count or a sentence about
-- what the row does, so filterText is the title, the vocabulary in lib/chooser/rank.lua.
local function row(title, subTitle, icon, item, enabled, pinned)
  return { title = title, subTitle = subTitle, icon = icon, item = item, enabled = enabled,
    filterText = title, pinned = pinned }
end
M.row = row

function M.backRow()
  return row("Back", "", "back", { nav = "back" }, true, true)
end

--- M.topRows(persists, here, summaries, query, exists) -> rows
--- New snapshot leads, pinned, then every layout, the ones that apply here first. Once a name is
--- typed, New snapshot gives way to Save as that name, a fallback row, so the shared search shows
--- it only when no layout matches, Milos's call of 2026-12-01. A name already used answers a
--- disabled fallback, so a save can never write a second layout of that name.
function M.topRows(persists, here, summaries, query, exists)
  if not persists then
    return { row("Nothing can be stored", "No file was given for layouts to live in",
      "warn", { noop = true }, false, true) }
  end
  local name = M.trim(query or "")
  local first
  if name == "" then
    first = row("New snapshot", "Record where every window sits on " .. here, "new", { nav = "new" }, true, true)
  elseif exists and exists(name) then
    first = row("Name already used", "Choose a name no other layout has", "warn", { noop = true }, false)
    first.fallback = true
  else
    first = row("Save as '" .. name .. "'", "Record where every window sits on " .. here, "new",
      { act = "create", name = name }, true)
    first.fallback = true
  end
  local out = { first }
  for _, l in ipairs(summaries) do
    local sub
    if l.available then
      sub = "Applies here, " .. countLabel(l.apps, "app", "apps") .. ", taken on " .. l.topology
    else
      sub = "Not here, it " .. l.reason .. ", taken on " .. l.topology
    end
    out[#out + 1] = row(l.name, sub, l.available and "available" or "unavailable",
      { nav = "layout", id = l.id }, true)
  end
  return out
end

--- M.newRows(query, exists) -> rows
--- The name level for a new snapshot, no row until a name is typed.
function M.newRows(query, exists)
  local name = M.trim(query)
  if name == "" then return {} end
  if exists(name) then
    return { row("Name already used", "Choose a name no other layout has", "warn", { noop = true }, false) }
  end
  return { row("Save as '" .. name .. "'", "Record where every window sits now", "save",
    { act = "create", name = name }, true) }
end

--- M.appsRows(apps, iconFor) -> rows
--- One layout's apps, Back first. iconFor answers an app's own icon or nil, and a row with none
--- wears the generic app mark.
function M.appsRows(apps, iconFor)
  local out = { M.backRow() }
  if #apps == 0 then
    out[#out + 1] = row("Nothing recorded here", "Update the snapshot with some windows open",
      "hint", { noop = true }, false, true)
    return out
  end
  for _, a in ipairs(apps) do
    local detail
    if a.excluded then
      detail = "Excluded, this layout leaves it alone"
    else
      detail = countLabel(a.windows, "window", "windows") .. " on " .. a.displays
    end
    local icon = iconFor and iconFor(a.bundle) or nil
    out[#out + 1] = { title = a.name, subTitle = detail, image = icon, icon = icon == nil and "app" or nil,
      item = { nav = "app", bundle = a.bundle, name = a.name, excluded = a.excluded },
      enabled = true, filterText = a.name }
  end
  return out
end

--- M.appRows(name, excluded) -> rows
function M.appRows(name, excluded)
  if excluded then
    return {
      M.backRow(),
      row("Include '" .. name .. "' again", "Place its windows when this layout is applied",
        "include", { act = "include" }, true),
    }
  end
  return {
    M.backRow(),
    row("Remove '" .. name .. "'", "Leave this app alone when this layout is applied",
      "remove", { act = "exclude" }, true),
  }
end

--- M.renameRows(current, query, exists) -> rows
function M.renameRows(current, query, exists)
  local newName = M.trim(query)
  if newName == "" then return {} end
  if newName ~= current and exists(newName) then
    return { row("Name already used", "Choose a name no other layout has", "warn", { noop = true }, false) }
  end
  return { row("Save as '" .. newName .. "'", "Rename '" .. current .. "'", "save",
    { act = "saveRename", newName = newName }, true) }
end

--- M.renamePlaceholder(name) -> string
function M.renamePlaceholder(name)
  return "New name for '" .. (name or "this layout") .. "'"
end

--- M.scopeRows(persists, summaries) -> rows
--- The launcher scoped to the layouts, one row per layout, choosing one applies it.
function M.scopeRows(persists, summaries)
  if not persists then
    return { row("Nothing can be stored", "No place was given for layouts to live in", "warn", { noop = true }, false, true) }
  end
  local out = {}
  for _, l in ipairs(summaries) do
    if l.available then
      out[#out + 1] = row(l.name, "Apply, " .. countLabel(l.apps, "app", "apps") .. ", taken on " .. l.topology,
        "available", { id = l.id }, true)
    else
      out[#out + 1] = row(l.name, "Not here, it " .. l.reason, "unavailable", { noop = true }, false)
    end
  end
  if #out == 0 then
    out[#out + 1] = row("No layout to apply", "Open Workspaces and take a snapshot", "hint", { noop = true }, false, true)
  end
  return out
end

return M
