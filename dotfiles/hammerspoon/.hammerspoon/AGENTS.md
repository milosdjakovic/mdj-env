# Hammerspoon Configuration

Configuration in `dotfiles/hammerspoon/.hammerspoon/`:
- `init.lua` - Entry point, holding this machine's own data and preferences plus the one call into Olm
- `config/` - User-editable configuration (pure data)
  - `apps.lua` - App bundle ID registry
  - `displays.lua` - The settle delay every machine shares, and this machine's display profiles from `machine.lua`
  - `keymap.lua` - Every key and alias this person sets, one file Olm owns and reads as `cfg.keymap`, never a plugin. `keys` maps a chord, a leader or modifiers joined by `+` with the key last, to an action id such as `vpn.open`, `apptoggler.Safari` or `systemsettings.General`, or to `false` to free it. The Hyper app keys are not there, they are this machine's, see `machine.lua`. `leaders` names a set of real modifiers as a leader of its own, `roles` moves a role to another leader, and `aliases` replaces a plugin's launcher words. Empty means the shipped keys exactly, see the file's own header and `Spoons/Olm.spoon/lib/keymap.lua`
  - `machine.lua` - This machine's Hyper app keys, app ids and display profiles, read from `~/.hammerspoon/machine-apps.lua` and `machine-displays.lua`, and the pieces the config reads, the `olmapp` row today, from `machine-pieces.lua`, which the same step writes from `src/machine.sh` and `config/plugins.lua` hands to Olm's bridge host. `src/setup-hammerspoon-apps.sh` copies the first two there from `machines/<name>/hammerspoon-<kind>.lua` at the repository root or from the default beside it. `keymap.lua` adds the keys, `apps.lua` lays the ids over its catalog, `displays.lua` hands the profiles on, and a chord in `keymap.lua` wins over the same chord there. Rule 9 in the root `AGENTS.md` says how a key or a profile is changed, in this machine's file and never here, and what to do with one found changed directly. The copy sits beside `config/` because `config/` is a link into the repository, and the module's `NO-FOLD` keeps `~/.hammerspoon` a real directory
  - `plugins.lua` - One entry per plugin identity, holding that plugin's overrides of its manifest defaults, its person supplied data and its spoon global, or `false` to switch it off. Only a plugin under `plugins/` can be switched off, a host written `false` is refused with a console line, and a switch turned off in Olm Settings, saved in `~/.olm/state/settings.json` under `plugins.off`, joins these, see `Spoons/Olm.spoon/lib/pluginswitch.lua`
  - `settings.lua` - Global settings (margins, timing)
  - `workspaces/` - Workspace definitions (dev.lua, vicert.lua)
- `Spoons/` - Real Hammerspoon Spoons (reusable logic). The authoritative list is the
  `Spoons/` directory itself and the `hs.loadSpoon` calls at the top of `init.lua`. This
  file does not re-list the spoons, because a hand-kept roster drifts the moment one is
  added, renamed, or removed. Each spoon that carries a non-obvious decision has its own
  `AGENTS.md` beside its `init.lua`.

The composition root is `Spoons/Olm.spoon/root/compose.lua`, not `init.lua`. `init.lua`'s
own header says so directly, it holds this machine's own data and preferences plus the one
call into Olm, and everything that used to be three thousand lines of wiring now lives
inside the spoon, where a second person installing Olm would also need it. Below, wherever
this file still names `init.lua` for a piece of wiring, configuration, or policy, take the
true location to be `compose.lua` unless the text says otherwise.

The words for what a person sees in Olm, components such as the chooser, input field, list, row,
preview pane, bottom bar, bar item, info pane and actions pane, and the two concepts action and
shortcut, are settled in the Names section of `Spoons/Olm.spoon/AGENTS.md`. Use those in
conversation, docs and code, and no synonym. The dry gate refuses the retired words.

**The chooser means the default chooser.** When a request says to change or fix something in
the chooser, the work goes to the default chooser in `Spoons/Olm.spoon/lib/chooser/providers/default/`,
and it is made live and tested there. A rule, what a key or a choice does and when a callback fires,
lives in `Spoons/Olm.spoon/lib/chooser/engine/`, and drawing and raw input in the canvas view,
`providers/default/canvas.lua`, the split `Spoons/Olm.spoon/docs/CONTRACT-PICKER.md` explains. The legacy chooser, `providers/legacy.lua`, is deprecated
and kept only as a fallback. It is touched only when a request names it. Stated by the person on
2026-10-14, see `decisions/olm-chooser-keys.md`.

A list opened over a password field takes focus for as long as it is open, through the injected
`focusHold` and `Spoons/Olm.spoon/lib/securefocus.lua`, see the secure focus section of
`Spoons/Olm.spoon/AGENTS.md`.

Any work that creates or changes an Olm plugin goes through the `olm-plugin` skill, at
`.claude/skills/olm-plugin/SKILL.md` in this repository, rather than through this file. The
skill routes to `Spoons/Olm.spoon/docs/PLUGIN-AUTHORING.md` as the recipe to follow and to
`Spoons/Olm.spoon/docs/PLUGIN-CONTRACT.md` as the field reference once a manifest is
underway.

**External tools, and the one door to them.** A plugin that needs something from
outside Hammerspoon declares it in its own `manifest.lua`, under `needs.tools`, where an
entry carries a name, a kind, a locator, a policy, and what breaks without it. The
dependency door, `Spoons/Olm.spoon/lib/deps.lua`, is TOLD that set by the composition
root, probes the whole of it in one pass, and hands out a scoped adapter. That adapter is
the only way a plugin may obtain an external tool, and it answers only for what was
declared, so an undeclared ask returns nothing and names the asker in the console.
Declaring a tool is one entry and no wiring. The kinds, the policies, and where the line
is drawn on what is worth declaring at all are documented in `lib/deps.lua` and in
`Spoons/Olm.spoon/docs/PLUGIN-CONTRACT.md`.

**One tool, described once.** There used to be a second declaration system, plain files
named `dependencies` or `<base>.dependencies` sitting beside whatever knew each tool, and
for a while both existed at once. That is the arrangement where one tool is described in
two places and the two drift with nothing watching, and it went exactly that way, eight
plugins moved their declarations into their manifests, and the twenty files left behind
went on being read by the collector alone. The layer above then lost ten tools without a
word, `qalc` and `tmux` among them, so a fresh machine could have been set up without the
calculator the convert plugin is entirely built on. All twenty files are deleted and the
manifests are it.

What the per file placement was FOR still matters, though, and it is worth keeping the
reason rather than only the mechanism. A declaration beside one provider meant a missing
tool named the provider responsible rather than the whole plugin, so a backend stayed self
contained and adding one was a new file with nothing shared to edit. A tool entry carries
an optional `unit` field for that, naming the file inside the plugin that wanted it, so a
console line still reads `capture/macshot` rather than `capture`, and the generated
manifest one layer up still stamps that owner into its consumer column.

The adapter stays scoped to the plugin rather than to the unit, because the plugin root is
what the composition root injects into and what wires its own providers. The unit label
decides what a message says, and the plugin still decides who may ask.

**A plugin names a tool and never names how to install one.** This is the layering rule
that makes the rest work, and one half of it has been sharpened rather than dropped. A
declaration says it needs a binary called `displayplacer`, and it may also say that the
binary is the `displayplacer` formula, because a plugin built to travel to another machine
has to carry that answer with it and this repository's map will not be there. What it may
never do is name an install command, since that is a second copy of an answer the
repository already holds and the two drift apart. The declarations travel upward, collected
by `dotfiles/hammerspoon/dependencies-collect` into one generated `DEPENDENCIES` manifest
at the package root, and that manifest is this module's whole contract with the layer above,
which holds the complete map from a name to a formula, a cask, a tap, or a manual step and
refuses to disagree with anything a declaration states. So the layer above never looks
inside a plugin and nothing under this directory ever runs a package manager.

Reading those manifests takes Lua, since that is what they are written in, so the collector
finds them and hands them to a real interpreter rather than pattern matching at them from a
shell. `lua` is therefore declared like any other tool, in `dependencies-module`, as
optional, because only regenerating the contract stops working without it.

Four places used to break
this rule and all of them are gone, a set of hardcoded Homebrew prefixes, two console
lines advising a `brew` command, a chooser row offering to copy a `brew install` line to
the clipboard, and a generator script telling you to run one. The last two survived
longest because they were help text rather than code, which is exactly why the
reconciler now greps every file type under `dotfiles` for an install verb. Data flowing
the other way is fine, an upper layer injecting something downward is just
configuration, which is what the whole root already is.

The most useful thing that removal taught is why help text is not exempt. The install
line in the VPN row was a second copy of an answer the repository already held once, in
`DEPENDENCIES.map`, so the two could drift apart with nothing to catch it. What replaced
it is a disabled row and a console line that name the gap and stop, and the repository
answers where the tool comes from.

**A capability from Olm's own lib is not a dependency, and used to be declared as one.**
There was a `core` kind for it, so a plugin named `paste` or `recency` in the same
declaration form and the map carried an `olm` origin pointing at the lib file that answered.
It is retired. It made sense when these were separate spoons that could not legitimately
see each other, so a capability really did arrive from outside. Everything is one bundled
spoon now and a lib module arrives by injection, declared as `needs.lib`, which makes a
capability internal structure rather than a thing the machine has to provide. Nothing was
ever installed for that kind, which was the clue.

What survives is the boundary, which was always the half that mattered. No file under
`Spoons/Olm.spoon/plugins/` may reference `spoon.Olm` at all. A plugin receives its slice
through its own `configure` and never opens that door itself, and the reconciler above still
proves it.

A need that belongs to the whole module rather than to any plugin goes in
`dotfiles/hammerspoon/dependencies-module`, which the collector folds in first and
stamps with the module name. Today that is the Hammerspoon application itself, which
has no runtime consumer because nothing here would be running without it, and `lua`,
which only the collector needs. The resolver sees neither, and only the layer above acts
on them. The composition root's own two tools are different again, since the root is a real
consumer that reaches for `scutil` and `displayplacer`, so it declares them in
`Spoons/Olm.spoon/root/manifest.lua` and joins the set as a declarer beside the plugins. That file is deliberately
not called `dependencies`, because this filesystem is case insensitive and a file with
that name beside the generated `DEPENDENCIES` is literally the same file. That mistake
was made once and it silently re-stamped every consumer column on each run rather than
failing, so the collector now refuses to read its own output.

The consumer column of the manifest is stamped from where the declaration sits rather
than written by hand, so a file cannot mislabel itself and a rename cannot leave a stale
owner behind. A leaf declaration is therefore five fields and the generated manifest is
six. Regenerate after editing a declaration, and the reconciler one layer up regenerates
too so a stale manifest cannot be committed.

**What happens when a tool is missing is a declared policy, not a habit.**
`optional` means the feature, or one backend of it, is quietly excluded from every
list and overlay, with one console line naming what was dropped and why, which is how
a missing `ffmpeg` already left video previews out. `required` means the root refuses
to wire the spoon at all, so no key, no launcher row, and nothing that would fail when
chosen. Required is reserved for a spoon that is only a front end onto its tool, where
a dead surface would be worse than no surface, and `Convert` is the one example. The
choice is about what the user sees rather than how badly the spoon wants the tool, so
`Eyedropper` is optional even though its sampler cannot be built without a compiler,
because it already answers a failed build with a message and its key stays worth
finding. Every reload logs one summary line, how many tools were declared, how many
resolved, and what each absent one disables, so a feature that quietly vanished always
has a stated reason.

**Leader keys (META < SUPER < HYPER).** Three physical keys can be remapped to
unused function keys, named for the classic X11/Emacs modifier hierarchy,
ascending with the Fn number. Hammerspoon owns the remap now, not a login
LaunchAgent. The root's own shipped leaders table, `SHIPPED_LEADERS` in
`root/compose.lua`, names each held leader's physical key, the person's `leaders` section of
`config/keymap.lua` is laid over it, and the core `lib/keyremap.lua` owns which Fn key each key is
remapped to. It turns the keys of the leaders in use into one `hidutil` `UserKeyMapping` and
applies it on load, clearing on quit. A single `--set` replaces the whole table,
so each apply is idempotent and frees any dropped key.

| Key | Fn | Name | Policy | Role |
|-----|-------|------|-------|------|
| Right Option, or shift ctrl alt | F16 | META | driven repeat, quiet over lists, window sheet | the active window leader: bare arrow = **resize** (halves + full-height + reasonable), `WASD` = **move** (W up, A left, S down, D right); return = maximize; `C` = center; `,`/`.` = prev/next display; letters = presets + grow/shrink |
| Right Command, or ctrl alt cmd | F17 | SUPER | the same as META | shipped but **unused**, so it is not remapped and Right Command is a normal key; `roles = { window = "super" }` in `config/keymap.lua` swaps it in |
| Caps Lock, or shift ctrl alt cmd | F18 | HYPER | ranked, Hyper sheet | hold + letter = app toggles; quick tap = `hs.hid.capslock.toggle()` |

A held leader is not limited to those three keys. Its `key` may be any key on the allow list,
which is the `USAGE` table in `lib/keyremap.lua`, Caps Lock, the Shift, Control, Option and Command
of either hand, and F13 to F20. Anything else, a letter or F1 to F12, which carry brightness and
media, is a problem line naming the allowed keys, and the leader keeps its shipped default. The left
modifiers joined on 2026-11-24, asked by Milos, and one made a leader no longer types as itself. The
Leaders section of Olm Settings sets each shipped leader's key, whether it sends a function key,
its real modifiers or both, and its sheet, saved in `~/.olm/state/settings.json` and laid over
`SHIPPED_LEADERS` by `lib/keymap.lua`'s `savedLeaders` before the keymap is read, a leader the
`leaders` section names being locked on the page. F13 to F20 are heard as they are and need no remap, which is how a foot pedal, a macro
pad or a programmable keyboard becomes a leader, by being set in its own firmware to send one of
them. Caps Lock and the modifiers are remapped to a function key, `remapTo` in the entry when
it states one, otherwise the preferred key, Caps Lock F18, Right Option F16 and Right Command F17,
otherwise the first free key from F13 to F20. A key is not free when another leader uses it
directly or already holds it as its target, and a preferred key that is taken sends the leader to
the first free one with one routine console line. `KeyRemap.allocate` decides all of it as one pure
function over every held leader in the table, in use or not, so the same config gives the same keys
on every load. Two leaders on one physical key, two on one function key, and a `remapTo` that is not
F13 to F20, sits beside a function key or `mods`, or names a key another leader uses directly are
each a problem line, and every conflicting entry of the person's is dropped. A quick tap of the key
alone toggles Caps Lock only when the key is Caps Lock and does nothing for any other key, since
the held trigger decides it from the key. `tapTogglesCapsLock` is retired and a config still
setting it gets one problem line.

Every leader is an instance of one adapter, `Spoons/Olm.spoon/lib/leader.lua`, and what differs
between them is its policy, the behaviour fields of its entry in the leaders table, `SHIPPED_LEADERS`
in `root/compose.lua` with the person's `leaders` section laid over it. `policy.leaderCatalog` and
`policy.leaderPolicy` are retired and named in a problem line. The root builds one instance per
entry, held for a `key`, modifier for `mods` and a composite of the two for `triggers`, keeps those
some bound row uses, and loops over them naming none. `Spoons/Olm.spoon/AGENTS.md` has the policy
fields, the composite and what the merge of the two old adapters found.

HYPER and META each listen on two triggers since phase 1 of `docs/PLAN-MACHINES.md`, their held key
and a set of real modifiers, as the table says. A machine without kanata sends F18 and F16 through
the remap and a machine with kanata sends the modifiers, and Olm reacts to whichever arrives without
being told which machine it is on. A kanata machine whose kanata stopped still gets F18 from Caps
Lock, so Hyper keeps working there, which a per machine leaders entry would not give. A person's
entry writing `key` or `mods` alone leaves the leader on that one trigger. The cost is that every
machine claims the four and three modifier combinations its Hyper and META rows add up to, so
holding shift, ctrl and alt with a META key moves a window and a META sheet shows for that hold too.
A Hyper row asking for Shift or Command beside the four, Hyper and Shift and 4 for one, is answered
only by the held key, since on the modifiers it would be one combination with the plain row, and
the load says how many such rows there are in one console line.

A held leader is "active" only while some **bound row uses it**. The leaders table names no
consumer, so the dependency points one way. A plugin's defaults name a role, `app` or
`window`, and every default list key rides the `list` role. The app and list roles land on
HYPER and the window role on META, and the `roles` section of `config/keymap.lua` moves any of
them to another leader, held or modifier. Every leader is known by its name upper cased whichever
kind it is. `root/compose.lua` builds the keymap,
asks it which leaders its bound rows and list keys use, `lib/keymap.lua`'s `leadersInUse`, and
applies the remap for exactly those through `lib/keyremap.lua`, so the leader list, the engines
the binder reaches, the sheets and the leaders hosting list keys all follow one answer. So moving all
of window management to another physical key is one edit, `roles = { window = "super" }`, which
frees Right Option and claims Right Command, and a single chord written on `super` claims Right
Command too. An unused key is neither remapped nor tapped, so it stays a normal key with no extra
step. Moving the app role off hyper still keeps Caps Lock remapped, since the list role still
puts every default list key on HYPER, and moving the list role too, `roles = { list = "meta" }`,
frees it once no chord uses hyper. A list chord names its own leader the way a global chord does,
so `meta+j` in a list moves that one key onto META. A keymap that fails to build falls back to
the leaders the roles name plus every leader a list key names, so Caps Lock keeps its tap and
every list its keys even where a role moved off it. `src/setup-capslock-hyper.sh` no longer installs
anything, it only removes the legacy LaunchAgent on older machines.

Why remap at all? Raw Caps Lock is a toggle key and emits no usable key
up/down; Right Command / Right Option are real modifiers, but a held modifier
stamps its flag onto every keystroke **and** `hs.hotkey` can't tell left from
right (both report `cmd`/`alt`). Remapping each to a plain function key gives
clean, side-specific events an `hs.eventtap` can measure and swallow. No
Karabiner or extra daemon.

