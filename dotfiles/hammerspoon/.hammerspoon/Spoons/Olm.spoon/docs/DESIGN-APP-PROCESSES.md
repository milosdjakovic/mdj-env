# Processes in Olm.app

Step 7.8 of `docs/PLAN-STANDALONE.md`. The Lua plugin `plugins/processes`, shown as Local Servers,
ported as a core list. Its decisions are in `plugins/processes/AGENTS.md`, and each one is kept. It
is the largest port so far, about 4,500 lines of Lua, so it is three steps, as Speed Test was: the
pure half, the list in the app, and the flip.

## What the Lua does, and what the app keeps

Everything below is kept. Nothing is dropped.
- **Opening:** the launcher row Local Servers, with its keywords. No key of its own.
- **The scan.** Three sources in claim order, docker, ports and runtimes, merged by one rule:
  - a row is dropped when every port it holds is already claimed, or, holding none, when any pid of
    its tree is;
  - a kept row claims its ports and every pid of its tree;
  - rows sort by tier (port holders, containers, the rest), then newest first, then by title, then
    by key.
- **The identity:**
  - The title is the working directory's name, walking up one level when the name is generic, from
    `genericDirs`.
  - A listener qualifies on a runtime from `runtimes` or a working directory under a dev root.
  - A portless process must meet both.
  - `ignoreCommands` is a prefix list over the command.
- **The rows:**
  - The title is the name, then the ports after colons.
  - The subtitle leads with the live CPU and memory, then the framework or runtime label, the pid,
    the uptime and the command.
  - The searched fields stay as they are: the title as the name; the label, the runtime, the command,
    the folder and the container name as keywords; the scan's place as the bonus.
  - Nothing running is one inert row.
- **Stop, the primary:**
  - It signals the whole process group, re-read at the moment of the stop: TERM, then KILL after the
    grace period when anything survives.
  - A container is `docker stop --time grace`.
  - It refuses a group holding launchd or the process asking.
  - A group larger than `confirmAbove` asks first, on two rows, Keep It Running and Stop Anyway.
  - The outcome is said on the toast.
- **Force Stop (f):** KILL at once, no grace and no size check, and the list closes.
- **Sort by Load (s):** one reorder by the latest score, the highlight to the top.
- **Rescan (r):** scan again in place.
- **The live sampler** runs only while the list is up:
  - It reads `ps -Ao pid=,pgid=,rss=,time=` and sums each group.
  - CPU is the difference between two readings over the monotonic clock.
  - The first reading is a quick second sample, then one every `intervalSeconds`.
  - It keeps a bounded history per row key.
  - The rows redraw in place, never reordered.
  - Containers carry no live figures.
- **The preview pane:**
  - The CPU and Memory blocks, each a heading with its figures and a line. CPU is drawn from zero to
    its peak with a floor, memory across its own range.
  - Ports, Directory, Command (Image on a container) and Container, each dropped when it would be
    empty.
  - The tree last, cut to the room left with "… N more".
- **The icons:** a tinted Nerd Font glyph per runtime or framework, emoji when no Nerd Font is
  installed. The framework is found by the ordered rules in `icons.lua`, which also correct the row's
  label, so Next reads Next and not node.

## The pure half, 7.8a

`plugins/processes/model.lua`. Every function that turns tool output, a policy and readings into
rows, labels, verdicts and the pane's text, taken out of the files that call it today:
- **From `util.lua`:** the time, size and path helpers, `parseProcs` and `orderGroup`.
- **From the sources:**
  - the lsof, ps and docker output parsers;
  - the qualifying rules;
  - the row each source builds;
  - the stop verdict: gone, refused, confirm or signal, and with what message;
  - the survivor count.
- **From `engine.lua`:** the label and the merge.
- **From `metrics.lua`:** `cpuSeconds`, the snapshot, one sample applied over the previous one, and
  the score.
- **From `chooser.lua`:** the title, the subtitles, `formatCpu`, the keywords, the list's rows, the
  confirm rows and the load order.
- **From `icons.lua`:** the classification, which answers an icon key and a label.
- **From `pane-nodes.lua` and `preview.lua`:** the live figures and their scales, the sections, and
  the tree's lines.

