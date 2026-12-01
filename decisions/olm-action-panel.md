# Olm action panel

Status. The actions pane is programmable. A plugin's `surface.extra` row may carry a `section`,
an `applies` method, `choices` or `confirm`, and may leave out its key to be a verb of the actions
pane alone. Workspaces and Display Profiles apply on Return and offer the rest in the actions pane, and the
clipboard, Text Case, Emoji and File Search have a secondary. Phase 3a moved VPN, Tmux Sessions,
Speedtest, Caffeinate and File Search onto the contract. Phase 3b and phase four were dropped, so
the track is finished.

## Now

A plugin declares what its rows can do and Olm draws it. The fields live on `surface.extra`,
validated in `lib/surface.lua`, carried and ordered into sections by `lib/hints.lua`, and answered
by `host/actionspane`, which asks the open plugin's surface through the root for `applies` and
`choices` and opens a level for `choices` and `confirm`. A verb opening a level of its own tool
calls the new stage word `stagePush`. The root's dispatch forwards a value, so a choice reaches the
plugin's method as its argument. Keyless verbs live in a context's `panel` list, never in its
bindings, since every reader of a binding reads its key. The swift chooser's floating pane draws the
section headings and heads a level with its verb, and the canvas chooser lists the same order.

The root asks the plugin that owns the context the actions pane opened for, not whichever list is
showing, and hands it the row its tool made, through `QueryScope:payloadOf`, so a list hosted in
the launcher has its `applies` and `choices` answered by its own tool. A method the surface does
not have answers not found, and the verb stays listed. A choice may answer `enabled = false`, drawn
dimmed in the floating pane and choosing nothing, and the secondary may carry `applies`.

Return in Workspaces and Display Profiles applies the layout or the profile, decided by Milos on
2026-10-29, and Rename, Apps, Displays and Delete moved into the actions pane, Delete behind a confirm.
This track moves what plugins already do into the actions pane. New actions follow as separate pieces.

A key a row shows chooses that row while the actions pane is open, since 2026-11-03, through the dispatch
table's `claim` and `ActionsPane:chooseAction`, and a list is never left without a key for either
move verb, which `keymap.navigationProblems` reports as a keymap problem.

## Rejected

- **Keyless verbs as bindings with `chord = false`.** 2026-10-29. A binding's key is read by the
  keymap, the key remap, the hints, the leader sheets, the wiring and the field keys, about twenty
  places, and a binding with no key would have been a nil in each. A separate `panel` list keeps
  them out of every reader that does not need them.
- **Row dependence as a presentation member answering a set of verb names.** 2026-10-29. One
  function for all verbs drifts from the verbs it names. `applies` sits on the verb it gates.
- **Escape stepping back out of a level.** 2026-10-29. Escape closes, as everywhere else in Olm,
  and Backspace on an empty field steps back, as it does out of every pushed level.

- **`stays`, a choices level that stays open as the mark moves, phase 3b.** 2026-10-30, decided by
  Milos. Its two targets did not fit. Olm Plugins' toggles are its top level, the list itself, so
  there is nothing to move into a panel. Browser Tabs' Browsers level reads each browser's
  Automation permission in the background when it opens and adds rows under a browser to ask for
  it or to open System Settings, so a level of the panel would need to redraw when an answer lands
  and to hold rows of a different kind, which is a page and not a pick. It stays a page. What would
  bring this back is a list whose setting is a set of toggles and nothing else.
- **Verbs one plugin offers every other list's panel, phase four.** 2026-10-30, built, checked live
  and dropped whole by Milos. It was `provides.panelVerbs`, rows the root added to every panel and
  ran on the plugin offering them, used for Theme, Placement, Switch off plugin over a launcher
  row, and Show keys. On the Placement list the panel offered Theme, on Theme it offered
  Placement, and on every list all of them, none an action of the list in front of the person.
  The panel holds the actions of the plugin whose list it opens over, Return, Command and Return
  and its own verbs, and nothing another plugin puts there. Theme and Placement stay on their own
  launcher rows, switching a plugin stays on the Olm Plugins page, and the key panel stays on its
  own key and in the action bar.
- **The info pane covering the right side, or the actions pane the left side.** 2026-11-04,
  decided by Milos. The info pane had only the window as its limit and ran into Confirm and
  Actions in the launcher. The side that stays is on screen so its keys stay usable, so neither
  pane may cover it.
  Reopened 2026-11-04 14:46 by Milos, see the log. Cutting labels to stay clear read worse than
  covering the group for the moment a pane is open.
