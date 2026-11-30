// The Swift side of the shared fixtures, docs/PLAN-STANDALONE.md rule 4. It reads the same JSON
// files test/fixtures.lua reads and runs each kind the app has ported, so a part moves into the app
// only once its fixtures pass here too. A kind not ported yet is counted as skipped, never as
// passed. test/olmfixtures.sh builds and runs it.
//
//   olm-fixtures DIR    every fixture file under DIR, test/fixtures in the spoon

import Foundation
import OlmApps
import OlmCore
import OlmKit
import OlmLook
import OlmSearch
import FileSearchPlugin
import KeepAwakePlugin
import MenuSearchPlugin
import OlmLauncher
import OlmConfig

var failures = 0, passed = 0, skipped = 0

func fail(_ file: String, _ name: String, _ why: String) {
  failures += 1
  print("  FAIL  \(file), \(name), \(why)")
}

// A value as JSON writes it, for a message.
func show(_ v: Any?) -> String {
  guard let v, !(v is NSNull) else { return "null" }
  if let data = try? JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed, .sortedKeys]),
    let s = String(data: data, encoding: .utf8) { return s }
  return "\(v)"
}

// Two JSON values alike, null and absent alike.
func same(_ a: Any?, _ b: Any?) -> Bool {
  let a = (a is NSNull) ? nil : a, b = (b is NSNull) ? nil : b
  switch (a, b) {
  case (nil, nil): return true
  case (nil, _), (_, nil): return false
  case let (x as [Any], y as [Any]):
    return x.count == y.count && zip(x, y).allSatisfy { same($0, $1) }
  case let (x as [String: Any], y as [String: Any]):
    let keys = Set(x.keys).union(y.keys)
    return keys.allSatisfy { same(x[$0], y[$0]) }
  case let (x as NSObject, y as NSObject): return x.isEqual(y)
  default: return false
  }
}

func types(_ doc: [String: Any]) -> [String: [String]] {
  (doc["types"] as? [String: [String]]) ?? [:]
}

// A parse as the fixtures name its fields.
func fields(_ q: FileQuery) -> [String: Any] {
  [
    "raw": q.raw, "hidden": q.hidden, "ignored": q.ignored, "typeTokens": q.typeTokens,
    "exts": q.exts as Any? ?? NSNull(), "scope": q.scope as Any? ?? NSNull(),
    "text": q.text, "words": q.words, "kind": q.kind.rawValue,
  ]
}

func runParse(_ file: String, _ doc: [String: Any]) {
  let t = types(doc)
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let got = fields(FileQueryGrammar.parse(c["raw"] as? String ?? "", types: t))
    var ok = true
    for (key, want) in (c["expect"] as? [String: Any]) ?? [:] where !same(got[key], want) {
      fail(file, name, "\(key) wanted \(show(want)), got \(show(got[key]))")
      ok = false
    }
    if ok { passed += 1 }
  }
}

func runNarrows(_ file: String, _ doc: [String: Any]) {
  let t = types(doc)
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let prev = FileQueryGrammar.parse(c["prev"] as? String ?? "", types: t)
    let next = FileQueryGrammar.parse(c["next"] as? String ?? "", types: t)
    var ok = true
    if let want = c["sameShape"] as? Bool, FileQueryGrammar.sameShape(prev, next) != want {
      fail(file, name, "sameShape wanted \(want)"); ok = false
    }
    if let want = c["narrows"] as? Bool, FileQueryGrammar.narrows(prev, next) != want {
      fail(file, name, "narrows wanted \(want)"); ok = false
    }
    if ok { passed += 1 }
  }
}

// A JSON boolean, which JSONSerialization hands over as an NSNumber like any number, so it is told
// apart by its Core Foundation type, the way Lua tells true from 1.
func isBool(_ v: Any?) -> Bool {
  guard let n = v as? NSNumber else { return false }
  return CFGetTypeID(n) == CFBooleanGetTypeID()
}

// A JSON number that is not a boolean, the only thing Lua's type(x) == "number" accepts.
func number(_ v: Any?) -> Double? {
  guard let n = v as? NSNumber, !isBool(n) else { return nil }
  return n.doubleValue
}

// A row as a fixture writes it, each field read the way rank.lua reads it, a field of the wrong
// type being absent. pinned and fromQuery count only when they are the boolean true.
func rankRow(_ d: [String: Any]) -> RankRow {
  var keywords: [String] = []
  if let k = d["keywords"] as? String { keywords = [k] }
  else if let list = d["keywords"] as? [Any] { keywords = list.compactMap { $0 as? String } }
  return RankRow(
    title: d["title"] as? String,
    subTitle: d["subTitle"] as? String,
    filterText: d["filterText"] as? String,
    keywords: keywords,
    names: (d["names"] as? [Any]).map { $0.compactMap { $0 as? String } },
    pinned: isBool(d["pinned"]) && (d["pinned"] as? Bool) == true,
    fromQuery: isBool(d["fromQuery"]) && (d["fromQuery"] as? Bool) == true,
    tier: number(d["tier"]) ?? 0,
    bonus: number(d["bonus"]) ?? 0
  )
}

