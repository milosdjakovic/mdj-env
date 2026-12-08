--- === Swift view ===
---
--- The swift chooser's view, the Lua half of a native panel. It satisfies lib/chooser/view.lua
--- the way lib/chooser/providers/default/canvas.lua does, and it is a Humble Object over the
--- Swift library in native/. It keeps no rule of its own. Each contract method turns the
--- engine's scene into plain data and hands it to the library, and each event the library sends
--- back is turned into the one engine call the view contract names for it. What a key means,
--- what choosing does and when anything fires stay in lib/chooser/engine/init.lua.
---
--- Everything Swift draws with comes from here, and everything here comes from the UI kit's
--- tokens through the engine's scene, the colour roles, the type roles' fonts and sizes, the
--- surface radius and the space steps, and from the engine's geometry, the rectangles and the
--- row metrics. No colour, font or size is written in this file or in the Swift sources, so a
--- theme or a typography change reaches the native panel exactly as it reaches the canvas.
---
--- The key order is run on the Swift side, since the field's editing sits in the middle of it
--- and the field is native. Swift asks dismiss, yields and listKey before its field edits,
--- emptyBackspace for a backspace on an empty field, and leftover after, and native/Panel.swift's
--- header says exactly which key goes where. Each event carries the key as the bytes of its
--- event, which hs.eventtap.event.newEventFromData turns back into the event the engine reads,
--- its key code, its flags and its autorepeat bit, the same object a tap would have handed it.
---
--- A press outside the panel is reported with its point and decided here, against the engine's
--- rects. A press inside the preview pane rect, or in the gap between it and the canvas, keeps the
--- list and asks the panel to take key again, and any other left press hides it. The gap is
--- inside on purpose, since with a preview pane the panel's one shape of glass spans it, which is
--- the one place this differs from the canvas view. The panel losing key while up, to another
--- application's own shortcut or anything else, hides the list too, see native/Panel.swift's THE
--- FOCUS. A scroll over the preview pane is claimed
--- by a scroll wheel tap this view runs while it is started, the way the canvas view's mouse tap
--- claims it, since an event monitor in Swift could only watch it go by and the window under the
--- pointer would scroll too. The one exception is a preview pane drawn in this panel's own window,
--- which is a native scroll view, so a scroll over it is left to AppKit, which hands it to that
--- view with its momentum. View colon _onScroll is the one place the tap and the hosting meet,
--- and it asks the panel, through native.hostsPane, rather than knowing where a pane is drawn.
---
--- View.configure(opts) takes opts.ui, the UI kit, and opts.icon, the icon resolver. View.attach
--- (native) points the library's one callback at this file's dispatch. View.new(engine, native)
--- builds a view, and with it a panel of its own, for one engine instance.

local herePath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local function load(relPath)
  local chunk, err = loadfile(herePath .. relPath)
  if not chunk then
    error("Swift view: failed to load " .. relPath .. ", " .. tostring(err))
  end
  return chunk()
end

-- THE SEAM, the same one the engine names. The list model and the geometry are pure and still
-- live beside the canvas view, where the engine loads them from. This view reads the model for
-- which rows are on screen, to number them, and the geometry for the icon's padding in a row.
local listModel = load("../default/list/model.lua")
local geometry = load("../default/geometry.lua")
local bottomBarLib = load("../default/bottombar.lua")
-- The kit's key chip, for the one rule a chip's corner follows.
local keycapLib = load("../../../ui/keycap.lua")
-- The one vocabulary of keys. A chord crosses into Swift as lists of glyphs, one entry per key,
-- through its wire, so the bridge never carries a chord joined into a string.
local kbd = load("../../../kbd.lua")

-- Command and each digit one through nine, as the wire, the shortcut of the row in that slot.
local NUMBER_KEYS = {}
for i = 1, 9 do NUMBER_KEYS[i] = kbd.wire(kbd.of(kbd.Cmd, kbd.named(tostring(i))))[1] end
local fieldKeys = load("fieldkeys.lua")

-- The injected UI kit, read for the nested radius, nil until View.configure runs.
local UI = nil

-- The injected icon resolver, function(icon, owner) -> hs.image or nil, read at every draw so a
-- light and dark switch reaches a row's icon with nothing watching for it.
local ICON = nil

-- The injected symbol resolver, function(icon, owner) -> the system symbol's name or nil. An icon that
-- is one is sent by name where it stands beside text, an actions pane line or the bar's info icon,
-- and the library draws it as one more glyph of that text, Crisp.symbol, Milos's call on 2026-11-19.
local SYMBOL = nil

