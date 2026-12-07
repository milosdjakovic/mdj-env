// The vocabulary every part of Olm.app speaks, docs/DESIGN-APP.md. Value types with no AppKit and
// no behaviour, the shapes docs/PROTOCOL-BRIDGE.md already settled written once as Swift, so a row
// from a native plugin and a row from the bridge are the same value. A plugin is a module that
// imports this and nothing else of Olm's, which is what keeps it from drawing, from holding chooser
// state and from reaching another plugin. Everything here is Sendable, since a source answers on
// its own actor and the stage reads the answer on the main one.

import Foundation

/// What is drawn before a row's title. The stage resolves it, so a plugin never holds a picture.
public enum Icon: Sendable, Hashable {
  /// The icon the system shows for that path.
  case file(String)
  /// An SF Symbol by name, drawn in one colour that follows the row, lit or not, as Olm's sf icon
  /// source draws one. A symbol's meaning is Olm's, so `hand.raised` is a permission macOS holds.
  case symbol(String)
  /// An application's own icon, by its bundle id, as the launcher's app rows wear it.
  case app(String)
  /// An emoji drawn as a picture, as Olm's emoji icon source draws one.
  case emoji(String)
  /// A picture file drawn as it is, a row's own, a clipboard thumbnail, a file type's icon or a
  /// colour chip the Lua side wrote, keeping its own colours as an app's icon does.
  case picture(String)
  /// A mark drawn from the patched Nerd Font in a brand's colour, a framework or a runtime, Local Servers'
  /// rows, docs/DESIGN-APP-PROCESSES.md, chosen by Milos on 2026-12-07. Only a list declaring glyph icons
  /// uses it, which the dry gate checks, and its emoji stands in where no Nerd Font is installed.
  case glyph(Glyph)

  /// What a row naming no icon wears, so no row stands without one, the actions pane manifest's none
  /// and says, asked by Milos on 2026-11-27. play on a row choosing runs, text on one that only says
  /// something.
  public static let none = Icon.symbol("play")
  public static let says = Icon.symbol("text.alignleft")
}

/// A glyph icon: the character, its tint on a dark list and on a light one as #RRGGBB, whether it is
/// drawn in the system font rather than the Nerd Font, and the emoji drawn where no Nerd Font is installed.
public struct Glyph: Sendable, Hashable {
  public var char: String
  public var dark: String
  public var light: String
  public var system: Bool
  public var emoji: String
  public init(char: String, dark: String, light: String, system: Bool = false, emoji: String) {
    self.char = char
    self.dark = dark
    self.light = light
    self.system = system
    self.emoji = emoji
  }
}

/// One row, the bridge protocol's row with the fields the app reads today. key is the row's
/// identity, which a pick names it by, and the rest read as lib/chooser/rank.lua reads them.
public struct Row: Sendable, Equatable {
  public var key: String
  public var title: String
  public var subtitle: String
  public var icon: Icon?
  /// The primary search field in place of the title, the subtitle then not searched.
  public var filterText: String?
  /// From zero to one, orders only rows the search calls equally good.
  public var bonus: Double
  public var pinned: Bool
  public var fromQuery: Bool
  /// Shown under a typed query only when nothing else is, rank.lua's fallback.
  public var fallback: Bool
  /// Where the subtitle is a folder after this lead, fitted to the row by the stage, which drops
  /// whole folders from its middle, file search's elideDir, nil for a subtitle shown as given. The
  /// subtitle itself stays whole, so anything comparing rows compares the folder.
  public var pathLead: String?
  /// A row that says something rather than being something, a status or a help line, the Lua row's
  /// enabled false. The stage draws it disabled and never chooses it, previews it or offers an action.
  public var inert: Bool
  /// A row drawn as an inert one is and chosen by nothing, whose actions pane still opens, a
  /// Workspaces layout that cannot apply on the displays attached now, step 6.4b,
  /// docs/DESIGN-APP-WORKSPACES.md. A shared part, so any list may use it.
  public var dimmed: Bool
  /// Words the row answers to without showing them, a secondary search field each, a comma ending a
  /// phrase inside one, the launcher's rows among them, step 2.3.
  public var keywords: [String]
  /// Further names never shown, matched like the title.
  public var names: [String]?
  /// A smaller tier sorts first among ranked rows.
  public var tier: Double
  /// Something the row started is under way, a network being joined, drawn as a spinner in place of
  /// its icon. A shared part, so any list may use it.
  public var busy: Bool

