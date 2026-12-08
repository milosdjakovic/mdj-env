-- Records test/fixtures/settings/model.json from lib/settings.lua's pure half, the sections, the fixed
-- declarations, the old keys moved into the store, every check and a plugin's manifest settings read
-- into declarations, step 8.4a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-SETTINGS.md under 8.4.
-- Each case is plain values in and what the Lua answered out, wrapped as { value } or { none = true }.
-- Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/settings-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../lib/settings.lua"))()
local calls = assert(loadfile(here .. "settings-calls.lua"))()

-- The answer is worked out on a copy, since the store and a plugin's settings change the tables
-- they are handed, and the case keeps the input as it was given.
local function deep(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deep(x) end
  return out
end
local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = deep(input), expect = calls.answer(M, kind, deep(input)) }
end

add("declared", "the sections and the fixed declarations", {})

add("legacy", "the chooser", { key = "olmChooser", old = "swift" })
add("legacy", "the theme", { key = "olmTheme", old = "aura" })
add("legacy", "the highlight", { key = "olmGlassHighlight", old = "accent" })
add("legacy", "the placement's table", { key = "overlayDisplayPolicy", old = { mode = "cursor" } })
add("legacy", "the placement as words", { key = "overlayDisplayPolicy", old = "cursor" })
add("legacy", "the plugins switched off", { key = "Olm.disabledPlugins", old = { "vpn", "emoji" } })
add("legacy", "a key never moved", { key = "somethingElse", old = 1 })

-- Choices, by the fixed declarations.
add("check", "placement, a choice", { id = "placement", value = "cursor" })
add("check", "placement, not a choice", { id = "placement", value = "elsewhere" })
add("check", "placement, a number", { id = "placement", value = 3 })
add("check", "placement, nothing", { id = "placement" })
add("check", "chooser, no choices declared", { id = "chooser", value = "anything" })
add("check", "chooser, not words", { id = "chooser", value = true })
add("check", "a leader's key", { id = "leader.hyper.key", value = "rightCommand" })
add("check", "a leader's key, none", { id = "leader.meta.key", value = "none" })
add("check", "a leader's key, a letter", { id = "leader.super.key", value = "a" })
add("check", "a leader sends", { id = "leader.hyper.sends", value = "mods" })
add("check", "a leader sends, nothing known", { id = "leader.hyper.sends", value = "kanata" })

-- Numbers.
add("check", "rows, in range", { id = "rowLimit", value = 50 })
add("check", "rows, the least", { id = "rowLimit", value = 10 })
add("check", "rows, the most", { id = "rowLimit", value = 500 })
add("check", "rows, below", { id = "rowLimit", value = 9 })
add("check", "rows, above", { id = "rowLimit", value = 501 })
add("check", "rows, words", { id = "rowLimit", value = "50" })
add("check", "rows, on", { id = "rowLimit", value = true })
add("check", "rows, nothing", { id = "rowLimit" })
add("check", "a fraction in range", { id = "motion.scale", value = 0.9 })
add("check", "a fraction below", { id = "motion.scale", value = 0.5 })
add("check", "border, a half", { id = "borderWidth", value = 1.5 })

-- Fonts and switches.
add("check", "a font", { id = "font.ui", value = "SF Pro" })
add("check", "a font, empty", { id = "font.ui", value = "" })
add("check", "a font, a number", { id = "font.mono", value = 12 })
add("check", "a sheet, on", { id = "leader.hyper.sheet", value = true })
add("check", "a sheet, off", { id = "leader.meta.sheet", value = false })
add("check", "a sheet, words", { id = "leader.meta.sheet", value = "on" })
add("check", "a checkbox", { decl = { kind = "checkbox" }, value = false })
add("check", "a checkbox, a number", { decl = { kind = "checkbox" }, value = 1 })

