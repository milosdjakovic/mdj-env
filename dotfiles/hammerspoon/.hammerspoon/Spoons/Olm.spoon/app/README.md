# Olm

Olm is a keyboard-driven launcher and set of list tools for macOS: an app launcher, file search,
menu search, clipboard history, emoji and symbols, browser tabs, a colour picker, input sources, VPN,
window placement and more, each a list you open with a key, filter as you type and act on without
the mouse. It is a native app, Olm.app, with Swift plugins that run sandboxed beside it.

## Leader keys, and kanata

Most of Olm is reached through three held keys, its leaders: Hyper on Caps Lock, Meta on Right
Option and Super on Right Command. Olm needs nothing else for them. It remaps a leader's key to a
spare function key with macOS's own key remapping, Caps Lock to F18 and so on, and reads it through
an event tap. Only a leader some key is bound on is remapped, so an unused one types as itself.

That has one limit worth knowing. While a password field has focus, or a terminal has Secure
Keyboard Entry on, macOS turns on secure input, and secure input hides every key from every event
tap. A held leader then does nothing, and Olm says so on a toast naming the app that holds secure
input, rather than leaving the key silently dead.

[kanata](https://github.com/jtroo/kanata) is the more powerful alternative. It remaps the keyboard
below every app, through Karabiner's virtual keyboard driver, so a held Caps Lock arrives as the four
real modifiers, Shift, Control, Option and Command, and Right Option as three of them. Olm answers
those as plain modifier combinations too, so the keys keep working where secure input is on, and
kanata adds tap and hold, layers and anything else its config can say. The cost is a system
driver, two root daemons and macOS's Input Monitoring grants. Olm listens on both forms of every
leader, the function key and the modifiers, so it works with kanata and without it, unchanged.

## How Olm came to be

Olm did not start as an app. It grew through 2026 inside my private dotfiles repository, mdj-env,
as part of my Hammerspoon config, and only at the end became a program of its own.

**Hammerspoon first.** It started with [Hammerspoon](https://www.hammerspoon.org)
([GitHub](https://github.com/Hammerspoon/hammerspoon)), the macOS automation tool that runs Lua
against the system's own APIs. In July 2026 my clipboard manager, VPN switcher and menu search were
small Hammerspoon scripts showing their rows in Hammerspoon's built-in chooser, `hs.chooser`. Olm
owes Hammerspoon everything: without its windows, hotkeys, event taps and canvas, none of what
follows would have been possible to try, change and throw away in an afternoon. Thank you to
everyone who builds and maintains it.

**Then a chooser of its own.** `hs.chooser` draws a fixed list, so I tried a web view picker behind
a provider seam, dropped it, and drew the chooser myself on `hs.canvas` instead: the command
palette on Hyper+Space, the clipboard with its preview beside the list, cheat sheets, the emoji
and colour pickers, all on one shared canvas.

**Then Olm.** On 2026-08-05 those scripts became one Hammerspoon spoon, Olm.spoon, with a core and
plugins. The core owns the chooser, storage, recency, keys and the launcher. Every tool, clipboard,
file search, emoji and the rest, is a plugin, a self contained folder whose manifest says what it
needs and offers. The canvas chooser grew a preview pane, an actions pane, an info pane and a
bottom bar, and held-key leaders gave every list its own keys.

**Then a native chooser.** In October 2026 Olm compiled a small Swift library itself and loaded it
into Hammerspoon, so the same Lua engine drew through a native glass panel, the swift chooser. The
canvas chooser stayed as the fallback, a layout clone of it.

**Then the app, at first leaning on Hammerspoon.** On 2026-11-07 Olm.app began as a shell that
answered one `olm://` URL. Piece by piece it took over the lists: first file search, then every list
the chooser showed. For most of that time Hammerspoon ran in the background, and the two talked
over a bridge, a Unix socket at `~/.olm/run/bridge.sock`. Hammerspoon still owned the keys, the
launcher's catalog and the config, and handed the app what it needed. Each move came behind a
switch, with a shadow comparing the app's answer to Hammerspoon's until they agreed. The Lua
behaviour was recorded into fixtures, and the Swift ports are held to them.

**Then Olm alone.** By December 2026 the app had its own config in `~/.config/olm`, its own
settings window, its own catalog, keys and held keys, and Swift plugins run sandboxed. The bridge
was retired, and Olm.app runs with no Hammerspoon at all. The Hammerspoon spoon still lives on in
mdj-env as a product of its own.

## Why one commit

All of this happened in mdj-env, which holds the config of my own machines and stays private, so
its history cannot come along. This repository starts from one commit, the app as it stood when it
no longer needed Hammerspoon, and the story above is the history that commit leaves out.