  public init(key: String, title: String, subtitle: String = "", icon: Icon? = nil,
              filterText: String? = nil, bonus: Double = 0, pinned: Bool = false, fromQuery: Bool = false,
              pathLead: String? = nil, inert: Bool = false, keywords: [String] = [], names: [String]? = nil,
              tier: Double = 0, fallback: Bool = false, dimmed: Bool = false, busy: Bool = false) {
    self.busy = busy
    self.dimmed = dimmed
    self.fallback = fallback
    self.keywords = keywords
    self.names = names
    self.tier = tier
    self.pathLead = pathLead
    self.inert = inert
    self.key = key
    self.title = title
    self.subtitle = subtitle
    self.icon = icon
    self.filterText = filterText
    self.bonus = bonus
    self.pinned = pinned
    self.fromQuery = fromQuery
  }
}

/// A list a source opened, the bridge protocol's level.
public struct Level: Sendable, Equatable {
  public enum Ranking: Sendable, Equatable {
    /// The stage ranks the rows with the shared search, every list that declares no matcher.
    case app
    /// The source's order is final, a field that is not a search.
    case source
  }

  public var placeholder: String
  public var ranking: Ranking
  /// The most rows shown after ranking, nil for none.
  public var rowLimit: Int?
  /// How a title too long for its row loses characters, a lib/chooser/providers/default
  /// geometry name, nil for the look's own.
  public var titleLineBreak: String?
  /// How long the highlight rests on a row before its preview is asked for, in milliseconds, the
  /// file search config's preview.settleMs. Read only where the manifest has a preview pane.
  public var previewSettleMs: Int
  /// Whether the window is as tall as the rows rather than the chooser's own height, at least one
  /// row and never past it, docs/DESIGN-FIT-HEIGHT.md. A list never sets a height itself.
  public var fit: Bool

  public init(placeholder: String = "", ranking: Ranking = .app, rowLimit: Int? = nil, titleLineBreak: String? = nil,
              previewSettleMs: Int = 60, fit: Bool = false) {
    self.fit = fit
    self.placeholder = placeholder
    self.ranking = ranking
    self.rowLimit = rowLimit
    self.titleLineBreak = titleLineBreak
    self.previewSettleMs = previewSettleMs
  }
}

/// What is in the input field, and its generation, raised on every change.
public struct Query: Sendable, Equatable {
  public var text: String
  public var generation: Int

  public init(text: String, generation: Int) {
    self.text = text
    self.generation = generation
  }
}

/// A source's answer for one query.
/// A list a typed word hands over to, step 3.3e, docs/DESIGN-APP-HOSTED.md: the token the source's
/// pushed answers it for, the word typed with its separator, kept in the field as the level's prefix,
/// and the rest after it, the pushed list's own text.
public struct HandOver: Sendable, Equatable {
  public var token: String
  public var prefix: String
  public var query: String
  public init(token: String, prefix: String, query: String) {
    self.token = token
    self.prefix = prefix
    self.query = query
  }
}

public struct RowsAnswer: Sendable, Equatable {
  /// In the source's order. The stage ranks them unless the level says the source's order is final.
  public var rows: [Row]
  /// The text the rows are ranked by, a presentation's searchText, nil for the whole query.
  public var rankText: String?
  /// What the list says in place of its rows, nil to show them.
  public var status: String?
  /// What the list says when ranking leaves no row.
  public var emptyStatus: String?
  /// Whether a newer answer to the same query is on its way, an index being rebuilt, which the stage
  /// asks rowsLanded for once these rows are drawn.
  public var pending: Bool
  /// Whether the window is as tall as these rows while the level itself does not fit, the launcher's
  /// query a scope claims whose tool's list fits, docs/DESIGN-FIT-HEIGHT.md.
  public var fit: Bool
  /// A typed word handing the list over to a tool's own, the launcher's claim, step 3.3e, which the
  /// stage pushes while the text it asked for is still the field's.
  public var handOver: HandOver?

