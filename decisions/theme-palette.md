# One palette, every tool painted from it

Status. `theme/` is the source of colour, Ghostty, Neovim, herdr, iris and Hammerspoon's aura
theme are generated from it, fzf, tmux and the Claude statusline draw in slots Ghostty
declares. Every stowed tool is painted from it, and the checker proves it across every file
under `dotfiles`. kitty and alacritty are declared exemptions waiting for a map and emitter,
and Hammerspoon keeps a hand chosen default theme and a few declared fallbacks, see the
2026-10-14 entry.

## Now

`theme/palettes/aura.toml` holds Aura's nine published colours per half and a `[roles]` table
that says which colour answers each role in `theme/VOCABULARY`. A tool's package root carries a
`theme-map`, its own keys pointing at roles, and a `theme-emit` that knows its file syntax and
nothing else. `src/check-theme.sh` resolves the palette, resolves each map, runs each emitter,
and reports any generated file that came out different from what is on disk, regenerated and
named, the same way a stale `DEPENDENCIES` is. The generated files are committed, so a fresh
machine generates nothing.

`theme/active.toml` names a palette per half and a `mode` of system, dark or light. On a held
mode both halves are written from one palette's one half, so every tool keeps asking which half
it is on and both answers agree. No tool reads the word. Full contract in `theme/CLAUDE.md`.

The palette has one purple. The selection tint is `{ color = "purple", alpha = 0.14 }`, which
is purple composited at fourteen percent over the page and lands four units of green from
Aura's own published `accent38`. Alpha, mix, darken and lighten are one line of arithmetic.

Sixteen roles. herdr added `highlight`, the bar under a list's cursor, `subtext`, the ink
stepped back, and `fill`, the accent as a block under a label in the page colour. Each is a
rule over a named colour, so a different palette answers them by the same arithmetic.
herdr's emitter owns one span of a hand written config and copies the rest through, which is
the shape for any tool with no include.

Every file under `dotfiles` is read for a hex value. A generated file is exempt by its banner.
A package not painted from the palette says so in a `theme-exempt` file at its root, whose
content is the reason, and a lone file whose colours are someone else's carries a
`theme-exempt` line with the reason. Every exemption is printed on every run, none has no
reason, and the checker keeps no list of paths.

## Rejected

**A Hammerspoon plugin watching the appearance and writing an fzf file, 2026-09-15.** Built,
gated, loaded, and reverted the same hour, before this design existed. Wrong layer, and it
should never have been offered. Recorded in `fzf-appearance-colour.md` and in the standing
rule in the repository `CLAUDE.md`.

**Slot numbers or tool names inside the palette, 2026-09-15.** The first draft of the palette
had `slot4` and `herdr_accent` as keys. Both make the palette know its consumers. A slot is
Ghostty's idea and belongs in Ghostty's map, and a tool's exception belongs in that tool's map
pointing at a role, so the palette never learns who paints with it.

**Roles as hue names in the vocabulary, 2026-09-15.** `purple` as a role forces every future
palette to own a purple. The vocabulary names ranks instead, `primary` through `senary`, which
are Aura's own words for its table, and the palette says which hue is which.

**Two or three purples in the palette, 2026-09-15.** Aura's table lists `accent20`, a dark
purple at 50% alpha, and `accent38`, the same thing composited onto the page. Carrying either
as a colour made the palette hold what is really a rule. Measured, `accent38` is `accent20`
composited to within a rounding step, and neither is `accent1` faded, the closest fade is 29%
and misses by seven. Nothing here blends a terminal cell, so the palette carries one purple and
the tint is a rule over it.

**Ghostty's own `selection-background` as the tint, 2026-09-15.** It is a different colour on
the light half, `#dfdaf2` carrying the page's lilac where herdr's near neutral grey was the one
actually wanted. The palette answers `selection` by rule instead, and herdr's map can point
elsewhere when it joins.

