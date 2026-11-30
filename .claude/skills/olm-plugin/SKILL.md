---
name: olm-plugin
description: Build, change, or review a plugin in the Olm Hammerspoon spoon under dotfiles/hammerspoon/.hammerspoon/Spoons/Olm.spoon. Use for any new picker or chooser tool, launcher row, Hyper context, stage presentation, manifest change, or any question about how an Olm plugin should be shaped or behave. Carries the decision rules for choosing a surface, nesting levels, plugin anatomy, dependency declarations, and the gates before commit.
---

# Olm plugin work

This skill holds the judgment layer, which shape to pick, how a plugin behaves, and what it
never does. The field level truth lives in the tree next to the code and this skill routes to
it rather than repeating it. Where this skill and the code disagree, the code is reality, the
disagreement is a finding to report, and the fix lands in this skill in the same change that
moved the behavior. This skill names files and rules. It never cites line numbers, counts, or
measurements, because those drift silently. Paths below that start at `Spoons/Olm.spoon`
are rooted at `dotfiles/hammerspoon/.hammerspoon` in this repository.

An external plugin for Olm.app, a folder with `olm-plugin.json` and Swift sources run sandboxed from
`~/.olm/plugins`, is the `olm-app-plugin` skill's, not this one's.

## Read order

Since Olm's step 8.2 the person's config is TOML in `~/.config/olm`, from the `dotfiles/olm`
package, so wherever this skill or a doc names `config/<name>.lua` for a setting, the live file is
`<name>.toml` there, `keymap.toml`, `plugins.toml`, `settings.toml` and the rest. The Lua files
under `config/` are read only when that folder is missing, the way back, and go once Milos says so.
`dotfiles/olm/AGENTS.md` has the format.

Do not start from memory of how these plugins look. The contract has moved several times and a
plugin written from a stale mental model registers, reports success, and shows nothing.

1. Read `Spoons/Olm.spoon/docs/PLUGIN-AUTHORING.md` in full. It is short and it is the recipe,
   the required fields, what each optional field costs, the stage words, every refusal the
   wiring layer prints, and the build order to follow step by step.
2. Read `Spoons/Olm.spoon/docs/PLUGIN-CONTRACT.md` only for depth on a field the recipe sent
   you to, never front to back instead of the recipe.
3. When changing an existing plugin, read that plugin's own `manifest.lua`, its `README.md`,
   and its `AGENTS.md` where it has one, and treat its stated design record as binding.
4. Name every part a person sees with the words in the Names section of
   `Spoons/Olm.spoon/AGENTS.md`, input field, list, row, preview pane, bottom bar, bar item, info
   pane, actions pane, action and shortcut, in code, comments, docs and conversation. The dry gate
   refuses the retired ones.
5. Before relying on any behavior a doc describes, open the file it cites and confirm the code
   still says that. The settled examples named below are worth reading beside the docs, since
   an example that loads today proves more than prose.

## Never propose a plugin, only build one that was asked for

Strict, stated 2026-09-15, and it comes before every rule below. Nothing in this skill is a
reason to suggest that a plugin is the answer to anything. Offering one as an option among
several is proposing it, and a choice picked from a menu somebody else wrote is not a request.

If a problem looks like it wants a watcher, a picker, or anything under Olm, and Milos has not
asked for one, do not name that as a possibility at all. Solve it in the layer the problem
lives in, the shell, a config file, a script, or say plainly that there is no way to do it
there and let him decide. Reaching up into Hammerspoon turns a small change into a new moving
part in the layer that runs everything else on the machine.

The rule exists because a shell colour problem became a plugin exactly this way. It was put on
a menu of three options, picked, built, gated, loaded live, and reverted in full the same hour.
Everything below applies once he has asked, and never before.

## The chooser means the default chooser

A request to change or fix something in the chooser targets the default chooser under
`Spoons/Olm.spoon/lib/chooser/providers/default`, and it is tested there. The legacy chooser is
deprecated and is touched only when a request names it.

## Choosing the shape of the interaction