  public init(rows: [Row], rankText: String? = nil, status: String? = nil, emptyStatus: String? = nil,
              pending: Bool = false, fit: Bool = false, handOver: HandOver? = nil) {
    self.fit = fit
    self.handOver = handOver
    self.rows = rows
    self.rankText = rankText
    self.status = status
    self.emptyStatus = emptyStatus
    self.pending = pending
  }
}

/// The row a person acted on, named by its key, with the query it was chosen under, so a source
/// answers about that row and never about one it remembers.
public struct Pick: Sendable, Equatable {
  public var key: String
  public var query: String
  /// The row's place in the list as shown, one based, 0 where the caller did not say.
  public var row: Int
  /// The stage's highlight generation when the row was acted on, the bridge's h, 0 where not said.
  public var highlight: Int
  /// A key typed over a cycled list, which completed it, to be typed again into the app underneath
  /// once the list has hidden, step 3.9, nil for every other pick.
  public var retype: Retype?

  public init(key: String, query: String, row: Int = 0, highlight: Int = 0, retype: Retype? = nil) {
    self.key = key
    self.query = query
    self.row = row
    self.highlight = highlight
    self.retype = retype
  }
}

/// A key down as it is typed again, its virtual key code and the modifiers held, by lib/kbd.lua's
/// names, cmd, alt, ctrl and shift.
public struct Retype: Sendable, Equatable {
  public var code: Int
  public var mods: [String]

  public init(code: Int, mods: [String]) {
    self.code = code
    self.mods = mods
  }
}

/// What a source asks the stage to do, in order. The stage applies a hide before anything else in
/// an answer, so work that opens another app never lands in Olm.app's own window.
public enum Effect: Sendable, Equatable {
  case hide
  /// Opens the file with its own application.
  case openFile(String)
  /// Shows the file selected in Finder.
  case revealFile(String)
  /// Opens a URL, a pane of System Settings among them.
  case openURL(String)
  /// Opens the same list again from an empty input field, after the source changed what it lists,
  /// as file search does once its folder permissions are answered.
  case reopen
  /// Puts the text on the clipboard, a plain write anything watching the clipboard sees.
  case copyText(String)
  /// Puts the file or folder itself on the clipboard, as Finder's Copy puts it, so a paste in
  /// Finder copies it there and one in Mail attaches it, step 1.4k.
  case copyFile(String)
  /// Shows the file in the Quick Look panel over the list, which stays up, or closes the panel
  /// when it already shows that file, docs/DESIGN-APP-QUICK-LOOK.md.
  case quickLook(String)
  /// Writes the text into the input field and searches it, the list staying up, so going into a
  /// folder or up a level is something a person could have typed, step 1.4e.
  case setQuery(String)
  /// Asks the highlighted row's preview again, the list staying up, after the source changed what
  /// it would say, as file search does once it has asked iCloud for a file, step 1.4i.
  case refreshPreview
  /// Searches the input field's text again and chooses nothing, the bridge's requery, for a Return
  /// on a row the source no longer shows for that query, docs/PROTOCOL-BRIDGE.md.
  case requery
  /// Shows another list over this one in the same window, the source's pushed answering it for the
  /// token, the parent's text and highlight kept for Backspace on the empty field to give back, the
  /// bridge's push, step 3.3, docs/DESIGN-APP-HOSTED.md.
  case push(String)
  /// Asks the rows for the same text again, hold keeping the highlight on the row it rests on, the
  /// bridge's rows effect, a row that changed the list it stands on.
  case rows(hold: Bool)
  /// Closes the list shown over another and gives that one back as Backspace on the empty field
  /// does, the bridge's pop, a row of a hosted list leaving its own level, step 3.3c.
  case pop
  /// Changes what the empty input field says, the bridge's setPlaceholder, a page that changes what
  /// the field means, Clipboard History's Manage History, step 3.8.
  case setPlaceholder(String)
  /// Pastes each into the app in front, in turn, once the list has hidden, through OlmCore's Paster,
  /// lib/paste.lua's paste and pasteBatch, step 6.5d.
  case paste([Pasted])
  /// Pastes the text into the app in front once the list has hidden and puts the clipboard back
  /// once the paste settles, lib/paste.lua's pasteText, the emoji picker's insert, step 6.6c.
  case pasteText(String)
  /// Puts it on the clipboard and pastes nothing, lib/paste.lua's writeClipboard.
  case copy(Pasted)
}

