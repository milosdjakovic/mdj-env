-- The glyph icon rule over the Swift side. A glyph icon, Icon.glyph in OlmKit, is a mark drawn from
-- the patched Nerd Font in a brand's own colour, the one icon that keeps colours of its own outside
-- the one look. Milos chose it on 2026-12-07 for Local Servers' framework marks, docs/DESIGN-APP-
-- PROCESSES.md, on the condition that it stays a rule with a check rather than a door any list walks
-- through. So a Swift file naming Icon.glyph or building a Glyph is a finding unless it is the kit
-- that declares it, the stage that draws it, a check, or a list declared here as drawing glyph icons,
-- each with its reason. A new list joins by a line here, which is where the question is asked.
--
-- Pure Lua with no hs, so test/drygate.lua loads it.

local M = {}

-- The lists that declare glyph icons, and the files that must name the kind.
M.DECLARED = {
  ["app/Plugins/Processes/"] = "Local Servers, a framework's or a runtime's mark on each row",
  ["app/Sources/OlmKit/OlmKit.swift"] = "the kit that declares the kind",
  ["app/Sources/OlmCore/Stage.swift"] = "the stage that draws it",
  ["app/Sources/olm-fixtures/"] = "the checks",
}

--- M.applies(rel) -> whether the rule reads this file.
function M.applies(rel)
  if not (rel:match("^app/Sources/.+%.swift$") or rel:match("^app/Plugins/.+%.swift$")) then return false end
  for prefix in pairs(M.DECLARED) do
    if rel:sub(1, #prefix) == prefix then return false end
  end
  return true
end

local function codeOf(line)
  if line:match("^%s*//") then return nil end
  return (line:gsub("//.*$", ""))
end

--- M.scan(text) -> list of { line, source }, one per line naming a glyph icon.
function M.scan(text)
  local hits, n = {}, 0
  for l in (text .. "\n"):gmatch("(.-)\n") do
    n = n + 1
    local code = codeOf(l)
    if code and (code:find("%.glyph%s*%(") or code:find("[^%w_]Glyph%s*%(") or code:find("^Glyph%s*%(")) then
      hits[#hits + 1] = { line = n, source = (l:gsub("^%s+", "")) }
    end
  end
  return hits
end

function M.scanFile(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return M.scan(text)
end

return M
