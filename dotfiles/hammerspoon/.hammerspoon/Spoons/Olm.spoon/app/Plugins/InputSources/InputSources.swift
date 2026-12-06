// Input Sources, a core list built into Olm.app, step 6.8c of docs/PLAN-STANDALONE.md,
// docs/DESIGN-APP-INPUT-SOURCES.md, the port of plugins/inputsources. Every row and the order are
// ISModel's and OlmKit's Recency's, held to the fixtures the Lua records, so this file joins Text Input
// Sources, the order file Hammerspoon shares and the switch.
//
// - The list: every enabled keyboard layout, then every enabled input method, the one in use first
//   wearing the filled ring and the rest by when each was last used, read afresh on each open.
// - Return switches to the row's source quietly and remembers it, as the Lua select does.
// - Previous Input Source, olm://inputsources?do=previous, switches to the source used before this
//   one and says its name, the Lua plugin's previous.
// - The Globe key's cycle is the stage's, olm://inputsources?cycle=1 showing this list bare.
//
// Until the flip, step 6.8d, only olm://inputsources opens this list.

import Carbon
import Foundation
import OlmKit

/// What switches and what is enabled, Text Input Sources on a live Mac, a stand-in in olm-fixtures.
public protocol ISSystem: Sendable {
  /// The enabled layouts and methods, each as ids and names, and the id in use.
  func enabled() async -> (layouts: (ids: [String], names: [String]), methods: (ids: [String], names: [String]), current: String?)
  /// Whether the source of that id is now in use.
  func select(_ id: String) async -> Bool
}

/// Text Input Sources, the calls hs.keycodes makes, layouts, methods and currentSourceID.
public struct ISTextInput: ISSystem {
  public init() {}

  public func enabled() async -> (layouts: (ids: [String], names: [String]), methods: (ids: [String], names: [String]), current: String?) {
    await MainActor.run {
      var layouts: (ids: [String], names: [String]) = ([], [])
      var methods: (ids: [String], names: [String]) = ([], [])
      for src in Self.sources() {
        guard let id = Self.string(src, kTISPropertyInputSourceID) else { continue }
        let name = Self.string(src, kTISPropertyLocalizedName) ?? id
        switch Self.string(src, kTISPropertyInputSourceType) {
        case String(kTISTypeKeyboardLayout): layouts.ids.append(id); layouts.names.append(name)
        case String(kTISTypeKeyboardInputMode): methods.ids.append(id); methods.names.append(name)
        default: continue
        }
      }
      let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
      return (layouts, methods, current.flatMap { Self.string($0, kTISPropertyInputSourceID) })
    }
  }

  public func select(_ id: String) async -> Bool {
    await MainActor.run {
      let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
      guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
        let src = list.first else { return false }
      return TISSelectInputSource(src) == noErr
    }
  }

  // The enabled keyboard sources a person can select, hs.keycodes' filter.
  static func sources() -> [TISInputSource] {
    let filter = [kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
      kTISPropertyInputSourceIsSelectCapable as String: true] as [String: Any] as CFDictionary
    return TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] ?? []
  }

  static func string(_ src: TISInputSource, _ key: CFString) -> String? {
    guard let raw = TISGetInputSourceProperty(src, key) else { return nil }
    return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
  }
}

public actor InputSources: ListSource {
  public static let id = "inputsources"
  /// What the list keeps on this Mac, docs/DESIGN-APP-STORAGE.md.
  public static let stored = [Stored(plugin: "inputsources", key: "recent", title: "Recent input sources",
    holds: "The input sources chosen most recently, which lead the list", place: .folder("~/.olm/data/inputsources"), shared: true)]
  public nonisolated let manifest = Manifest(name: InputSources.id, title: "Input Sources")

  /// The manifest's icons, layout and method, and the actions pane's chosen mark.
  static let symbols = ["layout": "character.textbox", "method": "character.bubble"]
  static let chosen = "circle.inset.filled"

  let system: any ISSystem
  let order: RecencyFile
  let notify: @Sendable (String) async -> Void
  private var held: [ISSource] = []

  /// notify says a name on the toast, Previous Input Source's only sign besides the menu bar.
  public init(system: any ISSystem = ISTextInput(), order: RecencyFile = RecencyFile(url: RecencyFile.url(plugin: InputSources.id), label: "input sources"),
              notify: @escaping @Sendable (String) async -> Void = { _ in }) {
    self.system = system
    self.order = order
    self.notify = notify
  }

  /// The sources as they stand, the one in use touched first, then ordered, the Lua read.
  @discardableResult func read() async -> [ISSource] {
    let now = await system.enabled()
    var remembered = order.read()
    if let current = now.current { remembered = order.touch(current) }
    let list = ISModel.sources(layouts: now.layouts, methods: now.methods, current: now.current)
    held = Recency.order(list, remembered) { $0.id }
    return held
  }

  static func row(_ r: ISRow) -> Row {
    let icon: Icon = r.chosen ? .symbol(chosen) : .symbol(symbols[r.icon] ?? symbols["layout"]!)
    guard let id = r.id else {
      return Row(key: "none", title: r.title, subtitle: r.subtitle, icon: icon, pinned: true, inert: true)
    }
    return Row(key: id, title: r.title, subtitle: r.subtitle, icon: icon, filterText: r.title)
  }

  public func open(query: String) async -> Level {
    await read()
    return Level(placeholder: ISModel.placeholder, fit: true)
  }

  public func rows(_ query: Query) async throws -> RowsAnswer {
    RowsAnswer(rows: ISModel.rows(held).map(Self.row), fit: true)
  }

  public func choose(_ pick: Pick) async -> [Effect] {
    guard held.contains(where: { $0.id == pick.key }) else { return [] }
    if await system.select(pick.key) { order.touch(pick.key) }
    return [.hide]
  }

  public func run(_ action: String, on pick: Pick) async -> [Effect] { [] }

  /// Previous Input Source, the source used before this one, said on the toast.
  @discardableResult public func previous() async -> Bool {
    let list = await read()
    guard list.count >= 2, await system.select(list[1].id) else { return false }
    order.touch(list[1].id)
    await notify(list[1].name)
    return true
  }

  /// Nothing to let go of, the sources read afresh on the next open.
  public func close() async {}
}
