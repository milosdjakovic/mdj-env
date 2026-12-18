# Rex

Status. The main terminal, on by default, installed from the rex-app cask, its settings written into its defaults domain and its own theme pair imported through Rex's action.

## Now

Rex keeps its settings in `com.superlogical.rex` and has no config file for them, its `init.lua`
holds only keys and actions. `dotfiles/rex/SETTINGS` lists the carried preferences and
`src/setup-rex.sh` installs Rex when it is missing and writes the settings that differ. The
themes are Rex's own generated Ghostty format pair, imported with `client.theme.import`, and
both theme slots are then set by name. The `rex` piece is on by default since 2026-12-07,
installed from the `rex-app` cask, and Rex is the main terminal, `decisions/terminal-stack.md`.

`dotfiles/rex/.config/rex/init.lua` is stowed and binds lazygit, lf and the fuzzy search to
`cmd+shift+g`, `e` and `f`, each opened by one action in a floating pane over the current tab.
Rex's keys and tools are the reference, and the Herdr app's keys and herdr's tools, both
backups, follow them or stay as they are. A float gives the calling pane its focus back when its
tool exits, and its zoom when it was zoomed, through `tools/return-to-caller`.

Hyper and backtick opens Rex on every machine, through `machines/default/hammerspoon-apps.toml`
since 2026-12-07, in Ghostty's popup style, shown centred at a fixed size and hidden by a second
press. Rex's id is in the shared Olm `apps.toml`.
The settings in `SETTINGS` are not tied to this machine and apply wherever the piece is on.

Since 2026-12-07 Rex is the main terminal and on by default, and it owns its colours. Its own
`theme-map` and `theme-emit` write the Ghostty format pair it imports and `terminal-colors.zsh`,
slots 16 to 20 for each half, which a prompt hook in `.zshrc.custom` sends into every Rex pane
and `tools/upper-slots` into every float. `decisions/terminal-stack.md` has the wider change.

## Rejected

- 2026-10-30 14:50, writing `Workspace.customThemes` directly from the Ghostty files. The stored
  form is Rex's internal JSON with a palette per slot and a source record, in a beta that can
  change it in any release. The import action is the published interface and does the same job.
- 2026-10-30 14:50, a theme map and emitter for Rex under `theme/`. Rex reads Ghostty's theme
  format itself, so a second generated pair would only duplicate Ghostty's. Reopened
  2026-12-07, see the log, since Ghostty is now off by default and Rex has to own its colours.
- 2026-10-30 14:50, carrying the sidebar text size. It is the macOS Sidebar icon size, global to
  every app, so it is not Rex's to set.
- 2026-10-30 14:50, carrying Remote Control as a setting. It lets local programs drive the app,
  which is the person's call per machine, so the step only says when it is off.
- 2026-11-02 14:10, painting palette slots 16 to 19 into each Rex pane with OSC 4 from the
  Ghostty theme, as a stand in for the slots the theme import drops. It works around Rex's defect
  from our side and keeps the colours of whichever half was active when the pane opened.
  Reversed for the floats only on 2026-11-19, see the log, and still rejected for plain panes.
  Reopened 2026-12-07 for plain panes too, see the log, since a prompt hook resends the current
  half at every prompt and so does not keep the half the pane opened in.
- 2026-11-16 10:35, keeping the zoom on while a float is open. Rex clears a zoom when focus
  leaves the zoomed pane, so the float has to open unfocused for the zoom to survive, which
  leaves the tool without the keyboard. Zooming again with the float open pulls focus out of it.

## Log

- 2026-10-30 14:10, the Rex docs at superlogical.com/rex/docs cover only keys, actions and the
  CLI. The appearance keys were found in the app binary, `Workspace.*` in `com.superlogical.rex`,
  and the sidebar typography observes `NSTableViewDefaultSizeMode`.
- 2026-10-30 14:20, the font was written to the domain while Rex ran and did not show until a
  restart. Rex reads these at launch.
- 2026-10-30 14:40, importing `mdj-dark` a second time kept one theme with the same id, and
  importing a changed copy updated that theme in place. The same imports moved the theme slots,
  once leaving the light slot on `merino-light`, so the step sets both slots after importing.
- 2026-11-02 12:25, Rex has floating panes. The server's `session.new_layer` creates blocks in a
  floating layer at fractional bounds over a window, and a terminal block with a command closes
  when the command exits, which closes a layer holding nothing else. An action in `init.lua` can
  call it through `rex.session.new_layer`, so a key can open a tool the way a herdr popup does.
