// Olm.app's composition root, docs/DESIGN-APP.md, and the only file that names a concrete plugin.
// It builds the stage, constructs every source, registers it under its manifest's name and answers
// olm:// URLs, docs/PROTOCOL-BRIDGE.md, by asking the stage to open a list. Nothing else lives here.
//
// It runs as an accessory, so it has no Dock icon and no menu bar, and keeps one instance.
// olm://ping?nonce=N answers a test, Ping.swift. olm://<name>?screen=MODE&query=TEXT opens the
// source registered under that name with TEXT in its input field, on the screen MODE names.
// olm://shadow?tool=<name>&id=N compares the Lua list's answer with the app's, OlmCore's Shadow, and
// the distributed notification local.olm.Olm.shadow, object "<name>:<N>", asks the same, which is
// how host/bridge asks it.
// The bridge's socket, ~/.olm/run/bridge.sock, is listened on from launch, step 2.3, and the launcher
// Hammerspoon serves over it is shadowed, each answer the Lua launcher settles on ranked again here
// and every difference logged to ~/.olm/log/shadow-launcher.jsonl. olm://launcher shows the app's own
// launcher, a second bridged launcher with a level for each show, opened by the trial key of step
// 3.2, docs/DESIGN-APP-LAUNCHER.md, while Hyper and Space still opens the Lua one.
// olm://apps-plan?bundles=A,B&hides=0 writes what a press on each app would do, changing nothing.
// olm://settings shows the Olm Settings window, docs/DESIGN-APP-SETTINGS.md, drawn from the share
// Hammerspoon writes at every load.
// An olm:// URL never runs anything, and one this app does not know is logged, and says so.
// An http or https link, Olm being the default browser, is handed on by Links.swift.

import AppKit
import FileSearchPlugin
import KeepAwakePlugin
import MenuSearchPlugin
import OlmApps
import OlmBridge
import OlmConfig
import OlmKeys
import OlmLauncher
import OlmCore
import WorkspacesPlugin
import ClipboardPlugin
import EmojiPlugin
import InputSourcesPlugin
import TextCasePlugin
import SystemSettingsPlugin
import DisplayProfilesPlugin
import VpnPlugin
import WifiPlugin
import AudioPlugin
import VolumePlugin
import DockPlugin
import SpeedTestPlugin
import ProcessesPlugin
import ObsidianPlugin
import BrowserTabsPlugin
import CapturePlugin
import ColorPickerPlugin
import OlmKit
import OlmPlugins
import OlmSettings
import OlmSettingsModel
import OlmLookModel

let home = FileManager.default.homeDirectoryForCurrentUser
let olm = home.appendingPathComponent(".olm")
let context = PluginContext(
  run: olm.appendingPathComponent("run"),
  cache: olm.appendingPathComponent("cache"),
  resources: Bundle.main.resourceURL ?? URL(fileURLWithPath: "."),
  store: olm.appendingPathComponent("state/filesearch"),
  config: home.appendingPathComponent(".config/olm"))

/// A value handed to the main thread that Swift cannot see is safe to send, JSON from the bridge
/// that nothing else holds.
struct UncheckedSendable<T>: @unchecked Sendable {
  let value: T
  init(_ value: T) { self.value = value }
}

/// What macOS lets the app do, written for the setup's grants-probe, which can only ask the app,
/// ~/.olm/state/app/grants.json. Each grant is told by whoever checks it, on its own thread.
final class Grants: @unchecked Sendable {
  private let lock = NSLock()
  private var said: [String: Bool] = [:]
  private let url: URL
  init(_ url: URL) { self.url = url }

  func tell(_ name: String, _ allowed: Bool) {
    lock.lock()
    defer { lock.unlock() }
    said[name] = allowed
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let data = try? JSONSerialization.data(withJSONObject: said, options: [.sortedKeys]) {
      try? (data + Data("\n".utf8)).write(to: url, options: .atomic)
    }
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private let searcher = Searcher()
  private lazy var stage = Stage(searcher: searcher)
  private let sources: [String: any ListSource]
  private let keepAwake: KeepAwake
  private let shadows: [String: Shadow]
  // The catalog's shadow, reached by the tee over the launcher in use, step 6.1.
  @MainActor enum CatalogCompare { static var shadow: Shadow? }
  // The keys in shadow and the tap it hears through, step 5.1, held for the app's life.
  private var keyShadow: KeyShadow?
  private var keyTap: KeyTap?
  // Bringing an app forward, step 6.2, docs/DESIGN-APP-APPS.md, and whether it may, checked every ten
  // seconds and told to Hammerspoon on a change.
  private let appFocus = AppFocus(shadow: AppShadow(log: olm.appendingPathComponent("log")),
    log: { NSLog("Olm apps: %@", $0) })
  private var appsAllowed = AppFocus.allowed
  // The window manager in shadow, step 6.3b, docs/DESIGN-APP-WINDOWS.md: each META window key read
  // here before Hammerspoon runs it, and compared with what Hammerspoon read and planned.
  private let windowShadow = WindowShadow(log: olm.appendingPathComponent("log"))
  // The clipboard's monitor in shadow, step 6.5c, docs/DESIGN-APP-CLIPBOARD.md, held for the app's
  // life while Hammerspoon serves the clipboard.
  private var clipboardMonitor: CBMonitor?
  // Append Copy and Paste Next, step 6.5e, opened by olm://clipboard?do= until the flip.
  private var clipboardSession: CBSession?
  private var inputSources: InputSources?
  private var textCase: TextCase?
  /// System Settings' panes and search field, step 6.11, sent by Hammerspoon while the app serves them.
  private let systemSettings = SystemSettings()
  /// Screen Capture's four actions, step 7.11, docs/DESIGN-APP-CAPTURE.md, sent by Hammerspoon while the
  /// app serves capture, the chain in settings.toml's capture.providers order, read on every press.
  private lazy var capture = Capture(names: { (AppDelegate.configTOML("settings.toml")?["capture"] as? [String: Any])?["providers"] as? [String] },
    log: { line in
      // Each line also kept in ~/.olm/log/capture.log, so a press that did nothing can be read afterwards.
      NSLog("Olm capture: %@", line)
      let file = olm.appendingPathComponent("log/capture.log")
      let stamp = ISO8601DateFormatter().string(from: Date())
      let data = Data((stamp + " " + line + "\n").utf8)
      if let h = try? FileHandle(forWritingTo: file) { h.seekToEndOfFile(); h.write(data); try? h.close() }
      else { try? data.write(to: file) }
    },
    say: { text in Messages.say(text) })
  /// Color Picker, step 7.12, docs/DESIGN-APP-EYEDROPPER.md, macOS's sampler shown by the app while
  /// it serves colorPicker, the colour copied and shown on Hammerspoon's colour toast.
  private lazy var colorPicker = ColorPicker(
    log: { line in
      NSLog("Olm colorpicker: %@", line)
      let file = olm.appendingPathComponent("log/colorpicker.log")
      let data = Data((ISO8601DateFormatter().string(from: Date()) + " " + line + "\n").utf8)
      if let h = try? FileHandle(forWritingTo: file) { h.seekToEndOfFile(); h.write(data); try? h.close() }
      else { try? data.write(to: file) }
    },
    show: { hex in Messages.color(hex) })
  /// The attached displays read by the app beside displayplacer's list, step 7.1b,
  /// docs/DESIGN-APP-DISPLAY-PROFILES.md, logged and never applied.
  private let displayShadow = DPShadow(log: olm.appendingPathComponent("log"))
  /// Display Profiles' engine and the screen watch it shares with the shadow, step 7.1c, applying only
  /// while migration.toml's serves names displayProfiles, the one applier rule, since the flip, 7.1d.
  private let displayEngine: DPEngine
  private let displayProfiles: DisplayProfiles
  private let displayWatch = DPWatch(settle: { AppDelegate.displaySettle() })

  /// The seconds a burst of screen changes settles for, Olm Settings' value, else displays.toml's,
  /// else the Lua engine's 1.5.
  nonisolated static func displaySettle() -> Double {
    (savedValues()["displayProfiles.settleDelay"] as? NSNumber)?.doubleValue
      ?? (configTOML("displays.toml")?["settleDelay"] as? NSNumber)?.doubleValue ?? 1.5
  }

  /// Whether the app applies display arrangements, the one applier rule, read at each reconcile.
  nonisolated static func servesDisplays() -> Bool {
    keySwitches().serves.contains(DisplayProfiles.id)
  }
  // The window manager run here once windowsInApp is on, step 6.3b, its refusals in the same log.
  private lazy var windowRun = WindowRun(shadow: windowShadow)
  /// The window manager's settings as Olm's settings share holds them, by each setting's key.
  /// The numbers by each setting's key, and the named sizes by the action each is, read again only
  /// when the share's file changed, since a held key asks on every repeat.
  nonisolated static func windowSettings() -> WindowSettings? {
    let stamp = settingsInApp() ? shareKey()
      : "\((try? FileManager.default.attributesOfItem(atPath: SettingsShare.path.path))?[.modificationDate] as? Date ?? .distantPast)"
    if let cached = WindowSettingsCache.shared.get(stamp) { return cached }
    guard let share = currentShare() else { return nil }
    var values: [String: Double] = [:]
    var sized: Setting?
    let prefix = "windowmanager."
    for setting in share.sections.flatMap(\.settings) where setting.id.hasPrefix(prefix) {
      if let n = setting.value.number { values[String(setting.id.dropFirst(prefix.count))] = n }
      if setting.kind == .sizes { sized = setting }
    }
    guard !values.isEmpty else { return nil }
    var settings = WindowSettings(values: values)
    for action in sized?.windowActions ?? [] {
      guard let id = action.size, let z = sized?.value.sizes?.first(where: { $0.id == id }) else { continue }
      settings.sizes[action.action] = WindowNamedSize(width: z.width, height: z.height, percent: z.percent,
        anchor: z.anchor, display: z.display)
    }
    WindowSettingsCache.shared.set(stamp, settings)
    return settings
  }
  /// Window size answered and run here while the app runs the window manager, step 6.10c, the
  /// focused window's screen read as a window key reads it.
  nonisolated static func sizeHooks() -> SizeHooks {
    let run = WindowRun(shadow: nil)
    return SizeHooks(
      here: { WindowsSwitch.on && AppFocus.allowed },
      read: {
        let snap = await WindowRead.snapshot()
        let screen = snap.screens.first { $0.uuid == snap.screen } ?? snap.screens.first
        var name: String?
        if snap.window != nil, let bundle = snap.bundle {
          name = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first?.localizedName
        }
        return (screen.map { ($0.frame.w, $0.frame.h) }, name)
      },
      resize: { w, h in
        guard let settings = windowSettings() else { return }
        await run.run("exactSize", depth: 0, settings: settings, size: (w, h))
      })
  }
  private var appsTimer: Timer?
  private var lookShadowTimer: Timer?
  // The leaders whose modifier combinations the app claims, step 5.3, docs/DESIGN-APP-KEYS.md.
  private var keyOwner: KeyOwner?
  // The leaders' cheat sheets, step 5.2, drawn from what Hammerspoon laid out.
  private let sheets = SheetHost()
  private let bridge = Bridge(path: context.run.appendingPathComponent("bridge.sock").path)
  private let bridgedLauncher: BridgedLauncher
  /// The launcher a person opens, kept for the memory shadow's link, step 9.2b3a.
  private var nativeLauncher: NativeLauncher?
  private let shownLauncher: BridgedLauncher
  private let typedLauncher: BridgedLauncher
  private let launcherShadow: Shadow
  // The external plugins the app runs, docs/DESIGN-APP-PLUGINS.md, Browser Switcher the first.
  private let plugins: PluginHost
  // The Olm Settings window, its changes sent over the bridge, S.3 of docs/DESIGN-APP-SETTINGS.md.
  private lazy var settingsWindow = SettingsWindow(share: { Self.shadowSettings(); return ExternalPlugins.merged(Self.currentShare()) },
    service: Self.settingsService(bridge), permissions: Self.permissions(), installer: plugins.installer,
    stored: Self.stored)

  /// What every core plugin keeps on this Mac, each declared beside its plugin, docs/DESIGN-APP-STORAGE.md.
  static let stored: [Stored] = Stored.olm + Clipboard.stored + Emoji.stored + FileSearchSource.stored + InputSources.stored
    + KeepAwake.stored + MenuSearch.stored + Vpn.stored + Wifi.stored + Workspaces.stored + SpeedTest.stored

  /// Every permission the app uses, for the Permissions page of Olm Settings: Accessibility for
  /// bringing an app forward, Input Monitoring for hearing the keys, and the three folders file
  /// search reads. A folder is probed only once file search has asked about it, since probing one
  /// never answered raises macOS's prompt, and the probe opens it without listing it.
  static func permissions() -> [Permission] {
    let access = FolderAccess(home: home, store: context.store)
    let folders = access.folders.map { folder in
      Permission(id: "folder." + folder.name, title: "\(folder.name) Folder",
        detail: "File search finding files in \(folder.name)", symbol: "folder",
        settingsURL: FolderAccess.settingsURL,
        check: {
          guard access.load().asked else { return false }
          guard let dir = opendir(folder.path) else { return false }
          closedir(dir)
          return true
        },
        ask: { DispatchQueue.global(qos: .userInitiated).async { _ = FolderAccess.readable(folder) } })
    }
    return [
      Permission(id: "accessibility", title: "Accessibility",
        detail: "Bringing an app forward, cycling its windows, hiding and placing it",
        symbol: "macwindow.on.rectangle",
        settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
        check: { AppFocus.allowed }, ask: { AppFocus.ask() }),
      Permission(id: "inputMonitoring", title: "Input Monitoring",
        detail: "Hearing the keyboard, the leader keys",
        symbol: "keyboard",
        settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent",
        check: { KeyTap.allowed }, ask: { KeyTap.ask() }),
      // macOS hands a Wi-Fi network's name only to an app holding it, step 7.4b.
      Permission(id: "location", title: "Location Services",
        detail: "Reading Wi-Fi network names, which macOS hides without it",
        symbol: "location",
        settingsURL: WFLocation.settingsURL,
        check: { WFLocation.shared.allowed }, ask: { WFLocation.shared.ask() }),
      // What a plugin asks for, a browser's profiles, which macOS keeps in each browser's Application
      // Support folder from any program without it. Olm uses it for nothing of its own. Read by
      // opening a file only that access opens, since macOS has no question for it, so the button
      // only takes the person to the list.
      Permission(id: "fullDiskAccess", title: "Full Disk Access",
        detail: "Reading what macOS keeps private, for the plugins that ask",
        symbol: "externaldrive",
        settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
        pluginsOnly: true,
        // Any of a few files only Full Disk Access opens, since which ones macOS guards moves between
        // versions, the user's TCC database alone answering not allowed with access given on 27.
        check: {
          let probes = [
            "Library/Safari/Bookmarks.plist",
            "Library/Application Support/com.apple.TCC/TCC.db",
            "Library/Application Support/Google/Chrome/Local State",
            "Library/Containers/com.apple.Safari/Data/Library/Safari/Bookmarks.plist",
          ].map { home.appendingPathComponent($0).path } + ["/Library/Application Support/com.apple.TCC/TCC.db"]
          for path in probes {
            if let handle = FileHandle(forReadingAtPath: path) { try? handle.close(); return true }
          }
          return false
        }),
      // Olm as the Mac's default browser, so the links clicked anywhere reach it and the plugin
      // receiving links. Changed in Desktop & Dock or by the Default Browser setting.
      Permission(id: "defaultBrowser", title: "Default Browser",
        detail: "Receiving the links you click",
        symbol: "globe",
        settingsURL: "x-apple.systempreferences:com.apple.Desktop-Settings.extension",
        ownUse: "Opening a link in Safari when no plugin takes it",
        check: {
          guard let probe = URL(string: "https://example.com"),
            let app = NSWorkspace.shared.urlForApplication(toOpen: probe) else { return false }
          return Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier
        }),
    ] + folders
  }

  // The tools the app serves, migration.toml's serves lowercased and sorted, the list Hammerspoon
  // wrote to ~/.olm/run/serves.json until step 9.2a read it here.
  nonisolated static func served() -> [String] { keySwitches().serves.sorted() }

  /// The window's two words over the bridge, a change answered with the share as Hammerspoon now
  /// holds it, and done once the window closes.
  /// Set once the keys are first taken, the keys taken again with the keymap read afresh, so an app's
  /// key, mode or place changed in Olm Settings is live before the window has drawn the change.
  nonisolated(unsafe) static var retakeKeys: (@Sendable () -> Void)?

  /// A file of Olm's config read as Foundation values, nil when it is not there or does not parse.
  nonisolated static func configTOML(_ name: String) -> [String: Any]? {
    (context.config.flatMap { try? TOML.read($0.appendingPathComponent(name)) })?.foundation
  }

  /// The browsers Browser tabs reads, the manifest's providers, Safari and then Chrome, Chrome's bundle
  /// id the chromeBundleID plugins.toml hands the Lua plugin, `apps.<name>` read from apps.toml as
  /// lib/config.lua reads it. Chrome is left out where none is given, as the Lua factory refuses it.
  nonisolated static func browserTabsBrowsers() -> [BTBrowser] {
    var out = [BTBrowser(name: "Safari", bundleID: "com.apple.Safari", scripts: "safari")]
    let from = ((configTOML("plugins.toml")?["browserTabs"] as? [String: Any])?["from"] as? [String: Any])?["chromeBundleID"] as? String
    var chrome = from
    if let from, from.hasPrefix("apps.") {
      chrome = configTOML("apps.toml")?[String(from.dropFirst(5))] as? String
    }
    if let chrome, !chrome.isEmpty { out.append(BTBrowser(name: "Chrome", bundleID: chrome, scripts: "chromium")) }
    return out
  }

  /// The values Olm Settings saved: the app's own store once settingsInApp is on, step 8.4d2, else
  /// the one Hammerspoon keeps.
  nonisolated static func savedValues() -> [String: Any] {
    if settingsInApp() { return appStore().values() }
    return hammerspoonValues()
  }

  /// The store Hammerspoon keeps, ~/.olm/state/settings.json, which it is told every change until 9.2.
  nonisolated static let hammerspoonStore = olm.appendingPathComponent("state/settings.json")
  /// The app's own store, ~/.olm/settings.json, Milos's call of 2026-12-02.
  nonisolated static let appStorePath = olm.appendingPathComponent("settings.json")

  nonisolated static func hammerspoonValues() -> [String: Any] {
    ((try? JSONSerialization.jsonObject(with: Data(contentsOf: hammerspoonStore))) as? [String: Any])?["values"] as? [String: Any] ?? [:]
  }

  /// Whether the app's store is the truth for Olm Settings, migration.toml's settingsInApp, step 8.4d2,
  /// read again at most once a second, since a held window key asks on every repeat.
  nonisolated static func settingsInApp() -> Bool {
    settingsSwitchLock.lock()
    defer { settingsSwitchLock.unlock() }
    if let (at, on) = settingsSwitchCache, Date().timeIntervalSince(at) < 1 { return on }
    let on = configTOML("migration.toml")?["settingsInApp"] as? Bool == true
    settingsSwitchCache = (Date(), on)
    return on
  }
  nonisolated(unsafe) static var settingsSwitchCache: (Date, Bool)?
  nonisolated static let settingsSwitchLock = NSLock()

  /// The app's store, opened once, filled on its first open from the store Hammerspoon kept, so the
  /// flip loses no value. The app is its only writer, so what it holds in memory is the file.
  nonisolated(unsafe) static var appStoreOpen: SettingsStore?
  nonisolated static let appStoreLock = NSLock()
  nonisolated static func appStore() -> SettingsStore {
    appStoreLock.lock()
    defer { appStoreLock.unlock() }
    if let s = appStoreOpen { return s }
    let s = SettingsStore.file(appStorePath.path, log: { NSLog("%@", $0) })
    if s.isEmpty {
      let taken = s.fill(from: hammerspoonValues())
      NSLog("Olm settings: the app's store is filled from Hammerspoon's, %d value(s)", taken.count)
    }
    appStoreOpen = s
    return s
  }

  /// The share the window and every reader draw from, step 8.4d2: the app's own while settingsInApp is
  /// on, built again only when the store or a config file it reads has a new time, Hammerspoon's file
  /// otherwise. Each file is timed where its stow link points.
  nonisolated static func currentShare() -> SettingsShare? {
    guard settingsInApp() else { return SettingsShare.read() }
    let key = shareKey()
    shareLock.lock()
    if let c = shareCache, c.key == key {
      shareLock.unlock()
      return c.share
    }
    shareLock.unlock()
    let built = (try? JSONSerialization.data(withJSONObject: appShare(appSettings(appStore(), log: { NSLog("%@", $0) }))))
      .flatMap(SettingsShare.parse)
    shareLock.lock()
    shareCache = (key, built)
    shareLock.unlock()
    return built
  }
  nonisolated(unsafe) static var shareCache: (key: String, share: SettingsShare?)?
  nonisolated static let shareLock = NSLock()

  /// The times of the app's store and every config file its share reads.
  nonisolated static func shareKey() -> String {
    let files = ["settings.toml", "plugins.toml", "apps.toml", "toggles.toml", "keymap.toml", "typography.toml",
      "icons.toml", "migration.toml", "displays.toml", "machine/apps.toml"]
    let stamps = files.map { name -> String in
      let path = context.config?.appendingPathComponent(name).resolvingSymlinksInPath().path ?? ""
      return "\((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date ?? .distantPast)"
    }
    let store = (try? FileManager.default.attributesOfItem(atPath: appStorePath.path))?[.modificationDate] as? Date
    return (stamps + ["\(store ?? .distantPast)"]).joined(separator: "|")
  }

  /// Step 8.5b, docs/DESIGN-APP-LOOK.md. What the app's own look is made of: settings.toml's surface,
  /// spacing and motion, typography.toml, the values saved in Olm Settings, the app's glass palette
  /// and the macOS accent as Hammerspoon reads it, each channel rounded to a byte.
  nonisolated static func lookInputs() -> LookModel.Inputs {
    var inputs = LookModel.Inputs()
    let settings = configTOML("settings.toml") ?? [:]
    inputs.surface = settings["surface"] as? [String: Any] ?? [:]
    inputs.spacing = settings["spacing"] as? [String: Any] ?? [:]
    inputs.motion = settings["motion"] as? [String: Any] ?? [:]
    inputs.typography = context.config.flatMap {
      try? String(contentsOf: $0.appendingPathComponent("typography.toml"), encoding: .utf8)
    }
    inputs.palette = LookModel.glassPalette
    inputs.saved = savedValues()
    inputs.accent = LookSource.accent()
    return inputs
  }

  /// What the app's own look was last built from, the times of the files it reads and the accent, and
  /// the document then, nil while lookInApp is off.
  nonisolated(unsafe) static var ownLookCache: (key: String, doc: [String: Any]?)?
  nonisolated static let ownLookLock = NSLock()

  /// Step 8.5c, docs/DESIGN-APP-LOOK.md. The app's own look while migration.toml's lookInApp is on,
  /// nil otherwise so the file Hammerspoon writes is read as before. Built again only when one of
  /// the files it reads has a new time or the accent moved, so the stage's read on each list open
  /// costs four stats and the accent. A file is timed where its link points.
  nonisolated static func ownLook() -> [String: Any]? {
    let stamps = ["settings.toml", "typography.toml", "migration.toml"].map { name -> String in
      // Resolved first, since the files are stow links and a link's own time never moves.
      let path = context.config?.appendingPathComponent(name).resolvingSymlinksInPath().path ?? ""
      return "\((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date ?? .distantPast)"
    }
    let saved = (settingsInApp() ? appStorePath : hammerspoonStore).path
    let key = (stamps + ["\((try? FileManager.default.attributesOfItem(atPath: saved))?[.modificationDate] as? Date ?? .distantPast)",
      LookSource.accent() ?? ""]).joined(separator: "|")
    ownLookLock.lock()
    defer { ownLookLock.unlock() }
    if let cache = ownLookCache, cache.key == key { return cache.doc }
    var doc: [String: Any]?
    if configTOML("migration.toml")?["lookInApp"] as? Bool == true {
      doc = (try? JSONSerialization.data(withJSONObject: LookModel.document(lookInputs(), measure: LookSource.measure)))
        .flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
    }
    ownLookCache = (key, doc)
    NSLog("Olm look: %@", doc != nil ? "the app's own, built again" : "chooser.json, lookInApp is off")
    return doc
  }

  /// When chooser.json was last compared, so a timer that finds it unchanged does nothing.
  nonisolated(unsafe) static var lookShadowStamp: Date?

  /// Step 8.5b. The app's own look compared with the one Hammerspoon last wrote into chooser.json,
  /// each part's every value, a difference a line in ~/.olm/log/shadow-look.jsonl. Run when
  /// chooser.json has changed since the last check, or always when forced. The colours are left out
  /// while Hammerspoon serves the canvas chooser, whose theme the app's glass does not take.
  /// The app's own launcher catalog, step 9.2b2: the declarations, the chords of its own keymap and
  /// the aliases of keymap.toml.
  @MainActor static func ownCatalog() -> [CatalogShare.Entry] {
    let made = catalogKeymap()
    let chords = AppKeymap.chordParts(made).mapValues { CatalogBuild.Chord(leader: $0.leader, key: $0.key, mods: $0.mods) }
    return CatalogBuild.own(chords: chords, aliases: made.config.aliases)
  }

  /// The whole launcher catalog built in the app, step 9.2d4, in place of the share Hammerspoon writes:
  /// its rows, each app's subtitle from the app toggler's keys and the bundle ids of apps.toml with this
  /// machine's laid over them, the kinds whose order never follows usage, the launcher manifest's
  /// ranking.ignoreUsage unless plugins.toml's launcher table moves it, and the typed gate.
  /// The registered tools' rows the app's catalog leaves out, step 9.2e2.
  static let notRun: Set<String> = ["olmtheme", "olmplacement", "olmchooser", "olmplugins", "tmuxSessions"]

  @MainActor static func ownShare() -> CatalogShare {
    let made = catalogKeymap()
    let chords = AppKeymap.chordParts(made).mapValues { CatalogBuild.Chord(leader: $0.leader, key: $0.key, mods: $0.mods) }
    var ids: [String: String] = [:]
    for (name, id) in configTOML("apps.toml") ?? [:] { if let id = id as? String { ids[name] = id } }
    for (name, id) in configTOML("machine/apps.toml")?["apps"] as? [String: Any] ?? [:] { if let id = id as? String { ids[name] = id } }
    let launcher = configTOML("plugins.toml")?["launcher"] as? [String: Any]
    let ignore = (launcher?["ranking"] as? [String: Any])?["ignoreUsage"] as? [Any] ?? ["Olm", "Olm Settings"]
    // Rows the app does not run leave its catalog, step 9.2e2: Hammerspoon's four settings lists, which
    // Olm Settings covers, the App Launcher row Hammerspoon's launcher shows for this one, and Tmux
    // Sessions, Hammerspoon's alone by Milos's call.
    let entries = CatalogBuild.own(chords: chords, aliases: made.config.aliases).filter { e in
      let name = e.item["name"].string ?? ""
      if e.item["kind"].string == "bridge" { return name != "launcher" }
      return e.item["kind"].string != "special" || e.item["owner"].string != nil || !Self.notRun.contains(name)
    }
    return CatalogShare.own(entries: entries,
      apps: CatalogBuild.ownApps(chords: chords, ids: ids), ignoreUsage: Set(ignore.compactMap { $0 as? String }),
      selfBundle: Bundle.main.bundleIdentifier, gate: ownGate())
  }

  /// The keymap the catalog and the typed gate read: every default the catalog spells, the keys
  /// Hammerspoon still binds for the app included, until 9.2d makes them the app's own.
  @MainActor static func catalogKeymap() -> AppKeymap.Result {
    AppKeymap.build(keymap: AppKeymap.config(keymapFile: configTOML("keymap.toml"), machineApps: configTOML("machine/apps.toml")),
      values: savedValues(), keycodes: KeyCodeTable.live(),
      defaults: AppKeyDefaults.all + AppKeyDefaults.listed.filter { $0.owner != "apptoggler" })
  }

  /// keymap.toml's aliases section, each scope's words the person set, which the alias directory and
  /// the words entering a scope read, step 9.2c3.
  nonisolated static func personAliases() -> [String: [String]] {
    var out: [String: [String]] = [:]
    for (name, words) in configTOML("keymap.toml")?["aliases"] as? [String: Any] ?? [:] {
      if let list = words as? [String] { out[name] = list } else if let one = words as? String { out[name] = [one] }
    }
    return out
  }

  /// The app's own typed gate, step 9.2c1: the scopes written out of Hammerspoon with keymap.toml's
  /// aliases over them, handed over where migration.toml's serves names the list, and window size's
  /// floor from plugins.toml, 200 as its manifest ships it.
  @MainActor static func ownGate() -> TypedGate {
    let config = catalogKeymap().config
    let data = (configTOML("plugins.toml")?["windowsize"] as? [String: Any])?["data"] as? [String: Any]
    let edge = (data?["smallestEdge"] as? NSNumber)?.doubleValue ?? 200
    return TypedGate.own(aliases: config.aliases, serves: Set(keySwitches().serves), smallestEdge: edge)
  }

  /// The catalog shadow, step 9.2b2: the app's own catalog against the one Hammerspoon shares, each
  /// difference a line of ~/.olm/log/shadow-catalog.jsonl and the count in shadow-catalog-count.json.
  @MainActor static func shadowCatalog() {
    guard let data = try? Data(contentsOf: olm.appendingPathComponent("run/launchercatalog.json")),
      let shared = CatalogShare.parse(data) else { return }
    var diff = CatalogBuild.differences(own: ownCatalog(), shared: shared.entries)
    if let gate = shared.gate { diff += TypedGate.differences(own: ownGate(), shared: gate).map { "typed: " + $0 } }
    // The rest of the share the app now builds, step 9.2d4: each app's subtitle and the usage kinds.
    let mine = ownShare()
    for id in Set(mine.apps.keys).union(shared.apps.keys).sorted() {
      let a = mine.apps[id], b = shared.apps[id]
      if a?.closed != b?.closed || a?.open != b?.open {
        diff.append("app \(id): \(a.map { $0.closed } ?? "none") here, \(b.map { $0.closed } ?? "none") shared")
      }
    }
    if mine.ignoreUsage != shared.ignoreUsage { diff.append("ignoreUsage: \(mine.ignoreUsage.sorted()) here, \(shared.ignoreUsage.sorted()) shared") }
    let at = ISO8601DateFormatter().string(from: Date())
    var lines = ""
    for d in diff {
      if let json = try? JSONSerialization.data(withJSONObject: ["at": at, "difference": d], options: [.sortedKeys]),
        let line = String(data: json, encoding: .utf8) { lines += line + "\n" }
    }
    let log = olm.appendingPathComponent("log/shadow-catalog.jsonl")
    if !lines.isEmpty {
      if let handle = try? FileHandle(forWritingTo: log) {
        handle.seekToEndOfFile(); handle.write(Data(lines.utf8)); try? handle.close()
      } else { try? Data(lines.utf8).write(to: log) }
    }
    let count: [String: Any] = ["at": at, "rows": shared.entries.count, "differences": diff.count]
    if let json = try? JSONSerialization.data(withJSONObject: count, options: [.sortedKeys]) {
      try? json.write(to: olm.appendingPathComponent("log/shadow-catalog-count.json"), options: .atomic)
    }
  }

  /// The Olm Keys page worked out by the app, step 9.2c2: every key this machine's keymap binds and
  /// every list's keys, an app's name from where it is installed, an app toggler's action read as the
  /// app apps.toml names it for.
  @MainActor static func ownKeyPage() -> [KeyPage.Entry] {
    let keymap = AppKeymap.config(keymapFile: configTOML("keymap.toml"), machineApps: configTOML("machine/apps.toml"))
    let (made, contexts) = KeyPage.build(keymap: keymap, values: savedValues(), keycodes: KeyCodeTable.live())
    // Each app toggler action's app, apps.toml, whose keys are the apps, with this machine's apps
    // section over it, a bundle id or an entry naming it in app.
    var bundles: [String: String] = [:]
    for table in [configTOML("apps.toml"), configTOML("machine/apps.toml")?["apps"] as? [String: Any]] {
      for (name, v) in table ?? [:] {
        if let b = v as? String { bundles[name] = b } else if let b = (v as? [String: Any])?["app"] as? String { bundles[name] = b }
      }
    }
    return KeyPage.entries(made, plan: SheetModel.Plan(CoreSurfaces.sheetPlan),
      appName: { bundle in
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return nil }
        return Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundleName") as? String
          ?? FileManager.default.displayName(atPath: url.path)
      },
      appFor: { _, action in bundles[action] },
      contexts: contexts)
  }

