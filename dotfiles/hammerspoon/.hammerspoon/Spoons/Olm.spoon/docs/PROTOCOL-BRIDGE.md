# The bridge protocol, version 1

**Status, 2026-12-10.** Hammerspoon's end, `host/bridge`, is gone with step 9.2e7 of
`docs/PLAN-STANDALONE.md`, and Olm.app opens no socket for it. What follows still describes the
framing and the messages Olm.app speaks to each external plugin it runs, `olm/Sources/OlmBridge` and
`olm/Sources/OlmPlugins`, `docs/DESIGN-APP-PLUGINS.md`. Every part about the Lua side is history.

Written 2026-11-07, step 0.4 of `docs/PLAN-STANDALONE.md`, and revised the same day after its
adversarial review, whose findings and what became of each are in `decisions/olm-standalone.md`.
On paper only, no code implements it yet. It is what Olm.app and the Lua side running in
Hammerspoon say to each other from stage 2 on, so that the app can draw, search and navigate every
list while the rows, the actions and the preview panes of a plugin not yet native still come from
Lua. Everything after stage 2 stands on it.

Revised 2026-11-13 by step 2.1's probe, Milos choosing it. The transport is a Unix domain socket,
the app listens and the Lua side connects, and each message is framed by its length rather than
ended by a newline, the measurements and the reasons in `decisions/olm-standalone.md`.

## What it is for, and the rules it serves

The app owns the input field, the list, the highlight, the search and the chooser's window. The
Lua side owns what a plugin knows, which rows a list has, what choosing one does, which actions a
row offers and what its preview pane shows. Only that crosses, and five rules hold for every
message here.

1. **The app never waits for Lua to show a key typed or to move the highlight.** Every request is
   sent and answered on the app's own background work, and a late answer is merged or dropped. One
   thing waits by design, Return, see Choosing below, and it holds only itself, never typing.
2. **The app is the one authority on the highlight and the query.** Whatever Lua runs for a row,
   the request names that row by its ref and carries the query, and Lua answers about that row,
   never about a highlight it remembers. A key Hammerspoon hears while the app's list is open is
   handed to the app, which decides the row.
3. **A stale answer is recognised and dropped.** Two counters do it, one for the query and one for
   the highlight, below.
4. **Nothing that only Lua can hold crosses.** No function, no `hs.image`, no `hs.styledtext`, no
   table with a closure in it. A Lua value the app refers back to stays on the Lua side behind a
   ref. Pictures cross as file paths, icons as keys, styled text as plain text with runs.
5. **What a plugin does to its list is answered as effects, in order.** A handler may set the
   query, push, pop and redraw in one go, and the answer says all of it, so neither side guesses.

## The Lua side holds no chooser of its own for a bridged list

While the app shows a list, there is no Lua chooser behind it. The bridge host, `host/bridge`,
keeps its own table of the levels the app has open, each one the presentation it was opened from,
and it is a facade of the `Stage`, the same methods, `query`, `setQuery`, `setPlaceholder`,
`isShowing`, `isCurrent`, `push`, `pop`, `present`, `hide`, `refresh`, `selectedItem`, `textBudget`
and `textWidth`. The composition root hands the facade, rather than the `Stage`, to everything that
is handed a stage while the app shows the list, the stage words of every plugin and the hosts that
hold a stage of their own, the launcher's `_stage` and the `run` that hides before a verb, so no
caller reaches past it. Each of the facade's methods answers from the level table and the request
being handled, and records an effect, below. That is what makes the earlier rejection of an app
picker provider not reach this plan, `decisions/olm-standalone.md`, since nothing on the Lua side
mirrors the panel's state and no synchronous question crosses. The stage words and what each
becomes are in their own section.

## Transport and framing

The byte stream is a Unix domain socket at `~/.olm/run/bridge.sock`, open question 2 of the plan,
decided by step 2.1 on 2026-11-13 over local HTTP, which carries only the app's requests and would
leave the Lua side no way to send anything unasked. This protocol needs one ordered, reliable, two
way stream per connection, and the socket gives that.

- One message is its length in bytes as decimal digits, a single `\n`, then exactly that many
  bytes, one JSON object in UTF-8. `42\n{...}` is one message. The JSON may hold newlines of its
  own, since nothing looks for one. A reader takes the length line, then reads exactly the length,
  so a large message costs in step with its size. 2.1 measured `hs.socket` reading up to a newline
  at 3.1 s for a 4 MB message and 219 ms for 1 MB, and reading a known length at 85 ms and 22 ms.
- A message is at most 8 MiB. A peer that reads a longer length, or a length line that is not
  digits, closes the connection. No answer is allowed to come near it, see Size below.
- The messages are JSON-RPC 2.0. A request has `jsonrpc`, `id`, `method` and `params`, an answer
  has `jsonrpc`, `id` and either `result` or `error`, and a notification has no `id` and is never
  answered. Either peer may send requests and notifications.
- An `id` is a string, unique among that peer's outstanding requests, `a1` from the app, `l1`
  from the Lua side.
- Each peer handles messages in the order it reads them, apart from the coalescing rule under
  Generations.
- A JSON number used as an identity, a key or a generation, is an integer within 2^53, since
  larger ones lose precision in a JSON reader. A key outside that is sent as a string.

**Access.** The socket lives under `~/.olm/run/`, a directory of mode 0700, the socket 0600, both
set by the app as it listens, since a socket is created readable by everyone and `~/.olm/run` is
too today, measured in 2.1. The app checks each peer with `getpeereid` and refuses one that is not
the person's own user. The listener is the one that can, which is half of why the app listens.

## Who starts, and what happens when the connection goes

The app listens and the Lua side connects, one connection at a time, and the app takes a new one
in place of the old. Revised in 2.1 from the Lua side listening, since an `hs.socket` server
writes every message to every client connected and cannot tell one client from another, measured
on 2026-11-13, so a second client would read the app's answers, and only the listener can check
its peer. The Lua side connects when it loads and whenever the app posts the distributed
notification `local.olm.Olm.listening` as it starts listening, and otherwise tries again with a backoff of 0.25 s
doubling to 5 s while the olmapp piece is on. A test client stands in for either side by listening
on, or connecting to, the same path.

On a lost connection the Lua side closes every level the app had, calling each presentation's
`onClose`, and forgets every ref. The app drops every level, and a list that was showing hands back
to the Lua Olm, condition 5 of the resting point, reopening in the Lua chooser with the input
field's text kept. Nothing outlives a connection, so a reconnect starts from `hello`.

The app keeps its socket file. It watches the run folder, and a quarter second after the file is
gone it binds again and posts `local.olm.Olm.listening` again, so the Lua side reconnects at once. A
program that removes the file to bind its own, the live check standing in for the app, keeps the path
while it holds it, and the app takes it back once that program's file is gone. Until 2026-11-16 a
removed file left the app listening on a path nobody could reach, its launcher empty until it was
relaunched. The launcher a person opens with no session shows one status row, Hammerspoon is not
connected, and asks again at each query, so a connection made while it is up answers the next key.