// rank.order, a case's rows ranked for its query, the titles shown in order and, where the case
// names more, what the limit cut, null meaning nothing.
func runOrder(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let dicts = ((c["rows"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
    var limit: Int? = nil
    if let n = number(c["rowLimit"]), n >= 1, n.rounded(.towardZero) == n { limit = Int(n) }
    let got = Rank.apply(dicts.map(rankRow), query: c["query"] as? String ?? "", rowLimit: limit)
    let titles: [Any] = got.order.map { dicts[$0]["title"] ?? NSNull() }
    var ok = true
    if !same(titles, c["expect"]) {
      fail(file, name, "wanted \(show(c["expect"])), got \(show(titles))"); ok = false
    }
    if c.keys.contains("more") {
      let cut: Any = got.more.map { ["count": $0.count, "at": $0.at + 1] as [String: Any] } ?? NSNull()
      if !same(cut, c["more"]) {
        fail(file, name, "cut wanted \(show(c["more"])), got \(show(cut))"); ok = false
      }
    }
    if ok { passed += 1 }
  }
}

// rank.corpus, one list and many queries, each expecting the 1 based places of the rows shown.
// One matcher serves every query, as one list asks it on every keystroke.
func runCorpus(_ file: String, _ doc: [String: Any]) {
  let rows = ((doc["rows"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map(rankRow)
  let fuzzy = Fuzzy()
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let query = c["query"] as? String ?? ""
    let places = Rank.apply(rows, query: query, using: fuzzy).order.map { $0 + 1 }
    if same(places, c["expect"]) {
      passed += 1
    } else {
      fail(file, "query \(show(query))", "wanted \(show(c["expect"])), got \(show(places))")
    }
  }
}

// queryassoc and launcher, as steps, the launcher's learned memory and the order it gives the
// launcher, test/fixtures.lua's runSteps. The app does not run the launcher's own supplier, so a
// launcher case that steps through it, a page, a query source, a pick or a prune of apps, is
// counted as not ported. A catalog row is ranked as the bridge hands it, its title the primary
// field and its memory key app:<bundleID>, with the bonus the app works out from the memory as
// Hammerspoon sends it, QueryMemory.order(in:for:) over the store's memory().
let memorySteps: Set<String> = ["note", "times", "lead", "order", "prune", "reload", "storedQueriesAtMost"]
let launcherSteps: Set<String> = ["catalog", "shown", "bonus"]

func memoryOptions(_ raw: Any?) -> QueryMemoryStore.Options {
  var o = QueryMemoryStore.Options()
  guard let d = raw as? [String: Any] else { return o }
  if let v = number(d["decay"]) { o.decay = v }
  if let v = number(d["margin"]) { o.margin = v }
  if let v = number(d["floor"]) { o.floor = v }
  if let v = number(d["maxQueries"]) { o.maxQueries = Int(v) }
  if let v = number(d["minPrefix"]) { o.minPrefix = Int(v) }
  if let v = number(d["maxPrefix"]) { o.maxPrefix = Int(v) }
  return o
}

func runMemory(_ file: String, _ doc: [String: Any], launcher: Bool) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let steps = ((c["steps"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
    let known = launcher ? memorySteps.union(launcherSteps) : memorySteps
    if steps.contains(where: { !Set($0.keys).isSubset(of: known) }) { skipped += 1; continue }
    let options = memoryOptions(c["options"])
    let store = QueryMemoryStore(options: options, stored: c["stored"])
    var catalog: [[String: Any]] = []
    var problems: [String] = []
    for (n, step) in steps.enumerated() {
      func pair(_ k: String) -> (String, Any?) {
        let p = step[k] as? [Any] ?? []
        return (p.first as? String ?? "", p.count > 1 ? p[1] : nil)
      }
      if let _ = step["note"] {
        let (q, key) = pair("note")
        for _ in 0..<Int(number(step["times"]) ?? 1) { store.note(q, key as? String ?? "") }
      } else if step["lead"] != nil {
        let (q, want) = pair("lead")
        let got: Any = store.orderFor(q).first ?? NSNull()
        if !same(got, want) { problems.append("step \(n + 1), lead of \(show(q)) wanted \(show(want)), got \(show(got))") }
      } else if step["order"] != nil {
        let (q, want) = pair("order")
        let got = store.orderFor(q)
        if !same(got, want) { problems.append("step \(n + 1), order of \(show(q)) wanted \(show(want)), got \(show(got))") }
      } else if let p = step["prune"] as? [String: Any] {
        let claims = p["claims"] as? String ?? ""
        store.prune(valid: (p["present"] as? [Any] ?? []).compactMap { $0 as? String }, inScope: { $0.hasPrefix(claims) })
      } else if step["reload"] != nil {
        // The Lua store writes on every note and reads once, so a reload changes nothing a fixture
        // can see beyond what the store already holds.
      } else if let most = number(step["storedQueriesAtMost"]) {
        if Double(store.count) > most { problems.append("step \(n + 1), stored queries wanted at most \(Int(most)), got \(store.count)") }
      } else if let rows = step["catalog"] as? [Any] {
        catalog = rows.compactMap { $0 as? [String: Any] }
      } else if step["shown"] != nil {
        let (q, want) = pair("shown")
        let bonus = QueryMemory.bonus(QueryMemory.order(in: store.memory(), for: q))
        let rows = catalog.map { r -> RankRow in
          let title = r["title"] as? String ?? ""
          return RankRow(title: title, subTitle: r["subTitle"] as? String, filterText: title,
            bonus: bonus["app:" + (r["bundleID"] as? String ?? "")] ?? 0)
        }
        let got = Rank.apply(rows, query: q).order.map { catalog[$0]["title"] ?? NSNull() }
        if !same(got, want) { problems.append("step \(n + 1), shown for \(show(q)) wanted \(show(want)), got \(show(got))") }
      } else if step["bonus"] != nil {
        let (q, want) = pair("bonus")
        let got = QueryMemory.bonus(QueryMemory.order(in: store.memory(), for: q))
        if !same(got, want ?? [String: Any]()) { problems.append("step \(n + 1), bonus for \(show(q)) wanted \(show(want)), got \(show(got))") }
      }
    }
    if problems.isEmpty { passed += 1 } else { for p in problems { fail(file, name, p) } }
  }
}

// A rectangle as the fixtures write one, under only where it is set.
func rectFields(_ r: LayoutRect?) -> Any {
  guard let r else { return NSNull() }
  var out: [String: Any] = ["x": r.x, "y": r.y, "w": r.w, "h": r.h]
  if let under = r.under { out["under"] = under }
  return out
}

func rect(_ v: Any?) -> LayoutRect {
  let d = v as? [String: Any] ?? [:]
  func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
  return LayoutRect(x: n("x"), y: n("y"), w: n("w"), h: n("h"))
}

func runGeometry(_ file: String, _ doc: [String: Any]) {
  let base = doc["layout"] as? [String: Any] ?? [:]
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    var fields = base
    for (k, v) in c["layout"] as? [String: Any] ?? [:] { fields[k] = v }
    var width = PreviewPaneWidth.none
    if let n = c["previewPaneWidth"] as? NSNumber {
      width = CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? .list : .none) : .points(n.doubleValue)
    }
    let r = Geometry.resolve(screen: rect(c["screen"]), layout: ChooserLayout(fields), previewPaneWidth: width,
      fitRows: (c["fitRows"] as? NSNumber)?.intValue)
    let got: [String: Any] = [
      "canvas": rectFields(r.canvas), "field": rectFields(r.field), "list": rectFields(r.list),
      "previewPane": rectFields(r.previewPane), "bottomBar": rectFields(r.bottomBar),
      "rowCount": r.rowCount, "viewRows": r.viewRows,
    ]
    var ok = true
    for (key, want) in (c["expect"] as? [String: Any]) ?? [:] where !same(got[key], want) {
      fail(file, name, "\(key) wanted \(show(want)), got \(show(got[key]))")
      ok = false
    }
    if ok { passed += 1 }
  }
}

// chooser.pane, a file search row and what the helper's peek found, described by the file search
// plugin and laid out by OlmCore's port of the Lua pane with the app's own measurer, against the
// elements the Lua pane drew, frames and the height within half a point. Every width Hammerspoon
// measured is measured again first, since a pane can only lay out alike when the two measure alike.
func runPane(_ file: String, _ doc: [String: Any]) {
  func num(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }
  let home = doc["home"] as? String ?? ""
  let now = Int(num(doc["now"]) ?? 0)
  let f = doc["frame"] as? [String: Any] ?? [:]
  let frame = PaneFrame(w: num(f["w"]) ?? 0, h: num(f["h"]) ?? 0, under: num(f["under"]) ?? 0)
  let limits = PreviewLimits(doc["limits"] as? [String: Any] ?? [:])
  let tokens = doc["tokens"] as? [String: Any] ?? [:]
  let measure = PaneMeasure()
  let emptyText = FileSearchSource.paneEmptyText
  if emptyText != doc["emptyText"] as? String {
    fail(file, "the empty text", "wanted \(show(doc["emptyText"])), the plugin says \(show(emptyText))")
  }

  // The widths first.
  var off = 0, measuredCount = 0
  for (key, raw) in (doc["measured"] as? [String: Any])?["sizes"] as? [String: Any] ?? [:] {
    let parts = key.split(separator: "|", maxSplits: 1)
    guard parts.count == 2, let size = Double(parts[1]) else { continue }
    for (str, w) in raw as? [String: Any] ?? [:] {
      measuredCount += 1
      let got = PaneMeasure.measure(str, font: String(parts[0]), size: size)
      if let w = num(w), abs(got - w) > 1e-9 {
        off += 1
        if off <= 5 { fail(file, "the measurer", "\(show(str)) in \(key) wanted \(w), got \(got)") }
      }
    }
  }
  if off == 0 { passed += 1 }

  func peek(_ v: Any?) -> Peek? {
    guard let v, !(v is NSNull) else { return nil }
    guard let seen = v as? [String: Any] else { return Peek() }
    var p = Peek()
    if let a = seen["attrs"] as? [String: Any] {
      p.attrs = Peek.Attrs(isDir: a["mode"] as? String == "directory", size: Int(num(a["size"]) ?? 0),
        modification: Int(num(a["modification"]) ?? 0), creation: Int(num(a["creation"]) ?? 0))
    }
    if let blob = seen["blob"] as? String { p.blob = Data(blob.utf8) }
    if let fo = seen["folder"] as? [String: Any] {
      let entries = (fo["entries"] as? [Any] ?? []).compactMap { e -> Peek.Entry? in
        guard let e = e as? [String: Any], let name = e["name"] as? String else { return nil }
        return Peek.Entry(name: name, at: Int(num(e["at"]) ?? 0))
      }
      p.folder = Peek.Folder(scanned: Int(num(fo["scanned"]) ?? 0), truncated: fo["truncated"] as? Bool ?? false,
        entries: entries)
    }
    return p
  }

  func rect(_ v: Any?) -> PaneRect? {
    guard let r = v as? [String: Any], let x = num(r["x"]), let y = num(r["y"]), let w = num(r["w"]), let h = num(r["h"])
    else { return nil }
    return PaneRect(x: x, y: y, w: w, h: h)
  }
  func near(_ a: PaneRect, _ b: PaneRect) -> Bool {
    abs(a.x - b.x) <= 0.5 && abs(a.y - b.y) <= 0.5 && abs(a.w - b.w) <= 0.5 && abs(a.h - b.h) <= 0.5
  }
  func describe(_ r: PaneRect) -> String { "{\(r.x), \(r.y), \(r.w), \(r.h)}" }

  // One element against the one the Lua drew, nil when they agree.
  func differs(_ want: [String: Any], _ got: PaneItem) -> String? {
    switch got {
    case .resetClip:
      return want["type"] as? String == "resetClip" ? nil : "wanted \(show(want["type"])), got resetClip"
    case .fill(let r, _, _):
      guard want["type"] as? String == "fill", let w = rect(want["frame"]) else { return "wanted \(show(want["type"])), got a fill" }
      return near(w, r) ? nil : "fill wanted \(describe(w)), got \(describe(r))"
    case .clip(let r, let radius):
      guard want["type"] as? String == "clip", let w = rect(want["frame"]) else { return "wanted \(show(want["type"])), got a clip" }
      if !near(w, r) { return "clip wanted \(describe(w)), got \(describe(r))" }
      if abs((num(want["radius"]) ?? 0) - radius) > 0.5 { return "clip radius wanted \(show(want["radius"])), got \(radius)" }
      return nil
    case .image(_, let r, let alpha):
      guard want["type"] as? String == "image", let w = rect(want["frame"]) else { return "wanted \(show(want["type"])), got an image" }
      if !near(w, r) { return "image wanted \(describe(w)), got \(describe(r))" }
      if abs((num(want["alpha"]) ?? 1) - alpha) > 1e-9 { return "image alpha wanted \(show(want["alpha"])), got \(alpha)" }
      // PaneHost draws every picture scaled proportionally at the top left, PaneReader's reading.
      if want["scaling"] as? String != "scaleProportionally" || want["alignment"] as? String != "topLeft" {
        return "image drawn \(show(want["scaling"])) \(show(want["alignment"])), the app draws scaleProportionally topLeft"
      }
      return nil
    case .text(let t):
      guard want["type"] as? String == "text", let w = rect(want["frame"]) else { return "wanted \(show(want["type"])), got a text" }
      if want["text"] as? String != t.string { return "text wanted \(show(want["text"])), got \(show(t.string))" }
      if !near(w, t.frame) { return "\(show(t.string)) frame wanted \(describe(w)), got \(describe(t.frame))" }
      if want["font"] as? String != t.font || num(want["size"]) != t.size {
        return "\(show(t.string)) font wanted \(show(want["font"])) \(show(want["size"])), got \(t.font) \(t.size)"
      }
      if want["align"] as? String != t.align || want["lineBreak"] as? String != t.lineBreak {
        return "\(show(t.string)) wanted \(show(want["align"])) \(show(want["lineBreak"])), got \(t.align) \(t.lineBreak)"
      }
      if num(want["lineHeight"]) != t.lineHeight || (want["tight"] as? Bool ?? false) != t.tight {
        return "\(show(t.string)) line height or tightening differs"
      }
      let c = want["color"] as? [String: Any] ?? [:]
      let wc = [num(c["red"]) ?? 0, num(c["green"]) ?? 0, num(c["blue"]) ?? 0, num(c["alpha"]) ?? 1]
      let gc = [t.color.red, t.color.green, t.color.blue, t.color.alpha]
      if zip(wc, gc).contains(where: { abs($0 - $1) > 1e-6 }) { return "\(show(t.string)) colour wanted \(wc), got \(gc)" }
      return nil
    }
  }

  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let half = c["half"] as? String ?? "dark"
    guard let T = PaneTokens(tokens[half]) else {
      fail(file, name, "the fixture has no tokens for \(half)"); continue
    }
    let paint: PanePaint
    if let path = c["path"] as? String {
      // What the thumbnail chain answered, the picture's own size standing in for its file, and a
      // late answer being the preview the stage draws once previewLanded answers.
      let pic = c["picture"] as? [String: Any]
      var picture: PictureState? = nil
      var image: PaneImage? = nil
      if let pic {
        if pic["rendering"] as? Bool == true {
          picture = .rendering
        } else if let w = num(pic["w"]), let h = num(pic["h"]) {
          picture = .ready(path)
          image = PaneImage(path: path, w: w, h: h)
        }
      }
      let isDir = c["isDir"] as? Bool ?? false
      let seen = peek(c["seen"])
      if pic != nil, PreviewDescriber.thumbSpec(path: path, isDir: isDir, peek: seen) == nil {
        fail(file, name, "the plugin's thumbnail chain does not cover this type")
      }
      let preview = PreviewDescriber.describe(path: path, isDir: isDir, peek: seen,
        limits: limits, now: now, home: home, picture: picture)
      if preview.pending != (picture == .rendering) { fail(file, name, "the preview's pending is \(preview.pending)") }
      paint = PanePainter.paint(preview, frame: frame, tokens: T, measure: measure, image: image)
    } else {
      paint = PanePainter.empty(emptyText, frame: frame, tokens: T, measure: measure)
    }
    let expect = c["expect"] as? [String: Any] ?? [:]
    let want = expect["elements"] as? [[String: Any]] ?? []
    var problems: [String] = []
    if let h = num(expect["height"]), abs(h - paint.height) > 0.5 { problems.append("height wanted \(h), got \(paint.height)") }
    if want.count != paint.items.count { problems.append("wanted \(want.count) elements, got \(paint.items.count)") }
    for (i, (w, g)) in zip(want, paint.items).enumerated() {
      if let why = differs(w, g) { problems.append("element \(i + 1), \(why)") }
    }
    if problems.isEmpty { passed += 1 } else { fail(file, name, problems.prefix(4).joined(separator: "; ")) }
  }
}

// stage.prefix, the field of a level a typed word reached, step 3.3e, through Stage.strip.
func runPrefix(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let expect = c["expect"] as? [String: Any] ?? [:]
    let got = Stage.strip(c["field"] as? String ?? "", prefix: c["prefix"] as? String ?? "")
    if expect["leave"] as? Bool == true {
      if let got { fail(file, name, "wanted leave, got the query \(show(got))") } else { passed += 1 }
    } else if got != expect["query"] as? String {
      fail(file, name, "query wanted \(show(expect["query"])), got \(show(got))")
    } else {
      passed += 1
    }
  }
}

// windows.plan, where a window action puts the focused window, OlmApps' WindowPlan against what
// plugins/windowmanager/plan.lua answered when test/windowplan-record.lua recorded it, every number
// within a millionth.
func windowRect(_ any: Any?) -> WindowRect? { WindowRect(json: any) }

func windowInput(_ o: [String: Any]) -> WindowInput { WindowInput(json: o) }

func runWindowPlan(_ file: String, _ doc: [String: Any]) {
  func near(_ a: WindowRect, _ b: WindowRect) -> Bool {
    abs(a.x - b.x) < 1e-6 && abs(a.y - b.y) < 1e-6 && abs(a.w - b.w) < 1e-6 && abs(a.h - b.h) < 1e-6
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let got = WindowPlan.plan(c["action"] as? String ?? "", windowInput(c["input"] as? [String: Any] ?? [:]))
    guard let want = c["expect"] as? [String: Any] else {
      if let got { fail(file, name, "wanted nothing, got \(got)") } else { passed += 1 }
      continue
    }
    guard let got else { fail(file, name, "wanted \(show(want)), got nothing"); continue }
    var problems: [String] = []
    if let f = windowRect(want["frame"]), !near(f, got.frame) { problems.append("frame wanted \(f), got \(got.frame)") }
    if want["screen"] as? String != got.screen { problems.append("screen wanted \(show(want["screen"])), got \(String(describing: got.screen))") }
    if (want["verify"] as? Bool ?? false) != got.verify { problems.append("verify wanted \(show(want["verify"])), got \(got.verify)") }
    let r = want["remember"] as? [String: Any]
    let remembered: Bool
    switch (windowRect(r?["frame"]), got.remember) {
    case (nil, nil): remembered = true
    case (let f?, let g?): remembered = r?["screen"] as? String == g.screen && near(f, g.frame)
    default: remembered = false
    }
    if !remembered { problems.append("remember wanted \(show(r)), got \(String(describing: got.remember))") }
    if problems.isEmpty { passed += 1 } else { fail(file, name, problems.joined(separator: "; ")) }
  }
}

// keepawake.rows, the keep awake row for a field and a session, KeepAwakeGrammar against what
// plugins/caffeinate/rows.lua answered when test/keepawake-record.lua recorded it, in UTC.
func runKeepAwake(_ file: String, _ doc: [String: Any]) {
  var utc = Calendar(identifier: .gregorian)
  utc.timeZone = TimeZone(identifier: "UTC")!
  let now = (doc["now"] as? NSNumber)?.intValue ?? 0
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let s = c["status"] as? [String: Any] ?? [:]
    let status = KeepAwakeGrammar.Status(active: s["active"] as? Bool ?? false, expiry: (s["expiry"] as? NSNumber)?.intValue)
    let got = KeepAwakeGrammar.line(query: c["query"] as? String ?? "", status: status, now: now, calendar: utc)
    let want = c["expect"] as? [String: Any] ?? [:]
    let choice = want["choice"] as? [String: Any] ?? [:]
    let wantChoice: KeepAwakeGrammar.Choice?
    switch choice["id"] as? String {
    case "indefinite": wantChoice = .indefinite
    case "off": wantChoice = .off
    case "until": wantChoice = .until((choice["ts"] as? NSNumber)?.intValue ?? -1)
    case "for": wantChoice = .span((choice["secs"] as? NSNumber)?.intValue ?? -1)
    default: wantChoice = nil
    }
    var problems: [String] = []
    if got.title != want["title"] as? String { problems.append("title wanted \(show(want["title"])), got \(show(got.title))") }
    if got.subtitle != want["subtitle"] as? String {
      problems.append("subtitle wanted \(show(want["subtitle"])), got \(show(got.subtitle))")
    }
    if got.icon != want["icon"] as? String { problems.append("icon wanted \(show(want["icon"])), got \(got.icon)") }
    if got.choice != wantChoice { problems.append("choice wanted \(String(describing: wantChoice)), got \(String(describing: got.choice))") }
    if problems.isEmpty { passed += 1 } else { fail(file, name, problems.joined(separator: "; ")) }
  }
}