  /// The keys shadow, step 9.2c2: the app's own Olm Keys page against the one Hammerspoon hands it,
  /// ~/.olm/run/keypage.json, each line only one side has a line of ~/.olm/log/shadow-keypage.jsonl, and
  /// the counts and whether the shared lines come in the same order in shadow-keypage-count.json.
  @MainActor static func shadowKeys() {
    guard let data = try? Data(contentsOf: olm.appendingPathComponent("run/keypage.json")),
      let doc = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
    let theirs = (doc["entries"] as? [[String: Any]] ?? []).map {
      [$0["chord"] as? String ?? "", $0["description"] as? String ?? "", $0["owner"] as? String ?? "",
        $0["list"] as? String ?? "-"].joined(separator: "\t")
    }
    let mine = KeyPage.lines(ownKeyPage())
    // Each side's lines counted, so a key listed twice on one side and once on the other differs.
    var left = Dictionary(mine.map { ($0, 1) }, uniquingKeysWith: +)
    var onlyTheirs: [String] = []
    for line in theirs { if let n = left[line], n > 0 { left[line] = n - 1 } else { onlyTheirs.append(line) } }
    var onlyMine: [String] = []
    var spent: [String: Int] = [:]
    for line in mine where (left[line] ?? 0) > (spent[line] ?? 0) { spent[line, default: 0] += 1; onlyMine.append(line) }
    let shared = Set(mine).intersection(theirs)
    let sameOrder = mine.filter(shared.contains) == theirs.filter(shared.contains)
    let at = ISO8601DateFormatter().string(from: Date())
    var lines = ""
    for (side, list) in [("app", onlyMine), ("hammerspoon", onlyTheirs)] {
      for d in list {
        if let json = try? JSONSerialization.data(withJSONObject: ["at": at, "only": side, "entry": d], options: [.sortedKeys]),
          let line = String(data: json, encoding: .utf8) { lines += line + "\n" }
      }
    }
    let log = olm.appendingPathComponent("log/shadow-keypage.jsonl")
    if !lines.isEmpty {
      if let handle = try? FileHandle(forWritingTo: log) {
        handle.seekToEndOfFile(); handle.write(Data(lines.utf8)); try? handle.close()
      } else { try? Data(lines.utf8).write(to: log) }
    }
    let count: [String: Any] = ["at": at, "app": mine.count, "hammerspoon": theirs.count,
      "differences": onlyMine.count + onlyTheirs.count, "sameOrder": sameOrder,
      // The layout the app spelled its keys on. Hammerspoon spells its page when it loads, so a layout
      // switched since then shows as differences in the keys each layout types differently.
      "layout": KeyCodeTable.layoutID() ?? "?"]
    if let json = try? JSONSerialization.data(withJSONObject: count, options: [.sortedKeys]) {
      try? json.write(to: olm.appendingPathComponent("log/shadow-keypage-count.json"), options: .atomic)
    }
  }

  /// The delegate's run, reached through NSApp since the launcher is made before the delegate is.
  @MainActor static func runOnDelegate(_ plan: CatalogRun.Plan) async {
    guard let me = NSApp.delegate as? AppDelegate else {
      NSLog("Olm launcher: no delegate to run %@", "\(plan)")
      return
    }
    await me.runCatalogPlan(plan)
  }