Work down this ladder and stop at the first rung that fits. Each rung is cheaper, more
consistent, and more discoverable than the one below it.

1. No list at all. A plugin whose whole job is an action declares its actions as descriptors
   under `provides.actions`, suggests their keys in `defaults.bindings`, and shows nothing, and
   Olm gives every listed action its key, its cheat sheet row and its launcher row. A watcher
   declares wiring. WindowManager and Capture are the settled examples. The recipe is
   written for list tools, so for this shape read its "Keys on a leader" section and the
   contract's `provides` and `wiring` sections. Do not invent a list so the plugin has a face.
2. A typed word. When the thing beneath a row can be reached by typing, prefer a scope, the
   alias and a space in the launcher, declared through `provides` or `registry.scope`. A
   scope needs no Back row because deleting the text is the way back. A row is only worth
   adding where there is no text to delete. Choosing a scoped tool's launcher row holds its
   scope rows in the list already open rather than opening the tool standalone, and that
   comes from the tool declaring a presentation, never from `registry.hosted`, which is a
   diagnostics flag a listing reads and nothing the stage or the launcher's own row
   intercept ever consults. A list with a preview pane declares no scope at all, only
   `defaults.aliases`, since Olm builds its scope and opens the presentation for the alias with
   the alias kept in the field, so a typed word never shows the list without its pane. Stated
   by Milos on 2026-11-04, a plugin defines its aliases and Olm handles the rest.
3. A child level. When choosing a row means showing another list, the row's `select` answers
   a presentation table and the stage pushes it in place. DisplayProfiles is the settled
   example.
4. A page in place. When a row changes the list it is standing on and the person stays put,
   that is `intercept`, not a child. The clipboard's prune page is the settled example.
5. A new tool with its own chord. Only when nothing existing leads there, or the interaction
   genuinely needs its own key and context. This is the last resort, not the default.

## Choosing the surface

A searchable list the person picks from is a stage presentation, always. A plugin never builds
a window, never touches the chooser widget, and never holds chooser state, it declares a
presentation and reads the stage words off `opts`.

A list a person flips through with one repeated key, the way Command and Tab steps through apps,
is the same presentation and a `defaults.bindings` row whose action is `cycle`, stated by Milos
on 2026-10-26. The stage shows it bare, rows only, steps the highlight on each press, completes
on a pause, and hands a typed key to the app underneath, so a plugin never builds an event tap, a
timer or a highlight move for it. How a list is shown, bare or full, follows the door it came
through, `cycle` or `open`, and is never a plugin field. The authoring guide's Cycling a list
section has the shape, and Input Sources is the settled example.

A glanceable overlay nothing is typed into, a preview, a toast, a status card, is CanvasPanel
content, never a window of the plugin's own. A preview pane beside the rows is
declared on the surface, `previewPane = true`, which earns `opts.previewPane`, the shared preview pane in
`lib/previewpane.lua`. It owns the canvas, the dock, the surface, the empty state, the scroll and
the teardown, and the plugin hands it only what to draw, a describer answering a kit node or a
painter answering elements, so never copy that lifecycle into a plugin. Routine feedback goes out
through an injected callback the root draws on the shared panel. A preview pane is never hidden
while its presentation is showing, a highlight with nothing to describe calls `pane.clear()`,
which paints the shared empty state, so a reserved rect never sits there with nothing drawn in
it. The pane genuinely vanishes only when the stage tells it `onPositioned(nil, nil)`, which is
`pane.hide()`, and on close, which is `pane.destroy()`. A
grid of key badges under a held leader is the shared cheatsheet lib. Verbs come free, the
actions pane reads them from the registry declaration, so never build a second list to make
verbs discoverable.

