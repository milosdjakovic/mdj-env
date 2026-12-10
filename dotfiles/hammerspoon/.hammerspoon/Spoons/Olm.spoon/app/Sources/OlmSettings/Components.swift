// The parts every page of Olm Settings is built from, so a row, a page and the way between them look
// and behave alike wherever they appear. docs/DESIGN-APP-SETTINGS.md, under Parts, states the rules,
// asked by Milos on 2026-11-24. A page needing something these do not cover adds a part here and to
// that list, never a one off in its own file.
//
// A row's right group is always, in this order, the undo, then the gear when the row has a page of
// its own, then the control, each in a column that keeps its place when its part is hidden.

import SwiftUI

/// Undo, the first of a row's actions on the right. Puts the row back to the value in the config
/// files, or takes off what this window set. Kept in place while hidden, so it appearing moves
/// nothing.
struct UndoButton: View {
  let shown: Bool
  var help: String = "Back to the value in the config files"
  let action: () -> Void

  var body: some View {
    Button(action: action) { Image(systemName: "arrow.uturn.backward").frame(width: Space.mark) }
      .buttonStyle(.borderless)
      .help(help)
      .opacity(shown ? 1 : 0)
      .disabled(!shown)
  }
}

/// The gear, after the undo and before the control, opening the row's own page inside the window,
/// a plugin's settings or an application's. Always muted, whatever its page holds, asked by Milos on
/// 2026-11-25.
struct PageButton: View {
  let help: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: "gearshape")
        .foregroundStyle(.secondary)
        .frame(width: Space.mark)
    }
    .buttonStyle(.borderless)
    .help(help)
  }
}

/// Back and Forward, one glass capsule holding both arrows, at the pane's top left in the window's
/// top bar on the window's buttons' centre line, the way System Settings draws them, asked by Milos
/// on 2026-12-07. It replaced the Back button that named its page. It is on every page. An arrow
/// with nowhere to go is greyed, one under the pointer stands on a circle, deeper while pressed, and
/// the hairline between them goes while either is lit. A click walks one place, SettingsModel's
/// history, and holding an arrow opens the list of the places that way under the capsule,
/// `HistoryMenu`. Command [ and Command ] walk too.
struct HistoryButtons: View {
  @ObservedObject var model: SettingsModel
  /// The pointer's state and the open list alone, so moving over the arrows redraws them and no page.
  @ObservedObject var lit: HistoryLit

  /// The circle under one arrow, and the room around it inside the capsule.
  static let circle: CGFloat = Space.rowHeight - Space.row
  static let inset: CGFloat = (Space.barHeight - circle) / 2
  /// How long an arrow is held before its list opens.
  static let hold = 0.16

  var body: some View {
    HStack(spacing: 0) {
      arrow(back: true)
      Rectangle()
        .fill(Color.primary.opacity(0.15))
        .frame(width: 1, height: Space.barHeight / 2)
        .opacity(lit.over == nil && lit.menu == nil ? 1 : 0)
      arrow(back: false)
    }
    .frame(height: Space.barHeight)
    .glassCapsule()
  }

  private func arrow(back: Bool) -> some View {
    let to = back ? model.backTitle : model.forwardTitle
    let enabled = to != nil
    let over = enabled && (lit.over == back || lit.menu == back)
    let pressed = enabled && lit.pressed == back
    let name = back ? "Back" : "Forward"
    return Image(systemName: back ? "chevron.left" : "chevron.right")
      .font(.title3.weight(.medium))
      .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.5))
      .frame(width: Self.circle, height: Self.circle)
      .background(Circle().fill(Color.primary.opacity(pressed ? 0.2 : over ? 0.1 : 0)))
      .padding(Self.inset)
      .contentShape(Rectangle())
      .onHover { inside in
        if inside { lit.over = back } else if lit.over == back { lit.over = nil }
      }
      .onTapGesture {
        lit.close()
        if enabled { back ? model.goBack() : model.goForward() }
      }
      .onLongPressGesture(minimumDuration: Self.hold) {
        lit.pressed = nil
        if enabled { lit.open(back) }
      } onPressingChanged: { pressing in
        lit.pressed = pressing ? back : nil
      }
      .help(to.map { "\(name) to \($0)" } ?? name)
      .accessibilityElement()
      .accessibilityLabel(name)
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { back ? model.goBack() : model.goForward() }
  }
}

