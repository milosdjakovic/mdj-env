# Tmux Configuration

**Backup.** Rex is the main terminal since 2026-12-07. This module is stowed and set up only where the `tmux` piece is on, off by default, and is changed only when asked. `decisions/terminal-stack.md`.

Configuration lives in `dotfiles/tmux/.tmux.conf` with helper scripts in `dotfiles/tmux/.tmux/scripts/`. Stow symlinks everything to `~/.tmux.conf` and `~/.tmux/scripts/`.

Prefix is `Alt-z` with `Alt-Z` as secondary for caps lock tolerance.

## Binding conventions

Every custom prefix binding must include `-N "description"` so it appears in `tmux list-keys -N`. The `?` binding shows a searchable cheat sheet of all noted bindings via fzf.

## Priority system

`tmux list-keys` outputs bindings alphabetically by key, which scatters the most used bindings among navigation and resize keys. The `[p:N]` priority tag controls visual order in the `?` cheat sheet so the most important bindings appear at the top regardless of which key they are bound to.

Custom bindings use a `[p:N]` prefix in their `-N` note, for example `-N "[p:1] Tmux actions (tmux-fzf)"`. The cheat sheet sorts prioritized bindings by N first, then appends unprioritized bindings. The `[p:N]` tag is stripped before display using sed so the user only sees the clean description.

When adding a new binding, pick a priority number that places it in the right group. Do not duplicate priority numbers. The one exception is a family of sibling bindings that are one feature spread across several keys, where a shared number is what keeps them adjacent in the cheat sheet instead of scattering the feature across the list. The nine session jump keys are the only family so far, and they all carry `[p:11]`. The current assignments are listed below.

### Priority assignments

