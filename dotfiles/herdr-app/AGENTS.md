# Herdr app

**Backup.** Rex is the main terminal since 2026-12-07. This module is stowed and set up only where the `herdr-app` piece is on, off by default, and is changed only when asked. `decisions/terminal-stack.md`.

The Herdr desktop app, Herdr.app with bundle id `dev.herdr.app`. It is not the herdr
multiplexer, which `dotfiles/herdr` configures. This package carries the app's two theme
files and the terminal colours a pane is sent, `terminal-colors.zsh`, all painted from
`theme/palettes`, its `settings.json` and `keys.json`, and fourteen mods of
our own, `mdj-popup`, `mdj-git`, `mdj-files`, `mdj-find`, `mdj-sidebar`, `mdj-split` and `mdj-zoom`, and seven copies of shipped mods
for the `mdj` layout, where the panes are the only rounded cards and everything else sits on the
canvas with as little padding as it can take. `mdj-pane` is the `pane` header with its top
corners rounded to match its card. Its split, zoom and close buttons are the tab's close button, an 18px box with a 12px icon, and the header pads 6px on the right, so in its 30px height each sits 6px from the top, the bottom and the side. `mdj-brand` is `workspace-chrome` without the Herdr logo, and
it serves the sidebar's top bar and its footer. `mdj-tabs`, `mdj-status`, `mdj-spaces` and
`mdj-agents` are `tabs`, `workspace-status`, `spaces` and `agents`, and `mdj-menu` is `menu`, the right-click menu the tabs and spaces open, its rows built like theirs, 4px apart with no divider, and no row marked until the arrow keys move. It opens with `frame: "none"` and draws its own card, since Herdr's popup frame takes no radius. Every nested corner is its container's radius less the gap between them, so the curves run parallel. The window's own corner was measured at 16pt on 2026-11-15, 14 layout px at zoom 1.14, and the pane card, the panel, every tab, panel button and side-list row stand 8px in from the window edge, a rail cube 12, so it centres where the open row's icon does. The pane card and the panel take 6. Every tab, panel button, side-list row and rail cube is a pill instead, fully rounded, asked by Milos on 2026-11-20, so a 28px one takes 14 and a rail cube is a circle. Every highlight on a button is fully rounded too, the close buttons of a tab, a space and a popup, the pane header's buttons, the `+` and sort buttons, the footer rows and the right-click menu's rows, so an 18px box is a circle and a 26px one as well. Every floating surface, this menu and the tool popups, floats over all of that and keeps its own outer radius of 10px, whatever sits inside its 4px padding has 10 less 4, 6, and the popup's close button, 9px in, has 1. The menu's soft shadow has 4px of room inside a popup 8px wider than the 200px card. Each paints `canvas`
instead of `chrome`, draws no edge line, and has its padding cut. Every space between cards and the window edge is 8px, made of two halves. Herdr clips whatever a block draws at the block's edge, so a selected row's shadow needs room inside its own block. A scroll area clips too, so the room has to be inside it. Padding the mod's root outside the scroll area was tried on 2026-11-09 and the shadow was still cut at the row's own edge. The layout therefore pads the root by 4px and leaves the root gap at 0. Each list pads its scrolled content by 4px, the tab strip pads inside its scroll area, and the bar pads the buttons beside it. `main` and `panel` each pad 4px, with the panel's card look moved onto `panel-body`. `work-body` has no gap, so the pane and the panel stand 8px apart, the two 4px paddings, as everything else does. The pane header shows no spinner, since the tab and the agents list do, and its done dot sits in an 18px slot like the buttons. The pane card's own `"shadow"` is still cut at the pane's edge whatever room `main` leaves, so Herdr clips a pane's shadow to the pane, and no mod can reach it. The sidebar is 276px, 268 of rows plus the two 4px strips. The brand bar is 33px and the footer 60px, each taking its 4px at the window edge. The brand bar's sidebar button, the Spaces `+` and the Agents sort are each a 26px box 4px from the sidebar's right edge, so they stand in one column. The bar has no search button and no palette button, open or folded, since `cmd-p` and `cmd-shift-p` open them and no other keyed tool has a button, decided with Milos on 2026-11-16. A tab sits 8px below the window top and 8px above the pane, and lines up with the pane's left edge. Spaces and Agents are split by an invisible grip at the top of `mdj-agents` that fades in and widens on hover. The grip is 16px with its 4px bar 4 from the top and 8 from the bottom, so with the Spaces list's own bottom 4 the bar's edges stand 8px from the rows either side, the gap between cards. The layout's own boundary drag jumped under it, so `sidebar-lists` is not resizable and the two lists drive `layout.resize` on `spaces` themselves, through shared state, dividing by the zoom because the pointer is in window points and layout px are not. Both lists fade into the canvas at an edge that has more to scroll to. Neither is a scroll area, for the reason the tab strip is not one below. Each mod draws its rows at its own offset, moved by the wheel and kept inside what the content leaves, so the fades always match the rows. There is no scrollbar. The fades are eased in 1px steps and hang off each panel rather than the list, and the bottom one runs 10px past the panel, because a panel stops a few points short of its block and its rows draw on into that strip whatever is clipped. Every tab, panel button and side-list row is a 28px pill. A pill's end is a 14px half circle, so content sits further in than it did with 6px corners, where 5px read as crowded against the curve. Its leading icon sits in an 18px box 9px from the left and 5px from the top and bottom, a space's avatar being only its letter in that box, with no square or outline of its own since the selected row's border is the one outline, painted from the theme slot its stored colour names, `ansi6`, `ansi3`, `ansi4` and so on, which `theme/palettes/aura.toml` paints Aura's blue, orange and purple on either half, at 13.5px like the name beside it and in the terminal font at regular weight, so the letters stay monospaced and centred, `settings().font_family`, nudged 0.5px right and 0.3px down, since only `theme/palettes` may carry a colour value and the letter otherwise sat that far left and high whatever the letter, measured by its ink's centre on 2026-11-10, and a 14px program icon centred in it, then an 8px gap before a 13.5px name beside the terminal's MesloLGS at `font_size` 15, the interface keeping Herdr's own sans. Matching the two by letter height was tried on 2026-11-11 and the interface still read bigger, being darker and wider than Meslo, so the terminal sits a size up, its lowercase 19.4px against the interface's 17.9 at 14px and zoom 1.14, and then the interface a half step further down at Milos's eye, so text in a row and in a pane look the same size, so a tab and a side-list row are built the same way. A tab draws its program icon differently, on a tile in a 22px box 7px from the left and 3px from the top and bottom, its centre where an 18px box 9px in has its own, with the name 6px after it, so the icon is bigger while the row stays 28px, asked by Milos on 2026-11-23. An agent row draws its icon flat, 16px in the 18px box with no tile, open and on the rail alike, asked by Milos on 2026-11-28. The tile is 18px with 3px corners and a 14px glyph, the shell's when the program has none, painted opaque from the row's own colour mixed with `dim`. A tab of more than one pane shows a stack, up to three more tiles peeking out behind up and to the right, 4/3px a step and a step darker each, one per further pane, so the tab neither grows nor moves when it splits. A tab's front tile is its focused pane, or the one last focused in a tab not shown, and the rest follow in the order they were last focused, kept in `mdj-tabs` and lost on a reload of it. The tile lives in `mdj-tabs` alone. The "Spaces" and "Agents" headers, machine headers, agent group names and the `mdj-popup` title are 13.5px too, as is the pane header's title and folder, the headers and group names in `dim`, the popup title in `foreground`. Measured on 2026-11-09 at zoom 1.2, a selected tab and a selected space are both 67 pixels tall with the same shadow, pixel for pixel. The close button on the right is the same 18px box, 9px in. A selected tab, space or agent, and an open panel button, take `raised` and `shadow_sm`, drawn as a layer under the row's content and shown at once. `raised` is a theme key the map sets per half, the `dim` role on dark, a step lighter than the canvas, and the page on light, so a selected row stands up from the canvas on both halves rather than sinking to the pane's darker page on dark, asked by Milos on 2026-11-16. A selected tab, space or agent carries no border. The pane's accent ring was carried on them until 2026-11-16, when Milos asked for no purple on any tab, so the right-end overlay sits flush with the tab again. A 180 ms fade on selecting was tried on 2026-11-09 and taken out the same day. A hovered row that is not selected gets `raised` at half strength and no shadow, so hovering never looks like selecting, and every button on the tab bar hovers the same way. Rows in Spaces and Agents are 4px apart, as tabs are. The pane card has no shadow, since Herdr clips it as said above. `sm` is used rather than `md` because it reaches about 4px, which fits the room above, while `md` reaches about 9px below and was cut. The tab block is 37px with the tabs at its top, 4px in, and the `work` column has no gap. The layout hides `status`. On macOS the window buttons sit at `traffic_lights` [19, 19], in window points, measured on 2026-11-09 at zoom 1.2 to put their middle on the tab row's and leave them 19.5pt from the window's top, its left edge and the first tab alike, a cell of their own. At [9, 19] the even 8pt sides against 20pt above read as jammed into the corner. The collapsed sidebar is a rail of 44px, the layout's `min` matching, with each list, header and the footer inset 8px rather than 4 so a 28px cube centres 26px from the window edge, exactly where an open row's icon or letter centres, 4 of the layout's padding, 4 of the list's, 9 and half the 18px box, so folding moves no icon sideways either, asked by Milos on 2026-11-28 after the 36px rail shifted everything 4px left. The footer's rows pad 11 on the left for the same reason. That is narrower than the buttons, so the pane moves left under them and `mdj-tabs` pads the tab bar to start x past the buttons' 52pt, `(2x + 52) / zoom - 1.5` less the sidebar, the 1.5 measured, so the tabs stay where they were. Folding moves no row up or down. The Spaces header stays 26px on the rail holding the `+` as a cube, and the Agents header stays 26px holding the sort button as a cube. A space's agent group header, open, is drawn as Spaces draws an unselected space, a 28px row with the avatar's letter exactly as Spaces draws it and the space's name in `foreground`, with no border or cursor, and a click folds the group. Hovering it shows a pill of its letter's own colour at 12%, the theme slot and no new value, and fades in a caret in an 18px slot 9px from the right, which a folded group always shows. A priority section's header shows the caret too but no pill. Herdr animates only opacity, width, height, left and top, so the caret turns through `chevron-turn-1` to `-4`, frames 18 degrees apart in `icons/`, 25 ms each, asked by Milos on 2026-11-25. It stands 8px below the row above, 36px in all. On the rail it is a 28px circle with a 1px border in that space's avatar colour, the shape of a selected rail cube, so it reads as that space's label and never as one to pick, in the same 36px, so folding moves no row. Milos asked on 2026-11-20 for the open header without the border. A priority section belongs to no space and keeps its plain 30px header, and on the rail Lucide's `bot` in its state's colour, pinned in `dim`. The bot stood for every group until Milos asked for the letters on 2026-11-17. Agents nest and group as they do open, a sub-agent drawn as a cube in its row's place, so each cube sits exactly where its row was. Each cube is centred: a space shows only its avatar, an agent one slot that is its state, its program's icon while idle, the spinner while working, a check when done and a `!` when blocked, since the agents already show every state and a second indicator on the space only raised the question of which to read. The `+` above and the footer's buttons are the same cubes. The button that opens the sidebar is not on the rail. `mdj-tabs` puts it first in the tab row, Lucide's panel-left outline in a 28px button in the cell the first tab had, 19.5pt past the window buttons, with the tabs 8px after it, so it stands where the open sidebar's own button is, asked by Milos on 2026-11-10. The brand bar shows no toggle on the rail on any platform. Open, its toggle is the same outline with the left column filled, a div drawn over the svg's column in the button's text colour, since Lucide has no filled form of it.