/// The places one way, the nearest first, a small sidebar under the capsule: each row its section's
/// symbol in the accent and its name, lit under the pointer as a sidebar row is, on a glass card,
/// asked by Milos on 2026-12-07. Choosing one walks there, and Escape, a click outside it or any
/// move closes it.
struct HistoryMenu: View {
  @ObservedObject var model: SettingsModel
  @ObservedObject var lit: HistoryLit
  let back: Bool

  private struct Entry: Identifiable {
    let id: Int
    let title: String
    let symbol: String?
    let go: () -> Void
  }

  private var entries: [Entry] {
    var out: [Entry] = []
    if back, let leaving = model.leaving {
      out.append(Entry(id: -1, title: leaving.title, symbol: model.current?.symbol) { [model] in model.goBack() })
    }
    let places = back ? Array(model.backward.reversed()) : Array(model.forward.reversed())
    for (i, place) in places.enumerated() {
      out.append(Entry(id: i, title: model.title(place),
        symbol: model.sections.first { $0.id == place.section }?.symbol) { [model] in
        back ? model.goBack(i + 1) : model.goForward(i + 1)
      })
    }
    return out
  }

  /// A row's highlight corner, the sidebar's, and the card's, that less the padding around it.
  static let rowCorner: CGFloat = 8

  var body: some View {
    VStack(alignment: .leading, spacing: Space.row) {
      ForEach(entries) { entry in
        Button {
          lit.close()
          entry.go()
        } label: {
          HStack(spacing: Space.pad) {
            Image(systemName: entry.symbol ?? "circle")
              .foregroundStyle(.tint)
              .frame(width: 20)
            Text(entry.title).lineLimit(1)
            Spacer(minLength: 0)
          }
          .padding(.horizontal, Space.pad)
          .frame(height: Space.rowHeight)
          // Every row as wide as the widest, which its label decides.
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
          .background(
            RoundedRectangle(cornerRadius: Self.rowCorner, style: .continuous)
              .fill(lit.menuOver == entry.id ? Color.primary.opacity(0.09) : .clear)
          )
        }
        .buttonStyle(.plain)
        .onHover { inside in
          if inside { lit.menuOver = entry.id } else if lit.menuOver == entry.id { lit.menuOver = nil }
        }
      }
    }
    .fixedSize(horizontal: true, vertical: false)
    .padding(Space.related)
    .glassCard(cornerRadius: Self.rowCorner + Space.related)
  }
}

/// The open list over the pane, its own layer so every row takes a click, its left edge on Back's
/// and a related gap under the capsule, which stands on the window's buttons' centre line.
struct HistoryMenuLayer: View {
  @ObservedObject var model: SettingsModel
  @ObservedObject var lit: HistoryLit

  var body: some View {
    if let back = lit.menu {
      HistoryMenu(model: model, lit: lit, back: back)
        .padding(.leading, Space.edge)
        .padding(.top, model.buttonsMid + Space.barHeight / 2 + Space.related)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea(.container, edges: .top)
    }
  }
}

/// A click anywhere over the pane outside the open list closes it.
struct HistoryMenuCatcher: View {
  @ObservedObject var lit: HistoryLit

  var body: some View {
    if lit.menu != nil {
      Color.clear
        .contentShape(Rectangle())
        .onTapGesture { lit.close() }
        .ignoresSafeArea()
    }
  }
}

/// Which arrow the pointer is over and which is held, and which list is open, kept apart from
/// SettingsModel so a hover redraws the capsule alone.
@MainActor
final class HistoryLit: ObservableObject {
  /// true for Back, false for Forward, nil for neither.
  @Published var over: Bool?
  @Published var pressed: Bool?
  /// The list open under the capsule, Back's or Forward's, and the row under the pointer.
  @Published var menu: Bool?
  @Published var menuOver: Int?
  private var escape: Any?

  func open(_ back: Bool) {
    menu = back
    menuOver = nil
    if escape == nil {
      escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        guard event.keyCode == 53, let self, self.menu != nil else { return event }
        self.close()
        return nil
      }
    }
  }

  func close() {
    if menu != nil { menu = nil }
    menuOver = nil
    if let escape { NSEvent.removeMonitor(escape) }
    escape = nil
  }
}

