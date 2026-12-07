# tmux module history

Status. The history that used to sit in `dotfiles/tmux/AGENTS.md`, kept verbatim here so that
file can hold only current rules.

## Now

`dotfiles/tmux/AGENTS.md` holds the current rules for the tmux module, a backup since
2026-12-07. This file holds the stories of how the status bar and the session strip reached
their shape and the looks turned down along the way, moved out of it when it was cut. The
status bar's current entry is a filled block with no end caps, the bar never takes a background,
and the last used entry is underlined.

## Rejected

- Before 2026-12-07, the whole status bar changing colour for prefix and copy mode, since it said
  the state far louder than needed and cost every other foreground on the line its colour.
- Before 2026-12-07, rounded Nerd Font caps `U+E0B6` and `U+E0B4` on the current entry, since a
  half disc inks only half its cell and the leftover half read as slack beside the block.
- Before 2026-12-07, a leading dash marking the last used window and session, since it read as
  punctuation in a row full of colons and digits. An underline replaced it.
- Before 2026-12-07, the session name in `status-left`, since the session row names every
  session already.
- Before 2026-12-07, the session strip drawn by tmux's `#{S:}` loop with `M-P`/`M-N` changing only
  the number, since the row's position stayed in name order and disagreed with the number.

## Log

### 2026-12-07 18:30

2026-12-07 18:30, moved verbatim from dotfiles/tmux/AGENTS.md when it was cut to current rules.
The status bar text below includes three paragraphs, the pill with rounded caps and the bar
turning green or yellow, that already contradicted the current rules above them when they were
moved, and are kept as the record of the earlier look:

**Keep-awake control popup**

Reached only from the launcher, shown as `Keep awake` and, when a keep-awake is
active, `Keep awake (ACTIVE, indefinite)` or `Keep awake (ACTIVE, until 16:45)`.
The launcher computes the suffix at open time by calling
`~/.tmux/scripts/fzf-caffeinate.sh --summary`, so the current state shows
without opening the popup.

It deliberately mirrors the VPN popup shape, a single fzf instance that never
auto closes, a one-line status header with the state word in bright white, a
state-aware bottom border, and a body list whose active row is marked with a
trailing ` <`. It offers four actions. Indefinite keeps the Mac awake with no
timeout. For a duration keeps it awake for N hours and minutes. Until a time
keeps it awake until an HH:MM within the next 24h. Disable stops any active
keep-awake. Enter applies the highlighted action, using fzf `transform` to run
the script, which rebuilds the list, header, and border from fresh state so the
popup stays open. It closes only on `q`, `ctrl-c`, or `ctrl-d`.

Unlike VPN there is no swappable adapter, because macOS has a single backend,
the `caffeinate` binary, so the interface and mechanism live in one file. A
keep-awake is one detached `caffeinate -d -i -s` process, which prevents
display, idle, and system sleep (`-s` holds only on AC power). A small state
file under `$TMPDIR` records its pid, mode, and end epoch so status survives
across popup opens, and a dead pid clears the file so a self-exited timer reads
as inactive. Timed modes pass `-t <seconds>` so caffeinate self-exits, with the
duration computed from a parser that requires a unit and accepts `1h30m`, `45m`,
or `5h` but not a bare number, and the until time rolled to tomorrow when it has
already passed today.

The two timed actions need a typed value rather than a search, so fzf search is
`--disabled` and the query becomes a free input field feeding the duration or
HH:MM. The four fixed rows never filter, and selection still moves with the
arrow keys. Input is guarded in two layers. As you type, a `change` binding runs
`transform-query` through the script to strip the value to the charset the
focused row allows, digits with `h` and `m` for a duration, digits and colon for
a time, so a stray key like `y` never lands. A `focus` binding clears the field
when you move rows, since each mode wants a different format. The dim gray format
hints in parentheses are also re-rendered on `focus`, dark on the focused row so
they read like normal highlighted text on the green bar rather than staying gray,
because fzf keeps an ANSI foreground even on the current line. The focus handler
emits a `reload` that recolors plus a `pos()` computed from the row index, since
`reload` otherwise resets the cursor to the top. On enter the whole
value is validated for a real format, and an invalid one like `12:45` for a
duration writes a message that the header shows as a red INVALID line, leaving
the bad input in place to fix. A valid apply clears the input. Enter is bound to
fzf's `transform` action so the script decides the follow-up actions, clear and
reload on success or just a header refresh on failure. The invalid message lives
in a second temp file next to the state file and is cleared on the next
keystroke, on a successful apply, and when the popup opens. `q` is bound to abort
because the restricted charset never needs it, alongside `ctrl-c` and `ctrl-d`.

