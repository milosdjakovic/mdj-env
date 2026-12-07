// What a preview pane draws for one Preview, step 1.4a of docs/PLAN-STANDALONE.md. The kit nodes
// are plugins/filesearch/viewers/sidepanel-nodes.lua's, the header over a body, and the painting is
// sidepanel.lua's paintRow under lib/previewpane.lua's native scroll, the path the swift chooser's
// pane takes. The header is laid out in the pane's padded box and clipped to it, the body below it
// is clipped from the header down to the inside of the pane's border, and the whole of it is laid
// out at its full height, the viewport grown by how far it overflows, so the native view scrolls
// the header with the body, as it does under the swift chooser. The empty state is
// lib/panel.lua's emptyStateElements, one centred caption a little above the middle.
//
// Every value is the tokens', so a plugin's Preview names roles alone. Pure and off the main
// thread, the elements are drawn by PaneHost.

import Foundation
import OlmKit

/// The preview pane rect's size, and how much of its bottom the chooser's bar floats over.
public struct PaneFrame: Equatable, Sendable {
  public var w, h, under: Double
  public init(w: Double, h: Double, under: Double = 0) {
    self.w = w
    self.h = h
    self.under = under
  }
}

/// A pane laid out, its elements in the pane's own space with the origin at its top left, and the
/// content's full height, the pane's own when it fits.
public struct PanePaint: Equatable, Sendable {
  public var items: [PaneItem]
  public var height: Double
}

public enum PanePainter {
  // sidepanel-nodes.lua's two gaps.
  static let gap = "m"
  static let headingGap = "xs"

  /// The shared empty state, one line of guidance.
  public static func empty(_ text: String, frame: PaneFrame, tokens: PaneTokens, measure: PaneMeasure) -> PanePaint {
    let engine = PaneLayoutEngine(T: tokens, measure: measure)
    let inner = innerBox(frame, tokens)
    let textH = tokens.role("caption").lineHeight
    let y = inner.h / 2 - textH
    let (items, _) = engine.layout(.text(text, "caption", align: "center", lineBreak: "wordWrap"),
      PaneRect(x: 0, y: y, w: inner.w, h: textH))
    return PanePaint(items: items.map { shifted($0, inner.x, inner.y) }, height: frame.h)
  }

  /// One row's preview, the header over the body, at the content's full height. image is the body's
  /// picture, read off the main thread by PanePicture, nil to draw its heading alone.
  /// shortcut is the body's shortcut as the stage spelled it, its title and its chord, nil to draw
  /// none.
  /// pictures are a sheet's, read off the main thread by PanePicture, by path.
  public static func paint(_ preview: Preview, frame: PaneFrame, tokens: PaneTokens, measure: PaneMeasure,
                           image: PaneImage? = nil, shortcut: (title: String, chord: String)? = nil,
                           pictures: [String: PaneImage] = [:]) -> PanePaint {
    let engine = PaneLayoutEngine(T: tokens, measure: measure)
    let inner = innerBox(frame, tokens)
    if let sheet = preview.sheet { return paint(sheet, frame: frame, inner: inner, engine: engine, pictures: pictures) }
    if let page = preview.page { return paint(page, frame: frame, inner: inner, engine: engine) }
    let (head, headH) = engine.layout(header(preview), inner, clip: true)
    let body = preview.body.map {
      self.body($0, inner.w, tokens, measure, image: image, shortcut: shortcut, progress: preview.progress)
    }
    let bw = tokens.interiorInset
    let interior = PaneRect(x: bw, y: bw, w: frame.w - 2 * bw, h: frame.h - 2 * bw)

    func paintRow(_ grown: Double?) -> ([PaneItem], Double) {
      var items = head
      let bodyTop = inner.y + headH + (tokens.space[gap] ?? 0)
      let room = inner.y + inner.h - bodyTop
      guard let body, room > 0 else { return (items, 0) }
      let rect = PaneRect(x: inner.x, y: bodyTop, w: inner.w, h: room)
      let boxH = grown.map { interior.h + $0 } ?? interior.h
      let viewport = PaneRect(x: interior.x, y: bodyTop, w: interior.w, h: interior.y + boxH - bodyTop)
      let (content, bodyH) = engine.layout(body, rect, scrollY: 0, viewport: viewport)
      items.append(contentsOf: content)
      return (items, max(0, bodyH - room))
    }

    var (items, over) = paintRow(nil)
    let overflow = max(0, over)
    if overflow > 0 { (items, over) = paintRow(overflow) }
    return PanePaint(items: items, height: frame.h + overflow)
  }

