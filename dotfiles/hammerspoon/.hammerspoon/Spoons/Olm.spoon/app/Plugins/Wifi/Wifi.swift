// Wi-Fi, a core list built into Olm.app, step 7.4c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WIFI.md,
// the port of plugins/wifi/init.lua. Every row and every rule is WFModel's, held to the fixtures the
// Lua model records, so this file keeps the interface, the scan in flight and the runs.
//
// - An open scans, and the rows answer at once from what recent scans saw, the Looking for networks
//   row standing while a scan is in flight with nothing else listed, and again through rowsLanded
//   once it landed. One scan runs at a time, given up after twenty seconds, its saved networks read
//   from networksetup first, and a nameless scan never replaces a named list.
// - An open with nothing seen yet, the first after the app starts, lists what macOS's own last scan
//   found at once, since a cold scan takes seconds, measured 3.4 on 2026-12-06, where Hammerspoon,
//   running for days, always has its sightings. The saved networks are read before that first
//   answer, about 45 ms, so a saved network is starred from the start rather than moving to the top
//   when the scan lands.
// - Choosing a network keeps the list up, its row turning a spinner and saying Joining until the join
//   ends, the rows redrawn as it goes through rowsLanded, so nothing closes while Olm is waiting,
//   Milos's call on 2026-12-06. The password dialog opens over the list. Joined, the network leads
//   the list as Connected.
// - Choosing the first row turns Wi-Fi on or disconnects. A saved or open network joins through
//   networksetup with no password, a secured one asks for its password in a system dialog first, and
//   a saved one whose join failed asks once. A failed join is said on the toast.
// - A password typed into Olm's dialog is kept in the login keychain once its join lands, one item per
//   network named "Olm Wi-Fi: name", and the next join of that network uses it and asks nothing,
//   since on macOS 27 only macOS itself can use the password it saved, Milos's call on 2026-12-06. A
//   kept password that is refused asks for the password again and the new one replaces it. Forget
//   Password in the actions pane removes one, Olm Settings all of them, WFSecrets.
// - Every join says Joining and the name on the toast as it starts, unless the list is up, whose row
//   says it, Milos's call on 2026-12-06, and Joined once it landed, since networksetup scans before it
//   joins and the list has hidden. On macOS 27 networksetup cannot use a saved WPA3 network's
//   password and is refused, and macOS's own auto-join then joins with it within a second, measured
//   on 2026-12-06. So a refused join with no password waits up to a few seconds for macOS to land on
//   the network, and asks for its password once it does not, or lands on another.
// - A join goes through CoreWLAN with the network the last scan kept, which is refused or done in
//   about half a second, and through networksetup, which scans for seconds first, only for a name no
//   scan kept. The password dialog comes forward as a nonactivating panel, see WFTool.askPassword.
// - Names need Location Services. Without it the list shows the Allow row, whose choosing asks for
//   the app's own grant, step 7.4b.
//
// The list keeps no watch, so nothing stands aside while Hammerspoon serves the tool.

import Foundation
import OlmKit

