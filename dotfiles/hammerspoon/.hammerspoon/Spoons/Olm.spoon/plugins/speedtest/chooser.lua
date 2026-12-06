--- === Speedtest.chooser ===
---
--- The list surface. Pure policy over the runner and the store, talking to both only through
--- what the composition root injected, so it knows nothing about flags, JSON, or files.
---
--- Every row carries plain scalars and nothing else. A row's payload is handed to LuaSkin on
--- its way to the widget, so a function or a userdata anywhere inside one is refused, and the
--- refusal takes the WHOLE list rather than the offending row, leaving an empty picker and a
--- reason visible only in the console. That is a defect this tree has already shipped once,
--- so rows here carry a run's timestamp and a network id and the record is looked up when
--- something is actually done with it.
---
--- The run is not owned here, deliberately. It lives on the runner and outlives this list,
--- since nobody stands in front of a picker for twenty seconds. What is owned here is the
--- ticker that redraws the elapsed row, which is only ever about what is on screen.
---
--- The pane follows the highlight, and which of its three faces to draw is decided by the row
--- itself rather than by this file knowing which level it is on. A row says pane equals
--- result, trend, or help, and the same one highlight handler serves every level.

local chooserPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local util = loadfile(chooserPath .. "util.lua")()
local model = loadfile(chooserPath .. "model.lua")()
local pane = loadfile(chooserPath .. "pane.lua")()

local M = { name = "Speedtest.chooser" }

local cfg = {}          -- injected by the plugin root, see M.configure
local net = nil         -- the network this open is about, read once per open
local ticker = nil      -- redraws the elapsed row while a run is in flight
local lastReason = nil  -- why the most recent run did not land, shown until the next one

--------------------------------------------------------------------------------
-- Rows, the model's, plugins/speedtest/model.lua
--------------------------------------------------------------------------------

-- The program named where a note says which one lacks Location Services.
local APP = "Hammerspoon"

local function currentNet()
  if not net then net = util.currentNetwork() end
  return net
end

local function labelFor(netId, fallback)
  return cfg.store.label(netId, fallback)
end

-- What every row the model builds reads, the runner's state, the history and the clock.
local function context()
  return {
    available = cfg.runner.isAvailable(), running = cfg.runner.isRunning(), live = cfg.runner.isLive(),
    elapsed = cfg.runner.elapsed(), latest = cfg.runner.latest(), lastReason = lastReason,
    settings = cfg.store.settings(), net = currentNet(), names = cfg.store.names(), runs = cfg.store.runs(),
    now = os.time(), stamp = util.stamp,
  }
end

local function summaryLine(record)
  return model.summaryLine(record, labelFor(record.net, record.label), util.stamp)
end

--------------------------------------------------------------------------------
-- What the pane says about a row that is not a measurement
--------------------------------------------------------------------------------

-- Whole sentences rather than lines broken to a width, the pane wraps them, model.help.

--------------------------------------------------------------------------------
-- Running
--------------------------------------------------------------------------------

local function redraw()
  if cfg.redrawPresented then cfg.redrawPresented("speedtest", false) end
end

-- Everything the running pane draws from, gathered in one place since the highlight, the progress
-- watcher and the first paint all ask the same question.
local function runningState()
  return {
    samples = cfg.runner.samples(),
    elapsed = cfg.runner.elapsed(),
    limit = cfg.store.settings().maxSeconds,
    live = cfg.runner.isLive(),
  }
end

local function stopTicker()
  if ticker then
    ticker:stop()
    ticker = nil
  end
end

-- One tick a second while a run is in flight, purely so the elapsed row counts up. The
-- redraw is a no op whenever this presentation is not what the stage is showing, so a run
-- started and then walked away from costs a call that does nothing twenty times.
local function startTicker()
  stopTicker()
  ticker = hs.timer.doEvery(1, redraw)
end

-- Fresh figures land about four times a second. The list itself is redrawn once a second by the
-- ticker, since a row of text changing faster than that reads as flicker rather than as progress,
-- while the pane is redrawn on every one of them, since a graph is the one thing that genuinely
-- wants every point. The pane is only touched while the running row is the one under the
-- highlight, so a person reading a past reading during a run is never interrupted by it.
local function onProgress()
  local item = cfg.stageSelectedItem and cfg.stageSelectedItem()
  if not (item and item.pane == "running") then return end
  pane.refreshRunning(runningState())
end

local function startRun()
  if cfg.runner.isRunning() then return end
  lastReason = nil
  local target = currentNet()
  local started = cfg.runner.start(cfg.store.settings(), target, function(record, reason)
    stopTicker()
    if record then
      cfg.store.add(record)
    elseif reason ~= "stopped" then
      -- A stopped run is not a failure and says nothing worth keeping on screen.
      lastReason = reason
    end
    redraw()
  end, onProgress)
  if started then startTicker() end
  redraw()
end

--------------------------------------------------------------------------------
-- The settings, verbs of the actions pane
--------------------------------------------------------------------------------