-- Keys.
add("check", "keys, empty", { id = "keys", value = {} })
add("check", "keys, one chord", { id = "keys", value = { ["apptoggler.Safari"] = "hyper+S" } })
add("check", "keys, none", { id = "keys", value = { ["vpn.open"] = false } })
add("check", "keys, chord and none", { id = "keys", value = { ["vpn.open"] = false, ["emoji.open"] = "hyper+E" } })
add("check", "keys, no dot in the action", { id = "keys", value = { vpn = "hyper+V" } })
add("check", "keys, a key with no plus", { id = "keys", value = { ["vpn.open"] = "V" } })
add("check", "keys, on", { id = "keys", value = { ["vpn.open"] = true } })
add("check", "keys, words", { id = "keys", value = "hyper+V" })
add("check", "keys, a list", { id = "keys", value = { "hyper+V" } })

-- Lists.
add("check", "plugins off, empty", { id = "plugins.off", value = {} })
add("check", "plugins off, names", { id = "plugins.off", value = { "vpn", "emoji" } })
add("check", "plugins off, a number among them", { id = "plugins.off", value = { "vpn", 3 } })
add("check", "plugins off, words", { id = "plugins.off", value = "vpn" })
add("check", "plugins off, a table of names", { id = "plugins.off", value = { vpn = true } })
add("check", "picks", { decl = { kind = "picks" }, value = { "Safari", "Copy Link" } })
add("check", "picks, a table", { decl = { kind = "picks" }, value = { { name = "Safari" } } })

-- Text.
local text = { kind = "text", maxLength = 10 }
add("check", "text", { decl = text, value = "hello" })
add("check", "text, at its length", { decl = text, value = "0123456789" })
add("check", "text, past its length", { decl = text, value = "0123456789a" })
add("check", "text, a line break", { decl = text, value = "a\nb" })
add("check", "text, a return", { decl = text, value = "a\rb" })
add("check", "text of lines, a line break", { decl = { kind = "text", lines = 4 }, value = "a\nb" })
add("check", "text, a number", { decl = text, value = 3 })
add("check", "text, no length", { decl = { kind = "text" }, value = string.rep("x", 400) })

-- Handlers and an unknown kind.
add("check", "a handler", { decl = { kind = "handler", scheme = "https" }, value = "com.apple.Safari" })
add("check", "an unknown kind", { decl = { kind = "colour" }, value = "red" })
add("check", "no kind", { decl = {}, value = "red" })

-- Applications.
local apps = { kind = "apps" }
add("check", "apps, empty", { decl = apps, value = {} })
add("check", "apps, a mode", { decl = apps, value = { ["com.apple.Safari"] = { mode = "hides" } } })
add("check", "apps, cycle", { decl = apps, value = { ["com.apple.Safari"] = { mode = "cycle" } } })
add("check", "apps, a mode unknown", { decl = apps, value = { ["com.apple.Safari"] = { mode = "toggle" } } })
add("check", "apps, added from outside", { decl = apps, value = { ["com.example.Tool"] = { name = "Tool", path = "/Applications/Tool.app" } } })
add("check", "apps, a name that is a number", { decl = apps, value = { ["com.example.Tool"] = { name = 3 } } })
add("check", "apps, a path that is on", { decl = apps, value = { ["com.example.Tool"] = { path = true } } })
add("check", "apps, an entry that is words", { decl = apps, value = { ["com.example.Tool"] = "hides" } })
add("check", "apps, a list", { decl = apps, value = { { mode = "hides" } } })
add("check", "apps, words", { decl = apps, value = "Safari" })
add("check", "apps, a key", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = 1, leader = "hyper", mods = { "shift" } } } } })
add("check", "apps, a key with no leader", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = 1 } } } })
add("check", "apps, a key with code zero", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "a", code = 0 } } } })
add("check", "apps, a key with no name", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "", code = 1 } } } })
add("check", "apps, a key with no code", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s" } } } })
add("check", "apps, a key with a fractional code", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = 1.5 } } } })
add("check", "apps, a key below zero", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = -1 } } } })
add("check", "apps, a key with fn", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = 1, mods = { "fn" } } } } })
add("check", "apps, a key whose leader is a number", { decl = apps, value = { ["com.apple.Safari"] = { key = { key = "s", code = 1, leader = 2 } } } })
add("check", "apps, a key that is words", { decl = apps, value = { ["com.apple.Safari"] = { key = "hyper+S" } } })
add("check", "apps, a place", { decl = apps, value = { ["com.apple.Safari"] = { place = { display = "active", center = true } } } })
add("check", "apps, a place on no display", { decl = apps, value = { ["com.apple.Safari"] = { place = { display = "left" } } } })

