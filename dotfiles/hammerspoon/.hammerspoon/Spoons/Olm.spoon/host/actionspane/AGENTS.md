# ActionsPane.spoon

The decision trail for this spoon. Cross cutting material stays in the hammerspoon
AGENTS.md, which links here.

## What it is

The measurement phase eight's actions pane is built on, packet one of three, and the panel
itself, packet two, the chooser it opens a chord away from a chooser already open. A panel
lists a chooser's verbs and never its navigation, and before packet one that distinction did
not exist anywhere in this repository, every binding in a context was one
undifferentiated shape. verbsIn answers the one question a panel needs answered, given a
context's bindings, which of them are verbs, the things a person forgets the chord for,
rather than navigation, the shared moving up and down, inserting, closing, and scrolling the
preview that every context already carries, and the panel's own chord besides, since a panel
must never list its own way in among the verbs it offers. decorate, toggle, and isOpen,
packet two's own additions, are the panel itself, described from "The panel itself, packet
two" onward below.

## What a kind is, and why the set is named rather than written as a string

A kind is one of exactly two answers, navigation or verb, and obj.kinds is where both
live, obj.kinds.navigation and obj.kinds.verb. Two members, closed. Navigation, since
packet two, means every binding the panel does not list, not only the eight shared moving,
inserting, closing, and scrolling actions packet one named but the panel's own chord too,
joining that same kind rather than earning a third member of its own.

Writing them as a named set rather than as bare strings scattered through the composition
root and this module is the same named values rule the rest of this configuration already
follows for a predicate name, an app key, and a shortcut kind. The alternative is every
caller agreeing by hand that the word is "verb" and not "verbs" or "action", with nothing
to catch the day one of them drifts. Referencing obj.kinds.verb instead means a
misspelling is a nil field rather than a string that quietly matches nothing.

That protection stops at spelling. verbsIn carries one branch for verb and one for
navigation and nothing else, so a third member added only to this table would not be
handled for free, it would fall into the same branch an unclassified action already falls
into, dropped and reported as a defect. Growing this set to three members is a new member
here and a new branch in verbsIn together, never one without the other.

## Why the classification is the root's, and not the plugin manifests'

The design says the kind is stamped by the host, from a named set, per the named values
rule. Read that as the host, this module, owning the set of possible kinds, and the
composition root owning the map from an action name to a kind, since init.lua already
keeps contextActions, the one place that knows what every action name means. Putting a
kind field on each of the sixty odd bindings in the plugin manifests by hand would repeat the
same word forty times for navigation alone, and the twelve contexts would drift against
each other the moment somebody added a thirteenth without remembering to stamp it there
too.

So the plugin manifests stay the pure data it already claims to be, this module names the two
possible answers, and the composition root's own actionKinds table, written beside
contextActions, is the concrete policy joining an action name to one of them. Adding an
action still costs exactly one line in that table, and a load time completeness check,
also in the root, warns by name for a binding whose action has no entry there and for an
entry no context uses any more, so a gap is visible rather than found the day the panel
draws a row wrong.

## Why an unclassified action is dropped rather than kept

verbsIn answers three ways to an action, keep it as a verb, drop it in silence as
navigation, or drop it with a warning naming the action, the third case covering deps.kindOf
answering nil or answering something that is not a member of obj.kinds at all.

Dropping is the safer of the two answers open to an unclassified action, because the two
mistakes it could be do not cost the same to get wrong. Keeping an unclassified action that
turns out to be navigation breaks the panel's whole promise, a navigation row silently
present in a list that swears it never lists one. Dropping an unclassified action that
turns out to be a verb only goes missing, and it goes missing loudly, one warning naming
the action, which is enough for whoever reads the console to find it and add it to
actionKinds. A defect that announces itself and is one line to fix beats a defect nobody
sees until they wonder why a chord nobody remembers still works.

## Why this module knows nothing about needs, when, or an open chooser

verbsIn takes a context's bindings and nothing else. It never asks whether a binding
applies given a needs field, never asks whether its when predicate currently holds, and
never asks whether any chooser is even open. Those filters already exist in the
composition root, named bindingApplies and bindingActive, and composing them with this
module is a later packet's work, not this one's.

