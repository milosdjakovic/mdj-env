# Rex

Rex is the main terminal, an app from superlogical.com installed from the `rex-app` cask where
the `rex` piece is on, which is the default. Ghostty, tmux and herdr are backups a machine turns
on, `decisions/terminal-stack.md`. Rex keeps every setting in the defaults domain
`com.superlogical.rex` rather than in a file, so `src/setup-rex.sh` writes those. Keys and actions
are the one thing Rex reads from a file, `~/.config/rex/init.lua`, and that file and the tools it
runs are the only part of this package stow links. `decisions/rex.md` has what was measured and
what was turned down.

## Floating tools

`init.lua` defines one action, `float_tool`, which opens a centred floating pane over the current
tab running one script from `tools/`, started in the directory of the pane the key was pressed
in. The pane closes when the script exits, which is Rex's default for a terminal with a command,
and its layer closes with it. These tools are the reference. They began on 2026-11-02 as copies
of herdr's three with the herdr calls swapped for Rex ones, and herdr's are now a backup's own
copies, never synced from here. `cmd+shift+g` opens lazygit, `cmd+shift+e` lf and `cmd+shift+f`
the fuzzy search. Adding a tool is a script in `tools/` and
one `rex.bind` line.

The one other action, `last_pane`, calls the server's `focus_history.reverse` through `rex.call` with
no cursor. The server makes the pane it lands on the newest, so a second call comes back, which
is a toggle. Rex's own Navigate Back keeps a cursor while repeated, so it walks deeper instead,
and Navigate Forward undoes that walk.

## Panes an agent opens

`tools/split-beside` opens a pane beside the pane an agent runs in, the way `cmd+enter` splits,
along the longer side measured in pixels. It anchors on `REX_BLOCK`, never on the pane focused in
the app, since that may sit in another window the person is looking at.
`split-beside -c DIR -- COMMAND` runs a command there and prints the new block id, and `split-beside --direction` prints
right or down for a program that opens its own split. A pane closed just before still holds its
space for a moment, so the size is read until two reads agree, which is the race that once split a
tall pane side by side. An agent's shell may carry `REX_BLOCK` alone, so the session falls back to
the block id, which Rex accepts wherever it wants a session.

The rule that agents use it is `.config/rex/agent-rules.md`, stowed to `~/.config/rex/`. It names
the script and no program, and applies only while `REX_BLOCK` is set: anything the person should
see or use in a terminal opens in a pane beside the agent's own, never a window or a tab. It also
sets the layout: the agent's pane is the main pane and is never taken over, the first pane opens
to its right, and further ones stack below that side pane, split from its block id, so the main
pane keeps its width. It is for every agent, not one program, so it is reached through
`~/.config/agents/AGENTS.md`, the global rules of the agents package, which names it under the
condition and imports it, and every agent's own global file points there. `src/open-for-person.sh` follows it for this
repository's steps that need a person.

## Keys

These keys are the reference. The Herdr app, a backup, carries the same set in
`dotfiles/herdr-app/.config/herdr-app/keys.json`, so the fingers do not change between the two. A
key changes here first, and in the Herdr app only where its piece is used. Herdr's spaces are Rex's
sessions. The set is small on purpose, one key per action, for splitting, new tabs and sessions,
moving between panes, tabs and sessions, zoom and closing. `cmd+shift` acts on panes, hjkl
moving between them, `;` toggling between the last two panes in any tab or session, `o` and `i` walking back and
forward through every pane visited, as vim's jumplist does, and the brackets step through a list, `cmd+shift+[` and `]` for tabs and
`cmd+alt+[` and `]` for sessions. `cmd+d`, `cmd+shift+d` and `cmd+enter` split right, down and
along the longer side, and `cmd+shift+enter` zooms, all Rex's own, as are the session keys.
Zoom is the one action with two keys, `cmd+shift+z` as well, tmux's zoom letter, asked by Milos.
`init.lua` binds the Herdr keys Rex does not ship, the tab, session and pane keys above, the
sidebar on `cmd+b`, `cmd+/` and `cmd+shift+b`, the last since the Herdr app hides its sidebar there, tab numbers, renames on F2, and Rex's Go to Anything
on `cmd+p`, which searches the tabs and panes of every session, View Activity on `cmd+k`, and
Change Session, which lists only sessions, on `cmd+s`. The keys Rex ships beyond that set are
taken away with `rex.unbind` at the end of `init.lua`, `ctrl+tab` for tabs, the arrow copies of
the pane keys, moving a tab or a pane, splitting left or up, and Float Pane on `cmd+alt+enter`.
Rex warns about an unbind of a key it does not bind, so only keys Rex ships are listed there.
`cmd+alt` with hjkl is not one, and `cmd+alt+h` is the macOS menu's Hide Others again. The three open one window with Sessions,
Blocks and Activity sections, each on its own section, while `cmd+.`, Show Activity, is the
sidebar's view and not that window. Activity has `cmd+k`, taken from Change Session, because it
is the section used most. Go to Anything exists only while Rex's experimental New Quick Switcher is
on, `Workspace.experiments.usesNewQuickSwitcher` in `SETTINGS`, and without it `cmd+p` only
beeps, since the action is gone from the app and its menus. New session on `cmd+shift+n` and close window on `cmd+shift+w` are Rex's own, and Herdr
was moved to match. A few differ because only one app has the feature. Herdr's agents keys,
`cmd+]` and `ctrl+alt+j` among them, and its layout switch exist only there, where Rex has
`cmd+[` and `cmd+]` for the previous and next pane, and Rex's float and activity keys only here. Herdr's `ctrl+1` to `9` for spaces is not carried, since Rex selects a
session by id and not by position.

