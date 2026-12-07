# Obsidian in Olm.app

Step 7.9 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/obsidian` ported as a core list, taken
up by Claude on 2026-12-07 after Processes, on Milos's word to move on. A small plugin, one
`init.lua`, so three steps as the others were: the pure half, the order in a file with the list in
the app, and the flip.

## What the Lua does, and what the app keeps

Everything below is kept. Nothing is dropped.
- **Opening:** the launcher row Obsidian, wearing the application's own icon, with the detail
  "search and open notes" and the keywords notes, vault and markdown, and the aliases `ob` and
  `obsidian`, which hand the launcher over to the list. No key of its own.
- **The vaults:** read from Obsidian's own registry,
  `~/Library/Application Support/obsidian/obsidian.json`, every vault whose folder exists. The vault
  marked open leads, the rest by name. Each vault's own excluded files, the plain prefixes of
  `userIgnoreFilters` in its `.obsidian/app.json`, a regular expression skipped.
- **The notes:** every `.md` file under a vault, walked off disk, a name or folder starting with a dot
  skipped, which covers `.obsidian` and `.trash`. The walk reads metadata alone, so it never makes
  iCloud download an evicted note. A scan stays fresh for 30 seconds. The first open of a session
  waits for one, and a later open shows the last scan while a stale one is redone and redrawn in
  place.
- **The rows:**
  - A note's title is its name and its subtitle where it lives, its folder or, at the root, its
    vault, with the vault before the folder when there are several vaults.
  - The resting order: excluded notes last, then newest modification, then by path. The notes opened
    here lead, most recent first.
  - The search ranks them, an excluded note at tier one, after every other match, and a note opened
    here carrying a bonus that orders only equally good matches.
  - A typed query adds two pinned rows after the notes: New note, created in the first vault, and
    Search notes, handed to Obsidian's own full text search.
  - No vault at all is one pinned, inert row saying so.
  - At most 200 notes are shown, cut after ranking.
- **Choosing:** a note opens in Obsidian through `obsidian://open` with the vault's id and the path
  without `.md`, and is remembered. New and Search go through `obsidian://new` and
  `obsidian://search`. When Obsidian is not running it is launched first and the URL sent two seconds
  later, the documented workaround for Obsidian opening with no vault.
- **The icons:** the note, new and search marks, `doc.text`, `plus` and `magnifyingglass`, and the
  diamond for the list.

## The pure half, 7.9a

`plugins/obsidian/model.lua`, everything between the reads and the URL sent:
- the vaults from the registry, the folders that exist and each vault's `app.json`;
- whether a path is excluded, and the note a markdown file makes;
- the resting rows over the notes and the remembered ranks, handed in as a plain map;
- the list's rows for a query;
- the three URLs and their percent encoding.

One change so both sides agree: two vaults of one name and one openness, and two notes of one time
and one path, are settled by id, where Lua's sort left them in no stated order.

`init.lua` keeps the walk, the registry read, the recency instance and the launch, and calls the
model. `test/obsidian-record.lua` records the cases into `test/fixtures/obsidian/model.json`, every
vault, path and id invented, the dry gate replays them, and `app/Plugins/Obsidian/Model.swift` passes
them in `olm-fixtures`.

## The order and the list in the app, 7.9b

- **The order:** `needs.lib.recency.file = true`, so the remembered notes move into
  `~/.olm/data/obsidian/recency.json`, carried from the setting on first use, and the app reads and
  touches the same file through OlmKit's `RecencyFile`.
- **The list:** `app/Plugins/Obsidian/`, under `olm://obsidian`. The walk with `FileManager` off the
  main thread, the 30 second freshness, a stale scan answered pending and landed in place, the URLs
  opened with `NSWorkspace`, launching Obsidian first when it is not running.

**As built, 2026-12-07.** The setting held no note on this machine, so nothing was carried and the file is
written on the first note opened. `app/Plugins/Obsidian/` is `System.swift`, the registry, each
vault's `app.json`, the walk by `stat`, whether Obsidian runs, the launch and the URL, behind
`OBSystem`, and `Obsidian.swift`, the actor. The walk follows a link to a folder as the Lua's `stat`
does, and walks a folder reached twice only once, where the Lua would loop. An answer given while a
stale scan runs says pending and owes the rows of that scan, so they land even when the scan finishes
before the stage asks, a race the checks found. 24 checks in `olm-fixtures`' `runObsidianList` over an
invented machine: the order, the subtitles, the tier, the action rows and their URLs, a note opened
and remembered in the shared file, the launch before the URL, the freshness, the landing and no
vault. The Swift scan found the same 2 vaults and 391 notes on this machine as Hammerspoon's.

## The flip, 7.9c

`obsidian` in `migration.toml`'s `serves` and the app's natives, `test/config.golden` refreshed, then
Milos's trial.