-- An icon beside text, its symbol's name when it is one, otherwise its picture and whether that is
-- one colour.
local function besideText(icon, owner)
  if icon == nil then return nil end
  local name = SYMBOL and SYMBOL(icon, owner) or nil
  if name then return nil, false, name end
  if ICON then
    local image, tint = ICON(icon, owner)
    return image, tint == true, nil
  end
  return nil
end

-- What the list says when a typed query left no rows, the canvas view's own words.
local NO_RESULTS = "No results"

-- Every view built so far, by the id its panel answered, so the one callback finds its view.
local views = {}

--------------------------------------------------------------------------------
-- Small stateless helpers
--------------------------------------------------------------------------------

-- A colour with its alpha multiplied, how a disabled row and the placeholder are dimmed.
local function faded(color, factor)
  local c = {}
  for k, v in pairs(color or {}) do c[k] = v end
  c.alpha = (c.alpha or 1) * factor
  return c
end

local function pointInRect(point, rect)
  return rect ~= nil
    and point.x >= rect.x and point.x < rect.x + rect.w
    and point.y >= rect.y and point.y < rect.y + rect.h
end

local function toLocal(rect, origin)
  if not rect then return nil end
  return { x = rect.x - origin.x, y = rect.y - origin.y, w = rect.w, h = rect.h }
end

-- The span from the canvas rect to the preview pane rect, the gap between them included, or nil
-- with no previewPane.
local function spanOf(canvas, previewPane)
  if not (canvas and previewPane) then return nil end
  local x0, y0 = math.min(canvas.x, previewPane.x), math.min(canvas.y, previewPane.y)
  local x1 = math.max(canvas.x + canvas.w, previewPane.x + previewPane.w)
  local y1 = math.max(canvas.y + canvas.h, previewPane.y + previewPane.h)
  return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

-- The window the panel stands in, the canvas rect alone or the span to the preview pane, and where
-- the list's content and the preview pane's region sit inside it, in the window's own space with y
-- measured down.
local function windowRects(canvas, previewPane)
  local window = spanOf(canvas, previewPane)
  if not window then
    return canvas, { x = 0, y = 0, w = canvas.w, h = canvas.h }, nil
  end
  return window, toLocal(canvas, window), toLocal(previewPane, window)
end

local function font(name, size)
  return { name = name, size = size }
end

-- A title or subtitle as a plain string, since a consumer may hand an hs.styledtext value.
local function plain(value)
  if value == nil then return "" end
  if type(value) == "string" then return value end
  if type(value) == "userdata" and value.getString then return value:getString() end
  return tostring(value)
end

-- The event a key's bytes describe, the one hs.eventtap.event the engine reads.
local function eventOf(data)
  if type(data) ~= "string" then return nil end
  return hs.eventtap.event.newEventFromData(data)
end

--------------------------------------------------------------------------------
-- Instance
--------------------------------------------------------------------------------

local View = {}
View.__index = View

--- View colon restyle, arity zero. The colours and fonts of the scene's tokens, handed to Swift.
function View:restyle()
  local s = self.engine:scene()
  local T, face = s.tokens, s.type
  local text = T.text
  self.native.style(self.id, {
    text = T.colors.foreground,
    textDim = faded(T.colors.foreground, T.alpha.dim),
    sub = T.colors.subtext,
    subDim = faded(T.colors.subtext, T.alpha.dim),
    highlight = T.colors.highlight,
    number = T.colors[text.section.color],
    background = T.colors.background,
    caption = T.colors[text.caption.color],
    badge = T.colors[text.section.color],
    -- The chip every chord stands on, the foreground faded so it reads on the glass, on a lit
    -- group and on a highlighted line alike.
    keycap = UI.keycapColor(T),
    fieldFont = font(face.fieldFont, face.fieldSize),
    titleFont = font(face.font, face.textSize),
    subFont = font(face.subFont, face.subSize),
    numberFont = font(face.numFont, face.numSize),
    -- The row shortcuts, drawn as bare key caps, Command and the slot's digit, and Return on the
    -- selected row, from lib/kbd.lua.
    numberKeys = NUMBER_KEYS,
    returnKey = kbd.wire(kbd.of(kbd.Return)),
    captionFont = font(text.caption.font, text.caption.size),
    -- The key cap's glyphs, in the role the kit's hint badge names, see BADGE_RULES in lib/ui/style.lua.
    keycapFont = font(text[T.badge.hint.text].font, text[T.badge.hint.text].size),
    -- A row's shortcut, the same keys at the row title's size, see lib/ui/keycap.lua's sizeRole.
    rowKeyFont = font(text[T.badge.hint.text].font, text.body.size),
    -- The weight every symbol drawn as an icon takes, see stroke in lib/ui/style.lua.
    symbolWeight = (T.stroke or {}).symbol,
    radius = T.radius.surface,
    highlightRadius = UI.nestedRadius(T.radius.surface, s.layout.marginX),
  })
