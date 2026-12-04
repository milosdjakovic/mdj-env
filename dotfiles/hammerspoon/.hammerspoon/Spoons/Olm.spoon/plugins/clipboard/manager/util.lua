--- Pure string and pasteboard helpers shared by the readers and the ui.
--- No state, no other module dependencies, so it is safe to load first and
--- inject everywhere.

local U = {}

-- File-extension sets, pure data shared by the preview generators (which pick a
-- backend by type), the store (which asks the preview module whether a file is
-- previewable), and the ui (which picks the image render path). One list, so the
-- three never disagree. Raster images and the docs macOS can draw, a pdf's first
-- page and icns, go to sips, and videos to ffmpeg.
U.RASTER_EXT = {
  png = true, jpg = true, jpeg = true, gif = true, bmp = true,
  tiff = true, tif = true, heic = true, webp = true,
}
U.VIDEO_EXT = {
  mp4 = true, mov = true, m4v = true, avi = true, mkv = true, webm = true,
  flv = true, wmv = true, mpg = true, mpeg = true, ["3gp"] = true, ["3g2"] = true,
  ogv = true,
}
U.DOC_EXT = { pdf = true, icns = true }

-- The text helpers are the pure model's, plugins/clipboard/model.lua, so Olm.app's port is held to
-- the very same answers. The clock is read here and handed in, since the model never reads one.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../model.lua"))()
U.model = model

U.oneLine = model.oneLine
U.basename = model.basename
U.fileExt = model.fileExt
U.humanSize = model.humanSize

function U.relTime(ts)
  return model.relTime(ts, os.time())
end

--- U.relTimeChanges(ts) -> the time at which U.relTime(ts) next reads differently, so a row that
--- cached its age text keeps it until then.
function U.relTimeChanges(ts)
  return model.relTimeChanges(ts, os.time())
end

-- Escape the three characters that would break the preview html.
function U.esc(s)
  return (s:gsub("[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

-- Turn the array from hs.pasteboard.contentTypes into a set for quick lookup.
function U.typeSet(list)
  local s = {}
  for _, v in ipairs(list or {}) do
    s[v] = true
  end
  return s
end

-- readURL hands back an NSURL table (or a bare string); pull the url string out.
function U.urlString(u)
  if type(u) == "string" then return u end
  if type(u) == "table" then return u.url or u[1] end
  return nil
end

return U