That later packet has since happened, on the other side of the seam rather than in here. The
rows a person actually sees now come from `lib/hints.lua`'s `rowsFor`, injected as `deps.rowsFor`,
and that function asks the live gate as well as the kind, so a verb whose `when` is currently
false is no longer offered. `verbsIn` is untouched and stays untouched, for exactly the reason
the next section gives. The correction was owed the moment a picker grew a page whose two entry
verbs are gated off, since the panel was listing two rows that did nothing, and it belonged in
`rowsFor` because that is the function whose gate the hint bar, and now the bottom bar's
`bottomBarModel`, already read the same answer from. Since the bottom bar landed the panel also
listed the primary and the secondary right after Back, with the same live labels the bar shows,
until 2026-12-01, when Milos ruled that a row repeating a key the bar already shows has no reason
to be there, so the panel lists neither.

Keeping them out here is what makes verbsIn a statement about the declarations themselves,
a fact that only changes when a manifest or actionKinds changes, rather than a
statement about a moment that could answer differently from one call to the next with
nothing in the source having moved. That is exactly what test/inventory.lua's own
actionspane section leans on, since it can only be a stable measurement, checked byte for
byte across three separate runs, if the function underneath it never asks a question whose
answer depends on the clock or on what happens to be on screen.

## Why the snapshot section is unfiltered, and stays that way

test/inventory.lua's actionspane section calls spoon.ActionsPane:verbsIn directly against
each context's raw bindings, with no needs filter and no live predicate layered on top, on
purpose and permanently. A later packet may add exactly that filtering to the panel itself,
narrowing what a person actually sees when one context's needs are not met on this
machine, but it must never narrow what this section measures, since the two numbers answer
different questions. The panel's live filtered count can legitimately differ from one
machine to the next depending on what needs happens to resolve to today. The section's
unfiltered count can only differ when the classification itself changes, which is the one
thing packets two and three of this phase are not allowed to touch, since neither of them
changes what a verb is. Filtering this section to match the panel would make the golden
file start answering the wrong question, one that changes for reasons that have nothing to
do with a defect in the classification.

## Why it is a configured singleton and not a factory

There is exactly one classification policy for this whole configuration, the one
actionKinds describes, so there is exactly one instance, colon called, in the shape
host/launcher and host/queryscope already use. lib/registry.lua is a factory, M.new,
because a registry is state a config might reasonably want more than one of. Nothing here
is state at all beyond the two injected functions configure stores, so a factory would be
a second way to build a thing this configuration only ever needs once, with nothing to
show for the extra layer.

## The panel itself, packet two

Packet one built only the measurement, no panel, no chord, no visible change. Packet two
builds the panel a chord opens, a chooser opened by its own key, showing that chooser's own
verbs and nothing more. decorate, toggle, and isOpen are what packet two adds, on top of the
classification packet one already built, and both packets stay in this one file since there
is exactly one panel for this whole configuration, the same reason kindOf and verbsIn are a
configured singleton rather than a factory.

## The decorator shape, and why it installs at one seam rather than at twelve call sites

The chooser atom is the one component this whole configuration already shares, a factory,
Chooser.new, called twelve times, once per context, each handing in its own rows,
intercept, back, onSelect, onHighlight, and onClose. A panel that needed a plugin to opt in
would be ten edits today, since only two of the twelve pass intercept and only one passes
back, and a silent gap the day somebody adds a thirteenth chooser and forgets it.

So the panel is a Decorator over that one component, wrapping the same six functions rather
than replacing any of them, installed through decorate, one function handed to
Chooser.configure and called once for every instance the facade builds, right after
the provider's new returns and before new hands the instance back. Every chooser behaves exactly as
it did whenever the panel is closed, which is almost always, and no file under
Spoons/Olm.spoon/plugins is edited and none of the twelve consumers learns the panel exists.

This rests on two small additions to the atom itself, made first and used by nothing until
this module reached for them, Chooser:selectedRow and Chooser:selectRow, the plain public
counterpart of selectedItem, and the decorate option on Chooser.configure. The atom stored
config.rows once at construction with no setter and answered the highlighted row number
from nowhere outside itself, so a panel that needed to put the highlight back where it
found it, on a row number rather than an item, needed both before it could exist at all.

## What each wrapped function is for

decorate wraps six functions on the config table the provider's new was handed, and every wrapped
closure checks self._openInstance against the one instance it closes over on every call,
since eleven of the twelve decorated instances are not the open one at any given moment and
must behave exactly as they always did.

rows is the swap, and there is no other. While the panel is open on this instance the
supplier answers the panel's own rows instead of the tool's own.

