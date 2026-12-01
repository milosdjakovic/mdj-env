--- === ActionsPane ===
---
--- The measurement phase eight's actions pane is built on, and the panel itself, packet two of
--- the phase. It answers one question, given a context's bindings, which of them are verbs, the
--- things a person forgets the chord for, rather than navigation, every binding the panel does
--- not list, the shared moving up and down, inserting, closing, and scrolling the preview every
--- context already carries, and the panel's own chord besides, since a panel that listed its
--- own way in among the verbs it offers would break the one promise it makes.
---
--- This is a configured singleton, colon called, in the shape host/launcher and
--- host/queryscope already use, never a dot called factory like lib/registry.lua, since there
--- is exactly one classification policy and one panel for this whole configuration rather than
--- one per caller. verbsIn and kindOf know nothing about a chooser, about needs, about when, or
--- about whether anything is open, those are the root's own filters, already named
--- bindingApplies and bindingActive, and rowsFor, injected from the root, is what composes
--- bindingApplies with verbsIn on the root's own behalf. Keeping needs and when out of verbsIn
--- itself is what makes it a statement about the declarations themselves rather than about a
--- moment, which is what lets the measurement in test/inventory.lua stay true between one run
--- and the next.
---
--- decorate, toggle, and isOpen are the panel proper, the decorator that swaps a chooser's own
--- rows for the panel's whenever it is open on that instance, installed once at
--- Chooser.configure's decorate seam rather than at any of the twelve call sites to
--- Chooser.new, so no consumer is edited and no consumer learns this exists. decoratedCount is
--- a fourth, small door onto how many instances decorate has actually wrapped, answering a
--- question about construction rather than about presentation, which is why it asks nothing of
--- configure.
---
--- It names no action and no context. The composition root owns the map from an action name to
--- a kind, since the composition root already knows what every action name means, and injects that
--- map through configure as deps.kindOf, and it owns the panel's own presentation and the
--- running of a chosen verb, injected as deps.rowsFor and deps.run. A row it builds names its
--- icon and owner as data and the chooser draws the picture when it paints, so this module draws
--- nothing itself. This module only asks questions of what it is handed and never names a
--- chooser, an action, or a context itself.

local obj = {}
obj.__index = obj

-- Metadata
obj.name = "ActionsPane"
obj.version = "1.0"
obj.author = "Milos Djakovic"
obj.license = "MIT"

local log = hs.logger.new("ActionsPane", "info")

-- The named set of kinds a binding's action may classify as. Two members, closed, named here
-- so the composition root and this module both write spoon.ActionsPane.kinds.verb or
-- spoon.ActionsPane.kinds.navigation rather than a bare string either side could misspell with
-- nothing to catch it. verbsIn below checks a kind against these two members directly rather
-- than against a bare string, and that is as far as this table reaches. verbsIn has a branch
-- for verb and a branch for navigation and nothing else, so a third member added only here
-- would not be handled for free, it would fall into the same else branch an unclassified
-- action already falls into, dropped and reported as a defect. Growing this set to three
-- members is a new member here and a new branch in verbsIn together, not one without the other.
--
-- Navigation, since the panel exists, means every binding the panel does not list, not only the
-- eight shared moving, inserting, closing, and scrolling actions packet one named. The panel's
-- own chord, the way in, joins that same kind rather than earning a third member, since the
-- panel must never list its own way in among the verbs it offers and one binding does not earn
-- verbsIn a new branch. A kind is still closed at two, verb or navigation, and everything that
-- is not a verb, including a binding nobody had written yet when this module was, is navigation.
obj.kinds = {
  navigation = "navigation",
  verb = "verb",
}

-- Injected via configure
obj._kindOf = nil -- function(action) -> a member of obj.kinds or nil, required
obj._rowsFor = nil -- function(contextName) -> ordered rows { action, title, chord, icon, owner }, required
obj._run = nil -- function(action), runs a named action, required
obj._log = nil -- w(message), defaults to this module's own hs.logger instance
obj._rank = nil -- the one rank engine, lib/chooser/rank.lua, optional
obj._ownRowsMatcher = nil -- the strategy the panel's own rows are filtered with, optional

-- The panel's own runtime state, set only by decorate, toggle, and the private helpers below,
-- and read by nothing outside this file. _instances is every raw Chooser instance decorate has
-- ever been called with, in the order it was called, the same unproven assumption the root's
-- own activeChooser runs on standing in for a name here too, that at most one is ever showing
-- at once. _openInstance is the one the panel is currently open on, or nil, which doubles as
-- isOpen's whole answer. _panelRows is the row list currently being shown, valid only while
-- _openInstance is set. _capturedRow is the highlight and _capturedQuery is the field text to
-- restore on every way out, both captured once, the moment the panel opens, since the field is
-- as much a part of what the panel swaps as the rows are, an open panel answering nothing
-- because whatever was typed for the tool's own list matches no panel title being the failure
-- this exists to prevent.
obj._instances = nil
obj._openInstance = nil
obj._panelRows = nil
obj._capturedItem = nil
-- The context the panel was opened for, handed to every call so the root asks the plugin that
-- owns it, which for a hosted list is the tool that made the rows rather than the launcher.
obj._contextName = nil
obj._capturedRow = nil
obj._capturedQuery = nil
-- The search the underlying presentation set beside its matcher, its searchText and rowLimit,
-- taken off the instance while the panel is open and handed back on the way out. A searchText
-- turns a typed query into what the tool's own rows are ranked by, a grammar the panel's verbs
-- never speak, so leaving it on would rank Copy and Reveal by whatever that grammar made of the
-- panel's query.
obj._capturedSearch = nil
-- The scheduler _choose below defers a verb's own restore and run through, defaulting to
-- hs.timer.doAfter and settable directly on an instance, bypassing configure exactly the way
-- a unit case sets _log directly, so a case can hand in a synchronous stand in, delay and fn
-- in, fn called at once, and read the continuation's own effect back without a real wait. The
-- composition root never sets this.
obj._defer = nil

