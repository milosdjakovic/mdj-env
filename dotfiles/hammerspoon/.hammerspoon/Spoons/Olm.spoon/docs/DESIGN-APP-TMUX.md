# Tmux Sessions in Olm.app

Step 9.2c4 of `docs/PLAN-STANDALONE.md`, the last piece of 9.2c in `docs/DESIGN-APP-ALONE.md`. The Lua
plugin `plugins/tmuxsessions` ported as a core list, Olm's own plugin moving and not a new one, on
Milos's word "Port it". Done by Claude on 2026-12-09.

## What the Lua does, and what the app keeps

Everything below is kept. Nothing is dropped.

- **Opening:** Hyper+U, the launcher row Tmux Sessions with the keywords terminal and ghostty, and
  the words `u` and `tmux`. In the app, `olm://tmuxsessions`, the list opening there once
  migration.toml's `serves` names `tmuxSessions`.
- **The read:** tmux's own server, asked for every session and every window across them, read
  afresh on each open. A session listed twice is kept once, and a window of a session not listed is
  dropped. No server running is an empty list.
- **The rows:** one per window, its name over its session. The window on screen, its session
  attached and this its active window, wears Olm's filled ring, and the others wear the window
  symbol. The windows jumped to last lead, in the order last reached, and every other follows in
  session then index order. A remembered window that is gone is forgotten on open. With no session
  the list says so in one row.
- **A jump:** a client already attached is switched to the window and a terminal raised, the one
  running where only one is, else the chosen one. With none attached, the chosen terminal opens a
  window that attaches. A jump that went is remembered. One that did not is said in a message
  naming the window and why.
- **Terminal,** in the actions pane: Ghostty, Terminal, iTerm, Alacritty and WezTerm, the one in
  force ringed, one not installed dimmed. Ghostty, Terminal and iTerm open an attach through their
  own AppleScript, Alacritty and WezTerm through `open` and their own arguments.

## Where the app's differs, and why

- **The order is one file both read.** The plugin's manifest says `file = true` now, so its order
  moved out of `hs.settings` into `~/.olm/data/tmuxSessions/recency.json`, the first load after the
  change moving what it held, as Obsidian's and Text Case's did.
- **The terminal choice is the app's own,** `~/.olm/data/tmuxSessions/terminal.json`, listed in Olm
  Settings' storage. Hammerspoon keeps its own in `hs.settings`, which the app never reads, the two
  Olms being independent. Each starts on the first terminal installed.
- **Commands run with no shell.** tmux and `open` run with arguments, so a session name is handed
  over as it is and needs no quoting. The scripts go through `osascript`, the one place quoting
  still matters, done exactly as the Lua does it.
- **No tmux is a row,** "tmux is not installed", where Hammerspoon leaves the plugin unwired, since
  the app's list is reached by its URL whatever is installed and a list must never come up blank.

## How it is held

- `test/tmuxsessions-calls.lua` runs the plugin's real engine, list and terminals in plain Lua over
  a stand in tmux and machine, `test/tmuxsessions-record.lua` records through it, and the dry
  fixtures runner replays through it, so a change to the plugin that moves an answer fails dry. It records `test/fixtures/tmuxsessions/model.json`: the read, the
  rows, the scope's rows, the prune, the terminal and its choices, and every kind of jump with the
  commands, scripts and raises it made. `TMModel` in `app/Plugins/TmuxSessions/Model.swift` answers
  every case.
- olm-fixtures' tmux list check drives the list over a stand in machine: the order, the ring, a
  fresh attach, a retarget, the Terminal choice kept, a refused jump said, no session and no tmux.
