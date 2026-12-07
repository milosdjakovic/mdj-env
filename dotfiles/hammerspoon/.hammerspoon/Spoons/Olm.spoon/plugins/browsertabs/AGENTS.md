# BrowserTabs.spoon

Why this spoon is shaped this way. The code sits beside this file, so this records the
decisions and not the lines. The provider spec deliberately lives in `contract.lua`, beside
the validation that enforces it, so a method list is never copied into prose here where it
would drift the moment the contract changed.

## What it is

Every open tab across every switched on browser in one list, the ones you have opened through this
tool leading in the order it opened them and everything else resting in its browser's own tab
order, each row carrying its browser's application icon so a tab's origin reads visually rather
than from its text. Choosing a tab selects it in its window, raises the window, and brings the
browser to the front. Which browsers are read is the Browsers action in the actions pane, where
each browser is switched on or off and shows whether it is installed, open, and allowed to be
scripted.

A tab row carries its browser's icon twice, as the picture and as `icon = { app = bundleID }`
beside it. Olm.app's list cannot carry a picture over the bridge, so it draws the application's
icon from the system by its bundle id, and without the second form a tab there would lose the
one cue that says which browser it lives in.

The ORDER never changes on its own. Nothing here watches the browsers, so the order is the same
every time until you open a tab through it, which is the one thing that moves anything.

Which tabs are IN the list is a separate question and the answer is different. That is read live,
`M.show` calls `M.reload` and the listing is fetched from every switched on browser on every open,
so a tab opened or closed in the browser is present or gone the next time this comes up. Nothing is
cached and nothing needs watching for that. This paragraph used to say the list was the same every
time, meaning the order, and it was read as meaning the membership, which is a fair reading of what
it said and the reason the two are now named apart.

## The shape, and why the root names the browsers

Strategy wired through injection, the same layout `Capture` and `Vpn` use. `engine.lua` is the
mechanism, it fans a listing out across the browsers and merges the answers, talking only
through `contract.lua` and naming no browser. `providers/` holds one file per browser.
`init.lua` is the spoon composition root and the ordering policy. `recency.lua` is the
remembered order, `permissions.lua` the Apple Events grant, `chooser.lua` the surface.

The concrete browsers are named in the main `init.lua`, not here, which is why this spoon
exposes its backends as `BrowserTabs.providers` for the root to pick from. That follows the
Emoji precedent, where the root names the backends by reference, and it keeps the one
composition root of truth the hammerspoon `AGENTS.md` describes. Adding a browser is a file in
`providers/` plus a line there, with no edit to the engine.

## Bulk property fetch is not an optimisation, it is the design

Asking a browser for each tab's title and URL one tab at a time costs one Apple Event per
property per tab. Measured on a real machine that was 3.08 seconds for an Arc holding 88 tabs,
Arc being a browser this tool supported until 2026-11-16, and 1.67 for a Chrome holding 60. Asking for every title in one call and every URL in one call
costs one event per property per window instead, and the same reads came back in 0.135 and
0.133 seconds. That is a twenty times difference and it is the line between a usable tool and
one nobody would open twice, so every provider is written in the bulk form and a future one
must be too.

This is also why the providers are JavaScript for Automation rather than AppleScript. JXA
expresses the bulk form directly, returns JSON, and addresses an application by bundle id, so
no provider needs a separate scripting name alongside its bundle id.

And it is why everything runs through `hs.task` and never `hs.osascript`. Even the bulk form
costs about a tenth of a second, most of it the interpreter launch, which `hs.osascript` would
spend blocking the main thread. Through tasks the browsers are asked concurrently and a full
listing costs about as long as the slowest single browser rather than the sum.

## An hs.task must be held or it dies

A task kept only in a local is collected once that local goes out of scope, before the child
process finishes, and its callback then never runs. That failure is silent, the caller simply
waits forever, and it is timing dependent so it appears intermittently. `jxa.lua` and
`permissions.lua` each hold their tasks in a table until the callback has fired. This bit
during development and the fix is easy to undo by accident, so it is commented at both sites.

## The order changes only when you open a tab here, and nothing is observed

Not one browser exposes a per tab last access time. Chrome gives a tab an id, a title, a URL and
a loading flag, Safari does not even give an id, and neither carries a timestamp. So recency in the sense of what you last looked at cannot be read, and for a long time
this tool watched for it instead. `recency.lua` was an Observer, running an application watcher
for a browser coming to the front and a window filter on title changes for a tab switch inside one
already in front, since each of these browsers titles its window after its active tab and that is
the only signal there is.

That is gone. What is remembered now is what this tool has opened, written by the activation the
surface performs and by nothing else. It is the same shape `FileSearch`'s frecency takes, a record
of what you chose through the tool rather than a claim about the world.

The measurements that decided it. Watching cost an application watcher, a window filter over every
browser window, and an Apple Event per switch. It arrived late by construction, 1.448 seconds from
a switch to the order knowing about it, in three roughly equal parts, half a second for the title
event to arrive, a 0.45 second delay coalescing the burst a page load fires, and the Apple Event
that reads the tab. Sampling the start of a burst as well as the end took that to 0.821 seconds
and no further, because what remains is Safari updating its own title and the accessibility layer
delivering the event, neither of which is ours. Against that, what the tool opens is exact, free,
and known the instant it happens.

