# Wi-Fi in Olm.app

Step 7.4 of `docs/PLAN-STANDALONE.md`: `plugins/wifi` ported into Olm.app as a core plugin. Claude
took it up on 2026-12-05 after VPN. Designed on 2026-12-05, 7.4a to 7.4d built on 2026-12-06. Milos took the grant on 2026-12-06.

Today the list is Hammerspoon's, hosted in the app's launcher over the bridge. After the flip the
list, its typed words and the scans belong to the app. Hammerspoon's side stays as it is for a
machine without Olm.app.

## What it keeps from the Lua plugin

Nothing is dropped, following the plan's rule that no flip loses a feature.

**The list:**
- A first row says the current state:
  - Wi-Fi is off, and choosing it turns Wi-Fi on.
  - The joined network with its signal, and choosing it disconnects.
  - Connected with the name hidden, and choosing it disconnects.
  - Not connected, inert.
- Without Wi-Fi hardware the list is one inert row saying so.
- Every network recent scans saw, saved networks first, then by signal. A network stays listed for
  two minutes after it was last seen, and the network just left counts as seen at that moment.
- Each network's subtitle is joining, saved, open, secured, or enterprise, which says to join it in
  System Settings and is inert, followed by its signal.
- While a scan is in flight and nothing else is listed, a Looking for networks row stands. Once a
  scan found nothing, No other networks in range.
- When macOS withholds the names, an Allow Location Services row asks for the grant.

**Choosing:**
- A saved or open network joins with no prompt, through `networksetup -setairportnetwork`.
- A secured network not saved asks for its password in a secure field, then joins. A saved network
  whose join fails asks once too.
- A failed join says so through a message.

**The scans**, each rule measured on 2026-10-10 and kept in `plugins/wifi/AGENTS.md`:
- One scan at a time, every waiter answered, given up after twenty seconds.
- A scan with no names never replaces a list that has them, and counts as a missing grant only when
  the current network is nameless too.
- An open of the list scans. The launcher's scope scans only when the last scan is over thirty
  seconds old.

**The launcher:** the typed words `wi` and `wifi`, and the launcher row, open the list.

## How the app reads Wi-Fi

- **CoreWLAN** answers what `hs.wifi` wraps: the interface, its power, the current network, its
  signal and transmit rate, and a scan. A scan blocks, so it runs off the main thread, as
  `hs.wifi.backgroundScan` does.
- **Joining** runs `networksetup` with arguments, never a shell, with a time limit, as the Lua does,
  since joining through CoreWLAN holds its caller for the whole association.
- **Saved networks** are `networksetup -listpreferredwirelessnetworks`, as in the Lua.
- **Turning Wi-Fi on** and **disconnecting** are CoreWLAN's `setPower` and `disassociate`.
- **The password** is a system dialog with a secure field, drawn by the app, the one surface outside
  the chooser, as `hs.dialog.textPrompt` is in the Lua. A password never enters the input field,
  which has no secure mode.

## The grant, taken by Milos on 2026-12-06

macOS hands a network name only to an app that holds Location Services. The grant is per app, so
Hammerspoon's grant does nothing for Olm.app. The app needs its own.

What that costs:
- An `NSLocationUsageDescription` in `app/Info.plist`.
- A grant row in `DEPENDENCIES.map`, `olmapp-location`, beside the two Olm.app grants already there.
- The app answering its own grant, as only it can, by the same judgement the Lua makes: names
  withheld from the joined network or a scan. Like the Lua's row, the app's Allow Location Services
  row starts location updates, which raises the prompt, and stops them a minute later. Nothing here
  wants a location.

Recommended: take the grant, since without it the list shows no network by name. The other way,
the app asking Hammerspoon for names over the bridge, would make the app depend on Hammerspoon,
which the plan forbids.

## Build order

1. **7.4a, the pure half.** Move the rows, the subtitles, the signal words, the security reading, the
   sightings, the merge of a scan and the withheld judgement into `plugins/wifi/model.lua`, recorded
   by `test/wifi-record.lua` into `test/fixtures/wifi/model.json`. `app/Plugins/Wifi/Model.swift`
   passes it under `olm-fixtures`. The fixtures use invented network names.
2. **7.4b, the grant.** The usage string, the map row and the app's own judgement. Milos gives the
   grant when the app first asks.
3. **7.4c, the list in the app.** `Wifi.swift` under `olm://wifi`, CoreWLAN behind a protocol so
   `olm-fixtures` drives it over a stand-in, `networksetup` over a stand-in script.
4. **7.4d, the flip.** `wifi` joins `serves` and the app's natives. Then a trial: the list, a join
   to a saved network, a disconnect, and the network rejoined.

## As built

**7.4a, 2026-12-06.**
- `plugins/wifi/model.lua` holds the pure half and `init.lua` calls it, so no rule is written twice.
  `init.lua` keeps `hs.wifi`, the scan in flight with its waiters and its time limit, the task runs
  and the dialog.
