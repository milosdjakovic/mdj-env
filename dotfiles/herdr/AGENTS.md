# Herdr Configuration

**Backup.** Rex is the main terminal since 2026-12-07. This module is stowed and set up only where the `herdr` piece is on, off by default, and is changed only when asked. `decisions/terminal-stack.md`.

Configuration lives in `dotfiles/herdr/.config/herdr/config.toml` and the tools it opens live
beside it in `.config/herdr/tools/`. Stow symlinks both into `~/.config/herdr/`.

Prefix is `Alt-z`, the same as tmux, because both run on this machine and one prefix in the
fingers is worth more than avoiding the overlap. tmux is never modified to suit herdr.

Every change to `config.toml` needs `herdr server reload-config`. The running client does not
notice an edit on its own. A theme change needs more, see below.

History that used to live in this file, how each rule here was found and what was measured, is
in `decisions/herdr-module-history.md`.

## A session behind a pty proxy is invisible, and that is upstream's

herdr names the agent in a pane by listing one process group, the foreground group of the
pane's own terminal. A program that owns that terminal and runs the shell on a second one in
a session of its own, a shell front end, a tmux started inside the pane, anything of that
shape, leaves the agent in a group herdr never lists, and the pane never appears in the agents
panel. Nothing in the config here changes that. `decisions/iris.md` has the whole record and how
to recheck it after an upgrade. Read it before touching detection or before adding anything to
the shell that holds the terminal.

## What an agent row says

Two lines, where the agent is and then what it is. The first is the space and the tab, the tab
only when it was named, since a rule hides a label that reads as a number. The second is the
pane's name, only once the pane has been named, and the agent's name. A Claude session goes by
its session name there, which `statusline-command.sh` in the claude package reports to the pane
as herdr's display agent with `herdr pane report-metadata` and clears when there is none, so the
row falls back to claude. The session name is the `/rename` name or, without one, the title
Claude generated. Metadata is display only and never touches the pane's state, which is what
separates it from the hook `decisions/iris.md` removed. `decisions/herdr-sidebar.md` has what
was turned down.

## Popups: one window, one frame, one name

A popup is session modal. It takes every key including escape, it does not disturb the tiled
layout, and it closes when its command exits. Only one can be open at a time, so anything that
would open a second from inside the first restarts in place instead, with fzf's `become`, which
is what the finder's two toggles use.

A keybinding popup carries no title, so herdr labels its border with the word popup. A plugin
pane requires a title, and that is the only reason the tools are a linked plugin called
`mdj-tools` rather than keybinding popups. The titles are what the borders read.

So do not draw a border inside a popup and do not label one, since the frame already carries
the name. A header line inside a picker earns its place only when it says something the title
cannot, such as which way the toggles are set, never the tool's own name again.

## Escape closes everything

Escape closes every popup here, and a new one joins that or it does not ship. fzf exits on
escape by itself. lazygit does not, so `quitOnTopLevelReturn` is turned on for the herdr popup
alone, never globally. `tools/lazygit-popup.yml` holds the single line and `tools/lazygit.sh`
loads it through `LG_CONFIG_FILE` with the real config first and the overlay second, so the real
config survives and lazygit in tmux and in a plain terminal keeps its own behaviour. A later
file in that list wins.

## Never type into a busy pane

A popup has no pane of its own, so a tool that wants to leave something behind acts on the pane
the popup was opened over. Typing into that pane is only safe when the shell itself is waiting
for input, otherwise the text lands inside whatever is running, and a path typed into a coding
agent is submitted to it as a prompt. Herdr reports a free pane by giving the foreground process
group the same id as the shell, so `pane process-info` answers the question and that comparison
gates every write. A busy pane is left alone and the work opens as a new tab instead, with a
notification saying why.

## Notifications are herdr's toast

`[ui.toast] delivery` is `herdr`, so a notification is drawn inside the terminal by herdr, and
the tools are written for that value. The other values are `off`, `terminal` for a desktop
notification through the outer terminal, and `system` for the OS service. The finder's `ctrl-y`
ending and the busy pane fallback both report through a toast after the popup is gone, so it is
the only confirmation they have, and `off` would silently remove it.

## Context arrives two different ways