-- Places, the Applications page's own place of one application.
add("checkPlace", "nothing set", { place = {} })
add("checkPlace", "words", { place = "center" })
add("checkPlace", "each display", { place = { display = "was" } })
add("checkPlace", "the active display", { place = { display = "active" } })
add("checkPlace", "the pointer's display", { place = { display = "pointer" } })
add("checkPlace", "a display unknown", { place = { display = "builtin" } })
add("checkPlace", "center as words", { place = { center = "yes" } })
add("checkPlace", "a size in points", { place = { size = { unit = "points", width = 800, height = 600 } } })
add("checkPlace", "a size in percent", { place = { size = { unit = "percent", width = 80, height = 90, minWidth = 400, maxHeight = 1200 } } })
add("checkPlace", "a size over all", { place = { size = { unit = "percent", width = 101, height = 90 } } })
add("checkPlace", "a size with no unit", { place = { size = { width = 800, height = 600 } } })
add("checkPlace", "a size with no height", { place = { size = { unit = "points", width = 800 } } })
add("checkPlace", "a size of nothing", { place = { size = { unit = "points", width = 0, height = 600 } } })
add("checkPlace", "a least that is words", { place = { size = { unit = "points", width = 800, height = 600, minWidth = "a" } } })
add("checkPlace", "a size that is words", { place = { size = "large" } })
add("checkPlace", "a padding", { place = { padding = { x = 10, y = 0 } } })
add("checkPlace", "a padding below nothing", { place = { padding = { x = -1 } } })
add("checkPlace", "a padding that is words", { place = { padding = { y = "a" } } })
add("checkPlace", "a padding that is a number", { place = { padding = 4 } })

-- The window manager's named sizes.
local sizes = { kind = "sizes" }
local small = { id = "small", name = "Small", width = 700, height = 800, unit = "points", anchor = "center", display = "current" }
local function with(fields)
  local out = {}
  for k, v in pairs(small) do out[k] = v end
  for k, v in pairs(fields) do out[k] = v end
  return out
end
add("check", "sizes, empty", { decl = sizes, value = {} })
add("check", "sizes, the shipped two", { decl = sizes, value = { small,
  { id = "recording", name = "Recording", width = 2400, height = 1350, unit = "points", anchor = "center", display = "external" } } })
add("check", "sizes, a percent", { decl = sizes, value = { with({ unit = "percent", width = 50, height = 100, anchor = "left", display = "pointer" }) } })
add("check", "sizes, a percent over all", { decl = sizes, value = { with({ unit = "percent", width = 50, height = 101 }) } })
add("check", "sizes, an id with a capital first", { decl = sizes, value = { with({ id = "Small" }) } })
add("check", "sizes, an id with a dash", { decl = sizes, value = { with({ id = "half-left" }) } })
add("check", "sizes, an id with digits", { decl = sizes, value = { with({ id = "size2" }) } })
add("check", "sizes, no id", { decl = sizes, value = { with({ id = 3 }) } })
add("check", "sizes, twice", { decl = sizes, value = { small, small } })
add("check", "sizes, no name", { decl = sizes, value = { with({ name = "" }) } })
add("check", "sizes, no width", { decl = sizes, value = { with({ width = 0 }) } })
add("check", "sizes, a height in words", { decl = sizes, value = { with({ height = "tall" }) } })
add("check", "sizes, a unit unknown", { decl = sizes, value = { with({ unit = "pixels" }) } })
add("check", "sizes, an anchor unknown", { decl = sizes, value = { with({ anchor = "middle" }) } })
add("check", "sizes, a display unknown", { decl = sizes, value = { with({ display = "left" }) } })
add("check", "sizes, an entry that is words", { decl = sizes, value = { "small" } })
add("check", "sizes, words", { decl = sizes, value = "small" })

