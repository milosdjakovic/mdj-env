// What Olm keeps on this Mac, shown on each plugin's page in a card of its own and removed from
// there, docs/DESIGN-APP-STORAGE.md. Every item is a core plugin's Stored declaration, handed in by
// the composition root, so this file names no plugin.

import AppKit
import OlmKit
import SwiftUI

extension SettingsModel {
  /// What this plugin keeps, in the order it declared them.
  func stored(by plugin: String) -> [Stored] { stored.filter { $0.plugin == plugin } }

  /// Asks in the system's dialog, Remove first, then removes it and redraws what is left.
  func askRemove(_ item: Stored, on given: NSWindow? = nil) {
    guard let window = given ?? NSApp.keyWindow else { return }
    let alert = NSAlert()
    alert.messageText = "Remove \(item.title)?"
    alert.informativeText = item.shared
      ? "Olm for Hammerspoon reads and writes it too, so it goes from there as well. This cannot be undone."
      : "This cannot be undone."
    let go = alert.addButton(withTitle: "Remove")
    go.hasDestructiveAction = true
    go.keyEquivalent = ""
    alert.addButton(withTitle: "Cancel")
    alert.beginSheetModal(for: window) { [weak self] answer in
      guard answer == .alertFirstButtonReturn else { return }
      if !item.remove() { self?.refusal = "Olm could not remove all of \(item.title)" }
      self?.storedTick += 1
    }
  }
}

/// One thing a plugin keeps: what it holds, where, how much, and Remove at the right, rule 23 of Parts
/// in docs/DESIGN-APP-SETTINGS.md.
struct StoredRow: View {
  let item: Stored
  @ObservedObject var model: SettingsModel