Every interface icon the mdj mods draw is one Lucide set, kept in `icons/` at this package root, and every line in it is 1.25 layout px wide whatever size the icon is drawn at. An svg's stroke scales with its size, so one stroke in the file drew a 10px `+` thinner than a 14px one. `src/setup-herdr-app.sh` therefore writes a folder per size, 10 to 16, into `~/.config/herdr-app/mods/mdj-icons/<size>/`, each file's stroke set to `24 / size * LINE`, and a mod draws `mods/mdj-icons/14/plus.svg` at `.size(14)`. The folder and the size must agree, or the line comes out another width. Herdr draws nothing for an svg that is a symlink, measured on 2026-11-10, while a symlinked `main.js` loads, so the set is written as real files, and Herdr draws from that folder though it holds no `mod.json`. A new icon is a Lucide file added to `icons/`, then that script. An icon-only button is painted `muted` like the rest, since an icon in `dim` beside one in `muted` reads as a thinner line. Never point an mdj mod at a shipped mod's icon, except the spinner, an animated arc rather than an outline, program icons and the Windows window buttons. The resize bar between the lists keeps inside the cubes' 28px on the rail, 16px wide and 28 when hovered, against 28 and 44 on the open sidebar. Herdr keeps the macOS window buttons whatever the layout says, so they cannot be removed. The wheel scrolls the tab strip and never switches tabs, and the strip fades at an edge with more tabs to scroll to. The tab strip is not a scroll area either. A scroll area tells a mod no offset, and fades kept from wheel deltas drifted on 2026-11-09, covering the first tab at the start and missing a cut tab, because the strip moves by itself when a tab is selected. So `mdj-tabs` places the row at its own offset, measured in window points from each tab's size report and set in layout px divided by the zoom, and brings a newly selected tab into view. The strip clips 4px past its own box, measured, so the right band sits at `right(-4)` to reach the cut. A tab is at least four times as wide as it is tall. Its status, the spinner or a dot, and the close button that takes the status's slot while the tab is hovered take no width. They sit in an 18px slot 9px from the tab's right edge, over the end of the name, with a 20px eased fade on their left, the whole overlay flush with the tab's edge, painted in whatever the tab shows, the canvas, the selected card's `raised`, or a hover's `raised` at half, mixed from the two theme colours and set on the rounded box itself, since a child layer is clipped square and cut the tab's right corners, so a name runs to the tab's edge, 14px in, and fades out under them, and nothing moves. A zoomed tab shows the pane header's zoom icon, `maximize-2` at 12px in `accent`, in an 18px box of the same overlay before the slot, where the shipped mod wrote " Z". Herdr's pane frame has no look for a zoomed pane, only `border` and `focus`, and a mod swapping it through `layout.set` rewrites the linked layout file and wipes its `.state`. So the focused pane carries a 1.75px `accent` border, the layout's `focus`, and a zoomed pane, always the focused one, carries it too, which is the look Milos asked for, one style for both. A tab's only pane carries none, since nothing else could be focused. Herdr's frame has one `focus` for every pane, so the layout holds the pane block twice in a `main-stack` stack, `main` with the accent and `main-lone` with `background`, and `mdj-tabs` selects `main` when the shown tab has two panes or more, zoomed or not, and `main-lone` otherwise. The choice is kept in `layouts/.state`, not in the linked file. A change to the pane frame is a change to both blocks. A border is drawn inside the pane and takes its width from the terminal, so every pane carries a 1.75px `border` in `background`, the pane's own colour and so unseen, and focusing changes only the colour, never the terminal's size. `terminal_padding` is 12.25 by 10.25 rather than 14 by 12 so the text sits where it did with no border. A space's close button takes no width either, the tab's overlay copied into `mdj-spaces`, 9px in over the end of the description, which runs to 14px in. Both have their own hover, and so do the popup's close and the pane header's buttons, the `dim` grey at 15%, since `canvas` on dark is the `surface` role, white at 3% over the page, over a row in `background`, and could not be seen. 20% was tried on 2026-11-15 and read too strong. On light, `hover` and
`selected` equal `canvas`, so these copies use `chrome` for a highlight wherever the two match.
They are copies, so a Herdr update to the shipped mods does not reach them. The `mdj` layout itself is `layouts/mdj.json` here. Everything else under
`~/.config/herdr-app`, the shipped layouts, the clicks Herdr keeps in `layouts/.state`, the shipped mods, the guide, type files and state, is the
app's own and lives only on the machine.

