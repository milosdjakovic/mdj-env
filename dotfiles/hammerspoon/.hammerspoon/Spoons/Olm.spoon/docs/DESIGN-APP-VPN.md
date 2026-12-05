# VPN in Olm.app

Step 7.3 of `docs/PLAN-STANDALONE.md`: `plugins/vpn` ported into Olm.app as a core plugin. Claude
took it up on 2026-12-05 after 7.1. Milos skipped Tmux sessions on purpose, so VPN is the next
plugin of stage 7. The number 7.3 keeps the plugin's place in the stage's list.

Today the list is Hammerspoon's, hosted in the app's launcher over the bridge. After the flip the
list, its typed words and the CLI runs belong to the app. Hammerspoon's side stays as it is for a
machine without Olm.app.

## What it keeps from the Lua plugin

Nothing is dropped, following the plan's rule that no flip loses a feature.

**The list:**
- With an empty field, an action row leads.
  - While the tunnel is up or coming up, it is Disconnect from the place it exits, or a bare
    Disconnect when the place is not known.
  - Otherwise it is Connect to the place a connect would go, or a bare Connect when nothing names
    one.
  - Its subtitle is the state and the backend, Connected (Mullvad), or that the backend is not
    responding.
- Then every location of the active backend, most recently chosen first, each with its flag and
  the backend's own subtitle. A location is found by its label and by the codes the backend
  declares as its terms.
- While the locations are being read, a waiting row stands under the action row. A listing that
  breaks the location contract is refused whole and a row says so, the console naming the entry.
- Without the backend's CLI, the list is one inert row naming what is missing and the app that
  provides it.

**Choosing:**
- The action row connects to the target it names, or disconnects.
- A location lifts itself to the front of the order, is remembered as this backend's target, and
  is connected to.

**Where a connect goes**, three rungs in order:
1. The backend's own published selection, Mullvad's `relay get`.
2. The place this tool last connected to on this backend.
3. The first place of the order the loaded locations hold.

**Provider**, a verb of the actions pane with choices:
- Each backend is listed as In use, Installed or Not installed, and one not installed is inert.
- Switching starts a new generation, so an answer from the backend left behind is never written
  under the new one.
- The choice is remembered by the provider's file stem. A fallback is never written back.

**The launcher:** the typed words `v` and `vpn`, and the launcher row, open the list.

**The backends:**
- **Mullvad:** `status -j` read as JSON, `relay get` for the selection, `relay list` for the
  locations, and a connect that first sets the location.
- **IVPN:** `status` read for its state word and the unlabelled gateway line, `servers` for the
  WireGuard locations, and `connect -l`, `-cc` or `-last`. The failure sentences its CLI prints
  with a zero exit are read as failures.

## Where the state lives

The Lua plugin keeps three things in `hs.settings`, which Olm.app must not read, the rule set on
2026-11-10. Each moves into `~/.olm/data/vpn/`, read and written by both sides, as the emoji memory
and the input sources order moved:
- **The order of places:** `recency.json`, through `needs.lib.recency`'s `file = true`, the shared
  lib's own move.
- **The provider choice and the last target per backend:** `state.json`, a map holding `provider`,
  a file stem, and `targets`, keyed by file stem, each `{ countryCode, cityCode, label }`.
  - It is read again when the file's time, size or inode moves, the emoji memory's rule.
  - The settings fill a missing file once and are left in place, so the way back loses nothing.
  - A file that will not read is moved aside under a stamped name, never written over.

## Running the CLIs

The app runs each CLI with arguments, never a shell, off the main thread, with a time limit of five
seconds, the Lua's `FETCH_TIMEOUT`. The output is read as it streams, as `DPDisplays.run` does.
The paths are Homebrew's and the system's, found where Hammerspoon's resolver finds them. Mullvad's
CLI is in `/usr/local/bin` on this Mac.

A blocking `hs.execute` the Lua still has, in `status()` and `selectedLocation()` after a connect,
is not carried. The app reads both asynchronously.

## One side at a time

The list has no background watch. Each connect or disconnect reads the status again, and an open
reads all three answers. So only the list and its words move. Nothing has to stand aside, and the
flip is `serves` alone, as Text Case's was.

## Build order

1. **7.3a, the pure half.**
   - Move the parsers of both backends, the rows, the action row, the provider choices, the
     target's rungs and label, and the location check into `plugins/vpn/model.lua`, which
     `init.lua` and the providers call.
   - `test/vpn-record.lua` records it into `test/fixtures/vpn/model.json`, which the dry gate
     replays and `app/Plugins/Vpn/Model.swift` passes under `olm-fixtures`.
   - The fixture's text is shaped like each CLI's output, with invented hosts and no address.
2. **7.3b, the state in files.** `recency.json` and `state.json` under `~/.olm/data/vpn`, filled
   once from the settings.
3. **7.3c, the list in the app.**
   - `Vpn.swift` under `olm://vpn`: the rows, the choices, Provider, and the CLIs run with
     arguments.
   - The status and the locations land through `rowsLanded`, so the list shows the waiting row
     and then the places.
   - It is driven in `olm-fixtures` over a stand-in CLI.
