// How every surface this library draws comes and goes, the chooser's window, its two floating panes,
// a preview pane in a window of its own and every CanvasPanel, the cheat sheets and the toasts among
// them. Opening fades in while the shape rises a few points and grows from a hair smaller, closing
// fades out while it shrinks back by half as much, both quick enough to read as a response rather
// than as a wait.
//
// ONE PLACE. The look is the motion block of settings.toml, which reaches the kit's motion
// tokens through root/uispec.lua and this file through setMotion in Entry.swift, the way every size
// the library draws with arrives from Lua, so one edit and a reload moves every surface. Nothing else
// in the library animates a surface. A view comes and goes through appear and disappear, a window
// through a WindowMotion, which is the same two over its content. Until the tokens arrive, and with
// a duration of zero, a surface comes and goes at once.
//
// THE COST. Everything here is Core Animation on the render server, an opacity and a transform
// animation on a layer whose model values are already where it ends, so no layout runs, no view
// draws and no Lua is asked while it plays, and a busy main thread cannot skip it. Never fade
// through a window's alphaValue animator, which AppKit steps on the main thread, so menu search,
// reading the menu bar right after it showed, opened with no fade at all.
//
// A KEY WINDOW stays key while it fades out and passes on what it hears, see WindowMotion.
//
// TURNING AROUND. A surface shown while it fades out fades back in from where it had got to, and
// the close that was cut short does nothing when it would have ended.
//
// A FLOATING PANE grows out of its bar group and shrinks back onto it, always above the bar, its
// glass at its own size throughout, see ShapeMotion.
//
// REDUCED MOTION. With Reduce Motion on in System Settings a surface stays still and only fades,
// and a floating pane opens and closes at once.

import Cocoa

enum Motion {
  // The kit's motion tokens, set by setMotion, none until they arrive. How far below its place a
  // shape starts and how much smaller, a closing shape travelling half.
  static var openDuration: CFTimeInterval = 0
  static var closeDuration: CFTimeInterval = 0
  static var rise: CGFloat = 0
  static var scale: CGFloat = 1
  static var openCurve = CAMediaTimingFunction(name: .linear)
  static var closeCurve = CAMediaTimingFunction(name: .linear)
  // How long a floating pane takes to grow out of its bar group and to fold back onto it.
  static var paneOpenDuration: CFTimeInterval = 0
  static var paneCloseDuration: CFTimeInterval = 0
  // How long a floating pane takes to fade in over its group before it grows, and to fade out off
  // it once it has shrunk back onto it.
  static var paneFadeDuration: CFTimeInterval = 0
  // The floating pane's own curves. It grows easing in and out, and shrinks easing out alone, so a
  // close moves the moment it is asked for, where the grow played backwards began on the grow's
  // long settle and read as a delay, and it still settles onto its group rather than snapping.
  static var paneCurve = CAMediaTimingFunction(name: .linear)
  static var paneCloseCurve = CAMediaTimingFunction(name: .linear)
  // How long the chooser's window takes to change shape while it is up, a preview pane arriving
  // beside the list or leaving it, see ReshapeMotion, and a bar group morphing as the list switches,
  // see BarMorph.
  static var reshapeDuration: CFTimeInterval = 0
  // How long a preview pane's new content takes to fade in, short so it reads as soon as it is ready.
  static var paneContentDuration: CFTimeInterval = 0
  // The curve of a reshape, the window's and a bar group's morphing beside it, so they move
  // together, the kit's reshapeCurve token, see lib/ui/style.lua.
  static var reshapeCurve = CAMediaTimingFunction(name: .linear)
  // The curve of the window's height following a list that fits its rows, the kit's fitCurve
  // token, easing out alone so the edge moves the moment the rows land, docs/DESIGN-FIT-HEIGHT.md.
  static var fitCurve = CAMediaTimingFunction(name: .linear)

