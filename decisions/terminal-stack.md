# Terminal stack

Status. Rex is the one terminal setup installs and configures. Ghostty, tmux, herdr and the Herdr app are backups, each an optional piece off by default, their config kept in the repository.

## Now

Rex is a piece on by default, installed from the `rex-app` cask and configured by
`src/setup-rex.sh`. `ghostty`, `tmux`, `herdr` and `herdr-app` are pieces off by default, so a
plain run neither installs nor stows them, and a machine that wants one back turns it on with
`src/machine.sh set PIECE on`. Switching one off removes nothing a machine already has.
Alacritty, kitty and wezterm stay in `dotfiles` unstowed, as legacy hosts for tmux or herdr.

Rex owns its colours. Its `theme-map` and `theme-emit` write the Ghostty format theme pair Rex
imports and the five slots its import drops, so Rex looks right on a machine without Ghostty.
The Hyper and backtick key opens Rex in `machines/default/hammerspoon-apps.toml`.

## Rejected

- 2026-12-07 16:00, keeping Ghostty, tmux and herdr core beside Rex as installed backups.
  Milos chose Rex alone, and a backup a machine does not use is installed, stowed and checked
  on every run for nothing. Turning a piece on brings it back in one command.
- 2026-12-07 16:00, deleting the Alacritty, kitty and WezTerm modules. Milos keeps them as
  legacy hosts that still work with tmux or herdr, and unstowed they cost nothing.

## Log

- 2026-12-07 16:00, Rex 1.0 ships as a cask and is the terminal in daily use, so Milos asked
  that setup install and configure Rex only. `ghostty` and `tmux` became pieces, off by
  default, and `herdr` went off by default. Jelenas-MacBook-Pro set `herdr-app` off on Milos's
  answer, so every backup is off there too. Nothing was uninstalled or unstowed.
- 2026-12-07 16:00, Hammerspoon's tmux sessions plugin declares tmux required. With tmux off it
  is reported as a missing optional dependency of that plugin, a warning, and the plugin lists
  nothing. Left as it is, since a machine that wants tmux sessions turns tmux on.
  Corrected 2026-12-07 18:45, see below.
- 2026-12-07 18:45, the entry of 16:00 on the tmux sessions plugin was wrong. Olm's
  `lib/plugins.lua` leaves a plugin unwired when a tool it requires is missing, a dead surface
  being worse than none, so on a machine without tmux the plugin never appears rather than listing
  nothing. Read in the code. On a machine that switched tmux off but still has it installed, the
  plugin works, which is right. Nothing to change.
- 2026-12-07 18:45, the stack was tidied so Rex leads and nothing is said twice. Rex's keys and
  floating tools are the reference, and the Herdr app's keys and herdr's tools, both backups,
  follow or stay as they are. Rex and Ghostty share one theme map, `dotfiles/rex/theme-map`, with
  `dotfiles/ghostty/theme-map` a link to it, each keeping its own emitter, and `check-theme.sh`
  counts a linked map. Slots 16 to 20 are a contract stated once in `theme/AGENTS.md`, which fzf
  and lf now name instead of Ghostty's map. One zsh prompt hook serves every terminal whose theme
  cannot hold those slots, Rex and the Herdr app, both emitters writing `mdj_terminal_osc`.
  `src/open-in-terminal.sh` became `src/open-for-person.sh`, since inside Rex it opens a pane.
  Every package anchors its repo only `AGENTS.md` and `CLAUDE.md` to the package root, after the
  unanchored form kept `~/.claude/CLAUDE.md` from being linked. README keeps the quick start and
  the machine steps, and the lists live in the root AGENTS.md alone.
