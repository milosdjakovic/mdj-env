# AGENTS.md

This file holds every rule for an agent working in this repository, Claude Code or any other. `CLAUDE.md` beside it only imports this file, and the same holds in every folder that has one.

## Overview

macOS development environment bootstrap and dotfiles management using GNU Stow. All dotfiles are symlinked from `dotfiles/` to `$HOME` via stow.

**Per-module AGENTS.md convention.** Before touching any module under `dotfiles/` (nvim, kitty, ghostty, hammerspoon, tmux, lf, …), first read that module's own `AGENTS.md` if it has one — it holds the reload/apply steps, gotchas, and conventions specific to that tool, and the section below links to it. If the module has no `AGENTS.md` yet, propose adding one (and offer to write it) so the knowledge you just used or discovered is captured for next time; if it has one, keep it current as you change things. Treat a missing or stale module `AGENTS.md` as part of the work, not an afterthought.

**Rules live in AGENTS.md, and CLAUDE.md only points at it.** Every folder that carries rules has
an `AGENTS.md` holding all of them and a `CLAUDE.md` beside it whose only content is the import
line `@AGENTS.md`, since Claude Code reads `CLAUDE.md` and other agents read `AGENTS.md`. Write a
rule into `AGENTS.md`, never into `CLAUDE.md`, and give a new folder both files. A stow package
lists both names in its `.stow-local-ignore` so neither lands in the home directory.

## Commands

```bash
# Full setup (run once on new machine)
./setup.sh
./setup.sh --only kanata                     # one optional piece, its packages, links, grants and the check

# Give this machine an optional piece it does not have yet, then apply it
./src/machine.sh set kanata on
./setup.sh --only kanata

# Start a step a person has to sit through in a Terminal window, from a shell that has none
./src/open-in-terminal.sh ./setup.sh --only kanata

# Run individual setup scripts
./src/install-xcode-clt.sh
./src/install-homebrew.sh
./src/install-homebrew-packages.sh
./src/install-ohmyzsh.sh
./src/install-ohmyzsh-plugins.sh
./src/install-claude-code.sh
./src/install-herdr.sh               # herdr from its own installer, where the herdr piece is on
./src/install-herdr-app.sh           # the Herdr desktop app from its own installer, where the herdr-app piece is on
./src/setup-herdr-app.sh             # switch the Herdr app to the mdj layout, opening it in the background when needed
./src/install-mise-tools.sh
./src/install-tmux-plugins.sh
./src/setup-stow-dotfiles.sh
./src/setup-stow-dotfiles.sh --shadows   # files a stowed tool also reads that would override the linked config
./src/setup-zshrc.sh
./src/bootstrap-nvim.sh
./src/setup-dev-defaults.sh          # reads whether dev files open in the editor row names, changes nothing
./src/setup-dev-defaults.sh --list   # the apps that can open development files, one per line
./src/setup-capslock-hyper.sh
./src/setup-olmapp.sh                # Olm.app built into /Applications and registered for olm:// URLs, where the olmapp piece is on
./src/setup-hammerspoon-apps.sh            # this machine's Hyper app keys and display profiles, from machines/<name>/ or the default
./src/setup-hammerspoon-apps.sh --capture  # give this machine its own files, from what it has now
./src/setup-hammerspoon-apps.sh --discard  # overwrite a copy that was edited by hand
./src/setup-macos-shortcuts.sh       # turns off the macOS shortcuts that take a chord Olm uses, Show Help menu today
./src/setup-ivpn-permissions.sh   # repairs bundle modes the ivpn cask leaves wrong; needs sudo only when repairing
./src/setup-claude-settings.sh
./src/setup-herdr-plugins.sh
./src/setup-rex.sh                   # Rex's settings and the Ghostty themes, from a Rex terminal, where the rex piece is on
./src/setup-rex.sh --capture         # replace dotfiles/rex/SETTINGS with what Rex stores now, writes nothing into Rex
./src/setup-kanata.sh                 # the Karabiner driver and both root daemons, where the kanata piece is on
./src/setup-kanata.sh --dry-run       # every change it would make, every sudo command and both plists, changing nothing
./src/setup-kanata.sh --upgrade       # move kanata and its driver together, once dotfiles/kanata/DRIVER has the new row
./src/setup-grants.sh                 # every grant not given yet, opened where it is given and waited for, with a terminal
./src/setup-grants.sh kanata          # the same, for one module's grants only
./src/check-dependencies.sh
./src/machine.sh get mise            # what this machine takes for one optional piece, from machines/
./src/machine.sh capture             # look at this machine and bring its pieces file in line, safe to rerun

# Rewrite every tool's theme file from the one palette, and report any that had drifted.
# Run after changing a colour, then commit what it regenerated. --show prints every role.
./src/check-theme.sh
./src/check-theme.sh --show

# The editor that opens dev files is this machine's editor row, a bundle id or none.
# Applying it is deliberate, one macOS dialog per type, and never part of setup.sh.
./src/machine.sh set editor com.microsoft.VSCode
./src/set-dev-defaults.sh             # apply the row, or pass an app name or bundle id
./src/set-dev-defaults.sh --check     # read every handler, raise no dialog, exit 3 on a difference

# Manual stow operations (from dotfiles/ directory)
cd dotfiles
stow -t ~ <package>           # Symlink a package
stow -t ~ --adopt <package>   # Adopt existing files and symlink
stow -D -t ~ <package>        # Unlink a package
```

**Before Claude runs `setup.sh`.** Claude's shell has no terminal, so a step that asks a
question skips it during the run and cannot be answered then. So Claude asks first. Every
question a step can take from the environment is listed below, with the command that lists the
choices, and Claude asks each one before starting, with skip as the first option, and passes
the answers as environment variables on the `setup.sh` command. An unset variable means skip,
which the step reports in the closing notes.

