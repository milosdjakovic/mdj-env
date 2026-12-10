# AGENTS.md

Every rule for an agent working in this repository, Claude Code or any other. This file says what
is true now and what to do. Why it is so, and what was tried and turned down, lives in
`decisions/`, and each rule below names the file that has its reasons.

## Overview

macOS development environment bootstrap and dotfiles, linked from `dotfiles/` into `$HOME` with
GNU Stow. `./setup.sh` sets up a blank machine or brings one already in use in line, and every
step is idempotent.

**Rex is the terminal.** Setup installs and configures Rex and no other terminal host. Ghostty,
tmux, herdr and the Herdr app are backups, optional pieces off by default, and Alacritty, kitty and
WezTerm are legacy modules kept unstowed. Terminal work goes into Rex first, and a backup is
changed only when asked. `decisions/terminal-stack.md`.

## Rules for working here

1. **Read the module's AGENTS.md first.** Before touching anything under `dotfiles/<module>`, read
   its own `AGENTS.md`, which holds the apply steps and gotchas. A module without one gets one
   proposed, and one that goes stale is fixed in the same change.
2. **Rules live in AGENTS.md, and CLAUDE.md only imports it.** Every folder with rules has an
   `AGENTS.md` holding them and a `CLAUDE.md` whose only line is `@AGENTS.md`. Write rules into
   `AGENTS.md` only. A stow package lists both names in its `.stow-local-ignore`.
3. **Read `decisions/` before proposing, write it in the same change.** In an area with a file
   there, read its Rejected section first, and never propose a rejected approach without saying
   why the rejection no longer holds. Record a decision, a rejection, a bug found or a belief
   corrected as it happens, dated to the minute. `decisions/README.md` has the contract, and
   `check-dependencies.sh` verifies the index and the shape of every file.
4. **No colour by hand.** Every colour comes from `theme/`. Read `theme/AGENTS.md` before changing
   a colour or adding a tool with a theme.
5. **A module declares what it needs and installs nothing.** See Dependencies below.
6. **A difference between machines is a row in `machines/`, never a branch, fork or copy.** See
   Machines below.
7. **Nothing in this repository removes what a machine has.** Switching a piece off only stops a
   run from adding it. An uninstall is a one off act on one machine, with the person's go ahead,
   recorded in the decision log, and never a setup step.
8. **No forks, pins to a commit, or patches around an upstream defect.** Write the defect down
   instead, the tool and version, the mechanism in its source, a reproduction, the upstream links
   and the date, and remove a tool that is more trouble than it is worth. Any question of whether
   upstream fixed it starts from that record's reproduction. `decisions/iris.md`.
9. **Worktrees go under `../.worktrees/<feature>`**, beside this checkout, reached by relative path,
   never written as an absolute one.

## Commands

```bash
./setup.sh                                   # everything, on a new or an existing machine
./setup.sh --only PIECE                      # one optional piece, its packages, links, grants and the check
./src/machine.sh set PIECE on                # give this machine a piece, then run --only for it
./src/open-for-person.sh CMD...              # run a step that needs a person, in a Rex pane or a Terminal window

./src/check-dependencies.sh                  # reconcile every declaration, safe at any time
./src/check-theme.sh [--show]                # regenerate every theme file from the palette, report drift
./src/machine.sh name | get PIECE | capture  # this machine's name, one piece, or probe and write its rows

./src/setup-rex.sh                           # install Rex when missing, write its settings, import its themes
./src/setup-rex.sh --capture                 # replace dotfiles/rex/SETTINGS with what Rex stores now
./src/setup-stow-dotfiles.sh [--shadows]     # link every package this machine takes, or list shadowing files
./src/setup-grants.sh [MODULE]               # walk every grant not given yet, with a terminal
./src/setup-hammerspoon-apps.sh [--capture|--discard]  # this machine's Hyper app keys and display profiles
./src/setup-kanata.sh [--dry-run|--upgrade]  # Karabiner driver and kanata daemons, where kanata is on
./src/set-dev-defaults.sh [--check]          # apply this machine's editor row, or read it back with no dialog

cd dotfiles && stow -t ~ PACKAGE             # link one package by hand, -D to unlink
```