**Python for the reader, 2026-09-15.** `tomllib` would be a real parser. The system Python on
this Mac is 3.9.6 and has no `tomllib`, so it would mean a Homebrew Python as a dependency of
checking colours, which is the one check that has to run before Homebrew has. The reader is
awk over a documented subset and refuses a line outside it.

**Every value as a literal, no rules, 2026-09-15.** Offered as the smaller first build.
Turned down because the selection tint had to be derived from the one purple on day one, and
because herdr's light ramp is a hand computed derivation whose method lived only in prose.

**Generating herdr's tables in this pass, 2026-09-15.** herdr has no include, so its two
theme tables have to be rewritten inside a hand written config between `[theme.custom.dark]`
and `[keys]`. Deferred to the next pass rather than rushed, since it is the one emitter that
edits a file it does not own outright. Done in that next pass, 2026-09-15 17:15, see the log.

**One `selection` role for both a selected span and a list's cursor row, 2026-09-15 17:05.**
The vocabulary's sentence covered both, and the values did not. herdr, iris and fzf all want a
bar found at a glance, purple at 0.26 on dark and a neutral grey on light, where a span in
Ghostty or Neovim only has to be seen and sits at purple 0.14 and 0.20. Folding them either
way moved tools that were right. `highlight` is the second role, and it is neutral on the light
half by rule for the same reason herdr's light surfaces are, a tinted bar on the light page is
a lilac slab.

**`primary` as herdr's light accent, 2026-09-15 17:05.** `#7e54d1` reads 4.83 to 1 against the
light page, solved for a letter. herdr paints a label in the page colour on that fill, and a
block wants more room, which is why its hand picked `#5e36ee` read 6.08. `fill` is the role,
answered by `primary` on dark and `{ color = "purple", darken = 0.15 }` on light at 6.21. The
hand picked value was more saturated rather than darker, so no rule reproduces it and the
darken lands nearest.

**`foreground` or `overlay` for herdr's unselected row label, 2026-09-15 17:05.** The dark
value `#cdccce` is the ink at 0.85 over the page to the unit, and iris's secondary text reads
the same value, so it is a real step on the ladder between the ink and `overlay` rather than
either neighbour. `subtext` is the role, 0.85 on dark and 0.88 on light by the usual light ramp
reason, and the light value moves from a neutral `#5c5c5f` to `#5c5a6a`, a cast nothing sees.

**A list of exempt paths in the checker, 2026-09-16.** The one place that must know no file by
name. A declaration in the file or at the package root is the same inversion the banner and
`DEPENDENCIES` already use, the thing speaks for itself and the checker reads a contract.

**Exempting comment lines from the hex scan, 2026-09-16.** A hand copy in a comment is how
the three Ghostty variant files drifted, each opening with a paragraph of values. A comment
that needs a value names the role and the ratio instead, which is what the lualine comment
does now.

**Exempting kitty and alacritty by their stow status, 2026-09-16.** The checker would have to
read the stow list out of `setup-stow-dotfiles.sh`, coupling it to stow, and stowed is not
painted, Hammerspoon is stowed and not painted. The package says so itself instead.

**Exempting the whole claude package for the html-reports skill, 2026-09-16.** The claude
package is stowed and its statusline draws in a declared slot, so a package level exemption
there would hide any future hand copy beside it. The two skill files carry their own line.

**This file as the exemption, with no declaration in the package, 2026-09-16 00:36.** A decision
file is a record for a person, and a checker that decided behaviour by reading prose would be
coupled to the wording of a paragraph, which is worse than a list of paths. The machine readable
word has to sit where the checker already finds things by name, so `theme-exempt` at the package
root is the declaration and this file is the history, the same split Status and Log already
make. Each declaration cites this file and the date, and this file names the mechanism.

**A one line declaration pointing here, with the reason written once, 2026-09-16 00:36.** The
checker prints every exemption's reason on every run, so a deferral never leaves view. A pointer
would print a date where a reason should be, and the reason is worth carrying twice for that.

## Log

