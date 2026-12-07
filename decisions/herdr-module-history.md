# Herdr module history

Status. The history that used to sit in `dotfiles/herdr/AGENTS.md`, kept verbatim here so that
file can hold only current rules. Topics with their own file keep their history there.

## Now

`dotfiles/herdr/AGENTS.md` holds the current rules for the herdr module, a backup since
2026-12-07. This file holds the measurements, the stories of how each rule was found and the
approaches turned down along the way, moved out of it when it was cut. Theme history went to
`herdr-theme.md`, fzf colour history to `fzf-appearance-colour.md` and the folding history to
`stow-folding.md`.

## Rejected

- Before 2026-12-07, a border or label drawn inside a popup, with fzf's `--border-label`, since
  the popup frame already carries the name. See the log.
- Before 2026-12-07, detecting evicted cloud files during the finder's walk, with
  `--one-file-system`, mount type tests or a deadline, since evicted files sit on the same
  filesystem and fd buffers into a pipe. See the log.
- Before 2026-12-07, Spotlight in place of the walk, ten times slower and needing the same
  exclude list. See the log.
- Before 2026-12-07, shift and enter or `ctrl-c` for the finder's copy ending. See the log and
  `herdr-finder-keys.md`.

## Log

### 2026-12-07 18:30

2026-12-07 18:30, moved verbatim from dotfiles/herdr/AGENTS.md when it was cut to current rules:

**A session behind a pty proxy is invisible, and that is upstream's**

herdr names the agent in a pane by listing one process group, the foreground group of the
pane's own terminal. A program that owns that terminal and runs the shell on a second one in
a session of its own, a shell front end, a tmux started inside the pane, anything of that
shape, leaves the agent in a group herdr never lists, and the pane never appears in the agents
panel. Nothing in the config here changes that, and a hook that announced the pane was tried
and made things worse. The whole record, the herdr version it was measured at, the upstream
pull request that was closed unread, and how to recheck it after an upgrade, is
`decisions/iris.md`. Read it before touching detection or before adding anything to the shell
that holds the terminal.

**The popup surface, and its one rule**

A popup is session modal. It takes every key including escape, it does not disturb the tiled
layout, and it closes when its command exits. Only one can be open at a time, so anything that
would open a second from inside the first has to restart in place instead. fzf's `become` is
the tool for that, and it is what the finder's two toggles use.

The rule that everything else follows from is that a popup is one window, so it gets one frame
and one name.

**Naming, and why these are a plugin**

A keybinding popup carries no title. It takes a key, a type, a command, a description and two
sizes, and nothing else, and the description only ever appears in the help panel on `prefix+?`.
So herdr labels the border with the literal word popup and there is nothing to change.

A plugin pane requires a title. That is the only reason the tools are a linked plugin
called `mdj-tools` rather than keybinding popups. The titles are what the borders read.

The consequence for anything new is direct. Do not draw a border inside a popup and do not
label one. The frame is already there and it already carries the name, so a second one is the
same name twice around the same window. This was written the wrong way first, with fzf's
`--border-label` naming the picker back when a command popup had no title to give it, and the
two frames survived the conversion until the nesting was visible on screen.

The same applies to text that repeats the title. A header line inside the picker earns its
place when it says something the title cannot, such as which way the toggles are set, and not
when it says the tool's own name again.

**Escape closes everything**

Escape closes every popup here, and a new one joins that or it does not ship. Uniformity is the
whole point, since a surface where one window out of three needs a different key to leave is a
surface you have to think about.

fzf exits on escape by itself. lazygit does not. Escape there means go back one level and does
nothing at the top, so lazygit alone needed `q`. It has `quitOnTopLevelReturn` for exactly this
and it is off by default.

Turn it on for the herdr popup alone, never globally. `tools/lazygit-popup.yml` holds the single
line and `tools/lazygit.sh` loads it through `LG_CONFIG_FILE` with the real config first and the
overlay second, so everything in the real config survives and lazygit in tmux and in a plain
terminal keeps its own behaviour. A later file in that list wins.

**Never type into a busy pane**

A popup has no pane of its own, so a tool that wants to leave something behind acts on the pane
the popup was opened over. Typing into that pane is only safe when the shell itself is what is
waiting for input. Otherwise the text lands inside whatever is running, and a path typed into a
coding agent is submitted to it as a prompt, which is how this was found.

