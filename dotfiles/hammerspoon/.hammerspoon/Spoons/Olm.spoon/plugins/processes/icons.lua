--- Processes row icons and framework naming.
---
--- Two jobs that look separate and are not. Deciding what a row IS and deciding what
--- to draw for it are the same lookup, because the thing that makes a row recognisable
--- is the framework rather than the interpreter underneath it. Two rows both reading
--- "node" tell you nothing, while one reading Next and one reading Vite tell you which
--- window to go close. So the classification happens once and hands back both a word
--- and a picture.
---
--- This is display policy and it lives here rather than in a source on purpose. A
--- source reports what the kernel says, which is that the process is node, and that
--- stays true and stays searchable. Only the surface decides to call it Next. Pushing
--- the guess down into discovery would mean a source inventing a fact it cannot see,
--- and the merge in the engine reasons about ports and pids, never about labels.
---
--- WHY NERD FONT GLYPHS RATHER THAN IMAGE FILES. An icon here is a codepoint plus a
--- colour, which is one table row, so a new technology costs a line rather than an
--- asset. The font is already a dependency of this repo, font-meslo-lg-nerd-font sits
--- in the Brewfile because the terminal, the prompt and the editor all need it, so
--- nothing new is installed and no binary is committed. Vector glyphs also stay sharp
--- at any size and take their colour from us, which matters because most brand hexes
--- are tuned for white documentation pages and go muddy on a dark row. The tints below
--- are deliberately lifted off the official values where that happened.
---
--- ONLY MARK GLYPHS, NEVER WORDMARKS. Several of the devicon codepoints are whole
--- words drawn into one character cell, nginx and django and the php text logo among
--- them. At the 21 point size a row draws they are illegible smears. Every glyph here
--- was rendered and looked at before it was added, and a technology whose only glyph is
--- a wordmark gets its runtime icon instead, which is honest rather than decorative.
---
--- A rule may name a label and no icon, and that is the normal case rather than a gap
--- to fill later. Astro and Gunicorn and Sidekiq have no glyph in the font, so they
--- correct the word and leave the picture alone, and the row still gains most of the
--- value. Inventing an approximate icon for them would be worse than the runtime one.

local M = {}

--------------------------------------------------------------------------------
-- The font
--------------------------------------------------------------------------------

-- Resolved once at load, not per row. A missing font renders every glyph as a hollow
-- box, which reads as a broken picker rather than a missing dependency, so the whole
-- set falls back to emoji instead. That is the degradation path for a machine this
-- repo has not set up, and it is why the emoji table below still exists.
local PREFERRED = {
  "MesloLGS-NF-Regular", "MesloLGSNF-Regular", -- type-exempt, the patched icon font the glyphs are drawn in, an image and not text
  "MesloLGLNF-Regular", "MesloLGMNF-Regular", -- type-exempt, the same patched icon font family
}

local function resolveFont()
  local installed = {}
  local ok, names = pcall(hs.styledtext.fontNames)
  if not ok or not names then return nil end
  for _, n in ipairs(names) do installed[n] = true end
  for _, want in ipairs(PREFERRED) do
    if installed[want] then return want end
  end
  -- Any Nerd Font will do, since the codepoints are the same across the whole family
  -- of patched fonts. Sorted so the choice does not wander between launches.
  local candidates = {}
  for _, n in ipairs(names) do
    if n:match("NerdFont.*Regular$") or n:match("NF%-Regular$") or n:match("NF$") then
      candidates[#candidates + 1] = n
    end
  end
  table.sort(candidates)
  return candidates[1]
end

local FONT = resolveFont()

-- The glyphs, their tints for each half, the emoji fallbacks, the runtime map and the framework
-- rules are the model's, model.lua, which Olm.app reads the same way. This file keeps the drawing.
local model = loadfile((debug.getinfo(1, "S").source:sub(2):match("(.*/)")) .. "model.lua")()

--------------------------------------------------------------------------------
-- Rendering
--------------------------------------------------------------------------------

-- Cached because the supplier runs on every keystroke and building a canvas per row
-- per character would be absurd. Keyed on what was actually drawn rather than on the
-- glyph key, so two keys sharing a shape and differing only in tint, python and django
-- being exactly that, each keep their own picture.
local cache = {}

local function render(glyph, tint, font)
  local id = glyph .. "|" .. (tint or "") .. "|" .. (font or "")
  local hit = cache[id]
  if hit ~= nil then return hit or nil end
  local size = 28
  local cv = hs.canvas.new({ x = 0, y = 0, w = size, h = size })
  local el = {
    -- type-exempt, a glyph drawn into a row icon image
    type = "text", text = glyph, textSize = 21, textAlignment = "center",
    frame = { x = 0, y = 0, w = size, h = size },
  }
  if font then el.textFont = font end
  if tint then el.textColor = { hex = tint, alpha = 1 } end
  cv[1] = el
  local img = cv:imageFromCanvas()
  cv:delete()
  cache[id] = img or false
  return img
end

-- Which way round the chooser is drawing. Read once and held, rather than per row per
-- keystroke, and refreshed when the picker opens, which is the only moment the answer
-- can have changed since anyone last looked. Nil means light, since interfaceStyle
-- reports only the dark case.
local isDark = nil
local function appearanceIsDark()
  if isDark == nil then
    local ok, style = pcall(hs.host.interfaceStyle)
    isDark = (ok and style == "Dark") or false
  end
  return isDark
end

-- One key in, one image out, whichever set is in play. The emoji path passes no font
-- and no tint, since a colour emoji ignores both. The cache key already carries the
-- resolved tint, so the two appearances keep separate pictures and switching back does
-- not redraw anything that was drawn before.
local function imageFor(key)
  key = key or "fallback"
  if not FONT then
    return render(model.EMOJI[key] or model.EMOJI.fallback, nil, nil)
  end
  local entry = model.GLYPHS[key] or model.GLYPHS.fallback
  local font = entry[3]
  if font == "system" then font = nil else font = FONT end
  local tint = entry[2]
  if not appearanceIsDark() then tint = model.LIGHT[key] or tint end
  return render(entry[1], tint, font)
end

--------------------------------------------------------------------------------
-- Public surface
--------------------------------------------------------------------------------

--- icons.badge(row) -> hs.image, label
--- The image for the row and the word to call it. The label is nil when nothing beat
--- the runtime, and the caller keeps whatever it already had.
---
--- A container is never run through the rules. Its command field holds an image name,
--- so a container built from nginx would classify as a web server and lose the whale,
--- and the whale is the one thing that says at a glance which rows are containers.
--- Compose is the exception, because that is still a container fact.
function M.badge(row)
  local key, label = model.iconFor(row)
  return imageFor(key), label
end

--- icons.imageFor(key) -> hs.image
--- The picture for one of the model's icon keys, as model.listRows names it.
function M.imageFor(key)
  return imageFor(key)
end

--- icons.refresh()
--- Forget the cached system appearance, so the next row picks its tint again. Called
--- when the picker opens, which is the one moment it is worth asking, and cheap because
--- the drawn images are cached on the tint rather than on the key.
function M.refresh()
  isDark = nil
end

--- icons.usingFont() -> string or nil
--- Which font the glyphs are coming from, or nil when the set degraded to emoji.
--- Diagnostic only, so a machine drawing the wrong thing can be asked why.
function M.usingFont()
  return FONT
end

return M