  // Where a curve has got at t from 0 to 1, its two control points solved for x by Newton's method
  // and bisection, as Core Animation does, for a motion stepped by hand.
  static func progress(_ curve: CAMediaTimingFunction, _ t: CGFloat) -> CGFloat {
    var p1: [Float] = [0, 0], p2: [Float] = [0, 0]
    curve.getControlPoint(at: 1, values: &p1)
    curve.getControlPoint(at: 2, values: &p2)
    let (x1, y1, x2, y2) = (CGFloat(p1[0]), CGFloat(p1[1]), CGFloat(p2[0]), CGFloat(p2[1]))
    func bez(_ s: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat {
      3 * (1 - s) * (1 - s) * s * a + 3 * (1 - s) * s * s * b + s * s * s
    }
    let t = min(1, max(0, t))
    var s = t
    for _ in 0..<8 {
      let x = bez(s, x1, x2) - t
      let d = 3 * (1 - s) * (1 - s) * x1 + 6 * (1 - s) * s * (x2 - x1) + 3 * s * s * (1 - x2)
      if abs(x) < 1e-5 { return bez(s, y1, y2) }
      guard abs(d) > 1e-6 else { break }
      s = min(1, max(0, s - x / d))
    }
    var lo: CGFloat = 0, hi: CGFloat = 1
    s = t
    for _ in 0..<30 {
      let x = bez(s, x1, x2)
      if abs(x - t) < 1e-5 { break }
      if x < t { lo = s } else { hi = s }
      s = (lo + hi) / 2
    }
    return bez(s, y1, y2)
  }

  // MARK: Keys a closing window hears

  // Posts a key event to the application in front, for a window still key while it fades out, see
  // WindowMotion. False when there is no other application to post to, Hammerspoon itself in front,
  // or the event is not a key.
  static func passOn(_ event: NSEvent) -> Bool {
    guard [.keyDown, .keyUp, .flagsChanged].contains(event.type), let cg = event.cgEvent,
      let app = NSWorkspace.shared.frontmostApplication,
      app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    else { return false }
    cg.postToPid(app.processIdentifier)
    return true
  }

  // MARK: Views

  private static let fadeKey = "olm.motion.fade"
  private static let moveKey = "olm.motion.move"
  private static let tokenKey = "olm.motion.token"
  private static var tokens = 0

  static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

  // Fades view in where it stands, from however far a fade out had got.
  static func appear(_ view: NSView) {
    view.wantsLayer = true
    guard let layer = view.layer else { return }
    let from = layer.animation(forKey: fadeKey) != nil ? layer.presentation()?.opacity ?? 0 : 0
    settle(layer)
    view.alphaValue = 1
    guard openDuration > 0 else { return }
    play(view, layer, closing: false, from: from, token: nil)
  }

  // A preview pane's new content fading in where it stands, on the render server, the view itself
  // left opaque so nothing waits on the fade. Reduce Motion keeps it, since it is only a fade.
  static func fadeContent(_ view: NSView) {
    view.wantsLayer = true
    guard let layer = view.layer else { return }
    layer.removeAnimation(forKey: contentKey)
    guard paneContentDuration > 0 else { return }
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = 0
    fade.toValue = 1
    fade.duration = paneContentDuration
    fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
    layer.add(fade, forKey: contentKey)
  }

  private static let contentKey = "olm.motion.content"

  // Fades view out, then leaves it see through and calls done, unless it was shown again first.
  static func disappear(_ view: NSView, done: (() -> Void)? = nil) {
    view.wantsLayer = true
    guard let layer = view.layer, closeDuration > 0 else {
      rest(view)
      done?()
      return
    }
    tokens += 1
    let token = tokens
    CATransaction.begin()
    CATransaction.setCompletionBlock { [weak view] in
      guard let view, let layer = view.layer,
        layer.animation(forKey: fadeKey)?.value(forKey: tokenKey) as? Int == token
      else { return }
      rest(view)
      done?()
    }
    play(view, layer, closing: true, from: 1, token: token)
    CATransaction.commit()
  }

  // See through at once with nothing playing, where a surface waits until it next appears.
  static func rest(_ view: NSView) {
    view.alphaValue = 0
    if let layer = view.layer { settle(layer) }
  }

  private static func settle(_ layer: CALayer) {
    layer.removeAnimation(forKey: fadeKey)
    layer.removeAnimation(forKey: moveKey)
  }

  private static func play(_ view: NSView, _ layer: CALayer, closing: Bool, from: Float, token: Int?) {
    let duration = closing ? closeDuration : openDuration
    let curve = closing ? closeCurve : openCurve
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = from
    fade.toValue = closing ? 0 : 1
    fade.duration = duration
    fade.timingFunction = curve
    fade.fillMode = .forwards
    fade.isRemovedOnCompletion = !closing
    if let token { fade.setValue(token, forKey: tokenKey) }
    layer.add(fade, forKey: fadeKey)
    guard !still else { return }
    let away = offset(view, layer, rise: closing ? rise / 2 : rise, scale: closing ? 1 - (1 - scale) / 2 : scale)
    let move = CABasicAnimation(keyPath: "transform")
    move.fromValue = NSValue(caTransform3D: closing ? CATransform3DIdentity : away)
    move.toValue = NSValue(caTransform3D: closing ? away : CATransform3DIdentity)
    move.duration = duration
    move.timingFunction = curve
    move.fillMode = .forwards
    move.isRemovedOnCompletion = !closing
    layer.add(move, forKey: moveKey)
  }

  // The transform that puts a view's content rise points down the screen and scaled by scale about
  // its centre. The translation is in the superview's space, which AppKit gives the superlayer, so
  // its sign follows whether the superview is flipped, and the centre is the centre either way.
  private static func offset(_ view: NSView, _ layer: CALayer, rise: CGFloat, scale: CGFloat) -> CATransform3D {
    let size = view.bounds.size
    let px = size.width * (0.5 - layer.anchorPoint.x)
    let py = size.height * (0.5 - layer.anchorPoint.y)
    var t = CATransform3DMakeTranslation(px, py, 0)
    t = CATransform3DScale(t, scale, scale, 1)
    t = CATransform3DTranslate(t, -px, -py, 0)
    let down = view.superview?.isFlipped == true ? rise : -rise
    return CATransform3DConcat(t, CATransform3DMakeTranslation(0, down, 0))
  }
}

// One window's coming and going, through its content view. The content rests see through while the
// window is down, so a window ordered front before its fade is committed shows nothing rather than
// what it showed last time. A closing window fades out in place, takes no pointer from the moment
// the fade starts, and answers that it is down from then too.
//
// A window that took key stays key while it fades, since glass follows its window's key state and
// has no setting to hold the active look, so a window that gave up key at the start of its close
// drew darker and more opaque for the whole fade, seen at a two second close. A key it hears then
// is not its own, so its sendEvent hands the key to Motion.passOn, which posts it to the
// application in front, where it would have gone had the window gone down at once.
final class WindowMotion {
  let window: NSWindow
  // Whether a close is fading now, and whether the window took the pointer before it began.
  private(set) var closing = false
  private var ignored = false
  // Called once the window is down and its fade has ended, or at once for a close with no fade.
  var onDown: (() -> Void)?