--- ActionsPane:init()
--- Method
--- Initialize the spoon. Nothing is built until configure runs, since the whole of this
--- module's behaviour comes from the one function configure injects.
function obj:init()
  return self
end

--- ActionsPane:configure(deps)
--- Method
--- deps.kindOf   required, a function taking an action name and answering a member of
---               obj.kinds or nil. A missing or non function value raises, since that is a
---               caller misusing this module rather than a tool's own data, the same line
---               lib/registry.lua draws between the two for its own required opts.apiVersion.
--- deps.rowsFor  required, a function taking a context name and, since phase eight's fourth
---               packet, a second and optional hosted flag, and answering the ordered rows
---               the panel should show, each a table carrying action, title, and chord.
---               Presentation, so the root owns it, the same line drawn for kindOf. hosted
---               is passed straight through wherever this module reads rowsFor, toggle
---               among them, and asked of nothing here, since only the root's own
---               implementation knows what a hosted answer looks like.
--- deps.run      required, a function taking an action name and, since phase eight's fourth
---               packet, the item the panel captured when it opened, and running the action
---               against it. The root owns that too, since it already keeps the one map from
---               an action name to what it does, contextActions, and now also the routing
---               that lets a scope's own declared verb answer first.
--- deps.rank     optional, the one rank engine, lib/chooser/rank.lua, handed over by the
---               root. The panel's own rows are filtered through it when the presentation
---               under the panel owns its filtering, so this module keeps no loop of its own.
--- deps.ownRowsMatcher  optional, the strategy that filter uses, chosen by the root. Today a
---               plain substring test, which is what this panel always did there. Without
---               either the panel's rows are answered whole.
--- deps.log      optional, the logger every warning below is written through, defaulting to
---               this module's own hs.logger instance. It exists only so a unit case can hand
---               in a small table answering w(message) and read a warning back directly,
---               without going through hs.logger's own global, shared, process wide history
---               buffer, the same reason and the same wording lib/registry.lua gives for its
---               own opts.log. The composition root never passes it.
function obj:configure(deps)
  deps = deps or {}
  if type(deps.kindOf) ~= "function" then
    error("ActionsPane configure requires deps.kindOf, a function from an action name to a member of obj.kinds")
  end
  if type(deps.rowsFor) ~= "function" then
    error("ActionsPane configure requires deps.rowsFor, a function from a context name to its panel rows")
  end
  if type(deps.run) ~= "function" then
    error("ActionsPane configure requires deps.run, a function running a named action")
  end
  self._kindOf = deps.kindOf
  self._rowsFor = deps.rowsFor
  self._run = deps.run
  self._rank = deps.rank
  self._ownRowsMatcher = deps.ownRowsMatcher
  -- Optional. Calls a named method of the surface of the plugin owning the context, which a
  -- verb's applies and choices name, docs/PLAN-ACTION-PANEL.md, answering the method's result
  -- and whether the method exists. Without it every verb applies and none has choices.
  self._call = deps.call
  self._kbd = deps.kbd
  self._log = deps.log or log
  return self
end

-- Whether this instance has been configured, warning once naming the caller when it has not,
-- kept in the one place kindOf and verbsIn below both call rather than each carrying its own
-- copy of the same check. Answering a question before configure ran is a legitimate case
-- rather than a caller's own mistake, unlike a missing deps.kindOf on configure itself, so this
-- warns and lets the caller answer nil or an empty list rather than raising out of a key
-- handler or an inventory run. self._log falls back to this module's own logger, since
-- configure is exactly the thing that has not happened yet.
local function ensureConfigured(self, caller)
  if self._kindOf then return true end
  (self._log or log).w(string.format(
    "ActionsPane %s was asked before configure ran, answering as though nothing is classified", caller))
  return false
end

--- ActionsPane:kindOf(action) -> a member of obj.kinds or nil
--- Method
--- The injected classifier's own answer for one action name, or nil when this instance has
--- not been configured yet. Exposed as a public method rather than left on a private field so
--- anyone asking what an action classifies as, test/inventory.lua's own live read among them,
--- goes through the one door that carries the unconfigured guard rather than reaching past it.
function obj:kindOf(action)
  if not ensureConfigured(self, "kindOf") then return nil end
  return self._kindOf(action)
end