/// What a paste or a copy puts on the clipboard.
public enum Pasted: Sendable, Equatable {
  case text(String)
  /// A picture file, written as the image it holds.
  case image(String)
  /// Files and folders, written as Finder's copy writes them.
  case files([String])
}

/// One of the eight colour roles lib/ui/style.lua resolves for the half the system is on. A plugin
/// names a role and never a colour, so this is the only colour a preview can carry.
public enum ColorRole: String, Sendable, Equatable {
  case foreground, subtext, background, border, highlight, primary, secondary, tertiary
}

/// What the preview pane beside a list says about one row, as a plugin describes it and never as it
/// is drawn. The core lays it out with the swift chooser's own type roles and spaces, the port of
/// plugins/filesearch/viewers/sidepanel-nodes.lua, so a plugin holds no font, size or colour.
public struct Preview: Sendable, Equatable {
  /// One fact under the name, a label at the left and its value flush right.
  public struct Fact: Sendable, Equatable {
    public var label: String
    public var value: String
    /// The value's colour, the foreground when nil.
    public var color: ColorRole?

    public init(label: String, value: String, color: ColorRole? = nil) {
      self.label = label
      self.value = value
      self.color = color
    }
  }

  /// What is drawn under the facts, a section heading with what it heads, sidepanel.lua's body as
  /// a describer answers it.
  public struct Body: Sendable, Equatable {
    /// The section's heading, HEAD, FOLDER or PREVIEW.
    public var label: String
    /// What the heading says at its right, nil for none.
    public var facts: String?
    /// The lines of a file's head or a folder's names, as they are, tabs and all.
    public var lines: [String]
    /// Whether each line wraps at the pane's width rather than being cut.
    public var wrap: Bool
    /// How many drawn lines are kept once more than budget and slack are there, nil for no limit.
    public var budget: Int?
    /// How far past the budget a body is still shown whole.
    public var slack: Int
    /// The file's whole size in bytes, which the note of what is left out counts against.
    public var total: Int?
    /// Whether a count of lines left out would mean anything.
    public var hasLines: Bool
    /// A picture under the heading in place of lines, nil for none.
    public var picture: Picture?
    /// An action of the list's own whose shortcut is drawn under the heading, its title and its key
    /// cap, by its verb name, nil for none. The core spells it from the keys the list answers, so a
    /// plugin never writes a key, step 1.4i.
    public var shortcut: String?

    public init(label: String, facts: String? = nil, lines: [String] = [], wrap: Bool = false,
                budget: Int? = nil, slack: Int = 0, total: Int? = nil, hasLines: Bool = false,
                picture: Picture? = nil, shortcut: String? = nil) {
      self.label = label
      self.shortcut = shortcut
      self.facts = facts
      self.lines = lines
      self.wrap = wrap
      self.budget = budget
      self.slack = slack
      self.total = total
      self.hasLines = hasLines
      self.picture = picture
    }
  }

  /// A picture a body shows, kit.image, as a file the core reads, decodes and scales off the main
  /// thread, so a plugin hands a path and never holds an image. It is drawn at the width of its
  /// slot, keeping its aspect, at the top left, its corners the nested radius.
  public struct Picture: Sendable, Equatable {
    /// A picture file the system can read, a raster or a rendered thumbnail.
    public var path: String
    /// Whether it may be drawn wider than its own size, kit.image's upscale.
    public var upscale: Bool

    public init(path: String, upscale: Bool = true) {
      self.path = path
      self.upscale = upscale
    }
  }

  /// A preview laid out as Clipboard History's pane, a line naming the app the copy came from with
  /// the facts at its right, over blocks stacked under it, plugins/clipboard/manager/pane.lua's
  /// compose, step 6.5d, docs/DESIGN-APP-CLIPBOARD.md. Drawn in place of the name, facts and body.
  public struct Sheet: Sendable, Equatable {
    public enum Block: Sendable, Equatable {
      /// What was copied, wrapped in the code role.
      case text(String)
      /// Paths, each wrapped in the code role in the subtext colour.
      case paths([String])
      /// A line saying something about the content, in the caption role.
      case note(String)
      case picture(Picture)
      /// A copied colour, red, green, blue and alpha from nought to one, drawn as a flat swatch over a
      /// checkerboard where it is translucent. The content's colour, never one of the look's.
      case swatch(red: Double, green: Double, blue: Double, alpha: Double)
    }