A plugin never puts anything on screen itself, so every surface comes and goes the core's one way,
with the motion in `config/settings.lua`, and the plugin never meets an animation. Every message,
routine or a failure that stopped the action, goes out through the root's `notify` word declared
under `needs.data`, never `hs.alert`, and a preview, a toast or a list is handed to the core as above.
The dry gate refuses `hs.alert`, `hs.dialog`, `hs.webview`, `hs.drawing`, `hs.chooser.new`, a canvas
shown rather than snapshotted into an icon, and a window, panel, alert or popover in a plugin's own
Swift helper, `test/drygate-surfaces.lua`. A system surface the core has no answer for, a secure
password field, Quick Look, the system colour sampler, declares `surface-exempt, <reason>`. Stated by
Milos on 2026-11-02, retiring the hard failure exception for `hs.alert`.

## How levels behave

These rules are what make every plugin feel like the same instrument.

What a row offers beyond Return goes in the actions pane, never in a level of actions pushed for
that row. Return does the thing the row is for, and the rest are verbs of `surface.extra`, keyless
when they are for the panel alone, with `applies` when they fit only some rows, `confirm` for
anything destructive and `choices` for a pick of one of a few. A setting of the tool is a verb
with choices rather than a settings row leading to a page, and a choice this machine cannot take
is answered disabled rather than hidden. A setting whose choices are each on or off by itself,
which browsers a list reads, has every choice say `on`, and Olm draws the checkbox and keeps the
level open while a person flips them, so several are set in a row, stated by Milos on 2026-11-16.
Browser Tabs' Browsers action is the settled example, and it replaced a settings row and its page.
The panel holds only the actions of the plugin whose
list it opens over. No plugin adds a verb to another plugin's panel, and a setting of Olm is
never a verb there, stated by Milos on 2026-10-30. A verb that needs typed input, a
rename, opens its own level through `stagePush`. `docs/PLAN-ACTION-PANEL.md` and the contract's
surface section have it, and Workspaces is the settled example.

The info pane and the actions pane close on any key that acts on the list beneath, a move, typing, the preview pane's scroll or a verb, and the key still acts. Escape closes only the pane, and a shortcut that closes the list closes everything. The actions pane keeps its own keys, moving, Return, typing to filter its rows and its toggle. Both panes are the core's, so a plugin never holds one open. Stated by Milos on 2026-11-09.

A menu level's first row is Back, spelled Back, carrying the back glyph the existing menus
use. A level whose field is input, a name being typed for a capture, a new snapshot or a rename,
has no Back row and no hint row. With nothing typed it shows no row at all and its placeholder
says what to type, a rename's naming what is renamed, New name for and the old name, and once a
name is typed its one row saves it or says why it cannot. Backspace on the empty field leaves.
Stated by Milos on 2026-11-09. A confirm level's Cancel wears the actions pane's cancel mark,
never back's, since it refuses the verb rather than leaving a level. A typed scope has no Back row. Backspace on an empty field pops, the presentation's own
`back` answers first, and the stage pops only when it declines. A row that must leave its
level itself, a delete landing you above the thing you acted on, calls `stagePop` from inside
its own `intercept`, since a child can only ever push.

The highlight belongs to the person. A plugin never moves it, never caches the selected row,
and reads it only through the stage words. The stage stepping it on a cycle key is the one place
the core moves it, the person's own repeated key, and no stage word lets a plugin do the same. An async answer lands on its own level via the
token discipline in the authoring guide, or not at all. A redraw that resets to the top is
sanctioned only when a reorder left no row worth preserving. A row that mutates the list it
is standing on answers "stay" from intercept, never plain true, so the highlight never
leaves the row the person chose, and a page of options a person flips never pops or closes
on selection, leaving is always the person's own key. Plain true from intercept is for a
wholesale swap of the list and nothing else. A list whose rows can appear or vanish above the
highlight, on a stay or an async redraw, gives every item a stable `key`, and the stage holds
the highlight on that item, typed query included, while a row with no key keeps its number.
The key is a string or a number and unique within the list, since a table built afresh on each
rebuild never compares equal and a duplicate lands the highlight on the first row carrying it.

