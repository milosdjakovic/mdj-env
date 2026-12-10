# AGENTS.md

This file records the decisions and measured findings behind olm's core libs, the shared
mechanisms under `lib/` that a plugin receives through its own `configure` and never reaches
for itself. One section per lib, holding what a future reader would otherwise have to
rediscover by measuring. The authoring rules live in `docs/PLUGIN-AUTHORING.md`, the field
reference in `docs/PLUGIN-CONTRACT.md`, and the workflow for building or changing a plugin in
the repository's `olm-plugin` skill.

## The migration to Olm.app, where it is planned and tracked

Olm is moving out of Hammerspoon into Olm.app, a native app of its own. The goal, the stages, the
rules every step follows, how it is tested, and the Progress list with its Next line are all in
`docs/PLAN-STANDALONE.md`, the one place progress is kept. Any session on this work starts by reading
its Progress section and its Next line, on a handoff and whenever Milos asks where things stand. What
was decided, rejected and corrected along the way is `decisions/olm-standalone.md` at the repository
root, and each step's design note is a `docs/DESIGN-APP-*.md` beside the plan.

Olm's config is the TOML in `~/.config/olm`, from the `dotfiles/olm` package, so `keymap.toml`,
`plugins.toml`, `settings.toml` and every other file named here for a setting is a file there.
`dotfiles/olm/AGENTS.md` has the format.

## Names, one word per part a person sees

These are the words for what a person sees, settled by Milos on 2026-11-02, replacing the first
set of 2026-10-29. Use them in conversation, in docs, in comments, in commit messages and in code,
and never a synonym. Every part has two kinds of name, what it is on screen, a component, and what
it means, a concept, and the two are never used for each other. `decisions/olm-names.md` has the
old words and why each was dropped, and the dry gate refuses the old words in every Lua, Swift and
Markdown file of the spoon, `test/drygate-names.lua`.

Components, what a person sees.

| Component | What it is | In code |
|---|---|---|
| **chooser** | the whole window, one shape of glass holding everything below | `chooser` |
| **input field** | where a person types, at the top, a search or a typed value alike, and the actions pane's own at its foot, its search | `field` |
| **list** | the rows under the input field, and the rows inside the info pane and the actions pane | `list` |
| **row** | one line of any list, in the chooser, the info pane or the actions pane | `row` |
| **selected row** | the row under the cursor | `selected`, `highlighted` |
| **preview pane** | the chooser's right side, beside the list, when a list declares one | `previewPane` |
| **bottom bar** | the strip floating at the bottom of the chooser over the list and the preview pane, one bar with a **left side** and a **right side** | `bottomBar` |
| **bar item** | one thing in the bottom bar, a key cap and a label, side by side rather than stacked like rows | `item` in the bar's files |
| **info pane** | the floating pane the left side opens, a list of shortcuts | `infoPane` |
| **actions pane** | the floating pane the right side opens, a list of actions | `actionsPane` |
| **floating pane** | either of those two, where a rule holds for both | `floatingPane` |
| **Quick Look pane** | the glass pane over the chooser showing a file's content, its name and an open button on its top line, following the selected row | `quickLook` |
| **cheat sheet** | what holding a leader shows, the Hyper cheat sheet and the Meta cheat sheet | `cheatsheet` |
| **toast** | a short message, the colour, message and report toasts | `toast` |

Concepts, what a part means.

| Concept | Meaning | Where it is seen |
|---|---|---|
| **action** | something done to the selected row, Open, Copy, Reveal | each row of the actions pane, the Open bar item |
| **shortcut** | a key and what it does | each row of the info pane, the key cap on every bar item |

So a bar item is never an action or a shortcut itself. It shows a shortcut and does one of two
things, runs an action or opens a floating pane. The right side holds the Open bar item, which runs
the main action, and the Actions bar item, which opens the actions pane. The left side holds the
Info bar item, which opens the info pane.

`CanvasPanel` in `lib/panel.lua` is the mechanism under the toasts and the cheat sheets, and the
swift chooser's `Panel.swift` is its window, so neither is a component and the word panel names no
part a person sees. The **outer padding** and the **inner padding** are the two spacing values,
`spacing.outer` and `spacing.inner` in `settings.toml`, see Corners in
`docs/DESIGN-UI-KIT.md`.

## Olm Settings, one set of parts

Before changing any page of the Olm Settings window, read Parts in `docs/DESIGN-APP-SETTINGS.md`.
Every page is built from the parts in `app/Sources/OlmSettings/Components.swift`: undo, the gear,
Back and the page header. A row's right group is undo, gear, control in that order. A row's details
open as a page in the window with Back at its top left, never a sheet. What is set is drawn in the
accent. A need the parts do not meet adds a part there and a rule to that list, never a one off,
stated by Milos on 2026-11-24.

## Goldens, refreshed in the commit that moves them

The goldens under `test/` record every bound chord, the launcher's catalog and each cheat sheet,
and `test/goldens.sh` compares all of them offline in a couple of seconds. They drift the moment
a commit changes a manifest's keys, a launcher row or a description without running it, and
`keys.golden` stayed stale across three commits in October 2026 that way, each one leaving the
next a diff it had not caused. So the dry gate runs them last and fails on any that is stale.

A change that moves what a golden records refreshes it in the same commit, with
`test/goldens.sh --update`, and every changed line is read in `git diff` before it is committed,
since a golden written unread proves nothing. Never refresh with the live `keys.sh --update` or
`views.sh --update`. The first adds the raw hotkey lines only the live probe sees, and both read
whatever config was last loaded, which before a reload is the old one.

`keys.golden` is checked twice, against the keymap projection and against what the binder bound,
and the two must agree line for line. When they disagree no golden can satisfy both, so the
update refuses to write. That is the read model in `lib/keymap.lua` and the binder drifting
apart, and it is fixed there, never by patching the golden by hand.
`decisions/olm-keymap.md` has the case that taught it.

## Paste, the insertion primitives

`lib/paste.lua` is the shared insertion engine, carved out of the insertion half of
`ClipboardHistory.spoon/manager/monitor.lua` in phase three of the build plan. Everything below
was measured rather than reasoned about, most of it while chasing a fault that turned out to be
somewhere other than where it looked, so it travels with the code it describes. The clipboard
features these primitives enabled, the append accumulator and the sequential paste walk, are not
described here. Their trail stays in the module level `AGENTS.md` beside the rest of the
clipboard, and this section is only the properties of the primitives underneath them.

The two names below that are not in this file are `session.lua` and `ui.lua`, both in the
clipboard plugin at `Olm.spoon/plugins/clipboard/manager/`, which are the callers most of these
findings were measured through.

**Direct insertion against a paste.** A walk through a list does not paste text at all, it hands
it straight to the focused field through `insertText`, which sets `AXSelectedText` on the focused
accessibility element. That lands three to fourteen milliseconds after the press, measured, and
involves neither the pasteboard nor the keyboard, so there is nothing to serialise on, nothing to
put back, and nothing to wait out, and taps land as fast as they come. A paste can never be that,
and not because of anything on our side. The unavoidable cost in a paste is the receiving app
reading the pasteboard, its work on its own clock, and until it has nothing may write there
again. Anything that is not text, and any field that refuses `AXSelectedText`, falls back to a
real paste and pays that cost, because there is no other way in for those.

**What a fallback paste asks for.** It reorders nothing, so a caller stepping through a list
reads that list without rewriting the order it is reading. That used to be a `reorder` option on
the paste itself and is now simply something the caller does or does not do afterwards, since
what a paste means for the list it came out of was never the engine's business. It puts the
clipboard back once the burst is over, so however far it has gone a plain paste still means what
it meant before. It restores to one snapshot taken when the walk began rather than one per step,
since a per step snapshot would capture the previous step's own content. Steps also serialise on
a settle callback, because two overlapping pastes would have the first one's restore land on top
of the second one's content.

**One primitive underneath all of it.** Every paste path funnels through `pasteOp`, with
restoring and the settle callback passed in as options rather than baked in, which is what let
the walk reuse the proven path instead of growing a second one. `pasteText` is a synthetic op
through that same primitive.

**The restore guard.** Every restore in this file, the one right after a plain paste, the one
that waits out a quiet window, and the one wrapped around a selection read by Cmd+C, answers to
one guard, `pasteboardStillOurs`, rather than to changeCount alone. An unmoved count still means
nothing has touched the pasteboard since the write, and the restore is plainly safe on that
alone, exactly as it always was. A moved count used to be read as proof on its own that a real
copy had claimed the pasteboard, and that reading is naive, because the very case `selfSigs`
already exists for, a receiving app rewriting the pasteboard with the same content when it takes
our paste, moves the count a second time while carrying nothing new. So a moved count now falls
through to content instead of ending the question there, asking whether what sits on the
pasteboard right now still is the thing the recorded signature describes, rather than only
whether the count changed. That signature travels out of `writeEntry` alongside the boolean that
says whether anything was written, since the restore that fires later is what needs it, and a
value returned only for the caller that asks for it costs nothing to every caller that already
ignored it. Getting the question wrong in one direction abandons a restore that was never
actually at risk and leaves our own pasted text sitting on the user's clipboard, which is the
very thing the restore exists to prevent. Getting it wrong the other way is worse, since writing
the old clipboard over a genuine copy does not merely misfile it, it destroys it outright, and
the user loses something they just copied with nothing left to recover. That asymmetry is why the
ambiguous case is resolved by content rather than by a guess. A write with no signature, an
image, has no second opinion available and still answers to the count alone exactly as it always
did. When a restore is abandoned the recorded count is deliberately left alone, so a poll on a
capture side sees the new content as a change and captures it as the fresh entry it really is,
rather than the restore hiding it the way a successful restore hides its own write. The signature
is read back narrowly, the same way it was written, rather than through a full capture reader
chain, since the only question a restore ever asks is whether this one write, or its echo, is
still there, never what kind of thing arrived instead. The same guard covers all three restores
named above, and the quiet window one waits the longest, so it is the likeliest place a genuine
copy actually lands before a restore would otherwise overwrite it.

