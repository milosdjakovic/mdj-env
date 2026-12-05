# Vpn.spoon

VPN controls in one flat list that merges the connect and disconnect action with the
location search. `init.lua` is the composition root and the command policy, `engine.lua`
is the mechanism that drives a provider through `contract.lua`, and `providers/` holds one
file per backend. Two backends exist, Mullvad and IVPN, and one drives at a time. This is
Strategy wired through injection, the engine names no backend and a provider is the one
file that knows its concrete CLI.

**Why this file exists.** It records the backend dependencies, how the tool behaves when one
is absent, and the decisions behind supporting more than one, so the reasoning survives even
though the code only shows the result. Update it whenever the provider contract, the
switching behaviour, or the unavailable behaviour changes.

## The pure half, shared with Olm.app

`model.lua` holds everything that is a rule rather than a run: each backend's reading of its CLI's
output, its connect arguments, the location contract, the status words, the labels, the flags, the
target's rungs, the action row, the Provider choices and the rows. `init.lua`, `contract.lua` and
both providers call it. Olm.app's `app/Plugins/Vpn/Model.swift` is held to it by
`test/fixtures/vpn/model.json`, recorded by `test/vpn-record.lua`. A change to a rule goes into
`model.lua`, the fixture is recorded again and every changed case is read, and the Swift follows,
`docs/DESIGN-APP-VPN.md`.

## The state in files, shared with Olm.app

Since step 7.3b the provider choice and the last place per backend live in `state.json` under this
plugin's data directory, `~/.olm/data/vpn/`, and the order of places in `recency.json` beside it,
so Olm.app's list reads and writes the same three things.
- **`state.lua`** is the store for `state.json`. Its shape and its edits are `model.lua`'s
  `stateFrom`, `seedState`, `storedTarget`, `rememberTarget` and `withProvider`, which the Swift
  port shares through the fixture.
  - It reads the file again whenever the file's time, size or inode moved, the emoji memory's rule.
  - The first load that finds no file fills it from `olm.vpn.provider` and `olm.vpn.target`, and
    leaves both settings in place.
  - A file that will not read, or reads as the wrong shape, is moved aside under a stamped name.
  - Each target keeps only its three text fields. An empty targets table is written as `[]`, so a
    reader takes an empty array as an empty object.
- **The order** is the shared recency service's `file = true`, declared in the manifest.
- **Without storage** both stay in the settings, as before.

`test/cases/vpn-state.lua` pins the store.

Olm.app's side, since step 7.3c, is `app/Plugins/Vpn/Store.swift` for `state.json` and the shared
`RecencyFile` for the order. Only this side fills a missing file from the settings, since the app
must not read them.

## Adding a backend

A new file in `providers/`, one line in `PROVIDER_FILES` in `init.lua`, one entry in
`needs.tools` in `manifest.lua` naming the new provider as its `unit`, then the repository
half, a `DEPENDENCIES.map` line and a `Brewfile` entry. Nothing else in the plugin is
touched, and the Provider choices pick the new backend up on their own.

Olm.app's list needs it too: its arguments in `app/Plugins/Vpn/Cli.swift`, an entry in
`VPBackend.all`, and its readings in `model.lua`, which the Swift port follows through the fixture.

The five required methods are the ones every VPN genuinely has, and a new backend owes them and
the location shape below. `selectedLocation` is worth adding only when the backend really does
publish a readable selection, and leaving it out costs the tool nothing it cannot recover, since
the target it would have answered is remembered here anyway.

A location is one shape for every backend, and the backend fills in its own vocabulary. The
required fields are these.

- `id`, a stable unique key for the place.
- `label`, the row title.
- `detail`, the subtitle in the backend's own spelling (Mullvad, the country and city code, `al tia`) (IVPN, the full gateway host, `us-ca-sjc.wg.ivpn.net`).
- `countryCode`, which the flag is drawn from.
- `cityCode`, the backend's own key for the city, which `connect` reads back off a target and
  which this plugin treats as opaque (Mullvad, `tia`) (IVPN, the gateway host).
- `terms`, the list of what the place also answers to, each a code or a name a person would
  type as the place's own name and never prose, mandatory even when empty (Mullvad, the city
  code and the country code, `tia` and `al`) (IVPN, the host's first label and the country code,
  `us-ca-sjc` and `us`). The matcher splits a term at every non alphanumeric byte, so a term
  holding a dot or a hyphen is several words, which is why IVPN declares the first label and
  never the whole host. A term is never empty and never holds whitespace.