A list of items a person picks from always filters on the shared matcher, so leave matcher
undeclared. A row is found by its title first and its subtitle after, and a word it should
answer to without showing goes in `keywords`, never padded into the title or the subtitle.
Keywords are words a person would actually type that are not in the title, a synonym, an
abbreviation, an old or an Apple name, a closely related task. Keep them to a few comma
separated phrases, each what a person types as one thing. Never a title word, never a generic word
that would match half a list, never a sentence and never the description. They match at a word
start or as a phrase typed run together, below any title match, and the words of a query match on
their own with a bonus for staying in one phrase. The authoring guide carries the detail. A
subtitle that is a prefix, a status or a chord is taken out of search by setting `filterText` to
the title, except on a page whose rows are the chords themselves, where a chord is what a person
looks a key up by, which the Rejected section of `decisions/olm-keymap.md` records. `lib/chooser/rank.lua`
states the vocabulary. No list matches or ranks its own rows, the launcher included, whose learned query
memory is a `bonus` like every other list's recency. `matcher` is absent or `false`, never a
strategy name, and `false` only declares a field that is not a search, an input page where the
typed text is a name, a duration or a level, or a confirm, with a `-- search-exempt, <reason>`
comment, the comma required, on its line or the line above. The dry gate checks what it can see
statically, `test/drygate-search.lua` states the shapes, a false or named matcher, a call of a
matcher or of a local aliasing one, the rank engine outside its three hosts, a find of the typed
text deciding a row and a sort by a query or a match score, outside `lib/chooser`, `lib/ui` and
the tests. It cannot see a comparator or filter in another module, a weight table precomputed
from the query or a matcher reached through a parameter, so a review checks those by reading.
There is no exception list beyond those comments. A row that always shows comes in two kinds, and neither fakes a match through
`filterText` or a hand filter in the supplier. `pinned = true` is a door or a placeholder, Back,
a capture or new snapshot row, Apply now, which keeps its place on an empty query and trails the
matches under a typed one, so Enter takes the best match. `fromQuery = true` is a row made from
what was typed, a calculator answer, a conversion, a scope's already filtered rows, which leads
under a typed query. `tier` and `bonus` order rows without changing what matches. A row with
further names a person might type, a tab's host and address or a clipboard entry's body, lists
them in `names`, never in the title or keywords, since names match at the title's levels and
keywords below them. A field that carries its own grammar, a root, an extension or a kind before
the word, declares `searchText` on the presentation or scope, a member answering the text to
rank by, so the grammar stays in the plugin and the search stays shared, never a hand filter. A
list of thousands declares `rowLimit` and hands the engine every row, never capping in the
supplier, since a cap there cuts before ranking. A false matcher on a long list shows an unfiltered list and nothing
notices.

A row's subtitle fits on one line, so a launcher row's `row.detail` is a short verb phrase of a
few words saying what the tool is for, never a list of what it can do, and a search word it drops
goes in `keywords`. The authoring guide has the measured limit and the dry gate refuses a launcher
subtitle past it. A status row's subtitle keeps to the same length. Stated by Milos on 2026-11-03.

Names and verbs are in Title Case, the way macOS writes a menu item or a button, with short
articles and prepositions lowercase, Paste Next, Reveal in Finder, Up a Level. A plugin's
`defaults.description` is its `about.title` word for word, so the launcher, the cheat sheet and the
actions pane name it alike. A subtitle a list shows on its own starts with a capital, One moment,
while a launcher detail stays lowercase, since it follows the word before the middot. A status
title that reads as a sentence, No matches, keeps sentence case. Stated by Milos on 2026-11-03.

The word that leads a launcher subtitle is never declared. It says what Return does, Application,
Plugin for a plugin's own row, Olm Settings, System Action, Olm, or the plugin's `about.title` for
a row it adds, and Olm works it out. A plugin says only `system = true`, on a descriptor or on
`registry.row`, when Return changes the Mac itself and closes, and `row.settings = true` when its
row opens a page that changes Olm. `row.category` and a descriptor's `subtitle` are refused. The
authoring guide has the dictionary. Stated by Milos on 2026-11-03.

