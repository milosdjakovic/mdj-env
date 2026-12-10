# Decisions

What was decided here, what was tried and turned down, what was believed wrongly and when
that was found out. One file per topic, each carrying its own dated history.

## Why this exists beside the commit log and AGENTS.md

Three records live in this repository and each answers a different question. A commit says
what changed and why, at the moment it changed. AGENTS.md says what is true now and the
reasoning a person needs to work in a module today. Neither answers the question that costs
the most time, which is what has already been tried here and why it was turned down, because
a rejected approach never reaches a commit and a current truth file has no room for the
history behind it.

That is what this directory holds. It records the approaches that were tried and never
committed, the beliefs that were held and later corrected, and the order in which all of it
happened. The herdr agent detection entry is the reason it was started. In one evening an
integration was installed on a reasonable guess and permanently broke a pane, a CLI was
declared broken on a misread exit code and a workaround was built and documented around it,
and two confident suggestions arrived from elsewhere describing configuration options that do
not exist. None of that reached git. All of it would have been tried again.

## The contract for a file

Every file here has these four parts, in this order.

**Status.** One line under the title. The current stance, so a reader who reads nothing else
knows where the topic stands.

**Now.** What is true today, in a few sentences. This is the only section that is rewritten,
and only when an entry in the log below justifies the rewrite. It should agree with the module
AGENTS.md, and when the two disagree that disagreement is itself a defect to fix rather than a
choice to make.

**Rejected.** Every approach considered here and turned down, each with the date and the reason.
This is the section to read before proposing anything in the area. An entry never leaves this
list. If a rejected approach later becomes right, it stays listed, gains a note saying it was
reopened and when, and a log entry records why.

**Log.** Dated entries, oldest first, newest last. An entry is written once and never edited,
with one exception. When an entry turns out to be wrong, it keeps its text and gains a single
line at its end, `Corrected <date>, see below`, and a new entry records what was wrong, how it
was found out and what is true instead. Both stay. The wrong belief and the date it was held
are part of the history, and a reader who finds the old entry alone must not be misled by it.

Dates carry the time, local, to the minute, `2026-09-14 22:01`. An estimated time says so, and
is anchored to the nearest commit or file timestamp rather than to a sense of elapsed time,
since the first estimate written here was fifteen minutes out.
Entries that reconstruct history from commits cite the commit hash and take its timestamp.

## When to read and when to write

Read before proposing. Any change in an area that has a file here starts by reading that file,
the Rejected section first. Proposing something listed there without first saying why the
rejection no longer holds is the failure this directory exists to prevent.

Write in the same change that moves behaviour. A decision, a rejection, a bug found, a belief
corrected, each is recorded when it happens rather than afterwards, since afterwards the
reasoning is already gone. A topic with no file gets one the first time it produces a decision
worth keeping. A file that turns out to be wrong is corrected by the procedure above, never
by rewriting.

Keep the index below current. One line per file, the topic and one clause on where it stands.
`check-dependencies.sh` verifies that every file is listed, every listed file exists, and
every file carries the four parts, so a file that drifts from the contract is reported rather
than discovered.

## Index