  init(_ window: NSWindow) {
    self.window = window
    if let content = window.contentView { Motion.rest(content) }
  }

  // Whether the window is up and not on its way down.
  var isUp: Bool { window.isVisible && !closing }

  // order brings the window up, and the content fades in when it was down or going down.
  func show(_ order: () -> Void) {
    let fresh = !isUp
    endClose()
    order()
    if fresh, let content = window.contentView { Motion.appear(content) }
  }

  // animated false goes down at once, which a reload's cleanup asks for, and so does a close
  // duration of zero.
  func hide(animated: Bool = true) {
    let animated = animated && Motion.closeDuration > 0
    if animated && closing { return }
    guard animated, isUp, let content = window.contentView else {
      endClose()
      window.orderOut(nil)
      if let content = window.contentView { Motion.rest(content) }
      onDown?()
      return
    }
    closing = true
    closeGeneration += 1
    let generation = closeGeneration
    ignored = window.ignoresMouseEvents
    window.ignoresMouseEvents = true
    // Down when the fade ends, or by the backstop a beat after it should have, whichever comes
    // first, and only for this close. A fade whose animation is taken off its layer before it ends
    // never calls its completion, and the window then stood on screen as empty glass, closing and
    // so refusing every later close, until the next open, seen on 2026-11-30 and 2026-12-04. The
    // backstop says so in the log, so the next sighting names what took the fade away.
    let down: (Bool) -> Void = { [weak self] late in
      guard let self, self.closing, self.closeGeneration == generation else { return }
      if late {
        NSLog("Olm motion: a close ended by its backstop, the fade's completion never came")
        Motion.rest(content)
      }
      self.endClose()
      self.window.orderOut(nil)
      self.onDown?()
    }
    Motion.disappear(content) { down(false) }
    DispatchQueue.main.asyncAfter(deadline: .now() + Motion.closeDuration + 0.25) { down(true) }
  }