## What is linked, and why the directories stay real

Every file here is linked file by file. `.config/herdr-app/themes/mdj-dark.json` and
`mdj-light.json`, `settings.json`, `keys.json`, `layouts/mdj.json`, and under `mods/` each mdj mod's `main.js` and
`mod.json`, with `mdj-popup/herdr-shim.sh` beside its own. Herdr keeps a layout's clicks, sizes and shown panels, in
`layouts/.state` rather than in the layout file, so the linked file is only written by an edit here. Which
layout the window shows is the machine's own, kept in Herdr's `shared.json`, so a new machine
shows `main` until `src/setup-herdr-app.sh` runs, which `setup.sh` does. It switches to `mdj` only
from `main` or from nothing chosen yet, opening the app in the background and quitting it again
when it was not running, and leaves any other layout with a note. By hand it is
`herdr-app do layout.switch '{"name":"mdj"}'` or cmd-ctrl-l.

`NO-FOLD` keeps `~/.config/herdr-app`, its `themes` and `mods` folders, and each mdj mod folder
real directories. The app rewrites its guide, type files, layouts and frame on every start,
writes its shipped themes `atom-one-dark` and `win98` beside these two and its shipped mods
beside ours, and writes a `gpui-kit.d.ts` and a `jsconfig.json` into every mod folder. A fold
would send all of that into this checkout, so those two files stay real on the machine and are
not tracked here.

