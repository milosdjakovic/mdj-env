-- The Dock page's pure half, step 7.6a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DOCK.md. Every
-- answer takes plain values, so Olm.app's port, olm/Plugins/Dock/Model.swift, is held to the same
-- answers by test/fixtures/dockautohide/model.json, which test/dockautohide-record.lua records.

local M = {}

--- M.hidingOn(out) -> bool
--- Whether `defaults read com.apple.dock autohide` said the Dock hides, its output holding a 1.
function M.hidingOn(out)
  return type(out) == "string" and out:match("1") ~= nil
end

--- M.delayInstant(out) -> bool
--- Whether `defaults read com.apple.dock autohide-delay` read zero. An absent key, the genuine
--- default, prints nothing and reads as not instant.
function M.delayInstant(out)
  return tonumber(out) == 0
end

--- M.rows(hiding, instant) -> rows
--- The page's two rows, hiding first then delay, each titled by the action choosing it takes rather
--- than the state the Dock is in.
function M.rows(hiding, instant)
  return {
    { title = hiding and "Turn Dock Hiding Off" or "Turn Dock Hiding On", subTitle = "Applies right away",
      icon = "dockautohide", item = "hiding" },
    { title = instant and "Restore the Default Dock Delay" or "Make the Dock Instant",
      subTitle = "Restarts the Dock to apply", icon = "delay", item = "delay" },
  }
end

--- M.act(kind, hiding, instant) -> step or nil
--- What choosing a row does: { what = "hiding", on = bool }, or { what = "delay", instant = bool },
--- the opposite of the state read, nil for anything else.
function M.act(kind, hiding, instant)
  if kind == "hiding" then return { what = "hiding", on = not hiding } end
  if kind == "delay" then return { what = "delay", instant = not instant } end
  return nil
end

return M