Lateness was only the visible half. The deeper objection is that an observed order moves for
things you did in the browser, so the list rearranged itself for reasons you did not ask this tool
for, and a list you cannot predict is one you cannot learn. Every term of the order is now
something you did here.

Two things came with it and both are load bearing. The resting order lost its depth on screen, for
the same reason, since depth is also the browser's business and also moved. And the tab you are
sitting on stops leading the list, which is the next section.

What is given up, stated plainly. A tab switched to by hand earns nothing, so a tab this tool has
never opened has no place of its own and keeps its resting one however much you use it in the
browser. For someone who mostly switches by hand the list is therefore the browser's own tab order
rather than a recency order. What is not given up is anything across a restart, since the
remembered order is kept in `~/.olm/data/browserTabs/recency.json`, `hs.settings` until step 7.10b,
and survives a reload, a restart and a reboot, so the
list is only ever cold on a machine where this tool has not been used yet. That is the trade and it
was made deliberately, because a stable list that can be learned beats a truthful one that moves.

Confirmed by the user on 2026-08-20 as the wanted behaviour rather than a cost to be paid back
later. Asked directly whether picking a tab here keeps it leading even after switching tabs by hand
in the browser, the answer was yes and that is correct. So an observer is not wanted, and nobody
should add one back on the grounds that the order looks stale. The only thing worth watching for
was membership, and that is already live, see the paragraph above on which tabs are in the list.

## A window index is depth too, which is how depth got back in

The first resting order placed each browser's windows by the `windowIndex` every provider reports,
and that was still depth, only wearing a name that reads like an identity. The field is the
window's place in the browser's own window list, and both Safari and Chromium keep that list in
front to back order. Raising a single Safari window was measured moving all three windows to a new
index, with nothing opened and nothing closed, so the list still rearranged itself whenever a
browser window was clicked, one whole browser block at a time. It shipped that way and was caught
in use rather than by the checks written for it, because every check compared two listings taken
with nothing touched in between, and nothing touched is exactly the condition under which depth
holds still.

Windows are placed by `windowID` now. The id is fixed for the life of a window, which is already
why activation addresses windows by it and never by position, so the same fact was written down in
`jxa.lua` the whole time and simply not carried across to the ordering. Which window leads is then
creation order, since both browsers hand out ascending ids, and that is as good a resting place as
any given no browser offers a window order a person would recognise. `windowIndex` stays in the
listing because the test harness reads it, and the contract now says what it is so nothing builds
on it again.

The general lesson, and it is the second time this spoon has paid for it. Anything the browser
reports as a position is a position in a list the browser reorders, and only an id is an identity.
The other time was tab numbers, in the section further down.

## The last tab you opened leads, and the demotion that briefly sat on top of it

The tab this tool opened last is row one and pushes everything else down. That is the whole rule
and there is nothing on top of it.

There was, for a while. The argument was that the top row is the tab you are already looking at,
which is the one row you will never choose, so a switcher spending its best position on it is
wasting it, and the top two should swap the way alt tab does. It reads well and it was wrong in
use, reported as the list simply not putting the tab you opened first. Two things were wrong with
it. The obvious one is that it contradicts the only rule the tool has, so nothing you learn about
the order predicts the top of it. The deeper one is that it assumed the most recently opened tab is
the tab you are sitting on, and that assumption stopped being safe the moment the browsers stopped
being watched, because a tab switched to by hand is invisible now. Switch by hand after opening
something here and the swap demoted a tab you were not on, in favour of one further back.

Using the browser's own `active` flag instead was considered twice and rejected twice, and the
reason is worth keeping. The flag is only learned when the browsers answer, so leaning on it puts
the list back to rearranging itself a third of a second after it opened, which is the fault the
whole design exists to remove. There is no cheap synchronous way to know which tab you are on, so
the honest move is not to claim to know.

What is given up is small. Opening the list right after opening a tab puts you on that same tab, so
Return there is a no op rather than a way back. The tab you came from is one row down.

## Identity is the bundle id plus the URL

It cannot be a browser tab id. Safari has none, and the ids Chrome does give are not stable
across a restart, so an order keyed on them would be worthless after a reboot. A URL
key costs two things. Two tabs on the same page in the same browser share one recency slot,
and a set of fresh blank tabs collapse together. Both were accepted deliberately. If tab
identity ever needs to be exact, this is the decision to revisit, and it lives in one place,
`recency.keyFor`.

There is a third cost, found by testing rather than by reasoning. A tab that navigates loses its
place, because the address it was remembered under is no longer the address it reports. Watched
live, a GitHub tab remembered at `/tree/main` reported `/edit/main/README.md` a moment later and
dropped out of the order entirely. Two other tabs tried the same way kept their address across
being opened, one loaded and one in a window behind, so this is navigation and not the act of
opening. It matters more than it sounds because the tab you open here is exactly the tab you then
use, so the entry most likely to go stale is the newest one. Living with it for now, since the
repair needs a tab identity that survives navigation and Safari gives nothing to build one from
except the window and the position, both of which move for their own reasons.

## Asking the machine what the order is

`BrowserTabs:explainOrder(n, cb)` gives the top n rows exactly as the list would show them, each
with the rank the memory gave it and the window and position it came from.

    hs -c 'spoon.BrowserTabs:explainOrder(10, function(s) print(s) end)'

