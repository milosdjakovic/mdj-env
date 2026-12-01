--- === Workspaces.chooser ===
---
--- The surface, the command policy over the engine and the store. Take a new snapshot, look at
--- the layouts and see which apply here, go into one to apply it, update it from what is open
--- now, prune the apps it should not speak for, rename it, or delete it.
---
--- Every level is a presentation table, built lazily and pushed the moment a row drills into it,
--- and the shared stage owns the one window all of them show into. Choosing New snapshot, a
--- layout, Apps, an app, Rename, or Delete returns the level it leads to from select and the
--- stage pushes it, swapping the list in place with no window ever closing. Leaving a level,
--- every Back row, the confirm's own Keep, and the pop a successful rename, delete, remove, or
--- include lands on, all ride each level's own intercept, since a child returned from select can
--- only ever push, never pop, and cfg.stagePop is the one word that expresses leaving.
---
--- Saving a new snapshot is the one row that both leaves and arrives. It pops the name level
--- from inside select and then answers the new layout's own level, so the stage lands on the
--- layout just taken with its apps one row away, ready to prune, and Backspace from there goes
--- to the list rather than back to a name field for a snapshot that already exists.
---
--- Apply is a completion rather than a level. It places the windows and answers nothing, so the
--- window goes away and the report drawn by the root is what is left on screen.
---
--- This file talks to the engine and the store only through the injected api table, so it is pure
--- policy. The plugin composition root in init.lua builds that api.

local M = { name = "Workspaces.chooser" }

local log = hs.logger.new("Workspaces", "info")

local cfg = {}  -- injected across two calls, api from the plugin root, stage words from the wiring step


-- Every row is the model's, plugins/workspaces/model.lua, shared with Olm.app's port through
-- test/fixtures/workspaces, so the words on a row are written once.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "model.lua"))()

local function pop()
  if cfg.stagePop then cfg.stagePop() end
end

--------------------------------------------------------------------------------
-- Per level row suppliers
--------------------------------------------------------------------------------

-- The top level. New snapshot leads, since taking one is the reason to open this at all on a
-- fresh machine, then every layout, the ones that apply here first. The shared search filters
-- and ranks the layouts by name. Once something is typed the first row saves a snapshot under it,
-- pinned like New snapshot, so no query drops it and the list is never empty. It trails the
-- matches, so Enter on a typed name opens that layout, and leads when nothing matches, so Enter
-- saves the name typed, Milos's call of 2026-12-01.
local function topRows(query)
  local persists = cfg.api.persists()
  return model.topRows(persists, persists and cfg.api.here() or "", persists and cfg.api.list() or {},
    query, cfg.api.exists)
end

-- The name level for a new snapshot. The input field is the name, and with nothing typed the level
-- shows no row, the placeholder saying what to type, then one row, Save as the typed name, or a
-- disabled one while the name is already used, so a confirm can never write a bad one. No Back
-- row, since Backspace on an empty field leaves, stated by Milos on 2026-11-09.
local function newRows(query)
  return model.newRows(query, cfg.api.exists)
end

-- The apps of one layout, included first and the excluded as a tail, each saying where its
-- windows sit so an app recorded somewhere silly is visible as such before anybody prunes it.
local function appsRows(id)
  return model.appsRows(cfg.api.apps(id), cfg.api.icon)
end

-- One app. Back leads, so this level is safe to land on, and the one action it offers flips
-- whether the layout speaks for this app.
local appRows = model.appRows

-- The rename level. Same shape as the name level for a new snapshot, no row until a name is typed
-- and no Back row.
local function renameRows(id, query)
  local l = cfg.api.get(id)
  return model.renameRows(l and l.name or "", query, cfg.api.exists)
end

--------------------------------------------------------------------------------
-- Child levels, built lazily and pushed the moment a row drills into one
--------------------------------------------------------------------------------

-- Every child below shares one shape. rows reads whatever the level names, matcher is false
-- only where the field is input, a typed name or a confirm, and a level that is a list
-- inherits the shared search, and intercept is where a level that leaves for its parent answers for itself. The
-- disabled row guard is never written by hand, the stage's own gate answering for any row built
-- with enabled false before a presentation is ever asked.