  /// A catalog row the app runs itself, step 9.2b3b, once the launcher has hidden: an olm:// URL
  /// through the same handler a URL from Hammerspoon reaches, with Olm's placement as Hammerspoon's
  /// served keys send it, a window action, an app brought forward as an app press is, or the app
  /// quitting. Never silent: a plan it cannot run is logged.
  @MainActor func runCatalogPlan(_ plan: CatalogRun.Plan) async {
    switch plan {
    case .url(let text):
      let mode = (Self.savedValues()["placement"] as? String)
        ?? ((Self.configTOML("settings.toml")?["overlayDisplay"] as? [String: Any])?["mode"] as? String)
      let screen = mode.flatMap { $0.range(of: "^[A-Za-z]+$", options: .regularExpression) != nil ? $0 : nil }
      let full = screen.map { text + (text.contains("?") ? "&" : "?") + "screen=" + $0 } ?? text
      guard let url = URL(string: full) else {
        NSLog("Olm launcher: a row's URL the app could not read, %@", full)
        Messages.say("Olm could not run that row")
        return
      }
      application(NSApp, open: [url])
    case .window(let action):
      guard let settings = Self.windowSettings() else {
        NSLog("Olm launcher: no window settings to run %@ with", action)
        Messages.say("Olm could not move the window, its settings are not read yet")
        return
      }
      await windowRun.run(action, depth: 0, settings: settings)
    case .app(let bundle):
      let press = AppsHeld.shared.keeps ? AppsHeld.shared.press("launcher", bundle: bundle)
        : AppPress(id: "launcher", bundle: bundle, hides: false, placement: nil, lua: nil)
      appFocus.run(press)
    case .quit:
      NSApp.terminate(nil)
    case .list, .query, .hammerspoon:
      NSLog("Olm launcher: %@ is not run after the launcher hides", "\(plan)")
    }
  }

  /// One pick's plan beside what Hammerspoon did, while catalogInApp is off, step 9.2b3b: a line of
  /// log/shadow-run.jsonl, and the running counts in shadow-run-count.json.
  nonisolated static func logRunShadow(key: String, plan: CatalogRun.Plan, effects: [String], disagreement: String?) {
    let at = ISO8601DateFormatter().string(from: Date())
    var line: [String: Any] = ["at": at, "key": key, "plan": "\(plan)", "effects": effects]
    if let disagreement { line["disagreement"] = disagreement }
    if let json = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) {
      let log = olm.appendingPathComponent("log/shadow-run.jsonl")
      let data = json + Data("\n".utf8)
      if let handle = try? FileHandle(forWritingTo: log) {
        handle.seekToEndOfFile(); handle.write(data); try? handle.close()
      } else { try? data.write(to: log) }
    }
    let countURL = olm.appendingPathComponent("log/shadow-run-count.json")
    var count = (try? Data(contentsOf: countURL)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
    count["at"] = at
    count["picks"] = (count["picks"] as? Int ?? 0) + 1
    if case .hammerspoon = plan { count["hammerspoon"] = (count["hammerspoon"] as? Int ?? 0) + 1 }
    if disagreement != nil { count["disagreements"] = (count["disagreements"] as? Int ?? 0) + 1 }
    if let json = try? JSONSerialization.data(withJSONObject: count, options: [.sortedKeys]) {
      try? json.write(to: countURL, options: .atomic)
    }
  }

  /// The launcher memory shadow's answer, step 9.2b3a: each difference a line of
  /// log/shadow-memory.jsonl, and the count of the last comparison in shadow-memory-count.json.
  nonisolated static func logMemoryShadow(picks: Int, differences: [String]) {
    let at = ISO8601DateFormatter().string(from: Date())
    var lines = ""
    for d in differences {
      if let json = try? JSONSerialization.data(withJSONObject: ["at": at, "difference": d], options: [.sortedKeys]),
        let line = String(data: json, encoding: .utf8) { lines += line + "\n" }
    }
    let log = olm.appendingPathComponent("log/shadow-memory.jsonl")
    if !lines.isEmpty {
      if let handle = try? FileHandle(forWritingTo: log) {
        handle.seekToEndOfFile(); handle.write(Data(lines.utf8)); try? handle.close()
      } else { try? Data(lines.utf8).write(to: log) }
    }
    let count: [String: Any] = ["at": at, "picks": picks, "differences": differences.count]
    if let json = try? JSONSerialization.data(withJSONObject: count, options: [.sortedKeys]) {
      try? json.write(to: olm.appendingPathComponent("log/shadow-memory-count.json"), options: .atomic)
    }
  }

  nonisolated static func shadowLook(force: Bool = false) {
    let url = olm.appendingPathComponent("run/chooser.json")
    let stamp = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    guard force || stamp != lookShadowStamp else { return }
    lookShadowStamp = stamp
    guard let data = try? Data(contentsOf: url),
      let theirs = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
    let inputs = lookInputs()
    let mine = (try? JSONSerialization.data(withJSONObject: LookModel.document(inputs, measure: LookSource.measure)))
      .flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
    let provider = inputs.saved["chooser"] as? String
      ?? (configTOML("settings.toml")?["chooser"] as? [String: Any])?["provider"] as? String ?? "default"
    let glass = provider == "swift"
    let colorFields: Set<String> = ["text", "textDim", "sub", "subDim", "highlight", "number", "background", "caption",
      "badge", "keycap", "colors", "meter"]
    var lines: [[String: Any]] = []
    var compared = 0
    func walk(_ a: Any?, _ b: Any?, _ path: [String]) {
      if !glass, path.count == 3, ["style", "pane"].contains(path[0]), colorFields.contains(path[2]) { return }
      if let x = a as? [String: Any], let y = b as? [String: Any] {
        for k in Set(x.keys).union(y.keys).sorted() { walk(x[k], y[k], path + [k]) }
        return
      }
      if let x = a as? [Any], let y = b as? [Any], x.count == y.count {
        for (i, (p, q)) in zip(x, y).enumerated() { walk(p, q, path + [String(i)]) }
        return
      }
      compared += 1
      if let x = a as? NSNumber, let y = b as? NSNumber, abs(x.doubleValue - y.doubleValue) < 1e-6 { return }
      if let x = a as? String, let y = b as? String, x == y { return }
      if a == nil && b == nil { return }
      var line: [String: Any] = ["at": path.joined(separator: ".")]
      if let a { line["app"] = a }
      if let b { line["hammerspoon"] = b }
      lines.append(line)
    }
    walk(mine, theirs, [])
    var entry: [String: Any] = ["at": ISO8601DateFormatter().string(from: Date()), "differences": lines.count, "compared": compared,
      "colors": glass ? "compared" : "left out, Hammerspoon serves the \(provider) chooser"]
    entry["inUse"] = ownLook() != nil ? "the app's own, lookInApp" : "chooser.json"
    if !lines.isEmpty { entry["lines"] = Array(lines.prefix(60)) }
    NSLog("Olm look shadow: %d difference(s) from Hammerspoon's chooser.json", lines.count)
    appendLine(entry, to: olm.appendingPathComponent("log/shadow-look.jsonl"))
  }

  /// Step 8.6c. Whether the app lays out every list's bar, actions pane and field keys itself,
  /// migration.toml's barsInApp, docs/DESIGN-APP-BARS.md. Off, it reads Hammerspoon's keys files.
  nonisolated static func barsInApp() -> Bool { configTOML("migration.toml")?["barsInApp"] as? Bool == true }

  /// The info pane's header, the app's own name and version, since each Olm names itself.
  nonisolated static var ownTitle: String {
    "Olm " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
  }

  nonisolated static func barInputs(title: String?) -> ListShare.Inputs {
    ListShare.inputs(keymapFile: configTOML("keymap.toml"), machineApps: configTOML("machine/apps.toml"),
      values: savedValues(), keycodes: KeyCodeTable.live(), title: title, iconsFile: configTOML("icons.toml"))
  }

  nonisolated(unsafe) static var appBarsCache: (stamp: [Date?], docs: [String: [String: Any]])?
  nonisolated static let appBarsLock = NSLock()

  /// Every list's keys document worked out by the app, by the list's name in lower case, built again
  /// only when a file it reads has changed, the keymap, this machine's apps, the icon set or the
  /// saved settings, so a change reaches the next list opened. Nil while barsInApp is off.
  nonisolated static func appBarDocs() -> [String: [String: Any]]? {
    guard barsInApp() else { return nil }
    let config = home.appendingPathComponent(".config/olm")
    let files = [config.appendingPathComponent("keymap.toml"), config.appendingPathComponent("machine/apps.toml"),
      config.appendingPathComponent("icons.toml"), settingsInApp() ? appStorePath : hammerspoonStore]
    let stamp = files.map { (try? FileManager.default.attributesOfItem(atPath: $0.path))?[.modificationDate] as? Date }
    appBarsLock.lock()
    defer { appBarsLock.unlock() }
    if let cache = appBarsCache, cache.stamp == stamp { return cache.docs }
    let inputs = barInputs(title: ownTitle)
    let built = ListShare.build(inputs)
    var docs: [String: [String: Any]] = [:]
    for name in built.contexts.keys { docs[name.lowercased()] = ListShare.document(name, built, inputs) }
    appBarsCache = (stamp, docs)
    appendLine(["at": ISO8601DateFormatter().string(from: Date()), "lists": docs.count, "title": ownTitle,
      "problems": built.problems.count], to: olm.appendingPathComponent("log/bars-app.jsonl"))
    return docs
  }