The placeholder names the list, never a key, and no user visible text anywhere names a
physical key, since bindings live in the manifest and the hint surfaces already say them.
A child inherits everything it does not declare, so declare only what genuinely differs.

## Anatomy

Two shapes are legitimate. A plugin with no moving parts is `manifest.lua`, `init.lua`, and
`README.md`. A plugin built around swappable behavior splits into an engine that owns state
and no policy, a contract its providers satisfy with a validate step, one self contained file
per provider, and a chooser or store file when those earn their keep, with `init.lua` as the
plugin's own composition root, loading siblings by `loadfile` and naming the concrete pieces.
Capture is the settled example of that file shape, and Clipboard shows the same idea grown
larger, its engine a manager subpackage rather than one file. Never `require` a sibling, the spoon directory
is not on the module path, and never add the engine and contract ceremony to a plugin with one
behavior.

The manifest is pure data, loads with nothing required, and never touches `hs`. The directory
is one lowercase word. The identity is the directory unless it needs a different spelling,
camelCase being the common case and a genuinely different word the rare one, in which case
declare `name` and spell `surface.context` identically.

Every plugin carries a `README.md` in the house shape, a paragraph on what it does, a line on
how it opens and where it appears, a line on the in list keys. A plugin earns a `AGENTS.md`
only when it holds decisions or measured findings a future reader would otherwise rediscover
the hard way, and that file records why, never what.

## What a plugin never does

A plugin receives its whole world through `configure(opts)` and through the stage words it
declared. It never references `spoon.Olm`, never loads a lib file by path, never builds an
`hs.chooser`, an `hs.hotkey`, or an eventtap for a leader key, never calls a bind function of any
leader, since Olm binds every key from its keymap, and never resolves where a tool is installed. External binaries and bundles are declared in `needs.tools` and arrive through
the scoped `deps` adapter, and anything undeclared answers nothing by design.

Never set a font, a size, a line height or a colour literal. Text goes through the UI kit,
`needs.lib.ui`, by one of the five typography roles, and the hammerspoon `AGENTS.md` section
on Olm typography is the rule and says which role fits where. Colour is the same kind of rule.
A plugin names one of the eight colour roles and never a hex, a colour table or a palette
colour, accents are ranks that a graph takes in order, and the section of that `AGENTS.md` on Olm
colour says what each role is for. A pane that needs something the kit cannot draw is a finding
to report, never a reason for a local literal.

Never write a key glyph. A shortcut a plugin shows, a menu item's or anything else's, is a chord of
Olm's one key vocabulary, `needs.lib.kbd` from `lib/kbd.lua`, built from its key names with
`kbd.binding` or from constants such as `kbd.Cmd`, and spelled as text with `kbd.text`, its keys with
nothing between them. A chord is a list of keys and never a string, so never join glyphs or key
names into one. The hammerspoon `AGENTS.md` section on Olm keys is the rule, the dry gate refuses a
key glyph outside `lib/kbd.lua`, and Menu Search is the settled example. Stated by Milos on 2026-11-02.