## hello

The app's first request is `hello`, and the Lua side answers nothing else first.

```json
{"jsonrpc":"2.0","id":"a1","method":"hello","params":{"protocol":1,"app":"0.1.0","features":[]}}
{"jsonrpc":"2.0","id":"a1","result":{"protocol":1,"olm":"2026-11-07","features":[],
  "limits":{"message":8388608,"rowLimit":50,"name":65536}}}
```

`protocol` is the major version. A Lua side that does not speak the app's answers `-32010` and the
app stays unconnected. Inside one version a field nobody knows is ignored, a method nobody knows
answers `-32601`, and a value of an enumeration nobody knows, a new effect, a new outcome, is read
as nothing and logged, so a newer peer never makes an older one act. A feature both sides list in
`features` may be used. Removing a field or changing its meaning is a new major version.
`limits.rowLimit` is the chooser's own default, `chooser.rowLimit` in `settings.toml`, which
a level that declares no limit of its own uses, as the Lua stage does. Revised 2026-11-13 by step
2.3, since it named the engine's `ROW_LIMIT`, which is the setting handed in and not a number of its
own, and 2.2 sent 200 where the Lua stage cut at 50.

After `hello` the app sends `metrics`, below, and the session is open. Step 2.3 opens the session at
`hello` and leaves `metrics` for 3.2, the first step with a list of the app's to measure.

## The words both sides use

**A level** is one list the app shows, the launcher, a tool's own list, or a child a row pushed.
It has an id the Lua side mints, `v7`, valid until it is closed or the connection goes.

**A ref** names a Lua item the app cannot hold. A row's ref is `<level>.<n>`, `v7.112`, and the
Lua side gives the same ref to the same key for as long as the level is open, so a ref outlives any
one answer. An unknown ref answers `-32012`.

**A key** is a row's identity across answers. The plugin's own `item.key` is it where one is set,
as the stage holds the highlight by today, `host/stage/init.lua`. Most plugins set none, Clipboard
History and File Search among them, and rule 5 of the plan forbids asking them to, so the bridge
host mints one. It keeps a table keyed weakly by the item table itself and gives an item it has
seen before the key it had, so a supplier that hands back the same item tables across builds, as
Clipboard History's cache does, keeps its keys. An item built afresh on every call gets a fresh key
each time, and its rows are sent whole, which is the cost of such a supplier, measured at the step
that serves it.

**Two generations**, both whole numbers the app counts per level. `q` is raised on every change of
the input field. `h` is raised whenever the highlighted row becomes another row, a different ref,
and never by typing that leaves the same row highlighted. See Generations.

## The row

A row is a JSON object. Every field but `ref` and `title` may be absent, an absent one reads as
its default exactly as `lib/chooser/rank.lua` reads it, and the search fields mean what that file's
vocabulary says. The fixtures in `test/fixtures/ranking/` are what the app's ranking is checked
against.

| Field | Type | Meaning |
|---|---|---|
| `ref` | string | the Lua side's handle for this row's item |
| `key` | string or integer | identity across answers, the plugin's `item.key` |
| `title` | Text | the name, the primary search field |
| `subtitle` | Text | the line under the name, a secondary search field |
| `keywords` | list of strings | words it answers to without showing them |
| `names` | list of strings | further names, matched like the title, never shown |
| `filterText` | string | replaces the title and the subtitle as the primary field |
| `pinned` | bool | never scored, trails under a typed query |
| `fromQuery` | bool | made from what was typed, leads under a typed query |
| `tier` | number | a smaller tier sorts first |
| `bonus` | number | 0 to 1, orders equally good matches only |
| `memoryKey` | string | the launcher's memory key for this row, see The launcher |
| `enabled` | bool, default true | a disabled row is shown and never chosen |
| `chord` | Chord | the shortcut drawn at the row's end |
| `section` | string | the heading of the group the row starts |
| `icon` | Icon | what is drawn before the title |
| `picture` | Picture | a real picture, drawn instead of the icon |
| `tint` | Role | the colour role the icon is drawn in |
| `labels` | object | `primary` and `secondary`, the words the bottom bar uses for this row |

The Lua side builds each row from what the supplier returned. A `subTitleFn` is called and its
answer sent, an `hs.styledtext` is sent as Text, the item stays behind the ref, and a field this
table does not name is not sent. `labels` is sent only when the presentation declares
`labels(item)`. The engine's own Show more row is the app's, never sent.

**Text** is a plain string, or `{"runs":[{"text":"...","role":"...","weight":"..."}]}` whose texts
joined make the string, so no offset is counted in one encoding and read in another. A run names a
typography role and a colour role of the UI kit. Search reads the joined text.

**Bytes that are not UTF-8.** Every string the Lua side sends is made valid UTF-8 first, each
invalid sequence replaced by U+FFFD, since one bad byte in a clipboard entry must not fail a whole
answer. A row whose text was changed this way carries `"lossy":true`, and a shadow comparison
skips it.

**Chord** is a list of key names from `lib/kbd.lua`, `["cmd","return"]`, as `kbd.wire` gives the
Swift library today, never glyphs and never one joined string.

**Icon** is one of these, and the app resolves it itself.

- `{"owner":"clipboard","key":"pin"}`, an icon a manifest declares, see `icons`.
- `{"emoji":"🍕"}` or `{"sf":"folder.fill"}`, a content icon spelled directly.
- `{"app":"com.apple.Safari"}`, an application's own icon, taken from the system.
- `{"file":"/Users/.../report.pdf"}`, the icon the system shows for that path.
- `{"mark":"chosen"}` or `{"mark":"on"}`, the state marks `lib/icons/rows.lua` stamps today.

**Picture** is `{"path":"/abs/path.png"}`, a file NSImage opens. Where the Lua side holds a
picture only as an `hs.image`, it writes it once into `~/.olm/cache/bridge/` under a name taken
from its content and sends that path, and the cache is pruned by age, never while a level that
sent it is open.

A row sends its `picture` only where it names no Icon the app resolves itself, so an app row that
also holds its icon as an `hs.image` sends `{"app":...}` alone. The app draws a picture as it is,
in its own colours, and never tints it.

**Role** is one of the eight colour role names of the UI kit.

## Size

No answer may come near the message limit, so three bounds hold.

- **Rows are sent as changes.** A level's rows have a revision, and an answer sends only what
  changed since the revision the app says it has, by key, see Rows.
- **A long name is sent once and cut.** Each entry of `names` is at most `limits.name` bytes,
  64 KiB, cut at a character boundary, and the row carries `"namesCut":true`. A clipboard body is
  the case this exists for, and a match that only the cut part held is a known difference the
  shadow log allows. `names` travels apart from the rest of the row, as `namesId`, a hash of its
  content, and the list itself is sent only the first time that hash is sent on the connection, so
  a body crosses once whatever the row around it does. The host hashes a names list once per list
  table it is handed and reuses the hash while the same table comes back, so a supplier that keeps
  its tables costs no hashing per keystroke.