-- What a run does and how much is kept are verbs of the actions pane, docs/PLAN-ACTION-PANEL.md,
-- each a pick of one of a few through choices, and the two clears behind the panel's own
-- confirm. Until 2026-10-30 they were a page of their own behind a Settings row, each row
-- stepping through a ring of values on Return and the pane explaining the highlighted one. The
-- panel shows every value at once instead, so a setting is one pick rather than a count of
-- presses, and the Run test row's own subtitle still says what a run will do.
--
-- Each choice list is built from a ring of values and a word for each, the value in force
-- marked as current. A setting stored before its key existed reads as the default it would
-- have taken.
-- Writes one setting and redraws, so the Run test row's subtitle follows it at once.
local function setSetting(key, value)
  if value == nil then return end
  cfg.store.setSetting(key, value)
  redraw()
end

local namingChild, networksChild, networkRunsChild

-- The one page here that reads what is typed. The widget must not filter it, since the row
-- IS the query, so this level declares matcher false and every row it builds ignores the
-- text except the one that is made out of it.
function namingChild()
  local target = currentNet()
  local child
  child = {
    placeholder = model.NAMING_PLACEHOLDER,
    -- search-exempt, the field is the name being typed for this network and the row is made from it, so it is input and not a search
    matcher = false,
    rows = function(query)
      return model.namingRows(query, target, cfg.store.names())
    end,
    onSelect = function() return nil end,
    intercept = function(item)
      if item.act == "back" then
        if cfg.stagePop then cfg.stagePop() end
        return true
      end
      if item.act == "nameSet" then
        cfg.store.setName(target.id, item.name)
        if cfg.stagePop then cfg.stagePop() end
        return true
      end
      if item.act == "nameClear" then
        cfg.store.setName(target.id, nil)
        if cfg.stagePop then cfg.stagePop() end
        return true
      end
      return false
    end,
  }
  return child
end

--------------------------------------------------------------------------------
-- Other networks
--------------------------------------------------------------------------------

function networkRunsChild(netId, label)
  local child
  child = {
    placeholder = label,
    rows = function()
      return model.networkRunsRows(context(), netId, label)
    end,
    onSelect = function(item)
      if item.act == "result" then
        local record = cfg.store.byId(item.rid)
        if record then hs.pasteboard.setContents(summaryLine(record)) end
      end
      return nil
    end,
    intercept = function(item)
      if item.act == "back" then
        if cfg.stagePop then cfg.stagePop() end
        return true
      end
      return false
    end,
  }
  return child
end

function networksChild()
  local child
  child = {
    placeholder = model.NETWORKS_PLACEHOLDER,
    rows = function()
      return model.networkRows(context())
    end,
    onSelect = function(item)
      if item.act == "network" then
        return networkRunsChild(item.netId, labelFor(item.netId, item.netId))
      end
      return nil
    end,
    intercept = function(item)
      if item.act == "back" then
        if cfg.stagePop then cfg.stagePop() end
        return true
      end
      return false
    end,
  }
  return child
end

--------------------------------------------------------------------------------
-- The top level
--------------------------------------------------------------------------------

--- chooser.rows(query) - the top level list. The widget filters, so the query is not read
--- here.
function M.rows()
  return model.topRows(context())
end

--- chooser.select(item) - what a completed row does. A child returned from here is pushed by
--- the stage in place, so a level is a returned table rather than anything wired by hand.
function M.select(item)
  if not item then return nil end
  if item.act == "networks" then return networksChild() end
  if item.act == "result" then
    local record = cfg.store.byId(item.rid)
    if record then hs.pasteboard.setContents(summaryLine(record)) end
    return nil
  end
  return nil
end

--- chooser.intercept(item) - asked before a row completes. Both rows here mutate the list
--- they stand on rather than going anywhere, so both answer stay and the list stays open with
--- the highlight where the person left it.
function M.intercept(item)
  if not item then return false end
  if item.act == "run" then
    startRun()
    return "stay"
  end
  if item.act == "stop" then
    cfg.runner.stop()
    stopTicker()
    redraw()
    return "stay"
  end
  return false
end

--------------------------------------------------------------------------------
-- The pane, following the highlight
--------------------------------------------------------------------------------

local function describe(item)
  if not item then
    pane.clear()
    return
  end
  local face = item.pane
  if face == "result" then
    local record = cfg.store.byId(item.rid)
    if record then
      pane.showResult(record, labelFor(record.net, record.label), cfg.store.forNetwork(record.net))
    else
      pane.clear()
    end
  elseif face == "trend" then
    local netId = item.netId or currentNet().id
    local target = (netId == currentNet().id) and currentNet() or nil
    local label = labelFor(netId, target and target.label or netId)
    pane.showTrend(cfg.store.forNetwork(netId), label,
      target and model.nameNote(target, cfg.store.names(), APP) or nil)
  elseif face == "running" then
    pane.refreshRunning(runningState())
  elseif face == "help" then
    local block = model.help(item.help, APP)
    if block then
      pane.showText(block.title, block.lines)
    else
      pane.clear()
    end
  else
    pane.clear()
  end