/// The window's top bar over the pane, on the window's buttons' centre line: Back and Forward, the
/// page's title after them as System Settings has it, and the page's note at the right. The page
/// names its title through PageHeader, read here as a preference, so no page draws its own.
struct TopBar: View {
  @ObservedObject var model: SettingsModel
  let page: PageTitle?

  var body: some View {
    HStack(spacing: Space.group) {
      HistoryButtons(model: model, lit: model.historyLit)
      if let page {
        Text(page.title).font(.title3.weight(.semibold)).lineLimit(1)
      }
      Spacer(minLength: Space.group)
      if let note = page?.note, !note.text.isEmpty { Note(text: note.text, symbol: note.symbol) }
    }
    .padding(.horizontal, Space.edge)
    .frame(height: model.buttonsMid * 2)
    .ignoresSafeArea(.container, edges: .top)
  }
}

/// A page's title and its note, which the top bar draws.
struct PageTitle: Equatable {
  let title: String
  let note: Note.Words?
}

struct PageTitleKey: PreferenceKey {
  static let defaultValue: PageTitle? = nil
  static func reduce(value: inout PageTitle?, nextValue: () -> PageTitle?) { value = value ?? nextValue() }
}

/// A page that is not a place of its own, an application's Customize page or a plugin's install
/// page, standing over the page it came from. Back leaves it by its own step, which keeps what it
/// holds, and any other move runs that step first, rule 3 of Parts.
struct LeaveStep: ViewModifier {
  let title: String
  @ObservedObject var model: SettingsModel
  let action: () -> Void

  // Matched by the page it returns to, since the two such pages return to different ones.
  func body(content: Content) -> some View {
    content
      .onAppear { model.leaving = SettingsModel.Leaving(title: title, action: action) }
      .onDisappear { if model.leaving?.title == title { model.leaving = nil } }
  }
}

extension View {
  /// Back on a page that stands over title's page, leaving it by action. A page that is a place of
  /// its own needs nothing, since Back walks the history.
  func leaves(to title: String, model: SettingsModel, action: @escaping () -> Void) -> some View {
    modifier(LeaveStep(title: title, model: model, action: action))
  }
}

/// A page's header. Its title and its note go up into the top bar, `TopBar`, and what stays on the
/// page is the line under the title, in the grey, when it says something. Asked by Milos on
/// 2026-12-07, the big picture in a glass circle and the large title having stood here.
struct PageHeader: View {
  let title: String
  var subtitle: String = ""
  var note: (text: String, symbol: String)? = nil

