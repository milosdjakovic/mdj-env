-- Records test/fixtures/keys/sheets.json, what each leader's cheat sheet holds, step 8.6d of
-- docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md. Run as a view of the dry composition run,
-- DRYGATE_VIEWS=sheetdata, so the keymap, the plan and the registry are the real root's over this
-- checkout's manifests and the fixture keymap. For each leader whose policy states a sheet it writes
-- the rows lib/hints.lua's sheetRows answers, the leader's layout, each owner's cheatSheetOrder and the
-- answer of host/leadersheet's ownSections over them, with every live block asked once and every
-- group function's answer written beside its row. An app's name and icon are stated by this file,
-- name "App <bundle>" and the bundle as the icon, so the case is pure data Olm.app's port is held to.
-- Refreshed by test/fixtures-record.sh.

local function encode(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "string" then
    return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
  elseif t == "number" then
    return (v == math.floor(v) and math.abs(v) < 1e15) and string.format("%d", v) or string.format("%.17g", v)
  elseif t == "boolean" then
    return tostring(v)
  elseif t == "table" then
    local inner = indent .. " "
    if v.__array or #v > 0 then
      local parts = {}
      for i = 1, #v do parts[i] = inner .. encode(v[i], inner) end
      if #parts == 0 then return "[]" end
      return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
    end
    local keys = {}
    for k in pairs(v) do if k ~= "__array" then keys[#keys + 1] = tostring(k) end end
    table.sort(keys)
    if #keys == 0 then return "{}" end
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = inner .. encode(k) .. ": " .. encode(v[k], inner) end
    return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
  end
  return "null"
end

local function array(t) t = t or {}; t.__array = true; return t end

return function(record, olm, spoonDir)
  local kbd = assert(loadfile(spoonDir .. "lib/kbd.lua"))()
  local hints = assert(loadfile(spoonDir .. "lib/hints.lua"))()
  local plan, keymap = record.plan or {}, record.keymap
  local identity = plan.identity or {}
  local host = record.modules[identity.leadersheet or "leadersheet"]
  local sheetLib = assert(loadfile(spoonDir .. "host/leadersheet/init.lua"))()

  local function chord(c)
    local keys = array()
    -- A kbd chord holds its keys behind its metatable, as chord.keys.
    for _, k in ipairs((c and c.keys) or {}) do
      keys[#keys + 1] = { ["$key"] = { name = k.name, glyph = k.glyph, kind = k.kind, symbol = k.symbol } }
    end
    return { ["$chord"] = keys }
  end
  local function mods(m)
    if m == nil then return nil end
    local out = array()
    for i, x in ipairs(m) do out[i] = x end
    return out
  end

  local directoryOf = {}
  for _, directory in ipairs(plan.order or {}) do directoryOf[identity[directory] or directory] = directory end
  local function orderOf(owner)
    local directory = directoryOf[owner]
    return directory and ((plan.effective or {})[directory] or {}).cheatSheetOrder or nil
  end
  local ownOrder = ((plan.effective or {})[identity.leadersheet or "leadersheet"] or {}).cheatSheetOrder

  local cases = array()
  for _, model in ipairs(host and host:models() or {}) do
    local rows = hints.sheetRows(keymap, plan, model.name, { registry = olm.registry })
    -- Each group function asked once here, its answer written down and handed to the port in its place.
    local inRows, plain, owners = array(), {}, {}
    for i, row in ipairs(rows) do
      local group = row.group
      local written = group
      if type(group) == "function" then
        local ok, answer = pcall(group)
        written = { ["$live"] = ok and answer or false }
        local fixed = ok and answer or nil
        group = function() return fixed end
      end
      plain[i] = { key = row.key, mods = row.mods, action = row.action, description = row.description,
        when = row.when, group = group, app = row.app, owner = row.owner }
      if row.owner then owners[row.owner] = orderOf(row.owner) or false end
      inRows[i] = { key = row.key, mods = mods(row.mods), action = row.action, description = row.description,
        when = row.when, group = written, app = row.app, owner = row.owner }
    end
    local entries = sheetLib.ownSections(plain, {
      glyphFor = function(key, m) return kbd.binding(key, m) end,
      layout = model.layout,
      appInfo = function(bundle) return { name = "App " .. bundle, icon = bundle } end,
      orderOf = orderOf,
      ownOrder = ownOrder,
    })
    local out = array()
    for _, entry in ipairs(entries) do
      local live = type(entry) == "function"
      for _, section in ipairs(live and entry() or { entry }) do
        local srows = array()
        for _, r in ipairs(section.rows or {}) do
          srows[#srows + 1] = { badge = chord(r.badge), label = r.label, icon = r.icon or nil, when = r.when }
        end
        out[#out + 1] = { live = live, title = section.title, alpha = section.alpha, titleAlpha = section.titleAlpha,
          icons = section.icons, columns = section.columns, colWidth = section.colWidth, iconSize = section.iconSize,
          rows = srows }
      end
    end
    local layout = {}
    for k, v in pairs(model.layout or {}) do if type(v) ~= "function" then layout[k] = v end end
    cases[#cases + 1] = { name = model.name, layout = layout, ownOrder = ownOrder, orders = owners,
      rows = inRows, sections = out }
  end
  -- One case built here rather than read off a keymap, so every rule the fixture keymaps never reach
  -- is held too: apps split into running and dormant, dormant faded after the rest, an app section
  -- ordered by key with symbols last, a titled and a word group, an app this machine lacks left off,
  -- a row with no description spelled from its action, and owners placed by cheatSheetOrder.
  do
    local running = { ["com.a"] = true, ["com.c"] = true }
    local function appGroup(bundle)
      return { ["$live"] = running[bundle] and "RUNNING" or { title = "DORMANT", faded = true } }
    end
    local defs = {
      { key = "`", app = "com.c", owner = "apps", action = "Cc" },
      { key = "b", app = "com.b", owner = "apps", action = "Bb" },
      { key = "A", app = "com.a", owner = "apps", action = "Aa", description = "Alpha" },
      { key = "9", app = "com.d", owner = "apps", action = "Dd" },
      { key = "z", app = "com.gone", owner = "apps", action = "Gone" },
      { key = "m", mods = { "shift" }, owner = "tools", action = "openThing", group = "TOOLS" },
      { key = "/", mods = { "shift" }, owner = "tools", action = "askHelp", description = "Help",
        group = { title = "HELP" } },
      { key = "q", owner = "late", action = "quitAll", when = "multipleDisplays" },
      { key = "r", owner = "tools", action = "reloadAll", group = { title = "QUIET", faded = true } },
    }
    local plainRows, inRows = {}, array()
    for i, d in ipairs(defs) do
      local written = d.group
      local group = d.group
      if d.app then
        written = appGroup(d.app)
        local answer = written["$live"]
        group = function() return answer end
      end
      plainRows[i] = { key = d.key, mods = d.mods, action = d.action, description = d.description,
        when = d.when, group = group, app = d.app, owner = d.owner }
      inRows[i] = { key = d.key, mods = mods(d.mods), action = d.action, description = d.description,
        when = d.when, group = written, app = d.app, owner = d.owner }
    end
    local orders = { apps = 10, tools = 30, late = false }
    local layout = { title = "ACTIONS", columns = 3, colWidth = 200 }
    local entries = sheetLib.ownSections(plainRows, {
      glyphFor = function(key, m) return kbd.binding(key, m) end,
      layout = layout,
      appInfo = function(bundle)
        if bundle == "com.gone" then return nil end
        return { name = "App " .. bundle, icon = bundle }
      end,
      orderOf = function(owner) return orders[owner] or nil end,
      ownOrder = 50,
    })
    local out = array()
    for _, entry in ipairs(entries) do
      local live = type(entry) == "function"
      for _, section in ipairs(live and entry() or { entry }) do
        local srows = array()
        for _, r in ipairs(section.rows or {}) do
          srows[#srows + 1] = { badge = chord(r.badge), label = r.label, icon = r.icon or nil, when = r.when }
        end
        out[#out + 1] = { live = live, title = section.title, alpha = section.alpha, titleAlpha = section.titleAlpha,
          icons = section.icons, columns = section.columns, colWidth = section.colWidth, iconSize = section.iconSize,
          rows = srows }
      end
    end
    cases[#cases + 1] = { name = "built", layout = layout, ownOrder = 50, orders = orders, rows = inRows,
      sections = out, missing = array({ "com.gone" }) }
  end

  -- What Olm.app's own sheet rows are built from, step 8.6d2: the person's keymap the run was handed,
  -- the key table, the plugins in plan order with their identities and the tools in the order the
  -- keymap binds them, which is registration order.
  local fixture = os.getenv("DRYGATE_KEYMAP_FIXTURE")
  local keymapIn = fixture and fixture ~= "" and dofile(fixture) or nil
  local keycodesPath = os.getenv("DRYGATE_KEYCODES")
  local pairsOut = array()
  if keycodesPath and keycodesPath ~= "" then
    local names = {}
    for name, code in pairs(dofile(keycodesPath)) do
      if type(name) == "string" and type(code) == "number" then names[#names + 1] = name end
    end
    table.sort(names)
    local map = dofile(keycodesPath)
    for _, name in ipairs(names) do pairsOut[#pairsOut + 1] = array({ name, map[name] }) end
    -- And each code to the name it answers back, which a key is spelled through.
    local codes = {}
    for code in pairs(map) do if type(code) == "number" then codes[#codes + 1] = code end end
    table.sort(codes)
    for _, code in ipairs(codes) do pairsOut[#pairsOut + 1] = array({ code, map[code] }) end
  end
  -- Each plugin's actions a keymap entry may name, its words and its gate, the app toggler's left
  -- out since its actions are this machine's apps and the app keys stand in for them.
  local descriptors = {}
  for directory, answered in pairs(record.actions or {}) do
    local owner = identity[directory] or directory
    if owner ~= "apptoggler" and type(answered) == "table" then
      local mine = {}
      for action, d in pairs(answered) do
        if type(action) == "string" and type(d) == "table" then
          mine[action] = { description = d.description, when = d.when }
        end
      end
      if next(mine) then descriptors[owner] = mine end
    end
  end
  local order, tools, toolSeen, sheetOrders = array(), array(), {}, {}
  for _, directory in ipairs(plan.order or {}) do
    order[#order + 1] = { directory = directory, identity = identity[directory] or directory }
    local o = ((plan.effective or {})[directory] or {}).cheatSheetOrder
    if o ~= nil and directory ~= "leadersheet" then sheetOrders[identity[directory] or directory] = o end
  end
  for _, row in ipairs((keymap or {}).bound or {}) do
    if (row.source == "tool" or row.source == "cycle") and row.owner and not toolSeen[row.owner] then
      toolSeen[row.owner] = true
      tools[#tools + 1] = row.owner
    end
  end
  -- The Olm Keys page, step 9.2c2: lib/hints.lua's keyEntries as the root keeps them, each chord
  -- spelled as text, and each plugin's name as an entry's owner reads, its description, else its
  -- manifest's about title, else its identity, which Olm.app's KeyPage is held to.
  local keyPage = { entries = array(), owners = {} }
  for _, e in ipairs(record.keyEntries and record.keyEntries() or {}) do
    keyPage.entries[#keyPage.entries + 1] = { chord = kbd.text(e.chord), description = e.description,
      owner = e.owner, list = e.list }
  end
  for _, directory in ipairs(plan.order or {}) do
    local description = ((plan.effective or {})[directory] or {}).description
    local title = (((record.manifests or {})[directory] or {}).about or {}).title
    keyPage.owners[directory] = (type(description) == "string" and description ~= "" and description)
      or (type(title) == "string" and title ~= "" and title) or (identity[directory] or directory)
  end
  return encode({ kind = "sheets.model", cases = cases, keymap = keymapIn, keycodes = pairsOut, keyPage = keyPage,
    plan = { order = order, tools = tools, orders = sheetOrders, ownOrder = ownOrder, descriptors = descriptors },
    about = "Recorded by test/sheets-record.lua through the dry composition run, each leader's sheet rows and the sections host/leadersheet builds from them. Record it again with test/fixtures-record.sh." })
end