The hold/tap/chord mechanism is one shared engine, `Spoons/Olm.spoon/lib/chordkey.lua`, a single
`hs.eventtap` serves every registered key (each added via `addKey` with
overridable hold/tap defaults), so N leaders cost one tap, not N. Today that is
Caps Lock and Right Option; Right Command is defined but not registered. It owns only
the state machine — swallow other keys while held, fire `onTap` on a quick
release (Caps Lock's real toggle), fire `onHold(keyCode)` once ~0.6s pass with
no other key. `lib/leader.lua` is the one thin adapter over it, core and published under
`Olm.lib` as `leader`, and each held leader is an instance whose trigger,
`lib/leader/triggers/held.lua`, registers its key into the engine. The adapter keeps the
`bind(key, fn, mods, opts)`, `isActive` and `owns` contract and supplies the per-key
lookup, but only the core calls `bind`. Olm's keymap, `lib/keymap.lua`, holds every global
key as one row, and `lib/binder.lua` binds each row on the leader its name names, in the
order the old binding paths used, and a row with no leader on the plain leader, whose
trigger, `lib/leader/triggers/modifier.lua`, claims each combo through `hs.hotkey` on an
empty base set. A plugin reaches the window leader the way it reaches Hyper, by declaring
`leader = "window"`
with a `bindings` list in its manifest defaults and answering the actions those
bindings name through `provides.actions`, a list of descriptors, which is what
`windowmanager` does, and the dry gate refuses a bind call under `plugins/` and `host/`.
`defaults.bindings` is the one place a plugin suggests a key. A tool's open key is the row
whose action is `open`, a row may name its own role or `leader = false` for a plain
combination with its modifiers, and `defaults.leader` is the role a row naming none inherits.
Every listed action descriptor is also a launcher row Olm builds, so a plugin builds no row
for what it can run. A person sets every key, every list key and every alias in one place,
`config/keymap.lua`, the app toggles arriving there from this machine's file through `config/machine.lua`, never in a plugin and never in
`config/plugins.lua`, which refuses `key`, `mods`, `leader`, `bindings`, `surface` and `aliases`
with one problem line each naming `config/keymap.lua`. Each concern has one way. A plugin declares
what it can run in `provides.actions`, the keys it suggests in `defaults.bindings`, the words it
suggests in `defaults.aliases` and its lists and their verbs in its `surface` block, a person's
keys, list keys and aliases are `config/keymap.lua`, a plugin's data and its switch are
`config/plugins.lua`, and which physical key is a leader is the `leaders` section of `config/keymap.lua`. An action id is the identity, a dot and
the action, `vpn.open`, `windowmanager.leftHalf`, `apptoggler.Safari`,
`systemsettings.General`, `launcher.lock`. An action named there takes
exactly its listed chords and loses its defaults. A person's chord on a slot a default holds
drops that one row of the default, with one routine `Olm keymap` console line naming it. `false`
frees a global chord. A toggle moved there shows its new chord wherever the app is
listed, the Hyper sheet's app section and the app's launcher row, since both read the keymap.
The keys live while a list is open are the `lists` section, one table per list keyed by its
context name and `all` for every list, a chord to a surface action or `false`. A list chord
names its leader the way a global chord does, `hyper`, `meta` or `super`, and every default list
key rides the `list` role, HYPER unless `roles = { list = "meta" }` moves them all. The
shared verbs, `primary`, `selectNext`, `selectPrev`, `close` and `openActionsPane`, sit on i, j,
k, x and o by Olm's own `all` layer, `listDefaults` in `lib/keymap.lua`, unless a manifest states
its own, the launcher closing on space, and `lib/surface.lua` holds no key, which the dry gate
checks. `all` is read first and each list's table over it, with the keys section's three rules
inside one list. `all` moves and frees only keys Olm's own layer gave, so a list whose manifest
states its own key for a shared verb, the launcher's space close that doubles as its open key,
keeps it unless the person names that list, and a list's own entry overrides an `all` entry that
resolves to the same binding, by verb or by action. `keymap.applyLists` lays the section over
the built lists before the bottom bar, the actions pane, the keymap and the contexts read them, so a moved list key shows its new chord in
all of them. A list chord may shadow a global one while its list is open, since collisions are
checked within the global layer and within each list's layer by leader, modifiers and key, never
across, so `hyper+j` and `meta+j` are two keys of one list. A list chord with no held leader,
`ctrl+j`, a named leader's `nav+k` or a bare `tab`, binds no hotkey. The default chooser's field,
which already sees every key down while it is up, asks the root's watcher, `nav.fieldKeys`, after
the leader yield and before its own keys, and the watcher runs the open list's binding. A chord
that would type into the field, or one the field or the chooser already reads, `uses` on the
default provider, is refused with a problem line, and so is one naming `fn`, which the watcher does
not compare. Option on a printable key is accepted though it would type a character, so in that
list the chord acts and the character is not typed, said in one routine line. A held field key
repeats only an action that repeats, and the legacy chooser reads none of them. A key a list lists
with `chord = false`, Backspace leaving a hosted list, is a manifest fact and not a person
setting. `config/keymap.lua` ships no list entry, and `Spoons/Olm.spoon/test/keymap-fixture-lists.lua`
with its golden proves the layer offline, `keymap-fixture-listrole.lua` the list role moved and
`keymap-fixture-listleaders.lua` explicit list chords on several leaders.
`fn` is refused on a held leader, the keypad plus is `pad+` and the main row plus is `shift+=`. A name under `leaders`, `nav = { mods = { "shift", "ctrl" } }`, is a leader of its own on the
modifier trigger with that base set, read as Nav on a launcher row the way Hyper is, with no tap,
and its slot is the whole combination, so it collides with the same plain combo. A shipped name
may take `mods` too, `hyper = { mods = { "shift", "ctrl", "alt", "cmd" } }` being Hyper arriving as
four real modifiers from Karabiner or a hand, which leaves Caps Lock unremapped and keeps the
ranking and the sheet fields Hyper ships. Every default list key then rides that Hyper as a field
key, and `Spoons/Olm.spoon/test/keymap-fixture-modhyper.lua` with its goldens proves it offline.
A sheet on a leader of modifiers is opt in and is revealed once exactly its set has been held for the hold delay. Every entry Olm cannot read is a problem line naming it, and
`Spoons/Olm.spoon/test/keymap-fixture.lua` with its goldens proves a whole keymap offline. The window leader binds
onto the one keycode the root configured it with, so a plugin never sees a keycode. Every
leader shares one resolver that knows modifiers, with optional per binding `mods`, an exact match on shift, ctrl, alt and cmd,
ignoring the `fn` flag macOS stamps on arrow keys, then a catch-all fallback. A
binding with no `mods` is the catch-all, so most keys stay a single press. The
leaders use it so a bare arrow can differ from Shift+arrow. Capture used it for
Hyper+Shift+4 until 2026-11-02, when every capture took one key of its own, colour
picker on 1, OCR on 2, screenshot on 3, screenshot copy on 4 and record on 5.

Combos the domains do not claim no longer die at the tap. With `passthrough`
on, a ChordKey `configure` default set once in `root/compose.lua` and inherited by every
leader (overridable per key), a held leader that resolves to no handler leaks the
combo downstream as leader+key, so other apps can bind whatever we leave free.
This is the point of exposing the leaders, a recorder in another app sees F18+G
and can bind it, while a combo we do bind still runs here and never leaks. The
mechanism lives entirely in `ChordKey`, so the leader adapter stays ignorant of it. Because the tap already swallowed the leader's own key-down, the
engine synthesizes it once on the first unbound press, then synthesizes the
pressed key carrying its live modifiers, swallowing the real events so the order
is the engine's, and emits the leader key-up on release (plus an up for any key
still leaked, so nothing sticks). Synthetic events carry a non-HID source id, so
the same guard that ignores the clipboard paste's Cmd+V keeps these from looping
back through the tap. Only eventtap-based apps (Raycast, BetterTouchTool,
Karabiner, another Hammerspoon tap) can bind a function key held as a modifier,
since F16/F17/F18 are not real modifiers and macOS's standard shortcut fields
reject them; the trade is that the three leaders stay distinct, which one shared
Hyper modifier combo could not give.
A key whose bindings are all gated off at that moment is bound rather than unbound, so it is
swallowed on every leader and never leaks, since a key reserved for a situation is never
reused for anything else. Only a key nothing binds leaks. Inside an open list it is one rule for
every leader. The open list's own keys answer first and every other key does what it does with
no list open, so with the launcher open Hyper and J moves down the list while Hyper and A still
opens its app, and META still moves windows. That was Milos's call on 2026-11-01, and until then
every other key was swallowed over a list, `decisions/olm-keymap.md` has both. An app opened this
way takes focus, and the swift chooser hides when it loses focus, so no list is left over it. The
chooser fields yield every key pressed under a held leader, and under a modifier leader hosting a
list key, to that leader, so META and a letter over a list is never typed. The rule replaced two
policy fields, `sealedOverLists` on HYPER and `quietOverLists` on META and SUPER, which are refused
by name now with `contexts`, the field that once made HYPER the one leader list keys could sit on.

A bound key may also REPEAT while it stays held, and how it repeats is the leader's choice
rather than the binding's. A binding says only that it repeats, which is a fact about the
action, since a step is worth doing several times and a placement is not. The mode says how,
and it is set per registered key in `ChordKey` from the leader's `drivenRepeat` policy. `system` leans on the OS autorepeat events
themselves, so the feel matches every other held key on the machine, which is what a list nav
key wants and what every existing one already used. `driven` ignores those events and
schedules the repeats itself, on the same two beats the OS uses, which it READS off the
machine through `hs.eventtap.keyRepeatDelay` and `hs.eventtap.keyRepeatInterval`, the Delay
Until Repeat and Key Repeat sliders in System Settings. So a held leader key waits and then
runs exactly like a held key in any text field, and follows whatever a person set there. That
long first beat is load bearing rather than politeness, since a rate quick enough to be
useful, applied from the very first repeat, turns a finger resting a moment too long into
three moves, and it is why the platform ships two numbers rather than one.

NOTHING RAMPS, in either mode, and that is a decision rather than an omission. The rate is
the machine's own and it holds steady for as long as the key is down, because a rate that
shifts under a held finger makes where a window ends up depend on the exact moment it was
released, which is the opposite of aiming. The `keyRepeat` block of `config/settings.lua` is
therefore empty, carrying only the commented seam for overriding either beat on purpose.

WHAT THE DRIVEN MODE ACTUALLY BUYS IS A KNOWN DEPTH, not a different rate, since the two
modes now keep identical time. The engine counts its own repeats where an OS autorepeat event
carries no count, so a repeating handler is called with how deep into the hold it is, 0 on the
press and counting up. `WindowManager` reads that depth and travels one of two distances,
`movePixels` for a press and `movePixelsHeld` for a repeat, which is where the speed of a hold
comes from given that the rate is fixed. Two distances rather than a ramp between them, for
the same reason the rate does not ramp, and an action that ignores the argument, which is
every action that does not repeat, is unaffected. Resizing carries its own larger pair, since
a move slides a whole window one distance where a resize moves an edge and spends its step
across two axes at once.

HOW A RESIZE SPENDS THAT STEP IS THE ONE PLACE THE SCREEN'S SHAPE ENTERS. The step is what the
canvas's long edge grows by and the short edge takes its proportional share, so a window grows
in the proportions of the screen rather than reaching the top and bottom of an ultrawide long
before the sides. The long edge is the reference rather than the width, which is what makes a
rotated screen behave: anchoring on the width would still be proportional, but the step would
mean the long edge in landscape and the short edge in portrait, so one key would cover very
different ground either side of a rotation. A square screen is simply where both shares are
one. Two properties are deliberate on top of
that. Each tick schedules the next only after the handler returns, so a slow app repeats
slower rather than queueing a burst. And an action a held key can run away with grows a bound
of its own, which is why a move stops flush against the same canvas maximize uses and a shrink
stops at a floor, since a window walked off the screen or down to a sliver has no keystroke
that brings it back.

`onHold` reveals a cheat sheet, and every cheat sheet draws through one shared
grid renderer, `Spoons/Olm.spoon/lib/cheatsheet.lua` (dark panel, key-badge rows filled row-major
across columns). The one `leadersheet` host only builds the content model for whichever leader is
held, so the drawing never diverges. Its appearance (opacity, background,
corner radius, font, padding) is global: set once via `CheatSheet:configure`
from the `cheatSheet` block in `config/settings.lua`, so one edit restyles every
overlay. Colours are not in settings any more. They come from the theme files under
`config/themes`, one per theme, chosen in Olm Settings under Appearance and applied on the next draw,
see `Spoons/Olm.spoon/docs/DESIGN-UI-KIT.md`. `default.toml` is hand chosen and `aura.toml` is
generated by `src/check-theme.sh` from the palette, so never edit the second by hand.
Per-overlay layout (columns, badge width, icons) is the
leader's own policy, `sheetLayout` beside `sheet = true` in the leader's entry in `SHIPPED_LEADERS` in
`root/compose.lua`, validated by `lib/leader.lua` and defaulted there, so a new leader gets a
sheet by policy alone and the host holds no layout. The heading over a leader's own rows follows
the role it holds, `policy.roleTitles`, so the window sheet reads WINDOW MANAGEMENT on whichever
leader the window role sits on and a held leader holding no role reads as its own name. Holding F18 shows the Hyper sheet, the
app bindings split into open vs not-running (uninstalled/unresolvable apps
filtered out; names+icons cached at load, only the running split recomputed per
show). Holding a leader whose policy states a sheet shows that leader's sheet from the same host, just
that leader's bindings (META's resizes on the bare arrows and moves on WASD);
pressing any bound key cancels it. While any Olm list is open, the launcher or
any plugin picker, no hold reveals a sheet on any leader, and every leader answers the open list's
keys first and every other key as it does anywhere, so no sheet appears over an open list. One gate
answers it,
`lib/listopen.lua`'s `anyShowing`, walking the same `contextOwners` table the predicates
route through, which the root wraps as `anyListShowing` and hands to every leader as `listOpen`. A leader's rows are every global row the keymap
holds on it, read by `lib/hints.lua`'s `sheetRows` once in `root/compose.lua` after the keymap is
built, so it never drifts and names no plugin, and the launcher's window rows are built by Olm from
the window manager's action descriptors and the same keymap. The host files each row under its
descriptor's `group`, a word or a function answering one, and under the layout's title when there
is none. Each row's label is the binding's or the descriptor's `description`, and the action name
humanized (`nextDisplay` → "Next Display") where neither states one.

