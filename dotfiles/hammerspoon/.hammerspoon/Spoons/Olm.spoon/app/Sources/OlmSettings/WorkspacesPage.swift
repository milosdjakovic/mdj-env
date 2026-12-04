// Workspaces in Olm Settings, step 6.4c of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WORKSPACES.md.
// The Workspaces plugin's page under Plugins lists every layout, and each opens a page of its own
// with Back: its name, renamed in place with undo, the displays it needs and whether each is
// connected now, its apps and where their windows sit, and Delete behind a confirm. Asked by Milos on
// 2026-12-01 to keep to renaming, deleting and seeing what a layout holds, so taking and updating stay
// in the list. On 2026-12-02 Milos asked for Delete near the top, a rename saved only when confirmed,
// with Return or the Rename button, and Remove on each app, taking it and its windows out of the
// layout after a confirm. Since 2026-12-04 Remove leaves the app out, excluded as the list's Remove
// does, so a new snapshot keeps it out, and an excluded app shows faded with Include. Step 6.4e added Applying, whether an apply opens the apps that are
// not running, on unless turned off here.
//
// Every change is WSModel's on the layouts file, through WSStore, the one file the list reads, read
// again whenever a page shows or the window comes forward, so a layout taken from the list is here at
// once.

import AppKit
import SwiftUI
import WorkspacesPlugin

enum WorkspacesPage {
  /// The plugin whose page under Plugins this is.
  static let plugin = "workspaces"
}

/// What the Workspaces pages show, read from the layouts file.
@MainActor
final class WorkspacesModel: ObservableObject {
  let store = WSStore()
  @Published private(set) var file: WSValue = WSModel.emptyFile()
  @Published private(set) var summaries: [WSSummary] = []
  /// Why the file could not be read, or the last change was refused.
  @Published var problem: String?
  /// An app's icon by bundle id, nil once looked for and not found.
  @Published private(set) var icons: [String: NSImage?] = [:]
  private(set) var attached = WSAttached(builtIn: false, externals: 0)
  /// The open layout's name as its page opened, which undo puts back, and the name in its field. On
  /// the model rather than the page, since the tools the app builds with have no @State.
  @Published var openedName: String?
  @Published var typedName = ""

  func reload() {
    attached = Self.attachedNow()
    switch store.read() {
    case .success(let read):
      file = read
      problem = nil
    case .failure(let f):
      file = WSModel.emptyFile()
      problem = f.description
    }
    summaries = WSModel.summaries(file, builtIn: attached.builtIn, externals: attached.externals)
  }

  func layout(_ id: String) -> WSValue? { WSModel.get(file, id) }

  func summary(_ id: String) -> WSSummary? { summaries.first { $0.id == id } }

  /// Renames a layout, answering why not when it cannot, the field then going back to the name kept.
  @discardableResult
  func rename(_ id: String, to name: String) -> Bool {
    let result = store.rename(id: id, to: name)
    reload()
    if case .failure(let f) = result {
      problem = f.description
      return false
    }
    return true
  }

  /// Whether applying a layout opens the apps that are not running.
  @discardableResult
  func setOpensClosed(_ id: String, on: Bool) -> Bool {
    let result = store.setOpensClosed(id: id, on: on)
    reload()
    if case .failure(let f) = result {
      problem = f.description
      return false
    }
    return true
  }

  /// Leaves an app out of a layout, or takes it back in.
  @discardableResult
  func setExcluded(_ id: String, bundle: String, excluded: Bool) -> Bool {
    let result = store.setExcluded(id: id, bundle: bundle, excluded: excluded)
    reload()
    if case .failure(let f) = result {
      problem = f.description
      return false
    }
    return true
  }

  @discardableResult
  func remove(_ id: String) -> Bool {
    let result = store.remove(id: id)
    reload()
    if case .failure(let f) = result {
      problem = f.description
      return false
    }
    return true
  }

  func icon(_ bundle: String?) -> NSImage? {
    guard let bundle else { return nil }
    if let known = icons[bundle] { return known }
    let found = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle).flatMap { AppsPageModel.rowIcon($0.path) }
    icons[bundle] = .some(found)
    return found
  }

  /// The displays connected now as the roles read them, the built in one by CGDisplayIsBuiltin.
  static func attachedNow() -> WSAttached {
    let screens: [WSScreen] = NSScreen.screens.compactMap { s in
      guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
      let id = CGDirectDisplayID(n.uint32Value)
      let f = s.frame
      return WSScreen(id: Int(id), name: s.localizedName, builtin: CGDisplayIsBuiltin(id) != 0,
        frame: WSRect(x: f.minX, y: -f.maxY, w: f.width, h: f.height))
    }
    return WSModel.roles(screens)
  }
}