`settings.json` survives the app's own writes. The zoom keys and the settings screen save it,
and the save goes through the link rather than replacing it, which was checked on 2026-11-09 by
zooming in and out and finding the link intact with the new contents in this checkout. The app
reorders keys when it writes, so a diff after using the settings screen can be only that.
`keys.json` is written by the app only on `app.reset`, which sets it aside as
`keys.json.reset-<time>`, so after the escape hatch the link has to be made again.

## The mods, and why the launch code is written three times

`cmd-shift-g`, `cmd-shift-e` and `cmd-shift-f`, VS Code's keys for source control, the explorer
and find in files, run `mod.open` on `mdj-git`, `mdj-files` and `mdj-find`. Each launcher starts one of the herdr
tools in `~/.config/herdr/tools` in a hidden `hc` terminal in the focused pane's folder, opens
it as a titled dialog with `mdj-popup` drawing the title bar, and closes itself. The dialog opens with
`frame: "none"` and its layout draws the frame, 10px corners padded 4, around one card at 6 holding the bar and the terminal, frame and card both `chrome` so the popup is one surface. The bar pads 10 on the left and 5 on the right, so its close button is 9px from the popup's top and right alike, and the title starts where the x's stroke ends, measured on 2026-11-09. The popup's
terminal runs the tool with no prompt, so the zsh hook below never sends it slots 16 to 20, and the
launcher sends the half's slots from `terminal-colors.zsh` itself before starting the tool. The popup
closes when the tool exits, and `mdj-popup`'s `close` ends the terminal however it went.