// menusearch.rows, Menu Search's rows, keys, the order runs give and bundle file names, MenuModel
// against what plugins/menusearch/rows.lua and lib/recency.lua answered when test/menusearch-record.lua
// recorded them, the shortcut spelled from the lib/kbd.lua vocabulary written beside the cases.
// config.toml, the TOML subset of Olm's config, each text read by OlmConfig to the canonical form
// lib/toml.lua recorded, or refused on the same line, docs/DESIGN-APP-CONFIG.md.
func runConfigToml(_ file: String, _ doc: [String: Any]) {
  for c in (doc["cases"] as? [Any] ?? []).compactMap({ $0 as? [String: Any] }) {
    let name = c["name"] as? String ?? "?"
    let want = c["expect"] as? [String: Any] ?? [:]
    let text = c["text"] as? String ?? ""
    do {
      let table = try TOML.parse(text, label: "case")
      if let line = (want["refusedOnLine"] as? NSNumber)?.intValue {
        fail(file, name, "read where it should be refused on line \(line)")
        continue
      }
      let got = TOML.canonical(table)
      if got == want["canonical"] as? String { passed += 1 } else {
        fail(file, name, "wanted\n\(want["canonical"] as? String ?? "?")\ngot\n\(got)")
      }
    } catch let e as TOMLError {
      if let line = (want["refusedOnLine"] as? NSNumber)?.intValue {
        if e.line == line { passed += 1 } else { fail(file, name, "refused on line \(e.line) where it should be line \(line), \(e)") }
      } else {
        fail(file, name, "refused, \(e)")
      }
    } catch {
      fail(file, name, "refused, \(error)")
    }
  }
}