  var body: some View {
    Group {
      if subtitle.isEmpty {
        Color.clear.frame(height: 0)
      } else {
        Text(subtitle).font(.callout).foregroundStyle(.secondary).bareText()
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .preference(key: PageTitleKey.self,
      value: PageTitle(title: title, note: note.map { Note.Words(text: $0.text, symbol: $0.symbol) }))
  }
}

/// A plugin's description in a card of its own under the page header, in the grey the window uses for
/// every line under a title. The text is markdown, inline marks only, each paragraph split on a blank
/// line and each line break kept, so a list written with dashes reads as written.
struct DescriptionBox: View {
  let text: String

  private var paragraphs: [AttributedString] {
    text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }.map { para in
        (try? AttributedString(markdown: para, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
          ?? AttributedString(para)
      }
  }

  /// The most lines the box grows to, after which its text scrolls. The half line shows that there
  /// is more below, asked by Milos on 2026-12-04.
  static let visibleLines: CGFloat = 15.5

  private var words: some View {
    VStack(alignment: .leading, spacing: Space.pad) {
      ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, para in
        Text(para).fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  var body: some View {
    // The cap is a line of the box's own text measured in the same layout pass, so the box is drawn
    // at its height on the first frame. Text that fits is shown whole, longer text scrolls.
    LinesCap(lines: Self.visibleLines) {
      Text("X").hidden()
      ViewThatFits(in: .vertical) {
        words
        ScrollView(.vertical) { words }
      }
    }
    .foregroundStyle(.secondary)
    .cardRow()
    .glassCard()
  }
}

/// Lays out its second view no taller than its first, a line of text, times lines, the first only
/// measured and never shown.
private struct LinesCap: Layout {
  let lines: CGFloat

  private func cap(_ subviews: Subviews) -> CGFloat {
    subviews[0].sizeThatFits(.unspecified).height * lines
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width
    let tall = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: cap(subviews)))
    return CGSize(width: width ?? tall.width, height: min(tall.height, cap(subviews)))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    subviews[0].place(at: bounds.origin, proposal: .zero)
    subviews[1].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
  }
}

/// Where a setting's control sits against its label, the middle of the label's first line, the
/// title, so a label grown by a detail or a reserved line keeps its title level with the control
/// beside it, a picker, a switch or a slider. The label's other lines hang below.
extension VerticalAlignment {
  private enum TitleLine: AlignmentID {
    static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
  }
  static let titleLine = VerticalAlignment(TitleLine.self)
}

extension View {
  /// Marks this view's middle as the title line, on a row's title and on its control.
  func onTitleLine() -> some View { alignmentGuide(.titleLine) { $0[VerticalAlignment.center] } }
}

/// Rows on one glass card, a divider between each, every list in the window. A row in conflict,
/// `conflicted`, is drawn in the conflict's red on its red fill, ConflictFill.
struct CardList<Item: Identifiable, Row: View>: View {
  let items: [Item]
  let conflicted: (Item) -> Bool
  @ViewBuilder let row: (Item) -> Row

  init(_ items: [Item], conflicted: @escaping (Item) -> Bool = { _ in false }, @ViewBuilder row: @escaping (Item) -> Row) {
    self.items = items
    self.conflicted = conflicted
    self.row = row
  }

  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
        if index > 0 { CardDivider() }
        if conflicted(item) {
          row(item).cardRow().foregroundStyle(Conflict.ink).background(ConflictFill())
        } else {
          row(item).cardRow()
        }
      }
    }
    .glassCard()
  }
}

// MARK: Key conflicts, docs/DESIGN-APP-KEYCONFLICTS.md

/// What a key in conflict wears. The red is macOS's own, which follows light and dark, Milos's call on
/// 2026-12-10, and never stands alone: the mark's shape and the words say it too.
enum Conflict {
  static let ink = Color.red
  static let mark = "exclamationmark.triangle"
}

/// A row in conflict's red fill, inset from the card's edge as a highlighted row is, its corner the
/// card's less the inset.
struct ConflictFill: View {
  var body: some View {
    RoundedRectangle(cornerRadius: max(0, Space.corner - Space.related / 2), style: .continuous)
      .fill(Conflict.ink.opacity(0.12))
      .padding(Space.related / 2)
  }
}

/// A key in conflict's words under its title, the mark before them: Already used by the action
/// holding its chord, or In conflict with the proposal asking for it too, and Remove beside them.
struct ConflictNote: View {
  let conflict: SettingsConflict
  /// An action id as a person reads it.
  let name: (String) -> String
  var remove: (() -> Void)? = nil

  var body: some View {
    HStack(spacing: Space.related) {
      Image(systemName: Conflict.mark)
      Text((conflict.taken ? "Already used by " : "In conflict with ") + conflict.others.map(name).joined(separator: ", "))
      if let remove { Button("Remove", action: remove).buttonStyle(.link) }
    }
    .font(.caption)
    .foregroundStyle(Conflict.ink)
  }
}

/// The chord a key in conflict proposes, in its recorder, the mark before it, since it is not bound.
struct ConflictChord: View {
  let chord: String

  var body: some View {
    HStack(spacing: Space.related / 2) {
      Image(systemName: Conflict.mark)
      Text(KeyName.words(chord))
    }
    .foregroundStyle(Conflict.ink)
  }
}

/// How many keys are in conflict on a plugin or a page, the mark and the count beside its title.
struct ConflictCount: View {
  let count: Int

  var body: some View {
    if count > 0 {
      Label("\(count)", systemImage: Conflict.mark)
        .font(.caption)
        .foregroundStyle(Conflict.ink)
        .help(count == 1 ? "One key in conflict" : "\(count) keys in conflict")
    }
  }
}

/// The line between two rows of a card, starting where their words do.
struct CardDivider: View {
  var body: some View { Divider().padding(.leading, Space.pad + 4) }
}

