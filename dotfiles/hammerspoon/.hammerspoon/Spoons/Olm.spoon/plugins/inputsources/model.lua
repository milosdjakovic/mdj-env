-- The Input Sources list's pure half, step 6.8a of docs/PLAN-STANDALONE.md,
-- docs/DESIGN-APP-INPUT-SOURCES.md. Every answer here takes plain values, so Olm.app's port,
-- olm/Plugins/InputSources/Model.swift, is held to the same answers by
-- test/fixtures/inputsources/model.json, which test/inputsources-record.lua records. The order the
-- list is shown in is lib/recency's, recorded beside these.

local M = {}

M.LAYOUT = "Keyboard layout"
M.METHOD = "Input method"

--- M.sources(layouts, methods, current) -> list
--- Every enabled layout, then every enabled method, each { id, name, kind, icon, current }, a
--- source with no name named by its id. layouts and methods are { ids = {...}, names = {...} }, as
--- hs.keycodes answers them in two calls.
function M.sources(layouts, methods, current)
  local list = {}
  local function add(set, kind, icon)
    set = set or {}
    for i, id in ipairs(set.ids or {}) do
      list[#list + 1] = { id = id, name = (set.names or {})[i] or id, kind = kind, icon = icon,
                          current = id == current }
    end
  end
  add(layouts, M.LAYOUT, "layout")
  add(methods, M.METHOD, "method")
  return list
end

--- M.leadCurrent(list) -> list
--- The source in use moved first, the rest kept in order, where no recency is handed in.
function M.leadCurrent(list)
  for i, s in ipairs(list) do
    if s.current then
      table.insert(list, 1, table.remove(list, i))
      break
    end
  end
  return list
end

--- M.rows(list) -> rows
--- A row a source, the one in use In use and chosen, the rest saying their kind, and one inert row
--- when there is none.
function M.rows(list)
  local out = {}
  for _, s in ipairs(list or {}) do
    out[#out + 1] = {
      title = s.name,
      subTitle = s.current and "In use" or s.kind,
      icon = s.icon,
      chosen = s.current or nil,
      filterText = s.name,
      key = s.id,
      item = { id = "source", sourceID = s.id, name = s.name },
    }
  end
  if #out == 0 then
    out[1] = { title = "No input sources", subTitle = "System Settings lists none",
               icon = "layout", enabled = false, pinned = true, item = { id = "none" } }
  end
  return out
end

M.PLACEHOLDER = "Search input sources"

return M
