# Menu Search in Olm.app, a streamed read

Menu Search is the port of `plugins/menusearch` into Olm.app as a core plugin, the way Keep Awake
moved in step 4.4 of `docs/PLAN-STANDALONE.md`. Asked by Milos on 2026-11-29, after a cold `m ` over
Safari sat on its reading row while Hammerspoon's `getMenuItems` walked the whole menu tree before
answering a single item. The aim is the first rows on screen in a few tens of milliseconds, cold or
warm, with nothing a person sees moving under them as the rest arrives.

## What it keeps from the Lua plugin

Nothing is dropped, the plan's rule that no flip loses a feature.

- Hyper and E opens it over the app in front, and `m ` and `menu ` hand the launcher over to it.
- A row is a leaf menu item, its title the item's own, its subtitle the parent trail joined by
  ` ▸ ` and then the shortcut, its search the title with every parent as a keyword.
- A row's key is its path and shortcut joined by the unit separator and the count of that pair so
  far, `#1`, `#2`, the Lua plugin's `keyedList`, so two windows sharing a title are two rows.
- Each app keeps a saved copy of its items, shown at once on the next open, and the items a person
  ran, most recent first and at most fifty, lead the list on an open, `lib/recency.lua`'s order.
- A fresh read on every open is compared with what is on screen. An item still there takes what
  changed, an item gone is dimmed in place, a new item is added at the end, so nothing moves.
- Choosing an item runs it in the app the list was opened over, never the app in front later.

## The streamed read

The read is Olm.app's own, through the accessibility API on a background thread, never
`getMenuItems`'s whole tree in one answer.

1. The app is the one that owns the menu bar as the list opens,
   `NSWorkspace.menuBarOwningApplication`. Olm.app's panels never take focus, so that is the app
   beneath the list, and Olm.app itself is refused.
2. The menu bar is read once, its top level menus in order, the Apple menu left out since it is
   the system's and not the app's.
3. The menus are read breadth first. Every top level menu's own items come before any submenu's,
   so File, Edit and View land before Open Recent, History or Bookmarks, which are the slow ones.
4. Each menu's items are fetched with one request per item, title, children, shortcut character
   and modifiers together, `AXUIElementCopyMultipleAttributeValues`, not four.
5. Every request has a quarter second timeout on the app's element, so a busy app costs its own
   read and never the list. A whole read is bounded at five seconds, the Lua plugin's own.
6. The items of each menu go to the list as soon as that menu is read, through the stage's
   pending loop, `RowsAnswer.pending` and `rowsLanded`, so the list draws them at once and keeps
   the highlight where it is.

A separator, a nameless item and a submenu are not rows, the Lua plugin's rule. The enabled state
is never read, since it is only honest while the app owns the menu bar and flips constantly.

## Cold, warm and the refresh

- **Cold**, no saved copy. The list says it is reading the menus until the first menu lands, then
  shows items in the order they were read, each menu's added at the end.
- **Warm**, a saved copy. Its rows show at once in the recency order. The fresh read streams
  beside them. A new item is added at the end as its menu lands, and an item still there takes a
  changed shortcut in place. Only once the read has finished is an item it did not find dimmed,
  since before that it may only not have been read yet. The finished read is saved.
- A read that ends with no items at all saves nothing, so a failed read never leaves a blank copy.

## Where it keeps its state

- The saved copies in `~/.olm/cache/menusearch-app/<bundle id>.json`, the bundle id percent encoded
  as the Lua plugin encodes it, apart from the Lua plugin's own cache so neither reads the other's.
- The recency of each app in `~/.olm/state/menusearch/<bundle id>.json`.
- A copy for an app that is no longer installed, or not opened in sixty days, is removed once per
  launch of the app, after the first open, the Lua plugin's sweep.

## Running an item

Return hides the list and then presses the item through the accessibility API, `AXPress`. An item
read in this open is pressed by the element the read holds. An item from the saved copy alone is
found again by walking its path in the menu bar, title by title, and pressed. An item that no
longer exists, or is disabled, does nothing, as a click on a dimmed menu item does.

## Spelling a shortcut

A shortcut is spelled through `lib/kbd.lua`, never by glyphs written in Swift. The bridge shares
the vocabulary as `kbd.json`, the modifiers in the menu bar's order with their glyphs, every named
key and every shifted key, from `kbd.vocabulary()`, and the plugin spells a shortcut from that as
`kbd.text(kbd.binding(char, mods))` does, so both sides read alike. Without the share an item shows
no shortcut, the Lua plugin's answer without its `kbd`.

## The flip

`menuSearch` joins `serves` in `config/plugins.lua`, which gives the app Hyper and E, the hand over
of `m ` and `menu ` through `typed.handOvers`, and the list's bar and keys share. Taking it out is
the way back, the Lua plugin then serving again with its own cache.