Every other script in `src/` is one step of `setup.sh`, which runs them in order, and can be run alone.

**Before Claude runs `setup.sh`.** Claude's shell has no terminal, so a step that asks a question
skips it. Claude asks each question first, with skip as the first option, and passes the answers
as environment variables. An unset variable means skip, reported in the closing notes.

- `MDJ_SHADOWS`, `move` or `keep`, whether files that override a linked config go into the
  backup directory. Ask only when `./src/setup-stow-dotfiles.sh --shadows` prints something, and
  show every path and reason it printed.

**A step that needs a password or a grant, Claude starts where the person can answer it** with
`src/open-for-person.sh`, `NAME=value` answers first. Inside Rex it opens a pane beside the
agent's own, following `~/.config/rex/agent-rules.md`, and anywhere else a Terminal window. In
the same message Claude lists what the pane will ask, in order: the password once, then for each grant still missing the System
Settings list it opens, the program it reveals in Finder to drag in, and the switch to turn on,
read from the grant rows in `DEPENDENCIES.map`, and that each wait lasts until the grant is given
and Enter skips one. Claude never opens one without saying so first, and afterwards
reads the result with `src/setup-grants.sh` and `src/check-dependencies.sh` rather than asking.
`setup.sh`, `setup.sh --only`, `setup-kanata.sh` and `setup-grants.sh` are this kind. On a machine
that has not run `setup-kanata.sh`, run it with `--dry-run` first and show the person the result.

## Layout

- `setup.sh` runs every step in order, `src/` holds the steps and `src/lib/` what they share.
- `dotfiles/` holds one stow package per tool, mirroring the home directory.
- `machines/` says which optional pieces each machine takes.
- `Brewfile` holds the install lines, `DEPENDENCIES.map` where every declared tool comes from.
- `theme/` holds the one palette, `decisions/` the record of what was decided and rejected.

## Machines

`machines/default/pieces` holds one default row per optional piece, and `machines/<name>/pieces`
the rows where one machine differs, named by `scutil --get LocalHostName`. A row reads
`piece | value  # reason`. `src/machine.sh` is the only reader, and the stow step, `setup.sh`,
the Brewfile and the reconciler all ask it. A piece that needs another turns it on with it,
`NEEDS` in `src/machine.sh`, as `herdr-app` does `herdr`. `README.md` has the capture steps.
`decisions/machine-profiles.md`.

1. **Find out which machine you are on first.** `src/machine.sh name` and `get PIECE`. Where a
   piece is off, do not install, stow, configure or activate it, and do not suggest switching it
   on as a fix for something else.
2. **Only this machine is yours to describe.** Write its rows only through `src/machine.sh capture`
   in a terminal or `src/machine.sh set KEY VALUE` on the person's explicit answer. Never touch
   another machine's rows or guess one. One of the machines is not the user's.
3. **A new kind of difference is a new piece**, a default row, a probe in `capture`, and the lines
   that ask for it.
4. **Each kind of tool has one home.** A language runtime or a command run from any directory is a
   row in the mise catalog, `dotfiles/mise/TOOLS`, and a machine has it only when its `tools` row
   names it. The catalog holds versions, the row names. Never put a tool in mise's `config.toml`
   or run `mise use -g`. A tool one project needs goes in that project and runs through `uv run`,
   `uvx` or `npx`. A standalone app written in Python, Node or Ruby stays in Homebrew. What macOS
   ships and what Mason manages are left alone. Never run `npm install -g`, `gem install`,
   `cargo install`, `pipx install`, `uv tool install` or `pip install --user`, and never install
   a runtime through Homebrew.
