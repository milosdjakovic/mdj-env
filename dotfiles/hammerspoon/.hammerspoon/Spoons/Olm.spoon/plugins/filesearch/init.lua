--- === FileSearch ===
---
--- Find a file and do something with it. Type a name and it searches everywhere, put a slash
--- after a folder and it searches or browses inside it, put a dot in front of a token and it
--- filters by type, and a dot on its own reaches the files macOS refuses to index.
---
--- This file is the composition root of the spoon, and only this. It loads the pieces, names
--- the concrete sources, sets the order that settles which one answers, hands each source the
--- slice of policy it needs, and returns the assembled spoon.
---   query.lua       the pure grammar, no Hammerspoon in it at all
---   engine.lua      the Context, owns debounce, narrowing, ordering and dispatch
---   contract.lua    the interface every source must implement
---   util.lua        the shellout runner, the held timer, and row building
---   frecency.lua    what you actually use, the one ordering that is not a date or a text score
---   chooser.lua     the list surface, pure policy over the engine's api
---   thumbs.lua      pictures of files, a chain of generators behind the preview pane
---   sources/*.lua   the concrete search backends, one self contained file each
---   viewers/*.lua   the concrete preview providers, one self contained file each
---
--- THE SOURCE ORDER IS THE WHOLE CONFLICT RESOLUTION and it is not a preference. Each source
--- answers whether it supports a query shape and the first one that says yes owns it, so the
--- order below is the only place that decides who wins when two could answer.
---
--- Walk is first because a named directory beats everything else. Measured, walking Downloads
--- took 13 milliseconds where the index takes about 105, and the walk also sees dotfiles the
--- index does not hold at all. So a scope going anywhere but here would be both slower and less
--- complete, which makes this the one ordering decision with two independent reasons.
---
--- The index is last and claims everything else, every unscoped search, hidden or not, and the
--- recent list. Last is correct because it is the only source with no precondition, so anything
--- earlier would never be reached if this came first. It replaced both Spotlight and a separate
--- hidden files index on 2026-10-30, sources/index.lua says why.
---
--- Adding a backend is a new file in sources/ plus two lines here, the registration and its
--- policy slice, with no edit to the engine.
---
--- This is the olm side copy of FileSearch, landed whole in phase six of the build plan
--- behind a root toggle. It is a faithful copy, every sibling file unchanged, since every
--- path in this spoon resolves through debug.getinfo off its own file rather than through
--- hs.loadSpoon mechanics, so loading this copy by dofile changes nothing it depends on.
--- The original this was copied from lived at Spoons/FileSearch.spoon.

local spoonPath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local function load(name)
  local chunk, err = loadfile(spoonPath .. name)
  if not chunk then
    error("FileSearch: failed to load " .. name .. ": " .. tostring(err))
  end
  return chunk()
end

local obj = load("engine.lua")

-- This file had no logger of its own, since until now nothing here had anything to say. Named
-- for the spoon rather than the engine underneath it, so a line about a viewer that could not be
-- found reads as coming from the tool a person knows by that name.
local log = hs.logger.new("FileSearch", "info")

-- Inject the contract the engine validates the source list against.
obj._contract = load("contract.lua")

-- The grammar, exposed so a caller can parse a query without going through a search. Nothing
-- outside needs it today, and it is here because it is the one piece of this spoon that is
-- worth reading on its own.
obj.query = load("query.lua")

-- Register the concrete sources. This table is by name for readability and the ordered list
-- below is what the engine actually receives, since order is the decision, see the note above.
obj.sources = {
  walk = load("sources/walk.lua"),
  index = load("sources/index.lua"),
}
obj._defaultSources = { obj.sources.walk, obj.sources.index }

--- FileSearch.PreviewProvider
--- Constant
--- How the highlighted file is shown. Two implementations of one contract, so which one is in
--- use is a choice the composition root makes and nothing else in the spoon knows the answer.
---
--- `SidePanel` docks a canvas beside the list and follows the highlight, a permanent summary in
--- the corner of your eye. `QuickLook` opens the native panel over the picker when a key asks
--- for it, a full size preview of anything the system can render, and reserves no room at all.
--- The difference is not only how they draw but WHEN, which is why the contract carries
--- `followsHighlight` and why they cannot simply be swapped without the surface noticing.
---
--- QuickLook belongs in the peek seat instead, reached through `opts.peekProvider` on configure.
--- It never follows the highlight, so naming it here as `previewProvider` still wins the docked
--- seat and yields no preview at all, with no console line saying why.
---
--- The members are the modules themselves rather than names, so a caller writes
--- `PreviewProvider.SidePanel` and no string for a provider appears at any call site. A mistyped
--- member raises here instead of silently reading as nil and leaving the picker with no preview
--- and no explanation, which is as close to an enum as a structural language gets.
obj.PreviewProvider = setmetatable({
  SidePanel = load("viewers/sidepanel.lua"),
  QuickLook = load("viewers/quicklook.lua"),
}, {
  __index = function(_, key)
    error("FileSearch.PreviewProvider has no member " .. tostring(key), 2)
  end,
  __newindex = function()
    error("FileSearch.PreviewProvider is a constant", 2)
  end,
})

-- What you actually use. Exposed so it can be inspected or cleared from the console, since it is
-- the one part of this spoon that accumulates state about the person using it.
obj.frecency = load("frecency.lua")

-- The list surface. It reaches the engine only through the api built in configure below, so it
-- never learns that sources exist.
obj.chooser = load("chooser.lua")

--- FileSearch:configure(opts)
--- Method
--- opts.policy   the pure data from config/filesearch.lua
--- opts.sources  an ordered source list, overriding the default order above
--- opts.deps     the per consumer dependency adapter from the root, the only way a source
---               here learns where its CLI lives
--- opts.onResults  optional, told when the rows changed, for a surface other than this spoon's
---                 own picker. Composed with the picker's redraw rather than replacing it
--- opts.previewWith  which viewer takes the DOCKED seat, by name, or a member of
---                 FileSearch.PreviewProvider for a caller holding one. Defaults to sidepanel.
---                 quicklook here still wins the seat and yields no preview at all, since it
---                 never follows the highlight, so it belongs on opts.peekWith instead
--- opts.peekWith   which viewer a KEY may ask for, by name, or false for none. Kept apart from
---                 previewWith because the two answer different callers and either can be
---                 quicklook, sidepanel, or absent without the other changing.
---                 Named previewWith and peekWith rather than previewProvider and peekProvider
---                 because these arrive as manifest defaults, and a default reaches the opts of
---                 every wiring step including the chooser submodule's own configure, where
---                 either of those two names would overwrite the resolved viewer this file just
---                 handed it with the bare word that named it
---
--- Wraps the engine's own configure so this file stays the only place that knows both which
--- sources exist and which part of the policy each one reads. The engine is handed only what it
--- uses itself and never forwards opaque config it cannot read.
-- The chosen provider first and the side panel behind it, deduplicated, since a chain of one is
-- what asking for the side panel means. Named here because this is the spoon's composition root
-- and the surface must not learn that a second provider exists.
local function previewChain(chosen)
  local first = chosen or obj.PreviewProvider.SidePanel
  if first == obj.PreviewProvider.SidePanel then return { first } end
  return { first, obj.PreviewProvider.SidePanel }
end

-- Which viewer a NAME means, so the two seats above can be chosen from this plugin's own shipped
-- defaults rather than by a caller holding a reference to one of its internal modules.
--
-- The enum above is still the right thing for a caller that has one of these in hand, and nothing
-- about it changes. What it could not do is be the answer on a machine with no configuration at
-- all, because naming a member by reference means somebody outside has to do the naming, and once
-- Olm's root became portable there was nobody left who was allowed to. So both seats sat empty.
-- The docked one silently fell back to the side panel, which looked like it worked, and the peek
-- seat did not, so Quick Look was gone along with the key that asks for it and the hint that
-- advertises it, with no line anywhere saying so.
--
-- Names come off the viewer modules themselves rather than being written out again here, so a
-- third viewer is a new file plus one line in the table below and nothing else.
local viewersByName = {}
for _, viewer in ipairs({ obj.PreviewProvider.SidePanel, obj.PreviewProvider.QuickLook }) do
  if viewer and viewer.name then viewersByName[tostring(viewer.name):lower()] = viewer end
end

local function viewerNamed(spec)
  -- false is a person declining the seat outright, which is not the same as saying nothing, and
  -- the difference matters for the peek seat since absent means take the shipped default.
  if spec == nil or spec == false then return nil end
  -- Already a viewer, which is what the enum hands back, so a caller holding one still works.
  if type(spec) == "table" then return spec end
  local found = viewersByName[tostring(spec):lower()]
  if not found then
    log.w("no file preview viewer answers to '" .. tostring(spec) .. "'")
  end
  return found
end

local configureEngine = obj.configure

-- How many letters a word needs before the shared search keeps it inside a word, asked of the
-- matcher itself rather than written down here, so the sources follow that search's rule from
-- its one statement. A word of n repeated letters behind one other letter sits inside a word and
-- nowhere else, so the first n the matcher keeps it at is the answer. Nil without a matcher, or
-- when no length up to eight is kept, and the sources then ask for every word anywhere.
local function insideFromOf(matcher)
  if type(matcher) ~= "function" then return nil end
  for n = 1, 8 do
    local w = string.rep("q", n)
    -- search-exempt, a probe of the shared matcher's own rule with a made up word, so the sources ask for a short word the way the search keeps it, no row is matched
    local ok, score = pcall(matcher, w, "x" .. w)
    if ok and score ~= nil then return n end
  end
  return nil
end
--- obj:history() -> { entries = { [path] = { score, at } } }, every use frecency holds, for the
--- root to hand Olm.app while the app serves this list, docs/DESIGN-APP-FRECENCY.md, so the
--- settings key stays named here alone.
function obj:history()
  return { entries = obj.frecency.export() }
end

--- obj:takeHistory(doc) folds in the uses Olm.app holds, { entries = { [path] = { score, at } } },
--- which the root hands on every load, each path keeping whichever side used it last, so going
--- back from the app to this list loses no use made there. Answers whether anything changed.
function obj:takeHistory(doc)
  if type(doc) ~= "table" then return false end
  return obj.frecency.merge(doc.entries)
end

function obj:configure(opts)
  opts = opts or {}
  local policy = opts.policy or {}
  local deps = opts.deps
  local limits = policy.limits or {}

  -- One combined prune list per consumer. The general package noise and the names that are
  -- specific to one machine are separate in config on purpose, since they are edited for
  -- different reasons, and they are joined here because no source cares about the distinction.
  local prune = {}
  for _, name in ipairs(policy.prune or {}) do prune[#prune + 1] = name end
  for _, name in ipairs(policy.pruneLocal or {}) do prune[#prune + 1] = name end

  local function toolPath(name)
    return deps and deps.path(name) or nil
  end

  -- The shared matcher every surfaced plugin is handed. The sources ask for words the way it
  -- keeps them, and the engine prefers the rows it keeps, by the file name the list surface
  -- searches a row by, decided 2026-10-17 so a round trip never fills its cap with rows the list
  -- then drops.
  local matcher = type(opts.matcher) == "function" and opts.matcher or nil
  local insideFrom = insideFromOf(matcher)
  local keeps = nil
  if matcher then
    -- search-exempt, which held rows fill the retain cap first, a row the search would drop going last, each part in the source's order, so it never orders a shown row
    keeps = function(row, text) return matcher(text, obj.chooser.searchName(row)) ~= nil end
  end

  obj.sources.walk.configure({
    path = toolPath("fd"),
    prune = prune,
    insideFrom = insideFrom,
  })

  obj.sources.index.configure({
    storage = opts.storage,
    -- The shared search the helper is compiled with, so it keeps what the list keeps.
    matchSource = type(opts.matchsource) == "table" and opts.matchsource.swift or nil,
    prune = prune,
    limits = limits,
    -- Where the crawl starts beside home. This is the one source that answers a query naming no
    -- folder, so it is the only one the list means anything to.
    searchAlso = policy.searchAlso,
    maxAgeSeconds = limits.indexMaxAgeSeconds,
    -- A rebuild that lands while a list is open answers it again from the new index.
    onRebuilt = function() obj:refresh() end,
  })

  -- The settings key is named HERE rather than inside frecency.lua, so the one piece of global
  -- state this spoon owns is visible from the root like every other concretion. The store lives
  -- in the user defaults deliberately, since it is written on every action and anything inside
  -- ~/.hammerspoon would reload the whole config each time a file was opened.
  obj.frecency.configure({
    key = "fileSearchFrecency",
    halfLifeDays = limits.frecencyHalfLifeDays,
    maxEntries = limits.frecencyMaxEntries,
  })
  -- Which of the store's orders leads the list you land on, named in config so Olm.app reads the
  -- same word from the same share. A word the store does not know falls back to use and says so.
  local leadOrder = obj.frecency.orders[limits.recentFloatOrder or "use"]
  if not leadOrder then
    log.w("no frecency order answers to '" .. tostring(limits.recentFloatOrder) .. "', using use")
    leadOrder = obj.frecency.orders.use
  end

  configureEngine(self, {
    types = policy.types,
    roots = policy.roots,
    prune = prune,
    limits = limits,
    sources = opts.sources or obj._defaultSources,
    contract = obj._contract,
    keeps = keeps,
    -- The engine does not care where a preference came from, so it takes the two verbs it needs
    -- and never learns that a store exists. Drop this line and the list you land on is ordered by
    -- date alone, and a typed query by the shared search with no bonus for what you use.
    ranker = {
      score = function(path) return obj.frecency.score(path) end,
      top = function(n) return obj.frecency.top(n, leadOrder) end,
      note = function(path) obj.frecency.note(path) end,
    },
    -- The engine never touches a picker. It reports that rows changed and the surface decides
    -- what to do about it, which is what lets a second surface reuse the engine unchanged.
    --
    -- A second surface says so through opts.onResults and is COMPOSED here rather than replacing
    -- this, because the spoon's own picker must keep painting whoever else is listening. Each
    -- surface's redraw already does nothing when it is not on screen, so both being told costs
    -- one dead call.
    -- redraw is the root's own word for repainting whichever list is on screen, and it is one
    -- name shared by every plugin that answers later than the keystroke did, rather than each
    -- inventing its own. Read as opts.onResults it arrived as nil forever, since nothing outside
    -- ever spelled it that way, so a file search hosted inside the launcher went stale after each
    -- keystroke and only its own picker ever repainted.
    onResults = function()
      obj.chooser.refresh()
      if opts.redraw then opts.redraw() end
    end,
  })

  -- The api the list surface talks through. A handful of verbs and nothing else, so the surface
  -- cannot reach a source, cannot reorder the sources, and cannot learn what an index is.
  obj.chooser:configure({
    api = {
      -- While the first index is being made, a list with no other status says so in its pinned
      -- status row. A stale one being replaced still answers, its no matches included, and the
      -- list refreshes once the rebuild lands, Milos's call on 2026-11-30.
      rowsFor = function(q)
        local rows, status = obj:rowsFor(q)
        local building = obj.sources.index.status()
        if building == "building index" and (status == nil or status == "searching" or status == "loading") then
          status = building
        end
        return rows, status
      end,
      -- Walking a directory tree is two verbs, one down and one up, and both answer with a query
      -- string rather than performing a move. So the surface only ever sets the field, and there
      -- is no second notion of where the picker is that could disagree with what is typed.
      upQuery = function() return obj:upQuery() end,
      -- Read only, so the surface can tell a browse from a search without parsing the query a
      -- second time. It is what decides whether the back row is drawn.
      parsed = function() return obj:parsed() end,
      -- What the shared search ranks a query by, the free text once the grammar has taken its
      -- sigils, types and scope, and how much a path is used, as a bonus from zero to one. Both
      -- are the engine's answers, so the surface states its rows' fields without parsing a query
      -- or naming the store.
      searchText = function(raw) return obj:searchTextFor(raw) end,
      preference = function(path) return obj:preference(path) end,
      reset = function()
        obj:reset()
        -- Warming the index belongs here rather than in the engine, because it names one concrete
        -- source and the engine names none. It builds the index when it is missing and rebuilds
        -- it when it is stale, so an open is the only thing that ever starts a crawl.
        obj.sources.index.warm()
      end,
      cancel = function() obj:cancel() end,
      browseQueryFor = function(row) return obj:browseQueryFor(row) end,
    },
    -- Doing anything to a row is what teaches the ranking. The surface reports the path and
    -- learns nothing about what happens to it, the same seam as the injected clipboard write.
    -- The engine records it, so the list it holds is ordered again at once, while the action
    -- closes it, and the next open shows the new order rather than moving a row under you.
    onUse = function(path) obj:noteUse(path) end,
    -- The other half of that seam, so a row can report the use it just recorded. Still no
    -- concrete name on the surface, only a question it is allowed to ask.
    usedAt = function(path) return obj.frecency.usedAt(path) end,
    -- The preview slice of the policy, forwarded whole rather than picked apart here. The
    -- surface owns the provider and the thumbnail chain, so it is the layer that knows which of
    -- these numbers belongs to which, and this root stays the only place that reads the config.
    preview = policy.preview,
    -- The helper's read of one path, which only the index source can run, since it owns the
    -- helper, handed down so a viewer names no source.
    peek = function(path, bounds, cb) return obj.sources.index.peek(path, bounds, cb) end,
    -- The storage lib, carried through to whichever viewer builds a helper binary, the Quick
    -- Look one, since the surface is the layer that configures a viewer and the lib is the
    -- only thing that knows where a cache goes.
    storage = opts.storage,
    -- The UI kit, carried through to whichever viewer draws a pane, so the pane names a role
    -- and never a font or a colour.
    ui = opts.ui,
    -- The provider, and the side panel behind it as the fallback, which is what turns an
    -- unavailable first choice into a working picker with a console line rather than into no
    -- preview at all. This is the only place in the spoon that names a concrete one, and it
    -- names them by reference so no provider string exists anywhere.
    viewers = previewChain(viewerNamed(opts.previewWith)),
    -- The seam a key asks for, passed straight through with no chain and no fallback behind it,
    -- since asking for nothing when it steps aside is the right answer and there is no second
    -- provider here to hand the key to instead. Nil is a valid answer too, meaning the root
    -- wants no peek seam at all, and the key it would have earned drops out on its own.
    peekProvider = viewerNamed(opts.peekWith),
  })

  return self
end

return obj