**A step that needs a password or a grant, Claude starts in a Terminal window.** Such a step run
from Claude's own shell can neither ask sudo nor wait for a person, so it only leaves closing
notes, and telling the person to go and run it is a chore Claude can do for them. So Claude runs
`src/open-in-terminal.sh` with the command, `NAME=value` answers first, which opens a Terminal
window running it from the repository root and returns at once. In the same message Claude gives
the person a short numbered list of what the window will ask, in order. The password once. Then
for each grant still missing, the System Settings list it opens, the program it shows in Finder
to drag in, and the switch to turn on, read from the grant rows in `DEPENDENCIES.map`. And that
each wait lasts until the grant is given, so there is no hurry, and Enter skips one. Claude never
starts such a window without saying so first, and when the person says it finished, Claude reads
the result with `src/setup-grants.sh` and `src/check-dependencies.sh` rather than asking what
happened. `setup.sh`, `setup.sh --only PIECE`, `setup-kanata.sh` and `setup-grants.sh` are all
this kind.

- `MDJ_SHADOWS`, `move` or `keep`, whether files that override a linked config go into the
  backup directory. The files come from `./src/setup-stow-dotfiles.sh --shadows`. Ask only
  when it prints something, and show the person every path and reason it printed.

One step needs a password rather than an answer. Where the `kanata` piece is on,
`src/setup-kanata.sh` asks sudo for the driver and the daemons, and with no terminal it stops
with a closing note rather than failing the run. On a machine that has not run it, run
`./src/setup-kanata.sh --dry-run` first and show the person what it would do, then start it in a
Terminal window as above.

## Architecture

### Directory Structure

- `setup.sh` - Main orchestrator that runs all scripts in sequence
- `Brewfile` - Homebrew packages and casks
- `DEPENDENCIES.map` - where each tool a module declares comes from
- `src/` - Modular setup scripts (all idempotent, support Apple Silicon and Intel)
- `dotfiles/` - Stow-managed configurations, each subdirectory is a stow package
- `decisions/` - What was tried, rejected and corrected, one dated file per topic
- `theme/` - The one palette every tool is painted from, and the contract for adding a tool

### Decisions, and when to read them

`decisions/` holds the record that neither the commit log nor this file can. A commit says
what changed at the moment it changed. This file and the module ones say what is true now and
why. Neither says what was already tried here and turned down, because a rejected approach
never reaches a commit and a current truth file has no room for history. That is what
`decisions/` is for, one file per topic, each with the current stance, every rejected approach
with its date and reason, and a dated log that is only ever appended to. A wrong entry keeps
its text, gains a line saying when it was corrected, and a new entry says what is true instead.
The wrong belief and the date it was held are part of the record.

Two rules follow, and `decisions/README.md` carries the full contract.

Read before proposing. Any change in an area that has a file there starts by reading that
file, the Rejected section first. Proposing something already listed there without saying why
the rejection no longer holds is the failure the directory exists to prevent.

Write in the same change that moves behaviour. A decision, a rejection, a bug found, a belief
corrected, each is recorded as it happens, with the date and the time, since afterwards the
reasoning is gone. A topic with no file gets one the first time it produces a decision worth
keeping. `check-dependencies.sh` verifies the index and the shape of every file, so a file
that drifts from the contract is reported rather than discovered.

### Colour, and the one place it is declared

`theme/` holds the palette, and every tool that has a theme is painted from it by a generator
that lives with the tool. Read `theme/AGENTS.md` before adding or changing a colour anywhere
under `dotfiles`, and before adding a tool that has a theme. The short version is three
layers. The palette knows nobody, plain colours by name plus which colour answers each role.
A map at a tool's package root knows only that tool's keys and points each at a role, never a
colour. An emitter beside it knows only that tool's file syntax and writes the generated file.
`src/check-theme.sh` is the root that ties them, module agnostic the same way
`check-dependencies.sh` is, and it regenerates every file and reports any that had drifted.

The generated files are committed, so a fresh machine generates nothing and stow puts them
where each tool reads them. `theme/active.toml` says which palette paints each half and
whether the machine follows the system or is held to dark or light, and that word never
reaches a running tool, it decides what is written into both halves when the files are
generated, so holding a half adds no watcher and no dependency. A hex value written into a
tool's config by hand is the drift this exists to end, and the checker names it.

### Dependencies, and which layer knows what

**A module declares what it needs on the machine and installs nothing.** That is the
whole rule. A module names a tool and says what breaks without it, and it never tells
anyone to install anything. This layer is the only place that runs a package manager,
and it is the layer responsible for making every declared thing actually present and
actually configured.

A module MAY say where a tool comes from, and that is a recent change worth being
precise about, since the older rule said it must not. The thing that was never allowed
is naming an install command, because that duplicates an answer this layer already
holds and the two then drift apart. Saying that a tool is the `displayplacer` formula
is not that. It is a fact about the tool, and a plugin built to travel to another
machine has to carry it, since this repository's map will not be there. So an origin
may sit in a declaration, the map at the repository root stays the complete answer key
a person reads, and the reconciler refuses any disagreement between the two. That is
what makes writing it twice safe rather than a source of drift.

A module exposes its needs in one `DEPENDENCIES` manifest at its own package root,
name, kind, locator, policy, consumer, and reason, then origin and origin detail where
the declaration states one. That file is its entire contract upward. How the module
produces it is the module's own business. A module with no moving parts writes it by
hand. A module built around swappable units generates it instead, from declarations
that live with whatever actually knows each tool, so a plugin, a provider, or an
adapter stays self contained. Hammerspoon and tmux both do this, each with its own
`dependencies-collect`, which the reconciler finds by name rather than by knowing
either module. The test of whether a module needs one is simple. If replacing a
swappable part would mean editing a manifest that sits outside it, the manifest is a
leak and should be generated.

