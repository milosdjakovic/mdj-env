# Display Profiles in Olm.app

Step 7.1 of `docs/PLAN-STANDALONE.md`, the first plugin of stage 7: `plugins/displayprofiles` ported
into Olm.app as a core plugin. Claude took it up on 2026-12-05 after 6.11, when Milos said to do what
comes next.

Today the plugin works like this:
- The app's launcher shows its row from the catalog Hammerspoon shares.
- Choosing the row opens Hammerspoon's list over the bridge.
- Hammerspoon's engine watches the screens and applies the matching arrangement.

After the flip the list and the watch belong to the app. Hammerspoon's side stays as it is for a
machine without Olm.app. Display profiles comes first in stage 7 because it has to run in the
background all day, and it proves that path.

## What it keeps from the Lua plugin

Nothing is dropped, following the plan's rule that no flip loses a feature.

**The automatic apply:**
- The screens are watched. A burst of changes settles for `settleDelay` seconds, which is 1.5 unless
  Olm Settings saved another value.
- The first profile matching the attached displays is then applied. A profile matches when it
  names exactly as many screens as are attached and every id it names is attached, persistent or
  serial.
- The apply is skipped when that profile was the last one applied, so the arrangement's own screen
  events cannot loop.
- When no profile matches, the console names the attached ids, so a person can see what to capture.

**The list:**
- It shows every profile: the curated ones from this machine's displays file, read only, and the
  captured ones from the store.
- The profile in force is marked chosen, and each row's subtitle counts its displays.
- When nothing matches, a pinned Capture row leads the list.
- Return on the matching profile reapplies it. On any other profile it runs nothing and says why,
  so no command ever names monitors that are not attached.

**The actions pane:**
- **Displays:** lists a profile's monitors with resolution, id, refresh rate and origin, the main
  display marked.
- **Rename and Delete:** apply to captured profiles only. Delete asks first.

**The name fields:** Capture and Rename take a name in the field. They show no row until a name is
typed, and a name already used gives an inert row.

**The store:** captured profiles are kept per host. Names are unique across curated and captured
profiles, and a write takes effect at once with no reload.

## One applier at a time

If both sides watched the screens, every dock would apply the arrangement twice, and each side's
loop guard would see the other side's apply as a new change. So exactly one side applies: the side
that serves `displayProfiles`, by the same rule the clipboard follows (`docs/DESIGN-APP-CLIPBOARD.md`).

- **`displayProfiles` in `serves`, with the app running:**
  - The app watches and applies.
  - Hammerspoon's engine keeps its watcher but skips each reconcile while the root word `appServes`
    says the app serves the tool. Quitting the app hands the next screen change back to
    Hammerspoon with no reload.
- **Anything else:** Hammerspoon applies exactly as today. Before the flip the app reads in shadow
  only and applies nothing.
- **Hammerspoon alone, with no Olm.app:** works as before, since nothing on its side changes until
  `serves` names the tool.

## Native reads, displayplacer for the apply

The plan prefers a native API wherever one exists. For this plugin that holds for reading and not
for applying.

**Reading the attached displays:** Core Graphics answers this.
- `CGGetOnlineDisplayList` gives the displays.
- `CGDisplayCreateUUIDFromDisplayID` gives the persistent id.
- `CGDisplaySerialNumber` gives the serial id, written as `s` and the number.

So matching runs no program at all. Whether these are byte for byte the ids `displayplacer list`
prints is measured in shadow before anything relies on them (7.1b).

**Applying an arrangement:** stays with `displayplacer`, declared as it is now and run off the main
thread with a ten second timeout.
- The app runs the binary with the profile's quoted specs as its arguments, never a shell, so a
  command in a data file can only ever be displayplacer arguments.
- The Lua runs the whole command through a login shell. The Lua keeps that, and the app's argument
  split is `args` in the pure half, recorded from the Lua so both read a command the same way.

**Rejected, on 2026-12-05:** applying through Core Graphics' display configuration. Origin and mode
are public API. Rotation, enabling and disabling a display, and some of what displayplacer's mode
matching does are not public, so a native apply would either lose features a profile can name or
carry private API in the app. Either one breaks a rule.

**Capturing:** reads the last line of `displayplacer list`, as the Lua does.

## Where the data lives

- **Curated profiles:** `~/.config/olm/machine/displays.toml`, written by
  `src/setup-hammerspoon-apps.sh` from `machines/<name>/hammerspoon-displays.toml`. The app reads
  it through OlmConfig, as it reads the other files there.
- **Captured profiles:** `~/.config/olm/displayProfiles.json`, keyed by `LocalHostName`, tracked in
  the `dotfiles/olm` package and linked by stow.
  - The app reads and writes the same file with the same shape, so both sides list the same
    profiles and a flip back loses nothing.
  - Both sides write to the file the link names, so a write never replaces the link.
  - Until 2026-12-05 the file's home was `~/.hammerspoon/config`, which the app would have had to
    reach into. Milos said to move it now. The root's `storePath` names Olm's config folder, which
    `lib/config.lua` hands it as `policy.config.dir`, and the package ships the file as `{}`.
  - No profile had been captured anywhere, so nothing moved with it.

## Build order

