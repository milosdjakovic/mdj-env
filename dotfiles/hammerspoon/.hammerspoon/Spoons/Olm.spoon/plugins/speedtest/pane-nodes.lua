--- What the speedtest pane looks like, as UI kit nodes and nothing else. It holds no canvas, no
--- scroll and no state, one function for each thing the pane can show, a run being taken right
--- now, a finished run, the trend across a network's history, and a block of explanation, so
--- pane.lua can decide what to show and when to draw it without knowing how any of it is built.
--- The kit arrives as the first argument of every function, since this file never loads it, which
--- also lets the unit case drive it with a bare kit and no canvas. Nothing here names a font, a
--- size, a line height or a colour literal, every piece of text is one of the kit's roles and
--- every colour a role name.
---
--- The roles. A large figure and the words that stand where one would be are title, a heading is
--- the kit's heading, a line a person reads as content is body, and an explanation or a line of
--- metadata is caption, which is drawn in subtext. Nothing is drawn louder than its role, so
--- emphasis comes from the colour a figure is given and never from an extra size. A heading is in
--- capitals, the way every Olm pane heads a section, and every other line and fact starts with a
--- capital.
---
--- EVERY GRAPH HERE IS ONE OF TWO KINDS AND THE DIFFERENCE IS NOT DECORATION. A curve is drawn
--- for a continuous sample, throughput measured four times a second through one run or latency
--- measured through one load, where the space between two points means elapsed time and joining
--- them is telling the truth. Bars are drawn for a series of separate runs, where the space
--- between two of them is however long the person went without measuring, and a line joining them
--- would draw a slope through a gap it knows nothing about. A single run therefore gets one bar
--- rather than a flat line, which is also why a network with one reading is shown that reading's
--- own shape instead of a trend that cannot exist yet.
---
--- The colours of a graph are ranks. The download is the first series and so primary, the upload
--- the second and so secondary, and the strip of latency or responsiveness the third and so
--- tertiary, in every view, so a series is the same colour wherever it is drawn. A baseline is the
--- border colour, the same rule colour a divider is drawn in.

local nodesPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local model = loadfile(nodesPath .. "model.lua")()

local M = {}

-- The gap between one block and the next, and between a heading and what it heads.
M.GAP = "m"
M.HEADING_GAP = "xs"

-- The geometry of a graph rather than type, so these stay numbers, the model's, since a page names
-- each graph's height.
M.GRAPH_H = model.GRAPH_H
M.STRIP_H = model.STRIP_H
-- Room under a run of bars for the mark that says which one is the newest, drawn below the
-- baseline, two points down and two high, with a little air left under it.
M.MARK_ROOM = 6
M.MARK_DROP, M.MARK_H = 2, 2
-- A bar is wide enough to read as one and capped so two runs do not draw as two great slabs, with
-- the gap between neighbours taken out of the slot rather than out of the width. A bar is never
-- shorter than MIN_BAR_H, so a reading that rounds to nothing is still a reading.
M.BAR_MIN_W, M.BAR_MAX_W, M.BAR_GAP = 2, 18, 3
M.MIN_BAR_H = 1.5

-- The direction a figure measures, shown as a symbol before its number, so the two figures can
-- share one row and still say which is which without a word. Specs rather than keys, since the
-- kit's icon node takes a spec, and the same two are declared in the manifest's icons, so the
-- symbol source renders them at load.
M.ARROWS = {
  down = { emoji = "\u{2B07}\u{FE0F}", sf = "arrow.down" },
  up = { emoji = "\u{2B06}\u{FE0F}", sf = "arrow.up" },
}

--------------------------------------------------------------------------------
-- Figures
--------------------------------------------------------------------------------

-- The width of one string at a role, measured whole the way the layout engine measures a text, so
-- a slot sized from it is exactly as wide as the text it is meant to hold.
local function widthOf(ui, str, role)
  local measure = ui.measure
  if measure.exact then return measure:exact(str, role.font, role.size) end
  return measure:width(str, role.font, role.size)
end

-- The widest digit, per font and size, measured once. A figure is rebuilt about four times a
-- second while a run is on, and a measurement asks the system.
local widest = {}