Where those inner declarations live is also the module's own business, and the two
modules answer differently. tmux keeps small data files beside each unit. Hammerspoon
keeps them inside each plugin's `manifest.lua`, under `needs.tools`, which is the same
file the running config reads, so one tool is described exactly once. That choice has a
consequence for the collector, since a shell cannot read Lua, so the Hammerspoon
collector finds the manifests and hands them to a real Lua interpreter rather than
guessing at their shape with a pattern. Reading Lua needs Lua, so the module declares
it like any other tool. It is optional, because only regenerating the contract stops
working without it and the running config does not care.

Every one of these is repo only, so each package's `.stow-local-ignore` keeps the
generated manifest, the collector, its reader, and the module level declaration out of
the home directory.

The program a module configures is a dependency like any other, so the tmux module
declares tmux and the hammerspoon module declares the Hammerspoon application. A
configuration cannot work without the thing it configures, and declaring it is what
lets this layer guarantee it.

`kind` is how presence is proven. `path` for a command on PATH, `system` for a fixed
absolute path, `app` for a macOS bundle id, `manual` for a marker path, and `package`
for something that ships files rather than a command, where presence is proven by
asking the package manager instead of by probing a path, because the prefix differs
between machines and no module may know it. `policy` is `required` when the module is
broken without it and `optional` when only part of it degrades.

A gate is the sixth thing a module may declare and the one nothing can install. It lives in
its own list, `needs.gates` beside `needs.tools` in a plugin manifest, or a line in a module's
own hand written declaration, and the split is about who reads it rather than about tidiness.
A tool is a request to the resolver inside the running config, which probes for it and hands
back a path. A gate is not, so the door never sees one, which is why the two are separate lists
instead of one list with a flag on it. Two kinds are gates. `manual` is a marker path, proving
that a program has been opened once and written a file something here depends on, which is how
the Obsidian vault registry is declared. `grant` is a macOS permission.

A permission cannot be probed from the layer above, and the reason is worth stating rather than
rediscovering. macOS reports a permission for the process that asks, so a check run from a
setup script answers about the terminal it runs in, and would report granted on a machine where
the application in question is refused. A check that lies is worse than no check. Reading the
TCC database is the only other route and it needs Full Disk Access, which is another grant of
exactly the kind being checked, so that trades one gate for another.

So the reconciler delegates, the same way it already delegates manifest regeneration. A module
that declares a grant ships a `grants-probe` at its own package root, which the reconciler finds
by name rather than by knowing the module. It takes the locator the declaration carries, prints
one word, and exits zero. Exit 2 means this machine cannot answer right now, a machine fact and
a warning. Any other nonzero means the locator is not one that module understands, a repository
defect and an error. The vocabulary is three words, `granted`, `notDetermined`, and `denied`,
which is the distinction BrowserTabs settled on first. The last one matters most, since macOS
remembers a refusal forever and never prompts a second time, so the only route back is the pane
in System Settings. Which pane is not the prober's business either. That comes from
`DEPENDENCIES.map`, where every other answer to where something comes from already lives. A
grant row there carries one field more than any other, the pane's `x-apple.systempreferences`
address, and the reconciler reports a grant row without one.

A prober may answer a second question, `grants-probe --subject LOCATOR`, which is what a person
has to act on for that grant. It prints `file PATH` for a program that has to be added to the
list with the plus button, `app BUNDLE_ID` for an application that asks for the grant itself and
answers for it only while it runs, or nothing, and exits zero. It is optional by construction. A
prober that predates it reads `--subject` as an unknown locator and exits nonzero, which the
layer above takes as no subject, so an old prober stays valid. The subject belongs to the
module, since only the module knows which program it runs, and a prober reads it from wherever
the module already keeps it rather than writing it down again. The kanata prober asks launchd
which program the daemon runs, and the Hammerspoon prober reads the bundle id from the
module's own declaration of the application.

`src/setup-grants.sh` is the step that uses both. It walks every grant the way the reconciler
does, finding modules and their probers by name and skipping a module switched off here, and
names no module. The mechanism lives in `src/lib/grants.sh`, so a module step that wants its own
grants walked when it runs alone, as `setup-kanata.sh` does, calls the step with its module's
name rather than carrying a second copy. With a terminal a required grant not given gets one
line saying what to do, its pane opened once, its `file` subject revealed in Finder to drag in,
and a wait that polls the prober until the grant is given or Enter is pressed, with no bound. An `app` subject is
opened when its prober cannot answer, since only the running application can. Without a
terminal, and for every optional grant, nothing opens and the closing notes carry the map's
sentence. `decisions/setup-grants.md` has why.

The Hammerspoon module's prober answers by asking the running config, because only Hammerspoon
can be asked about Hammerspoon. It is bounded, since the reply can go missing, and a setup step
that blocks forever is worse than one that says it could not answer. Every grant outcome is a
warning and never an error, because a grant is a fact about one machine.

A module whose running config embeds a language runtime ships a `runtime-probe` at its package
root, found by name like the others. It takes no argument, prints one `runtime major.minor` line
per runtime, and exits 2 when this machine cannot answer. The reconciler checks that the mise
catalog holds a row for each, and an offline gate of that module resolves its interpreter from the
probe's answer rather than from PATH. Hammerspoon embeds Lua, and `decisions/lua-version-align.md`
has why.

This layer's own setup scripts declare too, in `src/DEPENDENCIES`, because tools like
stow and duti would otherwise be the one category nothing checks.

`DEPENDENCIES.map` joins a tool name to where it comes from, a Homebrew formula, a
cask, a third party tap, the Xcode command line tools, the operating system itself, or
a manual step whose detail says exactly what to do. The Brewfile carries the actual
install lines. So when a module declares something new, the work happens here. Add the
line to `DEPENDENCIES.map`, add the matching Brewfile entry for a package manager
origin, and for a manual origin make sure the detail says both how to install it and how
to configure it, since an installed tool that is unconfigured is still a broken
dependency. Never answer a missing tool by writing an install command into a module,
which is the leak this split exists to prevent.