Never draw a row icon. A plugin declares its icons in its manifest `icons` table and names one
on a row with `icon = "key"`, or with a table spec such as `icon = { emoji = flag }` for a glyph
that is content, and Olm draws it. The plugin's own identity icon is `defaults.icon`, a key into
the same `icons`, named for the plugin, and a binding or a verb names its icon the same way. Every
entry gets an `sf` name beside its `emoji`, each checked to exist before it is written, and content
is the only spec without one. A verb's icon, the primary, the secondary and every `extra` row,
pictures what the verb does, never the key that runs it, so never a return arrow, a command
glyph or any other key glyph, since the actions pane already prints the chord beside the icon
and the two read as one key twice. Stated by Milos on 2026-10-30. Olm's own fallback for a
primary or a secondary naming no icon is exactly that key glyph, so a `surface` always names an
icon on its `primary` and its `secondary`, declared in the manifest's `icons`, Apply a
`checkmark.circle`, Copy a `doc.on.doc`. Every `sf` symbol is an outline glyph, judged by how it renders and not only by its
name, since some symbols draw a solid body without `.fill` in the name. A plugin never declares a
marker for a state. A row says what the state means and Olm draws the mark. `chosen = true` or
`false` is one of many, the radio pair `circle.inset.filled` and `circle`, 🔘 and ⚪. `on = true` or
`false` is each row on or off by itself, the checkbox pair `checkmark.square` and `square`, ☑️
and ⬜. A row whose other choices keep a picture of their own, a flag or a device kind, leaves
`chosen` unset on those. Each pair differs by shape, never by colour alone, so a plugin never
declares either pair, a switch, or a circle told apart from another only by its colour, 🟢 beside 🔴.
A verb's check mark, Apply's ✅, is a verb icon and stays allowed, a permission is `hand.raised` ✋,
and the lock is only a VPN's secure or not. A row a person chooses to do something wears what
choosing it does, its intent, never the state it is about, so a row that asks for a permission
wears ✅ and ✋ stays for a row that only says one is held back, stated by Milos on 2026-11-09. The registrar refuses such a plugin at load and the dry
gate refuses it before, both through `validateMarkers` in `lib/registrar.lua`, the gate also refuses
a marker emoji or sf symbol written into a row's table spec in code, and stamping names in the console a list
with several rows saying `chosen = true` and a row saying both. Stated by Milos on 2026-11-02 and
2026-11-03, replacing the green and red circles of 2026-10-16. A row that carries a real picture keeps its `image`. The
active icon set is one setting in `config/icons.toml`, and the dry gate refuses a plugin file
that draws a canvas into an image.

Never write an install command anywhere, not in code, not in a comment, not in help text a
person reads. The repository root holds the answer key for where every tool comes from.

## What declaring earns

Every plugin receives `after` and `log` without asking. Declaring a `surface` earns the shared
chooser factory, the theme, and the placeholder, and `previewPane = true` on it earns the preview pane. The docked panel callbacks are a separate per
plugin grant shaped by the plugin's own stated declaration, and the contract holds the detail.
Declaring
`needs.tools` earns `deps`. Declaring `needs.lib` earns the named lib instance, and the set in
real use is small, paste for insertion, recency for lift to front ordering, storage for cache
and data paths, plus `leader`, a view answering only whether any held leader is down, for a
plugin whose wait for release is decided at the press, never to bind on, and the cheatsheet
renderer for the hosts that draw a sheet. Declaring `settings` earns Olm Settings rows for the plugin's own user data, a number, a switch, a checkbox, a text, a text of several `lines` for a list of entries, a choice, a `handler`, the app macOS opens a scheme with, `picks`, checkboxes over a list Olm.app finds, laid over that data on load and applied on reload. Declaring `abilities` asks Olm to do something with a permission of macOS's only Olm holds, each one of `lib/abilities.lua`'s list, on until the person turns it off, and never a permission of the plugin's own, decided by Milos on 2026-11-24. A plugin that provides links declares `receiveLinks`. A setting naming no section lands on the plugin's own page in Plugins, which Olm draws, so a plugin never builds a settings page, a settings row in its list or a verb for it, stated by Milos on 2026-11-24. DisplayProfiles is the settled example of a page and WindowManager of a setting on a section. Declaring `needs.data` with `source = "root"` earns a stage word or a root
value, and the vocabulary is deliberately shared, so grep the other manifests and reuse an
existing word before minting a new one, since a vocabulary of one word per plugin is a
vocabulary nobody can pay. Siblings exist and are rare, prefer not needing one, and a sibling
never names a host.