**A synthetic stroke against a held chord.** Both clipboard keys that use these primitives post
their synthetic stroke while the chord that asked for it is still physically held, which is a
hazard none of the earlier keystroke paths faced, since every one of them fires either after a
chooser closed or from Hyper, and Hyper is Caps Lock through ChordKey so it holds nothing down.
The append failed on every press with nothing selected, while the identical read through
TextCase, on Hyper, worked every time, which made the held modifiers look certain. They were not,
and the wrong turn cost more than the fix, so the measurements are recorded here.

A posted stroke does not carry the held modifiers. An event tap sees exactly the modifiers asked
for, held keys and all, and a real app copies and pastes happily with a chord asserted, and a probe
that pasted through three delivery mechanisms during a genuine physical hold had all three arrive,
including the plain `keyStroke`. So nothing waits for a release, and neither key needs one.

That does not mean a synthetic stroke against a held chord cannot be relied on, only that a delay
cannot make it reliable. The walk sent one Cmd+V per step into Antinote, with the log showing every
write, every stroke and `held=alt+ctrl` each time, and not one of them pasted anything through
`keyStroke`. The app was not being asked too early, it was refusing a stroke posted to the system
while the chord asking for it was still held. What answers that is where the stroke lands rather
than when. A probe posting the same stroke straight to the frontmost application, built with
`hs.eventtap.event.newKeyEvent` in place of `keyStroke`, pasted consistently in that same terminal
at every speed tried, with the same keys held every time, after the identical stroke through
`keyStroke` had been refused on every attempt. `lib/paste.lua` posts there now, reaching for the
frontmost application at the moment of the stroke and keeping `keyStroke` only as the fallback for
the one case where there is no frontmost application to post to. So a physically held chord no
longer needs its keys lifted for either key to land, and the Cmd+C that reads a selection gets the
same correction through the same funnel with no separate work.

**The beat before a stroke.** What does interfere is posting the stroke in the same instant the
key that asked for it is still being delivered, and that alone was the bug. The paste path always
waited `pasteDelay` before its Cmd+V and never showed the fault, the read path posted its Cmd+C
immediately and always did. `copyDelay` in `lib/paste.lua` is that missing beat. The failure is
invisible from inside, the pasteboard write succeeds and only the app's response is missing, so a
read that times out logs the frontmost app and the modifiers held, because nothing selected and
the app ignored us are otherwise the same event.

Two other attempted fixes were removed and are worth not repeating. Clearing the held modifiers by
posting key events on their keycodes does nothing at all, since the modifier state is derived from
`flagsChanged` events alone. Clearing it properly with a hand built `flagsChanged` event does move
the state but cannot be timed, because the app processes the stroke well after the restore has
already run.

**The queue and the receiving app's clock.** Presses that land inside an unsettled paste are
queued rather than dropped, capped at a handful. A paste takes about a quarter of a second to
settle and tapping faster than that is ordinary, so dropping was what made a fast burst look like
it pasted only part of what was asked for. They still never overlap, since two pastes in flight
would have the first one's restore land on top of the second one's content, and a walk that ends
discards whatever was queued for it. The queue itself is the caller's, in the clipboard's
`session.lua`, since a queue belongs to whatever is being walked.

Queueing them exposed the constraint the drops had been hiding, and it is the receiving app's
clock, not ours. The gap between our Cmd+V and the next write of any kind is all the time that app
has to read what we pasted, and an app slower than that reads whatever replaced it, so it pastes
the wrong entry or nothing. Draining a queued press the instant a paste settled left only the
settle delay, and a burst went back to delivering part of itself, which is the same symptom the
drops caused and a different cause. `sequenceDrainDelay` is the gap, one number, and the restore at
the end of a burst waits a hair longer than it so a step already queued wins the tie and cancels
it, which is also what leaves a burst with one restore instead of one between every pair. Both
sides of that pair come from the one number, which lives in the clipboard's `session.lua` because
the caller is what knows the cadence. That number is passed in as `restoreWhenQuiet` rather than
found here, and this file deliberately holds no default for it. The behaviour is a property of
these primitives, which is why the paragraph is in this file, while the value is a property of the
caller pressing the key, which is why it is not.

All of that applies only to an image or a file, since text no longer goes through the
pasteboard. It stays because those still do, and because it is the general shape of the problem.
Half a second an entry is what a paste costs and it reads as sluggish, which is the other half of
why text does not use one.

**Measuring it.** None of this is visible from inside, the write always succeeds and only the
app's response is missing, so raising the log level makes the engine and its callers print one
timeline with millisecond stamps, the press, the queue depth, each write, each Cmd+V, each settle
and the restore. Every trace line here carries the same hundred second clock the clipboard's own
modules use, which is what lets three files read as a single timeline. From the clipboard,
`spoon.ClipboardHistory.manager.setLogLevel("debug")` raises this engine's logger along with its
own two, since the engine is where the write and the keystroke and the restore actually happen
and a timeline missing it would be missing the middle. Every theory about these keys that was
argued rather than measured turned out wrong, so measure. The same switch shows a paste of ours
mistaken for a copy, which would end a walk for no visible reason, since the clipboard's
`noteCapture` logs every capture it is told about.

**Two hazards from probing this live.** A synchronous AppleScript from Hammerspoon to an app that
is launching or activating can deadlock, TextEdit waiting on the main thread we are blocking,
which freezes every hotkey in the config until the AppleEvent times out, and killing the app only
makes the pending event relaunch it into the same deadlock. Drive a paste into an `hs.chooser`
query field instead, a real focused text field inside our own process whose contents can be read
back. And check the screen is unlocked before measuring delivery, since a locked screen leaves
`loginwindow` frontmost and every paste goes there, which looks exactly like a paste that did not
land.

## Registry, the tool dispatch

`lib/registry.lua` is the keyed store behind every launcher row, alias, chord, and open
predicate, one descriptor per tool, Strategy with the strategy chosen at runtime by a string.
The store itself reads no configuration and names no tool. A descriptor is built from each
plugin's manifest by `lib/registrar.lua` and registered exactly once, from inside
`lib/wire.lua` at the register stage of the pipeline, after every plugin's wiring has run, so
the module a descriptor is checked against is the real finished one. No hand written
registration call exists anywhere, and adding a tool costs a manifest, never an edit to a
composition root. `docs/PLUGIN-CONTRACT.md` is the field by field truth for what a descriptor
may carry.

Three decisions from the original build still govern the lib and are worth keeping here.

**Refusing rather than raising.** One bad descriptor must not empty the launcher, so every
malformed field is refused with one console line naming the tool and the reason, and the whole
registration is dropped. The plugin loses its row, its key, and its list rather than getting a
silently wrong one, and the rest of the config keeps working.

**The equality version check.** `apiVersion` is compared for equality, not for at least,
because the contract has changed meaning without changing shape before. A tool built against a
different contract is refused loudly rather than run on luck. The registrar stamps the core's
own value onto every descriptor it builds, so this check cannot fail for a manifest built
plugin and guards a descriptor assembled anywhere else. The check that does stop a manifest
plugin runs earlier, in `lib/plugins.lua` as the manifests are read, against the `apiVersion`
each manifest declares, and both compare against the spoon's own `obj.apiVersion`, the one copy
of the number. `decisions/olm-manifest-header.md` at the repository root has why.

**Identity stays off the descriptor.** The keys, the leader each role lands on, whether a plugin
is switched off, and the alias words live above this spoon in the config tree, `keymap.toml`
for every key and alias and `plugins.toml` for a plugin's data and its switch under
`.hammerspoon`, or in the plugins Olm Settings switched off, never on the descriptor, so a tool knows what it does and the person's config knows how it is reached.
That split is why a rebind, a rename, or switching a plugin off never touches a plugin. Switching
off is one switch, `lib/pluginswitch.lua`, and the registry activates every tool that registered.

An earlier version of this section was the phase by phase build log of the registry before the
manifest pipeline existed, hand written registration calls, a hand kept predicate list, and a
launcher whose row order was a list of add calls. That architecture is gone, replaced by the
registrar and the wiring pipeline, and the log remains readable in this file's git history.

## Leader, one adapter per leader in use