    /// The app's name and a picture of its icon, nil for neither, a picture path the plugin wrote.
    public var source: String?
    public var sourceIcon: String?
    /// The facts line, CBModel.factsText's.
    public var facts: String
    public var blocks: [Block]

    public init(source: String? = nil, sourceIcon: String? = nil, facts: String, blocks: [Block]) {
      self.source = source
      self.sourceIcon = sourceIcon
      self.facts = facts
      self.blocks = blocks
    }

    /// Every picture the sheet draws, its icon and its blocks', for the core to read off the main thread.
    public var pictures: [Picture] {
      (sourceIcon.map { [Picture(path: $0, upscale: false)] } ?? []) + blocks.compactMap {
        if case .picture(let p) = $0 { return p }
        return nil
      }
    }
  }

  /// A preview laid out as a page of sections, docs/DESIGN-APP-SPEEDTEST.md: the sections set the gap
  /// m apart, a section's items the gap xs apart. Drawn in place of the name, facts and body. Plain
  /// data, so any list with graphs draws through it.
  public struct Page: Sendable, Equatable {
    public struct Figure: Sendable, Equatable {
      /// A system symbol drawn as a glyph of the number beside it.
      public var symbol: String?
      public var number: String
      public var unit: String?
      public init(symbol: String? = nil, number: String, unit: String? = nil) {
        self.symbol = symbol
        self.number = number
        self.unit = unit
      }
    }

    public indirect enum Item: Sendable, Equatable {
      /// A section label, its facts flush right, kit.heading.
      case heading(String, facts: String?)
      /// Figures side by side in the title role, each number in a slot as wide as its widest digits,
      /// so a figure changing under a live run does not move the ones beside it.
      case figures([Figure])
      /// Words in the title role, in subtext where muted.
      case title(String, muted: Bool)
      /// A line in the body role.
      case body(String)
      /// A caption line, cut at the width.
      case meta(String)
      /// A caption, wrapped.
      case paragraph(String)
      /// Values joined as a line over a baseline, scaled from zero to the peak, a colour rank and a height.
      case curve([Double], color: String, height: Double)
      /// Values as bars over a baseline, the newest marked under it where mark is set.
      case bars([Double], color: String, height: Double, mark: Bool)
      /// processes' spark, values joined as a line over a baseline between lo and hi, the newest at the
      /// right edge and a fixed step a value, so a short trail draws short, a colour rank.
      case spark([Double], color: String, lo: Double, hi: Double)
      /// Text in the code role, wrapped, in a colour role, a path or a command a person copies.
      case code(String, color: String)
      /// Code lines cut at the width and to the room the page has left under everything else, the lines
      /// cut said in one caption line, and the section holding it left out when not one line fits. Only
      /// meaningful in the page's last section, Local Servers' process tree.
      /// more is how many were cut, which the pane sets and a source leaves at 0.
      case rest([String], more: Int = 0)
      /// Items with no gap between them.
      case stack([Item])
      /// The gap m.
      case spacer
    }

    public var sections: [[Item]]
    public init(_ sections: [[Item]]) { self.sections = sections }
  }

  /// The row's name, in the title role.
  public var name: String
  /// Where it lives, said as a person reads it, empty for nowhere worth saying.
  public var dir: String
  public var facts: [Fact]
  public var body: Body?
  /// Whether something this preview says is still on its way, a picture being rendered, which the
  /// stage asks for with previewLanded once this one is drawn.
  public var pending: Bool
  /// How far what is pending has come, nought to one, where the source can say, a download's bytes.
  /// The pane draws a bar filling for it and keeps the body's words, rather than the spinner alone.
  public var progress: Double?
  /// Clipboard History's layout, drawn in place of everything above, nil for the name, facts and body.
  public var sheet: Sheet?
  /// A page, drawn in place of everything above, nil for the name, facts and body.
  public var page: Page?
  /// Whether what it says keeps changing while it is shown, a sampler's live figures, so the stage asks
  /// previewLanded again for as long as it stays, drawing each answer as it is with no spinner.
  public var live: Bool = false

