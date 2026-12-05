// Display Profiles' engine in Olm.app, plugins/displayprofiles/engine.lua's twin, step 7.1c of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-DISPLAY-PROFILES.md.
//
// - DPWatch hears every screen change and calls its handlers once a burst has settled, the Lua
//   engine's screen watcher and debounce, for the engine, the shadow and a list on screen alike.
// - DPEngine matches the attached displays, read through Core Graphics, against the merged profiles
//   and applies the first match through displayplacer run with arguments, skipping the one it applied
//   last so an arrangement's own screen events never loop. It applies only while the app serves
//   displayProfiles, the one applier rule. Until then it says what it would apply and runs nothing.
// - DPSystem is everything it asks of the Mac, so olm-fixtures drives it over a stand-in.

import AppKit
import Foundation

/// What the engine asks of the Mac.
public struct DPSystem: Sendable {
  /// The displays attached now.
  public var attached: @Sendable () async -> DPAttached
  /// What `displayplacer list` printed, nil where it failed or is not installed.
  public var list: @Sendable () async -> String?
  /// displayplacer run with these arguments, nil once done, else why not.
  public var apply: @Sendable ([String]) async -> String?

  public init(attached: @escaping @Sendable () async -> DPAttached, list: @escaping @Sendable () async -> String?,
              apply: @escaping @Sendable ([String]) async -> String?) {
    self.attached = attached
    self.list = list
    self.apply = apply
  }

  /// Core Graphics for the read and displayplacer, where Homebrew put it, for the list and the apply.
  public static func live(tool: String? = DPDisplays.tool()) -> DPSystem {
    DPSystem(attached: { DPDisplays.attached() },
      list: { guard let tool else { return nil }; return await DPDisplays.run(tool, ["list"]) },
      apply: { args in
        guard let tool else { return "displayplacer is not installed" }
        return await DPDisplays.run(tool, args) == nil ? "displayplacer failed or ran past its limit" : nil
      })
  }
}

public actor DPEngine {
  /// What one reconcile came to, the console line it said.
  public enum Outcome: Equatable, Sendable {
    case noMatch(count: Int, signature: String)
    /// The match was the profile applied last, so nothing ran.
    case unchanged(String)
    case applied(String)
    /// The match, not applied, since the app does not serve displayProfiles.
    case held(String)
    case failed(String, why: String)
  }

  let system: DPSystem
  let profiles: @Sendable () -> [DPProfile]
  let log: @Sendable (String) -> Void
  /// The signature of the profile applied last, the loop guard.
  private(set) var lastApplied: String?

  public init(system: DPSystem, profiles: @escaping @Sendable () -> [DPProfile],
              log: @escaping @Sendable (String) -> Void = { NSLog("Olm display profiles: %@", $0) }) {
    self.system = system
    self.profiles = profiles
    self.log = log
  }

  /// The profiles that name an id, in order, each said once when it names none.
  func prepared(say: Bool = false) -> [DPPrepared] {
    let (prepared, ignored) = DPModel.prepare(profiles())
    if say { for name in ignored { log("profile '\(name)' names no id, ignored") } }
    return prepared
  }

  func match(_ prepared: [DPPrepared]) async -> (DPPrepared?, DPAttached) {
    let attached = await system.attached()
    return (DPModel.match(prepared, ids: attached.ids, count: attached.count).map { prepared[$0] }, attached)
  }

  /// The name of the profile matching the displays attached now, nil for none.
  public func current() async -> String? {
    await match(prepared()).0?.name
  }

  /// Applies the profile matching the displays attached now, unless it was the last one applied and
  /// force is off, or applying is off.
  @discardableResult
  public func reconcile(force: Bool = false, applying: Bool) async -> Outcome {
    let (found, attached) = await match(prepared(say: true))
    guard let p = found else {
      let sig = DPModel.signature(attached.ids)
      log("no profile for \(attached.count) screens (\(sig))")
      return .noMatch(count: attached.count, signature: sig)
    }
    guard applying else {
      // Forgotten while Hammerspoon applies, so serving again applies whatever matches then.
      lastApplied = nil
      log("'\(p.name)' matches, applied by Hammerspoon while the app does not serve displayProfiles")
      return .held(p.name)
    }
    if !force, lastApplied == p.signature { return .unchanged(p.name) }
    return await run(p)
  }

  func run(_ p: DPPrepared) async -> Outcome {
    guard let args = DPModel.args(p.command) else {
      let why = "its command is not one displayplacer run"
      log("'\(p.name)' was not applied, \(why)")
      return .failed(p.name, why: why)
    }
    if let why = await system.apply(args) {
      // Forgotten, so the next settled change tries again rather than trusting an arrangement that
      // may be half made.
      lastApplied = nil
      log("'\(p.name)' was not applied, \(why)")
      return .failed(p.name, why: why)
    }
    lastApplied = p.signature
    log("applied '\(p.name)'")
    return .applied(p.name)
  }

  /// The command `displayplacer list` ends with, the arrangement attached now, nil when it cannot be
  /// read.
  public func currentCommand() async -> String? {
    DPModel.currentCommand(await system.list())
  }
}

/// Every screen change heard and its handlers called once a burst has settled, with the reason.
@MainActor public final class DPWatch {
  private let settle: () -> Double
  private var handlers: [() -> Void] = []
  private var pending: DispatchWorkItem?
  private var observer: NSObjectProtocol?

  /// settle is read at each change, so a wait changed in Olm Settings holds from the next one.
  public init(settle: @escaping () -> Double) {
    self.settle = settle
  }

  public func onSettled(_ handler: @escaping () -> Void) {
    handlers.append(handler)
  }

  public func start() {
    guard observer == nil else { return }
    observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                      object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.changed() }
    }
  }

  func changed() {
    pending?.cancel()
    let item = DispatchWorkItem { [weak self] in
      MainActor.assumeIsolated { self?.handlers.forEach { $0() } }
    }
    pending = item
    DispatchQueue.main.asyncAfter(deadline: .now() + max(0.2, settle()), execute: item)
  }
}
