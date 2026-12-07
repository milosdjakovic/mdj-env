# Herdr theme

Status. Aura expressed in herdr's own tokens on both appearances, with `terminal` kept as the
base. The faint agent line was a render attribute and never a colour.

## Now

Herdr's eighteen built in themes are compiled into the binary and there is no way to add a
nineteenth, so `[theme.custom.dark]` and `[theme.custom.light]` in `config.toml` are a full
override set with `terminal` as the base, and anything not named falls back to the palette
Ghostty is painting. Herdr's token names are Catppuccin's vocabulary, so a theme is that
vocabulary filled from Aura's ramp. The light values are derived from Aura's own proportions,
with four places overruled on purpose by looking at the screen. `sidebar_bg` is deliberately
absent. The agent rows restate two entries with `dim = false`. All of it is commented in place
in the config.

## Rejected

- **Hunting for the token that painted the faint agent line.** 2026-09-13, two rounds before
  e626789. Both lines already read `overlay0`. The difference was crossterm's SGR 2, the
  terminal's own faint attribute drawn at Ghostty's faint opacity, and no value on any token
  could ever have levelled it. Two rounds of reasoning were both wrong for the same reason, the
  premise that a visible difference means a different token.
- **Restating fourteen tokens per appearance.** 2026-09-13, before 30ec8fd. Eleven had a palette
  source sitting right there. Restating them pinned herdr to one Aura variant, so a soft text
  palette would have muted the terminal while herdr kept shouting.
- **`sidebar_bg` set to the ramp's mantle.** 2026-09-13, before 67b293e. Correct on the dark
  half and inverted on the light one, since mantle sits below the background and the light ramp
  runs downward, so the same offset lifted it.
- **Aura's purple `#a277ff` for `mauve`.** 2026-09-13, 67b293e. It made one secondary line the
  only secondary text on the page in a different colour. One line from here if wanted.

## Log

### 2026-09-13 10:25

4fc5f11. The terminal palette keeps painting everything made of text, and the few surfaces it
cannot describe are lifted from each theme's own interface specification rather than invented.
Herdr reached for slot 8 on the focused row, the comment grey, which under Aura is a light slab
on a near black page and was what made the chrome look broken under every theme tried.

### 2026-09-13 10:52

30ec8fd. The overrides shrink to the three surfaces a palette cannot describe, which is what
lets one config serve all four Aura variants.

### 2026-09-13 12:19

67b293e. Aura in herdr's own tokens on both appearances. The finding that made it possible is
that herdr's token names are Catppuccin's vocabulary, proved by the default config filling each
token with the matching Catppuccin value. The light half is derived with Aura's own proportions,
checked against Catppuccin Latte and Mocha holding theirs across the switch.

### 2026-09-13 12:47

e626789. The agent name stops being dimmer than the branch it sits level with, which was never
a colour problem. Same token, one carries a dim render attribute.

### 2026-09-13 12:57

7dc4d9c. The tab name beside an agent's workspace stops being faint, same cause, and the reason
is written down once for all three places it showed up. Which entry was the faded one came from
`herdr api snapshot` rather than from looking.

### 2026-09-15 about 01:35

Herdr stopped following the appearance a day after this was proven, and it was never herdr's
fault. Iris arrived under it on 2026-09-14 and consumed the one report Ghostty sends on a
switch, so herdr, with `auto_switch = true` and both halves configured correctly, was deaf.
Everything inside herdr asks herdr, so the whole tree froze with it. The cause, the tests that
confirmed it and the fix on the iris fork are in the iris appearance file, now merged into `iris.md`. Nothing here changed.
`herdr server reload-config` does not re-ask the terminal, it reapplies config to the appearance
last heard, which is worth knowing before reaching for it again.

### 2026-11-05 about 14:00

The tab bar stops painting a fill. `surface0`, the inactive tabs, took the page colour, and a
colour written into a cell is opaque while Ghostty draws only the default background at its
`background-opacity`, so the bar read as a solid strip over translucent glass. herdr spells no
colour as `reset`, and the map could only name a role, so the checker gained one word that is
not a role, `none`, passed through to the emitter, which writes herdr's `reset`. A colour cannot
be made translucent here at all, since herdr parses hex, named colours and `rgb()` and nothing
with alpha, so anything meant to show the glass has to be `none`.

### 2026-11-05 about 14:20

The selected sidebar row is made translucent from the Ghostty side, with
`background-opacity-cells = true`, because herdr has no alpha to give it. That keeps the Aura
tint exactly as the palette resolves it and blends it at the window opacity, and it applies to
every coloured background in every program in Ghostty, which was accepted as a trial. If it is
reverted, the alternatives were a row with no fill or a darker solid tint.

### 2026-12-07 18:30

2026-12-07 18:30, moved verbatim from dotfiles/herdr/AGENTS.md when it was cut to current rules:

**Which theme token paints what**

The config reference lists nineteen colour tokens and writes a real description for three of
them. The other sixteen get the same sentence about accepting hex, and none mentions the tab
bar at all. So this map came from three rounds of probe, each one setting a handful of tokens
to unmistakable colours and reading the result off the screen, after several rounds of
guessing at values had produced nothing.

**Dim is not a colour, and it is not herdr's either**

Three separate complaints about text being too light turned out to be one thing. herdr is a
ratatui program, its binary carries crossterm's literal `\x1b[2m`, and a row entry marked
`dim` is drawn in its ordinary token colour with the terminal's faint attribute set. Ghostty
then renders that at `faint-opacity`, which defaults to 0.5, so the text is the right colour
blended halfway into the background. No value assigned to any token can level it, because
both halves of the pair already hold the same value.

Which entry on that first row was the faded one came from `herdr api snapshot` rather than
from looking at it. The row is `state_icon, machine, workspace, tab`, `machine` renders empty
for a local agent, so only two labels appear and either could be either. The snapshot names
the workspace and tab labels for every agent, and matching those strings against what is on
screen settles it in one command. Two earlier rounds of reasoning about this row were both
wrong, so prefer the snapshot.

The tab bar is dimmed the same way and has no config lever at all. herdr styles it nowhere,
the config reference has thirty three `ui` keys and not one of them reaches a tab label, and
Ghostty's `faint-opacity` is the only other control, global to the terminal and certain to
flatten faint text in every program running in it.

It does not need one, because the dim there is not about the number. `herdr tab rename` with
the label the tab already has clears it, so what herdr tracks is whether a name was ever set
and not what the name says. A tab created by accepting the prompt's proposed number counts as
unnamed even though the proposal is stored as its label, which is why `herdr tab get` shows a
label of `4` on a tab whose number is 8 and still draws it faint. Renaming it to `4` changes
no visible text and settles it.

Two more things worth knowing before changing any of this. `sidebar_bg` is not the
highlighted row, it is the whole sidebar, and omitting it leaves the sidebar on the terminal
background, which is almost always what is wanted. And the theme is client local, so
`herdr server reload-config` reports applied and repaints nothing. A theme change needs a
detach and reattach, `prefix+q` then `herdr`, which keeps every pane since panes live in the
server. Reading an applied status as proof of a theme change is a mistake this section exists
to stop being repeated.
