--- === QueryScope ===
---
--- Scopes a query driven list down to one tool, chosen by a word the user types. Typing an
--- alias and a space hands the whole list over, so `k 2h` is the keep awake picker reached
--- from inside the launcher, and deleting the space hands the list straight back.
---
--- The scope is derived from the query on every keystroke and nothing is remembered, which
--- is the decision the rest of the design rests on. There is no mode to enter and none to
--- leave, so stepping back out is ordinary text editing rather than a second mechanism, and
--- the field and the behaviour can never disagree about which scope is live.
---
--- It is a query row source like any other, answering rows(query), with one extra answer. A
--- second return value says this source claims the query, so the presenter shows these rows
--- alone. That one bit is the entire seam, which is why the presenter learns nothing about
--- aliases, about the grammar, or about which tools can be scoped.
---
--- It names no scope. The composition root supplies them, each a small adapter over a tool
--- that already answers a rows and a select, so a tool never learns it can be scoped and
--- adding a scope is one entry in that root and no change here.
---
--- This is the olm side copy of QueryScope, made in the host into olm pass on 2026-08-07, and
--- the original this was copied from lived at Spoons/QueryScope.spoon.

local obj = {}
obj.__index = obj

obj.name = "QueryScope"
obj.version = "1.0"
obj.author = "Milos Djakovic"
obj.license = "MIT"

-- Injected via configure
obj._matcher = nil    -- shared filter strategy, applied for a scope that wants one
obj._rank = nil       -- the one rank engine, lib/chooser/rank.lua, handed over by the root
obj._scopes = nil     -- the admitted scopes, in the order they were given
obj._byAlias = nil    -- lowercased alias to scope
obj._byName = nil     -- scope name to scope, so a chosen row finds its way home

-- The separator between the alias and the rest of the query. A single space, and
-- deliberately not configurable. It is this spoon's own grammar rather than a binding, and
-- it is the one character whose removal must mean leave the scope, so making it a choice
-- would only create a way for two consumers to disagree about what leaving looks like.
--
-- Two forms of one decision. The pattern accepts any run of whitespace, since a query
-- arrives from a person typing and being strict there would only reject something that
-- plainly meant to enter a scope. SEPARATOR is the canonical text, which is what a caller
-- asking for the query that enters a scope is handed, so nobody outside this file ever
-- concatenates a space and decides for itself what entering looks like.
local SEPARATOR = " "
local SEPARATOR_PATTERN = "^(%S+)%s+(.*)$"

--- QueryScope:init()
--- Method
--- Initialize. Nothing is built until the scopes arrive.
function obj:init()
  self._scopes = {}
  self._byAlias = {}
  self._byName = {}
  return self
end

-- Whether a scope answers the whole contract, with the reason named in the console when it
-- does not. A scope is repository data rather than user input, so a malformed one is a
-- defect worth stating loudly, and dropping it alone keeps the rest of them working.
local function admissible(s)
  local function reject(why)
    hs.printf("QueryScope: ignoring a scope, %s", why)
    return false
  end
  if type(s) ~= "table" then return reject("it is not a table") end
  local label = tostring(s.name or "with no name")
  if type(s.name) ~= "string" or s.name == "" then return reject("it has no name") end
  if type(s.title) ~= "string" or s.title == "" then return reject(label .. " has no title") end
  if type(s.rows) ~= "function" then return reject(label .. " has no rows function") end
  if type(s.run) ~= "function" then return reject(label .. " has no run function") end
  -- Optional, so absence is fine and a wrong type is not. A scope that meant to offer a peek and
  -- handed over something uncallable would otherwise fail at the keystroke rather than at load.
  if s.peek ~= nil and type(s.peek) ~= "function" then
    return reject(label .. " has a peek that is not a function")
  end
  if s.redirect ~= nil and type(s.redirect) ~= "function" then
    return reject(label .. " has a redirect that is not a function")
  end
  if s.act ~= nil and type(s.act) ~= "function" then
    return reject(label .. " has an act that is not a function")
  end
  if s.handOver ~= nil and type(s.handOver) ~= "function" then
    return reject(label .. " has a handOver that is not a function")
  end
  if s.searchText ~= nil and type(s.searchText) ~= "function" then
    return reject(label .. " has a searchText that is not a function")
  end
  if s.rowLimit ~= nil and (type(s.rowLimit) ~= "number" or s.rowLimit < 1 or s.rowLimit % 1 ~= 0) then
    return reject(label .. " has a rowLimit that is not a positive whole number")
  end
  if type(s.aliases) ~= "table" or #s.aliases == 0 then return reject(label .. " has no aliases") end
  return true
