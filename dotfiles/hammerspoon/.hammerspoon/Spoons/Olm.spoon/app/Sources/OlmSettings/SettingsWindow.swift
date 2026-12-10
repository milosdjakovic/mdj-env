// The Olm Settings window, docs/DESIGN-APP-SETTINGS.md. An ordinary macOS window drawn with the
// system's own controls and built on Liquid Glass: the system's own sidebar of sections with a
// search field over it, and on the right the chosen section's header and its settings on glass
// cards over a soft wash of the accent colour, so the glass has something to bend. It draws
// whatever the share lists, SettingsShare, read again each time the window is shown, since
// Hammerspoon writes it at every load.
//
// While the window is open the app is an ordinary one, in the Dock and in Command Tab with a menu
// bar of its own, and it goes back to running without either when the window closes, since the
// lists it shows otherwise belong to no app a person switches to.
//
// A change goes to Hammerspoon over the bridge, S.3, which checks it, saves it and applies it, and
// answers with the share as it stands, which the window then draws, so it never shows a value
// Hammerspoon did not take. A setting that applies on reload is applied once, when the window
// closes.

import AppKit
import Combine
import OlmKit
import OlmPlugins
import SwiftUI
import UniformTypeIdentifiers

/// What the window is showing, the section chosen, the search typed and the
/// last refusal. A class the window owns rather than view state, since the command line tools the
/// app builds with ship no SwiftUI macros and @State is one in macOS 27's SDK.
@MainActor
final class SettingsModel: ObservableObject {
  /// What every page draws, with each change still being applied showing the value it was set to, so a
  /// control moves the moment it is used and never waits on the answer, rule 22 of Parts in docs/DESIGN-APP-SETTINGS.md.
  @Published var share: SettingsShare? {
    didSet {
      if !shownEarly.isEmpty, let share, share.showing(shownEarly) != share { self.share = share.showing(shownEarly) }
      refreshConflicts()
    }
  }
  /// Every key conflict of the app's keymap, read again whenever the share changes, since a key or a
  /// switch moved, docs/DESIGN-APP-KEYCONFLICTS.md.
  @Published var conflicts: [SettingsConflict] = []

  /// Reads the conflicts off the main thread, publishing only a change.
  func refreshConflicts() {
    Task.detached(priority: .userInitiated) {
      let now = SettingsKeys.conflicts?() ?? []
      await MainActor.run { if self.conflicts != now { self.conflicts = now } }
    }
  }

  /// The conflicts of one plugin's proposals.
  func conflicts(of plugin: String) -> [SettingsConflict] { conflicts.filter { $0.plugin == plugin } }

  /// The conflict of one action, the first where it proposes several chords.
  func conflict(_ action: String) -> SettingsConflict? { conflicts.first { $0.action == action } }

  /// The section whose page shows a conflict's row: the window manager's on Window Management, an
  /// app's on Applications, any other plugin's on its own page in Plugins.
  static func section(of conflict: SettingsConflict) -> String {
    switch conflict.plugin {
    case "windowmanager": return "windows"
    case "apptoggler": return "applications"
    default: return "plugins"
    }
  }

  /// How many conflicts a section's pages show, beside its name in the sidebar.
  func conflictCount(_ section: String) -> Int { conflicts.filter { Self.section(of: $0) == section }.count }

  /// Opens the page showing a conflict's row.
  func open(_ conflict: SettingsConflict) {
    let section = Self.section(of: conflict)
    jump(to: SearchHit(id: section == "plugins" ? SearchTarget.setting("plugin." + conflict.plugin) : SearchTarget.window(""),
      section: section, title: "", detail: "", symbol: "", page: section == "plugins" ? conflict.plugin : nil, words: []))
  }

  /// An action id as a person reads it: a plugin's shortcut by the plugin and its words, a window
  /// action by its title, an app by its name, else the plugin's name.
  func actionName(_ action: String) -> String {
    let parts = action.split(separator: ".", maxSplits: 1).map(String.init)
    let all = share?.sections.flatMap(\.settings) ?? []
    if parts.count == 2, parts[0] == "windowmanager",
      let a = all.lazy.flatMap(\.windowActions).first(where: { $0.action == parts[1] }) { return a.title }
    if parts.count == 2, parts[0] == "apptoggler" { return parts[1] }
    for setting in all where setting.plugin != nil {
      if let s = setting.shortcuts.first(where: { $0.action == action }) { return "\(setting.title) · \(s.title)" }
    }
    if parts.first == "windowmanager" { return "Window Management" }
    return pluginTitle(parts.first ?? action)
  }
  /// The values set and not answered yet, by setting id.
  private var shownEarly: [String: SettingValue] = [:]
  @Published var selection: String? {
    didSet {
      guard oldValue != selection else { return }
      pluginPage = nil
      leaveOffer()
      noteMove()
    }
  }
  /// The plugin the install page shows, nil for no page, InstallPage.swift.
  @Published var offer: PluginOffer?
  /// It was allowed and is being put in place and built.
  @Published var offerBusy = false
  /// A file is held over Plugins.
  @Published var dropping = false
  /// Which request for a page is the newest, so an older answer is dropped.
  var offerTurn = 0
  let installer: PluginInstaller?
  /// The plugin whose own page is open inside Plugins, nil for the Plugins list itself.
  @Published var pluginPage: String? {
    didSet { if oldValue != pluginPage { logPage = false; workspace = nil; noteMove() } }
  }
  /// The layout whose page is open over the Workspaces plugin's page, WorkspacesPage.swift.
  @Published var workspace: String? {
    didSet { if oldValue != workspace { noteMove() } }
  }
  let workspaces = WorkspacesModel()
  /// That plugin's log is open over its page, PluginLogPage.swift, and what it held last.
  @Published var logPage = false {
    didSet { if oldValue != logPage { noteMove() } }
  }
  @Published var logEntries: [PluginLog.Entry] = []
  var logMoved: Date?
  @Published var query = ""
  /// The search result highlighted in the dropdown, by its place.
  @Published var hit = 0
  /// The row a search chose, which its page scrolls to once it holds it, and the row lit for it.
  @Published var focus: String?
  @Published var lit: String?
  /// A text setting's words while they are typed, sent on Return or when the field is left.
  @Published var texts: [String: String] = [:]
  /// The last change Hammerspoon refused, the setting's title and why.
  @Published var refusal: String?
  /// A change taken that applies on reload, so the window reloads once when it closes.
  @Published var reloadDue = false
  @Published var busy: Set<String> = []
  /// Block switches flipped and still being applied, by plugin and door, the way each was flipped.
  @Published var unblocking: [String: Bool] = [:]
  /// Where the window's close button starts, which the sidebar's search and the app's row line up
  /// with.
  @Published var leading: CGFloat = 20
  /// How far the window's buttons reach down from the top, which the search sits a group's gap under.
  @Published var buttonsBottom: CGFloat = 32
  /// How far down the window's buttons' middle is, which Back on a page is centred on.
  @Published var buttonsMid: CGFloat = 20
  let service: SettingsService?
  /// The permissions the Permissions page lists, and whether macOS gives each now.
  let permissions: [Permission]
  @Published var granted: [String: Bool] = [:]
  /// What each plugin's sandbox refused since Olm started, and the doors allowed after a block.
  @Published var blocked: [String: [ExternalPlugins.Blocked]] = [:]
  /// The permissions folded open on the Permissions page, several at once, kept across visits.
  @Published var openPermissions: Set<String> = []
  /// What each core plugin keeps on this Mac, Storage.swift.
  var stored: [Stored] = []
  /// Moved by a removal, so what is kept is read again.
  @Published var storedTick = 0
  /// What the last removal on the Data page came to.
  @Published var storedNote: String?

  func togglePermission(_ id: String) {
    if openPermissions.contains(id) { openPermissions.remove(id) } else { openPermissions.insert(id) }
  }

  /// Every plugin's ability that rides on a permission, the plugins by name, docs/DESIGN-APP-PLUGINS.md.
  func abilities(riding permission: String) -> [Setting] {
    let uses = (share?.abilities ?? []).filter { $0.ability?.permission == permission }
      .map { (name: pluginTitle($0.ability?.owner ?? ""), use: $0) }
    return uses.enumerated().sorted { a, b in
      let order = a.element.name.localizedStandardCompare(b.element.name)
      return order == .orderedSame ? a.offset < b.offset : order == .orderedAscending
    }.map(\.element.use)
  }