It exists because the order has twice been argued about from the code, and both times the code read
correctly while the machine disagreed, once because a window index turned out to be depth and once
because what was live was not what had been written. A rank of nil means this tool has never opened
that tab, so it is in its resting place. Ranks that do not ascend down the list mean something is
reordering on top of the memory. Ranks that skip numbers are normal, since a remembered address
that is no longer open simply never matches.

Before trusting any of it, check `bin/hs-devlock status` says the live config is the worktree you
think you are testing.

## Opening a tab is three separate acts, and one of them was missing

Choosing a row looks like one action and is really three, select the tab, make its window a real
window again, and put the browser in front. Only the first was ever in doubt and it turned out to
be the reliable one. Setting the tab works with the browser in the background, the choice survives
the browser coming to the front afterwards, and Safari and the Chromium family behave the same, so
a chosen tab that never appears is never about the tab.

The missing act was the minimized window, and it is the one that reads as the tool doing nothing at
all. Raising an application does not restore a window from the Dock, verified, the browser becomes
frontmost while the window stays down, so the tab is selected in a window nobody can see and the
honest description is that a keystroke did nothing. Choosing the same row again does nothing twice.
So each provider restores its own window before selecting the tab, and that sits in the providers
rather than in the engine only because the dictionaries disagree on the name, `minimized` in the
Chromium family, `miniaturized` in Safari, which is the Standard Suite spelling.

The order of the restore against the window reorder inside the provider is not something to
theorise about. It was written one way, then written the other way after a measurement that turned
out to have been taken through a drifting specifier and so was reading a different window than it
believed. Measured again with the window addressed by its id, both orderings end with the window
restored, at index one, and frontmost, on both browsers. So neither is better and no rule about it
belongs here.

The order of the two outer acts is measured rather than chosen. Raising the browser before the
provider answers looks like the obvious way to save a tenth of a second, and it loses the front
every time, because a chooser hands focus back to the application it was opened over when it hides,
so the raise lands and that restore immediately undoes it. Sent after the answer it is past the
restore and it holds. That is why the raise sits in a callback that otherwise looks like it could
be flattened.

## Why choosing a tab used to do nothing, four separate faults with one symptom

Every one of these ends as the browser not switching, which is why it read as one intermittent
fault for so long, and why fixing any one of them left it still failing sometimes. All four were
found by instrumenting the shipped path and driving it with synthesised keystrokes through the real
shortcut, the real chooser and a real Return, and each fix was confirmed on both browsers with a
window that was minimized, a window in the background, and a window already in front.

A positional window specifier drifts under the very writes this code makes. `app.windows[i]` binds
to the slot rather than to the window, so any reorder silently redirects it, and both setting
`window.index` and restoring a minimized window reorder the list. Proved directly, a reference
holding Safari window 9536 reported window 206 after a reorder, with Chrome behaving the same. So
the minimize restore was reading and writing a different window whenever the target was not already
first. Every provider now addresses its window through `windowById` in the shared prelude, which
resolves the id afresh on each access, and the prelude lives in `jxa.lua` rather than in each
provider so a new provider cannot forget it.

Raising an application is not the same as raising a window. macOS restores whichever window that
application last had focused, which is very often not the one the tab lives in, so the browser
arrives showing something else and the switch looks like it failed. Measured against a second
window three times out of three, and focusing the window directly won three out of three under the
same conditions. So the engine finds the tab's own window and focuses that, and only falls back to
raising the application when it cannot.

Finding that window is the hard part, and the reason the engine tries three things in order. A
browser numbers its windows in its own dictionary and the window server numbers them in another.
Safari's are the window server's own and match exactly, Chrome's are a private counter around 1.2
billion that matches nothing, so the id is tried first and never assumed, over this application's
own windows so a number meant for one namespace can never match a window in the other. Failing
that, the window's own name, which the provider reads after the tab switch. Failing that, the tab's
title. Both of the last two are needed because each covers the other's measured failure. Chrome
elides a long window name in the middle with an ellipsis, which appears in no accessibility title,
and the tab title goes stale when a page retitles itself after the list was read, which was caught
happening to an ordinary shopping page mid run. The test is containment rather than equality or a
prefix, because the two browsers decorate the accessibility title at opposite ends, Chrome
appending its own name, any tab group and the profile, Safari prefixing the tab group. A prefix
test was the first attempt and it failed every time on Safari.

`hs.application.applicationsForBundleID` returns an empty list on the first call after the browser
has been disturbed, even though the browser is running, is in `runningApplications`, and answers
`hs.application.get` by name, and twenty further calls in the same instant all succeed. The engine
answered that by silently raising nothing, and the same call decides whether a browser is listed at
all, so it could equally have dropped a browser's tabs from the list. `apps.lua` exists for this one
fact and asks a second way when the first comes back empty. It is a workaround for a library
behaviour, which is why it sits in its own file with the measurement written down rather than being
inlined at the four call sites that need it.

Safari lists a window that is not on screen at all, a leftover carrying a single Start Page tab,
invisible to the accessibility layer, so the row offered for it can be chosen and nothing happens.
The provider now skips a window with no document. The test is the document rather than the
`visible` flag, because a minimized window is not visible either, and neither is any window of an
application hidden with Command H, so filtering on that would throw away real tabs. A window
genuinely showing the Start Page still has a document. All three cases were measured.