A keybinding popup is handed `HERDR_ACTIVE_PANE_ID` and `HERDR_ACTIVE_PANE_CWD` as environment
variables. A plugin popup is handed one JSON blob in `HERDR_PLUGIN_CONTEXT_JSON` instead, and
gets neither variable. `tools/context.sh` resolves both and every tool sources it, so a tool
works the same whichever way it is opened.

## Registration is not stow's job

Stow puts the plugin files in the home directory. Herdr keeps the registration in its own global
state, so a fresh machine has the manifest, the scripts and the keybindings and no plugin, and
every key fails silently. `src/setup-herdr-plugins.sh` links it after stow and is idempotent by
asking herdr what is registered.

Link, never install. Install is for GitHub sources and copies the files into a herdr managed
checkout, which forks them away from this repository and makes every later edit a reinstall.

`~/.config/herdr` is declared in this module's `NO-FOLD`, so it stays a real directory, herdr's
sockets, logs, session state and `plugins.json` stay in the home directory, and only
`config.toml` and `tools` are links back here. `plugins.json` records the absolute path of this
checkout, which is why `src/setup-herdr-plugins.sh` regenerates it on each machine rather than
the repository carrying it. `decisions/stow-folding.md` has the history.

## Reading a reload

`herdr server reload-config` reports diagnostics and they are the proof. A key that two things
want reports `prefix+X: kept keys.Y, disabled keys.command[N].key` and a status of partial, and
herdr resolves it in favour of the built in action. So binding a custom command to a key on
purpose and watching whether the conflict appears is how to tell whether a built in action
holds that key.

An empty string genuinely unbinds a built in action, including one the reference does not mark
optional. Deleting that empty line does not hand the key back, so a default you want has to be
written out in full.

## Do not walk the home directory

The finder starts at `$HOME`, and `tools/find.sh` cuts the machine chatter so it answers in about
a quarter of a second. What it cuts and reaches back into lives in `tools/find-scope`, not in the
script, because that differs between machines. Two verbs, `exclude` and `include`, everything
after the first space is the path, and an `include` that does not exist here is skipped, which
lets one file serve every machine. That file carries the reasoning for each line.

**Never traverse cloud provider storage.** Both roots are excluded, `Library/CloudStorage` for
every File Provider and `Library/Mobile Documents` for iCloud. Evicted files are dataless
placeholders and enumerating one blocks on the network, and eviction follows disk pressure, so a
machine that is fine today blocks months later. Do not try to detect it, it cannot be done, and
Spotlight needs this same list anyway. The Obsidian vault is the one thing reached back out of
iCloud, quick only because its directories are still materialised, so that is the line that
will block if that changes.

Anything new that scans broadly owes the same measurement before it ships.

## The palette

`prefix+space` opens `tools/palette.sh`, one list of every agent, space, tab, pane and session,
every herdr action with its key, every custom command here and every action another plugin
offers. `decisions/herdr-palette.md` has why it was written here and what was turned down.

**Rows.** A pane with an agent in it is listed once, as the agent. A tab with one pane is
listed once too, as the tab with that pane's command or path quiet beside its name, and a pane
only gets a row of its own beside other panes. Every row that stands for a pane reads the same
way. The title is what you call it, the middle is what it is doing now, an agent's conversation
topic or a shell's command or path, and the right is where it is, with an agent's state as a
word in a column of its own before it. The group says whether there is an agent inside, so
`agent` and `pane` stay apart. A pane you name goes by that name in all three places. herdr
reports `label` on a pane only once it has been named, so an unnamed pane has no such field.

**Order.** Agents come in the order they want you, blocked, done, working, idle. Spaces and
tabs keep the snapshot's order, which is their order on screen, and never their `number`,
since a moved tab keeps the number it had. The last five rows picked come first when nothing
is typed, skipping the one you are in. The row the palette was opened over says here.

**The history** is `recent-<session>` in `HERDR_PLUGIN_STATE_DIR`, one file per session since
ids belong to one server. It cannot live beside the script, since herdr runs the script through
the plugin link, so its folder is this checkout.

**Actions are data.** `tools/palette-actions` holds one line per action and its header says how
a line reads, the modes, run, confirm, api, shell, step and key, and the placeholders. Adding an
action is one line there and no change to the script. The key shown on a row is read from
herdr's defaults overlaid by `[keys]` here, so a rebinding shows up on the next open.

