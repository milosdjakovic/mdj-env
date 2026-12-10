// A plugin's shortcuts on its own page, docs/DESIGN-APP-SETTINGS.md Shortcuts, asked by Milos on
// 2026-12-07. Each is a shortcut the plugin's manifest declares in defaults.bindings, with the key it
// suggests, shared by Hammerspoon on the plugin's switch. A key recorded here goes into the keys
// setting, the one the Applications and Window Management pages record into, which Hammerspoon lays
// over keymap.toml at its next load, so the person's key wins over the plugin's suggestion.
//
// A suggested key in conflict, docs/DESIGN-APP-KEYCONFLICTS.md, is drawn red on a red fill with the
// mark before its chord, saying Already used by the action holding the chord or In conflict with the
// one proposing it too, with the two ways out, record another key or remove this one. It is unbound
// until the person does. A key recorded here that another action holds is refused, its holder named,
// so a key is never taken from another action without the person seeing it.

import SwiftUI

struct ShortcutsCard: View {
  let shortcuts: [PluginShortcut]
  /// The plugin's name, for the undo's help.
  let plugin: String
  @ObservedObject var model: SettingsModel
  @ObservedObject var page: AppsPageModel

  private var allSettings: [Setting] { model.share?.sections.flatMap(\.settings) ?? [] }
  private var keysSetting: Setting? { allSettings.first { $0.id == AppsPage.keysId } }
  private var keysTable: [String: String?] { keysSetting?.value.keys ?? [:] }

  var body: some View {
    CardSection("Shortcuts") {
      CardList(shortcuts, conflicted: { conflict($0) != nil }) { s in row(s) }
    }
    .onAppear { page.refreshKeys() }
  }

  // MARK: What each shortcut has now

  private func isOwn(_ s: PluginShortcut) -> Bool { keysTable[s.action] != nil }

  /// Its key now, the one set here first, else the one Hammerspoon bound, nil for none.
  private func now(_ s: PluginShortcut) -> String? {
    if let own = keysTable[s.action] { return own }
    return page.keys[s.action]
  }

  /// Its suggested key's conflict, while it has no key of its own.
  private func conflict(_ s: PluginShortcut) -> SettingsConflict? {
    isOwn(s) ? nil : model.conflict(s.action)
  }

  /// The action holding a chord now besides one, named for a person, the keys set here over the
  /// keymap's.
  private func holder(of chord: String, besides action: String) -> String? {
    let want = KeyRecording.normal(chord)
    for (other, own) in keysTable where other != action {
      if let own, KeyRecording.normal(own) == want { return name(other) }
    }
    for (other, held) in page.keys where other != action && keysTable[other] == nil {
      if KeyRecording.normal(held) == want { return name(other) }
    }
    return nil
  }

  /// An action id as a person reads it, the window's one rule.
  private func name(_ action: String) -> String { model.actionName(action) }

  // MARK: The row

  private func row(_ s: PluginShortcut) -> some View {
    let conflict = conflict(s)
    let held = now(s)
    let moved = s.chord != nil && held.map(KeyRecording.normal) != s.chord.map(KeyRecording.normal)
    return HStack(spacing: Space.pad) {
      VStack(alignment: .leading, spacing: Space.related / 2) {
        Text(s.title)
        if let conflict {
          // The suggested key in conflict, what holds or asks for it, and Remove beside record.
          ConflictNote(conflict: conflict, name: name) { set(s, nil) }
        } else if moved, let chord = s.chord {
          Text("Suggested \(KeyName.words(chord))").font(.caption).foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      recorder(s, held: held, conflict: conflict)
    }
  }

  private func recorder(_ s: PluginShortcut, held: String?, conflict: SettingsConflict?) -> some View {
    let recording = page.recording == s.action
    return HStack(spacing: Space.related) {
      UndoButton(shown: isOwn(s), help: s.chord.map { "Back to \(KeyName.words($0)), the key \(plugin) suggests" }
        ?? "Back to the key in the config files") { reset(s) }
      Button { record(s) } label: {
        Field(width: AppColumns.recorder, leading: false, set: isOwn(s) || recording) {
          if !recording, let conflict { ConflictChord(chord: conflict.chord) }
          else { Text(recording ? "Press a key" : (held.map(KeyName.words) ?? "None")) }
        }
      }
      .buttonStyle(.plain)
      .help(recording ? "Press the key with Hyper, META or a modifier other than Shift, Delete for none, Escape to leave it"
        : "Record a key")
    }
    .disabled(!model.busy.isEmpty)
  }

  // MARK: Changes, the keys table sent whole

  private func record(_ s: PluginShortcut) {
    page.record(s.action) { name, _ in
      guard let name else { return set(s, nil) }
      guard let (leader, mods) = KeyRecording.chord(page.recordedMods) else {
        model.refusal = "Hold Hyper, META or a modifier other than Shift with the key."
        return
      }
      let key = name.count == 1 ? name.lowercased() : name
      let chord = ((leader.map { [$0] } ?? []) + mods + [key]).joined(separator: "+")
      if let holder = holder(of: chord, besides: s.action) {
        model.refusal = "\(KeyName.words(chord)) is taken by \(holder). Record another key, or remove it there first."
        return
      }
      model.refusal = nil
      // The key it suggests, free again, is the suggestion rather than a key of the person's.
      if let suggested = s.chord, KeyRecording.normal(suggested) == KeyRecording.normal(chord) { return reset(s) }
      set(s, chord)
    }
  }

  private func set(_ s: PluginShortcut, _ chord: String?) {
    guard let keys = keysSetting else { return }
    var next = keysTable
    next[s.action] = .some(chord)
    model.change(keys, to: .keys(next))
  }

  private func reset(_ s: PluginShortcut) {
    guard let keys = keysSetting else { return }
    var next = keysTable
    next[s.action] = nil
    model.change(keys, to: .keys(next))
  }
}

/// Every key in conflict, on the window's first page, so a conflict is seen before it is looked for,
/// each row red with what holds its chord and the gear to the page its row is on.
struct KeyConflictsCard: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    CardSection("Key Conflicts") {
      CardList(model.conflicts, conflicted: { _ in true }) { c in
        HStack(spacing: Space.pad) {
          VStack(alignment: .leading, spacing: Space.related / 2) {
            Text(model.actionName(c.action))
            ConflictNote(conflict: c, name: model.actionName)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          ConflictChord(chord: c.chord)
          PageButton(help: "Go to \(model.actionName(c.action))") { model.open(c) }
        }
      }
    }
  }
}
