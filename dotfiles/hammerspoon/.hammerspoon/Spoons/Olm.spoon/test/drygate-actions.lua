-- The actions rule between a plugin's two halves. A Lua plugin whose list Olm.app also runs, a twin
-- under app/Plugins with the same id, names its list's actions in its manifest's surface, and the
-- app's half declares them in its Manifest's actions. Hammerspoon sends a list key to the app by
-- the Lua action's method name, lib/nav.lua's, and the keys share lists the actions pane's rows by
-- the same name, so an action the Swift half declares under another name is a key that does nothing
-- in the app and a row the pane cannot run. Local Servers' Rescan was refresh on one side and
-- refreshList on the other, found on 2026-12-07. So every Lua action of a twin must be declared by
-- the Swift half or answered by the stage itself, read from the cases of Stage.verb, and each one
-- that is not is a finding naming both files.
--
-- Pure Lua with no hs, so test/drygate.lua loads it.

local M = {}

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

--- M.methodMap(composeText) -> the root's navMethodFor, an action to the method name it routes to.
function M.methodMap(composeText)
  local map = {}
  local body = (composeText or ""):match("local navMethodFor = (%b{})") or ""
  for k, v in body:gmatch("(%w+)%s*=%s*\"(%w+)\"") do map[k] = v end
  return map
end

--- M.stageVerbs(stageText) -> the verbs Stage.verb answers itself, every case label of that function.
function M.stageVerbs(stageText)
  local verbs = {}
  local start = (stageText or ""):find("public func verb%(_ tool: String, _ name: String%)")
  if not start then return verbs end
  local stop = stageText:find("\n  }\n", start, true) or #stageText
  for line in stageText:sub(start, stop):gmatch("[^\n]+") do
    if line:match("^%s*case \"") then
      for name in line:gmatch("\"(%w+)\"") do verbs[name] = true end
    end
  end
  return verbs
end

--- M.swiftTwins(paths) -> by lowercased id, { file, actions }, from every Swift file under app/Plugins.
function M.swiftTwins(paths)
  local byDir = {}
  for _, path in ipairs(paths) do
    local dir = path:match("/app/Plugins/([^/]+)/[^/]+%.swift$")
    if dir then
      local text = read(path) or ""
      local entry = byDir[dir] or { ids = {}, actions = {}, files = {} }
      byDir[dir] = entry
      entry.files[#entry.files + 1] = path
      for id in text:gmatch('static let id = "(%w+)"') do entry.ids[#entry.ids + 1] = id end
      for a in text:gmatch('Action%(id: "(%w+)"') do entry.actions[a] = true end
    end
  end
  local twins = {}
  for dir, entry in pairs(byDir) do
    for _, id in ipairs(entry.ids) do twins[id:lower()] = { dir = dir, actions = entry.actions } end
  end
  return twins
end

--- M.check(manifests, twins, map, stageVerbs) -> list of { plugin, swift, action, method }, one per
--- Lua action of a twin the Swift half neither declares nor the stage answers. manifests is by
--- plugin folder, each { identity = string or nil, manifest = table }.
function M.check(manifests, twins, map, stageVerbs)
  local hits = {}
  local dirs = {}
  for dir in pairs(manifests) do dirs[#dirs + 1] = dir end
  table.sort(dirs)
  for _, dir in ipairs(dirs) do
    local m = manifests[dir].manifest
    local id = manifests[dir].identity or m.name or dir
    local twin = twins[id:lower()] or twins[dir:lower()]
    if twin and type(m.surface) == "table" then
      for _, extra in ipairs(m.surface.extra or {}) do
        local action = extra.action
        if type(action) == "string" then
          local method = map[action] or action
          if not twin.actions[method] and not stageVerbs[method] then
            hits[#hits + 1] = { plugin = dir, swift = twin.dir, action = action, method = method }
          end
        end
      end
    end
  end
  return hits
end

return M