5. **Python is strict where mise is on.** uv uses only interpreters mise installed. A missing
   version is added to mise's python list, never fetched by uv, and `UV_PYTHON_DOWNLOADS` and
   `UV_PYTHON_PREFERENCE` are never loosened.
6. **mise's supply chain guard is the person's call.** Report what it refused and leave the tool.
   Never bypass it.
7. **A venv is moved aside before it is replaced**, rebuilt with `uv sync` or from `uv pip freeze`,
   the lists compared, and the old one deleted only after the new one is checked.
8. **A Hyper app key or display profile changes in this machine's file**,
   `machines/<this machine>/hammerspoon-apps.toml` or `hammerspoon-displays.toml`, after
   `src/setup-hammerspoon-apps.sh --capture` when it has none, then that script is run to make it
   live. Never in `keymap.toml` or `displays.toml` under `dotfiles/olm`, or in `machines/default/`,
   which reach every machine. A machine whose files are still `.lua` is converted by `--capture`
   on that machine only. A key changed in a shared keymap, or a copy edited by hand in
   `~/.config/olm/machine/` or `~/.hammerspoon/machine-*.lua`, both reported by the script, is
   offered to the person to discard, `--discard`, or move into this machine's file.

**Optional pieces:** `rex` (on), `hammerspoon` (on, with `olm`), `mole` (on), `docker` (on),
`vpn` (mullvad), `ghostty`, `tmux`, `herdr`, `herdr-app`, `mise`, `kanata`, `olmapp` (off),
`tools` and `editor` (none). The default row's reason says what each one brings.

## Stow packages

**Every machine:** agents, nvim, zsh, claude, lf, lazygit, mddog.

**Where a piece is on:** rex, ghostty, tmux, hammerspoon, herdr, herdr-app, mise, kanata, and olm
wherever hammerspoon or olmapp is on.

**Kept, never stowed:** alacritty, kitty and wezterm, legacy hosts for tmux or herdr, mole,
which ships only a declaration until it has a config worth keeping, `dotfiles/mole/AGENTS.md`, and
olmapp, Olm.app's declaration and grants-probe, `dotfiles/olmapp/AGENTS.md`.

What setup does to a machine already in use, each with its reasons in the file named:

- A real file stow would refuse is moved into `~/.mdj-env-backup/<timestamp>/` and stow then wins.
  Nothing is deleted. `setup-zshrc.sh` displaces `~/.zshrc` the same way.
- A directory the program writes into is declared in the package's `NO-FOLD` and kept a real
  directory, `decisions/stow-folding.md`.
- A file that overrides a linked config is declared in the package's `SHADOW-PATHS` and shown
  before it moves, and a `config-probe` reports a setting that lost, `decisions/shadow-paths.md`.
- An app Homebrew did not install is never adopted, `decisions/homebrew-upgrades.md`.
- Homebrew owned by another account is borrowed for the run and handed back,
  `decisions/homebrew-owner.md`.
- A line a step needs the person to act on goes through `mdj_note` in `src/lib/backup.sh`, which
  repeats it in the closing block.
- With a terminal, sudo is asked once for the whole run, and `src/setup-grants.sh` walks every
  missing grant near the end, `decisions/setup-grants.md`.
- A step builds the state it wants, compares, and writes only on a difference, so it reaches a
  machine set up before the change. Never guard a step on the first key it finds.

## Dependencies

**A module declares what it needs on the machine and installs nothing.** This layer, `src/`, the
Brewfile and `DEPENDENCIES.map`, is the only place that runs a package manager, and it guarantees
that everything declared is present and configured. `decisions/dependency-layer.md` has how each
rule below came to be.

- **The manifest.** A module exposes its needs in one `DEPENDENCIES` file at its package root,
  `name | kind | locator | policy | consumer | reason`, then optionally `origin | detail`. A module
  with swappable units generates it with its own `dependencies-collect`, found by name, so a unit
  stays self contained: tmux keeps a data file beside each unit, Hammerspoon `needs.tools` in each
  plugin's `manifest.lua`, read through a real Lua interpreter. Generated manifests, collectors and
  readers are repo only and listed in `.stow-local-ignore`. `src/DEPENDENCIES` declares this
  layer's own tools.