/// The layouts on the Workspaces plugin's page, each opening its own page.
struct WorkspacesLayouts: View {
  @ObservedObject var model: SettingsModel
  @ObservedObject var workspaces: WorkspacesModel

  var body: some View {
    CardSection("Layouts") {
      if workspaces.summaries.isEmpty {
        Text(workspaces.problem ?? "None yet. Take one in the Workspaces list with New snapshot.")
          .foregroundStyle(.secondary)
          .cardRow()
          .glassCard()
      } else {
        CardList(workspaces.summaries) { s in
          Button { model.workspace = s.id } label: {
            HStack(spacing: Space.pad) {
              Image(systemName: s.available ? "rectangle.3.group" : "rectangle.dashed")
                .foregroundStyle(.secondary)
                .frame(width: 28)
              VStack(alignment: .leading, spacing: Space.related / 2) {
                Text(s.name)
                Text(WorkspacesWords.line(s)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              PageButton(help: "What \(s.name) holds") { model.workspace = s.id }
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
        }
      }
    }
    .onAppear { workspaces.reload() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      workspaces.reload()
    }
  }
}

/// The words a layout's row says, the list's own.
enum WorkspacesWords {
  static func line(_ s: WSSummary) -> String {
    let apps = s.apps == 1 ? "1 app" : "\(s.apps) apps"
    return s.available
      ? "Applies here, \(apps), taken on \(s.topology)"
      : "Not here, it \(s.reason ?? "needs a display not connected"), taken on \(s.topology)"
  }

  /// A role's words as a row's title, Built in display, External display, Second external display.
  static func display(_ role: String) -> String {
    var words = WSModel.roleLabel(role)
    if words.hasPrefix("the ") { words.removeFirst(4) }
    return words.prefix(1).uppercased() + words.dropFirst()
  }
}

/// One layout's page, opened from the list on the Workspaces page, with Back to it.
struct WorkspaceLayoutPage: View {
  let id: String
  @ObservedObject var model: SettingsModel
  @ObservedObject var workspaces: WorkspacesModel
  @FocusState private var naming: Bool
  private var opened: String? { workspaces.openedName }

  var body: some View {
    let layout = workspaces.layout(id)
    let name = layout?["name"].string ?? ""
    ScrollView {
      VStack(alignment: .leading, spacing: Space.group) {
        PageHeader(title: name.isEmpty ? "Layout" : name, subtitle: taken(layout),
          note: workspaces.problem.map { ($0, "exclamationmark.triangle") }) {
          SectionSymbol(symbol: "rectangle.3.group")
        }
        if let layout {
          CardSection("Name") {
            HStack(spacing: Space.pad) {
              Text("Name")
              Spacer(minLength: Space.pad)
              UndoButton(shown: opened != nil && opened != name, help: "Back to \(opened ?? name)") {
                if let opened, workspaces.rename(id, to: opened) { workspaces.typedName = opened }
              }
              TextField("Name", text: $workspaces.typedName)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(width: Space.field)
                .focused($naming)
                .onSubmit { commit(name) }
                // Leaving the field unconfirmed puts the kept name back. A click on Rename takes no focus, so it
                // still reads the typed name.
                .onChange(of: naming) { if !naming { workspaces.typedName = name } }
              Button("Rename") { commit(name) }
                .disabled(WSModel.trim(workspaces.typedName).isEmpty || WSModel.trim(workspaces.typedName) == name)
            }
            .cardRow()
            .glassCard()
            HStack {
              Button("Delete Layout", role: .destructive) { askDelete(name) }
              Spacer()
            }
          }
          CardSection("Applying") {
            HStack(spacing: Space.pad) {
              VStack(alignment: .leading, spacing: Space.related / 2) {
                Text("Open apps that aren't running")
                Text("Opened in the background, their windows waited for a few seconds, then placed")
                  .font(.caption).foregroundStyle(.secondary)
              }
              Spacer(minLength: Space.pad)
              HStack(spacing: Space.pad) {
                Spacer(minLength: 0)
                UndoButton(shown: !WSModel.opensClosed(layout), help: "Turn it back on") {
                  workspaces.setOpensClosed(id, on: true)
                }
                Toggle("Open apps that aren't running", isOn: Binding(
                  get: { WSModel.opensClosed(layout) },
                  set: { workspaces.setOpensClosed(id, on: $0) }))
                  .toggleStyle(.switch)
                  .controlSize(.mini)
                  .labelsHidden()
              }
              .frame(width: Space.control)
            }
            .cardRow()
            .glassCard()
          }
          CardSection("Displays") {
            CardList(displays(layout)) { d in
              HStack(spacing: Space.pad) {
                Image(systemName: d.role == "internal" ? "laptopcomputer" : "display")
                  .foregroundStyle(.secondary)
                  .frame(width: 28)
                Text(d.title)
                Spacer(minLength: Space.pad)
                Text(d.connected ? "Connected" : "Not connected").foregroundStyle(.secondary)
              }
            }
          }
          CardSection("Apps") {
            let apps = WSModel.apps(layout)
            if apps.isEmpty {
              Text("Nothing recorded, update the snapshot in the Workspaces list with some windows open")
                .foregroundStyle(.secondary)
                .cardRow()
                .glassCard()
            } else {
              CardList(apps.enumerated().map { AppLine(id: $0.offset, app: $0.element) }) { line in
                HStack(spacing: Space.pad) {
                  Group {
                    if let icon = workspaces.icon(line.app.bundle) {
                      Image(nsImage: icon)
                    } else {
                      Image(nsImage: AppsPageModel.generic).opacity(0.4)
                    }
                  }
                  .frame(width: 28, height: 28)
                  VStack(alignment: .leading, spacing: Space.related / 2) {
                    Text(line.app.name ?? line.app.bundle ?? "")
                    Text(WSModel.appDetail(line.app)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                  }
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .opacity(line.app.excluded ? 0.5 : 1)
                  if let bundle = line.app.bundle {
                    if line.app.excluded {
                      Button("Include") { workspaces.setExcluded(id, bundle: bundle, excluded: false) }
                        .help("Place \(line.app.name ?? bundle)'s windows again when this layout is applied")
                    } else {
                      Button("Remove") { askRemove(line.app.name ?? bundle, bundle: bundle, from: name) }
                        .help("Leave \(line.app.name ?? bundle) out of this layout")
                    }
                  }
                }
              }
            }
          }
        }
      }
      .padding(Space.edge)
      .padding(.top, model.buttonsBottom)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .softTopEdge()
    .ignoresSafeArea(.container, edges: .top)
    .backBar("Workspaces", model: model) { leave() }
    .onAppear {
      workspaces.problem = nil
      workspaces.reload()
      let now = workspaces.layout(id)?["name"].string ?? ""
      workspaces.openedName = now
      workspaces.typedName = now
    }
  }

  private struct AppLine: Identifiable {
    let id: Int
    let app: WSAppSummary
  }

  private struct DisplayLine: Identifiable {
    var id: String { role }
    let role: String
    let title: String
    let connected: Bool
  }

  private func displays(_ layout: WSValue) -> [DisplayLine] {
    let attached = workspaces.attached
    return WSModel.rolesUsed(layout).map { role in
      DisplayLine(role: role, title: WorkspacesWords.display(role), connected: attached.byRole[role] != nil)
    }
  }

  private func taken(_ layout: WSValue?) -> String {
    guard let layout else { return "This layout is gone" }
    let topology = workspaces.summary(id)?.topology
    let when = layout["taken"].string.map { "Taken \($0)" } ?? "Taken"
    return topology.map { "\(when) on \($0)" } ?? when
  }

  /// Saves the typed name, or puts the kept one back when it is refused or empty.
  private func commit(_ kept: String) {
    let name = WSModel.trim(workspaces.typedName)
    guard name != kept else { workspaces.typedName = kept; return }
    workspaces.typedName = workspaces.rename(id, to: name) ? name : kept
  }

  private func leave() {
    NSApp.keyWindow?.makeFirstResponder(nil)
    workspaces.problem = nil
    model.workspace = nil
  }

  /// Remove, asked first with Keep as the default, the app then left out and drawn faded with Include.
  private func askRemove(_ app: String, bundle: String, from layout: String) {
    guard let window = NSApp.keyWindow else { return }
    let alert = NSAlert()
    alert.messageText = "Remove \(app) from \(layout)?"
    alert.informativeText = "Its windows are left out when the layout is applied, and a new snapshot keeps it out. Include brings it back."
    alert.addButton(withTitle: "Keep")
    alert.addButton(withTitle: "Remove")
    let workspaces = workspaces, id = id
    alert.beginSheetModal(for: window) { answer in
      guard answer == .alertSecondButtonReturn else { return }
      Task { @MainActor in workspaces.setExcluded(id, bundle: bundle, excluded: true) }
    }
  }

  /// Delete, asked first with Keep as the default, then back to the list.
  private func askDelete(_ name: String) {
    guard let window = NSApp.keyWindow else { return }
    let alert = NSAlert()
    alert.messageText = "Delete \(name)?"
    alert.informativeText = "Where its windows go is forgotten. Nothing on screen moves."
    alert.addButton(withTitle: "Keep")
    alert.addButton(withTitle: "Delete")
    let workspaces = workspaces, model = model, id = id
    alert.beginSheetModal(for: window) { answer in
      guard answer == .alertSecondButtonReturn else { return }
      Task { @MainActor in
        if workspaces.remove(id) { model.workspace = nil }
      }
    }
  }
}