A binding in `init.lua` stacks over the key the app ships with, and only a shortcut recorded in
Rex's own Settings window sits above this file. So taking an app key, as `cmd+shift+g` takes Go to
Directory, needs nothing more, and the action keeps its place in
the command palette. `rex keymap --help` states the order.

What differs from herdr. The float starts in the calling pane's directory, read from that pane's
foreground process, so no script resolves a directory. `MDJ_REX_TARGET` names the calling pane,
since inside the float `REX_BLOCK` names the float itself. A notification is `osascript`, which is
what Rex's own docs use, since Rex has no notification call of its own. The finder decides a
pane is free when its foreground process is a shell with nothing between it and `login`, from
the terminal's `process` method, and otherwise opens the place as a new tab, the same rule
herdr's finder follows. Escape closes all three, lazygit through the same overlay herdr loads.

Every tool also runs inside `tools/upper-slots`, which sets the float's palette slots 16 to 20
before the tool starts, since Rex's theme import keeps only 0 to 15 and a pane would answer slot
20, the selected row's tint in fzf and lf, with the xterm cube's dark blue. A plain pane gets the
same five slots from a precmd hook in `dotfiles/zsh/.zshrc.custom`, keyed on `TERM_PROGRAM=rex`,
at every prompt. Both send `~/.config/rex/terminal-colors.zsh`, see Colours below.

When a float closes Rex focuses the last pane in the layout, not the one the key was pressed in.
A float also clears the calling pane's zoom, because Rex keeps a zoom only while the zoomed pane
has focus, and zooming again while the float is open pulls focus back out of it. So the action
reads whether the calling pane was zoomed and runs every tool inside `tools/return-to-caller`,
which focuses that pane again as the tool exits, while the float still has focus, and then zooms
it when it was zoomed. Both are skipped when focus has already left the float, as it does when
the finder opens a new tab. Behind an open float the layout shows unzoomed, and that cannot be
changed from here. A new tool needs nothing for this, the action wraps it.

Rex does not watch the file. After an edit run `rex config reload` from a Rex terminal, and
`rex config check PATH` validates a draft. `rex keymap` lists what the server loaded. A key
this file binds wins over the one the app ships with, and loses only to a shortcut recorded in
Rex's own Settings window.

## What the step does

`SETTINGS` is what Rex stores on the machine it was captured on, as `key | type | value`, and
the step writes each row only where a machine differs. Rex stores a setting only while it
differs from Rex's default and drops the key when it goes back, so the file is exactly what was
changed from the defaults. Never edit it by hand. Change a setting in Rex's Settings window, then
run `src/setup-rex.sh --capture`, which replaces the whole file, so a setting put back to its
default leaves it, and commit the result. On a machine where a setting was changed in Rex,
capture before running the step, never after, since the step writes the file's values back into
Rex and would undo the change. Window frames, the collapsed sidebar, the theme slots and Remote Control
are never captured.

## Colours

Rex owns its colours, painted from `theme/` like every other tool. `theme-map` points Rex's keys,
which are Ghostty's since Rex imports Ghostty's theme format, at roles, and `theme-emit` writes
three files under `.config/rex`, `themes/mdj-dark`, `themes/mdj-light` and `terminal-colors.zsh`,
the slots 16 to 20 the import drops, as escape sequences per half. `src/check-theme.sh`
regenerates them. The step imports the pair through Rex's own `client.theme.import`, and notices
a changed pair by its hash, kept in Rex's domain under `mdj-env.themesHash`. So a colour change
reaches Rex by running `src/check-theme.sh`, then this step from a Rex terminal, and the hook
picks up the new slots at the next prompt. Never point Rex at Ghostty's files, which a machine
without the `ghostty` piece does not have.

## Gotchas

Rex reads its settings when it launches. A value written while it runs shows only after Cmd+Q
and reopening, and `Cmd+=` or `Cmd+-` before that restart saves the old in memory size over the
new one. The Rex server runs apart from the app, so a restart keeps every session.

An import needs the app running with Remote Control on, in Settings under General, Client Info, and the
`rex` CLI, which Rex puts on PATH only in its own terminals. So run the step from a Rex terminal.
Without either the step leaves a closing note and still writes the settings.

An import reselects themes on its own, and once put the light slot back on Rex's stock theme
while importing the dark one. So the step always points both slots at the imported themes by
name afterwards. Importing a file already imported updates it in place and adds no copy.

The stored theme list is data under a key with dots in its name. `defaults read` cuts long data
short and `plutil` cannot address such a key, so the step reads it from an export with
PlistBuddy, and reads only each theme's name and id.

The sidebar text size is not a Rex setting. Rex follows the macOS one, System Settings,
Appearance, Sidebar icon size, `NSTableViewDefaultSizeMode` in the global domain, which also
sizes every other app's sidebar, so this module does not carry it.