A plugin never binds a key and never builds a launcher row for something it can run. Declaring
`provides.actions`, a list of descriptors each with `name` and `run` required, plus a
`defaults.bindings` row naming each action, earns every one of those keys bound on its leader
through the core's one binder, and every action not marked `listed = false` a row in the
launcher's own catalog built by Olm from the descriptor's description, system flag, icon, keywords,
gate and kind, with the chord the keymap binds, run through the descriptor when chosen. A
malformed descriptor is refused by name and the rest is still wired. The list's order is the
rows' order, and a descriptor states `kind` exactly when its rows must keep a memory key they had
before, since kind and name are what the launcher remembers. A fact about the action, that it
repeats, that a predicate gates it, or that it posts a keystroke and must wait for the leader
that fired it to be released, `afterRelease = true`, goes on the descriptor, so a binding is an
action and a key and no plugin holds a leader to wait on. A key gated off is swallowed on every
leader rather than passed to the app in front. `provides.launcherRows` and `provides.launcherRun` remain only for rows that are not actions,
a pane list or a row computed from typing, and the contract has that row shape.

`defaults.bindings` is the only way a plugin suggests a key. A tool's or a host's own open key is
the row whose action is `open`, a row may name its own role or `leader = false` for a plain
combination that then states its modifiers, and a row naming none inherits `defaults.leader`,
which stays as that default role. `defaults.key`, `defaults.mods` and `registry.commands` are
retired and refused by name with what replaced them. A registry tool's open row binds on whichever
leader it names, the window leader included, and every leader's sheet, drawn by the one leader
sheet host, reads the keymap, so a key is listed where it is bound, filed under the descriptor's
`group` where it names one, a word, a table with a `title` and `faded = true`, or a function
asked at every show, in a block placed by the plugin's `defaults.cheatSheetOrder`. An action list
may be built from the plugin's own data in `configure`, one action per item, which is how the app
toggler answers one action per app, styled from its data, and System Settings one per pane, so a person
reaches any item from `config/keymap.lua` and the plugin's data holds no key. A descriptor
standing for an application names its bundle id in `app`, so Olm merges it into that app's launcher
row with its chord instead of listing it twice and draws its sheet row with the app's icon and
name. A plugin never supplies a sheet section, a key row or an app row's details of its own,
`provides.bindings`, `provides.cheatSheetSections` and `provides.launcherAppDetails` are retired
and refused by name.

Each concern has one way, and a plugin declares each thing in exactly one place.

| Concern | The one way |
|---|---|
| What a plugin can run | `provides.actions` descriptors |
| Which keys a plugin suggests | `defaults.bindings` |
| Which words a plugin suggests | `defaults.aliases` |
| A plugin's lists and their verbs | its `surface` block |
| A person's keys, list keys and aliases | `keymap.toml` in `~/.config/olm` |
| A plugin's data and its switch | `plugins.toml` in `~/.config/olm` |
| Which physical key is remapped | Olm's leader catalog |

Configuration splits three ways. The plugin proposes its own `defaults`, a leader role, its
`bindings`, aliases, an icon, and its `surface` with the keys of its own list verbs, and a person
overrides them outside the plugin. Every key, list key and alias a person sets is written in one
place, `config/keymap.lua`, a chord to `identity.action`, a role moved to another held leader, a
set of modifiers named as a leader, replacement aliases, and the `lists` section for the keys live
while a list is open, read by Olm's root alone, so a plugin never reads it, never learns a person's
keys and never assumes its action sits on the key it suggested. `config/plugins.lua` refuses
`key`, `mods`, `leader`, `bindings`, `surface` and `aliases` with a problem line naming
`config/keymap.lua`, and every other default is overridden in the plugin's entry there. A plugin
action is reachable from the keymap by its descriptor's `name`, its tool's open row is `open`, and
a list verb by the action name its `surface` gives it, so name actions as a person would write
them. The keys every list shares, the primary, the secondary, the two move keys, close, the action
panel and the info pane, are Olm's own `all` layer and never a plugin's, so a `surface` names only
its primary action, an optional `secondary` on Command and Return, and the `extra` rows it adds, and a key listed with `chord = false` stays the plugin's own fact. A surface
key names no leader. Every default list key rides the `list` role, which the person moves like
any role, and a person's list chord names its own leader, or none at all for a key the open list's
own field answers, so a plugin never assumes its list keys sit on Hyper. Person supplied policy
arrives as `needs.data` with `source = "user"`, always optional, always with a `breaks` sentence
and a working fallback.