- [iris](iris.md), the shell autocomplete that was built from a fork for a theme and an alias fix, then removed because a pty proxy hides every session from the herdr agents panel, with the herdr version, the mechanism, the upstream record and how to recheck it
- [theme-palette](theme-palette.md), one palette in theme/, every stowed tool painted from it by a generator that lives with the tool, and the checker proves it across every file
- [fzf-appearance-colour](fzf-appearance-colour.md), slots for everything fzf draws except the selection bar, which a watcher rewrites into a file because it cannot be a slot
- [herdr-finder-keys](herdr-finder-keys.md), the fuzzy search copies a path on `ctrl-y`, and why it is not shift and enter or `ctrl-c`
- [herdr-navigation-keys](herdr-navigation-keys.md), the flat agent list moved from `prefix+a` into the palette, `prefix+t` is last pane and `prefix+alt+1..9` focuses agent rows
- [herdr-palette](herdr-palette.md), `prefix+space` is a palette written here over agents, spaces, tabs, sessions and every action, after four published ones were compared and turned down
- [herdr-sidebar](herdr-sidebar.md), agent rows read space and tab, the tab only when named, then pane and agent, and a Claude agent goes by its session name, reported by the status line
- [herdr-app-colors](herdr-app-colors.md), the Herdr desktop app paints Aura from generated theme files, and a zsh hook sends every terminal colour into each pane because Herdr's core answers colour queries from its own defaults
- [herdr-app-layout](herdr-app-layout.md), the Herdr desktop app's `mdj` layout, one 28px row shape for tabs, lists and menus, shadows given room inside each clipping box, and lists scrolled by the mods themselves so their fades cannot drift
- [herdr-theme](herdr-theme.md), Aura in herdr's own tokens on both appearances, and the faint agent line that was never a colour
- [ghostty-aura-theme](ghostty-aura-theme.md), how the terminal palette settled on Aura for both halves after three other pairings
- [claude-code-theme](claude-code-theme.md), Claude Code draws hex colours per theme and only `auto` asks the terminal, so setup merges it
- [claude-handoff](claude-handoff.md), `/handoff` is a manual only skill that writes a fresh session prompt to `~/.claude/handoffs/` and the clipboard, the consuming session deletes it and each write prunes the folder, after a command file, a mod pane and a session end hook were turned down
- [herdr-install](herdr-install.md), herdr comes from its own installer because `herdr update` refuses a Homebrew install, and a setup step installs it where the herdr piece is on
- [herdr-app-install](herdr-app-install.md), the Herdr desktop app is its own optional piece, off by default, installed by hand since 2026-12-07, its settings and layout still set up here
- [claude-code-install](claude-code-install.md), Claude Code comes from the native installer because it updates itself and the cask does not, and a setup step installs it on every machine rather than a Brewfile line
- [homebrew-upgrades](homebrew-upgrades.md), the Brewfile step installs what is missing, upgrades nothing and never adopts an app it did not install, since a version bump is a deliberate act rather than something a setup run does on the way past
- [homebrew-owner](homebrew-owner.md), where Homebrew belongs to another account, a run borrows the prefix with chown and hands it back to the owner when it ends, after running it as the owner through sudo needed a staged Brewfile
- [neovim-lockfile-pin](neovim-lockfile-pin.md), the lockfile is the pin and the bootstrap restores it rather than updating past it
- [olm-workspaces](olm-workspaces.md), window layouts are snapshots a person takes and applies, keyed by display role, after the automatic version was pulled out
- [stow-folding](stow-folding.md), a module declares the home directories that must stay real, and the stow step makes them real and unfolds a machine that is already wrong
- [shadow-paths](shadow-paths.md), a module declares the config files its tool reads besides the linked one, setup asks before moving any it finds, and a probe compares what the tool resolved against what is linked
- [fut-vs-herdr](fut-vs-herdr.md), fut was carried installed and unstowed and then dropped, since nothing ran it, and the measurements stay so it can be rechecked, its prefix cannot be `alt+z` and it can neither tell whether a pane is busy nor raise a notification
- [runtime-versions](runtime-versions.md), one tool switches node, ruby, python and java after fnm answered only one of them, the activation line is guarded because an unguarded one printed command not found before every prompt, and java waits until a toolchain exists
- [olm-storage-roots](olm-storage-roots.md), everything Olm writes lives under `~/.olm`, data and cache apart, after five plugins each kept their own path
- [ghostty-relaunch-env-leak](ghostty-relaunch-env-leak.md), `open` from a pane hands the pane's `HERDR_` and `CLAUDE_CODE_` identity to the app it launches, Hammerspoon passed it on to every Ghostty, so both launch sites use `env -i open`
- [dev-defaults](dev-defaults.md), the editor is a machine row that setup only checks, applying it is its own command since on macOS 27 each type that moves is a dialog, and every report reads the handler back rather than trusting duti
- [developer-toolchain](developer-toolchain.md), the first setup step guarantees the command line tools carry an SDK for the running macOS, since that is what Homebrew checks, and stops the run when it cannot
- [olm-window-display-move](olm-window-display-move.md), a display switch keeps the window's size and its place rather than its proportions, and a round trip restores the exact frame from a table that lives only in memory
- [olm-launcher-ranking](olm-launcher-ranking.md), the launcher orders a searched list by what each query has been used to pick, a decaying score per query and row pair with a sticky leader, guarded so it only ever settles rows that matched about equally
- [machine-profiles](machine-profiles.md), a tracked `machines/` directory says which optional pieces each machine takes, one `pieces` file per `LocalHostName`, read only by `src/machine.sh`, plus each machine's Hyper app keys and display profiles copied into Hammerspoon by a setup step, after one branch per machine was rejected for drifting
- [olm-colour-roles](olm-colour-roles.md), Olm draws with eight colour roles and nothing else, three of them accents taken as ranks, after a larger set, separate path and dim and surface roles, semantic accents and all six Aura accents were turned down, and the look belongs to the chooser that serves, every theme on the canvas and only the highlight on the glass
- [olm-chooser-keys](olm-chooser-keys.md), the default chooser's field yields Hyper presses through an injected predicate, the action panel is on Hyper and o with file search reveal on Hyper and f, every list carries an always visible action bar with a key panel on Command and ? and an optional secondary on Command and Return, and file search opens on Hyper and semicolon since macOS takes Hyper and slash
- [olm-cycle](olm-cycle.md), a list stepped by one repeated key, a `cycle` bindings row the stage shows bare and completes on a pause, on main since 2026-10-26 with Input Sources its only list
- [olm-icons](olm-icons.md), a plugin names an icon and Olm draws it through one engine with an emoji source and an SF Symbol source, the active set is one setting in `config/icons.toml`, and a gate refuses a plugin that draws its own, and Olm owns the one radio pair a row asks for by saying chosen
- [olm-manifest-header](olm-manifest-header.md), each plugin manifest declares its `apiVersion` and an optional `about` block inside `manifest.lua`, checked when manifests are read, after a separate TOML or JSON manifest was turned down
- [olm-core-split](olm-core-split.md), core may be named and never names a plugin, a person's plugin changes live in `config/plugins.lua`, the leader plumbing is core, the launcher routes contributed rows by owner, and the docked companion pane is one core piece
- [olm-unified-search](olm-unified-search.md), search is one algorithm and one ranking engine in the chooser for every list, contiguous matches first, rows declare fields, pins and a bounded bonus, after a keyword list for one row was rejected as search special to one list
- [olm-browsertabs](olm-browsertabs.md), the BrowserTabs harness types untargeted because the canvas field listens on a session tap that a keystroke posted at a process never passes, and the first run after that fix passed 37 against 8 with the raise honoured, and the quick run is now green at 45, with the repeat raise live but unreadable through the suite, since its restore wipes the console, and a Chrome witness anomaly still open
- [olm-filesearch](olm-filesearch.md), every unscoped search and the recent list are answered by a Swift helper over a file index it builds itself, after Spotlight held its results inside Hammerspoon and settled the footprint near 230 MB, and a Spotlight helper process and tinycast's code were turned down
- [olm-query-scope-handover](olm-query-scope-handover.md), a typed alias whose tool shows a list with a preview pane pushes that list onto the stage with the alias kept in its field and deleting it returning to the launcher, while every other alias stays a query scope, after a scope driving a pane of its own and handing over every presenting tool were turned down
- [olm-vpn](olm-vpn.md), a VPN location is one contract shape for every adapter, each adapter declares its own subtitle and search terms, and the row builder reads only the contract, after a city code keyword in the shared builder and terms as keywords were turned down
- [olm-keymap](olm-keymap.md), phases 0 to 5 live, a plugin declares action descriptors and Olm derives every key, cheat sheet row, launcher row and label from them, a person sets every key, list key and alias in `config/keymap.lua`, phase 6 live, phase 7 built and waiting for its live load
- [olm-leader-keys](olm-leader-keys.md), Caps Lock stays F18, a held leader is released when secure input is on or the tap was disabled, after F17, hidutil and Karabiner four modifier Hypers, stamped modifiers and Hammerspoon2 were turned down
- [kanata](kanata.md), kanata 1.12 and the Karabiner driver 6.2.0 run as two root daemons where the piece is on, `dotfiles/kanata/DRIVER` pins the pair, kanata is held with `brew pin` and moves only through `src/setup-kanata.sh --upgrade`, and the binary is proven unable to run commands on every run
- [setup-grants](setup-grants.md), with a terminal the run asks for the password once and walks every required grant still missing, its pane opened from the address in the map, the program shown in Finder when the module's probe names one, and a bounded wait, after opening every pane at once, clicking a grant from a script and the pane inside the probe were turned down
- [olm-action-panel](olm-action-panel.md), the actions pane is programmable, a plugin's verb may carry a section, an applies method, choices or a confirm and may have no key, and Workspaces and Display Profiles apply on Return with the rest in the panel, after keyless bindings and a row level verb set were turned down
- [olm-swift-chooser](olm-swift-chooser.md), a Swift library Olm compiles itself draws the `swift` picker provider, the chooser engine under a native glass panel, chosen in the Olm Chooser list or by one setting and serving default until built, offering only its highlight to theme, after a native rewrite outside Hammerspoon, a helper process, a committed binary and hiding on resign key were turned down
- [macos-shortcuts](macos-shortcuts.md), a setup step turns off the macOS symbolic hotkeys that take a chord Olm uses, Show Help menu on Command and ? today, changing only the enabled flag, while chords macOS takes below the symbolic hotkeys, Hyper and slash among them, are avoided
- [lua-version-align](lua-version-align.md), the offline gates run the Lua Hammerspoon embeds, read from the installed app by the module's runtime-probe and resolved through mise, after Homebrew's newer Lua passed a change the app refused to load
- [olm-chooser-performance](olm-chooser-performance.md), five scroll and memory faults measured and fixed in the swift chooser on 2026-10-30, which of them the canvas and legacy choosers still carry, and the probe that finds them
- [olm-canvas-chooser-layout](olm-canvas-chooser-layout.md), the canvas chooser, now the fallback behind the shipped swift chooser, is a layout clone of it in solid theme colours, sharing its rects, spanning its pane as one surface and drawing its bar as two floating groups and its info pane and actions pane as floating panes, merged on 2026-10-31
- [olm-chooser-row-limit](olm-chooser-row-limit.md), every list shows 50 rows by default and ends a longer one in a row that adds the next 50, set by `chooser.rowLimit`, under both choosers
- [rex](rex.md), the main terminal, installed from the rex-app cask, its settings written into its defaults domain from dotfiles/rex/SETTINGS, and its own theme pair imported through Rex's action with the dropped slots sent by a prompt hook
- [lf](lf.md), every lf picker, preview and confirmation runs as lf's own shell command, so lf needs no multiplexer, after a helper choosing a popup per multiplexer was turned down
- [olm-names](olm-names.md), every part a person sees has one name, a component for what it is and a concept for what it means, chooser, input field, list, row, preview pane, bottom bar with bar items, info pane, actions pane, action and shortcut, used in code as well and held by the dry gate, after keeping old identifiers, button, shortcuts pane and renaming row were turned down
- [olm-clipboard-source-app](olm-clipboard-source-app.md), a clipboard row shows the frontmost app at the copy, so a screenshot is credited to the app under it, after a pasteboard writer query, a screenshot app list, a pasteboard source marker, the native stamp alone and per tool timing signals were turned down
- [olm-browser-switcher](olm-browser-switcher.md), Olm.app as the default browser hands each link to a plugin that follows rules or asks from favourites, after receiving links in Hammerspoon, rules in the app, Shift to skip and a fallback setting were turned down
- [olm-standalone](olm-standalone.md), Olm moves to a native app in small steps beside Hammerspoon through one bridge, shadow first and a flip one switch takes back, after embedding Lua in the app, one cut over, an app picker provider and converting manifests first were turned down
- [terminal-stack](terminal-stack.md), Rex is the one terminal setup installs, Ghostty, tmux, herdr and the Herdr app are optional pieces off by default, and Alacritty, kitty and WezTerm stay unstowed as legacy
- [dependency-layer](dependency-layer.md), how the rule that a module declares and installs nothing came to be, the reconciler's checks and the leaks each one was written for
- [herdr-module-history](herdr-module-history.md), the measurements and stories moved verbatim out of the herdr module's AGENTS.md on 2026-12-07 so it holds only current rules
- [tmux-module-history](tmux-module-history.md), the status bar and session strip history moved verbatim out of the tmux module's AGENTS.md on 2026-12-07, with the caps, the whole bar colour and the dash turned down
- [project-flow](project-flow.md), how a repository with a `.flow.conf` records work: state in files, transitions in git, a worktree per change in `.worktrees/`, the backlog as labelled issues, the `flow` command and the `project-flow` skill, after Spec Kit and OpenSpec were turned down