  // Which close is the latest, so a backstop or a completion left from an earlier one does nothing.
  private var closeGeneration = 0

  private func endClose() {
    guard closing else { return }
    closing = false
    window.ignoresMouseEvents = ignored
  }
}

// The chooser's window changing shape while it stays up, a list with no preview pane becoming one
// with a pane or the other way round, so the window widens to make room for the pane rather than
// jumping to its new size. The window's frame really changes, once a display frame, the way a window
// a person resizes does, so the window server draws its shadow and its outline for each frame and
// the glass draws its rim and the bend at its edge for the size it is. A mask over glass at a larger
// size drew neither right, decisions/olm-swift-chooser.md. It is stepped here rather than by
// AppKit's animated resize, which was as smooth but held the main thread until it ended, so Escape
// or a list's key pressed mid motion waited it out, Milos's report on 2026-11-06. Between frames the
// thread is free, so a key is heard at once, and the panel either ends the motion or turns it from
// where it stands. The clock starts on the first frame drawn, so a motion asked for while Lua is
// still busy with a list's switch does not land most of the way in. It plays on reshapeCurve, the
// bar's morph beside it on the same one. step lays the window out at a frame, in Hammerspoon's
// screen space, and done is called on the last. With Reduce Motion or a duration of zero it ends
// at once.
final class ReshapeMotion: NSObject {
  private var link: CADisplayLink?
  private var began: CFTimeInterval = 0
  private var from = NSRect.zero, to = NSRect.zero
  private var step: ((NSRect, CGFloat) -> Void)?
  private var done: (() -> Void)?
  private var curve = Motion.reshapeCurve
  var moving: Bool { link != nil }
  // Where the window stood on the last frame drawn, which a motion turned mid way starts from.
  private(set) var at = NSRect.zero

