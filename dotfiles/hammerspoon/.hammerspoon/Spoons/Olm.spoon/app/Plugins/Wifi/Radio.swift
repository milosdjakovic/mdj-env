// What the Wi-Fi list reads and runs, step 7.4c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WIFI.md.
// The interface is CoreWLAN behind WFRadio, so olm-fixtures drives the list over a stand-in. Joining
// and the saved networks are networksetup run with arguments, never a shell, as the Lua runs it,
// since joining through CoreWLAN holds its caller for the whole association. The password is asked
// in a system dialog with a secure field, the one surface outside the chooser, as hs.dialog is in
// the Lua, since the input field has no secure mode.

import AppKit
import CoreWLAN
import Foundation

/// The Wi-Fi interface, hs.wifi's part of the Lua.
public protocol WFRadio: Sendable {
  /// The interface's name, en0, nil where this Mac has none.
  func device() -> String?
  func details() -> WFDetails
  /// The joined network's name as macOS answers it, blanks where it withholds it.
  func current() -> String?
  /// Every network in range, once per access point. It blocks, so it is called off the main thread.
  func scan() -> [WFScanned]
  /// What macOS's own last scan found, at once and without scanning, names withheld as a scan's are.
  func cached() -> [WFScanned]
  func setPower(_ on: Bool)
  func disassociate()
  /// Joins a network the last scan saw, nil where it saw none of that name, otherwise the refusal or
  /// nil text on success. It blocks for the association, so it is called off the main thread.
  func associate(_ name: String, password: String?) -> WFRun?
}

extension WFRadio {
  public func associate(_ name: String, password: String?) -> WFRun? { nil }
}

/// CoreWLAN's interface, read afresh at every call, as hs.wifi reads it.
public struct WFCoreWLAN: WFRadio {
  public init() {}

  /// The networks the last scan and the cache answered, by name, kept to join one without a scan.
  static let seen = WFSeen()

  func iface() -> CWInterface? { CWWiFiClient.shared().interface() }

  public func device() -> String? { iface()?.interfaceName }

  public func details() -> WFDetails {
    guard let i = iface() else { return WFDetails(power: false) }
    let rssi = i.rssiValue()
    return WFDetails(power: i.powerOn(), transmitRate: i.transmitRate(), rssi: rssi == 0 ? nil : rssi)
  }

  public func current() -> String? { iface()?.ssid() }

  public func scan() -> [WFScanned] {
    guard let i = iface(), let found = try? i.scanForNetworks(withName: nil) else { return [] }
    Self.seen.keep(found)
    return found.map { WFScanned(ssid: $0.ssid, rssi: $0.rssiValue, security: Self.modes($0)) }
  }

  public func cached() -> [WFScanned] {
    let found = iface()?.cachedScanResults() ?? []
    Self.seen.keep(found)
    return found.map { WFScanned(ssid: $0.ssid, rssi: $0.rssiValue, security: Self.modes($0)) }
  }

  /// The words hs.wifi gives a network's security, which the model reads for None and Enterprise.
  static func modes(_ n: CWNetwork) -> [String] {
    var out: [String] = []
    if n.supportsSecurity(.none) { out.append("None") }
    if [.dynamicWEP, .wpaEnterprise, .wpaEnterpriseMixed, .wpa2Enterprise, .enterprise, .wpa3Enterprise]
      .contains(where: { n.supportsSecurity($0) }) { out.append("Enterprise") }
    if [.WEP, .wpaPersonal, .wpaPersonalMixed, .wpa2Personal, .personal, .wpa3Personal, .wpa3Transition, .OWE, .oweTransition]
      .contains(where: { n.supportsSecurity($0) }) { out.append("Personal") }
    return out
  }

  public func setPower(_ on: Bool) { try? iface()?.setPower(on) }

  public func associate(_ name: String, password: String?) -> WFRun? {
    guard let i = iface(), let network = Self.seen.network(name) else { return nil }
    do {
      try i.associate(to: network, password: password)
      return WFRun(code: 0, out: "", err: "")
    } catch {
      let e = error as NSError
      return WFRun(code: Int32(truncatingIfNeeded: e.code), out: "", err: "\(e.code) \(e.localizedDescription)")
    }
  }

  public func disassociate() { iface()?.disassociate() }
}

/// What networksetup answered.
public struct WFRun: Sendable, Equatable {
  public var code: Int32
  public var out: String
  public var err: String

  public init(code: Int32, out: String, err: String) {
    self.code = code
    self.out = out
    self.err = err
  }
}

