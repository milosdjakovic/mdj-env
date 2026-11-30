# Olm's config, its format and its home

Step 8.1 of `docs/PLAN-STANDALONE.md`, open question 7. Written on 2026-11-29 for Milos to decide
from, and decided the same day, every recommendation taken. Step 8.2 converts the files and has the
app read them.

The aim is one config that Olm.app reads itself, kept in this repository and linked by stow, with
Hammerspoon reading the very same files until it goes. Every tool still to port in stages 6 and 7
then reads its settings from that config, rather than from a share Hammerspoon writes for it now
and rewires after 8.2, which is why 8.1 and 8.2 come first.

## What the config is today

Everything a person edits sits in `dotfiles/hammerspoon/.hammerspoon/config/`, linked to
`~/.hammerspoon/config`, and only `init.lua` and `root/compose.lua` read it, through `require`.

| File | What it holds | Pure data |
|---|---|---|
| `settings.lua` | the chooser, the surface, spacing, motion, the cheat sheet, placement's seed, key repeat, capture's order, the storage roots | no, two constant tables and three paths worked out with `debug.getinfo` |
| `keymap.lua` | keys, leaders, roles, aliases, list keys | no, a loop at the end lays this machine's app keys under its own |
| `plugins.lua` | each plugin's switch, overrides and data, and the bridge's flip switches | no, it `require`s six other files and wires their values into plugins |
| `apps.lua` | the catalog of app names and bundle ids | no, a loop lays this machine's ids over it |
| `toggles.lua` | app styles, popup for Ghostty, Herdr and Rex | yes |
| `displays.lua` | the settle delay, and this machine's profiles passed on | almost, one `require` |
| `filesearch.lua` | type words, folder roots, the prune lists, preview limits | yes |
| `processes.lua` | dev runtimes, ignored commands, project markers | yes |
| `machine.lua` | a reader, not config, loading the three `machine-*.lua` copies | no, it is code |
| `icons.toml`, `typography.toml`, `themes/*.toml` | the icon set, the five type roles, the eight colour roles | yes, TOML already |

Beside that are this machine's three copies, which `src/setup-hammerspoon-apps.sh` writes into
`~/.hammerspoon` from `machines/<name>/hammerspoon-apps.lua` and `hammerspoon-displays.lua`, plus
`machine-pieces.lua` from `src/machine.sh`. And there is the settings store,
`~/.olm/state/settings.json`, which Olm Settings writes. It is not part of this config and this step
leaves it alone (see the layering section below).

Olm.app reads none of these files today. What it knows of them arrives through the shares that
`root/compose.lua` writes into `~/.olm/run`: `keymap.json`, `chooser.json`, `settings.json`,
`filesearch.json`, `kbd.json`, the `*keys.json` files and the rest.

## The format

**Recommended: TOML, in a subset this project states, read by one small reader on each side and
held to one set of fixtures.**

TOML is what `icons.toml`, `typography.toml` and the themes already are, and what the 2026-11-05
rejection in `decisions/olm-standalone.md` left open for "files the app reads itself". It keeps
comments, which most of these files are made of, and it has a plain table and array shape that
maps one to one onto what the Lua files return.

Neither side has a reader for it today, which is the cost of this choice.
- `lib/ui/toml.lua` reads only sections and string or whole number lines, which is all the themes
  need.
- The app has no TOML reader at all. Its package has no dependency outside this repository either.

So the reader is written twice, in Swift for the app and as an extension of `lib/ui/toml.lua` in Lua,
over a stated subset:
- comments
- `[table]` and `[a.b]` headers, and `[[array.of.tables]]`
- bare and quoted keys, so `"hyper+Q" = "vpn.open"` works
- strings, whole numbers, decimals and booleans
- arrays across several lines, and inline tables

Dates, multi line strings and dotted keys on the left of `=` are left out until something needs
them. A line outside the subset is refused with the file and the line number, as the theme reader
already does.

Both readers are checked by the plan's usual fixture discipline, one `test/fixtures/config/` set
that both sides parse to the same JSON. That is how every other port in this plan is held, and it is
why a hand written subset is safer here than two unrelated libraries. A Swift package such as
TOMLKit was considered. It wraps the C++ toml++ library, it would be the app's first outside
dependency, and it would still leave the Lua side needing a reader that agrees with it.