/// A card's title over it, with what belongs to the whole card at its right. The title is bare words,
/// so it stands at the card's inset, over the rows' words. A control there has a shape of its own and
/// ends at the card's edge, and words there take `bareText`.
struct CardSection<Trailing: View, Content: View>: View {
  let title: String
  @ViewBuilder let trailing: Trailing
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: Space.pad) {
      HStack(spacing: Space.pad) {
        Text(title).font(.headline).bareText().frame(maxWidth: .infinity, alignment: .leading)
        trailing
      }
      content
    }
  }
}

extension View {
  /// Words outside a card, held in by the card's inset so they line up with the words inside it. What
  /// has a shape of its own, a button, a search or a card, takes none and reaches the page's edge.
  func bareText() -> some View { padding(.horizontal, Space.pad + 4) }
}

extension CardSection where Trailing == EmptyView {
  init(_ title: String, @ViewBuilder content: () -> Content) {
    self.init(title: title, trailing: { EmptyView() }, content: content)
  }
}

private struct UnitsKey: EnvironmentKey {
  static let defaultValue: [String] = []
}

extension EnvironmentValues {
  /// Every unit on the card, so each takes the widest one's room.
  var units: [String] {
    get { self[UnitsKey.self] }
    set { self[UnitsKey.self] = newValue }
  }
}

extension View {
  /// The units of a card's numbers.
  func units(_ settings: [Setting]) -> some View {
    environment(\.units, Set(settings.filter { $0.kind == .number }
      .map { SettingFormat.entry(step: $0.step, unit: $0.unit).unit }).sorted())
  }
}

/// The unit after a number, ending where every control ends, the card's inset, in a column as wide as
/// the card's widest unit so its fields stand in one line.
struct UnitLabel: View {
  let text: String
  @Environment(\.units) private var units

  init(_ text: String) { self.text = text }

  var body: some View {
    ZStack(alignment: .trailing) {
      ForEach(units, id: \.self) { Text($0).hidden() }
      Text(text).foregroundStyle(.secondary)
    }
    .fixedSize()
  }
}

/// A name and its control, a row of a page that edits one thing.
struct LabelRow<Control: View>: View {
  let title: String
  @ViewBuilder let control: Control

  init(_ title: String, @ViewBuilder control: () -> Control) {
    self.title = title
    self.control = control()
  }

  var body: some View {
    HStack(alignment: .center, spacing: Space.pad) {
      Text(title)
      Spacer(minLength: Space.pad)
      control.labelsHidden()
    }
    .cardRow()
  }
}

/// A search on a Liquid Glass capsule, the sidebar's and a page's, the field inside it plain so the
/// glass is the only bezel. The clear button keeps its place when hidden, so typing moves nothing.
struct GlassSearch: View {
  let prompt: String
  @Binding var text: String
  var move: (Int) -> Void = { _ in }
  var submit: () -> Void = {}

  var body: some View {
    HStack(spacing: Space.pad) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary).frame(width: 20)
      TextField(prompt, text: $text)
        .textFieldStyle(.plain)
        .onKeyPress(.downArrow) { move(1); return .handled }
        .onKeyPress(.upArrow) { move(-1); return .handled }
        .onSubmit(submit)
      Button { text = "" } label: {
        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
      }
      .buttonStyle(.plain)
      .opacity(text.isEmpty ? 0 : 1)
      .disabled(text.isEmpty)
    }
    .padding(.horizontal, Space.pad)
    .frame(height: Space.rowHeight + 4)
    .glassCapsule()
  }
}

/// A button on the same capsule, as tall as a search beside it, what a page adds to itself.
struct GlassButton: View {
  let title: String
  let symbol: String
  let help: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label(title, systemImage: symbol)
        .lineLimit(1)
        .padding(.horizontal, Space.pad + 4)
        .frame(height: Space.rowHeight + 4)
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .glassCapsule()
    .fixedSize()
    .help(help)
  }
}

extension View {
  /// A row's room inside its card, the same on every page.
  func cardRow() -> some View {
    frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Space.pad + 4).padding(.vertical, Space.pad)
  }
}