- **The program a module configures is declared** like any other dependency.
- **kind** is how presence is proven: `path` a command on PATH, `system` a fixed absolute path,
  `app` a bundle id, `package` something that ships files, proven by asking the package manager,
  `manual` a marker path, `grant` a macOS permission. **policy** is `required` when the module is
  broken without it and `optional` when only part degrades.
- **An origin may be stated, an install command never.** A declaration may say a tool is the
  `displayplacer` formula, since a plugin that travels has to carry that, and the reconciler
  refuses any disagreement with the map. Naming an install command anywhere under `dotfiles` or
  `src`, help text included, is an error.
- **Gates** are `manual` and `grant`, in their own list, `needs.gates` in a plugin manifest. A grant
  cannot be probed from setup, since macOS answers for the asking process, so a module that
  declares one ships a `grants-probe` at its root. It takes the locator, prints `granted`,
  `notDetermined` or `denied` and exits 0, exits 2 when this machine cannot answer, and any other
  nonzero for a locator it does not know. `grants-probe --subject LOCATOR` optionally prints
  `file PATH`, `app BUNDLE_ID` or nothing, what the person acts on. A grant row in
  `DEPENDENCIES.map` carries a fourth field, the pane's `x-apple.systempreferences` address.
  `src/setup-grants.sh`, through `src/lib/grants.sh`, walks them. Every grant outcome is a warning.
- **A module whose config embeds a runtime** ships a `runtime-probe` printing `runtime major.minor`
  per runtime, and the reconciler checks the mise catalog has it. `decisions/lua-version-align.md`.
- **A new dependency** is a line in `DEPENDENCIES.map`, a Brewfile line for a package manager
  origin, and for a `manual` origin a detail that says how to install and how to configure it.
- **Present, not newest.** Setup never upgrades anything. Nothing is pinned to a version except a
  formula that must move with something Homebrew does not manage, held with `brew pin`, moved only
  by its module's own step and named in its decisions file. kanata is the one,
  `decisions/kanata.md`, `decisions/homebrew-upgrades.md`.

`src/check-dependencies.sh` regenerates every manifest, then reports as **errors** a declared tool
with no mapping, a mapping nothing declares, a mapped formula missing from the Brewfile, a stated
origin that contradicts the map or another declaration, a hardcoded install prefix, a module
probing for a tool itself, an install command, and a module that runs a tool nothing declares. It
reports as **warnings** a declared tool not installed here, a Brewfile entry nothing declares, and
a declared tool reached at its own fixed absolute path. It knows no module by name, so a new module
joins by writing a manifest. Whether something is a dependency, its origin and its policy are
judgment for a person or Claude reading the code.

## Colour

`theme/palettes/` holds the palette, a map at each tool's package root points the tool's keys at
roles, never colours, and an emitter beside it writes the tool's file. `src/check-theme.sh`
regenerates every file and reports drift and any hex value outside the palette. Generated files
are committed. `theme/active.toml` says which palette paints each half and whether the machine
follows the system, resolved when files are generated. `theme/AGENTS.md`.

## Modules

Each line says what to read before changing the module. The module's own `AGENTS.md` comes first.

- **Rex**, `dotfiles/rex/`, the main terminal. Settings live in Rex's defaults domain, written by
  `src/setup-rex.sh` from `SETTINGS`, which only `--capture` writes. `init.lua` and the floating
  tools are stowed. Rex paints from its own `theme-map`, and a zsh prompt hook sends the five slots
  its import drops. Inside Rex, an agent opens anything the person should see in a pane beside its
  own, `.config/rex/agent-rules.md`. `decisions/rex.md`.