  var body: some View {
    // Read again on every draw the tick moves, since a removal or a join changes it.
    let amount = model.storedTick >= 0 ? item.amount() : nil
    HStack(alignment: .titleLine, spacing: Space.pad) {
      VStack(alignment: .leading, spacing: Space.related / 2) {
        Text(item.title).onTitleLine()
        Text(item.holds).font(.caption).foregroundStyle(.secondary)
        Text(item.whereText).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
        Text(([amount ?? "Nothing kept now"] + (item.shared ? ["also used by Olm for Hammerspoon"] : []))
          .joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
        if amount != nil, let url = item.url() {
          Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            .buttonStyle(.link).font(.caption)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: Space.pad)
      HStack {
        Spacer(minLength: 0)
        Button("Remove", role: .destructive) { model.askRemove(item) }.disabled(amount == nil)
      }
      .frame(width: Space.control)
      .onTitleLine()
    }
  }
}

/// The card a plugin's page shows when the plugin keeps anything.
struct StoredCard: View {
  let items: [Stored]
  @ObservedObject var model: SettingsModel

  var body: some View {
    CardSection("Stored on this Mac") {
      CardList(items) { item in StoredRow(item: item, model: model) }
    }
  }
}

/// The Data page's own section, after Permissions.
enum DataPage {
  static let id = "olm.data"
  static let section = SettingsSection(id: id, title: "Data", symbol: "externaldrive", settings: [])
  /// What is typed to confirm removing everything, a fixed phrase, the way GitHub asks for a name.
  static let phrase = "remove olm data"
}

extension SettingsModel {
  /// Every declared item, then what no declaration claims.
  var everythingStored: [Stored] { stored + Stored.unclaimed(stored) }

  /// Removing everything, in the system's dialog, the Remove button lit only once the phrase is
  /// typed, and a checkbox for what Olm for Hammerspoon also uses, off at first.
  func askRemoveAll(on given: NSWindow? = nil) {
    guard let window = given ?? NSApp.keyWindow else { return }
    let alert = NSAlert()
    alert.messageText = "Remove all of Olm's data?"
    alert.informativeText = "Everything Olm.app keeps on this Mac goes, its history, layouts, settings and the "
      + "Wi-Fi passwords it kept. Your configuration in ~/.config/olm stays. This cannot be undone.\n\n"
      + "Type \u{201C}\(DataPage.phrase)\u{201D} to confirm."
    alert.showsSuppressionButton = true
    alert.suppressionButton?.title = "Also remove what Olm for Hammerspoon uses, and what no part of Olm.app claims"
    alert.suppressionButton?.state = .off
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
    field.placeholderString = DataPage.phrase
    alert.accessoryView = field
    let go = alert.addButton(withTitle: "Remove All")
    go.hasDestructiveAction = true
    go.keyEquivalent = ""
    go.isEnabled = false
    alert.addButton(withTitle: "Cancel")
    let watch = NotificationCenter.default.addObserver(forName: NSControl.textDidChangeNotification, object: field,
      queue: .main) { _ in
      MainActor.assumeIsolated { go.isEnabled = field.stringValue.trimmingCharacters(in: .whitespaces).lowercased() == DataPage.phrase }
    }
    alert.window.initialFirstResponder = field
    alert.beginSheetModal(for: window) { [weak self] answer in
      NotificationCenter.default.removeObserver(watch)
      guard let self, answer == .alertFirstButtonReturn,
        field.stringValue.trimmingCharacters(in: .whitespaces).lowercased() == DataPage.phrase else { return }
      let all = alert.suppressionButton?.state == .on
      let left = self.everythingStored.filter { all || !$0.shared }.filter { !$0.remove() }
      if left.isEmpty { self.storedNote = "Removed. Quit Olm and move it to the Trash to finish" }
      else { self.refusal = "Olm could not remove " + left.map(\.title).joined(separator: ", ") }
      self.storedTick += 1
    }
  }
}

/// Everything Olm keeps on this Mac, by plugin, what no part of Olm.app claims, and Remove All at the
/// foot, rule 23 of Parts in docs/DESIGN-APP-SETTINGS.md.
struct DataView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    let tick = model.storedTick
    let unclaimed = tick >= 0 ? Stored.unclaimed(model.stored) : []
    ScrollView {
      GlassGroup {
        VStack(alignment: .leading, spacing: Space.group) {
          PageHeader(title: "Data", subtitle: "What Olm keeps on this Mac", note: note) {
            SectionSymbol(symbol: DataPage.section.symbol)
          }
          Text("Each thing Olm keeps, where it is and how much. Removing one takes it away for good. Your configuration in ~/.config/olm is yours and is never removed here.")
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).bareText()
          ForEach(groups, id: \.self) { plugin in
            CardSection(plugin == Stored.olmPlugin ? "Olm" : model.pluginTitle(plugin)) {
              CardList(model.stored(by: plugin)) { item in StoredRow(item: item, model: model) }
            }
          }
          if !unclaimed.isEmpty {
            CardSection("Not declared by Olm.app") {
              CardList(unclaimed) { item in StoredRow(item: item, model: model) }
            }
          }
          CardSection("Everything") {
            HStack(alignment: .titleLine, spacing: Space.pad) {
              VStack(alignment: .leading, spacing: Space.related / 2) {
                Text("Remove All Olm Data").onTitleLine()
                Text("Before moving Olm to the Trash, so it leaves nothing behind. It asks you to type a phrase first.")
                  .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
              }
              Spacer(minLength: Space.pad)
              HStack {
                Spacer(minLength: 0)
                Button("Remove All", role: .destructive) { model.askRemoveAll() }
              }
              .frame(width: Space.control)
              .onTitleLine()
            }
            .cardRow()
            .glassCard()
          }
        }
        .padding(Space.edge)
        .padding(.top, model.buttonsBottom)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .ignoresSafeArea(.container, edges: .top)
    .softTopEdge()
  }

  /// Olm's own first, then each plugin by its title.
  private var groups: [String] {
    let plugins = Set(model.stored.map(\.plugin)).subtracting([Stored.olmPlugin])
    return [Stored.olmPlugin] + plugins.sorted { model.pluginTitle($0) < model.pluginTitle($1) }
  }

  private var note: (text: String, symbol: String) {
    if let refusal = model.refusal { return (refusal, "exclamationmark.triangle") }
    if let done = model.storedNote { return (done, "checkmark") }
    return ("", "checkmark")
  }
}