intercept answers a chosen row. Absent on ten of the twelve consumers today, file search and
the launcher being the two that already pass one of their own, so decorate supplies one
where there was none and falls through to the original where there was, exactly the way an
original intercept keeps a tool's own drilling in behaviour once the panel closes again.

back answers Backspace on an empty field, one of the two ways out of the panel, the other
being choosing its own Back row through intercept. Absent on eleven of the twelve, only the
launcher passing one of its own, same treatment.

onSelect should never see a panel row at all, since every chooser here runs in filter mode
and intercept answers before a row is ever allowed to complete. Reaching onSelect with the
panel open is a defect, not an absence, so the wrapper warns naming the row instead of
calling the original, which would otherwise treat a panel row as one of the tool's own items
in silence.

onHighlight is deliberately not called at all while the panel is open, rather than an
omission. The item a preview pane was already showing is exactly what a chosen verb acts
on, so leaving the preview on it is more honest than blanking it or describing a menu row as
though it were a file.

onClose is where the panel's own state clears, whatever tore the chooser down, escaping,
clicking away, or the tool closing itself. Without this an escape out of an open panel would
leave the state set, and the next chooser opened anywhere would come up already showing
stale panel rows, the worst failure available here.

## Why the field is captured and restored too, not only the rows

The field is as much a part of what the panel swaps as the rows are, and a first pass here
missed it, caught in review rather than by a gate, since the fake instance the unit cases
drove had no query to get wrong. toggle now captures instance:query() beside the item and
the row, and clears the field before its own refresh(true), so the panel opens on its full
list rather than one rebuilt against whatever the tool's own query already held. Without
that clearing, opening the panel on a chooser somebody had already typed into, the ordinary
state for file search or the clipboard rather than an edge case, rebuilds against that text,
almost nothing matches a panel title, and the panel comes up empty, the one thing the
design says it must never do, on the single most common path there is.

The same field also has to come back on the way out, and before the row, not after. Once a
verb is chosen the atom rebuilds the tool's own list against whatever is CURRENTLY in the
field, which by then may be text typed to find that verb inside the panel rather than what
the tool's own list held when the panel opened. Restoring the row first and the field second
would put the highlight back by number into a list built against the wrong query, a row that
happens to sit there rather than the row the panel was opened over, silently. So the field is
restored first, synchronously, and the row second, deferred, see _leave below.

## Why the highlight is captured and restored, not merely left alone

toggle captures the highlighted item, row, and query the moment it opens, and every way out,
through the shared _leave described next, restores the row through instance:selectRow before
running anything. The reason is the design's own argument for why the panel and the chord
must never disagree about what a verb means. Running an action against whatever the panel's
own list happened to leave highlighted, its own first row rather than the row the chord would
have acted on, would be a second, quieter definition of a verb living beside the first one.
Restoring the row is what lets deps.run reach through exactly the same contextActions entry
the chord itself runs, against exactly the row the chord would have acted on, so the two
cannot disagree about what a verb does the way they already cannot disagree about what a
verb is called.

## _leave, the one place every way out ends

There are four ways out of the panel, Back chosen through intercept, Backspace through back,
a verb chosen through intercept, and the chord toggling the panel closed again, and all four
owe the chooser the exact same thing back, the field restored and the highlight on the row
the panel was opened over. A first pass built that restore carefully for the verb path alone
and left the other three dropping the highlight to whatever refresh(true) leaves it on, the
first row, which review caught rather than a gate, since nothing exercised more than one way
out at a time. _leave is the fix, one private method every one of the four calls, so they
cannot drift from each other the way three of them already had from the fourth.

_leave restores the field synchronously, before it returns, since setQuery on the atom only
sets the text and asks nothing to rebuild on its own, so whichever rebuild runs next reads
this restored field rather than whatever the panel's own query was left on. It then defers
restoring the row, for the same reason _choose's own restore already had to be deferred, see
below. Back and Backspace both close the panel with no action to run once the row is back,
and a chosen verb closes it and runs deps.run once the row is back too, exactly the same
contextActions entry the chord itself runs.