  /// A plugin's name, its switch's title in Plugins, the identity where it has none.
  func pluginTitle(_ identity: String) -> String {
    share?.sections.flatMap(\.settings).first { $0.plugin == identity }?.title ?? identity
  }
  /// The Applications page's own state, what is installed and the filter, kept across visits.
  let appsPage = AppsPageModel()
  /// The Window Management page's size being edited.
  let sizeEditor = SizeEditor()

  /// Each setting's value as Hammerspoon runs it, read when the window opens, so a row says it
  /// applies on reload only once its value has moved off that one.
  @Published var running: [String: SettingValue] = [:]

  func markRunning() {
    var values: [String: SettingValue] = [:]
    for section in share?.sections ?? [] { for setting in section.settings where values[setting.id] == nil {
      values[setting.id] = setting.value
    } }
    running = values
  }

  /// The browsers and profiles found, for a picks setting whose source is browsers, read as its row
  /// is shown.
  @Published var browsers: BrowserScan?
  /// A picks setting's names as last clicked, shown until the save answers.
  @Published var picksDrafts: [String: [String]] = [:]
  /// A picks row held by the pointer, its place and how far it was dragged.
  struct PicksDrag: Equatable { var setting: String, id: String, from: Int, by: CGFloat }
  @Published var picksDrag: PicksDrag?

  /// Each handler setting's scheme to the path of the app macOS opens it with now.
  @Published var handlers: [String: String] = [:]

  func readHandler(_ scheme: String) {
    guard let probe = URL(string: scheme + "://example.com") else { return }
    let path = NSWorkspace.shared.urlForApplication(toOpen: probe)?.path ?? ""
    if handlers[scheme] != path { handlers[scheme] = path }
  }

  /// Whether a setting's saved value waits for the reload as the window closes.
  func waitsForReload(_ setting: Setting) -> Bool {
    setting.needsReload && running[setting.id].map { $0 != setting.value } == true
  }

  init(share: SettingsShare?, service: SettingsService?, permissions: [Permission] = [], installer: PluginInstaller? = nil) {
    self.installer = installer
    self.share = share
    self.service = service
    self.permissions = permissions
    selection = share?.sections.first?.id ?? (permissions.isEmpty ? nil : PermissionsPage.id)
    appsPage.warm(share)
    refreshConflicts()
    markRunning()
    settled = place
  }

  // MARK: The pages visited, walked by Back and Forward, HistoryButtons in Components.swift.

  /// Where the window stands, the section, the plugin's page, its log and a layout's page. A page
  /// standing over one of these, Customize or an install page, is not a place, see leaving.
  struct Place: Equatable {
    var section: String?
    var plugin: String?
    var log = false
    var workspace: String?
  }

  /// The step that leaves a page standing over a place, run by Back in place of walking the history
  /// and before any move, so what the page holds is kept.
  struct Leaving {
    let title: String
    let action: () -> Void
  }
  @Published var leaving: Leaving?

  var place: Place { Place(section: selection, plugin: pluginPage, log: logPage, workspace: workspace) }
  @Published private(set) var backward: [Place] = []
  @Published private(set) var forward: [Place] = []
  /// The place last recorded, which a move pushes onto backward.
  private var settled: Place?
  private var travelling = false
  private var noting = false
  /// How many places Back keeps.
  private static let kept = 50

  /// One move, recorded once its fields have all landed, since a section chosen also resets its page.
  private func noteMove() {
    guard !noting else { return }
    noting = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      noting = false
      historyLit.close()
      let now = place
      defer { settled = now }
      guard let was = settled, was != now, !travelling else { return }
      backward.append(was)
      if backward.count > Self.kept { backward.removeFirst(backward.count - Self.kept) }
      forward.removeAll()
    }
  }

  var backTitle: String? { leaving?.title ?? backward.last.map(title) }
  var forwardTitle: String? { forward.last.map(title) }

  /// What a place is called, its plugin's name or its section's.
  func title(_ place: Place) -> String {
    if let plugin = place.plugin { return pluginTitle(plugin) + (place.log ? " Log" : "") }
    return sections.first { $0.id == place.section }?.title ?? "Settings"
  }

  /// Back steps places, the menu of a held arrow choosing more than one. One step on a page that
  /// is not a place leaves it by its own step.
  func goBack(_ steps: Int = 1) {
    if steps == 1, let leaving { leaving.action(); return }
    guard steps >= 1, backward.count >= steps else { return }
    leaving?.action()
    var current = place
    for _ in 0..<steps {
      forward.append(current)
      current = backward.removeLast()
    }
    travel(current)
  }

  func goForward(_ steps: Int = 1) {
    guard steps >= 1, forward.count >= steps else { return }
    leaving?.action()
    var current = place
    for _ in 0..<steps {
      backward.append(current)
      current = forward.removeLast()
    }
    travel(current)
  }

  /// The pointer over Back and Forward, HistoryButtons.
  let historyLit = HistoryLit()

  /// The room a page leaves above its first line inside its edge padding, so it starts under the
  /// top bar, the bar's height and the gap System Settings leaves.
  var pageTop: CGFloat { max(0, buttonsMid * 2 + Space.pad - Space.edge) }

  private func travel(_ to: Place) {
    // A field being typed in commits before its page goes.
    NSApp.keyWindow?.makeFirstResponder(nil)
    travelling = true
    selection = to.section
    pluginPage = to.plugin
    logPage = to.log
    workspace = to.workspace
    // After noteMove's turn, which records the arrival without pushing it.
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      settled = place
      travelling = false
    }
  }

  /// The share's sections, then the Permissions page when it has any to list. A search never
  /// narrows them, it answers in the dropdown under the field.
  var sections: [SettingsSection] {
    var out = share?.sections ?? []
    if !permissions.isEmpty { out.append(PermissionsPage.section) }
    if !stored.isEmpty { out.append(DataPage.section) }
    return out
  }

  /// What the search finds now.
  var hits: [SearchHit] { SettingsSearch.find(query, in: SettingsSearch.index(self)) }

  /// Opens the hit's section and hands its page the row to go to, closing the dropdown.
  func jump(to hit: SearchHit) {
    logPage = false
    if hit.id.hasPrefix("app:") { appsPage.filter = "" }
    selection = hit.section
    leaveOffer()
    pluginPage = hit.page
    focus = hit.id
    query = ""
  }

  /// Asks macOS about each permission again, publishing only a change.
  func recheck() {
    var now: [String: Bool] = [:]
    for p in permissions { now[p.id] = p.check() }
    if now != granted { granted = now }
  }

  var current: SettingsSection? { sections.first(where: { $0.id == selection }) ?? sections.first }

  /// Sends one change, or a reset, and draws the share Hammerspoon answers with.
  func change(_ setting: Setting, to value: SettingValue, reset: Bool = false, as part: String? = nil) {
    guard let service else {
      refusal = "\(setting.title) was not changed, Olm.app has no bridge to Hammerspoon."
      return
    }
    // A part of a setting kept beside it, a list's order, is sent under its own id.
    let id = part.map { setting.id + $0 } ?? setting.id
    busy.insert(id)
    // Drawn at once, a list's checkboxes having drafts of their own.
    let early = reset ? setting.defaultValue : value
    let drawnEarly = part == nil && setting.kind != .picks && early != .none
    if drawnEarly {
      shownEarly[id] = early
      share = share?.showing(shownEarly)
    }
    Task { @MainActor in
      let answer = await service.change(id, value, reset)
      busy.remove(id)
      picksDrafts[id] = nil
      if drawnEarly {
        shownEarly[id] = nil
        // Refused with nothing read back, it shows what it was.
        if answer.share == nil, !answer.ok { share = share?.showing([id: setting.value]) }
      }
      if let share = answer.share { self.share = share }
      // An ability turned on or off changes what Olm reads for the plugins, the browsers' profiles.
      if setting.kind == .ability { browsers = Browsers.refresh(share: self.share) }
      if answer.ok {
        refusal = nil
        if setting.needsReload { reloadDue = true }
      } else {
        refusal = "\(setting.title) \(answer.why ?? "was not taken")."
      }
    }
  }
}

/// The window, made once and shown again with the share as it stands.
@MainActor
public final class SettingsWindow: NSObject, NSWindowDelegate {
  private var window: NSWindow?
  private var model: SettingsModel?
  private let share: () -> SettingsShare?
  private let service: SettingsService?
  private let permissions: [Permission]
  private let installer: PluginInstaller?
  private let stored: [Stored]
  private var plugins: NSObjectProtocol?