**Popup apps and the nested session approach**

tmux `display-popup` does not support `allow-passthrough` because popups have no real pane. Apps like yazi that send passthrough escape sequences crash (tmux issue 4329, yazi issue 2308). lf is the configured explorer because it does not need passthrough, which is a real constraint on any adapter written for the explorer contract above.

Popups also cannot nest by default. A second `display-popup` from within a popup targets the outer client. The workaround is to run a nested tmux session (`~files`) inside the popup. The nested session creates a real pane, which allows sub-commands to open their own popups. lf used this until 2026-11-02, when its sub-commands moved to lf's own `${{ }}` commands so lf works in any multiplexer, `dotfiles/lf/AGENTS.md` has why. Its adapter still answers yes to `explorer_needs_nested_session`, because the persistent session is what lets `prefix+b` resume lf where it was left. The session name and the wrapping both live in `explorer.sh`, since they are tmux mechanism rather than explorer knowledge.

Lazygit runs in a plain popup without a nested session because it does not need passthrough or sub-popups.

The recent repos picker (`G`) needs two popups of different sizes, a small fzf picker followed by a full size lazygit. The binding uses `run-shell -b` instead of `display-popup -E` so the script runs outside any popup. fzf opens its own small popup via `fzf --tmux center,60%,50%`, and after fzf exits the script calls `tmux display-popup -w 90% -h 90% -E lazygit` so lazygit gets the same size as `prefix+g`. Chaining popups from inside a popup would fail because tmux refuses to open a second popup while one is already on screen.

**Status bar**

The bar itself never takes a background. State is said on the current entry instead, which is the one item the eye is already on, so the answer to "am I in prefix" lands in the same place as the answer to "which window am I on". A whole bar changing colour said it far louder than it needed saying, and it cost every other foreground on the line its own colour, since nothing stays readable on green.

The current entry on both rows is a filled block rather than coloured text between angle brackets. One background colour carries the index and the name together, with a space of padding at each end. It is grey normally, green under prefix, and yellow in copy mode, with black text on either signal colour. Prefix takes priority over copy mode, so pressing prefix while already in copy mode shows green rather than staying stuck on yellow. Everything else on the line stays plain white through all three states, and there is deliberately no grey tier between entries.

The last used entry on both rows is underlined. It was a leading dash until then, one dim character in a row already full of colons and digits, which read as punctuation rather than as a mark. A rule is the width of the name it belongs to, costs no column, and needs no colour of its own, so it stays out of the way of the block's three states. On the window row the underline is written inline in `window-status-format` rather than through `window-status-last-style`, because that style covers the whole entry including the padding space at each end, and the last window is very often the one sitting right beside the current one, so the rule would run straight into the block's edge with no gap.

Rounded Nerd Font caps, `U+E0B6` and `U+E0B4`, were tried on the ends and dropped. A half disc inks only half of the cell it occupies, so the leftover half read as slack beside the block and no format tuning reaches it. `window-status-separator` is emptied and the gap between entries moved into `window-status-format`, so the block's own padding is the only space touching it.

Three options carry all of this. `@pill_hot` is true whenever the block has taken a signal colour, which is exactly when its text must go black. `@pill_bg` holds the three way colour choice and `@pill_fg` the readability rule that follows from it, so the two formats that draw a block name a colour and never repeat the conditional. `@pill_grey` holds the resting colour on its own line, since `@pill_bg` is a format now and a literal buried in a false branch is harder to find. It is `colour16`, a slot Ghostty's `theme-map` declares as the bar under the current row, the same one fzf draws, so the block is a neutral on both halves and follows the theme with no hex in this file. The text on it is `default`, the terminal's ink, and on a signal colour it is `colour19`, the page, both declared the same way, because `white` is slot 7 and `black` slot 0 and each is right on only one half. Every plain entry on the bar is `default` for the same reason. Read any of them back with `#{E:...}`, since an option value is otherwise handed over literally. Holding a colour in an option is also what keeps it safe, because a tmux colour is written with a leading hash and a hash is the character that opens every format token, so an inline value would put a live token opener against the digits of a colour.