  // Clipboard History's pane, pane.lua's compose, the header over the blocks with the m gap, the
  // whole laid out in the padded box and grown past it when it overflows, as the native pane scrolls.
  static func paint(_ sheet: Preview.Sheet, frame: PaneFrame, inner: PaneRect, engine: PaneLayoutEngine,
                    pictures: [String: PaneImage]) -> PanePaint {
    let T = engine.T
    let head = sheetHeader(sheet, T, pictures)
    var blocks: [PaneNode] = []
    for block in sheet.blocks {
      switch block {
      case .text(let s): blocks.append(.text(s, "code", wrap: true))
      case .paths(let list):
        blocks.append(.stack(list.map { .text($0, "code", color: "subtext", wrap: true) }, gap: "xs"))
      case .note(let s): blocks.append(.text(s, "caption", color: "subtext", wrap: true))
      case .picture(let p): if let img = pictures[p.path] { blocks.append(.image(img, upscale: p.upscale)) }
      case .swatch(let r, let g, let b, let a):
        // ui.lua's colorBlocks, the swatch filling what the header and the forms leave of the pane,
        // a square of the width where that is more or nothing is left.
        let above = engine.sizeOf(.stack([head] + blocks, gap: gap), inner.w).1
        let avail = max(0, inner.h - above - (T.space[gap] ?? 0))
        let side = (avail > 0 && avail < inner.w) ? avail : inner.w
        blocks.append(.swatch(PaneColor(red: r, green: g, blue: b, alpha: a), h: side))
      }
    }
    let node = PaneNode.stack([head] + blocks, gap: gap)
    let bw = T.interiorInset
    let interior = PaneRect(x: bw, y: bw, w: frame.w - 2 * bw, h: frame.h - 2 * bw)
    let contentH = engine.sizeOf(node, inner.w).1
    let overflow = max(0, contentH - inner.h)
    let viewport = PaneRect(x: interior.x, y: interior.y, w: interior.w, h: interior.h + overflow)
    let (items, _) = engine.layout(node, inner, scrollY: 0, viewport: viewport)
    return PanePaint(items: items, height: frame.h + overflow)
  }

  // A page, pane-nodes.lua's page, the sections a stack with the gap m and each section's items a
  // stack with the gap xs, laid out in the padded box and grown past it when it overflows.
  static func paint(_ page: Preview.Page, frame: PaneFrame, inner: PaneRect, engine: PaneLayoutEngine) -> PanePaint {
    let T = engine.T
    let node = PaneNode.stack(fitted(page.sections, inner, engine).map { .stack($0.map { pageNode($0, engine) }, gap: "xs") },
      gap: gap)
    let bw = T.interiorInset
    let interior = PaneRect(x: bw, y: bw, w: frame.w - 2 * bw, h: frame.h - 2 * bw)
    let contentH = engine.sizeOf(node, inner.w).1
    let overflow = max(0, contentH - inner.h)
    let viewport = PaneRect(x: interior.x, y: interior.y, w: interior.w, h: interior.h + overflow)
    let (items, _) = engine.layout(node, inner, scrollY: 0, viewport: viewport)
    return PanePaint(items: items, height: frame.h + overflow)
  }

  // The sections with a rest block cut to the room the page leaves it, pane-nodes.lua's tree: the room
  // is what the other sections and the items before it leave, and a block that does not fit draws as
  // many lines as fit less one and a caption line counting the rest, layout.lua's codeCut. Not one
  // line's room leaves its section out.
  static func fitted(_ sections: [[Preview.Page.Item]], _ inner: PaneRect, _ engine: PaneLayoutEngine) -> [[Preview.Page.Item]] {
    guard let at = sections.firstIndex(where: { $0.contains { if case .rest = $0 { return true } else { return false } } }) else {
      return sections
    }
    let others = sections.enumerated().filter { $0.offset != at }.map(\.element)
    let xs = engine.T.space["xs"] ?? 0, m = engine.T.space[gap] ?? 0
    var used = others.isEmpty ? 0 : engine.sizeOf(.stack(others.map { .stack($0.map { pageNode($0, engine) }, gap: "xs") },
      gap: gap), inner.w).1 + m
    var out = sections
    var items: [Preview.Page.Item] = []
    for item in sections[at] {
      guard case .rest(let lines, _) = item else {
        used += engine.sizeOf(pageNode(item, engine), inner.w).1 + xs
        items.append(item)
        continue
      }
      let lh = engine.T.role("code").lineHeight
      let room = inner.h - used
      if room < lh {
        out.remove(at: at)
        return out
      }
      if Double(lines.count) * lh > room {
        let shown = max(0, Int((room / lh).rounded(.down)) - 1)
        items.append(.rest(Array(lines.prefix(shown)), more: lines.count - shown))
      } else {
        items.append(item)
      }
    }
    out[at] = items
    return out
  }

