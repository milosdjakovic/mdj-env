-- Clipboard History's pure half, step 6.5a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CLIPBOARD.md.
--
-- Everything that decides an answer from plain values lives here: how an entry is labelled, its
-- dedupe key, every change the store makes to its list, the kind words a query starts with, what a
-- row says and is found by, the Manage History grammar, its rows, its pane and its message, and the
-- colour literals. The manager's files call into it and keep only what touches the pasteboard, the
-- disk, a canvas or a timer. test/clipboard-record.lua records test/fixtures/clipboard/model.json
-- from it, the dry gate replays that file and Olm.app's olm-fixtures holds
-- app/Plugins/Clipboard/Model.swift to it, so a change to a row's words lands here and is
-- recorded again, never written twice.
--
-- The clock is always an argument, now, never read here, and so is anything that formats a date,
-- so the answers are the same on every machine and in every time zone. Pure data, no hs.

local M = {}

local floor = math.floor

M.KIND_LABEL = { text = "Text", url = "URL", file = "File", image = "Image" }

-- The words a query may start with to keep one kind, "img dog" or "file: report".
M.KIND_PREFIX = {
  img = "image", image = "image",
  url = "url", link = "url",
  file = "file", files = "file",
  txt = "text", text = "text",
}

M.PLACEHOLDER = {
  history = "Search clipboard",
  prune = "Duration or count, 4d12h or 100",
}

--------------------------------------------------------------------------------
-- Text helpers
--------------------------------------------------------------------------------

-- The byte length of the longest prefix of s no longer than n bytes that ends on a whole UTF-8
-- character, so a cut never leaves half a character behind.
local function utf8Cut(s, n)
  if n >= #s then return #s end
  if n <= 0 then return 0 end
  local i = n
  -- Step back over continuation bytes to the lead byte of the character the cut falls in.
  while i > 0 do
    local b = s:byte(i)
    if b < 0x80 then return i end
    if b >= 0xC0 then
      local len = b >= 0xF0 and 4 or (b >= 0xE0 and 3 or 2)
      if i + len - 1 <= n then return i + len - 1 end
      return i - 1
    end
    i = i - 1
  end
  return 0
end

--- M.oneLine(s, n) -> s with every run of whitespace one space, trimmed, and cut to n bytes with
--- an ellipsis, on a character boundary.
function M.oneLine(s, n)
  s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if #s > n then
    s = s:sub(1, utf8Cut(s, n - 1)) .. "…"
  end
  return s
end

function M.basename(path)
  return path:match("([^/]+)/?$") or path
end

function M.fileExt(path)
  return (path:match("%.([%w]+)$") or ""):lower()
end

--- M.relTime(ts, now) -> "12s ago", "4m ago", "3h ago" or "2d ago".
function M.relTime(ts, now)
  local d = now - (ts or 0)
  if d < 60 then
    return d .. "s ago"
  elseif d < 3600 then
    return floor(d / 60) .. "m ago"
  elseif d < 86400 then
    return floor(d / 3600) .. "h ago"
  end
  return floor(d / 86400) .. "d ago"
end

--- M.relTimeChanges(ts, now) -> the moment M.relTime(ts) next reads differently, so a row that
--- cached its age keeps it until then.
function M.relTimeChanges(ts, now)
  ts = ts or 0
  local d = now - ts
  if d < 60 then return ts + d + 1 end
  if d < 3600 then return ts + (floor(d / 60) + 1) * 60 end
  if d < 86400 then return ts + (floor(d / 3600) + 1) * 3600 end
  return ts + (floor(d / 86400) + 1) * 86400
end

function M.humanSize(n)
  if not n then return "?" end
  if n < 1024 then return n .. " B" end
  if n < 1024 * 1024 then return string.format("%.1f KB", n / 1024) end
  return string.format("%.1f MB", n / (1024 * 1024))
end

-- The number of characters in s, falling back to its bytes where it is not valid UTF-8.
local function charCount(s)
  local n = utf8 and utf8.len and utf8.len(s)
  return n or #s
end

--------------------------------------------------------------------------------
-- Entries, as the readers make them
--------------------------------------------------------------------------------