A binding, or the action descriptor it names, may also carry an optional `when = "<predicate>"` that gates it on live
state. When the named predicate returns false the key becomes a no-op (still
swallowed by the held leader, so no raw character leaks) and its cheat-sheet row
is hidden. The predicate registry, `ownPredicates` merged in `root/compose.lua` and
fanned out under the field name `predicates`, is the one
place the logic lives, injected into both the dispatch gate
(every leader, handed each binding's `when` as a gate by the binder) and the overlay
filter (the leader sheet host, for every leader), so
the key and the overlay never disagree, and `config/keymap.lua` stays pure data.
Predicates are evaluated live (at dispatch and at each overlay show), so they
track runtime state. An unknown name is treated as always active and warned about once per
leader, so a typo fails visibly rather than silently disabling a binding. Today the only predicate is
`multipleDisplays`, which hides `previousDisplay`/`nextDisplay` when a single
display is attached.

App toggles are actions built from data since phase 6 of the keymap plan. `AppToggler` answers
one action per app in `config/apps.lua`, `apptoggler.Safari`, which focuses or cycles it or runs
the style `config/toggles.lua` gives that app, and every key reaching one is a line in
this machine's `machines/<name>/hammerspoon-apps.toml`, or the default one, copied to `~/.config/olm/machine/apps.toml`, which `lib/config.lua` lays under the keys of `keymap.toml`. The default holds only apps macOS ships and the Brewfile installs, and a machine's own file replaces it whole, so it repeats those and adds its own. Adding a key is a line in this machine's file and `src/setup-hammerspoon-apps.sh`. Each descriptor names its app in `app` and a group
function answering RUNNING or DORMANT, so the Hyper sheet draws the apps running now first and the
rest faded below them with no section of the plugin's own, and the launcher shows each chord on the
app's own row, merging the action into it rather than listing the app twice. The sheet draws an
app row with the app's icon and name and leaves off an app not installed, both decided by Olm from
`app`. Hyper+, is System Settings' own action, `systemsettings.General`, which opens the General
pane and hides the app when it is already in front showing General, the toggle by url that used
to be a toggler field. A pane key pressed while System Settings shows another pane goes to its own. A System Settings pane action lands among the Hyper sheet's actions, not the app section.

A style is `hides`, `placement` or both, named once in `config/toggles.lua` and taken by any app
listed there, which may override either field and add a `description`, all documented in
AppToggler's own README. The style changes what the app's own action does, so a key names the app
and never the style. `hides` swaps focus or cycle for show and hide. `placement` centers and sizes
the window once the press actually showed, launched, or focused the app, and is where the retired
TerminalHandler spoon's own behaviour lives now.

**Two discoverability mandates, and a binding is not finished until both hold.**
Every shortcut must be reachable two ways. First, a shortcut bound on a leader
appears in that leader's held cheat sheet, drawn by `leadersheet` for any leader whose policy
states a sheet, so holding the leader always reveals the full set of what it does and nothing
bound is hidden from the hold. Second, every executable command shortcut also appears
as a launcher row, so the same action is found by name without knowing its key,
and an app toggle counts because its app row carries the shortcut. The only
things exempt from the launcher rule are the surfaces used to reach the launcher
itself, the launcher open key and the other discovery openers, since listing a
finder inside the finder earns nothing. Both surfaces read the same
manifest data, the cheat sheet through the keymap's rows filed under each descriptor's group,
and the launcher through its action rows and the app rows an action naming an app merges into,
so a new binding is added to that data
and surfaced in both places rather than in code only one of them reads, and the
key and its listings can never drift. A binding whose `when` predicate is false
drops out of both together, so the rule still reads the same. A shortcut that
reaches neither surface is considered unfinished.

Coupling is contained, since no plugin holds a leader. Olm binds every key from the keymap onto
the leader its row names, so a plugin needs nothing to fall back on, and a leader whose
entry no bound row uses is never started or remapped. The one plugin that still asks about a
leader, the clipboard, asks Olm's `leader` view only whether any held leader is down, so a
provider that posts a keystroke waits for release. Window management sits on whichever held
leader the window role lands on, META unless `config/keymap.lua` moves it, and its rows using
that leader is what applies its remap. Trade-offs:
the remaps are machine-wide, so each used physical key loses its normal
function in every app (today Caps Lock is F18 and Right Option is F16; the left
modifiers still work, and Right Command is unused so it stays a normal
key). The remapped keys only do anything while Hammerspoon runs, and now the
remap itself is applied only while it runs, `lib/keyremap.lua` sets it on load and clears
it on quit. To free a key, stop using it in any chord, and to disable everything, quit
Hammerspoon.

Config auto-reloads when files change. Get app bundle ID: `osascript -e 'id of app "APP_NAME"'`

A load made before Accessibility was given reloads itself once the grant arrives, through
`hs.accessibilityStateCallback` in `root/compose.lua`. Such a load has no working taps or hotkeys
and macOS does not start them when the grant lands, so the config looked alive and answered no
key. That is every fresh machine, since the grants step opens Hammerspoon so it can ask, and it
is the likely cause of what the second machine showed on 2026-10-24, reasoned rather than
measured. A load that already had the grant never reloads
this way.

After any change to the Hammerspoon config always reload it, do not rely on the
pathwatcher alone. Run `hs -c "hs.reload()"` so the change is guaranteed live,
then verify with the `hs` command line tool, for example `hs -c "return
spoon.SomeSpoon._field"` to read live state. The `hs` CLI talks to the running
Hammerspoon over `hs.ipc`, so it both reloads and introspects, which is how a
change should be confirmed rather than assumed.

Reloading is never something to ask about. The moment a build or a fix on the
live config finishes, reload automatically, standing permission from Milos, and
he should never have to request it or run it himself. Asking first only stalls
the loop he already expects to end with the change live. What still needs his
explicit go ahead is driving the screen or the keyboard for a live test, which
is a different action with its own rule.

**The unit cases run before every commit that touches this config.** `test/units.sh`
drives every case under `test/cases/` through the running Hammerspoon, takes no lock
and needs no reload, and it must end with no failure. A case that fails because the
code moved under it is updated in the same commit that moved the code, never left
for later, since the next change then meets failures it did not cause and learns to
ignore them. Fifteen had piled up across five commits by October 2026, two of them
crashes that hid every check after them. It cannot join the Olm dry gate, which runs
with no Hammerspoon, so it is a rule to follow rather than a gate that enforces it.

**Offline gates run the Lua Hammerspoon embeds, through the helper.** Hammerspoon compiles its
own Lua, and one on PATH can differ. Lua 5.4 refuses a function with more than 200 locals and
5.5 accepts it, so a change once passed every offline gate and then failed to load. Every gate
sources `Spoons/Olm.spoon/test/embedded-lua.sh` and starts Lua as `"$OLM_LUA"`, never as `lua`
or `luac`, and names no version. The helper asks `runtime-probe` at this package root, which
reads the version from the installed app, and resolves the interpreter through mise from the
`lua5.4` row of `dotfiles/mise/TOOLS`. When Hammerspoon's Lua moves, that row moves with it,
and `src/check-dependencies.sh` reports the disagreement. `dependencies-collect` is the one
exception and stays on Homebrew's lua. `decisions/lua-version-align.md` has it.

**Testing a change in an isolated worktree, and the test lock.** There is only
one Hammerspoon app on the machine, with one config directory and one set of
global event taps, so only one config can be live at a time. Editing files
touches nothing shared, so develop freely in a worktree, and many sessions can
work in parallel worktrees at once. The one serialized step is making a
worktree's config the live one for testing. The `bin/hs-devlock` script guards
exactly that step. On acquire it points the `MJConfigFile` default at the current
worktree's `init.lua` and relaunches Hammerspoon, so the worktree's own files and
Spoons run without touching the stowed main config or its per spoon symlinks. On
release it restores whatever was live before, which is always main, and
relaunches. The resting state is main. The lock is a directory created
atomically, held outside `~/.hammerspoon` so it never trips the pathwatcher, and
its holder file records who took it and what to restore. Every relaunch it does
is `env -i open`, never a plain `open`, because `open` hands the calling shell's
environment to Hammerspoon and Hammerspoon hands it to everything it launches.
Called from a Claude tool shell in a herdr pane, a plain `open` gave Hammerspoon
that pane's `HERDR_*` and `CLAUDE_CODE_*` identity, and every Ghostty
opened through the launcher afterwards refused herdr as nested. With nothing
passed, LaunchServices supplies the Dock launch environment, which is also the
one the config really runs in. `decisions/ghostty-relaunch-env-leak.md` has it.

The lock also carries this machine's files into the worktree. The config reads
the Hyper app keys and display profiles from `machine-*.lua` beside its own
`init.lua`, and those files exist only in the real `~/.hammerspoon`, so a
worktree config alone ran on the shared defaults and showed the wrong apps and no
dormant group. On acquire the lock links every `machine-*.lua` it finds there
into the worktree's `.hammerspoon` directory, never over a real file, and records
the links in its holder file. On release or break it removes exactly those, each
only while it is still a symlink to the same target, before restoring main. The
links are ignored by git, so none is ever committed.

The discipline every session must follow. Ask before you start, and wait to be
told to. Nothing that seizes the screen or the keyboard begins on an announcement,
not taking the lock, not running a suite, not opening a chooser, and not posting a
key or a chord, because a run drives this machine with synthesised events and lands
in the middle of whatever the person is doing. Do the reading and the patching off
the machine first, then say what the command is and roughly how long it holds the
screen, and leave the checkout clean while waiting so nothing sits half applied if
the answer is not now. Do not hold the lock across
development, only across testing. When you reach a point where you need the live
config, run `bin/hs-devlock acquire` from your worktree, or `bin/hs-devlock
acquire --wait` in the background when another session holds it, which polls
every five seconds and returns the moment it frees. Test with the `hs` CLI, then
run `bin/hs-devlock release` when done, which returns Hammerspoon to main. Hold
the lock across a tight burst of quick edit, reload, and test iterations, tens of
seconds to a couple of minutes, and do not release and reacquire between each one,
so the config is not relaunched needlessly. Release the moment testing stops being
the focus, before any stretch of analysis, planning, or longer implementation,
so a waiting session gets it. Never hold it speculatively. Whoever acquires must
release and restore afterward, whether the test was run automatically or handed
to the user to confirm.

A worktree can come up on the wrong chooser. Taking the lock can build that worktree's own swift
library in the background, and the default chooser serves until the next reload. So before handing
a chooser to anyone, read `spoon.Olm.lib.chooser.providers.swift.serving()`, and reload until it
answers swift, since a trial on the fallback says nothing about the glass one.

The human in the loop exception. When you hand a feature to the user to try by
hand, to see how it looks, works, and feels, acquire with `bin/hs-devlock acquire
--manual` and keep the lock with no timer until the user gives an explicit green
light or says it is wrong. A manual hold is exempt from the stale reclaim, so a
long evaluation is never interrupted by another session, and it is freed only by
an explicit release. Do not release it on your own and do not let anything time
it out. The cycle is, acquire with `--manual`, the user tries it, then on a good
verdict you release, or on a bad one you release, do the analysis and the next
round of implementation off the lock, and acquire again with `--manual` when the
next hands on round is ready. A manual hold that is truly stuck is still
recoverable with `bin/hs-devlock break`.

Mechanics. `bin/hs-devlock status` shows whether the lock is free or held, who
holds it, and which config is live, so run it to see whether Hammerspoon is on
main. A lock left more than fifteen minutes with no release is treated as
abandoned and reclaimed by the next acquirer, a backstop for a crashed or
forgotten session, well above any real test burst. `bin/hs-devlock release
--force`, or its alias `bin/hs-devlock break`, clears a stuck lock and returns to
main. For ordinary in place work on the already live config, reload with `hs -c
"hs.reload()"` as above. The worktree lock is only for taking a worktree's own
copy live in isolation.

The lean test surface, a minimal `lean-init.lua` composition root loading only the
tool a given build phase was testing, served the olm build plan through its run of
phases and was retired once the last of them landed. `bin/hs-devlock` no longer
carries the `--lean` acquire it once used to take that surface live.

The console is a gate, read it after every load. The unit runner and the
inventory snapshot only see what they ask about, and a spoon that fails to load
still leaves both green while the console carries the error. So after every
reload, every lock switch, and every land that goes live, read the console and
treat any error line as a failing gate. With the port up, ask
`hs.console.getConsole()` through a dofile script and grep the text. With the
port dead, the config almost certainly died before reaching the `hs.ipc` require
near the end of `init.lua`, which means the dead port is itself the symptom of a
load error, and the console can still be read from outside through accessibility,
`osascript` asking System Events for the text area of the Hammerspoon Console
window. Never relaunch Hammerspoon to recover before capturing the console,
since a relaunch wipes the scrollback that holds the only copy of the error.

Every `hs` call an agent makes passes `-q`, and every one is bounded. Without `-q` the CLI
instance has console output sent back to it while it is still handling the request, and
Hammerspoon refuses each of those messages with an `hs.ipc ... already recursing, refusing
request` warning. Reading the console that way on 2026-10-14 wrote some seven hundred of
these warnings into the console. That looked like a broken reload when the reload was clean,
and it pushed the real load lines out of the scrollback this gate depends on. So the console
is read by a script, run through `hs -q -c "return dofile('<script>')"`, that writes
`hs.console.getConsole()` to a file in the scratchpad, and the file is grepped. The console
text is never returned over the port. Each call runs in the background and is killed after a
few seconds, `( hs -q -c '...' & p=$!; sleep 4; kill $p ) 2>/dev/null`, since an ipc reply can
go missing and `timeout` is not on this machine. Its stdin is closed, `hs -q -c '...' </dev/null`,
because `hs` reads commands from a stdin that is no terminal and waits on it, which in a captured
`$(...)` looks exactly like a call that printed nothing, found on 2026-11-07. A reload is scheduled rather than called
inline, `hs -q -c 'hs.timer.doAfter(0.2, hs.reload)'`, because a reload called inside the ipc
request tears down the port that is answering it.

Stow only links what existed the last time it ran. The resting main config at
`~/.hammerspoon` is a folded stow tree, a real `Spoons` directory holding one
symlink per spoon, so a spoon directory born after the last stow run is simply
absent from it, and `hs.loadSpoon` fails on resting main while every worktree
test passes, because the devlock points Hammerspoon at the checkout directly and
the checkout always has every file. After landing anything that adds a new top
level entry to the hammerspoon package, a new spoon or a new file beside
`init.lua`, rerun stow for the package and then confirm resting main loads with
a clean console. Landing on main is not done until the stowed view proves it.

**DisplayProfiles.** Keeps display arrangements deterministic on top of what
macOS remembers, using the `displayplacer` command line tool (in the Brewfile).
macOS still scrambles the main display, scaling, or window positions when a dock
wakes monitors in a different order, and the Settings UI cannot force a layout
back. Olm's DisplayProfiles plugin watches screen changes with `hs.screen.watcher` and
reapplies the saved arrangement that fits whatever is attached. It is the
mechanism only, it never names a machine or a layout. Each machine's profiles are its own
`machines/<name>/hammerspoon-displays.toml` at the repository root, none by default, copied into
`~/.config/olm/machine/` by `src/setup-hammerspoon-apps.sh` and handed on by `plugins.toml` as this
machine's list already, each profile a name plus a full `displayplacer`
command. Until 2026-10-27 `config/displays.lua` held every machine's list keyed by `LocalHostName`. `root/compose.lua` resolves this machine's name once, through `scutil`,
and hands it to every plugin keyed per host. DisplayProfiles' own `configure` is
where the per host split actually happens, taking its own slice of the curated
list by that name. The spoon
stays ignorant of hostnames and of the catalog, and a machine with no entry does
nothing, logged so the reason shows.

Per host keying exists because the built in laptop panel has a different id on
every Mac, so a profile that names it belongs to one machine. External monitors
also expose a serial id, printed as `Serial screen id: sXXXX`, that stays stable
even on another Mac, so profiles are written with serial ids and the same
physical monitors following you to another machine keep working once that machine
has its own entry. A profile is chosen when its screen count equals the number
attached and every id it names is attached, comparing both persistent and serial
ids, so the multi screen desk profile and the single screen laptop profile never
collide and either id type matches. The first matching profile wins.

Capturing a profile is copy and paste. Arrange the displays, run `displayplacer
list`, and copy the full `displayplacer ...` line it prints. `spoon.DisplayProfiles:capture(true)`
does the same from the console and copies the current arrangement to the
clipboard. Tweaking is editing any value in a command and saving, since the
config reload reapplies the match at once. Applying a layout fires the watcher
again, so the loop guard skips when the match is the profile already applied,
which holds because applying changes only the arrangement, not the set of
attached displays. `reconcile(true)` forces a reapply and `apply(name)` forces a
named one, for a manual fix when the displays did not change.

The spoon now follows the Capture and Vpn layout, split into `engine.lua` (the
watch, match, apply mechanism), `store.lua` (a git tracked JSON file of captured
profiles), `chooser.lua` (an inspect and manage surface), and `init.lua` (the
spoon composition root that merges the curated profiles with the captured ones
and exposes the api the chooser talks through). The public colon contract above
is unchanged and still delegates to the engine, so the main root that starts the
spoon is untouched. The new surface is a nested menu chooser on `obj.chooser`,
opened from the launcher with no dedicated key, that lists the
profiles, marks the active one, captures the current arrangement when it matches
none, and renames or deletes the captured ones, curated ones staying read only.
The main root wires it like the other native choosers: the curated profiles and
the JSON path (`hs.configdir .. "/config/display-profiles.json"`) are injected in
`configure`, the view deps in
`spoon.DisplayProfiles.chooser.configure`, plus the `displayProfilesOpen`
predicate, the `displayProfiles` Hyper context its manifest declares, the
`choosers` registry entry, and the launcher special action row. Because the JSON
lives inside the watched tree, the pathwatcher callback skips a reload when only
`display-profiles.json` changed, and the chooser rebuilds the engine in memory
after a write, so a capture is live with no reload. The internal decisions live
in `Spoons/Olm.spoon/plugins/displayprofiles/AGENTS.md`. Adding the original spoon
needed a restow, but the new sibling files inside it did not, they resolve through
the existing symlink.

**Terminal placement.** Hyper+\` toggles the terminal, and the centering and sizing that
follows lives inside `AppToggler` now, the popup style in `config/toggles.lua` stating the same
width, height, and padding a retired `TerminalHandler.spoon` used to hold, and Ghostty taking it.
That whole spoon is gone, absorbed into AppToggler as a style any app may take rather than a tool
kept outside Olm for one app's sake. It operates on the display the window is already on,
`win:screen()`, and never chooses one, the decision TerminalHandler recorded before the
absorption and this engine kept rather than revisited, since the shared overlay display
policy resolves to the cursor's screen, right for a chooser or an overlay that has to appear
under the eye, wrong for a window meant to sit still. Choosing a display at all is the
workspaces plugin's job, never AppToggler's.

Two plugins used to sit under this heading, DisplayMemory remembering which display the
terminal was last on and WindowMemory remembering every window's frame for the current set
of monitors. Both are deleted. Neither declared a `wiring` step and neither is one of the
fixed leader engines the last stage starts, so `start()` was never called on either of them,
their watchers never subscribed, and both had been inert for the whole life of the Olm
build while every check reported a clean wiring run. Workspaces below replaces them, and the
lesson worth keeping is that a plugin without a `wiring` step declaring how it starts is a
plugin that does nothing, quietly, forever.

**Workspaces.** Layouts a person takes and puts back, and nothing automatic. A snapshot
records where every window on the current Space sits, becomes a named layout, and applying it
places the windows of the apps that are open now, leaving closed apps closed and reporting
every app on the shared overlay with its icon. It lives at
`Spoons/Olm.spoon/plugins/workspaces/` and its own `AGENTS.md` there holds the decision trail,
with the full history of the automatic version it replaced in `decisions/olm-workspaces.md` at
the repository root. Two things about it belong here because they cross the config.

A window is remembered by the role of its display, the built in panel or the first, second, or
third external counted left to right, and by its frame as a fraction of that display, never by
monitor identity or by points. That is what lets one layout apply in front of a different
external monitor and what makes a layout available whenever the displays it needs are attached
rather than only under the exact topology it was taken on. The layouts live under the olm data
root in the home directory through `lib/storage.lua`, beside the speed test history, never in
the config tree and never in git, since a layout is this machine's own record of its desk.

Workspaces and DisplayProfiles stay independent. DisplayProfiles owns the physical arrangement
through displayplacer, Workspaces owns where windows sit inside whatever arrangement is
attached when a person applies a layout, and neither names the other. The earlier version
ordered itself after DisplayProfiles by waiting for screen events to go quiet, and with nothing
automatic left there is no ordering to keep.

The two plugins that preceded both of those, DisplayMemory and WindowMemory, are the reason the
wiring lesson above is worth keeping. Neither declared a `wiring` step and neither ever ran.
The automatic Workspaces that replaced them ran, and was replaced in turn because remembering
on its own meant remembering whatever macOS or an app last did.

**Overlay display policy.** One place decides which display every transient
overlay appears on, every chooser with its bottom bar, both cheat
sheets, and the colour toast. The list is not enumerated here on purpose, a hand kept
roster drifts the moment a picker is added, and the mode to resolver map inside
`Spoons/Olm.spoon/lib/overlaydisplay.lua` is the authority. This is Strategy wired through
injection. That map ties a mode name
to a resolver returning an `hs.screen`, `config/settings.lua` picks the mode in
the pure data `overlayDisplay` block, `root/compose.lua` passes it through as policy, and
the chosen resolver is injected into the
two atoms, `CanvasPanel.configure({ screen })` and `Chooser.configure({ screen })`.
Neither atom names the policy or the modes, so every overlay and the cheat
sheets read one seam and land on the same display.

Milos decided the policy offers exactly two choices, nothing more. The live choice is
set at runtime, not by editing config, as Placement in Olm Settings, the window ⌘, opens
from any list, which is where a person sees or changes it. It writes the choice to the one Olm
settings store, `~/.olm/state/settings.json` under `placement`, handed to the resolver by
the root, see `Spoons/Olm.spoon/lib/settings.lua`. It was the `hs.settings` key
`overlayDisplayPolicy` until 2026-11-20, moved once into the store on the first load that
found it. The resolver reads through `effectiveMode`,
which returns the persisted choice first and falls back to the `config/settings.lua`
`overlayDisplay` block, so that block is now only the seed for a fresh machine and a
choice made in the settings tool takes effect on the next overlay with no reload.

Two modes. `activeWindow` uses the screen with the focused window, the historical
default. `cursor` uses the screen under the mouse, the seed for a fresh machine
today, since the launcher should land where the eyes already are. Resolvers run at
the moment an overlay opens, so they track live state. A stored or seeded mode
answering to neither name, left over on a machine that once had a third mode, lands
on cursor rather than failing the strategy lookup, which is the whole migration such
a machine needs.

One mechanic makes this reliable. The choosers place authoritatively rather than
trusting the native `hs.chooser` default: the Chooser atom resolves the target
screen once at show, before the chooser steals focus (resolving later would see the
chooser's own window as focused), then `_settleFrames` forces the window onto that
screen, centered horizontally and top biased, instead of adapting to wherever the
widget dropped it.

**Transient feedback surface.** Routine feedback a feature produces while it is
working is drawn on the shared `CanvasPanel`, never on `hs.alert`, so the UI stays
one surface and the message lands on whatever display the policy above chose.
`hs.alert` is the reason this needs saying, it draws itself with no knowledge of
that policy, so a stray alert shows up somewhere no other overlay ever does. The
colour toast in `root/compose.lua` is the worked example, a content function returning
`preferredSize` and `draw` fed into a single panel that is reused across messages
and hidden by a timer, with a mutable state table so a burst replaces the message
rather than stacking a column of panels. A spoon does not name the surface. It
takes an injected callback, the way Eyedropper hands its confirmation out through
`onPick`, and the root decides how the message is drawn, the same seam as the
overlay display screen.

A failure that stopped the feature running is no exception any more. Until 2026-11-02 it kept
`hs.alert`, "No focused window!" in WindowManager and "Color picker unavailable" in Eyedropper,
and Milos retired that so a plugin never puts anything on screen itself and every surface moves
the core's one way. Every message a plugin says goes through the root's `notify` word, and the Olm
dry gate refuses `hs.alert` and every other surface a plugin could open on its own,
`Spoons/Olm.spoon/test/drygate-surfaces.lua`, apart from a system surface declared
`surface-exempt` with a reason.

**Olm typography, five roles and nothing else.** Every piece of text Olm draws, in the
default chooser, the side and bottom panes, the toasts, the cheat sheets and every plugin, uses
one of five roles from the UI kit in `Spoons/Olm.spoon/lib/ui`. title is the chooser's input
field, the name at the top of a pane, a toast headline or a cheat sheet section title. body is a list row title and pane
text. caption is a row subtitle, metadata, a description, an empty state and a hint label, the
words of the default chooser's bottom bar and of the info pane, which Milos chose over body on
2026-10-23, while the swift chooser's floating bar groups use body, chosen on 2026-10-29. section is
a heading inside a pane and a cheat sheet key badge glyph. Nothing is drawn below 14 points, so caption,
section and code all ship at 14. code is a path, a command, output,
or anything a person would copy, and a chooser's key cap glyph, so every key in the bar and its
panels is one width, Milos's call on 2026-11-02, and it is the only role in the monospace font. A caller names
a role and never a font, a size, a line height or a colour literal. Font, line height and
colour are derived by the kit, the font from the role, the line height as the size times 1.35
rounded up, and the colour from the role through the active theme, and a caller may pass a
theme colour name such as subtext when a different emphasis is meant. Emphasis comes from
colour, never from an extra size. Case is the caller's choice, the kit never uppercases.
`config/typography.toml` holds the only two things a person sets, the ui and mono fonts and
one size per role, and the kit ships the same values as its fallback. A font or size written
anywhere else is the drift this rule exists to end. Emoji drawn to an image are icons rather
than text and take an icon size, and `hs.alert` and `hs.dialog` are system drawn and outside
this rule. The Olm dry gate, `Spoons/Olm.spoon/test/drygate.sh`, enforces it by reporting any font name, text size or line height written outside `lib/ui` as a finding, and an icon drawn into a canvas declares itself with a `type-exempt, reason` comment on its line or the line above, which counts as accepted. The design and the role table live in `Spoons/Olm.spoon/docs/DESIGN-UI-KIT.md`.

**Olm keys, one vocabulary and a chord is a list.** Every key a person reads, in a key cap of either
chooser, the info pane, the actions pane, a cheat sheet badge, a launcher or keys page subtitle, a
row number shortcut and a menu search row, comes from `Spoons/Olm.spoon/lib/kbd.lua`, settled by
Milos on 2026-11-02. A key is an object with a name and a glyph, `kbd.Cmd`, `kbd.Return`,
`kbd.Hyper`, and a chord is a list of them, one entry per key, built with `kbd.of(kbd.Cmd,
kbd.Return)` or from data with `kbd.binding(key, mods, leader)`. Code names a key by its constant
and never by its glyph or a bare string, the constants are capitalised because `return` is a Lua
keyword, and a key name that is data, a binding's key or a word from `config/keymap.lua`, crosses
in once through `kbd.named`. A chord is never a string anywhere it travels, so the bridge to the
swift chooser carries `kbd.wire`, lists of glyphs, and a renderer reads a chord through
`kbd.alternatives` or `kbd.glyphs`, which raise on a string. Two keys of one chord never have a
character between them. A key cap draws its keys one glyph at a time with the hint badge's `gap`
between them, the token in `BADGE_RULES` in `lib/ui/style.lua` beside the cap's role, height and
padding, so one edit there moves every cap in both choosers, and a surface that can only print text
spells a chord with `kbd.text`, its glyphs with nothing between them. Modifiers are always in the
menu bar's order, Control, Option, Shift, Command, after the leader and before the key. A plugin or
a host that shows a shortcut declares `needs.lib.kbd` and spells it through it. The dry gate refuses
a key glyph written in any Lua or Swift file of the spoon outside `lib/kbd.lua`,
`Spoons/Olm.spoon/test/drygate-kbd.lua`, unless the line carries `kbd-exempt, <reason>`. A glyph that
may later be drawn as a picture changes in `lib/kbd.lua` alone.

A key is drawn by one component, the kit's key cap, `kit.keycap(chords, size, opts)` over
`Spoons/Olm.spoon/lib/ui/keycap.lua`. It takes a chord, the array of keys above, or a list of them
for alternatives, `size` names a badge, `hint` in the bar and its panes or `cheat` on a sheet, and
each chip sizes to its keys. `opts.width` constrains a chip to a width, and a chip whose keys need
more grows to fit them rather than cutting one off, its keys centred in whatever width it takes.
Alternatives are one chip each with `/` between them. `opts.bare` draws the same keys with no chip
and no padding, which is how a list row's shortcut is drawn, Return on the selected row and Command
with its digit on the other numbered rows. The canvas bottom bar, both floating panes, every cheat
sheet and the list rows draw through it, `ui.keycapWidth` measures it for a caller lining labels up,
and the swift chooser's `KeyCap` draws the same tokens natively. Its fill is `ui.keycapColor`
below. `kit.badge` is left for a word on a button, never a key.

**Olm colour, eight roles and nothing else.** Every colour Olm draws, in the default chooser,
the panes, the toasts, the cheat sheets and every plugin, is one of eight roles from the UI kit
in `Spoons/Olm.spoon/lib/ui`. foreground is text you read, a row title and pane content.
subtext is text you glance at, a subtitle, a label, a fact, a note, a path or an empty state.
background is the fill of every panel. border is a panel outline, a divider and a graph
baseline. highlight is the bar under the list cursor and the tint behind selected text in the field,
and nothing else. A key chip is not a highlight. Every chip a key stands on, in the bottom bar,
the info pane, the actions pane, the glass bar and a cheat sheet, is filled by one function,
`ui.keycapColor` in `Spoons/Olm.spoon/lib/ui/style.lua`, the foreground at the kit's keycap alpha,
so a change to it reaches all of them and a highlight a person picks reaches none. The dry gate
refuses any file outside `lib/ui` that reads the keycap alpha itself, and `test/cases/uikit.lua`
holds that a badge is filled by the rule and does not move with the highlight. primary, secondary and tertiary are the three accents, the first,
second and third. Accents carry no meaning such as success or error, they are ranks, so a graph
takes its series in that order, the first line primary, the second secondary and the third
tertiary, and emphasis comes from colour and never from an extra size. Which colours are live is
the chooser's business. Each chooser provider declares an `appearance`, read by
`Spoons/Olm.spoon/lib/ui/appearance.lua` alone, the canvas every theme file under `config/themes`
and the glass its own palette in `lib/chooser/providers/swift/palette` with a choice of highlight
only, its own wash or the accent colour set in System Settings. The Chooser setting in Olm Settings picks the
chooser, saved in the settings store over `chooser.provider` and applied by one reload, and the
Theme or Highlight setting there shows whatever the chooser in use offers without knowing which it is. A plugin, a pane, a host
or a component names a role and never a hex, a colour table or a colour of the palette, and the
kit refuses a name outside the eight at build time, so a retired word such as dim, path, note or
badge fails where it was written. A disabled or faded look is an alpha laid over a role and is
not a ninth colour. A theme is a file, `config/themes/<name>.toml`, with exactly these eight
keys under `[dark]` and `[light]`. The Aura one is generated, so a colour changes in
`theme/palettes` or in `theme-map` beside this directory, and the hand written default theme
changes in its own file. On the glass chooser's solid macOS highlight everything that stands on the
highlight, a lit row, the actions pane's lit line, a lit bar group and the bar item under the
pointer, draws in one lit ink, `Style.ink(lit:)` in the swift library, the selection text colour
with every role and the key chip at its own strength against the foreground, so no surface picks a
lit colour of its own. The Swift side, Olm.app and the swift chooser, follows the same set. A Swift
view reads every font and colour from the `Style` the Lua view hands over, the one in
`~/.olm/run/chooser.json` for the app, and never builds a font, writes an `NSColor` or picks a
symbol weight itself. The dry gate refuses one outside the files that read the look,
`test/drygate-swiftlook.lua`, and a line that must, a mask drawn in black whose colour is never
seen, declares `look-exempt, <reason>`. A surface that looks wrong is a hole in this rule, so the
fix goes into the rule and its check, never into the one surface, stated by Milos on 2026-11-18.
`decisions/olm-colour-roles.md` has what was rejected.

**Olm icons, one engine and a name on the row.** Every icon Olm draws comes out of the one engine
in `Spoons/Olm.spoon/lib/icons`, a Strategy over sources that answer a name and a draw function,
the emoji source and the SF Symbol source today. A plugin never draws a row icon. It declares
`icons` in its manifest and a row says `icon = "key"`, or `icon = { emoji = glyph }` for content,
and Olm draws it. The plugin's own identity icon, which
the launcher row, the actions pane and the scoped list wear, is `defaults.icon`, a key into the
same `icons`, and an actions pane verb or a binding names its icon the same way. A string a person
writes over it in config that is not a key the plugin declares reads as an emoji. Every spec carries
an `sf` entry beside its `emoji` except content, and the dry gate's coverage line says so. `config/icons.toml` holds the only
two things a person sets, the active set and its fallback, and the colour a symbol is drawn in is
the foreground role through the kit, so it follows the light and dark halves, and on a row the
glass chooser lights with the solid macOS highlight it turns the lit text colour with the title,
since the sf source declares `monochrome` and only such an icon is recoloured, see the lit ink below. The emoji source
keeps the 72 point canvas with the glyph at 60 that looked right live, and `lib/glyphicon.lua` and
the kit's `iconImage` both draw through the engine. One function, `image(spec, owner)` in
`lib/icons/rows.lua`, turns an owner and a key or a spec into an image, and every reader goes
through it. A symbol is one colour on every layer, a palette and not a hierarchical configuration,
so a multi layer symbol is as strong as a single layer one. A list row's symbol takes the look's
weight, `stroke.symbol` in `lib/ui/style.lua`, which the sf source, the swift list and Olm.app all
draw at. A symbol standing beside text, in a key cap, a floating pane line or the bar's info icon,
is one more glyph of that text instead, drawn by the swift library's `Crisp.symbol` at the text's
size and weight, so it goes by name and never as a picture, Milos's call on 2026-11-19. A one colour
picture is redrawn in the ink where it stands, `Ink.icon` in the swift library, the text colour at
rest and the lit text on a solid highlight, in the list, the floating panes and the bar alike, so a
picture drawn ahead of time, as Olm.app's share is at load, follows the half on screen. A picture
with colours of its own, an app icon, a file or an emoji, is not marked one colour and keeps them. A row never holds a picture of an
icon. It carries `icon` and `iconOwner`, stamped by whoever knows the owner, the stage with the
presenting plugin, the query scope with the scope, the launcher with the row's owner, the action
panel with the verb's owner. The chooser draws the icon when it paints. The default provider in `list/render.lua` asks the
root's `iconElements` function for canvas elements, so a source that can draw in place, the emoji
source as a text element, makes no picture at all, and any other source's cached picture arrives
as an image element. The legacy provider hands a row to `hs.chooser`, which takes only an image,
through the root's `icon` function. The colour is read on every call and the engine caches by colour,
so a light and dark switch redraws on the next paint with no watcher and no row cache to flush.
A new cache of rows therefore needs nothing from this rule, and a new host that builds rows must
carry `icon` and `iconOwner` through and never write `image` for an icon. A row that carries a real
picture in `image` keeps it and `image` wins. Anything else that needs a picture, a pane or a
toast, asks the engine at its own draw time. The dry gate refuses a plugin file that
creates a canvas and snapshots it into an image, apart from the files listed with a reason in
`Spoons/Olm.spoon/test/drygate-accepted.txt`. `decisions/olm-icons.md` has what was rejected.

**Olm corners, one radius and one formula.** Every corner Olm draws, a chip, a key badge, the
chooser's highlighted row, a preview picture, a swatch, is derived from the one surface radius,
`surface.cornerRadius` in `config/settings.lua`. The formula is inner radius equals outer radius
less the padding between them, never below zero, `ui.nestedRadius(outer, gap)` in the kit, and
`radius.nested` is the surface radius less the kit's `pad`, the padding every panel takes on all
four sides. `pad` is `spacing.outer` in `config/settings.lua` and the room inside a row or a bar
group is `spacing.inner`, so more outer padding squares the corners and the inner one moves none. A caller reads `radius.nested`, or calls `nestedRadius` with its own padding when it
has one, and never writes a number. It is dynamic, so a surface set to 0 squares every corner
inside it on the next draw. Padding is one value on every side, since unequal sides cannot both
fit one corner. Borders follow the same idea. `surface.borderWidth` is the one width, handed on
as `stroke.border` to every outline and divider in the `border` colour, a graph line takes
`stroke.graph`, and a stroke is drawn inside its shape with its corner less half its width.
Chips, badges and the highlighted row have no border. The dry gate reports a hand set radius or
stroke width outside `lib/ui`, and `Spoons/Olm.spoon/docs/DESIGN-UI-KIT.md` has the detail under
Corners and Borders.

**Spoon lifecycle contract.** Every spoon is created and wired the same way, so
`root/compose.lua`'s wiring pipeline can treat them uniformly. This is a convention, not a base class,
because a Lua contract is structural, a documented set of methods plus validation,
not an inherited type. Two methods are required. `init()` returns self and does no
side effects. `configure(opts)` takes a single `opts` table holding every
collaborator and choice, defaults it, and returns self, so all injection goes
through one door. `start()` and `stop()` are optional and exist only when a spoon
owns live resources, a watcher, an eventtap, or a timer, that genuinely need to
begin and be torn down. A spoon whose whole job is keys has no activation step at all, it
answers `provides.actions` and Olm binds its keys, rather than growing an empty `start`. Do not
add `start`/`stop` with nothing to do, that is the ceremony the design principles
reject. Both call styles are allowed, the colon and self spoons that are the norm
and the dot called module style Vpn and the clipboard submodules use, since the
contract is a method set and not an object model, so Vpn is not rewritten to
conform. `Workspaces` and `Launcher` are the worked examples of the full set,
each owns a watcher so each has a real `start` and `stop`, while `WindowManager`
and `AppToggler` correctly stop at `init` and `configure`.

Layered composition follows from this. A plain spoon is a self sufficient
configurable mechanism, the bottom layer. When two or more of them are combined
into one feature, the deciding question is whether the combination carries behavior
or state of its own. If it is only a choice or an ordering, it stays a closure in
the composition root, that is still top down configuration and a separate entity
would be single caller ceremony, which is why the overlay screen strategy in
`root/compose.lua` is just an injected closure rather than a coordinator of its own.
If it has its
own state or lifecycle it becomes a coordinator, itself a spoon following this same
contract, instantiated in `root/compose.lua` like any other, which is what Olm's Launcher
host is. Most combinations already have a natural owning engine and the glue belongs
inside it as injected providers, the Capture plugin's layout below, so a standalone
coordinator is reserved for glue that has no natural owner and holds state.

**Structuring a spoon with swappable behavior.** When a spoon has a mechanism
plus interchangeable backends, follow the Capture plugin's layout, which is the
concrete form of the design principles in the global config. init.lua is the
composition root and only that. It loads the pieces, names the concrete
providers, sets the default order, and returns the assembled spoon. engine.lua
is the Context. It owns the behavior and talks only through the contract, naming
no provider. contract.lua declares the required methods and a validate helper,
added once it has a real consumer rather than up front. providers/ holds one
file per backend, each self contained, implementing available, supports, and
trigger, and knowing nothing about the chain or each other. Adding a backend is
a new file plus one line in init.lua, with no edit to the engine.

Load sibling files by absolute path with debug.getinfo plus loadfile, since a
spoon directory is not on package.path. Resolve and validate providers once at
load, but check liveness at dispatch when the underlying state can change while
Hammerspoon runs, as Capture does for macshot being quit. Keep a spoon's public
contract stable, the leader adapter exposes bind, isActive and owns on every
instance, so a leader over the shared ChordKey engine degrades gracefully.
When two adapters need the same behavior, share it rather than duplicating, and
when they differ only in policy, merge them into one with the policy as data, which is
how HyperKey and WindowLeader became `lib/leader.lua`. Every leader uses one resolver that
matches optional modifiers, so Hyper plus Shift plus a key can differ from Hyper plus that key.

**Never start a timer without keeping its handle.** A Hammerspoon timer is
userdata whose finalizer stops it, so a pending timer nothing refers to can be
collected before it ever fires. The delayed call then simply never happens, with
no error, nothing in the console, and nothing to grep for, and the odds rise with
whatever else is allocating during the wait. That last part is what makes it so
misleading, since the same line works in isolation and fails under a busy list,
which reads as an intermittent macOS problem rather than a defect here. It cost a
long session to find once, in a conversion row stuck on `Converting` forever
because rebuilding the launcher's rows on every keystroke allocated enough to
collect the debounce inside its quarter second.

So the handle lives in a field on the object that owns the wait, and re arming
stops the previous one when the newer call supersedes it, as `Convert` does for
its debounce and `Chooser` for its frame settle. When several can be outstanding
and a later one must not cancel an earlier one, hold them in a table keyed per
call that each entry clears as it fires, as `ChordKey:_defer` does so a fast
chord sequence never discards its own first handler, and as the clipboard monitor
does so no step of a paste sequence can cancel the snapshot restore behind it.
That holder is written out per file rather than shared across spoons, because a
spoon reaches only its own siblings and a five line workaround for a platform
behaviour does not earn becoming a spoon and being injected into ten places. The
one place it is shared is within a single spoon that already has a helper module
its siblings load, which is why `Processes` carries `util.after` instead of the
same lines twice, its own `util.lua` setting the bar at a second consumer.
Reaching across a spoon boundary for it is still wrong. `check-timers` beside
this module enforces the rule, and `setup.sh` runs it.

Adding a whole new spoon requires stowing again, because `~/.hammerspoon/Spoons`
holds one symlink per spoon. Adding files inside an already symlinked spoon does
not, they resolve through the existing symlink.

**Documenting a spoon, and what this file keeps.** Decision records are split by
a single seam. This file keeps only what spans spoons, the leader key model, the
spoon lifecycle contract, the overlay display policy, and how `root/compose.lua` wires
everything as the composition root, so it answers where a thing lives and how the
pieces connect. A spoon that carries a decision not obvious from reading it also
gets its own `AGENTS.md` beside its `init.lua`, holding that spoon's internal
decisions, the tradeoffs it made, and why, what it deliberately does not do, what
it degrades to, and what would break if the shape changed. That file answers why
the spoon is shaped this way and never narrates the code line by line, since the
code sits right there. Olm's Launcher host is the worked example, and `ChordKey` and
the leader adapter document the hold, tap, chord engine and its adapter, the second in its
section of `Spoons/Olm.spoon/AGENTS.md`.

Create one only when the spoon earns it, a thin mechanism like `KeyRemap`
or `Eyedropper` stays covered by its paragraph here, which is the same reject
ceremony rule the design principles set. Three rules keep the split honest. The
decision and its doc live together, so a change to a spoon's internals edits that
spoon's `AGENTS.md` in the same commit, while a change to how spoons are wired
edits this file. And any concrete wiring choice stays here, so there is one
composition root of truth and the per spoon files stay ignorant of how they are
assembled. And a decision record describes only why a thing is shaped the way it
is, it never enumerates the set of spoons, restates a key binding, or copies a
method signature, because those already live in the `Spoons/` directory, in
each plugin's manifest, and in the spoon's own code, so any copy here is a second source
of truth that drifts. When you need to point at one, point at where it lives rather
than restating it. Adding a `AGENTS.md` inside an already symlinked spoon needs no
restow, it resolves through the existing link like any new file.

**A spoon never knows how it is used.** Which physical keys open a spoon and drive
its list, and any human wording that names those keys or the interaction, live only
in the plugin's manifest and the composition root, and reach the user through the action
bar every list draws under its rows. A spoon supplies its rows as plain data, a title, a subtitle,
and an icon, plus the action a chosen row performs, and nothing more. It never bakes a
hint like "Return to copy", or the name of the key that opens it, into a row, a
placeholder, or an alert, and it never reads a binding to decide its behavior. When a
row's selection does something, express it as the action itself, "copy this command",
"connect to this relay", never as the key that triggers it, since the key is config data
that drifts the moment it is rebound. The rule covers the spoon's own doc comments too,
they describe what the tool does, not the keys that reach it. This is the invariant the
picker wiring below serves, the contexts, the predicates, and the bottom bar are all
assembled in the root, so the spoon exposes only a control surface and its rows and
learns none of it. The payoff is that rebinding a key, or opening the tool another way,
touches config alone, and the hint and the binding can never disagree because there is
one source of truth. The Vpn plugin's unavailable tool row is the worked example, a
disabled row that names the missing tool as plain data and does nothing when chosen, and
says nothing about any key, since the repository root is what answers where the tool
comes from.

**Wiring a list tool into the Hyper contexts.** The picker atom gives only the
widget. `Spoons/Olm.spoon/lib/chooser` is the default chooser, a hand drawn canvas picker, beside the legacy chooser that wraps `hs.chooser`, and backs every list tool,
the clipboard, the VPN locations, caffeinate, menu search, the launcher, the
display profiles menu, and the emoji picker. It
once had a second webview backend built on a `Surface.spoon`, selectable per
consumer, plus a `Panel.spoon` for short fixed lists, but every consumer settled
on native so the web backend, Surface, and Panel were all removed. Routing the
Hyper keys to a picker and drawing the hold overlay is not part of the atom,
because the atom deliberately knows nothing about any leader. It is opt in wiring done per consumer in the composition root.
Forgetting it does not break the tool, it just leaves it without the Hyper
shortcuts, which is exactly how the VPN location picker started before it was
brought in line with the clipboard. The checklist to plug a new picker in, each
step mirroring what the clipboard already does.

1. Expose a control surface. The tool, or each of its surfaces, offers dot called
   `isShowing` plus the navigation methods its bindings name, such as
   `selectNext`, `selectPrev`, `insertSelected`, and `hide`. A Chooser instance
   uses colon methods, so wrap it in a thin dot called adapter, as Olm's Vpn
   plugin does for its location picker.
2. Declare the context in the plugin's own manifest `surface`, with a name, a `when`
   predicate name, a priority, and the bindings by action name. This stays pure data. The
   shared verbs take Olm's own keys, a key on an `extra` row is that list's default, and a
   person moves or frees any of them in the `lists` section of `config/keymap.lua`, never in
   the plugin and never in `config/plugins.lua`.
3. Add the predicate, the `when` name mapped to a function returning whether that
   surface is open, either on the plugin's own `predicates` table or, for a root owned
   gate, straight into `ownPredicates` in `root/compose.lua`.
4. Expose a `surface` function so `root/compose.lua`'s `surfaceAdapterFor` can resolve
   it into the plan, the live equivalent of the retired `choosers` list, so `lib/nav.lua`'s
   `activeSurface` and `routeNav` send the navigation actions to whichever surface is open.
5. Show the shortcuts. Nothing to wire. The default chooser draws one bottom bar row at the
   bottom of its own canvas for every list on the stage, always visible, docs/PLAN-ACTION-BAR.md.
   Its right side reads the primary's label on Return, the secondary's on Command and Return
   when the surface declares a `secondary`, and Actions on the actions pane's chord, and a
   (?) button on its left, or the shared `showInfo` verb on Command and ?, a key the list's field answers, opens a
   info pane over the bottom rows listing every other key the list answers. The words are
   `lib/hints.lua`'s `bottomBarModel`, read from the same context bindings, gates and labels the
   actions pane reads, and a presentation's own `labels` member words the primary and the
   secondary for the highlighted row. The root hands the stage one bottom bar collaborator and
   the stage hands it to its instance, so a plugin declares nothing beyond its `surface` and,
   optionally, `labels`. The legacy chooser draws no bar. `contextOverlays` stays as an empty
   seam, so a context that wants a real hold overlay again can register a model builder there
   without touching the reveal logic.
6. Inject the panel's `onClose` (which also runs the root's overlay teardown) as the
   surface's `onClose`, wire `onPositioned`/`onActivity`, and suggest the open key as a
   `defaults.bindings` row whose action is `open`, which Olm binds as a base Hyper binding.
7. Decide how this list is entered from another one. If a launcher row, an alias, or any other
   list can lead here, that entry must replace the rows of the chooser already open rather than
   opening this one over it, which means a query scope that the launcher hosts and not a `show`.
   The rule and the two ways to replace a list are below under one list becoming another in place.

A tool with two surfaces, like the VPN control panel and its location picker,
wires each surface as its own participant, its own context block, predicate,
registry entry, and overlay.

**How much a row can say is a question only the atom can answer, so it answers it and decides
nothing.** `Chooser:textBudget()` gives the pixel room a row's text has and `Chooser:textWidth(str,
which)` gives what a string renders as in the row font, `which` being `"title"` or `"sub"`. Both
live in the atom because answering needs the chooser's pixel width, the row font, the row font size
and the row inset, and the atom is the only layer holding all four. It stops there on purpose. A
consumer gets two numbers and decides for itself what to do about them, since handing back a
shortened string would put policy in the widget and how to shorten a path is a file tool's business.
File search is the first consumer, fitting a directory into what the ages left it.

The inset from the chooser's own width down to the text column was MEASURED, not derived, by
walking a live chooser through the accessibility API, since `hs.chooser` exposes no geometry and its
window comes from a compiled nib. It is 126 points, 61 leading for the pad and the icon column and
65 trailing for the pad and the row's command number badge. Four things were checked before trusting
one number. It held at 360, 480 and 640 point windows, so it is a constant to subtract and not a
fraction to scale. It was the same on a row with an icon and a row without, since the column is
reserved either way. It did not change past the ninth row where the badge stops being drawn. And the
title and the subtitle reported the same column, which is why one budget answers for both. At the
uniform 480 width that leaves 354 points.

Where a title too long for its row loses characters is a per consumer choice, `layout.titleLineBreak`,
defaulting to `truncateTail`. It differs genuinely rather than by taste. A consumer whose titles are
FILENAMES wants `truncateMiddle`, because the last few characters of a filename are its extension
and a tail cut spends them first, while the clipboard's titles are snippets where the front is
everything. Only file search sets it. Subtitles are always cut at the tail, since nothing has asked
otherwise, and this costs no measurement at all since AppKit does it from the paragraph style.

`textWidth` sums memoised per character widths rather than measuring whole strings, which is what
makes it usable on every row of every keystroke. A whole measure is 0.11 ms, so a page of two
hundred would cost 22 ms; the sum is 0.003 ms a string. The price is kerning, and measured against
true widths the sum runs 0.7 percent high on real paths, under two pixels on a 254 pixel string.
High is the direction that matters, since over counting shortens marginally early where under
counting would let a string through that then gets cut, so there is no fudge factor and none is
wanted.

**A binding may declare what it `needs`, which is different from `when`, and the difference is
when the question is asked.** `when` gates a binding on LIVE state, resolved by name on every
press, so the key stays bound and does nothing while its predicate is false. That is right for
something that changes while you use the tool, and the launcher's peek key is the example, since
whether there is anything to preview depends on the row under the cursor. `needs` gates a binding
on a CHOICE this root made at wiring time, and it is answered once against the `bindingNeeds`
registry before either the key wiring or the bottom bar's `bottomBarModel` reads the bindings, so the binding is removed
from both together and stays removed for the session. File search is that consumer, where the
preview provider decides whether the two scroll keys or the peek key are the ones that mean
anything. Config names the requirement and the root answers it, so neither learns the other's
business, and an unknown name, a requirement or a predicate, keeps its binding and logs, since a
typo should cost a stray key rather than a silently missing one.

Both gates are honoured by the bottom bar as well as by the keys, and the second half of that was
added later than the first. The docked shortcut panel the bar replaced once baked its hint list
when the panel was built, so a binding gated on live state would be unbound at the press and
printed in the hints anyway, which is precisely the disagreement the two discoverability mandates
exist to prevent. The hints became a QUESTION rather than a list then, and the bottom bar keeps
that, since the default chooser asks `bottomBarModel` for the list showing on every show, after every
highlight move and on its poll, and `bottomBarModel` drops a binding whose predicate is currently
false as well as one whose requirement was not met. So a key appears in the bar and its info pane
exactly while it does something, and `when` is a real option for a chooser binding rather than a
trap.

THE ACTIONS PANE ASKS IT TOO, which it did not at first. Its rows come from `rowsFor`, which
reads the same gate and the same labels the bottom bar reads, and that function once filtered by an
action's kind alone, on the stated grounds
that no verb anywhere carried a `when` for a second gate to disagree with. A picker with a second
page ended that, since the two clipboard verbs that act on one highlighted entry are gated off
while the page is up and the panel went on offering both, which is the same disagreement one
surface further along. The panel's own `verbsIn` is deliberately still unfiltered, because the
committed snapshot leans on it being a statement about declarations rather than about a moment.

ASKING ON REVEAL IS NOT ENOUGH, and that took a second report to see, against the docked panel
the bottom bar replaced. That panel latched visible, so the reveal showed the truth and then
nothing redrew while the state carried on changing underneath. Entering a tool's list after the panel was already up left the way out unlisted, and
stepping back out of one left it listed, and the same staleness was quietly true of every other
gated key, the preview one included, since moving the highlight changes whether it means anything.
So `CanvasPanel` polls while it is visible. Content may offer `state()`, one comparable string
saying what is currently being said, and the panel compares it four times a second and redraws
only when it differs. A poll rather than every consumer telling the panel after every event that
might matter, because that is a list nobody keeps complete and the entry already missing from it is
the reason this exists. Content without `state` runs no timer, and a steady panel costs a string
comparison and nothing else. The guard is the canvas being up rather than the reveal flag, since
that flag tracks only the delayed reveal and stays false for a panel configured with no delay.
The bottom bar keeps the same rule inside the chooser. The default provider asks its bottom bar
collaborator four times a second while the list is up, keeping the timer's handle, and redraws
only when the model's `state` string differs.

A WORD MAY FOLLOW LIVE STATE TOO, through `liveLabels`, which is the same idea applied to what a
key is called rather than to whether it is listed. `lib/hints.lua` has always accepted the table
and the root always passed nothing, on the grounds that the only case then in existence was the
launcher's own business and there was nowhere generic to reach such a value from. There is, and it
is the same place the predicates come from, harvested off whatever each module offers under its own
`liveLabels` so this root still names no plugin. What earned it was a primary key that means two
different things on two pages, pasting an entry on the clipboard's history list and applying a
delete on its manage history page while the panel called it Paste either way. A label answering nil
leaves the binding's declared description standing, so a plugin says only what changes, and an
action claimed by two plugins is reported rather than one quietly winning.

**A binding may be a LISTING rather than a binding, which `chord = false` says.** Some keys belong
to the Chooser atom and are read there directly, Backspace on an empty field being the one, so
there is nothing for this root to bind. Such an entry still sits in its context's bindings, because
the panel is where a key becomes visible and a plain key nobody can see is a key nobody presses.
The wiring loop skips it and the info pane prints the bare key with no `Hyper+` in front, since
binding it as a chord would invent a second way to press it that the hint would then be wrong
about. It is gated like anything else, so the way out of a hosted list appears exactly while there
is a list to leave, and is absent in a tool's own picker and absent when a typed word did the
scoping, where deleting that word is already the way out and says so by itself. The alternative
tried first was a sentence in the placeholder, which did the info pane's job worse and put wording
somewhere nothing else keeps it.

**A rebuilt list tells the highlight poll.** `Chooser:refresh` clears `lastRow` after setting
choices, because the poll that drives `onHighlight` compares the row NUMBER and the row under a
given number changes when the list is rebuilt. Without it a preview pane keeps describing
whatever used to sit there, which showed up as browsing into a folder from the first row leaving
the file search pane on the old first row. Typing already did this in the query callback, so
refresh was missing the same one line. Any consumer that swaps its list wholesale, a menu
drilling into a level or a rescan, gets the correction for free.

**One list becomes another in place. A chooser never closes so that a second one can open.**
This is the rule the two paragraphs below serve, and it holds however far apart the two lists
are, a level of a menu, a folder a search stepped into, or a whole separate tool that owns its
own rows. Whatever the user is about to look at goes into the chooser that is already up.

Closing and reopening is wrong for two reasons and both were seen for real. It rebuilds a window
in the same screen position, which reads as a flicker and as something having gone wrong, and the
reopen has to reconstruct the field, the highlight and the focus that the first one already held,
so each of those is a place the state comes back slightly different. The alias directory blinked
on every drill and the query it seeded came back fully selected, and those were the same defect
counted twice.

There are two ways a list is replaced and they are not interchangeable. A row that names a WORD
seeds the field with it, which is the alias directory and nothing else, since handing over the
word is the whole purpose of that list. A row that names a LIST is hosted, meaning the rows
change and nothing else does, no second window and no text appearing in a field nobody typed in.
Getting that backwards is what the first attempt here did, typing `v ` into the launcher when
the VPN row was chosen, and being told so is what produced the split. Choosing a tool should
hand you the tool.

A tool row is answered by `rowIntercept`, `lib/rowintercept.lua`'s `forRow` with the root's calls
handed in, which asks the registry for the presentation the tool
declares and pushes it onto the stage, so the rows change and the tool's own list is shown. A tool
reachable by a typed word is also reachable through its scope, and a name whose alias does not
resolve falls back to opening the picker on its own. There is no second row mechanism, no second
matcher and no second definition of what choosing a row does. The placeholder names the list, since
the word that reached it is no longer visible. Backspace on an empty field leaves it, which is the
atom's `back` hook and the same press that steps out of a typed scope, and it is listed in the hint
panel as a key with no chord, gated on there being a list to leave, see `chord = false` above.

What a hosted list does not carry is the keys that are the tool's own rather than the shared j,
k, i and x, so reveal, copy path and browsing a folder in file search, and the settings level in
browser tabs, are still a chord away. Closing that means letting a scope carry a tool's extra
verbs, which is worth doing and has not been done.

So a new list tool is asked one question before it is given a chooser of its own, which is
whether anything ever reaches it from another list. If something does, that entry hosts or seeds
rather than showing, and a chooser is opened only by the paths that have no live list to replace,
the tool's own chord and a click whose row could not be resolved.

**A row may mean this list becomes another list, and saying so takes a key away from the
widget.** `Chooser`'s optional `intercept` is asked for the highlighted row before that row is
allowed to close, and true in reply means the consumer has already done whatever the row meant,
so the atom rebuilds the list from the top and stays open. The atom deliberately does not learn
what the row meant, only that it was not a completion, which is why one hook covers both seeding
a word and hosting a whole tool. `back` is the pair to it, asked on Backspace while the field is
empty, the one press that otherwise does nothing at all.

There is no polite way to do the first part. `hs.chooser` hardwires Return to complete and offers
nothing before that, so a consumer is told a row was chosen only after the window is gone, and a
row whose whole meaning is that this list becomes another has nothing left to change by then. So
the atom's key watcher, which existed to observe for the idle hint panel, now also consumes Return
when the highlighted row answers. That was verified rather than assumed, an eventtap returning
true on Return leaves the chooser open with nothing chosen where the same press let through closes
it and selects the row. `insertSelected` asks the same question through the same helper, because
that key is ours and Return is the widget's and the two agree only by asking one thing.

ASKING WHAT A ROW WOULD DO MUST NOT DO IT, which the launcher's side learned the hard way. A
shortcut hint used to ask on every highlight move purely to decide what to call the primary key, and
an answer that acted while answering hosted the tool under the cursor the moment the panel looked at
it. So `Launcher:_replacementFor` hands back the work as a callable rather than a yes and only the
take calls it. That hint no longer asks, so there is one caller now, and the shape is kept because
collapsing it would put the effect back inside the answer for whoever asks next.

A CLICK IS ANSWERED THE SAME WAY, and getting there is the one part that needed something new.
A click carries no row number the widget will admit to, and it cannot be asked for one while the
button is down, because it moves its highlight on the RELEASE. Measured, not assumed, the
selected row was still 1 after holding the button on the fourth row for 120ms. So the row comes
from the accessibility tree, where each row carries its own frame and a point can simply be
tested against them. That is also why it is not computed from `rowH`, since the widget renders
rows at its own height and settles to a more compact one after the first show, so arithmetic
would be right on some opens and off by one on others. The press is consumed once a row answers,
and the release with it, so the widget never sees half a click it might act on after the list
under the pointer has changed. A consumer should still answer `run`, which is what a click whose
row could not be resolved falls back to.

**Seeded text leaves the caret after it, never selected.** `hs.chooser:query` leaves everything
it just wrote selected, so text handed to a field on the user's behalf turned the next character
typed into a deletion of the whole thing. Seeding `t ` and typing silently dropped the scope and
searched for the letter, which reads as the seeding never having worked. `Chooser:setQuery`
collapses it, reaching the field through the accessibility tree because `hs.chooser` exposes no
field object and no caret api, the same route the row text inset was measured by and the same
one-visible-chooser-window assumption the frame settle already makes. It takes effect at once, so
no timer is involved. Doing it in the atom rather than at the caller fixed the file search folder
browse at the same time, which had the identical bug for the identical reason.

**Olm draws every state mark, and a plugin only says what the state means.** Two meanings, two
pairs, both declared once in the actions pane's manifest and drawn by stamping in
`Spoons/Olm.spoon/lib/icons/rows.lua`.

| Meaning | The row says | SF Symbol | Emoji |
|---|---|---|---|
| One of many, choosing one turns the rest off | `chosen = true` / `false` | `circle.inset.filled` / `circle` | 🔘 / ⚪ |
| Each on or off by itself | `on = true` / `false` | `checkmark.square` / `square` | ☑️ / ⬜ |
| Neither, an action or one thing's own state | its own icon | | |

One of many is the active display profile, the chosen theme, the overlay placement, the input
source in use, and every choice of an actions pane setting. Each by itself is a plugin switched on
in Olm Settings and a browser enabled in BrowserTabs. A row whose other choices keep a picture of
their own, an input source's flag, an audio device's side, a tmux window, sets `chosen = true` on
the one in force and leaves `chosen` unset on the others, so they keep their picture. Each pair
differs by shape, the dot or the check, never by colour alone, so it reads to a person who cannot
tell colours apart, and the subtitle says the state in one word, In use for the choice in force and
On or Off for a row by itself.

Three things hold it. Stamping names in the console a list with more than one row saying
`chosen = true`, which is a list of rows each on or off by itself, and a row saying both, which
shows neither mark. `validateMarkers` in `Spoons/Olm.spoon/lib/registrar.lua` refuses at load a
plugin that declares a marker of its own, by a marker's key, by a filled circle, checkbox or switch
symbol, or by either pair's emoji, a coloured circle or a box, and the dry gate runs the same
function, plus a scan for a marker emoji or sf symbol written into a row's table spec in code. And the olm-plugin
skill asks the question no check can see, a star or a bolt used to mean on. Other icons keep one
meaning each across Olm, ✅ an action that confirms such as Apply, `hand.raised` ✋ a permission
macOS is holding back, and the lock a VPN's secure or not. Chosen by Milos on 2026-11-02 and
2026-11-03, `decisions/olm-icons.md`. A row a person chooses to do something wears the icon of
what choosing it does, its intent, never the state the row is about, Milos's rule of 2026-11-09.
A row that asks macOS for a permission wears ✅, the action that confirms, not ✋, which is for a
row that only says a permission is held back. A row naming no icon of its own wears what choosing it does, `play`
when it does something and `text.alignleft` when it only says something, `enabled = false`, stamped
from Olm's own `none` and `says` keys, Milos's call on 2026-11-27.

**Back is the first row in a chooser menu.** The actions pane under the swift chooser and the
canvas chooser is the one exception, since it is a floating pane left by Escape over a list that never
went away, see
`Spoons/Olm.spoon/host/actionspane/AGENTS.md`. For a menu style chooser with levels,
like DisplayProfiles, the Back row is always the first row, not the last, so
stepping out is the predictable default and the fresh highlight lands on it, and it
is never hunted for at the bottom. It reads Back and it carries the back icon, one
label and one icon across every menu here, so stepping out looks the same wherever
it is met rather than each menu inventing its own way out. Two related cases follow
the same spirit rather than the letter. A confirm screen leads with the safe cancel,
DisplayProfiles' delete leads with Keep, so the default and a stray Return do the
harmless thing. A
single input screen, where the field is a text entry and Return must commit the
typed value, leads with the confirm row instead, DisplayProfiles' rename and
capture lead with Save so Return saves, with Back trailing. So the rule is Back
first on a navigable menu, and the safe or committing action first where selecting
the first row on entry is what the user means.

A nested list that is a query scope rather than a level of a menu has no Back row at
all, and that is not an exception to the rule but the case the rule is not needed for.
Deleting the space that entered the scope is what steps out, so back is ordinary text
editing with nothing to bind, nothing to draw, and nothing that can disagree with the
field about where you are. The alias directory is that shape. When a nested thing can be
entered by typing, prefer it, because a row is only worth adding where there is no text
to delete.

**One matching policy for every chooser.** How a query filters a list is a single
policy, decided once at the root and shared by every chooser, the same Strategy
through injection shape as the overlay display screen. The matcher lives in one
file, `Spoons/Olm.spoon/lib/chooser/match.lua`, a pure `match(query, hay) -> score or nil` where
nil drops a row and a number ranks it, higher first with the original order breaking
ties. `Chooser.matchers` exposes the strategies, `fuzzy`, `substring` (the pre-fuzzy
behaviour, a plain substring test where every match scores zero so the list keeps its
natural order), and `words` (a word tokenizer no list names since phase three, see the clipboard
below). `root/compose.lua`
injects one through `Chooser.configure({ matcher = ... })`, so switching every list
between them is one edit. Today the root default is fuzzy, and no presentation overrides it
since the clipboard's `words` override retired in phase three, see the clipboard below.

`fuzzy` is the one search every list is moving onto,
`Spoons/Olm.spoon/docs/PLAN-UNIFIED-SEARCH.md`, settled on 2026-10-17 after Milos tested it live.
The name stays because the root and the manifests name it, though it matches no scattered letters
any more. A row has a primary field, its name, and secondary fields, the subtitle it shows and the
keywords it declares, and a word never matches across fields. Each query word matches at the
strongest of five levels. In the name at the start of a word, lose in Loser. In the name in
pieces, each the start of one of a run of consecutive words in one phrase, lose in LOcal SErvers
or os in Olm Settings, where a camel hump offers a piece start without demanding one and a
standalone ampersand is no word. In the name at a word start with exactly one edit, from four
letters on, never on the first letter and never a wrong or extra last letter, dokcer and docekr
in Docker while note never finds Notifications. In the name inside a word, from three letters on, so do never finds Window. And in a
secondary field only where one of its words starts with it, below every name level. Every word is
required, google chrome finds nothing in a row titled Chrome, and a row's level is the sum over
its words, with a step derived per query from the weights so a stronger level always wins while
the engine still sorts one number. Inside a level the position bonuses order, an earlier word, a
shorter name and fewer pieces winning. There is no relevance floor, since its only job was cutting
scattered matches. A query word with no letter or digit, an ampersand or a plus sign, is a plain
substring anywhere in the row and adds no level, so date & time and 2 + 3 still match, and a word
starting with symbols, $5, matches on its word part with the symbols somewhere in the row. Past 256 bytes a field matches a word only at a word start or inside a word, its
best occurrence, over a lowered copy `match.lua` keeps in a memo of two generations bounded by
entries rather than bytes, so a clipboard history of fourteen megabytes is lowered once and not
on every key, which costs about twice what `words` costs and is what lets `words` retire. A row always shows the subtitle its supplier gave,
whatever it matched through. The measurements are in
`decisions/olm-unified-search.md`.

The atom owns the filtering when a matcher is set and the field is in filter mode. The
supplier returns the full candidate list and the atom scores it, keeps the matches,
sorts by score, and styles only the survivors, so a supplier no longer writes its own
`:find` test and the matching logic exists in exactly one place rather than copied into
each tool. The ranking is `Spoons/Olm.spoon/lib/chooser/rank.lua`, the one engine both
providers, the stage, the query scope and the actions pane rank through, and a host that needs
it is handed it as root data rather than keeping a loop of its own. The launcher calls neither,
its rows ranked by the stage like any list's. What a row
is searched by is its title as the name and its subtitle beside it, plus `keywords`, a string or
a list of strings it declares without showing, where a comma ends a phrase. `filterText`, when a
row sets it, replaces the name and turns the subtitle off, which is how a launcher row whose
subtitle is a prefix, a status and a chord says so, its prefix declared again as a keyword, and a menu item names itself by its
title and declares its parents as keywords, so its parents stay searchable and no match runs
from the title into a parent. Description prose is never a search term. `names`, a list of
strings a row declares and never shows, a tab's host and address or a clipboard entry's body,
are further names matched at the name levels exactly like the title, or like filterText when the
row sets it. Each word takes its best level across the title and the names, so github pull finds
a tab titled Pull request on github.com, but one word never spans two names, and the best is
taken rather than a sum, so more names never lift a row. The full statement is at the head of `rank.lua`. On an empty
query the atom skips scoring and keeps the supplier's order, which is what makes the
launcher's recency order and the VPN action row survive until the user types.

Two knobs sit on the per-instance config, both the single `matcher` field. Omitting it
inherits the root default. Setting it to `Chooser.matchers.substring` keeps search but
drops fuzzy for that one tool. Setting it to `false` opts out of the shared matcher
entirely, and since phase two of the unified search on 2026-10-17 it declares only a field
that is not a search, a typed name on a rename, capture or new snapshot page, a value being
typed as Caffeinate's time or duration is, or a confirm. A level that is a list of things
a person picks from declares nothing and inherits, and its supplier returns every row and
never filters by hand. A row that must show whatever is typed, a Back row, a capture row, a
placeholder while a list loads, or the answer to the query itself, never fakes a match through
`filterText`, and comes in two kinds. A door or a placeholder, Back, a capture or new snapshot
row, sets `pinned = true`. It keeps its place on an empty query, so Back still leads a
fresh page, and trails every match under a typed query in the supplier's order, since the
first row is what the highlight and Enter land on, and a leading Back once took Enter from the
match. A row made from what was typed, a calculator or conversion result, a window size, a
scope's already filtered rows, sets `fromQuery = true` and leads under a typed query. Neither
kind is ever scored or dropped, and a row setting both is fromQuery. `tier`, a number where smaller sorts first, and `bonus`, a number from
zero to one that only orders rows the matcher calls equally good, are the other two fields the
vocabulary added, and `rank.lua` states all of them. A presentation, or a scope through
`registry.scope`, may declare two more beside its matcher, and the stage writes them onto the
instance with it before every show. `searchText`, a member spec resolving to a function from the
raw field text to the text the engine ranks by, keeps a field's own grammar in its plugin, so
FileSearch can rank .js ~/dev/ foo by foo, and an empty answer keeps the supplier's order like an
empty query. `rowLimit`, a positive whole number, cuts the rows that are neither pinned nor
fromQuery after ranking, since the provider styles every row it is handed, at about 17
microseconds an `hs.styledtext`, so the emoji set's 5648 rows would cost about 190 milliseconds a
keystroke. A list that names none takes the chooser's own, `chooser.rowLimit` in
`config/settings.lua`, 50 as shipped, and `false` opts a list out. Wherever a limit cut rows, the
engine ends the list in a row of more, Show 27 more, which carries no item, so a highlight on it
reports none and a right press on it reaches nobody, and choosing it ranks in the next page with
the highlight on the first row it added. A new query, a show or a refresh from row one starts from
one page again. Both choosers read the setting since 2026-10-30, and each draws the row of more in
the subtext colour, the swift one through a `muted` field on the row it hands its library.
`decisions/olm-chooser-row-limit.md` has it. The actions pane takes the search off the instance while it is open, since its verbs
do not speak a tool's grammar. The DisplayProfiles, Workspaces and
TmuxSessions lists and the settings page all inherit now, and the query scope and launcher
query rows mark what a scope hands over as fromQuery. BrowserTabs tabs, the emoji picker,
Obsidian and Processes moved in phase three and declare their fields, the emoji picker with a
rowLimit of a hundred. The clipboard and FileSearch moved in the same phase, the clipboard's rows
naming their bodies and paths and its searchText answering what follows a type prefix, and
FileSearch's searchText answering the free text its grammar parses out, with a rowLimit of two
hundred. The launcher moved in phase four and ranks nothing itself. Its supplier hands the
catalog over in the resting recency order and its learned query memory as each row's bonus, the
leader at one, so a remembered row leads only rows matching equally well. ma still learns Maps
over Mail, and lose keeps Local Servers, spelled in pieces, above a remembered Loes, one typo away.

So every list chooser is fuzzy by default with no per-tool wiring, and a future list
chooser inherits it for free, while a field that is input opts out in one word and says why. No
list matches, filters or ranks its own rows by the query. The dry gate checks the shapes of that it
can see statically, `Spoons/Olm.spoon/test/drygate-search.lua`, over every file outside
`lib/chooser`, `lib/ui` and the test directories, with comments and long strings stripped and a
call split across lines joined first. It refuses `matcher = false`, and in a plugin or a host a
matcher declared as anything but absent or false, a quoted `["matcher"]` index included. It
refuses a call of a matcher, of a strategy of `match` or `matchers`, or of a local aliasing one in
the same file, a use of `rank.apply` anywhere but the stage, the query scope and the actions pane,
any use of `rank.score` or `rank.before`, through an alias or a quoted index too, a `:find(` or
`string.find(` in a plugin or a host whose pattern is the typed text, a variable named query, q,
text, rest, word or w, used as a truth value on something that is not itself typed text, and a
`table.sort` whose comparator reads a query, calls a matcher or the engine, or reads a score in a
function that reads the query. A sort by load, date or frecency reads no query and is not hit, and
neither is a grammar parse, an alias lookup or a value parse. What it cannot see is left to
review, a comparator or a filter living in another module, a weight or score table precomputed
from the query, a matcher reached through a parameter, a call's result or a variable index, and a
filter through `:match(`, a byte loop or another variable name. A line answers a finding with
`-- search-exempt, <reason>`, the comma required, on it or on the comment line above, counted as
accepted, and an exemption with no comma, no reason or marking nothing is a finding. The input and
confirm pages and FileSearch's matcher probe and kept first preference carry one.

The clipboard searches through the shared engine since phase three of the unified search on
2026-10-17. A history row filters on its one line title, since its subtitle is a kind, an age and
a count, names its full text body, so a word deep in a long body is found by the long field rule,
a word start or inside a word over a lowered copy `match.lua` keeps, with nothing truncated. A
copied file names only the file name of each path and never its folders or its body, Milos's
decision of 2026-10-17, since support listed every screenshot saved under Application Support.
The row carries its place in the store as a bonus, so among equally good matches
the newer leads and a newer entry never lifts over a better one. The preview line is not searched,
since it reads 1200 chars or URL, and searching it made chars match every text entry. The type
prefix, img, url, file or txt, stays the clipboard's own grammar. The supplier reads it to keep
only that kind, and the presentation's `searchText` answers the rest, so img cat ranks the images
by cat. The manage history page shares the presentation, and its field is a duration, so
`searchText` answers nothing there and its rows keep their order whatever is typed. Over a
thousand entries and fourteen megabytes of bodies a keystroke measured 3 to 11 milliseconds in
plain Lua, rows and ranking together, and 20 for a word found only inside words.

Until then the clipboard used `words` instead of fuzzy deliberately, and the reason is kept
because it was right for the matcher it had. Clipboard entries are prose and code searched from
the inside, and the old fuzzy, a subsequence scorer whose cost ran query length times body length,
dragged over uncapped bodies on every keystroke, while truncating the bodies lost what the search
was for. `words` kept a row when every word was a substring of a lowered body, a plain byte scan,
with a weak keyed cache of each entry's lowercased text in `ui.lua`. The shared search answers both
reasons now, a long body is matched by plain scans over a kept lowered copy, and the cache went
with the matcher. `decisions/olm-unified-search.md` has the measurements and the rejection.

**An option with a closed set of values is named by its owner, never spelled at the call
site.** Two options are like this today, `placement` and `align`, both on `CanvasPanel`, and the
owning module publishes its set as a table whose member value is its own name,
`CanvasPanel.placements` and `CanvasPanel.aligns`, the same shape `Chooser.matchers` already had.
`Chooser` itself once published a third, `fieldModes`, for the `fieldMode` option `filter`, `off`,
`input`, and `hybrid` on the atom's own `providers/legacy.lua`, deleted in the chooser stage close
out sweep along with the three modes beside `filter` that no consumer had ever asked for, the atom
having stood at one member of a four member set since the trickle migrations, docs/BRIEF-STAGE.md
decision three's own close out note.

The set is only half of it. The owning module also validates at the one door a config arrives
through, and answers a value that is not a member with one warning naming the option, what it
was given, and what is allowed, then falls back to the documented default rather than storing
what it was handed. Storing it was the real cost. A mistyped placement drew a panel on a side
nobody asked for and, before it was deleted, a mistyped field mode left a field that silently did
nothing, and in both cases nothing anywhere said why, so the failure read as the tool being broken
rather than as a typo one line away.

`align` is published although nothing outside `CanvasPanel` writes it yet, which looks like the
ceremony the design principles reject and is not. It is a documented public option of that
module already, so publishing the set finishes a contract that was half stated, and a watched
key with no named value to offer would report a defect and give the reader nowhere to go.

What keeps it from drifting back is `src/check-dependencies.sh`, which errors on a bare quoted
string assigned to any of those three keys anywhere under `dotfiles`, naming the file, the line,
the option, and the value. The watched list is short and written by hand, because a check that
guessed which options are closed would flag work this rule never meant to reach, and a noisy
check gets ignored, which is worse than none. A future set joins that list when its owner
publishes one and not before. There is deliberately no inventory golden section for any of this,
since a check that fails the run is stronger than a diff somebody has to notice, and the members
themselves are pinned by `test/cases/panel-namedvalues.lua`.

**Clipboard preview.** The clipboard is the third native panel in the pair. Its
manager reserves a preview pane beside the chooser (`layout.previewPaneWidth`), and
the atom polls the highlighted row and fires `onHighlight`, which draws the copied
data into an `hs.canvas` docked in that preview pane frame, no webview. Rendering is
per kind: text and url wrap in a monospace block, image and video show the store's
downscaled preview PNG loaded straight as an `hs.image`, and a file shows its
header plus that image or a note. A text entry that is nothing but a single colour
literal (hex, rgb/rgba, or hsl/hsla) is a special case, it renders the colour's
three canonical forms and a large flat swatch filling the pane instead of the raw
text. Detection is strict, the whole trimmed string must be the colour, so prose
that merely mentions `#fff` stays ordinary text, and a translucent colour is drawn
over a checkerboard so its alpha reads. This lives entirely in the per-kind builder
in `ui.lua`, one consumer, so it is inline there with no new module or injection. Content taller than the pane scrolls with
Hyper+d/u or with a trackpad over the pane, both through one `scrollPreviewBy`,
clamped to the overflow and clipped to the inner box. The trackpad half is not the
clipboard's own, a canvas cannot report a scroll, so the atom watches for one over the
preview pane rect and calls `onScroll` with a distance in points, normalising a wheel
notch against a trackpad's pixels and flipping the sign once so a pane never has an
opinion about direction. See the file search pane, which was where that gap was found. The canvas
pane and the chooser share the palette's colour roles so they read as one surface. Crucially the file storage and the preview sizing are
decoupled from the UI: `manager/store.lua` owns the media lifecycle and
`manager/preview.lua` is a Chain of Responsibility that produces the downscaled
PNGs off the main thread (sips for rasters, pdfs and icns, ffmpeg for video),
knowing nothing about the UI. `ui.lua` only consumes the resulting
`e.prev`/`e.thumb` paths, so swapping the webview for the canvas touched neither.

A frozen file, one small enough to copy rather than only link, lives in its own directory
named for a freshly drawn id, with its original basename kept inside, `filesDir/id/basename`
rather than one flat directory of generated names. The directory is what stops two frozen
copies of the same name from colliding, which is what a flat generated name used to be for,
so moving the id onto the directory frees the basename to stay exactly what was copied. A
current layout copy's basename happens to be exactly what a receiving app names the pasted
file after, but only because `writtenFilePaths` in `monitor.lua` names it from the entry's
own path rather than from this copy, since trusting the copy's own basename was the real
defect an older version of this code carried, a file pasted back out of history losing its
name to a flat layout copy's generated basename, `file-1785616767-83059.jpg` in place of the
screenshot it actually was. An entry frozen before this layout still has its old flat path and
still works forever, every read site follows whatever path is stored rather than assuming a
shape, and `media.release` and `media.enforceBudget` both derive the directory to remove from
the configured `filesDir` rather than from the stored path's own parent, so an old flat entry
is never mistaken for owning a directory and eviction can never be pointed at removing
`filesDir` itself.

A paste out of history always lands under the name the user copied, because `writtenFilePaths`
in `monitor.lua` pairs each file's bytes with the basename of the entry's own path and hands
that pair to `manager/media.lua`'s `resolveForPaste`, the one function that turns it into the
path actually written to the pasteboard, and the cache copy is never consulted for a name, only
for bytes. That holds for every layout and every app. Pasting into a Finder window that already
holds a file of that name gets one thing more, Finder's own same folder numbering, `report
2.txt` then `report 3.txt`, in place of its cross folder prompt, Keep Both, Stop and Replace, a
prompt easy to miss and one that dies unanswered after a few seconds, quietly losing the paste.
That extra step alone needs the destination, so it runs only when `manager/finder-target.lua`,
the one file in the feature that knows Finder or AppleScript exist at all, answers a folder by
asking Finder's own insertion location, while every other app hands `resolveForPaste` no folder
and gets the corrected name with no numbering. Either way a changed name is made real on disk by
staging, a hard link when possible since that costs no space whatever the file's size, and a
copy only for a file within `maxFileSnapshot`, written fresh into its own directory beneath a
staging root kept separate from every frozen copy and every original. A folder is never staged,
since a folder cannot be hard linked and copying one is not worth it, and a file that cannot be
staged any other way is passed through unchanged too, so both fall back to meeting Finder's own
prompt exactly as before rather than something worse. `manager/init.lua` is the only file that
names this concrete adapter, injecting it as an overridable config key so the numbering can be
swapped or turned off without either of the other two files learning that Finder exists.

**Clipboard append and sequential paste.** Two clipboard actions need no list, so they are the
only clipboard keys not on Hyper. They are global Ctrl and Option combos, on C and V, because
they extend the plain copy and paste keys and are pressed mid edit rather than reached through a
leader, the same reasoning that leaves the terminal toggle on a plain combo. Ctrl and Option is
the free corner of the keyboard, since Apple keeps Cmd in every menu shortcut, so a Ctrl and
Option letter is almost never an app command. Cmd and Option was the first choice and is not
usable, Finder puts copy as pathname and move item here there and the design tools put copy and
paste properties there, and an app by app pass through list was rejected as more confusing than
the feature is worth. Being global they sit in no leader's cheat sheet, so their launcher rows
are their only listing, which is why both carry a `description`.

Every step of a walk says what it handed over and not only where it is. A step whose entry the
receiving field refuses is otherwise indistinguishable from a key that did nothing, which is not
hypothetical, a screenshot at position two of history walked into a plain text notes app read
exactly like a dead key and was reported as one. The refusal cannot be detected from here,
because the pasteboard write succeeds and only the app's response is missing, so the message names
the kind instead. A field that stays empty under a message reading `2 of 4, file Screenshot.png`
explains itself.

A step landing on a multi file entry says so as well when part of it has since been deleted, the
same report a user asked for after a file step looked like it silently did nothing. The chooser
already carries this fact as a row badge, Deleted or Linked, from `media.fileBadge`, and the walk
draws on that same rule rather than keeping its own copy of it, so the two can never disagree
about one entry's state. What differs is how each asks. The chooser memoizes the check because
filtering rebuilds every row on every keystroke, while the walk asks fresh at the moment of the
press, since the whole point is the file's state right then rather than a stale answer, so
`fileBadge` takes the existence check as a parameter and knows nothing about either caller's
cache. It only ever has something to add once a step's paste already succeeded. A single vanished
link leaves nothing for the write to put on the pasteboard at all, which the existing `is gone`
failure message already reports, so the gap this closes is the one that message cannot see, a
multi file entry where some elements survive and paste while one has been deleted, which used to
read as an ordinary paste that quietly dropped part of what it carried.

Both live in `manager/session.lua`, the transient session state over the persistent history. They
share a file because they end on the same signal, a genuine copy, and splitting them would
duplicate that wiring. The module still owns no watcher and no timer of its own, and still has no
`start` or `stop`, because most of what ends a run is observable when the next key is pressed and
is read there, the frontmost app and the idle window. One ending is not, a plain Cmd+V, which
changes nothing on the pasteboard and so cannot be read at a press the way the other two are.
`manager/monitor.lua` watches for that one with an event tap, since a tap is the only way to see a
key that writes nothing, and calls `resetSequence` the moment it sees a real one, the same seam a
genuine copy already uses through `onCapture`. That tap is a real cost this module did not carry
before, a global listener sitting in the path of a very common keystroke, so it is built to only
ever observe, reading the event and returning it unchanged, never swallowing, delaying, or
rewriting it. The walk pastes by posting a synthetic Cmd+V of its own through `pasteOp`, and the
tap would otherwise see that keystroke too and mistake it for a user press, resetting every walk
mid burst. `pasteOp` already reasons about exactly that keystroke for its self capture guard, so it
counts itself in and back out across that same window, and the tap stays quiet while the count is
above zero rather than guessing from a timestamp or a suppression delay. The tap lives in
`monitor.lua` rather than in `session.lua` because the monitor already owns every pasteboard and
keyboard concern in this folder, including the guard state the count above reuses, while
`session.lua` would have needed a start and a stop it does not otherwise carry just to host a tap
of its own. The two timers `session.lua` itself still holds drive nothing, one spaces out a queued
press and one releases a claim whose release never arrived. Four decisions are worth knowing.

The append glues onto row 1 only when row 1 is text that arrived by a real copy, and otherwise
starts a new row, so the first press always behaves like a plain copy and only the presses after
it accumulate. A plain copy is what ends an accumulation, so there is no key for that. The real
copy test cannot be replaced by an age test, which is the trap here, because floating an entry to
the front refreshes its recency, so an old snippet just pasted out of the picker looks brand new
and an append would silently rewrite it. Only the capture side can still tell, which is why the
monitor grew one hook, `onCapture`, fired after a genuine copy and nowhere else.

An append is the one thing that changes an entry's content after capture, which two places had
assumed could never happen. `store.replaceText` is the only way it happens, so the dedupe key
recompute that keeps identity honest lives there alone. `ui.entryChanged` repaints the open list.
A search finds the appended words with nothing dropped, since the row names its body afresh on
every keystroke and the shared search keys its lowered copy by the string the append replaced.
Until phase three of the unified search it also dropped a cached lowercased haystack, without
which the words matcher kept missing the words just appended.

Both keys, the append and the sequential walk, are built on the shared insertion primitives that
used to live only here, direct insertion against a paste, the restore guard, the held chord hazard,
the queue against the receiving app's own clock, and how to measure any of it. That trail moved to
`Spoons/Olm.spoon/AGENTS.md`, in its Paste section, once the primitives themselves moved into the
core as `lib/paste.lua`. It stayed duplicated here for a while on purpose, since the original spoon
still embodied it on the other side of the composition root's toggle and a reader landing on this
file needed it to be true there too. The original is retired now, so this file keeps only this one
pointer where that whole trail used to sit, and the full account lives beside the code it describes.

Both actions report what they did, since each changes something invisible, an entry growing
offscreen and a position in a list. The message goes out through an injected `onMessage` and the
root draws it on the shared `CanvasPanel`, following the transient feedback surface rule above.

**Clipboard manage history, deleting by age.** Deleting a slice of history by age is a
second PAGE of the clipboard picker rather than a chooser of its own, which is the decision
worth knowing. The atom already carries the drill down pair, `intercept` to act on a row
without closing and `back` to step out on Backspace, so a page costs no second context, no
second predicate, and no second surface, and every key the clipboard context already binds
stays live while it is open. A separate chooser would have needed a context of its own, and
one plugin gets one context here, since `contextOwners` and the open gate both resolve a
context through its owning plugin's single `surface` declaration. Reusing the page also keeps
the preview pane, which matters more here than anywhere else in this tool, since it lists
what a row would take, newest first, and a count is a promise while that is the evidence for
it. The one cost is a mode inside the picker, so `d`, `a`, and a right click go inert on the
page rather than meaning something different there, and the field's placeholder is what says
the box now takes a duration instead of a search.

Both directions come off one parse, delete what was copied in the last span and delete
everything older than it, because a clipboard genuinely has both intents, wiping what you just
copied and reclaiming what you stopped needing, and the same grammar answers both for the price
of a second row. The rungs an empty field offers are the browser ladder, the recent window, since
that is the one a person reaches for by habit.

A plain number is the same question on the other axis, a count rather than a span, offering the
newest hundred or everything but them, since where the line falls in the list is as natural a
way to say it as where it falls in time. One predicate answers both, taking an entry and its
position, so `store.removeWhere` gained the position rather than the count gaining a deletion
path of its own. It was also the one thing a person could type here that meant nothing, since a
bare number used to be a keep typing hint. That hint still exists for the case it was really
for, a run of digits AFTER a unit, so `4d1` is a span mid keystroke while `100` is a value, and
the count is only ever read off the whole field. The second count row is titled delete rather
than keep although keeping the newest hundred is what it is for, because every row on this page
deletes and one whose title said keep while removing nine hundred entries would be the single
place where reading the title was not enough.

The grammar refuses a year and a month rather than guessing, which is the one wording decision
here that could not be taken back. `m` is minutes, as it is in the keep awake field, so `1mo`
would be the only way to say a month and the two share a prefix, meaning a half typed `1m`
reads as a minute while it is on its way to being a month. History reaches a month or two at the
most and `4w` says that already, so both units are simply refused and the ambiguity never
exists. Units are summed in any order, so `12h4d` and `4d12h` agree and `4d4d` is eight days,
and a trailing number with no unit yet is a keep typing hint rather than an error, the same
three way answer the keep awake field gives.

Counting and deleting share one predicate, built in one place, so the number a person read and
the number that goes cannot come from two readings of the same span. The boundary is still
resolved twice, once when the row is drawn and once when it is chosen, which is inherent to a
window named relative to now, and it is why the message afterwards reports the store's own
count rather than the row's. `store.removeWhere` exists for this, one pass and one write for a
whole slice, where the per row `removeEntry` would have been four hundred list scans and four
hundred json writes on one keypress. The engine still decides nothing about what goes, the
predicate is the caller's, which is what keeps the age policy outside the store rather than
another branch inside it. This is also a different thing from `retention.lua` above it, one
being asked for by hand and the other running automatically after every capture, and the
automatic one still has no age policy in it at all.

The page's own rows, grammar, and wording live in `manager/prune.lua`, which touches no canvas
and hands back a glyph string rather than an image, so it loads and is exercised in plain Lua
with no Hammerspoon at all, which is how the grammar and the slice counting were checked before
anything went live.

**Launcher.** Hyper+Space opens a filterable app switcher and command runner, the built-in one, built over the Chooser atom. It is a coordinator spoon that owns the app scan caches and an `hs.application.watcher`, orders open apps by recency the way Command+Tab does, and follows the picker checklist above. Once something is typed the shared search ranks it like any list, and what a query has been used to pick reaches the engine as a bonus that only orders rows matching equally well. Its decision trail and internals live in `Spoons/Olm.spoon/host/launcher/AGENTS.md`.

Besides its catalog of apps and commands it also shows rows *computed* from what is
typed, supplied by injected query row sources the root composes in order. A source is
any table answering `rows(query)`, so the launcher learns nothing about what any of
them computes, the same shape as its leaf action dispatch but for producing rows
rather than running them. Two ship, `Arithmetic` and `Convert`, and they are two
spoons rather than one calculator precisely because they fail differently, which makes
them the worked example of the dependency policies above. Arithmetic is native Lua and
can never be unavailable. Convert declares its calculator tool required, so when that
tool is absent the root leaves it out of the source list and no conversion row exists
at all, while arithmetic is untouched. Choosing a computed row hands its value to an
injected `copy` action, so the launcher still never learns what a clipboard is. Neither
source is a bound shortcut, so both are exempt from the two discoverability mandates.

A source may also *claim* the query, meaning its rows are the whole list and the catalog is
not shown at all, which is how a typed word hands the launcher over to one tool. An alias
plus a space scopes the list, so `k 2h` reaches the keep awake picker without leaving the
launcher and deleting the space hands the list back. Olm's QueryScope host is the source that
claims, and it names no tool. This root names the concrete scopes, each a thin adapter over
a tool that already answers a rows and a select, so a tool never learns it can be scoped.

Adding one is two edits and there is no third. The `aliases` field goes on that
tool's manifest `defaults`, a person's own words go under `aliases` in `config/keymap.lua`, and its icon is the `defaults.icon` its manifest already declares, and one `scope(name, policy)` line goes in the list
here, where the policy is only where the rows come from, what choosing one does, what
previewing one does, and whether the shared matcher applies. Everything a scope says about
itself is read from that one entry by that helper, and one identity ties it together, the
tool's key in the pure data, which is also what its launcher row descriptor carries and what
the scope is registered under. So the hint on its row, its place in the alias directory, and
the text that enters it all follow from the two edits, and there is nowhere left to state a
title, an icon, or an alias a second time and have the two copies disagree. That identity is
also why the keep awake scope is named `caffeinate` rather than `keepAwake`, since a scope
this root cannot find by the tool's own name is a scope every derived surface has to be told
about separately.

The aliases live in that pure data so the row advertising them and the resolver
answering them read one thing and cannot drift, the same reason a key is data rather than
something each surface knows. The icon is declared once in the tool's manifest as `defaults.icon`
for the same reason, a scoped tool being drawn both on its launcher row and on the rows its scope
produces. Exposing the pair is the one change a scoped tool takes,
`Caffeinate` exports the `rows` and `select` its own chooser was already built from, which
hands out the data rather than inviting a second copy of the parse, so two surfaces cannot
disagree about what a typed value means. Nothing here is a bound shortcut, so the mandates do
not apply, and discoverability is the alias hint on the tool's existing launcher row. The
grammar, why no scope is remembered between keystrokes, and why a claim holds even when nothing
matched, live in `Spoons/Olm.spoon/host/queryscope/AGENTS.md`. Adding the spoon needed a restow, since
`~/.hammerspoon/Spoons` holds one symlink per spoon.

The scopes come in three shapes, which is the useful thing to know before adding one. Some are
the plain shape above, a tool exporting its rows and its select, which is keep awake, VPN,
emoji, browser tabs, and file search. Menu search is an olm plugin configured from the root
now. The alias directory alone is root policy rather than a spoon, so the root is both the
adapter and the thing adapted there. Apps, window
actions and System Settings panes
are neither, they narrow the launcher's own catalog, so they read `Launcher:rowsOfKind(kind)` and
hand a chosen row back through `Launcher:runItem`, which keeps one row builder and one dispatcher
however a row is reached. The window and pane rows in that catalog are contributed by the plugins
that own them, the window rows built by Olm from the window manager's action descriptors and the
panes through System Settings' `provides.launcherRows` and `provides.launcherRun`, so the launcher
routes a chosen one back to its plugin by the owner stamped on its item and names none of them. Those three scope a group of rows rather than one row, so like menu
search they have no row of their own to advertise an alias on, and their manifest defaults
carry a description and an alias and no key because they open nothing. The alias
directory is where they are found instead.

**The alias directory, and the one door back into the launcher.** Every alias that scopes the
launcher is listed in one place, reached by the Aliases launcher row and by `?` and a space, and
choosing a row hands the launcher back with that tool's own word already typed. So a scope with
no row of its own is still discoverable, and a word is learned by being handed it rather than by
being told it.

Three wiring facts about it are worth knowing here. It is a scope like the tools it lists rather
than a second chooser, which is what makes Back ordinary text editing, deleting the space, and
which is why it needs no context block, no predicate, no `choosers` entry, and no bottom bar
of its own. It is this root's policy over `QueryScope:catalog()` rather than something that spoon
offers about itself, so the resolver still names no scope at all including its own, and its
alias sits in its manifest defaults like every other rather than as a constant inside a spoon. And
whichever way the word arrives, it is asked of `QueryScope:queryFor(name)`, so which alias is
canonical and the separator after it stay with the grammar that owns them.

Choosing a directory row seeds the field, by Return, by the insert key or by the mouse, so the
word arrives under the list that is already there and nothing closes. It was a reopen at first,
and it worked while looking broken, a list closing and another opening to deliver two characters.
The Aliases row seeds the field too, with `?` and a space, so opening the directory costs no
reopen either. It is a catalog row of kind special with no owner and no tool, so the registry has
no presentation for it, and `rowIntercept` answers it through the same path a directory row
takes, the root handing `lib/rowintercept.lua` the query the Aliases row stands for. Before that it was not intercepted at all, so the launcher
closed and `special.aliasDirectory` then seeded a field that was already gone. That special
handler stays as the fallback for a click whose row the accessibility tree could not resolve,
which arrives after the chooser has already gone, and it opens the launcher afresh through the
directory scope's own run with the word typed, since the stage it would seed is closed by then.

This is the one list here whose rows hand over a WORD rather than a list, which is the whole point
of it, so it is also the one place seeding is right. A tool row pushes the tool's own presentation onto the stage instead. Both are
under one list becoming another in place, above, along with why confusing them is a defect and not
a preference.

How the aliases read is one closure in the root, `aliasHint`, over one speller, `lib/labels.lua`'s
`aliasLabel`, because both surfaces
state them, the tool's launcher row and the directory's own rows, and phrasing it twice is how
the same tool ends up reading two ways depending on where you met it. The launcher takes the
question rather than the answer, asking per row as it builds, which is what made the hint
impossible to forget on a row after it had already been forgotten on file search. Both are asked
live, so they state the aliases that resolved rather than the ones config requested, which a
collision can make different.

A chord is spelled the same way, by one function, `lib/labels.lua`'s `chordLabel` handed the
shared renderer's glyph helper by the root, since the launcher's own
rows and the bottom bar both have to say the same key for the same tool. They did not,
one writing a plus where the other wrote a space, until this shared speller closed the gap the
same way `aliasHint` and `aliasLabel` already had for the aliases.

File search is the first scope whose alias is punctuation, `/` then a space, which the grammar
already allowed since its only rule is one word with no whitespace. It matched that tool's Hyper
key until the key moved to Hyper and semicolon, and a slash still reads as a path everywhere
else. It is also the first scope over an ASYNCHRONOUS list that is not merely slow to arrive but
stateful, so two things had to be added rather than adapted. Entering the scope needs a session,
which is what makes an empty query answer with the recent list instead of a loading row nothing
ever resolves, and it JOINS one rather than beginning one. Beginning it was the first version and
it was a loop, since a scope is asked for rows on every keystroke and again on every redraw, so a
reset each time cleared the very state the tool uses to recognise a repeat, and each answer
announced a change that caused another ask. The tool's own `AGENTS.md` has the full trail, and the
general lesson is that a scope has no open, so anything a picker does on open has to be expressed
as make sure this exists rather than as start this. And the tool's `onResults` is composed rather
than replaced, so both surfaces are told when rows land and each one's redraw does nothing while
it is off screen. Its rows come from the tool's own row supplier and its choosing from the tool's
own select, so a row cannot say one thing in the picker and another in the launcher, and a use is
recorded once wherever it happens.

It is also the scope that earned `QueryScope` a second verb. Choosing was the only thing a scope
could do to a row, and a file list is the case where a line of text cannot settle which of two
matches you meant, so the preview comes along through an optional `peek` and the alias reaches the
whole reason for the tool. The launcher gates that key on live state, since only a claimed row
from a scope offering a peek has anything to show, and asks the same question before printing it
in the hints. What stays behind in the picker is reveal, copy path and moving up a level, since
those are that tool's Hyper context.

The directory then earned the third, `redirect`, for the opposite reason. Peek exists because a
row cannot say enough about itself, redirect because a row does not want to be taken at all, it
wants to put a word in the field. Both are optional, both route home the same way, and a scope
offering neither is unaffected by either.

A scope may be narrower than the tool it reaches, and browser tabs is the case that works.
Its settings level is a step into a second list, which a scope cannot show, so the scope lists
tabs and the tool stays the way to the switches. Nothing the scope was for is missing. Text case
is the case that failed the same test and was removed after being built, because a scope cannot
read your selection and so cannot preview it, which is the reason to open that tool at all. The
rule is that a scope may be smaller than its tool but not smaller than the reason for the tool,
and an alias reaching a diminished copy of a tool is worse than there being one way in.

A tool whose preview pane IS the reason for the tool cannot be scoped in place, which rules
out the clipboard and Local Servers. The launcher's chooser reserves no preview pane and the
width is fixed when a chooser is built, so a scope always shows the rows without the pane. For
the clipboard that means losing the preview, which is most of what it is, and for Local Servers
the process tree, which is what makes pressing stop safe. Scoping either would mean teaching
the launcher a preview pane a scope can claim, and that is a real change to the atom rather
than another entry in the scope list.

File search has both a pane and a scope, and it is the case that shows the rule is about the
pane's WEIGHT rather than about panes. Its reason is finding a file by name and acting on it,
which the scope does in full, and the pane only helps you decide between two rows that already
matched. So `/ ` lists rows with no pane, exactly as it did before the pane existed, and
nothing the alias was for is missing. The same test the text case scope failed and the browser
tabs scope passed, applied to a pane instead of to a second level.

**ActionsPane.** Hyper and o opens a searchable list of the live chooser's own verbs,
the things a person forgets the chord for, never its navigation, the shared moving,
inserting, closing, and scrolling every context already carries. It is a host spoon like
Launcher and QueryScope, but a decorator rather than a coordinator, installed once at
`Chooser.configure`'s decorate seam so every chooser gains it with no edit to any of the
twelve places one is built and no consumer learning it exists. Opening it swaps a chooser's
own rows for the panel's, built by `rowsFor`, which reads the bindings, gates and labels the
bottom bar's `bottomBarModel` reads, so the two cannot print two different words for the same chord, and choosing a verb restores the
highlight to the row the panel was opened over before running it, so the panel and the chord
act on exactly the same row. Every action is classified first, verb or navigation from a
named set the root's own `actionKinds` maps an action name onto, and a panel row is never
navigation, the panel's own chord included, with two exceptions since the bottom bar landed, the
primary and the secondary, which the panel lists right after Back with their live labels so every
action on the highlighted row is in one list. What it does not yet reach is a list hosted
inside the launcher, whose own verbs are still a chord away rather than in this list. The
decision trail and internals live in `Spoons/Olm.spoon/host/actionspane/AGENTS.md`.

**Emoji.** Hyper+J opens the Emoji & Symbol Picker. Emoji is a facade over interchangeable backends, the same shape as Chooser, so the root names which one the key opens in a priority ordered list by reference and the first available wins. Three backends ship, the built in picker over the Chooser atom, the macos Character Viewer triggered by Ctrl Cmd Space, and a custom backend that runs an injected callback so an external picker reached by a URL scheme or a trigger becomes a backend with no file of its own. The default is the built in picker, which owns one vendored dataset fetched once by its `regenerate.sh` and committed as `data.lua`, merging the GitHub gemoji set with a safe slice of native Unicode symbols from the official Character Database, currency and arrows and math and the Mac modifier keys and more, so a query by name, shortcode, tag, or category finds a glyph without its exact Unicode name. That artifact is a Lua table rather than json because `hs.json.decode` is quadratic in the number of objects in an array, three seconds for that set against six milliseconds through `loadfile`, and a spoon that loads a dataset in `configure` pays it on every reload rather than once. It is worth knowing beyond this spoon, since any file holding thousands of objects meets the same cliff, and `ClipboardHistory` still spends about 176 ms of every reload decoding its history for exactly this reason. Every matching emoji ranks above every matching symbol, so a query lists the emoji first and the plainer glyphs below. A pick is inserted into the focused field through an injected `onInsert`, so the backend never learns the effect, and it follows the picker checklist above. The root wires `onInsert` to the clipboard manager's `pasteText`, which pastes the glyph rather than typing it, because a synthesized keystroke mangles an astral glyph like an emoji in a terminal and in some native apps while a paste carries the real bytes everywhere, and `pasteText` snapshots the clipboard and restores it after so the paste stays invisible. It degrades to typing when the clipboard manager is absent. The provider strategy, the decision trail and internals, the safe symbol selection, the render based tofu filter, and the icon memory behavior, live in `Spoons/Olm.spoon/plugins/emoji/AGENTS.md`.

**TextCase.** Recases the current selection in place, opened from the launcher only with no
dedicated key. It is a picker over the Chooser atom that owns its own transform catalog, so
it is a lean spoon rather than inline wiring, the same reasoning as Emoji. It follows the
picker checklist, its `textCase` context giving it the shared j, k, i navigation with x to
close, and it reads the selection and lists every case with the selection previewed in each,
pasting the chosen one over the selection. The cross-spoon seam is that it names no
clipboard: the two mechanisms it needs, reading the selection and writing the result in
place, are injected from the root and backed by the ClipboardHistory manager, `read` by a
new `copySelection` and `apply` by `pasteText`, because that is where the pasteboard
snapshot and restore and the self-capture guard already live, so both leave the clipboard
and its history untouched. `copySelection` is the read-side mirror of `pasteText`, added
alongside it in the manager. The launcher special action fires deferred after focus returns
to the source app, so the selection is intact when the read runs. It degrades to a typed
paste with no read when the clipboard manager is absent, the same graceful fallback the
emoji insert takes. The decision trail and internals live in `Spoons/Olm.spoon/plugins/textcase/AGENTS.md`.

**BrowserTabs.** Hyper+W lists every open tab across the browsers that are switched on,
ordered most recently looked at first, each row carrying its browser's application icon, and
opening one selects that tab and raises its browser. The last row is a Settings door leading to
a level where each browser is switched on or off and shows whether it is installed, open, and
allowed to be scripted. It follows the picker checklist, its `browserTabs` context giving it the
shared j, k, x navigation with i bound to the tool's own in-place `enter` rather than
`insertSelected`, the same as DisplayProfiles, since it is a menu and a drill into settings must
not close and re-show.

The wiring choice that matters is where the browsers are named. The spoon exposes its backends
as `spoon.BrowserTabs.providers` and the root names the concrete two and their order, the
Emoji precedent, so adding a browser is a line in that block plus a file in the spoon's
`providers/`. `providers.chromium` is a factory taking a name and a bundle id, because Chrome,
Brave, Edge, Vivaldi and Opera all share one AppleScript dictionary, so which application is a
parameter the root supplies, and Safari has its own dictionary and owns its bundle id. Arc was a
third until 2026-11-16, when Milos had it removed. The plugin's `enabled` default is Safari and
Chrome, and a browser that is not installed is never running, so it is never scripted and raises
no prompt. A person switches each on or off with the Browsers action in the list's actions pane,
which replaced a settings row and its page on the same day. Those choices persist in `hs.settings` rather than a git tracked file, since they are per machine
preference, matching the overlay display policy rather than the DisplayProfiles store.

Three cross-cutting facts worth knowing here. A browser that is switched off or not running is
never scripted at all, so it costs no Apple Events and raises no permission prompt. Nothing
watches the browsers, so the list is ordered by what you have opened through the tool and by
nothing that happens in a browser, which is what stops it rearranging itself between one open and
the next. And the tab list searches through the shared engine like every list since phase three
of the unified search, each tab row declaring its title, its host and address as names and its
browser as a keyword, with its recency as a bonus that only orders equally good matches, while
the rows explaining an empty list are pinned. Everything else, what a query is matched against
and why the browser name is a keyword, why the order stopped
being observed and what that cost, why the last tab you opened leads and what was tried on top of
that before it was taken back out, why a window is placed by its id and never by its index, why tab
identity is the bundle id plus the URL and what that costs when a page navigates, why the
permission probe is a Swift helper, and why Firefox is absent, lives
in `Spoons/Olm.spoon/plugins/browsertabs/AGENTS.md`. Adding it needed a restow, since `~/.hammerspoon/Spoons`
holds one symlink per spoon.

`BrowserTabs:explainOrder(n, cb)` prints the top rows with the rank the memory gave each one, for
settling an argument about the order against the machine rather than against the code.

**Processes.** Finds the development servers you left running and stops them, opened from
the launcher only with no dedicated key. Its launcher row reads Local Servers rather than
Processes, because the list is local port holders, containers and portless watchers and
never the whole process table, and the old label promised a system monitor this is not.
The spoon keeps its own name, since that one is an internal identifier nobody reads. The
words the title dropped live on the row's hidden `keywords`, so typing process still finds
it. It follows the Capture layout, an engine over
interchangeable discovery sources, and the DisplayProfiles shape of a spoon whose surface is
its own `chooser.lua` beside the engine, so it is configured twice like DisplayProfiles is.
The spoon's own root reads the pure data in `config/processes.lua` and hands each source the
slice it needs, staying the one place that names both the concrete sources and their order,
and the main root injects only the view deps every chooser receives. It follows the picker
checklist, its `processes` context giving it the shared j, k, i navigation with x to close
plus three actions only it answers, a force stop, a rescan and a sort by load, routed through `routeNav` so
they are no ops on any other surface rather than naming this one directly the way the
clipboard-only append and delete do. It searches through the shared engine since phase three
of the unified search, where it once overrode the matcher to `words`. A row's title carries its
ports, its keywords carry the command, the project folder, the container and the runtime, never
a live figure, and the group order only orders rows that match equally well. Adding it needed
a restow, since `~/.hammerspoon/Spoons` holds one symlink per spoon. The source contract,
the port claim rule that collapses the docker proxy listeners into named containers, the
group signalling and its guards, and three hs.task and lsof facts that will bite anyone who
touches the shellouts, live in `Spoons/Olm.spoon/plugins/processes/AGENTS.md`.

**DockAutoHide.** A launcher row named Dock that is a doorway rather than a toggle, opened
from the launcher only with no dedicated key, stepping into a page of two rows, one for the
Dock's own auto hide setting and one for its show delay, covering the Dock alone since
StageManager, which was meant to be its partner, was removed from the config entirely
before this plugin was written. Choosing either row flips it in place, the chooser stays
open, and the row's own wording changes because it was rebuilt fresh rather than patched, a
QueryScope page like any other. The hiding row reads Turn Dock Hiding On while hiding is off
and Turn Dock Hiding Off while hiding is on, and the delay row reads Make the Dock Instant or
Restore the Default Dock Delay, so both always name the action choosing them is about to
take rather than the state the Dock happens to be in. Restoring the default deletes the
delay key rather than writing a number, since an absent key is the genuine default state on
a machine where it has already been overridden. Hiding is felt at once through a System
Events push, and a delay change is invisible until the Dock re reads its preferences, so a
delay change restarts the Dock through `killall` and hiding never does, an empirical
difference rather than an inconsistency. Every tool it shells out to, `defaults`,
`osascript`, and `killall`, is resolved through the shared dependency door rather than being
named in this file or probed for. The decision trail and both findings live in
`Spoons/Olm.spoon/plugins/dockautohide/AGENTS.md`.

**FileSearch.** Hyper+; finds a file by name and does something with it, opening,
revealing, browsing into, or copying the path of whatever is highlighted. It sat on Hyper+/
until 2026-10-23, when it was measured that macOS takes Hyper and slash before any event tap
on a machine where Hyper is the four real modifiers, see `decisions/olm-chooser-keys.md`.
Activity Monitor moved to Hyper+\ once to free the slash, the two then reading as a pair, one
for what the machine is doing and one for what is on it. It follows the Capture layout, an engine over
interchangeable search sources, and the DisplayProfiles shape of a spoon whose surface is
its own `chooser.lua` beside the engine, so it is configured twice. It follows the picker
checklist, its `fileSearch` context giving it the shared j, k, i navigation with x to close
plus four actions only it answers, browse into a folder, reveal in Finder, open the
containing folder, and copy the path, routed through `routeNav` so they are no ops on any
other surface. It also answers the two `scrollPreview` actions the clipboard already used,
which is what made them worth routing rather than naming at one surface.

Its subtitle is fitted to the row rather than left to be cut, and it is the first consumer of the
atom's `textBudget` and `textWidth` above. It is elided at component boundaries, keeping two head
components and as much of the tail as fits, so a long path reads
`~/Development/…/.hammerspoon/Spoons`. The head is two rather than one because one is nearly always
a bare tilde, which spends a separator to say what you already knew, while the folder under it
names the domain. The row carried two labelled ages until measuring
put a number on them, 57 percent of the line, at which point both were dropped and the room went to
the path, which is the only field that tells four files of one name apart. Both are still in the
pane for the row under the cursor. Why whole components rather than squeezing each to a letter, why
the free `truncateMiddle` was wrong here, and the longer version of the ages decision, are in the
spoon's own file.

How it shows the highlighted file is a Strategy this root chooses, `PreviewProvider.SidePanel` or
`PreviewProvider.QuickLook`, named by reference so no provider string appears at any call site.
The chosen one leads a chain with the side panel behind it, first available wins, the same shape
the emoji backends use. The contract carries WHEN as well as how, because a canvas already on
screen can follow the highlight for nothing while a window would have to relaunch on every arrow
key, so the providers differ in their trigger and the surface reads one field to decide whether to
run a highlight poll and which keys mean anything. That is also why the choice is made near the
top of this file rather than at the configure call, since the bindings depend on it. Quick Look
opens a real native panel, built by a small Swift helper beside the viewer on the Eyedropper
precedent, because `qlmanage -p` opens no window on this macOS and Hammerspoon binds nothing for
it. The panel is nonactivating and sits at the pop up menu level so the chooser under it keeps
focus and stays visible, which is the whole reason it can be a preview of a list rather than a
replacement for it.

The side panel reserves a preview pane and describes the row in it, the name, the location, the
kind, the size, both dates and when you last reached for it, then a folder's newest entries, a
file's head, or a rendered picture of anything Quick Look can draw. The row subtitle deliberately
carries no size, because reading one costs a call per row and a page is two hundred rows, while
the pane describes one row and gets every fact from a single stat. What the pane shows is a Chain
of Responsibility over describers where declining passes the row along, and the pictures behind it
are a second chain of generators where only Quick Look caches. It exists only because the root
grants the shared preview pane, `lib/previewpane.lua`, for the manifest's `previewPane = true`, and without
that grant it reports itself unavailable and the chain moves on.

Two wiring choices are the ones worth knowing here. It ranks through the shared search like
every list since phase three of the unified search on 2026-10-17. Its query is structured, so
the presentation and the scope declare `searchText`, which answers the free text the engine
parses out of the sigils, the types and the scope, and `rowLimit` 200. The sources still fetch by
the whole parse and the engine still decides when a round trip is needed, but it hands every held
row over unranked, and narrowing between round trips is the shared search ranking those rows by
the longer text. A file row filters on its name and carries how much you use it as a bonus, and
every status, help and up row is pinned. Until then it opted the atom out with `matcher = false`
and had the root's `words` matcher injected into the engine, which narrowed the held rows over
their full paths and ordered a search by its own score, the one list where matching applied a
layer further down than anywhere else. And it is the first consumer of the shared row icon memo,
a closure in the root beside the other view deps, keyed by extension rather than by path and
dropped when the chooser closes.

It is also the one tool here that accumulates state about the person using it, a decayed
count of the paths you act on, which floats what you use to the top of the list you land on
and breaks ties between equally good matches when you have typed something. That store is
per machine behaviour rather than configuration, so it lives in `hs.settings` like the
overlay display choice and the browser toggles rather than in a git tracked file like the
display profiles, and it is named in the spoon's own root. It must stay out of
`~/.hammerspoon` whatever else changes, since it is written on every action and that tree is
watched, so a store inside it would reload the config every time you opened a file. Why the
score is applied two different ways, and why macOS's own last used date could not be used
instead, are in the spoon's `AGENTS.md`. That memo is a closure and not a spoon because
it has no lifecycle, and it holds in memory handles rather than files because NSWorkspace
already caches them, so there is deliberately no cache directory to configure. The
clipboard has its own equivalent today and is the obvious second consumer, left alone until
this one has been used in anger.

Its own `config/filesearch.lua` holds the pure data, the type registry that decides what a
dot attached token means, the directory aliases, the prune list, the pane's read caps and
cache location, and the caps and timings.
The grammar, the source ordering and the two measurements behind it, why one round trip per
search rather than per keystroke is the whole performance story, why there is deliberately
no result cache, and four Spotlight predicate facts that will bite anyone who touches the
queries, all live in `Spoons/Olm.spoon/plugins/filesearch/AGENTS.md`. Adding it needed a restow, since
`~/.hammerspoon/Spoons` holds one symlink per spoon.

**Eyedropper.** A screen colour sampler on Hyper+1, on the native macOS
eyedropper. It is deliberately not a chooser, so the picker checklist above does
not apply. It is a lone mechanism like lock and sleep in that it needs no Hyper
context, predicate, or `choosers` entry, but unlike them it is a registered tool,
`colorPicker`, so its base Hyper binding is wired through the tool registry's
`shortcuts()` rather than through `bindHyper`, which still binds only lock and
sleep, phase seven's fifth packet. It is surfaced as the color picker launcher row
through the same special action dispatcher every registered tool's row goes
through. A pick shows Apple's own `NSColorSampler` loupe, the same smooth
magnifier the system colour pickers use, and a click copies the sampled pixel's
hex to the clipboard with a short alert. Escape cancels.

Hammerspoon has no binding for `NSColorSampler`, so the sampler lives in a tiny
Swift helper, `sampler.swift` beside the spoon, that shows it and prints the
picked hex. The spoon compiles that helper once with `swiftc` into a cached
binary and runs it per pick through `hs.task`, so there is no per frame screen
snapshot and no custom loupe, the magnifier is the real native one and there is
no lag. The cached binary lives under the storage lib's cache root, deliberately outside the
watched `~/.hammerspoon` tree so compiling it never triggers a config reload, and
it is rebuilt only when the Swift source is newer than the binary. `init` warms
that build in the background so the first pick stays instant. The spoon exposes a
small contract, `pick` to start and `isActive` to query, plus an optional injected
`onPick(hex)` callback for a consumer that wants the value beyond the clipboard.
Adding it needed a restow, since `~/.hammerspoon/Spoons` holds one symlink per
spoon. `swiftc` ships with the Xcode command line tools, already a prerequisite of
this dev environment.