  /// permissions, every permission the app uses, listed on the Permissions page.
  public init(share: @escaping () -> SettingsShare? = { SettingsShare.current() }, service: SettingsService? = nil,
    permissions: [Permission] = [], installer: PluginInstaller? = nil, stored: [Stored] = []) {
    self.stored = stored
    self.share = share
    self.service = service
    self.permissions = permissions
    self.installer = installer
  }

  public var isShown: Bool { window?.isVisible ?? false }

  /// Shows the window over the app in front, centred on the screen under the pointer when it was
  /// closed, and makes it key, since typing goes into its search. The app becomes an ordinary one
  /// while it is open, so Command Tab finds it.
  public func show() {
    if window != nil, let model {
      // The share as Hammerspoon wrote it at its last load, the section and search kept.
      model.share = share()
      model.markRunning()
      if !model.sections.contains(where: { $0.id == model.selection }) { model.selection = model.sections.first?.id }
    } else {
      build()
    }
    if let window, !window.isVisible { Self.centre(window) }
    let becoming = NSApp.activationPolicy() != .regular
    NSApp.setActivationPolicy(.regular)
    NSApp.mainMenu = Self.menu()
    // Measured before the window is on screen as well as after, since on a cold start, Olm opened by
    // olm://settings, the first frame drew the search and the header where the defaults put them and
    // the next moved them to the buttons, a flash at the top left, found by Milos on 2026-12-01.
    window?.layoutIfNeeded()
    alignToButtons()
    window?.makeKeyAndOrderFront(nil)
    alignToButtons()
    // An app turned ordinary is activated once the change has taken, a turn of the run loop later.
    // Activated in the same turn, macOS never counted it as the app in front, so Command Tab kept it
    // last however recently it was used.
    //
    // NSApp.activate is only a request since macOS 14, and one made from Olm's own list, a panel
    // that never activates, or from the bridge is turned down: the window still took key, so it
    // looked in front, while macOS never counted Olm as used and the switchers listed it last. So
    // Olm also opens itself through Launch Services, as the Dock does, which macOS honours.
    let front = {
      NSApp.activate()
      self.window?.makeKeyAndOrderFront(nil)
      guard !NSApp.isActive else { return }
      let configuration = NSWorkspace.OpenConfiguration()
      configuration.activates = true
      NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in }
    }
    if becoming { DispatchQueue.main.async(execute: front) } else { front() }
    watchEscape()
  }

  /// Shows the window on the Permissions page, the first run's, step 9.1.
  public func showPermissions() {
    show()
    if !permissions.isEmpty { model?.selection = PermissionsPage.id }
  }

  private var escape: Any?

  /// Escape closes the window, unless the search has text, which Escape clears first, or a menu or
  /// the key recorder is taking it.
  private func watchEscape() {
    guard escape == nil else { return }
    escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self, let window = self.window, event.window === window, event.keyCode == 53,
        event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .function]).isEmpty,
        self.model?.appsPage.recording == nil else { return event }
      if let editor = window.firstResponder as? NSTextView, !editor.string.isEmpty { return event }
      window.performClose(nil)
      return nil
    }
  }

  /// The sidebar's search and the app's row start where the close button does, read off the
  /// window rather than guessed, since the system places the buttons.
  private func alignToButtons() {
    guard let window, let model, let close = window.standardWindowButton(.closeButton) else { return }
    let frame = close.convert(close.bounds, to: nil)
    let left = frame.minX
    if left > 0, abs(model.leading - left) > 0.5 { model.leading = left }
    if let height = window.contentView?.bounds.height {
      let bottom = height - frame.minY
      if bottom > 0, abs(model.buttonsBottom - bottom) > 0.5 { model.buttonsBottom = bottom }
      let mid = height - frame.midY
      if mid > 0, abs(model.buttonsMid - mid) > 0.5 { model.buttonsMid = mid }
    }
  }

  /// Builds the window and lays it out without showing it, called by the app a moment after it
  /// starts, so the first open shows a window already drawn rather than building SwiftUI's views
  /// while it comes up, which was slow and flickered.
  /// The install page of a folder or a .olmplugin the olm command names, Allow left to the person.
  public func install(_ url: URL) {
    show()
    guard let model else { return }
    model.selection = "plugins"
    model.takePlugin([url])
  }

  /// The install page of a folder in ~/.olm/plugins waiting to be allowed, olm plugin dev.
  public func review(_ id: String) {
    show()
    guard let model else { return }
    model.selection = "plugins"
    model.reviewPlugin(id)
  }

  /// The plugin's page with the dialog asking whether to uninstall it, olm plugin remove.
  public func uninstall(_ id: String) {
    show()
    guard let model else { return }
    model.selection = "plugins"
    // Once the window has settled, its sidebar having taken the section, the page and then the
    // dialog, a sheet on this window whether or not it is key yet.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
      if model.current?.settings.contains(where: { $0.page == id }) == true { model.pluginPage = id }
      model.askUninstall(id, model.pluginTitle(id), on: self?.window)
    }
  }

  public func prepare() {
    guard window == nil else { return }
    build()
    window?.contentView?.layoutSubtreeIfNeeded()
    alignToButtons()
  }

  private func build() {
    let model = SettingsModel(share: share(), service: service, permissions: permissions, installer: installer)
    model.stored = stored
    self.model = model
    plugins = NotificationCenter.default.addObserver(forName: ExternalPlugins.changed, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, let model = self.model else { return }
        model.share = self.share()
        if model.blocked != ExternalPlugins.blocked { model.blocked = ExternalPlugins.blocked }
      }
    }
    model.blocked = ExternalPlugins.blocked
    let w = NSWindow(contentViewController: SettingsSplit(model: model))
    // Never put back by macOS on the app's next start. A quit with the window open had macOS reopen it
    // the moment anything started the app again, a key's list among them, found by Milos on 2026-12-01.
    w.isRestorable = false
    w.title = "Olm Settings"
    w.titleVisibility = .hidden
    w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
    // An empty toolbar in the full unified style, as Finder has, so the window's buttons sit lower
    // and further in with room around them, over a see-through title bar with no line, so no band is
    // drawn over the pane. The compact style drew one when the pointer reached the top.
    w.toolbar = NSToolbar(identifier: "OlmSettings")
    w.toolbarStyle = .unified
    w.titlebarAppearsTransparent = true
    w.titlebarSeparatorStyle = .none
    w.isReleasedWhenClosed = false
    w.setContentSize(NSSize(width: 1100, height: 740))
    w.contentMinSize = NSSize(width: SettingsSplit.sidebarWidth + 560, height: 520)
    // The size is kept between openings and the place is not, since it opens centred. Named
    // afresh with each larger default, so a size saved at an older one is not restored.
    w.setFrameAutosaveName("OlmSettingsPaneFrame")
    w.delegate = self
    window = w
  }

  public func close() { window?.close() }

  /// The window centred on the screen under the pointer, the screen every Olm list opens on, and
  /// no larger than that screen leaves room for.
  static func centre(_ window: NSWindow) {
    let pointer = NSEvent.mouseLocation
    guard let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) }) ?? NSScreen.main
    else { return window.center() }
    let room = screen.visibleFrame
    var frame = window.frame
    frame.size.width = min(frame.width, room.width)
    frame.size.height = min(frame.height, room.height)
    frame.origin = NSPoint(x: (room.midX - frame.width / 2).rounded(), y: (room.midY - frame.height / 2).rounded())
    window.setFrame(frame, display: false)
  }

  /// Back to an app with no Dock icon and no menu bar once the window is gone, the app in front
  /// before it given the keyboard back, and a change waiting for a reload applied.
  public func windowWillClose(_ notification: Notification) {
    if let model, model.reloadDue, let service {
      model.reloadDue = false
      Task { await service.done() }
    }
    DispatchQueue.main.async {
      guard !(self.window?.isVisible ?? false) else { return }
      NSApp.mainMenu = nil
      NSApp.setActivationPolicy(.accessory)
      NSApp.deactivate()
    }
  }

  /// Command [ and Command ], the Go menu's Back and Forward, reaching the window's delegate.
  @objc func goBack(_ sender: Any?) { model?.goBack() }
  @objc func goForward(_ sender: Any?) { model?.goForward() }

  /// The menu bar while the window is open, the app's own menu, Edit for the search field's
  /// Command C and V, and Window for Command W and M.
  static func menu() -> NSMenu {
    let main = NSMenu()
    func add(_ title: String, _ items: [NSMenuItem?]) {
      let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
      let menu = NSMenu(title: title)
      for i in items { menu.addItem(i ?? .separator()) }
      item.submenu = menu
      main.addItem(item)
    }
    func item(_ title: String, _ action: String, _ key: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
      let i = NSMenuItem(title: title, action: Selector(action), keyEquivalent: key)
      i.keyEquivalentModifierMask = mods
      return i
    }
    let quit = item("Quit Olm", "ask:", "q")
    quit.target = QuitOlm.shared
    add("Olm", [item("Hide Olm", "hide:", "h"), nil, quit])
    add("Edit", [item("Undo", "undo:", "z"), item("Redo", "redo:", "z", [.command, .shift]), nil,
      item("Cut", "cut:", "x"), item("Copy", "copy:", "c"), item("Paste", "paste:", "v"),
      item("Select All", "selectAll:", "a")])
    add("Go", [item("Back", "goBack:", "["), item("Forward", "goForward:", "]")])
    add("Window", [item("Minimize", "performMiniaturize:", "m"), item("Close", "performClose:", "w")])
    return main
  }
}

