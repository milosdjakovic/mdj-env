--- Capture's pure half, step 7.11 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-CAPTURE.md. What the
--- chain is from the person's names, which backend supports an action, macshot's URL and its reason
--- for standing aside, the native chord, and which backend a press picks. Plain values in and out, no
--- Hammerspoon, so test/capture-record.lua records it and Olm.app's Model.swift is held to the record.

local M = {}

--- The order the chain takes when the person names none it knows.
M.shipped = { "macshot", "native", "macocr" }

M.macshotBundleID = "com.sw33tlie.macshot.macshot"
M.macshotScheme = "macshot"

local URLS = {
  captureArea = "macshot://capture",
  captureAreaClipboard = "macshot://quick-capture",
  recordArea = "macshot://record",
}

local CHORDS = {
  captureArea = { mods = { "cmd", "shift" }, key = "4" },
  captureAreaClipboard = { mods = { "cmd", "ctrl", "shift" }, key = "4" },
  recordArea = { mods = { "cmd", "shift" }, key = "5" },
}

local SUPPORTS = {
  macshot = URLS,
  native = CHORDS,
  macocr = { ocrArea = true },
}

--- M.chain(names) -> { chain = { name, ... }, unknown = { name, ... } }. The names a backend answers to,
--- in the person's order, and the ones nothing answers to. None given, or none known, is the shipped
--- order.
function M.chain(names)
  local chain, unknown = {}, {}
  if type(names) == "table" then
    for _, name in ipairs(names) do
      if SUPPORTS[name] then chain[#chain + 1] = name else unknown[#unknown + 1] = tostring(name) end
    end
  end
  if #chain == 0 then
    chain = {}
    for i, name in ipairs(M.shipped) do chain[i] = name end
  end
  return { chain = chain, unknown = unknown }
end

--- M.supports(provider, action) -> boolean.
function M.supports(provider, action)
  local table_ = SUPPORTS[provider]
  return table_ ~= nil and table_[action] ~= nil
end

--- M.url(action) -> macshot's URL for it, or nil.
function M.url(action) return URLS[action] end

--- M.chord(action) -> { mods, key } for the native shortcut, or nil.
function M.chord(action)
  local c = CHORDS[action]
  if not c then return nil end
  local mods = {}
  for i, m in ipairs(c.mods) do mods[i] = m end
  return { mods = mods, key = c.key }
end

--- M.macshotReason(state) -> nil when macshot is usable, else why not. state holds installed, handler
--- (the bundle id owning the scheme, or nil), running and open (whether /usr/bin/open resolved).
function M.macshotReason(state)
  state = state or {}
  if not state.installed then return "not installed" end
  if not state.handler then
    return M.macshotScheme .. ":// URLs not available (enable the URL scheme in macshot settings)"
  end
  if tostring(state.handler):lower() ~= M.macshotBundleID:lower() then
    return "the " .. M.macshotScheme .. ":// scheme is handled by " .. tostring(state.handler) .. ", not macshot"
  end
  if not state.running then return "not running" end
  if not state.open then return "open is not resolved, so the url cannot be delivered in the background" end
  return nil
end

--- M.pick(action, chain, reasons) -> the first backend in chain that supports action and has no
--- reason to stand aside, or nil. reasons maps a backend to its reason, absent when usable.
function M.pick(action, chain, reasons)
  reasons = reasons or {}
  for _, name in ipairs(chain or {}) do
    if M.supports(name, action) and reasons[name] == nil then return name end
  end
  return nil
end

return M