--- M.figureSlot(ui, number) -> points, how wide the slot a figure's number is drawn in must be.
---
--- The title role is the proportional system font, whose digits have different widths, measured
--- on 2026-11-04 at 10.8 points for a 1 and 15.0 for a 9, so a figure drawn at its own width
--- pushes the unit beside it sideways every time a live reading changes, from 81.1 to 88.8 and
--- back. The font cannot be asked for tabular digits, the canvas takes a font by name and size
--- and nothing else, and naming another font is not allowed here, so the number sits right
--- aligned in a slot as wide as the widest value with the same count of digits, the widest digit
--- found by measuring all ten. Sized for the digits shown rather than for a fixed three before the
--- point, which put a whole blank digit in front of a two digit reading, so a figure starts where
--- the headings below it start and moves only when its count of digits changes, which is a real
--- change rather than a jitter.
function M.figureSlot(ui, number)
  local role = ui.tokens().text.title
  local key = role.font .. "\0" .. tostring(role.size)
  local digit = widest[key]
  if not digit then
    local digitW = 0
    digit = "0"
    for d = 0, 9 do
      local w = widthOf(ui, tostring(d), role)
      if w > digitW then digit, digitW = tostring(d), w end
    end
    widest[key] = digit
  end
  local own = math.ceil(widthOf(ui, number, role))
  local whole, fraction = tostring(number):match("^(%d+)%.?(%d*)$")
  if not whole then return own end
  local shape = digit:rep(#whole) .. ((#fraction > 0) and ("." .. digit:rep(#fraction)) or "")
  return math.max(math.ceil(widthOf(ui, shape, role)), own)
end

--- M.figure(ui, direction, number) -> node, a large figure, an arrow saying which direction it
--- measures, the number right aligned in its slot, see figureSlot, and the unit after it in
--- subtext, so the number is what reads first.
function M.figure(ui, direction, number)
  return ui.row({
    ui.icon(M.ARROWS[direction], "row"),
    ui.text(number, "title", { align = ui.aligns.right, width = M.figureSlot(ui, number) }),
    ui.text("Mbps", "title", { color = "subtext" }),
  }, { gap = "s", align = ui.rowAligns.center, fill = false })
end

--- M.figures(ui, down, up) -> node, the download and the upload side by side in one row, the
--- download first since it is the first series, or nil when neither is known.
function M.figures(ui, down, up)
  local row = {}
  if down then row[#row + 1] = M.figure(ui, "down", down) end
  if up then row[#row + 1] = M.figure(ui, "up", up) end
  if #row == 0 then return nil end
  return ui.row(row, { gap = "xl", align = ui.rowAligns.center, fill = false })
end

--------------------------------------------------------------------------------
-- Graphs
--------------------------------------------------------------------------------

--- M.peak(values) -> the largest value, 0 for a list with none.
M.peak = model.peak

-- The colour a graph series is drawn in, a role name checked when the node is built so a
-- misspelling is a line number rather than an invisible line.
local function seriesColor(ui, color)
  local roles = ui.tokens().colors
  if not roles[color] then
    error("speedtest graph, unknown colour '" .. tostring(color) .. "'", 3)
  end
  return color
end

local function baseline(rect, base, tokens)
  return { type = "segments", action = "stroke", strokeWidth = tokens.stroke.border, strokeColor = tokens.colors.border,
    coordinates = { { x = rect.x, y = base }, { x = rect.x + rect.w, y = base } } }
end

--- M.curve(ui, values, color, height) -> node. A continuous sample drawn as a line across the
--- full width, oldest at the left. The baseline is always drawn, so a series too short to plot
--- reads as waiting rather than as a gap. Scaled from zero rather than from its own floor, since
--- throughput and latency are both absolute questions and a curve floating on its own minimum
--- makes a steady link look like a mountain range.
function M.curve(ui, values, color, height)
  height = height or M.GRAPH_H
  color = seriesColor(ui, color)
  return ui.raw(height, function(rect, tokens)
    local base = rect.y + height
    local els = { baseline(rect, base, tokens) }
    if type(values) ~= "table" or #values < 2 then return els end
    local hi = M.peak(values)
    if hi <= 0 then return els end
    local step = rect.w / (#values - 1)
    local coordinates = {}
    for i, v in ipairs(values) do
      coordinates[i] = { x = rect.x + (i - 1) * step, y = base - (v / hi) * (height - 1) }
    end
    els[#els + 1] = { type = "segments", action = "stroke", strokeWidth = tokens.stroke.graph,
      strokeColor = tokens.colors[color], strokeCapStyle = "round", coordinates = coordinates }
    return els
  end)
end

--- M.bars(ui, values, color, height, mark) -> node. A series of separate runs, one bar each,
--- oldest at the left, see this file's own header for why these are never joined into a line.
--- With mark true the newest bar carries a small mark under the baseline, in the series colour, so
--- the reading being looked at is findable among its own history, and the node is MARK_ROOM
--- taller to hold it. A single bar is not marked, there is nothing to find it among.
function M.bars(ui, values, color, height, mark)
  height = height or M.GRAPH_H
  color = seriesColor(ui, color)
  return ui.raw(height + (mark and M.MARK_ROOM or 0), function(rect, tokens)
    local base = rect.y + height
    local els = { baseline(rect, base, tokens) }
    if type(values) ~= "table" or #values == 0 then return els end
    local hi = M.peak(values)
    if hi <= 0 then return els end
    local slot = rect.w / #values
    local barW = math.max(M.BAR_MIN_W, math.min(M.BAR_MAX_W, slot - M.BAR_GAP))
    for i, v in ipairs(values) do
      local h = math.max(M.MIN_BAR_H, (v / hi) * (height - 1))
      els[#els + 1] = { type = "rectangle", action = "fill", fillColor = tokens.colors[color],
        frame = { x = rect.x + (i - 1) * slot + (slot - barW) / 2, y = base - h, w = barW, h = h } }
    end
    if mark and #values >= 2 then
      els[#els + 1] = { type = "rectangle", action = "fill", fillColor = tokens.colors[color],
        frame = { x = rect.x + (#values - 1) * slot + (slot - barW) / 2, y = base + M.MARK_DROP,
                  w = barW, h = M.MARK_H } }
    end
    return els
  end)
end

--------------------------------------------------------------------------------
-- A page, the model's, drawn as kit nodes
--------------------------------------------------------------------------------
--
-- What each view says is plugins/speedtest/model.lua's, a page of sections, so Olm.app draws the
-- same page through its own pane. This file only turns one into kit nodes, a section a stack with the
-- heading gap and the page a stack with the block gap.

local item

local function items(ui, list)
  local out = {}
  for _, it in ipairs(list or {}) do
    local node = item(ui, it)
    if node then out[#out + 1] = node end
  end
  return out
end

function item(ui, it)
  local kind = it.kind
  if kind == "heading" then return ui.heading(it.label, it.facts) end
  if kind == "figures" then return M.figures(ui, it.down, it.up) end
  if kind == "title" then return ui.text(it.text, "title", it.muted and { color = "subtext" } or nil) end
  if kind == "body" then return ui.text(it.text, "body") end
  -- A line of metadata, cut at the pane width rather than wrapped.
  if kind == "meta" then return ui.text(it.text, "caption") end
  -- A sentence or two of explanation, wrapped at the pane width.
  if kind == "paragraph" then return ui.text(it.text, "caption", { wrap = true }) end
  if kind == "curve" then return M.curve(ui, it.values, it.color, it.height) end
  if kind == "bars" then return M.bars(ui, it.values, it.color, it.height, it.mark) end
  if kind == "stack" then return ui.stack(items(ui, it.items)) end
  if kind == "spacer" then return ui.spacer(M.GAP) end
  error("speedtest pane, unknown page item '" .. tostring(kind) .. "'", 2)
end

--- M.page(ui, page) -> node, a page of the model's drawn.
function M.page(ui, page)
  local blocks = {}
  for _, section in ipairs(page) do
    blocks[#blocks + 1] = ui.stack(items(ui, section), { gap = M.HEADING_GAP })
  end
  return ui.stack(blocks, { gap = M.GAP })
end

--- M.running(ui, state) -> node, the run being taken, model.runningPage.
function M.running(ui, state) return M.page(ui, model.runningPage(state)) end

--- M.result(ui, record, label, history) -> node, one finished run in full, model.resultPage.
function M.result(ui, record, label, history) return M.page(ui, model.resultPage(record, label, history)) end

--- M.trend(ui, history, label, note) -> node, a network's own past, model.trendPage.
function M.trend(ui, history, label, note) return M.page(ui, model.trendPage(history, label, note)) end

--- M.text(ui, title, lines) -> node, a block of explanation, model.textPage.
function M.text(ui, title, lines) return M.page(ui, model.textPage(title, lines)) end

M.standing, M.linkLine, M.stateLine, M.series = model.standing, model.linkLine, model.stateLine, model.series

return M