- 2026-11-02 12:32, the three herdr tools were copied into this module rather than shared,
  as asked, with herdr's pane calls swapped for `rex api call`, `rex send` and `rex window new`.
  Validated with `rex config check`, not yet pressed, since the app was not running.
- 2026-11-02 14:05, `client.theme.import` keeps only the 16 ANSI colours of a Ghostty theme and drops
  `palette = 16` to `19`, which Ghostty's theme-map declares for fzf's bar, footer and gutter, so
  both imported themes carry empty `paletteOverrides` and a Rex pane answers those slots with the
  xterm cube, black and dark blues. Measured with the terminal's `format` method and
  `extra_palette`. A program can still set them in its own pane with OSC 4, which Rex honours.
- 2026-11-02 14:05, a floating pane's command runs through a non interactive login zsh, which
  never reads `.zshrc`, so `FZF_DEFAULT_OPTS_FILE` is unset there and the floats' fzf ignores fzfrc.
- 2026-11-02 14:10, the fzf options file is now exported from `dotfiles/zsh/.zshenv`, which every
  zsh reads, rather than from `.zshrc.custom`, so a floating pane's finder draws the shared fzfrc
  colours, read back as slots 2, 4, 8 and 16 to 18. The three slots the import drops stay for Rex
  to fix, and no OSC 4 painting from our side was added, since it would be a workaround for their
  defect that also goes stale when the appearance switches. The report to Rex is still to be sent.
- 2026-11-02 14:20, Rex's docs say nothing about theme files. The app describes its import as "a
  Ghostty or iTerm theme file", and its stored theme holds 16 ANSI colours plus `paletteBase`,
  `paletteGenerate`, `paletteHarmonious` and `paletteOverrides`, so the model carries per slot
  overrides above 15 and only the Ghostty importer leaves them empty. iTerm's format has no slots
  above 15, so importing that instead cannot help.
- 2026-11-03 10:00, `rex.agents.names-sessions` was written true on 2026-10-30 and was found
  rewritten by the step again today, so Rex removes or resets that key itself. Its row was
  dropped from `SETTINGS`, since a row Rex undoes never settles. Nine settings changed in Rex's
  window since the first pass were added, and the step was run twice with nothing to write.
- 2026-11-04 09:00, `SETTINGS` keeps only general choices a fresh machine should start with.
  The sidebar width, dragged to fit one screen, and the cursor blink interval, inert while the
  custom interval is off, were dropped. Neither is removed from this machine, the step only stops
  carrying them. Corrected 2026-11-04, see below.
- 2026-11-04 09:30, the entry above misread the request. What is wanted is every choice made in
  Rex's Settings window, the colour scheme, the glass interface, the tab sidebar on the left and
  its width, three tab icons and the rest, so the sidebar width and the cursor blink rows are back.
  Only runtime state, Remote Control and the key Rex resets itself stay out.
- 2026-11-04 10:15, settled on carrying only what was changed from Rex's defaults, which is what
  the domain holds. Every Settings page was read through Hammerspoon's accessibility API to
  compare. Pressing an option already selected makes Rex store its value, which is how a default
  could be captured, but defaults need no row on a fresh machine, so it was not used, and the one
  key that test stored, `Workspace.appearance = system`, was deleted again. The cursor blink pair
  holds Rex's default and was dropped. The Integrations page shows agent session naming off while
  `rex.agents.names-sessions` reads true, so that checkbox is not that key. Corrected 2026-11-04, see below.
- 2026-11-04 10:40, captured again. `rex.agents.names-sessions` now reads false, matching the
  Integrations checkbox, so it is that key after all, and the row that kept being rewritten on
  2026-11-03 was this checkbox being changed between runs, not Rex resetting it. It is carried as
  false. Pane headers off and matching program backgrounds on were stored since and are carried.
- 2026-11-04 11:00, `SETTINGS` is now generated by `src/setup-rex.sh --capture`, which replaces
  the whole file from what Rex stores, since Rex drops a key when a setting returns to its default
  and an appending capture would keep carrying a choice that was undone. The case that showed it,
  the tab style was put back to tabs on top, Rex dropped `Workspace.tabStyle`, and the apply step
  then wrote vertical back over it from the old file. That write was undone by deleting the key.
  The rule that follows, capture before applying on a machine that changed, never the other way.