The tools call the herdr multiplexer's CLI. `herdr-shim.sh` stands in for it through
`HERDR_BIN_PATH` and answers each call with `hc` or `herdr-app`, typing into the calling pane
with `hc send`, opening a tab with `tab.new`, and queueing notifications that `mdj-popup` posts
as app toasts when the popup closes. The tools themselves are unchanged and still serve herdr.

The app refuses a module import that resolves outside the mod's own folder, and a linked
`launch.js` resolves into this checkout, so a shared launch module cannot be imported. The
launch code is therefore written out in each launcher's `main.js`, and a change to one is a
change to all three. A launcher does nothing unless it was opened as an overlay, because
`herdr-app check` runs `init` and would otherwise start the tool in a terminal nobody sees.

`cmd-b` and `cmd-/` run `mod.open` on `mdj-sidebar`, which folds the sidebar to its rail or opens it to the
width it had and closes itself, the same toggle as the brand bar's button. A key reaches a mod
only through `mod.open`, and `layout.toggle:sidebar`, on `cmd-shift-b`, hides the sidebar outright
rather than folding it. `cmd-shift-/` alone shows the keybindings, `app.help`, asked by Milos on 2026-11-28, where `cmd-/` used to show them too. The toggle is written out in `mdj-sidebar` and in `mdj-brand` for the
import reason above, so a change to one is a change to both.