/// The sidebar and the pane as AppKit's own split, a sidebar item so it is drawn as the running
/// system draws sidebars, macOS 27 having left macOS 26's floating glass panel, and runs under the
/// window's buttons. SwiftUI's NavigationSplitView ignored its column width in a
/// window made by hand, about 140 points whatever was asked, and a width forced onto its split view
/// afterwards flickered as the window resized and collapsed when dragged left. Here the width is
/// the item's own, fixed, the divider takes no drag and the sidebar cannot collapse.
@MainActor
final class SettingsSplit: NSSplitViewController {
  static let sidebarWidth: CGFloat = 280

  init(model: SettingsModel) {
    super.init(nibName: nil, bundle: nil)
    // Neither hosting controller sizes the window, which it otherwise does once SwiftUI has measured
    // its views, after the window is up, and which showed as a flicker on open.
    let side = NSHostingController(rootView: SettingsSidebar(model: model))
    side.sizingOptions = []
    let sidebar = NSSplitViewItem(sidebarWithViewController: side)
    sidebar.minimumThickness = Self.sidebarWidth
    sidebar.maximumThickness = Self.sidebarWidth
    sidebar.canCollapse = false
    sidebar.allowsFullHeightLayout = true
    sidebar.holdingPriority = .required
    let pane = NSHostingController(rootView: SettingsDetail(model: model))
    pane.sizingOptions = []
    let detail = NSSplitViewItem(viewController: pane)
    detail.minimumThickness = 560
    addSplitViewItem(sidebar)
    addSplitViewItem(detail)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("not from a nib") }

  /// No place on the divider answers a drag, so the width cannot be changed or the sidebar hidden.
  override func splitView(_ splitView: NSSplitView, effectiveRect proposedEffectiveRect: NSRect,
                          forDrawnRect drawnRect: NSRect, ofDividerAt dividerIndex: Int) -> NSRect { .zero }

  override func splitView(_ splitView: NSSplitView, canCollapseSubview subview: NSView) -> Bool { false }
}

/// Every gap in the window is one of these, so the layout reads as one system and a change keeps
/// to it. docs/DESIGN-APP-SETTINGS.md, under Layout, states the rules beside them.
enum Space {
  /// From a container's edge to what it holds, the pane's page on all four sides.
  static let edge: CGFloat = 24
  /// Between groups, the header and the card, the search and the sections, the sections and the
  /// app's row.
  static let group: CGFloat = 20
  /// Inside a card or a sidebar row, from its edge to its content, and between a picture and its
  /// text.
  static let pad: CGFloat = 12
  /// Between related elements, a title and the line under it, a control and its value.
  static let related: CGFloat = 6
  /// Between the rows of one list.
  static let row: CGFloat = 2
  /// A card's corner.
  static let corner: CGFloat = 20
  /// The height of a sidebar row and of the search, one line of text and its pad.
  static let rowHeight: CGFloat = 32
  /// The top bar's capsule, Back and Forward, as tall as System Settings draws it.
  static let barHeight: CGFloat = 36
  /// A number's field.
  static let digits: CGFloat = 64
  /// A text's field.
  static let field: CGFloat = 200
  /// A reset beside a control, kept in place while hidden.
  static let mark: CGFloat = 16
  /// The column a row's control sits in, fixed, so a popup's width changing with its choice moves
  /// nothing else in the row, as wide as its widest content, a reset, the gear and a text's field.
  static let control: CGFloat = mark + pad + mark + pad + field + 48
}

/// The search, the sections and the app's row. The sidebar's edge is where the window's close
/// button starts, read off the window, so the search, every row's highlight and the buttons share
/// one left edge, and the same gap is kept on the right.
struct SettingsSidebar: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    let hits = model.query.isEmpty ? [] : model.hits
    VStack(alignment: .leading, spacing: Space.group) {
      GlassSearch(prompt: "Search", text: $model.query, move: { move($0, hits.count) }, submit: {
        if hits.indices.contains(model.hit) { model.jump(to: hits[model.hit]) }
      })
      ScrollView {
        VStack(spacing: Space.row) {
          ForEach(model.sections) { section in
            SidebarRow(section: section, selected: section.id == model.current?.id, conflicts: model.conflictCount(section.id)) {
              model.selection = section.id
            }
          }
        }
      }
      .scrollIndicators(.never)
      // The dropdown stands over the sections while something is typed, so nothing below moves.
      .overlay(alignment: .top) {
        if !model.query.isEmpty {
          SearchResults(model: model, page: model.appsPage, hits: hits, highlighted: model.hit) { model.jump(to: $0) }
            .fixedSize(horizontal: false, vertical: hits.count < 12)
        }
      }
      AppIdentity(model: model).padding(.horizontal, Space.pad)
    }
    // Half the close button's distance from the window's edge on the left, the right and the foot,
    // and half a group's gap under the window's buttons, measured from the window's top rather than
    // from under the title bar, asked by Milos on 2026-11-24. The buttons stay where macOS puts them.
    .padding(.horizontal, model.leading / 2)
    .padding(.top, model.buttonsBottom + Space.group / 2)
    .padding(.bottom, model.leading / 2)
    .ignoresSafeArea(.container, edges: .top)
    .onChange(of: model.query) { model.hit = 0 }
  }

  /// Up and down in the search move through the results while there are any, and between the
  /// sections otherwise, as in System Settings.
  private func move(_ by: Int, _ count: Int) {
    if !model.query.isEmpty {
      if count > 0 { model.hit = min(max(model.hit + by, 0), count - 1) }
      return
    }
    let sections = model.sections
    guard !sections.isEmpty else { return }
    let at = sections.firstIndex(where: { $0.id == model.current?.id }) ?? 0
    model.selection = sections[min(max(at + by, 0), sections.count - 1)].id
  }
}

/// One section in the sidebar. The highlight is a fill behind the row and nothing else changes when
/// it moves, no weight and no size, so choosing a section shifts nothing.
struct SidebarRow: View {
  let section: SettingsSection
  let selected: Bool
  /// How many keys in conflict its pages show, the mark and the count at the row's end.
  var conflicts = 0
  let choose: () -> Void

  var body: some View {
    Button(action: choose) {
      HStack(spacing: Space.pad) {
        Image(systemName: section.symbol)
          .foregroundStyle(.tint)
          .frame(width: 20)
        Text(section.title)
          .lineLimit(1)
        Spacer(minLength: 0)
        ConflictCount(count: conflicts)
      }
      .padding(.horizontal, Space.pad)
      .frame(height: Space.rowHeight)
      .contentShape(Rectangle())
      .background(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(selected ? Color.primary.opacity(0.09) : .clear)
      )
    }
    .buttonStyle(.plain)
  }
}