public enum WFTool {
  public static let networksetup = "/usr/sbin/networksetup"

  /// networksetup with these arguments, both streams read as they come, stopped after limit seconds,
  /// nil where it would not start or ran past the limit.
  public static func run(_ tool: String, _ args: [String], limit: TimeInterval = 30) async -> WFRun? {
    await withCheckedContinuation { (done: CheckedContinuation<WFRun?, Never>) in
      let p = Process()
      p.executableURL = URL(fileURLWithPath: tool)
      p.arguments = args
      let out = Pipe(), err = Pipe()
      p.standardOutput = out
      p.standardError = err
      p.standardInput = FileHandle.nullDevice
      let once = WFOnce(done)
      let box = WFStreams()
      let group = DispatchGroup()
      for (pipe, isOut) in [(out, true), (err, false)] {
        group.enter()
        DispatchQueue.global(qos: .utility).async {
          box.set(pipe.fileHandleForReading.readDataToEndOfFile(), out: isOut)
          group.leave()
        }
      }
      p.terminationHandler = { proc in
        let code = proc.terminationStatus
        group.notify(queue: .global(qos: .utility)) {
          let (o, e) = box.get()
          once.resume(WFRun(code: code, out: String(decoding: o, as: UTF8.self), err: String(decoding: e, as: UTF8.self)))
        }
      }
      do { try p.run() } catch {
        try? out.fileHandleForWriting.close()
        try? err.fileHandleForWriting.close()
        return once.resume(nil)
      }
      DispatchQueue.global().asyncAfter(deadline: .now() + limit) {
        if p.isRunning { p.terminate() }
        once.resume(nil)
      }
    }
  }

  /// The password for a network, from a system dialog with a secure field, nil when cancelled or
  /// empty, hs.dialog.textPrompt's way in the Lua.
  /// The app never comes forward, as the list does not, since on macOS 27 asking to activate from
  /// behind left the dialog under the app in front, found on 2026-12-06. Its window takes key as a
  /// nonactivating panel above other windows, the list panel's way.
  @MainActor public static func askPassword(_ name: String) -> String? {
    let alert = NSAlert()
    alert.messageText = "Join \(name)"
    alert.informativeText = "Enter the network password."
    alert.addButton(withTitle: "Join")
    alert.addButton(withTitle: "Cancel")
    let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
    alert.accessoryView = field
    alert.layout()
    let window = alert.window
    if let panel = window as? NSPanel {
      panel.styleMask.insert(.nonactivatingPanel)
      panel.becomesKeyOnlyIfNeeded = false
    }
    // Above the list, which stands at the pop up menu level, so the dialog is never under it.
    // runModal sets the modal panel level as it starts, measured on 2026-12-06, so the level is set
    // again once the modal session runs, and holds from there.
    let above = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
    window.level = above
    window.collectionBehavior.insert(.moveToActiveSpace)
    window.center()
    window.initialFirstResponder = field
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(field)
    RunLoop.main.perform(inModes: [.modalPanel]) {
      window.level = above
      window.orderFrontRegardless()
      window.makeKey()
      window.makeFirstResponder(field)
    }
    guard alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty else { return nil }
    return field.stringValue
  }
}

/// The scanned networks by name, the strongest of each kept.
final class WFSeen: @unchecked Sendable {
  private let lock = NSLock()
  private var byName: [String: CWNetwork] = [:]
  func keep(_ found: Set<CWNetwork>) {
    lock.lock(); defer { lock.unlock() }
    for n in found {
      guard let name = WFModel.readable(n.ssid) else { continue }
      if let had = byName[name], had.rssiValue >= n.rssiValue { continue }
      byName[name] = n
    }
  }
  func network(_ name: String) -> CWNetwork? { lock.lock(); defer { lock.unlock() }; return byName[name] }
}

final class WFStreams: @unchecked Sendable {
  private let lock = NSLock()
  private var out = Data(), err = Data()
  func set(_ data: Data, out isOut: Bool) {
    lock.lock()
    if isOut { out = data } else { err = data }
    lock.unlock()
  }
  func get() -> (Data, Data) {
    lock.lock()
    defer { lock.unlock() }
    return (out, err)
  }
}

final class WFOnce: @unchecked Sendable {
  private let lock = NSLock()
  private var done: CheckedContinuation<WFRun?, Never>?
  init(_ done: CheckedContinuation<WFRun?, Never>) { self.done = done }
  func resume(_ value: WFRun?) {
    lock.lock()
    let d = done
    done = nil
    lock.unlock()
    d?.resume(returning: value)
  }
}