-- A plugin's manifest settings, the three manifests that declare any, then specs that cannot be read.
local function manifest(dir)
  return assert(loadfile(here .. "../plugins/" .. dir .. "/manifest.lua"))()
end
for _, p in ipairs({ { "apptoggler", "apptoggler" }, { "displayprofiles", "displayProfiles" }, { "windowmanager", "windowmanager" } }) do
  add("fromManifest", p[1] .. "'s own", { identity = p[2], specs = manifest(p[1]).settings })
end

local good = { key = "delay", at = { "delay" }, title = "Delay", kind = "number", min = 0, max = 5, step = 0.5, unit = "seconds", shipped = 1 }
local function spec(fields)
  local out = {}
  for k, v in pairs(good) do out[k] = v end
  for k, v in pairs(fields) do
    if v == "nil" then out[k] = nil else out[k] = v end
  end
  return out
end
add("fromManifest", "none", { identity = "demo" })
add("fromManifest", "not a list", { identity = "demo", specs = "delay" })
add("fromManifest", "empty", { identity = "demo", specs = {} })
add("fromManifest", "a number", { identity = "demo", specs = { good } })
add("fromManifest", "a section of the window", { identity = "demo", specs = { spec({ section = "behaviour" }) } })
add("fromManifest", "a section unknown", { identity = "demo", specs = { spec({ section = "elsewhere" }) } })
add("fromManifest", "not a table", { identity = "demo", specs = { "delay" } })
add("fromManifest", "no key", { identity = "demo", specs = { spec({ key = "nil" }) } })
add("fromManifest", "a key with a dot", { identity = "demo", specs = { spec({ key = "a.b" }) } })
add("fromManifest", "a key twice", { identity = "demo", specs = { good, good } })
add("fromManifest", "no at", { identity = "demo", specs = { spec({ at = "nil" }) } })
add("fromManifest", "an empty at", { identity = "demo", specs = { spec({ at = {} }) } })
add("fromManifest", "an at of a number", { identity = "demo", specs = { spec({ at = { 3 } }) } })
add("fromManifest", "an at of empty words", { identity = "demo", specs = { spec({ at = { "a", "" } }) } })
add("fromManifest", "a deep at", { identity = "demo", specs = { spec({ at = { "a", "b", "c" } }) } })
add("fromManifest", "no title", { identity = "demo", specs = { spec({ title = "" }) } })
add("fromManifest", "an unknown kind", { identity = "demo", specs = { spec({ kind = "colour" }) } })
add("fromManifest", "the font kind", { identity = "demo", specs = { spec({ kind = "font" }) } })
add("fromManifest", "a number with no range", { identity = "demo", specs = { spec({ max = 0 }) } })
add("fromManifest", "a number with no step", { identity = "demo", specs = { spec({ step = 0 }) } })
add("fromManifest", "a number with no min", { identity = "demo", specs = { spec({ min = "nil" }) } })
add("fromManifest", "a switch", { identity = "demo", specs = { { key = "on", at = { "on" }, title = "On", kind = "switch", shipped = true } } })
add("fromManifest", "a checkbox with detail and keywords", { identity = "demo", specs = { { key = "on", at = { "on" }, title = "On",
  kind = "checkbox", shipped = false, detail = "A line.", keywords = { "a", "b" } } } })
add("fromManifest", "a detail that is a number", { identity = "demo", specs = { spec({ detail = 3 }) } })
local choice = { key = "mode", at = { "mode" }, title = "Mode", kind = "choice", shipped = "a",
  choices = { { value = "a", title = "A" }, { value = "b", title = "B" } } }
add("fromManifest", "a choice", { identity = "demo", specs = { choice } })
add("fromManifest", "a choice shipping none of its own", { identity = "demo", specs = { { key = "mode", at = { "mode" }, title = "Mode",
  kind = "choice", shipped = "c", choices = choice.choices } } })
add("fromManifest", "a choice of one", { identity = "demo", specs = { { key = "mode", at = { "mode" }, title = "Mode",
  kind = "choice", shipped = "a", choices = { { value = "a", title = "A" } } } } })
add("fromManifest", "a choice with no title", { identity = "demo", specs = { { key = "mode", at = { "mode" }, title = "Mode",
  kind = "choice", shipped = "a", choices = { { value = "a", title = "A" }, { value = "b" } } } } })