/// The chosen section on the window's own background.
struct SettingsDetail: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    Group {
      if model.current?.id == PermissionsPage.id {
        PermissionsView(model: model)
      } else if model.current?.id == DataPage.id {
        DataView(model: model)
      } else if let section = model.current, let apps = AppsPage.setting(in: section) {
        AppsView(setting: apps, model: model, page: model.appsPage)
          .id(section.id)
      } else if let section = model.current, let sizes = WindowsPage.setting(in: section) {
        WindowsView(section: section, setting: sizes, model: model, page: model.appsPage, editor: model.sizeEditor)
          .id(section.id)
      } else if model.share == nil {
        ContentUnavailableView("No settings yet", systemImage: "gearshape",
          description: Text("Hammerspoon writes them when it loads, with the olmapp piece on."))
      } else if model.current?.id == "plugins", let offer = model.offer {
        InstallPage(offer: offer, model: model)
          .id(offer.id)
      } else if model.current?.id == "plugins", model.logPage, let plugin = model.pluginPage {
        PluginLogPage(plugin: plugin, title: model.pluginTitle(plugin), model: model)
          .id("log/" + plugin)
      } else if model.current?.id == "plugins", model.pluginPage == WorkspacesPage.plugin, let id = model.workspace {
        WorkspaceLayoutPage(id: id, model: model, workspaces: model.workspaces)
          .id("workspace/" + id)
      } else if let section = model.current, let plugin = model.pluginPage,
        section.settings.contains(where: { $0.page == plugin }) || SectionPage.nativePages(section, stored: model.stored).contains(plugin) {
        SectionPage(section: section, model: model, plugin: plugin)
          .id(section.id + "/" + plugin)
      } else if let section = model.current {
        SectionPage(section: section, model: model)
          .id(section.id)
      } else {
        ContentUnavailableView.search(text: model.query)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .overlayPreferenceValue(PageTitleKey.self, alignment: .top) { page in
      ZStack(alignment: .top) {
        HistoryMenuCatcher(lit: model.historyLit)
        TopBar(model: model, page: page)
        HistoryMenuLayer(model: model, lit: model.historyLit)
      }
    }
  }
}

/// The app's icon, name and version at the foot of the sidebar, its icon's left edge in line with
/// the sections' symbols.
struct AppIdentity: View {
  @ObservedObject var model: SettingsModel

  private var version: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
  }

  var body: some View {
    HStack(spacing: Space.pad) {
      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .interpolation(.high)
        .frame(width: 36, height: 36)
      VStack(alignment: .leading, spacing: Space.row) {
        Text("Olm").font(.headline)
        Text("Version \(version)").font(.subheadline).foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
      // Olm's whole config, every value set in this window, written to a file and read back, so a
      // second Mac takes the same Olm, docs/DESIGN-APP-SETTINGS.md Export and import.
      Menu {
        Button("Export Olm Config") { OlmConfig.export(model) }
        Button("Import Olm Config") { OlmConfig.importInto(model) }
      } label: {
        Image(systemName: "square.and.arrow.up.on.square")
      }
      .menuStyle(.borderlessButton)
      .fixedSize()
      .help("Export or import Olm's config")
      Button { QuitOlm.shared.ask(nil) } label: { Image(systemName: "power") }
        .buttonStyle(.borderless)
        .help("Quit Olm")
    }
  }
}

/// Quitting Olm from its Settings window, the power button at the foot of the sidebar and the Olm
/// menu's Quit, asked first, Cancel the default, asked for by Milos on 2026-12-01. Every list Olm.app
/// shows goes back to Hammerspoon's own until it opens again, which the alert says.
@MainActor
final class QuitOlm: NSObject {
  static let shared = QuitOlm()
  private var asking = false

  @objc func ask(_ sender: Any?) {
    guard !asking else { return }
    let alert = NSAlert()
    alert.messageText = "Quit Olm?"
    alert.informativeText = "Its lists go back to Hammerspoon's own until Olm opens again."
    alert.addButton(withTitle: "Cancel")
    let quit = alert.addButton(withTitle: "Quit")
    quit.keyEquivalent = ""
    // Terminate is asked once the sheet has gone, on the next turn of the run loop. Asked from the
    // sheet's own completion, while it is still attached to the window, AppKit dropped it and the
    // app kept running, found by Milos on 2026-12-01.
    let answer: (NSApplication.ModalResponse) -> Void = { [weak self] response in
      self?.asking = false
      guard response == .alertSecondButtonReturn else { return }
      // The window goes at once, since the app's own close of the bridge on the way out may take
      // half a second, which read as the window hanging after Quit.
      for w in NSApp.windows where w.isVisible { w.orderOut(nil) }
      NSLog("Olm: quitting, asked from Olm Settings")
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
    asking = true
    if let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible && $0.title == "Olm Settings" }) {
      alert.beginSheetModal(for: window, completionHandler: answer)
    } else {
      answer(alert.runModal())
    }
  }
}

/// Olm's config as a file, the values of the store the window saves into, under a kind so an import
/// knows it holds one.
@MainActor
enum OlmConfig {
  static let kind = "olm.config"
  static var store: URL { SettingsShare.store() }

  static func export(_ model: SettingsModel) {
    let doc = (try? Data(contentsOf: store)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    let values = doc?["values"] as? [String: Any] ?? [:]
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Olm Config.json"
    panel.allowedContentTypes = [.json]
    guard panel.runModal() == .OK, let url = panel.url else { return }
    let out: [String: Any] = ["kind": kind, "version": 1,
      "exported": ISO8601DateFormatter().string(from: Date()), "values": values]
    guard let data = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]),
      (try? data.write(to: url, options: .atomic)) != nil else {
      model.refusal = "The config could not be written to \(url.lastPathComponent)."
      return
    }
    model.refusal = nil
  }

  static func importInto(_ model: SettingsModel) {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    guard panel.runModal() == .OK, let url = panel.url,
      let data = try? Data(contentsOf: url),
      let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let values = doc["values"] as? [String: Any],
      let json = try? JSONSerialization.data(withJSONObject: values) else {
      model.refusal = "That file holds no Olm config."
      return
    }
    guard let service = model.service else {
      model.refusal = "The config was not imported, Olm.app has no bridge to Hammerspoon."
      return
    }
    Task { @MainActor in
      let answer = await service.importValues(json)
      if let share = answer.share { model.share = share }
      model.reloadDue = true
      model.refusal = answer.refused.isEmpty ? nil : "Imported, except \(answer.refused.joined(separator: "; "))."
    }
  }
}

/// One section, its header and its settings on one glass card. The line saying a change waits for
/// the window to close, or was refused, sits in a fixed place at the header's right, so it comes and
/// goes without moving the card.
struct SectionPage: View {
  let section: SettingsSection
  @ObservedObject var model: SettingsModel
  /// The plugin whose own page this is, its switch first and its settings after, nil for the
  /// section's own page, which leaves those settings to each plugin's page.
  var plugin: String? = nil

  /// The plugin's switch in Plugins, whose title and picture its page wears.
  private var owner: Setting? { section.settings.first { $0.plugin != nil && $0.plugin == plugin } }

  private var rows: [Setting] {
    guard let plugin else { return section.settings.filter { $0.page == nil } }
    return (owner.map { [$0] } ?? []) + section.settings.filter { $0.page == plugin && $0.kind != .ability && $0.kind != .uninstall && $0.kind != .log }
  }

  /// The plugin's abilities, its Permissions group under its settings, none on a section's page.
  private var abilities: [Setting] {
    guard let plugin else { return [] }
    return section.settings.filter { $0.page == plugin && $0.kind == .ability }
  }

  /// Its log, on the page of a plugin Olm.app runs.
  private var log: Setting? {
    plugin == nil ? nil : section.settings.first { $0.page == plugin && $0.kind == .log }
  }

  /// Uninstall, on the page of a plugin that did not come with Olm.
  private var uninstall: Setting? {
    plugin == nil ? nil : section.settings.first { $0.page == plugin && $0.kind == .uninstall }
  }

  /// Plugins' own page takes a plugin to install.
  private var installs: Bool { section.id == "plugins" && plugin == nil && model.installer != nil }

  /// The plugins that have a page of their own, each reached from its switch.
  private var pages: Set<String> { Set(section.settings.compactMap(\.page)).union(Self.nativePages(section, stored: model.stored)) }

  /// The plugins whose page Olm.app draws itself rather than from settings in the share, Workspaces'
  /// layouts, WorkspacesPage.swift, a plugin keeping files, and a plugin declaring shortcuts,
  /// PluginShortcuts.swift, offered while its switch is listed.
  static func nativePages(_ section: SettingsSection, stored: [Stored] = []) -> Set<String> {
    guard section.id == "plugins" else { return [] }
    let listed = Set(section.settings.compactMap(\.plugin))
    let keyed = section.settings.filter { !$0.shortcuts.isEmpty }.compactMap(\.plugin)
    return Set([WorkspacesPage.plugin] + stored.map(\.plugin) + keyed).intersection(listed)
  }