Herdr reports a free pane by giving the foreground process group the same id as the shell, so
`pane process-info` answers the question and that comparison gates every write. A busy pane is
left alone and the work opens as a new tab instead, with a notification saying why.

**Where a notification actually appears**

`[ui.toast] delivery` decides that, and the tools here depend on the answer rather than being
indifferent to it. herdr's own default config names four values, `off` disables pop ups,
`herdr` draws an in app toast, `terminal` asks the outer terminal for a desktop notification,
and `system` asks the OS notification service directly.

It is `herdr` here, so a notification is drawn inside the terminal by herdr itself. That is the
value the tools are written for. The finder's `ctrl-y` ending copies a path and says so, and
its busy pane fallback explains why the work opened in a new tab, and in both cases the popup
is already gone by the time the message arrives, so the toast is the only confirmation there
is. A desktop notification would work too and would arrive outside the window the work happened
in, and `off` would silently remove the only feedback those two endings have.

**Reading a reload**

`herdr server reload-config` reports diagnostics and they are the proof, not decoration. A key
that two things want reports `prefix+X: kept keys.Y, disabled keys.command[N].key` and a status
of partial, and herdr resolves it in favour of the built in action rather than the custom
command.

That makes the empty diagnostics list a test rather than a formality. Binding a custom command
to a key on purpose and watching whether the conflict appears is how to tell whether a built in
action really holds that key.

Two things that look obvious and are not. An empty string genuinely unbinds a built in action,
including one the reference does not mark optional. And deleting that empty line does not hand
the key back, so a default you want has to be written out in full. Both were found the same way,
with the probe above.

**Do not walk the home directory**

The finder starts at `$HOME`. A plain walk from there reports a hundred and sixty three thousand
folders and takes seven and a half seconds, which is not a picker. `tools/find.sh` cuts the
machine chatter and answers in about a quarter of a second.

What it cuts and what it reaches back into lives in `tools/find-scope`, not in the script, because
that answer differs between machines while the logic does not. Two verbs, `exclude` and `include`,
everything after the first space is the path so a space needs no quoting, and an `include` that
does not exist here is skipped rather than refused, which is what lets one file serve every
machine. That file carries the reasoning for each line.

**Never traverse cloud provider storage.** macOS puts all of it under exactly two fixed roots,
`Library/CloudStorage` for every third party provider through the File Provider API and
`Library/Mobile Documents` for iCloud. They are the same on every Mac and independent of which
accounts exist, so excluding the pair is a rule rather than a patch. Only the first was here
once, and the missing twin is what made this picker unusable: evicted files are dataless
placeholders and enumerating one blocks on the network, so with Optimize Mac Storage on the walk
never finished and the first two thousand rows alone took a minute and a half at zero percent CPU.

That is not one machine's bad luck, which is the reason it is written down. Eviction follows disk
pressure, so a machine where everything is downloaded today starts blocking months later and the
picker looks like it broke by itself.

Do not try to detect it, it was checked and it cannot be done. Evicted files sit on the same
device and the same filesystem as everything else, so `--one-file-system`, mount type tests and
any "is this remote" predicate are blind to them. A deadline fails too, since fd buffers when its
output is a pipe and the blocked threads starve the stream. Spotlight does answer without
blocking, because it reads its own index, and it is ten times slower and returns everything, so it
needs this same list anyway.

The Obsidian vault is the one thing reached back out of iCloud, one container out of a hundred and
ninety four, which costs 0.025s rather than the whole tree. Its own files are evicted too and it
is quick only because the walk reads directories and those are still materialised, so if that ever
changes this is the line that will block.

Anything new that scans broadly owes the same measurement before it ships.

**The palette**

`prefix+space` opens `tools/palette.sh`, one list of every agent, space, tab, pane and session,
every herdr action with its key, every custom command here and every action another plugin
offers. `decisions/herdr-palette.md` has why it was written here rather than installed, the
four published palettes it was compared against, and everything turned down since.

