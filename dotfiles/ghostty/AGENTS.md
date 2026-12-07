# Ghostty

**Backup.** Rex is the main terminal since 2026-12-07. This module is stowed and set up only where the `ghostty` piece is on, off by default, and is changed only when asked. `decisions/terminal-stack.md`.

The terminal, and the one tool every other slot painter follows. The long form of how it came
to Aura on both halves is `decisions/ghostty-aura-theme.md`, and the palette it is painted from
is `theme/AGENTS.md`. This file carries only what a change here needs to know.

## The theme, and how to reload it

Both files under `.config/ghostty/themes` are generated. `mdj-dark` and `mdj-light` are
written by `theme-emit` at this package root from `theme-map`, which names Ghostty's keys and
points each at a role, and `src/check-theme.sh` runs it. They are named for the half they fill
rather than for a palette, so the `theme` line in `config` never changes, and a light slot
holding a dark palette when `theme/active.toml` is held is not a file lying about its name.
Never edit them by hand. Change a colour in `theme/palettes`, a role in `theme-map`, run the
checker, and commit what it regenerated.

Ghostty reloads with `Cmd+Shift+,` and nothing outside Ghostty can send that reliably, so
after regenerating, press it. Once Ghostty repaints, every program drawing in palette slots
follows on its own, fzf, tmux and herdr, because none of
them carries a colour, only a slot number. That is why a wrong colour in one of those is
usually Ghostty not yet reloaded, and the record of that mistake is in the theme decisions.

`ghostty +validate-config` checks the config and exits nonzero on a key it does not know, and
it is worth running after a config edit, since a wrong name otherwise fails quietly at load.

## A second config can override this one

On macOS Ghostty also reads `~/Library/Application Support/com.mitchellh.ghostty/config`, after
the stowed `~/.config/ghostty/config`, so any key set there wins. A machine that used Ghostty
before this repository can carry one, and a stale `theme` line in it pinned a second machine to
the dark half while this config was correct. `SHADOW-PATHS` at this package root declares that
path, so setup asks to move it, and `config-probe` compares every key the stowed file sets once
against `ghostty +show-config`, which `check-dependencies.sh` runs. When a colour or setting
looks wrong and a reload does not fix it, run `ghostty +show-config | grep '^theme'` before
anything else. `decisions/shadow-paths.md` has the rest.

## Slots 16 to 20 are declared here for other tools

Ghostty paints all 256 slots, and `theme-map` declares five beyond the sixteen, since no slot
among the sixteen is the same neutral on both halves. Slot 16 is the neutral bar under tmux's
current window and session, per half, `surface` on light and `dim` on dark. Slot 17 is the
secondary grey, `overlay`. Slot 18 is the quiet rule, `dim`. Slot 19 is the page, `background`,
for text painted onto a signal colour. Slot 20 is the selection tint, `selection`, purple faded
into the page, under fzf's current row since 2026-11-16. fzf and tmux
read them and have no map of their own, so before using one of those numbers anywhere, or
claiming a sixth, read the comment above them in `theme-map`, since every other slot is claimed
by a role that differs by half. The Herdr app's map declares the same five, which its popups and
panes are sent.

## The neutral slots swap by half

ANSI black is the page on the dark half and the ink on the light one, and white the other way
round, which is what the `[dark]` and `[light]` sections in `theme-map` say. A script that
writes `black` or `white` expecting one of them is right on one half only. That is the defect
the tmux bar had, and the answer there was `default` or a declared slot.

## Repo only files

`theme-map`, `theme-emit`, `DEPENDENCIES`, `SHADOW-PATHS` and `config-probe` are listed in
`.stow-local-ignore` and never reach the home directory. The checker refuses one that is not listed. `config` is stowed to
`~/.config/ghostty/config` and the themes directory beside it.