end

--- View colon place, arity one. With a preview pane the panel's one shape of glass spans
--- rects.canvas, the gap and rects.previewPane, the list's content on the canvas rect and the
--- preview pane's region beside it with nothing drawn between them, and with none it is the canvas
--- rect alone. The field, the list and the bar go on the engine's own rects
--- in the canvas's own space as before, with the row metrics of the layout the list is drawn to.
--- With a preview pane the bar's rect runs past the canvas under the gap and the pane, see
--- spansBottomBar, and it floats over the pane's region. The preview pane is
--- handed over in screen space too, since a preview pane is matched to this panel on it.
function View:place(rects)
  local s = self.engine:scene()
  local L, T = s.drawLayout, s.tokens
  local origin = rects.canvas
  local iconPad, iconPadLeft = geometry.iconPad(L)
  local window, listFrame, paneFrame = windowRects(rects.canvas, rects.previewPane)
  self.native.place(self.id, {
    canvas = rects.canvas,
    window = window,
    listFrame = listFrame,
    paneFrame = paneFrame,
    previewPane = rects.previewPane,
    field = toLocal(rects.field, origin),
    list = toLocal(rects.list, origin),
    bottomBar = toLocal(rects.bottomBar, origin),
    rowH = L.rowH,
    iconSize = L.iconSize,
    iconFrame = L.iconFrame or L.iconSize,
    iconPad = iconPad,
    iconPadLeft = iconPadLeft,
    iconGap = L.iconGap,
    padX = L.padX,
    numW = L.numW or L.iconSize,
    padBottom = L.padBottom or 0,
    pad = T.pad,
    showNumbers = L.showRowNumbers == true,
    barInset = s.layout.marginX,
    barGap = T.space.s,
    barGapWide = T.space.l,
    infoIcon = T.text.section.lineHeight,
    keysPad = T.pad,
    barPad = T.pad,
    barPillH = bottomBarLib.height(T),
    barPillPad = bottomBarLib.padding(T),
    keycapH = T.badge.hint.height,
    -- The chip's corner, the kit's keycap rule, a share of its height.
    keycapRadius = keycapLib.radius(T, "hint") or -1,
    keycapPadX = T.badge.hint.padX,
    keycapGap = T.badge.hint.gap,
    keycapOr = bottomBarLib.ALT_WORD,
  })
end

--- View colon presentRows, arity one. The rows as they came, in a list of their own, since Swift
--- is handed plain strings at draw time rather than a styled value the engine would hold.
function View:presentRows(rows)
  local out = {}
  for i = 1, #rows do out[i] = rows[i] end
  return out
end

--- View colon text, arity zero. The native field's text.
function View:text()
  return self.native.text(self.id)
end

--- View colon setText, arity one. Replaces the field's text, caret after it, and tells the engine
--- before returning, since a native field reports no change made by code.
function View:setText(text)
  self.native.setText(self.id, text or "")
  self.engine:fieldChanged(self.native.text(self.id))
end

--- View colon feedKey, arity one. A key heard by another route, handed to the panel as its bytes
--- so it takes the path a typed one takes. Nothing relays one today, since the swift provider
--- is handed no focus hold, but the contract asks for it.
function View:feedKey(ev)
  self.native.feedKey(self.id, ev:asData())
end

-- The row a disabled or enabled title and its picture become for Swift. icon is the picture this
-- view resolved for the row's icon key, or nil while the row has not been near the viewport. The
-- engine's row of more goes as muted, its title in the subtext colour, as the canvas view draws it.
-- tint says the resolved icon is one colour, which Swift recolours while a solid highlight lights
-- the row, as it does the title. A row's own picture in image is never recoloured.
local function rowData(row, icon, tint)
  local image, tinted = row.image, false
  if image == nil then image, tinted = icon or nil, icon and tint == true or false end
  return { title = plain(row.title), subtitle = plain(row.subTitle), enabled = row.enabled ~= false,
    muted = row.more == true, image = image, tint = tinted }
end