**The preview** under the list shows the recent output of the pane a row stands for, an agent,
a pane, or the focused pane of a tab or space, five hundred lines read with `herdr pane read`
in under ten milliseconds, following the end, with carriage returns and trailing blank rows
dropped, and output shorter than the window padded at the top so it sits at the bottom, since
fzf otherwise draws it from the top and leaves the window empty below, which an agent's screen,
often shorter than the window, always showed. fzf also lets a preview scroll until its last line
reaches the top, leaving the window empty beneath it, and neither offers a setting against it
nor says where the preview is scrolled to. So the wheel over the preview and shift with up and
down go through `palette.sh --scroll`, which counts the lines below the window in a directory
the run removes on exit and stops a scroll at either end. Other rows hide the preview, and
`ctrl-/` hides it by hand. A full screen agent such as Claude keeps its conversation off herdr's
scrollback and draws for its own pane's size, so its preview is that screen, cut or padded to
the window, and nothing more. The script answers fzf through flags at its top, `--preview`,
`--focus` and `--scroll`, which return before the snapshot and the rows are built, and that is
what keeps them fast.

**Current keys**

`space` the palette, whose agent rows replaced the flat agent picker that was on `a`. `g` the built in session navigator, herdr's `goto`. `t` is `last_pane`, back and forth across tabs and spaces. `alt+1..9` is `focus_agent`, which is unset by default and so looked broken. `ctrl+1..9` is `switch_workspace`, also unset by default, so a bare digit is a tab, alt an agent and ctrl a space. `decisions/herdr-navigation-keys.md` has the reasons. `alt+g` lazygit, in the repository the pane
sits in, falling back to the recent list lazygit keeps for itself. `f` the fuzzy search. `alt+f`
lf, with every key working, since lf runs its pickers in its own terminal.

Inside the fuzzy search, enter opens the chosen place and `ctrl-y` leaves with its absolute path
on the clipboard instead. It is `--expect` rather than a binding that copies in place, because a
picker that has answered should close, and fzf then prints the key it left on first and the
selection after, so both endings share one parse. The key itself is the one fzf allows. Shift and
enter reads more naturally and fzf rejects the name outright, and `ctrl-c` is how fzf aborts, so
taking it would cost an exit. Nothing on screen says a copy happened once the popup is gone, so
the notification is the only confirmation there is and it names the path it took.

The keys and the toggle states are a `--footer`, so they sit pinned to the bottom edge rather
than riding above the list where a header puts them. fzf rules the footer off with the same
horizontal line it already draws under the match counter, which leaves the window ruled at both
ends and is a separator rather than a second frame, so the one border rule above still holds. A
line that explains why a picker appeared at all is different and stays a header, which is where
the lazygit fallback keeps its own, since that is read before anything else rather than referred
back to while picking.

**Where the colours come from, and how to reload them**

The two `[theme.custom.*]` tables in `config.toml` are generated and must not be edited by hand.
The colours live in `theme/palettes` at the repository root, and `theme-map` at this package
root says which herdr token takes which role, with the reason beside each one that is not
obvious. `theme-emit` beside it rewrites the span from the `[theme.custom.dark]` header to the
`[keys]` header in place and copies every other byte of the config through, because herdr has
no include and the tables have to sit inside a file that is otherwise hand written. Run
`src/check-theme.sh` after changing a colour or a role, review the regenerated tables, and
commit them. `theme/AGENTS.md` has the whole contract.

Three roles exist because of this module and every palette answers them. `highlight` is
`selection_bg`, the navigate cursor row, and it is what the iris menu bar read too while iris was here, purple on
the dark half and a neutral grey on the light one because a tinted bar on the light page reads
as a lilac slab. fzf's bar was a neutral on both halves instead, slot 16 in Ghostty's map, until 2026-11-16, and is the purple selection tint on slot 20 now. `subtext` is `subtext0`, the ink stepped back for a row that
is not selected. `fill` is `accent`, the primary purple on dark and that purple darkened on
light, because the chip carries a label painted in `panel_bg` and a block wants more room than
a letter. `active_row_bg` takes `selection` on dark and `surface` on light, which is the same
purple against neutral split, and the map says so beside it.

The theme is client local, so `herdr server reload-config` reports applied and repaints
nothing. A theme change needs a detach and reattach, `prefix+q` then `herdr`, which keeps every
pane since panes live in the server. The full explanation is at the end of the dim section
below, and reading an applied status as proof of a theme change is the mistake it exists to
stop.
