# mddog

mddog reads Markdown in the terminal the way GitHub renders it, with real heading sizes, tables,
Mermaid, math and images drawn through the kitty graphics protocol, which Rex and Ghostty both
speak. The project is mddog and the command is `mdd`. It comes from the `qu8n/tap` Homebrew tap,
as `DEPENDENCIES.map` says. Its site is https://mddog.pages.dev and its source is
https://github.com/qu8n/mddog.

`.config/mddog/config.toml` is stowed to `~/.config/mddog/config.toml` and holds only the keys
that differ from mddog's defaults. mddog reads it once at startup, so a change shows the next time
`mdd` starts. Its full key list is on the site under docs, config.

## Colour

mddog is painted from `theme/`. `theme-map` points each `--mddog-` token, written without its
prefix, at a role, and `theme-emit` writes `.config/mddog/mdj-dark.css` and `mdj-light.css`, one
per half, which `src/check-theme.sh` regenerates and which are committed. The config names both as
a pair, `light:mdj-light.css,dark:mdj-dark.css`, and mddog asks the terminal which half it is on.
Each file names mddog's own GitHub theme of its half as its base, so a token the map leaves out
falls through to it, which is how the type, the layout and the two diff tints are carried. Never
write a hex value into the config or a theme file by hand, read `theme/AGENTS.md` first. After a
colour change, run the checker and restart mdd, since it reads its theme once at startup.

## Gotchas

Pressing `T` in mdd opens the theme picker and Enter there saves the choice into the `theme` key.
Since the config is a symlink into this checkout, that edit lands on the tracked file and replaces
the mdj pair. Discard such a diff unless the person asked for the change.

`~/Library/Caches/mddog` holds mddog's image cache and is not part of this package.

mdd draws its page at the backing scale of the display it starts on and keeps that scale until it
quits, as of mddog 1.11.0. On macOS `display_scale` in `src/term/screen.rs` reads CoreGraphics once,
taking the display under the frontmost window when the displays differ, and `follow_cell` does
nothing on macOS. So an mdd started on the Retina screen and then moved to a 1x display draws its
text at twice the size of the terminal's, and the fix is to quit and start it again where it now
is. Its body text is 16 points at the right scale, which sits beside Rex's 16.5 point Meslo.
`MDDOG_SCALE` pins the scale, but no single value suits both displays, so nothing here sets it.