`country` and `city` are optional. The row builder reads only these fields, the title from
`label`, the subtitle from `detail`, the search names from `terms`, so no file here holds a
special case for one backend and a code the person types is found only because the backend
declared it. When a listing carries an entry that breaks this shape, `contract.validateLocations`
names the entry and the gap, the whole listing is refused with a console line naming the
backend. That line repeats in every fetch round, by design, so the console shows the listing is
still broken. Meanwhile the page shows a disabled row, The provider list breaks the contract,
with the subtitle see the console, instead of the waiting row, since nothing is on its way.

Naming where a connect goes is not the new backend's job. It implements `connect(target, cb)`
like the others and the row names where it is going, because the target comes from this plugin's
own policy rather than from anything the provider reports. Spelling the subtitle and declaring
the terms of a location is the backend's job, since only it knows its own vocabulary. No file
here names a backend except the roster line above, so there is no per backend wording to write
and no branch to add.

`contract.validate` checks arity as well as existence, and that is there for one specific
mistake. `connect` used to take the callback first, so a provider written that way, or a new one
copied from an older example, declares `connect(cb)` and passes every existence check there is.
Nothing then goes wrong loudly, the provider reads the target as its callback and the whole
connect goes quietly sideways. A method that takes a callback and declares no parameters is the
same silence, it simply never reports. What arity cannot prove is that a provider HONOURS the
target it accepts, so one that takes the argument and ignores it is still possible and no load
time check will find it. That is the real remaining gap and it is named rather than papered
over.

A scan of `providers/` was considered instead of that roster line, so a forgotten line would
be impossible. It was rejected because the dry contract gate loads this module against a
permissive `hs` stub where `hs.fs.dir` answers another stub rather than an iterator, so the
scan would hang the very gate that catches mistakes of this kind. The Provider choices recover
most of what the scan would have given, since a file with no roster line is a choice that never
appears in the one place a person goes to look for it.

## One backend at a time, not every backend merged

Merging every provider's locations into a single list was considered and rejected on three
grounds. Two VPN daemons cannot usefully both hold the routes. A single action row cannot
carry two tunnel states. And choosing a foreign city would flip the daemon underneath a
person as a side effect of picking a place, which is a surprise nobody asked for. So the
providers are a choice rather than a union, and the choice is made in the list rather than in a
config file.

The choice is Provider, a verb of the actions pane alone with `choices`,
`docs/PLAN-ACTION-PANEL.md` in the spoon. Until 2026-10-30 it was a page of its own, a child
presentation behind a settings row placed last in the location list. Moving it into the panel
took that row out of the list, so nothing sits among the locations that is not a location or
the action, and it made the choice reachable from every row rather than from one. Provider
names no `applies` for that reason, the missing tool row included. A provider whose tool is
not installed is answered `enabled = false`, so it is drawn dimmed and choosing it does nothing.

The launcher's scoped rows carry no Provider, since a hosted list offers only the verbs its
scope declares, and a backend is switched from this tool's own list.

## The contract shrank when the second backend arrived

`selectedLocation` used to be required and is now optional, probed for by name in
`engine.lua` before it is called. Mullvad holds a persistent location constraint that can be
read while the tunnel is down, so it can say where a connect would go. IVPN holds no such
thing, its own answer lives in a root owned settings file this layer may not read, and the
CLI exposes no reader for it. A method only one backend can answer is not a contract, it is
an interface extracted from a single implementation, so requiring it would force every future
provider to invent an answer it does not have.

The other shape change was `detail` on a location entry, first optional and now required. It is
the provider's own subtitle text for a location. The two backends do not spell a place the same
way, one naming a country and a city code and the other a gateway host, and neither spelling is
the general case, so a caller assuming either would be reading one backend's vocabulary into
every other. It was made required on 2026-10-19 together with `terms`, since a fallback spelled
in the row builder had been exactly that assumption. `decisions/olm-vpn.md` has the reasoning.

## Where a connect goes is stated, not read back

An earlier version of this file recorded that a bare `Connect` on IVPN was an accepted cost of
the shrunken contract, since only one backend could say where a connect would go. That cost is
gone, and the way it went is worth knowing, because the obvious fix was the wrong one and was
correctly rejected at the time.