// config.filesearch, file search's settings read from filesearch.toml through OlmConfig equal to
// those read from the share Hammerspoon writes of it, and a file refused or missing read as the
// share, step 8.2. Each case runs in folders of its own, so nothing on this machine is read.
func runConfigFilesearch(_ file: String, _ doc: [String: Any]) {
  let fm = FileManager.default
  for (i, raw) in ((doc["cases"] as? [[String: Any]]) ?? []).enumerated() {
    let name = raw["name"] as? String ?? "case \(i + 1)"
    let base = fm.temporaryDirectory.appendingPathComponent("olm-fixtures-config-\(getpid())-\(i)")
    let config = base.appendingPathComponent("config"), run = base.appendingPathComponent("run")
    let empty = base.appendingPathComponent("empty")
    defer { try? fm.removeItem(at: base) }
    for dir in [config, run, empty] { try? fm.createDirectory(at: dir, withIntermediateDirectories: true) }
    let share = raw["share"] as? [String: Any] ?? [:]
    if let text = raw["toml"] as? String {
      try? Data(text.utf8).write(to: config.appendingPathComponent("filesearch.toml"))
    }
    // The share sits in run only for a case expecting it, so a toml case proves the file was read.
    let expectShare = (raw["expect"] as? String) == "share"
    if expectShare, let data = try? JSONSerialization.data(withJSONObject: share) {
      try? data.write(to: run.appendingPathComponent("filesearch.json"))
    }
    let got = FileSearchSettings.read(from: expectShare ? run : empty, config: config)
    let want = FileSearchSettings.read(doc: share, run: empty)
    if got == want && got != FileSearchSettings.read(doc: [:], run: empty) {
      passed += 1
    } else {
      fail(file, name, got == want ? "read only the defaults" : "read \(got), the share gives \(want)")
    }
  }
}