  var body: some View {
    ScrollViewReader { proxy in
    ScrollView {
      GlassGroup {
        VStack(alignment: .leading, spacing: Space.group) {
          PageHeader(title: owner?.title ?? section.title, note: note)
          if plugin == nil, section.id == model.sections.first?.id, !model.conflicts.isEmpty {
            // Every key in conflict on the window's first page, each a way to its row.
            KeyConflictsCard(model: model)
          }
          if installs { InstallRow(model: model) }
          if plugin != nil, let text = owner.flatMap({ $0.details ?? $0.summary }), !text.isEmpty {
            // What the plugin is, its long description or else its short one, under its name.
            DescriptionBox(text: text)
          }
          CardList(rows) { setting in
            // A plugin with a page of its own is reached by the gear just before its switch, so
            // every switch stays in the one column at the right. On its own page the switch reads
            // Enabled, since the header already names the plugin.
            SettingRow(setting: setting, model: model,
              page: plugin == nil ? setting.plugin.flatMap { pages.contains($0) ? $0 : nil } : nil,
              ownSwitch: plugin != nil && setting.plugin == plugin)
              .searchMark(model, SearchTarget.setting(setting.id))
          }
          .units(rows)
          if plugin != nil, let shortcuts = owner?.shortcuts, !shortcuts.isEmpty {
            // What the plugin asks keys for, each set or cleared here, PluginShortcuts.swift.
            ShortcutsCard(shortcuts: shortcuts, plugin: owner?.title ?? "", model: model, page: model.appsPage)
          }
          if plugin == WorkspacesPage.plugin {
            WorkspacesLayouts(model: model, workspaces: model.workspaces)
          }
          if let plugin, !model.stored(by: plugin).isEmpty {
            StoredCard(items: model.stored(by: plugin), model: model)
          }
          if !abilities.isEmpty {
            // What the plugin asks Olm to do with Olm's permissions, each turned off here or under
            // the permission on the Permissions page, the same setting, docs/DESIGN-APP-PLUGINS.md.
            CardSection("Permissions") {
              CardList(abilities) { ability in
                AbilityRow(setting: ability, model: model)
                  .searchMark(model, SearchTarget.setting(ability.id))
              }
            }
          }
          if let plugin, let blocked = model.blocked[plugin], !blocked.isEmpty {
            // What its sandbox refused it, each door with a switch that allows it or blocks it again
            // and keeps its row, or saying why it is never offered, docs/DESIGN-APP-PLUGINS.md A block
            // is offered, not hidden.
            CardSection("What its sandbox blocked") {
              CardList(blocked) { block in BlockRow(block: block, plugin: plugin, model: model) }
            }
          }
          if let plugin {
            let granted = ExternalPlugins.granted[plugin] ?? []
            if !granted.isEmpty {
              // What was allowed on its install page, to read, changed only by a new version asking.
              CardSection("What it was allowed") {
                // Each line says which of the install page's groups it stood in.
                CardList(granted.flatMap { g in g.lines.map {
                  PluginOffer.Line(id: $0.id, text: $0.text, detail: ([g.title] + [$0.detail].compactMap { $0 }).joined(separator: " · "))
                } }) { line in
                  VStack(alignment: .leading, spacing: Space.related / 2) {
                    Text(line.text).onTitleLine()
                    if let detail = line.detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
                  }
                  .fixedSize(horizontal: false, vertical: true)
                  .frame(maxWidth: .infinity, alignment: .leading)
                }
              }
            }
          }
          if let log {
            LogRow(setting: log, model: model)
              .searchMark(model, SearchTarget.setting(log.id))
              .cardRow()
              .glassCard()
          }
          if let uninstall, let plugin {
            UninstallRow(setting: uninstall, model: model, plugin: plugin, title: owner?.title ?? plugin)
              .searchMark(model, SearchTarget.setting(uninstall.id))
              .cardRow()
              .glassCard()
          }
        }
        .padding(Space.edge)
        // Room under Back and Forward, which sit in the window's top bar beside its buttons.
        .padding(.top, model.pageTop)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    // The gap is measured from the window's edge at the top too, since nothing is drawn over the
    // pane, so the page sits the same distance from all four edges.
    .ignoresSafeArea(.container, edges: .top)
    .softTopEdge()
    .pluginDrop(installs, model)
    .searchJump(model, proxy, Set((rows + abilities + [log, uninstall].compactMap { $0 }).map { SearchTarget.setting($0.id) }))
    }
    // Whether Olm holds each permission, which an ability's switch waits for.
    .onAppear { if !abilities.isEmpty { model.recheck() } }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      if !abilities.isEmpty { model.recheck() }
    }
  }

  private var note: (text: String, symbol: String) {
    if let refusal = model.refusal { return (refusal, "exclamationmark.triangle") }
    if model.reloadDue { return ("Applies when this window closes", "arrow.clockwise") }
    return ("", "arrow.clockwise")
  }
}

/// One door the sandbox refused a plugin, what it tried, when and by which program, and a switch that
/// allows it or blocks it again, or why Olm never offers it. The row stays whichever way it is set.
struct BlockRow: View {
  let block: ExternalPlugins.Blocked
  let plugin: String
  @ObservedObject var model: SettingsModel

  private static let clock: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f
  }()

  private var detail: String {
    let b = block.block
    let when = b.process.isEmpty ? "Allowed after it was blocked"
      : (b.times > 1 ? "Blocked \(b.times) times, last at " : "Blocked at ") + Self.clock.string(from: b.last) + ", by " + b.process
    return ([when] + [b.never, block.note].compactMap { $0 }.map { $0.prefix(1).uppercased() + $0.dropFirst() })
      .joined(separator: " · ")
  }

  private var key: String { plugin + "|" + block.id }
  /// The way the switch was just flipped, shown at once while Olm applies it.
  private var pending: Bool? { model.unblocking[key] }

  private func allowed(_ grant: String) -> Binding<Bool> {
    Binding(get: { pending ?? block.allowed }, set: { on in
      guard on != (pending ?? block.allowed), !model.offerBusy else { return }
      model.unblock(plugin, grant, on: on)
    })
  }

  var body: some View {
    HStack(alignment: .titleLine, spacing: Space.pad) {
      VStack(alignment: .leading, spacing: Space.related / 2) {
        Text(block.block.text).onTitleLine()
        Text(detail).font(.caption).foregroundStyle(.secondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: Space.pad)
      HStack(spacing: Space.pad) {
        Spacer(minLength: 0)
        if let grant = block.block.grant, block.block.never == nil {
          // Always there, so applying grows nothing.
          ProgressView()
            .controlSize(.mini)
            .opacity(pending == nil ? 0 : 1)
          Toggle(block.block.text, isOn: allowed(grant))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
            .disabled(model.offerBusy)
            .help(block.allowed ? "Allowed on this Mac, off blocks it again from its next use"
              : "Blocked, on allows it on this Mac from its next use")
        }
      }
      .frame(width: Space.control)
      .onTitleLine()
    }
  }
}

/// One line in a glass capsule as wide as its words, at the header's right, a long refusal wrapped to
/// two lines in its place rather than pushing the header.
struct Note: View {
  let text: String
  let symbol: String

  /// What a note says, carried up to the top bar.
  struct Words: Equatable {
    let text: String
    let symbol: String
  }

  var body: some View {
    // As wide as its words on one line, and only a long refusal wraps to two, at most 420 wide.
    ViewThatFits(in: .horizontal) {
      capsule(Label(text, systemImage: symbol).lineLimit(1).fixedSize())
      capsule(Label(text, systemImage: symbol).lineLimit(2).frame(width: 420, alignment: .leading))
    }
  }

  private func capsule(_ content: some View) -> some View {
    content
      .font(.callout).foregroundStyle(.secondary)
      .padding(.horizontal, Space.pad).padding(.vertical, Space.related + 2)
      .glassCard(cornerRadius: 999)
  }
}

struct SettingRow: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel
  /// The plugin page the gear before the control opens, nil for a row with none.
  var page: String? = nil
  /// The plugin's own switch on its own page, titled Enabled, its description left to the box above.
  var ownSwitch = false