`cmd-enter` runs `mod.open` on `mdj-split`, which splits the focused pane along its longer side and closes itself, so a wide pane splits side by side and each half then top and bottom, asked by Milos on 2026-11-28. Herdr's `pane.split` takes only `right` or `down`, so the mod turns the terminal's `cols` and `rows` into a shape, a cell taken as 0.6 by 1.2 em and scaled by the layout's `terminal_cell_width` and `terminal_line_height`. A mod pane has no terminal and splits right. `cmd-d` and `cmd-shift-d` still force a direction. Rex has no such split, so the key is Herdr's alone.

`cmd-w` closes the focused pane, which closes its tab when it was the last one, `cmd-alt-w`
closes the tab, `cmd-ctrl-w` closes the space, asking first, and `cmd-shift-w` closes the window.
`cmd-shift-n` makes a new space and `cmd-n` is unbound, since Herdr has one window, and both
match Rex, where `cmd-n` is a new window. Closing the shown tab goes back to the tab shown before it, as a browser does,
rather than to the neighbour Herdr picks. `mdj-tabs` keeps each space's tabs in the order they
were shown and selects the newest one left when the newest is gone, so it catches a close by any
route, a key, a button, the menu or a program exiting. The order lives in the mod and is lost on
a reload of it.

Rex's keys in `dotfiles/rex/.config/rex/init.lua` are the reference, with Herdr's spaces as Rex's
sessions, and these follow them, so a key changes there first, and `dotfiles/rex/AGENTS.md` lists the few
that differ because only one app has the feature.

There is no prefix key. Every key is one chord, and the modifier says the level. The set is kept
to one key per action, for splitting, new tabs and spaces, moving between panes, tabs and spaces,
zoom and closing, and Rex carries the same. `cmd-shift` acts on panes, hjkl moving between them,
and the brackets step through a list, `cmd-shift-[` and `]` for tabs and `cmd-alt-[` and `]` for
spaces. `cmd-d` and `cmd-shift-d` split right and down, `cmd-enter` along the longer side, and
`cmd-shift-enter` zooms. `ctrl-alt-j` and `ctrl-alt-k` show the next and previous agent,
which a pane program then never sees. None of these is Hyper's four modifiers or META's three.
`cmd-shift-l` was Herdr's layout switch, which is on `cmd-ctrl-l`. `cmd-alt-h`, Hide Others, is unbound, which takes it off the menu bar too, since the app's menus show whatever `keys.json` binds, and Herdr never adds a default back to a keys file that has been edited. So a key left out of the file is gone, which is how the second keys, `ctrl-tab`, the arrow copies of the pane keys, moving a tab and swapping a pane, were removed on 2026-12-04.

`cmd-0` runs `mod.open` on `mdj-zoom`, which puts the zoom back to the `ZOOM` written at the top of
its `main.js`, 1.14 today, rather than to Herdr's 1.0. Any value works, 1.14 as well as 1.2, since
Herdr applies `settings.json` live and takes any zoom there. A mod's `fs` writes only under
`~/.config/herdr-app` and this file is a link into the dotfiles, so the mod runs `sed` on the link's
target through `hc run` and then `touch -h` on the link. The zoom keys save into `settings.json`,
so the zoom there is only where the keys last left it, and `ZOOM` is the one that is meant. To
change the default, change `ZOOM`, and the next `cmd-0` writes it into `settings.json` too.