- **An answer over 4 MiB is split.** The Lua side sends the change in parts, each its own `rows`
  notification with `part` and `of`, and the app applies them when the last has come.

## icons

`icons` asks for every icon one owner's manifest declares, once per connection and again after a
`catalogChanged`.

```json
{"jsonrpc":"2.0","id":"a2","method":"icons","params":{"owner":"clipboard"}}
{"jsonrpc":"2.0","id":"a2","result":{"icons":{"pin":{"sf":"pin.fill","emoji":"📌"}}}}
```

The app draws them by the same preference the Lua side has today, `lib/icons/`, and a key the
table lacks is drawn blank and logged once.

## metrics

The app sends the notification `metrics` after `hello` and whenever the chooser's width changes,
from step 3.2.

```json
{"jsonrpc":"2.0","method":"metrics","params":{"textBudget":612,"font":{"title":"body","subtitle":"caption"}}}
```

`textBudget` is the pixel room a row's text has, what `stageTextBudget` answers, and `font` names
the typography roles the rows are drawn in, so `stageTextWidth` can measure a string on the Lua
side in the same role and answer pixels without a round trip. A measurement is approximate across
the two renderers, and FileSearch's eliding of a long path, its one reader, tolerates that.

## Opening a level, and a fresh list

`open` asks the Lua side to open a list.

```json
{"jsonrpc":"2.0","id":"a4","method":"open","params":{"what":{"tool":"clipboard"},"query":""}}
{"jsonrpc":"2.0","id":"a4","result":{"level":{"id":"v7","placeholder":"Clipboard History",
  "previewPane":true,"previewPaneWidth":480,"titleLineBreak":"truncateTail",
  "ranking":"app","rowLimit":"default"}}}
```

`what` is `{"launcher":true}`, `{"tool":"name"}` with the registry's name, or `{"alias":"vpn"}`.
A tool the bridge does not serve yet answers error `-32013` and no level, and the app keeps the row
that led there in place rather than closing and opening the Lua chooser, step 3.3. Since step 3.8 a
tool the config hosts answers its hosted level as the only level, the fields a push carries, which is
how a tool's own key opens it, the app handed `olm://tool?name=<name>` by the bridge host first.
Since step 3.9 a tool's cycle key asks `{"tool":"name","cycle":true}`, handed
`olm://tool?name=<name>&cycle=1`, and the level carries `"cycle":{"idle":0.8}`, the seconds the Lua
stage's `CYCLE_IDLE` says, which the app shows bare and completes by itself after that idle. Each
further press of the key reaches the app as the list verb `cycleStep`, the distributed notification
`local.olm.Olm.verb` every list key takes, and a press heard before the list is up is owed to it.

The level's fields are the presentation's own, sent as values, and sent again in the effect
`level` whenever the Lua side sees one change, since the placeholder may be a
function it calls.

- `fit` is `true` for a list as tall as its rows, docs/DESIGN-FIT-HEIGHT.md, absent for every other,
  and the app sizes and animates its window by the same rule geometry.lua's `fitRows` states.

- `ranking` is `"app"`, the app ranks with its port of `rank.apply` and the shared matcher, which
  is every presentation that declares no matcher, or `"source"`, the presentation declared
  `matcher = false` and the Lua side's order is final.
- `rowLimit` is a number, `"none"` for a presentation that declared `false`, or `"default"` for
  one that declared nothing, which is `limits.rowLimit`. The Show more row and its paging are the
  app's own.

`close` with `{"level":"v7"}` closes a level the app has left, answering `true`, and an unknown
level answers `-32012`. Every ref of the level goes with it.

**A list opened by Lua.** A plugin that opens its own list, `stagePresent`, about seventeen plugins
today and Caffeinate the first one step 3.3 serves, and the launcher's hand over to a scope, both
start a fresh stack. The Lua side sends the notification `present` with a level as above and an
initial `query`, and the app shows it as the only level, replacing whatever was showing. The same
reaches a list Hammerspoon opens by a chord, step 3.6.

## Rows

`rows` asks for a level's rows for what is in the input field.

```json
{"jsonrpc":"2.0","id":"a5","method":"rows","params":{"level":"v7","q":12,"query":"img cat","have":"r3"}}
{"jsonrpc":"2.0","id":"a5","result":{"q":12,"revision":"r4","changes":{
  "upsert":[{"ref":"v7.991","key":"k991","title":"cat.png","namesId":"n5e1","picture":{"path":"..."}}],
  "remove":["k12"],"order":["k991","k7","k3"]},"names":{"n5e1":["a cat on a mat"]},
  "fromQuery":[],"exclusive":false,"rankText":"cat"}}
```

- `revision` names the level's rows after this answer. With `have` equal to it the answer carries
  no `changes`. Otherwise `changes` holds the rows that are new or differ, by key, those removed,
  and `order`, every key in the supplier's order. A level whose rows have no keys is sent whole,
  as `"rows":[...]` in place of `changes`, which is why a row with no key costs more.
- `names` holds each names list whose `namesId` this connection has not carried before, see Size.
- `fromQuery` are the rows made from what was typed, a calculator answer, a conversion, a hosted
  scope's rows, leading as rank.lua says.
- `exclusive` true means `fromQuery` replaces the supplier's rows for this query, the launcher's
  query source that claims the query, so `vpn foo` shows only the scope's rows.
- `rankText` is what the presentation's `searchText` made of the query, the text the app ranks by,
  absent when it declares none. An empty one keeps the supplier's order. One that raised is sent
  empty with `rankTextError`.
- `handOver`, step 3.3e, a launcher claim whose typed word hands the list over to a tool's own:
  `{"native":{"name":"filesearch"},"prefix":"/ ","query":"foo"}` for a tool the app serves itself,
  or `{"push":{"parent":"v1","level":{...}},"prefix":"st ","query":""}` for a hosted one, its level
  already open, opened once per query and answered again while it stays open. The app pushes it
  while the text it asked for is still the field's, `prefix` kept in the field and `query` the
  level's own text, and closes a pushed level it never showed. Absent for any other answer.

The Lua side runs the supplier for every `rows` it does not coalesce away, then compares each
row's fields, `names` by its hash, with what it last sent for that key and sends only the
difference, so a field a supplier rewrites on a cached row, a bonus, is still seen. The supplier
still runs once per pause in typing, on Hammerspoon's thread, the cost the resting point names. It
no longer holds a key typed in the app.

**Between a keystroke and its answer** the app ranks the rows it holds by the newest `rankText` it
has. A list whose supplier narrows by what was typed, Clipboard History's kind prefix among them,
can show for a moment rows the answer will remove. That is drawn and never acted on, see Return.