The other formats were considered and turned down:
- **Keep Lua.** The app would have to embed a Lua runtime only to read its config. The files are
  also code, with `require`, loops and `debug.getinfo`, which is why no reader but Lua can see what
  they hold.
- **JSON.** It has no comments, and these files are mostly comments.
- **YAML.** Swift has no reader for it either. Its implicit types and its indentation make a
  mistyped value read as a different one, where a refused line says what went wrong.
- **A property list.** It is not something a person edits by hand.

The conversion also moves logic out of the files. What the Lua files compute, the merges with this
machine's copies, the paths found next to the file and the cross wiring in `plugins.lua`, moves into
the readers and into `root/compose.lua`, where tests can reach it. A TOML file can only be data.

## The home

**Recommended: a stow package of its own, `dotfiles/olm/`, linked to `~/.config/olm/`, declared in
the package's `NO-FOLD` so the folder stays a real directory.**

`~/.config/<tool>` is where this repository already links Ghostty, kanata, lf and Neovim. Both Olm.app
and Hammerspoon can read it, and it outlives Hammerspoon, which `~/.hammerspoon/config` does not.

`NO-FOLD` matters because of the machine copies. They would sit in `~/.config/olm/machine/`, and a
folded link would write them into this checkout. That is the reason they sit beside `config/` today
rather than inside it, and the reason `.hammerspoon` is already in the hammerspoon package's
`NO-FOLD`.

The package is stowed wherever the hammerspoon piece or the olmapp piece is on, since both read it.
That is one line in the stow step's list and one in `machines/`.

The other homes were considered and turned down:
- **`~/.olm/config/`.** `~/.olm` is this machine's state, caches, logs and the socket, none of it
  in git. Linking a tracked folder into it mixes the two, and a person clearing state could take the
  config with it.
- **Keep `~/.hammerspoon/config/`.** It goes away with Hammerspoon, and the app would be reading
  another app's folder until then.

## What becomes of each file

| Today | In `~/.config/olm/` | What changes |
|---|---|---|
| `settings.lua` | `settings.toml` | The two constant tables go, and the reader checks the words instead. The three paths go, since the reader knows the themes, typography and icons sit beside it. |
| `keymap.lua` | `keymap.toml` | Chords become quoted keys. The merge with this machine's keys moves into the reader, keeping the rule that a chord here wins. |
| `plugins.lua` | `plugins.toml` | What a person sets stays: a plugin switched off, override fields, the clipboard's shortcut and the test suite's `global`. The wiring of other files into plugins stays here too, as data: `from` maps a name in a plugin's data to a path into another file, and `merge` lays a whole file into it. Revised 2026-11-29 during 8.2, since a core lib naming plugins is what the dry gate refuses. |
| the `bridge` block of `plugins.lua` | `migration.toml` | `serves`, `hosts`, `shadows` and the flip switches are the migration's own switches. A file of their own makes them easy to see and easy to delete at 9.2. The bridge takes it through `merge`, and its `shares` through `from`. |
| `apps.lua` | `apps.toml` | The overlay of this machine's ids moves into the reader. |
| `toggles.lua` | `toggles.toml` | Nothing, it is data. |
| `displays.lua` | `displays.toml` | Only `settleDelay`. The profiles come from this machine's copy. |
| `filesearch.lua`, `processes.lua` | `filesearch.toml`, `processes.toml` | Nothing, they are data. |
| `machine.lua` | none | It is a reader, and its job becomes the readers' job. |
| `icons.toml`, `typography.toml`, `themes/` | moved as they are | `theme-emit` writes `aura.toml` to the new folder. |
| `~/.hammerspoon/machine-*.lua` | `~/.config/olm/machine/apps.toml`, `displays.toml`, `pieces.toml` | Written by `src/setup-hammerspoon-apps.sh` and `src/machine.sh`, see below. |

The plugin manifests stay Lua. The 2026-11-05 rejection still holds for them: the app reads them
as JSON through the bridge, and each one moves with its plugin in stages 6 and 7.

## How Hammerspoon keeps reading the same files

One new Lua module, `lib/config.lua`, reads `~/.config/olm/` through the extended TOML reader.
It answers exactly the tables that `require("config.settings")`, `require("config.keymap")` and the
others answer today, merges and computed values included. `init.lua` and `root/compose.lua` change
in the one place they load the config, and no plugin learns anything, which is rule 5 of the plan.

