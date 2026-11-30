-- Records test/fixtures/config/toml.json from lib/toml.lua, the cases both TOML readers are held to,
-- the Lua one and Olm.app's OlmConfig/TOML.swift, docs/DESIGN-APP-CONFIG.md. Each case is a text
-- and what the Lua reads from it, every leaf a line in lib/toml.lua's canonical form so a type
-- counts as well as a value, or the line a refused text is refused on. Rerun after a change made on
-- purpose, and read every changed case.
--
-- "$OLM_LUA" test/config-toml-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local toml = assert(loadfile(here .. "../lib/toml.lua"))()

local reads = {
  { "nothing", "" },
  { "comments and blank lines", "# a comment\n\n   # another, indented\n\t\n" },
  { "basic strings and their escapes", [==[
plain = "hello"
tab = "a\tb"
line = "one\ntwo"
quote = "say \"hi\""
slash = "back\\slash"
accent = "caf\u00e9"
face = "\U0001F600"
others = "\b\f\r"
]==] },
  { "a literal string keeps every backslash", [==[
path = 'C:\Users\olm'
pattern = '<\i\c*\s*>'
quoted = 'say "hi"'
]==] },
  { "whole numbers", "zero = 0\nnegative = -5\npositive = +7\nwidth = 1350\nbig = 9007199254740993\n" },
  { "decimals", "show = 0.15\nneg = -1.5\nwhole = 3.0\nsmall = 0.000001\nscale = 0.98\n" },
  { "booleans", "on = true\noff = false\n" },
  { "quoted keys, the chords of the keymap", [==[
"hyper+Q" = "vpn.open"
"hyper+\\" = "apptoggler.ActivityMonitor"
"hyper+`" = "apptoggler.Ghostty"
'meta+e' = false
"" = "empty key"
"with space" = 1
]==] },
  { "bare keys with digits and dashes", "1234 = \"digits\"\na-b = 1\nsnake_case = 2\nCamel = 3\n" },
  { "tables and nested headers", [==[
top = 1

[chooser]
provider = "swift"
rowLimit = 50

[surface]
cornerRadius = 17

[lists.clipboard]
"meta+e" = "deleteSelected"

[x.y.z]
deep = true
]==] },
  { "a parent declared after its child", "[a.b]\nc = 1\n\n[a]\nd = 2\n" },
  { "a quoted header part", "[plugins.\"two words\"]\non = true\n['lit.eral']\nx = 1\n" },
  { "an array across lines with comments and a trailing comma", [==[
runtimes = [
  "node", "deno", # the javascript ones
  "python",

  # a comment on its own line
  "ruby",
]
]==] },
  { "nested and mixed arrays", "grid = [[1, 2], [3, 4]]\nmixed = [1, \"two\", 3.5, true, []]\nempty = []\n" },
  { "inline tables", [==[
shortcut = { mods = ["cmd", "alt", "ctrl", "shift"], key = "c" }
placement = { width = 2400, height = 1350, padding = { x = 40, y = 20 } }
none = {}
]==] },
  { "an array of tables", [==[
[[profiles]]
name = "Desk"
command = "displayplacer \"id:s1111 res:2560x1440\""

[[profiles]]
name = "Laptop"
command = "displayplacer \"id:ABC\""
]==] },
  { "a table under the latest of an array of tables", [==[
[[fruit]]
name = "apple"
[fruit.colour]
skin = "red"

[[fruit]]
name = "pear"
[fruit.colour]
skin = "green"
]==] },
  { "an array of tables under a table", "[toggles]\nkind = \"apps\"\n[[toggles.apps]]\napp = \"Ghostty\"\nstyle = \"popup\"\n[[toggles.apps]]\napp = \"Rex\"\n" },
  { "an array of inline tables", "apps = [\n  { app = \"Ghostty\", style = \"popup\" },\n  { app = \"Herdr\", style = \"popup\" },\n]\n" },
  { "windows line endings", "a = 1\r\n[b]\r\nc = \"x\" # note\r\n" },
  { "characters beyond ascii", "name = \"Café ▸ Menü\"\n\"ключ\" = \"значение\"\n" },
  { "spaces and tabs around the equals sign", "a=1\nb   =   2\n\tc\t=\t3\n" },
  { "a comment after a header and a value", "[s] # the section\nk = \"v\" # the value\n" },
  { "a key named like a value", "true = 1\nfalse = 2\ninf = 3\n" },
  { "no line end after the last value", "a = 1" },
  { "a string holding a hash", "tag = \"#olm\" # and a comment\n" },
}