  // Plays from one frame to another on view's display, both in Hammerspoon's screen space.
  // curve is reshapeCurve for a width change and fitCurve for a height alone.
  func play(on view: NSView, from: NSRect, to: NSRect, curve: CAMediaTimingFunction = Motion.reshapeCurve,
    step: @escaping (NSRect, CGFloat) -> Void, done: @escaping () -> Void) {
    stop()
    guard Motion.reshapeDuration > 0, !Motion.still else { return done() }
    self.curve = curve
    self.from = from
    self.to = to
    self.step = step
    self.done = done
    at = from
    began = 0
    let link = view.displayLink(target: self, selector: #selector(tick(_:)))
    link.add(to: .main, forMode: .common)
    self.link = link
    // AppKit checks the cursor again on every frame the window's shape changes, and on this machine
    // setting it goes through the accessibility cursor generator, which draws the cursor image anew,
    // part of what stalled a widening, sampled on 2026-11-17. The window's cursor rects are off for
    // the motion and on again as it ends, which took a widening's stalls from about 61 ms to 44 ms
    // over five warm pushes each. Ignoring the mouse for the motion as well changed nothing.
    window = view.window
    window?.disableCursorRects()
  }

  private weak var window: NSWindow?

  @objc private func tick(_ link: CADisplayLink) {
    let start = CACurrentMediaTime()
    if began == 0 { began = link.timestamp }
    let t = min(1, CGFloat((link.targetTimestamp - began) / Motion.reshapeDuration))
    let u = Motion.progress(curve, t)
    // Each edge is mixed and rounded to a whole point on its own, so an edge only ever moves the way
    // it is going. Rounding the origin and the size instead let the far edge, their sum, step back
    // and forth where the curve moves less than a point a frame, which read as the window trembling
    // as it settled. Whole points, since a window's frame lands on one, a half point asked on a 2x
    // display coming back floored, both measured on 2026-11-06.
    func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { (a + (b - a) * u).rounded() }
    let minX = mix(from.minX, to.minX), maxX = mix(from.maxX, to.maxX)
    let minY = mix(from.minY, to.minY), maxY = mix(from.maxY, to.maxY)
    let frame = t >= 1 ? to : NSRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    at = frame
    step?(frame, t >= 1 ? 1 : u)
    if Perf.on {
      Perf.note(String(format: "reshape step t %.2f took %.1f ms", t, (CACurrentMediaTime() - start) * 1000), at: start)
    }
    if t >= 1 {
      let finish = done
      stop()
      finish?()
    }
  }

  // Ends at once with no callback, wherever it stood.
  func stop() {
    link?.invalidate()
    link = nil
    step = nil
    done = nil
    window?.enableCursorRects()
    window = nil
  }
}

// A bar group whose actions changed, the list switched in place, morphing from what it held to
// what it holds now, rather than snapping to its new width and words. The group stands at the wider
// of its two widths for the motion, and a mask on it, on the edge it is anchored to, goes from the
// old width to the new at the group's corner, on the reshape curve, while the old items, kept in a
// view of their own, crossfade with the new items on the same curve. Core Animation on the render server, like ReshapeMotion, over
// the same reshape duration, so a list switching in place moves the window and the group as one.
// done is called once it ends, unless stopped, and the group then lays out at its own width.
final class BarMorph {
  private var token = 0
  private weak var group: NSView?
  private var leaving: NSView?
  private var arriving: [NSView] = []
  private static let fadeKey = "olm.motion.morph.fade"
  private(set) var moving = false
  // While the window reshapes beside it the morph follows the window's own steps rather than a
  // clock of its own, see follow.
  private var following = false
  private var last: CGFloat = 0
  private var start = CGRect.zero, end = CGRect.zero
  private weak var mask: CALayer?
  private var done: (() -> Void)?

