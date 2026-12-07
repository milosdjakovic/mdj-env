# Theme

One palette, declared here, painted into every tool's own format by a generator that lives
with the tool. Change a colour in one file and run one command, and Rex, Neovim and
everything that joins later follow. A fresh machine needs to generate nothing, because every
generated file is committed and stow puts it where the tool reads it.

Read this file before adding or changing a colour anywhere under `dotfiles`, and before adding
a tool that has a theme. A hex value written into a tool's config by hand is the drift this
directory exists to end, and `src/check-theme.sh` reports it.

## The three layers, and which one knows what

**The palette knows nobody.** `palettes/aura.toml` holds plain colours by name under
`[colors.dark]` and `[colors.light]`, and a `[roles]` table that says which colour answers
each role in `VOCABULARY`. It names no tool, no terminal slot, and no file format. A second
palette is another file of the same shape.

**A map knows one tool's vocabulary.** `dotfiles/<pkg>/theme-map` lists the tool's own keys,
Ghostty's `palette4` or Neovim's `purple_faded`, each pointing at a role. Only a role, never a
colour name and never a hex, so a palette that answers the vocabulary can be dropped in and the
map stays true. A key under `[dark]` or `[light]` answers only that half, which is how Ghostty
says ANSI black is the page on one half and the ink on the other.

One word in a map is not a role. `none` asks for no colour at all, so the terminal's own
background shows through, and on a translucent terminal that is the only way a cell stays
translucent, since a colour painted into a cell is opaque. No palette answers it. The checker
passes it through as the word `none`, and an emitter whose map uses it writes it in its tool's
syntax, herdr's `reset` for one.

**An emitter knows one tool's file syntax.** `dotfiles/<pkg>/theme-emit` is handed the map
already resolved, one file per half of `key TAB hex` lines, or `key TAB none`, and writes the tool's file. It never
sees a role, a colour name, or the palette. `--list` prints the files it owns, relative to the
package root, which is how the checker knows what to snapshot.

`src/check-theme.sh` is the composition root. It reads `active.toml`, resolves every role for
each half, finds every emitter by name rather than by knowing any tool, resolves each map, and
runs each emitter. A file that came out different from what is on disk is reported as stale and
regenerated, the same way a stale `DEPENDENCIES` is, so the person reviews it and commits it.
`--show` prints what every role resolved to and stops.

## The vocabulary is the contract

`VOCABULARY` lists every role, its policy, and what it is for. A palette must answer every
`required` role. A map may name only roles that exist here. The ranking words, `primary`
through `senary`, are Aura's own, its published table calls `accent1` the Primary colour and
counts up, and they are kept rather than replaced with meanings like error or success that a
palette never promised.

Adding a role means adding it here with a policy and a sentence, and answering it in every
palette. Never in one palette only, since the next palette would then fail the first map that
used it.

## Rules over colours, and alpha

A role is answered by a colour name or by a rule over colour names, and the rules are the
reason the palette has one purple rather than three. Aura publishes a selection tint as
`accent20`, which is a dark purple at 50% alpha, and `accent38`, the same thing already
composited onto the page. Nothing here can blend a terminal cell, so the palette carries
neither and says `selection = { color = "purple", alpha = 0.14 }` instead, which is purple at
fourteen percent over the page, four units of green from Aura's own `accent38`.

`alpha` is always over that half's `background`, so `background` has to resolve before any role
that uses it, which is why it sits where it does in the vocabulary. `mix = ["a", "b"]` with
`amount` blends toward `b`. `darken` and `lighten` are the same blend toward black and white.
The arithmetic is one line, `alpha × top + (1 − alpha) × under`, and compositing and mixing are
that same line, which is why the checker has one function for all of it.

`[roles.light]` and `[roles.dark]` override a role for one half. The light ramp spans less than
the dark one, so a fraction that reads right on the dark half reads too faint on the light one,
and every role that differs says why beside its value.

## active.toml, and what mode costs

```toml
mode  = "system"   # system | dark | light
dark  = "aura"
light = "aura"
```

A half is the unit rather than a theme, so `dark` and `light` may name different palettes.
`mode` is resolved when the files are generated and reaches no tool. On `system` each half
takes its own palette. On `dark` both halves are written from the dark palette, so every tool
keeps asking the terminal or macOS which half it is on and both answers look the same. No tool
learns the word, no watcher exists, and holding a half adds no dependency anywhere. That is also
why the generated Ghostty files are `mdj-dark` and `mdj-light`, named for the half they fill,
so the `theme` line in Ghostty's config never changes and a light slot holding a dark palette is
not a file lying about its name.

## The subset of TOML the reader accepts

The checker reads these files with awk and nothing else, because the system Python on a fresh
Mac is 3.9 and cannot read TOML, and a palette that needed a Homebrew tool to be checked would
be the one thing on the machine that could not be checked before setup had run. So the format
is a subset, and the reader refuses a line outside it with its line number rather than guessing.

Sections as `[name]` or `[name.sub]`. A key is letters, digits, underscore, dash or dot. A
value is a quoted string, a number, a bare word, or one inline table `{ k = v, k = v }` whose
values are quoted strings, numbers, or an array of quoted strings. A comment is a hash at the
start of a line or after whitespace, and a hash inside quotes is not one, which matters because
every colour is a quoted string starting with one. A quoted string inside an inline table may
not hold a comma, since the field reader splits a table on commas. Multi line tables, nested
tables, dotted keys, and everything else TOML allows are outside the subset.

## Adding a tool

1. Find out how the tool takes colour, a config file, an include, or an environment variable,
   and write it in the map's header. lf, for example, reads `LF_COLORS` from the environment
   and has no colour file, so its emitter would write a small file the shell sources.
