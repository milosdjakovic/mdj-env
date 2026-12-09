// Tmux Sessions' pure half in Olm.app, step 9.2c4 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-TMUX.md,
// the twin of plugins/tmuxsessions's engine, list and terminal backends. What tmux printed becomes the
// sessions and every window across them, ordered by the windows jumped to last, the rows the list
// shows, which terminal a fresh attach opens into, and what a jump does. Held to
// test/fixtures/tmuxsessions/model.json, which test/tmuxsessions-record.lua records from the Lua.

import Foundation
import OlmKit

public struct TMSession: Equatable, Sendable {
  public struct Window: Equatable, Sendable {
    public var index: String
    public var name: String
    public var active: Bool
  }
  public var name: String
  public var attached: Bool
  public var windows: [Window]
}

/// One window across every session, target the "session:index" a jump and the order both name it by.
public struct TMWindow: Equatable, Sendable {
  public var session: String
  public var index: String
  public var name: String
  public var active: Bool
  public var sessionAttached: Bool
  public var target: String
}

public struct TMRow: Equatable, Sendable {
  public var title: String
  public var subtitle: String
  public var icon: String
  public var enabled: Bool
  public var pinned: Bool
  /// The window on screen, its session attached and this its active window, which wears the ring.
  public var chosen: Bool
  /// The target a jump goes to, nil for the row saying there is nothing.
  public var go: String?
  /// What a failed jump names.
  public var label: String?
}

/// One terminal a fresh attach can open into, a provider file of the Lua plugin.
public struct TMTerminal: Equatable, Sendable {
  public enum Attach: Equatable, Sendable {
    /// Scripted through the terminal's own dictionary: the words after `tell application id ... to`
    /// that open a window running the command.
    case script(String)
    /// Through open and the terminal's own argv: the app name, and what goes between --args and the
    /// tmux command.
    case open(String, [String])
  }
  public var name: String
  public var bundle: String
  public var attach: Attach
}

/// What a jump does, decided from what tmux and the machine answered.
public enum TMJump: Equatable, Sendable {
  /// A client is attached: retarget it, then raise this terminal, nil where none is known.
  case switchClient(tty: String, raise: String?)
  /// Nothing is attached: this terminal opens a fresh attach.
  case open(TMTerminal)
  /// Neither can be done, and why.
  case none(String)
}

public enum TMModel {
  public static let id = "tmuxSessions"
  public static let placeholder = "Search sessions and windows"
  public static let iconWindow = "window"
  public static let iconTerminal = "terminal"

  /// tmux's -F columns are split on a pipe, since hs.execute hands a tab back as an underscore.
  static let sep = "|"
  public static let sessionsArgs = ["list-sessions", "-F", "#{session_name}|#{session_attached}"]
  public static let windowsArgs = ["list-windows", "-a", "-F", "#{session_name}|#{window_index}|#{window_name}|#{window_active}"]
  public static let clientsArgs = ["list-clients", "-F", "#{client_tty}"]

  /// Each non empty line split on the separator, every field kept, empty ones too, the Lua _run.
  public static func lines(_ out: String?) -> [[String]] {
    guard let out else { return [] }
    return out.split(separator: "\n", omittingEmptySubsequences: true).map {
      $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
    }
  }

  /// engine:sessions(), in the order tmux listed them, a session listed twice kept once, each with
  /// its windows, a window of a session not listed dropped. nil output is tmux not answering.
  public static func sessions(sessionsOut: String?, windowsOut: String?) -> [TMSession] {
    var order: [TMSession] = []
    var at: [String: Int] = [:]
    for f in lines(sessionsOut) {
      guard let name = f.first, !name.isEmpty, at[name] == nil else { continue }
      at[name] = order.count
      order.append(TMSession(name: name, attached: f.count > 1 && f[1] == "1", windows: []))
    }
    for f in lines(windowsOut) {
      guard let name = f.first, let i = at[name], f.count > 2 else { continue }
      order[i].windows.append(TMSession.Window(index: f[1], name: f[2], active: f.count > 3 && f[3] == "1"))
    }
    return order
  }

  /// engine:windows(), one per window across every session, remembered ones first in the order last
  /// reached, every other after them in session then index order.
  public static func windows(_ sessions: [TMSession], order: [String]) -> [TMWindow] {
    var out: [TMWindow] = []
    for s in sessions {
      for w in s.windows {
        out.append(TMWindow(session: s.name, index: w.index, name: w.name, active: w.active,
          sessionAttached: s.attached, target: s.name + ":" + w.index))
      }
    }
    return Recency.order(out, order) { $0.target }
  }

  /// Every target that exists now, which the remembered order is pruned to.
  public static func valid(_ sessions: [TMSession]) -> [String] {
    sessions.flatMap { s in s.windows.map { s.name + ":" + $0.index } }
  }

  /// lib/recency's prune: the order with every key not valid dropped, nil where nothing was.
  public static func pruned(_ order: [String], valid: [String]) -> [String]? {
    let keep = Set(valid.map { Array($0.utf8) })
    let out = order.filter { keep.contains(Array($0.utf8)) }
    return out.count == order.count ? nil : out
  }