A golden is the check, as 8.2 says. Before anything is converted, the whole resolved config, every
table Hammerspoon receives, is written to JSON from the Lua files. After the conversion the same dump
is taken from the TOML through `lib/config.lua`, and the two must match key for key.

The other readers of `config/` move in the same step, each named so none is missed:
- `theme-emit`
- `src/setup-hammerspoon-apps.sh`
- `test/parity-lib.lua`
- `plugins/olmtheme`
- `lib/ui/style.lua`, `lib/ui/appearance.lua` and the default provider's `init.lua`

The hammerspoon module's `AGENTS.md` also lists a `config/workspaces/` folder that no longer
exists. That line is corrected in the same change.

Hammerspoon still needs a reload to see an edit. In the app, the reader watches `~/.config/olm/`,
its own watcher in the app and nothing in Hammerspoon, so a setting the app owns applies on save,
which is rule 11. Each part the app reads directly is one share fewer for `root/compose.lua` to
write.

Going back, rule 2, is the Lua files. They stay in git untouched until 8.2's switch has been tried
in both directions, and `init.lua` reads them whenever `~/.config/olm/` is not there. Deleting them
afterwards is a separate act, with Milos's go ahead, which is rule 6.

## The files, the settings store and the machine copies

The layering stays as it is. The files are what this repository carries to every machine, and they
are the seed. The store is this Mac's choices made in Olm Settings, laid over the seed, and Export
and Import carry the store. An entry in a file that locks a setting, a leader in `keymap.toml` or a
plugin switched off in `plugins.toml`, keeps locking it. Whether the two should become one is a
question for 8.4, when the app decides the settings, and not for this step.

The machine files of rule 9 of the repository's `AGENTS.md` become TOML too. Rule 2 there matters
here, since only the machine a session runs on is its to describe.
- This machine, `Jelenas-MacBook-Pro`, and `machines/default/` can be converted in 8.2.
- `Miloss-MacBook-Pro-Vicert`'s `hammerspoon-apps.lua` and `hammerspoon-displays.lua` are another
  machine's files, and this session does not touch them.

So during the move `src/setup-hammerspoon-apps.sh` accepts either form, and each machine's
`--capture` writes TOML on that machine. Until then, Hammerspoon reads a Lua copy as it does now, and
the app takes what it needs of that machine's keys from its own app catalog, step 6.2b, which already
holds them.

## Decisions, taken by Milos on 2026-11-29, every recommendation

1. **Format.** TOML in the stated subset, with a reader on each side written here and held to shared
   fixtures (recommended). Or TOML through TOMLKit on the app's side, the app's first outside package.
2. **Home.** `~/.config/olm/` from a new `dotfiles/olm` package, a real directory through `NO-FOLD`
   (recommended). Or `~/.olm/config/`.
3. **The migration switches.** In `migration.toml` of their own (recommended), or kept in
   `plugins.toml`.
4. **Other machines' files.** Converted only on their own machine through `--capture`, with setup
   reading both forms meanwhile (recommended). Or converted here in 8.2, which needs your explicit
   word for `Miloss-MacBook-Pro-Vicert`'s files.

## What 8.2 then does, in order

1. Record the golden of the resolved config from the Lua files.
2. Write the TOML subset's fixtures, then the Swift reader and the Lua reader, until both pass.
3. Create `dotfiles/olm`, its `NO-FOLD` and its `.stow-local-ignore`, add it to the stow list and
   `machines/`, and stow it.
4. Write each file once, by hand, since a converter carries values and these files are mostly
   comments. The golden proves the values. Read every file in `git diff` before committing it.
5. Add `lib/config.lua`, point `init.lua` and `root/compose.lua` at it, and compare the golden.
6. The app reads the folder itself and watches it, starting with what the tools still to port need
   and what the shares carry now, `filesearch.json` first.
7. Move the other readers, `theme-emit`, the setup script and the tests. Then update the docs that
   name `config/`, the module `AGENTS.md`, rule 9 of the root `AGENTS.md`, and the `olm-plugin`
   skill.
8. Try going back by unstowing the package, and check that Hammerspoon reads the Lua files again
   with a clean console.