  var body: some View {
    // The reset button sits a pad's gap before the control, in the control's column of fixed width,
    // and keeps its place when hidden, so the reset appearing moves nothing in the row.
    let canReset = setting.differs && setting.locked == nil
    VStack(alignment: .leading, spacing: Space.pad) {
    HStack(alignment: .titleLine, spacing: Space.pad) {
      label
      Spacer(minLength: Space.pad)
      HStack(spacing: Space.pad) {
        Spacer(minLength: 0)
        UndoButton(shown: canReset) { model.change(setting, to: .none, reset: true) }
        if let page {
          PageButton(help: "Settings of \(setting.title)") { model.pluginPage = page }
        }
        control.labelsHidden()
      }
      .frame(width: Space.control)
      .onTitleLine()
    }
      // A text of several lines takes the row's whole width under its title, since a list of
      // entries is wider than the control column.
      if setting.kind == .text, (setting.lines ?? 1) > 1 { TextSetting(setting: setting, model: model) }
      if setting.kind == .picks { PicksSetting(setting: setting, model: model) }
    }
    // A list of checkboxes shows each click at once and stays live while it is saved.
    .disabled(setting.locked != nil || (model.busy.contains(setting.id) && setting.kind != .picks))
    .help(setting.locked ?? "")
  }

  @ViewBuilder private var label: some View {
    VStack(alignment: .leading, spacing: Space.related / 2) {
      HStack(spacing: Space.pad) {
        Text(ownSwitch ? "Enabled" : setting.title)
        // A plugin's keys in conflict, on its row in Plugins, docs/DESIGN-APP-KEYCONFLICTS.md.
        if !ownSwitch, setting.kind == .switch, let plugin = setting.plugin {
          ConflictCount(count: model.conflicts(of: plugin).count)
        }
        // Beside the title, so a change grows no row and a row keeps no room for it.
        if setting.locked == nil, model.waitsForReload(setting) {
          Label("Applies on reload", systemImage: "arrow.clockwise").font(.caption).foregroundStyle(.secondary)
        }
      }
      .onTitleLine()
      if let detail = setting.detail, !detail.isEmpty, !(ownSwitch && detail == setting.summary) {
        Text(detail).font(.caption).foregroundStyle(.secondary)
      }
      if let locked = setting.locked {
        Text("Locked, \(locked)").font(.caption).foregroundStyle(.secondary)
      }
    }
  }

  private var choice: Binding<String> {
    Binding(get: { setting.value.text ?? "" }, set: { value in
      if value != setting.value.text { model.change(setting, to: .text(value)) }
    })
  }

  private var flag: Binding<Bool> {
    Binding(get: { setting.value.flag ?? false }, set: { value in
      if value != setting.value.flag { model.change(setting, to: .flag(value)) }
    })
  }

  @ViewBuilder private var control: some View {
    switch setting.kind {
    case .choice:
      Picker(setting.title, selection: choice) {
        ForEach(setting.choices) { choice in Text(choice.title).tag(choice.value) }
        if let v = setting.value.text, !setting.choices.contains(where: { $0.value == v }) {
          Text(v).tag(v)
        }
      }
      .fixedSize()
    case .switch:
      // The mini switch System Settings draws, so a row's switch never outweighs its title.
      Toggle(setting.title, isOn: flag)
        .toggleStyle(.switch)
        .controlSize(.mini)
    case .checkbox:
      Toggle(setting.title, isOn: flag)
        .toggleStyle(.checkbox)
    case .handler:
      HandlerSetting(setting: setting, model: model)
    case .picks:
      // Drawn under the title across the row, PicksSetting.
      EmptyView()
    case .text:
      if (setting.lines ?? 1) > 1 { EmptyView() } else { TextSetting(setting: setting, model: model) }
    case .number:
      NumberSetting(setting: setting, model: model)
    case .font:
      Picker(setting.title, selection: choice) {
        ForEach(FontChoices.names(including: setting.value.text), id: \.self) { name in
          Text(SettingFormat.font(name)).tag(name)
        }
      }
      .fixedSize()
    case .review:
      // A plugin kept from running until its page is read, InstallPage.swift.
      Button("Review") { model.reviewPlugin(String(setting.id.dropFirst(SettingsModel.heldPrefix.count))) }
        .disabled(model.offerBusy)
    case .uninstall:
      // A folder Olm cannot take, which only its author can mend.
      Button("Uninstall", role: .destructive) {
        model.askUninstall(String(setting.id.dropFirst(SettingsModel.heldPrefix.count)), setting.title)
      }
      .disabled(model.offerBusy)
    case .apps, .keys, .sizes, .ability, .log:
      // Drawn by their own page, AppsView, or a row of their own, AbilityRow and LogRow, never as a row here.
      EmptyView()
    case .other:
      Text(String(describing: setting.value))
    }
  }
}

/// A number typed, a few digits and its unit, sent on Return or when the field is left. One outside its
/// range is not taken, the header saying the range, and the field goes back to what is set.
struct NumberSetting: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel
  @FocusState private var focused: Bool

  private var shown: String { SettingFormat.number(setting.value.number ?? 0, step: setting.step, unit: setting.unit) }

  private var text: Binding<String> {
    Binding(get: { model.texts[setting.id] ?? shown }, set: { value in
      model.texts[setting.id] = String(value.filter { $0.isNumber || $0 == "." || $0 == "," }.prefix(6))
    })
  }

  private var range: String? {
    guard let lo = setting.min, let hi = setting.max else { return nil }
    let e = SettingFormat.entry(step: setting.step, unit: setting.unit)
    func word(_ v: Double) -> String { SettingFormat.number(v, step: setting.step, unit: setting.unit) }
    return "from \(word(lo)) to \(word(hi)) \(e.unit)"
  }

  var body: some View {
    HStack(spacing: Space.related) {
      TextField(setting.title, text: text)
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
        .monospacedDigit()
        .frame(width: Space.digits)
        .focused($focused)
        .onSubmit(send)
        .onChange(of: focused) { if !focused { send() } }
        .onDisappear(perform: send)
        .help(range.map { "A number \($0)" } ?? "")
      UnitLabel(SettingFormat.entry(step: setting.step, unit: setting.unit).unit)
    }
  }

  private func send() {
    guard let typed = model.texts.removeValue(forKey: setting.id), typed != shown else { return }
    guard let v = SettingFormat.value(typed, step: setting.step, unit: setting.unit),
      v >= setting.min ?? v, v <= setting.max ?? v else {
      model.refusal = "\(setting.title) takes a number\(range.map { " " + $0 } ?? "")."
      return
    }
    if v != setting.value.number { model.change(setting, to: .number(v)) }
  }
}

/// A text setting's field, sent when Return is pressed or the field is left, a text past its length
/// cut there as it is typed.
struct TextSetting: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel
  @FocusState private var focused: Bool

  private var text: Binding<String> {
    Binding(get: { model.texts[setting.id] ?? setting.value.text ?? "" }, set: { value in
      model.texts[setting.id] = setting.maxLength.map { String(value.prefix($0)) } ?? value
    })
  }

  var body: some View {
    if let lines = setting.lines, lines > 1 {
      // Return starts a new entry, so the words are sent when the box is left or the page closes.
      TextEditor(text: text)
        .font(.body.monospaced())
        .scrollContentBackground(.hidden)
        .padding(Space.related)
        .frame(height: CGFloat(lines) * 17 + Space.related * 2)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
        .overlay(alignment: .topLeading) {
          if text.wrappedValue.isEmpty, let placeholder = setting.placeholder {
            Text(placeholder).font(.body.monospaced()).foregroundStyle(.tertiary)
              .padding(Space.related).padding(.leading, 5).allowsHitTesting(false)
          }
        }
        .focused($focused)
        .onChange(of: focused) { if !focused { send() } }
        .onDisappear(perform: send)
    } else {
      TextField(setting.title, text: text, prompt: setting.placeholder.map { Text($0) })
        .textFieldStyle(.roundedBorder)
        .frame(width: Space.field)
        .focused($focused)
        .onSubmit(send)
        .onChange(of: focused) { if !focused { send() } }
        .onDisappear(perform: send)
    }
  }

  private func send() {
    guard let text = model.texts.removeValue(forKey: setting.id) else { return }
    if text != (setting.value.text ?? "") { model.change(setting, to: .text(text)) }
  }
}