**2026-09-15 15:20, estimated from the conversation, anchored to the 16:06 commit that preceded the build.** Asked for one place to change a colour and have every tool follow, on
any machine. Inventory found the same Aura numbers in seven places, four of them documented as
hand copies. Ghostty and herdr agreed value for value on the dark half and diverged on the
light accent on purpose, `#7e54d1` against `#5e36ee`, because herdr paints a label in
`panel_bg` on that fill. That divergence is what settled roles over flat values.

**2026-09-15 15:50, estimated the same way.** The design was corrected twice by Milos and both corrections are the
Rejected entries above. The palette must not know slots or tools, and it must hold one purple
with the rest derived. Alpha over the page and mixing are the same arithmetic, so the checker
has one blend function.

**2026-09-15 16:12, from the emitters' file timestamps.** Built. `theme/VOCABULARY` with thirteen required roles,
`theme/palettes/aura.toml`, `theme/active.toml` on system, `src/check-theme.sh`, and maps and
emitters for Ghostty and Neovim. Every one of the nine base colours came out bit identical to
the hand written files on both halves in both tools. The derived roles moved by a few units.
Neovim's dark selection moved from `#3d375e` to `#29223b`, which is the fix, since the old
value was Aura's alpha form with the alpha cut off, painted solid. Ghostty's dark slot 0 moved
from `#110f18` to the page `#15141b`, and light slot 15 from `#eeedf0` to `#e8e7ec`, both
neutrals nothing distinguishes by eye.

**2026-09-15 16:15.** `aura-light` and `aura-dark` under Ghostty's themes are deleted and the
config reads `light:mdj-light,dark:mdj-dark`, named for the half rather than the palette so the
line never changes. `setup.sh` runs `check-theme.sh` beside `check-dependencies.sh`. Restowed.
Ghostty was not frontmost so its reload keystroke was not sent, it needs `Cmd+Shift+,`.

**2026-09-15 16:50.** herdr's `CLAUDE.md` was found to carry four sections three times over,
`Do not walk the home directory`, `Current keys`, `A palette edit needs the server restarted`
and `The one colour the exported palette cannot hold`, and the middle copy of the last one
describes the FzfTheme plugin that was reverted. The first and third copies agree. To be folded
to one copy in the same change that adds herdr's reload step for a theme.

**2026-09-15 17:00.** herdr's emitter is built and tested in a clone before any colour was
decided, since it depends on none. It owns the span from the `[theme.custom.dark]` header up to
the `[keys]` header and copies every other byte through, refuses when either header is missing
or out of order, and writes its banner as the first lines inside the dark table because the top
of the file is hand written. That moved the checker's banner rule from the first three lines to
anywhere in the file, since a file written whole still opens with it and a file owned in part
carries it where a person editing that part would look. The tamper test also showed the checker
printing "every generated theme is current" after an emitter had failed, because only the stale
and unchecked counts gated that line, so a failed count now gates it too. Keys come out in
alphabetical order rather than herdr's grouped order, because the order is the map's business
and the resolved map arrives sorted.

**2026-09-15 17:05.** The colour decisions were brought with measurements rather than picked,
and Milos asked what they would cost if the base colours ever changed, then said proceed with
the recommended set. Nothing overrides an Aura colour. Every new role is a rule over a named
colour, and the one palette value retuned is the dark half's `dim`, a derived neutral nothing
painted with yet, moved from ink at 0.28 to 0.11 so it lands on herdr's dark border `#2d2d2d`,
which makes `surface_dim` take `dim` without moving. The light border moves from `#bdbdc3` to
`#c6c5cd`, 0.33 to 0.28, a hair lighter. `overlay1` on dark moves from `#97949f` to `overlay`,
one step lighter for the plus sign and a renamed unfocused tab, and the light half already had
the pair equal. `active_row_bg` takes `selection` on dark and `surface` on light, the light one
exact and the dark one from purple 0.17 to 0.14, since herdr lifts rows in purple on dark and in
neutral on light by its own recorded decision and the map's half sections exist for that.