/// A row that folds open a short list belonging to it, switched in place, the chevron at its left
/// in a column every such row keeps, folding or not, so the titles line up. The one exception to a
/// page with Back, for a list that is part of its row, the plugins under a permission, asked by
/// Milos on 2026-11-24. Several may be open at once. Opening one moves the rows below, which the
/// person did.
struct DisclosureRow<Header: View, Content: View>: View {
  let open: Bool
  /// Whether there is anything to fold open, the chevron's place kept empty when not.
  let folds: Bool
  let toggle: () -> Void
  @ViewBuilder let header: Header
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center, spacing: Space.related) {
        Button(action: toggle) {
          Image(systemName: "chevron.right")
            .rotationEffect(.degrees(open ? 90 : 0))
            .foregroundStyle(.secondary)
            .frame(width: Space.mark, height: Space.mark)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .opacity(folds ? 1 : 0)
        .disabled(!folds)
        .help(open ? "Fold" : "Show what uses it")
        header
      }
      if open && folds {
        VStack(alignment: .leading, spacing: 0) { content }
          .padding(.leading, Space.mark + Space.related)
          .padding(.top, Space.pad)
      }
    }
  }
}

/// One ability a plugin declared, with its switch, on the plugin's page and under its permission on
/// the Permissions page, one setting in both places, docs/DESIGN-APP-PLUGINS.md. Undo, then the
/// switch, in the control column. While Olm lacks the permission the switch keeps what was set,
/// greyed, and the row says what to fix. A refused ability says why and has no switch.
struct AbilityRow: View {
  let setting: Setting
  @ObservedObject var model: SettingsModel
  /// The plugin's name, shown under a permission, nil on the plugin's own page.
  var plugin: String? = nil

  private var ability: Ability? { setting.ability }

  /// Whether Olm holds the permission now, an Olm gate always, a permission it does not list never.
  private var held: Bool {
    guard let ability else { return false }
    if ability.olmGate { return true }
    return model.granted[ability.permission] ?? false
  }

  private var flag: Binding<Bool> {
    Binding(get: { setting.value.flag ?? false }, set: { value in
      if value != setting.value.flag { model.change(setting, to: .flag(value)) }
    })
  }

  var body: some View {
    HStack(alignment: .titleLine, spacing: Space.pad) {
      VStack(alignment: .leading, spacing: Space.related / 2) {
        Text(plugin ?? setting.title).onTitleLine()
        Text(line).font(.caption).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        // Always there, so a switch flipped grows no row.
        // Read again as time passes, its last use said beside it.
        TimelineView(.periodic(from: .now, by: 5)) { context in
          Text(status + used(context.date)).font(.caption).foregroundStyle(.secondary)
        }
      }
      Spacer(minLength: Space.pad)
      HStack(spacing: Space.pad) {
        Spacer(minLength: 0)
        UndoButton(shown: setting.differs && setting.locked == nil, help: "Turn it back on") {
          model.change(setting, to: .none, reset: true)
        }
        Toggle(setting.title, isOn: flag)
          .toggleStyle(.switch)
          .controlSize(.mini)
          .labelsHidden()
          .opacity(ability?.refused == nil ? 1 : 0)
          .disabled(ability?.refused != nil || !held || model.busy.contains(setting.id))
      }
      .frame(width: Space.control)
    }
    .opacity(held || ability?.refused != nil ? 1 : 0.6)
    .help(setting.locked ?? "")
  }

  /// Under a permission, the reason and the ability's name; on the plugin's page, the reason and the
  /// permission it rides on.
  private var line: String {
    let why = setting.detail ?? ""
    guard let ability else { return why }
    if plugin != nil { return "\(why) · \(setting.title)" }
    return ability.olmGate ? "\(why) · Olm's own gate" : "\(why) · \(ability.permissionTitle)"
  }

  /// When a plugin Olm.app runs last used it, nothing for one Hammerspoon runs, whose uses Olm does
  /// not see.
  private func used(_ now: Date) -> String {
    guard let ability, ability.refused == nil, setting.id.hasPrefix(ExternalPlugins.prefix) else { return "" }
    guard let at = ExternalPlugins.history.used(ability.owner, ability.use) else { return " · not used yet" }
    return " · used " + SettingFormat.ago(at, now)
  }

  private var status: String {
    guard let ability else { return "" }
    if let refused = ability.refused { return "Refused, it \(refused)" }
    if !held { return "Waits for Olm to have \(ability.permissionTitle)" }
    if setting.value.flag == false { return ability.breaks.map { "Off, \($0)" } ?? "Off" }
    return "On"
  }
}