--- ActionsPane:rowsFor(contextName, hosted) -> list
--- Method
--- The injected rowsFor's own answer for one context name, or an empty list when this
--- instance has not been configured yet. Exposed as a public method for the same reason
--- kindOf is, so anyone asking what the panel would show for a context, test/inventory.lua's
--- own live read among them, goes through the one door that carries the unconfigured guard,
--- and so toggle below and that measurement both reach the composition root's presentation
--- through the exact same call rather than two copies of it agreeing by hand.
---
--- hosted, optional, phase eight's fourth packet, is passed straight through to the injected
--- rowsFor and asked of nothing here, since only the root's own implementation knows what a
--- hosted list's rows look like. Absent or false answers exactly what this always answered,
--- the ordinary rows for a context genuinely showing its own picker.
function obj:rowsFor(contextName, hosted)
  if not ensureConfigured(self, "rowsFor") then return {} end
  return self._rowsFor(contextName, hosted)
end

--- ActionsPane:verbsIn(bindings) -> list
--- Method
--- A context's binding list in, a new ordered list holding only the bindings whose action
--- classifies as a verb, in declaration order, out. The list handed in is never mutated,
--- since the caller may be holding the very table the composition root built. Answers an empty
--- list, with the one warning ensureConfigured already logs, when this instance has not been
--- configured yet.
---
--- A binding whose action classifies as navigation is dropped in silence, which is the entire
--- point of this function, a panel that lists it would break the one promise it makes. A
--- binding whose action classifies as neither, because deps.kindOf answered nil or answered
--- something that is not a member of obj.kinds, is dropped as well, and costs one warning
--- naming the action, since an unclassified action is a defect rather than a legitimate
--- absence. Dropping rather than keeping either way is the safer of the two answers open to an
--- unclassified action, since keeping one that turns out to be navigation would break the
--- panel's whole promise where dropping one that turns out to be a verb only goes missing
--- loudly, and loudly is recoverable.
function obj:verbsIn(bindings)
  if not ensureConfigured(self, "verbsIn") then return {} end
  local out = {}
  for _, b in ipairs(bindings or {}) do
    local kind = self._kindOf(b.action)
    if kind == obj.kinds.verb then
      out[#out + 1] = b
    elseif kind == obj.kinds.navigation then
      -- Dropped in silence, on purpose, see the note above.
    else
      self._log.w(string.format(
        "ActionsPane dropped '%s', it classifies as neither a verb nor navigation", tostring(b.action)))
    end
  end
  return out
end

--------------------------------------------------------------------------------
-- The panel proper. Everything below installs at Chooser.configure's decorate seam and
-- reads and writes only obj._instances, obj._openInstance, obj._panelRows,
-- obj._capturedItem, obj._capturedRow, and obj._capturedQuery, declared with the rest of
-- this instance's fields above.
--------------------------------------------------------------------------------

-- The panel's own rows, as decorate's wrapped rows function answers them while the panel is
-- open, filtered when the instance's own supplier owns filtering (instance:matcher() is false,
-- filtersItself below, read live at config.rows's own call site, review finding M3, rework,
-- rather than captured once here), or answered whole so the instance's own matcher ranks them,
-- exactly the choice the atom already gives every consumer over its ordinary rows. The filter
-- is the one rank engine with the strategy the root chose for it, a plain case insensitive
-- substring today, so the panel keeps no loop of its own. Every panel row's title already
-- doubles as its filterText, set where rows below builds them, so the engine searches the title.
local function filterOwnRows(self, rows, query, filtersItself)
  if not filtersItself or not query or query == "" then return rows end
  if not self._rank or type(self._ownRowsMatcher) ~= "function" then return rows end
  return self._rank.apply(rows, query, self._ownRowsMatcher)
end

-- Chooser row shaped entries { title, subTitle, image, item, filterText } built from
-- deps.rowsFor's plain { action, title, chord, icon, owner } rows, one call away from both toggle
-- below and test/inventory.lua's own live read through the public rowsFor above, so a title,
-- a chord, or an icon the panel shows is never a second opinion on what deps.rowsFor
-- answered. The chord rides as the row's subTitle, since a person opening the panel to look
-- up a verb's chord is exactly this feature's own reason to exist. The row also carries the kbd
-- chord itself, which a floating pane draws as a key cap, one glyph per key. The row carries the verb's
-- icon and its owner as iconOwner and draws no picture, the chooser turns them into one when it
-- paints, so the icon follows the light and dark halves. A row with no icon draws none.
-- item carries the plain row itself back whole, so _choose below can read its action
-- directly off whatever the atom hands back as the chosen item, and the Back row, carrying
-- no action since no context declares one, is what marks it Back rather than a verb there.
function obj:_buildRows(contextName, hosted, floats)
  local rows = {}
  for _, r in ipairs(self:rowsFor(contextName, hosted)) do
    -- The Back row is the panel's own, so its owner is whose icons a level's rows read too.
    if r.action == nil then self._owner = r.owner end
    -- A floating pane over the list is left by Escape and needs no Back row, which is the one row
    -- carrying no action, and a verb that does not apply to the row is left out.
    if not (floats and r.action == nil) and self:_applies(r) then
      -- chord is the kbd chord a key cap draws key by key, subTitle its text for a list row.
      rows[#rows + 1] = { title = r.title, chord = r.chord,
                          subTitle = r.chord and self._kbd and self._kbd.text(r.chord) or nil,
                          icon = r.icon, iconOwner = r.owner,
                          item = r, filterText = r.title, section = r.section }
    end
  end
  return rows
end