  static func pageNode(_ item: Preview.Page.Item, _ engine: PaneLayoutEngine) -> PaneNode {
    switch item {
    case .heading(let label, let facts): return heading(label, facts)
    case .figures(let list):
      return .row(list.map { figure($0, engine) }, gap: "xl", align: "center", fill: false)
    case .title(let t, let muted): return .text(t, "title", color: muted ? "subtext" : nil)
    case .body(let t): return .text(t, "body")
    case .meta(let t): return .text(t, "caption")
    case .paragraph(let t): return .text(t, "caption", wrap: true)
    case .curve(let v, let color, let h): return .curve(v, color: color, h: h)
    case .bars(let v, let color, let h, let mark): return .bars(v, color: color, h: h, mark: mark)
    case .spark(let v, let color, let lo, let hi): return .spark(v, color: color, lo: lo, hi: hi)
    case .code(let t, let color): return .text(t, "code", color: color, wrap: true)
    case .rest(let lines, let more):
      // A cut block ends in a caption counting what was cut, the model's moreLine.
      guard more > 0 else { return .codeBlock(lines) }
      return .stack([.codeBlock(lines), .text("… \(more) more", "caption")])
    case .stack(let items): return .stack(items.map { pageNode($0, engine) })
    case .spacer: return .spacer(gap)
    }
  }

  // pane-nodes.lua's figure, the symbol, the number right aligned in its slot and the unit in subtext.
  static func figure(_ f: Preview.Page.Figure, _ engine: PaneLayoutEngine) -> PaneNode {
    var kids: [PaneNode] = []
    if let s = f.symbol { kids.append(.symbol(s, role: "title", color: nil)) }
    kids.append(.text(f.number, "title", align: "right", width: figureSlot(f.number, engine)))
    if let u = f.unit { kids.append(.text(u, "title", color: "subtext")) }
    return .row(kids, gap: "s", align: "center", fill: false)
  }

  // pane-nodes.lua's figureSlot, the number's shape in the widest digit, so a live figure keeps its place.
  static func figureSlot(_ number: String, _ engine: PaneLayoutEngine) -> Double {
    let role = engine.T.role("title")
    let own = engine.measure.exact(number, role).rounded(.up)
    let parts = number.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
    guard parts.count >= 1, parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
          !parts[0].isEmpty else { return own }
    let digit = (0...9).map(String.init).max { engine.measure.exact($0, role) < engine.measure.exact($1, role) } ?? "0"
    var shape = String(repeating: digit, count: parts[0].count)
    if parts.count == 2, !parts[1].isEmpty { shape += "." + String(repeating: digit, count: parts[1].count) }
    return max(engine.measure.exact(shape, role).rounded(.up), own)
  }

  // pane.lua's header, the app's icon and name filling at the left and the facts flush right.
  static func sheetHeader(_ sheet: Preview.Sheet, _ T: PaneTokens, _ pictures: [String: PaneImage]) -> PaneNode {
    let facts = PaneNode.text(sheet.facts, "caption", color: "subtext", align: "right")
    var left: [PaneNode] = []
    if let path = sheet.sourceIcon, let img = pictures[path] { left.append(.icon(img, side: T.role("caption").lineHeight)) }
    if let name = sheet.source { left.append(.text(name, "caption", color: "foreground")) }
    if left.isEmpty { return .row([facts], align: "center") }
    let source = left.count == 1 ? left[0] : .row(left, gap: "s", align: "center")
    return .row([source, facts], gap: gap, align: "center", fillIndex: 1)
  }

  /// The width a body's picture is laid out in, so PanePicture decodes it at the size it is drawn.
  public static func bodyWidth(_ frame: PaneFrame, tokens: PaneTokens) -> Double { innerBox(frame, tokens).w }

  // pane.inner, the frame less the pad, and less the bar where it floats over the pane's bottom.
  static func innerBox(_ frame: PaneFrame, _ T: PaneTokens) -> PaneRect {
    PaneRect(x: T.pad, y: T.pad, w: frame.w - 2 * T.pad, h: frame.h - 2 * T.pad - frame.under)
  }