The launcher is a level like any other. Its rows carry `memoryKey`, and its memory is described
under The launcher.

## Generations

`rows` carries `q`. `describe`, `actions`, `choices`, `run`, `choose` and `key` carry both `q` and
`h`. Every answer and every notification about a level carries the `q` it was computed from, and
`paneDrawn` and `bar` carry the `h` too.

- The app drops a `rows` answer whose `q` is older than the newest `q` it sent for that level, and
  only then. Moving the highlight never makes a rows answer stale.
- The app drops a highlight answer, `paneDrawn`, `bar`, `actions`, `choices`, whose `h` is older
  than the level's newest, which happens only when the highlight moved to another row since. A
  preview or a bar computed while the person typed over the same row is kept.
- An effect that writes the input field, `setQuery`, carries the `q` it was computed from, and the
  app applies it only if the field has not changed since that `q`, otherwise it drops it and logs,
  so a plugin never overwrites what the person typed after it. A `push` or a `present` that
  arrives as a notification, outside any handler, the launcher's hand over on its next tick among
  them, is gated the same way. Effects in the answer to a request apply as sent.

The Lua side is one thread. When it reads a `rows` or a highlight request, it first reads every
complete message already waiting, and a request superseded by a newer one of the same method for the
same level is answered at once with `-32011`, stale, and never run.

## The highlight

The app sends the notification `highlight` whenever the highlighted row or the input field of the
top level changes, and when a level opens, closes or comes to the top.

As built in step 3.3d it is sent only for a hosted level whose pane is drawn in Lua, once the
highlight has rested for the level's settle, once per highlight generation, with `ref` null for no
row or a status. `positioned {level, frame, paneFrame}` goes before it, when the level opens and
whenever the window is placed again under it. A rebuilt list whose highlighted row keeps its key
with a new item is told to `onHighlight` again by the Lua side itself, after its `rows` answer.

```json
{"jsonrpc":"2.0","method":"highlight","params":{"showing":true,"level":"v7","q":14,"h":31,"ref":"v7.112","row":3,"query":"img cat"}}
```

The Lua side calls the presentation's `onHighlight` with that item, once per change of `ref`, so
a plugin that draws its preview pane on highlight still does, and keeps the latest for two readers
only, `isShowing` of the surface `lib/nav.lua` routes list keys to, and `stageSelectedRow` outside a
handler, which is why it carries `row`, the highlighted row's place in the list as shown. No action, verb or choice ever
reads it to decide which row it is for, rule 2 above.

## Running anything, and the effects that come back

Every way a person acts on a row is a request that names the row and the query, and every answer
is the same shape, `{"effects":[...]}`, the ordered list of what the handler did.

| Request | What it is | Lua runs |
|---|---|---|
| `choose {level, q, h, ref, row, query, mods}` | Return on a row | `intercept`, then `select` |
| `run {level, q, h, ref, row, query, action, choice}` | an action from the actions pane or a bar item | the action, with the item |
| `key {level, q, h, ref, row, query, chord}` | a chord the app's input field heard that the app does not own | what the keymap binds to it there |
| `back {level, q}` | Backspace on an empty input field | the presentation's `back` |
| `close {level}` | the app closed the level | `onClose` |

While a handler runs, the facade answers `stageSelectedItem`, `stageSelectedRow` and `stageQuery`
from the request's own `ref`, `row` and `query`, never from the latest highlight. A deferral the
host itself schedules for that request, the actions pane's run on the next tick, the launcher's
deferred `_runItem`, captures the same context and answers from it when it runs. That is what keeps
a delete on the row the person chose even when the highlight moved a moment later. A plugin that
defers work of its own and reads the stage words later reads the latest highlight, as it does
today, and the step that serves that plugin checks whether that matters for it. The requests that
act on a row carry `row` beside `ref` for this.

The effects are recorded as the handler calls the stage words, in order, and sent when it returns.

| Effect | Comes from | The app |
|---|---|---|
| `{"rows":{"level":"v7","hold":true}}` | `intercept` answered `"stay"`, or `redrawPresented` with resetRow false | asks for rows again, the highlight kept on its key |
| `{"rows":{"level":"v7","hold":false}}` | `intercept` answered `true` with no other effect, or `redrawPresented` with resetRow true | asks for rows again, the highlight on the first row |
| `{"push":{"parent":"v7","level":{...}}}` | `stagePush`, or `select` returning a presentation | shows the child |
| `{"pop":{"level":"v7"}}` | `stagePop` | pops that level if it is still open, and every level above it |
| `{"setQuery":{"level":"v7","q":14,"query":"vpn "}}` | `stageSetQuery` | writes the field if it has not changed since `q` |
| `{"setPlaceholder":{"level":"v7","text":"..."}}` | `stageSetPlaceholder` | changes it |
| `{"level":{...}}` | a level field changed | replaces those fields |
| `{"present":{"level":{...},"query":""}}` | `stagePresent`, a hand over | shows a fresh stack |
| `{"native":{"name":"filesearch"}}` | a push of a tool the app serves itself | pushes the app's own source for that name, step 3.3e |
| `{"unserved":{"tool":"name"}}` | a push or present of a tool the bridge does not serve | keeps the row in place, step 3.3 |
| `{"hide":{}}` | `stageHide`, or `select` returning nothing | hides the chooser |
| `{"after":"hidden"}` | work the host deferred until the chooser is gone | sends `hidden` once it is |
| `{"requery":{...}}` | `choose` on a row the supplier no longer shows for that query | shows the fresh rows, chooses nothing |

`intercept` answering `true` is a swap only when the handler did nothing else. The launcher's own
intercept answers `true` after seeding a query or pushing a tool, `lib/rowintercept.lua`, and then
its effects say what happened, `setQuery` or `push`, and no rows effect is added.

An effect naming a level that is no longer open is skipped by the app. A `pop` that closed levels
already answers `close` for none of them, since the Lua side closed them itself. An unknown ref or
level answers `-32012`, and the app closes that level and asks for nothing again, so no request
can loop.

**Work after hiding.** A row that opens an app, pastes or moves a window must run after the
chooser is gone, or it lands in Olm.app. Two things guard it. Olm.app's chooser is a nonactivating
panel, as the swift chooser is today, so Olm.app never becomes the active application and the app
the person was in stays frontmost under it. And the app applies a `hide` effect before anything
else in an answer and before reading the next message. Work the host defers itself, the launcher's
`_runItem`, waits behind the effect `{"after":"hidden"}`, the app sends the notification `hidden
{level}` once its window is ordered out, and the host runs the work then, with a fallback of 1 s if
`hidden` never comes, replacing the launcher's 0.1 s timer. Work a plugin defers on its own timer,
`lib/paste.lua` waiting for the modifiers to lift, starts inside the handler and lands wherever the
frontmost app is when it fires, which the nonactivating panel keeps the right app, so it needs no
handshake. The step that serves Clipboard History checks it live.