2. Write `dotfiles/<pkg>/theme-map`, one `their_key = role` per line, with `[dark]` and
   `[light]` sections only where a key differs by half. Never a colour name, never a hex.
3. If the tool needs a colour no role names, add the role to `VOCABULARY` and answer it in every
   palette, with the reason.
4. Write `dotfiles/<pkg>/theme-emit`. It takes `--list` and prints the files it owns, or takes
   three arguments, the resolved dark map, the resolved light map, and the mode, and writes its
   files with `Generated by theme-emit` somewhere in each, at the top of a file it writes
   whole and at the region of a file it owns only in part. Exit 2 if it cannot run on this
   machine, any other nonzero if what it was given is wrong. A JSON file is the one exception
   to the banner, since JSON has no comment and a strict reader may refuse an extra field, so
   the checker knows it is generated because its emitter lists it. Ghostty's is the settled example
   for a file of `key = value` lines, Neovim's for a file that is code, and herdr's for a tool
   with no include, where the emitter rewrites one span of a hand written config in place and
   copies every other byte through.
5. Add both to that package's `.stow-local-ignore`, they are repo only, and the checker refuses
   one that is not listed there.
6. Run `./src/check-theme.sh`, review the generated file it names, and commit it.
7. Put the tool's reload step in that package's own `AGENTS.md`.

## Adding a palette

Copy `palettes/aura.toml` to a new name, fill both `[colors]` halves with the theme's published
values, answer every required role under `[roles]`, and name it in `active.toml`. The checker
says which role is unanswered or which colour a role points at that does not exist.

## Declaring what is not painted from here

The checker reads every file under `dotfiles` for a hex value and reports each file that
carries one, since a hand copy sits in a tool's own config or a script and never in a map. A
generated file is exempt by its banner. Two declarations exempt anything else, both found by
name, and the checker keeps no list of paths. A package that is not painted from the palette
says so in a `theme-exempt` file at its root, beside its `DEPENDENCIES`, whose whole content is
the reason. It is repo only, so it goes in that package's `.stow-local-ignore`. kitty and
alacritty wait that way until they run again. A single file whose colours belong to someone else, brand colours or a palette for
another medium, carries a line reading `theme-exempt`, a comma, and the reason, in whatever
comment syntax the file has. Every exemption is printed on every run with its reason, so none
leaves view, and one with no reason is an error. A package cannot both emit and exempt.

## The terminal slots above fifteen

A terminal's sixteen ANSI slots carry the accents, and five slots above them carry roles that
programs drawing in slots read by number, so they follow the half without a map of their own.
This is a contract between every terminal map and every such program, declared here once.

| Slot | Role | Read by |
|------|------|---------|
| 16 | `dim` on the dark half, `surface` on the light | tmux's bar under a current row |
| 17 | `overlay` | fzf's footer, the Claude status line's secondary text |
| 18 | `dim` | fzf's gutter, the quiet rule |
| 19 | `background` | the page, for a program that paints it |
| 20 | `selection` | fzf's and lf's current row |

Every terminal map declares all five, Rex's and Ghostty's as `palette16` to `palette20`, the Herdr
app's as `slot16` to `slot20`. A terminal whose own theme cannot hold them, Rex's import and the
Herdr app's sixteen slot theme, gets them from escape sequences its emitter writes and a zsh prompt
hook sends into every pane. A program that reads a slot names this section, never a terminal's map.

## Changing a colour, and reloading

Edit the palette or the map, run `./src/check-theme.sh`, commit what it regenerated. Then
reload what is running. Rex with `src/setup-rex.sh` from a Rex terminal, which imports the
changed pair, and its panes take slots 16 to 20 at their next prompt. tmux with
`tmux source-file ~/.tmux.conf`. Ghostty with its own
`Cmd+Shift+,`, which nothing outside Ghostty can send reliably, and once Ghostty repaints every
program drawing in palette slots follows. Neovim re-sources its colorscheme on the next
`background` change or restart.

## What is painted from here today, and what is not yet

Rex, both halves, sixteen slots and the six specials as the Ghostty format pair it imports, and
slots 16 to 20 as escape sequences, through `dotfiles/rex`. Ghostty, the same pair, a backup.
Neovim, the twelve slots of
`lua/aura/palette.lua`. herdr, its eighteen tokens in both `[theme.custom.*]` tables, and the
three roles `highlight`, `subtext` and `fill` joined the vocabulary for it. fzf and tmux, entirely
through slots, the sixteen and the five above them, so neither has a map of its own. lazygit, whose selected row takes only a colour name or a hex, is
painted from `dotfiles/lazygit/theme-map` into one overlay per half, which its popup launchers add
for the half macOS is on. Nothing stowed carries a hand copy, and the checker proves it across every file
rather than the maps alone. The Herdr desktop app is painted, both halves of its JSON theme,
sixteen slots and eight interface colours, through `dotfiles/herdr-app`, which also writes every
terminal colour as escape sequences a zsh in a Herdr pane sends, since Herdr's core answers
colour queries from its own defaults. mddog is painted, both halves as CSS theme files through `dotfiles/mddog`, each falling through to
mddog's own GitHub theme for what its map leaves out. Hammerspoon is painted too, its map and emitter write the aura theme file under `~/.config/olm/themes`,
beside a hand chosen `default.toml` that carries its own `theme-exempt` line. Two packages are
declared exemptions, kitty and alacritty, both unstowed, and the html-reports skill's document palette is exempt in
its two files. wezterm names WezTerm's bundled Aura scheme and carries no hex, so it is Aura at
one remove until it has an emitter.
