// Tmux Sessions in Olm.app, step 9.2c4 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TMUX.md, under
// olm://tmuxsessions. Olm's own plugin moving, not a new one: every window across every tmux session,
// the windows jumped to last first in the recency.json Hammerspoon's list shares, choosing one
// retargeting the attached client or opening a fresh attach in the chosen terminal, and Terminal in
// the actions pane choosing which. tmux is read once an open, as the Lua list drops its held read on
// each open. A jump that fails says why.

import Foundation
import OlmKit

public actor TmuxSessions: ListSource {
  public static let id = "tmuxsessions"
  public static let stored = [Stored(plugin: TMModel.id, key: "terminal", title: "Tmux terminal",
    holds: "The terminal a fresh attach opens into", place: .file("~/.olm/data/tmuxSessions/terminal.json"), shared: false)]
  public nonisolated let manifest = Manifest(name: TmuxSessions.id, title: "Tmux Sessions", actions: [
    Action(id: "setTerminal", title: "Terminal"),
  ])

  /// The Lua manifest's icons, by key, their sf entries.
  static let symbols = [TMModel.iconWindow: "macwindow", TMModel.iconTerminal: "apple.terminal"]
  static let chosen = "circle.inset.filled"

  let system: any TMSystem
  let order: RecencyFile
  let terminal: TMTerminalFile
  let notify: @Sendable (String) -> Void

  private var tmuxPath: String?
  private var sessions: [TMSession] = []
  private var shown: [String: TMRow] = [:]

  public init(system: any TMSystem = TMLiveSystem(),
              order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: TMModel.id), label: "tmux"),
              terminal: TMTerminalFile = TMTerminalFile(),
              notify: @escaping @Sendable (String) -> Void = { NSLog("Olm tmux: %@", $0) }) {
    self.system = system
    self.order = order
    self.terminal = terminal
    self.notify = notify
  }

  /// tmux read afresh, and every remembered window that is gone forgotten, the Lua onPresent.
  func read() async {
    tmuxPath = system.tmux()
    guard let tmux = tmuxPath else {
      sessions = []
      return
    }
    async let s = system.run(tmux, TMModel.sessionsArgs)
    async let w = system.run(tmux, TMModel.windowsArgs)
    sessions = TMModel.sessions(sessionsOut: await s, windowsOut: await w)
    if let kept = TMModel.pruned(order.read(), valid: TMModel.valid(sessions)) { order.replace(kept) }
  }

  static func row(_ r: TMRow, key: String) -> Row {
    let icon: Icon = .symbol(r.chosen ? chosen : symbols[r.icon] ?? "macwindow")
    return Row(key: key, title: r.title, subtitle: r.subtitle, icon: icon, pinned: r.pinned, inert: !r.enabled)
  }

  public func open(query: String) async -> Level {
    await read()
    return Level(placeholder: TMModel.placeholder)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    guard tmuxPath != nil else {
      shown = [:]
      return RowsAnswer(rows: [Row(key: "none", title: "tmux is not installed", subtitle: "Tmux Sessions lists what tmux runs",
        icon: .symbol("exclamationmark.triangle"), pinned: true, inert: true)])
    }
    let rows = TMModel.scopeRows(TMModel.windows(sessions, order: order.read()))
    shown = Dictionary(rows.compactMap { r in r.go.map { ($0, r) } }, uniquingKeysWith: { first, _ in first })
    return RowsAnswer(rows: rows.map { Self.row($0, key: $0.go ?? "none") })
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard let r = shown[pick.key], let target = r.go else { return [] }
    let label = r.label ?? target
    Task { await self.jump(target, label: label) }
    return [.hide]
  }

  /// engine:goTo, a failure said rather than swallowed.
  func jump(_ target: String, label: String) async {
    if let why = await goTo(target) {
      notify("Could not reach \(label), \(why)")
    }
  }

  /// nil when it went, else why not.
  func goTo(_ target: String) async -> String? {
    guard let tmux = tmuxPath ?? system.tmux() else { return "tmux is not available" }
    let clients = await system.run(tmux, TMModel.clientsArgs)
    let system = system
    switch TMModel.jump(clientsOut: clients, stored: terminal.read(), installed: { system.installed($0) },
      running: { system.running($0) }) {
    case .switchClient(let tty, let raise):
      guard await system.run(tmux, TMModel.switchArgs(tty: tty, target: target)) != nil else { return TMModel.refused }
      if let raise { system.activate(raise) }
      order.touch(target)
      return nil
    case .open(let t):
      if let source = TMModel.script(t, target: target) {
        system.activate(t.bundle)
        if let why = await system.script(source) { return why }
      } else if let args = TMModel.openArgs(t, target: target) {
        if let why = await system.open(args) { return why }
      }
      order.touch(target)
      return nil
    case .none(let why):
      return why
    }
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    guard action == "setTerminal", let choice, TMModel.terminals.contains(where: { $0.name == choice }) else { return [] }
    terminal.write(choice)
    return []
  }

  public func choices(_ action: String, on pick: Pick) async -> [Choice] {
    guard action == "setTerminal" else { return [] }
    let system = system
    return TMModel.choices(stored: terminal.read(), installed: { system.installed($0) }).map {
      Choice(ref: $0.value, title: $0.title, subtitle: $0.subtitle, icon: .symbol(Self.symbols[TMModel.iconTerminal]!),
        current: $0.current, enabled: $0.enabled)
    }
  }

  public func close() async { shown = [:] }
}