## A tab position is not a tab identity

The tab numbers in a listing move whenever a tab is opened or closed afterwards, and they do,
within minutes of ordinary browsing. Activating purely by position therefore lands on a neighbour,
which reads as the tool switching to the wrong page or opening something unasked for. So each
provider checks the position against the URL that came with the tab and only trusts it when the two
still agree, otherwise it looks the URL up. The position is preferred rather than the URL because a
window very often holds the same address more than once, and when nothing has drifted the position
is the only thing that says which of them was meant. Verified in both directions on both browsers,
and verified not to move when a window holds three tabs on one URL.

What is still not guaranteed is the raise itself. macOS honours a cross application raise asked for
by an application that is not frontmost at its own discretion, and it was seen ignored twice while
Hammerspoon had never held the front, the tab correctly selected and the browser left behind. From
the real path, where the chooser held the front a moment earlier, it held every time it was tried.
There was no retry for a long time, because a second raise is only worth adding against a failure
that can be reproduced, and that one could not be.

Since 2026-10-14 the default chooser is a canvas that never holds the front, so the condition under
which a raise was always honoured, the chooser having held the front a moment earlier, no longer
holds on the real path. Whether macOS still honours the raise from there is open. It is recorded in
`decisions/olm-browsertabs.md`, and the harness fix that went with it will give it its first
harness reading. Milos's own hand test of the tabs list passed on 2026-10-17, which is a reading of
a raise honoured from a canvas that never held the front, recorded in `decisions/olm-unified-search.md`.

The failure was observed under the harness on 2026-10-19, on the real path, the first time since the
canvas became the default. In a quick run at about 12:00, `no_query on chrome` failed with Finder
frontmost. It was seen once in four quick runs that day, with witnesses. The witnesses were the
browser's own dictionary reporting the fixture window on its fixture tab, System Events reporting Finder
in front, and Chrome's own front window being the fixture window with a real position. The live read
before Return held the fixture under the highlight with an empty query. So the provider selected the
tab, `w:focus()` raised the window among Chrome's windows, and the application was not frontmost. The
witnesses cannot tell a request macOS never honoured from a front that was held for under half a second
and then lost. The bar of a reproduced failure, which the paragraph above said a second raise was
waiting for, was taken as met by one witnessed occurrence. So the engine now confirms the raise once,
0.15 seconds after any of the three raise calls, and if the browser is still not frontmost it repeats
the same request and logs what it read at info level. The repeat is `w:focus()` on the window that was
focused, or `app:activate()` when none was, and never `app:activate(true)`, which would bring every
window forward and could undo the window choice. It repeats once and never loops, since a loop would
fight the person's own next activation. The one confirmation timer is kept on the module and re armed,
so a second activation never leaves two pending. The 0.15 seconds was chosen and not measured. A plain
passing run proves nothing about the repeat, since the harness cannot see it. The console has to be read
after a run for the info line. No line means the repeat was not exercised. A line followed by a pass
means it was honoured. A line followed by a failure means it was declined too.

Two readings of this family are open, and both are recorded. Safari's minimized reading is the one the
section below records exactly, `minimized on safari`, and it has the long history. The Chrome `no_query`
reading of 2026-10-19 is the one above, and it is the one the repeat answers. Neither replaces the other,
and the Safari history below stays as written.

Two things this tool cannot answer at all. A tab in a window on another Space costs whatever the
Space switch costs, which is macOS animating rather than anything to tune here. And while a
password field holds focus macOS turns on secure input, which stops every event tap on the machine
from seeing keys, so the leader that opens this list never fires and nothing reaches this spoon,
the pressed letter going into the field instead. Neither is a defect here and neither has a fix
here.

## The suite that guards all of this, and why it can only be an integration one

Everything above was found by hand and would have been lost the same way, so `test/` now holds a
harness that drives the real thing. Its own README carries the detail, but the reasoning behind its
shape belongs here, beside the faults it exists for.

None of the four faults could have been caught by a test with a fake browser in it. Every one lived
in Apple Events, in the accessibility layer, or in real browser state, so a suite built on fakes
would have passed cleanly through the whole period this tool was broken, which is worse than having
none for being reassuring. That is the entire argument for the cost, and the cost is real. It takes
the machine-wide test lock, it steals focus for about twenty minutes, and it cannot run anywhere but
on a machine with these browsers open.

A round is judged by two witnesses that share no implementation, because this tool writes to two
layers and reads back through only one of them, so it agreeing with itself proves nothing. The
browser's own dictionary says which window is in front and which tab it shows, and System Events,
from outside this process, says the same about the accessibility layer. They are tied together by
the window frame rather than by the title, since a frame is a number belonging to one window while a
title is decorated differently by each browser and changes under you as a page loads. Where two
windows share a frame, which happens constantly, the title breaks the tie.

A state that cannot be created reports itself as not covered rather than passing, and the summary
keeps that apart from what passed. A pinned Chrome tab, a Safari tab group, and a discarded tab are
all in that category some of the time, and a suite that quietly counted them as passes would be
claiming coverage it never had.

What the suite has actually said so far is in its README, both the case by case record and the
harness defects it caught in itself, every one of which had been producing false passes. That
record is the reason to trust a green run at all, so it is kept rather than left in a results file
the next run deletes.