func runMenuSearch(_ file: String, _ doc: [String: Any]) {
  guard let vdata = try? JSONSerialization.data(withJSONObject: doc["vocabulary"] ?? [:]),
    let vocabulary = KeyVocabulary.parse(vdata) else { fail(file, "vocabulary", "not readable"); return }
  let cases = (doc["cases"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
  let rowCases = cases.filter { $0["kind"] as? String == "row" }
  let items = rowCases.map { c -> MenuItem in
    let char = c["char"] as? String ?? ""
    return MenuItem(path: c["path"] as? [String] ?? [], shortcut: vocabulary.spell(char.isEmpty ? nil : char,
      mods: c["mods"] as? [String] ?? []))
  }
  let keyed = MenuModel.keyed(items)
  for (i, c) in rowCases.enumerated() {
    let want = c["expect"] as? [String: Any] ?? [:]
    let row = MenuModel.row(keyed[i], bundle: nil)
    var problems: [String] = []
    if keyed[i].key != want["key"] as? String { problems.append("key wanted \(show(want["key"])), got \(show(keyed[i].key))") }
    if row.title != want["title"] as? String { problems.append("title wanted \(show(want["title"])), got \(show(row.title))") }
    if row.subtitle != want["subtitle"] as? String { problems.append("subtitle wanted \(show(want["subtitle"])), got \(show(row.subtitle))") }
    if row.filterText != want["filterText"] as? String { problems.append("filterText wanted \(show(want["filterText"])), got \(show(row.filterText))") }
    let keywords = row.keywords.joined(separator: " \u{25B8} ")
    if keywords != want["keywords"] as? String { problems.append("keywords wanted \(show(want["keywords"])), got \(show(keywords))") }
    let name = (c["path"] as? [String] ?? []).joined(separator: " > ")
    if problems.isEmpty { passed += 1 } else { fail(file, "row " + name, problems.joined(separator: "; ")) }
  }
  for c in cases where c["kind"] as? String == "order" {
    let want = c["expect"] as? [String: Any] ?? [:]
    let limit = (c["limit"] as? NSNumber)?.intValue ?? 0
    var recent: [String] = []
    for key in c["touches"] as? [String] ?? [] { recent = MenuModel.touched(recent, key, limit: limit > 0 ? limit : Int.max) }
    let order = MenuModel.ordered(keyed, recent: recent).map(\.key)
    var problems: [String] = []
    if order != want["order"] as? [String] { problems.append("order wanted \(show(want["order"])), got \(show(order))") }
    if recent != want["recent"] as? [String] { problems.append("recent wanted \(show(want["recent"])), got \(show(recent))") }
    let name = c["name"] as? String ?? "?"
    if problems.isEmpty { passed += 1 } else { fail(file, "order " + name, problems.joined(separator: "; ")) }
  }
  for c in cases where c["kind"] as? String == "file" {
    let want = c["expect"] as? [String: Any] ?? [:]
    let bundle = c["bundle"] as? String ?? ""
    let name = MenuModel.fileName(bundle)
    var problems: [String] = []
    if name != want["name"] as? String { problems.append("name wanted \(show(want["name"])), got \(show(name))") }
    let back = MenuModel.bundle(fromFileName: name)
    if back != want["back"] as? String { problems.append("back wanted \(show(want["back"])), got \(show(back))") }
    if problems.isEmpty { passed += 1 } else { fail(file, "file " + bundle, problems.joined(separator: "; ")) }
  }
}

// arithmetic.rows, the calculator's row, recorded from plugins/arithmetic by test/typedrows-record.lua.
func runArithmetic(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let got = Arithmetic.answer(c["query"] as? String ?? "")
    let want = c["expect"] as? String
    if got == want { passed += 1 } else { fail(file, name, "wanted \(show(want)), got \(show(got))") }
  }
}

// launcher.typedgate, whether the launcher asks Hammerspoon for the typed rows: every query a source
// other than the calculator answers is asked, and plain words nothing answers are not.
func runTypedGate(_ file: String, _ doc: [String: Any]) {
  let gate = TypedGate(scopeWords: Set(doc["words"] as? [String] ?? []), sources: Set(doc["sources"] as? [String] ?? []))
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let asks = gate.asks(c["query"] as? String ?? "")
    if c["answers"] as? Bool == true, !asks {
      fail(file, name, "a source answers it and the gate does not ask")
    } else if c["quiet"] as? Bool == true, asks {
      fail(file, name, "nothing answers plain words and the gate asks")
    } else if let rest = c["rest"] as? String, TypedGate.word(c["query"] as? String ?? "")?.rest != rest {
      fail(file, name, "the scope's rest is \(show(rest)), the word split gives \(show(TypedGate.word(c["query"] as? String ?? "")?.rest))")
    } else {
      passed += 1
    }
  }
}