`lib/leader.lua` is the one leader adapter since phase 3 of the keymap plan, replacing
`lib/hyperkey.lua` and `lib/windowleader.lua`, which were near copies differing in policy. The
root builds one instance per entry of one leaders table, `SHIPPED_LEADERS` in `root/compose.lua`
with the person's `leaders` section of `keymap.toml` laid over it, keeps those some bound row
of the keymap uses, HYPER and META on
this machine, plus one plain leader for a keymap row with no leader, and loops over them naming
none. Which held leaders are in use is `lib/keymap.lua`'s `leadersInUse`, every leader a bound
global row or a list key sits on, and the remap, the engines the binder reaches, the sheets and
the leaders hosting list keys all read that one answer, so a chord on `super` claims Right Command and
moving every window default off META frees Right Option. An entry stating `mods` is
the modifier trigger handed that set as its base, with the policy its entry states and no tap, and
an entry stating `key` is the held trigger. The reader in `lib/keymap.lua` tells the two apart by the
field, refuses both or neither, lays a person's entry over the shipped one of the same name in two
halves, the trigger fields replacing together and the behaviour fields merging one by one, and
reserves no name. A bare list is read as `mods` with a routine note. A shipped name may change
kind, so `hyper = { mods = { "shift", "ctrl", "alt", "cmd" } }` makes Hyper a modifier leader, the
Karabiner form. It then leaves the held allocation, so Caps Lock is not remapped, and keeps its
shipped `ranked`, `sheet` and `sheetLayout`. A role and the list role may land on any leader, held
or modifier. Every leader's identity is its name upper cased inside the root, `HYPER`, whichever
kind it is, which is what the roles, the remap record and the sheet heading spell, while a chord
spells it lowercase. One scheme for both kinds is what keeps a role naming the same leader when
Hyper changes kind. The physical key stays in the entry, and `lib/keyremap.lua` says which
function key the engine listens on for each held leader, `KeyRemap.allocate`. That file keeps the
allow list of keys a held leader may name, `USAGE`, which is Caps Lock, the modifiers of either
hand and F13 to F20, so admitting another key is one row there and the reader in
`lib/keymap.lua` holds no list of its own. The reader is handed the allow list and `allocate` as
options, since only the root names the remap, and it drops the person's trigger of every entry the
allocation cannot place, the shipped one coming back or a new name being ignored, and asks again
until nothing is left to drop. F13 to F20 are used directly, the other keys are remapped to the
entry's `remapTo`, else their preferred key, else the first free one, and a leader's function key
is a fact of the whole table and never of the leaders in use on a load. The root gets the final
allocation from the reader, remaps only the leaders that have a target, and hands the held trigger
the physical key. A quick tap toggles Caps Lock only when that key is `capsLock`, decided in
`lib/leader/triggers/held.lua`, the one place the adapter names Caps Lock, and `tapTogglesCapsLock`
is retired with a problem line. What
physically means a leader is a trigger, a Strategy behind four functions, start, bound, isActive
and owns. `lib/leader/triggers/held.lua` registers one function key into the shared ChordKey
engine, and `lib/leader/triggers/modifier.lua` claims each binding as an `hs.hotkey` on a base
set of real modifiers plus the binding's own. The plain leader is the modifier trigger with an
empty base set, so a plain combo such as Option and backtick is claimed exactly as the binder
used to claim it, with three arguments and no repeat callback unless the binding repeats. The root
is the only place a trigger is named, so a third kind is a file plus a line there.

A leader may listen on a held key and a set of modifiers at once, which is how HYPER and META ship
since phase 1 of `docs/PLAN-MACHINES.md`. HYPER is Caps Lock and shift, ctrl, alt and cmd, META is
Right Option and shift, ctrl and alt, so a machine without kanata reaches them through F18 and F16
and a machine with kanata through the modifiers it sends, and Olm is told neither. The entry writes
`triggers = { { key = ... }, { mods = ... } }`, and the reader holds it as an entry with both `key`
and `mods`, listed and allocated among the held leaders, so its roles, list keys, remap and sheet by
keycode are a held leader's. A person's entry writing `key` or `mods` alone replaces both halves
with that one, and one writing `triggers` replaces both with its list. A list holds at most one key
and one set of mods, with any `remapTo` inside the key trigger, and anything else is a problem line
naming the entry, the shipped default kept. The root builds such a leader on
`lib/leader/triggers/composite.lua`, handed a held trigger and a modifier trigger it built itself,
and the composite answers the contract per method. `start` starts both, a half that fails says one
line and the other keeps working, and the leader fails only when both do. `bound` hands every
binding to both. The modifier half is built with `skipOverlap`, so a binding asking for a modifier
its set already holds, Hyper and Shift and 4 for one, is neither claimed nor warned about, since the
held half still reaches it, and the composite says the count once at start as a routine line.
`isActive` and `owns` are either half, which is the half pressed, since phase 0 measured that one
press never arrives as both. Over an open list both halves answer alike, the list's keys first and
every other key as anywhere, so nothing over a list depends on which half heard a press. One
sheet serves both halves, filed under the keycode, and two guards keep one press to one sheet. The
adapter's reveal does nothing while its sheet is already up, and the modifier trigger takes down
only a sheet it put up itself, so a modifier pressed under F18, or F18's own autorepeat, never
hides the held half's sheet. Over the default chooser a composite is a held leader in use, so the
field yields a key its modifier half owns and the claimed hotkey resolves it, a list key acting and
a global key firing. A combination its modifier half never claimed passes on to the app. The cost is that every
machine, kanata or not, claims machine wide the four and three modifier combinations its HYPER and
META rows add up to. `test/leaders.lua` pins the composite, `test/keymap-person.lua` the reader,
and `test/keymap-fixture-composite.lua` with its golden shows both forms bound through the real root.

How a leader behaves is its policy, the behaviour fields written beside `mods` or `key` in its
entry, `SHIPPED_LEADERS` in `root/compose.lua` and the person's section over it, checked by
`lib/leader.lua`'s `checkPolicy`. `policy.leaderCatalog` and `policy.leaderPolicy` are retired and a
config still setting either gets a problem line pointing at the leaders section. Every field is a boolean,
a number or a table, so there is no closed set of words to publish. `sheet` says a hold reveals
the leader's cheat sheet, drawn by the one `host/leadersheet`, and `sheetLayout` is the table beside it
that lays it out, `title`, `columns`, `colWidth`, `iconSize`, `gap`, `groupGap` and `badgeWidth`,
with `lib/leader.lua`'s `sheetLayout` filling a leader that states none with the renderer's own
two columns. No shipped layout states a title. The heading over a sheet's rows that name no group
follows the role the leader holds, `policy.roleTitles` keyed by role and read by `lib/leader.lua`'s
`sheetHeading`, so whichever leader holds the window role reads WINDOW MANAGEMENT, HYPER holding
the app role reads ACTIONS, and a leader holding no role reads as its own name, SUPER or META.
A title a person states in one leader's layout still wins there. A person's `roleTitles` is merged
by role through `leader.roleTitles` rather than the defaults merge, which would read an empty table
as a list replacing the shipped titles. Behaviour is the leader's whichever kind it is. `ranked`
is the resolver's and applies to a modifier leader unchanged. `drivenRepeat` on a modifier leader
hands a repeating handler its depth, 0 on the press and one more per autorepeat of the hotkey,
reset on each press. A `sheet` on a modifier leader is opt in and is revealed by the modifier trigger, which
runs one observing `hs.eventtap` over flags changes and key downs, always answering false. Once exactly the
base set of shift, ctrl, alt and cmd has been held for the hold delay, with fn and caps lock not counted and no key
pressed, it asks the adapter to show the sheet, and any key or change of the set takes it down. A short poll of
the live modifiers runs while the sheet is up, since a tap can miss events under secure input. A leader with no
sheet, or an empty base set, runs no tap. The sheet host finds that sheet by the leader's name, since it has no
keycode. `ranked` is HYPER's,
`drivenRepeat` is META's, and SUPER ships META's policy because it is the documented other home
of the window role. `ranked` is the global tier rule below. What a leader does over an open list
and which leader a list key sits on are not policy since phase A of the list keys addendum in
`docs/PLAN-KEYMAP.md`, so `contexts`, `quietOverLists` and `sealedOverLists` are refused by name
with what replaced each. `checkPolicy` names a field of the wrong type or one no
leader reads in one problem line and leaves it at its default, a layout field out of range or a
layout with no sheet included. A leader that states a sheet gets one with no edit to any host, and
`test/leadersheet.lua` pins the host and the validation.

Four findings from the merge are worth keeping.

**The two tier rules stayed different, on purpose.** On a `ranked` leader, HYPER, the best
priority wins within a tier and a gated binding drops out of its tier, so Shift and J gated off
leaves the plain J to answer. On every other leader the first matching exact global binding
answers and a gated one is swallowed there, and among catch alls the last bound wins. Both are
pinned by `test/leaders.lua`, and unifying them would have changed which binding answers a press
on one of the two leaders for no gain, since the keymap refuses two global rows on one chord.
List bindings are a layer of their own and ranked on every leader, since every list shares its
move keys and a first match would let a closed list's gated binding swallow the open list's. The
field was `contexts` until phase A of the list keys addendum, which also chose the leader list
keys bound on, and it was renamed for the one thing it still decides.

**Exactly two behaviours changed.** A key whose matching bindings are all gated off is swallowed
as a bound no op on every leader, where Hyper left it unbound and with passthrough on leaked it
to the app in front as F18 and the key. And an unknown predicate name warns once per leader. On
this machine the keys that flip outside a list are Hyper and H, Q and Y, file search's own list
keys. Inside an open list one rule covers every leader, since 2026-11-01. The open list's bindings
answer first and every other key does what it does with no list open, so with the launcher open
its Hyper keys act, Hyper and A still opens its app and META still moves windows. Until then the
leader swallowed every other key, a seal each trigger stated as `sealsOverLists`, which is gone.
The precedence is `_resolve`'s own, since a list's bindings are live exactly while it is open. Over
the default chooser the field's tap sees a chord before any hotkey and a claimed chord never
reaches one, so the root's `yields` passes on, unclaimed, a key down under a held leader in use or
whose own flags hold the whole set of a modifier leader hosting a list key, through the leader's
`owns`, which the modifier trigger answers from the event's flags when handed an event, and the
hotkey then resolves it. Outside lists an unbound key still passes through.
It replaced HYPER's `sealedOverLists` and META's and SUPER's `quietOverLists`.

**No hold reveals a sheet over an open list, on any leader.** Hyper's reveal lived in the root
and checked for an open list itself, and the window leader's went quiet through its gate, so
both already held back there. The adapter keeps that one rule for every leader.

**A plain combo resolves against the combination it was claimed on.** The modifier shape inside
the old hyperkey read the hardware modifiers when the callback ran, so a finger lifted a moment
early could turn a press into nothing. `hs.hotkey` fires only on exactly the claimed
combination, so the claimed set is the truth and the trigger resolves against it.

