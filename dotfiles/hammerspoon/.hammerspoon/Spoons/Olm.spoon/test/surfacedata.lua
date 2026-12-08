-- Which plugin owns each list and the icons its manifest declares, step 8.6 of
-- docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md. Olm.app draws a list's bar and actions pane
-- itself, so it keeps each list's owner, root/compose.lua's contextOwners, and every owner's icons,
-- with the actions pane's own for Back, the primary, the secondary and the keys button, in
-- CoreSurfaces. This file reads them out of every plugins/*/manifest.lua and host/*/manifest.lua.
--
--   "$OLM_LUA" test/surfacedata.lua --record   writes test/fixtures/keys/surfacedata.json
--   dofile("test/surfacedata.lua")(spoon)      answers the same table, for test/fixtures.lua
--
-- olm-fixtures holds CoreSurfaces to the file, and test/fixtures.lua holds the file to the manifests,
-- so a manifest changed without recording again fails the dry gate.
local function collect(spoon)
  spoon = spoon or ""
  local owners, icons = {}, {}
  local function iconsOf(m)
    local out = {}
    for key, spec in pairs(m.icons or {}) do
      if type(spec) == "table" then
        local s = {}
        for k, v in pairs(spec) do
          if type(v) == "string" or type(v) == "number" or type(v) == "boolean" then s[k] = v end
        end
        out[key] = s
      end
    end
    return out
  end
  for _, dir in ipairs({ "plugins", "host" }) do
    local p = io.popen('ls "' .. spoon .. dir .. '"')
    for name in p:lines() do
      local f = loadfile(spoon .. dir .. "/" .. name .. "/manifest.lua")
      local ok, m = false, nil
      if f then ok, m = pcall(f) end
      if ok and type(m) == "table" then
        if m.surface then
          owners[m.surface.context or name] = name
          icons[name] = iconsOf(m)
        end
        if name == "actionspane" then icons[name] = iconsOf(m) end
      end
    end
    p:close()
  end
  return { kind = "surfaces.data", owners = owners, icons = icons }
end

local function encode(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "string" then
    return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
  elseif t == "number" or t == "boolean" then
    return tostring(v)
  elseif t == "table" then
    -- A sequence is an array, every other table an object with its keys sorted.
    if #v > 0 then
      local inner, parts = indent .. " ", {}
      for i = 1, #v do parts[i] = inner .. encode(v[i], inner) end
      return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    if #keys == 0 then return "{}" end
    local inner = indent .. " "
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = inner .. encode(tostring(k)) .. ": " .. encode(v[k], inner) end
    return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
  end
  return "null"
end

if arg and arg[1] == "--record" then
  local found = collect("")
  local data = { kind = found.kind, cases = { { owners = found.owners, icons = found.icons } } }
  data.about = "Recorded by test/surfacedata.lua --record from every manifest, each list's owner and the icons it declares. Record it again after a manifest's surface or icons change, and write CoreSurfaces again."
  local out = assert(io.open("test/fixtures/keys/surfacedata.json", "w"))
  out:write(encode(data), "\n")
  out:close()
  print("recorded test/fixtures/keys/surfacedata.json")
end

return collect