## The one open defect, a Safari restore that Safari says happened and nobody can see

The suite reproduces this on demand through the ordinary path, which is what the raise paragraph
above had been waiting for. The case is `minimized on safari`. Chrome has never once failed it.

It did not reproduce on 2026-08-20, passing three rounds out of three inside a seventy round run
with nothing else red. Nothing in this path was changed, so that is one clean run rather than a
repair, and it is recorded here so the word on demand is read as often rather than always.

The witnesses disagree in a specific way. Safari's own dictionary says the window is not minimized,
that it sits at index one, that it holds a document, and that the fixture tab is the selected one.
The window server says Safari has no windows at all, and three readers agree about that
independently, System Events from another process, `hs.window`, and `hs.spaces.windowSpaces`.
Safari is nonetheless the frontmost application. The state does not resolve, it holds for the whole
four and a half second settle the suite allows.

So the restore is acknowledged and never completes on screen. That matters more here than it would
anywhere else, because this tool reads back through the browser and the browser is the layer that is
wrong. Every check inside this spoon would call that round a success. From the person's side the
keystroke did nothing, which is the original complaint this spoon was rewritten to fix.

What was ruled out, each by measurement rather than argument. Not a locked screen, checked before
every round. Not the window still being minimized, the browser is asked directly and says
otherwise. Not a window on another Space, both windows sit on the focused Space at rest. Not the
harness driver, since it fails through real synthesised keys. Not one particular window, since the
same window both passed and failed across two runs. Not the first round of a run, since it has
failed the first two rounds and passed the third. And not state accumulated over a long suite,
since it returns within a handful of rounds of a freshly restarted Safari, though a restart does
delay it.

What it does correlate with is minimizing and restoring the same Safari window repeatedly in quick
succession, which is what the case does and what nobody does by hand. That is worth saying plainly,
because it means this may be Safari failing under abuse rather than a fault in this spoon. It is
still this spoon's problem, since the tool cannot tell the difference and currently reports success
either way.

The fix this argues for, not yet written, is to confirm through the accessibility layer that a
window really arrived after the restore and the raise, and to say so in the console when it did
not, with a second attempt if that proves to help. Reading back through the layer the tool does not
write to is the same principle the suite is built on, and it is the only thing that would have
caught this without a person watching the screen.

## Permission is readable without asking, which is the whole reason for the Swift helper

macOS gates Apple Events per pair of applications, so scripting a browser needs an Automation
grant for Hammerspoon against that browser specifically. The naive way to discover the state
is to send a real event and see what happens, but that is destructive: a refusal is remembered
forever and macOS then never prompts again. So looking has to be separable from asking.

`AEDeterminePermissionToAutomateTarget` does exactly that, and with its ask flag set it is
also the documented way to raise the prompt deliberately. Hammerspoon has no binding for it,
so it lives in `probe.swift`, compiled once and cached under Library Caches, outside the
watched config tree so building it never triggers a reload. That is the same arrangement
`Eyedropper` uses for its native sampler.

The status it reports describes the calling process, which for a helper spawned by Hammerspoon
is Hammerspoon, because macOS attributes automation to the responsible parent rather than the
immediate binary. That is what makes this work, and it is verifiable: the same binary reports
`granted` from a terminal that holds the grants and `notDetermined` from Hammerspoon, which
held none. Reading the TCC database confirms the grants are recorded against the parent.

Four states need different offers, which is why a switched on browser can carry one permission
row leading the tab list, and why that row's action differs by state. `granted` needs
nothing, so it shows no row. `notDetermined` can become `granted` by asking, so the tool
offers that, and only while the browser is running, since a permission for a closed app cannot
resolve. `denied` cannot be re-prompted at all, so the only honest offer is the Automation
pane in System Settings. `notRunning` means there is nothing to ask about yet.

## Both outside tools are declared, and two of the three are injected now

This spoon runs three binaries, `osascript` from `jxa.lua`, and `swiftc` and `open` from
`permissions.lua`, and each is declared in `needs.tools` in the plugin's manifest, with
unit naming the file that names it. All are the system kind, binaries at fixed absolute
paths that cannot move between machines.

This section used to say that nothing was resolved at load and nothing was handed in
through `configure`, and that the declaration recording the path was reason enough for the
Lua file to keep the same literal. That reasoning was wrong in a way worth keeping on the
record, because it is the argument anyone will reach for again. A path that is identical on
every machine costs correctness nothing, true, but the door is not only about correctness.
Asking it is what lets an absent tool be reported by name instead of failing as a task that
would not start, and a file holding its own copy of the path is a second statement of an
answer the manifest already gives. `permissions.lua` now takes both of its tools through a
`configure` of its own, called by this plugin's root, which never read `opts.deps` at all
before that. `osascript` in `jxa.lua` is the one still holding a literal.

`swiftc` is declared here and also by `Eyedropper`, which compiles its own native helper.
Both declarations are kept. A declaration belongs beside whatever knows the tool, and
neither spoon should have to learn that the other exists. The manifest carries a line per
owner, the repository joins them by name, and one map entry answers both.

Both are optional rather than required, because required means the root should refuse to
wire the spoon, and the root wires this one unconditionally. A missing compiler is already
answered in this spoon's own words through the permission rows.

## A row appears only when it asks something of you