A descriptor saying `afterRelease = true` runs only once the leader that fired it is released,
through the leader's own `afterRelease`, and a launcher row for it waits until no held leader is
down. Capture's actions say it, which retired capture's own wait on Hyper and its `hyperKey`
lib. The clipboard still asks a lib, because whether its open waits is the chosen provider's
answer at the moment of the press, and the lib it asks for, `leader`, is a view answering only
whether any held leader is down. The composed record publishes the leaders in use as
`_composed.leaders`, keyed by the name a keymap row spells each with, for the key probe and the
inventory, and the dry gate's bound recording taps the adapter's own `bind`, which every
instance reaches through its metatable, and its `start`, so a combo a named leader claims through
`hs.hotkey` is recorded once under that leader's name.

## The person's keymap

`keymap.toml` reaches the root as `cfg.keymap`, and no plugin ever reads it. `lib/keymap.lua`
reads it in `readConfig`, every entry it cannot read a problem line naming the entry, and lays the
keys over the defaults inside `build`. The rules are three. An action named in `keys` takes
exactly its listed chords and loses every row it had, copying its gate, label, repeat and function
from the first row it had, so a moved action behaves as it did. A row the person set wins a slot a
default holds, and the default is dropped with one routine `Olm keymap` console line, never bound
beside it and never a problem, which replaced the one exemption the collision check kept. And
`false` frees a global chord, dropping whatever holds it. Since phase 7 `plugins.toml` holds
no key, its `key`, `mods`, `leader`, `bindings`, `surface` and `aliases` each refused by
`keymap.refusePluginKeys` with a problem line naming `keymap.toml`, so a keymap entry is the
only row of the person's. Since phase
6 an app toggle is an action like any other, one per app, whose behaviour a style in
`toggles.toml` may change without minting a second id. `fn` is refused on a held leader, which compares only the other four
modifiers, the keypad plus is `pad+` and the main row plus `shift+=`. A key `lib/keycodes.lua` calls
standalone, the Globe key, may be named alone by both readers, a plugin's row and the person's chord,
`readConfig` taking `standalone` from the root, and a global row with no leader that states no
modifiers means none, since `hs.hotkey` binds one exact combination and the binder binds it so. A named leader no chord uses
is a routine note. A keymap that fails to build keeps the roles' leaders and every leader a list
key names in use, `keymap.fallbackLeaders`. Two of the
person's own on one slot are a collision named by entry. An entry naming a plugin that exists and
is switched off this load is a note rather than a problem, since switching a plugin off takes its
keys with it. The slot of a row on a named modifier leader is the whole combination with no
leader, so `nav+T` and `ctrl+shift+T` are one slot. A modifier Hyper has no sub modifiers to give,
so a row asking for Shift or Command beside it, Hyper and Shift and 4 for one, cannot be told from
the plain row, the modifier trigger says so once and the collision check names the pair. A held
leader that also listens on modifiers is checked a second way, since its modifier half claims each
global row again as its set united with the row's own modifiers. Two such rows on different leaders
that come to one physical combination, a META row adding cmd and a Hyper row on the same key, or one
and a plain combo or a modifier leader's row on that combination, are one problem line naming both,
`keymap.collisions` with the root's `compositeLeaders`. A row its modifier half leaves to the held
key claims nothing there. The shipped manifests made no such pair when it landed. `roles`
is merged over app on HYPER and window on META by hand, since `lib/defaults.lua`'s merge reads an empty table as a list that replaces. The
`aliases` section is merged over the person's overrides before the plan resolves, so the
resolver, the registrar's collision check and every row hint read one answer. `cfg.leaders` is
retired and named.

The `lists` section holds the keys live while a list is open, read by `readConfig` into one entry
list per list name and `all`, and laid over the built lists by `keymap.applyLists` in the root,
right after the plan resolves and before the bottom bar, the actions pane, the keymap and the
contexts read them, so all of them read one answer. It first places every default binding, one
naming no leader, on the leader the `list` role lands on, `keymap.LIST_ROLE`, HYPER unless the
`roles` section moves it, so every reader after it spells and binds a binding's own leader and
`w.contexts` binds each on the held leader it names, a list key on a modifier leader being a field key. The shared verbs carry `shared` on their
binding, `primary`, `secondary`, `selectNext`, `selectPrev`, `close`, `openActionsPane` and
`showInfo`, and `lib/surface.lua`
builds them on the keys of Olm's own `all` layer, `keymap.listDefaults`, handed in through the
resolver's `listKeys`, so that file holds no key and the dry gate refuses one written there. A
manifest's own key, an `extra` row's or a `close.key`, is that list's default, and `all` moves and
frees only a binding marked `layerKey`, one whose key came from Olm's own layer, so such a key
moves only when the person names that list. `all` is laid first and each list's own table over
it, a list's own table deciding every binding its entries resolve to, by action or shared verb,
and every slot it names. An entry naming an action a need this machine lacks left out, the block's
`unmet`, is a routine note. Inside one list the keys section's rules hold, an action named takes exactly its chords, a chord
on a default's slot drops that default with a routine line, and `false` frees a slot. Two entries
of one table on one slot are refused together. A list chord opens with any held leader, its slot
is its leader, modifiers and key. One opening with no held leader, modifiers alone or a leader
the person named, is a field key, binding leader `false` or the named leader, its slot the whole
combination with no leader. `w.contexts` binds it on no engine, `nav.fieldKeys` builds the watcher
the default chooser's field asks after the leader yield, and the composed record lists them as
`fieldKeys`, which a fixture golden writes as `field` lines. `applyLists` refuses one that would
type a character, no modifier or Shift alone on a printable key, and one the default provider's
`uses` says the field or the chooser already reads, and one naming `fn`, which the watcher does not
compare. Option on a printable key is accepted with a routine note, since the chord then acts in
that list in place of typing its character. The watcher swallows the autorepeat of an action that
does not repeat, claims a key whose binding raised, and warns once for a list no predicate answers.
Any list chord may shadow a global chord, since the keymap checks collisions
per layer, and a binding listed
with `chord = false` is no person setting. A moved binding names its entry, and its keymap row is
the person's. `test/keymap-person.lua` pins the layer, and `test/keymap-fixture-lists.lua`,
`test/keymap-fixture-listrole.lua` and `test/keymap-fixture-listleaders.lua` with their goldens
prove it through the real root.
`build` also answers `declared`, every global row the manifests gave before the person's keys are
laid over them, each with its owner, action, words and chord, so a default the person displaced is
still there. The root shares it per plugin on that plugin's switch in the settings share, and Olm
Settings lists it on the plugin's page as its Shortcuts card, docs/DESIGN-APP-SETTINGS.md rule 25.
`test/keymap-person.lua` pins every rule in plain Lua, and `test/keymap-fixture.lua` and
`test/keymap-fixture-roles.lua` with their goldens prove the person's case through the real root.

## Labels, open lists and the row intercept, the mechanism that left the root

Three small libs were closures inside `root/compose.lua` until 2026-10-21, and moved out because
each is mechanism rather than wiring, as the keymap plan's last section named. Each is pure, takes
no hs, and knows only the collaborators its caller hands it, so the root keeps the concrete calls
and the libs keep the rules. `test/rootmechanism.lua` pins all three over fakes.

`lib/labels.lua` is the one spelling of a chord, a leader's name, a space and the key glyph, with a
thin space after a shipped leader's symbol, ✦ Hyper, ◆ META and ● SUPER from `LEADER_SYMBOLS` in
`root/compose.lua`, which the info pane's legend explains under Olm's name, and of a set of
aliases, the words in brackets. `chordLabel(glyphFor)` answers the speller every surface is
handed, and the glyph helper is the shared cheat sheet renderer's, handed in rather than loaded
because the spoon publishes that renderer once. The launcher and the bottom bar both spell a chord
through it, and a launcher row and the alias directory both spell aliases through it, which is
what ended one key reading two ways.

`labels.leaderLegend(symbols, leaderSpecs)` builds that legend, which the root hands the bottom bar
model with its own `LEADER_SYMBOLS`. One line per shipped leader of the load, its symbol as the
line's lead drawn bare before its word, in the text colour and the small space step before it, and its physical key as the chord, `kbd.physical`, the
Caps Lock symbol or right and the modifier's glyph read from the key's name, or the modifiers
alone in the menu bar's order for a leader of modifiers, so a leader moved to another key says so.
The keys follow with no heading, and the floating pane lays both out as one table, see below.
Milos's calls on 2026-11-04.

`lib/listopen.lua` answers whether a list is open, `isShowing(contextName, deps)` for one and
`anyShowing(deps)` for any, walking the context owners the predicates route through. An owner that
presents on the shared stage is asked of the stage first, and any other through the surface its
manifest names, both calling conventions tried. The registry it asks for a presentation is built
after the leaders that close over the answer, so `presentationFor` is a function asked at each
call rather than a table taken at build.

`lib/rowintercept.lua` answers what choosing a launcher row does in place of closing the launcher,
a contributed row left to its owner, the Aliases row seeding its word, a tool on the stage pushed,
and a scope row acting or seeding its word. Its contract is six functions, and the scope pair is
absent when no scope host loaded. The query the Aliases row stands for stays in the root, since the
row's name is root policy, and so does `aliasHint`, which asks the scope host for a tool's aliases.