  // from and to in the group's own space, y measured down, at the group's full height.
  func play(group: NSView, from: NSRect, to: NSRect, radius: CGFloat, leaving: NSView,
    arriving: [NSView], done: @escaping () -> Void) {
    stop()
    guard Motion.reshapeDuration > 0, !Motion.still else {
      leaving.removeFromSuperview()
      return done()
    }
    group.wantsLayer = true
    leaving.wantsLayer = true
    guard let layer = group.layer, let leavingLayer = leaving.layer else {
      leaving.removeFromSuperview()
      return done()
    }
    moving = true
    token += 1
    let mine = token
    self.group = group
    self.leaving = leaving
    self.arriving = arriving
    func down(_ r: NSRect) -> CGRect {
      layer.contentsAreFlipped() ? r
        : CGRect(x: r.minX, y: group.bounds.height - r.maxY, width: r.width, height: r.height)
    }
    let start = down(from), end = down(to)
    self.start = start
    self.end = end
    self.done = done
    following = false
    last = 0
    let mask = CALayer()
    self.mask = mask
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    mask.backgroundColor = NSColor.black.cgColor // look-exempt, a mask's alpha, its colour never drawn
    mask.cornerRadius = radius
    mask.frame = end
    layer.mask = mask
    leavingLayer.opacity = 0
    CATransaction.commit()

    let d = Motion.reshapeDuration
    CATransaction.begin()
    CATransaction.setCompletionBlock { [weak self] in
      guard let self, self.moving, !self.following, self.token == mine else { return }
      self.finish()
    }
    func animate(_ target: CALayer, _ path: String, _ from: Any, _ to: Any, curve: CAMediaTimingFunction,
      length: CFTimeInterval, key: String) {
      let a = CABasicAnimation(keyPath: path)
      a.fromValue = from
      a.toValue = to
      a.duration = length
      a.timingFunction = curve
      target.add(a, forKey: key)
    }
    animate(mask, "bounds", NSValue(rect: CGRect(origin: .zero, size: start.size)),
      NSValue(rect: CGRect(origin: .zero, size: end.size)), curve: Motion.reshapeCurve, length: d, key: "bounds")
    animate(mask, "position", NSValue(point: CGPoint(x: start.midX, y: start.midY)),
      NSValue(point: CGPoint(x: end.midX, y: end.midY)), curve: Motion.reshapeCurve, length: d, key: "position")
    // The old items and the new crossfade over the whole length on the width's curve, so the words
    // change as the group does. On a linear clock of their own, the old over the first half and the
    // new over the second, they ran ahead of a width easing in and the new ones seemed to pop in,
    // Milos's reports on 2026-11-06.
    animate(leavingLayer, "opacity", 1, 0, curve: Motion.reshapeCurve, length: d, key: Self.fadeKey)
    arriving.forEach(fadeIn)
    CATransaction.commit()
  }

  // The new items fade in on the morph's clock. It starts when the morph is first drawn, as Core
  // Animation starts an animation with no begin time of its own, rather than when it was asked for,
  // since the Lua that asks goes on with the list's switch for a tenth of a second, and a clock
  // started then had the new items part way in on their first frame at the real length while the
  // width and the window, both clocked from their first frame, started from nothing, measured
  // against a try on 2026-11-06. Items built again later take the old items' begin time once Core
  // Animation has set it, so they keep in step.
  private func fadeIn(_ view: NSView) {
    view.wantsLayer = true
    guard let l = view.layer else { return }
    let a = CABasicAnimation(keyPath: "opacity")
    a.fromValue = 0
    a.toValue = 1
    a.duration = Motion.reshapeDuration
    a.timingFunction = Motion.reshapeCurve
    if let old = leaving?.layer, let anchor = old.animation(forKey: Self.fadeKey), anchor.beginTime > 0 {
      a.beginTime = l.convertTime(anchor.beginTime, from: old)
      a.fillMode = .backwards
    }
    l.add(a, forKey: Self.fadeKey)
  }

  // Items built again while the morph plays, the bar laying itself out anew as the selected row
  // changes, take the new items' place and their fade where it stands, rather than standing at full
  // strength at once, which read as the new words popping in, Milos's report on 2026-11-06.
  func adopt(_ views: [NSView]) {
    guard moving else { return }
    arriving = views
    if following {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      for view in views {
        view.wantsLayer = true
        view.layer?.opacity = Float(last)
      }
      CATransaction.commit()
    } else {
      views.forEach(fadeIn)
    }
  }

  // The morph at u of the way, from the window's reshape step, so the group's width and its words
  // move with the window's edge frame for frame, the way the preview pane is uncovered by it. On a
  // clock of its own on the render server, beside a window stepped on the main thread, the group
  // drifted against the edge that carries it, Milos's report on 2026-11-06. The first step takes
  // the morph off its own clock.
  func follow(_ u: CGFloat) {
    guard moving, let mask else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if !following {
      following = true
      mask.removeAllAnimations()
      leaving?.layer?.removeAnimation(forKey: Self.fadeKey)
      for view in arriving { view.layer?.removeAnimation(forKey: Self.fadeKey) }
    }
    last = u
    func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * u }
    mask.frame = CGRect(x: mix(start.minX, end.minX), y: mix(start.minY, end.minY),
      width: mix(start.width, end.width), height: mix(start.height, end.height))
    leaving?.layer?.opacity = Float(1 - u)
    for view in arriving { view.layer?.opacity = Float(u) }
    CATransaction.commit()
  }