The chord path is the one exception, and toggle carries it rather than _leave. Intercept and
back both earn an automatic rebuild the moment their own handler answers true, since that is
what _intercept and _back in providers/legacy.lua do next. The chord closing the panel answers
neither, so nothing rebuilds it for free, and toggle runs instance:refresh(true) itself, right
after _leave hands back a restored field, so the chooser shows the tool's own list again
rather than sitting on stale panel rows while every wrapper here already believes the panel is
closed. Without that explicit refresh, pressing Return next would fall through the now closed
intercept, complete as an ordinary selection, and reach the tool's own onSelect, the exact
warning decorate's own onSelect wrapper prints, which is how review found this one, the
warning firing being the proof the state and the screen had disagreed.

## Why the deferral cannot be removed

_leave schedules the row restore, and _choose's own action with it, on a continuation,
self._defer defaulting to hs.timer.doAfter(0, ...), rather than doing either synchronously
before returning. This looks removable and is not. _intercept and _back in providers/legacy.lua
both call refresh(true) on the instance the moment their own handler answers true, and they do
that AFTER the handler has already returned, which is exactly what decorate's own wrapped
intercept and back are. So anything _leave did to the highlight synchronously would be undone
a moment later by that very rebuild, since refresh(true) resets the highlighted row to the
first one. Answering false instead, so the row completes on its own, is not available either,
since that tears the chooser down, and several verbs, browsing into a folder chief among them,
must leave it open. So the restore has to run after that rebuild, on a fresh runloop tick,
which is the only order that works, and the deferral is that order's one door. The chord path
gets no such rebuild for free, toggle runs its own refresh(true) instead, but the row restore
still defers through this same _leave rather than toggle carrying a second copy of it
synchronously, since sharing the one function across all four paths is the whole point.
self._defer exists only so a unit case can hand in a synchronous stand in and read the
continuation's own effect back without a real wait, the same reason self._log exists, and the
composition root never sets it.

## decoratedCount, and why a green panel is not proof of a decorated one

Every finding above was invisible to every gate this phase already had, since the plugin manifests,
the panelrows section, and the unit cases all describe what the panel WOULD show, never
whether decorate ever actually ran on the chooser in front of a person. A chooser built before
Chooser.configure installed the decorate seam, or one that stopped going through the Chooser
facade entirely, would leave the panel silently dead on it with every one of those still
reading correctly. decoratedCount is the answer, a public method counting self._instances,
needing no configure the same reason decorate itself does not, since recording an instance is
a fact about construction rather than about the classification policy configure injects.
test/inventory.lua reads it live, and it names twelve today, one per chooser this
configuration builds, and would name fewer the moment that stopped being true.

## The hosted path, phase eight's fourth packet

A hosted list, a tool's own rows drawn inside the launcher rather than in its own picker, is
under the launcher's Hyper context, so its bindings are the shared navigation and nothing else.
Before this packet a hosted file search list could not offer reveal or copy path at all, since
the chord that runs either lives in a context that is not live there. This packet is the gap
closing, and it costs this module exactly two things, both additive and both already covered
above by the same "beyond passing the captured item through" line the do not change list of the
packet that built them draws around toggle.

**run gains a second argument.** deps.run now receives the item this module captured when it
opened, `self._capturedItem`, alongside the action's bare name, read into a local in `_leave`
before `_close` clears the field it lives on, the same reason `capturedRow` and `capturedQuery`
are already read into locals there. The composition root asks `spoon.QueryScope:verbFor(item,
action)` with it before falling through to its own ordinary action table, contextActions, so a
row from a scope that declared a verb for this action runs that verb instead. A row from a
tool's own real picker is never a scope row, so it answers nil by construction and the ordinary
path is untouched by being asked second. This module still learns nothing about QueryScope,
about verbs, or about hosting, it only hands back the one piece of state it already held.

**rowsFor and toggle gain an optional second argument, hosted.** Passed straight through from
toggle to _buildRows to the public rowsFor to deps.rowsFor, unexamined at every step, so the
root's own rowsFor can filter a hosted context's verb rows to the ones a scope actually declared,
without this module learning what that means. Their chords once carried the tool's name after
them, Return in Text Case, and Milos had that dropped on 2026-10-30 as noise. A hosted row now
shows a chord only where pressing it works, Return on the primary, and none on any other verb,
whose chord belongs to the tool's own list and does nothing while the launcher hosts it. Absent or false answers exactly what toggle and rowsFor always answered, the
ordinary rows for a context genuinely showing its own picker. test/inventory.lua's own
hostedrows section asks the public rowsFor for every context with hosted true and nothing open,
the same reason contextName itself is an explicit argument rather than something this module
works out by asking a chooser.