**The subject.** An action acts on the pane, tab and space its placeholders read, which is where
the palette was opened, or the selected row when a key from `tools/palette-keys` was pressed.
That file says which key does which action on which kind of row, `ctrl-r` rename, `ctrl-x`
close and `ctrl-p` prompt an agent, and the footer is built from it as the cursor moves, so it
only lists the keys that work on that row. `{input}` and `{label}` ask for a line of text,
`{label}` starting from the current name, and `{worktree}` a pick from the space's repository.

**The preview** shows the recent output of the pane a row stands for, an agent, a pane, or the
focused pane of a tab or space, five hundred lines from `herdr pane read`, following the end,
with carriage returns and trailing blank rows dropped and short output padded at the top so it
sits at the bottom. The wheel over the preview and shift with up and down go through
`palette.sh --scroll`, which counts the lines below the window in a directory the run removes on
exit and stops a scroll at either end, since fzf would scroll the last line to the top. Other
rows hide the preview, and `ctrl-/` hides it by hand. A full screen agent such as Claude keeps
its conversation off herdr's scrollback, so its preview is its screen and nothing more. The
flags `--preview`, `--focus` and `--scroll` return before the snapshot and rows are built, which
keeps them fast.

**What herdr's CLI lacks** goes to its socket. Moving a tab, clearing a pane and editing
scrollback are API methods with no command, so the `api` mode writes one JSON line to
`HERDR_SOCKET_PATH` with `nc` and reports a refusal. `tab.move` takes the slot the tab is
inserted before, counted before it is lifted out, which `{tab_slot_left}` and
`{tab_slot_right}` work out.

**What only herdr's window does** stays a key hint. Help, settings, detach, the space picker,
go to, resize mode, last pane and cycling panes exist only in the client, and `command.invoke`
only takes ids herdr hands its own client. This module drives herdr through herdr's CLI and
socket alone and never through another program pressing keys, so a rename is our prompt and
these rows say which key to press.

**Work that outlives the popup.** A custom command, a plugin action, a socket request and a
shell action all start detached and give the palette 0.3 seconds to close first, since herdr
refuses a second popup with `ui_busy`. Detached means a process group of its own, through
`set -m`, because closing a popup ends its whole process group. A new agent goes through
`tools/new-agent.sh`, which splits and then retries the start, since a fresh split is not yet
the available shell `agent start` requires.

**Pane focus.** herdr cannot focus a pane by its id, only step to a neighbour. So a pane row
focuses the pane's tab, asks `pane neighbor` which pane has the target beside it, and steps once
from there.

**Testing.** `test/palette-test.sh` runs every kind of pick against a headless server of its
own, with a scripted fzf and a wrapper that records notifications, and removes the session on
the way out. Run it after changing the palette and after upgrading herdr, since the palette
reads the shape of herdr's output. It leaves out new agent and edit scrollback. A popup opens in
a headless session too, so anything that has to happen as a popup closes can be probed by
linking a throwaway plugin whose pane does just that, then unlinking it.

## Current keys

`space` the palette. `g` the built in session navigator, herdr's `goto`. `t` is `last_pane`,
back and forth across tabs and spaces. `alt+1..9` is `focus_agent` and `ctrl+1..9` is
`switch_workspace`, both unset by default, so a bare digit is a tab, alt an agent and ctrl a
space. `decisions/herdr-navigation-keys.md` has the reasons. `alt+g` lazygit, in the repository
the pane sits in, falling back to the recent list lazygit keeps for itself. `f` the fuzzy
search. `alt+f` lf, with every key working, since lf runs its pickers in its own terminal.

Inside the fuzzy search, enter opens the chosen place and `ctrl-y` closes with its absolute path
on the clipboard, and the notification names the path. It is `--expect`, so fzf prints the key
first and the selection after and both endings share one parse. `decisions/herdr-finder-keys.md`
has why that key.

The keys and the toggle states are a `--footer`, pinned to the bottom edge, ruled off by the
line fzf already draws, which is a separator rather than a second frame. A line that explains
why a picker appeared at all stays a header, as in the lazygit fallback.

## Picker colours

The pickers read `~/.config/fzf/fzfrc`, the options file every fzf reads at launch through
`FZF_DEFAULT_OPTS_FILE`, which the zsh package exports and the tmux config sets in its server. A
popup inherits the environment the herdr server froze at start, which holds only that path, and
fzf rereads the file each launch, so an edit reaches the next popup with no restart. A server
started before the file existed needs one restart. `footer` has its own colour and does not
follow `header`, so `footer:4` is named in the file.