-- Whether a verb applies to the row the panel was opened over, asked of the plugin's surface
-- method its applies names, docs/PLAN-ACTION-PANEL.md. A verb naming none always applies, and so
-- does one the surface cannot answer, since a verb hidden by a typo is worse than one shown.
-- item and contextName default to what toggle captured, and hasRows hands in the row under the
-- highlight while the panel is closed.
function obj:_applies(row, item, contextName)
  if not row.applies or type(self._call) ~= "function" then return true end
  if item == nil then item = self._capturedItem end
  local ok, answer, found = pcall(self._call, row.applies, item, contextName or self._contextName)
  if ok and found == false then return true end
  if not ok then
    self._log.w(string.format("ActionsPane applies '%s' raised, the verb stays listed, %s",
      tostring(row.applies), tostring(answer)))
    return true
  end
  return answer ~= false and answer ~= nil
end

-- The rows of the level a verb opens, its choices or its confirm, docs/PLAN-ACTION-PANEL.md. A
-- confirm leads with Cancel, since a stray Return then does the harmless thing. A choice in force
-- wears Olm's filled ring and a choice with no icon of its own the empty one, the radio pair every
-- list marks its choices with. A choice answering enabled
-- false is shown dimmed and chooses nothing, for an option this machine cannot take right now,
-- which is worth seeing rather than hiding.
function obj:_levelRows(verb)
  local rows = {}
  if verb.confirm then
    local title = type(verb.confirm) == "string" and verb.confirm or verb.title
    rows[1] = { title = "Cancel", icon = "cancel", iconOwner = self._owner, filterText = "Cancel",
                item = { cancel = true, title = "Cancel" } }
    rows[2] = { title = title, icon = verb.icon, iconOwner = verb.owner, filterText = title,
                item = { run = verb.action, title = title } }
    return rows
  end
  local ok, choices = true, nil
  if type(self._call) == "function" then
    ok, choices = pcall(self._call, verb.choices, self._capturedItem, self._contextName)
  end
  if not ok then
    self._log.w(string.format("ActionsPane choices '%s' raised, %s", tostring(verb.choices), tostring(choices)))
    choices = nil
  end
  for _, c in ipairs(type(choices) == "table" and choices or {}) do
    local title = tostring(c.title or c.value or "")
    local icon, owner = c.icon, verb.owner
    -- A choice in force wears Olm's filled ring, and a choice with no picture of its own the
    -- empty one, so a pick of a few reads as a radio group. lib/icons/rows.lua draws both.
    -- A choice saying on is a switch of its own, each on or off by itself, which wears Olm's
    -- checkbox pair and flips where it stands, the level staying open so several are set in a row,
    -- stated by Milos on 2026-11-16. A choice saying both on and current shows the checkbox.
    local chosen, toggle = nil, c.on ~= nil
    if toggle then
      icon, owner = (c.on and "checked" or "unchecked"), self._owner
    elseif c.current then chosen = true elseif icon == nil then chosen = false end
    if chosen ~= nil then icon, owner = (chosen and "chosen" or "notChosen"), self._owner end
    local enabled = c.enabled ~= false
    rows[#rows + 1] = { title = title, subTitle = c.subtitle, icon = icon, iconOwner = owner,
                        filterText = title, enabled = enabled,
                        item = { run = verb.action, value = c.value, title = title, disabled = not enabled,
                                 toggle = toggle or nil, key = toggle and tostring(c.value) or nil } }
  end
  return rows
end

-- The first recorded instance answering isShowing, or nil when none does. The same rule and
-- the same unproven assumption the root's own activeChooser already runs on, that at most one
-- chooser is ever showing at once, so first found is first, and safely, the only one there is.
function obj:_findShowing()
  for _, instance in ipairs(self._instances or {}) do
    if instance:isShowing() then return instance end
  end
  return nil
end

-- Clears every piece of the panel's open state together, the one place that does, so onClose
-- below and _leave further down both reach the exact same idle state rather than two copies of
-- it agreeing by hand. Once this runs, every wrapped config function decorate installed falls
-- straight through to its original again, on every instance, since each checks
-- self._openInstance against its own instance and this clears it to nil. Callers that still
-- need the captured row or query read them before calling this, since it clears those too.
function obj:_close()
  self._openInstance = nil
  self._panelRows = nil
  self._rootRows = nil
  self._level = nil
  self._capturedItem = nil
  self._contextName = nil
  self._capturedRow = nil
  self._capturedQuery = nil
  self._capturedSearch = nil
end