0. Launcher / command palette (`Space`)
1. Tmux actions via tmux-fzf (`m`)
2. Tmux management menu (`M`)
3. Lazygit popup (`g`)
4. File explorer popup (`b`)
5. Switch to last window (`a`)
6. Switch to last session (`e`)
7. Sessions fzf switcher (`s`)
8. Recent repos & worktrees lazygit (`G`)
9. Repos & worktrees picker (`r`)
10. Sessions tree view (`S`)
11. Jump to session by number (`M-1` through `M-9`)
13. Previous session (`M-p`)
14. Next session (`M-n`)
15. Move session left (`M-P`)
16. Move session right (`M-N`)
17. Previous window (`p`)
18. Next window (`n`)
19. Previous pane (`O`)
20. Next pane (`o`)
21. Move window left (`P`)
22. Move window right (`N`)
23. Select pane left (`h`)
24. Select pane down (`j`)
25. Select pane up (`k`)
26. Select pane right (`l`)
27. Resize pane left (`H`)
28. Resize pane down (`J`)
29. Resize pane up (`K`)
30. Resize pane right (`L`)
31. Zoom/unzoom pane (`z`)
32. Split pane horizontally (`"`)
33. Split pane vertically (`%`)
34. New window (`c`)
35. Show all keybindings (`?`)
36. Scratch shell popup (`` ` ``)
37. Search explorer tags (`t`)
38. Find files globally (`f`)
39. Find files in pane working dir (`F`)

## Switching and moving, one modifier apart

Windows and sessions share one scheme rather than two unrelated ones. Plain `n`/`p`
switches windows, `M-n`/`M-p` (option) switches sessions, `N`/`P` (shift) moves the
current window left or right, and `M-N`/`M-P` (option+shift) moves the current session
left or right. The rule is just the two modifiers composing: option means session
instead of window, shift means move instead of switch. Nothing about `n` or `p`
themselves changes meaning, only what's layered on top of them.

Window move is `swap-window` against the adjacent index. Session move is
`session-index.sh --move`, the session-strip equivalent, and is what makes the
session order in that strip persistent and user-orderable rather than always
re-sorted alphabetically, see below.

Plugin bindings (tpm, yank, resurrect, sensible) do not use priority tags and appear after all prioritized bindings.

## FZF switchers

Sessions (`s`) use fzf in a `display-popup`, sorting by last used and excluding the current session. `S` opens the native tmux tree view.

## FZF search popups

Tags (`t`), files (`f`), and files globally (`F`) open fzf in a popup. Tags reads from the file explorer via `~/.tmux/scripts/fzf-tags.sh`, which asks `explorer.sh --tags` for plain paths and never knows which explorer it is. File search uses fd with process substitution (via `~/.tmux/scripts/fzf-files.sh`) so fzf exits instantly without waiting for fd to finish traversing.

Four actions are available inside every finder popup, all selected by the key you press to leave fzf rather than by separate top-level bindings. Enter copies the selected path to the clipboard. `^v` opens the file or folder in nvim inline in the same popup, replacing the script process via `exec nvim`, so the popup closes when nvim exits. `alt-v` opens it in a new tmux window with the right cwd, and the window auto-closes when nvim exits because tmux's default `remain-on-exit` is off. `^b` hands the path to the file explorer through `explorer.sh --reveal`, chosen to match the `prefix+b` mnemonic, and it takes over the popup by the same `exec` move as `^v` rather than opening a second one, which tmux refuses while a popup is on screen. Its hint reads the explorer's name from the adapter, so it shows `^b lf` today and renames itself with the adapter. Files and folders are both supported by every action. The branching is implemented with fzf's `--expect=ctrl-v,alt-v,ctrl-b` flag, which prints the pressed key as the first line of fzf's output.

Popup size is 90% x 90% so inline nvim has room comparable to the lazygit and file explorer popups. The smaller 80 x 70% sizing was kept only on read-only popups (sessions list, cheat sheet) where extra height would just be empty space.

## FZF launcher (command palette)

`prefix+Space` opens a command palette showing all available tools and actions. The launcher script lives at `~/.tmux/scripts/fzf-launcher.sh`.

Entries are defined in a pipe-delimited data section at the top of the script. Each line has four fields: `category|display_key|description|command_id`. The display key is what the user sees (e.g. `prefix+g`), or `---` if no direct binding exists. The command ID maps to a case in the `execute_cmd` function which handles the actual tmux command. This separation avoids quoting issues with complex tmux commands in the data section.

To add a new entry, add a line to the `ENTRIES` variable with the correct category, key, description, and a new command ID, then add a matching case to `execute_cmd`.

Categories are toggled via keyboard shortcuts in the fzf header, using the same `become()` pattern as the scoped fzf switchers and lf fzf-find. The active category shows in brackets. Available categories are `tools` (popup apps like lazygit, the file explorer, scratch shell, tag/file search), `nav` (session switcher and tree view), and `tmux` (session management, config reload, plugin operations). The default view shows all.

The pane's working directory is passed as `$PANE_PATH` from the `.tmux.conf` binding since `#{pane_current_path}` does not resolve inside a popup. Commands that need a working directory (lazygit, the file explorer, scratch) use this variable.

## File explorer

Opened by `prefix+b` and from the launcher, where it shows as `File explorer popup (lf)` with the name computed at open time from `~/.tmux/scripts/explorer.sh --name`, so switching explorers renames the entry automatically. The same name fills the tag picker entry.

The design splits a rigid interface from a swappable adapter, the same shape as the VPN popup. `explorer.sh` is the whole interface and never names an explorer. All explorer specifics live in `explorer/<adapter>.sh`, selected by `EXPLORER_ADAPTER` at the top of `explorer.sh` (default `lf`). An adapter defines four functions. `explorer_name` prints a human label. `explorer_argv` prints the command one argument per line, so an argument may contain spaces and the interface never word splits a string. `explorer_needs_nested_session` returns 0 when the explorer opens popups of its own, which makes the interface wrap it in a nested tmux session, and 1 when it runs directly. `explorer_tags` prints every tagged path, one absolute path per line, and an explorer without such a feature prints nothing, which leaves the tag picker simply empty.

The interface offers four subcommands. `--name` is the label. `--open [dir]` resumes the explorer where it was left, or starts it at the directory when nothing is running, which is what `prefix+b` and the launcher do. `--reveal <path>` starts it showing one path, a file or a directory. `--tags` is the normalized path list. Every caller goes through these and none of them knows which explorer is configured, the `prefix+b` binding, the launcher, `fzf-files.sh`, and `fzf-tags.sh`. Adding an explorer is a new file in `explorer/` plus one line at the top of `explorer.sh`, and a line in `DEPENDENCIES` naming the new binary.

`--open` and `--reveal` differ in one deliberate way. `tmux new-session -A` attaches to an existing session and ignores both the working directory and the command, so the persistent `~files` session means a second `--open` resumes the kept place rather than honouring the directory it was handed. That is right for `prefix+b`, where resuming is the point. It is wrong for `--reveal`, where being taken to a specific path is the entire request, so `--reveal` kills any running session first and starts a fresh one at the target. The cost is real and worth knowing, using `^b` from a picker discards wherever the explorer was last sitting. Reveal also passes the target to the explorer as a trailing argument, which is why the contract asks an adapter for a command that accepts an optional path, and it is what puts the cursor on the file rather than only on its folder.

The lf adapter knows lf's tag file lives under the XDG data directory and that its format is `path:X` with a single character tag, so it strips the trailing marker and hands back plain paths. It names the binary rather than pathing to it, and keeps an `LF` environment override so the contract can be exercised against a stub.

## VPN control popup

Reached only from the launcher, shown as `VPN service (Mullvad)` where the provider name is dynamic. It has no direct binding. The launcher computes the label at open time by calling `~/.tmux/scripts/fzf-vpn.sh --name`, so switching providers renames the entry automatically.

The design splits a rigid interface from a swappable adapter. `fzf-vpn.sh` is the whole interface and never talks to a VPN directly. It asks the active adapter for normalized values and lays them out identically for any provider. All VPN specifics live in `vpn/<adapter>.sh`, selected by `VPN_ADAPTER` at the top of `fzf-vpn.sh` (default `mullvad`). An adapter defines six functions, `vpn_name`, `vpn_status`, `vpn_connect`, `vpn_disconnect`, `vpn_locations`, and `vpn_set_location`. Each may run several CLI commands to produce one normalized answer. `vpn_status` emits `STATE<TAB>LOCATION<TAB>RELAY<TAB>TARGET_ID` with STATE being `connected` or `disconnected` and TARGET_ID identifying the configured relay so the active row can be marked, and `vpn_locations` emits `DISPLAY<TAB>ID` rows where ID is opaque to the interface and handed back verbatim to `vpn_set_location`. To add a provider, copy `vpn/_template.sh`, implement the six functions, and point `VPN_ADAPTER` at it.

The popup is a single fzf instance that never auto closes. The header is one line, provider then state then location and relay, with the state word in bright white. The bottom border carries the state-aware verb, disconnect when up and connect when down. The body is the searchable location list, and the currently configured relay is marked with a trailing ` <` so it reads the same whether or not the cursor is on it. Selecting a location runs `vpn_set_location` and connects, and `ctrl-space` toggles connect or disconnect. Both actions use fzf `execute-silent` with `reload` and `transform-header` plus `transform-border-label`, so the command runs, the list re-marks the new active row, the header and border rebuild from fresh adapter data, and the popup stays open. It closes only on `ctrl-c` or `ctrl-d`, leaving every printable key free for the search. Actions block briefly while the adapter waits for the tunnel so the refreshed status reads accurately.

## Keep-awake control popup

Reached only from the launcher, shown as `Keep awake` and, when a keep-awake is active,
`Keep awake (ACTIVE, indefinite)` or `Keep awake (ACTIVE, until 16:45)`. The launcher computes
the suffix at open time with `~/.tmux/scripts/fzf-caffeinate.sh --summary`.

It mirrors the VPN popup shape, a single fzf instance that never auto closes, a one-line status
header with the state word in bright white, a state-aware bottom border, and a body list whose
active row is marked with a trailing ` <`. Four actions. Indefinite keeps the Mac awake with no
timeout. For a duration keeps it awake for N hours and minutes. Until a time keeps it awake until
an HH:MM within the next 24h. Disable stops any active keep-awake. Enter is bound to fzf's
`transform`, so the script applies the highlighted action and decides the follow-up, clear and
reload on success or a header refresh on failure, and the popup stays open. It closes only on
`q`, `ctrl-c`, or `ctrl-d`, and `q` is free because the restricted charset never needs it.

There is no swappable adapter, because macOS has one backend, the `caffeinate` binary, so the
interface and mechanism live in one file. A keep-awake is one detached `caffeinate -d -i -s`
process, preventing display, idle, and system sleep (`-s` holds only on AC power). A state file
under `$TMPDIR` records its pid, mode, and end epoch so status survives across popup opens, and a
dead pid clears the file so a self-exited timer reads as inactive. Timed modes pass
`-t <seconds>`. The duration parser requires a unit and accepts `1h30m`, `45m`, or `5h` but not a
bare number, and an until time already passed today rolls to tomorrow.

fzf search is `--disabled`, so the query is a free input field for the duration or HH:MM, the
four rows never filter, and the arrows still move. A `change` binding runs `transform-query`
through the script to strip input to the charset the focused row allows, digits with `h` and `m`
for a duration, digits and colon for a time. A `focus` binding clears the field when you move
rows, and re-renders the dim gray format hints dark on the focused row, since fzf keeps an ANSI
foreground on the current line, emitting a `reload` plus a `pos()` from the row index because
`reload` otherwise resets the cursor to the top. On enter the value is validated, and an invalid
one, like `12:45` for a duration, shows as a red INVALID header line with the input left in
place. The message lives in a second temp file beside the state file and clears on the next
keystroke, a successful apply, and popup open. A valid apply clears the input.

## Popup apps and the nested session approach

tmux `display-popup` does not support `allow-passthrough` because popups have no real pane, and
apps that send passthrough escape sequences, like yazi, crash (tmux issue 4329, yazi issue 2308).
lf is the configured explorer because it does not need passthrough, which is a real constraint
on any adapter written for the explorer contract above.

Popups also cannot nest. A second `display-popup` from within a popup targets the outer client.
A nested tmux session (`~files`) inside the popup creates a real pane, which allows sub-commands
to open their own popups. lf's sub-commands are lf's own `${{ }}` commands so lf works in any
multiplexer, `dotfiles/lf/AGENTS.md` has why, and its adapter still answers yes to
`explorer_needs_nested_session` because the persistent session is what lets `prefix+b` resume lf
where it was left. The session name and the wrapping both live in `explorer.sh`, since they are
tmux mechanism rather than explorer knowledge.

Lazygit runs in a plain popup without a nested session because it does not need passthrough or sub-popups.

The recent repos picker (`G`) needs two popups of different sizes, a small fzf picker followed by a full size lazygit. The binding uses `run-shell -b` instead of `display-popup -E` so the script runs outside any popup. fzf opens its own small popup via `fzf --tmux center,60%,50%`, and after fzf exits the script calls `tmux display-popup -w 90% -h 90% -E lazygit` so lazygit gets the same size as `prefix+g`. Chaining popups from inside a popup would fail because tmux refuses to open a second popup while one is already on screen.

## Passthrough

`allow-passthrough` is set to `all` (not `on`). The `all` setting enables passthrough from any pane, not just the active one. The `update-environment` entries for `TERM` and `TERM_PROGRAM` ensure these variables are refreshed when attaching to an existing session from a different terminal.

Changing `allow-passthrough` requires a full tmux server restart (`tmux kill-server && tmux`), not just a config reload.

## Escape time

`escape-time` is set to 0 (overriding tmux-sensible's default of 10ms). This eliminates tmux's delay when processing the Escape key, which matters for nested popups where the delay would compound across layers.

## Status bar

How the bar arrived at this shape, and the looks it tried first, are in
`decisions/tmux-module-history.md`.

The bar itself never takes a background. State is said on the current entry instead, the one
item the eye is already on.

The current entry on both rows is a filled block, one background colour behind the index and
the name with a space of padding at each end, and no end caps. It is grey normally, green under
prefix, and yellow in copy mode, with black text on either signal colour. Prefix takes priority
over copy mode. Everything else on the line stays plain white through all three states, with no
grey tier between entries.

The last used entry on both rows is underlined. On the window row the underline is written
inline in `window-status-format` rather than through `window-status-last-style`, because that
style covers the padding too and the rule would run into the block beside it.
`window-status-separator` is emptied and the gap between entries lives in `window-status-format`,
so the block's own padding is the only space touching it.

Four options carry the colours. `@pill_hot` is true whenever the block has taken a signal colour,
which is exactly when its text must go black. `@pill_bg` holds the three way colour choice and
`@pill_fg` the readability rule that follows from it, so the formats that draw a block name a
colour and never repeat the conditional. `@pill_grey` holds the resting colour, `colour16`, a slot
Ghostty's `theme-map` declares as the bar under the current row, the same one fzf draws, so the
block is a neutral on both halves with no hex in this file. Its text is `default`, the terminal's
ink, and on a signal colour `colour19`, the page, declared the same way, because `white` is slot 7
and `black` slot 0 and each is right on only one half. Every plain entry on the bar is `default`
for the same reason. Read any of them back with `#{E:...}`. Holding a colour in an option is also
what keeps it safe, because a tmux colour starts with a hash and a hash opens every format token.

`status-left` is a plain white `W` label, styled through `status-left-style` rather than an
inline tag, because row 0's default format truncates `status-left` to `status-left-length` and a
style tag inside the value would eat that budget.

Copy mode state is tracked via a global `@copy_mode` variable propagated through hooks because
`pane_in_mode` only works for the evaluated pane. The hooks set the flag on mode change, pane
focus, window change, and session change.

## Session strip, the second status row

How the strip came to be drawn by a script, and the marks it used before, are in
`decisions/tmux-module-history.md`.

`status` is set to 2. Row 0 is left entirely at its default and only `status-format[1]` is
written. That row lists every session with the number that jumps to it, behind a plain white `S`
label that pairs with the `W` on row 0, and the far right reads `⌥1-9`, the keys to press.

The current session wears the same block in the same colours, handed to `--render` as two
arguments, so the command line changes when prefix is pressed and tmux reruns the job rather
than serving a cached grey one. The session `prefix+e` (or `M-p`/`M-n`) goes back to is
underlined, read from `client_last_session`. Every other session is plain white.

Rows read content, then windows, then sessions, downward, so distance from the content matches
nesting depth. That depends on the bar being at the bottom, and moving `status-position` to top
inverts the right order to sessions, windows, content.

Clicking a session switches to it with no new binding. Each entry is wrapped in a
`range=session` marker, and the default `MouseDown1Status` is `switch-client -t =`. The range
takes a session id rather than a name, since `range=user` caps its argument at 15 bytes. The
separating space sits outside each range so the gap is not clickable.

`prefix` plus a bare number selects a window, a tmux default that works because `base-index` is 1
and `renumber-windows` is on. Sessions needed building, because a session has no index.

`~/.tmux/scripts/session-index.sh` is the one place that decides which number a session holds,
stored on the session as `@sidx`. It has five subcommands, `--ensure`, `--compact`,
`--move left|right <session>`, `--switch N [client]`, and `--render <current> <last> <muted> <gen>`,
and all go through that stored value, since a strip and a key that each sort their own list are
free to disagree.

The strip's body is drawn by `--render`, not tmux's `#{S:}` loop, because `#{S:}` can only sort by
index, name, or activity time and tmux has no `swap-session`. `--render` sorts by `@sidx` itself
and prints the whole coloured, clickable row as text. tmux caches a `#()` job's output for up to a
second, so `bump_gen` increments `@sidx_gen` on every write and `--render` takes it as a trailing
argument it never reads, so the command text differs and nothing stale is reused. `current`,
`last`, and the two block colours are resolved client side and passed in (`#{client_session}`,
`#{client_last_session}`, `#{E:@pill_bg}`, `#{E:@pill_fg}`), because the job's output is one
cached string shared by every attached client. `#[range=...]` and `#[fg=...]` in the output are
honoured as if written in the format string, since they are screen-writing tags applied to the
expanded line.

The order is manual and persistent, like window indices. `--ensure` seeds the whole list by name,
byte order, the one time nothing has a position, and after that only fills in a missing position,
appending after the highest, which makes it safe on `session-created`. `--compact` runs on
`session-closed` and renumbers the survivors to 1..N in their existing order. `--move` swaps a
session with its neighbour one slot left or right and is what `M-P`/`M-N` call. Renaming touches
none of this, so there is no `after-rename-session` hook. Every mutation ends with
`refresh-client -S`, since setting a session option redraws nothing. A `run-shell` at the end of
`.tmux.conf` calls `--ensure` on whatever is already running, because the hooks only see changes
from then on.

The fzf switcher on `prefix+s` stays the tool for a session you reach rarely. The strip and the
move keys are for the handful you live in.

The jump bindings pass `#{client_name}` to the script and run through `run-shell -b` so the key
never blocks, because a backgrounded `switch-client` with no client moves the most recently used
one, the wrong terminal once two are attached. `run-shell` expands formats in its command, which
is what makes passing the client possible.

Numbers past 9 are still stamped and still shown, they just have no key.
## Plugins

Managed through TPM. Resurrect and continuum handle session persistence. tmux-fzf provides additional management via `m`.

Plugin bindings are re-bound after TPM initialization with `-N` descriptions so they appear in the `?` cheat sheet. This is necessary because TPM sets up bindings without descriptions.

## Declared dependencies

This module needs a long list of tools on the machine and installs none of them.
`DEPENDENCIES` at the package root is the whole contract upward, and the repository
root `AGENTS.md` explains the format and who acts on it. Adding a tool to a script
means adding a line there, and nothing in this module ever mentions Homebrew.

Two entries are worth knowing about. `tpm` is declared with the `package` kind rather
than `path` because it ships no command, only a script inside its package, which is
why `.tmux.conf` loads it through `brew --prefix tpm`. That call is the one place this
module names a package manager, and it stays because there is no portable way to find
a file inside a package without asking the package manager where the package is. The
preview tools, `bat`, `eza`, and `chafa`, are optional because a missing one only
breaks the preview pane of a picker that otherwise works, so the pane shows a shell
error rather than the picker refusing to open.

Both adapters name the CLI rather than pathing to it, and keep an environment override,
`MULLVAD` and `IVPN`, so the adapter contract can be exercised against a stub.

Two adapters ship, `mullvad` and `ivpn`, and the wording a row carries belongs to the
interface rather than to either of them. Both print `Country (City)`, so the list reads the
same whichever one is behind it, and each spells its own vocabulary only into the ID, which
the interface never reads. Mullvad identifies a location by country and city codes, IVPN by
the gateway hostname its own connect filter takes.

What the two genuinely differ on is whether a target can be read back while the tunnel is
down. Mullvad holds a constraint it will state at any time, so its status names a place
before anything is connected. IVPN holds no such thing and exposes no reader for one, so its
status leaves the location and the target empty until a tunnel is up, and the list marks no
active row until then. That is the honest answer rather than a guessed one, and it is the
same distinction the Hammerspoon plugin's own provider contract settled on.

A Mullvad constraint set as a whole country names an ID no row can match, since every row is
a city. The label lookup falls back to the country name when nothing matches exactly, which
is what keeps the header naming a place on a machine resting on a country wide constraint.