Both changes are additive to existing call sites. A caller that never passes the second argument
to run, rowsFor, toggle, or _buildRows sees exactly the behaviour it saw before this packet,
since Lua answers nil for an argument nobody supplied and every new branch above treats nil the
same as false.

## A view that floats the panel, and why it then has no Back row

The swift chooser draws the panel as a floating pane over the list rather than in place of its rows,
which its view says through `floatsActionsPane`, asked through the engine's method of the same
name. Nothing in this module changes for it except one row. toggle asks the instance once, and
`_buildRows` then leaves out the Back row, the one row carrying no action, since a floating pane is
left by Escape and the list it would step back to never went away. The first verb is then the
highlighted row, so Return runs the primary as the bar says. The rows, the field, the highlight
and every way out are otherwise exactly as above, the view keeping the list's own rows on screen
behind the floating pane and drawing the panel's rows in it. Escape over a floating panel closes the
panel and not the list, through the engine asking the bottom bar model's `panelAction`, the panel's
own action name, so the engine never names it. The canvas chooser floats it the same way since
2026-10-30, in a floating pane drawn by `lib/chooser/providers/default/floatingpane.lua`. A view that answers
nothing keeps the Back row and the in place panel.

## Levels, sections and verbs that depend on the row

`docs/PLAN-ACTION-PANEL.md` made the panel programmable. A verb may name `applies`, `choices` or
`confirm`, and the panel asks the open list's plugin through `deps.call`, which the root answers
through the same surface adapters the dispatch routes every verb through. A verb whose `applies`
answers false for the captured row is left out when the panel opens, and one whose method raises
stays listed with a warning, since a verb hidden by a typo is worse than one shown. Choosing a verb
with `choices` or `confirm` replaces the panel's rows with a level, the root rows kept aside, and
the level's rows carry either `run` and a `value` or `cancel`. Choosing a `run` row leaves through
`_leave` with the value, so the verb runs against the restored row with its value, the root's `run`
handing the value to the plugin's method. A choice that says `on` is a switch of its own, each on
or off by itself, Browser Tabs' browsers the first, stated by Milos on 2026-11-16. It wears Olm's
checkbox pair, `checked` and `unchecked`, and choosing it runs the verb with its value without
leaving, then asks the level again, so the pane stays on it and several are set in a row. Olm.app's
actions pane does the same for a hosted list. Cancel and Backspace on an empty field step back to the
root rows through `_stepBack`, which leaves the panel only when no level is open. Escape still
closes the whole panel. `levelTitle` answers the verb whose level is open, which the bottom bar model
carries as `panelTitle` so the floating pane heads the level with it. Sections are ordered in
`lib/hints.lua`'s `sectioned`, so the canvas chooser lists the same order with no headings.


## A key a row shows chooses the row

Since 2026-11-03 a key pressed while the panel is open, whose action the panel lists at its top
level, chooses that row through `chooseAction`, the root's `claim` in the dispatch table asking it
before the list's own handler runs. Before, the list's handler ran against the highlighted panel
row and a field key was inert, so a chord the row displayed did nothing. `chooseAction` goes
through `_choose`, so it is exactly choosing the row, and runs its own `refresh(true)` as `toggle`
does, since a key earns no rebuild from intercept. Inside a level no key is claimed, since a
level's rows carry no action. The pane runs the verb only after `_close`, so the claim answers
false then and the dispatch table runs the verb, with no loop.

The primary verb is the one key never claimed, since 2026-11-03. Over an open pane it is Return,
so Hyper and I chooses the highlighted pane row at the top level and inside a level alike, through
the list's own `insertSelected`, which asks the pane's intercept as Return does. Claimed, it chose
the pane's primary row whatever was highlighted, and inside a level, where nothing is claimed, it
looked dead.

## A pane with no verb for the row does not open

Since 2026-12-01 `toggle` refuses to open a pane whose rows hold no verb for the highlighted row,
Back being no verb, and `hasRows` answers the same question while the pane is closed, which the
bottom bar asks through the root so Actions shows only where its key opens something. Both read
the same `rowsFor` and the same `_applies`, `_applies` taking the item explicitly so `hasRows` can
ask about the row under the highlight without capturing anything. `confirmAction` still answers
the key when the pane refuses, running nothing. Olm.app's stage does the same,
`decisions/olm-action-panel.md` has it.
