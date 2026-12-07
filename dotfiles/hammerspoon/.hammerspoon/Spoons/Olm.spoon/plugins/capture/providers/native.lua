--- Capture provider, native macOS shortcuts.
---
--- Backed by the built-in macOS screenshot shortcuts, synthesized with
--- hs.eventtap.keyStroke. All key chord knowledge lives here, so the Capture
--- engine stays ignorant of chords. Always available, so this belongs last in
--- the chain as the universal fallback.
---
---   captureArea           Cmd+Shift+4        area to a file
---   captureAreaClipboard  Cmd+Ctrl+Shift+4   area to the clipboard (Ctrl added)
---   recordArea            Cmd+Shift+5        the capture toolbar, which includes
---                                            recording, since macOS has no
---                                            shortcut that starts an area
---                                            recording directly

-- The chords are model.lua's, shared with Olm.app, docs/DESIGN-APP-CAPTURE.md.
local model = assert(loadfile(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../model.lua"))()

return {
  name = "native",
  -- The baseline: the OS shortcuts are always present, so this is always true.
  available = function()
    return true
  end,
  supports = function(self, action)
    return model.supports(self.name, action)
  end,
  trigger = function(self, action)
    local chord = model.chord(action)
    if not chord then
      return false
    end
    hs.eventtap.keyStroke(chord.mods, chord.key, 0)
    return true
  end,
}