Which browsers are read is the Browsers action in the actions pane, one choice per browser.
Each choice says `on`, so Olm draws its checkbox, and choosing one flips it with the actions pane
level staying open, so several browsers are switched in a row without opening the action again.
That staying open is an actions pane behaviour Milos asked for on 2026-11-16 for exactly this. A
browser that is not installed is a dimmed choice with a warning icon rather than a box, since
the switch cannot answer that obstacle. Every choice carries the browser's state in its
subtitle, installed, open and allowed, which is where glancing at a set belongs.

This replaced a Settings row at the foot of the tab list and the settings page it led to, a
child level with a Back row and one row per browser toggling in place, with the permission rows
under each browser. Both went on 2026-11-16 at Milos's request, because a setting of the tool is
a verb with choices and not a row leading to a page, and the actions pane is where a verb
lives. Before that page there was a level per browser showing its state as read only rows,
installed, open, and the permission, whatever they said. That read as thorough and worked as
clutter. Three rows all confirming that nothing is wrong bury the fourth that is not, and the
reader has to check each one to learn there was nothing to do.

That lesson is what the permission rows still keep. The one row a browser can carry, its
permission row, leads the tab list, pinned, and appears only for a switched on installed
browser and only when the permission asks something, so a browser that is installed, allowed
and switched on adds no row at all. The row names its browser in its title, since nothing above
it says which browser it is for, and it carries a key so the stage holds the highlight on a tab
when a permission row lands above it.

With no page left to hold them, the permission reads run on every open of the tab list, from
`onPresent`, and again after a toggle or a request, each redrawing the tab list with no token as
it lands. A read never prompts, so running it on every open costs a probe call per browser off
the main thread and nothing a person sees. Asking is answered by the tab list's intercept with
`stay`, so the list remains while macOS asks, the person belonging on the row they acted on, and
it redraws once the request is answered, a grant reading the tabs at once. Opening Automation
settings is a completion through `select`, the tool closing, since the person is on their way to
System Settings.

The pairing that makes this safe is the console. Since a state that reads fine leaves no trace
on screen, a quiet screen has to mean nothing was wrong rather than nothing was noticed, so
anything the surface cannot act on is logged instead of hidden silently. A permission that reads
unknown, a refusal, a request that ends as anything but granted, alongside the listing and
activation failures the engine already logs.

Permission rows are also gated on the browser being switched on. A switched off browser is never
scripted, so whether macOS would allow it is not a question yet, and offering to raise a system
prompt for a browser deliberately turned off would be asking for the wrong thing. Not installed
is the one obstacle the switch cannot answer, so its choice in the Browsers action is dimmed
rather than offering a box that would do nothing, and it never carries a permission row.

## A browser that is off or closed is never scripted

The toggle means not queried, not queried and hidden. A switched off browser costs no Apple
Events and never raises a permission prompt, which is the point of having the toggle for a
browser you would rather Hammerspoon left alone. Nothing watches a browser either way, so there
is no second place where a switched off one could still be reached.

Closed is checked at dispatch rather than resolved once at load, for a reason beyond freshness:
addressing a specifier on a quit application launches it, and being asked for its tabs must
never start a browser. Every provider carries the same guard inside its own script as well, so
the rule holds even if a caller forgets.

Safari and Chrome are on by default, the manifest's `enabled`, decided by Milos on 2026-11-16. A
browser that is not installed is never running, so it is never scripted and raises no prompt,
which makes on by default mean on wherever it is installed and cost nothing where it is not.
Until then only Safari was on, so that a fresh machine scripted one browser and raised one
prompt. A browser added later still starts off, because the default set and not mere presence is
what turns one on.

## The tab list is on the shared search

Since phase three of the unified search on 2026-10-17 every level of this tool searches through
the shared engine, `lib/chooser/match.lua` and `lib/chooser/rank.lua`, and nothing here matches
or ranks a query. Milos decided search never differs per list, so the tab list deleted its own
scoring, `matchedTabs`, `searchFields`, `bestFieldScore`, `namesBrowser` and `recencyBonus` with
its two constants, and the presentation and the scope dropped `matcher = false`. The supplier
hands every tab over in the resting order and each row declares what it answers to.

A tab row declares its title as `filterText`, since its subtitle is a status like line, browser
and host joined, and both of those are matched on their own terms below. Its host and its full
address are `names`, matched at the title's own levels and never shown, the best of the three
taken per word and never a sum. Its browser name is a `keyword`. The rows that explain an empty
list are pinned, so a typed query keeps them, and so are the permission rows leading the list,
since each asks something whatever is typed.

The Settings row that once trailed the tabs went with the settings page on 2026-11-16. Its keyword
list `SETTINGS_WORDS` and the `settingsPlace` rule had already been deleted in phase two, and
`decisions/olm-unified-search.md` keeps that rejection.

No level of this tool is pushed any more, so it declares no `stagePop`, which was how every Back
row of the settings page left its level. Opening a tab and opening Automation settings are the
completions, and a permission request is the one row that stays, through the tab list's
intercept.

## What a query is matched against, title, host and address, never one string

