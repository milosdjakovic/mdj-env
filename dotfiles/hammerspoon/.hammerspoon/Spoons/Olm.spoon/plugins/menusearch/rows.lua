-- MenuSearch's pure half, what a menu item's row says, its key and its file name, with no hs, so
-- test/menusearch-record.lua records the fixture Olm.app's port is checked against from the code this
-- list runs, docs/DESIGN-APP-MENU-SEARCH.md. init.lua loads it and keeps every name it used.

local M = {}

-- hs decodes AXMenuItemCmdModifiers into a list of modifier names (e.g. { "cmd" }
-- or { "cmd", "shift" }). Turn it plus the command char into the row subtitle's text through
-- Olm's one vocabulary of keys, opts.kbd, which writes every glyph and orders the modifiers, or
-- nil when the item has no keyboard shortcut or no vocabulary was handed in. Both alt/option and
-- ctrl/control spellings are accepted, kbd names both.
function M.shortcut(kbd, char, mods)
  if not char or char == "" then return nil end
  if not kbd then return nil end
  return kbd.text(kbd.binding(char, mods))
end

-- The joined menu path, used only as the raw material an identity is built from below, never
-- as an identity itself, review finding H1. Two different menus can share a leaf title, File
-- and a submenu both offering New for instance, and only the full path tells them apart, so the
-- join is by the unit separator rather than a space or an arrow, a title that happens to
-- contain either never colliding with it.
M.PATH_SEP = "\31"
function M.pathKey(path)
  return table.concat(path, M.PATH_SEP)
end

-- pathKey alone stops being an identity the moment an app's own menu genuinely repeats a full
-- path, which is the everyday case rather than a rare one, review finding H1. Two windows
-- sharing a title, two Finder windows both named Documents, two blank TextEdit documents, both
-- show up as identical leaves under Window. Walking a list in its own order and appending how
-- many times a path and shortcut pair has already been seen turns that collision into two
-- distinct keys, first Documents and second Documents, so a set built from these keys is
-- already a multiset in effect, one entry per real row rather than one per distinct path. The
-- shortcut rides inside the grouping itself, review finding N4, rather than only on the row
-- built from it, since two leaves that share a path but not a shortcut are not really
-- duplicates of one another and grouping them as though they were let an unstable walk order
-- hand one leaf's shortcut to the other's key from one read to the next, reading as changed
-- and back with nothing visibly different. Grouping by path and shortcut together means an
-- occurrence index only ever has to break a tie between leaves that are genuinely
-- interchangeable, identical in every field this file reads, which is the one case H1's own
-- review already found harmless at dispatch. The index is recomputed fresh from a list's own
-- order every time rather than persisted, since order survives the json round trip untouched
-- and a derived value is one less thing that could ever disagree with what produced it. Every
-- caller that needs an identity, the live and fresh comparison, the merge, and a recency
-- touch, reads r.key from this rather than recomputing pathKey on its own.
function M.keyedList(list)
  local seen, out = {}, {}
  for _, r in ipairs(list or {}) do
    local base = M.pathKey(r.path) .. M.PATH_SEP .. (r.shortcut or "")
    seen[base] = (seen[base] or 0) + 1
    out[#out + 1] = { path = r.path, shortcut = r.shortcut, key = base .. "#" .. seen[base] }
  end
  return out
end

-- The leaf title and the parent trail, both derived from a path rather than carried
-- separately, since a path already says both and a second copy is only ever a second place
-- for them to disagree once an app renames a menu.
function M.titleAndParents(path)
  local n = #path
  local parents = {}
  for i = 1, n - 1 do parents[i] = path[i] end
  return path[n], table.concat(parents, " ▸ ")
end

function M.subtitleFor(parents, shortcut)
  if shortcut then
    return (parents ~= "" and (parents .. "   ") or "") .. shortcut
  end
  return parents
end

-- Row descriptors, shared by the picker's own presentation and the launcher's scope, so the
-- two present a menu item identically and cannot drift. r is a keyedList element, path,
-- shortcut and key. item carries key alongside the real path, so a chosen row can touch the
-- right occurrence's own recency slot rather than one every duplicate shares, review finding
-- H1's own second half. iconKey and the plain shortcut and key fields beyond what hs.chooser
-- itself reads ride along on the row table the same harmless way this plugin's own iconKey
-- always has, kept for the live correction to read back later.
function M.buildRow(r, icon, iconKey)
  local title, parents = M.titleAndParents(r.path)
  return {
    title = title,
    subTitle = M.subtitleFor(parents, r.shortcut),
    image = icon,
    iconKey = iconKey,
    item = { path = r.path, key = r.key },
    -- The item's own title is its name and its parents are a declared field beside it, so a
    -- query's pieces never run from the title into a parent, and every parent, each its own
    -- phrase between the triangles, stays searchable. The subtitle shows them already, so
    -- nothing is added to it, lib/chooser/rank.lua.
    filterText = title,
    keywords = parents,
    enabled = true,
    shortcut = r.shortcut,
    key = r.key,
  }
end

-- CFBundleIdentifier is whatever an app's own Info.plist declares under it, reverse DNS by
-- convention and never by enforcement, review finding M2. A slash, or a run of dots that
-- forms a parent directory reference, would otherwise let a hostile or merely broken plist
-- steer a write outside the cache directory entirely. Every character outside the plainly safe
-- set is percent encoded, the identical escape a URL uses, which is reversible, so the sweep
-- below can turn a filename back into the bundle id it names.
function M.encodeBundleId(bundleId)
  return (bundleId:gsub("[^%w%.%-_]", function(c) return string.format("%%%02X", c:byte()) end))
end

function M.decodeBundleId(name)
  return (name:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

return M