What this layer guarantees is that everything declared is present, and only that. It does not
move a thing already present to a newer version, because nothing here is pinned to a version
and a setup run has no reason to change one on the way past. Upgrading is a deliberate act
taken on its own, the same way the Neovim lockfile is. `decisions/homebrew-upgrades.md` has
the reasoning and what it cost to learn.

Nothing is pinned to a version except a formula that must move in step with something Homebrew
does not manage. Such a formula is held with `brew pin`, upgraded only through its module's own
step, and named with its reason in its decisions file. kanata is the first, paired with a driver
Homebrew does not install, pinned by `src/setup-kanata.sh` and moved only by its `--upgrade`, and
`decisions/kanata.md` has why.

`src/check-dependencies.sh` reconciles all of it, and runs at the end of `setup.sh` or
alone at any time. It regenerates every generated manifest so a stale one cannot be
committed, then reports these as errors, since each is a repository defect and identical
on every machine. A declared tool with no mapping. A mapping nothing declares any more. A
mapped formula missing from the Brewfile. A declaration whose stated origin contradicts
the map or contradicts another declaration of the same tool. A module that hardcodes an
install prefix, or probes for a tool itself instead of naming it, or names an install
command at all. And a module that RUNS a tool nothing declares, which is the check that
matters most and was the last one written, because a line that runs a tool looks like
ordinary code and names no prefix and no installer. It found three tools this repository
had never heard of, so the layer meant to guarantee they were present had no idea they
were needed.

The install command check matches every file type under `dotfiles` and under `src`, not only
the scripted ones, because the two real leaks it was written for were both help text, a
chooser row offering to copy a `brew install` line and a generator script telling you to run
one. Help text is not exempt, since it duplicates an answer the map already holds and the two
then drift apart with nothing watching.

It covers `src` because for a long time it did not, and the layer that owns the answer turned
out to be the likeliest place to reach for an installer. `set-dev-defaults.sh` probed for
`duti` and then installed it, three lines away from a declaration in `src/DEPENDENCIES`, a
mapping in `DEPENDENCIES.map` and a line in the Brewfile, and the check written to catch
exactly that had a blind spot over the whole directory. A rule this layer enforces on every
module and exempts itself from is not a rule. Widening it needed a left edge on the verb as
well, since `install-homebrew.sh` ends by reporting "Homebrew installed successfully" and
`brew installed` sits inside `Homebrew`. The reconciler excludes only itself, by path, because
it is the one file that has to write the verbs out in full.

Three things are only warnings. A declared tool not installed here, since an optional one
may legitimately not be wanted on this machine. A Brewfile entry nothing declares, since
the Brewfile is also a personal package list and an unclaimed entry is a question rather
than a defect. And a declared tool reached at its own fixed absolute path rather than
through the module's resolver, which is a real discipline break worth naming, but a path
under `/usr/bin` is the same on every machine, so unlike a Homebrew prefix it costs
correctness nowhere. It costs the console line an absent tool would otherwise produce.
Every warning names what it found so the question is answerable.

The script is module agnostic by construction, reading manifests and knowing no module
by name, so a future config joins in by writing a manifest, with no change to the
script.

Deciding whether something is genuinely a dependency, which origin it has, and whether
it is required or optional is judgment rather than pattern matching, so it belongs to a
person or to Claude reading the code. The reconciler only makes the result impossible
to drift unnoticed.

### Stow Packages

**Stowed on every machine:** ghostty, tmux, nvim, zsh, claude, lf, lazygit

**Stowed where machines/ turns them on:** hammerspoon, olm, herdr, herdr-app, mise, kanata, rex

olm is Olm's config in `~/.config/olm`, stowed wherever the hammerspoon or the olmapp piece is on,
since both read it, so it has no piece of its own. `dotfiles/olm/AGENTS.md` has it.

herdr-app is the Herdr desktop app's settings, keys, mods and generated colours. Its own piece,
off by default, also installs the app and switches it to the `mdj` layout, and turns `herdr` on
with it, since its popups run the herdr package's tools. That last part is `NEEDS` in
`src/machine.sh`, so every reader follows it.

### Rules for an agent working on machines and runtimes

These are rules, not background. Each one exists because the opposite was done or nearly done.

1. **Find out which machine you are on before touching an optional piece.** Run
   `src/machine.sh name` and `src/machine.sh get <piece>`. Where a piece is off, do not install,
   stow, configure or activate it, and do not suggest switching it on as a fix for something else.
2. **Only the machine you are on is yours to describe.** Write rows in `machines/<name>/pieces` only for this
   machine, and only through `src/machine.sh capture` in a terminal or with the person's explicit
   answer, which `src/machine.sh set KEY VALUE` writes. Never write, edit or delete another machine's rows, and never guess a row from what a
   machine probably has. One of the three machines is not the user's, so a guess there is wrong
   in a way nobody can see from here.
3. **Never answer a difference between machines with a branch, a fork or a per machine copy of a
   file.** It is a row in a `pieces` file under `machines/`, and a new kind of difference is a new piece, a default row,
   a probe in `capture`, and the lines that ask for it.
4. **Nothing in this repository removes what a machine has.** Switching a piece off only stops a
   run from adding it. An uninstall, a deleted venv or a removed interpreter is a one off act on
   one machine, done in the conversation with the person's go ahead, and recorded in the decision
   log. It is never a setup step.