add("fromManifest", "a choice with no list", { identity = "demo", specs = { { key = "mode", at = { "mode" }, title = "Mode",
  kind = "choice", shipped = "a" } } })
add("fromManifest", "a text", { identity = "demo", specs = { { key = "note", at = { "note" }, title = "Note", kind = "text",
  shipped = "", placeholder = "Words", maxLength = 80, lines = 4 } } })
add("fromManifest", "a text with a length of nothing", { identity = "demo", specs = { { key = "note", at = { "note" }, title = "Note",
  kind = "text", maxLength = 0 } } })
add("fromManifest", "a text of one line", { identity = "demo", specs = { { key = "note", at = { "note" }, title = "Note",
  kind = "text", lines = 1 } } })
add("fromManifest", "a text of too many lines", { identity = "demo", specs = { { key = "note", at = { "note" }, title = "Note",
  kind = "text", lines = 21 } } })
add("fromManifest", "lines on a number", { identity = "demo", specs = { spec({ lines = 4 }) } })
add("fromManifest", "a placeholder that is a number", { identity = "demo", specs = { { key = "note", at = { "note" }, title = "Note",
  kind = "text", placeholder = 3 } } })
add("fromManifest", "apps with a section", { identity = "demo", specs = { { key = "apps", at = { "apps" }, section = "applications",
  title = "Apps", kind = "apps", shipped = {}, extra = "catalog", liveWhen = "appCatalog" } } })
add("fromManifest", "apps with no section", { identity = "demo", specs = { { key = "apps", at = { "apps" }, title = "Apps", kind = "apps" } } })
add("fromManifest", "sizes with no section", { identity = "demo", specs = { { key = "sizes", at = { "sizes" }, title = "Sizes", kind = "sizes" } } })
add("fromManifest", "an extra and a liveWhen that are numbers", { identity = "demo", specs = { spec({ extra = 3, liveWhen = 4 }) } })
add("fromManifest", "an onChange", { identity = "demo", specs = { spec({ onChange = "settingChanged" }) } })
add("fromManifest", "an onChange of nothing", { identity = "demo", specs = { spec({ onChange = "" }) } })
add("fromManifest", "an onChange that is a number", { identity = "demo", specs = { spec({ onChange = 3 }) } })
add("fromManifest", "a handler", { identity = "demo", specs = { { key = "browser", title = "Default browser", kind = "handler", scheme = "https" } } })
add("fromManifest", "a handler with a section", { identity = "demo", specs = { { key = "browser", section = "general", title = "Default browser",
  kind = "handler", scheme = "https", at = { "ignored" } } } })
add("fromManifest", "a handler with no scheme", { identity = "demo", specs = { { key = "browser", title = "Default browser", kind = "handler" } } })
add("fromManifest", "a handler with a scheme of a digit first", { identity = "demo", specs = { { key = "browser", title = "Default browser",
  kind = "handler", scheme = "3d" } } })
add("fromManifest", "picks", { identity = "demo", specs = { { key = "shown", at = { "shown" }, title = "Shown", kind = "picks",
  source = "browsers", fixed = { "Copy Link" }, shipped = {} } } })
add("fromManifest", "picks with no fixed", { identity = "demo", specs = { { key = "shown", at = { "shown" }, title = "Shown", kind = "picks",
  source = "browsers" } } })
add("fromManifest", "picks with no source", { identity = "demo", specs = { { key = "shown", at = { "shown" }, title = "Shown", kind = "picks" } } })
add("fromManifest", "picks whose fixed is words", { identity = "demo", specs = { { key = "shown", at = { "shown" }, title = "Shown", kind = "picks",
  source = "browsers", fixed = "Copy Link" } } })
add("fromManifest", "one bad among good", { identity = "demo", specs = { good, spec({ key = "other", kind = "colour" }),
  spec({ key = "third", title = "Third" }) } })
add("fromManifest", "a table shipped is a copy", { identity = "demo", specs = { { key = "list", at = { "list" }, title = "List",
  kind = "picks", source = "browsers", shipped = { "Safari" } } } })