  // Ends where it was going and calls done, the window's reshape having ended, or its own clock.
  func finish() {
    guard moving else { return }
    let then = done
    stop()
    then?()
  }

  // Ends at once with no callback, the mask, the old items and every fade gone.
  func stop() {
    moving = false
    following = false
    done = nil
    token += 1
    group?.layer?.mask = nil
    leaving?.removeFromSuperview()
    leaving = nil
    for view in arriving {
      view.layer?.removeAnimation(forKey: Self.fadeKey)
      view.layer?.opacity = 1
    }
    arriving = []
  }
}

// A floating pane growing out of its bar group and shrinking back onto it, always above the bar.
// The pane's glass stays at its full size the whole time and a mask at its corner shows as much of
// it as the motion has reached, since macOS draws glass by its size, frosted when large and clear
// when small, so a glass resized through the motion changed its look on the way. The mask starts on
// the group's rect and ends past the pane's edges by its shadow, so the rim and the shadow arrive
// with the shape rather than at the end. Everything is a function of one number, how open the pane
// is, so a motion cut short turns around from where it stands. Opening, the pane fades in over the
// group as it starts to grow and the group fades out under it, and closing does the same at the end
// of its shrink, the group fading back in under the pane. The pane's contents fade in as it grows.
// A mask and opacities on layers, stepped once a display frame so the group under it fades with it.
final class ShapeMotion: NSObject {
  private weak var view: NSView?
  private let content: NSView
  // The group the pane grows out of, faded against the pane, and its rect in the pane's coordinates.
  weak var group: NSView?
  var groupRect = NSRect.zero
  var radius: CGFloat = 0
  // How far past the pane's edges the mask ends, the room its glass's shadow takes.
  private let shadowRoom: CGFloat = 24

  private var link: CADisplayLink?
  // A window on no screen has no display to step by, so a timer steps it instead.
  private var timer: Timer?
  private var began: CFTimeInterval = 0
  private var duration: CFTimeInterval = 0
  private var curve = CAMediaTimingFunction(name: .linear)
  private var fromOpen: CGFloat = 0
  private var toOpen: CGFloat = 0
  private var fromClock: CGFloat = 0
  // The whole motion's length the way it is playing, open or close, which the fades are a share of.
  private var full: CFTimeInterval = 0
  private var ended: (() -> Void)?
  // Whether the motion playing has drawn a frame yet, which a close it has not is still whole on
  // screen.
  private var stepped = false

  // How open the pane is, 0 on its group and 1 whole, along the curve, which the shape follows, and
  // the same along the clock, which the fades follow so each takes its own time in seconds.
  private(set) var openness: CGFloat = 0
  private var clock: CGFloat = 0
  var moving: Bool { link != nil || timer != nil }

  init(_ view: NSView, content: NSView) {
    self.view = view
    self.content = content
  }

  // Opens from wherever it stands and calls done once whole, at once with nothing to play.
  func open(done: @escaping () -> Void) {
    move(to: 1, duration: Motion.paneOpenDuration, curve: Motion.paneCurve, done: done)
  }

  // Closes from wherever it stands and calls done once it has faded off its group.
  func close(done: @escaping () -> Void) {
    move(to: 0, duration: Motion.paneCloseDuration, curve: Motion.paneCloseCurve, done: done)
  }

  // Down at once, with no callback, for a pane closed with its chooser.
  func stop() {
    stopClock()
    ended = nil
    openness = 0
    clock = 0
    rest()
  }

