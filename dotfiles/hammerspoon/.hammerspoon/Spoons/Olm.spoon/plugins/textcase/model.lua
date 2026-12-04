-- The Text Case list's pure half, step 6.9a of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TEXT-CASE.md.
-- The preview a row shows and the rows themselves, plain values in and out, so Olm.app's port,
-- app/Plugins/TextCase/Model.swift, is held to the same answers by test/fixtures/textcase/model.json,
-- which test/textcase-record.lua records with transforms.lua's every case. The order the cases are
-- shown in is the caller's, lib/recency's, handed in already ordered.

local M = {}

M.PREVIEW_MAX = 80
M.SAMPLE = "the quick brown fox"
M.DETAIL = "recase the selection in place"
M.DETAIL_NO_SELECTION = "no text selected, select some first"

--- M.preview(s) -> string
--- Whitespace folded to single spaces and trimmed, "(empty)" for nothing, and anything longer than
--- PREVIEW_MAX bytes cut to PREVIEW_MAX - 1 bytes and an ellipsis, the cut moved back to the start
--- of a character so a multibyte one is never split.
function M.preview(s)
  s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if s == "" then return "(empty)" end
  if #s > M.PREVIEW_MAX then
    local cut = M.PREVIEW_MAX - 1
    while cut > 0 do
      local b = s:byte(cut + 1)
      if not b or b < 0x80 or b >= 0xC0 then break end
      cut = cut - 1
    end
    s = s:sub(1, cut) .. "…"
  end
  return s
end

--- M.rows(text, transforms) -> rows
--- A row a case over the selection, its result carried for the paste, or one inert row when the
--- selection is empty or only whitespace.
function M.rows(text, transforms)
  if not text or text:match("^%s*$") then
    return { { title = "No text selected", subTitle = "Select some text, then open Text Case",
              icon = "none", enabled = false, pinned = true } }
  end
  local rows = {}
  for _, t in ipairs(transforms) do
    local result = t.fn(text)
    -- The manifest declares one icon per transform id, so a case's icon is its id.
    rows[#rows + 1] = { title = t.name, subTitle = M.preview(result), icon = t.id,
                        item = { text = result, id = t.id } }
  end
  return rows
end

--- M.sampleRows(transforms) -> rows
--- A row a case over the sample phrase, carrying no result, where the selection cannot be read yet.
function M.sampleRows(transforms)
  local rows = {}
  for _, t in ipairs(transforms) do
    rows[#rows + 1] = { title = t.name, subTitle = M.preview(t.fn(M.SAMPLE)), icon = t.id, item = { id = t.id } }
  end
  return rows
end

return M