public actor Wifi: ListSource {
  public static let id = "wifi"
  public nonisolated let manifest = Manifest(name: Wifi.id, title: "Wi-Fi", actions: [
    Action(id: "forgetPassword", title: "Forget Password"),
  ])

  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: Wifi.id, key: "passwords", title: "Wi-Fi passwords",
    holds: "The password of each network typed into Olm's dialog, so the network joins without asking again",
    place: .keychain(service: WFKeychain.service))]

  /// The Lua manifest's icons, by key, their sf entries.
  static let symbols = ["off": "wifi.slash", "connected": "wifi", "network": "antenna.radiowaves.left.and.right",
    "saved": "star", "permission": "hand.raised", "loading": "clock", "warn": "exclamationmark.triangle", "wifi": "wifi"]

  let radio: WFRadio
  let networksetup: String
  let clock: @Sendable () -> Double
  let askPassword: @Sendable (String) async -> String?
  let secrets: WFSecrets
  let askLocation: @Sendable () async -> Void
  let notify: @Sendable (String) -> Void
  let log: @Sendable (String) -> Void
  let macOSJoinWait: TimeInterval
  let connectionHold: TimeInterval
  let landingWait: TimeInterval

  private var sightings: [String: WFNetwork] = [:]
  private var saved: Set<String> = []
  private var scannedOnce = false
  private var savedRead = false
  /// Whether the list is up, where the turning row already says Joining and the toast would repeat it.
  private var shown = false
  private var scannedAt: Double = 0
  private var withheld = false
  private var joining: String?
  /// A join that succeeded and the moment to stop waiting for macOS to report it, since the join
  /// answers before the interface names the new network. The row turns until it does, so the list is
  /// redrawn with it at the top, Milos's report on 2026-12-06.
  private var landing: (name: String, until: Date)?
  private var scan: Task<Void, Never>?

  public init(radio: WFRadio = WFCoreWLAN(), networksetup: String = WFTool.networksetup,
              clock: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 },
              askPassword: @escaping @Sendable (String) async -> String? = { name in await MainActor.run { WFTool.askPassword(name) } },
              askLocation: @escaping @Sendable () async -> Void = { await MainActor.run { WFLocation.shared.ask() } },
              secrets: WFSecrets = WFKeychain(),
              notify: @escaping @Sendable (String) -> Void = { _ in },
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm wifi: %@", $0) },
              macOSJoinWait: TimeInterval = 4, connectionHold: TimeInterval = 3, landingWait: TimeInterval = 5) {
    self.landingWait = landingWait
    self.macOSJoinWait = macOSJoinWait
    self.connectionHold = connectionHold
    self.radio = radio
    self.networksetup = networksetup
    self.clock = clock
    self.askPassword = askPassword
    self.secrets = secrets
    self.askLocation = askLocation
    self.notify = notify
    self.log = log
  }

  // MARK: Scanning

  func sight(_ entry: WFNetwork) {
    sightings[entry.name] = WFModel.sighting(sightings[entry.name], entry, now: clock())
  }

  func nearby() -> [WFNetwork] {
    let now = clock()
    for (name, n) in sightings where !WFModel.fresh(n, now: now) { sightings[name] = nil }
    return Array(sightings.values)
  }

  /// The saved networks, from networksetup.
  func readSaved(_ device: String) async {
    guard let run = await WFTool.run(networksetup, ["-listpreferredwirelessnetworks", device], limit: WFModel.scanTimeout)
    else { return }
    saved = WFModel.savedNames(run.out)
    savedRead = true
  }

  /// Lists what macOS last saw while nothing but the joined network has been seen, the nameless left
  /// out and saying nothing about the grant, the scan in flight replacing it as it lands.
  func seedFromCache() {
    guard radio.device() != nil, radio.details().power else { return }
    let current = WFModel.readable(radio.current())
    guard nearby().allSatisfy({ $0.name == current }) else { return }
    for n in WFModel.reduce(radio.cached()) { sight(n) }
  }

  /// Starts a scan unless one is in flight. Its answer lands once, given up on after the time limit.
  func startScan(readSaved: Bool = true) {
    guard scan == nil else { return }
    guard let device = radio.device(), radio.details().power else {
      scannedOnce = true
      return
    }
    let radio = radio, tool = networksetup
    scan = Task {
      let names = readSaved ? await WFTool.run(tool, ["-listpreferredwirelessnetworks", device], limit: WFModel.scanTimeout) : nil
      let found: [WFScanned]? = await withTaskGroup(of: [WFScanned]?.self) { group in
        group.addTask { await Task.detached(priority: .userInitiated) { radio.scan() }.value }
        group.addTask {
          try? await Task.sleep(nanoseconds: UInt64(WFModel.scanTimeout * 1_000_000_000))
          return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
      }
      self.landed(saved: names.map { WFModel.savedNames($0.out) }, found: found)
    }
  }

  /// A scan landed, or ran past its limit with found nil. A nameless scan never replaces a named list
  /// and counts as a withheld grant only when the joined network is nameless too.
  func landed(saved names: Set<String>?, found: [WFScanned]?) {
    scan = nil
    scannedOnce = true
    if let names { saved = names }
    guard let found else { return }
    scannedAt = clock()
    let (list, said) = WFModel.landed(found, current: radio.current())
    for n in list { sight(n) }
    if let said { withheld = said }
  }

  // MARK: Rows

  /// The joined network as last read, kept through the moment a join switches networks.
  private var held: (name: String, details: WFDetails, at: Double)?

  /// What the interface says, except that a drop of the joined network is not shown while a join is
  /// under way or for connectionHold seconds after it was last read, since a switch reads as not
  /// connected for a moment on its way, Milos's call on 2026-12-06. Disconnecting and Wi-Fi turned
  /// off are shown at once.
  func steady() -> (details: WFDetails, current: String?) {
    let details = radio.details()
    let current = WFModel.readable(radio.current())
    if let current, WFModel.associated(details) {
      held = (current, details, clock())
      return (details, current)
    }
    guard details.power, let h = held, joining != nil || clock() - h.at < connectionHold else {
      if !details.power { held = nil }
      return (details, current)
    }
    return (h.details, h.name)
  }

  /// Ends the wait for a join to show once the interface names the network, or the wait ran out.
  func settleLanding() {
    guard let l = landing, landedOn(l.name) || Date() >= l.until else { return }
    landing = nil
    if joining == l.name { joining = nil }
  }

  func modelRows() -> [WFRow] {
    settleLanding()
    guard radio.device() != nil else { return WFModel.rows(WFView(hardware: false)) }
    let (details, current) = steady()
    if let current { sight(WFNetwork(name: current, rssi: details.rssi)) }
    withheld = WFModel.judge(withheld, current: current, details: details)
    return WFModel.rows(WFView(hardware: true, details: details, current: current, withheld: withheld,
      nearby: nearby(), saved: saved, joining: joining, scanning: scan != nil, scannedOnce: scannedOnce, app: "Olm"))
  }

  static func key(_ r: WFRow) -> String {
    switch r.item {
    case .join(let name, _): return "join:" + name
    case .none: return "none:" + r.title
    default: return r.item.id
    }
  }

  static func row(_ r: WFRow, busy: Bool = false) -> Row {
    Row(key: key(r), title: r.title, subtitle: r.subtitle ?? "", icon: .symbol(symbols[r.icon] ?? symbols["wifi"]!),
        pinned: r.pinned, inert: r.inert, busy: busy)
  }

  /// The rows, the one being joined turning, pending while a scan or a join is under way.
  func answer() -> RowsAnswer {
    let turning = joining.map { "join:" + $0 }
    return RowsAnswer(rows: modelRows().map { r in
        guard Self.key(r) == turning else { return Self.row(r) }
        var row = Self.row(r, busy: true)
        row.subtitle = "Joining"
        return row
      },
      pending: scan != nil || joining != nil)
  }

  // MARK: ListSource

  public func open(query: String) async -> Level {
    shown = true
    var fresh = false
    if !savedRead, scan == nil, let device = radio.device(), radio.details().power {
      await readSaved(device)
      fresh = savedRead
    }
    seedFromCache()
    startScan(readSaved: !fresh)
    return Level(placeholder: "Search Wi-Fi networks")
  }

  public func rows(_ query: Query) async throws -> RowsAnswer { answer() }

  /// The scan's landing, or the next change while a join is under way, looked for five times a
  /// second for a minute at most.
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? {
    if let scan {
      await scan.value
      return answer()
    }
    // A scan or a join that ended before the stage asked, the rows as they are now, never nil,
    // which would leave the list on the answer that said it was waiting.
    guard joining != nil else { return answer() }
    let before = answer()
    for _ in 0..<300 {
      try? await Task.sleep(nanoseconds: 200_000_000)
      if Task.isCancelled { return nil }
      let now = answer()
      if now != before { return now }
    }
    joining = nil
    return answer()
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let row = modelRows().first(where: { Self.key($0) == pick.key }) else { return [] }
    switch WFModel.choice(row.item, saved: saved, joining: joining) {
    case .disconnect?:
      held = nil
      radio.disassociate()
    case .locate?: await askLocation()
    case .power?:
      radio.setPower(true)
      sightings = [:]
      scannedOnce = false
    case .join?, .ask?:
      guard case .join(let name, _) = row.item else { return [] }
      if let kept = secrets.password(name) { join(name, password: kept, retried: false, kept: true) }
      else if WFModel.choice(row.item, saved: saved, joining: joining) == .join { join(name, password: nil, retried: false) }
      else {
        joining = name
        askThenJoin(name)
      }
      return [.rows(hold: true)]
    case nil: return []
    }
    return [.hide]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  /// Forget Password, on a network whose password Olm keeps, behind a confirm that leads with Cancel.
  public func actions(on pick: Pick) async -> [String: String]? {
    guard let name = network(pick.key), secrets.password(name) != nil else { return [:] }
    return ["forgetPassword": "Forget Password"]
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == "forgetPassword", let name = network(pick.key) else { return [] }
    return [Choice(ref: "cancel", title: "Cancel", icon: .symbol("xmark"), cancel: true),
      Choice(ref: "forget", title: "Forget the password Olm keeps for \(name)", icon: .symbol("trash"))]
  }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard action == "forgetPassword", choice == "forget", let name = network(pick.key) else { return [] }
    secrets.forget(name)
    notify("Olm forgot the password for \(name)")
    return [.rows(hold: false)]
  }

  /// The network a row names, a network to join or the joined one.
  func network(_ key: String) -> String? {
    switch modelRows().first(where: { Self.key($0) == key })?.item {
    case .join(let name, _)?: return name
    case .disconnect(let name?)?: return name
    default: return nil
    }
  }

  /// The password asked over the list, then the join, the row turning the whole time. Cancelled,
  /// nothing is joined and the row is still.
  func askThenJoin(_ name: String) {
    let ask = askPassword
    Task {
      try? await Task.sleep(nanoseconds: 150_000_000)
      if let typed = await ask(name) { self.join(name, password: typed, retried: true) } else { self.stopJoining() }
    }
  }

  /// A join through networksetup, off the actor. Its outcome is WFModel's: any output is a failure,
  /// and a join with no password that failed asks for one once.
  func join(_ name: String, password: String?, retried: Bool, kept: Bool = false) {
    guard let device = radio.device() else {
      notify("Wi-Fi cannot join without a Wi-Fi interface")
      return
    }
    joining = name
    if !shown { notify("Joining \(name)") }
    let tool = networksetup, args = WFModel.joinArgs(device: device, name: name, password: password), radio = radio
    Task {
      // CoreWLAN with the network the last scan saw, about half a second, and networksetup, which
      // scans for seconds first, only for a network no scan kept.
      let direct = await Task.detached(priority: .userInitiated) { radio.associate(name, password: password) }.value
      let run: WFRun?
      if let direct { run = direct } else { run = await WFTool.run(tool, args) }
      self.joined(name, run: run, password: password, retried: retried, kept: kept)
    }
  }

  func joined(_ name: String, run: WFRun?, password: String?, retried: Bool, kept: Bool = false) {
    joining = nil
    // The kept password refused, the password is asked again, and the new one replaces it once it joins.
    if kept, run.map({ WFModel.joinOutcome(code: $0.code, out: $0.out, err: $0.err, password: password, retried: true).outcome }) != .joined {
      log("joining \(name) with the kept password failed, \(run.map { $0.out + $0.err } ?? "no answer")")
      joining = name
      return askThenJoin(name)
    }
    let (outcome, said) = run.map { WFModel.joinOutcome(code: $0.code, out: $0.out, err: $0.err, password: password, retried: retried) }
      ?? (password == nil && !retried ? .ask : .failed, "networksetup did not answer")
    switch outcome {
    case .joined:
      // A password typed into the dialog is kept once it joined, so the next join asks nothing.
      if let password, !kept, !secrets.keep(name, password) { log("keeping the password for \(name) failed") }
      // The row keeps turning until the interface names the network, then the list redraws with it.
      if !landedOn(name) {
        joining = name
        landing = (name, Date().addingTimeInterval(landingWait))
      }
      // The list's row says it while the list is up, so the toast only speaks for a closed list.
      if !shown { notify("Joined \(name)") }
    case .ask: askUnlessMacOSJoins(name)
    case .failed:
      log("joining \(name) failed, \(said)")
      notify("Could not join \(name)")
    }
  }

  /// A join refused for want of a password, given the moment macOS's own auto-join takes to land on
  /// the network with the password it keeps, then the password asked.
  func askUnlessMacOSJoins(_ name: String) {
    joining = name
    let wait = macOSJoinWait
    Task {
      let start = Date()
      while Date().timeIntervalSince(start) < wait {
        try? await Task.sleep(nanoseconds: 100_000_000)
        if self.landedOn(name) {
          self.stopJoining()
          if !self.shown { self.notify("Joined \(name)") }
          return
        }
        // macOS's auto-join chose another network, so the password is asked at once.
        if Date().timeIntervalSince(start) > min(1.5, wait / 2), self.landedElsewhere(name) { break }
      }
      self.askThenJoin(name)
    }
  }

  func landedElsewhere(_ name: String) -> Bool {
    guard let now = WFModel.readable(radio.current()) else { return false }
    return now != name && WFModel.associated(radio.details())
  }

  func landedOn(_ name: String) -> Bool { WFModel.readable(radio.current()) == name && WFModel.associated(radio.details()) }

  func stopJoining() { joining = nil }

  /// Whether a join is under way, for the fixtures.
  public func joiningName() -> String? { joining }

  /// Waits for the scan in flight, for the fixtures.
  public func settle() async { await scan?.value }

  /// Nothing to let go of, the sightings kept for the next open as the Lua list keeps them.
  public func close() async { shown = false }
}
