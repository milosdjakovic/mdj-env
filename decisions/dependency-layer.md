# Dependency layer

Status. Modules declare what they need and install nothing, DEPENDENCIES.map and the Brewfile answer where each thing comes from, and src/check-dependencies.sh reconciles both, with the rules in the root AGENTS.md.

## Now

The rules are in the root `AGENTS.md` under "Dependencies". This file keeps how they came to be,
moved here on 2026-12-07 when that file was cut down to rules, so the reasons survive.

## Rejected

- Before 2026-12-07, a module stating no origin at all. A plugin built to travel needs to carry
  where its tool comes from, so a declaration may state an origin and the reconciler refuses
  any disagreement with the map. The entry is dated by the move, the change itself is older.
- Before 2026-12-07, calling `hs.ipc.cliInstall()` from the Hammerspoon config. See the log.
- 2026-12-10, the Homebrew step trusting a third party tap or formula itself. Homebrew refuses to
  load a formula from a tap nobody trusted, and saying yes is a supply chain call for the person,
  as mise's guard is. See the log.

## Log

- 2026-12-07 16:30, the paragraphs below were moved verbatim from the root AGENTS.md, where they
  had accumulated as history. Their own dates are older and are not known to the minute.

A module MAY say where a tool comes from, and that is a recent change worth being
precise about, since the older rule said it must not. The thing that was never allowed
is naming an install command, because that duplicates an answer this layer already
holds and the two then drift apart. Saying that a tool is the `displayplacer` formula
is not that. It is a fact about the tool, and a plugin built to travel to another
machine has to carry it, since this repository's map will not be there. So an origin
may sit in a declaration, the map at the repository root stays the complete answer key
a person reads, and the reconciler refuses any disagreement between the two. That is
what makes writing it twice safe rather than a source of drift.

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

The `hs` CLI used to be listed here as a manual step too, and it never was one. The Hammerspoon
cask declares the copy inside the app bundle as a binary artifact, so Homebrew symlinks it into
the prefix as it installs the app, which is where the one on this machine came from, to the
second. Calling `hs.ipc.cliInstall()` from the config would have made that worse rather than
better, since it defaults to `/usr/local`, which is root owned, and pointed at the Homebrew
prefix instead it finds a bin link it did not make and no man page beside it, calls that broken,
and declines to repair it while saying so on every load. The map calls it a cask now, like every
other command a cask ships.

Three are still only prose. Per browser Automation grants belong to BrowserTabs, and wiring them
into the same mechanism needs a seam inside Olm so a plugin can answer for its own grant, since
the only thing that can read one is the plugin's own compiled helper and the module level prober
must not reach into a plugin's cache to find it. Docker's first launch is deliberately not
probed, because asking the daemon is the call that hangs while Docker Desktop is starting, which
is why the processes plugin already refuses to ask it. And a VPN login is not readable at all on
the Mullvad side, which reports unavailable rather than logged out, so there is nothing to check
short of trying to connect.

- 2026-12-07 17:20, the dependency check took two minutes, almost all of it grep -r walking
  Olm.app's 884 MB Swift build folder, which git ignores. The existing ignored() filter dropped
  those hits only after grep had read them. Every recursive scan in both checkers now goes
  through `mdj_scan` in `src/lib/scan.sh`, which greps only the files `git ls-files -co
  --exclude-standard` lists, and `field` splits a record in the shell instead of a pipe through
  cut. The check takes under thirty seconds, with the same output, compared scan by scan.
- 2026-12-10 09:30, `qu8n/tap/mddog` failed to install with "Refusing to load formula
  qu8n/tap/mddog from untrusted tap qu8n/tap", and `brew bundle` stopped the whole step on it.
  Homebrew now loads a formula from a tap outside its own only once the person has trusted the
  formula or the tap, kept in `~/.homebrew/trust.json`. The six other tapped formulae on this
  machine were trusted before. `install-homebrew-packages.sh` now reads trust with `brew trust
  --json=v1`, which only lists, skips every untrusted tapped formula not yet installed, and names
  each in the closing notes with the command that trusts it, so the rest of the Brewfile still
  installs. Trusting is left to the person.
