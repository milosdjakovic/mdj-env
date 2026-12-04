--- Manage history, the age based bulk delete.
---
--- The picker's second page. Normally the clipboard chooser lists history, and while this page
--- is on it lists a small set of rows that each delete a slice of that history by age instead.
--- It is a page rather than a second chooser because the atom already carries the pair a drill
--- down needs, intercept to act on a row without closing the list and back to step out again
--- on Backspace, which is how the launcher hosts somebody else's list. Reusing it means every
--- key the clipboard context binds stays live while the page is open, and the preview pane is
--- still there to show what a row would actually take.
---
--- This file is pure Lua over the store. It reads history, counts what a slice would take, and
--- hands rows back as plain data carrying an icon KEY rather than an image, so every canvas
--- call stays out of it and this stays loadable, and testable, with no Hammerspoon at all.
---
--- What a field holds is either a duration or a count, and the count came second because a plain
--- number was the one thing a person typed here that meant nothing. A bare 100 now reads as a
--- hundred entries, offering the same two directions a span does, so trimming history to the
--- newest hundred is the count shaped twin of deleting everything older than a week. A trailing
--- run of digits AFTER a unit is still a value being typed rather than a count, so 4d1 keeps
--- reading as a half typed span on its way to 4d12h.
---
--- The one thing it decides on its own is what a duration means. The units are w, d, h and m,
--- m being minutes exactly as the keep awake field reads it, written in any order and summed,
--- so 4d12h and 12h4d are the same span and 4d4d is eight days rather than an error. There is
--- no year and no month unit. A clipboard history reaches a month or two at the very most and
--- 4w already says that, so y and mo are refused rather than guessed at, since a guess between
--- minutes and months is the one mistake here that cannot be taken back.

local P = {}

local store = nil -- injected, the history this page reads and deletes from

-- The grammar, the rows, what each row would take, the pane and the message are the pure model's,
-- plugins/clipboard/model.lua, so Olm.app's page is held to the same answers. This file reads the
-- store and the clock and hands both in.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../model.lua"))()

P.parse = model.parseSpan
P.label = model.spanLabel

local function predicateFor(item)
  return model.prunePredicate(item, os.time())
end

--- P.rows(q) -> the page's rows for what is typed. The field is a value rather than a filter, so
--- nothing here is matched against the query and the ui hands these rows over exactly as they are.
function P.rows(q)
  return model.pruneRows(store.all(), q, os.time())
end

-- One entry's copy time as a short readable stamp.
local function stamp(ts)
  return os.date("%a %d %b, %H:%M", ts)
end

--- P.preview(item) -> facts and a body block for the highlighted row, or nil for a hint. What it
--- lists is what would go, newest first, the evidence for the count before a delete.
function P.preview(item)
  return model.prunePreview(item, store.all(), os.time(), stamp)
end

--------------------------------------------------------------------------------
-- Applying one
--------------------------------------------------------------------------------

--- P.apply(item) -> how many entries went.
--- The store answers the count rather than the row, since the row's number was measured a
--- moment earlier against a boundary that has moved since, and only one of the two is what
--- actually happened.
function P.apply(item)
  if item.side == "all" then
    local n = #store.all()
    store.clear()
    return n
  end
  return store.removeWhere(predicateFor(item))
end

--- P.message(item, removed, left) -> the one line of feedback after a delete.
--- Here rather than in the ui because it is wording, and all of this page's wording lives
--- together or it drifts apart. Each side writes its own sentence rather than filling in a shared
--- one, since a phrase loose enough to fit a span and a position both reads as neither.
---
--- Every number in it is a measured one, what actually left and what is actually still there, so
--- a row asking for the newest hundred out of a history holding forty says forty and not a
--- hundred.
function P.message(item, removed, left)
  return model.pruneMessage(item, removed, left)
end

--- P.configure(opts) - inject the store this page reads and deletes from. Nothing else, since
--- everything else it does is its own policy.
function P.configure(opts)
  store = opts.store
  return P
end

return P