History first, since the reasons still bind. The first build glued the title, the address and the
browser name into one searchable string and handed that to the matcher. That was wrong in a way
worth recording, because it looks harmless and reads as generosity. The matcher was then a
subsequence scorer, so one string let a query be satisfied by taking a letter from the title, a
letter from the address and a letter from whatever followed, which is a match no reader would call
one. The browser name at the end was the worst of it, measured rather than reasoned about. A
trailing gap cost almost nothing, so `far` read as a contiguous run inside `Safari` and lifted
every Safari tab in the list, thirty four rows on this machine, not one of which contained the
word. Scoring the fields apart cut the same query to twenty five rows, all real hits. Until
2026-10-17 this file scored the title, the host and the full address on its own, kept the best,
and admitted the browser name as a fourth field only behind a plain prefix test of two letters or
more, since admitting it at a fixed low score let a Safari page that fuzzily resembled `chrome`
sit above sixty six actual Chrome tabs.

What is true now. The shared search never joins fields and has no scattered match, so the reason
for scoring by hand is gone and the same separation is declared instead. The title is the
primary, the host and the address are names, and a query word takes its best level across the
three and never spans two, so a tab on `github.com` answers to `git` whatever its page is called,
and `github pull` finds a page titled Pull request on it.

The browser name is a keyword rather than a gated name, because a row is built before the query is
known and the gate read the query. A keyword matches only at the start of one of its words, so
`far` finds no Safari tab, which is what the gate was for, and it ranks below every name match, so
`safari` gathers the Safari tabs and a page genuinely named after a browser still outranks them,
which is what the gate allowed. The one difference is the gate's two letter minimum. A single `s`
now keeps the Safari tabs as well as every tab with a word starting with s, the same as one letter
does in every list, since search no longer differs per list.

## Recency orders equal matches, and the unit it is measured in is the point

Recency once decided the whole list until the moment you typed and then stopped counting. Later,
until 2026-10-17, a bonus of up to three points over the ten most recent tabs was added to the
matcher's score, set against that matcher's scale so it reordered close scores and never passed a
clearly better one. Milos decided on 2026-10-17 that recency only orders matches of the same
level, so it is now the row's `bonus`, which the engine reads only between rows it calls equally
good, the same tier, level sum and phrase bonus, and before where a word landed. It can no longer
lift a worse match at all, and no weight has to be tuned against a scale.

The bonus is the tab's place among the tabs this tool has opened that are in the listing, scaled
into zero to one, the most recent at one and the least recent at one over their count. A tab this
tool never opened earns nothing and takes no position, rather than being treated as infinitely
old, the same honesty the resting order keeps, which is why the surface asks for a rank that may be
nil rather than for a number.

The unit is the part that was got wrong first and is worth knowing. Scaling by a tab's place in
the remembered order sounds right and is nearly inert, because that order holds every address
this tool has ever opened, every step of a redirect chain and everything since closed, so its most
recent stored keys are mostly tabs that are gone. The place is counted among the tabs actually
being listed instead, which the listing already supplies since it arrives in order. That count is
taken over the whole listing rather than over the tabs that matched, because a tab's recency is a
fact about the tab and must not change with what was typed.

## Why the list used to rearrange itself a moment after it opened

Opening this list paints what was held from last time and then corrects it when the browsers
answer. That trade is right and is not the thing to change, since the alternative is an empty
window for as long as the read takes. What was wrong is that the correction almost always had
something to say, so the visible behaviour was a list that settled itself under the reader
rather than one that was simply there.

The window it settles in is measured, not guessed. A full read is 0.368 seconds across two
browsers holding 93 tabs, Safari answering in 0.288 and Chrome in 0.429, concurrently, so the
whole cost is the slower of the two. Third of a second is far too long to be reading a list
that is still moving.

The cache is stale in exactly one way and it is the same way every time. Opening a tab is what
closed this list last, and opening a tab is precisely what changes the remembered order, so the
order held is always at least one move behind. Membership changes far less often, only when a tab
is actually opened or closed in the browser.

So the order is applied again to what is held, before anything paints. That costs two ten
thousandths of a second over 93 tabs and it makes the first paint agree with the answer that is
still coming.

The root hands the surface the very same function `listTabs` applies, not a cheaper approximation
of it, which is what makes the early paint and the answer agree rather than merely resemble each
other. That is only possible because no term of the ordering reads the world any more. While the
resting order was depth on screen it could not be reapplied cheaply, since depth meant walking
every window on screen, measured between 34 and 59 milliseconds, landing directly in front of the
window appearing. For a while the surface was handed a `reorder` that did the recency half alone
and left the tail where the last read put it, which was an approximation and was documented as
one. Dropping depth removed the reason for the split, and the two are one function again.

It is also exact now rather than approximately right. The order can only change when this tool
opens a tab, and that is recorded before the surface is ever asked, so there is nothing left for
the read to correct except a tab genuinely opened or closed. While the order was observed, a tab
switched by hand within the last second was a change the paint could not know about and the read
could, which is what the reordering complaint turned out to be.

The second half is that the correction is now skipped when it would correct nothing. A redraw
is not free even when every row comes back identical, because rebuilding the list keeps the
highlight's number and not the row it was sitting on, so a reader who had already arrowed down
lands somewhere else. The listing is kept alongside a signature of what it is made of, identity
and title, in order, and an answer matching it does not redraw. An empty list always
redraws, since what is on screen then is the reading row and it has to come down whatever the
answer was.

