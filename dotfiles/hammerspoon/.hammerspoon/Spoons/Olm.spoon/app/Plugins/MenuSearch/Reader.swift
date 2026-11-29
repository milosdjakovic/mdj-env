// The streamed read of an app's menus, docs/DESIGN-APP-MENU-SEARCH.md. Breadth first through the
// accessibility API on the caller's thread, which is never the main one, every top level menu's own
// items before any submenu's, each menu's leaves handed on as soon as it is read, one request per
// item and a short timeout on every element, so a busy app costs its own read and nothing else.

import ApplicationServices
import Foundation

/// An accessibility element carried across threads. AX elements are safe to use from any thread,
/// and the type only lacks the annotation.
public struct ElementRef: @unchecked Sendable {
  let element: AXUIElement
}

/// One leaf as read, its path, its shortcut's character and modifier names, and its element.
public struct ReadLeaf: Sendable {
  public var path: [String]
  public var char: String?
  public var mods: [String]
  public var ref: ElementRef
}

/// A flag the read asks between menus, so an open that moved on stops it.
public final class ReadFlag: @unchecked Sendable {
  private let lock = NSLock()
  private var raised = false
  public init() {}
  public func raise() { lock.lock(); raised = true; lock.unlock() }
  public var isRaised: Bool { lock.lock(); defer { lock.unlock() }; return raised }
}

public enum MenuReader {
  /// How long one request may take before the app is passed over for it.
  static let timeout: Float = 0.25

  public enum End: Sendable { case done, stopped, noMenuBar }

  /// Reads the app's menus, handing each menu's leaves to chunk in reading order.
  public static func read(pid: pid_t, within seconds: Double, stop: ReadFlag,
                          chunk: ([ReadLeaf]) -> Void) -> End {
    let deadline = Date().addingTimeInterval(seconds)
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, timeout)
    guard let bar = element(app, kAXMenuBarAttribute) else { return .noMenuBar }
    // The top level menus, the Apple menu left out since it is the system's and not the app's.
    var queue: [(menu: AXUIElement, path: [String], item: AXUIElement)] = []
    for (i, top) in children(bar).enumerated() where i > 0 {
      let v = values(top, [kAXTitleAttribute, kAXChildrenAttribute])
      guard let title = v[0] as? String, !title.isEmpty, let menu = (v[1] as? [AXUIElement])?.first else { continue }
      queue.append((menu, [title], top))
    }
    var head = 0
    while head < queue.count {
      if stop.isRaised || Date() > deadline { return .stopped }
      let (menu, path, owner) = queue[head]
      head += 1
      let items = children(menu)
      // A submenu with nothing in it is a leaf, as the Lua plugin reads one.
      if items.isEmpty, path.count > 1 {
        chunk([ReadLeaf(path: path, char: nil, mods: [], ref: ElementRef(element: owner))])
        continue
      }
      var leaves: [ReadLeaf] = []
      for item in items {
        let v = values(item, [kAXTitleAttribute, kAXChildrenAttribute, kAXMenuItemCmdCharAttribute,
          kAXMenuItemCmdModifiersAttribute])
        // A separator or a nameless item is no row.
        guard let title = v[0] as? String, !title.isEmpty else { continue }
        let p = path + [title]
        if let sub = (v[1] as? [AXUIElement])?.first {
          queue.append((sub, p, item))
          continue
        }
        let char = v[2] as? String
        let flags = (v[3] as? NSNumber)?.intValue ?? 0
        leaves.append(ReadLeaf(path: p, char: char, mods: names(flags), ref: ElementRef(element: item)))
      }
      if !leaves.isEmpty { chunk(leaves) }
    }
    return .done
  }

  /// Presses the item at the path, found again title by title from the menu bar.
  public static func press(pid: pid_t, path: [String]) -> Bool {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 1.0)
    guard let bar = element(app, kAXMenuBarAttribute), !path.isEmpty else { return false }
    var level = children(bar)
    var found: AXUIElement?
    for (depth, title) in path.enumerated() {
      guard let match = level.first(where: { (values($0, [kAXTitleAttribute])[0] as? String) == title }) else { return false }
      found = match
      if depth < path.count - 1 {
        guard let sub = (values(match, [kAXChildrenAttribute])[0] as? [AXUIElement])?.first else { return false }
        level = children(sub)
      }
    }
    guard let found else { return false }
    return press(ElementRef(element: found))
  }

  public static func press(_ ref: ElementRef) -> Bool {
    AXUIElementSetMessagingTimeout(ref.element, 1.0)
    return AXUIElementPerformAction(ref.element, kAXPressAction as CFString) == .success
  }

  // The modifier names of AXMenuItemCmdModifiers, Command unless its no command bit is set.
  static func names(_ flags: Int) -> [String] {
    var out: [String] = []
    if flags & 4 != 0 { out.append("ctrl") }
    if flags & 2 != 0 { out.append("alt") }
    if flags & 1 != 0 { out.append("shift") }
    if flags & 8 == 0 { out.append("cmd") }
    return out
  }

  static func element(_ e: AXUIElement, _ attribute: String) -> AXUIElement? {
    AXUIElementSetMessagingTimeout(e, timeout)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(e, attribute as CFString, &value) == .success, let value,
      CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
  }

  static func children(_ e: AXUIElement) -> [AXUIElement] {
    values(e, [kAXChildrenAttribute])[0] as? [AXUIElement] ?? []
  }

  // Several attributes in one request, each nil where the element has no value for it.
  static func values(_ e: AXUIElement, _ attributes: [String]) -> [Any?] {
    AXUIElementSetMessagingTimeout(e, timeout)
    var out: CFArray?
    guard AXUIElementCopyMultipleAttributeValues(e, attributes as CFArray, AXCopyMultipleAttributeOptions(), &out)
      == .success, let array = out as? [Any] else { return Array(repeating: nil, count: attributes.count) }
    return attributes.indices.map { i -> Any? in
      guard i < array.count else { return nil }
      let v = array[i] as CFTypeRef
      // A missing value comes back as an AXValue holding the error.
      if CFGetTypeID(v) == AXValueGetTypeID() { return nil }
      return array[i]
    }
  }
}