`lib/keypage.lua` is the Olm Keys page, every chord Olm binds listed read only. It is Olm's own list
and no plugin's, reached by the launcher's own Olm Keys row, declared beside the Aliases row in the
launcher's `specialRows`. The root answers that row in `rowIntercept` where a registered tool's
presentation is answered, pushing the page onto the stage over the open launcher, so the list
becomes the keys list in place and Back or Backspace on an empty field pops back. The page carries
the launcher's name, the stage's rule for a level pushed over a list, so its icons are the
launcher's. Its rows are `lib/hints.lua`'s `keyEntries`, words only, built on the first open and
kept for the load, a row listed exactly when `lib/binder.lua`'s `bindable` says it is bound. A key
row answers stay and does nothing. `test/keypage.lua` pins it.

## The bottom bar, two floating groups at the bottom of the default chooser

Every list on the stage carries the bar at the bottom of the default chooser's own canvas,
always visible, one bottom bar row until 2026-10-30 and two floating groups since, `docs/PLAN-ACTION-BAR.md`. It replaced the docked shortcut hint pane on 2026-10-23,
a separate `CanvasPanel` under the list that appeared after an 800 ms pause, and nothing of that
pane is left, no `shortcutsPanel` policy, no per plugin panel triple and no `shortcutPanelFor`.
`decisions/olm-chooser-keys.md` has the decision and what was turned down.

The model and the paint stay apart. `lib/hints.lua`'s `bottomBarModel(contextName, plan, deps)` is
pure data, `right` the bar's right side, the primary's label on the Return glyph, the secondary's
on its chord when the list declares one and its gate is open, and Actions on the actions pane's
chord, `keys` every other key the list answers in declaration order followed by the keys the field
reads for itself, Back only where Backspace leaves a pushed level and the list lists no Backspace
binding of its own, led by the root's legend of the leader symbols when it hands one, and `state`
one comparable string. The info pane, the ⌘? floating pane, is reference for what the screen does not
already say, Olm's name and version, the legend of the leader symbols, and the keys the list
answers that nothing visible shows. It is never a second listing, and that is computed rather than
curated. Every key the list answers is collected, and every action the bar carries, its right side
and the left side's own chord, is taken out, so the primary, the secondary, Actions and showInfo
drop out by the rule and a future bar entry drops out with no edit. Where the list carries Actions, every
verb `actionKinds` names is taken out too, since the actions pane lists it, so the info pane is
Olm's own, its name and version, the legend and the navigation keys. The left side hides while
the info pane is open and the right side stays, so Run and Actions stay on screen, and the key
panel is reference and never stands in for the bar. Command with a digit is not listed, since every row shows its number. `hints.redundantKeys`
states the rule as a check, and `test/keymap-person.lua` runs it on every bottom bar model its cases
build. While the action
panel is open over the list the model describes the panel, Return labelled with the highlighted
panel row's title or Run, no secondary, and only the shared keys and Back in the info pane. It reads the
bindings, the live gates and the label lookup `rowsFor` reads, so the bar, its info pane and the
actions pane cannot disagree. A label is the level's own `labels` first, then `liveLabels`, then
the binding's description, then Open for the primary and the action spelled as words otherwise.

The default provider is the chooser engine, `lib/chooser/engine/init.lua`, composed with the
canvas view, `lib/chooser/providers/default/canvas.lua`, joined at `lib/chooser/view.lua`, and
`docs/CONTRACT-PICKER.md` says which half owns what. The engine takes the model through one per
instance collaborator, `config.bottomBar`. Since 2026-10-30 the canvas view draws the bar as swift
does, two floating groups rather than a row, through `bar.lua` beside the view, while `bottombar.lua`
keeps the bar's height, which the engine and both views read. The
left side stands in the bottom left corner and the right side in the bottom right, each the
kit's `pad` in from its side at the top of the bottom bar rect with `pad` below it. A group holds its
entries as cells, the left side one, each as tall as `bottombar.lua`'s height, a floating pane line's,
edge to edge and standing the bar's one padding, the kit's `barInner` from `spacing.bar`, from the
group's four edges, a cell's label and chord that padding in from its sides and the small space
step apart, which both floating panes also pad by inside and inside a line, the same tokens swift's view hands
Swift as `barPad`, `barPillPad`, `barGap`, `barGapWide` and `barPillH`. Each group is filled with
the background colour role and outlined in the border role at `stroke.border`, its corner the
highlighted row's, `nestedRadius` of the surface radius and the list margin, with no shadow. Every
word is the body role, as in swift, and every chord a key cap, `bottombar.lua`'s `keycap`, the twin of
swift's `KeyCap`, see the bar in `docs/DESIGN-UI-KIT.md`, and the left side holds the info icon, `info.circle`,
Olm's own `keys` in the actions pane's manifest, drawn through the injected icon engine at the
kit's `hint` icon size, the section line height, with the ? glyph only where no engine is
injected, then the showInfo chord. The geometry gives the bottom bar rect under the list, subtracted
from the rows a screen can hold, and the list runs on behind the bar to the window's bottom edge,
drawn from a copy of the engine's list state whose `padEnd` is grown by the bar's height, so the
engine's scroll, its furthest scroll, the highlight and the numbered rows are untouched and only
the rows past the viewport show between and behind the groups. The divider beside a preview pane
runs the full height under the bar. The engine asks the model on every
show, after every highlight move and on a quarter second poll, the timer's handle kept, and owns
the info pane's open state, and the canvas view owns the groups' hit tests and the floating panes' rects.
The left side's cell and each action entry's cell sit on the highlight while the pointer is over
them, at a floating pane line's corner, the group's less the padding, the left side whole while its
panel is open and the right side while the actions pane is, and the view's `_onMouseMove`
redraws only as the pointer moves from one to another. A press anywhere on the left side toggles
the info pane, and a press and release on one action entry's cell runs its action through the
engine's `bottomBarAction`, as swift's bar does, the padding around the cells running nothing.
Opening the info pane over a floating actions pane closes the actions pane first, in
`Engine:toggleInfo`, and opening the actions pane closes the info pane, so the two are never open
together. A press or a scroll between the groups reaches the row
behind them, and one on a group reaches no row. A press on the bar never hides the list. The key
panel and the actions pane are floating panes above the left side and the right side, see below.
Every list key that acts closes it, through the dispatch table's `onAction`, which the root points at
the stage's `closeKeys` for every action but `showInfo`, and so does every field key, a new query
and a refresh from the top. Escape over an open panel closes the panel and leaves the list, and the
autorepeat of that held Escape is swallowed so it never closes the list too. With no bottom bar handed in
the provider draws no bar and keeps every row, so it stays usable alone, and the legacy chooser
draws none.

A list whose actions pane would only repeat its primary and its secondary carries no Actions.
`hints.dropIdleActionsPanes` removes its `openActionsPane` binding once per load in the root, right
after `contextOwners` and before the bar, the info pane, the keymap or the contexts read the
bindings, so all of them agree and its key does nothing there. It reads `hints.ownVerbs`, the rows
`rowsFor` would list beyond the primary and the secondary, from declarations alone with the
root's action kind overrides, never a live gate or a row, so no plugin declares anything for it and a
verb added to a manifest brings Actions back on the next load. A verb living in the panel alone
counts. The launcher is decided like any list, since a typed scope's verbs only filter the
launcher's own bindings and never add a row, so its panel only ever repeats Run. Should a scope
ever carry its tool's verbs into the launcher, the rule has to learn about it. Each load logs the
lists that lost it, and the keys goldens record which lists carry it.

The root builds one bottom bar for the stage over `stageModule:current()`, the way the stage panel
did, and hands it through the stage's manifest need `bottomBar`. The stage passes it to its instance,
remembers the item last highlighted outside the actions pane, and answers `labels()`, the current
presentation's `labels` member asked with that item, and `toggleInfo()`, which the shared
`showInfo` verb's dispatch exception calls. A presentation's `labels` is a registrar member like
`searchText`, and a child presentation hands its own function.

Two shared verbs came with it, both in `keymap.listDefaults`. `secondary` is a field key on
Command and Return and Command and keypad Enter with leader false, the list listDefaults shape,
built right after the primary only for a surface declaring `secondary`, so both keep choosing the row
in every other list. A key a row of the open actions pane shows does what choosing that row does,
since 2026-11-03. The dispatch table's `claim`, asked before every list key's handler in
`lib/nav.lua`, hands the action to `ActionsPane:chooseAction`, which chooses the row, so the verb
runs against the row the pane opened over and a verb with choices or a confirm opens its level,
and Command and Return runs the secondary's row. Every other field key is inert while the pane is
open, the root handing the field's watcher each list's predicate wrapped to answer false then
unless the pane lists the binding's action. showInfo and the two move verbs stay live too, the
watcher handing each predicate the binding it matched, since the left side stays on screen with
its chord while the actions pane is open and opening one panel never changes the other group.

A move key is navigation and never anything else. `keymap.navigationProblems`, run at the end of
`applyLists`, names as a keymap problem every list left with no key for `selectNext` or
`selectPrev`, which a person's `lists` entry taking j or k for another action, or freeing it,
would cause, since the actions pane moves on the list's keys and a move key nobody holds falls
through to its global meaning. Two defaults on one slot of a list, a plugin verb declared on a move
key, are already the keymap's collision check. The arrows are the chooser's own. A shared binding's kind is weak in `actionKinds`, filling only an action no
other binding classified, so a secondary named like another list's verb never hides that verb.
`showInfo` is Command and ?, slash with Command and Shift, and Command and slash beside it, two
field keys on no leader like the secondary's, in every list, listed once and spelled ⌘? because the
shared glyph speller folds Shift and slash into a question mark. The left side draws that chord
beside the info icon, `bottomBarModel`'s `keysChord`, which follows a person's move and is absent
when both keys are freed, and the icon and the chord light and hit as one group. It is not a Hyper key since macOS takes Hyper and slash before any event tap, and it
reaches a list only where the Show Help menu shortcut is off, which `src/setup-macos-shortcuts.sh`
sees to. Both move and free in the `lists` section like
every shared verb. The actions pane lists Back and then the verbs, never the primary or the
secondary, since the bottom bar already shows both on Return and Command and Return and a row for
either only repeated a key on screen, Milos's rule of 2026-12-01. `rowsFor` decides it once, so
every list in both choosers and in Olm.app follows it and no plugin declares anything for it. The
info pane spells the primary as Return alone. Every row carries an icon. A surface's `primary` and
`secondary` may still name one of the manifest's icons, and Olm's own, `primary` and `secondary` in
the actions pane's manifest beside `back`, stay for the bar.

