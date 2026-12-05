-- Display Profiles' pure half, step 7.1a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DISPLAY-PROFILES.md.
-- How a displayplacer command and `displayplacer list` are read, how a profile is matched against
-- the attached displays, how a command splits into the arguments the app runs it with, the rows of
-- every level and the name check, plain values in and out. engine.lua, store.lua and chooser.lua
-- call it, and Olm.app's port, app/Plugins/DisplayProfiles/Model.swift, is held to the same answers
-- by test/fixtures/displayprofiles/model.json, which test/displayprofiles-record.lua records.

local M = {}

--- M.trim(s) -> string, leading and trailing whitespace gone, "" for nil.
function M.trim(s)
  return ((s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

--- M.commandIds(command) -> list
--- The id tokens a command names, in order, each once. A screen spec is `id:<token> ...` and the
--- token runs to the next space, so an origin with parentheses does not interfere.
function M.commandIds(command)
  local out, seen = {}, {}
  for id in (command or ""):gmatch("id:(%S+)") do
    if not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

--- M.signature(ids) -> string, the ids sorted and joined with +, the loop guard's key.
function M.signature(ids)
  local list = {}
  for i, id in ipairs(ids) do list[i] = id end
  table.sort(list)
  return table.concat(list, "+")
end

--- M.prepare(profiles) -> prepared, ignored
--- Each profile that names an id, with its ids, count and signature, in order, and the names of the
--- ones that name none, which are left out.
function M.prepare(profiles)
  local out, ignored = {}, {}
  for _, p in ipairs(profiles or {}) do
    local ids = M.commandIds(p.command)
    if #ids == 0 then
      ignored[#ignored + 1] = tostring(p.name)
    else
      out[#out + 1] = { name = p.name or "?", command = p.command, ids = ids, count = #ids,
        signature = M.signature(ids) }
    end
  end
  return out, ignored
end

--- M.attached(listOutput) -> { ids, count }
--- The displays `displayplacer list` printed, every persistent and serial id sorted, so a profile
--- written with either kind matches, and the count of screens, one per persistent id.
function M.attached(out)
  local set, count = {}, 0
  for id in (out or ""):gmatch("Persistent screen id: (%S+)") do
    set[id] = true
    count = count + 1
  end
  for id in (out or ""):gmatch("Serial screen id: (%S+)") do
    set[id] = true
  end
  local ids = {}
  for id in pairs(set) do ids[#ids + 1] = id end
  table.sort(ids)
  return { ids = ids, count = count }
end

--- M.match(prepared, ids, count) -> index or nil
--- The first prepared profile naming exactly count screens, every one of them among ids.
function M.match(prepared, ids, count)
  local set = {}
  for _, id in ipairs(ids or {}) do set[id] = true end
  for i, p in ipairs(prepared or {}) do
    if p.count == count then
      local all = true
      for _, id in ipairs(p.ids) do
        if not set[id] then
          all = false
          break
        end
      end
      if all then return i end
    end
  end
  return nil
end

--- M.currentCommand(listOutput) -> string or nil, the command `displayplacer list` ends with.
function M.currentCommand(out)
  return (out or ""):match("\n(displayplacer [^\n]+)%s*$")
end

--- M.parseDisplays(command) -> list
--- One entry per quoted screen spec, { id, res, hz, origin, main }, main the screen at origin 0,0,
--- which is how these commands place the main display.
function M.parseDisplays(command)
  local out = {}
  for spec in (command or ""):gmatch('"([^"]+)"') do
    local id = spec:match("id:(%S+)")
    if id then
      local origin = spec:match("origin:%(([^)]+)%)") or ""
      out[#out + 1] = { id = id, res = spec:match("res:(%S+)"), hz = spec:match("hz:(%S+)"),
        origin = origin, main = origin == "0,0" }
    end
  end
  return out
end

--- M.args(command) -> list or nil
--- The arguments the app runs displayplacer with, never a shell: the words after a first word that
--- is displayplacer or a path ending in it, a word's double or single quoted parts joined as a shell
--- joins them. nil for a command a shell would read as more than one displayplacer run, any of
--- ; & | < > ` $ ( ) or a backslash outside quotes, a quote left open, or a $ or ` or backslash inside
--- double quotes, so the app never runs a command the Lua would run differently.
function M.args(command)
  local words, word, inWord = {}, {}, false
  local i, n = 1, #(command or "")
  while i <= n do
    local c = command:sub(i, i)
    if c == '"' or c == "'" then
      local close = command:find(c, i + 1, true)
      if not close then return nil end
      local inner = command:sub(i + 1, close - 1)
      if c == '"' and inner:find("[%$`\\]") then return nil end
      word[#word + 1] = inner
      inWord = true
      i = close + 1
    elseif c:match("%s") then
      if inWord then
        words[#words + 1] = table.concat(word)
        word, inWord = {}, false
      end
      i = i + 1
    elseif c:match("[;&|<>`%$%(%)\\]") then
      return nil
    else
      word[#word + 1] = c
      inWord = true
      i = i + 1
    end
  end
  if inWord then words[#words + 1] = table.concat(word) end
  local first = words[1]
  if not first or not (first == "displayplacer" or first:match("/displayplacer$")) then return nil end
  table.remove(words, 1)
  if #words == 0 then return nil end
  return words
end

--- M.checkName(newName, names, oldName) -> nil or the reason
--- A name a capture or a rename may take: something left after trimming, and no other profile's,
--- the profile's own name allowed on a rename.
function M.checkName(newName, names, oldName)
  newName = M.trim(newName)
  if newName == "" then return "name is empty" end
  if newName == oldName then return nil end
  for _, name in ipairs(names or {}) do
    if name == newName then return "name already used" end
  end
  return nil
end

-- Every row searches its title alone, since a subtitle here is a status or a sentence.
local function row(title, subTitle, icon, item, enabled, pinned)
  return { title = title, subTitle = subTitle, icon = icon, item = item, enabled = enabled,
    filterText = title, pinned = pinned }
end

--- M.backRow() -> the Back row, pinned.
function M.backRow()
  return row("Back", "", "back", { nav = true, to = "back" }, true, true)
end

local function namesOf(profiles)
  local out = {}
  for i, p in ipairs(profiles or {}) do out[i] = p.name end
  return out
end

--- M.topRows(profiles, active) -> rows
--- The profile list, profiles merged { name, command, editable }, active the name in force or nil.
--- With none in force a pinned capture row leads.
function M.topRows(profiles, active)
  local out = {}
  if not active then
    out[#out + 1] = row("Capture current arrangement", "The displays attached now match no profile",
      "capture", { nav = true, to = "capture" }, true, true)
  end
  for _, p in ipairs(profiles or {}) do
    local isActive = p.name == active
    local n = #M.parseDisplays(p.command)
    local sub = (isActive and "In use, " or "") .. n .. (n == 1 and " display" or " displays")
    local r = row(p.name, sub, "profile", { nav = true, to = "profile", name = p.name }, true)
    r.chosen = isActive or nil
    out[#out + 1] = r
  end
  return out
end

--- M.displaysRows(profile) -> rows
--- Back, then one inert row per monitor of the profile, or a pinned row saying it is gone.
function M.displaysRows(profile)
  if not profile then
    return { M.backRow(), row("Profile is gone", "It may have been removed", "warn", { noop = true }, false, true) }
  end
  local out = { M.backRow() }
  for _, d in ipairs(M.parseDisplays(profile.command)) do
    local title = (d.res or "?") .. (d.main and "   (main)" or "")
    local sub = "id " .. d.id .. (d.hz and (", " .. d.hz .. "hz") or "") .. ", origin (" .. d.origin .. ")"
    out[#out + 1] = row(title, sub, "displays", { noop = true }, false)
  end
  return out
end

--- M.renameRows(name, query, profiles) -> rows
--- Nothing until a name is typed, then Save as it, or an inert row while another profile has it.
function M.renameRows(name, query, profiles)
  local newName = M.trim(query)
  if newName == "" then return {} end
  if M.checkName(newName, namesOf(profiles), name) then
    return { row("Name already used", "Choose a name no other profile has", "warn", { noop = true }, false) }
  end
  return { row("Save as '" .. newName .. "'", "Rename '" .. name .. "'", "save",
    { act = "saveRename", name = name, newName = newName }, true) }
end

--- M.captureRows(query, profiles) -> rows, the capture level, the same shape as rename.
function M.captureRows(query, profiles)
  local newName = M.trim(query)
  if newName == "" then return {} end
  if M.checkName(newName, namesOf(profiles)) then
    return { row("Name already used", "Choose a name no other profile has", "warn", { noop = true }, false) }
  end
  return { row("Capture as '" .. newName .. "'", "Save the arrangement attached now", "save",
    { act = "capture", newName = newName }, true) }
end

return M