local buildAppsChild, buildAppChild, buildRenameChild

-- The name level for a new snapshot, a child of the top level. Save leaves for the top level,
-- where the new layout is listed and everything it offers is in the actions pane, so it answers
-- from intercept and pops like Back does.
local function buildNewChild()
  return {
    placeholder = "Name for this snapshot",
    -- search-exempt, the field is the new snapshot's name being typed, input and not a search
    matcher = false,
    rows = newRows,
    onSelect = function() end,
    intercept = function(item)
      if item and item.nav == "back" then
        pop()
        return true
      end
      if item and item.act == "create" then
        local id, err = cfg.api.create(item.name)
        if not id then log.e("snapshot failed, " .. tostring(err)) end
        pop()
        return true
      end
      return false
    end,
  }
end

-- The apps list, a child of a layout. Nothing here mutates, so an app row is an ordinary push
-- through select and only Back rides the intercept.
buildAppsChild = function(id)
  return {
    placeholder = "Search apps in this layout",
    rows = function() return appsRows(id) end,
    onSelect = function(item)
      if item and item.nav == "app" then return buildAppChild(id, item.bundle, item.name, item.excluded) end
      return nil
    end,
    intercept = function(item)
      if item and item.nav == "back" then
        pop()
        return true
      end
      return false
    end,
  }
end

-- One app, a child of the apps list. A successful remove or include pops once, landing back on
-- the apps list, which rebuilds with the app moved to or from the excluded tail.
buildAppChild = function(id, bundle, name, excluded)
  return {
    placeholder = "",
    -- search-exempt, Back and the one action for this app, a two row choice like a confirm with nothing to search
    matcher = false,
    rows = function() return appRows(name, excluded) end,
    onSelect = function() end,
    intercept = function(item)
      if not item then return true end
      if item.nav == "back" then
        pop()
        return true
      end
      if item.act == "exclude" or item.act == "include" then
        local ok, err = cfg.api[item.act](id, bundle)
        if ok then pop() else log.e(item.act .. " failed, " .. tostring(err)) end
        return true
      end
      return false
    end,
  }
end

-- The rename level, a child of a layout. Keyed on the id rather than on a name frozen when it was
-- built, so the level it pops back onto reads the new name off the api on its next rows call.
buildRenameChild = function(id)
  return {
    -- Read when the level is pushed, so it names the layout as it is now, the way Display
    -- Profiles' rename names its profile.
    placeholder = model.renamePlaceholder((cfg.api.get(id) or {}).name),
    -- search-exempt, the field is the layout's new name being typed, input and not a search
    matcher = false,
    rows = function(query) return renameRows(id, query) end,
    onSelect = function() end,
    intercept = function(item)
      if not item then return true end
      if item.nav == "back" then
        pop()
        return true
      end
      if item.act == "saveRename" then
        local ok, err = cfg.api.rename(id, item.newName)
        if ok then pop() else log.e("rename failed, " .. tostring(err)) end
        return true
      end
      return false
    end,
  }
end

--------------------------------------------------------------------------------
-- Public control surface, dot called
--------------------------------------------------------------------------------

--- M.show() - present through the shared stage. cfg.stagePresent asks the registry for this
--- plugin's own presentation, the top level below, and hands it to the stage as a fresh stack, so
--- a reopen never resumes a previous drill.
function M.show()
  if cfg.stagePresent then cfg.stagePresent("workspaces") end
end

--- M.rows(query) -> list. The top level's own row supplier, named on the manifest's presentation
--- block as the contract's rows.
M.rows = topRows

--- M.intercept(item) -> boolean. The top level's own intercept. Save as the typed name takes the
--- snapshot, clears the field and keeps the list open, rebuilt from the top, so the new layout is
--- listed with the rest, Milos's call of 2026-12-01.
function M.intercept(item)
  if not (item and item.act == "create") then return false end
  local id, err = cfg.api.create(item.name)
  if not id then log.e("snapshot failed, " .. tostring(err)) end
  if cfg.stageSetQuery then cfg.stageSetQuery("") end
  return true