The canvas view draws the info pane and the actions pane as floating panes since 2026-10-30, the
canvas clone of the swift chooser's `native/FloatingPane.swift`, one drawing routine for both in
`providers/default/floatingpane.lua`, which answers elements and hit rects and opens no canvas. Each is
filled with the background role and outlined in the border role at the border stroke, its corner
the highlighted row's, the surface radius less the list margin, and a lit line's corner that less
the outer padding. The words and the header are the body role, the label in foreground, the chord
a key cap as in the bar, a section heading the caption role, a line the bar's row, a
picture the section line height, and the paddings follow swift's one rule for both panels, see
the floating pane in `docs/DESIGN-UI-KIT.md`. The info pane takes the keys anchor's corner, its left and bottom edges on
it, while the left side is hidden and the right side stays, and the actions pane the actions
anchor's, its right and bottom edges on it, while the right side is hidden and the left side
stays, never above the list's top, where it scrolls, and as wide as its lines laid out as a table, the widest first column, the large space step and the widest last column, but never
narrower than the group it stands above and never past the pad clear of the window's far edge,
the preview pane included while it is open, past which its labels truncate. A group wider than its panel's lines, the clipboard's Paste, Copy
and Actions, gives the panel its width, each line keeping its picture and left aligned label on
the left and its chord on the right, Milos's call on 2026-11-03, and swift's `layoutKeys` and
`layoutActions` in `native/Panel.swift` take the same floor. While the actions pane is open the
bar's right side describes the panel, its Return label following the lit line, so the floor is the
width the right side had at rest, kept by the view, and the pane's width holds as the highlight
moves. A header has the outer padding under its rule, so a lit first line stands off it.

The right side and the actions pane share one ceiling, Milos's call on 2026-11-04. The bar reads
pad, left side, pad, right side, pad, the three pads equal, so the right side is at most the bar
less the left side and three pads. Past it the labels the bottom bar model marks `fit`, the
primary's and the secondary's, give up width, the longest first, until they share what is left
equally at most, and end in an ellipsis, so a one word label stays whole beside a long one, while
Actions and every chord stay whole. `fitLabels` in `bar.lua` and in `Bar.swift` are the twin rule.
Both floating panes follow one placement rule, Milos's call on 2026-11-04, written once for a pane
on the left and mirrored for one on the right, `place` in `floatingpane.lua` and `floatingFrame` in
`native/Panel.swift`, so a change to it reaches both and no pane is decided on its own. A pane takes
the width its lines need, grows from its group's outer edge toward the far edge and stops only the
pad clear of the window's edge, so a pane wider than the room beside the other group stands over
that group rather than cutting its labels, which in the clipboard without its preview pane cut two
Scroll Preview lines to the same Scroll Previe. Both views draw the panes above the bar, the canvas
after it and swift's overlays added after it, and a group a pane stands over takes no press or
hover, the canvas testing the panes before the bar and swift's bar lighting only a point the window
would hand it. That reversed a stop at the other group and a least label width tried earlier the
same day, see `decisions/olm-action-panel.md`. No plugin sizes its bar or its pane, it only names
its actions. A line may carry a `lead`, keys drawn bare before its label, and the lines are one
table, the first column left aligned holding a line's lead and label, the leads taking the widest
one's room, and the last right aligned holding the chords, the pane as wide as the widest first
column, the large space step and the widest last column.
The anchors are the one seam to the bar, the groups' own rects that `bar.lua` answers, kept by
`View:_bottomBarElements` as `self._anchors = { keys = rect, actions = rect }` in the window's local
coordinates. The view answers
`floatsActionsPane`, so the panel has no Back row and the engine's rows are the panel's while it is
open. The list then goes on drawing the list state it held on the last draw before the panel
opened, which a scroll over the list moves and nothing else, as the swift view keeps its rows.
Keys need no routing of their own, since the canvas field hands every key to the engine, whose
highlight and Return already act on the panel's rows. The pointer over a panel line calls
`highlightIndex` and a release on one `chooseIndex`, the calls the swift view's hover and choose
make, a press anywhere on a floating pane lands on no row, the rows behind a floating panel take no
hover, press or right click, as swift's list guards them, and a scroll over a floating pane scrolls its
own lines when they overflow and never the list. A press elsewhere closes the actions pane in
neither chooser, Escape and its own chord do. The info pane is different since 2026-11-01. Any
press in the chooser away from it, a row, the field, the bar or the left side, closes it and does
nothing else, a press on it does nothing at all, and the pointer moving over the rows never closes
it, the swift list telling Lua which highlight moves were the pointer's. `test/canvasfloatingpane.lua` pins the sizes, the placement and
the pointer, in the dry tier.

## Secure focus, a list opened over a password field

A password field turns on macOS secure input, which hides every key from every event tap, and the
default chooser reads keys through a tap, so a list opened then would be drawn and deaf. The
default provider takes an optional `focusHold` in its configure, held by the engine, asked once per open after the
surface shows and released on teardown after the surface hides and before `onClose`. The root
passes `lib/securefocus.lua`, the one file that knows the mechanism, a native `hs.chooser` with no
rows moved off screen, which is the only thing measured to take focus from Safari. While such a
list is open secure input is off, so any tap on the machine could read what is typed into it, and
that lasts only while the list is open. Chrome keeps secure input on whichever application is
active, measured 2026-10-27, so the hold is handed a sink by the provider and, while secure input
stays on, relays the chooser's typed text into the field and claims the list's non typing keys
through `hs.hotkey`, feeding each to the field as a key event through the view's `feedKey` and `Field:feed`, and claims
nothing while it is off, the root handing it every list key bound with no leader beside the fixed
set. The hold also answers a mirror the provider tells the field's text, so text the list writes
itself, a scope's word, reaches the chooser and typing carries on from it. `test/securefocus.lua`
pins the lib over fakes. The provider has no plain test harness,
only the live probe, so the call order is checked live. `decisions/olm-chooser-keys.md` has the
measurements.

## The preview pane, one lifecycle over two drawing backends

`lib/previewpane.lua` owns everything a preview pane does, the lazy build, the inner rect,
the dock, the guards, the surface first, the scroll and its clamp, the thumb, the empty state,
show, hide and destroy, and a plugin hands it only a describer or a painter. Whatever is
described or painted is reduced there to two lists of `hs.canvas` element tables, the surface
and the content, in the pane's own coordinates, and those two lists are the whole contract with
the drawing backend, a Strategy the root injects as `deps.backend`. The backend is a factory
called once at the first paint, and what it answers keeps five methods and no rule.
`place(frame)` moves it to the preview pane rect in screen coordinates, `render(surface, content)`
draws both lists in place of what was there, `show()` and `hide()` bring it up and take it down,
and `destroy()` tears it down on close.

A backend may also answer `scrollsNatively()`, meaning its view scrolls on its own, and then it
keeps `scrollBy(points)` too. For such a backend a scrolling pane's content is laid out once at
its full height, unshifted and cut only at the viewport grown by the overflow, and handed over as
`render(surface, content, scroll)` with `scroll = { height, visible, reset, thumb }`, the whole
height, the pane's own, whether the content changed so the view goes back to the top, and whether
the pane asked for a thumb. `lib/previewpane.lua` then keeps no offset, clamps nothing, draws no
thumb and runs no scroll timer, and `pane.scrollBy` calls the backend's, so a key that pages the
pane still pages it. A redraw of the same content, a repaint, a redock or a show with
`keepScroll`, keeps the view where it is, and new content resets it, exactly when the canvas path
resets its offset. A painter is called once to learn its overflow and again with
`view.viewport` grown by it, so a painter that cuts at the viewport hands over everything, and a
painter's fixed header, the file search preview's, scrolls with the body under such a backend.