- 2026-11-12 12:05, Hyper and backtick moved from Ghostty to Rex on Miloss-MacBook-Pro-Vicert
  alone, in its own app keys file rather than the shared default, since Rex is a beta installed by
  hand. Rex opens plainly, focus or cycle, without the popup style Ghostty takes, because that
  style names Ghostty in the shared `config/toggles.lua`. The key moves to the shared default when
  Rex reaches alpha. Corrected 2026-11-12, see below.
- 2026-11-12 12:05, captured again. New rows for vertical tabs, pane headers always shown, copy
  on select, rounded selection corners, smooth scrolling off, the toolbar always shown and
  activity grouped by session. The font size is now stored as a float, 16.5, and the sidebar is
  223 wide.
- 2026-11-12 12:30, Rex opening plainly read as a dead key, since a press with Rex already in
  front cycled its one window onto itself. Rex now takes the popup style in `config/toggles.lua`,
  as Ghostty and Herdr do, and its bundle id moved from this machine's file into the shared
  `config/apps.lua`, the way Herdr's sits there, so the style entry names an app every machine's
  catalog holds and logs nothing where Rex is absent. Checked live, a press with Rex in front hid
  it and the next showed it centred at 2400 by 1350 on the ultrawide.
- 2026-11-16 10:35, a floating tool opened from a zoomed pane left it unzoomed. Measured in a
  throwaway session through `session.new_layer`. With `focus` false the zoom stayed, with `focus`
  true `zoomed_block_id` went empty, and focusing an unfocused float afterwards cleared it the
  same way, so Rex ties a zoom to focus rather than to layers. `float_tool` now reads the zoom
  before opening and runs each tool inside `tools/keep-zoom`, which zooms the calling pane again
  on exit when focus is still in the float. Checked with the real action, a zoomed pane came back
  zoomed after Escape closed lazygit, and an unzoomed one stayed unzoomed.
- 2026-11-16 12:31, Rex takes the Herdr app's keys, so the two apps share one set, Herdr's spaces standing for
  Rex's sessions. `init.lua` binds the Herdr keys Rex lacks, lazygit back on `cmd+shift+g`, and
  the `alt+z` prefix keys are gone as they are from Herdr. Corrected the same day, the belief
  in the commit before this one that an app shortcut wins over `init.lua` and that
  `cmd+shift+g` was therefore out of reach. `rex keymap --help` says the file stacks over the
  keys the client ships with and under only the shortcuts recorded in the client's own settings,
  and none are recorded here, so Go to Directory and Hide Others give their keys up with nothing
  more. Herdr's `ctrl+1` to `9` for spaces is not carried, since `session.select` takes a
  session id and not a position.
- 2026-11-19 14:28, the floats set their own slots above fifteen, through `tools/upper-slots`, which reads them
  from Ghostty's theme file for the half macOS is on and sends them with OSC 4 into the float's
  pane before the tool starts. The rejection of 2026-11-02 stands for plain panes and no longer
  for floats, asked by Milos to keep the fix inside Rex. Two things changed. The selected row in
  fzf and lf moved to slot 20 with the purple tint, and Rex answering it with the cube's dark
  blue made every pick in a float a bright blue bar, where the old slots 16 to 18 had only
  darkened a gutter. And a float lives for seconds and reads the half as it opens, so the stale
  half objection costs only a switch made while one is open. Measured in a throwaway session with
  the terminal's `format` method in vt with `extra_palette`, the float answered slot 20 with
  the light half's tint and a plain pane beside it with `rgb:00/00/d7`. Rex's import dropping
  the slots is still theirs to fix, and the report is still unsent.
- 2026-11-19 14:28, `cmd+p` opens Rex's Go to Anything, `pane.go_to`, which has no key in Rex's menus, in
  place of Change Session, which lists only sessions and stays on Rex's own `cmd+k`. Asked by
  Milos for a search over every tab across sessions. Bound and loaded, not yet opened.
- 2026-11-19 14:34, `cmd+p` beeped. Go to Anything is shown only while the experimental New Quick Switcher
  is on, the action's own description saying it opens one list of every session, block and
  process from Go to Anything, and with it off the item was missing from every Rex menu and the
  key reached the app with nothing to run. Turned on through
  `client.setting.developer.experimental.new_quick_switcher` with Milos's go ahead, which stored
  `Workspace.experiments.usesNewQuickSwitcher` true, and View, Go to Anything appeared at once.
  Captured into `SETTINGS`, which also took four settings changed in Rex's window since the
  last capture, activity grouping by priority with its reset, the sidebar at 232 and the
  standard inactive window pane style off. An experiment can leave a beta, so if `cmd+p` beeps
  again, look for the item under View first.