A `choose` on a hosted level may carry `"retype":{"code":0,"mods":["shift"]}`, step 3.9, a key typed
over a cycled list, which completed it. Where the choice closes the list the host answers `after
hidden` too and, once the app says `hidden`, posts that key down into the app in front, as the Lua
stage's `_onBareKey` does, Hammerspoon holding the Accessibility grant posting needs. A hosted level
says `hidden` before it closes when an answer asked for it, as the launcher's level does.

**What 3.1 serves.** `choose` for the launcher, and the notification `hidden`. A row that would
become another list, a tool, an alias or a scope's word, answers `{"unserved":{"name":"..."}}` with
the row's name until hosted lists are served at 3.3, and runs nothing. A disabled row answers no
effects. Any other row is recorded as the launcher records a pick, under the request's query, and
answers `hide` then `after hidden`, its run waiting for `hidden` or a fallback of 1 s, whichever
comes first, and running once. `mods` and `h` are read by no launcher row yet.

**What 3.3 serves.** A hosted tool's own list, Keep Awake first and Volume second, docs/DESIGN-APP-HOSTED.md. The
config's `hosts` beside `serves` names the tools, by the name their presentation carries. A
launcher row that would push such a tool's presentation answers
`{"push":{"parent":"v1","level":{"id":"v2","name":"caffeinate","placeholder":"...","ranking":"source","rowLimit":"default","fit":true}}}`,
the level already open on the Lua side, `ranking` `source` for a presentation whose matcher is
false, and the row is promoted and remembered as the Lua launcher's intercept does it. The launcher
asks what the row would push, `lib/rowintercept.lua`'s `presentationFor`, and never runs its
intercept, so a row of a tool not hosted, an alias or a scope's word still answers `unserved` and
runs nothing. On a hosted level `rows` answers the presentation's rows stamped with their icon's
owner and with no memory key, `choose` runs its `intercept` and then its `onSelect` inline, a true
answer giving `{"rows":{"hold":...}}`, `"stay"` holding, a child giving another `push` and nothing
giving `hide`, `back {level}` answers `{"handled":bool,"effects":[...]}`, the app popping on false,
and `close` forgets the level. Of the stage words only `redrawPresented` is recorded yet, by
host/bridge/facade.lua while a request runs, and sent as the `effects` notification from outside
one, to each hosted level showing that tool's top level or the child its token names, the Lua
stage's own redraw running as before. A launcher `rows` answer carries `"fit":true` while a scope
whose tool's list fits claims the query, the Lua launcher's `setFit`, and the app sizes its window
by it.

**What 3.3e serves.** A tool the app serves itself, File Search, is never a Lua list in the app.
Its launcher row answers `{"native":{"name":"filesearch"}}`, the presentation's name lowercased,
and the app pushes its own source of that name over the launcher, a name it holds no source for
pushing nothing and logged. A launcher `rows` answer whose claim hands its list over carries
`handOver`, see Rows, the Lua launcher's own hand over, which needs the Lua launcher on screen,
never run.

**What 3.3b serves.** A hosted level's actions pane. The pushed level carries `actions`, every
action its list's actions pane lists, which the app runs. `actions {level, h, ref}` answers those
that apply to the row with their titles, as above. `choices {level, h, ref, action}` answers the
level the action opens, each `{choice, title, subtitle, icon, current, enabled}`, with `on` for
a switch of its own, which the app flips in place and asks the level again, and a confirm
action's level is asked the same way, answered Cancel, with `cancel: true`, and then the confirm
row, so the app needs no confirm title of its own. A choice crosses as its ref, its value kept on
the Lua side until the level is asked again. `run {level, q, h, ref, row, query, action, choice}`
runs the action through the surface of the tool that owns the list, with the choice's value, and
answers what it called as effects, a disabled choice or Cancel running nothing. The launcher's own
level carries no actions pane, its only action repeating Run, so all three answer `-32601` there.

**What 3.3c serves.** The stage words a hosted list's own code calls, while a request from the app
runs it, through the bridge host's `hostedWord`, which the root's words ask first.
`stageSelectedItem`, `stageSelectedRow` and `stageQuery` answer the request's own row, place and
query. `stageHide` is the effect `hide`, `stagePop` is `{"pop":{"level":...}}` naming the level the
request ran on, `stageSetQuery` is `{"setQuery":{"level":...,"q":...,"query":...}}`, and
`stagePush(child)` is a `push` of a level of its own. A `run` whose verb hides answers `hide`
first. Outside a request every word acts on the Lua stage as before. A hosted level keys its rows by
the `key` a row states, else by its item, a plain string or number by its value, so an unchanged
row is never sent again, Emoji's glyph rows among them. A row's icon `{app = bundleID}` crosses as
the application's own, a tab row naming its browser, whose Lua list draws its own picture.

**Return while an answer is out.** `choose` carries the `q` and the query it was pressed on, and the
Lua side never chooses a row its supplier would not show for that query. When the rows it last
computed for the level were for an older query, it runs the supplier for the request's query first,
and when the ref is not among those rows it runs nothing and answers the effect `{"requery":{"level":"v7","q":14}}`,
on which the app shows the fresh rows and chooses nothing, so a quick Return after `img cat` never
pastes a text entry. A person presses Return again on the list they now see. The app sends
`choose` at once and keeps typing and the highlight live while it is out, and a key typed before
the answer raises `q` and the app ignores whatever that answer would have shown.

## The actions pane

`actions` asks for the actions pane of a row. The Lua side builds the rows as `lib/hints.lua` does
today, calling each action's `applies` for that item itself.

```json
{"jsonrpc":"2.0","id":"a7","method":"actions","params":{"level":"v7","q":14,"h":31,"ref":"v7.112"}}
{"jsonrpc":"2.0","id":"a7","result":{"h":31,"actions":[
  {"action":"paste","title":"Paste","chord":["return"],"section":"Clipboard History","closes":true},
  {"action":"pin","title":"Pin","chord":["cmd","p"],"icon":{"owner":"clipboard","key":"pin"}},
  {"action":"forget","title":"Delete","confirm":"Delete This Entry"},
  {"action":"saveAs","title":"Save As","choices":true}]}}
```

An action that does not apply is left out. `confirm` is the confirm row's title, `choices` says
picking it opens a level of choices, which `choices` asks for, each with a `choice` ref and
`title`, `subtitle`, `icon`, `current` and `enabled`. `run` takes the action and the choice.

## The keys

Two places hear keys, and each hands the decision to the side that owns it.

**The app's input field** owns typing, Backspace, the arrows, Return, Escape, Tab, Command and a
digit, which chooses that slot as the engine does today, `_chooseSlot`, and Command and slash, which
opens the info pane the app draws. A chord it does not own, Command and Return for the secondary
action, an action's own chord such as Command and P, is sent as `key` with the highlighted row, and the Lua side resolves it against the keymap
and the gates it holds, `lib/nav.lua`, and runs it. The app does not keep a copy of the keymap
until stage 5 moves the keys, rule 1 of the plan.