There are two. `lib/previewpane/canvas.lua` paints both lists on one `hs.canvas` at the floating
level with click activation off, exactly what every pane drew before the backend existed.
`lib/chooser/providers/swift/pane.lua`, over `native/Pane.swift` in the swift chooser's own
library, draws the content on glass and replaces the surface with glass at the surface's corner
radius, since the surface's fill painted over glass would hide it. The glass is drawn in the
chooser panel's own window. With a preview pane that window and one `NSGlassEffectView` span the
canvas rect, the engine's gap and the preview pane rect at the surface radius, the list's content on
the canvas rect and the pane's region on the preview pane rect, with nothing drawn between them, so
the list and the pane are one surface that appears and vanishes together, fading as one, see
`native/Motion.swift`. While they scroll, the list and the pane fade at the top and the bottom on
one curve, each over its own band. The hairline that stood between them is gone, Milos's call on
2026-11-05, and a try where the pane floated on glass of its own is kept on the local branch
`olm/floating-preview-pane`. The gap is
zero under the swift view, which the engine sets beside `bottomBarSpan`, since the list's margin
already stands between a row and the pane and the pane pads by the same inset. A gap there sat
on top of both and gave a highlighted row more room on its right than on its left, reported on
2026-10-30. The action
bar runs under the list, the gap and the pane alike, since the swift view answers `spansBottomBar`
and `geometry.resolve` then widens the bottom bar rect across the span and stops the preview pane rect
at the bar's top edge, so a pane is laid out at the height it is shown. The default chooser
answers `spansBottomBar` and `bottomBarHeight` the same way since 2026-10-30, as the first step of
making it a layout clone of swift in solid theme colours, so both share every rect, see the
canvas hosting paragraph below. With no preview pane the
window is the canvas rect alone. A pane knows no chooser, so the one seam is `chooserHosting` in
`native/Entry.swift`, which matches the pane's rect to the preview pane rect a visible chooser panel
last reported. When none matches, the pane stands in a window of its own, a nonactivating panel
that never becomes key, at the canvas pane's level. A press in the gap lands on glass and is
inside, keeping the list and the keyboard as a press on the pane does, and the Lua view's rule
treats the span from the canvas to the preview pane as inside while there is a preview pane, the one
place it differs from the canvas, which hides for a press there. It scrolls natively, the drawn
elements in a flipped document view inside an `NSScrollView` with no scroller unless the pane
asked for a thumb, then the overlay style, and only the elements that reach the area being drawn
are drawn. A scroll over the pane in the chooser's window is left to that scroll view, since
`View:_onScroll` in `providers/swift/view.lua` asks the panel through `hostsPane` and claims
nothing while the panel holds a shown pane. That method is the one place the tap and the hosting
meet. A pane in its own window is claimed by the tap as before and comes back as `scrollBy`. The
scroll view moves between its own window's glass and the chooser's region, and a glass places
its content view by constraints and keeps naming it after it leaves, so `holdPane` in
`native/Surface.swift` gives it its autoresizing mask back and `Surface.release` drops the glass's
claim. Without the first an `NSScrollView`, which carries constraints of its own, was sized to
nothing by the first layout after a redock and the pane drew blank. `test/swiftpane.sh` builds the
library's own sources into a program that shows no window and pins that view tree, and
`suite.sh dry` runs it. `paneDebug` on the library, reached as `paneDebug(id)` on the swift
provider module, answers read only where a pane is hosted, its frames, the document and the clip.
Pictures in the list, the bottom bar and the pane are drawn on whole pixels at the backing scale
through `Crisp` in `native/List.swift`, never scaled by Core Animation. It
draws `rectangle` and `segments`
filled, stroked or clipped, `image`, `text` as a string or an `hs.styledtext`, and `resetClip`,
with the canvas's semantics and defaults. Any other type, action, scaling or attribute leaves
that element out and is named once in the console. It is torn down with the chooser panels by
the library's reload sentinel, and a pane never calls back into Lua.

The root chooses, in `previewPaneBackend` beside `wireSwiftChooser`, and no plugin and no line of
`lib/previewpane.lua` names a backend. A pane gets the native one only while the swift provider is
the chosen one and its library is loaded, which is fixed for the session, and the canvas one
otherwise, wrapped by the default provider's `paneBackend`. That wrapper is the canvas
counterpart of `chooserHosting`. On every place it matches the pane's rect to the preview pane rect a
canvas chooser that spans one last reported, and while one matches, the pane's content is drawn
inside that chooser's own canvas, shifted into the pane's region and clipped to it, and its
surface list is dropped, since the chooser's surface already spans the canvas, the gap and the
pane as one shape with a hairline of the border role between them. When none matches it draws on
a canvas of its own as before, and a panel, which passes a window, is never hosted. It applies
whenever the native pane is not used, so a swift provider that fell back to the canvas view hosts
its pane too. The two windows could not simply overlap, because the chooser's canvas stands at
the popUpMenu level above a pane's floating one and its spanning surface would cover the pane.
`test/panebackends.lua`
drives one pane over both backends with the same describer and painter, and pins that the native
one is handed the very content list the canvas paints over its surface, and for a scrolling pane
that the canvas one scrolls as it always did while the native one gets the full height content
unshifted, scrolls through the library and keeps its place across a redraw of the same content.
It also pins the canvas wrapper, hosted on a spanning list's preview pane, on its own canvas
anywhere else, never for a panel, and hiding what it left when it moves between the two.

## CanvasPanel, the same two backends

`lib/panel.lua` is the second consumer of that contract. It keeps every rule it owns, placement,
sizing, reveal timing, the surface style resolved for the current half, and reduces each show to
the surface and the content shifted by its padding, then places, renders and shows a backend the
root injects through `CanvasPanel.configure({ backend })`. With none injected a panel draws
nothing and says so once. The root's `wirePanelBackend`, beside `previewPaneBackend`, hands it a
factory that asks `previewPaneBackend` at each panel's first show, so a panel follows the chooser
that serves exactly as a pane does. A panel calls the factory with a second argument a pane never
passes, its window, `{ level, onClick, activates }`, and `isShowing()` is the one backend method
only a panel asks. On the canvas this makes the very hs.canvas the panel used to make, at its
level, popUpMenu unless it says otherwise, with a mouse callback only for content that answers
`onClick`, and with hs.canvas's own click activation left on. On the native backend it is a
`PaneConfig` window in `native/Pane.swift`, never drawn into a chooser's window, at the panel's
level, ordered front on every show as hs.canvas is, never key, never main, never activating, click
through without `onClick`, and with it a mouse up is hit tested against the elements built with id
and trackMouseUp and the id, or `_canvas_`, goes to a Lua function the library holds for that panel
alone. The surface becomes glass at its corner radius, which follows the system appearance, while
the content's colours come from the kit on each show as before. The users are the cheat sheet
behind every leader sheet and the message, colour and report toasts in `root/compose.lua`, all
centred, and only the report toast takes a click. `test/panelbackends.lua` pins that the canvas
backend draws what the old code drew and that the native one is handed the same lists, and
`test/swiftpane.sh` pins the panel window, its hit test and its drawing at backing scale 2.

## The swift chooser, the engine under a native panel

`swift` is the third picker provider, beside `default` and `legacy`, and it is the chooser engine
composed with a native view rather than a second set of rules. `lib/chooser/providers/swift/init.lua`
composes `lib/chooser/engine/init.lua` with `providers/swift/view.lua`, and the view is a Humble
Object over a Swift library whose sources are `providers/swift/native/`. The library draws a
nonactivating panel that becomes key without activating Hammerspoon, on `NSGlassEffectView` where
the system has it and a visual effect view where it does not, with a native `NSTextField`, an
`NSTableView` list and an bottom bar of two floating glass groups with its info pane, see the
bottom bar section of `docs/DESIGN-UI-KIT.md`. The Lua view turns the engine's scene
into plain data, colours, fonts, sizes, the radius and the space steps from the kit's tokens and
every rectangle and row metric from the engine's geometry, so neither half writes a colour or a font
by hand, and the panel sits exactly on the canvas rect with the preview pane beside it, which is
drawn on the panel's own glass beside the list, see the preview pane section above, and every
CanvasPanel is drawn on glass by the same library while it serves, see the CanvasPanel section. The native list owns its scroll and its highlight. The arrows,
the pointer and a trackpad move them in AppKit, and Lua hears both afterwards, coalesced, and sends
either back only when the engine moved it, a new list or a list key. Every key or press Lua acts on
first flushes what it has not heard, so Return chooses the row on screen. Icons follow the scroll too. The list
asks Lua for the icons of the rows on screen and of the rows its velocity is carrying it into, a
dozen at most per ask, during a scroll as well, and an idle prefetch fills the rest. A cursor update
ends at the list, since setting the cursor on every frame of a scroll went through the
accessibility cursor generator and was a third of the main thread. `perf` on the provider module
starts and reads a probe of main thread stalls and slow Lua calls, `Perf` in `native/Perf.swift`. `decisions/olm-chooser-performance.md` has the
measurements and which of the faults fixed here the canvas and legacy choosers still carry, read it
before changing how any chooser scrolls, draws icons or measures text. Swift runs
the view contract's key order, asking Lua synchronously before its field edits, and hands each key
over as its event's bytes, which `hs.eventtap.event.newEventFromData` turns back into the event the
engine reads. A press outside the panel is heard by event monitors and decided in Lua against the
canvas view's own rects, a press in the preview pane keeping the list and asking the panel for key
again, and losing key never hides it. A scroll over the preview pane is claimed by a scroll wheel tap
the Lua view runs while it is up, as the canvas view's mouse tap claims it, unless the panel's
window holds a shown native pane, which scrolls itself. Only the Control keys
the canvas field keymap reads reach the native field, named once in `providers/swift/fieldkeys.lua`,
and every other Control chord is a leftover, so Cocoa can never put a line break in the field. The
provider's `uses` answers from the same file, and the root checks list keys against the provider
that serves.

It builds itself. `lib/swiftbuild.lua` compiles `native/` with the `swiftc` inside the command line
tools into `~/.olm/cache/swiftchooser/`, the file and the Swift module named by a hash of every
input, since a loaded image is never unloaded and a rebuild under the same name would never be
seen, and `package.loadlib` loads it into Hammerspoon's own process. A successful build removes all
but the newest three libraries of the name. The compiler is `swiftc-clt` in `root/manifest.lua`,
resolved through the dependency door, rather than `/usr/bin/swiftc`, a shim that raises Apple's
install dialog when the tools are missing. Before anything runs, `swiftbuild.toolchain` checks what
`src/install-xcode-clt.sh` calls present, clang beside the compiler and an SDK for the running
macOS, on disk only, and without them the default chooser serves with one console line. A panel
belongs to the Lua state that made it. The library's module table holds a sentinel userdata whose
`__gc` stops, hides and forgets every panel and the callback when that state closes, which
LuaSkin's `destroyLuaState` does with `lua_close` on every reload, whether or not the next state
loads this library again, and a callback is refused whenever the main Lua state is not the one it
was registered on. The provider decides once, at configure time, because the one shared picker is
built at startup. A library already built for the current sources serves the session. Without one
the build starts in the background, the default provider serves, one console line says the swift
chooser takes over from the next reload, and a failed build or load serves default and logs the
error.