5. **Each kind of tool has one home, and installing it anywhere else is the drift this prevents.**
   A language runtime, or a command run from any directory, is one row in the mise catalog,
   `dotfiles/mise/TOOLS`, through a mise backend, `pipx:`, `npm:`, `cargo:` or the registry, and a
   machine has it only when its `tools` row in its `machines/<name>/pieces` names it. The catalog holds versions and
   never machines, the row holds names and never versions. Never put a tool in the mise
   `config.toml`, which every machine gets, and never run `mise use -g`. A tool one project
   needs goes in that project's own dependencies and runs through `uv run`, `uvx` or `npx`. A
   standalone app that happens to be written in Python, Node or Ruby stays in Homebrew. What macOS
   ships and what Neovim's Mason manages are left alone. So never run `npm install -g`,
   `gem install`, `cargo install`, `pipx install`, `uv tool install` or `pip install --user`, and
   never install a runtime through Homebrew.
6. **Python is strict on a machine that takes mise.** uv may only use interpreters mise
   installed. When a project needs a version mise lacks, add it to the python list in the mise
   config, never set `UV_PYTHON_DOWNLOADS` or `UV_PYTHON_PREFERENCE` to something looser, and
   never let uv fetch one.
7. **mise's supply chain guard is the person's call.** When it refuses a package, report what it
   said and leave the tool where it was. Never pass a flag or a setting that bypasses it.
8. **A venv is moved aside before it is replaced.** Rebuild from the lockfile with `uv sync` where
   one exists, otherwise from the exact list `uv pip freeze` gives, and compare the lists before
   and after. Delete the old one only after the new one has been checked.
9. **A Hyper app key or a display profile is changed in this machine's file, never in the shared
   config.** Asked to add or change one, edit `machines/<this machine>/hammerspoon-apps.toml` or
   `hammerspoon-displays.toml`, after `src/setup-hammerspoon-apps.sh --capture` when the machine has
   none, and then run `src/setup-hammerspoon-apps.sh` so it is live. A machine whose own files are
   still `.lua` is converted by `--capture` on that machine only, never from another. Never put one
   in `keymap.toml` or `displays.toml` under `dotfiles/olm`, in `config/keymap.lua` or
   `config/displays.lua`, or in `machines/default/`, which reach every machine.
   When one turns up changed directly, an `apptoggler` key in a shared keymap or a copy in
   `~/.config/olm/machine/` or `~/.hammerspoon/machine-*.lua` edited by hand, both of which the script reports, propose to the
   person either discarding it or moving it into this machine's file, and once they answer, do it
   and run the script again, `--discard` for the copy when they chose to drop it.

### Machines, and what each one takes

`machines/` at the root says which optional pieces each machine takes. `machines/default/pieces`
holds a default row per piece, and `machines/<name>/pieces` holds the rows where one machine
differs, the directory named by `scutil --get LocalHostName`. A row reads `piece | value  # reason`,
and `default` is never a machine name.
`src/machine.sh` is its only reader. The stow step, `setup.sh` through `step_if`, the Brewfile
through `on?`, and the reconciler all ask it, and nothing else knows the layout. The steps a
person follows to capture a machine are in `README.md` under "Capturing a machine", keep them
current when capture changes. A machine's Hyper app keys and display profiles are two more files
there, `hammerspoon-apps.toml` and `hammerspoon-displays.toml`, tables rather than rows because
Olm reads them, copied into `~/.config/olm/machine/` by `src/setup-hammerspoon-apps.sh`, which
refuses to overwrite a copy edited by hand. A machine not yet converted keeps `.lua` files, copied
into `~/.hammerspoon` as before, until its own `--capture` converts them. The default apps are only those macOS ships and the
Brewfile installs, the default displays are none, and a machine's own file replaces the default
whole. Rule 9 above says how an agent changes one. `decisions/machine-profiles.md` has why it is copied rather than read by machine name. On a machine
that has no pieces file yet, or has changed, run `src/machine.sh capture` in a terminal. It probes each
piece, proposes rows, asks, and rewrites that machine's pieces file in place, so a second run on an
unchanged machine writes nothing and a row set by hand is kept unless you say otherwise. Adding a
piece is a default row, a probe in `capture`, and the lines that ask for it. Switching one off never removes anything.
Never answer a difference between machines with a branch. `decisions/machine-profiles.md` has
why, and the rejected alternatives.

**Available but not stowed:** alacritty, kitty, wezterm, mole

fut was carried here too, installed and never stowed, and was dropped on 2026-09-24 since
nothing ran it. `decisions/fut-vs-herdr.md` keeps what was measured, so it can be rechecked.

mole is the odd one there. It declares a tool and ships no
configuration at all, because mole writes its own two config files through its own interactive
commands and neither has ever been written on this machine. The module exists so the layer
knows a fresh machine needs the tool, which it did not before, and it joins the stow list the
day there is a whitelist worth keeping. `dotfiles/mole/AGENTS.md` says what has to happen then,
starting with a `NO-FOLD` declaration, since mole writes a debug log beside its config.

Each package mirrors the home directory structure (e.g., `dotfiles/nvim/.config/nvim/` → `~/.config/nvim/`)

### Putting this on another machine

`./setup.sh` is the whole answer and it is meant to be run on a machine that is already in
use, not only on a blank one. Four things make that true, and each of them replaced a
behaviour that quietly did not.

**This repository wins, and what it displaces is kept.** Stow refuses to write over a real
file, and it aborts every package in the same invocation when it hits one, so a single stale
`~/.tmux.conf` used to stop the run before Neovim, the status line or the herdr plugin were
ever reached. `setup-stow-dotfiles.sh` now reads stow's own dry run, moves every path stow
names into `~/.mdj-env-backup/<timestamp>/` keeping its position under the home directory, and
then stows. It loops because clearing one conflict can uncover another under a folded
directory, and it is bounded so a loop that cannot converge says so. All three of stow's
conflict messages are handled, a plain file in the way, a symlink stow does not own, and a
symlink belonging to another package. Nothing is deleted. `setup-zshrc.sh` displaces the same
way, since `~/.zshrc` is generated rather than stowed and there is no symlink to make.