- **Widening the chooser so the info pane fits.** 2026-11-04. It would fix the launcher alone,
  about 11 points short, since the right side's width varies by list and the clipboard's is far
  wider, and the preview pane follows the list's width, so the window would grow twice over.
- **The chooser always as wide as the list and the preview pane.** 2026-11-04. A list with no
  preview pane would be about 970 points wide with stretched rows, and a list sets its own preview
  pane width, so there is no one number to hold.
- **Raising a pane above the bar when it does not fit beside the other group.** 2026-11-04,
  decided by Milos. It leaves an empty corner where the hidden group stood.

## Log

### 2026-10-29 19:08

Milos asked for the action panel programmable and done well, after it became a glass popover. A
read only survey of every plugin found that no plugin declared a secondary, only three declared
extra verbs, and nine built menus of their own that the panel could hold. He decided Return in
Workspaces and Display Profiles applies, and that this track is the contract and migrations, with
new actions later. Phase one built the contract, the levels, `stagePush`, section headings in the
popover and both plugins, and he checked it live. Display Profiles' monitor details, which lived on
the level Return used to open, became a Displays verb.

### 2026-10-29 19:16

Display Profiles' Return reapplies only the profile matching the attached displays, and runs
nothing on any other, since its own record says only that profile can take effect and the
engine's named apply would hand displayplacer monitor ids that are not attached. Milos accepted it
live. Phase two gave four lists a secondary on Command and Return, Copy in the clipboard through
the paste engine's own write so it never returns as a new entry, Copy in Text Case and Emoji, and
Reveal in Finder in File Search, which its f key also runs, so `lib/hints.lua` lists a verb on the
secondary's action once. The key goldens moved by exactly those Command and Return bindings.
Milos checked all four live.

### 2026-10-30 10:55

Phase 3a. Main had moved by one File Search commit, so the branch was rebased onto it and merged
with every gate green. VPN's provider page and Tmux Sessions' settings level each became one verb
with choices, Provider and Terminal, and the row at the foot of each list that led to them is gone,
so each list holds only what it lists. A backend or a terminal this machine lacks was a disabled row
on those pages, so a choice gained `enabled = false` rather than the not installed ones being
hidden. Speedtest's settings page became five choices under Run, Keep per network under History
beside Name this network, which opens its field through `stagePush`, and the two clears behind
confirms, each listed only when there is something to clear. The pane's paragraph explaining the
highlighted setting went with the page, and a choice carries at most a word or two of subtitle,
since the popover draws it where a chord goes. Caffeinate gained Stay awake for, half an hour to
eight hours with the clock each would end at. File Search's verbs on one entry name `applies`, the
secondary among them, which needed the secondary to accept the field.

Checking File Search found that the root asked whichever list was showing, which over a hosted
list is the launcher, and that a missing method answered nil, which the panel read as does not
apply, against its own comment. Hosted, Reveal, Copy path and Quick Look would have vanished. The
root now asks the context's owner and says whether the method exists. Wi-Fi's join was on the plan
and is its Return already, with nothing beyond it to move.
Milos checked all five live and approved them.

### 2026-10-30 12:00

Phase 3b was dropped by Milos, since neither of its lists fit. Phase four was built as verbs one
plugin offers every list, Theme, Placement, Switch off plugin and Show keys under an Olm section,
and loaded live. Milos found Theme and Placement offered on each other's lists and on every list,
which is navigation rather than an action, and then that the idea itself was not his. The panel
is the actions of the plugin the list belongs to, the way phases one to 3a built it. The whole of
phase four was reverted before any of it was committed, and the track ends with phase three.

### 2026-11-03 11:09

Hyper and J over Keep Awake's actions pane opened the emoji picker, while the same key moved
through the clipboard's pane. The pane borrows the move keys of the list it opens over, and Keep
Awake declares `nav = false`, so it bound none and the key fell through to its global meaning. Milos
asked for the guarantee to live in core so no plugin has to think about it. `lib/surface.lua` now
gives a list declaring no navigation both move keys anyway, gated on `actionsPaneOpen`, which the
root answers, and `lib/nav.lua` hands that gate to the leader and checks it for field keys, which
also stay live over the pane for the two move verbs. With the pane closed the keys behave as
before and the bar does not list them. Milos checked it live.

Keep Awake's Stay awake for verb, the preset spans in the pane, was then removed at his request.
A span is typed into the field, and with no verb of its own the list carries no Actions.