  /// Step 8.6d2. Every leader's cheat sheet worked out by the app: the sheets keymap over this machine's
  /// keymap, the plan Olm's manifests give, the app keys of the app's own catalog filed by whether each
  /// app runs, an app's name and icon from where it is installed, and an app not installed left off.
  @MainActor static func appSheets() -> [SheetModel.Leader] {
    let made = AppKeymap.buildForSheets(keymap: AppKeymap.config(keymapFile: configTOML("keymap.toml"),
      machineApps: configTOML("machine/apps.toml")), values: savedValues(), keycodes: KeyCodeTable.live())
    // Each leader's set of real modifiers, for the hold that shows its sheet, step 8.6e1.
    var mods: [String: Set<Mod>] = [:]
    for l in made.config.leaders { if let m = l.mods { mods[l.name.lowercased()] = Set(m.compactMap(Mod.init(rawValue:))) } }
    sheetLeaderMods = mods
    var titles = SheetModel.shippedRoleTitles
    let person = (configTOML("settings.toml")?["policy"] as? [String: Any])?["roleTitles"] as? [String: Any] ?? [:]
    for (role, title) in person { if let t = title as? String, !t.isEmpty { titles[role] = t } }
    var apps: [SheetModel.AppKeyed] = []
    if keySwitches().appCatalog {
      apps = AppCatalog.keyed(AppCatalog.table(currentShare())).apps.map {
        SheetModel.AppKeyed(bundle: $0.bundle, leader: $0.key.leader, key: $0.key.key, mods: $0.key.mods)
      }
    }
    let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    return SheetModel.leaders(made, plan: SheetModel.Plan(CoreSurfaces.sheetPlan), roleTitles: titles, apps: apps,
      // Asked at each show, from what takeSheet read as the sheet came, else from now.
      running: { runningNow.isEmpty ? running.contains($0) : runningNow.contains($0) },
      appInfo: { bundle in
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return nil }
        let name = Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundleName") as? String
          ?? FileManager.default.displayName(atPath: url.path)
        return (name, bundle)
      })
  }

  /// Step 8.6d3. One leader's sheet laid out by the app as the sheet notification carries it, its
  /// sections asked now, the renderer fields its layout states, the padding settings.toml's
  /// cheatSheet block sets, else the renderer's own. nil where the look carries no pane tokens.
  @MainActor static func sheetGrid(_ leader: SheetModel.Leader) -> SheetGrid.Built? {
    func number(_ v: Any?) -> Double? {
      guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
      return n.doubleValue
    }
    var layout: [String: Double] = [:]
    for field in SheetGrid.rendererFields { if let n = number(leader.layout[field]) { layout[field] = n } }
    let sections = SheetModel.sections(leader.entries, layout: leader.layout, active: { Self.sheetGate($0) }).map { s in
      var own: [String: Double] = [:]
      if let n = number(s.columns) { own["columns"] = n }
      if let n = number(s.colWidth) { own["colWidth"] = n }
      if let n = number(s.iconSize) { own["iconSize"] = n }
      return SheetGrid.Section(title: s.title, alpha: s.alpha, titleAlpha: s.titleAlpha, layout: own,
        rows: s.rows.map { SheetGrid.Row(glyphs: $0.badge.keys.map(\.glyph), label: $0.label, icon: $0.icon) })
    }
    let padding = number((configTOML("settings.toml")?["cheatSheet"] as? [String: Any])?["padding"])
    return SheetGrid.build(sections, layout: layout, tokens: SheetLook.paneTokens(), padding: padding, measure: sheetMeasure)
  }

  // MARK: The list keys of the app's own lists, step 9.2d3

  /// Every list's keys as the app builds them, kept from the last take for a press to read.
  nonisolated(unsafe) static var ownListContexts: [String: Any] = [:]
  static var ownListHook: (@MainActor (String, Int, Set<Mod>, Int) -> KeyOwner.ListAnswer?)?

  /// Each held leader's list key combinations over every list the app builds, the modifiers a key adds
  /// to the leader's own, for a take with no Hammerspoon to name them. The lists are kept for a press.
  nonisolated static func ownListCombos() -> [String: [KeyOwner.ListCombo]] {
    let inputs = barInputs(title: ownTitle)
    let contexts = ListShare.build(inputs).contexts
    ownListContexts = contexts
    let keycodes = inputs.keycodes
    var out: [String: [KeyOwner.ListCombo]] = [:]
    for case let ctx as [String: Any] in contexts.values {
      for b in ctx["bindings"] as? [[String: Any]] ?? [] {
        guard let leader = (b["leader"] as? String)?.lowercased(), let key = b["key"] as? String,
          (b["chord"] as? Bool) != false, let code = keycodes?.byName[key.lowercased()] else { continue }
        let mods = Set((b["mods"] as? [Any] ?? []).compactMap { ($0 as? String).flatMap(Mod.init(rawValue:)) })
        let combo = KeyOwner.ListCombo(code: code, mods: mods)
        if !(out[leader] ?? []).contains(combo) { out[leader, default: []].append(combo) }
      }
    }
    return out
  }

  /// A list key pressed with no Hammerspoon running, answered on the app's own list that is up, nil while
  /// Hammerspoon runs, which answers it as before. The binding of the open list on that leader, key and
  /// modifiers, exact ones before a catch all, sent as lib/nav.lua names its method, the verb
  /// Hammerspoon posted. A repeat runs only a binding that repeats.
  func ownListKey(_ leader: String, _ code: Int, _ mods: Set<Mod>, _ depth: Int) -> KeyOwner.ListAnswer? {
    guard HammerspoonPresence.running == false else { return nil }
    // No list up is the open key of a list that is also its close key, answered as a global key.
    guard let tool = stage.showing else { return KeyOwner.ListAnswer() }
    let keycodes = KeyCodeTable.live()
    var exact: [String: Any]?, any: [String: Any]?
    for (name, value) in Self.ownListContexts where name.lowercased() == tool.lowercased() {
      for b in (value as? [String: Any])?["bindings"] as? [[String: Any]] ?? [] {
        guard (b["leader"] as? String)?.lowercased() == leader.lowercased(), let key = b["key"] as? String,
          (b["chord"] as? Bool) != false, keycodes.byName[key.lowercased()] == code else { continue }
        if let m = b["mods"] as? [Any] {
          if Set(m.compactMap { ($0 as? String).flatMap(Mod.init(rawValue:)) }) == mods, exact == nil { exact = b }
        } else if any == nil {
          any = b
        }
      }
    }
    guard let b = exact ?? any, let action = b["action"] as? String else {
      Self.heldLog("list key %ld on %@ has no binding in %@", code, leader, tool)
      return KeyOwner.ListAnswer()
    }
    let repeats = KeymapReader.isTrueValue(b["repeats"])
    if depth > 0 && !repeats { return KeyOwner.ListAnswer(ran: true, repeats: false) }
    let verb = ListShare.methodFor[action] ?? action
    stage.verb(tool, verb)
    // Said in the keys log, since with no Hammerspoon nothing else tells what a list key did.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [stage] in
      Self.heldLog("list key %ld on %@ ran %@ in %@, highlight %ld", code, leader, verb, tool, stage.highlightedRow)
    }
    return KeyOwner.ListAnswer(ran: true, repeats: repeats)
  }

  // MARK: The held keys, step 8.6e3

  /// Whether the app serves the held keys, migration.toml's leadersInApp, only where the app catalog
  /// keys apps, as the sheets' switches.
  nonisolated static func leadersInApp() -> Bool {
    configTOML("migration.toml")?["leadersInApp"] as? Bool == true && keySwitches().appCatalog
  }
  struct HeldFacts { var key: String?; var driven: Bool; var sheet: Bool }
  static var heldLeaderFacts: [String: HeldFacts] = [:]
  static var heldAllocation: [String: Any]?
  static var heldHook: (@MainActor (Keymap, Keymap?, Bool) async -> Void)?
  static var heldDropHook: (@MainActor () -> Void)?
  private var heldTap: HeldTap?
  private var heldRoutes: HeldRoutes?
  private var heldServed: [String] = []
  private var heldDown: Set<String> = []
  private var heldAfter: [String: [() -> Void]] = [:]
  private var heldListOpen: [String: Bool] = [:]
  private var heldSheetUp: String?
  private var heldNoticeMade: HeldNotice?
  private var heldNotice: HeldNotice {
    if let made = heldNoticeMade { return made }
    let made = HeldNotice(say: { text in Messages.say(text) })
    heldNoticeMade = made
    return made
  }

  /// Serves the held key of every held leader the config hands the app, Hammerspoon letting each go,
  /// or none with the switch off, any served before given back.
  fileprivate func heldTake(own: Keymap, shared: Keymap?, alone: Bool = false) async {
    // Alone, step 9.2d1, every row is the app's own, so its own keymap stands for the shared one.
    guard Self.leadersInApp(), let shared = alone ? own : shared else { return await heldStop() }
    let wanted = shared.leaders.filter { $0.held && $0.keyCode != nil && own.appKeys.contains($0.name) }.map(\.name)
    guard !wanted.isEmpty else { return await heldStop() }
    guard AppFocus.allowed else {
      Self.heldLog("Accessibility is not allowed, so the held keys stay Hammerspoon's")
      return await heldStop()
    }
    if heldTap == nil {
      let tap = HeldTap(told: HeldTap.Told(
        leader: { [weak self] name, down in self?.heldLeader(name, down: down) },
        press: { [weak self] name, code, mods, depth, auto in self?.heldPress(name, code, mods, depth, auto) },
        hold: { [weak self] name in self?.heldShowSheet(name) },
        holdEnd: { [weak self] name in self?.heldHideSheet(name) },
        tap: { _ in CapsLock.toggle() },
        log: { Self.heldLog("%@", $0) }))
      guard tap.start() else {
        Self.heldLog("macOS refused the tap for the held keys, so they stay Hammerspoon's")
        return
      }
      heldTap = tap
    }
    let answer = alone ? nil : try? await bridge.request("releaseHeld", .object(["leaders": .array(wanted.map { .string($0) })]))
    let released = alone ? wanted : answer?["released"].array?.compactMap(\.string) ?? []
    var lists: [String: [KeyOwner.ListCombo]] = [:]
    if case .object(let o)? = answer?["lists"] {
      for (name, combos) in o {
        lists[name] = (combos.array ?? []).compactMap { c in
          guard let code = c["code"].number else { return nil }
          return KeyOwner.ListCombo(code: Int(code), mods: Set((c["mods"].array ?? []).compactMap { $0.string }.compactMap(Mod.init(rawValue:))))
        }
      }
    }
    // Leaders served before and not now are given back.
    let gone = heldServed.filter { !released.contains($0) }
    if !gone.isEmpty, !alone { _ = try? await bridge.request("reclaimHeld", .object(["leaders": .array(gone.map { .string($0) })])) }
    if alone { lists = Self.ownListCombos() }
    let routes = HeldRoutes(own: own, shared: shared, replaced: own.appCatalog ? AppCatalog.luaPrefix : nil,
      serving: released, lists: lists)
    heldRoutes = routes
    heldServed = released
    let specs = released.compactMap { name -> HeldTap.Spec? in
      guard let fkey = routes.leaders[name]?.keyCode else { return nil }
      let facts = Self.heldLeaderFacts[name]
      return HeldTap.Spec(name: name, fkey: fkey, driven: facts?.driven ?? false, capsLock: facts?.key == "capsLock",
        sheet: facts?.sheet ?? false)
    }
    heldTap?.serve(specs, routes: routes, repeatDelay: NSEvent.keyRepeatDelay, repeatInterval: NSEvent.keyRepeatInterval)
    // Under secure input the tap is deaf, so each key says why when pressed, step 8.6e4.
    heldNotice.watch(specs.map { ($0.fkey, $0.name) })
    // The remap merged beside any other tool's entries, the app's only for the leaders it serves.
    var allocation = Self.heldAllocation ?? [:]
    allocation["remaps"] = (allocation["remaps"] as? [[String: Any]] ?? []).filter { released.contains(($0["name"] as? String ?? "").lowercased()) }
    let entries = RemapTable.entries(allocation)
    if !entries.isEmpty, !HIDRemap.merge(entries) { Self.heldLog("the key remap could not be written") }
    heldWrite()
    for s in specs {
      Self.heldLog("the app serves %@'s held key %d%@%@%@", s.name, s.fkey, s.sheet ? ", its sheet" : "",
        s.capsLock ? ", Caps Lock on a tap" : "", s.driven ? ", repeating on its own schedule" : "")
    }
  }

  /// Every held key given back, Hammerspoon told.
  private func heldStop() async {
    heldTap?.serve([], routes: nil, repeatDelay: 0.5, repeatInterval: 0.083)
    let gone = heldServed
    heldReset()
    if !gone.isEmpty { _ = try? await bridge.request("reclaimHeld", .object(["leaders": .array(gone.map { .string($0) })])) }
  }

  /// The socket gone, every held key let go at once, Hammerspoon taking them back on its side.
  fileprivate func heldDrop() {
    heldTap?.serve([], routes: nil, repeatDelay: 0.5, repeatInterval: 0.083)
    heldReset()
  }

  private func heldReset() {
    heldNotice.watch([])
    heldHideSheet(heldSheetUp ?? "")
    heldServed = []
    heldRoutes = nil
    heldDown = []
    heldAfter = [:]
    heldWrite()
  }

  /// One line in ~/.olm/log/held-keys.log, what the held keys did, so a trial is read afterwards.
  nonisolated static func heldLog(_ format: String, _ args: CVarArg...) {
    let line = ISO8601DateFormatter().string(from: Date()) + " " + String(format: format, arguments: args) + "\n"
    let url = olm.appendingPathComponent("log/held-keys.log")
    if let h = try? FileHandle(forWritingTo: url) {
      h.seekToEndOfFile()
      h.write(Data(line.utf8))
      try? h.close()
    } else {
      try? Data(line.utf8).write(to: url)
    }
  }

  /// Which leaders' held keys the app serves, ~/.olm/run/held-keys.json, for a look from outside.
  private func heldWrite() {
    let doc: [String: Any] = ["leaders": heldServed, "updated": ISO8601DateFormatter().string(from: Date())]
    if let data = try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys]) {
      try? data.write(to: olm.appendingPathComponent("run/held-keys.json"), options: .atomic)
    }
  }

  fileprivate func heldLeader(_ name: String, down: Bool) {
    Self.heldLog("%@'s key %@", name, down ? "down" : "up")
    if down {
      heldDown.insert(name)
      heldListOpen[name] = nil
      // Asked as the hold begins, so the answer is back before the delay passes.
      let bridge = self.bridge
      Task { [weak self] in
        let answer = try? await bridge.request("sheetHold", .object(["leader": .string(name)]))
        await MainActor.run { self?.heldListOpen[name] = answer?["listOpen"].bool ?? false }
      }
    } else {
      heldDown.remove(name)
      // A row that waits for the leader's release runs now, lib/leader.lua's afterRelease.
      let waiting = heldAfter[name] ?? []
      heldAfter[name] = nil
      for run in waiting { run() }
    }
  }

  fileprivate func heldPress(_ name: String, _ code: Int, _ mods: Set<Mod>, _ depth: Int, _ autorepeat: Bool) {
    guard let routes = heldRoutes, let owner = keyOwner else { return }
    let bridge = self.bridge
    func hammerspoon(listOnly: Bool) async -> Bool {
      let answer = try? await bridge.request("heldKey", .object(["leader": .string(name), "code": .number(Double(code)),
        "mods": .array(mods.map(\.rawValue).sorted().map { .string($0) }), "depth": .number(Double(depth)),
        "listOnly": .bool(listOnly), "autorepeat": .bool(autorepeat)]))
      return answer?["ran"].bool ?? false
    }
    Task { @MainActor [weak self] in
      // A list binding first, which only Hammerspoon can answer, its list being open or not.
      if routes.isList(name, code: code, mods: mods) {
        if let local = self?.ownListKey(name, code, mods, depth) {
          if local.ran { return }
        } else if await hammerspoon(listOnly: true) {
          return
        }
      }
      guard let self else { return }
      let run: () -> Void
      let waits: Bool
      let target = routes.target(name, code: code, mods: mods, gate: { owner.gateAnswers($0) })
      if !autorepeat {
        let to: String
        switch target {
        case .app(let row)?: to = "the app runs " + row.id
        case .hammerspoon(let row)?: to = "Hammerspoon runs " + row.id
        case .swallowed?: to = "every row on it is gated off"
        case nil: to = "a list key no list took"
        }
        Self.heldLog("%@ key %d %@: %@", name, code, mods.map(\.rawValue).sorted().joined(separator: "+"), to)
      }
      switch target {
      case .app(let row)?:
        if autorepeat && !row.repeats { return }
        run = { owner.runRow(row.id, depth: depth) }
        waits = row.afterRelease
      case .hammerspoon(let row)?:
        run = { Task { _ = await hammerspoon(listOnly: false) } }
        waits = row.afterRelease
      default:
        return
      }
      if waits && self.heldDown.contains(name) { self.heldAfter[name, default: []].append(run) } else { run() }
    }
  }

  fileprivate func heldShowSheet(_ name: String) {
    Self.heldLog("%@ held past the delay", name)
    guard !stage.isOpen, heldListOpen[name] != true, heldSheetUp == nil else {
      return Self.heldLog("%@'s sheet stays down: a list of the app's open %d, Hammerspoon's %@, one up %@", name,
        stage.isOpen ? 1 : 0, String(describing: heldListOpen[name]), heldSheetUp ?? "-")
    }
    guard let leader = Self.cachedSheets().first(where: { $0.name == name }), let own = Self.sheetGrid(leader),
      let frame = Self.sheetFrame(own) else {
      return Self.heldLog("%@'s sheet could not be laid out, the app has %@", name,
        Self.cachedSheets().map(\.name).joined(separator: ", "))
    }
    sheets.take(["frame": frame, "radius": own.radius, "elements": SheetGrid.shifted(own)])
    heldSheetUp = name
    Self.heldLog("%@'s sheet shows", name)
  }

  fileprivate func heldHideSheet(_ name: String) {
    guard heldSheetUp == name else { return }
    heldSheetUp = nil
    sheets.take(["hide": true])
  }

  // MARK: The hold that shows a sheet, step 8.6e1

  /// Whether the app shows a modifier leader's sheet on the hold, migration.toml's sheetHoldInApp,
  /// only where the app catalog keys apps, as sheetsLaidInApp, since the sheet shown is the app's own.
  nonisolated static func sheetHoldInApp() -> Bool {
    configTOML("migration.toml")?["sheetHoldInApp"] as? Bool == true && keySwitches().appCatalog
  }
  /// root/compose.lua's policy.chord.holdDelay, how long a leader is held before its sheet shows.
  nonisolated static let sheetHoldDelay = 0.6
  /// How often the live modifiers are asked while a sheet is up, lib/leader/triggers/modifier.lua's.
  static let sheetPollInterval = 0.25
  /// Every sheet leader's set of real modifiers, from the keymap the sheets were built with.
  static var sheetLeaderMods: [String: Set<Mod>] = [:]
  private var sheetHold = SheetHold(leaders: [:])
  /// The leaders the app asked to show the sheet of, and those it holds now, the two met.
  private var sheetHoldWanted: Set<String> = []
  private var sheetHoldOwned: Set<String> = []
  private var sheetArmTimer: Timer?
  private var sheetPollTimer: Timer?
  /// Hammerspoon's answer, as a hold began, whether one of its lists is open, by leader.
  private var sheetListOpen: [String: Bool] = [:]

  /// The leaders of a release whose sheet the app may show: switched on, a sheet the app lays out,
  /// and held as a set of modifiers.
  fileprivate func sheetHoldNames(_ names: [String]) -> [String] {
    guard Self.sheetHoldInApp() else { return [] }
    let shown = Set(Self.cachedSheets().map(\.name))
    return names.filter { shown.contains($0) && !(Self.sheetLeaderMods[$0]?.isEmpty ?? true) }
  }
  /// A release of these leaders, the app showing the sheet of those taken and of no other of them.
  fileprivate func sheetHoldTaken(_ released: [String], _ taken: [String]) {
    sheetHoldWanted.subtract(released)
    sheetHoldWanted.formUnion(taken)
    sheetHoldRefresh()
  }
  fileprivate func sheetHoldGiven(_ names: [String]) {
    sheetHoldWanted.subtract(names)
    sheetHoldRefresh()
  }
  fileprivate func sheetHoldHeld(_ leaders: Set<String>) {
    sheetHoldOwned = leaders
    sheetHoldRefresh()
  }
  private func sheetHoldRefresh() {
    var leaders: [String: Set<Mod>] = [:]
    for name in sheetHoldWanted.intersection(sheetHoldOwned) { leaders[name] = Self.sheetLeaderMods[name] }
    guard leaders != sheetHold.leaders else { return }
    // A leader given back takes down the sheet the app put up for it.
    if let up = sheetHold.shown, leaders[up] == nil { sheetHoldApply([.hide]) }
    sheetHold = SheetHold(leaders: leaders)
    sheetArmTimer?.invalidate()
    // Which leaders the app shows the sheet of on the hold, ~/.olm/run/sheet-hold.json, so a look from
    // outside the app reads it, as keys-owned.json says what it holds.
    let doc: [String: Any] = ["leaders": leaders.keys.sorted(), "updated": ISO8601DateFormatter().string(from: Date())]
    if let data = try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys]) {
      try? data.write(to: olm.appendingPathComponent("run/sheet-hold.json"), options: .atomic)
    }
  }

  fileprivate func sheetHoldHeard(_ event: KeyEvent) {
    guard !sheetHold.leaders.isEmpty else { return }
    switch event.kind {
    case .flags: sheetHoldApply(sheetHold.flags(event.mods))
    case .down: sheetHoldApply(sheetHold.keyDown())
    case .up: break
    }
  }

  private static func liveMods() -> Set<Mod> { KeyEvent.live() }

  private func sheetHoldApply(_ effects: [SheetHold.Effect]) {
    for effect in effects {
      switch effect {
      case .arm(let name):
        sheetArmTimer?.invalidate()
        sheetListOpen[name] = nil
        // Asked now, so the answer is back long before the delay passes.
        let bridge = self.bridge
        Task { [weak self] in
          let answer = try? await bridge.request("sheetHold", .object(["leader": .string(name)]))
          await MainActor.run { self?.sheetListOpen[name] = answer?["listOpen"].bool ?? false }
        }
        sheetArmTimer = Timer.scheduledTimer(withTimeInterval: Self.sheetHoldDelay, repeats: false) { [weak self] _ in
          MainActor.assumeIsolated {
            guard let self else { return }
            let allowed = !self.stage.isOpen && self.sheetListOpen[name] != true
            self.sheetHoldApply(self.sheetHold.fired(name, live: Self.liveMods(), allowed: allowed))
          }
        }
      case .disarm:
        sheetArmTimer?.invalidate()
        sheetArmTimer = nil
      case .show(let name):
        guard let leader = Self.cachedSheets().first(where: { $0.name == name }), let own = Self.sheetGrid(leader),
          let frame = Self.sheetFrame(own) else {
          sheetHold.dropped()
          continue
        }
        sheets.take(["frame": frame, "radius": own.radius, "elements": SheetGrid.shifted(own)])
        sheetPollTimer?.invalidate()
        sheetPollTimer = Timer.scheduledTimer(withTimeInterval: Self.sheetPollInterval, repeats: true) { [weak self] _ in
          MainActor.assumeIsolated {
            guard let self else { return }
            self.sheetHoldApply(self.sheetHold.poll(live: Self.liveMods()))
          }
        }
      case .hide:
        sheetPollTimer?.invalidate()
        sheetPollTimer = nil
        sheets.take(["hide": true])
      }
    }
  }

  /// A sheet centred in the visible frame of the screen Olm's placement picks, lib/panel.lua's centred
  /// panel, in Hammerspoon's screen space, measured from the top of the primary screen.
  static func sheetFrame(_ own: SheetGrid.Built) -> [String: Double]? {
    let mode = (savedValues()["placement"] as? String)
      ?? ((configTOML("settings.toml")?["overlayDisplay"] as? [String: Any])?["mode"] as? String) ?? "cursor"
    guard let screen = SheetLook.screen(mode), let primary = NSScreen.screens.first?.frame.height else { return nil }
    let vf = screen.visibleFrame
    let w = own.w + 2 * own.pad, h = own.h + 2 * own.pad
    return ["x": vf.minX + (vf.width - w) / 2, "y": primary - vf.maxY + (vf.height - h) / 2, "w": w, "h": h]
  }

  /// Step 8.6d4. Whether the app draws its own cheat sheets, migration.toml's sheetsLaidInApp, only
  /// where the app catalog keys apps, since the app toggler's rows are otherwise the sheet's apps.
  @MainActor static func sheetsLaidInApp() -> Bool {
    configTOML("migration.toml")?["sheetsLaidInApp"] as? Bool == true && keySwitches().appCatalog
  }

  /// Every leader's sheet model, kept while keymap.toml, machine/apps.toml, settings.toml and the
  /// settings store in use are unchanged. Whether an app runs is asked at each show.
  @MainActor static var sheetCache: (stamp: [Date?], leaders: [SheetModel.Leader])?
  /// The widths a sheet measured, kept across shows, since its labels seldom change.
  static let sheetMeasure = PaneMeasure()
  @MainActor static var runningNow: Set<String> = []
  /// The leaders whose sheet the shadow has written once this launch, so a match is said once a leader.
  @MainActor static var sheetsSaid: Set<String> = []

  @MainActor static func cachedSheets() -> [SheetModel.Leader] {
    let config = home.appendingPathComponent(".config/olm")
    let files = [config.appendingPathComponent("keymap.toml"), config.appendingPathComponent("machine/apps.toml"),
      config.appendingPathComponent("settings.toml"), settingsInApp() ? appStorePath : hammerspoonStore]
    let stamp = files.map { (try? FileManager.default.attributesOfItem(atPath: $0.path))?[.modificationDate] as? Date }
    if let cache = sheetCache, cache.stamp == stamp { return cache.leaders }
    let leaders = appSheets()
    sheetCache = (stamp, leaders)
    return leaders
  }

  /// One sheet notification: a hide passes on, a show is laid out by the app for its leader, drawn as
  /// the app's own where sheetsLaidInApp says so and as Hammerspoon's otherwise, and the two compared
  /// after it is up, into log/shadow-sheets.jsonl, every difference and the first match of a leader.
  @MainActor static func takeSheet(_ params: Any, into host: SheetHost) {
    guard let sent = params as? [String: Any], sent["hide"] as? Bool != true,
      let leader = sent["leader"] as? String else { return host.take(params) }
    let laid = sheetsLaidInApp()
    // With the switch off Hammerspoon's sheet goes up first, and the app's own is laid out after.
    if !laid { host.take(sent) }
    let box = UncheckedSendable(sent)
    let work = {
      runningNow = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
      let own = cachedSheets().first { $0.name == leader }.flatMap { sheetGrid($0) }
      if laid {
        var drawn = box.value
        if let own, let f = box.value["frame"] as? [String: Any], let x = f["x"] as? Double, let y = f["y"] as? Double,
          let w = f["w"] as? Double, let h = f["h"] as? Double {
          // Hammerspoon still places the panel, so the app's own is centred where its panel was.
          let ow = own.w + 2 * own.pad, oh = own.h + 2 * own.pad
          drawn["frame"] = ["x": x + (w - ow) / 2, "y": y + (h - oh) / 2, "w": ow, "h": oh]
          drawn["radius"] = own.radius
          drawn["elements"] = SheetGrid.shifted(own)
        }
        host.take(drawn)
      }
      let differences = own.map { SheetGrid.differences(sent: box.value, own: $0) } ?? ["the app has no sheet for this leader"]
      guard !differences.isEmpty || !sheetsSaid.contains(leader) else { return }
      sheetsSaid.insert(leader)
      appendLine(["at": ISO8601DateFormatter().string(from: Date()), "leader": leader,
        "drawn": laid && own != nil ? "app" : "hammerspoon",
        "elements": (box.value["elements"] as? [Any])?.count ?? 0, "differences": differences],
        to: olm.appendingPathComponent("log/shadow-sheets.jsonl"))
    }
    if laid { work() } else { DispatchQueue.main.async { MainActor.assumeIsolated { work() } } }
  }

  /// Whether a sheet row's gate is open, the predicates Hammerspoon answers for a sheet, an unknown
  /// name open as the sheet host takes it.
  @MainActor static func sheetGate(_ when: String?) -> Bool {
    switch when {
    case nil: return true
    case "multipleDisplays": return NSScreen.screens.count > 1
    case "olmAppLauncher": return true
    default: return true
    }
  }

  /// When launcherkeys.json was last compared, so a timer that finds it unchanged does nothing.
  nonisolated(unsafe) static var barsShadowStamp: Date?

  /// Step 8.6b. Every list's keys document worked out by the app, ListShare, compared with each
  /// ~/.olm/run/<tool>keys.json the last load of Hammerspoon wrote, value for value, pictures aside,
  /// one line in ~/.olm/log/shadow-bars.jsonl. Run when launcherkeys.json has changed since the last
  /// check, which every load rewrites, or always when forced. The app still reads Hammerspoon's files.
  nonisolated static func shadowBars(force: Bool = false) {
    let run = olm.appendingPathComponent("run")
    let url = run.appendingPathComponent("launcherkeys.json")
    let stamp = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    guard force || stamp != barsShadowStamp else { return }
    barsShadowStamp = stamp
    guard stamp != nil else { return }
    let launcher = (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any]
    let inputs = barInputs(title: (launcher?["bar"] as? [String: Any])?["title"] as? String)
    let shadow = ListShare.shadow(inputs, run: run)
    var entry: [String: Any] = ["at": ISO8601DateFormatter().string(from: Date()), "compared": shadow.compared.count,
      "differences": shadow.differences.values.reduce(0) { $0 + $1.count }]
    if !shadow.stale.isEmpty { entry["stale"] = shadow.stale }
    if !shadow.differences.isEmpty { entry["lines"] = Array(shadow.differences.keys.sorted().flatMap { shadow.differences[$0]! }.prefix(60)) }
    NSLog("Olm bars shadow: %d list(s) compared, %d differ", shadow.compared.count, shadow.differences.count)
    appendLine(entry, to: olm.appendingPathComponent("log/shadow-bars.jsonl"))
  }

  /// One JSON line added to a log file, the folder made when missing.
  nonisolated static func appendLine(_ entry: [String: Any], to log: URL) {
    guard var line = try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys]) else { return }
    line.append(0x0A)
    try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let h = try? FileHandle(forWritingTo: log) {
      h.seekToEndOfFile()
      h.write(line)
      try? h.close()
    } else {
      try? line.write(to: log)
    }
  }

  /// Step 8.4b, docs/DESIGN-APP-SETTINGS.md under 8.4. The settings the app works out itself, its
  /// declarations, its plugins and the defaults read from ~/.config/olm, over the values saved today,
  /// compared with the share Hammerspoon wrote each time the window reads it, every difference a line
  /// in ~/.olm/log/shadow-settings.jsonl. The store is in memory, so nothing is written until the flip.
  /// Step 8.4d. Every setting the app's window shows, over store, built by the app alone: the
  /// declarations and defaults from ~/.config/olm, the look's rows, each plugin's shortcuts on the
  /// leader its role lands on in the app's keymap, and a plugin setting naming a switch in liveWhen live
  /// while migration.toml has it on, as the bridge's switchOn answers Hammerspoon.
  nonisolated static func appSettings(_ store: SettingsStore, log: @escaping (String) -> Void) -> SettingsInstance {
    let keymap = AppKeymap.config(keymapFile: configTOML("keymap.toml"), machineApps: configTOML("machine/apps.toml"))
    let made = AppKeymap.build(keymap: keymap, values: store.values(), keycodes: KeyCodeTable.live())
    var roles = ["app": "HYPER", "window": "META"]
    for (role, name) in made.config.roles where role != "list" { roles[role] = name }
    let settings = AppSettings.build(store: store, files: { configTOML($0 + ".toml") }, keymap: keymap, roles: roles, log: log)
    LookModel.declareSettings(settings, typography: context.config.flatMap {
      try? String(contentsOf: $0.appendingPathComponent("typography.toml"), encoding: .utf8)
    }, icons: configTOML("icons.toml"))
    // host/bridge's SWITCHES, the three a setting may name.
    let migration = configTOML("migration.toml") ?? [:]
    settings.liveWhen { ["appCatalog", "windowsInApp", "appToggler"].contains($0) && migration[$0] as? Bool == true }
    return settings
  }

  /// The share the window draws from the app's own settings, with what each page draws beside a row.
  nonisolated static func appShare(_ settings: SettingsInstance) -> [String: Any] {
    settings.share(extra: AppSettings.extra(settings, files: { configTOML($0 + ".toml") }))
  }

  nonisolated static func shadowSettings() {
    let run = olm.appendingPathComponent("run/settings.json")
    guard let data = try? Data(contentsOf: run),
      let theirs = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
    let given = (try? JSONSerialization.data(withJSONObject: ["values": savedValues()])) ?? Data()
    let store = SettingsStore(path: "memory", read: { _ in given }, write: { _, _ in true })
    var said: [String] = []
    let settings = appSettings(store, log: { said.append($0) })
    let lines = AppSettings.differences(app: appShare(settings), hammerspoon: theirs)
    var entry: [String: Any] = ["at": ISO8601DateFormatter().string(from: Date()), "differences": lines.count]
    if !lines.isEmpty { entry["lines"] = lines }
    if !said.isEmpty { entry["said"] = said }
    NSLog("Olm settings shadow: %d difference(s) from Hammerspoon's share", lines.count)
    let log = olm.appendingPathComponent("log/shadow-settings.jsonl")
    guard var line = try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys]) else { return }
    line.append(0x0A)
    try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let h = try? FileHandle(forWritingTo: log) {
      h.seekToEndOfFile()
      h.write(line)
      try? h.close()
    } else {
      try? line.write(to: log)
    }
  }

  /// Step 8.3c, docs/DESIGN-APP-KEYMAP.md. The app's own keymap compared with the rows Hammerspoon
  /// shares for the same actions, each time the keys are taken while it still writes keymap.json, a
  /// difference a shadow line.
  @MainActor static func shadowKeymap(_ share: Keymap) {
    KeymapShadow.compare(keymap: AppKeymap.config(keymapFile: configTOML("keymap.toml"), machineApps: configTOML("machine/apps.toml")),
      values: savedValues(), share: share, keycodes: KeyCodeTable.live(), log: olm.appendingPathComponent("log"),
      say: { NSLog("%@", $0) })
  }

  /// The switches of the move into the app the keys follow, read by the app from migration.toml as
  /// Hammerspoon reads them, step 8.3d, so taking the keys reads nothing Hammerspoon wrote.
  struct KeySwitches {
    var appKeys: [String] = []
    var windowsInApp = false
    var appCatalog = false
    var launcherFlip = false
    var serves: Set<String> = []
    /// Whether the app runs a chosen catalog row itself, step 9.2b3b.
    var catalogInApp = false
    /// Whether a press on an app is the app's, step 6.2.
    var appToggler = false
    /// Whether the app claims its own keys while Hammerspoon is not running, step 9.2d1.
    var keysAlone = false
  }

  nonisolated static func keySwitches() -> KeySwitches {
    let m = configTOML("migration.toml") ?? [:]
    var out = KeySwitches()
    out.appKeys = (m["appKeys"] as? [Any] ?? []).compactMap { ($0 as? String)?.lowercased() }
    out.windowsInApp = m["windowsInApp"] as? Bool ?? false
    out.appCatalog = m["appCatalog"] as? Bool ?? false
    out.launcherFlip = m["launcherFlip"] as? Bool ?? false
    out.serves = Set((m["serves"] as? [Any] ?? []).compactMap { ($0 as? String)?.lowercased() })
    out.catalogInApp = m["catalogInApp"] as? Bool ?? false
    out.appToggler = m["appToggler"] as? Bool ?? false
    out.keysAlone = m["keysAlone"] as? Bool ?? false
    return out
  }

  /// Whether the app runs an action of its own keymap itself now, step 8.3d. A window key once the
  /// windowsInApp switch is on and the app may act, a list's open key where the app shows that list,
  /// the launcher's where Hyper and Space opens the app's launcher. Every other row, the launcher's
  /// lock among them, stays Hammerspoon's key.
  nonisolated static func runsItself(_ id: String, _ switches: KeySwitches) -> Bool {
    if let action = WindowShadow.action(id) {
      guard switches.windowsInApp, AppFocus.allowed, let settings = windowSettings() else { return false }
      return WindowRun.runs(action, settings)
    }
    if id == "launcher.open" { return switches.launcherFlip }
    if id.hasSuffix(".open") { return switches.serves.contains(String(id.dropLast(".open".count)).lowercased()) }
    // A served tool's inApp action and a System Settings pane, step 9.2d2.
    return CatalogRun.keyURL(id, serves: switches.serves, screen: nil) != nil
  }

  /// The olm:// URL an open key of the app's own keymap opens, the one Hammerspoon's served key sent,
  /// with Olm's placement choice read at the press, nil for any other row.
  nonisolated static func openURL(_ id: String) -> URL? {
    guard id.hasSuffix(".open") else {
      let mode = (savedValues()["placement"] as? String)
        ?? ((configTOML("settings.toml")?["overlayDisplay"] as? [String: Any])?["mode"] as? String)
      return CatalogRun.keyURL(id, serves: keySwitches().serves, screen: mode).flatMap(URL.init(string:))
    }
    let tool = String(id.dropLast(".open".count)).lowercased()
    guard tool.range(of: "^[a-z][a-z0-9]*$", options: .regularExpression) != nil else { return nil }
    let mode = (savedValues()["placement"] as? String)
      ?? ((configTOML("settings.toml")?["overlayDisplay"] as? [String: Any])?["mode"] as? String)
    let screen = mode.flatMap { $0.range(of: "^[A-Za-z]+$", options: .regularExpression) != nil ? "screen=\($0)&" : nil } ?? ""
    return URL(string: "olm://\(tool)?\(screen)query=")
  }

  /// The keymap the app binds, step 8.3d: its own, built from its defaults, keymap.toml's [app] side,
  /// the machine's app keys and Olm Settings' keys and leaders, keeping the rows it runs itself.
  @MainActor static func ownKeymap(_ switches: KeySwitches) -> Keymap {
    let keycodes = KeyCodeTable.live()
    let made = AppKeymap.build(keymap: AppKeymap.config(keymapFile: Self.configTOML("keymap.toml"),
      machineApps: configTOML("machine/apps.toml")), values: savedValues(), keycodes: keycodes)
    var keymap = AppKeymap.keymap(made, keycodes: keycodes, runs: { runsItself($0, switches) })
    // What serving a held key needs of each leader, step 8.6e3, and the remap the allocation answered.
    heldLeaderFacts = Dictionary(made.config.leaders.map { l in
      (l.name.lowercased(), HeldFacts(key: l.key as? String, driven: l.policy["drivenRepeat"] as? Bool == true,
        sheet: !KeymapReader.isNil(l.policy["sheet"]) && l.policy["sheet"] as? Bool != false))
    }, uniquingKeysWith: { a, _ in a })
    heldAllocation = made.config.allocation
    keymap.appKeys = switches.appKeys
    keymap.windowsInApp = switches.windowsInApp
    keymap.appCatalog = switches.appCatalog
    return keymap
  }

  static func settingsService(_ bridge: Bridge) -> SettingsService {
    let teller = Self.teller(bridge)
    return SettingsService(change: { id, value, reset in
      // A plugin the app runs keeps its settings in the app's own store, never Hammerspoon's.
      if id.hasPrefix(ExternalPlugins.prefix) {
        let why = ExternalPlugins.change(id, value, reset: reset)
        return SettingAnswer(ok: why == nil, why: why, share: ExternalPlugins.merged(currentShare()))
      }
      // Step 8.4d2. Checked and saved by the app, then told to Hammerspoon, which still applies what
      // it runs for the app until 9.2. The window draws what the app holds.
      if settingsInApp() {
        let settings = appSettings(appStore(), log: { NSLog("%@", $0) })
        let (ok, why) = settings.change(id, reset ? nil : value.any)
        guard ok else { return SettingAnswer(ok: false, why: why, share: ExternalPlugins.merged(currentShare())) }
        if id == AppCatalog.settingId || id == AppCatalog.modeId { retakeKeys?() }
        let share = ExternalPlugins.merged(currentShare())
        Task { await teller.tell(id, value: JSON(value.any), reset: reset) }
        return SettingAnswer(ok: true, why: nil, share: share)
      }
      do {
        let answer = try await bridge.request("setting", .object(["id": .string(id), "value": JSON(value.any),
          "reset": .bool(reset)]))
        guard case .object(let o) = answer else { return SettingAnswer(ok: false, why: "was answered oddly", share: nil) }
        let share = o["share"].flatMap { try? JSONSerialization.data(withJSONObject: $0.any) }.flatMap(SettingsShare.parse)
        let ok = o["ok"] == .bool(true)
        if ok, id == AppCatalog.settingId || id == AppCatalog.modeId { retakeKeys?() }
        return SettingAnswer(ok: ok, why: o["why"]?.string, share: share.flatMap { ExternalPlugins.merged($0) })
      } catch {
        return SettingAnswer(ok: false, why: "was not changed, Hammerspoon did not answer (\(error))", share: nil)
      }
    }, done: {
      guard settingsInApp() else {
        _ = try? await bridge.request("settingsDone", .object([:]))
        return
      }
      // The keys and leaders saved are taken here too, so they apply with Hammerspoon not running.
      retakeKeys?()
      await teller.done()
    }, importValues: { data in
      if settingsInApp() {
        guard let values = try? JSONSerialization.jsonObject(with: data) else { return (["values"], nil) }
        let settings = appSettings(appStore(), log: { NSLog("%@", $0) })
        let refused = settings.importing(values) { settings.change($0, $1) }.map { r in
          (r["id"] ?? "") + ((r["why"]).map { " " + $0 } ?? "")
        }
        retakeKeys?()
        await teller.catchUp(force: true)
        return (refused, ExternalPlugins.merged(currentShare()))
      }
      guard let values = JSON.decode(data),
        let answer = try? await bridge.request("settingsImport", .object(["values": values])),
        case .object(let o) = answer else { return (["values"], nil) }
      let refused = (o["refused"]?.array ?? []).compactMap { r -> String? in
        guard let id = r["id"].string else { return nil }
        return id + (r["why"].string.map { " " + $0 } ?? "")
      }
      let share = o["share"].flatMap { try? JSONSerialization.data(withJSONObject: $0.any) }.flatMap(SettingsShare.parse)
      return (refused, share.flatMap { ExternalPlugins.merged($0) })
    })
  }

  /// The one teller of the window's changes to Hammerspoon, step 8.4d2, made on first asking.
  static var settingsTeller: SettingsTeller?
  static func teller(_ bridge: Bridge) -> SettingsTeller {
    if let t = settingsTeller { return t }
    let t = SettingsTeller(bridge: bridge)
    settingsTeller = t
    return t
  }

  override init() {
    // OLM_DEMO_DOWNLOAD=0.6 stands Download still at that fraction, to look at the meter.
    let demo = ProcessInfo.processInfo.environment["OLM_DEMO_DOWNLOAD"].flatMap(Double.init)
    let fileSearch = FileSearchSource(context: context, asksAccess: true,
      frecency: FileSearchSource.frecency(context), cloud: demo.map { CloudFiles.demo(fraction: $0) } ?? .system,
      build: FileSearchSource.indexBuild(context))
    // The shadow's launcher, Hammerspoon's whole list, which the launcher in use is compared with,
    // step 6.1, docs/DESIGN-APP-LAUNCHER.md.
    let launcher = BridgedLauncher(bridge: bridge)
    // File Search's row and its typed word push the app's own file search over the launcher, step
    // 3.3e, the same source its own key opens.
    // Keep Awake, step 4.4, one for the app's life since its session outlives the list, restored at
    // launch. Its key, its launcher row and its typed word open it here once plugins.toml's
    // serves names caffeinate.
    let keepAwake = KeepAwake(store: olm.appendingPathComponent("state/caffeinate"))
    self.keepAwake = keepAwake
    // Menu Search, its key, its typed words and its list here once plugins.toml's serves names
    // menuSearch, docs/DESIGN-APP-MENU-SEARCH.md.
    let menuSearch = MenuSearch(context: context)
    // Workspaces, step 6.4b, docs/DESIGN-APP-WORKSPACES.md, its launcher row and its typed words
    // ws and layout opening it here once migration.toml's serves names workspaces, step 6.4d. An
    // apply's report goes to Hammerspoon's toast until stage 8.
    let workspaces = Workspaces(report: { shown in
      Messages.report(title: shown.title, rows: shown.rows.map {
        ToastLayout.Row(bundle: $0.bundle, label: $0.label, detail: $0.detail, dim: $0.dim)
      })
    })
    // Clipboard History, step 6.5d, docs/DESIGN-APP-CLIPBOARD.md, its key, its launcher rows, Append
    // Copy, Paste Next and its capture the app's once migration.toml's serves names clipboard, step
    // 6.5f. A message goes to Hammerspoon's toast until stage 8.
    let session = CBSession(engine: Paster.shared, notify: { text in
      Messages.say(text)
    }, frontmost: { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }, folder: { CBPasting.finderFolder() })
    clipboardSession = session
    let clipboard = Clipboard(cache: context.cache, notify: { text in
      Messages.say(text)
    }, accumulator: { await MainActor.run { session.accumulator() } })
    // The Emoji & Symbol Picker, step 6.6c, docs/DESIGN-APP-EMOJI.md, the dataset the bundle carries
    // and the pick memory Hammerspoon's list shares, its key, its launcher row and e, em and emoji
    // opening it here once migration.toml's serves names emoji, step 6.6d.
    let emoji = Emoji(dataset: context.resources.appendingPathComponent("emoji/data.lua"))
    // Input Sources, step 6.8c, docs/DESIGN-APP-INPUT-SOURCES.md, Text Input Sources and the order
    // Hammerspoon's list shares, Previous Input Source's name said on Hammerspoon's toast until stage 8.
    let inputSources = InputSources(notify: { text in
      Messages.say(text)
    })
    self.inputSources = inputSources
    // Text Case, step 6.9c, docs/DESIGN-APP-TEXT-CASE.md, the selection read through accessibility or
    // by a Command C Paster puts back, pasted through Paster as the emoji picker pastes, and the order
    // Hammerspoon's list shares.
    let textCase = TextCase(system: TCSystem(
      copySelection: {
        await withCheckedContinuation { done in
          Task { @MainActor in Paster.shared.copySelection { done.resume(returning: $0) } }
        }
      },
      paste: { text in
        await MainActor.run { _ = Paster.shared.paste(.text(text), restoreTo: Paster.shared.snapshot()) }
      }))
    self.textCase = textCase
    // Display Profiles, step 7.1c, docs/DESIGN-APP-DISPLAY-PROFILES.md, the captured profiles in
    // ~/.config/olm/displayProfiles.json, keyed by this Mac's LocalHostName as the Lua store keys them,
    // and the curated ones in this machine's displays.toml.
    let host = DPStore.localHostName()
    let displayStore = host.flatMap { h in context.config.map { DPStore(url: $0.appendingPathComponent("displayProfiles.json"), host: h) } }
    let curatedURL = context.config?.appendingPathComponent("machine/displays.toml")
    let curated: @Sendable () -> [DPProfile] = { curatedURL.map { DPCurated.read($0, host: host) } ?? [] }
    displayEngine = DPEngine(system: .live(), profiles: { DisplayProfiles.merged(curated: curated(), store: displayStore) })
    displayProfiles = DisplayProfiles(engine: displayEngine, store: displayStore, curated: curated)
    // VPN, step 7.3c, docs/DESIGN-APP-VPN.md, its key, its launcher row, v and vpn opening it here once
    // migration.toml's serves names vpn, step 7.3d. Its state and its order are the files under
    // ~/.olm/data/vpn that Hammerspoon's list reads and writes too.
    let vpn = Vpn()
    // Wi-Fi, step 7.4c, docs/DESIGN-APP-WIFI.md, its launcher row, wi and wifi opening it here since
    // migration.toml's serves names wifi, step 7.4d. A failed join is said on Hammerspoon's toast
    // until stage 8, as Input Sources says its name.
    let wifi = Wifi(notify: { text in
      Messages.say(text)
    })
    // Audio Devices and Volume, step 7.5, docs/DESIGN-APP-AUDIO.md, their launcher rows, au, audio and
    // vol opening them here since migration.toml's serves names audio and volume, step 7.5d.
    let audio = Audio()
    let volume = Volume()
    // Dock, step 7.6, docs/DESIGN-APP-DOCK.md, its launcher row, d and dock opening it here since
    // migration.toml's serves names dockAutoHide, step 7.6c.
    let dock = Dock()
    // Speed Test, step 7.7b, docs/DESIGN-APP-SPEEDTEST.md, its launcher row, st and speed opening it here
    // since migration.toml's serves names speedtest, step 7.7c. Its history is the file under
    // ~/.olm/data/speedtest that Hammerspoon's list reads and writes too.
    let speedTest = SpeedTest()
    // Local Servers, step 7.8b, docs/DESIGN-APP-PROCESSES.md, its launcher row opening it here since
    // migration.toml's serves names processes, step 7.8c. Its policy is processes.toml in the person's
    // config, and a stop's outcome is said on Hammerspoon's toast until stage 8, as Wi-Fi says its own.
    let processes = Processes(config: context.config, notify: { text in
      Messages.say(text)
    })
    // Obsidian, step 7.9b, docs/DESIGN-APP-OBSIDIAN.md, its launcher row opening it here since
    // migration.toml's serves names obsidian, step 7.9c. The notes opened here are the recency.json under
    // ~/.olm/data/obsidian that Hammerspoon's list reads and touches too.
    let obsidian = Obsidian()
    // Browser tabs, step 7.10c, docs/DESIGN-APP-BROWSERTABS.md, its key, its launcher row, t and tabs
    // opening it here since migration.toml's serves names browserTabs, step 7.10d. The tabs opened here
    // and the Browsers switches are the files under ~/.olm/data/browserTabs Hammerspoon's list shares.
    let browserTabs = BrowserTabs(browsers: Self.browserTabsBrowsers(), defaults: Self.browserTabsBrowsers().map(\.bundleID),
      system: BTLiveSystem(scripts: context.resources.appendingPathComponent("browsertabs")))
    // The Olm Keys page, step 9.2c2b, its rows worked out from the app's own keymap at each open.
    let keysList = KeysList(rows: { await MainActor.run { KeyPage.rows(Self.ownKeyPage()) } })
    let natives: [String: any ListSource] = [KeysList.id: keysList, fileSearch.manifest.name: fileSearch, keepAwake.manifest.name: keepAwake,
      menuSearch.manifest.name: menuSearch, Workspaces.id: workspaces, Clipboard.id: clipboard, Emoji.id: emoji,
      InputSources.id: inputSources, TextCase.id: textCase, DisplayProfiles.id: displayProfiles, Vpn.id: vpn, Wifi.id: wifi,
      Audio.id: audio, Volume.id: volume, Dock.id: dock, SpeedTest.id: speedTest,
      Processes.id: processes, Obsidian.id: obsidian, BrowserTabs.id: browserTabs]
    let shownLauncher = BridgedLauncher(bridge: bridge, shown: true, natives: natives)
    self.shownLauncher = shownLauncher
    // The launcher a person opens since step 6.1, its catalog built in the app and only the typed rows
    // asked of Hammerspoon, or the whole list asked as before while the launcherCatalog switch is off.
    let typedLauncher = BridgedLauncher(bridge: bridge, shown: true, typed: true, natives: natives)
    self.typedLauncher = typedLauncher
    let plugins = PluginHost(bridge: bridge)
    self.plugins = plugins
    let inUse = NativeLauncher(inner: typedLauncher, fallback: shownLauncher, run: context.run,
      externals: { PluginHost.launcherRows() }, external: { id in await plugins.source(id) },
      sizes: Self.sizeHooks(),
      // The Text Case row says whether there is a selection to recase, read at each open, step 6.9c.
      details: [TextCase.id: { await textCase.launcherDetail() }],
      // The launcher's own recency and query memory, step 9.2b3a, compared with Hammerspoon's at each open.
      memory: olm.appendingPathComponent("state/launcher-memory.json"),
      memoryCompared: { picks, differences in Self.logMemoryShadow(picks: picks, differences: differences) },
      // A chosen catalog row run here once catalogInApp is on, and each pick's plan logged beside what
      // Hammerspoon did until then, step 9.2b3b.
      runs: Runs(
        on: { Self.keySwitches().catalogInApp },
        here: {
          let switches = Self.keySwitches()
          return (serves: switches.serves,
            window: { name in
              guard switches.windowsInApp, AppFocus.allowed, let settings = Self.windowSettings() else { return false }
              return WindowRun.runs(name, settings)
            },
            apps: switches.appToggler && AppFocus.allowed)
        },
        run: { plan in await Self.runOnDelegate(plan) },
        log: { key, plan, effects, disagreement in Self.logRunShadow(key: key, plan: plan, effects: effects, disagreement: disagreement) },
        aliases: { Self.personAliases() }),
      // The whole catalog built here while catalogInApp is on, step 9.2d4, so the launcher needs no file
      // Hammerspoon wrote, the share then read only by the catalog shadow.
      own: { await MainActor.run { Self.keySwitches().catalogInApp ? Self.ownShare() : nil } })
    // Passed through a tee, so each answer it settles on once typing pauses is compared with what
    // Hammerspoon's whole list would have been. A list a typed word handed over is left out.
    let compared = ShadowTee(inUse) { [searcher] query, answer, level in
      guard answer.handOver == nil else { return }
      let ranked = await searcher.rank(answer, query: query, level: level)
      let kept = ranked.rows.filter { !$0.pinned && !$0.fromQuery && !$0.fallback }
      let keys = await inUse.remembered(kept)
      let claimed = await inUse.claimed
      await MainActor.run { CatalogCompare.shadow?.settled(query: query, keys: keys, status: answer.status, claimed: claimed) }
    }
    sources = [KeysList.id: keysList, fileSearch.manifest.name: fileSearch, keepAwake.manifest.name: keepAwake, menuSearch.manifest.name: menuSearch,
      shownLauncher.manifest.name: compared, Workspaces.id: workspaces, Clipboard.id: clipboard, Emoji.id: emoji,
      InputSources.id: inputSources, TextCase.id: textCase, DisplayProfiles.id: displayProfiles, Vpn.id: vpn, Wifi.id: wifi,
      Audio.id: audio, Volume.id: volume, Dock.id: dock, SpeedTest.id: speedTest,
      Processes.id: processes, Obsidian.id: obsidian, BrowserTabs.id: browserTabs]
    // The shadow answers on a source of its own, so a list a person has open is never touched.
    let shadowed = FileSearchSource(context: context)
    shadows = [shadowed.manifest.name: Shadow(tool: shadowed.manifest.name, source: shadowed,
      searcher: searcher, run: context.run, log: olm.appendingPathComponent("log"),
      skip: { FileSearchSource.shadowSkip($0, settings: .read(from: context.run, config: context.config)) })]
    bridgedLauncher = launcher
    nativeLauncher = inUse
    launcherShadow = Shadow(tool: launcher.manifest.name, source: launcher, searcher: searcher,
      run: context.run, log: olm.appendingPathComponent("log"), skip: { _ in nil },
      named: { await launcher.remembered($0) }, toldAs: "app", answeredAs: "lua")
    Self.CatalogCompare.shadow = launcherShadow
    super.init()
  }

  /// Opened again from Spotlight, Finder or the open command while it runs, the app shows its settings,
  /// since it has no window, Dock icon or menu bar item to show otherwise and opening it seemed to do nothing.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    settingsWindow.show()
    return false
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    // The key table kept on the main thread, which alone may ask the layout, before any background work.
    KeyCodeTable.keepFresh()
    // Every message the app says goes through Messages, onto the app's own toasts or Hammerspoon's,
    // step 8.7. Toasts stand where a cheat sheet does, on the screen Olm's placement picks.
    // Olm Settings shows each action's key from the app's own keymap, step 9.2a.
    SettingsKeys.source = {
      let made = AppKeymap.build(keymap: AppKeymap.config(keymapFile: Self.configTOML("keymap.toml"),
        machineApps: Self.configTOML("machine/apps.toml")), values: Self.savedValues(), keycodes: KeyCodeTable.live())
      return AppKeymap.chords(made)
    }
    Messages.bridge = bridge
    Messages.host = ToastHost(tokens: { SheetLook.paneTokens() }, place: { Self.sheetFrame($0) })
    // The browsers and their profiles for Browser Switcher, found once at launch and again before
    // each link and whenever its page is shown.
    DispatchQueue.global(qos: .utility).async { Browsers.refresh() }
    // The external plugins, each built when its sources moved and loaded, off the main thread.
    plugins.start()
    // A keep awake hold kept from before, held again.
    let keepAwake = keepAwake
    Task { await keepAwake.start() }
    // LaunchServices keeps one instance for a bundle it opens, LSMultipleInstancesProhibited in
    // Info.plist. A second copy started some other way, the executable run by hand, leaves at once.
    let me = NSRunningApplication.current
    let others = NSRunningApplication.runningApplications(
      withBundleIdentifier: Bundle.main.bundleIdentifier ?? "local.olm.Olm"
    ).filter { $0.processIdentifier != me.processIdentifier }
    if !others.isEmpty {
      NSLog("Olm: another instance is running, pid %d, leaving", others[0].processIdentifier)
      NSApp.terminate(nil)
      return
    }
    // Each answer the Lua list settles on is told by a distributed notification whose object is
    // "<tool>:<id>", host/bridge's _tell, rather than olm://shadow, since running open while the
    // Lua list was up left it with no rows, found in the 1.3f trial on 2026-11-08.
    DistributedNotificationCenter.default().addObserver(self, selector: #selector(shadowNote(_:)),
      name: Notification.Name("local.olm.Olm.shadow"), object: nil, suspensionBehavior: .deliverImmediately)
    // A served key tells the running app its olm:// URL the same way, host/bridge's serves, some
    // fifty milliseconds sooner than open, measured in the 1.4a trial on 2026-11-08.
    DistributedNotificationCenter.default().addObserver(self, selector: #selector(openNote(_:)),
      name: Notification.Name("local.olm.Olm.open"), object: nil, suspensionBehavior: .deliverImmediately)
    // The tools Hammerspoon hands the app, host/bridge's serves share, kept warm while hidden.
    let sources = self.sources
    stage.keepWarm { Self.served().compactMap { sources[$0] } }
    // A served tool's own list pushed over the launcher takes its keys with it, step 3.4.
    stage.servesKeys = { Self.served().contains($0.lowercased()) }
    // List keys, step 1.4f, docs/DESIGN-APP-LIST-KEYS.md. The stage says up and down, a list verb
    // Hammerspoon's leaders heard comes back as "<tool>:<verb>", and an ask answers the state.
    // The keys in shadow, step 5.1, docs/DESIGN-APP-KEYS.md. The app hears every press, resolves it
    // against the keymap Hammerspoon compiled and pairs it with what Hammerspoon ran. A list of the
    // app's own being up leaves its presses to it. Input Monitoring is asked for once, by macOS's own
    // prompt, and the tap keeps trying until it is given.
    let keyShadow = KeyShadow(run: context.run, log: olm.appendingPathComponent("log"))
    self.keyShadow = keyShadow
    keyShadow.start()
    // The clipboard's capture, step 6.5f, docs/DESIGN-APP-CLIPBOARD.md. Where migration.toml's serves
    // names clipboard the app's monitor captures into history.json, and Hammerspoon's stands aside
    // while the app runs, host/bridge's servesNow. Otherwise it is the shadow of step 6.5c, reading
    // each copy beside Hammerspoon's, storing nothing and logging how the two compare. Read once at
    // launch, so a change to serves takes effect when the app restarts. Either way a genuine copy is
    // the append's new target and ends a walk, session.lua's noteCapture.
    if Self.keySwitches().serves.contains("clipboard") {
      let monitor = CBMonitor(withImage: true) { [weak self] capture, source, _ in
        guard case .entry(let read, let image) = capture else { return }
        self?.clipboardSession?.captured(read, image: image, sourceApp: source)
      }
      // A selection the insertion engine reads writes the pasteboard twice, and neither is a copy.
      monitor.ignore = { _ in Paster.shared.isReading }
      clipboardMonitor = monitor
      monitor.start()
    } else {
      let shadow = CBShadow(log: olm.appendingPathComponent("log"))
      let monitor = CBMonitor(withImage: false) { [weak self] capture, source, count in
        shadow.copied(capture, sourceApp: source, count: count)
        if case .entry(let e, _) = capture { self?.clipboardSession?.noteCapture(e.key ?? CBModel.key(e)) }
      }
      clipboardMonitor = monitor
      monitor.start()
    }
    // The display reads in shadow, step 7.1b, and Display Profiles' engine, 7.1c, at launch and after
    // every settled screen change, a list of it on screen asked its rows again.
    let displayShadow = displayShadow, displayEngine = displayEngine, displayProfiles = displayProfiles
    displayShadow.check("launch")
    Task { await displayEngine.reconcile(applying: Self.servesDisplays()) }
    displayWatch.onSettled { [weak self] in
      displayShadow.check("change")
      Task { @MainActor in
        await displayEngine.reconcile(applying: Self.servesDisplays())
        self?.stage.redraw(displayProfiles, hold: true)
      }
    }
    displayWatch.start()
    if !KeyTap.allowed { KeyTap.ask() }
    // Whether macOS lets the app hear the keyboard, written for the setup's grants-probe, which can
    // only ask the app, ~/.olm/state/app/grants.json.
    let grants = Grants(olm.appendingPathComponent("state/app/grants.json"))
    let keyTap = KeyTap(handle: { [weak self] event in
      keyShadow.heard(event)
      // The hold that shows a modifier leader's sheet, step 8.6e1, in the order the tap heard it.
      if event.kind != .up {
        DispatchQueue.main.async { MainActor.assumeIsolated { self?.sheetHoldHeard(event) } }
      }
      // A plain Command and V ends a Paste Next walk, the monitor's watchPaste in the Lua side.
      if event.kind == .down, event.code == 9, event.mods == [.cmd], !event.autorepeat {
        Task { @MainActor in self?.clipboardSession?.userPasted() }
      }
    }, log: { NSLog("Olm keys: %@", $0) }, report: { allowed in
      grants.tell("inputMonitoring", allowed)
    })
    self.keyTap = keyTap
    keyTap.start()
    Task { await bridge.onKeyFired { keyShadow.fired($0) } }
    // A press on an app Hammerspoon hands over, step 6.2, run on the app's own queue, and whether it
    // may, said once each session opens and again on a change. Accessibility is asked for once, by
    // macOS's own prompt, and until it is given Hammerspoon runs every press as before.
    let appFocus = appFocus
    let bridgeForApps = bridge
    // The motion every surface shares, before any of them shows, Look.applyMotion.
    applySharedMotion()
    if !appsAllowed { AppFocus.ask() }
    grants.tell("accessibility", appsAllowed)
    // Location Services, for the Wi-Fi list's names, step 7.4b. Told at once and on every change, and
    // never asked for at launch, since the prompt belongs to the moment a person asks for it.
    WFLocation.shared.onChange { grants.tell("location", $0) }
    Task {
      await bridgeForApps.onAppRun { params in
        guard let press = AppPress(params) else { return }
        // While the app keeps the catalog, its table says what a press does, not Lua's toggler.
        if AppsHeld.shared.keeps {
          appFocus.run(AppsHeld.shared.press(press.id, bundle: press.bundle))
        } else {
          appFocus.run(press)
        }
      }
      // A leader's cheat sheet Hammerspoon laid out, drawn here, step 5.2, docs/DESIGN-APP-KEYS.md.
      // Since step 8.6d4 the app lays the same leader's sheet out itself, compares the two, and draws
      // its own where sheetsLaidInApp says so.
      let sheets = self.sheets
      await bridgeForApps.onSheet { params in
        let box = UncheckedSendable(params)
        Task { @MainActor in Self.takeSheet(box.value, into: sheets) }
      }
      // The keys the app claims, step 5.3. Asked each time a session opens and each time Hammerspoon
      // says its leaders started, the keymap read afresh, and every claim dropped as the session goes.
      let windowRun = self.windowRun
      let owner = KeyOwner(words: KeyOwner.Words(
        release: { names, chords in
          var named: [String: JSON] = [:]
          for (name, combos) in chords {
            named[name] = .array(combos.map { c in
              .object(["code": .number(Double(c.code)), "mods": .array(c.mods.map(\.rawValue).sorted().map { .string($0) })])
            })
          }
          // The leaders whose sheet the app shows on the hold, step 8.6e1, while sheetHoldInApp says so.
          let sheetNames: [String] = await MainActor.run { [weak self] in self?.sheetHoldNames(names) ?? [] }
          let answer = try? await bridgeForApps.request("releaseKeys", .object(["leaders": .array(names.map { .string($0) }),
            "chords": .object(named), "sheets": .array(sheetNames.map { .string($0) })]))
          let releasedNow = Set(answer?["released"].array?.compactMap(\.string) ?? [])
          await MainActor.run { [weak self] in self?.sheetHoldTaken(names, sheetNames.filter { releasedNow.contains($0) }) }
          var lists: [String: [KeyOwner.ListCombo]] = [:]
          for (name, combos) in answer?["lists"].object ?? [:] {
            lists[name] = (combos.array ?? []).compactMap { c in
              guard let code = c["code"].number else { return nil }
              return KeyOwner.ListCombo(code: Int(code), mods: Set((c["mods"].array ?? []).compactMap { $0.string.flatMap(Mod.init(rawValue:)) }))
            }
          }
          return KeyOwner.Released(leaders: answer?["released"].array?.compactMap(\.string) ?? [], lists: lists)
        },
        reclaim: { names in
          _ = try? await bridgeForApps.request("reclaimKeys", .object(["leaders": .array(names.map { .string($0) })]))
          await MainActor.run { [weak self] in self?.sheetHoldGiven(names) }
        },
        run: { id, depth in
          // A row of the app's own keymap, step 8.3d, run here, and Hammerspoon told only so the
          // leader's sheet goes down. The owner holds only rows the app runs, so nothing goes back.
          // An app's key the app keeps, step 6.2b, run with the table's mode and place.
          if id.hasPrefix(AppCatalog.prefix) {
            let bundle = String(id.dropFirst(AppCatalog.prefix.count))
            appFocus.run(AppsHeld.shared.press(id, bundle: bundle))
            let leader = AppsHeld.shared.leader(bundle).map { JSON.string($0) } ?? .null
            await bridgeForApps.notify("keyRan", .object(["id": .string(id), "leader": leader]))
            return
          }
          // A window key, step 6.3b.
          if let action = WindowShadow.action(id), let settings = Self.windowSettings() {
            await windowRun.run(action, depth: depth, settings: settings)
            await bridgeForApps.notify("keyRan", .object(["id": .string(id)]))
            return
          }
          // A list's open key, the list opened as Hammerspoon's served key opened it.
          if let url = Self.openURL(id) {
            await MainActor.run { (NSApp.delegate as? AppDelegate)?.application(NSApp, open: [url]) }
            await bridgeForApps.notify("keyRan", .object(["id": .string(id)]))
            return
          }
          NSLog("Olm keys: %@ is not an action the app runs, so nothing ran", id)
        },
        list: { leader, code, mods, depth in
          if let local = await MainActor.run(body: { Self.ownListHook?(leader, code, mods, depth) }) { return local }
          let answer = try? await bridgeForApps.request("listKey", .object(["leader": .string(leader),
            "code": .number(Double(code)), "mods": .array(mods.map(\.rawValue).sorted().map { .string($0) }),
            "depth": .number(Double(depth))]))
          return KeyOwner.ListAnswer(ran: answer?["ran"].bool ?? false, repeats: answer?["repeats"].bool ?? false)
        }),
        gate: { name in
          guard name == "multipleDisplays" else { return true }
          var count: UInt32 = 0
          CGGetActiveDisplayList(0, nil, &count)
          return count > 1
        },
        log: { NSLog("Olm keys: %@", $0) })
      // What the app holds, ~/.olm/run/keys-owned.json, each leader with its combinations' count, so a
      // look from outside the app reads it rather than guessing.
      let ownedURL = context.run.appendingPathComponent("keys-owned.json")
      await MainActor.run {
        owner.onChange = { [weak self] held in
          self?.sheetHoldHeld(Set(held.filter { $0.value > 0 }.keys))
          let doc: [String: Any] = ["held": held, "updated": ISO8601DateFormatter().string(from: Date())]
          if let data = try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys]) {
            try? data.write(to: ownedURL, options: .atomic)
          }
        }
        self.keyOwner = owner
        KeyRecording.hold = { [weak owner] on in owner?.hold(on) }
      }
      let keymapURL = context.run.appendingPathComponent("keymap.json")
      let service = Self.settingsService(bridgeForApps)
      // The keys the app claims, step 8.3d, docs/DESIGN-APP-KEYMAP.md: the rows of its own keymap
      // whose action it runs itself, and its app keys, read from Olm's config and never from what
      // Hammerspoon shares. keymap.json is still read for the shadow of 8.3c while Hammerspoon writes it.
      let takeKeys: @Sendable () -> Void = {
        Task { @MainActor in
          let sharedKeymap = try? Keymap.read(keymapURL)
          // Every take serves the held keys after the combinations, step 8.6e3.
          // Alone, step 9.2d1: keysAlone on and no Hammerspoon running, so nothing is asked of it.
          let alone = Self.keySwitches().keysAlone && HammerspoonPresence.running == false
          func took(_ keymap: Keymap) async {
            await owner.take(keymap, alone: alone, lists: alone ? Self.ownListCombos() : [:])
            await Self.heldHook?(keymap, sharedKeymap, alone)
          }
          if let share = sharedKeymap { Self.shadowKeymap(share) }
          let switches = Self.keySwitches()
          WindowsSwitch.on = switches.windowsInApp
          let keymap = Self.ownKeymap(switches)
          guard switches.appCatalog else {
            AppsHeld.shared.set(on: false, share: nil)
            return await took(keymap)
          }
          var share = Self.currentShare()
          // Seeded once from what Hammerspoon binds and styles, so the flip loses no key and no popup.
          if !FileManager.default.fileExists(atPath: AppCatalog.seededMark.path), let read = share,
            let data = try? Data(contentsOf: keymapURL) {
            let seeded = AppCatalog.seed(AppCatalog.table(read), keys: AppCatalog.luaKeys(data), catalog: AppCatalog.catalog(read))
            let answer = seeded.map { next in Task { await service.change(AppCatalog.settingId, .apps(next), false) } }
            if let got = await answer?.value, !got.ok {
              NSLog("Olm apps: the catalog was not seeded, %@", got.why ?? "refused")
            } else {
              if let got = await answer?.value, let now = got.share { share = now }
              try? Data().write(to: AppCatalog.seededMark)
              NSLog("Olm apps: the catalog is seeded from Hammerspoon's")
            }
          }
          AppsHeld.shared.set(on: true, share: share)
          // The app runs an app's key only once it may act, so without Accessibility the app keys stay
          // Hammerspoon's and its own toggler runs them.
          guard AppFocus.allowed else {
            NSLog("Olm apps: Accessibility is not allowed, so the app keys stay Hammerspoon's")
            return await took(keymap)
          }
          let own = AppCatalog.keyed(AppCatalog.table(share))
          for bundle in own.clashes { NSLog("Olm apps: %@'s key is another app's, so it is left out", bundle) }
          let rows = own.apps.map { a -> KeyRow in
            let mods = Set(a.key.mods.compactMap(Mod.init(rawValue:)))
            return KeyRow(id: a.id, leader: a.key.leader, key: a.key.key, keyCode: a.key.code, mods: mods.isEmpty ? nil : mods)
          }
          let made = keymap.replacing(AppCatalog.luaPrefix, with: rows)
          for row in made.clashes { NSLog("Olm apps: %@'s key is held by another action, so it is left out", row.id) }
          await took(made.keymap)
          // The keys claimed, told to Hammerspoon so its Hyper sheet and the launcher's app rows say
          // what a press does, in place of the toggler's own rows.
          let claimed = made.keymap.rows.filter { $0.id.hasPrefix(AppCatalog.prefix) }
          AppsHeld.shared.leaders(claimed.map { (String($0.id.dropFirst(AppCatalog.prefix.count)), $0.leader) })
          let list: [JSON] = claimed.map { row in
            .object(["bundle": .string(String(row.id.dropFirst(AppCatalog.prefix.count))),
              "leader": row.leader.map { .string($0) } ?? .null, "key": .string(row.key),
              "mods": .array((row.mods ?? []).map(\.rawValue).sorted().map { .string($0) })])
          }
          await bridgeForApps.notify("appsChanged", .object(["apps": .array(list),
            "replaces": .string(String(AppCatalog.luaPrefix.dropLast()))]))
        }
      }
      Self.retakeKeys = takeKeys
      // Step 9.2d1, docs/DESIGN-APP-ALONE.md: with keysAlone on the app claims its own keys whenever
      // Hammerspoon's process is not running, at launch and when it quits, and lets them go the moment
      // it starts, Hammerspoon then handing over what it hands over as before. A reload keeps the
      // process, so a reload never puts the app's keys beside Hammerspoon's.
      await MainActor.run {
        HammerspoonPresence.watch { running in
          owner.drop()
          Self.heldDropHook?()
          Self.heldLog("Hammerspoon %@", running ? "started, so the app's own keys wait for it" : "quit, so the app claims its own keys")
          // Taken again either way: alone after a quit, and after a start asked of Hammerspoon, since the
          // notice can land after its socket opened and the take that opened it ran, found 2026-12-09.
          takeKeys()
        }
        if HammerspoonPresence.running == false, Self.keySwitches().keysAlone { takeKeys() }
      }
      await bridgeForApps.onOpen(takeKeys)
      await bridgeForApps.onKeysReady(takeKeys)
      await MainActor.run {
        Self.heldHook = { [weak self] own, shared, alone in await self?.heldTake(own: own, shared: shared, alone: alone) }
        Self.ownListHook = { [weak self] leader, code, mods, depth in self?.ownListKey(leader, code, mods, depth) }
        Self.heldDropHook = { [weak self] in self?.heldDrop() }
      }
      // A socket gone after Hammerspoon quit claims the app's own keys again, step 9.2d1, since the
      // close can land after the quit was told and would otherwise drop what the app just claimed.
      await bridgeForApps.onClose { Task { @MainActor in
        owner.drop(); Self.heldDropHook?()
        if Self.keySwitches().keysAlone, HammerspoonPresence.running == false { Self.retakeKeys?() }
      } }
      // Step 8.4d2, a change Hammerspoon missed while it was away told as it connects.
      let teller = Self.teller(bridgeForApps)
      await bridgeForApps.onOpen { Task { if Self.settingsInApp() { await teller.catchUp() } } }
      await bridgeForApps.onOpen {
        Task { await bridgeForApps.notify("appsReady", .object(["ready": .bool(AppFocus.allowed)])) }
      }
      // The motion every surface shares, read again as Hammerspoon connects, since a load may have
      // moved it, Look.applyMotion.
      await bridgeForApps.onOpen { Task { @MainActor in applySharedMotion() } }
    }
    // The look shadow, step 8.5b, run once now and whenever chooser.json has changed, read off its
    // modification time every half minute, which costs one stat while it has not.
    useOwnLook { Self.ownLook() }
    // Step 8.4d2, every reader in the app draws from the share in use and the window exports the
    // store in use, the app's own once settingsInApp is on.
    SettingsShare.current = { Self.currentShare() }
    SettingsShare.store = { Self.settingsInApp() ? Self.appStorePath : Self.hammerspoonStore }
    // Step 8.6c, every list's bar, actions pane and field keys laid out by the app while barsInApp is
    // on, built once now so the first list opened does not wait for it.
    AppBars.docs = { Self.appBarDocs() }
    DispatchQueue.global(qos: .utility).async { _ = Self.appBarDocs(); Self.shadowLook(); Self.shadowBars() }
    // Every leader's sheet model built once ahead of the first hold, step 8.6d4.
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated { _ = Self.cachedSheets() } }
    lookShadowTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
      DispatchQueue.global(qos: .utility).async { Self.shadowLook(); Self.shadowBars() }
    }
    appsTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        let now = AppFocus.allowed
        guard now != self.appsAllowed else { return }
        self.appsAllowed = now
        grants.tell("accessibility", now)
        NSLog("Olm apps: Accessibility is %@", now ? "allowed" : "not allowed")
        // Which keys the app runs itself follows it, step 8.3d, so the keys are taken again.
        Self.retakeKeys?()
        Task { await bridgeForApps.notify("appsReady", .object(["ready": .bool(now)])) }
      }
    }
    // A plugin's list is told up by its own name too, and Hammerspoon's bridge, which serves no such
    // list, answers for it with a list context of its own, so the shared list keys reach it.
    stage.onShowing = { tool, up in
      keyShadow.list(up: up)
      DistributedNotificationCenter.default().postNotificationName(Notification.Name("local.olm.Olm.state"),
        object: "\(tool):\(up ? "up" : "down")", userInfo: nil, deliverImmediately: true)
    }
    DistributedNotificationCenter.default().addObserver(self, selector: #selector(verbNote(_:)),
      name: Notification.Name("local.olm.Olm.verb"), object: nil, suspensionBehavior: .deliverImmediately)
    DistributedNotificationCenter.default().addObserver(self, selector: #selector(askNote(_:)),
      name: Notification.Name("local.olm.Olm.ask"), object: nil, suspensionBehavior: .deliverImmediately)
    // The bridge, step 2.3. Each answer the Lua launcher settles on comes as the shadow notification.
    let bridge = bridge, launcher = bridgedLauncher, shown = shownLauncher, typed = typedLauncher
    stage.onTextBudget = { budget in Task { await bridge.setTextBudget(budget) } }
    // Command and comma in any list, docs/DESIGN-APP-SETTINGS.md S.4. Handed to LaunchServices as
    // olm://settings, the way Hammerspoon's row opens it, rather than shown here, since the panel never
    // makes the app active and an app may only ask to come forward, which the app in front declines,
    // so a window shown here opened behind it. Found on 2026-11-20 when Command and comma in the
    // launcher closed it and showed nothing.
    stage.onOpenSettings = {
      guard let url = URL(string: "olm://settings") else { return }
      let configuration = NSWorkspace.OpenConfiguration()
      configuration.activates = true
      NSWorkspace.shared.open(url, configuration: configuration)
    }
    // The catalog shadow once the load has settled and Hammerspoon has shared its own, step 9.2b2.
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { Self.shadowCatalog(); Self.shadowKeys() }
    // The settings window built ahead, hidden, so its first open is quick and does not flicker.
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.settingsWindow.prepare() }
    // The first run, step 9.1: the first launch missing a permission Olm needs opens the Permissions
    // page, through LaunchServices for the reason onOpenSettings gives.
    let missing = Self.permissions().filter { FirstRun.needed.contains($0.id) && !$0.check() }.map(\.id)
    if FirstRun.check(marker: olm.appendingPathComponent("state/app/first-run"), missing: missing),
      let url = URL(string: "olm://settings?page=permissions") {
      let configuration = NSWorkspace.OpenConfiguration()
      configuration.activates = true
      NSWorkspace.shared.open(url, configuration: configuration)
    }
    Task {
      // What the Lua launcher settles on is no longer compared, since from step 6.1 the shadow
      // compares the launcher in use with Hammerspoon's whole list, through the tee above.
      await bridge.attach(launcher: launcher, shown: shown, also: [typed], settled: { _ in })
      // A hosted list's redraw asked by its tool, a timed session ending, step 3.3, where it is up.
      let stage = self.stage
      await bridge.onRedraw { list, hold in Task { @MainActor in stage.redraw(list, hold: hold) } }
      // The launcher's typed rows answered late, menu search's read, redrawn where it is up.
      if let launcherList = self.sources[shown.manifest.name] {
        await bridge.onLauncherRedraw { Task { @MainActor in stage.redraw(launcherList, hold: true) } }
      }
      await bridge.onEffects { list, effects in Task { @MainActor in stage.applyEffects(list, effects) } }
      // What a hosted list's pane drew in Lua, step 3.3d, drawn where it is up.
      await bridge.onPaneDrawn { list, drawing in Task { @MainActor in stage.drawn(list, drawing) } }
      if let why = await bridge.start() { NSLog("Olm: the bridge's socket is not listening, %@", why) }
    }
  }

  func applicationWillTerminate(_ notification: Notification) {
    let bridge = bridge
    let done = DispatchSemaphore(value: 0)
    Task.detached { await bridge.stop(); done.signal() }
    _ = done.wait(timeout: .now() + 0.5)
  }

  @objc private func verbNote(_ note: Notification) {
    guard let object = note.object as? String else { return }
    let parts = object.split(separator: ":")
    guard parts.count == 2 else { return }
    stage.verb(String(parts[0]), String(parts[1]))
  }

  @objc private func askNote(_ note: Notification) { stage.tellState() }

  @objc private func openNote(_ note: Notification) {
    guard let object = note.object as? String, let url = URL(string: object) else { return }
    application(NSApp, open: [url])
  }

  @objc private func shadowNote(_ note: Notification) {
    guard let object = note.object as? String else { return }
    let parts = object.split(separator: ":")
    guard parts.count == 2, let shadow = shadows[String(parts[0])], let id = Int(parts[1]) else { return }
    shadow.run(id: id)
  }

  /// The request the olm command wrote under ~/.olm/run/requests, read once and removed, nil for an id
  /// that is not one or a file that is not there.
  static func request(_ id: String, in run: URL) -> [String: String]? {
    guard id.range(of: "^[0-9a-f-]{36}$", options: .regularExpression) != nil else { return nil }
    let file = run.appendingPathComponent("requests/\(id).json")
    defer { try? FileManager.default.removeItem(at: file) }
    guard PluginInstall.type(file) == .typeRegular, let data = try? Data(contentsOf: file),
      let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
    let asked = o.compactMapValues { $0 as? String }
    if let id = asked["id"], id.range(of: "^[a-z][a-z0-9]{0,31}$", options: .regularExpression) == nil { return nil }
    return asked
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls {
      if Links.isWeb(url) {
        // A plugin the app runs takes it when one may, else Hammerspoon's, else Safari.
        if !plugins.takeLink(url, sender: Links.sender(), stage: stage) { Links.route(url, bridge: bridge) }
        continue
      }
      guard url.scheme == "olm" else { continue }
      let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
      func item(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }
      if let nonce = Ping.nonce(url) {
        Ping.answer(nonce, in: context.run)
      } else if url.host == "shadow", let tool = item("tool"), let shadow = shadows[tool],
        let id = item("id").flatMap({ Int($0) }) {
        shadow.run(id: id)
      } else if url.host == "apps-plan" {
        // What a press on each app named would do now, written to ~/.olm/run/apps-plan.json and
        // changing nothing, so the live check compares it with lib/appfocus.lua's plan, step 6.2.
        let bundles = (item("bundles") ?? "").split(separator: ",").map(String.init)
        let hides = item("hides") == "1", appFocus = appFocus
        let out = context.run.appendingPathComponent("apps-plan.json")
        DispatchQueue.global().async {
          var doc: [String: Any] = ["allowed": AppFocus.allowed]
          doc["plans"] = appFocus.plans(bundles, hides: hides).mapValues { p -> [String: Any] in
            var o: [String: Any] = ["outcome": p.outcome.rawValue]
            if let w = p.window { o["window"] = Int(w) }
            return o
          }
          if let data = try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys]) {
            try? data.write(to: out, options: .atomic)
          }
        }
      } else if url.host == "sheets", item("do") == "dump" {
        // Every leader's sheet as the app works it out, written as lines beside the log, step 8.6d2.
        let lines = SheetModel.lines(Self.appSheets(), active: { Self.sheetGate($0) })
        try? (lines.joined(separator: "\n") + "\n").write(to: olm.appendingPathComponent("log/sheets-app.txt"),
          atomically: true, encoding: .utf8)
        // And each one laid out, step 8.6d3, the elements the app would paint.
        var grids: [String: Any] = [:]
        for leader in Self.appSheets() {
          if let g = Self.sheetGrid(leader) { grids[leader.name] = ["w": g.w, "h": g.h, "elements": g.elements] }
        }
        if let data = try? JSONSerialization.data(withJSONObject: grids, options: [.prettyPrinted, .sortedKeys]) {
          try? data.write(to: olm.appendingPathComponent("log/sheets-app-grid.json"))
        }
      } else if url.host == "sheets", item("do") == "compare" {
        // Each sheet notification written to log/sheet-probe.json compared with the app's own as the
        // shadow compares one, drawing nothing, into log/sheets-compare.json, step 8.6d4.
        let probe = olm.appendingPathComponent("log/sheet-probe.json")
        let sent = (try? Data(contentsOf: probe)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [[String: Any]] ?? []
        Self.runningNow = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var out: [String: Any] = [:]
        for one in sent {
          guard let leader = one["leader"] as? String else { continue }
          let own = Self.cachedSheets().first { $0.name == leader }.flatMap { Self.sheetGrid($0) }
          out[leader] = own.map { SheetGrid.differences(sent: one, own: $0) } ?? ["the app has no sheet for this leader"]
        }
        if let data = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) {
          try? data.write(to: olm.appendingPathComponent("log/sheets-compare.json"))
        }
      } else if url.host == "bars", item("do") == "shadow" {
        // The bars shadow alone, run now whatever the keys files' times, step 8.6b.
        DispatchQueue.global().async { Self.shadowBars(force: true) }
      } else if url.host == "catalog", item("do") == "shadow" {
        // The catalog shadow alone, step 9.2b2.
        Self.shadowCatalog()
      } else if url.host == "catalog", item("do") == "keys" {
        // The keys shadow alone, step 9.2c2.
        Self.shadowKeys()
      } else if url.host == "catalog", item("do") == "memory" {
        // The launcher memory shadow alone, with no list shown, seeding the memory first when it has none, step 9.2b3a.
        let launcher = nativeLauncher
        Task { await launcher?.checkMemory() }
      } else if url.host == "look", item("do") == "shadow" {
        // The look shadow alone, run now whatever chooser.json's time, step 8.5b.
        DispatchQueue.global().async { Self.shadowLook(force: true) }
      } else if url.host == "settings", item("do") == "shadow" {
        // The settings shadow alone, with no window, step 8.4b.
        DispatchQueue.global().async { Self.shadowSettings() }
      } else if url.host == "settings", let act = item("do"), act == "set" || act == "done", let id = item("id") ?? (act == "done" ? "" : nil) {
        // One setting changed or reset, or the window's close, through the service the window uses, with
        // no window, the answer written to ~/.olm/run/settings-set.json, step 8.4d2.
        let service = Self.settingsService(bridge)
        let value = item("value").flatMap { $0.data(using: .utf8) }.flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }
        let reset = item("reset") == "1"
        Task { @MainActor in
          var out: [String: Any] = ["id": id, "at": ISO8601DateFormatter().string(from: Date())]
          if act == "done" {
            await service.done()
            out["done"] = true
          } else {
            let answer = await service.change(id, SettingValue(value), reset)
            out["ok"] = answer.ok
            if let why = answer.why { out["why"] = why }
          }
          if let data = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]) {
            try? data.write(to: olm.appendingPathComponent("run/settings-set.json"), options: .atomic)
          }
        }
      } else if url.host == "settings", let request = item("request") {
        // What the olm command asks the window, read from the file its id names, so a link alone
        // asks nothing, docs/DESIGN-APP-PLUGINS.md The olm command.
        guard let asked = Self.request(request, in: context.run) else { settingsWindow.show(); continue }
        switch (asked["do"], asked["path"], asked["id"]) {
        case ("install", let path?, _): settingsWindow.install(URL(fileURLWithPath: path))
        case ("review", _, let id?): settingsWindow.review(id)
        case ("uninstall", _, let id?): settingsWindow.uninstall(id)
        default: settingsWindow.show()
        }
      } else if url.host == "settings", item("page") == "permissions" {
        settingsWindow.showPermissions()
      } else if url.host == "settings" {
        settingsWindow.show()
      } else if url.host == "launcher", let act = item("do") {
        // The launcher's Lock Screen and Sleep, step 9.2e2, as hs.caffeinate's lockScreen and systemSleep.
        switch act {
        case "lock": SystemActions.lockScreen()
        case "sleep": SystemActions.sleep()
        default: Messages.say("Olm has no launcher action named " + act)
        }
      } else if url.host == "clipboard", let act = item("do") {
        // Append Copy, Paste Next and Manage History, steps 6.5e and 6.5f, sent by Hammerspoon's keys and rows
        // while the app serves clipboard, host/bridge's servesAction.
        switch act {
        case "appendCopy": clipboardSession?.appendCopy()
        case "pasteNext": clipboardSession?.pasteNext()
        // Its launcher row, the list opened on its Manage History level.
        case "manageHistory":
          if let source = sources[Clipboard.id] { stage.open(source, query: "", screen: item("screen"), push: "prune") }
        default: NSLog("Olm clipboard: no action %@", act)
        }
      } else if url.host == Capture.id, let act = item("do") {
        // OCR, a screenshot, one to the clipboard or a recording, step 7.11, sent by Hammerspoon's keys
        // and rows once the leader is released, host/bridge's servesAction. Off the main thread, since
        // reading which app owns a scheme asks Launch Services.
        let capture = capture
        if Capture.actions.contains(act) { DispatchQueue.global().async { capture.run(act) } }
        // The check, the whole screen read and only logged, for reading why OCR found nothing.
        else if act == "check" { capture.check() }
        else { NSLog("Olm capture: no action %@", act) }
      } else if url.host == ColorPicker.id {
        // Color Picker's open key and launcher row, step 7.12, sent by Hammerspoon while the app
        // serves colorPicker, host/bridge's serves.
        colorPicker.pick()
      } else if url.host == InputSources.id, item("do") == "previous" {
        // Previous Input Source, step 6.8c, its launcher row run here.
        let sources = inputSources
        Task { await sources?.previous() }
      } else if url.host?.lowercased() == SystemSettings.id, let act = item("do") {
        // A System Settings pane opened, a pane key's toggle or the search field, step 6.11, sent by
        // host/bridge's runInApp while the app serves systemsettings. Only a pane's url is opened.
        let settings = systemSettings, pane = SystemSettings.pane(item("url"))
        switch (act, pane) {
        case ("open", let pane?): Task { await settings.open(pane) }
        case ("toggle", let pane?): Task { await settings.toggle(pane) }
        case ("search", _): Task { await settings.search() }
        default: NSLog("Olm system settings: no action %@ for %@", act, item("url") ?? "no url")
        }
      } else if url.host?.lowercased() == TextCase.id, let textCase {
        // Text Case by its own URL, step 6.9c, the selection read before the list shows, since a
        // Command C once it is up would not reach the app the list sits over, the Lua enter. Matched
        // in any case, since host/bridge names a tool's URL by its identity lowercased.
        let stage = stage, query = item("query") ?? "", screen = item("screen")
        Task { @MainActor in
          await textCase.enter()
          stage.open(textCase, query: query, screen: screen)
        }
      } else if let host = url.host, let source = sources[host], item("cycle") == "1" {
        // A cycle key of a list the app holds as its own, step 6.8c, the list shown bare as a hosted
        // one is, and a further press while it is up stepping it.
        if stage.cycling(host) {
          stage.verb(host, "cycleStep")
        } else {
          let idle = (Self.savedValues()["cycleIdle"] as? NSNumber)?.doubleValue ?? 0.8
          stage.expectCycle(host)
          stage.open(source, query: "", screen: item("screen"), cycle: idle)
        }
      } else if url.host == "tool", let name = item("name"), let source = sources[name.lowercased()],
        Self.keySwitches().serves.contains(name.lowercased()) {
        // A served tool's key sent the hosted way, the Globe key's cycle of input sources, which
        // Hammerspoon still hears, step 6.8d, opening the app's own list.
        let host = name.lowercased()
        if item("cycle") == "1" {
          if stage.cycling(host) {
            stage.verb(host, "cycleStep")
          } else {
            let idle = (Self.savedValues()["cycleIdle"] as? NSNumber)?.doubleValue ?? 0.8
            stage.expectCycle(host)
            stage.open(source, query: "", screen: item("screen"), cycle: idle)
          }
        } else {
          stage.open(source, query: item("query") ?? "", screen: item("screen"))
        }
      } else if url.host == "tool", let name = item("name") {
        // A tool's own key, step 3.8, its hosted list asked of the Lua side first and then opened.
        let launcher = shownLauncher, stage = stage
        let query = item("query") ?? "", screen = item("screen")
        // Its cycle key, step 3.9, the list shown bare, a press heard before it is up counted.
        let cycle = item("cycle") == "1"
        if cycle { stage.expectCycle(name) }
        Task { @MainActor in
          guard let level = await launcher.openTool(name, query: query, cycle: cycle) else { return }
          stage.open(level, query: query, screen: screen, cycle: cycle ? (level.cycleIdle ?? 0.8) : nil)
        }
      } else if let host = url.host, let source = sources[host] {
        stage.open(source, query: item("query") ?? "", screen: item("screen"))
      } else if let host = url.host, ExternalPlugins.plugin(host) != nil {
        // A plugin the app runs, its list opened as its launcher row opens it.
        let plugins = plugins, stage = stage, query = item("query") ?? "", screen = item("screen")
        Task { @MainActor in
          guard let source = await plugins.source(host) else {
            plugins.explain(host)
            return
          }
          stage.open(source, query: query, screen: screen)
        }
      } else {
        NSLog("Olm: an olm URL this app does not know, %@", url.absoluteString)
        if let host = url.host { plugins.explain(host) }
      }
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