- The grant's two judgements are the model's: `landed` for a scan, which answers nothing when a
  nameless scan meets a named current network, and `judge` for the interface as the rows are drawn.
  The Allow row names the app whose switch to turn on, Hammerspoon in the Lua and Olm in the app.
- `choice` says what a row asks for and `joinOutcome` reads a join's run, so the app asks for the
  password and retries once by the same rule.
- One change of behaviour: two networks of one signal list by name. The Lua sorted the sightings
  table in the order `pairs` gave, so such a pair could swap between two opens.
- `test/wifi-calls.lua` is the one place a case calls the model, shared by the recorder and the
  replay, and `olm-fixtures`' `runWifi` is its Swift twin. Every network name in the fixture is
  invented.
- The live plugin was read through `hs` after the reload: Looking for networks while the scan ran,
  then the joined network, the saved one and the rest by signal.

**7.4b, 2026-12-06.** Milos took the grant after asking why it is needed: macOS treats network names
as location, since public databases place networks on a map.
- `app/Info.plist` carries `NSLocationUsageDescription` and `NSLocationWhenInUseUsageDescription`,
  saying the list needs the names and never reads a location. The app is signed without the
  hardened runtime, so no entitlement is needed.
- `app/Plugins/Wifi/Location.swift`, `WFLocation`, reads the grant from Core Location in the app's own
  process and asks for it by starting location updates and stopping them a minute later.
- Unlike the design above, the app reads its grant from Core Location rather than judging it from
  withheld names. Hammerspoon's `hs.location` answers undefined in a fresh process, but the app holds
  one `CLLocationManager` for its life, which answers at once. The Wi-Fi list will still judge
  withheld names as the Lua does, since a scan's blanks are what the person sees.
- Location Services is a row on Olm Settings' Permissions page, where its Allow asks. It is never
  asked for at launch.
- `~/.olm/state/app/grants.json` gains `location`, written at launch and on every change. The
  module's `grants-probe` reads it for `olmapp-location`, declared in `dependencies-module` and
  mapped in `DEPENDENCIES.map` beside the other two Olm.app grants.
- After the reinstall the file said `"location":false` and the probe answered notDetermined.

**7.4c, 2026-12-06.**
- `app/Plugins/Wifi/Wifi.swift` is the list, under `olm://wifi` and nothing a person presses until the
  flip. Every row is `WFModel.rows`, its icons the Lua manifest's sf entries, and a row the Lua draws
  disabled is inert, since the list has no actions pane.
- An open scans. The rows answer at once from the sightings, with Looking for networks while the scan
  is in flight, and again through `rowsLanded` once it lands. One scan runs at a time, given up after
  twenty seconds, the saved networks read from `networksetup` just before it, as in the Lua.
- `Radio.swift` holds CoreWLAN behind `WFRadio`, read afresh at every call, with the scan run off the
  main thread. A network's security is given hs.wifi's words, None, Enterprise or Personal, which is
  all the model reads. `networksetup` runs with arguments for thirty seconds at most, and the password
  is an `NSAlert` with a secure field, asked once the list has hidden.
- Choosing follows `WFModel.choice` and a join's run follows `WFModel.joinOutcome`. A failed join is
  said on Hammerspoon's toast through the bridge's `notify` until stage 8, as Input Sources says its
  name. The Allow row asks for the app's own grant, 7.4b.
- `olm-fixtures`' `runWifiList`, 23 checks over a stand-in radio and a stand-in `networksetup`: no
  interface, off and turning on, the scan in flight and landed, saved first and by signal, an
  enterprise network inert, a nameless scan keeping the named list, sightings leaving after two
  minutes, disconnect, saved and open joins with no password, a secured join asking first, a
  cancelled password, a failed saved join asking once and then saying so, and the withheld names
  with the Allow row.
- Looked at live by Claude the same day, with the grant not yet given: `olm://wifi` showed Connected,
  Name hidden, and Allow Location Services, in the chooser's look, and Escape closed it.

**7.4d, 2026-12-06.**
- Milos gave the grant from Olm Settings' Permissions page. `grants.json` said `"location":true` and
  the probe answered granted, so the app read it straight from Core Location as 7.4b expected.
- `wifi` joined `migration.toml`'s `serves` and the app's natives, so the launcher row and the
  words `wi` and `wifi` open the app's list. Nothing of Hammerspoon's has to stand aside, since the
  list keeps no watch. Taking it out of `serves` and restarting the app is the way back.
- Tried by Claude the same day, at Milos's word:
  - **Names:** the list showed the joined network with its signal and every network in range by
    name, by signal.
  - **Disconnect:** Return on the first row disconnected. The next open listed the network as
    Saved, strong signal.
  - **Rejoin, not settled:** typing its name and Return closed the list, and the network was back.
    It is not known whether the app's join brought it back or macOS's own. The trial script read
    the network through `hs` wrongly, then ran its fallback `networksetup` join, which failed with
    -3900, the answer a join already under way gives.
  - **Side effect:** the network change raised macOS's local network prompt for Visual Studio Code,
    which was left for Milos.