- 2026-11-19 14:53, `cmd+shift+a` opens View Activity, `pane.view_activity`, the quick switcher's Activity
  section, which Milos found beside Sessions and Blocks in the window `cmd+k` and `cmd+p` open.
  `cmd+.` stays Rex's Show Activity, the sidebar's view, which is a different action.
- 2026-11-19 14:54, the switcher's keys settled at `cmd+k` for Activity, `cmd+s` for Sessions and `cmd+p`
  for Blocks, asked by Milos since Activity is the one used most. `cmd+k` is taken from Rex's
  own Change Session, and `cmd+shift+a` from the entry before is gone.
- 2026-11-25 17:35, closing a float focused the wrong pane, found by Milos with the finder. Measured
  in a throwaway session with three panes and the middle one focused. A float opened through
  `session.new_layer` and left to exit handed focus to the last pane in the layout, and the same
  float running `rex focus` on the middle pane just before it exited left the middle pane focused
  with the float gone. `tools/keep-zoom` became `tools/return-to-caller`, which focuses the calling
  pane before it zooms it, under the same rule that skips both once focus has left the float.
- 2026-12-04 00:43, the keys cut to one per action, in step with the Herdr app, whose log in
  `decisions/herdr-app-layout.md` has the set. Rex's own defaults were read from its menu bar
  before and after removing our extra bindings, which showed what Rex ships behind them, moving a
  tab on `ctrl+shift` with up and down, moving a pane on `cmd+alt+shift` with the arrows, Float Pane
  on `cmd+alt+enter`, and splitting left and up on `cmd+shift` with the arrows. Those and the
  hidden second keys are taken away with `rex.unbind`, which `rex config check` counts as removals,
  and the menu afterwards showed one key per action. Rex still has no numbered session key, since
  `session.select` takes an id.
- 2026-12-04 00:45, setting Rex up on Jelenas-MacBook-Pro showed that Remote Control now sits in
  Settings under General, Client Info, not under Rex Server as the module said. The module's
  AGENTS.md and the step's closing note were corrected to the new place.
- 2026-12-07, Rex 1.0 ships as the Homebrew cask `rex-app`, so it is installed from the Brewfile
  where the `rex` piece is on rather than downloaded by hand, and `DEPENDENCIES.map` names the
  cask. Milos asked for it on every machine, so the default row is now on, and
  Jelenas-MacBook-Pro keeps its own on row.
- 2026-12-07 13:46, an agent opening a pane beside itself now goes through `tools/split-beside`,
  asked by Milos. It splits `REX_BLOCK` along its longer side in pixels, as `cmd+enter` does. Rex's
  own `pane.split.auto` was tried first and turned down, because it is a client action on the pane
  focused in the app, which landed a split in a window the agent could not see. A direction read
  right after closing a pane was wrong once, the closed pane's space not yet given back, so the
  script reads the size until two reads agree.
- 2026-12-07 15:53, panes on `cmd+shift` with hjkl, tabs on `cmd+shift` with the brackets and
  sessions on `cmd+alt` with the brackets, in step with the Herdr app, whose log in
  `decisions/herdr-app-layout.md` has the reasons. `cmd+alt` with hjkl is unbound, since Rex ships
  pane focus there on j, k and l and Hide Others on h. The menu afterwards showed one key per
  action. The `init.lua` edit of 2026-12-04 had been reverted on disk that afternoon while the
  docs kept it, so Rex ran the old keys until this change restored the cleanup with it.
- 2026-12-07 15:55, the entry of 15:53 was wrong to say Rex ships pane focus on `cmd+alt` with j,
  k and l and Hide Others on h. Rex showed "4 problems in init.lua", nothing bound to `cmd+alt+h`
  and the other three, since those keys were only ever ours. With the four unbinds removed the
  menu showed pane focus on `cmd+shift` with hjkl alone, and Hide Others back on `cmd+alt+h`,
  which is the macOS menu item and not a Rex binding. `rex keymap`, even with `-C`, warns about
  every unbind because it lacks the app's own layers, so the menu is the way to tell.
- 2026-12-07, `src/setup-rex.sh` installs Rex itself when it is missing, so the step run alone
  works on a fresh machine, and says Rex is already installed otherwise. The cask is read from
  the rex row of `DEPENDENCIES.map` and goes through `brew bundle`, so where Rex comes from is
  still written in one place, and Homebrew is borrowed for it the way the package step does.