/// Whether the app runs the window manager's keys, the keymap's windowsInApp, set each time the keys
/// are taken.
enum WindowsSwitch {
  nonisolated(unsafe) static var on = false
}

/// The app catalog as the keys were last taken, step 6.2b, docs/DESIGN-APP-APPS.md: whether the app
/// keeps it, the table and the mode an app with none of its own takes, read by every press.
final class AppsHeld: @unchecked Sendable {
  static let shared = AppsHeld()
  private let lock = NSLock()
  private var on = false
  private var table: [String: AppOverride] = [:]
  private var global = "cycle"
  private var catalog: [CatalogApp] = []

  func set(on: Bool, share: SettingsShare?) {
    lock.lock(); defer { lock.unlock() }
    self.on = on
    table = AppCatalog.table(share)
    global = AppCatalog.globalMode(share)
    catalog = AppCatalog.catalog(share)
  }

  var keeps: Bool { lock.lock(); defer { lock.unlock() }; return on }

  /// What a press on an app runs from the table, as AppFocus takes it.
  func press(_ id: String, bundle: String) -> AppPress {
    lock.lock(); defer { lock.unlock() }
    let p = AppCatalog.press(bundle, table: table, global: global)
    return AppPress(id: id, bundle: bundle, hides: p.hides, placement: p.place, lua: nil)
  }

