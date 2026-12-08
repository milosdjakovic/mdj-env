-- Every leader's cheat sheet as lines, what Hammerspoon's sheet host draws right now, the twin of
-- SheetModel.lines in Olm.app, step 8.6d2 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-BARS.md. Olm.app
-- writes its own with olm://sheets?do=dump into ~/.olm/log/sheets-app.txt, and the two are diffed.
-- Returns a function of the live host, run inside Hammerspoon:
--   dofile(".../test/sheets-lines.lua")(spoon.Olm._composed.modules.leadersheet)
return function(host)
  local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
  local kbd = dofile(here .. "../lib/kbd.lua")
  local function n(v)
    if v == nil then return "-" end
    if type(v) == "number" then
      return v == math.floor(v) and string.format("%d", v) or tostring(v)
    end
    return tostring(v)
  end
  local records = {}
  for _, r in ipairs(host:models()) do records[#records + 1] = r end
  table.sort(records, function(a, b) return tostring(a.name) < tostring(b.name) end)
  local out = {}
  for _, record in ipairs(records) do
    local l = record.layout or {}
    out[#out + 1] = table.concat({ "leader", tostring(record.name), n(l.title), n(l.columns), n(l.colWidth),
      n(l.iconSize) }, "\t")
    local key = record.keyCode ~= nil and record.keyCode or record.name
    for _, section in ipairs(host:sections(key)) do
      out[#out + 1] = table.concat({ "section", n(section.title), n(section.alpha), n(section.titleAlpha),
        n(section.columns), n(section.colWidth), n(section.iconSize) }, "\t")
      for _, r in ipairs(section.rows or {}) do
        out[#out + 1] = table.concat({ "row", kbd.text(r.badge), tostring(r.label), r.icon and "icon" or "-",
          n(r.when) }, "\t")
      end
    end
  end
  return table.concat(out, "\n") .. "\n"
end