local refusals = {
  { "a key set twice", "a = 1\nb = 2\na = 3\n" },
  { "a table declared twice", "[a]\nx = 1\n[b]\n[a]\n" },
  { "a dotted key", "ok = 1\na.b = 1\n" },
  { "a dotted key in an inline table", "t = { a.b = 1 }\n" },
  { "a multi line basic string", "a = 1\nb = \"\"\"\ntext\n\"\"\"\n" },
  { "a multi line literal string", "b = '''\ntext\n'''\n" },
  { "a date", "when = 2026-11-29\n" },
  { "a leading zero", "n = 012\n" },
  { "an underscore in a number", "n = 1_000\n" },
  { "an exponent", "n = 1e6\n" },
  { "inf", "n = inf\n" },
  { "nan", "\nn = nan\n" },
  { "a string that never ends", "a = 1\nb = \"open\n" },
  { "a value missing", "a =\n" },
  { "a value missing before a comment", "a = # nothing\n" },
  { "something after a value", "a = 1 2\n" },
  { "something after a header", "[a] b = 1\n" },
  { "an inline table across lines", "t = { a = 1,\n b = 2 }\n" },
  { "a trailing comma in an inline table", "t = { a = 1, }\n" },
  { "a key twice in an inline table", "t = { a = 1, a = 2 }\n" },
  { "an escape TOML does not have", "a = \"\\q\"\n" },
  { "a short unicode escape", "a = \"\\u12\"\n" },
  { "a header under a value", "a = 1\n[a.b]\n" },
  { "an array of tables over a plain array", "x = [1]\n[[x]]\n" },
  { "a header into an inline table", "a = { b = 1 }\n[a.c]\n" },
  { "a table header over an array of tables", "[[a]]\n[a]\n" },
  { "a line that is no key", "a = 1\n= 2\n" },
  { "a key with no equals sign", "a = 1\nname \"x\"\n" },
  { "an array that never ends", "a = [\n  1,\n  2\n" },
  { "two values in an array with no comma", "a = [1 2]\n" },
  { "a header that does not close", "[a\nb = 1\n" },
  { "a control character in a string", "a = \"x\1y\"\n" },
  { "true run into a word", "a = trueish\n" },
}

local cases = {}
for _, r in ipairs(reads) do
  local ok, value = pcall(toml.parse, r[2], "case")
  assert(ok, r[1] .. " was refused, " .. tostring(value))
  cases[#cases + 1] = { name = r[1], text = r[2], expect = { canonical = toml.canonical(value) } }
end
for _, r in ipairs(refusals) do
  local ok, why = pcall(toml.parse, r[2], "case")
  assert(not ok, r[1] .. " was read")
  local line = tonumber(tostring(why):match("^case, line (%d+), "))
  assert(line, r[1] .. " was refused without a line, " .. tostring(why))
  cases[#cases + 1] = { name = r[1], text = r[2], expect = { refusedOnLine = line, why = tostring(why):match("^case, line %d+, (.*)$") } }
end

-- A JSON string, every control character escaped and the rest written as it is.
local function encode(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    local named = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
    return named[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local lines = {}
for i, c in ipairs(cases) do
  -- One case a line, its fields in a fixed order, so a changed case is one changed line.
  local parts = { '"name": ' .. encode(c.name), '"text": ' .. encode(c.text) }
  if c.expect.canonical then
    parts[#parts + 1] = '"expect": { "canonical": ' .. encode(c.expect.canonical) .. ' }'
  else
    parts[#parts + 1] = '"expect": { "refusedOnLine": ' .. c.expect.refusedOnLine .. ', "why": ' .. encode(c.expect.why) .. ' }'
  end
  lines[i] = "    { " .. table.concat(parts, ", ") .. " }"
end
local out = '{\n  "kind": "config.toml",\n  "about": "The TOML subset of Olm\'s config, docs/DESIGN-APP-CONFIG.md, recorded from lib/toml.lua by test/config-toml-record.lua. A case is read to every leaf a line in the canonical form, or refused on a line. The why is the Lua reader\'s words and is not compared.",\n  "cases": [\n' ..
  table.concat(lines, ",\n") .. '\n  ]\n}\n'
os.execute('mkdir -p "' .. here .. 'fixtures/config"')
local f = assert(io.open(here .. "fixtures/config/toml.json", "wb"))
f:write(out)
f:close()
print("config.toml, recorded " .. #cases .. " case(s)")
