# Key conflicts in Olm.app, shown and never silent

Asked by Milos on 2026-12-10 during the hands-on pass, after Hyper and W said "Olm has no plugin
called browsertabs". This note says how a key is offered, how a clash is decided and how it is
shown. It is to be built after 9.2e, before the move to Olm's own repository, 9.4.

## The rules

1. **A plugin's keys are proposals.** A plugin, core or external, proposes keys in its declaration.
   Olm binds a proposal only while the plugin is installed and switched on, so a key never points
   at a plugin that is not there. A plugin switched off or missing takes its keys with it, with
   nothing said on a press.
2. **A key the person set wins.** A person's own chord, from `keymap.toml` or Olm Settings, keeps
   the key, as the keymap does today.
3. **The proposal it displaces is never hidden.** That proposal stays listed on its plugin's
   Shortcuts card, in red, with a red background in the same row style. It says which action
   already uses the chord, "Already used by Window, Left Half". It is unbound until the person
   changes it.
4. **Two proposals on one chord bind neither.** When neither is the person's, both are unbound. Both
   rows show in red the same way, each naming the other, until the person moves or frees one of
   them.
5. **Never colour alone.** A row in conflict also carries a mark of shape,
   `exclamationmark.triangle` before its chord. The word for what happened, "Already used by" or
   "In conflict with", stands in its subtitle, so a person who cannot tell red from the rest reads
   it all the same.
6. **Olm Settings says there is a conflict before you look for it.** The plugin's row in the
   Plugins list, and the Keys page, carry the same mark and a count. The settings window's first
   page lists every conflict with a way to its row.

## What changes from today

The keymap rule of `lib/keymap.lua` and `AppKeymap` already lets a person's chord win a default's
slot, but it drops the default with a routine log line only. The keymap's collision check refuses
two defaults on one slot at load, keeping the first. Both become data the build answers, a list of
conflicts beside the rows: what proposed the chord, what holds it, and whether either is bound.
Olm Settings draws that list. The binder binds only rows with no unresolved conflict.

Colour comes from the look, so red is a role, not a hex. The UI kit has no red role today, so
adding it is a change to the eight roles and goes through Milos first.

## Built, 2026-12-10

`app/Sources/OlmKeys/KeyConflicts.swift` finds the conflicts over two builds of the same keymap, the
proposals alone and the person's keys laid over them, and `AppKeymap.build` answers them as
`conflicts`, its bound rows holding no proposal in a clash. `KeymapBuild` and `lib/keymap.lua` are
unchanged, so Hammerspoon keeps its rule. A plugin switched off, in Olm Settings or by `plugins.toml`,
proposes nothing, and a person's key naming it waits with a routine line. The red is macOS's own,
`Color.red`, Milos's answer of 2026-12-10, so the eight roles stay eight. The parts are in
`app/Sources/OlmSettings/Components.swift`, rule 26 of `docs/DESIGN-APP-SETTINGS.md`. An app
toggler proposal is counted and listed on the first page, but not yet drawn on the Applications
page.

Tried live on 2026-12-10: the card, the sidebar mark, the gear and the row's words as above. Remove
saves the action as none, and from then its proposal is not laid out at all, `AppKeymap.build`
leaving out the defaults of every action saved as none, since `savedKeys` drops only the file's
chords, so the conflict ends with it.