The rejected fix was to guess the missing read, falling back to the top of the recency list and
calling it the selection. That is wrong for the reason it was refused. It claims to know
something about the daemon that it does not, and it goes wrong the moment somebody connects
from the backend's own app. Asking the CLI harder is not available either, which was rechecked
against the tool rather than taken from this file. `ivpn status` prints no location while the
tunnel is down and no subcommand reports the last used parameters that `connect -last` acts on.

What changed instead is the direction the question runs. `setLocation` is gone and `connect`
takes the target, so both backends implement one door that takes a where. Mullvad writes its
constraint and then connects, exactly what its `setLocation` did, and IVPN connects to the
gateway host directly, exactly what its `setLocation` did.

A target may name a country and no city, which the contract states and IVPN did not honour. It
read `cityCode` alone, so a country only target fell past that filter and left through the nil
path, connecting to the last used parameters while the row that sent it named a country. The
row was not lying, `targetLabel` resolves such a target to the country and says so, the connect
underneath simply went somewhere else and reported success. Nothing caught it, because accepting
an argument and ignoring it is exactly the defect `contract.lua` says its own arity check cannot
see, and it is worth knowing that the one hole the contract names out loud is the one that
opened. The fix is a filter flag rather than a different call, since this CLI always takes the
location as the positional value and the flag beside it only says which field to match against. A nil target is the remaining bare
connect, each backend's own answer to go wherever you would go on your own, and it is now a
fallback rather than the only thing one backend could offer.

That makes the row's title honest without any new read, and the honesty comes from a different
place than before. The title is no longer a claim about what the daemon remembers, it is a
description of what pressing the row will do, and it is true by construction because the row
carries the target it named and hands that exact value to the action. The descriptor carries it
for that reason rather than the dispatch reading `target` again, which would leave a window
where the row promised one place and delivered another. The drift the old note worried about,
somebody connecting from IVPN's own app, cannot make the label wrong any more, because nothing
relies on `-last` once a place has been chosen here.

Where the target comes from is this file's own policy, three rungs in order. A backend's own
published selection wins, since it is read live and follows a change made in that backend's own
app, which is why `selectedLocation` is still asked first and still worth having. The plugin's
own record of the last place it was asked for answers when there is no such reader, persisted
per backend under one settings key holding a table keyed by provider stem, the same identity the
stored provider choice joins on. That record is a fact about what this tool did rather than a
guess about the daemon, which is the whole difference from the rejected fallback.

The recency order is the third rung, and adding it is the second time this file has had to be
careful about that store. The old rejection stands where it was aimed, at using the recency top
to CLAIM what the daemon would do on a bare connect, which it cannot know. It does not reach
this, because the target is no longer a claim about the daemon at all. The recency order and the
target store hold the same fact, a place this tool was asked for, and differ only in what they
keep of it, an ordering of ids against a whole descriptor, so reading one is exactly as much of a
guess as reading the other.

What earned it was a real machine. The first open after this change read a bare `Connect` on a
backend whose recency order already held the last place chosen there, because the pick happened
before the store existed, so the tool was making somebody teach it a place it already knew. That
is not only a migration, it is what any store added after the fact costs on every machine that
was already in use.

It is filtered through the loaded locations, which is what keeps one backend's history out of
another's answer, since the shared recency instance holds keys from both and no two backends
spell a location the same way. That is the same property the shared instance already relied on
to be safe rather than a new assumption. It also cannot answer until the location list has
landed, since a remembered id is only a place once there is something to match it against, so
the list leg asks again when it arrives, guarded on the target still being empty so a real answer
from either rung above is never overwritten.

It keeps the row's own label beside the two codes, which looks redundant next to the city list
and is not. The codes cannot be turned back into words until the location list has landed, and
the action row is drawn before that on every open, so without the carried label a backend whose
`cityCode` is a gateway host would spell that host into the title, upper cased, for the first
moment of every open and then quietly correct itself.

Both rungs answering nil is a machine that has never connected to a place through this tool, on
a backend that publishes nothing, and that is the one case where the row still reads a bare
`Connect`. It is self limiting for the reason the old note gave, since choosing a location is
the normal first move anyway and every connect after it has a place to name.