// convert.parts, whether a query is a conversion, recorded from plugins/convert by test/typedrows-record.lua.
func runConvertParts(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let got = Convert.parts(c["query"] as? String ?? "") != nil
    if got == (c["converts"] as? Bool ?? false) { passed += 1 } else { fail(file, name, "wanted \(!got), got \(got)") }
  }
}

// windowsize.rows, the window size row, recorded from plugins/windowsize by test/typedrows-record.lua.
func runWindowSize(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let screen = c["screen"] as? [String: Any] ?? [:]
    let w = (screen["w"] as? NSNumber)?.doubleValue ?? 0, h = (screen["h"] as? NSNumber)?.doubleValue ?? 0
    let got = WindowSize.answer(c["query"] as? String ?? "", screen: (w, h),
      smallest: (c["smallest"] as? NSNumber)?.doubleValue ?? 200, app: c["app"] as? String)
    let want = (c["expect"] as? [String: Any]).map { e in
      WindowSize.Answer(title: e["title"] as? String ?? "", subtitle: e["subtitle"] as? String ?? "",
        width: (e["width"] as? NSNumber)?.doubleValue ?? 0, height: (e["height"] as? NSNumber)?.doubleValue ?? 0)
    }
    if got == want { passed += 1 } else { fail(file, name, "wanted \(String(describing: want)), got \(String(describing: got))") }
  }
}