**Hammerspoon's leaders**, Hyper and META, still bind every chord until stage 5. A list key heard
there while the app's list is open, Hyper and J among them, is never run on the Lua side against a
remembered highlight. The surface `lib/nav.lua` routes to is an adapter that forwards it to the app
as the request `verb`, and the app acts on its own highlight.

```json
{"jsonrpc":"2.0","id":"l3","method":"verb","params":{"verb":"selectNext"}}
{"jsonrpc":"2.0","id":"l3","result":{}}
```

The verbs the app runs itself are `selectNext`, `selectPrev`, `close`, `openActionsPane`,
`showInfo`, `insertSelected` and `refresh`. Any other verb, `primary`, `secondary` or a plugin's
own, is sent as `{"verb":"run","action":"..."}`, and the app answers it by sending `run` for its
highlighted row, so the row is the app's. The Lua side never waits for a `verb` answer, and a key
is never held for the app. `leaderHeld` stays Hammerspoon's own state and is answered there.

## The preview pane

The Lua side is a backend of the shared preview pane, `lib/previewpane.lua`, so a plugin draws
exactly as it does today, through `pane.show`, `pane.draw` and `pane.clear` from its own
`onHighlight`, `onPositioned` or a later callback, and the backend sends what was drawn. A plugin is
handed one pane at `configure` and keeps it, while the list it draws for may be shown by the app or,
with the app gone, by the Lua chooser. So the pane a plugin holds becomes a router over two
backends, the one it has today and the bridge's, and the host points it at the bridge while the
app shows that plugin's level and back when it does not, so the plugin never learns which,
rule 5 of the plan.

The app sends the notification `positioned {level, frame, paneFrame}` when the chooser or the pane
is placed, and the Lua side calls `onPositioned` with those frames, so `pane.inner()` answers the
pane's inner size from then on, as it does today once docked. `paneFrame` null is the pane gone,
`pane.hide()`.

What a plugin drew arrives as the notification `paneDrawn`.

```json
{"jsonrpc":"2.0","method":"paneDrawn","params":{"level":"v7","q":14,"h":31,"ref":"v7.112",
  "elements":[ ],"contentHeight":900,"keepScroll":false}}
```

`ref` and `h` are those of the highlight the plugin was last told, and the app drops a `paneDrawn`
whose `h` is not its level's own. The shared empty state, `pane.clear()`, crosses as elements like
any paint. `keepScroll` keeps the app's scroll offset rather than returning to the top. Served since
step 3.3d, `host/bridge/pane.lua`, with `positioned` and `highlight` from the app.

`elements` is the list `native/Pane.swift` draws and `PaneReader` in `native/Lua.swift` reads, as
JSON, every attribute that reader reads: `type` of `rectangle`, `segments`, `image`, `text` or
`resetClip`, `action` of `fill`, `stroke`, `strokeAndFill`, `clip` or `skip`, `frame` in points or
percent strings, `fillColor`, `strokeColor`, `strokeWidth`, `strokeCapStyle`, `strokeJoinStyle`,
`roundedRectRadii`, `coordinates`, `closed`, `imageAlpha`, `imageAlignment`, `imageScaling`,
`text`, `textFont`, `textSize`, `textColor`, `textAlignment`, `textLineBreak`, `id` and
`trackMouseUp`. The kit resolves a typography role to `textFont` and `textSize` before an element
is handed over, which is why a pane element may carry a font when a row may not. Three values
differ from today, since what Lua hands the canvas now cannot cross. `image` is a Picture, a colour
is `{red, green, blue, alpha}`, every colour the kit resolved, and `text` is either a plain string
with `textFont`, `textSize` and `textColor` beside it, or the kit's one run of styled text as
`{string, font, size, color, alignment, lineBreak, lineHeight, tight}`, `tight` saying the run is
never tightened before it is cut, the mono font's rule. An element whose text or picture cannot
cross is left out and said once in the console.

The app owns the scroll and moves the content at once. A painter with a fixed header would need
the notification `scrolled {level, y}` once the scroll settles, kept as `view.scrollY`. It is not
sent yet, since under the native scroll every pane served today reads an offset of zero.
A press on an element with `id` and `trackMouseUp` is the notification `clicked {level, ref, id}`.

## The bottom bar

The Lua side sends the notification `bar` with the model `lib/hints.lua`'s `bottomBarModel` builds,
`right` and `keys` as bar items `{label, chord, action, section, lead, fit}`, `keysChord`, `title`,
`infoIcon` as an Icon and `panelTitle`, with the level, `q` and `h`. It sends it when a level
opens, after a `highlight`, and when its own quarter second check of gates and live labels, the
one the engine runs today, finds the model changed. A bar item's `action` is sent back as `run`
for the highlighted row.

## The launcher

The launcher is opened with `{"launcher":true}` and served like any level, its rows carrying
`memoryKey`, the launcher's `recencyKey`, a kind prefix and an identity, `app:com.apple.mail`. A row
that is live, a subtitle from `subTitleFn` or a `when` predicate, is re-evaluated on each `rows`
and sent as a change only when it differs.

Its learned memory, `lib/queryassoc.lua`, stays with the Lua side, which records a pick on every
`choose` from the query the request carries, since the launcher reads the query through its
`_stage`, which is the facade. So that ranking never waits for it, the Lua side
sends the memory itself rather than a bonus per query. `open` for the launcher carries
`"memory":{"<query>":["<memoryKey>", ...]}`, each query's order as `orderFor` answers it, and after
each pick the Lua side sends the notification `memory` with the queries that changed. The app works
the bonus out as the launcher does, `_memoryBonus`, one for the leader down to one over the count
for the last, by the longest remembered prefix of the query, and pinned by
`test/fixtures/ranking/launcher.json`. The query is folded to lower case byte by byte, A to Z only,
as Lua's `string.lower` does, never by Unicode case rules, or a query with a capital outside ASCII
would find another memory. In the launcher the memory is the bonus. In any other level
the row's own `bonus` is.

A typed scope's rows may answer late, menu search's read of an app it has not read yet showing a
reading row first. When that answer lands outside any request, the Lua side sends the notification
`launcherRedraw` with `{"level":"<id>"}` for each launcher level open, and the app asks the one its
shown launcher holds for its rows again, the highlight held, only while that list is on screen.

A spelling the memory holds that is not UTF-8 is never sent. `lib/queryassoc.lua` records a pick
under every prefix of the query cut by bytes, so a query of letters outside ASCII can leave a
spelling cut inside a letter, which no JSON can carry. The app walks a typed query's prefixes at
letter boundaries only, so it never looks for one, step 2.3.