**A directory the configured program writes into stays a real directory.** Stow folds a whole
directory into one symlink when the path is not there yet and one package supplies it, which is
wanted everywhere else, since a file added inside an already linked package then appears without
restowing. It is wrong where the program writes its own state beside its config, because the
fold points that state at this checkout and the program's sockets, logs and caches land in the
repository. Which directories those are is a module fact, so a module declares its own in a
`NO-FOLD` file at its package root and the stow step finds them by name, the way the reconciler
finds a collector or a prober. It refuses a declaration the package supplies no directory for,
makes each one real before linking, unfolds a machine where one is already a symlink into this
checkout and moves the untracked files back to the home directory, and fails after stowing if
any of them is a symlink again. Declaring is opt in,
because one folded directory here is deliberate. `decisions/stow-folding.md` has the whole of
it, the rejections first.

**A file that overrides a linked config is shown before it moves.** Some tools read a second
config after the one stow links, and a file left there from before this repository wins
setting by setting while the linked one looks correct. Stow cannot see such a path, so a module
declares its own in a `SHADOW-PATHS` file at its package root, found by name like `NO-FOLD`.
`setup.sh` lists every one present and asks before its first step, `MDJ_SHADOWS` answers for a
run with no terminal, and Enter keeps them with a closing note. A module whose tool can report
the settings it resolved also ships a `config-probe`, and the reconciler warns on every setting
that lost, which catches an override from a path nobody has declared yet.
`decisions/shadow-paths.md` has it.

**An app Homebrew did not install is left alone.** `brew bundle` adopts an existing app into
a cask install and cannot be told not to, and a cask that then fails, on a password nobody can
type, rolls back and deletes the app it adopted, which is how a Docker.app was lost. So
`install-homebrew-packages.sh` skips any cask whose app is already on disk but not Homebrew's,
and says so at the end. `decisions/homebrew-upgrades.md` has it.

**Homebrew that belongs to another account is borrowed for the run.** On a Mac with more than
one account, the account that did not install Homebrew cannot take even its download lock, so
every install failed there. `setup.sh` takes the prefix over with `chown` after the Homebrew
step and hands it back to its owner when the run ends, however it ends, through
`src/lib/brew.sh`. A step run alone does the same for itself, and a run that died before handing
back is repaired by the next one. `decisions/homebrew-owner.md` has it.

**What a step asks of you is said again at the end.** An unfold owes one line, that the program
writing into that directory has to be restarted, and printed where it happens that line sits at
line twenty of a two hundred line run, which is how it was missed the one time a machine needed
it. So a step says such a line through `mdj_note` in `src/lib/backup.sh`, which prints it in
place and, inside `setup.sh`, also into a notes file the run repeats in its closing block, on an
abort as well as on a finish. A step run alone finds no notes file and says its line once. This
is the same argument as the backup listing, and it is the channel for anything else a step
cannot finish by itself.

Restowing also clears links to files this repository used to have and no longer does, which is
the other half of overriding an outdated machine. That was verified rather than assumed, both
folded and unfolded.

**One password, and every grant in one place.** With a terminal, `setup.sh` asks sudo for the
password once before the first step and keeps the timestamp fresh in the background until the
run ends, then drops it, so the command line tools, a cask whose installer asks, the kanata
daemons and the IVPN repair ask nothing more. Near the end, after everything a grant applies to
has been installed and started, `src/setup-grants.sh` takes the person to each grant still
missing and waits for it, and a module step that would guide its own grants leaves them to it,
which `MDJ_GRANTS_LATER` tells it. Without a terminal neither happens and a run behaves as it
did. `decisions/setup-grants.md` has it.

**Neovim is pinned, and the pin is now actually used.** `lazy-lock.json` names an exact commit
per plugin, and `bootstrap-nvim.sh` used to run `Lazy! sync`, which is install, clean and
*update*, where update moves every plugin to its newest revision and then rewrites the
lockfile. So the second machine got whatever was newest that day rather than what this
repository pins, and because `~/.config/nvim` is a symlink into the repo, the rewrite landed
on a tracked file. It now runs install, clean and `restore`, which is lazy.nvim's own
documented answer for a config used on more than one machine. Updating stays a deliberate act,
performed here, recorded by committing the lockfile.

The same script also reconciles rather than guessing. It compares every name and every commit
in the lockfile against what is on disk, before and after, and fails with the list when
something does not converge. The old check looked for one directory, LazyVim's, and called the
job done, so a first run that died partway through was never retried.

**The lockfile records this machine.** When the two machines disagree, the fix is to capture
the good one rather than roll it back, which is
`nvim --headless -c 'lua require("lazy.manage.lock").update()' -c qa` followed by committing
the result. That is lazy.nvim's own writer, so the format cannot drift.

**The developer toolchain is installed rather than described.** Neovim's treesitter compiles
every parser on first open, and the Hammerspoon module compiles two small Swift helpers, the
eyedropper's colour sampler and the browser permission probe. So a machine without a compiler
loses all of that quietly and late, long after setup has said it was done. `DEPENDENCIES.map`
named `xcode-select --install` as the detail for `cc` and `swiftc` for a long time and nothing
ever ran it, which made it the one dependency this repository described instead of installing.
It is a command rather than a checkbox, so `src/install-xcode-clt.sh` runs it, first in
`setup.sh` because everything later that compiles wants it and because Homebrew's own installer
otherwise stops to ask for it. The guard is the condition Homebrew itself checks before any
formula without a bottle, which is the command line tools installed with an SDK for the running
macOS. Homebrew reads the SDK from the command line tools whenever they exist, whatever
`xcode-select` points at, so asking `xcode-select -p` as the guard once did let an old Xcode or
tools from before a macOS upgrade through, and the Homebrew step then failed. It installs
headless through `softwareupdate` first, the way Homebrew's own installer does, which asks for a
password, and falls back to Apple's dialog. It is the one step that stops the run when it cannot
finish, since the steps after it would fail less legibly. `decisions/developer-toolchain.md`
has it.