let runners: [String: (String, [String: Any]) -> Void] = [
  "windowsize.rows": runWindowSize,
  "convert.parts": runConvertParts,
  "arithmetic.rows": runArithmetic,
  "launcher.typedgate": runTypedGate,
  "keepawake.rows": runKeepAwake,
  "menusearch.rows": runMenuSearch,
  "config.toml": runConfigToml,
  "config.filesearch": runConfigFilesearch,
  "windows.plan": runWindowPlan,
  "stage.prefix": runPrefix,
  "filesearch.parse": runParse,
  "filesearch.narrows": runNarrows,
  "chooser.geometry": runGeometry,
  "chooser.pane": runPane,
  "rank.order": runOrder,
  "rank.corpus": runCorpus,
  "queryassoc": { runMemory($0, $1, launcher: false) },
  "launcher": { runMemory($0, $1, launcher: true) },
]

guard CommandLine.arguments.count == 2 else {
  print("usage: olm-fixtures DIR")
  exit(64)
}
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let files = (FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
  .compactMap { $0 as? URL } ?? [])
  .filter { $0.pathExtension == "json" }
  .sorted { $0.path < $1.path }
var skippedKinds = Set<String>()
for url in files {
  let file = String(url.path.dropFirst(root.path.count + 1))
  guard let data = try? Data(contentsOf: url),
    let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
    fail(file, "the file", "is not a JSON object"); continue
  }
  let kind = doc["kind"] as? String ?? "?"
  if let run = runners[kind] {
    run(file, doc)
  } else {
    skipped += ((doc["cases"] as? [Any])?.count ?? 0)
    skippedKinds.insert(kind)
  }
}
print("olm-fixtures, \(passed) passed, \(failures) failed, \(skipped) not ported yet (\(skippedKinds.sorted().joined(separator: ", ")))")
exit(failures == 0 ? 0 : 1)