None of this makes the first open of a session instant. There is nothing held then, so the
reading row shows for the length of a full read, and that is honest. Warming the listing at
startup would fix it and is deliberately not done, because reading a browser's tabs is what
raises the macOS automation prompt, and raising that at login rather than when someone first
asks for their tabs is the wrong trade. The permission probe is warmed instead, which never
prompts.

## Handing the tabs to another list, without the Browsers action

`tabRows`, `explain`, `activate`, `prepare` and `ready` are the tabs offered to a surface other
than this chooser, which is what the launcher's `t` scope is. They are the tabs alone, with no
permission row and no guidance row, and the Browsers action deliberately does not come along,
since it belongs to this tool's own actions pane and the launcher's actions pane does not carry
it. So the guidance rows take the phrase naming where the browser switches are, "with Browsers
in Actions" on this tool's own list and "with Browsers in Browser Tabs" from the launcher, rather
than pointing at an action that is not there.

The ranking is shared rather than copied. Both callers hand the same tab rows to the shared
search, this chooser through its presentation and the scope through the query scope, so a scoped
list and this chooser cannot disagree about which tabs a query matches or in what order. What
differs between them is only which extra rows get appended, which is exactly the part that is per
surface. `tabRows` ignores a query since 2026-10-17, so the integration harness's `rows` command,
which read it, saw the resting order rather than a ranked list until the same day's packet two B,
when `test/agent.lua` began ranking the presentation's rows itself through the shared search, the
way the stage does.

`prepare` is the one listing path and `reload` is now a call to it. A second ask while one is in
flight joins that flight and every waiter is called when it lands, so two surfaces asking at once
cost one read of the browsers and neither is dropped. `Vpn` took the same shape for the same
reason. Without that, a scope asking on entry while this chooser was already listing would script
every browser twice.

`ready` is what lets a caller tell an unread list from an empty one, which matters because they
look identical and mean opposite things. `explain` exists so the caller does not have to guess
which it is, this file knows whether it is still reading, whether nothing is switched on, or
whether a browser refused.

## Degradation

No provider validates, the list is empty and says so. A browser switched off, closed, or
refused each produce their own explanatory row rather than a short list with no reason, the
same self explaining shape `Vpn` gives a missing CLI, a refused one saying macOS is holding its
tabs back. Without the Swift toolchain the probe cannot build and every permission reads
`unknown`, which costs the ask and the status wording, and each switched on browser's
permission row then says its permission cannot be read. Nothing else is lost, the tab list
still works. Dropping the surface wiring in the main root leaves
the engine working, it just has nothing to draw.

## Pinned tabs, wanted and not built

The order answers one question, what you used recently. It cannot answer the other one, which is
that a handful of tabs should always be in the same place whether or not you touched them lately.
Recency is the opposite of that promise by construction, so no amount of tuning it will do, and
pinning is the only mechanism that can. It was asked for during the redesign above and
deliberately left out of it, so that the ordering could be settled on its own.

The shape it should take, so far as it is decided. A small pinned block above everything else,
outside the ranking, a row set pinned, since a pin that a query can rank away is not a pin. Its own storage, and the choice between `hs.settings` and a git tracked file is
the same one `DisplayProfiles` faced, per machine preference against something worth carrying
between machines. Identity has to be the bundle id plus the URL, matching `recency.keyFor`, which
means a pinned tab that is closed and reopened at the same address is still pinned and one that
navigates elsewhere is not, and that is the right behaviour but it is worth knowing rather than
discovering.

Two questions genuinely open. Whether a pinned tab that is not currently open should show at all,
as a row that opens the address rather than switching to a tab, which would make this a bookmark
list and is probably a different tool. And how pinning is performed, since this chooser has no
gesture for acting on a row without opening it, and a Return that pins rather than switches would
have to live somewhere the menu stack can reach.

## What it does not do

It does not close, move, or reorder tabs, only find and open them. It does not read tab history
or search page content. It does not group rows by browser, since one list across all of them is
the point, and the browser icon plus the subtitle already say where a tab lives.

Firefox is deliberately absent. It has no AppleScript tab support at all, so it cannot use this
shape, and would need a provider that parses `sessionstore-backups/recovery.jsonlz4`, which is
LZ4 behind a Mozilla header. That file is ironically the only place a genuine per tab
`lastAccessed` exists, and it also cannot activate a tab once found, so a Firefox provider
would be read only and asymmetric. It is a later addition, not an oversight.

## Restow

Adding this spoon needed a restow, since `~/.hammerspoon/Spoons` holds one symlink per spoon.
New files inside it resolve through the existing link and need none.

## The state Olm.app shares

Since step 7.10b the remembered order is `~/.olm/data/browserTabs/recency.json`, through
`needs.lib.recency.file`, and the switches of the Browsers action are
`~/.olm/data/browserTabs/browsers.json`, a map from bundle id to on, through `state.lua`, so
Olm.app's list reads and writes the same two files. The switches file is read again whenever its
time, size or inode moved, and the first time it is missing the `BrowserTabs.enabledBrowsers`
setting fills it, left in place. A browser with no entry takes the manifest's `enabled` default.
The pure half both sides share is `model.lua`, its cases in `test/fixtures/browsertabs/`, and the
JXA both sides run is `scripts/`. `docs/DESIGN-APP-BROWSERTABS.md` has the port.