Every picker colour is a palette slot. fzf's current row is slot 20, the selection tint, behind
the ordinary ink, with slot 4's solid purple as the pointer. Slot 17 is the secondary line,
which the footer reads. Ghostty's `theme-map` declares those slots per half, so a theme switch
repaints them and nothing watches anything. `decisions/fzf-appearance-colour.md` has the history.

## Where the theme comes from, and how to reload it

The two `[theme.custom.*]` tables in `config.toml` are generated and must not be edited by hand.
The colours live in `theme/palettes` at the repository root, and `theme-map` at this package
root says which herdr token takes which role, with the reason beside each one that is not
obvious. `theme-emit` beside it rewrites the span from the `[theme.custom.dark]` header to the
`[keys]` header in place and copies every other byte through, because herdr has no include. Run
`src/check-theme.sh` after changing a colour or a role, review the regenerated tables, and
commit them. `theme/AGENTS.md` has the whole contract.

Three roles exist because of this module. `highlight` is `selection_bg`, the navigate cursor
row, purple on dark and a neutral grey on light, because a tinted bar on the light page reads as
a lilac slab. `subtext` is `subtext0`, the ink stepped back for a row that is not selected.
`fill` is `accent`, the primary purple on dark and that purple darkened on light, because the
chip carries a label painted in `panel_bg`. `active_row_bg` takes `selection` on dark and
`surface` on light, the same purple against neutral split.

**The theme is client local**, so `herdr server reload-config` reports applied and repaints
nothing. A theme change needs a detach and reattach, `prefix+q` then `herdr`, which keeps every
pane since panes live in the server. Never read an applied status as proof of a theme change.

## Which theme token paints what

The config reference describes only three of its nineteen colour tokens, so this map was probed
off the screen. `decisions/herdr-theme.md` has how.

Surfaces. `accent` is the active tab background. `surface0` is the inactive tab background,
and `reset` there gives it the terminal background. `surface_dim` is the borders, the left edge
and the divider between agents and spaces. `active_row_bg` is the active space and focused
agent row. `selection_bg` is the Navigate-mode cursor row. `sidebar_bg` is the whole sidebar,
not the highlighted row, and omitting it leaves the sidebar on the terminal background, which
is almost always what is wanted.

Text. `text` is the selected sidebar row's label. `subtext0` is the primary label on
unselected space and agent rows. `mauve` is the secondary line, and only on a highlighted
space, not on an agent. `overlay0` is the muted headings, the words new, menu, agents,
grouped and spaces, and the secondary line on a space that is not highlighted. `overlay1` is
the plus and the label of an unfocused tab, but only one that has been renamed.

Status. `green` is the idle agent's empty circle and `yellow` is the working agent's.

`panel_bg` governs the whole design. It is the panel background, it backs the popup border, and
it is also the active tab's label, so no token sets that text. A fill close to the background
hides its own label, so the active tab is made readable by pushing the fill away from the
background. That is why the active tab is an inverted chip, and why the focused sidebar row
follows it.

`surface1`, `blue`, `red` and `peach` painted nothing visible in the layouts probed, so those
four are free.

## Dim is an attribute, not a colour

herdr draws an entry marked `dim` in its token colour with the terminal's faint attribute set,
and Ghostty renders that at `faint-opacity`, 0.5 by default. No token value can level it. On the
light half `overlay0` and `overlay1` both take the `overlay` role, so two pieces of chrome that
differ in lightness there differ by attribute, not colour.

Two entries in the default agent layout carry the flag, the agent name on the second row and
the tab name on the first. Both are levelled through `ui.sidebar.agents.rows`, where an entry
may be a bare token name or a style table of `token`, `fg`, `bold`, `dim` and `rules`, so
`"agent"` becomes `{ token = "agent", dim = false }` and likewise for `"tab"`.
`ui.sidebar.spaces.rows` is the matching key for the other section and is left alone. To tell
which entry on a row is which, read `herdr api snapshot` rather than the screen, since it names
the workspace and tab labels for every agent.

The tab bar is dimmed the same way and has no config lever, short of Ghostty's global
`faint-opacity`. It needs none, because herdr dims a tab that was never named, not a number.
A tab created by accepting the prompt's proposed number counts as unnamed even though `herdr tab
get` shows that label, and renaming it to the same label settles it.