A field on that configuration surface prefers a structural value over a loose quoted word, a
number, a boolean, a table, or a function rather than a string a plugin then matches against a
set of meanings only its own source code knows. A bare string is unchecked vocabulary, and
`config/plugins.lua` requires nothing from a plugin, so no plugin vocabulary can ever reach it and catch a typo
on the way in. AppToggler's own `hides` and `placement` fields are the settled example, a
boolean and a table or a function rather than a word like `"showAndHide"` naming a behaviour
from a set nothing validates. Where an enumeration genuinely cannot be avoided, validate it
loudly at bind time rather than letting an unrecognised word fail silently by matching nothing.

## Dependencies end to end

Declare the tool in `needs.tools` and nowhere else, the authoring guide holds the field detail
and the policy guidance. The plugin's half ends there. The other half lives at the repository
root, add the line to `DEPENDENCIES.map`, add the matching `Brewfile` entry for a package
manager origin, and run `./src/check-dependencies.sh` from the repository root until it
finishes with no error and no new warning naming the plugin.

## The gates

In order, before anything merges.

1. `./src/check-dependencies.sh` clean, from the repository root.
2. The dry gate, `Spoons/Olm.spoon/test/drygate.sh` under `dotfiles/hammerspoon/.hammerspoon`,
   lock free and instant. Run it and read
   the line naming your tool. It is the only thing that checks `registry.open` and scope members
   before a load, and it names a retired manifest field, so skipping it is how a typo becomes a
   key that does nothing. It also
   fails on any file outside `plugins/` that names a plugin, so core never learns your name, and
   it runs the composition root a second time with every plugin renamed and fails on any
   difference. A difference after a manifest change usually means the manifest names an
   identity in a field that proof does not rename, `test/drygate-rename.lua` lists the ones it
   does. It fails on a call of `hs.hotkey.bind`, `hs.hotkey.new` or any bind function under
   `plugins/` and `host/`, since Olm binds every key. And it fails on the shapes of a list matching, filtering or ranking by itself that a
   static scan can see, `test/drygate-search.lua` lists them and the ones it cannot, a finding
   naming the file and line, answered by handing the rows to the shared search or, for a field
   that is not a search, a `search-exempt, <reason>` comment. A green gate is not proof the rule
   holds, so read a new supplier for a filter or an order the scan cannot see. It runs the
   offline goldens last and fails on a stale one. A change to a key, a launcher row or a
   description moves them, so refresh them in the same commit with `test/goldens.sh --update`
   and read every changed line, never with a live `--update` and never by hand. The section on
   goldens in the spoon's `AGENTS.md` says why.
3. The unit cases, `test/units.sh` under `dotfiles/hammerspoon/.hammerspoon`, ending with no
   failure. A case the change made stale is updated in the same commit, never left, and the
   hammerspoon `AGENTS.md` says why. It needs the running Hammerspoon, so no gate enforces it.
4. One live load. This is the gate no static check replaces, and the discipline around the
   devlock, the console read, and the scheduled reload lives in the hammerspoon `AGENTS.md`.
   Never drive the screen or the keyboard for a test until Milos says start.
5. One real key press. Structure has never proven that a key fires.

Before the gates, one question of every list the change touches. Does it show a state? One of
many, choosing one turns the rest off, says `chosen`. Each row on or off by itself says `on`.
Neither keeps its own icon. Nothing in the list says a state by colour alone. No check can see a
star or a bolt used to mean on, so this question is the one place that case is caught.

## Style and commits

Comments and docs explain why, not what. Plain sentences, only periods and commas, no dashes
or hyphens in prose. Commits go on a branch in the `olm(scope)` style of the recent history,
and nothing merges or pushes unless asked.

## Keeping this skill true

When a rule here stops matching the tree, fix the rule in the same change. When Milos states a
new preference during plugin work, when the right panel is the right choice, how a new surface
should behave, fold it into this skill so the next cold session already knows. The skill stays
rules and routing, the tree stays the reference, and neither repeats the other.
