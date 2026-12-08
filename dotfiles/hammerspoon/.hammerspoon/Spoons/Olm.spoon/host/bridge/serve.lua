-- What the bridge serves, step 2.2 of docs/PLAN-STANDALONE.md. `hello`, the launcher's `catalog`
-- at rest, `icons` by owner, `open` for the launcher with its query memory, `rows` for a query on
-- that level, `close` and the `metrics` notification, as docs/PROTOCOL-BRIDGE.md writes them, the
-- `memory` notification after a pick, step 2.3, and `choose` with the `hidden` notification, step
-- 3.1, the one way a row is run, through the launcher's own path, and a hosted tool's list, step
-- 3.3, docs/DESIGN-APP-HOSTED.md, a level of its own pushed over the launcher's when a row leads to
-- a tool the config hosts, its rows, Return and Backspace answered by the presentation itself, and
-- a redraw from outside any request sent as the effects notification. Any other list asked for
-- answers -32013, not served yet. Pure, the launcher and the manifests are handed in as
-- functions, so test/bridgeserve.lua replays the transcripts in test/fixtures/bridge over fakes.

local M = {}

M.PROTOCOL = 1
M.ROW_LIMIT = 200
M.NAME_LIMIT = 65536

-- The icon spec's two sources, the icon engine's words, lib/icons/init.lua, held here as values,
-- since one of them is also a plugin's name.
local SF, GLYPH = "sf", "emoji"