end

--- QueryScope:configure(opts)
--- Method
--- opts.scopes  the ordered scope list, each a table answering name, title, aliases, rows,
---              and run, plus an optional icon, iconOwner, matcher, peek, redirect, act and
---              handOver. handOver is a function of the typed rest and the word that entered
---              the scope, with its separator, that shows the tool's own list in place of the
---              scope, see rows below. icon is the scope's identity
---              icon, a key into the manifest icons of iconOwner, which is the scope's own
---              name when it declares none, or a table spec.
--- opts.stampIcons  function of a list of rows and an owner identity, answering the rows with
---              iconOwner set on every one that names an icon, lib/icons/rows.lua. The scope's
---              own name is the owner, so a scope row names an icon the way a presentation row
---              does. Nothing is drawn here, the chooser draws icon and iconOwner at paint.
--- opts.matcher the shared filter strategy a scope inherits, the same one the presenter
---              uses, so a list shaped scope filters exactly like every other list. A scope
---              setting matcher false owns its own filtering, which is right when its field
---              is a value being typed rather than a filter over rows.
--- opts.rank    the one rank engine, lib/chooser/rank.lua, handed over by the composition
---              root, which a scope's rows are ranked through so a scope orders exactly like
---              the presenter would. Without it a scope's rows keep their own order unfiltered.
---
--- Registration is order sensitive on purpose. The first scope to claim an alias keeps it
--- and a later claim is refused by name, so a collision is visible and resolves the same way
--- on every machine rather than depending on table order.
function obj:configure(opts)
  opts = opts or {}
  self._matcher = opts.matcher
  self._rank = opts.rank
  self._stampIcons = opts.stampIcons
  -- Whether a tool's own list fits its rows, docs/DESIGN-FIT-HEIGHT.md, which a claim answers so
  -- the launcher's window takes the height the tool's list would.
  self._fitFor = opts.fitFor
  self._scopes = {}
  self._byAlias = {}
  self._byName = {}
  for _, s in ipairs(opts.scopes or {}) do
    if admissible(s) then
      if self._byName[s.name] then
        hs.printf("QueryScope: ignoring a second scope named %s", s.name)
      else
        self._byName[s.name] = s
        self._scopes[#self._scopes + 1] = s
        for _, a in ipairs(s.aliases) do
          local alias = tostring(a):lower()
          if alias:match("%s") or alias == "" then
            hs.printf("QueryScope: %s cannot use the alias %q, an alias is one word", s.name, tostring(a))
          elseif self._byAlias[alias] then
            hs.printf("QueryScope: %s cannot use the alias %q, %s already has it",
              s.name, alias, self._byAlias[alias].name)
          else
            self._byAlias[alias] = s
          end
        end
      end
    end
  end
  return self
end

--- QueryScope:aliasesOf(name) -> list
--- Method
--- The aliases a named scope actually holds, which is not always the aliases it asked for,
--- since a collision or a malformed one is refused above. Exposed so a surface that states
--- the aliases states the live ones rather than the requested ones.
function obj:aliasesOf(name)
  local out = {}
  local scope = self._byName[name]
  if not scope then return out end
  for _, a in ipairs(scope.aliases) do
    local alias = tostring(a):lower()
    if self._byAlias[alias] == scope then out[#out + 1] = alias end
  end
  return out
end

--- QueryScope:catalog() -> list
--- Method
--- Every scope that can actually be entered right now, each as a plain table of name, title,
--- icon, iconOwner, and live aliases, in registration order. A scope whose aliases were all refused is
--- left out, since nothing could reach it and a row for it would do nothing.
---
--- It exists so a surface can list the aliases without asking any tool anything and without
--- reading the config the root built the scopes from, which is the only way such a list can
--- state what resolves rather than what was requested. It hands back data and no wording, so
--- how a list of aliases is phrased stays with whoever shows it.
function obj:catalog()
  local out = {}
  for _, s in ipairs(self._scopes) do
    local aliases = self:aliasesOf(s.name)
    if #aliases > 0 then
      -- handsTo names the list a scope hands over to, so Olm.app can push its own for a word, 6.10d.
      local to = s.handOver and type(s.handOverTo) == "table" and s.handOverTo.name or nil
      out[#out + 1] = { name = s.name, title = s.title, icon = s.icon, iconOwner = s.iconOwner or s.name,
                        aliases = aliases, handsTo = type(to) == "string" and to or nil }
    end
  end
  return out
end

--- QueryScope:queryFor(name) -> string or nil
--- Method
--- The query text that enters a named scope, so `browserTabs` answers `"t "`. Nil when the
--- scope is unknown or holds no live alias, which a caller reads as nothing to do rather
--- than seeding a query that would claim nothing.
---
--- The first alias is the one used, and first means the order the aliases were written in,
--- filtered to those that survived. So the short one written first is the canonical one, and
--- that judgement lives here rather than at each caller. The separator comes along, since it
--- is this spoon's grammar and a caller appending its own space would be a second opinion
--- about what entering a scope looks like.
function obj:queryFor(name)
  local aliases = self:aliasesOf(name)
  if #aliases == 0 then return nil end
  return aliases[1] .. SEPARATOR
end

--- QueryScope:resolve(query) -> scope, rest
--- Method
--- The whole grammar, exposed on its own so it can be checked from the console. The first
--- word plus a space names a scope and everything after the space is that scope's own query,
--- which may be empty. Returns nil when the first word claims nothing, which is the usual
--- case and the reason an ordinary search is unaffected.
function obj:resolve(query)
  local token, rest = tostring(query or ""):match(SEPARATOR_PATTERN)
  if not token then return nil end
  local scope = self._byAlias[token:lower()]
  if not scope then return nil end
  return scope, rest
end

-- Rank a scope's rows against its own query, using the scope's matcher or the shared one.
-- Skipped for a scope that opted out and for an empty query, where the scope's natural order
-- is what it means. The ranking itself is the presenter's own engine, handed over as rank, so a
-- list shaped scope orders exactly like every other list and keeps no loop of its own.
--
-- A scope declares searchText and rowLimit the way a presentation does, through registry.scope,
-- so a scope over the same rows as a list ranks by the same text and keeps the same number of
-- rows. A searchText that failed ranks nothing and is said in the console.
function obj:_filter(scope, rest, rows)
  local matcher = scope.matcher
  if matcher == nil then matcher = self._matcher end
  if not self._rank then return rows end
  local search
  if scope.searchText ~= nil or scope.rowLimit ~= nil then
    search = { searchText = scope.searchText, rowLimit = scope.rowLimit }
  end
  local ranked, reason = self._rank.apply(rows, rest, matcher, search)
  if reason then hs.printf("QueryScope: scope %s, %s", tostring(scope.name), reason) end
  return ranked
end

-- The fields that give a row a scope's own identity icon, for a row that names none and for the
-- notes a scope answers with. The owner is the scope's iconOwner, so a launcher catalog scope
-- reads the launcher's icons and a plugin's scope reads that plugin's. Data only, the chooser
-- draws the picture when it paints, so a scope with no icon answers no fields.
function obj:_identityIcon(scope)
  if scope.icon == nil then return nil, nil end
  return scope.icon, scope.iconOwner or scope.name
end

-- Wrap a scope's rows for the presenter. Two things happen here and both matter.
--
-- The row's own item is nested under a descriptor naming its scope, so a chosen row routes back
-- to the scope that made it. It stays plain data, because a presenter hands every row to a
-- native chooser that serialises it and would drop a function.
--
-- Every row is fromQuery. Filtering already happened above, against the scope's own query, so
-- these rows are the answer to what was typed, and this is what stops the presenter's matcher
-- scoring them a second time against a query that carries the alias, a word they were never
-- meant to contain. A fromQuery row is never scored or dropped and keeps the supplier's order,
-- so the order decided above survives, the same way a computed row already does.
function obj:_present(scope, query, rows)
  -- The same helper the stage runs on a presentation's rows, so an icon key means one thing in
  -- a scope and in a list. The owner is the scope's name, which is the plugin's identity.
  if self._stampIcons then rows = self._stampIcons(rows, scope.name) end
  local out = {}
  for i = 1, #rows do
    local r = rows[i]
    -- A picture the row carries wins, then the row's own icon, then the scope's identity icon.
    local icon, iconOwner
    if r.image == nil then
      if r.icon ~= nil then
        icon, iconOwner = r.icon, r.iconOwner or scope.name
      else
        icon, iconOwner = self:_identityIcon(scope)
      end
    end
    out[i] = {
      title = r.title,
      subTitle = r.subTitle,
      image = r.image,
      icon = icon,
      iconOwner = iconOwner,
      enabled = r.enabled,
      fromQuery = true,
      item = { kind = "scope", scope = scope.name, payload = r.item },
    }
  end
  return out
end

--- QueryScope:rows(query) -> rows, exclusive
--- Method
--- The query row source contract plus the one extra answer. When the first word claims no
--- scope this returns nothing and claims nothing, so the presenter's own list is untouched.
--- When it claims one, the rows are that scope's alone and exclusive is true.
---
--- A claimed query is claimed even when it matches nothing, otherwise a scope with no hit
--- would silently fall back to the full list and the same keystroke would mean two different
--- things. An empty result is shown as one disabled row instead, so the list explains itself
--- rather than coming up blank.
---
--- A scope is trusted for its own rows and not for the presenter's stability, so one that
--- raises becomes a disabled row naming the failure rather than an empty list or an error out
--- of a keystroke.
---
--- The No match row names the typed rest, so it is made from the query and is fromQuery like
--- the rows it stands in for. The failure row names the scope and not the query, so it is
--- pinned. Each is the only row of a claimed query, so the kind decides nothing about order
--- today and says what the row is.
---
--- A scope declaring handOver answers a third value on every claim, a callable that hands the
--- typed rest to the tool's own list in place of these rows. The rows are still answered, so the
--- list reads right for the moment before the presenter acts on it, and asking never hands over,
--- since the presenter decides when to call it.
---
--- A fourth value says whether the claimed rows fit, whether the tool's own list is as tall as its
--- rows, docs/DESIGN-FIT-HEIGHT.md, so `k 2h` stands as tall as Keep Awake's own list.
function obj:rows(query)
  local scope, rest = self:resolve(query)
  if not scope then return {}, false end
  local handOver = self:_handOverFor(scope, rest, query:sub(1, #query - #rest))
  local rows, exclusive = self:_claimedRows(scope, rest, query)
  local fit = exclusive and self._fitFor ~= nil and self._fitFor(scope.name) == true
  return rows, exclusive, handOver, fit
end

-- The callable a claim answers for a scope that declared handOver, or nil. The scope is handed
-- the rest and the word that entered it with its separator, exactly as typed, so the list it
-- shows can keep the word in its field. pcall wrapped like run, peek and act, so a tool that
-- raises while taking the list costs a console line.
--
-- The callable is a table carrying the rest, the word and the scope's handOverTo, the list it hands
-- over to where the root named one, so a launcher shown in Olm.app can say over the bridge what a
-- hand over would show rather than call it, step 3.3e of docs/PLAN-STANDALONE.md.
function obj:_handOverFor(scope, rest, prefix)
  if not scope.handOver then return nil end
  return setmetatable({ rest = rest, prefix = prefix, target = scope.handOverTo }, { __call = function()
    local ok, err = pcall(scope.handOver, rest, prefix)
    if not ok then
      hs.printf("QueryScope: handing the %s scope over failed, %s", scope.name, tostring(err))
    end
  end })
end

-- The rows a claimed query shows, see rows above.
function obj:_claimedRows(scope, rest, query)
  local scopeIcon, scopeOwner = self:_identityIcon(scope)
  local ok, rows = pcall(scope.rows, rest)
  if not ok then
    hs.printf("QueryScope: the %s scope failed, %s", scope.name, tostring(rows))
    return { {
      title = scope.title .. " is not answering",
      subTitle = "The reason is in the Hammerspoon console",
      icon = scopeIcon,
      iconOwner = scopeOwner,
      enabled = false,
      pinned = true,
      item = { kind = "scope", scope = scope.name },
    } }, true
  end

  local kept = self:_filter(scope, rest, rows or {})
  if #kept == 0 then
    return { {
      title = "No match",
      subTitle = scope.title .. " has nothing matching " .. rest,
      icon = scopeIcon,
      iconOwner = scopeOwner,
      enabled = false,
      fromQuery = true,
      item = { kind = "scope", scope = scope.name },
    } }, true
  end
  return self:_present(scope, query, kept), true
end

-- The scope a row descriptor came from, or nil with the reason stated. A row with no payload is
-- one of the disabled rows above, which cannot be acted on, so it is a no op rather than a case
-- any scope has to handle.
function obj:_scopeOf(item)
  if type(item) ~= "table" or not item.payload then return nil end
  local scope = self._byName[item.scope]
  if not scope then
    hs.printf("QueryScope: a row named the unknown scope %s", tostring(item.scope))
    return nil
  end
  return scope
end

--- QueryScope:payloadOf(item) -> table or the item itself
--- Method
--- The row a scope's tool made, out of the row this module wrapped it in, which is what the tool's
--- own methods understand. Any other item is answered as it is, so a caller holding a row of a
--- list that is not hosted can ask without first knowing which kind it holds.
function obj:payloadOf(item)
  if type(item) == "table" and item.kind == "scope" and item.payload ~= nil then return item.payload end
  return item
end

--- QueryScope:run(item)
--- Method
--- Route a chosen row back to the scope that made it, handing over the descriptor the scope's
--- own rows put there.
function obj:run(item)
  local scope = self:_scopeOf(item)
  if not scope then return end
  local ok, err = pcall(scope.run, item.payload)
  if not ok then
    hs.printf("QueryScope: the %s scope failed to run a row, %s", scope.name, tostring(err))
  end
end

--- QueryScope:peek(item)
--- Method
--- Show more about a row without choosing it, routed home exactly as running one is.
---
--- THE SECOND VERB EXISTS BECAUSE CHOOSING IS NOT THE ONLY THING A LIST IS FOR, and a scope was
--- previously able to say only what a row is and what happens when you take it. A file row wants
--- one more question answered before you commit, which is what am I actually looking at, and the
--- tool behind the scope already answers it. Without a route the alias reaches a diminished copy
--- of the tool, which is the thing the scope rules here are written to prevent.
---
--- It is optional, so a scope with nothing to show simply does not offer it and every surface
--- above can ask whether there is anything to show rather than assuming.
function obj:peek(item)
  local scope = self:_scopeOf(item)
  if not scope or type(scope.peek) ~= "function" then return end
  local ok, err = pcall(scope.peek, item.payload)
  if not ok then
    hs.printf("QueryScope: the %s scope failed to peek a row, %s", scope.name, tostring(err))
  end
end

--- QueryScope:redirectFor(item) -> query or nil
--- Method
--- The query this row means instead of the action taking it would run, or nil when taking it
--- means what it says. Routed home exactly as running and peeking are.
---
--- THE THIRD VERB EXISTS BECAUSE SOME ROWS ARE SIGNPOSTS RATHER THAN DESTINATIONS. A row in the
--- alias directory does not do anything, it tells you the word for something else, and the useful
--- outcome is that word in the field with the list still open. Expressed as a run, the only thing
--- such a row could do was close the list and reopen it with the word typed, which works and looks
--- broken. Asking first is what lets the same row be answered without the list ever going away.
---
--- Optional like peek, so a scope with no signpost rows says nothing and every surface above asks
--- rather than assumes. An empty or non string answer is read as no redirect, so a scope that
--- cannot name the query right now falls back to being taken normally rather than doing nothing.
function obj:redirectFor(item)
  local scope = self:_scopeOf(item)
  if not scope or type(scope.redirect) ~= "function" then return nil end
  local ok, query = pcall(scope.redirect, item.payload)
  if not ok then
    hs.printf("QueryScope: the %s scope failed to answer a redirect, %s", scope.name, tostring(query))
    return nil
  end
  if type(query) ~= "string" or query == "" then return nil end
  return query
end

--- QueryScope:actFor(item) -> function or nil
--- Method
--- A callable that carries out this row in place, or nil when the row is a thing to run or a
--- signpost to redirect instead. Routed home exactly as running, peeking, and redirecting are.
---
--- THE FOURTH VERB EXISTS BECAUSE SOME ROWS ARE NEITHER A DESTINATION NOR A SIGNPOST, THEY ARE A
--- SWITCH. A row that flips a setting has nowhere useful to go and nothing to point at, the
--- useful outcome is the flip happening and the row's own wording changing where it stands, with
--- the list staying open the whole time. Expressed as a run, the only thing such a row could do
--- was close the list, which throws away the very place the flipped wording was meant to be seen.
---
--- The answer is a callable rather than the flip having already happened, mirroring how
--- `redirectFor` answers a query rather than having already seeded it, so the caller decides
--- when the effect actually happens rather than it happening merely by being asked about.
---
--- Optional like peek and redirect, so a scope with no in place rows says nothing and every
--- surface above asks rather than assumes. Calling the answer is what runs the scope's own `act`,
--- wrapped the same way `run` and `peek` are, so a scope that raises costs a console line rather
--- than a broken chooser.
function obj:actFor(item)
  local scope = self:_scopeOf(item)
  if not scope or type(scope.act) ~= "function" then return nil end
  return function()
    local ok, err = pcall(scope.act, item.payload)
    if not ok then
      hs.printf("QueryScope: the %s scope failed to act on a row, %s", scope.name, tostring(err))
    end
  end
end

--- QueryScope:verbFor(item, action) -> function, bool or nil
--- Method
--- A callable running the named verb this row's own scope declared for it, plus whether
--- running it should close the list it ran against, or nil when the scope declares no such
--- verb, when the scope declares no verbs at all, or when the row is not a scope row to begin
--- with. Routed home exactly as run, peek, redirect, and act all are.
---
--- The callable mirrors actFor exactly, and for the same reason the design already gives that
--- verb. It is a callable rather than having already run, so the caller decides when the
--- effect actually happens rather than it happening merely by being asked about, which is what
--- lets a surface ask this once to decide whether to offer a row at all and again, later, to
--- run it. Calling it is what runs the scope's own verb, wrapped in pcall the same way run,
--- peek, and act already are, so a verb that raises costs a console line rather than a broken
--- caller.
---
--- closes is read straight off the entry the tool declared, a bare function or a table
--- carrying that function under fn plus its own closes, the same dual shape lib/registry.lua
--- already parses and refuses at registration when closes is missing or is not a boolean. This
--- module trusts that a registered verb already answers a real boolean and never repeats that
--- refusal, coercing only for a scope built by hand outside the registry, where a bare
--- function or a table with no closes at all answers false rather than nil, since whether to
--- close is a question every caller of this needs answered one way or the other and a nil
--- reads as neither.
function obj:verbFor(item, action)
  local scope = self:_scopeOf(item)
  if not scope or type(scope.verbs) ~= "table" then return nil end
  local spec = scope.verbs[action]
  local fn, closes
  if type(spec) == "function" then
    fn = spec
  elseif type(spec) == "table" and type(spec.fn) == "function" then
    fn, closes = spec.fn, spec.closes
  end
  if not fn then return nil end
  local verb = function()
    local ok, err = pcall(fn, item.payload)
    if not ok then
      hs.printf("QueryScope: the %s scope failed to run the verb %s, %s", scope.name, tostring(action), tostring(err))
    end
  end
  return verb, closes == true
end

--- QueryScope:canPeek(item) -> bool
--- Method
--- Whether this row has anything to peek at. Asked by a surface deciding whether a key means
--- anything right now, so a binding that would do nothing can be gated and left out of the
--- shortcut hints rather than listed and inert.
function obj:canPeek(item)
  local scope = self:_scopeOf(item)
  return scope ~= nil and type(scope.peek) == "function"
end

return obj