The `hs` CLI used to be listed here as a manual step too, and it never was one. The Hammerspoon
cask declares the copy inside the app bundle as a binary artifact, so Homebrew symlinks it into
the prefix as it installs the app, which is where the one on this machine came from, to the
second. Calling `hs.ipc.cliInstall()` from the config would have made that worse rather than
better, since it defaults to `/usr/local`, which is root owned, and pointed at the Homebrew
prefix instead it finds a bin link it did not make and no man page beside it, calls that broken,
and declines to repair it while saying so on every load. The map calls it a cask now, like every
other command a cask ships.

What no script can do is the part macOS will not allow, and the default editor is the newest
of those. On macOS 27 changing a file type's default handler raises a dialog for the person to
answer, one per type and up to forty at once, and `duti` returns success the moment it has
asked. So applying an editor is never part of a run. The editor is the machine's `editor` row,
a bundle id or none, and the setup step only reads every handler against it and leaves a
closing note on a difference. `src/set-dev-defaults.sh` applies it when the person chooses to,
reports an extension still on its old handler as pending, and `--check` confirms the dialogs
were answered without raising any, which running the apply again would. Claude never applies an
editor as part of a resetup, and confirms with `--check`, never by applying again. `decisions/dev-defaults.md` has the measurement. Two others are now
declared gates rather than prose. The Accessibility grant, which the whole Hammerspoon module stands on,
is declared at that module's root and answered by its `grants-probe`. Obsidian's vault registry
is declared by the Obsidian plugin as a marker path, so a fresh machine is told to open the
application once rather than finding out later that the picker lists nothing.

Three are still only prose. Per browser Automation grants belong to BrowserTabs, and wiring them
into the same mechanism needs a seam inside Olm so a plugin can answer for its own grant, since
the only thing that can read one is the plugin's own compiled helper and the module level prober
must not reach into a plugin's cache to find it. Docker's first launch is deliberately not
probed, because asking the daemon is the call that hangs while Docker Desktop is starting, which
is why the processes plugin already refuses to ask it. And a VPN login is not readable at all on
the Mullvad side, which reports unavailable rather than logged out, so there is nothing to check
short of trying to connect.

### Claude Code

Before changing anything in this package, read `dotfiles/claude/AGENTS.md`. It holds the restow
step a new skill needs, since the skills folder is kept real rather than folded, the frontmatter
rules for a manual only skill, and the handoff skill.

Configuration in `dotfiles/claude/.claude/` (stow managed):
- `commands/` - Custom slash commands (e.g., `/commit`)
- `skills/` - Skills this repository ships, `/handoff` among them, which writes a prompt that
  carries a session into a fresh one. `decisions/claude-handoff.md` has it.
- `statusline-command.sh` - Custom status line script

Claude Code itself comes from Anthropic's native installer rather than the `claude-code` cask,
because only that copy updates itself. `src/install-claude-code.sh` installs it from
`setup.sh` on every machine, once, and the copy keeps itself current from then on.
`decisions/claude-code-install.md` has it.

`settings.json` is not tracked in the repo because Claude Code modifies it
directly. Since it is not stowed, the keys that point at the stowed scripts cannot be
symlinked in, so `src/setup-claude-settings.sh` merges them into `~/.claude/settings.json`
with `jq` and runs from `setup.sh` after stow. It writes two things, the `statusLine`
command and `theme = "auto"`, because Claude Code paints hex
colours per theme rather than palette slots and only `auto` makes it ask the terminal which
half it is on. A fresh install defaults to `dark`, which is why the second machine showed the
dark half's slash command blue on a light terminal. `decisions/claude-code-theme.md` has it.
`jq` is in the Brewfile because the statusline script and this merge both depend on it (macOS
ships `jq` since 15, but the Brewfile guarantees it).

That merge used to exit the moment it found a `statusLine` key already set, which made it a
script that could configure a machine exactly once and never again. Anything added under
that guard would have reached every new machine and no existing one, so it now builds the
settings it wants, compares, and writes only on a difference. Foreign keys survive, so Claude
Code's own writes and anything added by hand are left alone. It also prunes a retired hook of
ours from every event it was wired into, so a machine that carries it is repaired by the same
run. `setup-zshrc.sh` carried the same trap and was rebuilt on the same pattern, comparing the
whole file it would write rather than grepping for one line, so both steps now reach a machine
that was set up before the change.

Nothing here announces a session to anything else. A hook that told another program which
pane a session was running in was tried and removed, because the program it told treats a
reported state as the pane's authority and the session then never moved off the state the
hook announced. `decisions/iris.md` has the measurements.

### Upstream defects, and what this repository does about one

Nothing here is built from a fork, pinned to a commit, or patched around a defect upstream has
not fixed. The one `brew pin` above is not that, it holds a released version beside the driver it
pairs with and takes upstream's releases through its own upgrade step. That was tried in September 2026 for two tools at once and undone the same day,
because a pin stops taking upstream's releases the moment it is set and the price is a rebase
every week for as long as upstream declines, which for a project that refuses outside pull
requests is forever. `decisions/iris.md` is the record and the reason, and it is written so
each fix can be rebuilt from the description alone if that is ever wanted again.

What is done instead is to write the defect down where it can be rechecked. The tool, its
version, the mechanism in the tool's own source, a reproduction anyone can run, the upstream
links where it is reported, and the date. A tool that is more trouble than it is worth at that
version is removed rather than carried, and the record says what would have to change upstream
for it to come back. Any question about whether upstream has since fixed something starts from
that record, the reproduction first, and never from a script that watches for it.

### Hammerspoon