### 2026-11-03 13:36

Milos found that a key the actions pane shows on a row did nothing while the pane was open, and
only choosing or clicking the row ran it. Two causes. A field key, Command and Return on the
secondary's row among them, was inert over the pane by design since phase one, so Return and
Command and Return there chose the panel row, and a leader key ran the list's handler against
the highlighted panel row rather than the row the pane opened over. That earlier belief, that a
field key over the pane must be inert so the secondary cannot act on the wrong row, is corrected
here, since routing the key through the pane restores the row first. The dispatch table now asks
a `claim` before every list key, and the root answers it with `ActionsPane:chooseAction`, which
chooses the row the pane lists for that action, so the key does exactly what the row does, a
level included. The field's wrapped predicates let a binding through when the pane lists its
action. Nothing is claimed inside a level.

He also asked that a move key never be overlapped. Two defaults on one list slot were already a
keymap collision, so the gap was a person's `lists` entry taking j or k for another action or
freeing it, said only as a routine note while the pane over that list then lost its move key and
fell through to the global, the emoji picker on Hyper and J. `keymap.navigationProblems` now names
any list left without a key for either move verb as a keymap problem.

Adding a local in the root's composition function hit Lua's limit of two hundred locals and the
live config failed to load for a few minutes. The helper was inlined into the predicate, and the
dry gate's rename proof is what reported it.

### 2026-11-04 13:11

The info pane had no limit but the window and in the launcher ran over Confirm and Actions,
measured about 236 points against the 225 the matching rule leaves. Milos asked that both floating
panes follow one rule, mirrored by side, so a later change to it reaches both rather than being
decided per pane. `place` in `floatingpane.lua` is now written for a pane on the left and mirrors
its inputs and its answer for one on the right, and `floatingFrame` in `native/Panel.swift` is the
twin. Each pane stops the pad clear of the other group, or of the window's far edge with none. In
the launcher the legend's longest line now truncates, and shortening the legend's wording was left
as a separate question. `test/canvasfloatingpane.lua` pins the mirror and both stops.

### 2026-11-04 13:23

The legend's lines changed shape rather than being cut. Milos asked for the leader symbol first,
then its word, and the physical key on the right as key caps like every other line. A floating
pane line may carry `lead`, a chord drawn bare before the label, every lead taking the widest
one's room so the words line up, in `floatingpane.lua` and `FloatingPane.swift` alike, and
`kbd.physical` spells a held leader's key, caps lock by name and a right hand modifier as right
and its glyph. The widest legend line went from Super and its key in words to Super and two caps,
so the info pane fits beside the right side in the launcher again.


### 2026-11-04 13:31

The info pane's lines became a table of three columns at Milos's ask, the leader symbols, the
words and the keys, with the large space step between columns, every line taking the symbol
column once any line has a symbol, so Move Down lines up under Hyper. The Keys heading between
the legend and the keys is gone. Caps Lock draws as its symbol, from its SF Symbol in a key cap,
and every spelling of it that `kbd.named` meets is that one key, so it draws the same wherever it
is named. A symbol in a key cap is now rendered opaque and drawn at its colour's alpha, since the
sparkle drawn in a translucent palette colour read another shade than the glyphs beside it.

### 2026-11-04 13:42

Corrected the 13:31 entry's three columns. Milos meant two, the first left aligned and holding a
line's symbol and word, the second right aligned holding its keys, at least the large space step
apart. A line with no symbol, Move Down, starts at the left edge rather than under Hyper's word.

### 2026-11-04 13:45

A floating pane is sized as a table now. Its width was its widest line, so a long label beside a
short chord left a long chord on another line almost touching its own label, Close and its two
caps under Move Down in the info pane. It is the widest first column, the large space step and the
widest last column, in `floatingpane.lua` and `FloatingPane.swift` alike, so every label keeps the
gap from every chord.

### 2026-11-04 14:26

Reviewed the day's floating pane work and closed what it left open. Measured with the live kit,
read only, every list's info pane fits beside its right side at 480 points but the clipboard's and
file search's, which fit only because their bar spans the preview pane, at 960. With less room a
pane would have drawn its chords over its label, so Milos chose that labels give way first, down to
three body sizes with every chord whole, and only then does the pane pass the other group, never
the window's edge. The sparkle's colour was the alpha applied twice, measured 0.25 against the
glyph's 0.50 in the new swiftpane case with the fix taken out. The Swift half had no case for any
of the day's rules, and now pins the mirror, the least, the table, the lead and the symbol alpha.
The legend's builder moved from the root to `labels.leaderLegend` so it can be tested, and the kbd
checks to `test/kbd.lua`.