- Still to try: a join the app alone makes, a secured network's password dialog, and `wi ` in the
  launcher.

**The first open after the app starts, 2026-12-06.**
- Milos found the first open slow. Measured in the app, a cold scan took 3.4 s and the next one 35 ms,
  and the list showed Looking for networks the whole time, since it had seen nothing yet.
  Hammerspoon never shows this because it has been running for days and keeps its sightings.
- `WFRadio.cached()` reads CoreWLAN's `cachedScanResults()`, macOS's own last scan, 13 ms and named
  under the grant. An open that has seen nothing but the joined network lists it at once, the
  nameless left out and saying nothing about the grant, and the scan in flight lands over it.
- The saved networks are read before the first open's first answer, about 45 ms, so a saved
  network is starred from the start rather than moving to the top when the scan lands. Later
  opens read them inside the scan as before.
- Four more checks in `runWifiList`. Seen live: the whole list at 0.5 s after a restart, and the
  password dialog for a secured network that is not saved, in front, cancelled without a join.

**Joining says so at once, and waits for macOS before asking, 2026-12-06.**
- Milos found that choosing a network left nothing on screen for seconds until a password dialog.
  The log showed why. networksetup scans for about 6 s, is refused on macOS 27 for a saved WPA3
  network ("missing password for upper auth"), and macOS's own auto-join then joins with the
  password it keeps, within a second. So the dialog came after the network was already back.
- Every join says Joining and the name on the toast as it starts.
- A join with no password that is refused waits up to 4 s for macOS to land on that network, and
  asks for the password only when it does not. Auto-join picks its own preferred network, so a
  switch to a saved network it does not prefer still asks.
- Three checks moved and one added in `runWifiList`.

**The password dialog in front, and a join in about a second, 2026-12-06.**
- Tried live the same day, the dialog opened behind the app in front. `NSApp.activate` from behind
  does nothing on macOS 27. It now takes key as a nonactivating panel at the modal level, the list
  panel's way, and was seen in front 0.3 s after the choice, its field taking the keys.
- A network the last scan or the cache kept joins through CoreWLAN's `associate(to:password:)`, which
  answers in about a second, and `networksetup`, which scans for 4 to 6 s first, only joins a name
  no scan kept. The CoreWLAN networks are kept by name in `WFSeen`.
- A refused join asks for the password as soon as macOS lands on another network, after 1.5 s at
  the earliest, rather than after the full 4 s.
- Tried live switching between the two saved networks both ways. Each time the join was refused
  about 1 s after the choice, macOS rejoined the network the switch started from 0.8 s later, and
  the dialog asked. With the password typed, the switch landed. Two checks added in `runWifiList`.
  The Joining toast was not captured, since the trial's frame came after its 1.2 s.
- Milos saw the Joining toast, and asked for one when the join lands too. Joined and the name now
  follow, whether the app's join or macOS's own landed it.

**The list stays up through a join, 2026-12-06.** Milos found the list closing at once on a choice
and nothing on screen while the join was under way. Choosing a network now keeps the list up, its
row a spinner in place of its icon with the subtitle Joining, the answer pending so the stage asks
`rowsLanded` for each change until the join ends. The password dialog opens over the list. The
spinner is a shared part, `busy` on OlmKit's `Row` and on the swift list's row, drawn by `RowCell`,
so any list may use it. One check added in `runWifiList`, one changed.
- Milos tried it. The Joining toast repeated the row while the list was up, so it is said only when
  the list is closed. The password dialog stood under the list, which is at the pop up menu level,
  so the dialog now stands one level above it.
- The dialog still stood under the list. A probe measured `NSAlert.runModal` setting the window
  back to the modal panel level, 8, as it starts, under the list's 101, so the level is set again
  once the modal session runs, where it holds.
- A scan that landed before the stage asked `rowsLanded` was answered nil, leaving the list on
  Looking for networks. It answers the rows as they are now. Found as a fixture crash about one run
  in five.
- Milos saw the joined row read not connected for a moment during a switch. A drop of the joined
  network is held while a join is under way and for three seconds after it was last read, then
  shown. A disconnect from the list and Wi-Fi turned off are shown at once. Four checks added.
- Milos asked why a saved network asks for its password. macOS's own Wi-Fi menu carries private
  entitlements (`com.apple.private.corewifi`, `com.apple.wifi.user_agent_join`,
  `com.apple.wlan.authentication`), read from Control Center's signature, and an app without them
  is refused the saved password. So a password typed into Olm's dialog is kept in the login keychain
  once it joins, and used for that network's next join with no question. Forget Password in the
  actions pane removes one, and the Wi-Fi page and the Data page in Olm Settings show and remove
  them, docs/DESIGN-APP-STORAGE.md. Twelve checks added.
- Milos found two things after the passwords landed:
  - **The list kept showing the old network.** The join answered before macOS named the new
    network, and the list stopped redrawing in that gap. Now the row keeps turning until the
    interface names the network, up to five seconds, so the list leads with it without reopening.
  - **The Joined toast repeated the row.** It is said only while the list is closed, like Joining.