**The shadow, step 2.3, until the flip of 3.5.** Each answer the Lua launcher settles on, after it
has stayed put for the bridge's `SHADOW_SETTLE`, is sent as the notification `shadow`, Lua to app.

```json
{"jsonrpc":"2.0","method":"shadow","params":{"tool":"launcher","query":"ma","claimed":false,
  "keys":["app:com.apple.Maps","app:com.apple.mail"]}}
```

`keys` are the memory keys of the rows the Lua stage shows, in its order, ranked as the stage ranks
them and cut at its row limit, a row with no memory key left out, and `claimed` says a query source
claimed the query. The app asks `rows` for the same query on its launcher level, ranks them with the
bonus it works out from the memory, names its rows the same way and logs one line per query to
`~/.olm/log/shadow-launcher.jsonl`. Nothing is answered and nothing is shown. It goes at 3.5's flip.

`catalog` asks for the launcher's rows at rest outside any level, for step 2.3's shadow ranking,
and answers `{"revision":"c41","rows":[...]}`, with `unchanged` against `have` and the notification
`catalogChanged` when an app is installed or a plugin reloaded. Its refs are for reading only, and
choosing a row is done in a launcher level. Step 2.3's shadow ranks a launcher level's `rows`
instead, the road 3.2's launcher takes, so the shadow checks that road, and `catalog` is served and
not yet asked.

## Errors

| Code | Meaning | The receiver |
|---|---|---|
| `-32700` `-32600` `-32601` `-32602` | JSON-RPC's own | logs it, the app drops the request |
| `-32010` | protocol version not spoken | the app stays unconnected |
| `-32011` | stale, superseded, never run | ignored |
| `-32012` | unknown level or ref | the app closes that level, asks nothing again |
| `-32013` | not served yet | the app keeps the row in place, step 3.3 |
| `-32014` | the plugin raised, `data.message` says what | logged, the list kept |

A plugin that raises never takes the bridge down, the bridge host catching it per request as the
stage catches a supplier today.

## How long anything takes

No timeout is set beyond the two above, Return's 300 ms and the 1 s fallback after hiding, since
a slow answer is merged or dropped rather than waited for. The app logs any answer that took over
250 ms with its method and level, the measure the plan asks for from stage 1 on, and shows a
waiting row only in a list that has no rows at all.

## The olm:// URLs

The pilot, stage 1, reaches the app before any bridge exists, through URLs Hammerspoon opens with
`hs.urlevent.openURL`. A URL carries a command one way.

| URL | What the app does |
|---|---|
| `olm://filesearch?screen=MODE&query=TEXT` | shows its file search with TEXT in the input field, on the screen MODE names, `activeWindow` or `cursor`, Olm's placement choice at the press, the active window's screen when it is left out. host/bridge hands a running app the same URL as the object of the distributed notification `local.olm.Olm.open`, some fifty milliseconds sooner than `open`, and starts an app not running with `open`, 2026-11-08 |
| `olm://launcher?screen=MODE&query=TEXT` | shows its launcher, from step 3.2, a level of its own opened for each show and closed as the list closes, `hidden` sent before that close when a run waits for it. The trial key, the bridge host's action `bridge.launcher`, opens it the way a served key opens file search |
| `olm://shadow?tool=filesearch&id=N` | answers the query in `~/.olm/run/filesearchshadow.json` with its own engine, compares its rows with the Lua answer written there and appends one line to `~/.olm/log/shadow-filesearch.jsonl`, the shadow of step 1.3e, showing nothing. host/bridge asks it by the distributed notification `local.olm.Olm.shadow` with the object `filesearch:N` instead, since running `open` while the Lua list was up left it with no rows, 2026-11-08 |
| `olm://apps-plan?bundles=A,B&hides=0` | writes to `~/.olm/run/apps-plan.json` what a press on each app named would do now, the same decision `appRun` runs, and changes nothing, the live check of step 6.2 |
| `olm://ping?nonce=N` | writes N and the time to `~/.olm/run/ping`, the test step 1.1 names |

Any program on the machine can open a URL, so a URL only ever shows a list with text in its input
field and never runs anything. A launcher level opened from a URL is opened with `"fromURL":true`,
and the host holds back the hand over the launcher's supplier would schedule, the one a query such
as `vpn ` starts, until a `rows` arrives with a `q` above the one the level opened at, so it starts
only once the person types. Nothing needs holding back yet, since the launcher hands a list over
only while the Lua stage shows the launcher, so a bridged level's `rows` never start one and
`fromURL` is sent and not yet read, step 3.2, and 3.3 pushes a hosted list only on Return. A query is percent encoded UTF-8,
and an unknown URL is ignored and logged.

## The stage words, and what each becomes for a bridged level

| Stage word | For a bridged level |
|---|---|
| `stagePush(child)` | the effect `push`, or `unserved` |
| `stagePop` | the effect `pop` |
| `stageHide` | the effect `hide` |
| `stagePresent(name)` | the notification or effect `present`, or `unserved` |
| `redrawPresented(name, resetRow, token)` | the effect or notification `rows`, landing only on an open level the token names |
| `stageSetQuery` | the effect `setQuery`, with its `q` |
| `stageSetPlaceholder` | the effect `setPlaceholder` |
| `stageSelectedItem`, `stageSelectedRow`, `stageQuery` | inside a handler and its host deferrals the request's own, otherwise the latest `highlight` |
| `stageTextBudget`, `stageTextWidth` | from `metrics`, in pixels |
| `leaderHeld`, `stagePluginSwitch` | Hammerspoon's own, unchanged |

An effect raised outside any handler, a plugin's async redraw, is sent as a notification of the
same shape, `{"method":"effects","params":{"level":"v7","q":14,"effects":[...]}}`, and the app
applies it with the same rules. Until step 3.8 only the redraw was built either way and `setPlaceholder` was neither recorded nor
applied, found when Clipboard History's Manage History did not change its page in the app. Now
`setQuery`, `setPlaceholder` and `hide` cross outside a handler too, to the hosted level on top, and
a placeholder set while a tool's own key is still opening its list goes with that list's `open`.

## The launcher's catalog, step 6.1

The app builds the launcher's catalog itself, docs/DESIGN-APP-LAUNCHER.md. Hammerspoon writes
`~/.olm/run/launchercatalog.json`, version 1, a few seconds after a load and again after every pick:
`rows`, every row that is not an application in its natural order, each `{title, subtitle,
keywords, icon, item, word, when, key}`, `apps`, the subtitle an application with a chord wears,
`{bundleID: {closed, open}}`, `recency`, the timeline's keys, `ignoreUsage`, the words of the kinds
whose order never follows usage, and `self`, Hammerspoon's bundle id.

`open` with `{"launcher":true,"typed":true}` opens a launcher level whose `rows` answer only the
rows the query sources make from what was typed, a claim answering the whole list as before.
`chooseItem {level, item, query}` chooses a catalog row the app built, by the item the share carried,
answered as `choose` is.