/// A list of names checked off what Olm.app finds, a checkbox each, the found ones first and the
/// fixed ones after, saved in that order. A name saved and no longer found stays listed, checked,
/// so it can be taken off. What macOS kept from Olm is said under the list, with the way to the
/// permission that lifts it.
struct PicksSetting: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel

  private var picked: [String] {
    if let draft = model.picksDrafts[setting.id] { return draft }
    if case .names(let n) = setting.value { return n }
    return []
  }

  /// One thing to check, saved by its id, with the icon of the application it belongs to.
  private struct Option: Identifiable {
    let id: String
    let title: String
    let app: String?
  }

  private var found: [Option] {
    switch setting.source {
    case "browsers": return model.browsers?.targets.map { Option(id: $0.id, title: $0.title, app: $0.path) } ?? []
    default: return []
    }
  }

  /// What is found now and the fixed names, and nothing else, so a name saved and gone is not
  /// shown and leaves the saved list on the next click.
  private var options: [Option] {
    let all = found + setting.fixed.map { Option(id: $0, title: $0, app: nil) }
    guard setting.ordered else { return all }
    let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    return Picks.arrange(all.map(\.id), by: model.picksDrafts[setting.id + ".order"] ?? setting.order).compactMap { byID[$0] }
  }

  private var drag: SettingsModel.PicksDrag? { model.picksDrag.flatMap { $0.setting == setting.id ? $0 : nil } }

  private func lands(_ count: Int) -> Int? {
    drag.map { Picks.lands($0.from, moved: $0.by, height: Space.rowHeight, count: count) }
  }

  var body: some View {
    let options = self.options, to = lands(options.count)
    VStack(alignment: .leading, spacing: Space.related) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(options.enumerated()), id: \.element.id) { at, option in
          row(option, at, options.map(\.id))
            .frame(maxWidth: .infinity, minHeight: Space.rowHeight, maxHeight: Space.rowHeight, alignment: .leading)
            .offset(y: aside(at, to))
            .animation(drag?.id == option.id ? nil : .snappy(duration: 0.18), value: to)
            .zIndex(drag?.id == option.id ? 1 : 0)
        }
      }
      if setting.source == "browsers", let hidden = model.browsers?.hidden, !hidden.isEmpty {
        VStack(alignment: .leading, spacing: Space.related) {
          Text("macOS lets Olm read \(hidden.joined(separator: " and "))'s profiles only with Full Disk Access. Add Olm to the list, turn it on, and come back here.")
            .font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
          Button("Open Full Disk Access") {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
              NSWorkspace.shared.open(url)
            }
          }
        }
        .padding(.top, Space.related)
      }
    }
    .onAppear { if setting.source == "browsers" { model.browsers = Browsers.refresh(share: model.share) } }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      if setting.source == "browsers" { model.browsers = Browsers.refresh(share: model.share) }
    }
  }

  /// How far a row stands from its place while one is dragged, the one held where the pointer has it
  /// and those it passed one row over.
  private func aside(_ at: Int, _ to: Int?) -> CGFloat {
    guard let drag, let to else { return 0 }
    if at == drag.from { return drag.by }
    if at > drag.from, at <= to { return -Space.rowHeight }
    if at < drag.from, at >= to { return Space.rowHeight }
    return 0
  }

  @ViewBuilder private func row(_ option: Option, _ at: Int, _ ids: [String]) -> some View {
    let on = picked.contains(option.id), held = drag?.id == option.id
    HStack(spacing: Space.related) {
      Toggle(option.title, isOn: Binding(get: { on }, set: { flip(option.id, $0) }))
        .toggleStyle(.checkbox)
        .labelsHidden()
      HStack(spacing: Space.related) {
        if let app = option.app {
          Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable().frame(width: Space.mark, height: Space.mark)
        }
        Text(option.title)
        if setting.ordered {
          Spacer(minLength: Space.pad)
          // Kept in place while another order is in force, so choosing one moves nothing.
          Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
            .opacity(setting.movable ? 1 : 0)
            .help("Drag to reorder")
        }
      }
      .frame(maxHeight: .infinity)
      .contentShape(Rectangle())
      .onTapGesture { flip(option.id, !on) }
      .gesture(dragging(option.id, at, ids), including: setting.movable ? .all : .subviews)
    }
    .background {
      if held { RoundedRectangle(cornerRadius: Space.related, style: .continuous).fill(.regularMaterial).padding(.horizontal, -Space.related) }
    }
  }

  private func dragging(_ id: String, _ at: Int, _ ids: [String]) -> some Gesture {
    DragGesture(minimumDistance: 4, coordinateSpace: .global)
      .onChanged { g in
        let from = drag?.id == id ? drag?.from ?? at : at
        model.picksDrag = .init(setting: setting.id, id: id, from: from, by: g.translation.height)
      }
      .onEnded { g in
        let to = Picks.lands(at, moved: g.translation.height, height: Space.rowHeight, count: ids.count)
        // Every row is already where it lands, so nothing moves as the order is taken.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
          model.picksDrag = nil
          guard to != at else { return }
          let next = Picks.move(ids, from: at, to: to)
          // Those not found now, a profile turned off, keep a place after the rest.
          let order = next + setting.order.filter { !next.contains($0) }
          model.picksDrafts[setting.id + ".order"] = order
          model.change(setting, to: .names(order), as: ".order")
        }
      }
  }

  private func flip(_ id: String, _ on: Bool) {
    var set = Set(picked)
    if on { set.insert(id) } else { set.remove(id) }
    let next = options.map(\.id).filter { set.contains($0) }
    if next != picked {
      model.picksDrafts[setting.id] = next
      model.change(setting, to: .names(next))
    }
  }
}

/// Which app macOS opens a scheme with, every app that can, Olm among them, read live from Launch
/// Services rather than saved, since it is a fact about the Mac. Choosing one asks macOS, which shows
/// its own question, and the row reads the answer again once it is given and whenever the window is
/// shown. A web scheme is changed through http, which macOS keeps https beside.
struct HandlerSetting: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel

  private var scheme: String { setting.scheme ?? "https" }

  var body: some View {
    let current = model.handlers[scheme] ?? ""
    let apps = Self.apps(for: scheme)
    Picker(setting.title, selection: Binding(get: { current }, set: { choose($0) })) {
      ForEach(apps, id: \.path) { url in
        Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
          .tag(url.path)
      }
      if !apps.contains(where: { $0.path == current }) { Text("Unknown").tag(current) }
    }
    .fixedSize()
    .onAppear { model.readHandler(scheme) }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      model.readHandler(scheme)
    }
  }

  static func apps(for scheme: String) -> [URL] {
    guard let probe = URL(string: scheme + "://example.com") else { return [] }
    var seen = Set<String>()
    return NSWorkspace.shared.urlsForApplications(toOpen: probe)
      .filter { seen.insert($0.path).inserted }
      .sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
  }

  private func choose(_ path: String) {
    guard path != model.handlers[scheme], !path.isEmpty else { return }
    let web = scheme == "https" || scheme == "http"
    NSWorkspace.shared.setDefaultApplication(at: URL(fileURLWithPath: path),
      toOpenURLsWithScheme: web ? "http" : scheme) { _ in
      Task { @MainActor in model.readHandler(scheme) }
    }
  }
}

/// The fonts a font setting offers, the system's two and every family installed, with the one in
/// use first when it is none of them.
enum FontChoices {
  @MainActor static let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

  @MainActor static func names(including current: String?) -> [String] {
    var out = [".AppleSystemUIFont", ".AppleSystemUIFontMonospaced"]
    if let current, !current.isEmpty, !out.contains(current), !families.contains(current) { out.append(current) }
    return out + families
  }
}

/// Glass where the system has it, macOS 26 and later, and the material it replaced before that.
struct GlassGroup<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    if #available(macOS 26, *) {
      GlassEffectContainer(spacing: Space.group) { content }
    } else {
      content
    }
  }
}

extension View {
  @ViewBuilder func glassCapsule() -> some View {
    if #available(macOS 26, *) {
      glassEffect(.regular.interactive(), in: Capsule())
    } else {
      background(.thinMaterial, in: Capsule())
    }
  }

  @ViewBuilder func glassCard(cornerRadius: CGFloat = Space.corner) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    if #available(macOS 26, *) {
      glassEffect(.regular, in: shape)
    } else {
      background(.regularMaterial, in: shape)
    }
  }

  @ViewBuilder func softTopEdge() -> some View {
    if #available(macOS 26, *) {
      scrollEdgeEffectStyle(.soft, for: .top)
    } else {
      self
    }
  }
}