`status-left` is a plain white `W` label rather than the session name it used to hold. The session row below names every session including the current one, so printing it on the left as well said nothing. It is styled through `status-left-style` rather than an inline tag, because row 0's default format truncates `status-left` to `status-left-length` and a style tag inside the value would eat that budget.

The current entry on both rows is a pill rather than coloured text between angle brackets. One background colour carries the index and the name together, and a rounded Nerd Font cap closes each end, `U+E0B6` on the left and `U+E0B4` on the right. Both caps are the pill colour on `bg=default`, so the round edge is the pill body bleeding into whatever the bar itself currently is, which is what keeps the shape correct when the bar turns green or yellow with no state conditional of its own. The pill keeps its grey through all three states, because the whole bar changing colour already says which state you are in and a second signal on the same item would say it twice.

A cap is a half disc, so it inks only half of the cell it occupies and always leaves half a cell of bar showing past the round edge. That half cell is fixed and cannot be reclaimed, which is why `window-status-separator` is emptied and the gap between entries moved into `window-status-format` instead, so the pill is not paying for a list separator on top of the half cell it already owes.

The two colours live in `@pill_bg` and `@pill_fg`, and that is not only tidiness. A tmux colour is written with a leading hash, and a hash is the character that opens every format token, so writing the value inline puts a live token opener against the digits of a colour. Holding it in an option and reading it back with `#{E:...}` expands the value exactly once, after which nothing parses those characters again.

Copy mode state is tracked via a global `@copy_mode` variable propagated through hooks because `pane_in_mode` only works for the evaluated pane. Non-active windows cannot see whether the active pane is in copy mode, so the hooks set a global flag on mode change, pane focus, window change, and session change.

**Session strip, the second status row**

`status` is set to 2, which gives the bar two rows. Row 0 is left entirely at its
default so every window list setting above it keeps working untouched, and only
`status-format[1]` is written. That row lists every session with the number that jumps
to it, behind a plain white `S` label that pairs with the `W` on row 0. The two labels start
both lists at the same column and stop either row being mistaken for the other. The far
right reads `⌥1-9` rather than naming the row again, because the label already says what
this is and the question in the moment is which key to press.

Sessions are marked the way windows are marked on the row above, minus a grey tier.
The current one wears the same block in the same colours, handed to `--render` as two
more arguments rather than read back with two more `show-option` forks the redraw would
have to wait on. That the colours arrive as text is also what makes the block turn
green the moment prefix is pressed, since the argument changing rewrites the command
line, so tmux reruns the job instead of serving the cached grey one. The one `prefix+e` (or
`M-p`/`M-n`) goes back to is underlined, read straight from
`client_last_session`, so the key shows where it lands before you press it. Every
other session renders in the same plain white, since there is no grey on this bar to
spend on a third tier. The underline is what used to be dim-vs-white's job, carrying it
alone now.

It replaced a leading dash, which was one dim character in a row already full of colons
and digits and read as punctuation rather than as a mark. A rule is the width of the
name it belongs to, which is what makes it findable without hunting, and it costs no
column, so the row no longer shifts sideways when the previous session changes. The
window row above is marked the same way for the same reason, so one shape means last
used on both rows.

**Why the rows are ordered this way**

Content, then windows, then sessions, reading down. Distance from the content matches
nesting depth, since content sits in a window and that window sits in a session, so
reading downward walks outward through the containers one layer at a time. It is the
same relationship a browser tab strip has with its page. Putting sessions in the middle
would place the outer container between the content and its own tabs.

That reasoning depends on the bar being at the bottom. Moving `status-position` to top
inverts the correct order to sessions, then windows, then content, for the same reason.

Clicking a session switches to it, the same as clicking a window on the row above, and
that needed no new binding. Each entry is wrapped in a `range=session` marker, and the
default `MouseDown1Status` is already `switch-client -t =`, so a session range simply
hands it the session as its target. The range takes a session id rather than a name,
which is also what makes it safe, since `range=user` caps its argument at 15 bytes and
a longer session name would not survive. The separating space sits outside each range so
the gap between two entries is not clickable.