  public init(name: String, dir: String = "", facts: [Fact] = [], body: Body? = nil, pending: Bool = false,
              progress: Double? = nil, sheet: Sheet? = nil, page: Page? = nil, live: Bool = false) {
    self.live = live
    self.sheet = sheet
    self.page = page
    self.name = name
    self.dir = dir
    self.facts = facts
    self.body = body
    self.pending = pending
    self.progress = progress
  }
}

/// A list's preview pane, as its manifest declares one.
public struct PreviewPane: Sendable, Equatable {
  /// What the pane says while the highlight has nothing to describe.
  public var emptyText: String
  /// Whether the source draws the pane itself and hands the stage what it drew whenever it likes,
  /// a list Hammerspoon hosts, step 3.3d, rather than answering preview for each row.
  public var drawn: Bool

  public init(emptyText: String, drawn: Bool = false) {
    self.emptyText = emptyText
    self.drawn = drawn
  }
}

/// A rectangle in Hammerspoon's space, y measured down from the top of the primary screen.
public struct ScreenRect: Sendable, Equatable {
  public var x, y, w, h: Double
  public init(x: Double, y: Double, w: Double, h: Double) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }
}

/// What a source that draws its own pane drew, step 3.3d, docs/PROTOCOL-BRIDGE.md The preview pane.
/// elements is the JSON array of canvas elements as the protocol carries them, read by the stage,
/// so this layer holds no drawing vocabulary of its own.
public struct DrawnPane: Sendable, Equatable {
  /// The highlight generation the drawing was made for, the bridge's h.
  public var highlight: Int
  public var elements: Data
  /// The content's full height in points, the pane's own when it fits.
  public var height: Double
  /// Whether the view stays where it is scrolled, for the same row drawn again.
  public var keepScroll: Bool

  public init(highlight: Int, elements: Data, height: Double, keepScroll: Bool) {
    self.highlight = highlight
    self.elements = elements
    self.height = height
    self.keepScroll = keepScroll
  }
}

/// An action a row offers beyond Return, an actions pane verb. chord names its keys in
/// lib/kbd.lua's names, ["cmd", "return"].
public struct Action: Sendable, Equatable {
  public var id: String
  public var title: String
  public var chord: [String]

  public init(id: String, title: String, chord: [String] = []) {
    self.id = id
    self.title = title
    self.chord = chord
  }
}

/// One row of the level an action with choices or a confirm opens in the actions pane, step 3.3b.
/// Choosing it runs the action with this choice, or steps back where it is Cancel.
public struct Choice: Sendable, Equatable {
  /// What the source knows the choice by, handed back to run.
  public var ref: String
  public var title: String
  public var subtitle: String
  public var icon: Icon?
  /// The choice in force, which wears the filled ring.
  public var current: Bool
  /// A choice this machine cannot take, shown dimmed and choosing nothing.
  public var enabled: Bool
  /// The confirm level's Cancel, which steps back as Backspace does.
  public var cancel: Bool
  /// A switch of its own, on or off by itself, nil for a choice of one of many. Choosing it flips
  /// it and the level stays open, so several are set in a row.
  public var on: Bool?

  public init(ref: String, title: String, subtitle: String = "", icon: Icon? = nil, current: Bool = false,
              enabled: Bool = true, cancel: Bool = false, on: Bool? = nil) {
    self.on = on
    self.ref = ref
    self.title = title
    self.subtitle = subtitle
    self.icon = icon
    self.current = current
    self.enabled = enabled
    self.cancel = cancel
  }

  /// The icon the choice is drawn with, the Lua actions pane's rule: a switch wears Olm's checkbox
  /// pair, the choice in force the filled ring, and a choice with no picture of its own the empty
  /// one, so a pick of a few reads as a radio group whichever side built it. A choice the bridge
  /// hands over arrives with the Lua's mark already on it, which this gives again.
  public var marked: Icon? {
    if let on { return .symbol(on ? "checkmark.square" : "square") }
    if current { return .symbol("circle.inset.filled") }
    return icon ?? .symbol("circle")
  }
}

/// What a plugin is, read without running it, the Lua manifest's fields where they mean the same.
/// How a list says a status, a row with a symbol, the status's headline and a line saying what to do,
/// the Lua chooser's status rows, so an empty list never reads as a broken one.
public struct StatusLook: Sendable, Equatable {
  public var title: String
  /// What to do about it, nil to say the status's own words.
  public var detail: String?
  /// An SF Symbol's name.
  public var symbol: String