end

--- M.select(item) -> presentation or nil. The top level's own onSelect. New snapshot drills into
--- the name level, and a layout row applies the layout, since applying is what a layout is for and
--- everything else it offers is in the actions pane, decided by Milos on 2026-10-29,
--- docs/PLAN-ACTION-PANEL.md. The disabled status rows never reach here.
function M.select(item)
  if not item then return nil end
  if item.nav == "new" then return buildNewChild() end
  if item.nav == "layout" then
    local ok, err = cfg.api.apply(item.id)
    if not ok then log.e("apply failed, " .. tostring(err)) end
  end
  return nil
end

--------------------------------------------------------------------------------
-- The actions pane's verbs on a layout row, docs/PLAN-ACTION-PANEL.md
--------------------------------------------------------------------------------

-- The layout the highlighted row names, or nil. The panel runs a verb after putting the highlight
-- back on the row it was opened over, so this is the row the verb was chosen for.
local function highlightedLayout()
  local item = cfg.stageSelectedItem and cfg.stageSelectedItem()
  return type(item) == "table" and item.nav == "layout" and item.id or nil
end

local function redraw()
  if cfg.redrawPresented then cfg.redrawPresented("workspaces") end
end

--- M:isLayout(item) -> boolean. Whether the row the panel was opened over is a layout, which every
--- verb below needs. Colon called, since the root hands a surface method its module first.
function M:isLayout(item)
  return type(item) == "table" and item.nav == "layout"
end

--- M:updateLayout() - replaces what the highlighted layout records with the windows open now.
function M:updateLayout()
  local id = highlightedLayout()
  if not id then return end
  local ok, err = cfg.api.update(id)
  if not ok then log.e("update failed, " .. tostring(err)) end
  redraw()
end

--- M:editApps() - opens the highlighted layout's apps, where an app is left alone or taken back.
function M:editApps()
  local id = highlightedLayout()
  if id and cfg.stagePush then cfg.stagePush(buildAppsChild(id)) end
end

--- M:renameLayout() - opens the name field for the highlighted layout.
function M:renameLayout()
  local id = highlightedLayout()
  if id and cfg.stagePush then cfg.stagePush(buildRenameChild(id)) end
end

--- M:deleteLayout() - removes the highlighted layout, after the panel's own confirm.
function M:deleteLayout()
  local id = highlightedLayout()
  if not id then return end
  local ok, err = cfg.api.remove(id)
  if not ok then log.e("delete failed, " .. tostring(err)) end
  redraw()
end

--- M.placeholder() -> string. The field hint while the top level is current.
function M.placeholder()
  return "Search layouts"
end

--- M.scopeRows(rest) -> list. The launcher scoped to the layouts, the alias and a space, one
--- row per layout and choosing one applies it. This is the fast path, since applying is what a
--- layout is for and the manager above exists for everything else. A layout that cannot apply
--- here is still listed, disabled and saying what it needs, so the answer to why is it not
--- here is on the row rather than in a silence.
function M.scopeRows()
  local persists = cfg.api.persists()
  return model.scopeRows(persists, persists and cfg.api.list() or {})
end

--- M.applyScoped(item) - the launcher's own scope.run, handed the item a scope row carries.
--- Identical to choosing Apply inside the manager, since a layout chosen through the scoped
--- list means exactly what Apply means there.
function M.applyScoped(item)
  if not item or not item.id then return end
  local ok, err = cfg.api.apply(item.id)
  if not ok then log.e("apply failed, " .. tostring(err)) end
end

--- M:configure(opts) - merge injected deps across the two callers. The plugin composition root
--- injects api, the one seam over the engine and the store. The wiring step injects the whole
--- options table, which is where stagePresent and stagePop arrive.
--
-- Colon here, not dot, because both callers reach this submodule as chooser:configure(opts), the
-- plugin root directly and lib/wire.lua through the declared step. self arrives as M and the body
-- never names it.
function M:configure(opts)
  for k, v in pairs(opts or {}) do cfg[k] = v end
  return M
end

return M