**2026-09-15 17:08.** The checker's `darken` and `lighten` branch was unreachable. The alpha
branch was tested first on `color` being present, and a darken rule also names `color`, so
`{ color = "purple", darken = 0.15 }` would have been read as alpha with no amount. Found the
moment the first darken rule was written, which is the argument for a role being answered by
rule on day one rather than by a literal. The order is fixed and an alpha rule with no amount is
now an error rather than a blend by an empty string.

**2026-09-15 17:15.** herdr is painted from the palette. Sixteen roles, the three new ones
answered in `aura.toml` under `[roles]` and `[roles.light]`, and a `[roles.dark]` section for
`dim`. The regenerated tables moved exactly what the decisions above say and nothing else, dark
`subtext0` and light `selection_bg` and light `active_row_bg` came out identical to the hand
written values. Ghostty and Neovim were untouched by the new roles. The hand written `[theme]`
comment in herdr's config lost its derivation prose, which the palette now carries, and gained
a pointer at the generated tables. `check-dependencies.sh` passed, herdr restowed, the map and
the emitter stayed out of the home directory, `herdr server reload-config` applied with no
diagnostics. The theme is client local and waits on a detach and reattach. herdr's `CLAUDE.md`
folded to one copy of each section, lost the stale `aura-light` Ghostty theme names, and gained
the theme section with the reload step.

**2026-09-15 18:24.** Reattached and confirmed by eye, herdr looks right on the generated
tables.

**2026-09-15 18:29.** iris is painted from the palette, on herdr's shape. Its `theme.toml` is
two things, flat keys that are ANSI slots and two per half tables, and only the tables are
generated, since a slot is not a role and the slot keys follow the terminal, which is painted
from the same source. The emitter owns the span from the `[dark]` header to the end of the
file. Two calls made here rather than brought, both small and both reversible in the map.
`text_sel` and `sel_text` were slots that differed by half only because the ink and the page
sit in different slots on each half, so they now name `foreground` and `background` and come
out as hex. `sel_text` on light was slot 15, which is `surface`, and it is `background` now
because it is a label painted over the tag's own fill, the same answer herdr's chip gives, and
the two neutrals are a step apart. `sel_bg` is `highlight` and `desc_sel` is `subtext`, so the
dark bar moved from `#3b3552` to `#3a2e56` and light `desc_sel` from `#5c5c5f` to `#5c5a6a`,
both within the units herdr already moved by. iris has no reload, it reads the file at start,
so a new pane is the test. `dotfiles/iris/CLAUDE.md` is new and carries that, and the root
`CLAUDE.md` iris section now points at the roles rather than at herdr's tokens.

**2026-09-15 18:48.** Confirmed in a new pane, the iris selected row looks right.

**2026-09-15 18:55.** fzf. No map and no emitter, because once the bar is a slot nothing fzf
draws is a hex. Ghostty's map declares `palette16 = highlight`, the first slot no ANSI name
claims, since Ghostty paints all 256 and the finding that every slot fails was only ever
measured on the sixteen. The options string lived in `.zshrc.custom` and `.tmux.conf` and now
lives once in `dotfiles/zsh/.config/fzf/fzfrc`, which fzf rereads at every launch through
`FZF_DEFAULT_OPTS_FILE`, guarded in both places because a missing file is a hard error. That
also ends the herdr rule that a palette edit needs the server restarted, since what the server
freezes is now a constant path. `find.sh` lost its draw time bar. `fzf-appearance-colour.md` is
closed and its slot rejection corrected rather than deleted.

**2026-09-15 19:23.** Asked for the greens out of fzf and the selected row on herdr's
grey. The bar already was, slot 16 is the highlight role, and what was on screen was Ghostty
not yet reloaded, so slot 16 still held the stock cube black, and the herdr finder running on
the server's frozen old string. The greens were real, slot 2 on the matched text, the prompt
and the pointer, and all three moved to slot 4 so the picker leads with the one accent the way
herdr's panel does. marker and spinner keep slot 3.
 Corrected 19:36, the greens asked about were fzf's own