--- serve.new(opts) -> the methods table rpc.new takes, and the service behind it
--- opts.rpc        the rpc module, for its codes and fail
--- opts.clean      frame.clean, valid UTF-8 and whether anything was replaced
--- opts.launcher   { rows = function(query) -> rows, exclusive, memoryKey = function(item) -> key,
---                   memory = function() -> { [query] = { key, ... } }, placeholder = function(),
---                   memoryStore = function() -> queryassoc's store, recency = function() -> keys }
--- opts.icons      function(owner) -> the icons its manifest declares, or nil
--- opts.version    the olm version hello names
--- opts.styled     function(value) -> plain text, for an hs.styledtext, optional
--- opts.rowLimit    the rows a list shows when it names no limit of its own, chooser.rowLimit, which
---                  hello sends as limits.rowLimit, M.ROW_LIMIT when none is handed in
--- opts.launcher.choose  function(item, query, hosted) -> effects, run, step 3.1, what Return on the
---                  row does, the effects the app applies and the work that waits until it has
---                  hidden, hosted being opts.hosted, so a row leading to a hosted tool's list
---                  answers { present = presentation }, step 3.3
--- opts.later       function(seconds, fn), fn once after a while, the fallback when hidden never
---                  comes, optional, and without it the work waits for hidden alone
--- opts.hosted      function(presentation) -> whether the app shows that tool's list, step 3.3, a
---                  launcher choose answering { present = presentation } pushing a level for it
---                  when true and answering unserved otherwise, optional, nothing hosted without it
--- opts.stampIcons  function(rows, owner) -> rows, a hosted list's rows stamped with their icon's
---                  owner as the Lua stage stamps them, optional
--- opts.verbs       step 3.3b, a hosted list's actions pane, optional, none served without it:
---                  actions(name, item) -> { {action, title} } the verbs of the tool's list that
---                  apply to the item, ids(name) -> every action its list's actions pane lists,
---                  which the level pushed names, level(name, action, item) -> rows of the level a verb with
---                  choices or a confirm opens, each { title, subTitle, icon, iconOwner, current,
---                  enabled, cancel, value }, and run(name, action, item, value) running the verb
--- opts.native      function(presentation) -> whether the app shows a list of its own for that tool,
---                  the tools it serves, step 3.3e, a present answering { native = { name } } for the
---                  app to push its own source, and a claim handing over to one answering the same,
---                  optional, nothing native without it
--- opts.launcher.rows's fourth answer, a claim's hand over, step 3.3e, read for rest, prefix and
---                  target, the presentation it shows, and never called
--- opts.presentationFor  function(name) -> a tool's presentation, the registry's, for open naming a
---                  tool, step 3.8, optional, no tool opened without it
--- opts.picture     function(image) -> a Picture, { path }, or nil, for a row's own picture, an
---                  hs.image only Hammerspoon holds, optional, no picture sent without it
--- opts.cycleIdle   seconds a list cycled in the app waits after the last press before it completes,
---                  the Lua stage's CYCLE_IDLE, step 3.9, 0.8 when none is handed in
--- opts.retype      function(code, mods), a key typed over a cycled list posted again into the app
---                  underneath once the app said hidden, step 3.9, optional, never posted without it
--- opts.settings    the Olm Settings window's three words, change(id, value) -> ok, why, share()
---                  -> the share, and done() once the window closes, docs/DESIGN-APP-SETTINGS.md
---                  S.3, optional, setting and settingsDone refused without it
--- opts.link        function(params) -> handled, a web link Olm.app received as the default browser,
---                  params url, ask, sourceBundle and sourceName, handed to the plugin that provides
---                  links, docs/DESIGN-BROWSER-SWITCHER.md, optional, every link unhandled without it
--- opts.notify      function(text), one routine line on Olm's message toast, what a plugin Olm.app
---                  runs says, docs/DESIGN-APP-PLUGINS.md, optional, notify refused without it
--- opts.report      function(model), a titled list of rows on Olm's report toast, a list of the
---                  app's own reporting, Workspaces' apply, step 6.4b, optional, report refused
---                  without it
--- opts.color       function(hex), a colour Olm.app's Color Picker picked, on Olm's colour toast,
---                  step 7.12, optional, color refused without it
--- opts.facade      host/bridge/facade.lua's, the stage words a hosted list's code calls during a
---                  request recorded as effects, optional
function M.new(opts)
  local rpc = opts.rpc
  local service = { levels = {}, nextLevel = 0, metrics = nil, sentMemory = nil }
  local rowLimit = type(opts.rowLimit) == "number" and opts.rowLimit >= 1 and opts.rowLimit or M.ROW_LIMIT

  -- A row's identity across answers. A row with a memory key is its key, which the launcher keeps
  -- for every row worth remembering. Any other is minted per item table, weakly, so a row whose
  -- item table comes back keeps its key, the protocol's A key.
  local minted = setmetatable({}, { __mode = "k" })
  local mintCount = 0
  -- A hosted list's row keeps its key across answers by the key it states, the stage's own rule
  -- for holding a highlight, and otherwise by its item, a plain value by that value, Emoji's glyph,
  -- step 3.3c, since a key minted afresh every answer sends every row again on every keystroke.
  local function keyFor(item, memoryKey, row)
    if memoryKey then return memoryKey end
    if row then
      local stated = row.key
      if type(stated) == "string" or type(stated) == "number" then return "s:" .. tostring(stated) end
      if type(item) == "string" or type(item) == "number" then return "v:" .. tostring(item) end
    end
    if type(item) ~= "table" then
      mintCount = mintCount + 1
      return "k" .. mintCount
    end
    local key = minted[item]
    if not key then
      mintCount = mintCount + 1
      key = "k" .. mintCount
      minted[item] = key
    end
    return key
  end

  local function text(value)
    if value == nil then return nil, false end
    if type(value) ~= "string" then
      if opts.styled then value = opts.styled(value) end
      value = tostring(value)
    end
    return opts.clean(value)
  end

  -- The icon a row draws, as the app resolves it. An app row's picture is the app's own, a
  -- manifest key names its owner, and a spelled symbol or emoji crosses as written.
  local function iconOf(row)
    local item = row.item
    if type(item) == "table" and item.kind == "app" and item.bundleID then return { app = item.bundleID } end
    local icon = row.icon
    if type(icon) == "string" and row.iconOwner then return { owner = row.iconOwner, key = icon } end
    if type(icon) == "table" then
      -- An application's own icon by its bundle id, a tab row naming its browser, which the Lua
      -- list draws from the row's own picture.
      if type(icon.app) == "string" then return { app = icon.app } end
      if type(icon[SF]) == "string" then return { [SF] = icon[SF] } end
      if type(icon[GLYPH]) == "string" then return { [GLYPH] = icon[GLYPH] } end
    end
    return nil
  end

  -- One row as it crosses, with its ref, and a signature of everything but the ref that tells
  -- whether it changed since it was last sent.
  local function rowOut(row, ref, key, memoryKey)
    local out, lossy = { ref = ref, key = key }, false
    local title, cut = text(row.title or row.text or "")
    out.title, lossy = title, lossy or cut
    if row.subTitle ~= nil then
      out.subtitle, cut = text(row.subTitle)
      lossy = lossy or cut
    end
    if type(row.keywords) == "string" then
      out.keywords = { (text(row.keywords)) }
    elseif type(row.keywords) == "table" then
      out.keywords = {}
      for _, word in ipairs(row.keywords) do out.keywords[#out.keywords + 1] = (text(word)) end
    end
    if type(row.filterText) == "string" then out.filterText = (text(row.filterText)) end
    if row.pinned then out.pinned = true end
    if row.fromQuery then out.fromQuery = true end
    if row.fallback then out.fallback = true end
    if type(row.tier) == "number" then out.tier = row.tier end
    if type(row.bonus) == "number" and row.bonus ~= 0 then out.bonus = row.bonus end
    if row.enabled == false then out.enabled = false end
    if memoryKey then out.memoryKey = memoryKey end
    out.icon = iconOf(row)
    -- A row's own picture, a clipboard thumbnail, a file type's icon or a colour chip, crosses as a
    -- file only where the row names no icon the app resolves itself, so an app row's icon is never
    -- encoded twice, docs/PROTOCOL-BRIDGE.md Picture.
    if out.icon == nil and row.image ~= nil and opts.picture then out.picture = opts.picture(row.image) end
    if lossy then out.lossy = true end
    return out
  end

  -- A text that is the same for the same row every time, its keys sorted, since a JSON encoder
  -- need not keep an order and a row would then read as changed on every answer.
  local function canon(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys = {}
    for k in pairs(value) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
      local v = value[k]
      if v == nil then v = value[tonumber(k)] end
      parts[#parts + 1] = k .. "=" .. canon(v)
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end

  local function signature(out)
    local copy = {}
    for k, v in pairs(out) do if k ~= "ref" then copy[k] = v end end
    return canon(copy)
  end

  -- Every row of an answer as it crosses, keyed and in order, two rows sharing a key keeping the
  -- first and minting the second, so a key is unique within the list.
  -- A hosted list remembers nothing, so its rows carry no memory key.
  local function rowsOut(rows, level)
    local remembers = level.kind ~= "presentation" and opts.launcher.memoryKey
    local list, seen = {}, {}
    for _, row in ipairs(rows or {}) do
      local memoryKey = remembers and opts.launcher.memoryKey(row.item) or nil
      local key = keyFor(row.item, memoryKey, level.kind == "presentation" and row or nil)
      if seen[key] then key = keyFor({}, nil) end
      seen[key] = true
      local ref = level.refs[key]
      if not ref then
        level.nextRef = level.nextRef + 1
        ref = level.id .. "." .. level.nextRef
        level.refs[key] = ref
        if level.keys then level.keys[ref] = key end
      end
      level.items[ref] = row.item
      local out = rowOut(row, ref, key, memoryKey)
      list[#list + 1] = { key = key, out = out, sig = signature(out) }
    end
    return list
  end

  -- The launcher's memory as it may cross. The store keeps each spelling's prefixes cut by bytes, so
  -- a query of letters outside ASCII can be stored cut inside a letter, which is not UTF-8 and
  -- would fail the whole answer's JSON. Such a spelling is left out. The app walks a typed query's
  -- prefixes at letter boundaries only, so it never looks for one.
  local function memoryOut()
    local out = {}
    for query, order in pairs(opts.launcher.memory and opts.launcher.memory() or {}) do
      local _, lossy = opts.clean(query)
      if not lossy then out[query] = order end
    end
    return out
  end

  local methods = {}

  -- The launcher's query memory as its store keeps it, for the app's one-time seed of its own, step
  -- 9.2b3a. A spelling cut inside a letter is left out, as memoryOut leaves it out.
  local function memoryStoreOut()
    local out = {}
    local raw = opts.launcher and opts.launcher.memoryStore and opts.launcher.memoryStore() or {}
    for query, entry in pairs(raw) do
      local _, lossy = opts.clean(query)
      if not lossy and type(entry) == "table" then out[query] = entry end
    end
    return out
  end

  methods.hello = { run = function(params, session)
    if params.protocol ~= M.PROTOCOL then
      rpc.fail(rpc.VERSION, "protocol " .. tostring(params.protocol) .. " is not spoken", { protocol = M.PROTOCOL })
    end
    session.open = true
    service.closeAll()
    service.nextLevel, service.sentMemory = 0, nil
    return { protocol = M.PROTOCOL, olm = opts.version or "0", features = {},
      limits = { message = 8 * 1024 * 1024, rowLimit = rowLimit, name = M.NAME_LIMIT } }
  end }

  -- The pixel room a row's text has, kept for stageTextBudget once a list asks it, step 3.
  methods.metrics = { run = function(params)
    service.metrics = params
    return true
  end }

  methods.icons = { run = function(params)
    if type(params.owner) ~= "string" then rpc.fail(rpc.PARAMS, "icons needs an owner") end
    local declared = opts.icons(params.owner) or {}
    local out = {}
    for key, spec in pairs(declared) do
      if type(key) == "string" and type(spec) == "table" then
        out[key] = { [SF] = type(spec[SF]) == "string" and spec[SF] or nil,
          [GLYPH] = type(spec[GLYPH]) == "string" and spec[GLYPH] or nil }
      end
    end
    return { icons = out }
  end }

  -- The launcher's rows at rest outside any level, for 2.3's shadow ranking. Its refs are for
  -- reading only, and choosing a row is done in a launcher level.
  local catalog = { id = "c", refs = {}, items = {}, nextRef = 0, sig = nil, revision = 0 }
  methods.catalog = { run = function(params)
    local rows = opts.launcher.rows("")
    local list = rowsOut(rows, catalog)
    local sigs = {}
    for i, r in ipairs(list) do sigs[i] = r.sig end
    local sig = table.concat(sigs, "\n")
    if sig ~= catalog.sig then
      catalog.sig = sig
      catalog.revision = catalog.revision + 1
    end
    local revision = "c" .. catalog.revision
    if params.have == revision then return { revision = revision, unchanged = true } end
    local out = {}
    for i, r in ipairs(list) do out[i] = r.out end
    return { revision = revision, rows = out }
  end }

  methods.open = { run = function(params)
    local what = type(params.what) == "table" and params.what or {}
    -- A tool's own key, step 3.8, its hosted list opened as the only level, the same level a
    -- launcher row pushes. A tool the config does not host is not served.
    if type(what.tool) == "string" and what.launcher ~= true then
      local p = opts.presentationFor and opts.presentationFor(what.tool)
      if not (type(p) == "table" and type(p.name) == "string" and opts.hosted and opts.hosted(p)) then
        rpc.fail(rpc.NOT_SERVED, "the app does not host " .. what.tool, { what = what })
      end
      local level = service.pushLevel(nil, p).push.level
      -- Its cycle key, step 3.9, the list shown bare and completing by itself after the idle.
      if what.cycle == true then level.cycle = { idle = opts.cycleIdle or 0.8 } end
      -- What the tool's own code set while its key was opening the list, its placeholder.
      local pending = opts.pending and opts.pending(p.name)
      if pending and type(pending.placeholder) == "string" then level.placeholder = pending.placeholder end
      return { level = level }
    end
    if what.launcher ~= true then
      rpc.fail(rpc.NOT_SERVED, "only the launcher is served yet", { what = what })
    end
    service.nextLevel = service.nextLevel + 1
    local level = { id = "v" .. service.nextLevel, kind = "launcher", refs = {}, items = {}, keys = {},
      nextRef = 0, sent = nil, revision = 0,
      -- The app building the catalog itself, step 6.1, so this level serves the typed rows alone.
      typed = what.typed == true and opts.launcher.typedRows ~= nil or nil }
    service.levels[level.id] = level
    -- Each show of the app's launcher opens a level, so this is its open, told to the launcher so a
    -- typed scope reading the covered app, menu search's m, reads the app beneath this open.
    if opts.launcher.opened then opts.launcher.opened() end
    local memory = memoryOut()
    service.sentMemory = {}
    for query, order in pairs(memory) do service.sentMemory[query] = table.concat(order, "\n") end
    return { level = { id = level.id,
      placeholder = opts.launcher.placeholder and opts.launcher.placeholder() or "",
      previewPane = false, ranking = "app", rowLimit = "default", memory = memory } }
  end }

  methods.close = { run = function(params)
    local level = service.levels[params.level]
    if not level then rpc.fail(rpc.GONE, "no level " .. tostring(params.level)) end
    service.levels[params.level] = nil
    service.told(level, "onClose")
    return true
  end }

  methods.rows = {
    supersedes = function(params) return params.level end,
    run = function(params)
      local level = service.levels[params.level]
      if not level then rpc.fail(rpc.GONE, "no level " .. tostring(params.level)) end
      local query = type(params.query) == "string" and params.query or ""
      local rows, exclusive, fit, handOver = service.rowsFor(level, query)
      local list = rowsOut(rows, level)
      level.query, level.shown, level.q = query, {}, params.q
      for _, r in ipairs(list) do level.shown[r.key] = r end
      local order, now, fromQuery = {}, {}, {}
      for i, r in ipairs(list) do
        order[i] = r.key
        now[r.key] = r
        if r.out.fromQuery then fromQuery[#fromQuery + 1] = r.key end
      end
      local orderSig = table.concat(order, "\n")
      -- What the app holds is what was last sent only when it says so. Anything else, a first ask
      -- or a revision it lost, is answered with every row.
      local since = (level.sent and params.have == "r" .. level.revision) and level.sent or {}
      local upsert, remove = {}, {}
      for _, r in ipairs(list) do
        local was = since[r.key]
        if not was or was.sig ~= r.sig then upsert[#upsert + 1] = r.out end
      end
      for key in pairs(since) do if not now[key] then remove[#remove + 1] = key end end
      table.sort(remove)
      local changed = #upsert > 0 or #remove > 0 or orderSig ~= level.orderSig
        or since ~= level.sent or not level.sent
      if changed then
        level.revision = level.revision + 1
        level.sent, level.orderSig = now, orderSig
      end
      local revision = "r" .. level.revision
      -- fit, a launcher query a scope claims whose tool's list fits its rows, the window as tall as
      -- them while the claim holds, docs/DESIGN-FIT-HEIGHT.md. A hosted level's own fit is its open's.
      local answer = { q = params.q, revision = revision, fromQuery = fromQuery, exclusive = exclusive == true,
        fit = level.kind == "launcher" and exclusive == true and fit == true or nil }
      if params.have ~= revision then
        answer.changes = { upsert = upsert, remove = remove, order = order }
      end
      if level.kind == "launcher" and exclusive == true then
        answer.handOver = service.handOverOut(level, query, handOver)
      end
      service.relit(level)
      return answer
    end,
  }

  -- Return on a row, docs/PROTOCOL-BRIDGE.md Running anything, step 3.1. The row is chosen only
  -- where the supplier shows it for the query the request carries, so a quick Return on rows of an
  -- older query runs nothing and answers requery. What it runs waits behind after hidden, and runs
  -- once, on the app's hidden or on the fallback, whichever comes first.
  service.waiting = {}
  local function runWaiting(levelID)
    local run = service.waiting[levelID]
    if not run then return end
    service.waiting[levelID] = nil
    run()
  end

  methods.choose = { run = function(params)
    local level = service.levels[params.level]
    if not level then rpc.fail(rpc.GONE, "no level " .. tostring(params.level)) end
    if type(params.ref) ~= "string" then rpc.fail(rpc.PARAMS, "choose needs a ref") end
    local query = type(params.query) == "string" and params.query or ""
    if level.query ~= query then
      local rows = service.rowsFor(level, query)
      local list = rowsOut(rows, level)
      level.query, level.shown = query, {}
      for _, r in ipairs(list) do level.shown[r.key] = r end
    end
    local key = level.keys[params.ref]
    if key == nil then rpc.fail(rpc.GONE, "no ref " .. params.ref) end
    local shown = level.shown and level.shown[key]
    if not shown then return { effects = { { requery = { level = level.id, q = params.q } } } } end
    if shown.out.enabled == false then return { effects = {} } end
    if level.kind == "presentation" then
      local item = level.items[params.ref]
      local effects = service.choosePresented(level, item, { item = item, row = params.row, query = query })
      -- A key typed over a cycled list, step 3.9, posted again once the app has hidden, so it lands
      -- in the app underneath in whatever the choice changed, a keyboard layout. Only for a choice
      -- that closed the list, since a list that stays up has nothing underneath to type into.
      local retype = type(params.retype) == "table" and params.retype or nil
      if retype and type(retype.code) == "number" and opts.retype and effects[1] and effects[1].hide then
        local mods = {}
        for _, m in ipairs(type(retype.mods) == "table" and retype.mods or {}) do
          if type(m) == "string" then mods[#mods + 1] = m end
        end
        runWaiting(level.id)
        service.waiting[level.id] = function() opts.retype(retype.code, mods) end
        effects[#effects + 1] = { after = "hidden" }
        if opts.later then opts.later(1, function() runWaiting(level.id) end) end
      end
      return { effects = effects }
    end
    return service.launcherChose(level, level.items[params.ref], query)
  end }

  -- A launcher row chosen, by its item, what both a ref and a catalog row the app built run through.
  function service.launcherChose(level, item, query)
    if not opts.launcher.choose then rpc.fail(rpc.UNKNOWN, "choose is not served") end
    local effects, run = opts.launcher.choose(item, query, service.shows)
    effects = service.pushes(level, effects or {})
    if type(run) == "function" then
      runWaiting(level.id)
      service.waiting[level.id] = run
      effects[#effects + 1] = { after = "hidden" }
      if opts.later then opts.later(1, function() runWaiting(level.id) end) end
    end
    return { effects = effects }
  end

  -- Return on a row of the catalog the app built itself, step 6.1, named by the item the catalog
  -- share carried, since the app holds no ref for a row it never asked for.
  methods.chooseItem = { run = function(params)
    local level = service.levels[params.level]
    if not level or level.kind ~= "launcher" then rpc.fail(rpc.GONE, "no launcher level " .. tostring(params.level)) end
    if type(params.item) ~= "table" then rpc.fail(rpc.PARAMS, "chooseItem needs an item") end
    return service.launcherChose(level, params.item, type(params.query) == "string" and params.query or "")
  end }

  -- The launcher's whole query memory, step 9.2b3a, read once by the app to seed its own.
  methods.memoryStore = { run = function()
    return { queries = memoryStoreOut(), recency = opts.launcher.recency and opts.launcher.recency() or {} }
  end }

  -- Whether the app may bring an application forward, step 6.2, docs/DESIGN-APP-APPS.md, told once
  -- each session opens and again whenever its Accessibility grant changes. A notification, never
  -- answered, dropped with the session by closeAll.
  methods.appsReady = { run = function(params)
    service.appsReady = params.ready == true
    return true
  end }

  -- The app's chooser is gone, so the work Return left waiting runs now.
  methods.hidden = { run = function(params)
    runWaiting(params.level)
    return true
  end }

  --------------------------------------------------------------------------------
  -- Hosted lists, step 3.3, docs/DESIGN-APP-HOSTED.md
  --------------------------------------------------------------------------------

  -- The rows a level shows for a query, the launcher's with its claim and the claim's fit, or a
  -- hosted presentation's own, stamped with its owner as the Lua stage's _rows stamps them.
  -- A hosted level told its presentation's onPresent as it opens and its onClose as it closes,
  -- step 3.3a, as the Lua stage tells them on a push and on a pop or a close. Run under the facade,
  -- so a stage word the hook calls acts on the list in the app rather than on the hidden Lua stage,
  -- and what it records is dropped, since the app asks the rows of a level it just opened and a
  -- closed one has none to ask. Never told on a parent given back, as the stage's pop tells none.
  function service.told(level, hook)
    local p = level.kind == "presentation" and level.presentation
    local fn = p and p[hook]
    if type(fn) ~= "function" then return end
    if opts.facade then opts.facade.during(fn) else fn() end
  end

  --- service.hostedTop() -> the name of the hosted presentation on top of the app's stack, or nil
  --- when the top is the launcher or nothing is open. Levels are numbered as they open and a pop
  --- closes the level it leaves, so the highest open number is the top. Read by the bridge, so a
  --- hosted list's own keys reach the app while it is on top, Hyper and O among them.
  function service.hostedTop()
    local best, top = -1, nil
    for id, level in pairs(service.levels) do
      local n = tonumber(tostring(id):sub(2)) or -1
      if n > best then best, top = n, level end
    end
    return top and top.kind == "presentation" and top.presentation and top.presentation.name or nil
  end

  --- service.closeAll() closes every level, each hosted one told its onClose top down, for a new
  --- session or a socket that went, since the app that held them is gone
  function service.closeAll()
    -- A new session or a socket that went, so the app has not said it may act until it says again.
    service.appsReady = false
    local ids = {}
    for id in pairs(service.levels) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return tonumber(a:sub(2)) > tonumber(b:sub(2)) end)
    local levels = service.levels
    service.levels = {}
    for _, id in ipairs(ids) do service.told(levels[id], "onClose") end
  end

  function service.rowsFor(level, query)
    if level.kind ~= "presentation" then
      if level.typed then return opts.launcher.typedRows(query) end
      return opts.launcher.rows(query)
    end
    local p = level.presentation
    local rows = p.rows and p.rows(query) or {}
    if opts.stampIcons then rows = opts.stampIcons(rows, p.name) end
    return rows, false
  end

  -- A hosted list's code run under the facade, with the request's own row and query, so the stage
  -- words it calls act on the app's list.
  local function during(fn, context)
    if opts.facade then return opts.facade.during(fn, context) end
    return {}, fn()
  end

  --- service.hasPane(p) -> whether a hosted presentation has a preview pane, step 3.3d, its
  --- previewPaneWidth answering true or a width, as the stage reads it. The app reserves the pane at
  --- the look's own width, the same the Lua list takes for true.
  function service.hasPane(p)
    local w = p.previewPaneWidth
    if type(w) == "function" then
      local ok, v = pcall(w)
      w = ok and v or nil
    end
    return w == true or (type(w) == "number" and w > 0)
  end

  --- service.paneLevel(name) -> the hosted level on top of the app's stack when it shows name's
  --- list, the level a pane that plugin draws lands on, step 3.3d, or nil.
  function service.paneLevel(name)
    local best, top = -1, nil
    for id, level in pairs(service.levels) do
      local n = tonumber(tostring(id):sub(2)) or -1
      if n > best then best, top = n, level end
    end
    if top and top.kind == "presentation" and top.presentation and top.presentation.name == name then return top end
    return nil
  end

  --- service.shownItem() -> handled, item, the row the app highlights on its top hosted level, as
  --- its last highlight said, for a stage word asked outside any request, step 3.3d. handled is
  --- false when the top is not a hosted level or no highlight has been told.
  function service.shownItem()
    local best, top = -1, nil
    for id, level in pairs(service.levels) do
      local n = tonumber(tostring(id):sub(2)) or -1
      if n > best then best, top = n, level end
    end
    if not (top and top.kind == "presentation" and top.lit) then return false end
    return true, top.lit.item, top.lit.row
  end

  -- The highlight the app moved, step 3.3d, docs/PROTOCOL-BRIDGE.md The highlight. Kept on the
  -- level, so a pane drawn later names it and a stage word asked outside a request reads its row,
  -- and the presentation's onHighlight told once per row, under the facade so the stage words it
  -- calls read the app's row.
  methods.highlight = { run = function(params)
    local level = service.levels[params.level]
    if not (level and level.kind == "presentation") then return true end
    local ref = type(params.ref) == "string" and params.ref or nil
    local item = ref and level.items[ref] or nil
    local told = level.lit ~= nil
    local was = level.lit and level.lit.ref
    level.lit = { h = tonumber(params.h) or 0, ref = ref, item = item,
      row = tonumber(params.row), query = type(params.query) == "string" and params.query or "" }
    if ref ~= was or not told then
      local fn = level.presentation.onHighlight
      if type(fn) == "function" then
        during(function() fn(item) end, { item = item, row = level.lit.row, query = level.lit.query })
      end
    end
    return true
  end }

  --- service.relit(level) tells a hosted level's onHighlight again when the row its highlight rests on
  --- was rebuilt, its key the same and its item another, as the Lua chooser's refresh tells the
  --- highlight again after every rebuild. Speed Test's running row becoming its Run row is that.
  function service.relit(level)
    local lit = level.lit
    if not (lit and lit.ref and level.kind == "presentation") then return end
    local item = level.items[lit.ref]
    if item == lit.item then return end
    lit.item = item
    local fn = level.presentation.onHighlight
    if type(fn) == "function" then
      during(function() fn(item) end, { item = item, row = lit.row, query = lit.query })
    end
  end

  -- Where the app placed the list and its pane, step 3.3d, the presentation's onPositioned told
  -- with the two rects, a pane gone as nil.
  methods.positioned = { run = function(params)
    local level = service.levels[params.level]
    if not (level and level.kind == "presentation") then return true end
    local function rect(r)
      if type(r) ~= "table" then return nil end
      local x, y, w, h = tonumber(r.x), tonumber(r.y), tonumber(r.w), tonumber(r.h)
      if not (x and y and w and h) then return nil end
      return { x = x, y = y, w = w, h = h }
    end
    level.paneFrame = rect(params.paneFrame)
    local fn = level.presentation.onPositioned
    if type(fn) == "function" then
      local lit = level.lit or {}
      during(function() fn(rect(params.frame), level.paneFrame) end,
        { item = lit.item, row = lit.row, query = lit.query or "" })
    end
    return true
  end }

  -- A level for a hosted presentation, over the level it was pushed from, answered as the push
  -- effect's level, the fields the app opens it with. A presentation whose field is not a search,
  -- matcher false, ranks in its own order. No parent is a tool's own key opening it as the only
  -- level, step 3.8, a tool's top level as one over the launcher is.
  local function pushLevel(parent, p)
    service.nextLevel = service.nextLevel + 1
    local level = { id = "v" .. service.nextLevel, kind = "presentation", presentation = p,
      parent = parent and parent.id, top = parent == nil or parent.kind == "launcher", refs = {}, items = {},
      keys = {}, nextRef = 0, sent = nil, revision = 0 }
    service.levels[level.id] = level
    service.told(level, "onPresent")
    local placeholder = type(p.placeholder) == "string" and p.placeholder or ""
    return { push = { parent = parent and parent.id, level = { id = level.id, name = p.name, placeholder = placeholder,
      previewPane = service.hasPane(p), ranking = p.matcher == false and "source" or "app",
      rowLimit = type(p.rowLimit) == "number" and p.rowLimit or "default", fit = p.fit == true,
      actions = opts.verbs and opts.verbs.ids(p.name) or {} } } }
  end

  service.pushLevel = pushLevel

  -- Whether the app shows the presentation's list, its own source or a hosted level, step 3.3e,
  -- which the launcher's choose is handed as its hosted.
  function service.shows(p)
    return (opts.native and opts.native(p)) == true or (opts.hosted and opts.hosted(p)) == true
  end

  -- What a launcher claim's hand over shows in the app, step 3.3e, docs/PROTOCOL-BRIDGE.md Rows: the
  -- app's own source by name, or a hosted level pushed for it, each with the word typed and the rest
  -- after it, nil for a claim that hands nothing over or to a list the app does not show. A hosted
  -- level is opened once per query asked, the same one answered again while it stays open, and the
  -- app closes one it does not push.
  function service.handOverOut(level, query, handOver)
    local p = type(handOver) == "table" and handOver.target
    if type(p) ~= "table" or type(p.name) ~= "string" then return nil end
    local prefix = type(handOver.prefix) == "string" and handOver.prefix or ""
    local rest = type(handOver.rest) == "string" and handOver.rest or ""
    if opts.native and opts.native(p) then
      return { native = { name = p.name:lower() }, prefix = prefix, query = rest }
    end
    if not (opts.hosted and opts.hosted(p)) then return nil end
    local handed = level.handed
    if not (handed and handed.query == query and service.levels[handed.id]) then
      handed = { query = query, push = pushLevel(level, p).push }
      handed.id = handed.push.level.id
      level.handed = handed
    end
    return { push = handed.push, prefix = prefix, query = rest }
  end

  -- The launcher's present effects made into pushes of hosted levels, the app's own source for a
  -- tool it serves, step 3.3e, or unserved for a tool the app does not show yet.
  function service.pushes(level, effects)
    for i, effect in ipairs(effects) do
      local p = type(effect) == "table" and effect.present
      if p then
        if opts.native and opts.native(p) then
          effects[i] = { native = { name = p.name:lower() } }
        elseif opts.hosted and opts.hosted(p) then
          effects[i] = pushLevel(level, p)
        else
          effects[i] = { unserved = { name = p.name } }
        end
      end
    end
    return effects
  end

  -- What a hosted list's code recorded made into the effects the app applies, for the level the
  -- request ran on, step 3.3c. A child pushed by stagePush opens a level of its own, a pop names
  -- that level, and a setQuery carries its level and the q it was asked on.
  function service.effectsOf(level, recorded)
    local out = {}
    for _, e in ipairs(recorded or {}) do
      if e.pushChild then
        local child = e.pushChild
        if child.name == nil or child.name == "" then child.name = level.presentation and level.presentation.name end
        out[#out + 1] = pushLevel(level, child)
      elseif e.pop then
        out[#out + 1] = { pop = { level = level.id } }
      elseif e.setQuery then
        out[#out + 1] = { setQuery = { level = level.id, q = level.q, query = e.setQuery.query } }
      elseif e.setPlaceholder then
        out[#out + 1] = { setPlaceholder = { level = level.id, text = e.setPlaceholder.text } }
      else
        out[#out + 1] = e
      end
    end
    return out
  end

  -- Return on a hosted list's row, as the Lua stage's _intercept answers it. Its intercept first, a
  -- true answer the rows again, "stay" holding the highlight, then its onSelect, a child answered
  -- pushed over it, and nothing answered closing the list. The stage words its code calls on the
  -- way are recorded and applied after a hide, before anything else.
  function service.choosePresented(level, item, context)
    local p = level.presentation
    local function act()
      if p.intercept then
        local answer = p.intercept(item)
        if answer then return { stay = answer } end
      end
      if p.onSelect then
        local child = p.onSelect(item)
        if type(child) == "table" then return { child = child } end
      end
      return {}
    end
    local recorded, outcome
    if opts.facade then recorded, outcome = opts.facade.during(act, context or { item = item }) else recorded, outcome = {}, act() end
    recorded = service.effectsOf(level, recorded)
    local effects = {}
    if outcome.stay then
      for _, e in ipairs(recorded) do effects[#effects + 1] = e end
      effects[#effects + 1] = { rows = { hold = outcome.stay == "stay" } }
    elseif outcome.child then
      if outcome.child.name == nil or outcome.child.name == "" then outcome.child.name = p.name end
      for _, e in ipairs(recorded) do effects[#effects + 1] = e end
      effects[#effects + 1] = pushLevel(level, outcome.child)
    else
      effects[1] = { hide = {} }
      for _, e in ipairs(recorded) do
        if not e.rows then effects[#effects + 1] = e end
      end
    end
    return effects
  end

  -- The actions pane of a hosted list, step 3.3b, docs/PROTOCOL-BRIDGE.md The actions pane. Each
  -- runs under the facade, so a stage word a verb calls acts on the app's list. A verb's choices
  -- cross as refs, their values kept here on the level until it closes or asks again.
  local function presented(params, method)
    local level = service.levels[params.level]
    if not level then rpc.fail(rpc.GONE, "no level " .. tostring(params.level)) end
    -- The launcher carries no actions pane, its only action repeating Run, so nothing is served there.
    if level.kind ~= "presentation" or not opts.verbs then rpc.fail(rpc.UNKNOWN, method .. " is not served for this level") end
    if type(params.ref) ~= "string" or level.keys[params.ref] == nil then rpc.fail(rpc.GONE, "no ref " .. tostring(params.ref)) end
    return level, level.items[params.ref]
  end

  methods.actions = { run = function(params)
    local level, item = presented(params, "actions")
    local _, list = during(function() return opts.verbs.actions(level.presentation.name, item) end, { item = item })
    local out = {}
    for _, a in ipairs(type(list) == "table" and list or {}) do
      if type(a.action) == "string" then out[#out + 1] = { action = a.action, title = (text(a.title or a.action)) } end
    end
    return { h = params.h, actions = out }
  end }

  methods.choices = { run = function(params)
    local level, item = presented(params, "choices")
    if type(params.action) ~= "string" then rpc.fail(rpc.PARAMS, "choices needs an action") end
    local _, rows = during(function() return opts.verbs.level(level.presentation.name, params.action, item) end, { item = item })
    level.choiceValues = {}
    local out = {}
    for i, row in ipairs(type(rows) == "table" and rows or {}) do
      local ref = "c" .. i
      level.choiceValues[ref] = { value = row.value, cancel = row.cancel == true, enabled = row.enabled ~= false }
      local c = { choice = ref, title = (text(row.title or "")), icon = iconOf(row) }
      if row.subTitle ~= nil then c.subtitle = (text(row.subTitle)) end
      if row.current then c.current = true end
      if row.enabled == false then c.enabled = false end
      if row.cancel then c.cancel = true end
      -- A switch of its own, the level staying open while it flips, step 3.3c.
      if row.on ~= nil then c.on = row.on == true end
      out[#out + 1] = c
    end
    return { h = params.h, choices = out }
  end }

  methods.run = { run = function(params)
    local level, item = presented(params, "run")
    if type(params.action) ~= "string" then rpc.fail(rpc.PARAMS, "run needs an action") end
    local value
    if params.choice ~= nil then
      local c = level.choiceValues and level.choiceValues[params.choice]
      if not c or c.cancel or not c.enabled then return { effects = {} } end
      value = c.value
    end
    local recorded = during(function() opts.verbs.run(level.presentation.name, params.action, item, value) end,
      { item = item, row = params.row, query = type(params.query) == "string" and params.query or "" })
    -- A verb that closes the list, Emoji's Copy, hides first, as choosing a row orders it.
    local effects = service.effectsOf(level, recorded)
    for i, e in ipairs(effects) do
      if e.hide and i > 1 then table.remove(effects, i); table.insert(effects, 1, e); break end
    end
    return { effects = effects }
  end }

  -- Backspace on a hosted list's empty field, the presentation's own back first, as the Lua
  -- stage's _back asks it. handled false is the app's to pop.
  -- One setting the Olm Settings window changed, or reset with reset, checked and saved by the
  -- root, answered with whether it was taken, why not in words, and the share as it now stands, so
  -- the window draws what Hammerspoon holds rather than what it asked for.
  methods.setting = { run = function(params)
    local settings = opts.settings
    if not settings then rpc.fail(rpc.PARAMS, "settings are not served here") end
    if type(params.id) ~= "string" then rpc.fail(rpc.PARAMS, "setting needs an id") end
    local value = params.value
    if params.reset == true then value = nil end
    local ok, why = settings.change(params.id, value)
    return { ok = ok == true, why = why, share = settings.share() }
  end }

  -- An exported config taken whole, docs/DESIGN-APP-SETTINGS.md Export and import, every value
  -- checked as a change from the window is, and one reload once the window says it is done.
  methods.settingsImport = { run = function(params)
    local settings = opts.settings
    if not settings or type(settings.import) ~= "function" then rpc.fail(rpc.PARAMS, "settings are not served here") end
    if type(params.values) ~= "table" then rpc.fail(rpc.PARAMS, "settingsImport needs values") end
    local refused = settings.import(params.values, settings)
    return { ok = #refused == 0, refused = refused, share = settings.share() }
  end }

  -- The window closed, so a change that waits for a reload is applied now, once.
  methods.settingsDone = { run = function()
    local settings = opts.settings
    if not settings then rpc.fail(rpc.PARAMS, "settings are not served here") end
    settings.done()
    return true
  end }

  -- A web link the app received, handed on, answered with whether anything took it, since the app
  -- opens one nothing took in Safari. A plugin that raises is logged and answers not taken.
  methods.link = { run = function(params)
    if type(params.url) ~= "string" or params.url == "" then rpc.fail(rpc.PARAMS, "link needs a url") end
    if type(opts.link) ~= "function" then return { handled = false } end
    local ok, handled = pcall(opts.link, {
      url = params.url, ask = params.ask == true,
      sourceBundle = type(params.sourceBundle) == "string" and params.sourceBundle or nil,
      sourceName = type(params.sourceName) == "string" and params.sourceName or nil,
    })
    if not ok then
      if opts.log then opts.log("a link's handler failed, " .. tostring(handled)) end
      return { handled = false }
    end
    return { handled = handled == true }
  end }

  -- A line a plugin Olm.app runs says, drawn on the message toast every message uses, since the
  -- app has no toast of its own yet.
  methods.notify = { run = function(params)
    if type(params.text) ~= "string" then rpc.fail(rpc.PARAMS, "notify needs text") end
    if type(opts.notify) ~= "function" then rpc.fail(rpc.PARAMS, "no message surface") end
    opts.notify(params.text)
    return {}
  end }

  -- A colour the app's Color Picker picked, #RRGGBB, drawn on the colour toast a pick uses, step
  -- 7.12, docs/DESIGN-APP-EYEDROPPER.md.
  methods.color = { run = function(params)
    if type(params.hex) ~= "string" or not params.hex:match("^#%x%x%x%x%x%x$") then
      rpc.fail(rpc.PARAMS, "color needs a hex as #RRGGBB")
    end
    if type(opts.color) ~= "function" then rpc.fail(rpc.PARAMS, "no colour surface") end
    opts.color(params.hex)
    return {}
  end }

  -- A titled list a list of the app's own reports, each row an app's bundle, its name, one phrase
  -- and whether it is dimmed, Workspaces' apply, drawn on the report toast every report uses, step
  -- 6.4b, docs/DESIGN-APP-WORKSPACES.md.
  methods.report = { run = function(params)
    if type(params.title) ~= "string" or type(params.rows) ~= "table" then rpc.fail(rpc.PARAMS, "report needs a title and rows") end
    if type(opts.report) ~= "function" then rpc.fail(rpc.PARAMS, "no report surface") end
    local rows = {}
    for _, r in ipairs(params.rows) do
      if type(r) == "table" then
        rows[#rows + 1] = { bundle = type(r.bundle) == "string" and r.bundle or nil, label = tostring(r.label or ""),
          detail = tostring(r.detail or ""), dim = r.dim == true }
      end
    end
    opts.report({ title = params.title, rows = rows })
    return {}
  end }

  methods.back = { run = function(params)
    local level = service.levels[params.level]
    if not level then rpc.fail(rpc.GONE, "no level " .. tostring(params.level)) end
    local p = level.kind == "presentation" and level.presentation
    if not (p and p.back) then return { handled = false, effects = {} } end
    local recorded, handled
    if opts.facade then recorded, handled = opts.facade.during(p.back, { query = "" }) else recorded, handled = {}, p.back() end
    return { handled = handled == true, effects = handled and service.effectsOf(level, recorded) or {} }
  end }

  --- service.redraws(name, token, resetRow) -> the params of each effects notification a redraw of
  --- a tool's list asks for, one per hosted level showing it, as redrawPresented matches, a token the
  --- level's own presentation table, none the tool's top level, empty when no such level is open
  function service.redraws(name, token, resetRow)
    local out = {}
    for id, level in pairs(service.levels) do
      local p = level.kind == "presentation" and level.presentation
      if p and ((token ~= nil and p == token) or (token == nil and level.top and p.name == name)) then
        out[#out + 1] = { level = id, q = level.q, effects = { { rows = { hold = not resetRow } } } }
      end
    end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
  end

  service.methods = methods

  --- service.launcherRedraws() -> the params of a launcherRedraw notification for each launcher
  --- level open, { level = id }, in id order, which the app redraws only where it is on screen.
  function service.launcherRedraws()
    local out = {}
    for id, level in pairs(service.levels) do
      if level.kind == "launcher" then out[#out + 1] = { level = id } end
    end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
  end

  --- service.memoryChanges() -> the params of a memory notification, { memory = { [query] = order } },
  --- naming each query whose order differs from what this connection was last sent, a forgotten one
  --- as an empty order, or nil when nothing differs or no launcher level was opened to send it to
  function service.memoryChanges()
    if not service.sentMemory or not opts.launcher.memory then return nil end
    local now, changed, any = memoryOut(), {}, false
    for query, order in pairs(now) do
      local sig = table.concat(order, "\n")
      if service.sentMemory[query] ~= sig then
        changed[query], any = order, true
        service.sentMemory[query] = sig
      end
    end
    for query in pairs(service.sentMemory) do
      if now[query] == nil then
        changed[query], any = {}, true
        service.sentMemory[query] = nil
      end
    end
    return any and { memory = changed } or nil
  end

  return service
end

return M