  public init(title: String, detail: String? = nil, symbol: String) {
    self.title = title
    self.detail = detail
    self.symbol = symbol
  }

  /// The row it is drawn as, inert, its key the status key, under the status's own words.
  public func row(for status: String) -> Row {
    Row(key: Self.key, title: title, subtitle: detail ?? status, icon: .symbol(symbol), pinned: true, inert: true)
  }

  /// The key every status row carries, never a path, since a path starts with a slash.
  public static let key = "olm:status"
}

public struct Manifest: Sendable, Equatable {
  /// The identity a URL and the registry name it by, olm://<name>.
  public var name: String
  public var title: String
  public var actions: [Action]
  /// The pane beside the list, nil for a list with none, the Lua manifest's previewPane.
  public var previewPane: PreviewPane?
  /// How each status the list answers looks, keyed by its words, and the look of one it does not
  /// name, a row each, nil to say an unnamed status as the list's plain line.
  public var statuses: [String: StatusLook]
  public var statusFallback: StatusLook?

  public init(name: String, title: String, actions: [Action] = [], previewPane: PreviewPane? = nil,
              statuses: [String: StatusLook] = [:], statusFallback: StatusLook? = nil) {
    self.name = name
    self.title = title
    self.actions = actions
    self.previewPane = previewPane
    self.statuses = statuses
    self.statusFallback = statusFallback
  }

  /// The row a status is drawn as, nil where the list says it as its plain line.
  public func statusRow(_ status: String) -> Row? {
    (statuses[status] ?? statusFallback)?.row(for: status)
  }
}

/// Where a plugin may read and keep things, docs/DESIGN-APP.md, handed in by the composition root.
public struct PluginContext: Sendable {
  /// `~/.olm/run`, what Hammerspoon hands the app, never edited by it.
  public var run: URL
  /// `~/.olm/cache`, what can be rebuilt.
  public var cache: URL
  /// The app's bundled resources, the helpers built beside it.
  public var resources: URL
  /// `~/.olm/state/<plugin>`, what the plugin keeps, a directory of its own nothing else writes,
  /// docs/DESIGN-APP.md's store.
  public var store: URL
  /// `~/.config/olm`, the person's config, docs/DESIGN-APP-CONFIG.md, read and never written. Nil
  /// for a check, so it reads only what it was handed.
  public var config: URL?

  /// store defaults to the state folder beside run, for a check that keeps nothing.
  public init(run: URL, cache: URL, resources: URL, store: URL? = nil, config: URL? = nil) {
    self.run = run
    self.cache = cache
    self.resources = resources
    self.store = store ?? run.deletingLastPathComponent().appendingPathComponent("state")
    self.config = config
  }
}