Before changing any Hammerspoon file, read `dotfiles/hammerspoon/.hammerspoon/AGENTS.md` first — it holds the mandatory reload step (`hs -c "hs.reload()"` — note the parentheses; without them the command only references the reload function and silently no-ops) and the test-lock discipline, both easy to get wrong from memory.

Configuration in `dotfiles/hammerspoon/.hammerspoon/`. See `dotfiles/hammerspoon/.hammerspoon/AGENTS.md` for the leader-key model (META / SUPER / HYPER), the shared ChordKey hold/tap engine, the Chooser-based list tools and the checklist for wiring a new picker, the shared CheatSheet and CanvasPanel overlays, the action bar under every list, the launcher, menu search, clipboard preview, VPN, keep awake, the eyedropper colour picker, DisplayProfiles, and the conventions for structuring a spoon.

Testing a Hammerspoon change live goes through `bin/hs-devlock`, a machine-wide test lock, since only one config can run at a time. Take it only for testing, release it back to main the moment testing stops being the focus, and never hold it across development. The full discipline is in the hammerspoon `AGENTS.md` under "Testing a change in an isolated worktree, and the test lock", read it before making any Hammerspoon config live.

**Never propose an Olm plugin. Only build one when explicitly asked for one.** This is
strict and it has no exceptions. Offering a plugin as one option among several is still
proposing it, and a choice made from a menu somebody else wrote is not a request. Work that
belongs to a shell, a config file, or a script is solved in that layer, and if there is no way
to solve it there, say so plainly and let the person decide rather than reaching up into the
layer that runs everything else on the machine. The rule exists because a shell colour problem
became a new plugin this way, built, gated, loaded, and then reverted in full.

Any work that creates or changes an Olm plugin goes through the `olm-plugin` skill at
`.claude/skills/olm-plugin/SKILL.md`. It carries the decision rules and the gates, and it
routes to the authoring guide and the contract inside the spoon. Do not build or modify a
plugin from memory of the contract, the skill exists because the contract moves.

BrowserTabs is the one config here with a test suite, in `dotfiles/hammerspoon/.hammerspoon/Spoons/Olm.spoon/plugins/browsertabs/test/`, run through its own `suite.sh` which takes the lock and gives it back. It is an integration harness by necessity rather than by preference, since every fault it guards against lives in Apple Events or the accessibility layer and no test with a fake browser in it could see any of them. Run it before merging a change to that plugin. Its README says what it covers, what it deliberately does not, and why a green run is regression protection rather than proof.

Worktree convention. When you create a git worktree for a feature or fix, put it under a `.worktrees/` directory in the parent of the repo (beside this checkout, so `../.worktrees/` from the repo root), named for the feature, so worktrees stay in one place rather than scattered as bare siblings of the repo. Because that directory is outside the repo, it never shows up in the repo's own status. Never write the absolute path, always reach it relative to the repo.

### Ghostty

Configuration in `dotfiles/ghostty/`. See `dotfiles/ghostty/AGENTS.md` for the generated theme
pair and the reload keystroke, the five slots it declares for fzf, tmux and the Claude
statusline, and why ANSI black and white swap by half.

### Herdr

Configuration in `dotfiles/herdr/`. See `dotfiles/herdr/AGENTS.md` for the popup surface and its
one frame one name rule, why the tools are a linked plugin rather than keybindings, the
requirement that escape closes everything, never typing into a busy pane, the two ways context
arrives, why registration needs its own setup script, how to read a reload's diagnostics as a
test, and the current keys.

herdr itself comes from its own installer rather than the Homebrew formula, because herdr refuses
`herdr update` on a Homebrew install. `src/install-herdr.sh` installs it into `~/.local/bin` once,
where the herdr piece is on, and `herdr update` keeps it current from then on.
`decisions/herdr-install.md` has it.

### Herdr app

The Herdr desktop app's settings, keys, mods and generated colours in `dotfiles/herdr-app/`, where
the `herdr-app` piece is on, which turns `herdr` on with it. `src/install-herdr-app.sh` installs the
app once from Herdr's own installer and the app updates itself, and `src/setup-herdr-app.sh`
switches it to the `mdj` layout after stow, `decisions/herdr-app-install.md` has it. See
`dotfiles/herdr-app/AGENTS.md` for what is linked and why its directories stay real, why the
generated theme JSON carries no banner, and why a zsh hook sends only the four colour slots a
Herdr theme cannot hold into each pane, and leaves the page to Herdr so Claude Code follows a switch.

### Tmux

Configuration in `dotfiles/tmux/`. See `dotfiles/tmux/AGENTS.md` for binding conventions, priority system, scoped fzf switchers, popup workarounds, and status bar details.

### lf

Configuration in `dotfiles/lf/`. See `dotfiles/lf/AGENTS.md` for why lf was chosen over yazi, the tmux popup nesting limitation, command type differences, and custom keybinding details.

### kanata

Configuration in `dotfiles/kanata/`, stowed only where the `kanata` piece is on. Read
`dotfiles/kanata/AGENTS.md` before changing anything there. It holds how a config change is
applied, the two root daemons and where they log, the three grants only a person can give, the
driver pairing in `DRIVER` and the upgrade procedure, and why the config must never enable
commands.

### Rex

Configuration in `dotfiles/rex/`, where the `rex` piece is on. Its settings live in a defaults
domain that `src/setup-rex.sh` writes, and only `init.lua` and the tools its floating panes run
are stowed. Read `dotfiles/rex/AGENTS.md` before changing it, for how a setting is carried, why
the themes are Ghostty's pair imported through Rex's own action, why a setting shows only after
Rex restarts, and how a key opens a tool in a floating pane.

### mise

Configuration in `dotfiles/mise/`. See `dotfiles/mise/AGENTS.md` for which runtimes are global
defaults, how a project overrides one, why uv may only use what mise installed, and why the
config directory is folded on purpose.

### Neovim

LazyVim-based configuration. Run `nvim` after setup to bootstrap plugins.