- **Agents**, `dotfiles/agents/AGENTS.md`. `~/.config/agents/AGENTS.md` holds the rules every coding
  agent follows on any machine, whichever program runs it, and names each tool's own rule file with
  the condition it applies under. Each agent's own global file only points at it, Claude Code's
  `~/.claude/CLAUDE.md` by an import. Never write a rule into an agent's own file. It also carries
  the project flow, `.config/agents/flow/`, and its `flow` command, for repositories with a
  `.flow.conf`, `decisions/project-flow.md`.
- **Hammerspoon**, `dotfiles/hammerspoon/.hammerspoon/AGENTS.md`, for the reload,
  `hs -c "hs.reload()"` with the parentheses, and the test lock, `bin/hs-devlock`, taken only while
  testing and released at once.
  **Never propose an Olm plugin. Build one only when explicitly asked**, and offering one as an
  option is proposing it. Solve shell, config and script work in that layer, and when it cannot be,
  say so and let the person decide. Any plugin work goes through the `olm-plugin` skill,
  `.claude/skills/olm-plugin/SKILL.md`, never from memory. BrowserTabs has the one test suite, run
  through its `suite.sh` before merging a change to it.
- **Claude Code**, `dotfiles/claude/AGENTS.md`, for the skills restow and frontmatter rules. Claude
  Code comes from the native installer, `src/install-claude-code.sh`. `settings.json` is not
  tracked, since Claude Code writes it, so `src/setup-claude-settings.sh` merges `statusLine` and
  `theme = "auto"` into it with `jq`, keeping foreign keys. Nothing announces a session to another
  program, `decisions/iris.md`, `decisions/claude-code-theme.md`.
- **mise**, `dotfiles/mise/AGENTS.md`, for global defaults, project overrides and why uv may use
  only what mise installed.
- **kanata**, `dotfiles/kanata/AGENTS.md`, for applying a config, the two root daemons, the three
  grants, the driver pairing in `DRIVER`, and why the config never enables commands.
- **Olm.app**, `dotfiles/olmapp/AGENTS.md`, its needs and grants where the olmapp piece is on,
  built by `src/setup-olmapp.sh` from the olm repository checked out beside this one as `../olm`,
  its own repository since 2026-12-10, and its config the `olm` package's.
- **mddog**, `dotfiles/mddog/AGENTS.md`, Markdown read in the terminal, painted from its own theme map.
- **lf**, `dotfiles/lf/AGENTS.md`. **Neovim**, LazyVim, pinned by `lazy-lock.json`, which
  `bootstrap-nvim.sh` restores and never updates past. To record this machine's plugins run
  `nvim --headless -c 'lua require("lazy.manage.lock").update()' -c qa` and commit,
  `decisions/neovim-lockfile-pin.md`.
- **Backups**, each behind its piece: Ghostty `dotfiles/ghostty/AGENTS.md`, tmux
  `dotfiles/tmux/AGENTS.md`, herdr `dotfiles/herdr/AGENTS.md`, installed by
  `src/install-herdr.sh`, and the Herdr app `dotfiles/herdr-app/AGENTS.md`, installed by hand and
  switched to the `mdj` layout by `src/setup-herdr-app.sh`.

## What only a person can do

- **The default editor.** On macOS 27 each file type that changes handler raises a dialog, so
  applying the `editor` row is never part of a run. Setup only reads every handler and notes a
  difference. Claude never applies an editor during a resetup and confirms with
  `src/set-dev-defaults.sh --check`, never by applying again. `decisions/dev-defaults.md`.
- **Grants**, given in System Settings, walked by `src/setup-grants.sh`.
- **The command line tools**, installed first by `src/install-xcode-clt.sh`, headless where it can,
  and the one step that stops the run when it cannot finish. `decisions/developer-toolchain.md`.
- **Still prose, not gates:** per browser Automation grants for BrowserTabs, Docker's first launch,
  and a VPN login. `decisions/dependency-layer.md` has why each is not checked.