end

--- chooser.onHighlight(item) - the pane follows the highlight and nothing else.
function M.onHighlight(item)
  describe(item)
end

local function renderHighlighted()
  describe(cfg.stageSelectedItem and cfg.stageSelectedItem())
end

--- chooser.onPositioned(chooserFrame, previewPaneFrame) - dock the pane where the stage put it.
--- Told both frames as nil once when a different presentation becomes current, which is the
--- signal to erase, never onClose, since that nil pair is a swap rather than a close.
function M.onPositioned(_, previewPaneFrame)
  if previewPaneFrame then
    pane.dock(previewPaneFrame)
    -- The atom seeds the highlight before it positions anything, so the first onHighlight
    -- lands with nowhere to draw. This is what fills the pane on open.
    renderHighlighted()
  else
    pane.hide()
  end
end

--- chooser.onPresent() - reread which network this is, since the answer changes when a person
--- moves, and an open is the only moment worth asking.
function M.onPresent()
  net = util.currentNetwork()
end

--- chooser.onClose() - the stage hid entirely. The pane goes with it and the network is
--- forgotten so the next open asks again. The run is deliberately left alone.
function M.onClose()
  net = nil
  pane.destroy()
end

--- chooser.placeholder() - names the list, never a key.
function M.placeholder()
  return model.PLACEHOLDER
end

--- chooser.previewPaneWidth() - resolved once at register, by which point configure has already run,
--- so this answers the real reservation. A root that injected no surface gets the list with no
--- preview pane rect rather than a rect nothing can draw in.
function M.previewPaneWidth()
  return pane.isEnabled() and true or 0
end

--- chooser.show() - the fallback door registry.open keeps, for a path that has no presentation
--- to push. Everything ordinary reaches this list through the stage instead.
function M.show()
  if cfg.stagePresent then cfg.stagePresent("speedtest") end
end

--- chooser.onScroll(points) - a trackpad scroll over the preview pane.
--- The atom watches for it over the preview pane rect and normalises a wheel notch against a
--- trackpad's pixels before calling this, so a pane never has an opinion about direction. A canvas
--- cannot report a scroll of its own, which is why this arrives from the atom rather than from the
--- pane noticing anything.
function M.onScroll(points)
  pane.scrollBy(points)
end

--------------------------------------------------------------------------------
-- The actions pane's verbs, colon called, since the root hands a surface method its module first
--------------------------------------------------------------------------------

-- Each setting's values and words are the model's, model.choices, by the verb's name. The panel
-- hands a choice's value back, which the model's ref reads as the setting's own.
local function choicesFor(verb)
  local out = {}
  for _, c in ipairs(model.choices(verb, cfg.store.settings())) do
    local _, value = model.choiceValue(verb, c.ref)
    out[#out + 1] = { title = c.title, subtitle = c.subtitle, value = value, current = c.current }
  end
  return out
end

function M:directionChoices() return choicesFor("setDirection") end
function M:setDirection(value) setSetting("direction", value) end

function M:measurementChoices() return choicesFor("setMeasurement") end
function M:setMeasurement(value) setSetting("sequential", value) end

function M:runtimeChoices() return choicesFor("setRuntime") end
function M:setRuntime(value) setSetting("maxSeconds", value) end

function M:protocolChoices() return choicesFor("setProtocol") end
function M:setProtocol(value) setSetting("protocol", value) end

function M:relayChoices() return choicesFor("setRelay") end
function M:setRelay(value) setSetting("privateRelay", value) end

function M:capChoices() return choicesFor("setCap") end
function M:setCap(value) setSetting("cap", value) end

--- chooser:nameNetwork() - opens the name field for the network this open is about.
function M:nameNetwork()
  if cfg.stagePush then cfg.stagePush(namingChild()) end
end

--- chooser:hasRuns(item) -> boolean. Whether this network keeps any run, which Clear this
--- network needs to have anything to clear.
function M:hasRuns()
  return #cfg.store.forNetwork(currentNet().id) > 0
end

--- chooser:hasHistory(item) -> boolean. Whether any network keeps a run.
function M:hasHistory()
  return #cfg.store.networks() > 0
end

--- chooser:clearNetwork() - forgets every run kept for this network, after the panel's confirm.
function M:clearNetwork()
  cfg.store.clear(currentNet().id)
  redraw()
end

--- chooser:clearEverything() - forgets every run for every network, after the panel's confirm.
function M:clearEverything()
  cfg.store.clear(nil)
  redraw()
end

--- chooser.configure(opts) - injected by this plugin's own composition root, which is the only
--- file that names the runner, the store, and the pane.
function M.configure(opts)
  for k, v in pairs(opts or {}) do cfg[k] = v end
  -- The shared preview pane the root grants for `previewPane = true`. It hands the kit to the pane's
  -- describer on every paint, so the kit is not passed here.
  pane.configure({ previewPane = cfg.previewPane })
  return M
end

return M