  private var leaderOf: [String: String] = [:]

  /// The leader each app's claimed key sits on, for keyRan.
  func leaders(_ pairs: [(String, String?)]) {
    lock.lock(); defer { lock.unlock() }
    leaderOf = [:]
    for (bundle, leader) in pairs { if let leader { leaderOf[bundle] = leader } }
  }

  func leader(_ bundle: String) -> String? {
    lock.lock(); defer { lock.unlock() }
    return leaderOf[bundle]
  }

  /// Hammerspoon's action for an app, where its catalog has one, for a press the app cannot run.
  func luaAction(_ bundle: String) -> String? {
    lock.lock(); defer { lock.unlock() }
    return catalog.first { $0.bundle == bundle }.map { AppCatalog.luaPrefix + $0.name }
  }
}

/// Step 8.4d2 of docs/PLAN-STANDALONE.md, the one store told on, docs/DESIGN-APP-SETTINGS.md under
/// 8.4d. Every change the app saved is told to Hammerspoon in the order the window made them, so
/// Hammerspoon keeps applying what it still runs for the app until 9.2, and the window's close is told
/// as settingsDone. A change Hammerspoon refused or did not answer is a line in
/// ~/.olm/log/settings-told.jsonl and in the console, and leaves a catch-up owed, marked by a file so an
/// app that quits still owes it. The next close, the next bridge open or an import then tells
/// Hammerspoon every value its store holds otherwise than the app's.
actor SettingsTeller {
  let bridge: Bridge
  static let owed = olm.appendingPathComponent("state/settings-owed")
  static let log = olm.appendingPathComponent("log/settings-told.jsonl")

  init(bridge: Bridge) { self.bridge = bridge }

  /// One change told, answering whether Hammerspoon took it. Five seconds unanswered counts as not.
  @discardableResult func tell(_ id: String, value: JSON, reset: Bool) async -> Bool {
    let params = JSON.object(["id": .string(id), "value": value, "reset": .bool(reset)])
    let bridge = self.bridge
    let answer: JSON? = await withTaskGroup(of: JSON?.self) { group in
      group.addTask { try? await bridge.request("setting", params) }
      group.addTask {
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        return nil
      }
      let first = await group.next() ?? nil
      group.cancelAll()
      return first
    }
    guard case .object(let o)? = answer else {
      record(id, "Hammerspoon did not answer, so it is told again when it next connects")
      return false
    }
    guard o["ok"] == .bool(true) else {
      record(id, "Hammerspoon refused it, \(o["why"]?.string ?? "with no reason")")
      return false
    }
    return true
  }

  /// The window closed: what is owed told first, then settingsDone, so a change that waits for a
  /// reload is applied once.
  func done() async {
    await catchUp()
    let bridge = self.bridge
    _ = await withTaskGroup(of: Bool.self) { group in
      group.addTask { (try? await bridge.request("settingsDone", .object([:]))) != nil }
      group.addTask {
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        return false
      }
      let first = await group.next() ?? false
      group.cancelAll()
      return first
    }
  }

  /// Every value Hammerspoon's store holds otherwise than the app's told to it, while a catch-up is
  /// owed or when forced. Hammerspoon's own rows, the chooser, the theme and its own plugins' switches,
  /// are its alone and never told. The mark goes once every difference was told, taken or refused.
  func catchUp(force: Bool = false) async {
    guard force || FileManager.default.fileExists(atPath: Self.owed.path) else { return }
    try? FileManager.default.removeItem(at: Self.owed)
    let changes = AppSettings.owed(mine: AppDelegate.appStore().values(), theirs: AppDelegate.hammerspoonValues())
    var told = 0
    for (id, value) in changes where await tell(id, value: value.map { JSON($0) } ?? .null, reset: value == nil) { told += 1 }
    if !changes.isEmpty { NSLog("Olm settings: caught Hammerspoon up, %d of %d value(s) taken", told, changes.count) }
  }

  /// A change Hammerspoon did not take, a line in the log and the console, the catch-up owed.
  private func record(_ id: String, _ why: String) {
    NSLog("Olm settings: %@ was saved in the app and not told to Hammerspoon, %@", id, why)
    AppDelegate.appendLine(["at": ISO8601DateFormatter().string(from: Date()), "id": id, "why": why], to: Self.log)
    try? FileManager.default.createDirectory(at: Self.owed.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data().write(to: Self.owed)
  }
}

/// The window settings last read and the share's stamp they were read at, the times of what it was
/// built from.
final class WindowSettingsCache: @unchecked Sendable {
  static let shared = WindowSettingsCache()
  private let lock = NSLock()
  private var stamp: String?
  private var settings: WindowSettings?

  func get(_ now: String?) -> WindowSettings? {
    lock.lock(); defer { lock.unlock() }
    guard let now, now == stamp else { return nil }
    return settings
  }

  func set(_ now: String?, _ value: WindowSettings) {
    lock.lock(); defer { lock.unlock() }
    stamp = now
    settings = value
  }
}

// The insertion engine as the clipboard session asks for it, step 6.5e.
extension Paster: CBInserting {}

/// Whether Hammerspoon's process runs, step 9.2d1, read from NSWorkspace's running applications and
/// never from its files, told on every change. Watched by key value observing, since NSWorkspace's launch
/// and quit notifications skip a menu bar only app, which Hammerspoon is, found 2026-12-09 in the first
/// keysAlone trial.
@MainActor enum HammerspoonPresence {
  static let bundle = "org.hammerspoon.Hammerspoon"
  private static var known: Bool?
  private static var watching: NSKeyValueObservation?

  private static func look() -> Bool {
    NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bundle && !$0.isTerminated }
  }

  static var running: Bool { MainActor.assumeIsolated { known ?? look() } }

  static func watch(_ told: @escaping @MainActor (Bool) -> Void) {
    guard watching == nil else { return }
    known = look()
    watching = NSWorkspace.shared.observe(\.runningApplications, options: [.new]) { _, _ in
      DispatchQueue.main.async {
        MainActor.assumeIsolated {
          let now = look()
          guard now != known else { return }
          known = now
          told(now)
        }
      }
    }
  }
}