-- An instance over a store, step by step, the answers in order, the lines said and what was saved.
local fixed = M.DECLARED
add("instance", "nothing saved, the shipped defaults", { steps = {
  { op = "value", id = "rowLimit" }, { op = "value", id = "placement" }, { op = "default", id = "keys" },
  { op = "value", id = "keys" }, { op = "saved", id = "rowLimit" }, { op = "value", id = "nothing" },
  { op = "applies", id = "placement" }, { op = "applies", id = "rowLimit" }, { op = "applies", id = "nothing" } } })
add("instance", "a default read from the file", { steps = {
  { op = "defaults", name = "policy", root = { chooserRowLimit = 80, surface = { cornerRadius = 12 }, chord = {} } },
  { op = "default", id = "rowLimit" }, { op = "default", id = "cornerRadius" }, { op = "default", id = "cheatSheetDelay" },
  { op = "default", id = "spacing.outer" }, { op = "value", id = "rowLimit" } } })
add("instance", "a default from the shipped table", { steps = {
  { op = "defaults", name = "typography", root = { fonts = {}, sizes = { body = 15 } },
    shipped = { fonts = { ui = "SF Pro", mono = "SF Mono" }, sizes = { title = 20, body = 14 } } },
  { op = "default", id = "font.ui" }, { op = "default", id = "size.body" }, { op = "default", id = "size.title" },
  { op = "default", id = "size.code" } } })
add("instance", "a saved value wins", { saved = { rowLimit = 120, ["placement"] = "activeWindow" }, steps = {
  { op = "value", id = "rowLimit" }, { op = "saved", id = "rowLimit" }, { op = "value", id = "placement" } } })
add("instance", "a saved value refused is said once", { saved = { rowLimit = 5000, ["placement"] = "left" }, steps = {
  { op = "value", id = "rowLimit" }, { op = "value", id = "rowLimit" }, { op = "saved", id = "rowLimit" },
  { op = "value", id = "placement" } } })
add("instance", "a change saved, a default not saved, a reset", { steps = {
  { op = "defaults", name = "policy", root = { chooserRowLimit = 80 } },
  { op = "change", id = "rowLimit", value = 120 }, { op = "values" },
  { op = "change", id = "rowLimit", value = 80 }, { op = "values" },
  { op = "change", id = "placement", value = "activeWindow" }, { op = "reset", id = "placement" }, { op = "values" } } })
add("instance", "a change refused", { steps = {
  { op = "change", id = "rowLimit", value = 1 }, { op = "change", id = "placement", value = "left" },
  { op = "change", id = "nothing", value = 1 }, { op = "change", id = "plugins.off", value = { "vpn" } }, { op = "values" } } })
add("instance", "a locked setting refused", { steps = {
  { op = "declare", id = "leader.hyper.key", fields = { locked = "set in keymap.toml", default = "capsLock" } },
  { op = "change", id = "leader.hyper.key", value = "f18" }, { op = "value", id = "leader.hyper.key" } } })
add("instance", "an absent setting refused and not shared", { declared = { fixed[4], fixed[5] }, steps = {
  { op = "declare", id = "theme", fields = { absent = true, choices = { { value = "default", title = "default" } } } },
  { op = "declare", id = "highlight", fields = { choices = { { value = "wash", title = "Wash" }, { value = "accent", title = "Accent" } }, default = "wash" } },
  { op = "change", id = "theme", value = "default" }, { op = "change", id = "highlight", value = "accent" },
  { op = "share" } } })
add("instance", "a declaration added and its default", { declared = {}, steps = {
  { op = "declare", id = "demo", fields = { section = "general", title = "Demo", kind = "switch", applies = "live", default = true } },
  { op = "value", id = "demo" }, { op = "change", id = "demo", value = false }, { op = "values" },
  { op = "change", id = "demo", value = true }, { op = "values" }, { op = "share" } } })
