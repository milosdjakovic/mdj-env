# Dotfiles

Personal dotfiles and machine bootstrap configuration, managed with [GNU Stow](https://www.gnu.org/software/stow/).

## Quick Start

```bash
./setup.sh
```

This runs all setup scripts in sequence. Restart your terminal when done, then run `nvim` to bootstrap LazyVim.

Run from a terminal, it asks for your password once, before the first step, and nothing later
asks again. Near the end it walks through every permission macOS keeps for a person to give,
such as Accessibility for Hammerspoon or Input Monitoring for kanata. For each one still missing
it says in one line what to do, opens the exact System Settings list, shows the program in Finder
when it has to be dragged into the list, and waits until the permission is given, however long
that takes, so the run confirms it and no second run is needed. Enter skips one, and anything
skipped is repeated in the closing notes. Hammerspoon reloads itself once its Accessibility
permission arrives, so its keys work straight away. Run without a terminal, nothing opens and
those notes are all it leaves.

To start it from a shell that has no terminal of its own, such as Claude's, use
`./src/open-for-person.sh ./setup.sh`, which opens it in a Rex pane beside yours, or a Terminal
window outside Rex.

On a machine this repository has not seen before, capture it first, so setup knows what this
machine takes. See [Capturing a machine](#capturing-a-machine).

## Capturing a machine

Machines differ, and the `machines/` directory at the repository root says how. Its `default`
folder has one default row per optional piece, and each machine that differs has a folder of its
own, named by the machine's local hostname, with a `pieces` file of the rows that differ. The
pieces are `rex`, `ghostty`, `tmux`, `herdr`, `herdr-app`, `mise`, `hammerspoon`, `mole`, `docker`, `vpn`, `tools`,
`kanata`, `olmapp` and `editor`. A machine with no rows gets every default, which gives it Rex as its one
terminal and leaves Ghostty, tmux, herdr, the Herdr app, mise, kanata and olmapp off.

Do this once on every machine, and again whenever a machine changes.

1. **Get the repository up to date.**
   ```bash
   cd ~/Development/personal/mdj-env && git pull
   ```
2. **Check the machine's name.**
   ```bash
   scutil --get LocalHostName
   ```
   If it is generic, such as `MacBook-Pro`, another machine may share it. Rename the Mac in
   System Settings, General, Sharing, Local hostname. On a Mac you cannot rename, add
   `export MDJ_MACHINE=Some-Unique-Name` to that machine's `~/.zshrc`, open a new terminal, and
   use that name from here on.
3. **Run capture in a terminal.**
   ```bash
   ./src/machine.sh capture
   ```
   It shows each piece, what it found on this machine, and the value that suggests. Answer each
   question. Enter takes the answer in capitals, which is yes for a new proposal and no for
   changing a row you already set by hand. Nothing is installed or removed, only
   `machines/<name>/pieces` is written.
4. **Check what was written.**
   ```bash
   git diff machines
   ```
   Edit a row by hand if you want something else. `tools` lists the mise tools this machine
   takes, names from `dotfiles/mise/TOOLS`, alphabetical, comma separated, no spaces, such as
   `node,python,uv`, or `none`. A tool that is not in the catalog yet gets one row there first,
   with its version.
5. **Commit and push**, so every checkout knows this machine.
   ```bash
   git add machines && git commit -m "machines(<name>) capture" && git push
   ```
6. **Apply it.**
   ```bash
   ./setup.sh
   ```
   The first lines it prints are this machine's name and every piece's value. To apply only a
   change to `tools` or to the catalog, `./src/install-mise-tools.sh` is enough.

Capture records what a machine has, not what you want it to have. To give a machine a piece it
does not have yet, such as kanata or mise, see the next section.

## Giving a machine its own Hyper app keys and display profiles

A machine with no files of its own gets `machines/default/hammerspoon-apps.toml`, which holds only
apps every machine has, the ones macOS ships and the ones the Brewfile installs, and
`machines/default/hammerspoon-displays.toml`, which holds no display profile.

1. **Capture what it has now** into files of its own.
   ```bash
   ./src/setup-hammerspoon-apps.sh --capture
   ```
   This writes `machines/<name>/hammerspoon-apps.toml` and `hammerspoon-displays.toml`, each
   only where the machine has no TOML file yet. A machine whose own files are still the older
   `.lua` ones gets them converted, which needs `lua`, and the `.lua` file is then removed by hand
   once the TOML is read. Each replaces its default whole, so keep the lines it starts with.
   Delete a captured file you have nothing to add to, and the default applies.
2. **Add this machine's keys** to that file, such as `"hyper+G" = "apptoggler.GoogleChat"` under
   `[keys]`, the name from `dotfiles/olm/.config/olm/apps.toml`. An app whose bundle id
   differs on this machine, as every Chrome web app does, goes under `apps`, the id from
   `osascript -e 'id of app "Google Chat"'`. A display profile is a `[[profiles]]` table in the
   displays file, a name and the `displayplacer ...` line `displayplacer list` prints last, and
   the default file's header says how matching works.
3. **Apply it.** It is copied into `~/.config/olm/machine/`, and Hammerspoon reads it on its next
   reload.
   ```bash
   ./src/setup-hammerspoon-apps.sh
   ```
4. **Commit and push it.** `./setup.sh` applies it from then on.

Change these files, never the copies in `~/.config/olm/machine`. A copy edited by hand is left alone and
reported, and `./src/setup-hammerspoon-apps.sh --discard` overwrites it once the change is moved
or not wanted.

## Giving a machine an optional piece

kanata is the example, since it is off by default and capture never offers it on a machine
that does not already run it.

1. **Write the row.**
   ```bash
   ./src/machine.sh set kanata on
   ```
2. **Commit and push it**, so every checkout knows.
   ```bash
   git add machines && git commit -m "machines(<name>) kanata is on" && git push
   ```
3. **Apply only that piece, from a terminal.**
   ```bash
   ./setup.sh --only kanata
   ```
   It asks for your password once. It installs the packages and links the config, then runs the
   kanata step and walks the three permissions kanata needs. For each one, the matching System
   Settings list opens. For the two that need it, the kanata binary is shown in Finder to drag
   in, and the step waits until the permission is given. Enter skips one. `./src/setup-kanata.sh --dry-run`
   shows everything the kanata step would do first, changing nothing.

`tools` takes a list rather than on or off, `./src/machine.sh set tools node,python,uv`, and
`./src/install-mise-tools.sh` applies it.

When a machine's rows were written somewhere else first, from another machine or by hand, run
the steps in a different order. Pull, run `./setup.sh` so the machine gets what its rows ask for,
then capture. Capture then finds the pieces installed and agrees with the rows, and where it
still finds something else it asks with no as the answer Enter gives, so the rows stay. Commit
and push only if it wrote anything.

Running capture again on an unchanged machine says "Nothing to change" and writes nothing. To
read one value, `./src/machine.sh get <piece>`. Switching a piece off never removes anything a
machine already has, that is always done by hand.

## What it sets up

Rex is the terminal, with Neovim, lf, lazygit, fzf and the shell around it, Hammerspoon and Olm
for keys and windows, and the optional pieces each machine's rows ask for. The full list of
packages, pieces and scripts, and every rule for changing them, is in
[AGENTS.md](AGENTS.md), which is kept current. Each tool's own notes are in the `AGENTS.md`
inside its folder under `dotfiles/`, and what was decided and turned down is in
[decisions/](decisions/README.md).

Every script in `src/` is idempotent and can be run alone.