Three small changes, so both sides agree:
- A source builds its rows over the pids in order, where it walked a Lua table in no stated order.
- Two rows the merge would place alike, of one tier, start and title, are settled by key, where
  Lua's sort left them in no stated order.
- The clock, the home directory and the process's own pid are handed in.

The Lua files then call the model, and their behaviour does not change. `test/processes-record.lua`
records the cases into `test/fixtures/processes/model.json`, the dry gate replays them, and
`app/Plugins/Processes/Model.swift` passes them in `olm-fixtures`. Every pid, path and container in
the fixtures is invented.

## The list in the app, 7.8b

`app/Plugins/Processes/`, an actor under `olm://processes`, built on 2026-12-07.
- **The tools:** `System.swift`, behind `PRSystem` so a check hands a stand-in.
  - The same `ps`, `lsof` and `docker` calls with the same arguments, their output read by the model,
    so a fixture pins what the app reads.
  - Each run goes through OlmKit's `Tool.run`, the runner VPN's CLI had, moved into the kit so both
    use one copy. It drains both streams as they come and stops at the time limit. An answer is read
    as `util.run` reads one: any output is the answer, else the exit and the error stream.
  - `docker` is found in Homebrew's and the system's directories, `Tool.find`.
  - The signals are `kill` and `killpg` from Darwin, with no shellout. A group already gone counts as
    stopped. A failed signal says the system's own words for why, where the Lua said what `kill`
    printed.
  - The refusal covers launchd, Olm.app itself and Hammerspoon, read at each stop.
- **The config:** `processes.toml` is read through OlmConfig on each open and each Rescan. Its keys
  replace the manifest's shipped ones one by one, as the Lua's slice does.
- **The scan:** an open waits for it, the three sources side by side and merged in claim order, each run
  bounded by `scanTimeoutSeconds`, as `chooser.enter` waits.
- **The sampler:** a task on the actor from open to close.
  - Each sample moves a generation. The rows answer pending and `rowsLanded` waits for the next one, so
    the figures redraw in place and the rows keep their order.
  - The pane follows the same samples through a new `live` flag on a preview. The stage asks
    `previewLanded` for as long as the preview is up, with no spinner.
- **The pane:** a `Preview.Page`, which gained three items, each drawn by the stage's painter so any
  list may use them:
  - `spark` is the Lua's strip: its own range, a fixed step per value, and the newest value at the
    right edge.
  - `code` is wrapped text in the code role, in a colour role.
  - `rest` is code lines cut to the room the page leaves them, with a caption counting the cut lines.
    Its section is left out when not one line fits. This is the tree.
- **The verbs:** Sort by Load, Force Stop and Rescan, under the Lua's action ids, so the keys the
  manifest gives reach them.
- **Stopping:**
  - Return reads the group again. A large group pushes the confirm level, Keep It Running first, its
    pane still describing the row. Otherwise the list hides and the stop runs, its outcome on the toast.
  - Force Stop hides at once and kills.
  - A container stops through `docker stop --time grace`.
- **The checks:** 32 in `olm-fixtures` over a stand-in system, covering the scan and the merge, the
  icons, the sampler, each way a stop goes, the confirm, the pane, and the three page items laid out
  with the recorded tokens.

**The icons, decided by Milos on 2026-12-07: the first way, a glyph icon kind.** The Lua draws a tinted glyph from a patched Nerd
Font, the one exception the dry gate accepts. The app's `Icon` has no such kind. Three ways:
1. **A glyph icon kind in OlmKit**, chosen. `Icon.glyph` carries the glyph, a tint for each half and
   its emoji. The stage draws it as `icons.lua` does, at three quarters of its square in the Nerd
   Font, or in the system font where the glyph says so, with the emoji where no Nerd Font is
   installed. The tints are the brand's, kept with the glyphs in the model. It is a rule with its
   check, not a one off: `test/drygate-glyph.lua` refuses it in any Swift file except the lists it
   declares, each with its reason. Nothing is lost.
2. **SF Symbols and emoji only.** Fits the one look, but Next, Vite and the rest lose their marks.
   That drops a feature.
3. **PNGs drawn ahead of time,** as `.picture`. Same look as 1, but a cache to keep, and blurrier at
   other scales.

## The flip, 7.8c

`processes` in `migration.toml`'s `serves` and in the app's natives, `test/config.golden`
refreshed, then Milos's trial.