  private func move(to target: CGFloat, duration full: CFTimeInterval, curve: CAMediaTimingFunction,
    done: @escaping () -> Void) {
    guard let view else { return done() }
    stopClock()
    ended = nil
    if !moving, openness == target { return finish(done) }
    guard full > 0, !Motion.still, !groupRect.isEmpty else {
      openness = target
      clock = target
      return finish(done)
    }
    self.full = full
    fromOpen = openness
    fromClock = clock
    toOpen = target
    duration = full * Double(abs(target - clock))
    self.curve = curve
    began = CACurrentMediaTime()
    ended = done
    stepped = false
    content.wantsLayer = true
    view.wantsLayer = true
    group?.wantsLayer = true
    if view.layer?.mask == nil {
      let mask = CALayer()
      mask.backgroundColor = NSColor.black.cgColor // look-exempt, a mask's alpha, its colour never drawn
      view.layer?.mask = mask
    }
    apply()
    if view.window?.screen != nil {
      let link = view.displayLink(target: self, selector: #selector(tick))
      link.add(to: .main, forMode: .common)
      self.link = link
    } else {
      let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.step() }
      RunLoop.main.add(timer, forMode: .common)
      self.timer = timer
    }
  }

  @objc private func tick(_ link: CADisplayLink) { step() }

  // A close from whole that has drawn no frame yet put back whole, with no callback, answering
  // whether it was one. The panel asks it as the chooser goes down, so a pane closed by the key that
  // closes the list, the Lua engine doing both in one turn, fades whole with the window rather
  // than folding under the fade and being cut halfway, Milos's report in step 1.4f's piece four.
  func takeBackUnplayedClose() -> Bool {
    guard moving, toOpen == 0, fromOpen == 1, !stepped else { return false }
    stopClock()
    ended = nil
    openness = 1
    clock = 1
    rest()
    return true
  }

  private func step() {
    stepped = true
    let t = duration > 0 ? min(1, CGFloat((CACurrentMediaTime() - began) / duration)) : 1
    openness = fromOpen + (toOpen - fromOpen) * Motion.progress(curve, t)
    clock = fromClock + (toOpen - fromClock) * t
    apply()
    guard t >= 1 else { return }
    openness = toOpen
    clock = toOpen
    stopClock()
    let done = ended
    ended = nil
    finish(done ?? {})
  }

  private func finish(_ done: () -> Void) {
    rest()
    done()
  }

  // The share of the motion the pane takes to fade over its group, from the fade duration and the
  // length of the motion playing, so the fade is as long in seconds whichever way it plays.
  private var fadeShare: CGFloat {
    let total = max(full, 0.001)
    return max(0.001, min(1, CGFloat(Motion.paneFadeDuration / total)))
  }

  private func apply() {
    guard let view else { return }
    let whole = view.bounds.insetBy(dx: -shadowRoom, dy: -shadowRoom)
    let u = openness
    func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * u }
    let rect = NSRect(x: mix(groupRect.minX, whole.minX), y: mix(groupRect.minY, whole.minY),
      width: mix(groupRect.width, whole.width), height: mix(groupRect.height, whole.height))
    // The pane fades in over its group in the first fade's worth of the clock, and its contents in
    // the fade after that, so they are whole for all the time the pane is large and leave only as
    // it nears the group's size.
    let f = fadeShare
    let paneAlpha = min(1, clock / f)
    let contentAlpha = max(0, min(1, (clock - f / 2) / f))
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if let mask = view.layer?.mask {
      mask.cornerRadius = mix(radius, radius + shadowRoom)
      mask.frame = rect
    }
    view.layer?.opacity = Float(paneAlpha)
    content.layer?.opacity = Float(contentAlpha)
    group?.layer?.opacity = Float(1 - paneAlpha)
    CATransaction.commit()
  }

  private func stopClock() {
    link?.invalidate()
    link = nil
    timer?.invalidate()
    timer = nil
  }

  // At rest, whole or down. Unmasked and opaque, and the group opaque, since whether either shows
  // is then its own isHidden.
  private func rest() {
    view?.layer?.mask = nil
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    view?.layer?.opacity = 1
    content.layer?.opacity = 1
    group?.layer?.opacity = 1
    CATransaction.commit()
  }
}
