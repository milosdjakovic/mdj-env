// Text Case, a core list built into Olm.app, step 6.9c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-TEXT-CASE.md, the port of plugins/textcase. Every row and every case is TCModel's,
// held to the fixtures the Lua records, and the order is OlmKit's Recency over the file Hammerspoon
// shares, so this file joins the selection, the order and the paste.
//
// - The selection is read from the app in front, the one the list sits over, through that app's own
//   accessibility element, lib/paste.lua's selectedTextOf, so the read works while the list holds
//   the keyboard. An empty answer is no selection and the list is one inert row saying so. No answer
//   is unknown.
// - Opened by its own URL the selection is read before the list shows, by Command C where the app
//   cannot say, the Lua enter, through enter() below, which the app calls before it opens the list.
// - Handed over from the launcher, where the list is already up, an unknown selection lists the cases
//   over a sample phrase and the choice reads the selection by Command C once the list has hidden,
//   then recases and pastes it, the Lua scope.
// - Return pastes the chosen case over the selection and puts the clipboard back, the pasteText
//   effect, and remembers the case. Copy, the secondary, puts it on the clipboard as a copy the
//   history records, and remembers it too.
// - The launcher row's subtitle says whether there is a selection to recase, launcherDetail().
//
// Served since step 6.9d: its launcher row, tc and case open this list while migration.toml's
// serves names textCase.

import AppKit
import ApplicationServices
import OlmKit

/// How Text Case reads and writes the selection, the app's own on a live Mac, a stand-in in
/// olm-fixtures. Closures rather than a protocol, so the stand-in is a handful of lines.
public struct TCSystem: Sendable {
  /// The selected text of the app in front read through accessibility, "" for none, nil when the
  /// app cannot say.
  public var selection: @Sendable () async -> String?
  /// The selection read by a Command C put back, nil for nothing copied.
  public var copySelection: @Sendable () async -> String?
  /// Pastes the text into the app in front, the clipboard put back, lib/paste.lua's pasteText.
  public var paste: @Sendable (String) async -> Void
  /// Puts the text on the clipboard, a copy the history records.
  public var copy: @Sendable (String) async -> Void

  public init(selection: @escaping @Sendable () async -> String? = TCSystem.accessibilitySelection,
              copySelection: @escaping @Sendable () async -> String?,
              paste: @escaping @Sendable (String) async -> Void,
              copy: @escaping @Sendable (String) async -> Void = TCSystem.plainCopy) {
    self.selection = selection
    self.copySelection = copySelection
    self.paste = paste
    self.copy = copy
  }

  /// lib/paste.lua's selectedTextOf over the app in front, which a nonactivating list leaves in
  /// front. Olm.app itself in front, its settings window, answers unknown, since its own selection is
  /// not what a person opened this for. Bounded, so an app that does not answer costs half a second.
  public static let accessibilitySelection: @Sendable () async -> String? = {
    guard let pid = await MainActor.run(body: { NSWorkspace.shared.frontmostApplication?.processIdentifier }),
      pid != getpid() else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.5)
    var focused: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
      let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(focused as! AXUIElement, kAXSelectedTextAttribute as CFString, &value) == .success
    else { return nil }
    return value as? String
  }

  /// hs.pasteboard.setContents, unmarked, so the history records it as the Lua Copy is recorded.
  public static let plainCopy: @Sendable (String) async -> Void = { text in
    await MainActor.run {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
  }
}

public actor TextCase: ListSource {
  /// Lowercased as every list of the app's own is named, host/bridge's native push lowercasing the
  /// tool's identity, textCase, which the order file's folder keeps.
  public static let id = "textcase"
  public nonisolated let manifest = Manifest(name: TextCase.id, title: "Text Case", actions: [
    Action(id: "copySelected", title: "Copy"),
  ])

  /// The manifest's SF Symbols, by case id, and the inert row's.
  static let symbols = [
    "none": "nosign", "upper": "characters.uppercase", "lower": "characters.lowercase", "title": "textformat.size",
    "sentence": "text.alignleft", "capitalize": "textformat.abc", "toggle": "arrow.up.arrow.down",
    "camel": "curlybraces", "pascal": "curlybraces.square", "snake": "underline", "constant": "megaphone",
    "kebab": "minus", "dot": "ellipsis",
  ]

  let system: TCSystem
  let order: RecencyFile
  /// The selection enter() read before an open by URL, taken by that open, "" for nothing.
  private var primed: String?
  private var held: [TCRow] = []

  public init(system: TCSystem,
              order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: "textCase"), label: "text case")) {
    self.system = system
    self.order = order
  }

  /// The catalog with the cases applied before leading, most recent first.
  func transforms() -> [TCTransform] {
    Recency.order(TCModel.transforms, order.read()) { $0.id }
  }

  /// Reads the selection before the list shows, for an open by its own URL, the Lua enter: through
  /// accessibility, else by Command C, which the list being up would take.
  public func enter() async {
    if let text = await system.selection() {
      primed = text
    } else {
      primed = await system.copySelection() ?? ""
    }
  }

  /// The rows for one open, built once, the read taken by enter() or made now.
  @discardableResult func read() async -> [TCRow] {
    let text: String?
    if let primed {
      text = primed
      self.primed = nil
    } else {
      text = await system.selection()
    }
    held = text.map { TCModel.rows($0, transforms()) } ?? TCModel.sampleRows(transforms())
    return held
  }

  static func row(_ r: TCRow) -> Row {
    let icon = Icon.symbol(symbols[r.icon] ?? "textformat")
    guard let id = r.id else {
      return Row(key: "none", title: r.title, subtitle: r.subtitle, icon: icon, pinned: r.pinned, inert: true)
    }
    return Row(key: id, title: r.title, subtitle: r.subtitle, icon: icon)
  }

  public func open(query: String) async -> Level {
    await read()
    // No placeholder, as the Lua presentation declares none.
    return Level()
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    RowsAnswer(rows: held.map(Self.row))
  }

  /// What choosing a case does with its text: a row built from the selection carries it, so the case
  /// is remembered and known answers the effects for it. A sample row carries none, so the list hides
  /// and the selection is read now by Command C, recased and handed to unknown, the Lua scopeRun.
  private func pick(_ key: String, known: (String) -> [Effect],
                    unknown: @escaping @Sendable (String) async -> Void) -> [Effect] {
    guard let row = held.first(where: { $0.id == key }) else { return [] }
    if let text = row.text {
      order.touch(key)
      return [.hide] + known(text)
    }
    guard let transform = TCModel.transforms.first(where: { $0.id == key }) else { return [] }
    let system = system, order = order
    Task {
      guard let text = await system.copySelection(), !TCModel.isBlank(text) else { return }
      order.touch(key)
      await unknown(transform.apply(text))
    }
    return [.hide]
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    self.pick(pick.key, known: { [.pasteText($0)] }, unknown: system.paste)
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] {
    guard action == "copySelected" else { return [] }
    return self.pick(pick.key, known: { [.copyText($0)] }, unknown: system.copy)
  }

  /// The launcher row's words, the ordinary ones unless the app in front affirmatively has no
  /// selection, never on a guess, the Lua launcherDetail over selectionPresence.
  public func launcherDetail() async -> String {
    guard let text = await system.selection(), TCModel.isBlank(text) else { return TCModel.detail }
    return TCModel.detailNoSelection
  }

  /// Nothing to let go of, the selection read afresh on the next open.
  public func close() async {
    primed = nil
  }
}