It is handed no focus hold. The canvas never takes key, so the default provider is handed
`lib/securefocus.lua`'s hold, which shows a hidden `hs.chooser` over a password field, and that
would take key from this panel. The swift provider loads its own copy of the engine, so the default
provider's copy keeps the hold for the fallback. Whether typing reaches the panel while another
application holds secure input is measured live, not assumed.

Olm.app draws with this chooser's look, `docs/PLAN-STANDALONE.md` rule 9. `M.look` builds an
engine over a view whose native table only records, `View.detached`, and has it describe each half,
`Engine:describe`, which runs the restyle and the place a show runs and shows nothing.
`test/look-record.lua` records the result, and Olm.app builds the same look with its own model,
`app/Sources/OlmLookModel`, held to that recording. `native/Fields.swift` is the one list of field names
a style, a placement and the motion are read by, through `LuaFields` here and `JSONFields` in the
app, so a field added to `restyle` or `place` is added there once and both sides read it. The app
places the rectangles with its port of `geometry.resolve`, which `test/fixtures/chooser/geometry.json`
pins, so a change to that file's arithmetic records the fixture again and the app's port follows.

To try it, set `chooser.provider` to `chooserProviders.swift` in `settings.toml` and reload,
then reload once more when the console says the library is built. The shipped value stays
`default`. `test/swiftview.lua` drives the Lua view under the engine over a fake library and pins
the fallback, and `decisions/olm-swift-chooser.md` has the measurements and what was turned down.

## Motion, one way every native surface comes and goes

Every surface the swift library draws, the chooser, the info pane and the actions pane, a preview
pane in a window of its own, the cheat sheets and the toasts, fades in rising a few points and
growing from a hair smaller, and fades out travelling half as far. The info pane and the actions
pane are their bar group growing instead, a `ShapeMotion`, always above the bar. The pane's glass
stands at its full size the whole way, since glass draws its blur, rim and shadow by its size, and a
mask on the pane's own layer grows from the group's rect out past the pane's edges by the room its
shadow takes, its corner carried from the group's to the pane's, on `paneCurve`, and shrinks back
on `paneCloseCurve`, an ease out so a close moves the moment Escape is pressed. Alongside it, on a
linear clock, the pane fades in over its group in `paneFade` while the group fades out under it,
and the pane's content crossfades in after, so the first frame is the group and the bar never
shows two glasses. A group is hidden while its pane covers it and is never lit by the pane, and the
right side keeps its parts while its pane is open, so a shortcut opening a pane flashes no
highlight and no width. Closing reverses it, the shape onto the group and then the fade off it.
The mask is stepped once a display frame by a display link, a timer where the window is on no
screen, the one motion on the main thread. The chooser's window widening or narrowing as a preview
pane arrives or leaves while it is up is a `ReshapeMotion` over `reshape`, the window's real frame
stepped on a display link, so the shadow, the outline and the glass's edge are the system's for
every frame and the main thread stays free between frames, so a close or a list's key is heard mid
motion, a close fading out from where the window stands and another shape turning it from there.
A pane closing stays drawn until the window has narrowed over it. A list that fits its rows, `fit = true`, grows and shrinks its window's height the same way, laid out once at the taller shape with the bar and the fade under the list stepped with the bottom edge, on the kit's `fitCurve`, which eases out only so the edge moves the moment the rows land, `docs/DESIGN-FIT-HEIGHT.md`. No plugin sets a height, and `rowCount` is refused. A list switch that changes the
right group's actions morphs the group, `BarMorph`, its width and its crossfade on the same
`reshapeCurve` and length as the window, and on the window's own steps while it reshapes. The small group still reads clearer and its shadow
lighter than the open pane's, which is macOS drawing glass by size, accepted.
The look is the `motion` block of
`settings.toml`, which reaches the kit's `motion` tokens through `root/uispec.lua` and the
library once at load, through the view's `attach` and `setMotion`, so a change is one edit and a
reload and reaches every surface, and the Swift sources hold no number of it, the rule every size the
library draws with keeps. Its timings are two groups of one number each. `show` is every showing
and hiding, flat, the window's `open` and `close` and a pane's `paneOpen` and `paneClose`, and
`paneFade` is 0.3 of it, spread by `root/uispec.lua`, where one of those keys set in settings wins
over `show`. `reshape` is the expanding and contracting, the window and the bar's morph beside it. `native/Motion.swift` is the only code that animates. A view goes through `Motion.appear` and `Motion.disappear`, a window
through a `WindowMotion`. It is all Core Animation on the render server, so a list busy right after
it shows still plays its fade, and never a window's `alphaValue` animator, which AppKit steps on the
main thread. Every window fades out in place, takes no pointer and answers that it is down from the
moment the fade starts. The chooser stays key while it fades, since its glass would darken the
moment it gave key up, so a key it hears then is passed to the application in front through
`Motion.passOn`, and a key typed or posted as it closes still lands there. A duration of zero comes
and goes at once. The dry
gate refuses a window ordered, an alpha set or an animation built anywhere else in the library,
`test/drygate-motion.lua`, `test/swiftpane.swift` pins the coming and going, a fade cut short and
the keys passed on, and `decisions/olm-swift-chooser.md` has the history. The canvas
chooser and the canvas backend do not animate. A plugin never meets any of it, since it puts nothing on screen itself, it hands
rows to the stage, a preview to the preview pane and a message to the `notify` word, and the dry
gate refuses a surface a plugin opens on its own, `test/drygate-surfaces.lua`.

## Secure notice, a held leader pressed under secure input

A held leader is a function key read by the ChordKey tap, deaf while any application holds secure
input. `lib/securenotice.lua` claims each held leader's function key in use as a plain `hs.hotkey`
while secure input is on and nothing while it is off, and a press draws one message through the
root's `notify` naming the holder, read from `ioreg` declared in `root/manifest.lua`. The output is
read as it streams, since `ioreg` writes more than a pipe holds and blocks otherwise. A posted key
fires no hotkey, so a live check calls the press handler rather than posting F18.
`test/securenotice.lua` pins it over fakes, and `decisions/olm-leader-keys.md` has the
measurements.

## Icons, the SF Symbol source renders out of process at the screen's scale

The engine in `lib/icons` and its two sources are described in `decisions/olm-icons.md`. What an
agent needs to keep true is where the sf source draws and its pixel rule.

Hammerspoon's process never runs JXA, for an icon or for anything else, and the dry gate refuses a call of `hs.osascript.javascript` or `hs.osascript._osascript` anywhere in the spoon, `test/drygate-jxa.lua`. The clipboard's file reader leaked the same way until 2026-10-29, and reads a copied file's real path off the pasteboard now. Calling `hs.osascript.javascript` for a symbol
leaks a JavaScriptCore context group per call, which grew the process past 1 GB, so the sf source
keeps every picture as a PNG in the storage cache directory for icons, `sf-<symbol>-72pt-w<weight>-<scale>x-
<rrggbbaa>.png`, and loads it from there. A missing one answers nil and pending, which the engine
does not cache, and joins a queue that one `osascript -l JavaScript` run renders through `hs.task`
in the background. The tool is declared in `root/manifest.lua` and its path comes from the door.
When a run finishes, the root calls `iconsChanged` on every chooser provider, which repaints the
lists on screen. At load the root hands the source every symbol the manifests declare. Never call
`hs.osascript` or `hs.execute` from an icon source, and never wait for a render on the main thread.

Every list row's symbol looks the same wherever it is drawn, semibold and in the foreground colour
a row's title is drawn in, stated by Milos on 2026-11-16. The weight is one token of the look,
`stroke.symbol` in `lib/ui/style.lua`. The root hands it to the sf source, and the swift provider's
style carries it as `symbolWeight` to the swift list and to Olm.app, so there is one value to change.
A symbol standing beside text is drawn another way, Milos's call on 2026-11-19. In a key cap, a
floating pane line and the bar's info icon it is one more glyph of that text, `Crisp.symbol` in
`native/List.swift`, at the text's size and weight, in its colour, the way a menu item draws one.
The engine names it, `symbol(spec)` answering the name where the source drawing a spec declares
`system`, the sf one, and the swift view sends that name in place of a picture, to its own panel
and to Olm.app's share alike, so its lines are as heavy as the letters beside it at any size. The
canvas chooser still draws a pane's symbols as the sf source's pictures.
No plugin and no surface picks a weight or a colour of its own for an icon, and on the Swift side
the dry gate's look rule, `test/drygate-swiftlook.lua`, refuses one, stated by Milos on 2026-11-18.

A symbol is drawn by the script into a square bitmap that is 72 points on a side and 72 times the
scale in pixels, with its size in points written into the PNG, so the image
`hs.image.imageFromPath` loads reports 72 points and carries more pixels. The scale is the largest
`scale` among `hs.screen.allScreens()` current modes, at least 1 and at most 4, read on every draw.
`hs.image:setSize` in its default form changes the size in points and keeps the bitmap, so sizing
the result to a row's points never costs pixels. The scale is in the file name and is the source's
`variant`, so a picture drawn at 1x is not served after a 2x screen is attached. The cache
directory is safe to delete, which costs one run. Do not draw the symbol through an `hs.canvas`
snapshot again, its pixels follow the canvas and not the screen.

The swift chooser's view resolves a row's icon only from a page above the viewport to a page below
it, read from the list model the engine moves on every native scroll, the way the canvas list
resolves an icon only for a row it paints. Resolving every row when rows are sent is what turned
one launcher open into a render of the whole catalog. The emoji source is not affected, since it
draws through `hs.canvas` with no JavaScript and the default chooser paints a glyph as a text
element.