## IVPN names the connected server on its own line, not in a labelled field

`parseStatusOutput` reads the hostname two ways and only one of them still answers. It asked for
a `Server` field, and the CLI prints no such field. What it prints under the state word, and only
while a tunnel is up, is one unlabelled line naming the server as `gateway [host], City (CC),
Country`. The labelled read is kept ahead of the new one rather than replaced, since a machine on
a build that does print it loses nothing, and a pattern that matches nothing costs a match
attempt.

What the absence cost is worth recording, because it was silent and it looked like the contract
working as designed. The hostname stayed nil, so `byHost` was never consulted, so a connected
tunnel could not name where it exits and the row read a bare `Disconnect` while the other backend
read `Disconnect from` a place. That is indistinguishable from this backend simply knowing less,
which is a thing this file elsewhere says is true and here was not the reason.

The gateway leading that line is the same value the `servers` listing puts in its own location
column, which is what makes this worth reading at all. It is already the key `byHost` is built on,
so the place resolves with no second call and no new vocabulary.

## Switching is a generation, not an assignment

`M.prepare` runs three reads off the main thread and none of their callbacks knows which
backend asked for them, so a switch mid flight would let one provider's location list land in
another's cache. Every switch bumps a counter, and every landing checks it before writing
anything and before counting itself down.

Both halves matter and the second is the less obvious one. Without the write fence a backend's
locations and its status land under another backend's name. Without the count fence the
abandoned round's own countdown still reaches zero, which clears the `fetching` guard and
flushes the pending list while the surviving round is still in flight, leaving the surviving
round unable to complete its own bookkeeping.

The order that exposes this is the abandoned backend answering **last**, which is the ordinary
case whenever the backend being left is the slower of the two. An offline probe that landed
the stale legs first passed with the fence entirely removed, because the surviving round's
writes simply overwrote them, so a test of this has to drain adversarially or it proves
nothing.

## Every provider is resolved, not only the active one

`resolveAll` hands every provider the path the shared resolver found before anything asks
which backend can drive. A provider reports itself unavailable until it has been given a
path, and both the Provider choices and the initial choice ask each provider that question.
Resolving only the active one, which is what the first version of this did, meant every other
provider answered a confident false however installed it actually was, so the choices read
`Not installed` for a working backend and the initial choice fell through to the first entry
in the roster rather than to the stored one. An offline probe caught it, nothing static would
have.

## The stored choice, and why a fallback is not persisted

The active backend is remembered in `state.json` since step 7.3b, `olm.vpn.provider` before it,
storing the provider's own file
stem rather than its display name, since the name is presentation and can be reworded while
the stem is the identity everything joins on. At load the stored choice wins when it still
names a provider that can drive, otherwise the first provider in the roster that can.

A fallback is deliberately not written back. A stored choice whose app has since been removed
keeps standing, so reinstalling that app puts the tool back where the person left it rather
than silently making a temporary fallback permanent. When nothing is available at all the
first provider is still returned, so the list opens to that one's missing tool row with
Provider still in the actions pane rather than to nothing.

## One recency instance is shared across backends

The shared lift to front service is one instance for the whole plugin rather than one per
backend, which is safe because it partitions on whether a key is remembered and leaves
everything else in arrival order, and because no two backends spell a location the same way.
One says `us/lax` and the other `gb.wg.ivpn.net`, so a key stored by one is never matched
while the other orders its own list. Sharing it also means an order somebody already built up
survived this change, which a per backend key would have discarded for nothing.

Nothing here may call the service's own `prune`, which would read one backend's ids as the
complete set of valid keys and forget every other backend's.

## The placeholder claims nothing that can change

`M.placeholder` resolves once, when the plugin registers, and the presentation contract wants
a plain string rather than something to call again later. So it names no backend and no
availability, since either would be frozen at registration and would then quietly contradict
the list the first time somebody switched. The rows say both of those things and are rebuilt
every time they are asked, which is where a claim that can change belongs.

## The backend dependency

Each provider shells out to one command line tool that its own VPN application installs,
`mullvad` and `ivpn`. A provider probes for nothing. The plugin's manifest declares both
tools, each with `unit` naming the provider that wants it, the shared resolver in
`lib/deps.lua` finds them once for the whole config, and `init.lua` hands each provider its
resolved absolute path through `configure`. So no install prefix appears anywhere in this
spoon and the same files work on either architecture.