-- The rows whose icon is resolved, the ones the viewport shows and one viewport's worth past each
-- edge, so a scroll of up to a page lands on rows that already carry their picture. Answers the
-- first and the last index, or 1 and 0 for an empty list. The canvas view resolves an icon only
-- for a row it paints, and this is the same rule for a list Swift scrolls on its own.
local function iconWindow(ns)
  local visible = listModel.visibleRows(ns)
  if #visible == 0 then return 1, 0 end
  local first, last = visible[1].index, visible[#visible].index
  local margin = #visible
  return math.max(1, first - margin), math.min(#ns.filtered, last + margin)
end

-- The bottom bar model flattened for Swift, every chord through kbd.wire, a list of alternatives each a
-- list of glyphs, which a KeyCap draws as one chip per alternative and one glyph per key.
local function bottomBarData(model)
  if not model then return nil end
  local right, keys = {}, {}
  for _, r in ipairs(model.right or {}) do
    right[#right + 1] = { label = r.label or "", chord = kbd.wire(r.chord), action = r.action, fit = r.fit == true }
  end
  for _, k in ipairs(model.keys or {}) do
    keys[#keys + 1] = { label = k.label or "", chord = kbd.wire(k.badges), section = k.section,
      lead = k.lead and kbd.wire(k.lead) or nil }
  end
  local icon = model.infoIcon
  local keysImage, keysTint, keysSymbol = nil, false, nil
  if icon then keysImage, keysTint, keysSymbol = besideText(icon.icon, icon.owner) end
  return { right = right, keys = keys, keysChord = kbd.wire(model.keysChord), title = model.title,
    panelOpen = model.panelOpen == true, panelTitle = model.panelTitle,
    panelHeld = model.panelField and model.panelField.held or nil,
    panelPlaceholder = model.panelField and model.panelField.placeholder or nil,
    keysImage = keysImage or nil, keysTint = keysImage ~= nil and keysTint == true, keysSymbol = keysSymbol }
end

-- Resolves the icon of every row from lo to hi not asked yet, through the injected resolver, and
-- remembers each answer by index, false for a row with nothing to resolve or nothing drawn yet.
-- Answers the rows that gained a picture the panel does not have, as index and image pairs.
function View:_resolveIcons(rows, lo, hi)
  local gained = {}
  for i = lo, hi do
    if self._icons[i] == nil then
      local row = rows[i]
      local image, tint = nil, false
      if row and row.image == nil and row.icon ~= nil and ICON then
        image, tint = ICON(row.icon, row.iconOwner)
      end
      self._icons[i] = image or false
      self._tints[i] = tint == true
      if image then gained[#gained + 1] = { index = i, image = image, tint = tint == true } end
    end
  end
  return gained
end

-- How many rows the prefetch resolves per tick, and how often it ticks, small enough that a tick
-- never holds the main thread long enough to be felt. An icon costs about 0.66 ms, measured on
-- 2026-10-30, so a tick is about 10 ms.
local PREFETCH_ROWS = 16
local PREFETCH_EVERY = 0.05

-- Resolves every row's icon in small chunks while the list is idle, after the rows near the
-- viewport, so a flick reaches rows that already carry their picture and a scroll never needs Lua.
-- A tick does nothing while the person scrolls, and the timer ends once every row is asked, when
-- the list changes, or when the view stops. The handle is kept, see the timer rule in AGENTS.md.
-- from, when given, is the row to start at, the first row on screen after a scroll, and the
-- prefetch goes on from there to the end and then from the top.
function View:_startPrefetch(from)
  self:_stopPrefetch()
  if not (hs and hs.timer and hs.timer.doEvery) then return end
  local rows = self._sentRows
  if not rows or #rows == 0 then return end
  local start = math.max(1, math.min(from or 1, #rows))
  local step = 0
  self._prefetchTimer = hs.timer.doEvery(PREFETCH_EVERY, function()
    if self._live then return end
    if self._sentRows ~= rows then return self:_stopPrefetch() end
    local gained, asked = {}, 0
    while step < #rows and asked < PREFETCH_ROWS do
      local at = (start - 1 + step) % #rows + 1
      if self._icons[at] == nil then
        asked = asked + 1
        for _, g in ipairs(self:_resolveIcons(rows, at, at)) do gained[#gained + 1] = g end
      end
      step = step + 1
    end
    if #gained > 0 then self.native.setImages(self.id, gained) end
    if step >= #rows then self:_stopPrefetch() end
  end)
end

function View:_stopPrefetch()
  if self._prefetchTimer then
    self._prefetchTimer:stop()
    self._prefetchTimer = nil
  end
end

-- Resolves the icons the native list asked for, the rows it has on screen or is about to, and
-- sends only those that gained a picture.
function View:_wantIcons(list)
  local rows = self._sentRows
  if not rows or type(list) ~= "string" then return end
  local gained = {}
  for word in list:gmatch("%d+") do
    local i = tonumber(word)
    if i and i >= 1 and i <= #rows and self._icons[i] == nil then
      for _, g in ipairs(self:_resolveIcons(rows, i, i)) do gained[#gained + 1] = g end
    end
  end
  if #gained > 0 then self.native.setImages(self.id, gained) end
end

-- After a native scroll, the prefetch starts again from the first row on screen, so the rows the
-- scroll landed on get their icons first, a few per tick. Resolving them here instead held the
-- main thread for 199 ms at the end of one flick, measured on 2026-10-30.
function View:_scrolled()
  local s = self.engine:scene()
  if not s.rects or s.list == nil then return end
  local ns = listModel.normalized(s.list)
  if ns.filtered ~= self._sentRows then return self:redraw() end
  local visible = listModel.visibleRows(ns)
  local missing = false
  for _, e in ipairs(visible) do
    if self._icons[e.index] == nil then missing = true break end
  end
  if missing then self:_startPrefetch(visible[1] and visible[1].index or 1) end
end

--- View colon redraw, arity zero. Sends the rows when the engine holds a new list, or when rows
--- that came near the viewport gained their icon, then the state the scene says now. An icon is
--- resolved only for a row in iconWindow, so opening a long list draws a few pages of icons and
--- not its whole catalog, and a row that gains its icon later is sent alone through setImages,
--- never the whole list again. Nothing before the first place.
function View:redraw()
  local s = self.engine:scene()
  if not s.rects then return end
  local ns = listModel.normalized(s.list)
  local bottomBar = (not s.bare) and bottomBarData(s.bottomBar) or nil
  if bottomBar and bottomBar.panelOpen then return self:_redrawPanel(s, ns, bottomBar) end
  local fresh = ns.filtered ~= self._sentRows
  if fresh then
    self._sentRows = ns.filtered
    self._icons = {}
    self._tints = {}
  end
  local lo, hi = iconWindow(ns)
  local gained = self:_resolveIcons(ns.filtered, lo, hi)
  if fresh then
    local rows = {}
    for i, row in ipairs(ns.filtered) do rows[i] = rowData(row, self._icons[i], self._tints[i]) end
    self.native.setRows(self.id, rows)
    self:_startPrefetch()
  elseif #gained > 0 then
    self.native.setImages(self.id, gained)
  end
  -- The first nine rows carry their digit, fixed however the list scrolls, list model's
  -- rowAtSlot, so a scroll changes no number and the native list never reloads for one.
  local slots = {}
  if s.drawLayout and s.drawLayout.showRowNumbers then
    for i = 1, math.min(9, #ns.filtered) do slots[i] = i end
  end
  local empty = type(s.rankedQuery) == "string" and s.rankedQuery ~= "" and #ns.filtered == 0
  -- The viewport is sent only when the engine moved it, a key that took the highlight past an
  -- edge or a new list, and never when it only followed the person's scroll, since that value is
  -- a moment old and sending it would pull the list back under a trackpad that has moved on.
  local top = ns.scrollTop
  if not fresh and top == self._knownTop then top = nil end
  self._knownTop = ns.scrollTop
  -- The highlight likewise, sent only when the engine moved it, since the native list moves its
  -- own and tells the engine afterwards.
  local highlight = ns.highlight or 0
  if not fresh and highlight == self._knownHighlight then highlight = nil end
  self._knownHighlight = ns.highlight or 0
  self.native.update(self.id, {
    highlight = highlight,
    scrollTop = top,
    placeholder = s.placeholder or "",
    bare = s.bare == true,
    slots = slots,
    empty = empty,
    emptyText = NO_RESULTS,
    lineBreak = s.layout.titleLineBreak,
    bottomBar = bottomBar,
    infoOpen = s.infoOpen == true,
  })
  -- What the list shows, kept for while the actions pane is open over it.
  self._held = { highlight = ns.highlight or 0, scrollTop = ns.scrollTop, slots = slots }
end

-- While the actions pane is open the engine's rows are the panel's verbs. The list keeps the rows,
-- the highlight and the scroll it showed when the panel opened, and the verbs go to the floating pane
-- above the action group with the engine's highlight, each with its icon resolved here, since the
-- panel holds a handful of rows.
function View:_redrawPanel(s, ns, bottomBar)
  local held = self._held or {}
  local actions = {}
  for i, row in ipairs(ns.filtered) do
    local image, tint, symbol = row.image, false, nil
    if image == nil then image, tint, symbol = besideText(row.icon, row.iconOwner) end
    actions[i] = { title = plain(row.title), chord = kbd.wire(row.chord), image = image or nil,
      tint = image ~= nil and row.image == nil and tint == true, symbol = symbol, section = row.section,
      enabled = row.enabled ~= false }
  end
  self.native.update(self.id, {
    highlight = nil,
    scrollTop = nil,
    placeholder = s.placeholder or "",
    bare = false,
    slots = held.slots or {},
    empty = false,
    emptyText = NO_RESULTS,
    lineBreak = s.layout.titleLineBreak,
    bottomBar = bottomBar,
    infoOpen = s.infoOpen == true,
    actions = actions,
    actionsHighlight = ns.highlight or 0,
  })
end

--- View colon show, arity zero.
function View:show()
  self.native.show(self.id)
end

-- The scroll deltas lib/chooser/providers/default/mouse.lua reads, the point delta for a
-- trackpad and the line delta for a wheel.
local function scrollDelta(ev)
  local props = hs.eventtap.event.properties
  local continuous = ev:getProperty(props.scrollWheelEventIsContinuous) ~= 0
  if continuous then return ev:getProperty(props.scrollWheelEventPointDeltaAxis1) end
  return ev:getProperty(props.scrollWheelEventDeltaAxis1)
end

-- A scroll anywhere on screen, claimed and handed to the engine only over the preview pane rect, the
-- canvas view's rule. Everywhere else it passes on untouched, the panel's own list included.
--
-- THE COUPLING between this tap and where the preview pane is drawn lives here and nowhere else.
-- While this panel's window holds a shown native pane, the preview pane rect is that window and the
-- pane in it is a scroll view, so the event is left alone for AppKit to hand it, momentum and all.
-- Claiming it would delete it before the window saw it. A canvas pane, or a native pane standing
-- in a window of its own, is not hosted here, so the scroll is claimed as before, the app
-- underneath never scrolls, and the engine hands it to the pane's scrollBy.
function View:_onScroll(ev)
  local rects = self.engine:scene().rects
  if not pointInRect(ev:location(), rects and rects.previewPane) then return false end
  if self.native.hostsPane(self.id) then return false end
  local dy = scrollDelta(ev)
  if not dy or dy == 0 then return false end
  self.engine:previewPaneScroll(-dy)
  return true
end

--- View colon start, arity zero. The panel starts routing keys and watching for a press outside,
--- and the scroll tap starts.
function View:start()
  self.native.start(self.id)
  -- Only a list with a pane beside it needs the tap, and a tap sits in the path of every scroll
  -- event on the machine, momentum included, so a list without one runs none.
  local rects = self.engine:scene().rects
  if not self._scrollTap and rects and rects.previewPane then
    self._scrollTap = hs.eventtap.new({ hs.eventtap.event.types.scrollWheel }, function(ev)
      local ok, claimed = pcall(self._onScroll, self, ev)
      if not ok then
        print("Olm swift view, a preview pane scroll failed, " .. tostring(claimed))
        return false
      end
      return claimed
    end)
    self._scrollTap:start()
  end
end

--- View colon stop, arity zero. Key routing, the outside watchers and the scroll tap end. The
--- native panel runs no timer of its own, the caret blink being the system's.
function View:stop()
  self:_stopPrefetch()
  self._live = false
  self.native.stop(self.id)
  if self._scrollTap then
    self._scrollTap:stop()
    self._scrollTap = nil
  end
end

--- View colon stopScroll, arity zero. Nothing to stop, since the scrolling is the system's own and
--- runs no animation this file started.
function View:stopScroll()
end

--- View colon hide, arity zero. Hides the panel, which forgets a press in progress.
function View:hide()
  self.native.hide(self.id)
end

--- View colon quickLook, arity one. Shows path in the panel's Quick Look pane, native/QuickLook.swift,
--- or closes the pane for nil.
function View:quickLook(path)
  self.native.quickLook(self.id, path)
end

--- View colon quickLookPath, arity zero. The path the Quick Look pane shows, nil while it is down.
function View:quickLookPath()
  return self.native.quickLookPath(self.id)
end

--- View colon isVisible, arity zero.
function View:isVisible()
  return self.native.isVisible(self.id) == true
end

--------------------------------------------------------------------------------
-- Events from the panel, each one engine call
--------------------------------------------------------------------------------

-- A left press outside the panel. Inside the preview pane rect, or in the gap between it and the
-- canvas, which is glass of this panel's own window, it keeps the list up and gives the panel key
-- again, since the press may have taken it, and anywhere else it hides the list. The gap is
-- inside only while there is a preview pane, and only here, since the canvas view draws nothing
-- there and still hides for a press in it.
function View:_pressOutside(x, y)
  local rects = self.engine:scene().rects
  local point = { x = x, y = y }
  if pointInRect(point, rects and rects.canvas) then return end
  if pointInRect(point, rects and spanOf(rects.canvas, rects.previewPane)) then
    self.native.refocus(self.id)
    return
  end
  self.engine:hide()
end

local handlers = {
  text = function(v, text) v.engine:fieldChanged(text or "") end,
  dismiss = function(v, data) v.engine:dismissKey(eventOf(data)) end,
  yields = function(v, data)
    local ev = eventOf(data)
    return ev ~= nil and v.engine:yieldsKey(ev) == true
  end,
  listKey = function(v, data)
    local ev = eventOf(data)
    return ev ~= nil and v.engine:listKey(ev) == true
  end,
  emptyBackspace = function(v) v.engine:emptyBackspace() end,
  leftover = function(v, data)
    local ev = eventOf(data)
    if ev then v.engine:leftoverKey(ev) end
  end,
  hover = function(v, index) v.engine:highlightIndex(index) end,
  -- The native list moved its own highlight, by an arrow or the pointer, so the engine follows it,
  -- and the redraw that follows sends no highlight back.
  -- A trackpad gesture began or ended, momentum included. Nothing is reported while it runs, and
  -- the prefetch waits it out.
  liveScroll = function(v, on) v._live = on == true end,
  -- The native list asks for the icons of rows on screen and of the rows its scroll is heading
  -- into, a comma separated list of one based indices, a dozen at most, during a scroll too.
  wantIcons = function(v, list) v:_wantIcons(list) end,
  highlighted = function(v, index, byPointer)
    v._knownHighlight = index
    v.engine:followHighlight(index, byPointer == true)
  end,
  -- A press in the panel away from the open info pane, which closes it and does nothing else.
  closeInfo = function(v) v.engine:closeInfo() end,
  -- A scroll anywhere but on an open pane, or a press on the list behind the actions pane.
  closePanes = function(v) v.engine:closePanes() end,
  choose = function(v, index) v.engine:chooseIndex(index) end,
  rightClick = function(v, index) v.engine:rightClickIndex(index) end,
  -- A native scroll moved the viewport, so the engine's model follows it and the rows it brings
  -- near get their icons. Nothing else is sent back, so the native list owns the scroll the way
  -- the preview pane does, and a tick never redraws the list or moves it again.
  scroll = function(v, y)
    v.engine:scrollTo(y)
    v._knownTop = listModel.normalized(v.engine:scene().list).scrollTop
    v:_scrolled()
  end,
  toggleInfo = function(v) v.engine:toggleInfo() end,
  bottomBarAction = function(v, name) v.engine:bottomBarAction(name) end,
  pressOutside = function(v, x, y) v:_pressOutside(x, y) end,
  resignedKey = function(v) v.engine:hide() end,
  -- The system switched between light and dark while the list is up, native/Panel.swift's watch.
  appearance = function(v) v.engine:followAppearance() end,
  -- The Quick Look pane's open button is Return on the highlighted row, the file it shows.
  quickLookOpen = function(v) v.engine:insertSelected() end,
}

--------------------------------------------------------------------------------
-- Module surface
--------------------------------------------------------------------------------

local M = {}

--- M.barShare(model) -> table or nil
--- The bottom bar model flattened as bottomBarData flattens it for this panel, for Olm.app's share,
--- step 1.4f, so the app's bar reads the very fields this panel reads. The info icon goes as a PNG
--- data URL, since a picture cannot cross as JSON, drawn by the same resolver at the same size.
local function imageURL(image)
  if not (image and type(image.encodeAsURLString) == "function") then return nil end
  -- The scale argument is a boolean, false keeping the picture's own pixels. A nil there raises,
  -- which sent no picture to the app at all, its info item drawing a question mark and its actions
  -- pane rows no icon, found on 2026-11-16.
  local ok, url = pcall(image.encodeAsURLString, image, false, "PNG")
  return ok and type(url) == "string" and url or nil
end

function M.barShare(model)
  local data = bottomBarData(model)
  if not data then return nil end
  data.keysImage = imageURL(data.keysImage)
  if not data.keysImage then data.keysTint = false end
  return data
end

--- The actions pane's rows for Olm.app's share, step 1.4f piece three, each as _redrawPanel sends a
--- row to this panel, its icon drawn by the same resolver and sent as a PNG data URL, with the
--- verb, the name of its applies gate, unanswered, and whether it confirms or offers choices. The
--- Back row, which a floating pane leaves out, is left out here too.
function M.actionsShare(rows)
  local out = {}
  for _, row in ipairs(rows or {}) do
    if row.action ~= nil then
      local image, tint, symbol = besideText(row.icon, row.owner)
      local url = imageURL(image)
      out[#out + 1] = { title = plain(row.title), chord = kbd.wire(row.chord), image = url, symbol = symbol,
        tint = url ~= nil and tint == true, section = row.section, action = row.action,
        applies = row.applies, confirm = row.confirm ~= nil and row.confirm ~= false,
        choices = row.choices ~= nil }
    end
  end
  return out
end

--- M.dispatch(id, event, ...) -> boolean
--- The library's one callback. Finds the view by its panel's id and runs the handler for event,
--- answering its boolean, false for an unknown id or event.
function M.dispatch(id, event, ...)
  local view = views[id]
  local handler = handlers[event]
  if not view or not handler then return false end
  return handler(view, ...) == true
end

--- M.iconsChanged() makes every view resolve again the icons it found nothing for, since a
--- picture that was still being made may exist now. A view on screen sends what it gained at
--- once, and one that is hidden on its next draw.
function M.iconsChanged()
  for _, view in pairs(views) do
    for i, image in pairs(view._icons) do
      if image == false then view._icons[i] = nil end
    end
    if view:isVisible() then
      view:redraw()
      view:_startPrefetch()
    end
  end
end

--- M.configure(opts) takes opts.ui, opts.icon and opts.symbol. Callable more than once, a nil field
--- left unchanged.
function M.configure(opts)
  opts = opts or {}
  if opts.ui ~= nil then UI = opts.ui end
  if opts.icon ~= nil then ICON = opts.icon end
  if opts.symbol ~= nil then SYMBOL = opts.symbol end
  return M
end

--- M.attach(native) registers dispatch as the loaded library's callback, once per load, and hands
--- it the kit's motion, how every surface it draws comes and goes, see native/Motion.swift. With no
--- kit configured nothing is handed and every surface comes and goes at once.
function M.attach(native)
  native.setCallback(M.dispatch)
  local motion = UI and UI.tokens().motion
  if motion then native.setMotion(motion) end
end

--- View colon spansBottomBar, arity zero. True, since the panel's one shape of glass spans the canvas,
--- the gap and the preview pane, so the bottom bar runs under the list and the preview pane alike.
function View:spansBottomBar()
  return true
end

--- View colon floatsActionsPane, arity zero. True, since the actions pane's verbs are drawn in a
--- floating pane above the action group while the list keeps its own rows behind it.
function View:floatsActionsPane()
  return true
end

--- View colon bottomBarHeight, arity one. The bar's region, a side holding bar items as tall as the
--- default bar's row with the bar's padding around them, as an actions pane holds its lines, and
--- the bar pad below it, so each group stands that pad from the bottom edge. The pad above it is
--- the list's own bottom margin, the same token.
function View:bottomBarHeight(tokens)
  return bottomBarLib.height(tokens) + 2 * bottomBarLib.padding(tokens) + tokens.pad
end

--- M.detached(engine, native) answers a view with no panel and no place among the views the
--- callback finds, over a native table that only records what it is handed. look in init.lua runs
--- restyle and place on one through Engine colon describe, so Olm.app is handed these very tables.
function M.detached(engine, native)
  return setmetatable({ engine = engine, native = native, id = 0, _sentRows = nil, _icons = {}, _tints = {} }, View)
end

--- M.new(engine, native) answers a view for one engine instance, with a panel of its own, built
--- and not yet placed or shown.
function M.new(engine, native)
  local self = setmetatable({ engine = engine, native = native, _sentRows = nil, _icons = {}, _tints = {} }, View)
  self.id = native.new()
  views[self.id] = self
  native.setFieldKeys(self.id, fieldKeys.controlKeys())
  return self
end

return M