add("instance", "plugin switches, kept in one list", { declared = { fixed[#fixed - 1] }, saved = { ["plugins.off"] = { "vpn" } }, steps = {
  { op = "declare", id = "plugin.vpn", fields = { section = "plugins", kind = "switch", applies = "reload", title = "VPN",
    detail = "Connect the VPN.", keywords = { "vpn", "plugin", "enable", "disable" }, member = { list = "plugins.off", name = "vpn" },
    shortcuts = { { action = "vpn.open", title = "Open", chord = "hyper+p" } } } },
  { op = "declare", id = "plugin.emoji", fields = { section = "plugins", kind = "switch", applies = "reload", title = "Emoji",
    keywords = { "emoji" }, member = { list = "plugins.off", name = "emoji" }, locked = "set in plugins.toml" } },
  { op = "share" },
  { op = "change", id = "plugin.vpn", value = true }, { op = "values" },
  { op = "change", id = "plugin.emoji", value = false },
  { op = "declare", id = "plugin.emoji", fields = { locked = false } },
  { op = "change", id = "plugin.emoji", value = false }, { op = "values" },
  { op = "change", id = "plugin.vpn", value = false }, { op = "values" },
  { op = "change", id = "plugin.vpn", value = "off" }, { op = "reset", id = "plugin.vpn" }, { op = "values" } } })
add("instance", "a plugin's settings over its data", { declared = {}, saved = { ["windowmanager.gap"] = 8 }, steps = {
  { op = "plugin", identity = "windowmanager", specs = manifest("windowmanager").settings, data = { settings = { windowSizing = { movePixels = 30 } } } },
  { op = "value", id = "windowmanager.gap" }, { op = "default", id = "windowmanager.gap" },
  { op = "default", id = "windowmanager.movePixels" }, { op = "default", id = "windowmanager.sizes" },
  { op = "applies", id = "windowmanager.gap" } } })
add("instance", "a plugin setting live while its switch is on", { declared = {}, on = { "appCatalog" }, steps = {
  { op = "plugin", identity = "apptoggler", specs = manifest("apptoggler").settings, data = {} },
  { op = "applies", id = "apptoggler.apps" }, { op = "applies", id = "apptoggler.mode" }, { op = "share" } } })
add("instance", "a plugin setting on reload while its switch is off", { declared = {}, steps = {
  { op = "plugin", identity = "apptoggler", specs = manifest("apptoggler").settings, data = { mode = "hides" } },
  { op = "applies", id = "apptoggler.apps" }, { op = "default", id = "apptoggler.mode" } } })
add("instance", "a plugin's own page", { declared = {}, steps = {
  { op = "plugin", identity = "displayProfiles", specs = manifest("displayprofiles").settings, data = { settleDelay = 2 } },
  { op = "share" } } })
add("instance", "the share of every fixed declaration", { steps = { { op = "share" } } })
add("instance", "a hidden list refused", { steps = { { op = "change", id = "abilities.off", value = {} } } })

-- Every plugin's manifest, its about and its settings, which the app's own catalog of its plugins,
-- OlmSettingsModel's CorePlugins, is held to while both exist.
do
  local manifests = {}
  local dirs = {}
  for dir in io.popen('ls "' .. here .. '../plugins"'):lines() do dirs[#dirs + 1] = dir end
  table.sort(dirs)
  for _, dir in ipairs(dirs) do
    local f = loadfile(here .. "../plugins/" .. dir .. "/manifest.lua")
    if f then
      local m = f()
      manifests[#manifests + 1] = { identity = m.name or dir, about = m.about or {}, settings = m.settings }
    end
  end
  add("catalog", "every plugin's manifest", { manifests = manifests })
end

local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
    return string.format("%.17g", v)
  end
  if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
  if #v > 0 or next(v) == nil then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = encode(x) end
    return "[" .. table.concat(parts, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ": " .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "settings.model",\n  "about": "Olm Settings pure half, the sections, the fixed declarations, the old keys moved into the store, every check and a plugin\'s manifest settings read into declarations, recorded from lib/settings.lua by test/settings-record.lua, step 8.4a of docs/PLAN-STANDALONE.md.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/settings"')
local f = assert(io.open(here .. "fixtures/settings/model.json", "wb"))
f:write(doc)
f:close()
print("settings, recorded " .. #cases .. " case(s)")