- 2026-12-07 16:00, Rex is the main terminal and Ghostty is off by default, so Rex can no longer
  read Ghostty's theme files. It got its own `theme-map`, Ghostty's keys pointing at the same
  roles, and a `theme-emit` writing `.config/rex/themes/mdj-dark` and `mdj-light`, identical to
  Ghostty's pair, and `.config/rex/terminal-colors.zsh`. `src/setup-rex.sh` imports from there.
- 2026-12-07 16:00, plain Rex panes answered slots 16 to 20 with the xterm cube, so fzf's and lf's
  selected row and the Claude statusline drew dark blue outside the floats. A zsh precmd hook,
  keyed on `TERM_PROGRAM=rex` since Rex sets no bundle id in its shells, now sends the five slots
  for the half macOS is on at every prompt, the same shape as the Herdr app's hook. Only the five
  slots are set, so the page and ink stay Rex's. `tools/upper-slots` reads the same file.
- 2026-12-07 17:55, `dotfiles/rex/AGENTS.md` said the rule that agents use `split-beside` lived in
  the person's global Claude instructions. No such file existed on Jelenas-MacBook-Pro, nothing
  under `~/.claude` or `~/.config` named the script, so agents followed the repository's rule and
  opened Terminal windows. The rule is now `.config/rex/agent-rules.md`, stowed with Rex, general
  rather than naming any program, and `~/.claude/CLAUDE.md`, linked from the claude package,
  imports it. The same test found `split-beside` refusing to run from a Claude session, which
  carries `REX_BLOCK` without `REX_SESSION`, so the session now falls back to the block id.
  `src/open-in-terminal.sh` opens a pane through it inside Rex, tested with an answer passed in,
  the repository root as its directory, Homebrew on PATH and none of the agent's environment.
- 2026-12-07 18:10, the rule reached only Claude Code, through `~/.claude/CLAUDE.md`, and Milos
  wants it for every agent. The agents package now stows `~/.config/agents/AGENTS.md` on every
  machine, the rules any agent follows whichever program runs it, which names the Rex file under
  its condition and imports it, and `~/.claude/CLAUDE.md` only imports that. Another agent gets
  the same rules by pointing its own global file there. Claude Code is the only one installed on
  Jelenas-MacBook-Pro, so it is the only pointer today. The Rex file's one Claude only reference,
  the rex skill, became `rex block capture` and `rex skill show`.
- 2026-12-07 18:45, Now no longer says Rex imports Ghostty's files or binds the `alt+z` keys, both
  out of date. Rex's keys and floating tools are the reference and the backups follow them,
  `decisions/terminal-stack.md`.
- 2026-12-10 08:20, Milos wants a pane an agent opens for him, a schedule being the case that
  came up, kept out of the agent's own pane and to its right, with written rules for how panes
  are laid out. `agent-rules.md` now calls the agent's pane the main pane, never taken over or
  moved, puts the first pane to its right, and stacks further ones below that side pane, split
  from the side pane's block id, so the main pane keeps its width. `split-beside` is unchanged and
  still splits below a pane taller than it is wide, which the rule tells the agent to say.
- 2026-12-08 17:31, `cmd+shift+;` goes back to the last used pane through `client.navigate.back`,
  which steps back through the server's focus history across panes, tabs and sessions, so pressing
  it twice toggles between two panes. Rex ships no key for it and none for Navigate Forward, which
  stays unbound, asked by Milos.
- 2026-12-08 17:52, the entry of 17:31 was wrong to say Navigate Back pressed twice toggles. The
  server's `focus_history.reverse` toggles only when called without a cursor, and the app's Navigate
  Back keeps the cursor while the key repeats, which is why Navigate Forward exists. So the toggle
  is our own action, `last_pane`, on `cmd+shift+;`, calling the method with no cursor through
  `rex.call`, and Navigate Back and Forward move to `cmd+shift+o` and `cmd+shift+i`, free in Rex's
  menus and the keymap, asked by Milos.
- 2026-12-18, zoom takes a second key, `cmd+shift+z`, beside Rex's own `cmd+shift+enter`. z is tmux's zoom key and sits with the other pane keys under the left
  hand. `cmd+shift+o` was already Navigate Back, and Rex ships `cmd+shift+z` only as the text field
  redo, which a terminal pane does not use. The one exception to one key per action, asked by Milos.
  The Herdr app is a backup and was left as it is.
- 2026-12-18, the sidebar toggle also takes `cmd+shift+b`, the chord the Herdr app already uses
  to hide its sidebar, so the same key works in both apps, asked by Milos.