The declaration used to sit in its own file beside `providers/mullvad.lua`, because that
provider is the only file that knows its tool exists, so adding a backend was a new provider
file plus its own declaration with nothing shared to edit. It sits in the plugin's single
`manifest.lua` now, and that is a real cost paid on purpose. Adding a backend means one entry
in a file every backend shares, so a provider is no longer quite self contained. What was
bought for it is that a tool is described exactly once, since the old arrangement had the
running config reading one place and the layer above reading another, and the two drifted
until ten tools had quietly stopped being declared at all. The `unit` field on the entry is
what keeps the half of the old placement that was load bearing, so a missing tool still names
the provider that wanted it rather than the whole plugin.

## What the provider knows, and what it must not

How to get the backend is not provider knowledge. `providers/mullvad.lua` exposes `M.name`
and an optional `M.install` carrying only a `note`, a plain sentence naming the application
that ships the CLI. That is a fact about the backend. Which package manager delivers that
application is a fact about the machine, and it lives one layer up, in `DEPENDENCIES.map`
at the repository root, joined to the declaration by the tool name.

An earlier version carried an install command here and let the unavailable row copy it to
the clipboard. It was removed. The command duplicated an answer the repository already held
exactly once, so the two could drift apart silently, and it put package manager knowledge in
the one layer whose whole rule is to declare a need and never answer it. What is left is the
honest division. The panel and the console line say Mullvad is missing, and
`src/check-dependencies.sh` in the repository says it comes from the `mullvad-vpn` cask, is
optional, and costs the VPN controls.

`contract.validate` does not require the install metadata, since it is optional. A provider
without it still gets a titled row and a generic log.

## Cities are ordered most recently used, the action row stays pinned

The cities under the action row are shown most recently used first, so the last place you
connected to leads them and the ones before it follow, with everything never chosen keeping
the provider's own order below. Choosing a city lifts it to the front, so it sits right below
the action row on the next open. This is command policy, so it lives in `init.lua`, the policy
file, not the engine or the provider, which stay ignorant of ordering. The order is a plain
list of location ids, newest first, persisted in `recency.json` since step 7.3b, one
`hs.settings` key before it, so it survives a reload or a reboot. It is kept an inline closure rather than its own module because it is a
single consumer with a little state, so a wrapper would be ceremony without a second caller.

The action row is deliberately outside this. It is added ahead of the list on the empty query
and always leads, so only the cities reorder and the connect or disconnect control never moves.
The reorder happens once when the relay list lands on open, not per keystroke, and a typed
filter reranks by match score anyway, so recency only decides the resting order of the
unfiltered list. An id that no longer names a relay simply never matches, so a stale entry is
inert rather than an error.

## Missing CLI degrades to a self explaining panel, not a dead key

When the active provider's `available()` is false the engine is left unwired and the list
presents a row that names the missing backend and, as its subtitle, the application that
provides it. The row is built with `enabled = false`, so the stage dims it and never
dispatches it. It is a label, not an action, because the only useful action would be to
install something and this layer may not know how. The reason is logged too, so the gap shows
both in the UI and in the console, and the repository answers the rest.

This replaced the old behaviour where a missing CLI logged once and made the open key do
nothing, which gave the user no on screen signal at all. The trade is that the tool is
never silently dead, opening it always shows something that explains itself. The engine
is only wired when the backend is present, so the unavailable panel makes no provider
calls and cannot stall.

That row is the whole list and it is not a dead end, because Provider in the actions pane
applies to it like any row, so somebody whose backend has gone missing can always switch to one
that is installed. Making that reachable is what lets this row stay a label rather than having
to grow an action.

The `available` flag is resolved once per activation, not per open, because whether a CLI
exists does not change while Hammerspoon runs. The separate `unavailable` state a live daemon
reports, when the CLI is present but the service is not answering, is a different thing the
engine already handles through `status()`, and it is not this panel. IVPN's own read of that
distinction is worth naming, since its CLI prints a failure sentence instead of a status
block when the daemon is unreachable, so a missing `VPN` line reads as unavailable rather
than being guessed at as disconnected. Reporting disconnected there would be confidently
wrong in the one case where being wrong matters, a tunnel that is actually up while the
daemon is merely unreachable.