  private static func shifted(_ item: PaneItem, _ dx: Double, _ dy: Double) -> PaneItem {
    switch item {
    case .clip(let r, let radius): return .clip(PaneRect(x: r.x + dx, y: r.y + dy, w: r.w, h: r.h), radius: radius)
    case .resetClip: return .resetClip
    case .text(var t):
      t.frame = PaneRect(x: t.frame.x + dx, y: t.frame.y + dy, w: t.frame.w, h: t.frame.h)
      return .text(t)
    case .image(let img, let r, let alpha):
      return .image(img, PaneRect(x: r.x + dx, y: r.y + dy, w: r.w, h: r.h), alpha: alpha)
    case .fill(let r, let radius, let color):
      return .fill(PaneRect(x: r.x + dx, y: r.y + dy, w: r.w, h: r.h), radius: radius, color: color)
    case .stroke(let points, let width, let color, let round):
      return .stroke(points.map { PanePoint(x: $0.x + dx, y: $0.y + dy) }, width: width, color: color, round: round)
    case .symbol(let name, let r, let font, let size, let color):
      return .symbol(name, PaneRect(x: r.x + dx, y: r.y + dy, w: r.w, h: r.h), font: font, size: size, color: color)
    }
  }

  // sidepanel-nodes.lua's header, the name, where it lives, then the facts.
  static func header(_ p: Preview) -> PaneNode {
    var identity: [PaneNode] = [.text(p.name, "title", color: "foreground")]
    if !p.dir.isEmpty { identity.append(.text(p.dir, "code", color: "subtext", wrap: true)) }
    let facts: [PaneNode] = p.facts.map { fact in
      .row([.text(fact.label, "caption", color: "subtext"),
            .text(fact.value, "caption", color: fact.color?.rawValue ?? "foreground", align: "right")],
           fillIndex: 2)
    }
    return .stack([.stack(identity, gap: headingGap), .stack(facts)], gap: gap)
  }

  // kit.heading, the label filling and the facts flush right.
  static func heading(_ label: String, _ facts: String?) -> PaneNode {
    guard let facts, !facts.isEmpty else { return .text(label, "section") }
    return .row([.text(label, "section"), .text(facts, "section", color: "subtext", align: "right")], fillIndex: 1)
  }

  // sidepanel-nodes.lua's remainderNote, what is left out in the units that are known.
  static func remainderNote(_ overLines: Int, _ shownBytes: Int, _ total: Int?, _ hasLines: Bool) -> String? {
    var parts: [String] = []
    if hasLines, overLines > 0 { parts.append("\(overLines) lines") }
    if let total, total > shownBytes { parts.append("\(total - shownBytes) characters") }
    if parts.isEmpty { return nil }
    return parts.joined(separator: ", ") + " more"
  }

  // sidepanel-nodes.lua's body, wrapped at w before the heading is written, so the heading can say
  // what the budget left out.
  static func body(_ b: Preview.Body, _ w: Double, _ T: PaneTokens, _ measure: PaneMeasure,
                   image: PaneImage? = nil, shortcut: (title: String, chord: String)? = nil,
                   progress: Double? = nil) -> PaneNode {
    // How far what is on its way has come, a meter across the body under its heading.
    if let progress { return .stack([heading(b.label, b.facts), .meter(progress)], gap: gap) }
    // An action's shortcut under the heading, laid out as a fact, its title and its chord flush right.
    if let shortcut, b.picture == nil, b.lines.isEmpty {
      return .stack([heading(b.label, b.facts),
        .row([.text(shortcut.title, "caption", color: "subtext"),
              .text(shortcut.chord, "caption", color: "foreground", align: "right")], fillIndex: 2)],
        gap: headingGap)
    }
    // A picture under its heading, as sidepanel-nodes.lua's body draws one.
    if let picture = b.picture {
      guard let image else { return heading(b.label, b.facts) }
      return .stack([heading(b.label, b.facts), .image(image, upscale: picture.upscale)], gap: headingGap)
    }
    var lines = b.lines
    if b.wrap {
      let code = T.role("code")
      lines = lines.flatMap { measure.wrap($0, code, w) }
    }
    var note: String?
    var shown = lines.count
    if let budget = b.budget, lines.count > budget + b.slack {
      var kept: [String] = []
      var bytes = 0
      for i in 0..<budget {
        kept.append(lines[i])
        bytes = bytes + lines[i].utf8.count + 1
      }
      let over = lines.count - budget
      shown = budget
      kept.append("...")
      lines = kept
      note = remainderNote(over, bytes, b.total, b.hasLines)
    }
    var facts = b.facts
    if note != nil, facts == nil { facts = "first \(shown) lines" }
    let head = heading(b.label, facts)
    if lines.isEmpty { return head }
    var block: [PaneNode] = [.codeBlock(lines)]
    if let note { block.append(.text(note, "caption", color: "subtext")) }
    return .stack([head, .stack(block)], gap: headingGap)
  }
}
