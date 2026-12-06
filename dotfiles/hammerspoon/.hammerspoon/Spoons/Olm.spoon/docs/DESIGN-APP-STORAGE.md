# What Olm keeps on this Mac, and where a person sees it

Asked by Milos on 2026-12-06: nothing Olm writes may be left where a person cannot see it, each
plugin's settings must say how it stores what it keeps, and there must be one place to remove all
of it.

## The declaration

Each core plugin declares what it keeps, once, beside itself, as `public static let stored:
[Stored]`. `Stored` in `app/Sources/OlmKit/Stored.swift` holds a title, one sentence saying what it
holds, where it is, and whether Olm for Hammerspoon reads and writes it too. A place is a folder or
a file under `~/.olm`, or the items of one service in the login keychain. What Olm.app keeps for
itself rather than for one plugin is `Stored.olm`. The composition root, `app/Sources/Olm/main.swift`,
joins them and hands the list to Olm Settings, which names no plugin.

These are the technical notes the plugin settings show. Its page says the same thing the Data page
says, from the same declaration, so nothing is written twice.

## Where it is shown

- **A plugin's page** in Olm Settings gets a card, Stored on this Mac, when the plugin declares
  anything. Each row has what the item holds, where it is, how much it holds now, Show in Finder for
  a file or a folder, and Remove, which asks in the system's dialog first. A plugin that keeps
  something gets a page for that reason alone.
- **The Data page**, after Permissions, lists every item grouped by plugin, Olm's own first. Under
  them, Not declared by Olm.app lists every entry of `~/.olm/data`, `~/.olm/state`, `~/.olm/cache`
  and `~/.olm/log` that no declaration covers. Those are usually Olm for Hammerspoon's, an installed
  plugin's, setup's or a build's. This card exists so that a declaration that is missing or out of date
  still leaves nothing unseen. `~/.olm/run` is left out, since it holds only what a running Olm
  makes for itself.
- **Remove All Olm Data**, at the foot of the Data page, asks in the system's dialog. Its Remove
  All button lights only once the fixed phrase `remove olm data` is typed, the way GitHub asks
  for a repository's name. A checkbox, off at first, adds what Olm for Hammerspoon also uses and
  what nothing declares. Your configuration in `~/.config/olm` is never removed. macOS gives an app no
  hook when it is moved to the Trash, so this is the way to leave nothing behind.

## The Wi-Fi passwords

The one keychain item kind. On macOS 27 only macOS itself can join with the password it saved, so a
password typed into Olm's Wi-Fi dialog is kept once its join lands, as a generic password in the
login keychain:
- service `Olm Wi-Fi`, account the network's name, label `Olm Wi-Fi: name`;
- the comment says Olm saved it.

The next join of that network uses it and asks nothing. A kept password that is refused asks again,
and the new one replaces it. A typed password that is refused is never kept. Forget Password in the
actions pane removes one network's, behind a confirm that leads with Cancel. The app that adds an
item is the one macOS lets read it without asking, and Olm.app is signed with a key of its own on
this Mac, so a rebuild keeps that.

## Checks

`runStored` in `olm-fixtures` holds it offline:
- every plugin source that declares storage is in the list;
- each item has an id of its own;
- everything lies under `~/.olm`;
- removing one item never removes another's;
- the items shared with Olm for Hammerspoon are the ones listed;
- what nothing declares is found, and an item says how much it holds and nothing once removed.

The check that no item holds another found that Olm's logs folder held menu search's timings file,
so that file is now part of Logs. `runWifiList` holds the passwords: kept on a join, used, replaced,
never kept when refused, and forgotten.