defaults showing through a stale variable, not Aura's, and the move to slot 4 is undone below.
**2026-09-15 19:36.** Three things, all from one screenshot pair on the light half. The stale
picture was a pane whose environment still carried the old `FZF_DEFAULT_OPTS` string beside the
new path, and fzf applies the file first and the variable after, so the inherited string won and
fzf's own cube greens showed. `.zshrc.custom` now unsets the variable before exporting the path,
because the file is the declared owner and an inherited copy has no standing. The earlier reading
that the greens themselves were unwanted was wrong, the pale ones were cube 108 and 109, and the
prompt, pointer and matched text are back on slot 2, Aura's green. Two asks by eye. The footer
should read in the grey of herdr's secondary line, which is the overlay role, and no slot among
the sixteen holds it on both halves, so slot 17 is declared for it the way 16 was. And the bar on
the light half should be the grey of herdr's focused row rather than its navigate row, so slot
16 is declared per half in Ghostty's map, `surface` on light and `highlight` on dark, which is a
tool's exception pointing at a role and exactly what the per half sections are for. Ghostty needs
another reload for slot 17.

**2026-09-15 19:56.** Two more by eye on fzf. The left bar on every ordinary row is
fzf's gutter, a ▌ glyph since 0.6x painted in the gutter colour as a foreground, so `gutter:-1`
left it in the ink, dark on light and light on dark, found by reading the frame off a pty
where each row began `ESC[0m▌`. It reads slot 18 now, declared as `dim`, the rule herdr's
borders take. And the bar under the current row is a neutral on both halves, `surface` on
light as before and `dim` on dark instead of `highlight`, because a purple bar read as an
accent rather than a lift and dark `surface` at 0.03 is too faint to carry a row.

**2026-09-15 20:54.** Confirmed by eye on both halves after the Ghostty reload, fzf is
satisfactory. The navy gutter seen on light before that reload was Ghostty's stock cube value
for slot 18, and on dark the same stock navy had passed for a quiet bar by accident.

**2026-09-15 23:08.** tmux. Its one hex, `@pill_grey '#3d3949'`, becomes `colour16`,
the same declared slot fzf's current row reads, on the reasoning that the current window and
session are the row the cursor is on. That forced the text on the block to change, since
`white` is slot 7 and slot 7 on the light half is the faint `dim` grey, so it is `default`
at rest, and on a signal colour it is `colour19`, a new slot declared as `background`,
because `black` is the page on dark and the ink on light and no slot among the sixteen is the
page on both. The bar's plain entries and the session strip were `white` too and are
`default` now, the same defect in the same place. Brought as two questions and answered by
proceed. Ghostty needs a reload for slot 19, the tmux server was not running so nothing to
reload there.

**2026-09-15 23:11.** The tmux pickers did not follow the file, because `fzf-base.sh`
overrode the current row as reverse green, `bg+:-1,fg+:2:reverse,hl+:2:reverse:bold`, from
when no slot could carry a bar. The override is gone and only the frame and label remain
there, so every tmux popup draws the same grey bar and green matches the herdr finder does.

**2026-09-15 23:14.** Confirmed by eye, the tmux bar and its pickers are acceptable.

**2026-09-15 23:16.** The Claude statusline. Its two truecolour greys, chosen by reading
AppleInterfaceStyle because no slot among the sixteen held a chrome grey, are one escape now,
slot 17, the overlay role the fzf footer already reads. The script no longer asks which half it
is on, the terminal paints the slot from whichever half it holds, and the `defaults`
declaration in the claude package went with the call. That was the last hand copy in any
stowed package.

**2026-09-15 23:28.** Confirmed by eye, the statusline grey looks right.