--- M.urlLike(s) -> the trimmed string when the whole of it is one http or https address, else nil.
--- Browsers copy the address bar as plain text, so the text reader promotes such a string.
function M.urlLike(s)
  local t = s:match("^%s*(%S+)%s*$")
  if t and t:match("^https?://.+") then
    return t
  end
  return nil
end

--- M.urlEntry(u, now) -> a url entry, or nil for an empty one.
function M.urlEntry(u, now)
  if not u or #u == 0 then return nil end
  return { kind = "url", text = u, ts = now, title = M.oneLine(u, 100), preview = "URL", size = #u }
end

--- M.textEntry(s, now) -> a text entry, the one place its label, character count and size are
--- decided. No url promotion, so the append accumulator relabels through it and stays text.
function M.textEntry(s, now)
  local chars = charCount(s)
  return {
    kind = "text", text = s, ts = now,
    title = M.oneLine(s, 100), preview = string.format("%d chars", chars),
    size = #s, chars = chars,
  }
end

--- M.readText(s, now) -> what the text reader records for a string on the pasteboard, a url
--- entry for a bare address, a text entry otherwise, and nil for nothing or only whitespace.
function M.readText(s, now)
  if not s or #(s:gsub("%s", "")) == 0 then return nil end
  local u = M.urlLike(s)
  if u then return M.urlEntry(u, now) end
  return M.textEntry(s, now)
end

--- M.fileEntry(paths, now) -> a file entry for the copied paths, or nil for none.
function M.fileEntry(paths, now)
  if #paths == 0 then return nil end
  local title = M.oneLine(M.basename(paths[1]), 80)
  if #paths > 1 then
    title = title .. "  +" .. (#paths - 1)
  end
  local preview = #paths == 1 and M.oneLine(paths[1], 160) or (#paths .. " files")
  local copy = {}
  for i, p in ipairs(paths) do copy[i] = p end
  return { kind = "file", _paths = copy, ts = now, title = title, preview = preview }
end

--- M.imageEntry(w, h, name, now) -> an image entry's words, titled by the name it was copied
--- under where the pasteboard had one, its size otherwise.
function M.imageEntry(w, h, name, now)
  w, h = floor(w or 0), floor(h or 0)
  local title = string.format("Image %dx%d", w, h)
  if name then title = M.oneLine(name, 80) end
  return { kind = "image", w = w, h = h, ts = now, title = title, preview = "image" }
end

--- M.appendText(old, piece, sep) -> the accumulator's text after one more copy is glued on.
function M.appendText(old, piece, sep)
  return old .. (sep or "\n") .. piece
end

--------------------------------------------------------------------------------
-- The store's list, newest first
--------------------------------------------------------------------------------

-- The Unit Separator, which survives a JSON round trip where a NUL does not.
local KEY_SEP = "\31"

local function keyPaths(e)
  if e._paths then return e._paths end
  local ps = {}
  for _, el in ipairs(e.files or {}) do
    ps[#ps + 1] = el.path
  end
  return ps
end

--- M.key(e) -> the dedupe identity, the same text, the same url or the same ordered paths, and
--- nil for an image, which is never deduped.
function M.key(e)
  if e.kind == "text" or e.kind == "url" then
    return e.kind .. KEY_SEP .. (e.text or "")
  end
  if e.kind == "file" then
    return "file" .. KEY_SEP .. table.concat(keyPaths(e), KEY_SEP)
  end
  return nil
end

--- M.indexOf(history, entry) -> where an entry stands, matched by reference, then by its key, or
--- by its full image path, since a chooser hands back a copy of the entry rather than the entry.
function M.indexOf(history, entry)
  for i = 1, #history do
    local h = history[i]
    if h == entry then
      return i
    elseif h.kind == entry.kind then
      if h._key and entry._key then
        if h._key == entry._key then return i end
      elseif h.kind == "image" and h.full == entry.full then
        return i
      end
    end
  end
  return nil
end

--- M.add(history, entry) -> the stored entry and whether it is new. A duplicate moves the entry
--- already there to the front with the new time and keeps its source, and a new one goes in at
--- the front with its key. The caller ingests media and reaps after a new one.
function M.add(history, entry)
  local key = M.key(entry)
  if key then
    for i = 1, #history do
      if history[i]._key == key then
        local h = table.remove(history, i)
        h.ts = entry.ts
        table.insert(history, 1, h)
        return h, false
      end
    end
  end
  entry._key = key
  table.insert(history, 1, entry)
  return entry, true
end

--- M.moveToFront(history, entry, now) -> whether it moved, the treatment a paste gives an entry.
function M.moveToFront(history, entry, now)
  local i = M.indexOf(history, entry)
  if not i then return false end
  local h = table.remove(history, i)
  h.ts = now
  table.insert(history, 1, h)
  return true
end

--- M.replaceText(history, entry, fresh) -> the entry with fresh's content in place, and every
--- other entry now sharing its key, which leaves the list. nil when the entry is not there.
function M.replaceText(history, entry, fresh)
  local i = M.indexOf(history, entry)
  if not i then return nil, {} end
  local h = history[i]
  h.kind = fresh.kind
  h.text = fresh.text
  h.ts = fresh.ts
  h.title = fresh.title
  h.preview = fresh.preview
  h.size = fresh.size
  h.chars = fresh.chars
  h._key = M.key(h)
  local dropped = {}
  for j = #history, 1, -1 do
    if history[j] ~= h and h._key and history[j]._key == h._key then
      table.insert(dropped, 1, table.remove(history, j))
    end
  end
  return h, dropped
end

--- M.removeWhere(history, pred) -> the entries that left, oldest first. pred is asked with the
--- entry and the place it held when the pass began, newest first.
function M.removeWhere(history, pred)
  local removed = {}
  for i = #history, 1, -1 do
    if pred(history[i], i) then
      removed[#removed + 1] = table.remove(history, i)
    end
  end
  return removed
end

--- M.reapCount(history, max) -> the oldest entries dropped to keep at most max.
function M.reapCount(history, max)
  local removed = {}
  while #history > max do
    removed[#removed + 1] = table.remove(history)
  end
  return removed
end

--- M.dedupe(history) -> the entries dropped as an older copy of an entry above them, every key
--- recomputed from the entry's own content first.
function M.dedupe(history)
  local seen, removed = {}, {}
  local i = 1
  while i <= #history do
    local k = M.key(history[i])
    history[i]._key = k
    if k and seen[k] then
      removed[#removed + 1] = table.remove(history, i)
    else
      if k then seen[k] = true end
      i = i + 1
    end
  end
  return removed
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

--- M.parseQuery(q) -> the kind a leading word names and the rest, or nil and the whole query.
function M.parseQuery(q)
  q = q or ""
  local word, rest = q:match("^(%a+)[:%s]%s*(.*)$")
  if word and M.KIND_PREFIX[word:lower()] then
    return M.KIND_PREFIX[word:lower()], rest
  end
  return nil, q
end

--- M.searchText(q, page) -> what the shared search ranks by, nothing on the Manage History page.
function M.searchText(q, page)
  if page == "prune" then return "" end
  local _, rest = M.parseQuery(q)
  return rest
end

--- M.namesOf(e) -> what a row is found by besides its title, a file's names and nothing else, or
--- the whole body of a text or a url.
function M.namesOf(e)
  local names = {}
  if e.kind == "file" then
    for _, el in ipairs(e.files or {}) do
      if type(el.path) == "string" then names[#names + 1] = M.basename(el.path) end
    end
    return names
  end
  if type(e.text) == "string" and e.text ~= "" then names[#names + 1] = e.text end
  return names
end

--- M.fileBadge(e, exists) -> "Deleted" when a linked file is gone, "Linked" when one is linked
--- rather than kept, nil when every file is kept. exists answers whether a path is there.
function M.fileBadge(e, exists)
  local anyLink, anyMissing = false, false
  for _, el in ipairs(e.files or {}) do
    if not el.stored then
      anyLink = true
      if not exists(el.path) then
        anyMissing = true
      end
    end
  end
  if anyMissing then return "Deleted" end
  if anyLink then return "Linked" end
  return nil
end

--- M.subtitle(e, now, pieces, badge) -> the kind, the age, the accumulator's piece count where it
--- is one, and for files the count past one and the badge.
function M.subtitle(e, now, pieces, badge)
  local parts = { M.KIND_LABEL[e.kind] or e.kind, M.relTime(e.ts, now) }
  if pieces then
    parts[#parts + 1] = pieces .. " pieces"
  end
  if e.kind == "file" then
    local files = e.files or {}
    if #files > 1 then
      parts[#parts + 1] = #files .. " files"
    end
    if badge then
      parts[#parts + 1] = badge
    end
  end
  return table.concat(parts, "  ·  ")
end

--- M.queuedIcon(pos) -> the keycap marking an appended row's place in the batch.
function M.queuedIcon(pos)
  return pos <= 9 and ("queued" .. pos) or "queuedMore"
end

--- M.rowIcon(e, pos) -> the icon name a row wears, or nil and which picture of its own it shows,
--- "thumb" for an image, "file" for a file's type and "chip" for a colour.
function M.rowIcon(e, pos)
  if pos then return M.queuedIcon(pos) end
  if e.kind == "image" then return nil, e.thumb and "thumb" or nil end
  if e.kind == "file" then return nil, (e.files or {})[1] and "file" or nil end
  if e.kind == "url" then return "url" end
  if M.parseColor(e.text) then return nil, "chip" end
  return "text"
end

--- M.row(e, i, count, now, pos, pieces, badge) -> a history row's words, its icon and its bonus,
--- the newer the higher among rows the search calls equally good.
function M.row(e, i, count, now, pos, pieces, badge)
  local icon, picture = M.rowIcon(e, pos)
  return {
    title = e.title,
    subTitle = M.subtitle(e, now, pieces, badge),
    filterText = e.title,
    names = M.namesOf(e),
    bonus = (count - i + 1) / count,
    icon = icon,
    picture = picture,
    badge = pos and tostring(pos) or nil,
  }
end

--------------------------------------------------------------------------------
-- Manage History
--------------------------------------------------------------------------------

local UNIT_SECS = { m = 60, h = 3600, d = 86400, w = 604800 }
local UNIT_ORDER = { { "w", 604800 }, { "d", 86400 }, { "h", 3600 }, { "m", 60 } }

M.PRESETS = {
  { secs = 3600, title = "Last Hour" },
  { secs = 12 * 3600, title = "Last 12 Hours" },
  { secs = 24 * 3600, title = "Last 24 Hours" },
  { secs = 2 * 86400, title = "Last 2 Days" },
  { secs = 7 * 86400, title = "Last 7 Days" },
}

M.EXAMPLES = "90m, 4d12h, 3w2d in any order, or a plain 100 for a count"

-- What the pane lists at most of what a row would take.
M.PREVIEW_ROWS = 30

--- M.parseSpan(q) -> { secs = n } or { count = n }, or nil and "empty", "incomplete" or "bad".
--- The whole field in digits is a count, units in any order summed are a span, and digits after a
--- unit are a span still being typed.
function M.parseSpan(q)
  q = tostring(q or ""):gsub("%s+", ""):lower()
  if q == "" then return nil, "empty" end

  local bare = q:match("^%d+$")
  if bare then
    local n = tonumber(bare)
    if n < 1 then return nil, "bad" end
    return { count = n }
  end

  local total, pos = 0, 1
  while pos <= #q do
    local num, unit, nextPos = q:match("^(%d+)(%a)()", pos)
    if not num then
      if q:sub(pos):match("^%d+$") then return nil, "incomplete" end
      return nil, "bad"
    end
    local secs = UNIT_SECS[unit]
    if not secs then return nil, "bad" end
    total = total + tonumber(num) * secs
    pos = nextPos
  end
  if total <= 0 then return nil, "bad" end
  return { secs = total }
end

--- M.spanLabel(secs) -> "1w 4d 12h 30m", the zero parts left out.
function M.spanLabel(secs)
  local parts, left = {}, secs
  for _, u in ipairs(UNIT_ORDER) do
    local n = floor(left / u[2])
    if n > 0 then
      parts[#parts + 1] = n .. u[1]
      left = left - n * u[2]
    end
  end
  if #parts == 0 then return "0m" end
  return table.concat(parts, " ")
end

--- M.prunePredicate(item, now) -> the one rule a row both counts and deletes by, over an entry and
--- its place, newest first. An entry with no time counts as ancient.
function M.prunePredicate(item, now)
  if item.side == "all" then
    return function() return true end
  end
  if item.side == "newest" then
    return function(_, i) return i <= item.count end
  end
  if item.side == "trim" then
    return function(_, i) return i > item.count end
  end
  local cutoff = now - item.secs
  if item.side == "older" then
    return function(e) return (e.ts or 0) < cutoff end
  end
  return function(e) return (e.ts or 0) >= cutoff end
end

--- M.pruneMatches(history, item, now) -> every entry a row would take, newest first.
function M.pruneMatches(history, item, now)
  local pred, out = M.prunePredicate(item, now), {}
  for i, e in ipairs(history) do
    if pred(e, i) then out[#out + 1] = e end
  end
  return out
end

local function pruneCount(history, item, now)
  local pred, n = M.prunePredicate(item, now), 0
  for i, e in ipairs(history) do
    if pred(e, i) then n = n + 1 end
  end
  return n
end

local function sliceRow(history, now, item, title, icon)
  local total = #history
  local n = pruneCount(history, item, now)
  local sub
  if total == 0 then
    sub = "history is empty"
  elseif n == 0 then
    sub = "nothing to delete"
  else
    sub = string.format("%d of %d items  ·  keeps %d", n, total, total - n)
  end
  return { title = title, subTitle = sub, icon = icon, enabled = n > 0, item = item }
end

local function hintRow(title, icon)
  return { title = title, subTitle = M.EXAMPLES, icon = icon, enabled = false, item = { side = "hint" } }
end

--- M.pruneRows(history, q, now) -> the Manage History page's rows for what is typed.
function M.pruneRows(history, q, now)
  local value, status = M.parseSpan(q)

  if value and value.secs then
    local span = M.spanLabel(value.secs)
    return {
      sliceRow(history, now, { side = "recent", secs = value.secs, span = span },
        "Delete the last " .. span, "sweep"),
      sliceRow(history, now, { side = "older", secs = value.secs, span = span },
        "Delete older than " .. span, "older"),
    }
  end

  if value and value.count then
    local n = value.count
    local many = n .. (n == 1 and " item" or " items")
    return {
      sliceRow(history, now, { side = "newest", count = n, span = "the newest " .. many },
        "Delete the newest " .. many, "sweep"),
      sliceRow(history, now, { side = "trim", count = n, span = "all but the newest " .. many },
        "Delete all but the newest " .. many, "trim"),
    }
  end

  if status == "empty" then
    local out = {}
    for _, p in ipairs(M.PRESETS) do
      out[#out + 1] = sliceRow(history, now, { side = "recent", secs = p.secs, span = M.spanLabel(p.secs) },
        p.title, "sweep")
    end
    out[#out + 1] = sliceRow(history, now, { side = "all", span = "all of it" }, "Everything", "everything")
    return out
  end

  if status == "incomplete" then
    return { hintRow("Keep typing", "hint") }
  end
  return { hintRow("Not a duration or a count", "warn") }
end

--- M.prunePreview(item, history, now, stamp) -> the facts and the body the pane shows for a row,
--- or nil for a hint. stamp formats a time for a person, handed in so no answer here reads a
--- time zone.
function M.prunePreview(item, history, now, stamp)
  if not item or item.side == "hint" then return nil end
  local hits = M.pruneMatches(history, item, now)
  local total = #history
  local function when(e)
    local ts = e and e.ts
    if not ts then return "at an unknown time" end
    return stamp(ts)
  end

  local facts
  if item.side == "all" then
    facts = { kind = "Everything", details = { total .. " items" } }
  else
    local counts = { #hits .. " of " .. total }
    if item.side == "older" then
      facts = { kind = "Older than " .. item.span, details = counts }
    elseif item.side == "trim" then
      facts = { kind = "All but the newest " .. item.count, details = counts }
    elseif item.side == "newest" then
      facts = { kind = "The newest " .. item.count, details = counts }
    else
      facts = { kind = "Last " .. item.span, details = counts }
    end
  end

  local lines = {}
  if #hits == 0 then
    lines[1] = "Nothing falls in this slice, so this row does nothing."
  else
    if item.secs then
      lines[#lines + 1] = "Cutting at " .. stamp(now - item.secs)
    elseif item.side == "newest" then
      lines[#lines + 1] = "Oldest one going, copied " .. when(hits[#hits])
    elseif item.side == "trim" then
      lines[#lines + 1] = "Newest one going, copied " .. when(hits[1])
    end
    lines[#lines + 1] = (total - #hits) .. " of " .. total .. " items stay"
    lines[#lines + 1] = ""
    lines[#lines + 1] = "What goes, newest first"
    for i = 1, math.min(#hits, M.PREVIEW_ROWS) do
      lines[#lines + 1] = string.format("%3d  %s", i, hits[i].title or "")
    end
    if #hits > M.PREVIEW_ROWS then
      lines[#lines + 1] = string.format("     … and %d more", #hits - M.PREVIEW_ROWS)
    end
  end

  return facts, table.concat(lines, "\n")
end

--- M.pruneMessage(item, removed, left) -> the one line said after a delete.
function M.pruneMessage(item, removed, left)
  if removed == 0 then return "Nothing to delete" end
  local what = removed .. (removed == 1 and " item" or " items")
  if item.side == "all" then
    return "Cleared clipboard history, " .. what .. " gone"
  end
  if item.side == "newest" then
    return "Deleted the " .. removed .. (removed == 1 and " newest item, " or " newest items, ")
      .. left .. " left"
  end
  if item.side == "trim" then
    return "Deleted " .. what .. ", kept the newest " .. left
  end
  if item.side == "older" then
    return "Deleted " .. what .. " older than " .. item.span .. ", " .. left .. " left"
  end
  return "Deleted " .. what .. " from the last " .. item.span .. ", " .. left .. " left"
end

--------------------------------------------------------------------------------
-- Colour literals
--------------------------------------------------------------------------------

local function clamp01(x)
  return x < 0 and 0 or (x > 1 and 1 or x)
end

-- The shortest decimal, 0.5 rather than 0.50 and 1 rather than 1.00.
local function trimNum(x)
  local s = string.format("%.2f", x)
  return (s:gsub("(%..-)0+$", "%1"):gsub("%.$", ""))
end

local function hslToRgb(h, s, l)
  h = (h % 360) / 360
  if s == 0 then return l, l, l end
  local function hue(p, q, t)
    if t < 0 then t = t + 1 end
    if t > 1 then t = t - 1 end
    if t < 1 / 6 then return p + (q - p) * 6 * t end
    if t < 1 / 2 then return q end
    if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
    return p
  end
  local q = l < 0.5 and l * (1 + s) or l + s - l * s
  local p = 2 * l - q
  return hue(p, q, h + 1 / 3), hue(p, q, h), hue(p, q, h - 1 / 3)
end

local function rgbToHsl(r, g, b)
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local l = (mx + mn) / 2
  if mx == mn then return 0, 0, l end
  local d = mx - mn
  local s = l > 0.5 and d / (2 - mx - mn) or d / (mx + mn)
  local h
  if mx == r then
    h = (g - b) / d + (g < b and 6 or 0)
  elseif mx == g then
    h = (b - r) / d + 2
  else
    h = (r - g) / d + 4
  end
  return h * 60, s, l
end

local function parseHexColor(s)
  local hex = s:match("^#(%x+)$")
  if not hex then return nil end
  local n = #hex
  if n == 3 or n == 4 then
    hex = hex:gsub("(%x)", "%1%1")
    n = #hex
  end
  if n ~= 6 and n ~= 8 then return nil end
  local function comp(i)
    return tonumber(hex:sub(i, i + 1), 16) / 255
  end
  return { r = comp(1), g = comp(3), b = comp(5), a = n == 8 and comp(7) or 1 }
end

local function colorArgs(inner)
  local out = {}
  for tok in inner:gmatch("[^,%s/]+") do
    out[#out + 1] = tok
  end
  return out
end

-- A decimal number, a sign, digits with at most one point and an exponent, the numbers tonumber
-- read here before, written out so both sides read a token alike. Hex and inf are not colours.
local function decimal(tok)
  local mant = tok:match("^[+-]?(%d*%.?%d*)[eE][+-]?%d+$") or tok:match("^[+-]?(%d*%.?%d*)$")
  if not mant or not mant:match("%d") then return nil end
  return tonumber(tok)
end

local function parseAlpha(tok)
  if not tok then return 1 end
  local pct = tok:match("^(.+)%%$")
  if pct then
    local v = decimal(pct)
    return v and clamp01(v / 100) or 1
  end
  local v = decimal(tok)
  return clamp01(v or 1)
end

local function parseRgbColor(s)
  local inner = s:match("^rgba?%((.+)%)$")
  if not inner then return nil end
  local a = colorArgs(inner)
  if #a < 3 or #a > 4 then return nil end
  local function chan(tok)
    local pct = tok:match("^(.+)%%$")
    if pct then
      local v = decimal(pct)
      return v and clamp01(v / 100) or nil
    end
    local v = decimal(tok)
    return v and clamp01(v / 255) or nil
  end
  local r, g, b = chan(a[1]), chan(a[2]), chan(a[3])
  if not (r and g and b) then return nil end
  return { r = r, g = g, b = b, a = parseAlpha(a[4]) }
end

local function parseHslColor(s)
  local inner = s:match("^hsla?%((.+)%)$")
  if not inner then return nil end
  local a = colorArgs(inner)
  if #a < 3 or #a > 4 then return nil end
  local h = decimal((a[1]:gsub("deg$", "")))
  local sat = decimal((a[2]:gsub("%%$", "")))
  local lit = decimal((a[3]:gsub("%%$", "")))
  if not (h and sat and lit) then return nil end
  local r, g, b = hslToRgb(h, clamp01(sat / 100), clamp01(lit / 100))
  return { r = r, g = g, b = b, a = parseAlpha(a[4]) }
end

--- M.parseColor(text) -> { r, g, b, a } in 0..1 when the trimmed text is exactly one colour
--- literal, hex, rgb or hsl, else nil.
function M.parseColor(text)
  local s = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #s == 0 or #s > 64 then return nil end
  s = s:lower()
  return parseHexColor(s) or parseRgbColor(s) or parseHslColor(s)
end

--- M.colorReps(c) -> the three forms a colour is shown in, alpha carried only below 1.
function M.colorReps(c)
  local R = floor(c.r * 255 + 0.5)
  local G = floor(c.g * 255 + 0.5)
  local B = floor(c.b * 255 + 0.5)
  local h, s, l = rgbToHsl(c.r, c.g, c.b)
  h, s, l = floor(h + 0.5), floor(s * 100 + 0.5), floor(l * 100 + 0.5)
  if c.a < 1 then
    local A = floor(c.a * 255 + 0.5)
    return {
      string.format("HEX   #%02X%02X%02X%02X", R, G, B, A),
      string.format("RGB   rgba(%d, %d, %d, %s)", R, G, B, trimNum(c.a)),
      string.format("HSL   hsla(%d, %d%%, %d%%, %s)", h, s, l, trimNum(c.a)),
    }
  end
  return {
    string.format("HEX   #%02X%02X%02X", R, G, B),
    string.format("RGB   rgb(%d, %d, %d)", R, G, B),
    string.format("HSL   hsl(%d, %d%%, %d%%)", h, s, l),
  }
end

--------------------------------------------------------------------------------
-- The preview pane's facts line
--------------------------------------------------------------------------------

local FACTS_GAP = "   "

--- M.factsText(facts) -> the kind, the details, the time and the marks upper cased and joined.
function M.factsText(facts)
  local parts = {}
  local function add(value)
    if value ~= nil and value ~= "" then parts[#parts + 1] = tostring(value) end
  end
  add(facts.kind)
  for _, d in ipairs(facts.details or {}) do add(d) end
  add(facts.time)
  for _, m in ipairs(facts.marks or {}) do add(m) end
  return table.concat(parts, FACTS_GAP):upper()
end

return M