4. **7.3d, the flip.** `vpn` joins `serves` and the app's natives. Then Milos's trial: connect to a
   place, disconnect, and switch the provider.

## As built

**7.3a, 2026-12-05.**
- `plugins/vpn/model.lua` holds the pure half. `init.lua`, `contract.lua` and both providers call it,
  so no rule is written twice. The providers keep the runs and the async plumbing, and `init.lua`
  keeps the state and the generation.
- Mullvad's connect is a list of argument lists run in order, each only once the one before it
  succeeded, which is how the app will run it too.
- The recency rung is handed the loaded places' ids newest first, the order the shared recency
  service ranks them in, so the model reads no store.
- `test/vpn-calls.lua` is the one place a case calls the model, shared by the recorder and the
  replay. `olm-fixtures`' `runVpn` is its Swift twin and turns each answer back into the Lua's shape.
- The Swift port reads on bytes with Lua's classes. Each pattern is ported to the match Lua's
  backtracking gives, including the Location line whose spaces cross a line break.

**7.3b, 2026-12-05.**
- `plugins/vpn/state.lua` keeps `state.json`, on the emoji memory's rules: read again when the
  file moved, filled once from the two settings, a bad file moved aside, and the settings used where
  no storage is handed in.
- The file's shape is the model's, `stateFrom`, `seedState`, `stateEmpty`, `storedTarget`,
  `rememberTarget` and `withProvider`, 30 more cases in the fixture that `VPModel` passes.
  - Each target keeps only its three text fields, so a file written by either side reads the same
    on the other.
  - Lua writes an empty targets table as `[]`, so the app reads an empty array as an empty object.
- The order is `needs.lib.recency`'s `file = true`, and the manifest declares `storage`.
- On this Mac both settings and the order were empty, so the first load wrote no file. The seed and
  the move aside are pinned by `test/cases/vpn-state.lua`.

**7.3c, 2026-12-05.**
- `app/Plugins/Vpn/Vpn.swift` is the list, under `olm://vpn` and nothing a person presses until the
  flip. Every row is `VPModel.rows`. A row the Lua draws disabled is dimmed rather than inert, so its
  actions pane still opens and Provider stays reachable from the missing tool row, as in the Lua.
- An open reads the status, the selection and the places at once. The rows answer at once from what
  the last read left, the waiting row standing while there are no places, and again through
  `rowsLanded` once all three landed. An answer that ran past its limit leaves what the last read
  left, the Lua's landedGate. The target is worked out once all three are in, so the recency rung
  ranks the places just read.
- `Cli.swift` runs each CLI with arguments, never a shell, both streams read as they come, stopped
  after five seconds. IVPN's failure sentences printed with a zero exit are failures. A connect or
  a disconnect runs off the list and reads the status again after, the engine's refresh.
- `Store.swift` is `state.json`'s twin of `state.lua`, read again when the file moved, written
  atomically, a bad file moved aside. The app never seeds the file, since only the Lua side may read
  the old settings, which it already did on its first load after 7.3b.
- The order is the shared `RecencyFile` over `~/.olm/data/vpn/recency.json`.
- `olm-fixtures`' `runVpnList`, 56 checks over stand-in `mullvad` and `ivpn` scripts that print each
  CLI's text and write down every run: the missing tool row, the waiting row and the landed places,
  each rung of the target, a connect writing the location first, Disconnect, Provider and its
  generation, IVPN's gateway names and its zero exit failure, a fresh list opening on the stored
  provider, the shared file both ways, the time limit and an output past a pipe's size.

**7.3d, 2026-12-05.**
- `vpn` joined `migration.toml`'s `serves` and the app's natives, so the VPN key, its launcher row and
  the typed words `v` and `vpn` open the app's list. Nothing of Hammerspoon's has to stand aside, as
  the list keeps no watch. Taking it out of `serves` and restarting the app is the way back.
- After the reload Hammerspoon's console says the VPN key opens Olm.app.
- Tried by Claude the same day, at Milos's word, over the real Mullvad CLI. The list opened on
  Connect to Chicago, IL, USA and the places. Typing gothenburg and Return connected there, and the
  files took the place. Reopened, it read Disconnect from Gothenburg, Sweden with Gothenburg leading.
  Provider listed Mullvad and IVPN, IVPN dimmed. Return on Disconnect took the tunnel down and the
  list then read Connect to Gothenburg, Sweden. `vpn ` in the launcher handed over to the same list.
  Hammerspoon's own list never read a place meanwhile, and its store read the app's files as the
  app wrote them. Mullvad's selection and the files were put back afterwards.
- The trial found the actions pane drawing Mullvad with the play icon, since the app's stage drew a
  choice's own icon only and the Lua pane's marks, the filled ring on the choice in force and the
  empty one on a choice with no picture, came only with a choice the bridge stamped. OlmKit's
  `Choice.marked` holds the Lua rule now and the stage draws it, so every list of the app's own marks
  its choices the Lua way.