**2026-09-15 23:40.** Checker hardening begins, no visible change. First, one awk pass per
half. The checker spawned awk for every role lookup, every field of every rule, every blend
and every map key, 340 processes in a full run and 204 for `--show`, growing with each tool.
Bash 3.2 has no associative arrays, so the lookup could not be built in the shell, and the
whole resolution of a half moved into one awk program that loads the palette's records once
and carries the field reader and the blend arithmetic with it. A map is answered the same
way, the merge, the sort and one resolving pass, with the sort kept between the two so the
order a key reaches the emitter in is unchanged. `--show` joins the two halves in one pass. 50
processes in a full run now and 11 for `--show`, the rest being the readers, the per map
duplicate check, and the emitters' own. Proved byte identical by diffing `--show` and all five
generated files before and after, in a clone under the scratchpad. The error output was
compared the same way, on a palette broken five ways and a map broken three ways, and was
identical too, once a first comparison that ran the old script and the new one on the same
tree was redone with the generated file restored between them, since the first run had
regenerated it and the second found it current. `lookup` stays for the three keys of
`active.toml`, which are not per half.

**2026-09-15 23:41.** Second, a duplicate map key reported once. The check ran inside the per
half resolver over the top level and that half's section, so a top level duplicate was
reported twice, and on a held mode a duplicate under the section of the half not being read
was never reported at all, proved by holding dark with `palette0` written twice under
`[light]`, where the old check said nothing and the new one names it. The map is now read once
per tool and checked across every section before either half resolves, and a map that fails
the read skips its emitter, where before the emitter was handed an empty map and rewrote the
generated file from it, which is how a duplicate key used to cost a stale error on top of its
own. The duplicate list is sorted so the order is the same on every run. `--show` and every
generated file still byte identical.

**2026-09-15 23:43.** Third, a comma inside quotes inside an inline table. The field reader
splits a table on commas and rejoins only the halves of an array, so a quoted value holding
one was cut in two with nothing said. Measured on three cases in a clone. `{ color = "purple,
alpha = 0.90", alpha = 0.14 }` resolved `selection` to `#946de8` and reported nothing, the
0.90 read out of the quotes. `{ mix = ["gray, white"], amount = 0.50 }` resolved right by
accident, the split and the strip landing on the two names. `{ color = "pur,ple", alpha =
0.14 }` reported a colour named `pur` that the palette does not define, which is true and
misleading. The reader refuses all three now with the line number, the way it refuses a nested
table, since refusing is the smaller change and nothing here has ever needed a comma inside a
value. The subset paragraph in `theme/CLAUDE.md` says so.

**2026-09-15 23:45.** Fourth, hex outside the palette checked in every file under `dotfiles`,
not only in the maps, the emitters, `VOCABULARY` and `active.toml`. A file carrying the
generated banner is exempt, which also exempts the hand written part of a file an emitter
owns only in part, herdr's and iris's, a known limit of exempting by file. A file is reported
once with its count and its first line, since a whole hand written theme is one finding.
Fifteen files fail it, and the expectation that kitty and wezterm would be the two was half
right. wezterm names WezTerm's bundled `Aura (Gogh)` scheme and carries no hex at all. kitty
fails twice, its theme file, and its `kitty.conf` where all thirty one hits sit inside kitty's
own commented documentation. alacritty, also unstowed, carries a full hand written Aura.
Three Ghostty variant files, `aura-soft-dark`, `aura-dark-soft-text` and
`aura-soft-dark-soft-text`, are stowed, hand written, and nothing references them, which
contradicts the claim in `theme/CLAUDE.md` that nothing stowed carries a copy. Hammerspoon has
six, the panel chrome in `settings.lua`, the same four preview defaults repeated in four
files, and forty one brand colours for language and framework icons in `icons.lua`, which are
not the palette's. The Claude `html-reports` skill carries a monochrome report palette in its
`SKILL.md` and its template, a document style rather than a tool theme. And one comment in
Neovim's `lualine.lua` cites two hex values in prose. Brought before any exemption or map is
decided. The Status line here and the last paragraph of `theme/CLAUDE.md` wait on that
decision, since both say kitty and wezterm are the only holdouts.