The stow step adds this package wherever the `herdr-app` piece is on, off by default. The app itself is
installed by hand, nothing in this repository installs it since 2026-12-07. The git, files
and find popups run the tools in the herdr package, so the piece turns `herdr` on with it, through `NEEDS`
in `src/machine.sh`. `src/setup-herdr-app.sh` then switches the app to `mdj`, as said above.

`settings.json` picks the pair with `"theme": { "light": "mdj-light", "dark": "mdj-dark" }`.
The files are named for the half they fill rather than for a palette, so that line never
changes, which is the same reason Ghostty's are named this way.

## The generated files carry no banner

`theme-emit` writes both files from `theme-map`. Never edit the JSON. Change the palette or the
map and run `./src/check-theme.sh`.

Herdr reads a theme with a strict schema, and an unknown field makes it reject the whole layout
with `layout.error`. That was found on 2026-11-08 when a `_generated` field was tried. JSON has no
comment, so the files cannot say they are generated. `src/check-theme.sh` knows they are because
the emitter lists them, and it exempts a `.json` file from the banner rule for that reason.

## What a program in a pane is told

The theme colours what the app draws and what a pane answers for its page and ink. Herdr's core,
from herdr-app 0.1.11 with core 0.1.16, answers a page query from the theme for the half the app
is on and sends a `?997` light and dark report to every pane the moment the half changes,
measured on 0.1.16 with core 0.1.21 on 2026-11-15, the new page answered in the same second as
the report. Claude Code with `theme = auto` and Neovim both ask on that report, so they follow a
switch while they run, waking the machine among them. Two things the theme does not carry. It
holds exactly sixteen slots, so slot 17, fzf's footer grey, is the core's xterm navy.
And a query for one of the sixteen answers the core's defaults, a pale blue for slot 4, while the
pane draws the theme's, which is Herdr's issue 827 and costs nothing a program here reads.

`terminal-colors.zsh`, generated by the same emitter from the same map, holds slots 16 to 20 for
each half as escape sequences, the five Ghostty's theme sets above sixteen.
`dotfiles/zsh/.zshrc.custom` sources it in a Herdr app pane, where `__CFBundleIdentifier` is
`dev.herdr.app`, and sends the half macOS is on at every prompt. Never set the
page, ink, cursor or sixteen from the pane. A colour a pane sets stays set, so the pane then
answers the half of its last prompt, and a Claude Code told of a switch asks and keeps the old
half, the stale theme seen after every wake until 2026-11-15. Each half's sequence opens by
handing those back to Herdr, OSC 110, 111, 112 and 104, which frees a pane an older version of
the file set. Quitting the app keeps every shell and Claude Code running and gives each pane a
fresh terminal with the core's defaults, so the slots have to be sent again after it, which is why
the hook sends at every prompt rather than on a change. A program running across the restart, an lf or a lazygit
left open, shows the core's colours until it is started again from a prompt. The Claude status
line uses none of these slots, it draws its grey as faint text. `decisions/herdr-app-colors.md` has the
measurements and what was turned down.

To check a pane, ask it. `printf '\e]11;?\e\\'` from a script reading the reply off the tty
should answer the `background` role of the half macOS is on, which `./src/check-theme.sh --show` prints,
and go on answering it across a switch with nothing typed in the pane.

## Reloading

Herdr watches its folder and applies a theme change within a second. A change through the link
is a change to the target, so the window follows a regenerated file. If it does not, run
`touch -h` on the link. After any change, check that `~/.config/herdr-app/layout.error` is absent.
`herdr-app shot file.png` captures the window to confirm it by eye.

Keys and settings apply the same way, and a rejected file leaves the old one running with the
reason in `keys.error` or `settings.error`, so `herdr-app status` must show no errors after an
edit. A mod does not reload when the file behind its link is saved, since the app watches the link, so run `touch -h` on the mod's `main.js` link after an edit, as with a theme. A change to one is done only when
`herdr-app check ~/.config/herdr-app/mods/<name>` passes for it.