  /// The list's rows, the window's name over its session.
  public static func rows(_ windows: [TMWindow]) -> [TMRow] {
    windows.map {
      TMRow(title: $0.name, subtitle: $0.session, icon: iconWindow, enabled: true, pinned: false,
        chosen: $0.sessionAttached && $0.active, go: $0.target, label: $0.name + " in " + $0.session)
    }
  }

  /// The one row saying there is no session, chooser.lua's explain.
  public static func explain(_ place: String) -> TMRow {
    TMRow(title: "No tmux sessions", subtitle: "Start one, then search " + place, icon: iconWindow, enabled: false,
      pinned: true, chosen: false, go: nil, label: nil)
  }

  /// The launcher scope's rows, the window rows or the row saying there are none.
  public static func scopeRows(_ windows: [TMWindow]) -> [TMRow] {
    let out = rows(windows)
    return out.isEmpty ? [explain("again")] : out
  }

  // MARK: The terminals

  /// The plugin's own order, which a machine nobody named a terminal on takes.
  public static let terminals = [
    TMTerminal(name: "Ghostty", bundle: "com.mitchellh.ghostty", attach: .script("new window with configuration {command:%@}")),
    TMTerminal(name: "Terminal", bundle: "com.apple.Terminal", attach: .script("do script %@")),
    TMTerminal(name: "iTerm", bundle: "com.googlecode.iterm2", attach: .script("create window with default profile command %@")),
    TMTerminal(name: "Alacritty", bundle: "org.alacritty", attach: .open("Alacritty", ["-e"])),
    TMTerminal(name: "WezTerm", bundle: "com.github.wez.wezterm", attach: .open("WezTerm", ["start", "--"])),
  ]

  /// engine:currentProviderName(): the stored choice where it is installed, else the first installed.
  public static func current(stored: String?, installed: (String) -> Bool) -> TMTerminal? {
    if let stored, let t = terminals.first(where: { $0.name == stored && installed($0.bundle) }) { return t }
    return terminals.first { installed($0.bundle) }
  }

  public struct Choice: Equatable, Sendable {
    public var title: String
    public var subtitle: String
    public var value: String
    public var current: Bool
    public var enabled: Bool
  }

  /// The Terminal action's choices, one a terminal, the one in force current, one not installed dimmed.
  public static func choices(stored: String?, installed: (String) -> Bool) -> [Choice] {
    let now = current(stored: stored, installed: installed)?.name
    return terminals.map {
      let usable = installed($0.bundle)
      return Choice(title: $0.name, subtitle: usable ? "Installed" : "Not installed", value: $0.name,
        current: $0.name == now, enabled: usable)
    }
  }

  /// An AppleScript string literal, a backslash doubled and a double quote escaped.
  public static func asQuote(_ s: String) -> String {
    "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
  }

  /// A POSIX shell single quoted word.
  public static func shq(_ s: String) -> String {
    "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  /// The script a scripted terminal runs to open an attach, nil for one opened through its argv.
  public static func script(_ t: TMTerminal, target: String) -> String? {
    guard case .script(let words) = t.attach else { return nil }
    let cmd = "tmux attach-session -t " + asQuote(target)
    return "tell application id " + asQuote(t.bundle) + " to " + words.replacingOccurrences(of: "%@", with: asQuote(cmd))
  }

  /// The arguments open is run with to open an attach, nil for a scripted terminal. No shell runs
  /// them, so the target goes as it is.
  public static func openArgs(_ t: TMTerminal, target: String) -> [String]? {
    guard case .open(let app, let lead) = t.attach else { return nil }
    return ["-na", app, "--args"] + lead + ["tmux", "attach-session", "-t", target]
  }

  /// The shell line the Lua runs for those arguments, what the fixture recorded.
  public static func shellLine(open: String, _ args: [String]) -> String {
    shq(open) + " " + args.dropLast().joined(separator: " ") + " " + shq(args.last ?? "")
  }

  /// The first attached client's tty, nil for none.
  public static func firstTty(_ clientsOut: String?) -> String? {
    lines(clientsOut).first?.first
  }

  /// engine:goTo's decision: an attached client retargeted and the one running terminal raised, or
  /// the chosen one where none or several run, else the chosen terminal opening a fresh attach.
  public static func jump(clientsOut: String?, stored: String?, installed: (String) -> Bool, running: (String) -> Bool) -> TMJump {
    let chosen = current(stored: stored, installed: installed)
    if let tty = firstTty(clientsOut) {
      let up = terminals.filter { running($0.bundle) }
      return .switchClient(tty: tty, raise: up.count == 1 ? up[0].bundle : chosen?.bundle)
    }
    guard let chosen else { return .none("no terminal is installed") }
    return .open(chosen)
  }

  public static func switchArgs(tty: String, target: String) -> [String] {
    ["switch-client", "-c", tty, "-t", target]
  }

  public static let refused = "tmux refused to switch that client"
}