`memoryStore` answers the launcher's query memory as `lib/queryassoc.lua` keeps it, `{queries:
{query: {lead, n, s: {key: {v, k}}}}, recency: [key]}`, a spelling cut inside a letter left out. The
app asks it once, to seed the memory it keeps itself, step 9.2b3a, and never again once its own file
is written.

## The keys, step 5.1

Hammerspoon writes what its binder binds to `~/.olm/run/keymap.json` on every load, through
`lib/keyshare.lua`, version 1, the leaders in use and every global row in the order bound:

```json
{"version":1,"leaders":[{"name":"hyper","held":true,"keyCode":79,"mods":["shift","ctrl","alt","cmd"],"ranked":true}],
 "rows":[{"id":"apptoggler.Safari","leader":"hyper","key":"a","keyCode":0,"mods":[],"gate":null,
   "priority":0,"repeats":false,"afterRelease":false}]}
```

A row's `mods` is absent for a catch all and its `leader` absent for a plain combo. Each time the
binder runs a global row it sends the notification `keyFired`, `{"id":"apptoggler.Safari"}`, which
the app's shadow of the keys pairs with the press it heard, docs/DESIGN-APP-KEYS.md. A list's own
keys send nothing.

## The keys the app owns, step 5.3

`appKeys` in `migration.toml` names the leaders whose modifier combinations the app may claim. Since
step 8.3d the app claims only the combinations of its own keymap whose action it runs itself,
docs/DESIGN-APP-KEYMAP.md, and asks for them with the request `releaseKeys`,
`{"leaders":["meta"],"chords":{"meta":[{"code":0,"mods":["alt","ctrl","shift"]}]}}`, each chord's
`mods` the whole set it claims, answered
`{"released":["meta"],"refused":[{"leader":"hyper","why":"..."}],"lists":{"meta":[{"code":38,"mods":[]}]}}`,
each time a session opens and when Hammerspoon sends the notification `keysReady` once its leaders
started. Every other combination stays Hammerspoon's, and a leader the app names no chord of is
refused. `reclaimKeys`, the same shape without chords, hands leaders back, and Hammerspoon takes
every one back itself when the socket goes. The app runs a press itself and sends the notification
`keyRan`, `{"id":"windowmanager.moveLeft"}`, so the leader's sheet goes down. A claimed combination
a list key of that leader also sits on asks the request `listKey` first. `runKey`, which ran a row in
Hammerspoon for the app, retired with 8.3d.

## The cheat sheets, step 5.2

While the `sheetsInApp` switch is on and a session is open, a leader's cheat sheet is sent to the app
as the notification `sheet`, `{"frame":{"x":..,"y":..,"w":..,"h":..},"radius":14,"elements":[..]}`,
the panel's frame in Hammerspoon's screen space, its surface's corner, which the app's glass takes,
and the content elements encoded as a preview pane's are. `{"hide":true}` takes it down. Since step
8.6d4 a show also names its leader, `"leader":"hyper"`, so the app lays the same leader's sheet out
itself, compares the two and, where `sheetsLaidInApp` is on, draws its own centred where the panel was.

## Bringing an app forward, step 6.2

While the `appToggler` switch is on and the app has said it may act, `lib/appfocus.lua` hands each
press on an app to the app as the notification `appRun` rather than running it:

```json
{"id":"apptoggler.Ghostty","bundle":"com.mitchellh.ghostty","hides":true,
 "placement":{"width":2400,"height":1350,"padding":{"x":40,"y":20}},"lua":{"outcome":"focused"}}
```

`id` is the action pressed, `launcher` for an app row the launcher ran, `placement` absent for none
and never sent for one written as a Lua function, which stays in Lua. `lua` is what Lua would have
done, `launched`, `focused`, `cycled` with the `window` number a cycle reaches, or `hidden`, for the
app's shadow, docs/DESIGN-APP-APPS.md. The app says whether it may act with its own notification
`appsReady`, `{"ready":true}`, once each session opens and again whenever its Accessibility grant
changes, and Hammerspoon forgets it with the session.

## The app catalog, step 6.2b

While the `appCatalog` switch is on, `keymap.json` carries `"appCatalog":true` and the app claims
each app's key from Olm's table in place of Hammerspoon's `apptoggler` rows, docs/DESIGN-APP-APPS.md.
A press runs in the app, which tells Hammerspoon `keyRan` with the id `app:` and the bundle id and the
leader it sits on, `{"id":"app:com.apple.finder","leader":"hyper"}`, so that leader's sheet goes down,
since no row here has that id. After every take of the keys the app sends the keys it claimed:

```json
{"apps":[{"bundle":"dev.herdr.app","leader":"hyper","key":"`","mods":[]}],"replaces":"apptoggler"}
```

as the notification `appsChanged`. Hammerspoon lays them over each leader's cheat sheet and the
launcher's app rows, leaving out the rows of `replaces` that stand for an app, so both say what a
press does with no reload. A launcher row's `appRun` still arrives, and the app runs it with the
table's mode and place rather than what Lua sent.

## A report the app's own list makes, step 6.4b

A list of the app's own that reports what it did sends the request `report`,
`{"title":"Dev, not placed","rows":[{"bundle":"com.apple.Safari","label":"Safari","detail":"not open","dim":true}]}`,
answered `{}`. Hammerspoon draws it on its report toast, each row with its app's icon, Workspaces'
apply being the first, since the app has no toast of its own until stage 8. A request with no title
or rows, or a Hammerspoon with no report surface, is refused.

## How it is tested

The plan's bridge transcripts are this protocol as recorded conversations under
`test/fixtures/bridge/`, added at step 2.2 with the first method served, files of kind
`bridge.transcript` whose cases each describe a fake launcher and the steps sent to it. The Lua side
replays them in the dry gate through `test/bridgereplay.lua`, which `test/fixtures.lua` runs, and
the app replays them against a fake Lua side from stage 3. `test/bridgecheck.sh` is the live check,
a command line client listening on the socket in the app's place, which a running app takes back once it
ends.

Step 2.2 serves `hello`, `metrics`, `catalog`, `icons`, `open` for the launcher, `rows` and `close`,
read only, so `choose` and every other method answer `-32601` and nothing can be run through it.
`host/bridge/frame.lua` is the framing, `rpc.lua` the routing, `serve.lua` the methods and
`transport.lua` the connection, and only the last touches `hs.socket`.

## What it leaves out on purpose

- **The launcher's memory moving to the app.** It stays with the Lua side, one owner, and only its
  read crosses.
- **`enter(proceed)`, `onScroll`, `onRightClick` and `peekPreview`.** The step that serves a tool
  using one adds what it needs, announced in `features`.
- **Toasts and cheat sheets.** Hammerspoon draws them until stage 5.
- **Anything run from a URL.**
