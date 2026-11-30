-- A reader for the subset of TOML Olm's config is written in, docs/DESIGN-APP-CONFIG.md, and the
-- Lua twin of Olm.app's OlmConfig/TOML.swift. The two are held to the same cases,
-- test/fixtures/config/toml.json, so a file reads the same on both sides.
--
-- The subset is comments, [table] and [a.b] headers, [[array.of.tables]], bare and quoted keys,
-- basic and literal strings on one line, whole numbers, decimals, true and false, arrays across
-- lines with comments and a trailing comma, and inline tables on one line. Left out until something
-- needs it: dotted keys before an equals sign, multi line strings, dates and times, numbers with
-- underscores, an exponent, a base prefix, inf or nan. Anything outside the subset is refused with
-- the file and the line, never guessed at.
--
-- Pure Lua with no hs, so it loads in plain Lua. parse takes the text, read takes a path.

local M = {}

local function lineAt(text, pos)
  local n = 1
  for _ in text:sub(1, pos - 1):gmatch("\n") do n = n + 1 end
  return n
end

--- M.parse(text, label) -> table, or raises "label, line N, why".
--- An array is a Lua sequence and a table a Lua table, so an empty one reads as {} either way.
function M.parse(text, label)
  label = label or "toml"
  text = text or ""
  local pos = 1
  local len = #text

  local function fail(why, at)
    error(label .. ", line " .. lineAt(text, at or pos) .. ", " .. why, 0)
  end

  local function peek(n) return text:sub(pos, pos + (n or 1) - 1) end

  local function skipSpace()
    while true do
      local c = text:sub(pos, pos)
      if c == " " or c == "\t" then pos = pos + 1 else return end
    end
  end

  local function skipComment()
    if text:sub(pos, pos) == "#" then
      while pos <= len do
        local c = text:sub(pos, pos)
        if c == "\n" then return end
        if c == "\r" and text:sub(pos + 1, pos + 1) == "\n" then return end
        local b = c:byte()
        if b < 32 and c ~= "\t" then fail("a control character in a comment") end
        pos = pos + 1
      end
    end
  end

  -- Spaces, comments and line ends, inside an array.
  local function skipBlank()
    while pos <= len do
      skipSpace()
      skipComment()
      local c = text:sub(pos, pos)
      if c == "\n" then
        pos = pos + 1
      elseif c == "\r" and text:sub(pos + 1, pos + 1) == "\n" then
        pos = pos + 2
      else
        return
      end
    end
  end

  -- The end of a line after a value or a header, spaces and a comment allowed.
  local function endOfLine(what)
    skipSpace()
    skipComment()
    local c = text:sub(pos, pos)
    if pos > len then return end
    if c == "\n" then pos = pos + 1; return end
    if c == "\r" and text:sub(pos + 1, pos + 1) == "\n" then pos = pos + 2; return end
    fail("something after " .. what .. " on the same line")
  end

  local function utf8char(code, at)
    if code > 0x10FFFF or (code >= 0xD800 and code <= 0xDFFF) then fail("an escape that is no character", at) end
    return utf8.char(code)
  end

  local function basicString()
    local start = pos
    if peek(3) == '"""' then fail("a multi line string, which the subset leaves out") end
    pos = pos + 1
    local out = {}
    while true do
      if pos > len then fail("a string that never ends", start) end
      local c = text:sub(pos, pos)
      if c == '"' then pos = pos + 1; break end
      if c == "\n" or c == "\r" then fail("a string that never ends on its line", start) end
      if c == "\\" then
        local e = text:sub(pos + 1, pos + 1)
        local simple = { b = "\b", t = "\t", n = "\n", f = "\f", r = "\r", ['"'] = '"', ["\\"] = "\\" }
        if simple[e] then
          out[#out + 1] = simple[e]
          pos = pos + 2
        elseif e == "u" or e == "U" then
          local width = e == "u" and 4 or 8
          local hex = text:sub(pos + 2, pos + 1 + width)
          if #hex ~= width or not hex:match("^%x+$") then fail("an escape \\" .. e .. " without " .. width .. " hex digits") end
          out[#out + 1] = utf8char(tonumber(hex, 16), pos)
          pos = pos + 2 + width
        else
          fail("the escape \\" .. e .. ", which TOML does not have")
        end
      else
        local b = c:byte()
        if (b < 32 and c ~= "\t") or b == 127 then fail("a control character in a string") end
        out[#out + 1] = c
        pos = pos + 1
      end
    end
    return table.concat(out)
  end

  local function literalString()
    local start = pos
    if peek(3) == "'''" then fail("a multi line string, which the subset leaves out") end
    pos = pos + 1
    local from = pos
    while true do
      if pos > len then fail("a string that never ends", start) end
      local c = text:sub(pos, pos)
      if c == "'" then break end
      if c == "\n" or c == "\r" then fail("a string that never ends on its line", start) end
      local b = c:byte()
      if (b < 32 and c ~= "\t") or b == 127 then fail("a control character in a string") end
      pos = pos + 1
    end
    local s = text:sub(from, pos - 1)
    pos = pos + 1
    return s
  end

  local function key()
    local c = text:sub(pos, pos)
    if c == '"' then return basicString() end
    if c == "'" then return literalString() end
    local bare = text:match("^[%w_%-]+", pos)
    if not bare then fail("a key was expected here") end
    pos = pos + #bare
    return bare
  end

  local function delimited()
    local c = text:sub(pos, pos)
    return pos > len or c == " " or c == "\t" or c == "," or c == "]" or c == "}" or c == "#"
      or c == "\n" or c == "\r"
  end

  local value

  local function number()
    local start = pos
    local s = text:match("^[+-]?%d+%.%d+", pos) or text:match("^[+-]?%d+", pos)
    if not s then fail("a value was expected here") end
    pos = pos + #s
    if not delimited() then
      local c = text:sub(pos, pos)
      if c == "_" then fail("a number with an underscore, which the subset leaves out", start) end
      if c == "e" or c == "E" then fail("a number with an exponent, which the subset leaves out", start) end
      if c == "-" or c == ":" then fail("a date or a time, which the subset leaves out", start) end
      fail("a number followed by something that is not a separator", start)
    end
    local digits = s:gsub("^[+-]", "")
    if digits:match("^0%d") then fail("a number with a leading zero", start) end
    if s:find(".", 1, true) then return tonumber(s) + 0.0 end
    local n = math.tointeger(tonumber(s))
    if not n then fail("a whole number too large to hold", start) end
    return n
  end

  local sealed = {}

  local function inlineTable()
    pos = pos + 1
    local t = {}
    skipSpace()
    if text:sub(pos, pos) == "}" then pos = pos + 1; sealed[t] = true; return t end
    while true do
      skipSpace()
      local at = pos
      local here = text:sub(pos, pos)
      if here == "\n" or here == "\r" or pos > len then fail("an inline table that does not end on its line") end
      local k = key()
      skipSpace()
      if text:sub(pos, pos) == "." then fail("a dotted key, which the subset leaves out") end
      if text:sub(pos, pos) ~= "=" then fail("an equals sign was expected after the key " .. k) end
      pos = pos + 1
      skipSpace()
      if t[k] ~= nil then fail("the key " .. k .. " is set twice", at) end
      t[k] = value()
      skipSpace()
      local c = text:sub(pos, pos)
      if c == "," then
        pos = pos + 1
        skipSpace()
        if text:sub(pos, pos) == "}" then fail("a comma before the end of an inline table") end
      elseif c == "}" then
        pos = pos + 1
        break
      elseif c == "\n" or c == "\r" or pos > len then
        fail("an inline table that does not end on its line")
      else
        fail("a comma or the end of the inline table was expected")
      end
    end
    sealed[t] = true
    return t
  end

  local function array()
    pos = pos + 1
    local a = {}
    while true do
      skipBlank()
      if pos > len then fail("an array that never ends") end
      if text:sub(pos, pos) == "]" then pos = pos + 1; break end
      a[#a + 1] = value()
      skipBlank()
      local c = text:sub(pos, pos)
      if c == "," then
        pos = pos + 1
      elseif c == "]" then
        pos = pos + 1
        break
      elseif pos > len then
        fail("an array that never ends")
      else
        fail("a comma or the end of the array was expected")
      end
    end
    sealed[a] = true
    return a
  end

  value = function()
    local c = text:sub(pos, pos)
    if c == '"' then return basicString() end
    if c == "'" then return literalString() end
    if c == "[" then return array() end
    if c == "{" then return inlineTable() end
    if text:match("^true", pos) then
      pos = pos + 4
      if not delimited() then fail("a value was expected here", pos - 4) end
      return true
    end
    if text:match("^false", pos) then
      pos = pos + 5
      if not delimited() then fail("a value was expected here", pos - 5) end
      return false
    end
    if text:match("^[+-]?inf", pos) or text:match("^[+-]?nan", pos) then
      fail("inf or nan, which the subset leaves out")
    end
    if pos > len or c == "\n" or c == "\r" or c == "#" then fail("a value was expected after the equals sign") end
    return number()
  end

  local root = {}
  local defined = {}   -- tables a header declared, so a second header for one is refused
  local arrays = {}    -- arrays a [[header]] made, the only arrays a header may add to
  local current = root

  local function headerPath()
    local path = {}
    while true do
      skipSpace()
      path[#path + 1] = key()
      skipSpace()
      if text:sub(pos, pos) == "." then pos = pos + 1 else return path end
    end
  end

  -- Walks to the table that holds the last part of a header, making each missing part.
  local function walk(path, at)
    local t = root
    for i = 1, #path - 1 do
      local k = path[i]
      local v = t[k]
      if v == nil then
        v = {}
        t[k] = v
      elseif type(v) ~= "table" or sealed[v] then
        fail("the header names " .. k .. ", which is already a value", at)
      elseif arrays[v] then
        v = v[#v]
      end
      t = v
    end
    return t
  end

  while true do
    skipBlank()
    if pos > len then break end
    local at = pos
    if peek(2) == "[[" then
      pos = pos + 2
      local path = headerPath()
      if peek(2) ~= "]]" then fail("a header that does not end in ]]") end
      pos = pos + 2
      local parent = walk(path, at)
      local k = path[#path]
      local list = parent[k]
      if list == nil then
        list = {}
        parent[k] = list
        arrays[list] = true
      elseif not arrays[list] then
        fail("the header [[" .. table.concat(path, ".") .. "]] names something that is not an array of tables", at)
      end
      local t = {}
      list[#list + 1] = t
      current = t
      endOfLine("a header")
    elseif peek() == "[" then
      pos = pos + 1
      local path = headerPath()
      if peek() ~= "]" then fail("a header that does not end in ]") end
      pos = pos + 1
      local parent = walk(path, at)
      local k = path[#path]
      local t = parent[k]
      if t == nil then
        t = {}
        parent[k] = t
      elseif type(t) ~= "table" or sealed[t] or arrays[t] or defined[t] then
        fail("the table [" .. table.concat(path, ".") .. "] is declared twice", at)
      end
      defined[t] = true
      current = t
      endOfLine("a header")
    else
      local k = key()
      skipSpace()
      if text:sub(pos, pos) == "." then fail("a dotted key, which the subset leaves out") end
      if text:sub(pos, pos) ~= "=" then fail("an equals sign was expected after the key " .. k) end
      pos = pos + 1
      skipSpace()
      if current[k] ~= nil then fail("the key " .. k .. " is set twice", at) end
      current[k] = value()
      endOfLine("a value")
    end
  end
  return root
end

--- M.read(path) -> table, or raises naming the path and the line.
function M.read(path)
  local handle, why = io.open(path, "rb")
  if not handle then error(path .. ", the file could not be read, " .. tostring(why), 0) end
  local text = handle:read("a")
  handle:close()
  return M.parse(text, path)
end

--- M.canonical(value) -> text, one leaf a line, the form test/fixtures/config/toml.json expects
--- and OlmConfig's canonical form writes, so both readers are compared on types as well as values.
function M.canonical(value)
  local lines = {}
  local function quote(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
      if c == '"' then return '\\"' end
      if c == "\\" then return "\\\\" end
      if c == "\n" then return "\\n" end
      if c == "\t" then return "\\t" end
      return string.format("\\u%04x", c:byte())
    end) .. '"'
  end
  local function leaf(v)
    local t = type(v)
    if t == "string" then return quote(v) end
    if t == "boolean" then return tostring(v) end
    if math.type(v) == "integer" then return string.format("%d", v) end
    local s
    for _, p in ipairs({ 15, 16, 17 }) do
      s = string.format("%." .. p .. "g", v)
      if tonumber(s) == v then break end
    end
    if not s:find("[%.eEn]") then s = s .. ".0" end
    return s
  end
  local function walk(path, v)
    if type(v) ~= "table" then
      lines[#lines + 1] = path .. " = " .. leaf(v)
      return
    end
    if next(v) == nil then
      lines[#lines + 1] = path .. " = {}"
      return
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
      if type(a) ~= type(b) then return type(a) == "number" end
      return a < b
    end)
    for _, k in ipairs(keys) do
      local part
      if type(k) == "number" then
        part = "[" .. k .. "]"
      elseif k:match("^[%a_][%w_]*$") then
        part = "." .. k
      else
        part = "[" .. quote(k) .. "]"
      end
      walk(path .. part, v[k])
    end
  end
  walk("", value)
  return table.concat(lines, "\n")
end

return M