1. **7.1a, the pure half.**
   - Move the matching, the command and list parsing, the argument split, the rows of every level
     and the name check into `plugins/displayprofiles/model.lua`. The engine, the store and the
     list call it.
   - `test/displayprofiles-record.lua` records it into `test/fixtures/displayprofiles/model.json`.
     The dry gate replays it, and `app/Plugins/DisplayProfiles/Model.swift` passes it under
     `olm-fixtures`.

   **As built, 2026-12-05.**
   - `plugins/displayprofiles/model.lua` holds the reads, the match, `args`, the name check and the
     rows of the four levels. `engine.lua` and `chooser.lua` call it and keep the watch, the apply
     and the levels.
   - `args` refuses any command a shell would read as more than one displayplacer run, so the app
     never runs a command the Lua would run differently.
   - 112 cases, recorded through `test/displayprofiles-calls.lua`, which the recorder and the Lua
     replay share. `olm-fixtures`' `runDisplayProfiles` is its twin.
   - `DPModel` works on bytes and compares and sorts names by bytes, as Lua does.
   - The fixture's ids are invented, so it names no real monitor.
   - Hammerspoon was reloaded on the model with a clean console. It managed no profile, since this
     machine has none.
2. **7.1b, the reads in shadow.**
   - The app reads the attached ids through Core Graphics on every settled screen change and at
     launch.
   - It compares them with a parse of `displayplacer list` run off the main thread, and logs each
     comparison to `~/.olm/log/shadow-displays.jsonl`. These are read later and never waited on.
   - The app applies nothing.

   **As built, 2026-12-05.**
   - `app/Plugins/DisplayProfiles/Displays.swift`:
     - `DPDisplays.attached()` reads the displays through Core Graphics.
     - `DPDisplays.run` runs displayplacer with arguments, reading its output as it streams, ten
       seconds at most.
     - `DPShadow` reads both ways at launch and after each settled screen change, off the main
       thread, and logs the outcome, `same`, `differs` with the ids only one side named, or
       `noAnswer`, with each read's time. The counts go to `shadow-displays-count.json`.
   - Olm.app starts it at launch whether or not it serves the tool, since nothing is applied yet.
   - Seven checks join `olm-fixtures`' `runDisplayShadow`. One of them compares the two reads on the
     machine that runs it.
   - On this Mac the first live read at launch was `same`: one display, Core Graphics in 1 ms against
     displayplacer's 21.
   - A dock or an undock has not been read yet. The log shows it when one happens, and nothing
     waits on it.
3. **7.1c, the list and the engine in the app.**
   - `DisplayProfiles.swift` under `olm://displayprofiles`: the levels, the verbs, the store, and
     the watch and apply. The apply is held off until the flip.
   - It is driven in `olm-fixtures` over a stand-in system.

   **As built, 2026-12-05.**
   - `app/Plugins/DisplayProfiles/DisplayProfiles.swift` is the list and its levels, every row
     `DPModel`'s. Return on the profile in force applies it again, since that is a person asking,
     and on any other runs nothing and says why. `chosen` draws nothing, as in the Lua chooser,
     which says In use in the subtitle.
   - `Store.swift`:
     - `DPStore` reads and writes the Lua store's file and shape, keyed by `LocalHostName` from
       System Configuration.
     - Every other host and field is kept, and the write goes atomically to the file the link
       names.
     - A file that is there and does not read is never written over. The Lua store had read such
       a file as empty, so its next capture would have lost every profile in it, and it now refuses
       too.
     - `DPCurated` reads `machine/displays.toml`'s profiles list, or a table keyed by host.
   - `Engine.swift`:
     - `DPEngine` matches on the Core Graphics read and runs displayplacer with `DPModel.args`.
     - While the app does not serve the tool it says which profile matches and applies nothing.
     - A failed apply is said and forgotten, so the next change tries again. The Lua engine
       remembered a failed run as applied and now forgets it too.
     - `DPWatch` is the one settled screen watch, its wait Olm Settings' `settleDelay`, else
       `displays.toml`'s, else 1.5. The shadow, the engine and a list on screen all hang off it,
       and `DPShadow` no longer watches for itself.
   - The list is registered for `olm://displayprofiles` and is not yet among the launcher's
     natives, the 6.9c step for Text Case.
   - 45 checks in `olm-fixtures`' `runDisplayProfilesList` cover the store through a link, the
     curated read, the engine over a stand-in Mac, and every level and verb.
4. **7.1d, the flip.**
   - `displayProfiles` joins `serves` and the app's natives.
   - Hammerspoon's engine stands aside through `appServes`.
   - Milos's trial follows. Taking it out of `serves` is the way back.

   **As built, 2026-12-05.**
   - `displayProfiles` is in `serves` and the list among the app's natives, so the launcher row
     opens the app's list.
   - The app's engine applies while `serves` names the tool, read at each reconcile.
   - Hammerspoon's engine asks `appServes("displayProfiles")` at each reconcile, forced or not.
     While it answers true the engine runs nothing and says once that the app applies.
   - Each side forgets what it applied last while the other applies. Otherwise a side taking over
     could skip a profile as already applied when the other side had since applied another.
   - `test/cases/displayprofiles-engine.lua` pins the stand-aside, the forgotten failure and the
     store's refusal in the live config. Two more `olm-fixtures` checks pin the app's hand-back.
   - Checked live: the bridge answers that the app serves the tool, Hammerspoon's console says it
     stands aside, and the app's list opened under `olm://displayprofiles` with the pinned Capture
     row, since this Mac has no profile.
   - Not checked: an apply after a dock, since this Mac has none of the monitors. That is Milos's
     trial.