### 2026-11-04 14:36

The legend's leader symbols draw in the text colour and stand the small space step before their
word, Milos's call, rather than in a row shortcut's subtext colour a large step away, so a symbol
reads as part of its word. A bare key cap takes `strong` in Swift for it, and the Lua lead is
drawn in the text role.

### 2026-11-04 14:46

Reversed the stop at the other group and the least label width, Milos's call after seeing the
clipboard with its preview pane off. The info pane there cut Move Down to Move Do and both Scroll
Preview lines to the same Scroll Previe, and was drawn under the right side, which hid its esc
cap. A floating pane now takes the width its lines need, capped only at the window's edge less the
pad, the preview pane included, and stands over the other group when it is wider than the room
beside it. Both views draw the panes above the bar, the swift overlays reordered so, and a group
under a pane takes no press or hover, the canvas testing the panes first and swift's bar lighting
only a point the window hands it, since a tracking area reports the pointer whatever stands above.

### 2026-11-16 11:05

Found live in the Hyper and W list, a checkbox of the Browsers action closing the actions pane the
moment it was flipped, which the checkbox rule of the same day says never happens. The switch runs
its verb through the root's dispatch table, whose claim closes an open pane for any key that is
not the pane's own unless the pane says it is running a verb. A verb run by leaving the pane was
marked running, the switch's was not. It is marked now, with a case in `test/cases/actionspane.lua`
that fails without it. The Safari icons Milos saw vanish on the first flip did not come back in
several tries once the pane stayed open, so they are believed to be the redraw the closing pane
cut short, not proven.

### 2026-11-16 15:59

Status and Now were out of date in their words, not their substance. They named the host
`host/actionpanel`, which is `host/actionspane`, and called its parts the action panel and the
popover, words retired by `decisions/olm-names.md` on 2026-11-02 in favour of the actions pane and
the floating pane. Both now use the current words. The context's `panel` list keeps its name, since
that is still the identifier in `lib/surface.lua` and `lib/hints.lua`. Found by an audit against
the repo on 2026-11-16.

### 2026-12-01 11:20, the primary and the secondary leave the actions pane

Milos, trying Workspaces: the actions pane repeated what the list does on Return and Command and
Return, and Olm should settle that in the core rather than any list declaring around it, since the
bottom bar already shows both keys. `rowsFor` in `lib/hints.lua` now lists neither, so the pane is
Back and the verbs. It is the one function both choosers and Olm.app's share read, so every list
follows with no plugin touched. A list whose pane would hold nothing beyond those two already lost
its Actions through `dropIdleActionsPanes`, which is unchanged. While the pane is open Command and
Return now does nothing, since the pane lists no row for it, the rule every other list key follows
there. The entry of 2026-10-23 that put the two rows in the pane is superseded by this one.

### 2026-12-01 11:40, Actions shows only where the pane has a row

With the primary and the secondary gone, Milos opened the actions pane on a row no verb applies to,
New snapshot in Workspaces, saw nothing open, and asked why Actions was on the bar at all. Olm.app's
stage now asks, as the highlight moves, whether the pane would hold a row there, the same filtering
opening it runs, and leaves Actions off the bar and its key inert while it would not. The Lua
choosers, the fallback, still show it per list, and are owed the same rule. An earlier reading of
this session took Milos's "Hyper and O does nothing" for the Obsidian app key. It was this key, the
actions pane's, over an open list, which is why Olm.app's key log never held an O.

### 2026-12-01 12:30, the Lua choosers follow, Actions per row there too

Milos asked for the fallback to match. `bottomBarModel` in `lib/hints.lua` now asks
`deps.actionsPaneHasRows` and leaves Actions off the bar when it answers false, and keeps the list's
verbs out of the info pane there too, since none of them applies to that row. The root answers it
through `ActionsPane:hasRows`, which runs the same rows and the same `applies` the pane runs on
opening, against the row under the highlight, and resolves a hosted scope the way the open key does.
The bar's quarter second poll keeps it current as the highlight moves. `ActionsPane:toggle` no
longer opens a pane with no verb for the row, so the key is inert where the bar shows no Actions,
which is what Olm.app's stage does. The entry of 11:40 saying the Lua choosers were owed this is
answered here.