Windows already answered half of this. `prefix` plus a bare number is a tmux default and
selects a window, which works here because `base-index` is 1 and `renumber-windows` is
on, so the numbers on row 0 stay dense and match the keys. Sessions needed building,
because a session has a name and no index of its own.

`~/.tmux/scripts/session-index.sh` is the one place that decides which number a session
holds. It has five subcommands, `--ensure`, `--compact`, `--move left|right <session>`,
`--switch N [client]`, and `--render <current> <last> <muted> <gen>`. All five go
through the same stored value rather than deriving the order twice, which is the whole
point, since a strip and a key that each sort their own list are free to disagree. The
number is stored on the session as the `@sidx` option.

The strip's body is drawn by `--render`, not by tmux's native `#{S:}` loop, and that
took a wrong turn to learn. `#{S:}` can only sort by index, name, or activity time,
none of which is `@sidx`, and tmux has no `swap-session` to give a session a movable
position the way `swap-window` gives a window one. So a first pass kept `#{S:}` for
the body and let `M-P`/`M-N` change only the number next to a session, which is exactly
where the bug this section used to warn about lived: the number moved, the row's actual
left-to-right position could not, because that position was tmux's fixed name order and
nothing in the format language can reorder a loop by a custom option. A session moved
with the number said one thing while the strip still said another, the same failure
mode the opening paragraph of this file warns a strip and a key can fall into if they
derive an order twice instead of reading one. `--render` is the fix: it lists sessions,
sorts them by `@sidx` itself, and prints the whole coloured, clickable row as text,
so position finally means what the number says.

That fix costs the thing the row used to avoid, a shell call in the redraw path. tmux
caches a `#()` job's output and will not re-run it more than once a second, which would
let a move sit behind a stale render for up to a second if nothing forced a fresh run.
Two things close that gap. `bump_gen` in the script increments a `@sidx_gen` counter on
every write, and `--render` is always called with it as a trailing argument it never
reads, purely so the exact shell command text differs after every write and tmux has no
cached result to reuse. `current`, `last`, and the two block colours are resolved
client side and passed in as the other four arguments (`#{client_session}`,
`#{client_last_session}`, `#{E:@pill_bg}`, `#{E:@pill_fg}`), because the job's output is
one cached string shared by every attached client, and a client's own session and
prefix or copy-mode state are the things that still have to vary per client. `#[range=...]` and `#[fg=...]` in the script's output are
honoured exactly as if written directly in the format string, since those are
screen-writing tags applied to the fully expanded line, not format tokens `#()`
substitution would need to re-expand.

The order is manual and persistent, the same shape tmux already uses for window
indices, chosen over always re-deriving from the name because `M-N`/`M-P` need a
position that actually stays where it's put. `--ensure` seeds the whole list by name,
byte order, the one time nothing has a position yet, and after that only ever fills in
a position that's missing, appending after the current highest rather than resorting
everyone, which is what makes it safe to run on `session-created`. `--compact` runs on
`session-closed` and renumbers the survivors to 1..N in their existing relative order,
closing the hole a dead session leaves without touching anyone's place in line.
`--move` swaps a session's position with whichever session sits one slot to its left or
right, the session-strip equivalent of `swap-window`, and is what `M-P`/`M-N` call.
Renaming a session touches none of this, since the order no longer comes from a name,
so there is no `after-rename-session` hook. Every mutation ends with `refresh-client
-S`, since setting a session option changes nothing on screen by itself. A `run-shell`
at the end of `.tmux.conf` calls `--ensure` on whatever is already running, because the
hooks only see changes from that point on.

That bookkeeping is the honest cost of numbering things with no index, and it is why
the fzf switcher on `prefix+s` is still the right tool for a session you reach rarely.
The strip, and now the move keys, are for the handful you live in and want to arrange.

The jump bindings pass `#{client_name}` to the script rather than letting tmux pick.
They run through `run-shell -b` so the key never blocks, and a backgrounded
`switch-client` with no client chosen moves the most recently used one, which is the
wrong terminal as soon as two are attached. `run-shell` expands formats in its command,
which is what makes passing the client possible at all.

Numbers past 9 are still stamped and still shown, they just have no key.