**2026-09-16 00:23.** The fifteen settled, with Milos's three answers, kitty and alacritty might run
again so they are deferred with the reason recorded, the cleanup as judged best, and commit
only what is meaningful. The three Ghostty variants are deleted, stowed, hand written,
referenced by nothing since the generated files, and a soft Aura is a second palette file in
`active.toml` if it is ever wanted. kitty and alacritty are package declarations, because a map
and emitter for a tool nobody runs is guesswork and each states it gets one the day it runs.
Hammerspoon is a package declaration too, since its map and emitter at the package root is
real design and the four plugin fallbacks are a plugin change, each to be asked for on its
own, and the same declaration covers the brand colours in `icons.lua`, which will never be the
palette's. The html-reports skill carries a file line in `SKILL.md` and its template, a
document palette rather than a tool theme. The lualine comment names the page on the primary
rather than two hex values. The contract is two declarations rather than one because they
answer different questions, a package that is not painted at all speaks once where it already
speaks, and a lone file inside a painted package speaks in place. Four checker refusals were
proved on fixtures in a clone, a package reason left empty, a file line with no reason, a
package that both emits and exempts, and a markdown closer that the first version failed to
strip because BSD sed has no alternation in a basic expression.

**2026-09-16 00:36.** Asked what else was missed. Three things. The split between the
declaration and this file was deliberate and unrecorded, and is now the two Rejected entries
above. `decisions/ghostty-aura-theme.md` still said all four variants were carried, and its
Status, Now and log say what is true. And the rule that a map, an emitter and an exemption go in
`.stow-local-ignore` was a line in `theme/CLAUDE.md` that nothing checked, so the checker now
refuses a theme file at a package root that stow would carry home.

**2026-09-16 00:44.** `dotfiles/ghostty/CLAUDE.md` is written, the per module convention
having been skipped for the one tool every slot painter follows. It carries the reload
keystroke, the four declared slots, and the swap of the neutral slots by half, each of which
cost a round earlier in this track. A `window-save-state` line written twice in `config` went
with it, found while reading the file to write the guide.

**2026-10-14 10:05.** Hammerspoon is painted now, through themes. The panel chrome and the
chooser text colours no longer live in `config/settings.lua`. A theme is a file under
`dotfiles/hammerspoon/.hammerspoon/config/themes`, named for itself, with a `[dark]` and a
`[light]` section of ten keys, and Olm reads the one chosen on the Olm Settings page, applying
it on the next draw with no reload. `default.toml` is hand chosen, exactly the colours settings
held, with the two row text greys written as the hex they come to, white 0.92, 0.55, 0.15 and
0.42 as ebebeb, 8c8c8c, 262626 and 6b6b6b, so a draw differs from before by at most 0.4 of an 8
bit step, which the parity probes allow as one step and print. It carries a `theme-exempt` line
for that reason. `aura.toml` is generated by the package's own `theme-emit` from
`theme-map`, the repository's Aura palette, and the package's `theme-exempt` file is deleted
since the package is painted. What stays exempt, each with a line in its own file, is the
processes icon brand colours, which will never be the palette's, the four plugin preview
fallbacks, the native provider's fallback and the kit's shipped fallbacks, all of which wait
for stage four of the kit, and the hex fixtures in two unit cases and one parity probe. The
two views the readers outside the kit still hold, a chooserTheme shaped table and a surface
shaped one, are rewritten in place from the live theme on every switch, and stage four retires
both. The parity probes had to change shape to hold. Their old side is the ref, which is
already built on the kit, so each probe now draws the ref through the ref's own kit over the
ref's own settings, and the new side through this checkout's kit over its default theme.

**2026-12-05 11:43.** mddog is painted, asked by Milos the day it joined. mddog takes a
theme as a CSS file of `--mddog-` tokens with literal hex values and picks a light and dark pair
by asking the terminal, so `dotfiles/mddog/theme-emit` writes `mdj-dark.css` and `mdj-light.css`
beside its config and the config names both. Each file names mddog's own GitHub theme of its half
as a base, so what the map leaves out, the type and layout tokens and the two diff tints, falls
through to it. The diff tints want a green and a red faded into the page, which no role names, and
adding two roles for one tool's diff view was not worth it yet.
