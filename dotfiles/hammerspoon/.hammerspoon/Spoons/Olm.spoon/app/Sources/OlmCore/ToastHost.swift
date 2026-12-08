// The message, colour and report toasts drawn by Olm.app, step 8.7 of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TOASTS.md, root/compose.lua's three toast panels ported: each laid out by ToastLayout,
// centred in the visible frame of the screen Olm's placement picks, and shown on the swift chooser's own
// panel window, PanePanel with a panel's config, so a toast stands on the cheat sheet's glass at its
// level with the same motion, never key. One window a kind, reused, so a burst replaces the toast on
// screen rather than stacking. A message stays 1.2 seconds and a colour 1.1, and a report five, its
// countdown redrawn each second, with its Dismiss chip taking it down early, the one toast a click lands on.
//
// Main thread only.

import AppKit
@preconcurrency @testable import OlmChooser

@MainActor
public final class ToastHost {
  /// The pane tokens of the half on screen now, and where a laid out toast stands, a frame in
  /// Hammerspoon's screen space, measured from the top of the primary screen.
  private let tokens: () -> Any?
  private let place: (ToastLayout.Built) -> [String: Double]?
  private let measure = PaneMeasure()
  private var panes: [String: PanePanel] = [:]
  private var timers: [String: Timer] = [:]
  private var report: (title: String, rows: [ToastLayout.Row], left: Int)?
  private var unsupported: Set<String> = []

  public init(tokens: @escaping () -> Any?, place: @escaping (ToastLayout.Built) -> [String: Double]?) {
    self.tokens = tokens
    self.place = place
  }

  /// Whether the toast of a kind, message, color or report, is on screen.
  public func isShowing(_ kind: String) -> Bool { panes[kind]?.isVisible ?? false }

  /// A line of text, for something a person cannot see any other way.
  @discardableResult public func message(_ text: String) -> Bool {
    guard show("message", .message(text)) else { return false }
    after("message", ToastLayout.messageSeconds) { [weak self] in self?.panes["message"]?.hide() }
    return true
  }

  /// A colour a pick copied, #RRGGBB, its swatch beside it.
  @discardableResult public func color(_ hex: String) -> Bool {
    guard show("color", .color(hex)) else { return false }
    after("color", ToastLayout.colorSeconds) { [weak self] in self?.panes["color"]?.hide() }
    return true
  }

  /// A titled list, a line per thing an action touched, up five seconds with the count shown.
  @discardableResult public func report(title: String, rows: [ToastLayout.Row]) -> Bool {
    report = (title, rows, ToastLayout.reportSeconds)
    guard showReport() else { report = nil; return false }
    timers["report"]?.invalidate()
    timers["report"] = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, var r = self.report else { return }
        r.left -= 1
        self.report = r
        if r.left <= 0 { self.dismissReport() } else { _ = self.showReport() }
      }
    }
    return true
  }

  /// Every toast taken down, as the app quits.
  public func hideAll() {
    for t in timers.values { t.invalidate() }
    timers = [:]
    report = nil
    for p in panes.values { p.hide() }
  }

  private func dismissReport() {
    timers["report"]?.invalidate()
    timers["report"] = nil
    report = nil
    panes["report"]?.hide()
  }

  private func showReport() -> Bool {
    guard let r = report else { return false }
    return show("report", .report(title: r.title, rows: r.rows, secondsLeft: r.left))
  }

  private func after(_ kind: String, _ seconds: Double, _ fn: @escaping @MainActor () -> Void) {
    timers[kind]?.invalidate()
    timers[kind] = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
      MainActor.assumeIsolated { fn() }
    }
  }

  /// Lays the toast out and shows it on its kind's window, false where it could not be laid out.
  private func show(_ kind: String, _ toast: ToastLayout.Toast) -> Bool {
    guard let built = ToastLayout.build(toast, tokens: tokens(), measure: measure), let f = place(built),
      let x = f["x"], let y = f["y"], let w = f["w"], let h = f["h"],
      let data = try? JSONSerialization.data(withJSONObject: SheetGrid.shifted(built)) else {
      NSLog("Olm toast: the %@ toast could not be laid out", kind)
      return false
    }
    let (elements, missed) = PaneElements.read(data, size: NSSize(width: w, height: h))
    for name in missed where !unsupported.contains(name) {
      unsupported.insert(name)
      NSLog("Olm toast: an element the app cannot draw was left out, %@", name)
    }
    // The Dismiss chip, the one element a click lands on, in the window's own coordinates.
    var targets: [PaneTarget] = []
    for e in SheetGrid.shifted(built) where e["id"] as? String == ToastLayout.dismiss && e["type"] as? String == "rectangle" {
      let r = e["frame"] as? [String: Any] ?? [:]
      func n(_ k: String) -> CGFloat { CGFloat((r[k] as? Double) ?? 0) }
      targets.append(PaneTarget(id: ToastLayout.dismiss, area: NSBezierPath(rect: NSRect(x: n("x"), y: n("y"), width: n("w"), height: n("h")))))
    }
    let pane = panes[kind] ?? PanePanel(findHost: { _ in nil }, config: PaneConfig(panel: true, level: .popUpMenu,
      onClick: kind == "report" ? { [weak self] id in
        MainActor.assumeIsolated { if id == ToastLayout.dismiss { self?.dismissReport() } }
      } : nil))
    panes[kind] = pane
    pane.place(NSRect(x: x, y: y, width: w, height: h))
    pane.draw(elements, targets: targets, radius: CGFloat(built.radius),
      scroll: PaneScroll(height: CGFloat(h), reset: true, thumb: false))
    pane.show()
    return true
  }
}
