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

`app/Plugins/Processes/`, an actor under `olm://processes`.
- **The tools:** the same `ps`, `lsof` and `docker` calls with arguments, their output parsed by the
  model, so a fixture pins what the app reads.
  - Each call is drained as it streams.
  - `docker` is found the way the VPN's CLI is, in Homebrew's and the system's directories.
  - The signals are `killpg` and `kill` from Darwin, with no shellout. The refusal covers launchd,
    Olm.app itself and Hammerspoon.
- **The config:** `processes.toml` is read through OlmConfig on each open, as `filesearch.toml` is.
- **The sampler:** a task on the actor from open to close, with no work after close.
  - The rows and the pane follow it through the generation polling Speed Test uses.
- **The pane:** a `Preview.Page`.
  - The two live lines are `curve` items with their own scales, which the page needs as one new
    option.
  - Each section is a heading and code text.
  - The tree is code lines cut to the room left, which needs the page to say what room it has.
- **The verbs:** Sort by Load, Force Stop and Rescan, on the keys the manifest gives.
- **The confirm:** a level of its own with the two rows.

**The icons, decided by Milos on 2026-12-07: the first way, a glyph icon kind.** The Lua draws a tinted glyph from a patched Nerd
Font, the one exception the dry gate accepts. The app's `Icon` has no such kind. Three ways:
1. **A glyph icon kind in OlmKit**, chosen. The glyph and a tint for each half, drawn by
   `Crisp` in the Nerd Font, with emoji when none is installed. It becomes a rule with its check, not
   a one off: only a list declaring glyph icons may use it, and the colours are the brand's, kept
   with the glyphs in the model. Nothing is lost.
2. **SF Symbols and emoji only.** Fits the one look, but Next, Vite and the rest lose their marks.
   That drops a feature.
3. **PNGs drawn ahead of time,** as `.picture`. Same look as 1, but a cache to keep, and blurrier at
   other scales.

## The flip, 7.8c

`processes` in `migration.toml`'s `serves` and in the app's natives, `test/config.golden`
refreshed, then Milos's trial.