/// Every list the app shows is answered through this, a native plugin, the bridge or an extension
/// host, so the stage cannot tell them apart and a plugin's flip is which one is registered under
/// its name. Each method may be cancelled when the person moves on, by Swift's task cancellation,
/// and a source that checks for it stops early.
public protocol ListSource: Actor {
  nonisolated var manifest: Manifest { get }
  /// Whether a list verb the stage does not run itself goes to the source as an action, a hosted
  /// list whose tool runs it in Lua, Clipboard History's Manage History, step 3.8. Others drop it.
  nonisolated var runsEveryVerb: Bool { get }
  /// Opens the list, with the query it opens with.
  func open(query: String) async -> Level
  /// The rows for what is in the input field.
  func rows(_ query: Query) async throws -> RowsAnswer
  /// Return on a row.
  func choose(_ pick: Pick) async -> [Effect]
  /// An action of the manifest on a row.
  func run(_ action: String, on pick: Pick) async -> [Effect]
  /// The same with a choice the action's level offered, step 3.3b, nil for an action run plainly.
  func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect]
  /// The actions that apply to this row and their titles, by action, nil for a source that leaves
  /// the actions pane to the share and its applies gates, step 3.3b.
  func actions(on pick: Pick) async -> [String: String]?
  /// The rows of the level an action with choices or a confirm opens over this row, step 3.3b.
  func choices(_ action: String, on pick: Pick) async -> [Choice]
  /// What the preview pane says about a row, nil for nothing to say, asked only where the manifest
  /// has a preview pane. A source reads what it needs off its own actor's thread, so the rows it
  /// answers never wait on a preview.
  func preview(_ pick: Pick) async -> Preview?
  /// The same row's preview again once what its last preview said was pending has landed, asked
  /// only after a preview with pending set and cancelled when the highlight moves on, nil when
  /// nothing more is coming. The stage draws it where the pane is scrolled, as the Lua pane's
  /// repaint does.
  func previewLanded(_ pick: Pick) async -> Preview?
  /// The rows a first open shows, made ready while the list is hidden so the open finds what it reads
  /// already warm, nil for a source with nothing worth warming. Shows nothing and changes nothing a
  /// person can see.
  func prepare() async -> RowsAnswer?
  /// The same query's rows again once what its last answer said was pending has landed, asked only
  /// after an answer with pending set and cancelled by the next keystroke, nil when nothing more is
  /// coming. The stage draws it keeping the highlight on its row, as the Lua list's refresh does.
  func rowsLanded(_ query: Query) async throws -> RowsAnswer?
  /// Whether the actions pane lists a row whose applies gate is this name over the row it opened
  /// on, the Lua surface's colon method of the same name, docs/PLAN-ACTION-PANEL.md. A gate the
  /// source does not know answers true, as the Lua pane shows a verb its surface cannot answer.
  func applies(_ gate: String, on pick: Pick) async -> Bool
  /// The word a verb takes over this row in the actions pane and the info pane, nil for the one the
  /// share gives it, the Lua presentation's labels member by the verb's action name, Copy Folder
  /// over a folder in file search, step 1.4k.
  func label(_ verb: String, on pick: Pick) async -> String?
  /// The list a push effect of this source's names, shown over it in the same window, nil when the
  /// token names none, step 3.3.
  func pushed(_ token: String) async -> (any ListSource)?
  /// Backspace on the empty field of a list shown over another, answered true when the list took it
  /// itself and false for the stage to give the list below back.
  func back() async -> Bool
  /// Where the stage placed the list and its pane, nil for a pane gone, told to a source whose pane
  /// is drawn, step 3.3d, before it is told any highlight.
  func positioned(frame: ScreenRect?, pane: ScreenRect?) async
  /// The highlight rested on a row, or on none, told to a source whose pane is drawn, step 3.3d.
  func highlighted(_ pick: Pick?) async
  /// The list was closed.
  func close() async
}

extension ListSource {
  public nonisolated var runsEveryVerb: Bool { false }
  /// A source whose actions take no choice runs the action plainly.
  public func run(_ action: String, on pick: Pick, choice: String?) async -> [Effect] {
    await run(action, on: pick)
  }
  /// A source with no answer of its own leaves the actions pane to the share.
  public func actions(on pick: Pick) async -> [String: String]? { nil }
  /// A source with no choices offers none.
  public func choices(_ action: String, on pick: Pick) async -> [Choice] { [] }
  /// A source with no preview pane says nothing.
  public func preview(_ pick: Pick) async -> Preview? { nil }
  /// A source whose previews are never pending has nothing more to say.
  public func previewLanded(_ pick: Pick) async -> Preview? { nil }
  /// A source with nothing to warm warms nothing.
  public func prepare() async -> RowsAnswer? { nil }
  /// A source whose rows are never pending has nothing more to say.
  public func rowsLanded(_ query: Query) async throws -> RowsAnswer? { nil }
  /// A source with no gates lists every row.
  public func applies(_ gate: String, on pick: Pick) async -> Bool { true }
  /// A source with no words of its own leaves every verb the share's.
  public func label(_ verb: String, on pick: Pick) async -> String? { nil }
  /// A source that pushes nothing names no list.
  public func pushed(_ token: String) async -> (any ListSource)? { nil }
  /// A source with no back of its own leaves Backspace to the stage.
  public func back() async -> Bool { false }
  /// A source that draws no pane of its own is not told where it stands.
  public func positioned(frame: ScreenRect?, pane: ScreenRect?) async {}
  /// A source that draws no pane of its own is not told the highlight.
  public func highlighted(_ pick: Pick?) async {}
}