-- The one place every way out of the panel ends, whichever of the four it is, choosing Back
-- through intercept, Backspace through back, choosing a verb through intercept, or the chord
-- toggling the panel closed again. All four owe the chooser the exact same thing back, the
-- field holding what it held when the panel opened and the highlight back on the row the panel
-- was opened over, and putting that in one place rather than four is what keeps them from
-- drifting the way three of them already had, restoring it for the verb path alone.
--
-- The query is restored SYNCHRONOUSLY, before this returns, since setQuery on the atom only
-- sets the field and asks nothing to rebuild on its own, so whichever rebuild runs next,
-- whether the atom's own refresh(true) right after intercept or back answers true, or the
-- explicit one toggle below runs itself on the chord path, reads this field rather than
-- whatever the panel's own query was left on.
--
-- The row is restored on a continuation deferred past that rebuild, for the same reason
-- action, when there is one, has to be too. Both intercept and back in providers/legacy.lua
-- call refresh(true) on instance the moment their own handler answers true, and they do that
-- AFTER the handler has already returned, which is exactly what every caller of this function
-- is. So anything this function did to the highlight synchronously would be undone a moment
-- later by that very rebuild, since refresh(true) resets the highlighted row to the first one.
-- The chord path gets no such rebuild for free and has to run its own, see toggle below, but
-- the restore still defers here so every path shares this one function rather than three
-- sharing it and a fourth carrying its own copy.
--
-- action is nil for Back, Backspace, and the chord closing the panel, and an action name for a
-- chosen verb, run only once the row is back where it was, through deps.run, exactly the same
-- contextActions entry the chord itself runs, against exactly the row the chord would have
-- acted on, so the panel and the chord cannot disagree about what a verb does.
--
-- capturedItem, phase eight's fourth packet, is read here into a local for the same reason
-- capturedRow and capturedQuery already are, since _close below clears the field it lives on
-- before the deferred continuation runs. deps.run is handed it as a second argument so the
-- root can route a verb against the actual row the panel opened over, a hosted scope row
-- among them, rather than only the action's bare name.
function obj:_leave(instance, action, value)
  local capturedRow = self._capturedRow
  local capturedQuery = self._capturedQuery
  local capturedItem = self._capturedItem
  local capturedSearch = self._capturedSearch
  self:_close()
  if capturedSearch ~= nil then instance:setMatcher(instance:matcher(), capturedSearch) end
  instance:setQuery(capturedQuery)
  -- The row goes back in the same turn as the query, so the list is never drawn on row one
  -- between the two. Without it, choosing Delete in the clipboard drew the first row and its
  -- preview, then the row the pane opened over, then the row after the deleted one, the flicker
  -- Milos saw on 2026-11-09. A path whose rebuild still resets to row one, Back and Backspace,
  -- gets the row back from the deferred continuation below as before.
  instance:selectRow(capturedRow)
  local defer = self._defer or hs.timer.doAfter
  defer(0, function()
    if not instance:isShowing() then
      if action then
        self._log.w(string.format(
          "ActionsPane action '%s' found its chooser gone by the time it ran, running nothing",
          tostring(action)))
      end
      return
    end
    instance:selectRow(capturedRow)
    if action then
      -- Marked while it runs, so the root can tell the pane running a verb it confirmed from a
      -- key pressed for that verb, which opens the confirm level instead, see confirmAction.
      self._running = true
      local ok, err = pcall(self._run, action, capturedItem, value)
      self._running = false
      if not ok then self._log.w("ActionsPane action '" .. tostring(action) .. "' raised, " .. tostring(err)) end
    end
  end)
end

-- What decorate's wrapped intercept calls while the panel is open on instance, answering
-- exactly what _intercept in providers/legacy.lua asks of any consumer, true to keep the
-- chooser open, and it is always true here, since neither closing the panel nor running a
-- verb is a reason to let the row complete as an ordinary selection.
--
-- item is whatever decorate's wrapped rows function put in the row's own item field, above,
-- so it is either a plain { action, title, chord } verb row or the Back row, which carries no
-- action since no context declares one. That absence is what marks it Back here, not a
-- separate flag, since the panel is the only thing that ever builds this row and the only
-- thing that ever reads it back, and it is also what tells _leave whether there is an action
-- to run once the row is back where it was.
--
-- A verb declaring choices or confirm opens a level of the panel instead, docs/PLAN-ACTION-PANEL.md.
-- A row of that level either runs the verb, with a choice's value, or is Cancel, which steps
-- back as Backspace does.
function obj:_choose(instance, item)
  if item and item.disabled then return true end
  if item and item.cancel then return self:_stepBack(instance) end
  -- A switch flips where it stands, the verb run against the row the panel opened over and the
  -- level asked again for its marks, so the panel stays on it.
  if item and item.run and item.toggle then
    -- Marked while it runs, as _leave marks a verb, since the verb reaches the dispatch table,
    -- whose claim closes an open pane for any key that is not the pane's own. Unmarked, the pane
    -- closed under the switch just flipped, found live on 2026-11-16.
    self._running = true
    local ok, err = pcall(self._run, item.run, self._capturedItem, item.value)
    self._running = false
    if not ok then
      self._log.w(string.format("ActionsPane action '%s' raised, %s", tostring(item.run), tostring(err)))
    end
    if self._level then self._panelRows = self:_levelRows(self._level) end
    return "stay"
  end
  if item and item.run then
    self:_leave(instance, item.run, item.value)
    return "stay"
  end
  if item and item.action and (item.choices or item.confirm) and not self._level then
    self._level = item
    self._rootRows = self._panelRows
    self._panelRows = self:_levelRows(item)
    instance:setQuery("")
    return true
  end
  -- "stay", so the rebuild after this answer holds the row _leave just put back rather than
  -- resetting to row one.
  self:_leave(instance, item and item.action or nil)
  return "stay"
end

-- Steps out of a level back to the panel's own rows, or out of the panel when no level is open.
function obj:_stepBack(instance)
  if self._level then
    self._panelRows = self._rootRows
    self._rootRows = nil
    self._level = nil
    instance:setQuery("")
    return true
  end
  self:_leave(instance, nil)
  return true
end

--- ActionsPane:levelTitle() -> string or nil
--- Method
--- The title of the verb whose level is open, for a view that heads the level with it, or nil.
function obj:levelTitle()
  return self._level and self._level.title or nil
end

--- ActionsPane:decorate(instance, config)
--- Method
--- The function the root hands to Chooser.configure as opts.decorate, called once for every
--- instance Chooser.new builds, right after native.new returns and before new hands the
--- instance back. Records instance and wraps six of config's own functions, rows, intercept,
--- back, onSelect, onHighlight, and onClose, so that while the panel is open on THIS instance
--- each behaves the way the panel needs and otherwise falls straight through to whatever the
--- consumer supplied, unchanged. Every wrapped function below checks self._openInstance
--- against instance rather than a bare self._openInstance truthy test, since eleven of the
--- twelve decorated instances are not the open one at any given moment and must behave exactly
--- as they always did.
---
--- The atom that calls this learns nothing about what it does. This module, in turn, learns
--- nothing about which of the twelve consumers instance belongs to, only that it is one of
--- them, which is why toggle below has to be told a context's name rather than working it out
--- from instance itself.
function obj:decorate(instance, config)
  self._instances = self._instances or {}
  self._instances[#self._instances + 1] = instance

  local originalRows = config.rows
  local originalIntercept = config.intercept
  local originalBack = config.back
  local originalOnSelect = config.onSelect
  local originalOnHighlight = config.onHighlight
  local originalOnClose = config.onClose

  -- SEAM, review finding N1. Every wrapper below now takes ... and forwards ... to whatever
  -- it calls through to, rather than a fixed named parameter list, because a fixed list is
  -- exactly what silently ate host/stage's own second argument to intercept, enabled, the
  -- moment legacy.lua started passing one. Lua drops an extra argument at a call site with no
  -- error, no warning, and nothing luac or the reconciler can see, so a wrapper that names its
  -- own parameters is a promise about the atom's own calling convention that nothing checks
  -- against the atom actually keeping it, the identical arity shift class of failure
  -- callKindStated already exists to refuse for a presentation member, here with no such
  -- refusal available since this file is plain Lua rather than a declared contract. Only
  -- config.rows and config.onSelect still name query and item inline, since filterOwnRows and
  -- the warning below each need that one value positionally and Lua adjusts a non final ...
  -- to exactly one value on its own, so naming it is reading it, never narrowing what
  -- reaches the original through the untouched ... beside it.

  -- The swap, and there is no other. While the panel is open on this instance the supplier
  -- answers the panel's rows instead of the tool's; otherwise the tool's own supplier, exactly
  -- as before this module existed.
  --
  -- SEAM, review finding M3, rework, the first sanctioned edit to this file in the chooser
  -- stage track. filtersItself used to be read once here, at decorate time, config.matcher
  -- false meaning the supplier owns filtering per the atom's own contract. That was correct
  -- when every consumer built its own instance with its own fixed matcher, and stopped being
  -- correct the moment contract v2 gave the stage one shared instance whose own matcher
  -- host/stage/init.lua now writes live, before every show and swap, from whichever
  -- presentation is current, docs/BRIEF-CONTRACT-V2.md decision one. decorate itself still
  -- runs exactly once, at the stage's own single construction, long before any presentation,
  -- or its own matcher, exists to read, so a value captured there answers for nothing real.
  -- instance:matcher() is read live here instead, inside the closure, the identical value
  -- legacy.lua's own Chooser:_build already reads fresh on every keystroke rather than once
  -- at construction, so the panel now filters, or does not, for whichever presentation is
  -- actually current when a key is actually pressed. Eleven tools declared matcher = false
  -- when this line changed, and every one of them typed into the actions pane over their own
  -- rows without narrowing anything until then. Since phase four of the unified search only
  -- input and confirm pages declare it, each with a search-exempt reason, and every list
  -- inherits the shared matcher. Read through the accessor rather than off the field directly since
  -- the contract freeze phase closed that reach, docs/BRIEF-CONTRACT-FREEZE.md.
  config.rows = function(query, ...)
    if self._openInstance == instance then
      local filtersItself = instance:matcher() == false
      return filterOwnRows(self, self._panelRows or {}, query, filtersItself)
    end
    return originalRows and originalRows(query, ...) or {}
  end

  -- Choosing a panel row is answered here rather than completing as a row of the underlying
  -- list. Absent on ten of the twelve consumers, so this supplies one where there was none and
  -- falls through to the original where there was. Review finding N1. ... now carries item
  -- and, since legacy.lua widened its own call, enabled too, and both reach originalIntercept
  -- untouched, the stage's own disabled row guard finally seeing what legacy.lua actually
  -- sends rather than nil. _choose itself still only reads instance and item, the extra
  -- argument landing on a parameter _choose never declared and Lua silently discarding it,
  -- which is the harmless half of the same rule that made the truncation harmful the other way.
  config.intercept = function(...)
    if self._openInstance == instance then
      return self:_choose(instance, ...)
    end
    if originalIntercept then return originalIntercept(...) end
    return false
  end

  -- Backspace on an empty field, one of the two ways out of the panel, the other being
  -- choosing its own Back row through intercept above. Absent on eleven of the twelve
  -- consumers, same treatment. Routed through _leave with no action, the same door Back and a
  -- chosen verb both use, so the field and the highlight come back the same way on every path.
  -- Review finding N1. legacy.lua calls this with no arguments today, but the wrapper takes
  -- and forwards ... anyway, the same defensive widening as every wrapper here, so a future
  -- argument to back needs no second visit to this file to stop being eaten.
  config.back = function(...)
    if self._openInstance == instance then
      return self:_stepBack(instance)
    end
    if originalBack then return originalBack(...) end
    return false
  end

  -- Every chooser here is in filter mode, so a panel row should never reach onSelect at all,
  -- since intercept above answers first and keeps the row from completing. Reaching here with
  -- the panel open is a defect, a panel row about to be treated as one of the tool's own
  -- items, so this warns naming it rather than calling the original in silence, and does not
  -- call the original at all, since the tool never asked to see a panel row. Review finding
  -- N1, the same widening, item read positionally since the warning below needs it by name
  -- and the untouched ... beside it still carries whatever else legacy.lua ever sends.
  config.onSelect = function(item, ...)
    if self._openInstance == instance then
      self._log.w(string.format(
        "ActionsPane row '%s' reached onSelect, a panel row should complete through intercept and never here",
        tostring(item and item.action or item)))
      return
    end
    if originalOnSelect then originalOnSelect(item, ...) end
  end

  -- Deliberately not called at all while the panel is open on this instance, rather than an
  -- omission. A preview pane keeps showing the item the panel was opened over, which is
  -- exactly what a chosen verb acts on, and leaving the preview on it is more honest than
  -- blanking it or describing a menu row as though it were the thing being previewed. Review
  -- finding N1, the same widening.
  config.onHighlight = function(...)
    if self._openInstance == instance then return end
    if originalOnHighlight then originalOnHighlight(...) end
  end

  -- Escaping, clicking away, or the tool closing itself all tear the chooser down through
  -- this, so this is where the panel's own state clears too. Without it, an escape out of an
  -- open panel would leave the state set, and the next chooser opened anywhere would come up
  -- showing stale panel rows, the worst failure available here. Review finding N1, the same
  -- widening.
  config.onClose = function(...)
    if self._openInstance == instance then
      self:_close()
    end
    if originalOnClose then originalOnClose(...) end
  end

  return instance
end

--- ActionsPane:toggle(contextName, hosted)
--- Method
--- What the panel's chord runs. Closes the panel when it is already open, through _leave with
--- no action, the same door every other way out uses, and then runs its own refresh(false), holding
--- the row _leave put back,
--- since this is the one way out that answers no to intercept and to back and so earns none of
--- their own automatic rebuild, unlike Back, Backspace, and a chosen verb, which all get one
--- for free the moment their own handler answers true. Otherwise finds the first recorded
--- instance answering isShowing (see _findShowing above) and does nothing at all when none
--- does, since the chord being pressed with nothing open is ordinary rather than a mistake.
---
--- contextName names the context whose rows to show. It has to be told rather than worked out
--- from the found instance, since decorate above learns nothing about which of the twelve
--- consumers an instance belongs to, and the root already has to resolve which context matched
--- before it can call this at all, the same resolution its own activeContext already runs, so
--- it is asked once there rather than taught to this module a second way.
---
--- hosted, optional, phase eight's fourth packet, is passed straight through to rowsFor and
--- never asked about here, the same undecorated passthrough _buildRows and rowsFor above
--- already give it. The chord pressed inside a tool's own picker calls this with hosted absent
--- or false, and the root's own resolution, done before this is ever called, is what passes
--- true instead when the live context was actually the launcher hosting that tool's list, so a
--- hosted panel lists only the verbs the hosted tool's scope actually declared rather than
--- every verb its own real picker would offer.
---
--- Captures the highlighted item, row, and query, so a verb, once chosen, can act on the row
--- the panel was opened over and the field can be handed back exactly as it was found (see
--- _leave above), asks rowsFor for the named context's rows, sets the panel's state, clears the
--- field so the panel opens on its own full list rather than filtered by whatever the tool's
--- own query happened to be, and calls refresh(true) on the instance so decorate's wrapped rows
--- function is asked for the panel's rows right away.
function obj:toggle(contextName, hosted)
  if self._openInstance then
    local instance = self._openInstance
    self:_leave(instance, nil)
    instance:refresh(false)
    return
  end
  if not ensureConfigured(self, "toggle") then return end
  local instance = self:_findShowing()
  if not instance then return end
  self._capturedItem = instance:selectedItem()
  self._contextName = contextName
  self._capturedRow = instance:selectedRow()
  self._capturedQuery = instance:query()
  local matcher, search = instance:matcher()
  if search ~= nil then
    self._capturedSearch = search
    instance:setMatcher(matcher, nil)
  end
  local floats = type(instance.floatsActionsPane) == "function" and instance:floatsActionsPane() == true
  local rows = self:_buildRows(contextName, hosted, floats)
  -- A pane with no verb for the row under the highlight does not open, since the bar shows no
  -- Actions there either, Milos's rule of 2026-12-01, the same answer hasRows gives the bar.
  local anyVerb = false
  for _, row in ipairs(rows) do
    if row.item and row.item.action ~= nil then anyVerb = true break end
  end
  if not anyVerb then
    self._capturedItem, self._contextName, self._capturedRow, self._capturedQuery = nil, nil, nil, nil
    if self._capturedSearch ~= nil then
      instance:setMatcher(matcher, self._capturedSearch)
      self._capturedSearch = nil
    end
    return
  end
  self._panelRows = rows
  self._openInstance = instance
  instance:setQuery("")
  instance:refresh(true)
end

--- ActionsPane:hasRows(contextName, hosted) -> boolean
--- Method
--- Whether the pane would list a verb for the row highlighted in the showing list now, asked by
--- the bottom bar so Actions shows only where opening the pane has something to offer, Milos's
--- rule of 2026-12-01. Back is not a verb. Answers true when no list is showing or the panel is
--- open, since only a showing list has a row to ask about.
function obj:hasRows(contextName, hosted)
  if self._openInstance or not self._rowsFor then return true end
  local instance = self:_findShowing()
  if not instance then return true end
  local item = instance:selectedItem()
  for _, r in ipairs(self:rowsFor(contextName, hosted)) do
    if r.action ~= nil and self:_applies(r, item, contextName) then return true end
  end
  return false
end

-- The panel's own row for an action, a verb listed at its top level, or nil while the panel is
-- closed, a level is open, or the panel does not list the action. A disabled row answers nil too.
function obj:_rowFor(action)
  if not (self._openInstance and action) or self._level then return nil end
  for _, row in ipairs(self._panelRows or {}) do
    local item = row.item
    if item and item.action == action and not item.disabled then return item end
  end
  return nil
end

--- ActionsPane:listsAction(action) -> boolean
--- Method
--- Whether the open panel lists a row for the action, so its key, which the row shows, is the
--- row's while the panel is open.
function obj:listsAction(action)
  return self:_rowFor(action) ~= nil
end

--- ActionsPane:chooseAction(action) -> boolean
--- Method
--- What a key pressed while the panel is open runs when the panel lists that key's action. The key
--- a row shows does exactly what choosing the row does, through _choose, so the verb runs against
--- the row the panel opened over and a verb with choices or a confirm opens its level, rather than
--- the list's own handler acting on whatever panel row is highlighted. The chooser is rebuilt here,
--- since a key earns no rebuild from intercept, the same reason toggle runs its own. Answers false,
--- changing nothing, when the panel does not list the action.
function obj:chooseAction(action)
  local item = self:_rowFor(action)
  if not item then return false end
  local instance = self._openInstance
  -- A verb that runs answers "stay", holding the row _leave put back, and a level that opens
  -- answers true and starts at its own first row.
  local answer = self:_choose(instance, item)
  instance:refresh(answer ~= "stay")
  return true
end

--- ActionsPane:confirmAction(contextName, action) -> boolean
--- Method
--- What a key runs for a verb that declares confirm, pressed with the panel closed. The panel opens
--- over the highlighted row and steps straight into the verb's confirm level, Cancel first, so the
--- key asks exactly what choosing the verb in the panel asks, stated by Milos on 2026-11-09. A verb
--- that does not apply to the row, which the panel leaves out, closes the panel again and runs
--- nothing. Answers true when the key was answered here, whichever way.
function obj:confirmAction(contextName, action)
  if self._openInstance then return false end
  self:toggle(contextName)
  local instance = self._openInstance
  -- The pane refusing to open, no verb fitting the row, still answers the key, running nothing.
  if not instance then return self:_findShowing() ~= nil end
  local item = self:_rowFor(action)
  if not (item and item.confirm) then
    self:_leave(instance, nil)
    instance:refresh(false)
    return true
  end
  self:_choose(instance, item)
  instance:refresh(true)
  return true
end

--- ActionsPane:isRunning() -> boolean
--- Method
--- Whether the panel is running a verb chosen in it right now, see _leave.
function obj:isRunning()
  return self._running == true
end

--- ActionsPane:paneField() -> { held, placeholder }
--- Method
--- What the actions pane's own input field needs, the views drawing it as the pane's bottom line
--- with the caret in it while the list's field keeps showing what it held. held is the list's text
--- the panel opened over, an empty string while it is closed, and placeholder the words the empty
--- field shows, which name the list it searches, asked by Milos on 2026-11-09.
function obj:paneField()
  return { held = (self._openInstance and self._capturedQuery) or "", placeholder = "Search Actions" }
end

--- ActionsPane:isOpen() -> boolean
--- Method
--- Whether the panel is currently showing, on any instance.
function obj:isOpen()
  return self._openInstance ~= nil
end

--- ActionsPane:decoratedCount() -> integer
--- Method
--- How many instances decorate has ever wrapped. Public so test/inventory.lua can prove the
--- panel is actually installed on every chooser rather than trusting that Chooser.configure's
--- decorate seam ran before all twelve were built, since a chooser built before that call, or
--- one that stopped going through the Chooser facade at all, would leave the panel silently
--- dead on it with every other gate here still green. It reads twelve today and would read
--- eleven the moment that stopped being true, which is the whole point of measuring it rather
--- than assuming it. Needs no configure, the same reason decorate itself does not, since
--- recording an instance is a fact about construction rather than about the classification
--- policy configure injects.
function obj:decoratedCount()
  return #(self._instances or {})
end

return obj
