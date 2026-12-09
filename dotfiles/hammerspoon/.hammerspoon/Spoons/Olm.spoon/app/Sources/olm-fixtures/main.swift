// The Swift side of the shared fixtures, docs/PLAN-STANDALONE.md rule 4. It reads the same JSON
// files test/fixtures.lua reads and runs each kind the app has ported, so a part moves into the app
// only once its fixtures pass here too. A kind not ported yet is counted as skipped, never as
// passed. test/olmfixtures.sh builds and runs it.
//
//   olm-fixtures DIR    every fixture file under DIR, test/fixtures in the spoon
//
// theme-exempt, fixture colours the cases compare, brand tints and clipboard text, not a tool's look

import AppKit
import Foundation
import ImageIO
import CoreGraphics
import OlmApps
import OlmBridge
import OlmCore
import OlmKit
import OlmLook
import OlmSearch
import OlmSettingsModel
import FileSearchPlugin
import KeepAwakePlugin
import MenuSearchPlugin
import WorkspacesPlugin
import ClipboardPlugin
import EmojiPlugin
import InputSourcesPlugin
import TextCasePlugin
import DisplayProfilesPlugin
import VpnPlugin
import WifiPlugin
import AudioPlugin
import VolumePlugin
import DockPlugin
import CapturePlugin
import ColorPickerPlugin
import SpeedTestPlugin
import ProcessesPlugin
import ObsidianPlugin
import TmuxSessionsPlugin
import BrowserTabsPlugin
import SystemSettingsPlugin
import OlmLauncher
import OlmConfig
import OlmKeys
import OlmLookModel

var failures = 0, passed = 0, skipped = 0
var skippedKinds = Set<String>()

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
// type being absent. pinned, fromQuery and fallback count only when they are the boolean true.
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
    fallback: isBool(d["fallback"]) && (d["fallback"] as? Bool) == true,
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
// A leader's cheat sheet laid out by the app, step 8.6d3: every width the recording measured answered
// by the app's measurer, and each case's elements held to the Lua's, frames within half a point and
// every other number within a millionth.
func runSheetGrid(_ file: String, _ doc: [String: Any]) {
  func num(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }
  var off = 0
  for (key, raw) in (doc["measured"] as? [String: Any])?["sizes"] as? [String: Any] ?? [:] {
    let parts = key.split(separator: "|", maxSplits: 1)
    guard parts.count == 2, let size = Double(parts[1]) else { continue }
    for (str, w) in raw as? [String: Any] ?? [:] {
      let got = PaneMeasure.measure(str, font: String(parts[0]), size: size)
      if let w = num(w), abs(got - w) > 1e-9 {
        off += 1
        if off <= 5 { fail(file, "the measurer", "\(show(str)) in \(key) wanted \(w), got \(got)") }
      }
    }
  }
  if off == 0 { passed += 1 }

  let tokens = doc["tokens"] as? [String: Any] ?? [:]
  for c in doc["cases"] as? [[String: Any]] ?? [] {
    let name = c["name"] as? String ?? "?"
    var layout: [String: Double] = [:]
    for (k, v) in c["layout"] as? [String: Any] ?? [:] { if let n = num(v) { layout[k] = n } }
    let sections = (c["sections"] as? [[String: Any]] ?? []).map { s -> SheetGrid.Section in
      var own: [String: Double] = [:]
      for k in ["columns", "colWidth", "iconSize", "gap", "groupGap", "badgeWidth", "badgeHeight", "rowHeight", "titleHeight"] {
        if let n = num(s[k]) { own[k] = n }
      }
      let rows = (s["rows"] as? [[String: Any]] ?? []).map { r -> SheetGrid.Row in
        let keys = ((r["badge"] as? [String: Any])?["$chord"] as? [[String: Any]] ?? [])
        let glyphs = keys.compactMap { ($0["$key"] as? [String: Any])?["glyph"] as? String }
        return SheetGrid.Row(glyphs: glyphs, label: r["label"] as? String ?? "", icon: r["icon"] as? String)
      }
      return SheetGrid.Section(title: s["title"] as? String, alpha: num(s["alpha"]) ?? 1, titleAlpha: num(s["titleAlpha"]),
        layout: own, rows: rows)
    }
    guard let built = SheetGrid.build(sections, layout: layout, tokens: tokens[c["half"] as? String ?? "dark"],
      padding: num(c["padding"])) else { fail(file, name, "the tokens hold no type roles"); continue }
    let expect = c["expect"] as? [String: Any] ?? [:]
    var problems: [String] = []
    func same(_ want: Any?, _ got: Any?, _ at: String, frame: Bool) {
      guard problems.count < 5 else { return }
      if let w = num(want), let g = num(got) {
        if abs(w - g) > (frame ? 0.5 : 1e-6) { problems.append("\(at) wanted \(w), got \(g)") }
      } else if let w = want as? [String: Any], let g = got as? [String: Any] {
        for k in Set(w.keys).union(g.keys) { same(w[k], g[k], at + "." + k, frame: frame || k == "frame") }
      } else if let w = want as? String, let g = got as? String {
        if w != g { problems.append("\(at) wanted \(show(w)), got \(show(g))") }
      } else if let w = want as? Bool, let g = got as? Bool {
        if w != g { problems.append("\(at) wanted \(w), got \(g)") }
      } else if want != nil || got != nil {
        problems.append("\(at) wanted \(show(want)), got \(show(got))")
      }
    }
    same(expect["w"], built.w, "w", frame: true)
    same(expect["h"], built.h, "h", frame: true)
    let want = expect["elements"] as? [[String: Any]] ?? []
    if want.count != built.elements.count {
      problems.append("\(want.count) elements wanted, \(built.elements.count) drawn")
    }
    for (i, (w, g)) in zip(want, built.elements).enumerated() { same(w, g, "element \(i + 1)", frame: false) }
    if problems.isEmpty { passed += 1 } else { fail(file, name, problems.joined(separator: "; ")) }
  }
}

// The message, colour and report toasts laid out by the app, step 8.7, as the sheet grid is checked:
// every recorded width answered by the app's measurer, and each case's elements held to the Lua's,
// frames within half a point and every other number within a millionth.
func runToasts(_ file: String, _ doc: [String: Any]) {
  func num(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }
  var off = 0
  for (key, raw) in (doc["measured"] as? [String: Any])?["sizes"] as? [String: Any] ?? [:] {
    let parts = key.split(separator: "|", maxSplits: 1)
    guard parts.count == 2, let size = Double(parts[1]) else { continue }
    for (str, w) in raw as? [String: Any] ?? [:] {
      let got = PaneMeasure.measure(str, font: String(parts[0]), size: size)
      if let w = num(w), abs(got - w) > 1e-9 {
        off += 1
        if off <= 5 { fail(file, "the measurer", "\(show(str)) in \(key) wanted \(w), got \(got)") }
      }
    }
  }
  if off == 0 { passed += 1 }
  let tokens = doc["tokens"] as? [String: Any] ?? [:]
  for c in doc["cases"] as? [[String: Any]] ?? [] {
    let name = c["name"] as? String ?? "?"
    let k = c["case"] as? [String: Any] ?? [:]
    let toast: ToastLayout.Toast
    switch k["kind"] as? String {
    case "message": toast = .message(k["text"] as? String ?? "")
    case "color": toast = .color(k["hex"] as? String ?? "")
    default:
      let rows = (k["rows"] as? [[String: Any]] ?? []).map {
        ToastLayout.Row(bundle: $0["bundle"] as? String, label: $0["label"] as? String ?? "",
          detail: $0["detail"] as? String ?? "", dim: $0["dim"] as? Bool ?? false)
      }
      toast = .report(title: k["title"] as? String ?? "", rows: rows, secondsLeft: Int(num(k["secondsLeft"]) ?? 0))
    }
    guard let built = ToastLayout.build(toast, tokens: tokens[k["half"] as? String ?? "dark"]) else {
      fail(file, name, "the tokens hold no type roles"); continue
    }
    let expect = c["expect"] as? [String: Any] ?? [:]
    var problems: [String] = []
    func same(_ want: Any?, _ got: Any?, _ at: String, frame: Bool) {
      guard problems.count < 5 else { return }
      if let w = num(want), let g = num(got) {
        if abs(w - g) > (frame ? 0.5 : 1e-6) { problems.append("\(at) wanted \(w), got \(g)") }
      } else if let w = want as? [String: Any], let g = got as? [String: Any] {
        for k in Set(w.keys).union(g.keys) { same(w[k], g[k], at + "." + k, frame: frame || k == "frame") }
      } else if let w = want as? String, let g = got as? String {
        if w != g { problems.append("\(at) wanted \(show(w)), got \(show(g))") }
      } else if let w = want as? Bool, let g = got as? Bool {
        if w != g { problems.append("\(at) wanted \(w), got \(g)") }
      } else if want != nil || got != nil {
        problems.append("\(at) wanted \(show(want)), got \(show(got))")
      }
    }
    same(expect["w"], built.w, "w", frame: true)
    same(expect["h"], built.h, "h", frame: true)
    let want = expect["elements"] as? [[String: Any]] ?? []
    if want.count != built.elements.count { problems.append("\(want.count) elements wanted, \(built.elements.count) drawn") }
    for (i, (w, g)) in zip(want, built.elements).enumerated() { same(w, g, "element \(i + 1)", frame: false) }
    if problems.isEmpty { passed += 1 } else { fail(file, name, problems.joined(separator: "; ")) }
  }
}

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
    case .stroke, .symbol:
      // No recorded pane draws a graph or a symbol, the Lua's kinds of element have no such type.
      return "wanted \(show(want["type"])), got \(got)"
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

// The launcher's catalog built in the app, step 9.2b: each recorded load's inputs through
// CatalogBuild, every row as catalogShare answered it.
func runCatalog(_ file: String, _ doc: [String: Any]) {
  func chord(_ v: Any?) -> CatalogBuild.Chord? {
    guard let c = v as? [String: Any], let key = c["key"] as? String else { return nil }
    return CatalogBuild.Chord(leader: c["leader"] as? String, key: key, mods: c["mods"] as? [String] ?? [])
  }
  for c in (doc["cases"] as? [Any] ?? []).compactMap({ $0 as? [String: Any] }) {
    let name = c["name"] as? String ?? "?"
    let listing = (c["listing"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    let input = CatalogBuild.Inputs(listing: listing,
      suppliers: (c["suppliers"] as? [Any] ?? []).map { ($0 as? [Any] ?? []).compactMap { $0 as? [String: Any] } },
      special: (c["special"] as? [Any] ?? []).compactMap { $0 as? [String: Any] },
      order: (c["order"] as? NSNumber)?.doubleValue)
    let byName = Dictionary(listing.compactMap { e in (e["name"] as? String).map { ($0, e) } }, uniquingKeysWith: { a, _ in a })
    let built = CatalogBuild.build(input, toolChord: { chord(byName[$0]?["chord"]) }, rowChord: { chord($0["chord"]) },
      hint: { n in byName[n]?["hint"] as? String
        ?? input.special.first { $0["name"] as? String == n }?["hint"] as? String ?? "" })
    // The app's own declarations, written out of this recording, must still be it, step 9.2b2.
    func strip(_ list: [[String: Any]], _ drop: Set<String>) -> [JSON] {
      list.map { OlmBridge.JSON($0.filter { !drop.contains($0.key) }) }
    }
    let declared = (strip(CatalogDeclarations.listing, ["aliases"]), CatalogDeclarations.suppliers.map { strip($0, []) },
      strip(CatalogDeclarations.special, ["aliases"]), CatalogDeclarations.order)
    let recorded = (strip(listing, ["chord", "hint"]), input.suppliers.map { strip($0, ["chord"]) },
      strip(input.special, ["hint"]), input.order ?? 0)
    if declared.0 == recorded.0 && declared.1 == recorded.1 && declared.2 == recorded.2 && declared.3 == recorded.3 {
      passed += 1
    } else {
      fail(file, name, "CatalogDeclarations differs from this recording, write it out again")
    }
    // The app's own scopes, written out of this recording, and the gate the app builds from them over
    // the tools the recording served, must still be the recording's, step 9.2c1.
    if let recordedScopes = c["scopes"] as? [Any] {
      let want = recordedScopes.compactMap { $0 as? [String: Any] }.map {
        CatalogScopes.Scope(name: $0["name"] as? String ?? "", aliases: $0["aliases"] as? [String] ?? [], handsTo: $0["handsTo"] as? String,
          title: $0["title"] as? String ?? "", icon: $0["icon"] as? String, iconOwner: $0["iconOwner"] as? String)
      }
      if want == CatalogScopes.declared { passed += 1 } else { fail(file, name, "CatalogScopes differs from this recording, write it out again") }
      if let typed = CatalogShare.gate(OlmBridge.JSON(c["typed"])) {
        // As the recording spells the served tools and as the app's switches hold them, lowercased.
        let spelled = c["serves"] as? [String] ?? []
        for serves in [spelled, spelled.map { $0.lowercased() }] {
          let diff = TypedGate.differences(own: TypedGate.own(aliases: [:], serves: Set(serves)), shared: typed)
          if diff.isEmpty { passed += 1 } else { fail(file, name, "the app's typed gate: " + diff.joined(separator: "; ")) }
        }
      }
    }
    // The alias directory's rows as the app lists them, step 9.2c3, and each one's word.
    if let recorded = c["directory"] as? [Any] {
      let live = AliasDirectory.live(aliases: [:])
      let got = AliasDirectory.entries(live).map { [$0.title, $0.subtitle, $0.icon ?? "-", $0.iconOwner, $0.item].joined(separator: "|") }
      let want = recorded.compactMap { $0 as? [String: Any] }.map {
        [$0["title"] as? String ?? "", $0["subTitle"] as? String ?? "", $0["icon"] as? String ?? "-",
          $0["iconOwner"] as? String ?? "", $0["item"] as? String ?? ""].joined(separator: "|")
      }
      if got == want { passed += 1 } else { fail(file, name, "the alias directory\n        answered \(got)\n        wanted   \(want)") }
      if AliasDirectory.queryFor("browserTabs", in: live) == "t " && AliasDirectory.queryFor(AliasDirectory.name, in: live) == "? "
        && AliasDirectory.scope(of: "TABS", in: live) == "browserTabs" { passed += 1 } else {
        fail(file, name, "the words that enter a scope")
      }
    }
    // The app's own icon table, written out of this recording's manifests, must still be it, step 9.2b3c.
    if let recordedIcons = c["icons"] as? [String: Any] {
      var want: [String: [String: CatalogIcons.Spec]] = [:]
      for (owner, table) in recordedIcons {
        for (key, spec) in table as? [String: Any] ?? [:] {
          let s = spec as? [String: Any] ?? [:]
          want[owner, default: [:]][key] = CatalogIcons.Spec(sf: s["sf"] as? String, emoji: s["emoji"] as? String)
        }
      }
      if want == CatalogIcons.declared { passed += 1 } else {
        let owners = Set(want.keys).union(CatalogIcons.declared.keys).filter { want[$0] != CatalogIcons.declared[$0] }.sorted()
        fail(file, name, "CatalogIcons differs from this recording for \(owners.joined(separator: ", ")), write it out again")
      }
    }
    let want = (c["rows"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    if built.count != want.count { fail(file, name, "\(built.count) rows, recorded \(want.count)"); continue }
    for (i, (b, w)) in zip(built, want).enumerated() {
      var why: [String] = []
      let wl = w["live"] as? [String: Any]
      if b.title != w["title"] as? String ?? "" { why.append("title \(b.title)") }
      if wl == nil, b.subtitle != w["subtitle"] as? String ?? "" { why.append("subtitle \(b.subtitle), recorded \(w["subtitle"] ?? "")") }
      if b.keywords != CatalogBuild.keywordList(w["keywords"]) { why.append("keywords \(b.keywords)") }
      if b.word != w["word"] as? String { why.append("word") }
      if b.key != w["key"] as? String { why.append("key \(b.key ?? "nil")") }
      if b.when != w["when"] as? String { why.append("when") }
      if b.icon != OlmBridge.JSON(w["icon"]) { why.append("icon \(b.icon)") }
      if b.item != OlmBridge.JSON(w["item"]) { why.append("item \(b.item)") }
      if (b.live == nil) != (wl == nil) || (b.live.map { $0.prefix + "|" + $0.hint } != wl.map { "\($0["prefix"] ?? "")|\($0["hint"] ?? "")" }) { why.append("live") }
      if why.isEmpty { passed += 1 } else { fail(file, "\(name) row \(i + 1) \(b.title)", why.joined(separator: "; ")) }
    }
  }
}

// The launcher's query memory kept in the app, step 9.2b3a: lib/queryassoc.lua's recorded run of
// picks through QueryAssoc, every query's order after each pick and the queries held at the end.
func runMemory(_ file: String, _ doc: [String: Any]) {
  for (ci, c) in (doc["cases"] as? [Any] ?? []).compactMap({ $0 as? [String: Any] }).enumerated() {
    let p = c["policy"] as? [String: Any] ?? [:]
    func num(_ k: String) -> Double? { (p[k] as? NSNumber)?.doubleValue }
    var policy = QueryAssoc.Policy(decay: num("decay") ?? 0.8, margin: num("margin") ?? 0.6)
    if let v = num("floor") { policy.floor = v }
    if let v = num("maxQueries") { policy.maxQueries = Int(v) }
    if let v = num("maxPrefix") { policy.maxPrefix = Int(v) }
    if let v = num("minPrefix") { policy.minPrefix = Int(v) }
    var assoc = QueryAssoc(policy: policy)
    let steps = (c["steps"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    var probes = Set<String>()
    for s in steps { for k in (s["orders"] as? [String: Any] ?? [:]).keys { probes.insert(k) } }
    for (i, s) in steps.enumerated() {
      let note = s["note"] as? [String] ?? []
      guard note.count == 2 else { fail(file, "case \(ci + 1) step \(i + 1)", "no note"); continue }
      assoc.note(note[0], note[1])
      let want = s["orders"] as? [String: [String]] ?? [:]
      var why: [String] = []
      for probe in probes.sorted() {
        let got = assoc.orderFor(probe), w = want[probe] ?? []
        if got != w { why.append("\(probe): \(got), recorded \(w)") }
      }
      if why.isEmpty { passed += 1 } else { fail(file, "case \(ci + 1) step \(i + 1) \(note)", why.joined(separator: "; ")) }
    }
    let queries = c["queries"] as? [String] ?? []
    if assoc.queries() == queries { passed += 1 } else {
      fail(file, "case \(ci + 1) queries", "\(assoc.queries().count) held, recorded \(queries.count)")
    }
  }
}

func runMenuSearch(_ file: String, _ doc: [String: Any]) {
  guard let vdata = try? JSONSerialization.data(withJSONObject: doc["vocabulary"] ?? [:]),
    let vocabulary = KeyVocabulary.parse(vdata) else { fail(file, "vocabulary", "not readable"); return }
  // The app spells from its own, step 9.2a, so it must be the very vocabulary lib/kbd.lua recorded.
  if KeyVocabulary.own == vocabulary { passed += 1 } else { fail(file, "vocabulary", "the app's own, from Kbd, differs from lib/kbd.lua's") }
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

// workspaces.model, Workspaces' pure half, WSModel against what plugins/workspaces/model.lua
// answered when test/workspaces-record.lua recorded it, docs/DESIGN-APP-WORKSPACES.md. Each answer is
// written the way the Lua table reads, so one comparison holds them all, an empty list and an empty
// table alike as Lua writes both as [].
func wsRect(_ v: Any?) -> WSRect {
  let d = v as? [String: Any] ?? [:]
  func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
  return WSRect(x: n("x"), y: n("y"), w: n("w"), h: n("h"))
}
func wsRectAny(_ r: WSRect) -> [String: Any] { ["x": r.x, "y": r.y, "w": r.w, "h": r.h] }
func wsScreens(_ v: Any?) -> [WSScreen] {
  (v as? [Any] ?? []).compactMap { $0 as? [String: Any] }.map { s in
    WSScreen(id: (s["id"] as? NSNumber)?.intValue ?? 0, uuid: s["uuid"] as? String, name: s["name"] as? String,
      frame: WSRect(x: (s["x"] as? NSNumber)?.doubleValue ?? 0, y: (s["y"] as? NSNumber)?.doubleValue ?? 0,
        w: (s["w"] as? NSNumber)?.doubleValue ?? 0, h: (s["h"] as? NSNumber)?.doubleValue ?? 0))
  }
}
func wsItem(_ i: WSItem) -> [String: Any] {
  switch i {
  case .back: return ["nav": "back"]
  case .noop: return ["noop": true]
  case .new: return ["nav": "new"]
  case .layout(let id): return ["nav": "layout", "id": id]
  case .create(let name): return ["act": "create", "name": name]
  case .app(let bundle, let name, let excluded):
    var d: [String: Any] = ["nav": "app", "excluded": excluded]
    d["bundle"] = bundle
    d["name"] = name
    return d
  case .include: return ["act": "include"]
  case .exclude: return ["act": "exclude"]
  case .saveRename(let name): return ["act": "saveRename", "newName": name]
  case .apply(let id): return ["id": id]
  }
}
func wsRowAny(_ r: WSRow) -> [String: Any] {
  var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon ?? "app", "item": wsItem(r.item),
    "enabled": r.enabled, "filterText": r.title]
  if r.pinned { d["pinned"] = true }
  if r.fallback { d["fallback"] = true }
  return d
}
func wsSummaryAny(_ s: WSSummary) -> [String: Any] {
  var d: [String: Any] = ["id": s.id, "name": s.name, "topology": s.topology, "apps": s.apps, "excluded": s.excluded,
    "available": s.available]
  d["taken"] = s.taken
  d["reason"] = s.reason
  return d
}
func wsSummary(_ v: Any?) -> [WSSummary] {
  (v as? [Any] ?? []).compactMap { $0 as? [String: Any] }.map { d in
    WSSummary(id: d["id"] as? String ?? "", name: d["name"] as? String ?? "", taken: d["taken"] as? String,
      topology: d["topology"] as? String ?? "", apps: (d["apps"] as? NSNumber)?.intValue ?? 0,
      excluded: (d["excluded"] as? NSNumber)?.intValue ?? 0, available: d["available"] as? Bool ?? false, reason: d["reason"] as? String)
  }
}
func wsApps(_ v: Any?) -> [WSAppSummary] {
  (v as? [Any] ?? []).compactMap { $0 as? [String: Any] }.map { d in
    WSAppSummary(bundle: d["bundle"] as? String, name: d["name"] as? String, excluded: d["excluded"] as? Bool ?? false,
      windows: (d["windows"] as? NSNumber)?.intValue ?? 0, displays: d["displays"] as? String ?? "")
  }
}
func wsAppSummaryAny(_ a: WSAppSummary) -> [String: Any] {
  var d: [String: Any] = ["excluded": a.excluded, "windows": a.windows, "displays": a.displays]
  d["bundle"] = a.bundle
  d["name"] = a.name
  return d
}
// Lua writes an empty table as [], so an empty object and an empty list read alike, and numbers
// are near rather than equal, as test/fixtures.lua's near.
func wsSame(_ a: Any?, _ b: Any?) -> Bool {
  let a = (a is NSNull) ? nil : a, b = (b is NSNull) ? nil : b
  switch (a, b) {
  case (nil, nil): return true
  case (nil, _), (_, nil): return false
  case let (x as [String: Any], y as [Any]) where x.isEmpty && y.isEmpty: return true
  case let (x as [Any], y as [String: Any]) where x.isEmpty && y.isEmpty: return true
  case let (x as [Any], y as [Any]): return x.count == y.count && zip(x, y).allSatisfy { wsSame($0, $1) }
  case let (x as [String: Any], y as [String: Any]):
    return Set(x.keys).union(y.keys).allSatisfy { wsSame(x[$0], y[$0]) }
  case let (x as NSNumber, y as NSNumber):
    let xb = CFGetTypeID(x) == CFBooleanGetTypeID(), yb = CFGetTypeID(y) == CFBooleanGetTypeID()
    if xb || yb { return xb == yb && x.boolValue == y.boolValue }
    return abs(x.doubleValue - y.doubleValue) < 1e-6
  case let (x as Bool, y as NSNumber): return CFGetTypeID(y) == CFBooleanGetTypeID() && x == y.boolValue
  case let (x as NSNumber, y as Bool): return CFGetTypeID(x) == CFBooleanGetTypeID() && x.boolValue == y
  case let (x as Int, y as NSNumber): return abs(Double(x) - y.doubleValue) < 1e-6
  case let (x as Double, y as NSNumber): return abs(x - y.doubleValue) < 1e-6
  case let (x as String, y as String): return x == y
  case let (x as NSObject, y as NSObject): return x.isEqual(y)
  default: return false
  }
}
// The look Olm.app draws with, step 8.5a, test/fixtures/look/look.json. Each case's measurements are
// answered from what the recorder asked the fonts, and a question the case never recorded fails.
func runLook(_ file: String, _ doc: [String: Any]) {
  // The first place two documents part, for the message.
  func firstDifference(_ a: Any?, _ b: Any?, _ path: String) -> String? {
    if let x = a as? [String: Any], let y = b as? [String: Any] {
      for k in Set(x.keys).union(y.keys).sorted() {
        if let d = firstDifference(x[k], y[k], path + "." + k) { return d }
      }
      return nil
    }
    if let x = a as? [Any], let y = b as? [Any], x.count == y.count {
      for (i, (p, q)) in zip(x, y).enumerated() {
        if let d = firstDifference(p, q, path + "[\(i)]") { return d }
      }
      return nil
    }
    return wsSame(a, b) ? nil : "\(path) answered \(show(a)) wanted \(show(b))"
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let i = c["input"] as? [String: Any] ?? [:]
    var inputs = LookModel.Inputs()
    inputs.surface = i["surface"] as? [String: Any] ?? [:]
    inputs.spacing = i["spacing"] as? [String: Any] ?? [:]
    inputs.motion = i["motion"] as? [String: Any] ?? [:]
    inputs.typography = i["typography"] as? String
    inputs.palette = i["palette"] as? String
    // Every case that moves no colour was recorded with the glass palette, which the app carries.
    if name == "the shipped values", inputs.palette != LookModel.glassPalette {
      fail(file, name, "the app's glass palette is not the one the look was recorded with, glass.toml changed")
    }
    inputs.saved = i["saved"] as? [String: Any] ?? [:]
    inputs.accent = i["accent"] as? String
    var answers: [String: Any] = [:]
    for case let m as [String: Any] in (c["measures"] as? [Any]) ?? [] {
      let key = "\(m["op"] ?? "")|\(m["str"] ?? "")|\(m["font"] ?? "")|\((m["size"] as? NSNumber)?.doubleValue ?? 0)"
      answers[key] = m["answer"]
    }
    var unasked: [String] = []
    let measure = LookModel.Measure(metrics: { font, size in
      let a = answers["metrics||\(font)|\(size)"] as? [String: Any]
      if a == nil { unasked.append("metrics \(font) \(size)") }
      return ((a?["ascender"] as? NSNumber)?.doubleValue ?? 0, (a?["descender"] as? NSNumber)?.doubleValue ?? 0,
        (a?["capHeight"] as? NSNumber)?.doubleValue ?? 0)
    }, exact: { str, font, size in
      let a = answers["exact|\(str)|\(font)|\(size)"] as? NSNumber
      if a == nil { unasked.append("exact \(str) \(font) \(size)") }
      return a?.doubleValue ?? 0
    })
    let built = LookModel.document(inputs, measure: measure)
    let got = (try? JSONSerialization.data(withJSONObject: built)).flatMap { try? JSONSerialization.jsonObject(with: $0) }
    let want = (c["expect"] as? [String: Any])?["value"]
    if !unasked.isEmpty {
      fail(file, name, "asked the fonts what the recording never did, \(unasked.prefix(3))")
    } else if let d = firstDifference(got, want, "look") {
      fail(file, name, d)
    } else {
      passed += 1
    }
  }
}
func runWorkspaces(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    func num(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? 0 }
    func attached(_ v: Any?) -> (Bool, Int) {
      let d = v as? [String: Any] ?? [:]
      return (d["internal"] as? Bool ?? false, num(d["externals"]))
    }
    var got: Any?
    switch kind {
    case "roles":
      let r = WSModel.roles(wsScreens(c["screens"]))
      got = ["internal": r.builtIn, "externals": r.externals, "byRole": r.byRole] as [String: Any]
    case "topology":
      let (i, e) = attached(c["topology"])
      got = WSModel.topologyLabel(builtIn: i, externals: e)
    case "role": got = WSModel.roleLabel(c["role"] as? String)
    case "availability":
      let (i, e) = attached(c["attached"])
      let a = WSModel.availability(WSValue(c["layout"]), builtIn: i, externals: e)
      var d: [String: Any] = ["available": a.available]
      d["reason"] = a.reason
      got = d
    case "unit": got = wsRectAny(WSModel.unitRect(wsRect(c["frame"]), in: wsRect(c["visible"])))
    case "place": got = wsRectAny(WSModel.fromUnit(wsRect(c["unit"]), in: wsRect(c["visible"])))
    case "landed": got = WSModel.landed(wsRect(c["after"]), wanted: wsRect(c["wanted"]), screens: wsScreens(c["screens"]))
    case "pair":
      got = WSModel.pair(recorded: c["recorded"] as? [String] ?? [], live: c["live"] as? [String] ?? []).map { [$0.0 + 1, $0.1 + 1] }
    case "status":
      let d = c["counts"] as? [String: Any] ?? [:]
      let counts = WSCounts(running: d["running"] as? Bool ?? false, live: num(d["live"]), placed: num(d["placed"]),
        recorded: num(d["recorded"]), missing: num(d["missing"]), refused: num(d["refused"]))
      let status = WSModel.status(counts)
      got = ["status": status, "detail": WSModel.statusDetail(status: status, placed: counts.placed, recorded: counts.recorded)]
    case "report":
      let rows = (c["rows"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }.map {
        WSApplied(bundle: $0["bundle"] as? String ?? "", name: $0["name"] as? String ?? "", status: $0["status"] as? String ?? "",
          placed: num($0["placed"]), recorded: num($0["recorded"]))
      }
      got = WSModel.report(name: c["layout"] as? String ?? "", rows).map { r in
        ["title": r.title, "rows": r.rows.map { ["bundle": $0.bundle, "label": $0.label, "detail": $0.detail, "dim": $0.dim] }] as [String: Any]
      }
    case "valid": got = WSModel.validFile(WSValue(c["read"]))
    case "recordable": got = WSModel.recordable(c["bundle"] as? String)
    case "store":
      var f = WSValue(c["file"])
      var answers: [Any] = []
      for case let s as [String: Any] in c["steps"] as? [Any] ?? [] {
        let id = s["id"] as? String ?? ""
        let a: WSModel.Answer
        switch s["op"] as? String {
        case "add": a = WSModel.add(&f, name: s["name"] as? String ?? "", snapshot: WSValue(s["snapshot"]), id: id, taken: s["taken"] as? String ?? "")
        case "update": a = WSModel.update(&f, id: id, snapshot: WSValue(s["snapshot"]), taken: s["taken"] as? String ?? "")
        case "setExcluded": a = WSModel.setExcluded(&f, id: id, bundle: s["bundle"] as? String ?? "", excluded: s["excluded"] as? Bool ?? false)
        case "rename": a = WSModel.rename(&f, id: id, name: s["name"] as? String ?? "")
        default: a = WSModel.remove(&f, id: id)
        }
        var d: [String: Any] = ["ok": a.ok]
        d["value"] = a.value
        d["message"] = a.message
        answers.append(d)
      }
      got = ["answers": answers, "file": f.any] as [String: Any]
    case "summaries":
      let (i, e) = attached(c["attached"])
      got = WSModel.summaries(WSValue(c["file"]), builtIn: i, externals: e).map(wsSummaryAny)
    case "apps": got = WSModel.apps(c["layout"].map { WSValue($0) }).map(wsAppSummaryAny)
    case "placeholder": got = WSModel.renamePlaceholder(c["layout"] as? String)
    case "rows":
      let names = Set(c["names"] as? [String] ?? [])
      let exists: (String) -> Bool = { names.contains($0) }
      let persists = c["persists"] as? Bool ?? false
      let rows: [WSRow]
      switch c["level"] as? String {
      case "top": rows = WSModel.topRows(persists: persists, here: c["here"] as? String ?? "", wsSummary(c["summaries"]),
                                          query: c["query"] as? String ?? "", exists: exists)
      case "scope": rows = WSModel.scopeRows(persists: persists, wsSummary(c["summaries"]))
      case "new": rows = WSModel.newRows(query: c["query"] as? String ?? "", exists: exists)
      case "rename": rows = WSModel.renameRows(current: c["current"] as? String ?? "", query: c["query"] as? String ?? "", exists: exists)
      case "apps": rows = WSModel.appsRows(wsApps(c["apps"]))
      default: rows = WSModel.appRows(name: c["app"] as? String ?? "", excluded: c["excluded"] as? Bool ?? false)
      }
      got = rows.map(wsRowAny)
    default:
      fail(file, name, "a case kind this runner does not know"); continue
    }
    if wsSame(got, c["expect"]) { passed += 1 } else { fail(file, name, "wanted \(show(c["expect"])), got \(show(got))") }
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


// MARK: Calls into lib/keymap.lua, step 8.3a

// A value in one comparable spelling, keys sorted, an empty table as Lua records it, [], and a whole
// number one way whether it came as an integer or a decimal.
func canon(_ v: Any?) -> String {
  switch KeymapReader.luaType(v) {
  case "nil": return "null"
  case "boolean": return (v as? Bool) == true ? "true" : "false"
  case "number":
    let d = (v as! NSNumber).doubleValue
    return d == d.rounded() && abs(d) < 1e15 ? String(Int64(d)) : String(d)
  case "string":
    let data = try! JSONSerialization.data(withJSONObject: [v!], options: [.fragmentsAllowed])
    return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
  default:
    if let a = v as? [Any] { return "[" + a.map(canon).joined(separator: ",") + "]" }
    let d = v as? [String: Any] ?? [:]
    if d.isEmpty { return "[]" }
    return "{" + d.keys.sorted().map { canon($0) + ":" + canon(d[$0]) }.joined(separator: ",") + "}"
  }
}

// A key and a chord as the recorder writes lib/kbd.lua's, under $key and $chord.
func recKey(_ v: Any?) -> Key? {
  guard let d = (v as? [String: Any])?["$key"] as? [String: Any] else { return nil }
  return Key(d["name"] as? String ?? "", d["glyph"] as? String ?? "", d["kind"] as? String ?? "", d["symbol"] as? String)
}
func recChord(_ v: Any?) -> Chord? {
  guard let a = (v as? [String: Any])?["$chord"] as? [Any] else { return nil }
  let keys = a.compactMap(recKey)
  return keys.isEmpty ? nil : Chord(keys)
}
func keyRec(_ k: Key) -> [String: Any] {
  var d: [String: Any] = ["name": k.name, "glyph": k.glyph, "kind": k.kind]
  d["symbol"] = k.symbol
  return ["$key": d]
}
// A value with every Key and Chord written back as the recorder writes them.
func kbdRec(_ v: Any?) -> Any? {
  if let k = v as? Key { return keyRec(k) }
  if let c = v as? Chord { return ["$chord": c.keys.map(keyRec)] }
  if let a = v as? [Chord] { return a.map { kbdRec($0) as Any } }
  if let d = v as? [String: Any] { return d.mapValues { kbdRec($0) as Any } }
  if let a = v as? [Any] { return a.map { kbdRec($0) as Any } }
  return v
}
// A recorded value with every $key and $chord read back as Key and Chord.
func recKbd(_ v: Any?) -> Any? {
  if let k = recKey(v) { return k }
  if let c = recChord(v) { return c }
  if let d = v as? [String: Any] { return d.mapValues { recKbd($0) as Any } }
  if let a = v as? [Any] {
    let m = a.map { recKbd($0) as Any }
    if !m.isEmpty, m.allSatisfy({ $0 is Chord }) { return m.map { $0 as! Chord } }
    return m
  }
  return v
}

// A function the recording saw called, answered from those calls by their arguments.
func recordedFn(_ spec: Any?) -> ((Any?) -> Any?)? {
  guard let fn = (spec as? [String: Any])?["$fn"] as? [String: Any] else { return nil }
  let calls = fn["calls"] as? [[String: Any]] ?? []
  return { arg in
    let want = canon(arg)
    for c in calls {
      let args = (c["args"] as? [String: Any])?["values"] as? [Any] ?? []
      if canon(args.first) == want { return ((c["returns"] as? [String: Any])?["values"] as? [Any])?.first }
    }
    return nil
  }
}

// A Lua table the recorder could not write as an object or a list, its pairs under $map, read back
// as a table keyed as Lua keyed it, so a number key stays a number.
func luaTables(_ v: Any?) -> Any? {
  if let d = v as? [String: Any] {
    if let pairs = d["$map"] as? [[Any]], d.count == 1 {
      var out: [AnyHashable: Any] = [:]
      for p in pairs where p.count == 2 {
        let key: AnyHashable = KeymapReader.luaType(p[0]) == "number" ? AnyHashable((p[0] as! NSNumber).intValue) : AnyHashable(p[0] as? String ?? "")
        out[key] = luaTables(p[1])
      }
      return out
    }
    return d.mapValues { luaTables($0) as Any }
  }
  if let a = v as? [Any] { return a.map { luaTables($0) as Any } }
  return v
}

// A function the recording saw called with several arguments, answered from those calls.
func recordedFnN(_ spec: Any?) -> (([Any?]) throws -> Any?)? {
  guard let fn = (spec as? [String: Any])?["$fn"] as? [String: Any] else { return nil }
  let calls = fn["calls"] as? [[String: Any]] ?? []
  func trimmed(_ a: [Any?]) -> String {
    var x = a.map { canon($0 is NSNull ? nil : $0) }
    while x.last == "null" { x.removeLast() }
    return x.joined(separator: ",")
  }
  return { args in
    let want = trimmed(args)
    for c in calls where trimmed((c["args"] as? [String: Any])?["values"] as? [Any] ?? []) == want {
      if let raised = c["raises"] as? String { throw KeymapBuild.Raised(raised) }
      return ((c["returns"] as? [String: Any])?["values"] as? [Any])?.first
    }
    return nil
  }
}

// Every recorded function in a value made the opaque value the recorder writes for one it answers.
func opaqueFns(_ v: Any?) -> Any? {
  if let d = v as? [String: Any] {
    if d["$fn"] != nil { return ["$fn": "opaque"] }
    return d.mapValues { opaqueFns($0) as Any }
  }
  if let d = v as? [AnyHashable: Any] { return d.mapValues { opaqueFns($0) as Any } }
  if let a = v as? [Any] { return a.map { opaqueFns($0) as Any } }
  return v
}

func keycodesOf(_ spec: Any?) -> KeymapReader.Keycodes? {
  guard let pairs = (spec as? [String: Any])?["$map"] as? [[Any]] else { return nil }
  return KeymapReader.Keycodes(pairs: pairs)
}

func chordLeadersOf(_ spec: Any?) -> [String: KeymapReader.ChordLeader] {
  var out: [String: KeymapReader.ChordLeader] = [:]
  for (k, v) in spec as? [String: Any] ?? [:] {
    if KeymapReader.isTrueValue(v) { out[k] = .held } else if let m = v as? [Any] { out[k] = .mods(m.compactMap { $0 as? String }) }
  }
  return out
}

// Every default key of the app's own plugins some recorded build answered, for the check after the
// last file that the Swift list holds nothing the Lua never ships.
var defaultsSeen = Set<String>()
var listedSeen = Set<String>()

func defaultKey(_ owner: String, _ action: String, _ key: String, _ role: String, _ description: String,
  _ repeats: Bool, _ when: String?) -> String {
  [owner, action, key, role, description, repeats ? "repeats" : "", when ?? ""].joined(separator: "|")
}

// The default keys a recorded build answered for the app's own plugins, each held to AppKeyDefaults,
// step 8.3b.
func checkAppDefaults(_ file: String, _ index: Int, _ answer: Any?) {
  let rows = (answer as? [String: Any])?["rows"] as? [[String: Any]] ?? []
  let mine = Set(AppKeyDefaults.all.map { defaultKey($0.owner, $0.action, $0.key, $0.role, $0.description, $0.repeats, $0.when) })
  // The keys Hammerspoon still binds, listed on the Shortcuts cards, held the same way with their
  // modifiers, step 8.4d.
  let listed = Set(AppKeyDefaults.listed.map {
    defaultKey($0.owner, $0.action, $0.key, $0.role, $0.description, $0.repeats, $0.when) + "|" + $0.mods.joined(separator: "+")
  })
  for r in rows where r["layer"] as? String == "global" && r["origin"] as? String == "default" {
    if let owner = r["owner"] as? String, AppKeyDefaults.listedOwners.contains(owner) {
      let k = defaultKey(owner, r["action"] as? String ?? "", r["key"] as? String ?? "", r["role"] as? String ?? "",
        r["description"] as? String ?? "", (r["repeats"] as? Bool) == true, r["when"] as? String)
        + "|" + ((r["mods"] as? [String]) ?? []).sorted().joined(separator: "+")
      listedSeen.insert(k)
      if listed.contains(k) { passed += 1 } else {
        fail(file, "build case \(index) listed default \(owner).\(r["action"] as? String ?? "?")",
          "Lua ships " + k + ", which AppKeyDefaults.listed does not hold")
      }
      continue
    }
    guard let owner = r["owner"] as? String, AppKeyDefaults.owners.contains(owner) else { continue }
    let k = defaultKey(owner, r["action"] as? String ?? "", r["key"] as? String ?? "", r["role"] as? String ?? "",
      r["description"] as? String ?? "", (r["repeats"] as? Bool) == true, r["when"] as? String)
    defaultsSeen.insert(k)
    if mine.contains(k) && (r["mods"] as? [Any] ?? []).isEmpty { passed += 1 } else {
      fail(file, "build case \(index) default \(owner).\(r["action"] as? String ?? "?")",
        "Lua ships " + k + ", which AppKeyDefaults does not hold")
    }
  }
}

func runCalls(_ file: String, _ doc: [String: Any]) {
  let cases = doc["cases"] as? [[String: Any]] ?? []
  for (i, c) in cases.enumerated() {
    let module = c["module"] as? String ?? "", fn = c["fn"] as? String ?? ""
    if module == "lib/keymap.lua", fn == "build", file.contains("keymap-fixture") {
      checkAppDefaults(file, i + 1, ((c["returns"] as? [String: Any])?["values"] as? [Any])?.first)
    }
    let args = (c["args"] as? [String: Any])?["values"] as? [Any] ?? []
    let n = (c["args"] as? [String: Any])?["n"] as? Int ?? args.count
    func arg(_ k: Int) -> Any? { k < args.count && !(args[k] is NSNull) ? args[k] : nil }
    let want = (c["returns"] as? [String: Any])?["values"] as? [Any] ?? []
    var got: [Any?]
    switch (module, fn) {
    case ("lib/keymap.lua", "readConfig"):
      let o = arg(1) as? [String: Any] ?? [:]
      var opts = KeymapReader.Options()
      opts.leaders = luaTables(o["leaders"])
      if let s = o["sources"] as? [String: Any] { opts.sources = Set(s.keys) }
      opts.roleWords = (o["roleWords"] as? [Any] ?? []).compactMap { $0 as? String }
      opts.keycodes = keycodesOf(o["keycodes"])
      if let alloc = recordedFn(o["allocate"]) {
        opts.allocate = { rows in alloc(rows) as? [String: Any] ?? [:] }
      }
      if let stand = recordedFn(o["standalone"]) {
        opts.standalone = { key in (stand(key) as? Bool) ?? false }
      }
      // The leaders the root ships, which the app keeps a copy of, step 8.3c.
      if file.contains("keymap-fixture") {
        let theirs = canon(luaTables(o["leaders"])), mine = canon(AppKeymap.shippedLeaders)
        if theirs == mine { passed += 1 } else { fail(file, "readConfig case \(i + 1) shipped leaders", "the root ships " + theirs + "\n        AppKeymap holds " + mine) }
      }
      got = [KeymapReader.readConfig(luaTables(arg(0)), opts).foundation]
      // Again with the allocation ported here rather than the one recorded, wherever Lua's real one
      // ran, so the reader and the allocation pass together.
      if recordedFn(o["allocate"]) != nil, opts.sources == KeyAllocation.sources {
        var own = opts
        own.allocate = KeyAllocation.allocate
        let mine = canon(KeymapReader.readConfig(luaTables(arg(0)), own).foundation)
        if mine == canon(want.first) { passed += 1 } else { fail(file, "readConfig case \(i + 1) with the app's allocation", mine) }
      }
    case ("lib/keymap.lua", "forSide"):
      let (config, problems) = KeymapReader.forSide(luaTables(arg(0)), arg(1) as? String ?? "")
      got = [config, problems.map(\.foundation)]
    case ("lib/keymap.lua", "parseChord"):
      let stand = recordedFn(arg(4))
      let (chord, why) = KeymapReader.parseChord(arg(0), chordLeadersOf(arg(1)), keycodesOf(arg(2)),
        (arg(3) as? Bool) ?? false, stand.map { f in { key in (f(key) as? Bool) ?? false } })
      if let chord {
        var d: [String: Any] = ["key": chord.key]
        if let l = chord.leader { d["leader"] = l }
        if let m = chord.mods { d["mods"] = m }
        got = [d]
      } else {
        got = [nil, why]
      }
    case ("lib/keymap.lua", "build"):
      let raw = arg(0) as? [String: Any] ?? [:]
      var inputs = KeymapBuild.Inputs()
      inputs.plan = opaqueFns(luaTables(raw["plan"]))
      inputs.roles = luaTables(raw["roles"])
      inputs.keycodes = keycodesOf(raw["keycodes"])
      inputs.shortcuts = opaqueFns(luaTables(raw["shortcuts"]))
      inputs.actions = opaqueFns(luaTables(raw["actions"]))
      inputs.refusedActions = luaTables(raw["refusedActions"])
      inputs.personKeys = luaTables(raw["personKeys"])
      inputs.modifierLeaders = KeymapBuild.leaderSets(raw["modifierLeaders"])
      inputs.compositeLeaders = KeymapBuild.leaderSets(raw["compositeLeaders"])
      inputs.listLeader = raw["listLeader"] as? String
      if let h = recordedFnN(raw["hostRun"]) { inputs.hostRun = { try h([$0]) } }
      if let c = recordedFnN(raw["cycleRun"]) { inputs.cycleRun = { try c([$0, $1]) } }
      if let s = recordedFnN(raw["standalone"]) { inputs.standalone = { (try s([$0]) as? Bool) ?? false } }
      if let k = recordedFnN(raw["known"]) { inputs.known = { (try k([$0]) as? Bool) ?? false } }
      do { got = [try KeymapBuild.build(inputs)] } catch { got = [nil, String(describing: error)] }
    case ("lib/keymap.lua", "leadersInUse"):
      got = [KeymapBuild.leadersInUse(opaqueFns(luaTables(arg(0))))]
    case ("lib/keymap.lua", "refusePluginKeys"):
      let (entries, problems) = KeymapBuild.refusePluginKeys(luaTables(arg(0)))
      got = [entries, problems]
    case ("lib/keyremap.lua", "allocate"):
      got = [KeyAllocation.allocate((luaTables(arg(0)) as? [Any] ?? []).compactMap { $0 as? [String: Any] })]
    case ("lib/keymap.lua", "applyLists"):
      var contexts = opaqueFns(luaTables(arg(0))) as? [String: Any] ?? [:]
      let o = arg(2) as? [String: Any] ?? [:]
      var opts = ListKeys.Options()
      opts.listLeader = o["listLeader"] as? String
      if let h = o["heldLeaders"] as? [String: Any] { opts.heldLeaders = Set(h.keys.filter { KeymapReader.isTrueValue(h[$0]) }) }
      for (k, v) in o["modifierLeaders"] as? [String: Any] ?? [:] { opts.modifierLeaders[k] = (v as? [Any] ?? []).compactMap { $0 as? String } }
      if let f = recordedFnN(o["fieldUses"]) { opts.fieldUses = { (try? f([$0, $1])) as? String } }
      if let k = recordedFnN(o["known"]) { opts.known = { ((try? k([$0])) as? Bool) ?? false } }
      opts.keycodes = keycodesOf(o["keycodes"])
      let (problems, notes) = ListKeys.applyLists(&contexts, arg(1), opts)
      got = [problems, notes]
      let after = ((c["after"] as? [String: Any])?["values"] as? [Any])?.first
      if canon(contexts) != canon(after) {
        fail(file, "applyLists case \(i + 1) contexts after", "differ")
        continue
      }
    case ("lib/nav.lua", "fieldKeys"):
      let contexts = opaqueFns(luaTables(arg(0))) as? [String: Any] ?? [:]
      let d = arg(1) as? [String: Any] ?? [:]
      var named: [String: [String]] = [:]
      for (k, v) in d["modifierLeaders"] as? [String: Any] ?? [:] { named[k] = (v as? [Any] ?? []).compactMap { $0 as? String } }
      let keys = ListKeys.fieldKeys(contexts, keycodes: keycodesOf(d["keycodes"]), modifierLeaders: named)
      got = [["$fn": "opaque"], keys.map { k -> [String: Any] in
        var r: [String: Any] = ["context": k.context, "key": k.key, "mods": k.mods]
        r["when"] = k.when
        r["priority"] = k.priority
        return r
      }]
    case ("lib/hints.lua", "bottomBarModel"), ("lib/hints.lua", "rowsFor"):
      let context = arg(0) as? String ?? ""
      let plan = opaqueFns(luaTables(arg(1))) as? [String: Any] ?? [:]
      let raw = arg(2) as? [String: Any] ?? [:]
      var deps = BarModel.Deps()
      if let ps = raw["predicates"] as? [String: Any] {
        var out: [String: () -> Bool] = [:]
        for (k, v) in ps { if let f = recordedFnN(v) { out[k] = { KeymapReader.isTrueValue(try? f([])) } } }
        deps.predicates = out
      }
      if let f = recordedFnN(raw["chordLabel"]) {
        deps.chordLabel = { leader, key, mods in
          recChord(try? f([keyRec(leader), key, mods.map { $0 as Any } ?? NSNull()])) ?? Kbd.binding(key, mods)
        }
      }
      deps.leaderName = recKey(raw["leaderName"])
      if let names = raw["leaderNames"] as? [String: Any] { deps.leaderNames = names.compactMapValues(recKey) }
      if let f = recordedFnN(raw["labelsFor"]) { deps.labelsFor = { (try? f([$0])) as? [String: Any] } }
      if let k = raw["kinds"] as? [String: Any] { deps.kinds = k.compactMapValues { $0 as? String } }
      if let f = recordedFnN(raw["backs"]) { deps.backs = { KeymapReader.isTrueValue(try? f([$0])) } }
      if let f = recordedFnN(raw["actionsPane"]) {
        deps.actionsPane = {
          guard let v = try? f([]), !(v is NSNull) else { return nil }
          return v as? [String: Any] ?? [:]
        }
      }
      if let f = recordedFnN(raw["actionsPaneTitle"]) { deps.actionsPaneTitle = { try? f([]) } }
      if let f = recordedFnN(raw["actionsPaneField"]) { deps.actionsPaneField = { try? f([]) } }
      if let f = recordedFnN(raw["actionsPaneHasRows"]) { deps.actionsPaneHasRows = { KeymapReader.isTrueValue(try? f([$0])) } }
      if let o = raw["omitShared"] as? [String: Any] { deps.omitShared = Set(o.keys.filter { KeymapReader.isTrueValue(o[$0]) }) }
      if let l = raw["legend"] as? [Any] { deps.legend = l.compactMap { recKbd($0) as? [String: Any] } }
      deps.title = raw["title"]
      deps.panelOwner = raw["panelOwner"]
      let contexts = plan["contexts"] as? [String: Any] ?? [:]
      if fn == "rowsFor" {
        got = [kbdRec(BarModel.rows(context, contexts: contexts, deps: deps, owners: raw["owners"] as? [String: Any],
          hosted: arg(3) as? BarModel.Hosted))]
      } else {
        got = [kbdRec(BarModel.bottomBar(context, contexts: contexts, deps: deps))]
      }
    case ("lib/surface.lua", "context"):
      let name = arg(0) as? String ?? ""
      let decl = arg(1) as? [String: Any] ?? [:]
      var avail: Set<String>?
      if let a = arg(2) as? [String: Any] { avail = Set(a.keys.filter { KeymapReader.isTrueValue(a[$0]) }) }
      got = [Surfaces.context(name, decl, available: avail, keys: arg(3) as? [String: Any])]
      // The data the app keeps is the data the manifest declared, and the all layer the root handed in.
      if canon(CoreSurfaces.surfaces[name]) != canon(decl) {
        fail(file, "CoreSurfaces \(name)", "differs from the surface block the recording handed surface.context")
        continue
      }
      if canon(CoreSurfaces.listDefaults) != canon(arg(3)) {
        fail(file, "CoreSurfaces listDefaults", "differs from the all layer the recording handed surface.context")
        continue
      }
    case ("lib/keymap.lua", "modsText"):
      got = [KeymapReader.modsText(arg(0) as? [Any] ?? (arg(0) == nil ? nil : []))]
    default:
      skipped += 1
      skippedKinds.insert("calls " + module + " " + fn)
      continue
    }
    _ = n
    let a = got.map(canon), b = want.map { canon($0 is NSNull ? nil : $0) }
    // A trailing nil is no value, as Lua returns it.
    func trim(_ x: [String]) -> [String] { var x = x; while x.last == "null" { x.removeLast() }; return x }
    if trim(a) == trim(b) { passed += 1 } else {
      fail(file, "\(fn) case \(i + 1)", "answered " + trim(a).joined(separator: ", ") + "\n        wanted   " + trim(b).joined(separator: ", "))
    }
  }
}

// clipboard.model, Clipboard History's pure half, CBModel against what plugins/clipboard/model.lua
// answered when test/clipboard-record.lua recorded it, docs/DESIGN-APP-CLIPBOARD.md. Each answer is
// written the way the Lua table reads and compared as Workspaces' are.
func cbEntries(_ v: Any?) -> [CBEntry] { (v as? [Any] ?? []).compactMap { ($0 as? [String: Any]).map(CBEntry.init(json:)) } }
func cbItem(_ v: Any?) -> CBPruneItem {
  let d = v as? [String: Any] ?? [:]
  return CBPruneItem(side: d["side"] as? String ?? "", secs: (d["secs"] as? NSNumber)?.intValue,
    count: (d["count"] as? NSNumber)?.intValue, span: d["span"] as? String)
}
func cbItemAny(_ i: CBPruneItem) -> [String: Any] {
  var d: [String: Any] = ["side": i.side]
  d["secs"] = i.secs
  d["count"] = i.count
  d["span"] = i.span
  return d
}
func cbRowAny(_ r: CBRow) -> [String: Any] {
  var d: [String: Any] = ["subTitle": r.subtitle, "names": r.names, "bonus": r.bonus]
  d["title"] = r.title
  d["filterText"] = r.filterText
  d["icon"] = r.icon
  d["picture"] = r.picture
  d["badge"] = r.badge
  return d
}
func cbFactsAny(_ f: CBFacts) -> [String: Any] {
  var d: [String: Any] = ["details": f.details]
  d["kind"] = f.kind
  return d
}
func cbTitles(_ list: [CBEntry]) -> [Any] { list.map { $0.title ?? NSNull() } }
func runClipboard(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    func num(_ k: String) -> Int? { (c[k] as? NSNumber)?.intValue }
    func dbl(_ k: String) -> Double { (c[k] as? NSNumber)?.doubleValue ?? 0 }
    let now = num("now") ?? 0
    var got: Any?
    switch kind {
    case "oneLine": got = CBModel.oneLine(c["text"] as? String ?? "", num("n") ?? 0)
    case "path":
      let p = c["path"] as? String ?? ""
      got = ["basename": CBModel.basename(p), "ext": CBModel.fileExt(p)]
    case "age": got = ["text": CBModel.relTime(num("ts"), now: now), "changes": CBModel.relTimeChanges(num("ts"), now: now)] as [String: Any]
    case "size": got = CBModel.humanSize(num("n"))
    case "readText": got = CBModel.readText(c["text"] as? String, now: now)?.json
    case "textEntry": got = CBModel.textEntry(c["text"] as? String ?? "", now: now).json
    case "urlEntry": got = CBModel.urlEntry(c["text"] as? String, now: now)?.json
    case "fileEntry": got = CBModel.fileEntry(c["paths"] as? [String] ?? [], now: now)?.json
    case "imageEntry": got = CBModel.imageEntry(w: dbl("w"), h: dbl("h"), name: c["imageName"] as? String, now: now).json
    case "appendText": got = CBModel.appendText(c["old"] as? String ?? "", c["piece"] as? String ?? "", separator: c["sep"] as? String)
    case "key": got = CBModel.key(CBEntry(json: c["entry"] as? [String: Any] ?? [:])) ?? false
    case "store":
      var list = cbEntries(c["start"])
      var answers: [Any] = []
      for case let st as [String: Any] in (c["steps"] as? [Any]) ?? [] {
        let op = st["op"] as? String ?? ""
        let at = (st["at"] as? NSNumber)?.intValue
        func target() -> CBEntry {
          if let e = st["entry"] as? [String: Any] { return CBEntry(json: e) }
          return list[(at ?? 1) - 1]
        }
        let stepNow = (st["now"] as? NSNumber)?.intValue ?? 0
        switch op {
        case "add":
          let (stored, new) = CBModel.add(&list, CBEntry(json: st["entry"] as? [String: Any] ?? [:]))
          answers.append(["title": stored.title ?? NSNull(), "new": new] as [String: Any])
        case "moveToFront": answers.append(["moved": CBModel.moveToFront(&list, target(), now: stepNow)])
        case "replaceText":
          let (h, dropped) = CBModel.replaceText(&list, target(), CBModel.textEntry(st["text"] as? String ?? "", now: stepNow))
          answers.append(["title": h?.title ?? false, "dropped": cbTitles(dropped)] as [String: Any])
        case "removeWhere":
          answers.append(["removed": cbTitles(CBModel.removeWhere(&list, CBModel.prunePredicate(cbItem(st["item"]), now: now)))])
        case "reapCount": answers.append(["removed": cbTitles(CBModel.reapCount(&list, max: (st["max"] as? NSNumber)?.intValue ?? 0))])
        case "dedupe": answers.append(["removed": cbTitles(CBModel.dedupe(&list))])
        default: answers.append([String: Any]())
        }
      }
      got = ["answers": answers, "list": list.map(\.json)] as [String: Any]
    case "query":
      let q = c["query"] as? String ?? ""
      let (k, rest) = CBModel.parseQuery(q)
      got = ["kind": k ?? false, "rest": rest, "search": CBModel.searchText(q, prune: false),
        "prune": CBModel.searchText(q, prune: true)] as [String: Any]
    case "row":
      let e = CBEntry(json: c["entry"] as? [String: Any] ?? [:])
      let there = Set(c["existing"] as? [String] ?? [])
      let badge = e.kind == "file" ? CBModel.fileBadge(e, exists: { there.contains($0) }) : nil
      got = cbRowAny(CBModel.row(e, at: num("at") ?? 1, count: num("count") ?? 1, now: now, pos: num("pos"),
        pieces: num("pieces"), badge: badge))
    case "span":
      let (value, status) = CBModel.parseSpan(c["query"] as? String ?? "")
      var v: Any = false, label: Any = false
      switch value {
      case .secs(let n): v = ["secs": n]; label = CBModel.spanLabel(n)
      case .count(let n): v = ["count": n]
      case nil: break
      }
      got = ["value": v, "status": status ?? false, "label": label] as [String: Any]
    case "pruneRows":
      got = CBModel.pruneRows(cbEntries(c["history"]), query: c["query"] as? String ?? "", now: now).map { r -> [String: Any] in
        ["title": r.title, "subTitle": r.subtitle, "icon": r.icon, "enabled": r.enabled, "item": cbItemAny(r.item)]
      }
    case "prunePreview":
      let item = c["item"] == nil ? nil : cbItem(c["item"])
      if let (facts, body) = CBModel.prunePreview(item, cbEntries(c["history"]), now: now, stamp: { "@\($0)" }) {
        got = ["facts": cbFactsAny(facts), "body": body] as [String: Any]
      } else {
        got = ["facts": false, "body": false]
      }
    case "pruneMessage":
      got = CBModel.pruneMessage(cbItem(c["item"]), removed: num("removed") ?? 0, left: num("left") ?? 0)
    case "color":
      if let col = CBModel.parseColor(c["text"] as? String) {
        got = ["color": ["r": col.r, "g": col.g, "b": col.b, "a": col.a], "reps": CBModel.colorReps(col)] as [String: Any]
      } else {
        got = ["color": false, "reps": false]
      }
    case "facts":
      let f = c["facts"] as? [String: Any] ?? [:]
      got = CBModel.factsText(CBFacts(kind: f["kind"] as? String, details: f["details"] as? [String] ?? [],
        time: f["time"] as? String, marks: f["marks"] as? [String] ?? []))
    default:
      skipped += 1
      skippedKinds.insert("clipboard " + kind)
      continue
    }
    if wsSame(got, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

// emoji.model, the Emoji picker's pure half and the reader of data.lua, EMModel and EMData against
// what plugins/emoji/model.lua and Lua's own loader answered when test/emoji-record.lua recorded it,
// docs/DESIGN-APP-EMOJI.md. The dataset case reads the spoon's data.lua with the app's reader.
func emEntry(_ v: Any?) -> EMEntry {
  let d = v as? [String: Any] ?? [:]
  return EMEntry(e: d["e"] as? String ?? "", n: d["n"] as? String ?? "", a: d["a"] as? String, k: d["k"] as? String,
    t: d["t"] as? String ?? "")
}
func emEntryAny(_ e: EMEntry) -> [String: Any] {
  var d: [String: Any] = ["e": e.e, "n": e.n, "t": e.t]
  d["a"] = e.a
  d["k"] = e.k
  return d
}
func emMemory(_ v: Any?) -> EMMemory {
  let d = v as? [String: Any] ?? [:]
  var mem = EMMemory(n: (d["n"] as? NSNumber)?.intValue ?? 0)
  for (g, p) in d["g"] as? [String: Any] ?? [:] {
    let r = p as? [String: Any] ?? [:]
    mem.g[EMGlyph(g)] = EMMemory.Pick(v: (r["v"] as? NSNumber)?.doubleValue, k: (r["k"] as? NSNumber)?.intValue)
  }
  return mem
}
func emMemoryAny(_ m: EMMemory) -> [String: Any] {
  var g: [String: Any] = [:]
  for (glyph, p) in m.g {
    var d: [String: Any] = [:]
    d["v"] = p.v
    d["k"] = p.k
    g[glyph.string] = d
  }
  return ["n": m.n, "g": g]
}
func runEmoji(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    var got: Any?
    switch kind {
    case "row":
      let r = EMModel.row(emEntry(c["entry"]))
      var d: [String: Any] = ["title": r.title, "names": r.names, "keywords": r.keywords, "tier": r.tier,
        "icon": ["emoji": r.glyph], "item": r.glyph]
      d["subTitle"] = r.subtitle
      got = d
    case "keywords":
      let e = emEntry(c["entry"])
      got = ["keywords": EMModel.keywords(e), "names": EMModel.aliases(e)] as [String: Any]
    case "memory":
      var mem = emMemory(c["start"])
      let known = Set(c["known"] as? [String] ?? [])
      var steps: [Any] = []
      for g in c["picks"] as? [String] ?? [] {
        EMModel.promote(&mem, g)
        steps.append(["mem": emMemoryAny(mem), "recent": EMModel.recent(mem) { known.contains($0) }] as [String: Any])
      }
      got = steps
    case "order":
      got = EMModel.order((c["data"] as? [Any] ?? []).map(emEntry), emMemory(c["mem"]))
    case "dataset":
      let spoon = root.deletingLastPathComponent().deletingLastPathComponent()
      guard let read = EMData.load(spoon.appendingPathComponent(c["path"] as? String ?? "")) else {
        fail(file, name, "the dataset will not read"); continue
      }
      if read.skipped != 0 { fail(file, name, "\(read.skipped) line(s) skipped"); continue }
      got = ["count": read.entries.count, "digest": EMModel.digest(read.entries),
        "first": read.entries.first.map(emEntryAny) as Any, "last": read.entries.last.map(emEntryAny) as Any] as [String: Any]
    case "reader":
      let read = EMData.parse(c["text"] as? String ?? "")
      let skipped = (c["skipped"] as? NSNumber)?.intValue ?? 0
      if read.skipped != skipped { fail(file, name, "skipped \(read.skipped), wanted \(skipped)"); continue }
      got = read.entries.map(emEntryAny)
    default:
      skippedKinds.insert("emoji " + kind)
      continue
    }
    if wsSame(got, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

// inputsources.model, the Input Sources list's pure half and lib/recency's order, ISModel and
// OlmKit's Recency against what plugins/inputsources/model.lua and lib/recency.lua answered when
// test/inputsources-record.lua recorded it, docs/DESIGN-APP-INPUT-SOURCES.md.
func isSet(_ v: Any?) -> (ids: [String], names: [String]) {
  let d = v as? [String: Any] ?? [:]
  return (d["ids"] as? [String] ?? [], d["names"] as? [String] ?? [])
}
func isSourceAny(_ s: ISSource) -> [String: Any] {
  ["id": s.id, "name": s.name, "kind": s.kind, "icon": s.icon, "current": s.current]
}
func isRowAny(_ r: ISRow) -> [String: Any] {
  guard let id = r.id else {
    return ["title": r.title, "subTitle": r.subtitle, "icon": r.icon, "enabled": false, "pinned": true, "item": ["id": "none"]]
  }
  var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon, "filterText": r.title, "key": id,
    "item": ["id": "source", "sourceID": id, "name": r.title]]
  if r.chosen { d["chosen"] = true }
  return d
}
func runInputSources(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    var got: Any?
    switch kind {
    case "rows":
      let list = ISModel.sources(layouts: isSet(c["layouts"]), methods: isSet(c["methods"]), current: c["current"] as? String)
      let led = ISModel.leadCurrent(list)
      got = ["sources": list.map(isSourceAny), "led": led.map(isSourceAny), "rows": ISModel.rows(led).map(isRowAny)] as [String: Any]
    case "recency":
      var order = c["start"] as? [String] ?? []
      let items = c["items"] as? [String] ?? [], limit = (c["limit"] as? NSNumber)?.intValue
      var steps: [Any] = [["order": order, "ordered": Recency.order(items, order) { $0 }]]
      for t in c["touches"] as? [String] ?? [] {
        order = Recency.touch(order, t, limit: limit)
        steps.append(["order": order, "ordered": Recency.order(items, order) { $0 }])
      }
      got = steps
    default:
      skippedKinds.insert("inputsources " + kind)
      continue
    }
    if wsSame(got, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// The Audio list's pure half, docs/DESIGN-APP-AUDIO.md, answers wrapped as the recorder wraps them.
func runAudio(_ file: String, _ doc: [String: Any]) {
  func devices(_ v: Any?) -> [AUDevice] {
    ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.compactMap { d in
      guard let uid = d["uid"] as? String, let name = d["name"] as? String else { return nil }
      return AUDevice(uid: uid, name: name)
    }
  }
  func entries(_ v: Any?) -> [AUEntry] {
    ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.compactMap { d in
      guard let uid = d["uid"] as? String, let name = d["name"] as? String, let kind = d["kind"] as? String else { return nil }
      return AUEntry(uid: uid, name: name, kind: kind, current: d["current"] as? Bool ?? false)
    }
  }
  func entryAny(_ e: AUEntry) -> [String: Any] { ["uid": e.uid, "name": e.name, "kind": e.kind, "current": e.current] }
  func rowAny(_ r: AURow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon]
    if r.none { d["none"] = true; return d }
    if r.chosen { d["chosen"] = true }
    if let v = r.filterText { d["filterText"] = v }
    if let v = r.kind { d["kind"] = v }
    if let v = r.uid { d["uid"] = v }
    return d
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    var got: Any?
    switch kind {
    case "constants": got = ["PLACEHOLDER": AUModel.placeholder]
    case "side": got = AUModel.side(devices(i["devices"]), current: i["current"] as? String, kind: i["kind"] as? String ?? "").map(entryAny)
    case "list":
      got = AUModel.list(outputs: devices(i["outputs"]), inputs: devices(i["inputs"]),
        currentOutput: i["currentOutput"] as? String, currentInput: i["currentInput"] as? String).map(entryAny)
    case "rows": got = AUModel.rows(entries(i["list"])).map(rowAny)
    default:
      skippedKinds.insert("audio " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// The Volume field's pure half, docs/DESIGN-APP-AUDIO.md.
func runVolume(_ file: String, _ doc: [String: Any]) {
  func device(_ v: Any?) -> VODevice? {
    guard let d = v as? [String: Any], let name = d["name"] as? String else { return nil }
    return VODevice(name: name, volume: (d["volume"] as? NSNumber)?.doubleValue, muted: d["muted"] as? Bool ?? false)
  }
  func rowAny(_ r: VORow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon]
    if !r.enabled { d["enabled"] = false }
    var item: [String: Any] = ["id": r.id]
    if let l = r.level { item["level"] = l }
    d["item"] = item
    return d
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    var got: Any?
    switch kind {
    case "constants": got = ["ACCEPTS": VOModel.accepts, "PLACEHOLDER": VOModel.placeholder]
    case "level": got = VOModel.level((i["volume"] as? NSNumber)?.doubleValue)
    case "row": got = rowAny(VOModel.row(i["query"] as? String ?? "", device(i["dev"])))
    case "steps":
      let item = i["item"] as? [String: Any]
      got = VOModel.steps(id: item?["id"] as? String, level: (item?["level"] as? NSNumber)?.intValue).map { s -> [String: Any] in
        switch s {
        case .volume(let n): return ["what": "volume", "level": n]
        case .mute(let on): return ["what": "mute", "on": on]
        }
      }
    default:
      skippedKinds.insert("volume " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// Olm Settings' pure half, step 8.4a, docs/DESIGN-APP-SETTINGS.md.
func runSettingsModel(_ file: String, _ doc: [String: Any]) {
  func verdict(_ r: (ok: Bool, why: String?)) -> [String: Any] {
    r.ok ? ["ok": true] : ["ok": false, "why": r.why ?? ""]
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    var got: Any?
    switch kind {
    case "declared":
      got = ["version": SettingsModel.version, "sections": SettingsModel.sections, "declared": SettingsModel.declared,
        "legacy": SettingsModel.legacy] as [String: Any]
    case "legacy":
      got = SettingsModel.fromLegacy(i["key"] as? String ?? "", i["old"]).map { r -> [String: Any] in
        var d: [String: Any] = ["id": r.id]
        if let v = r.value { d["value"] = v }
        return d
      }
    case "check":
      let decl = (i["decl"] as? [String: Any]) ?? SettingsModel.declared.first { $0["id"] as? String == i["id"] as? String } ?? [:]
      got = verdict(SettingsModel.check(decl, i["value"]))
    case "checkPlace": got = verdict(SettingsModel.checkPlace(i["place"]))
    case "fromManifest":
      let r = SettingsModel.fromManifest(i["identity"] as? String ?? "", i["specs"])
      got = ["declared": r.declared, "problems": r.problems] as [String: Any]
    case "catalog":
      // The app's own list of its plugins against every manifest, Hammerspoon's own left out, and the
      // ones left out exactly those.
      var mine: [String: Any] = [:]
      for p in CorePlugins.all {
        let r = SettingsModel.fromManifest(p.identity, p.settings)
        var d: [String: Any] = ["title": p.title, "description": p.description, "declared": r.declared, "problems": r.problems]
        if let x = p.details { d["details"] = x }
        mine[p.identity] = d
      }
      var expected = ((c["expect"] as? [String: Any])?["value"] as? [String: Any]) ?? [:]
      let leftOut = Set(expected.keys).subtracting(mine.keys)
      if leftOut != CorePlugins.hammerspoonOnly {
        fail(file, name, "the manifests the app leaves out are \(leftOut.sorted()), wanted \(CorePlugins.hammerspoonOnly.sorted())")
      }
      for k in CorePlugins.hammerspoonOnly { expected[k] = nil }
      got = mine
      if wsSame(got, expected) { passed += 1 } else { fail(file, name, "answered \(show(got))\n        wanted   \(show(expected))") }
      continue
    case "instance":
      var said: [String] = []
      let given = (try? JSONSerialization.data(withJSONObject: ["values": i["saved"] ?? [String: Any]()])) ?? Data()
      let store = SettingsStore(path: "/settings.json", read: { _ in given }, write: { _, _ in true }, log: { said.append($0) })
      let declared = (i["declared"] as? [Any]).map { $0.compactMap { $0 as? [String: Any] } }
      let s = SettingsInstance(store: store, declared: declared, log: { said.append($0) })
      let on = Set((i["on"] as? [String]) ?? [])
      s.liveWhen { on.contains($0) }
      var answers: [Any] = []
      for case let step as [String: Any] in (i["steps"] as? [Any]) ?? [] {
        let id = step["id"] as? String ?? ""
        var a: Any?
        switch step["op"] as? String {
        case "declare": s.declare(id, step["fields"] as? [String: Any] ?? [:]); a = true
        case "value": a = s.value(id)
        case "saved": a = s.saved(id)
        case "default": a = s.default(id)
        case "applies": a = s.applies(id)
        case "change": a = verdict(s.change(id, step["value"]))
        case "reset": a = verdict(s.change(id, nil))
        case "defaults":
          var root = step["root"] as? [String: Any] ?? [:]
          s.overlay(step["name"] as? String ?? "", &root, step["shipped"] as? [String: Any], fill: step["fill"] as? Bool ?? false)
          a = true
        case "plugin":
          var data = step["data"] as? [String: Any] ?? [:]
          let problems = s.plugin(step["identity"] as? String ?? "", step["specs"], &data)
          a = ["problems": problems, "data": data] as [String: Any]
        case "share": a = s.share()
        case "values": a = store.values()
        default: a = "no step \(step["op"] ?? "")"
        }
        answers.append(a.map { ["value": $0] } ?? ["none": true])
      }
      got = ["answers": answers, "said": said, "values": store.values()] as [String: Any]
    default:
      skippedKinds.insert("settings " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}
/// Screen Capture's pure half, docs/DESIGN-APP-CAPTURE.md.
func runCaptureModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let action = i["action"] as? String ?? ""
    var got: Any?
    switch kind {
    case "chain":
      let (chain, unknown) = CPModel.chain(i["names"] as? [String])
      got = ["chain": chain, "unknown": unknown]
    case "supports": got = CPModel.supports(i["provider"] as? String ?? "", action)
    case "url": got = CPModel.url(action)
    case "chord": got = CPModel.chord(action).map { ["mods": $0.mods, "key": $0.key] }
    case "macshotReason":
      let st = i["state"] as? [String: Any] ?? [:]
      got = CPModel.macshotReason(CPMacshotState(installed: st["installed"] as? Bool ?? false,
        handler: st["handler"] as? String, running: st["running"] as? Bool ?? false, open: st["open"] as? Bool ?? false))
    case "pick":
      got = CPModel.pick(action, i["chain"] as? [String] ?? [], i["reasons"] as? [String: String] ?? [:])
    default:
      skippedKinds.insert("capture " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}
/// The Dock page's pure half, docs/DESIGN-APP-DOCK.md.
func runDockModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let hiding = i["hiding"] as? Bool ?? false, instant = i["instant"] as? Bool ?? false
    var got: Any?
    switch kind {
    case "hidingOn": got = DKModel.hidingOn(i["out"] as? String)
    case "delayInstant": got = DKModel.delayInstant(i["out"] as? String)
    case "rows":
      got = DKModel.rows(hiding: hiding, instant: instant).map { ["title": $0.title, "subTitle": $0.subtitle, "icon": $0.icon, "item": $0.item] }
    case "act":
      switch DKModel.act(i["kind"] as? String, hiding: hiding, instant: instant) {
      case .hiding(let on): got = ["what": "hiding", "on": on]
      case .delay(let v): got = ["what": "delay", "instant": v]
      case nil: got = nil
      }
    default:
      skippedKinds.insert("dockautohide " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// Browser tabs' pure half, docs/DESIGN-APP-BROWSERTABS.md, test/browsertabs-calls.lua's twin.
func btTab(_ v: Any?) -> BTTab {
  let d = v as? [String: Any] ?? [:]
  return BTTab(bundleID: d["bundleID"] as? String, browser: d["browser"] as? String,
    windowID: d["windowID"].map(BTModel.luaString) ?? "", windowIndex: BTModel.luaNumber(d["windowIndex"]) ?? 0,
    tabIndex: BTModel.luaNumber(d["tabIndex"]) ?? 0, title: d["title"] as? String ?? "", url: d["url"] as? String ?? "",
    active: d["active"] as? Bool ?? false)
}

func btTabPlain(_ t: BTTab) -> [String: Any] {
  var d: [String: Any] = ["windowID": t.windowID, "windowIndex": t.windowIndex, "tabIndex": t.tabIndex, "title": t.title,
    "url": t.url, "active": t.active]
  if let b = t.bundleID { d["bundleID"] = b }
  if let b = t.browser { d["browser"] = b }
  return d
}

func btItemPlain(_ item: BTItem) -> [String: Any] {
  switch item {
  case .tab(let t): return ["kind": "tab", "tab": btTabPlain(t)]
  case .noop(let b, let k):
    var d: [String: Any] = ["noop": true]
    if let b { d["bundleID"] = b }
    if let k { d["key"] = k }
    return d
  case .request(let b, let k): return ["act": "request", "bundleID": b, "key": k]
  case .openSettings(let b, let k): return ["act": "openSettings", "bundleID": b, "key": k]
  }
}

func btRowPlain(_ r: BTRow) -> [String: Any] {
  var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "item": btItemPlain(r.item)]
  switch r.icon {
  case .app(let b): d["icon"] = b.map { ["app": $0] } ?? [String: Any]()
  case .key(let k): d["icon"] = k
  }
  if let f = r.filterText { d["filterText"] = f }
  if let n = r.names { d["names"] = n }
  if let k = r.keywords { d["keywords"] = k }
  if let b = r.bonus { d["bonus"] = b }
  if let e = r.enabled { d["enabled"] = e }
  if r.pinned { d["pinned"] = true }
  return d
}

func btStatuses(_ v: Any?) -> [BTStatus] {
  ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map {
    BTStatus(name: $0["name"] as? String ?? "", bundleID: $0["bundleID"] as? String ?? "", enabled: $0["enabled"] as? Bool ?? false,
      installed: $0["installed"] as? Bool ?? false, running: $0["running"] as? Bool ?? false)
  }
}

func btStrings(_ v: Any?) -> [String: String] { (v as? [String: Any] ?? [:]).compactMapValues { $0 as? String } }
func btInts(_ v: Any?) -> [String: Int] { (v as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue } }

func runBrowserTabsModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let tabs = ((i["tabs"] as? [Any]) ?? []).map(btTab)
    let voice = (i["voice"] as? String) == "olm" ? BTModel.olm : BTModel.hammerspoon
    let statuses = btStatuses(i["statuses"])
    var got: Any?
    switch kind {
    case "keyFor": got = BTModel.keyFor(i["bundleID"] as? String, i["url"] as? String)
    case "hostOf": got = BTModel.hostOf(i["url"] as? String)
    case "titleOf": got = BTModel.titleOf(btTab(i["tab"]))
    case "listing": got = BTModel.listing(i["data"]).map(btTabPlain)
    case "resting": got = BTModel.resting(tabs, browserRank: btInts(i["browserRank"])).map(btTabPlain)
    case "ordered": got = BTModel.ordered(tabs, browserRank: btInts(i["browserRank"]), ranks: btInts(i["ranks"])).map(btTabPlain)
    case "signature": got = BTModel.signature(tabs)
    case "tabRows": got = BTModel.tabRows(tabs, ranks: btInts(i["ranks"])).map(btRowPlain)
    case "emptyRows":
      got = BTModel.emptyRows(loading: i["loading"] as? Bool ?? false, statuses: statuses, errors: btStrings(i["errors"]),
        where: i["where"] as? String, voice: voice).map(btRowPlain)
    case "statusText":
      got = BTModel.statusText(btStatuses([i["status"] as Any]).first!, perm: i["perm"] as? String)
    case "permissionRows": got = BTModel.permissionRows(statuses, perms: btStrings(i["perms"]), voice: voice).map(btRowPlain)
    case "listRows":
      got = BTModel.listRows(loading: i["loading"] as? Bool ?? false, statuses: statuses, errors: btStrings(i["errors"]),
        where: i["where"] as? String, voice: voice, tabs: tabs, ranks: btInts(i["ranks"]), perms: btStrings(i["perms"]))
        .map(btRowPlain)
    case "choices":
      got = BTModel.choices(statuses, perms: btStrings(i["perms"])).map { ch -> [String: Any] in
        var d: [String: Any] = ["title": ch.title, "subtitle": ch.subtitle, "value": ch.value, "enabled": ch.enabled]
        if let on = ch.on { d["on"] = on }
        if let icon = ch.icon { d["icon"] = icon }
        return d
      }
    case "isEnabled":
      got = BTModel.isEnabled(stored: (i["stored"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Bool },
        defaults: i["defaults"] as? [String] ?? [], bundleID: i["bundleID"] as? String ?? "")
    case "browsersFrom": got = BTModel.browsersFrom(i["v"])
    case "seedBrowsers": got = BTModel.seedBrowsers(i["v"])
    case "readError": got = BTModel.readError(i["stderr"] as? String)
    case "stateOf": got = BTModel.stateOf((i["status"] as? NSNumber)?.intValue ?? 1)
    case "activateArgs": got = BTModel.activateArgs(i["bundleID"] as? String ?? "", btTab(i["tab"]))
    case "windowFor":
      let wins = ((i["windows"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map {
        (id: $0["id"] as? String ?? "", title: $0["title"] as? String ?? "")
      }
      switch BTModel.windowFor(wins, windowID: i["windowID"] as? String, windowName: i["windowName"] as? String,
        tabTitle: i["tabTitle"] as? String) {
      case .found(let index, let by): got = ["index": index + 1, "by": by]
      case .none(let why): got = ["why": why]
      }
    default:
      skippedKinds.insert("browsertabs " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// Obsidian's pure half, docs/DESIGN-APP-OBSIDIAN.md, test/obsidian-calls.lua's twin. A note names its
/// vault by its place in the case's vaults, and a vault in an answer is written as its id.
func obVault(_ v: [String: Any]) -> OBVault {
  OBVault(id: v["id"] as? String ?? "", path: v["path"] as? String ?? "", name: v["name"] as? String ?? "",
    open: v["open"] as? Bool ?? false, ignore: v["ignore"] as? [String] ?? [])
}

func obItem(_ v: Any?) -> OBItem? {
  guard let d = v as? [String: Any] else { return nil }
  if let o = d["open"] as? [String: Any] {
    return .open(vault: o["vault"] as? String ?? "", rel: o["rel"] as? String ?? "", key: o["key"] as? String ?? "")
  }
  if let n = d["new"] as? String { return .new(n) }
  if let q = d["search"] as? String { return .search(q) }
  return nil
}

func obItemPlain(_ item: OBItem?) -> Any? {
  switch item {
  case .open(let vault, let rel, let key)?: return ["open": ["vault": vault, "rel": rel, "key": key]]
  case .new(let n)?: return ["new": n]
  case .search(let q)?: return ["search": q]
  case nil: return nil
  }
}

func obRowPlain(_ r: OBRow) -> [String: Any] {
  var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle]
  if let icon = r.icon { d["icon"] = icon }
  if let item = obItemPlain(r.item) { d["item"] = item }
  if let enabled = r.enabled { d["enabled"] = enabled }
  if let tier = r.tier { d["tier"] = tier }
  if let bonus = r.bonus { d["bonus"] = bonus }
  if r.pinned { d["pinned"] = true }
  return d
}

/// Tmux Sessions, docs/DESIGN-APP-TMUX.md, test/tmuxsessions-record.lua's twin: the read, the rows,
/// the terminal and the jump, each answer spelled as the Lua recorder spells it.
func tmRow(_ r: TMRow) -> [String: Any] {
  var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon, "enabled": r.enabled, "pinned": r.pinned,
    "chosen": r.chosen]
  if let go = r.go { d["go"] = go }
  if let label = r.label { d["label"] = label }
  return d
}

func runTmuxModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let installedSet = Set(i["installed"] as? [String] ?? [])
    let runningSet = Set(i["running"] as? [String] ?? [])
    let stored = i["stored"] as? String
    var got: [String: Any] = [:]
    switch kind {
    case "read":
      let order = i["order"] as? [String] ?? []
      let sessions = TMModel.sessions(sessionsOut: i["sessions"] as? String, windowsOut: i["windows"] as? String)
      let windows = TMModel.windows(sessions, order: order)
      let valid = TMModel.valid(sessions)
      got = [
        "sessions": sessions.map { s in ["name": s.name, "attached": s.attached,
          "windows": s.windows.map { ["index": $0.index, "name": $0.name, "active": $0.active] }] as [String: Any] },
        "windows": windows.map { ["session": $0.session, "index": $0.index, "name": $0.name, "active": $0.active,
          "sessionAttached": $0.sessionAttached, "target": $0.target] as [String: Any] },
        "rows": TMModel.rows(windows).map(tmRow),
        "scope": TMModel.scopeRows(windows).map(tmRow),
        "valid": valid,
        "kept": TMModel.pruned(order, valid: valid) ?? order,
      ]
    case "terminal":
      got = [
        "current": TMModel.current(stored: stored, installed: { installedSet.contains($0) })?.name ?? false,
        "choices": TMModel.choices(stored: stored, installed: { installedSet.contains($0) }).map {
          ["title": $0.title, "subtitle": $0.subtitle, "value": $0.value, "current": $0.current, "enabled": $0.enabled] as [String: Any]
        },
      ]
    case "jump":
      let target = i["target"] as? String ?? ""
      var asked = ["list-clients -F '#{client_tty}'"], activated: [String] = [], scripts: [String] = [], shells: [String] = []
      var ok = false, err: Any = false, touched: [String] = []
      switch TMModel.jump(clientsOut: i["clients"] as? String, stored: stored, installed: { installedSet.contains($0) },
        running: { runningSet.contains($0) }) {
      case .switchClient(let tty, let raise):
        let a = TMModel.switchArgs(tty: tty, target: target)
        asked.append("\(a[0]) \(a[1]) \(TMModel.shq(a[2])) \(a[3]) \(TMModel.shq(a[4]))")
        if i["switchFails"] as? Bool == true { err = TMModel.refused } else {
          if let raise { activated.append(raise) }
          ok = true
          touched = [target]
        }
      case .open(let t):
        if let source = TMModel.script(t, target: target) {
          activated.append(t.bundle)
          scripts.append(source)
        } else if let args = TMModel.openArgs(t, target: target) {
          shells.append(TMModel.shellLine(open: "/usr/bin/open", args))
        }
        ok = true
        touched = [target]
      case .none(let why): err = why
      }
      got = ["ok": ok, "err": err, "asked": asked, "activated": activated, "scripts": scripts, "shells": shells, "touched": touched]
    default:
      skippedKinds.insert("tmuxsessions " + kind)
      continue
    }
    if wsSame(got, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

func runObsidianModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let vaults = (i["vaults"] as? [[String: Any]] ?? []).map(obVault)
    var notes: [OBNote] = []
    for case let s as [String: Any] in (i["notes"] as? [Any]) ?? [] {
      let v = (s["v"] as? Int ?? 1) - 1
      if v >= 0, v < vaults.count, let n = OBModel.note(vaults[v], s["rel"] as? String ?? "", mtime: s["mtime"] as? Double ?? 0) {
        notes.append(n)
      }
    }
    let ranks = (i["ranks"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Int }
    var got: Any?
    switch kind {
    case "vaults":
      let dirs = Set((i["dirs"] as? [String: Any] ?? [:]).keys)
      got = OBModel.vaults(i["registry"], apps: i["apps"] as? [String: Any] ?? [:], dirs: dirs).map {
        ["id": $0.id, "path": $0.path, "name": $0.name, "open": $0.open, "ignore": $0.ignore] as [String: Any]
      }
    case "ignored": got = OBModel.ignored(i["rel"] as? String ?? "", i["prefixes"] as? [String] ?? [])
    case "walks": got = OBModel.walks(i["entry"] as? String ?? "")
    case "note":
      got = vaults.first.flatMap { OBModel.note($0, i["rel"] as? String ?? "", mtime: i["mtime"] as? Double ?? 0) }.map {
        ["vault": $0.vault.id, "rel": $0.rel, "name": $0.name, "folder": $0.folder, "mtime": $0.mtime, "ignored": $0.ignored] as [String: Any]
      }
    case "resting": got = OBModel.resting(notes, ranks: ranks, vaultCount: vaults.count).map(obRowPlain)
    case "rows":
      let resting = vaults.isEmpty ? [] : OBModel.resting(notes, ranks: ranks, vaultCount: vaults.count)
      got = OBModel.rows(i["query"] as? String, resting: resting, vaults: vaults).map(obRowPlain)
    case "enc": got = OBModel.enc(i["text"] as? String ?? "")
    case "url": got = OBModel.url(obItem(i["item"]), vaults: vaults)
    default:
      skippedKinds.insert("obsidian " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// Speed Test's pure half, docs/DESIGN-APP-SPEEDTEST.md, test/speedtest-calls.lua's twin. A run's stamp is
/// given in UTC here as the Lua calls give it.
func stStamp(_ at: Int) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = TimeZone(identifier: "UTC")
  f.dateFormat = "d MMM HH:mm"
  return f.string(from: Date(timeIntervalSince1970: TimeInterval(at)))
}
func stRecords(_ v: Any?) -> [STRecord] { ((v as? [Any]) ?? []).compactMap { ($0 as? [String: Any]).map(STRecord.init(json:)) } }
func stSample(_ v: Any?) -> STSample? {
  guard let d = v as? [String: Any] else { return nil }
  return STSample(down: STJSONTest.num(d["down"]) ?? 0, up: STJSONTest.num(d["up"]) ?? 0, rpm: STJSONTest.num(d["rpm"]))
}
func stNet(_ v: Any?) -> STNetwork {
  let d = v as? [String: Any] ?? [:]
  return STNetwork(id: d["id"] as? String ?? "", label: d["label"] as? String ?? "", kind: d["kind"] as? String ?? "none",
    iface: d["iface"] as? String, named: d["named"] as? Bool ?? false)
}
func stNames(_ v: Any?) -> [String: String] { (v as? [String: Any] ?? [:]).compactMapValues { $0 as? String } }
enum STJSONTest {
  static func num(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
    return n.doubleValue
  }
}
func stValue(_ v: STValue) -> Any {
  switch v {
  case .text(let s): return s
  case .flag(let b): return b
  case .number(let n): return n
  }
}
func stRow(_ r: STRow) -> [String: Any] {
  var item: [String: Any] = ["act": r.item.act, "pane": r.item.pane]
  if let v = r.item.rid { item["rid"] = v }
  if let v = r.item.help { item["help"] = v }
  if let v = r.item.netId { item["netId"] = v }
  if let v = r.item.name { item["name"] = v }
  var d: [String: Any] = ["title": r.title, "icon": r.icon, "item": item, "enabled": r.enabled, "key": r.key]
  if let s = r.subTitle { d["subTitle"] = s }
  return d
}
func stItem(_ i: STPageItem) -> [String: Any] {
  switch i {
  case .heading(let l, let f): var d: [String: Any] = ["kind": "heading", "label": l]; if let f { d["facts"] = f }; return d
  case .figures(let d0, let u):
    var d: [String: Any] = ["kind": "figures"]; if let d0 { d["down"] = d0 }; if let u { d["up"] = u }; return d
  case .title(let t, let m): var d: [String: Any] = ["kind": "title", "text": t]; if m { d["muted"] = true }; return d
  case .body(let t): return ["kind": "body", "text": t]
  case .meta(let t): return ["kind": "meta", "text": t]
  case .paragraph(let t): return ["kind": "paragraph", "text": t]
  case .curve(let v, let c, let h): return ["kind": "curve", "values": v, "color": c, "height": h]
  case .bars(let v, let c, let h, let m): return ["kind": "bars", "values": v, "color": c, "height": h, "mark": m]
  case .stack(let items): return ["kind": "stack", "items": items.map(stItem)]
  case .spacer: return ["kind": "spacer"]
  }
}
func stPage(_ p: STPage) -> [Any] { p.map { $0.map(stItem) } }
func stLat(_ l: STLat?) -> Any? {
  guard let l else { return nil }
  var d: [String: Any] = [:]
  for (k, v) in [("min", l.min), ("med", l.med), ("p95", l.p95), ("max", l.max)] { if let v { d[k] = v } }
  return d
}
func stContext(_ v: Any?) -> STContext {
  let d = v as? [String: Any] ?? [:]
  var c = STContext()
  c.available = d["available"] as? Bool ?? false
  c.running = d["running"] as? Bool ?? false
  c.live = d["live"] as? Bool ?? false
  c.elapsed = (d["elapsed"] as? NSNumber)?.intValue ?? 0
  c.latest = stSample(d["latest"])
  c.lastReason = d["lastReason"] as? String
  c.settings = STSettings(json: d["settings"] as? [String: Any])
  c.net = stNet(d["net"])
  c.names = stNames(d["names"])
  c.runs = stRecords(d["runs"])
  c.now = (d["now"] as? NSNumber)?.intValue ?? 0
  c.stamp = stStamp
  return c
}
func runSpeedTestModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    func n(_ k: String) -> Double? { STJSONTest.num(i[k]) }
    func int(_ k: String) -> Int? { n(k).map { Int($0) } }
    func nums(_ k: String) -> [Double] { ((i[k] as? [Any]) ?? []).compactMap { STJSONTest.num($0) } }
    func settings(_ k: String = "settings") -> STSettings { STSettings(json: i[k] as? [String: Any]) }
    func record(_ k: String = "record") -> STRecord { STRecord(json: i[k] as? [String: Any] ?? [:]) }
    var got: Any?
    switch kind {
    case "constants":
      got = ["placeholder": STModel.placeholder, "networks": STModel.networksPlaceholder, "naming": STModel.namingPlaceholder,
        "graph": STModel.graphH, "strip": STModel.stripH, "curvePoints": STModel.curvePoints, "defaults": STModel.defaults.json]
    case "rate": got = STModel.rate(n("bits"))
    case "mbpsText": got = STModel.mbpsText(n("value") ?? 0)
    case "rating": got = STModel.rating(n("rpm"))
    case "loadedMs": got = STModel.loadedMs(n("rpm"))
    case "summarise": got = stLat(STModel.summarise(nums("samples")))
    case "downsample": got = STModel.downsample(nums("samples"), int("buckets") ?? 0)
    case "median": got = STModel.median(nums("values"))
    case "peak": got = STModel.peak(nums("values"))
    case "relative": got = STModel.relative(int("at"), now: int("now") ?? 0, stamp: stStamp)
    case "settings": got = STModel.settings(STSettings(json: i["saved"] as? [String: Any])).json
    case "ownsSetting": got = STModel.ownsSetting(i["key"] as? String ?? "")
    case "describeRun": got = STModel.describeRun(settings())
    case "choices":
      got = STModel.choices(i["verb"] as? String ?? "", settings()).map { ch -> [String: Any] in
        var d: [String: Any] = ["ref": ch.ref, "title": ch.title, "current": ch.current]
        if let s = ch.subtitle { d["subtitle"] = s }
        return d
      }
    case "choiceValue":
      got = STModel.choiceValue(i["verb"] as? String ?? "", i["ref"] as? String ?? "").map { ["key": $0.key, "value": stValue($0.value)] }
    case "nameOf": got = STModel.nameOf(stNames(i["names"]), i["netId"] as? String)
    case "label": got = STModel.label(stNames(i["names"]), i["netId"] as? String, i["fallback"] as? String)
    case "network":
      let f = i["found"] as? [String: Any]
      let found = f.map { STFound(iface: $0["iface"] as? String ?? "", wifi: $0["wifi"] as? Bool ?? false,
        profile: $0["profile"] as? String, ssid: $0["ssid"] as? String) }
      let net = STModel.network(found)
      var d: [String: Any] = ["id": net.id, "label": net.label, "kind": net.kind, "named": net.named]
      if let v = net.iface { d["iface"] = v }
      got = d
    case "add": got = STModel.add(stRecords(i["runs"]), record(), cap: int("cap") ?? 0).map(\.json)
    case "forNetwork": got = STModel.forNetwork(stRecords(i["runs"]), i["netId"] as? String).map(\.json)
    case "byId": got = STModel.byId(stRecords(i["runs"]), int("at"))?.json
    case "networks":
      got = STModel.networks(stRecords(i["runs"])).map { e -> [String: Any] in
        var d: [String: Any] = ["id": e.id, "count": e.count, "latest": e.latest]
        if let v = e.label { d["label"] = v }
        if let v = e.kind { d["kind"] = v }
        return d
      }
    case "clear": got = STModel.clear(stRecords(i["runs"]), i["netId"] as? String).map(\.json)
    case "readProgress":
      got = STModel.readProgress(i["chunk"] as? String).map { s -> [String: Any] in
        var d: [String: Any] = ["down": s.down, "up": s.up]
        if let r = s.rpm { d["rpm"] = r }
        return d
      }
    case "args": got = STModel.args(settings(), outPath: i["outPath"] as? String ?? "")
    case "parse":
      let trail = ((i["trail"] as? [Any]) ?? []).compactMap(stSample)
      switch STModel.parse(i["parsed"] as? [String: Any], net: stNet(i["net"]), settings: settings(),
                           trail: i["trail"] == nil ? nil : trail, at: int("at") ?? 0) {
      case .record(let r): got = ["record": r.json]
      case .why(let w): got = ["why": w]
      }
    case "runningSubtitle":
      got = STModel.runningSubtitle(elapsed: int("elapsed") ?? 0, live: i["live"] as? Bool ?? false, latest: stSample(i["latest"]))
    case "resultTitle": got = STModel.resultTitle(record())
    case "summaryLine": got = STModel.summaryLine(record(), label: i["label"] as? String ?? "", stamp: stStamp)
    case "topRows": got = STModel.topRows(stContext(i["ctx"])).map(stRow)
    case "networkRows": got = STModel.networkRows(stContext(i["ctx"])).map(stRow)
    case "networkRunsRows":
      got = STModel.networkRunsRows(stContext(i["ctx"]), netId: i["netId"] as? String ?? "", label: i["label"] as? String ?? "").map(stRow)
    case "namingRows": got = STModel.namingRows(query: i["query"] as? String, net: stNet(i["net"]), names: stNames(i["names"])).map(stRow)
    case "help": got = STModel.help(i["which"] as? String, app: i["app"] as? String ?? "").map { ["title": $0.title, "lines": $0.lines] }
    case "nameNote": got = STModel.nameNote(stNet(i["net"]), names: stNames(i["names"]), app: i["app"] as? String ?? "")
    case "runningPage":
      let st = i["state"] as? [String: Any] ?? [:]
      got = stPage(STModel.runningPage(samples: ((st["samples"] as? [Any]) ?? []).compactMap(stSample),
        elapsed: (st["elapsed"] as? NSNumber)?.intValue ?? 0, limit: (st["limit"] as? NSNumber)?.intValue ?? 0,
        live: st["live"] as? Bool ?? false))
    case "resultPage": got = stPage(STModel.resultPage(record(), label: i["label"] as? String, history: stRecords(i["history"])))
    case "trendPage": got = stPage(STModel.trendPage(stRecords(i["history"]), label: i["label"] as? String, note: i["note"] as? String))
    case "textPage": got = stPage(STModel.textPage(i["title"] as? String, (i["lines"] as? [String]) ?? []))
    case "standing": got = STModel.standing(record(), stRecords(i["history"]))
    case "linkLine": got = STModel.linkLine(record())
    case "stateLine": got = STModel.stateLine(record())
    case "series":
      let field: KeyPath<STRecord, Double?> = (i["field"] as? String) == "up" ? \.up : (i["field"] as? String) == "rpm" ? \.rpm : \.down
      got = STModel.series(stRecords(i["history"]), field)
    default:
      skippedKinds.insert("speedtest " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

// MARK: Processes

/// The Processes plugin's pure half, docs/DESIGN-APP-PROCESSES.md, test/processes-calls.lua's twin.
func prInt(_ v: Any?) -> Int? { STJSONTest.num(v).map { Int($0) } }
func prMember(_ v: Any?) -> PRMember {
  let d = v as? [String: Any] ?? [:]
  return PRMember(pid: prInt(d["pid"]), ppid: prInt(d["ppid"]), depth: prInt(d["depth"]) ?? 0, label: d["label"] as? String)
}
func prRow(_ v: Any?) -> PRRow {
  let d = v as? [String: Any] ?? [:]
  var r = PRRow()
  r.source = d["source"] as? String; r.key = d["key"] as? String; r.title = d["title"] as? String
  r.runtime = d["runtime"] as? String; r.pid = prInt(d["pid"]); r.pgid = prInt(d["pgid"])
  r.ports = ((d["ports"] as? [Any]) ?? []).compactMap(prInt); r.cwd = d["cwd"] as? String
  r.command = d["command"] as? String; r.commandFull = d["commandFull"] as? String; r.status = d["status"] as? String
  r.startedAt = prInt(d["startedAt"]); r.rss = prInt(d["rss"]); r.tier = prInt(d["tier"])
  r.tree = ((d["tree"] as? [Any]) ?? []).map(prMember)
  r.containerId = d["containerId"] as? String; r.containerName = d["containerName"] as? String
  return r
}
func prMemberJSON(_ m: PRMember) -> [String: Any] {
  var d: [String: Any] = ["depth": m.depth]
  if let v = m.pid { d["pid"] = v }
  if let v = m.ppid { d["ppid"] = v }
  if let v = m.label { d["label"] = v }
  return d
}
func prRowJSON(_ r: PRRow) -> [String: Any] {
  var d: [String: Any] = ["ports": r.ports, "tree": r.tree.map(prMemberJSON)]
  let pairs: [(String, Any?)] = [("source", r.source), ("key", r.key), ("title", r.title), ("runtime", r.runtime),
    ("pid", r.pid), ("pgid", r.pgid), ("cwd", r.cwd), ("command", r.command), ("commandFull", r.commandFull),
    ("status", r.status), ("startedAt", r.startedAt), ("rss", r.rss), ("tier", r.tier), ("containerId", r.containerId),
    ("containerName", r.containerName)]
  for (k, v) in pairs { if let v { d[k] = v } }
  return d
}
func prReading(_ v: Any?) -> PRReading? {
  guard let d = v as? [String: Any] else { return nil }
  return PRReading(cpu: STJSONTest.num(d["cpu"]), rss: prInt(d["rss"]), score: STJSONTest.num(d["score"]) ?? 0,
    at: STJSONTest.num(d["at"]) ?? 0)
}
func prReadingJSON(_ r: PRReading, key: String? = nil) -> [String: Any] {
  var d: [String: Any] = ["score": r.score, "at": r.at]
  if let v = r.cpu { d["cpu"] = v }
  if let v = r.rss { d["rss"] = v }
  if let key { d["key"] = key }
  return d
}
func prReadings(_ v: Any?) -> [String: PRReading] {
  var out: [String: PRReading] = [:]
  for case let d as [String: Any] in (v as? [Any]) ?? [] {
    if let k = d["key"] as? String { out[k] = PRReading(cpu: STJSONTest.num(d["cpu"]), rss: prInt(d["rss"]),
      score: STJSONTest.num(d["score"]) ?? -1, at: STJSONTest.num(d["at"]) ?? 0) }
  }
  return out
}
func prOptions(_ v: Any?) -> PRPolicyOptions { PRPolicyOptions(json: v as? [String: Any]) }
func prMetricConfig(_ v: Any?) -> PRMetricConfig { PRMetricConfig(json: v as? [String: Any]) }
func prProcJSON(_ p: PRProc) -> [String: Any] {
  ["pid": p.pid, "ppid": p.ppid, "pgid": p.pgid, "rss": p.rss, "uptime": p.uptime, "args": p.args]
}
func prStripJSON(_ s: PRStrip) -> [String: Any] { ["facts": s.facts, "values": s.values, "lo": s.lo, "hi": s.hi] }

func runProcessesModel(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    func n(_ k: String) -> Double? { STJSONTest.num(i[k]) }
    func int(_ k: String) -> Int? { prInt(i[k]) }
    func str(_ k: String) -> String? { i[k] as? String }
    func row(_ k: String = "row") -> PRRow { prRow(i[k]) }
    func rows(_ k: String = "rows") -> [PRRow] { ((i[k] as? [Any]) ?? []).map(prRow) }
    func policy() -> PRPolicy { PRModel.policy(prOptions(i["opts"]), home: str("home")) }
    func set(_ k: String) -> Set<String> { Set((i[k] as? [String]) ?? []) }
    var got: Any?
    switch kind {
    case "constants":
      var glyphs: [String: Any] = [:]
      for (k, g) in PRModel.glyphs { glyphs[k] = g.system ? [g.glyph, g.tint, "system"] : [g.glyph, g.tint] }
      got = ["commandMax": PRModel.commandMax, "subtitleMax": PRModel.subtitleMax, "cpuFloor": PRModel.cpuFloor,
        "warmup": PRModel.warmupSeconds, "placeholder": PRModel.placeholder,
        "defaults": ["intervalSeconds": PRModel.defaultInterval, "historySamples": PRModel.defaultHistory,
          "cpuWeight": PRModel.defaultCpuWeight, "memWeight": PRModel.defaultMemWeight, "memReferenceMb": PRModel.defaultMemReferenceMb],
        "procsArgs": PRModel.procsArgs, "groupsArgs": PRModel.groupsArgs, "sampleArgs": PRModel.sampleArgs,
        "dockerArgs": PRModel.dockerArgs, "glyphs": glyphs, "light": PRModel.light, "emoji": PRModel.emoji,
        "runtime": PRModel.runtime]
    case "etimeSeconds": got = PRModel.etimeSeconds(str("s"))
    case "humanDuration": got = PRModel.humanDuration(n("seconds"))
    case "humanBytes": got = PRModel.humanBytes(n("kb"))
    case "basename": got = PRModel.basename(str("path"))
    case "dirname": got = PRModel.dirname(str("path"))
    case "elide": got = PRModel.elide(str("s"), int("max"))
    case "parseProcs":
      let (procs, groups) = PRModel.parseProcs(str("out") ?? "")
      got = ["procs": procs.keys.sorted().map { prProcJSON(procs[$0]!) },
        "groups": groups.keys.sorted().map { ["pgid": $0, "pids": groups[$0]!.map(\.pid)] }]
    case "orderGroup":
      let (_, groups) = PRModel.parseProcs(str("out") ?? "")
      got = PRModel.orderGroup(groups[int("pgid") ?? -1] ?? [], int("max")).map(prMemberJSON)
    case "policy":
      let p = policy()
      got = ["runtimes": p.runtimes.sorted(), "ignore": p.ignore, "devRoots": p.devRoots,
        "genericDirs": p.genericDirs.sorted(), "grace": p.grace, "confirmAbove": p.confirmAbove, "timeout": p.timeout]
    case "unconfigured": got = PRModel.unconfigured(str("source") ?? "", policy())
    case "ignored": got = PRModel.ignored(policy(), str("command"))
    case "underDevRoot": got = PRModel.underDevRoot(policy(), str("cwd"))
    case "listenArgs": got = PRModel.listenArgs(str("user"))
    case "cwdArgs": got = PRModel.cwdArgs(((i["pids"] as? [Any]) ?? []).compactMap(prInt))
    case "namesArgs": got = PRModel.namesArgs(str("user"))
    case "parseListeners":
      let l = PRModel.parseListeners(str("out") ?? "")
      got = l.keys.sorted().map { pid -> [String: Any] in
        var d: [String: Any] = ["pid": pid, "ports": l[pid]!.ports]
        if let c = l[pid]!.command { d["command"] = c }
        return d
      }
    case "parseCwds":
      let m = PRModel.parseCwds(str("out") ?? "")
      got = m.keys.sorted().map { ["pid": $0, "cwd": m[$0]!] }
    case "parseNames":
      let m = PRModel.parseNames(str("out") ?? "")
      got = m.keys.sorted().map { ["pid": $0, "name": m[$0]!] }
    case "publishedPorts": got = PRModel.publishedPorts(str("field"))
    case "portScan":
      let p = policy()
      let listeners = PRModel.parseListeners(str("listenOut") ?? "")
      let (procs, groups) = PRModel.parseProcs(str("procsOut") ?? "")
      let pids = PRModel.listenerPids(listeners, p)
      got = ["pids": pids, "rows": PRModel.portRows(pids, listeners, procs, groups, PRModel.parseCwds(str("cwdOut") ?? ""), p,
        now: int("now") ?? 0).map(prRowJSON)]
    case "runtimeScan":
      let p = policy()
      let (procs, groups) = PRModel.parseProcs(str("procsOut") ?? "")
      let (cands, pids) = PRModel.runtimeCandidates(PRModel.parseNames(str("namesOut") ?? ""), procs, p)
      got = ["pids": pids, "rows": PRModel.runtimeRows(cands, procs, groups, PRModel.parseCwds(str("cwdOut") ?? ""), p,
        now: int("now") ?? 0).map(prRowJSON)]
    case "containerRows": got = PRModel.containerRows(str("out") ?? "").map(prRowJSON)
    case "label": got = PRModel.label(row(), set("genericDirs"))
    case "merge":
      let per = ((i["perSource"] as? [Any]) ?? []).map { (($0 as? [Any]) ?? []).map(prRow) }
      got = PRModel.merge(per, set("genericDirs")).map(prRowJSON)
    case "refuseTarget": got = PRModel.refuseTarget(row())
    case "stopVerdict":
      let (procs, groups) = PRModel.parseProcs(str("procsOut") ?? "")
      let opts = i["opts"] as? [String: Any] ?? [:]
      let protected = ((i["protected"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
        .map { (pid: prInt($0["pid"]), name: $0["name"] as? String ?? "") }
      switch PRModel.stopVerdict(row(), procs, groups, force: opts["force"] as? Bool ?? false,
                                 confirmed: opts["confirmed"] as? Bool ?? false, protected: protected,
                                 confirmAbove: int("confirmAbove") ?? 8) {
      case .done(let m): got = ["done": true, "message": m]
      case .refused(let m): got = ["refused": m]
      case .confirm(let m): got = ["confirm": m]
      case .signal(let s, let t, let l): got = ["signal": s, "target": t, "label": l]
      }
    case "survivors": got = PRModel.survivors(str("out") ?? "", pgid: int("pgid"))
    case "stopMessage":
      got = PRModel.stopMessage(str("step") ?? "", label: str("label") ?? "", err: str("err"), grace: int("grace") ?? 0)
    case "dockerStop":
      got = PRModel.dockerStop(row(), force: i["force"] as? Bool ?? false, grace: int("grace") ?? 0, timeout: n("timeout") ?? 0)
        .map { ["args": $0.args, "budget": $0.budget] }
    case "dockerMessage": got = PRModel.dockerMessage(row(), force: i["force"] as? Bool ?? false, err: str("err"))
    case "cpuSeconds": got = PRModel.cpuSeconds(str("s"))
    case "sample":
      var state = PRSampleState()
      let cfg = prMetricConfig(i["cfg"])
      var steps: [Any] = []
      for case let s as [String: Any] in (i["steps"] as? [Any]) ?? [] {
        let targets = ((s["targets"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
          .map { PRTarget(key: $0["key"] as? String, pid: prInt($0["pid"]), pgid: prInt($0["pgid"])) }
        let r = PRModel.sample(&state, PRModel.snapshot(s["out"] as? String ?? "", at: STJSONTest.num(s["at"]) ?? 0), targets, cfg)
        steps.append(r.keys.sorted().map { prReadingJSON(r[$0]!, key: $0) })
      }
      got = ["steps": steps, "samples": state.samples,
        "history": state.history.keys.sorted().map { ["key": $0, "readings": state.history[$0]!.map { prReadingJSON($0) }] }]
    case "score": got = PRModel.score(cpu: n("cpu"), rss: int("rss"), prMetricConfig(i["cfg"]))
    case "nextDelay": got = PRModel.nextDelay(int("samples") ?? 0, prMetricConfig(i["cfg"]))
    case "targets":
      got = PRModel.targets(rows()).map { t -> [String: Any] in
        var d: [String: Any] = [:]
        if let v = t.key { d["key"] = v }
        if let v = t.pid { d["pid"] = v }
        if let v = t.pgid { d["pgid"] = v }
        return d
      }
    case "classify":
      let (l, k) = PRModel.classify(row())
      var d: [String: Any] = [:]
      if let l { d["label"] = l }
      if let k { d["key"] = k }
      got = d
    case "iconFor":
      let (k, l) = PRModel.iconFor(row())
      var d: [String: Any] = ["key": k]
      if let l { d["label"] = l }
      got = d
    case "titleFor": got = PRModel.titleFor(row())
    case "staticSubtitle": got = PRModel.staticSubtitle(row(), str("label"))
    case "formatCpu": got = PRModel.formatCpu(n("pct") ?? 0)
    case "liveSubtitle": got = PRModel.liveSubtitle(row(), prReading(i["reading"]))
    case "subtitleFor": got = PRModel.subtitleFor(row(), str("label"), prReading(i["reading"]))
    case "keywordsFor": got = PRModel.keywordsFor(row(), str("label"))
    case "listRows":
      let scan = i["scan"] != nil ? rows("scan") : rows()
      got = PRModel.listRows(rows(), places: PRModel.places(scan), readings: prReadings(i["readings"])).map { r -> [String: Any] in
        var d: [String: Any] = ["title": r.title, "subtitle": r.subtitle]
        if r.inert { d["inert"] = true }
        if let v = r.key { d["key"] = v }
        if let v = r.glyph { d["glyph"] = v }
        if let v = r.icon { d["icon"] = v }
        if let v = r.filterText { d["filterText"] = v }
        if !r.inert { d["keywords"] = r.keywords }
        if let v = r.bonus { d["bonus"] = v }
        return d
      }
    case "confirmRows":
      got = PRModel.confirmRows(str("message")).map { ["title": $0.title, "subtitle": $0.subtitle, "icon": $0.icon, "confirm": $0.confirm] }
    case "byLoad": got = PRModel.byLoad(rows(), prReadings(i["readings"])).compactMap(\.key)
    case "extremes":
      let (lo, hi) = PRModel.extremes(((i["values"] as? [Any]) ?? []).compactMap { STJSONTest.num($0) })
      got = ["lo": lo, "hi": hi]
    case "liveSpec":
      let history = (i["history"] as? [Any])?.compactMap(prReading)
      let (cpu, mem) = PRModel.liveSpec(row(), prReading(i["reading"]), history)
      got = ["cpu": prStripJSON(cpu), "mem": prStripJSON(mem)]
    case "sections":
      got = PRModel.sections(row(), home: str("home")).map { ["heading": $0.heading, "text": $0.text, "color": $0.color] }
    case "treeFacts": got = PRModel.treeFacts(((i["tree"] as? [Any]) ?? []).map(prMember))
    case "pidWidth": got = PRModel.pidWidth(((i["tree"] as? [Any]) ?? []).map(prMember))
    case "treeLines": got = PRModel.treeLines(((i["tree"] as? [Any]) ?? []).map(prMember), width: int("width") ?? 0)
    case "moreLine": got = PRModel.moreLine(int("count") ?? 0)
    default:
      skippedKinds.insert("processes " + kind)
      continue
    }
    let wrapped: [String: Any] = got.map { ["value": $0] } ?? ["none": true]
    if wsSame(wrapped, c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(wrapped))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// The Text Case list's pure half, docs/DESIGN-APP-TEXT-CASE.md. Answers are compared by their JSON
/// bytes, since Swift's == on strings is canonical equivalence and a case must answer the same bytes.
func runTextCase(_ file: String, _ doc: [String: Any]) {
  func ordered(_ ids: Any?) -> [TCTransform] {
    guard let ids = ids as? [String] else { return TCModel.transforms }
    return ids.compactMap { id in TCModel.transforms.first { $0.id == id } }
  }
  func rowAny(_ r: TCRow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon]
    if !r.enabled { d["enabled"] = false }
    if r.pinned { d["pinned"] = true }
    if let id = r.id {
      var item: [String: Any] = ["id": id]
      if let t = r.text { item["text"] = t }
      d["item"] = item
    }
    return d
  }
  func bytes(_ v: Any?) -> Data? {
    guard let v else { return nil }
    return try? JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? (c["text"] as? String).map { show($0) } ?? "?")
    var got: Any?
    let text = c["text"] as? String ?? ""
    switch kind {
    case "transforms":
      var d: [String: Any] = [:]
      for t in TCModel.transforms { d[t.id] = t.apply(text) }
      got = d
    case "preview": got = TCModel.preview(text)
    case "rows": got = TCModel.rows(text, ordered(c["order"])).map(rowAny)
    case "sample": got = TCModel.sampleRows(ordered(c["order"])).map(rowAny)
    case "catalog": got = TCModel.transforms.map { ["id": $0.id, "name": $0.name] }
    case "constants":
      got = ["sample": TCModel.sample, "detail": TCModel.detail, "detailNoSelection": TCModel.detailNoSelection,
        "previewMax": TCModel.previewMax] as [String: Any]
    default:
      skippedKinds.insert("textcase " + kind)
      continue
    }
    if let g = bytes(got), g == bytes(c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// The Wi-Fi plugin's pure half, docs/DESIGN-APP-WIFI.md, the twin of test/wifi-calls.lua. Each answer
/// is turned back into the shape the Lua answers, wrapped as { value } or { none: true }, and compared
/// by its JSON bytes.
func runWifi(_ file: String, _ doc: [String: Any]) {
  func str(_ v: Any?) -> String? { v as? String }
  func int(_ v: Any?) -> Int? { (v as? NSNumber)?.intValue }
  func flag(_ v: Any?) -> Bool { v as? Bool ?? false }
  func details(_ v: Any?) -> WFDetails {
    let d = v as? [String: Any] ?? [:]
    return WFDetails(power: flag(d["power"]), transmitRate: (d["transmitRate"] as? NSNumber)?.doubleValue, rssi: int(d["rssi"]))
  }
  func network(_ v: Any?) -> WFNetwork? {
    guard let d = v as? [String: Any], let name = str(d["name"]) else { return nil }
    return WFNetwork(name: name, rssi: int(d["rssi"]), kind: str(d["kind"]), at: (d["at"] as? NSNumber)?.doubleValue)
  }
  func networks(_ v: Any?) -> [WFNetwork] { ((v as? [Any]) ?? []).compactMap(network) }
  func scanned(_ v: Any?) -> [WFScanned] {
    ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map {
      WFScanned(ssid: str($0["ssid"]), rssi: int($0["rssi"]), security: ($0["security"] as? [String]) ?? [])
    }
  }
  // A set of names, which the Lua writes as [] when empty.
  func saved(_ v: Any?) -> Set<String> {
    Set(((v as? [String: Any]) ?? [:]).filter { flag($0.value) }.keys)
  }
  func savedAny(_ s: Set<String>) -> Any {
    s.isEmpty ? [Any]() as Any : Dictionary(uniqueKeysWithValues: s.map { ($0, true) }) as Any
  }
  func networkAny(_ n: WFNetwork) -> [String: Any] {
    var d: [String: Any] = ["name": n.name]
    if let v = n.rssi { d["rssi"] = v }
    if let v = n.kind { d["kind"] = v }
    if let v = n.at { d["at"] = v }
    return d
  }
  func item(_ v: Any?) -> WFItem? {
    guard let d = v as? [String: Any] else { return nil }
    switch str(d["id"]) {
    case "power": return .power
    case "disconnect": return .disconnect(str(d["name"]))
    case "locate": return .locate
    case "none": return WFItem.none
    case "join": return .join(str(d["name"]) ?? "", str(d["kind"]) ?? "")
    default: return nil
    }
  }
  func itemAny(_ i: WFItem) -> [String: Any] {
    switch i {
    case .disconnect(let name): return name.map { ["id": "disconnect", "name": $0] } ?? ["id": "disconnect"]
    case .join(let name, let kind): return ["id": "join", "name": name, "kind": kind]
    default: return ["id": i.id]
    }
  }
  func rowAny(_ r: WFRow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "icon": r.icon, "item": itemAny(r.item)]
    if let v = r.subtitle { d["subTitle"] = v }
    if let v = r.enabled { d["enabled"] = v }
    if r.pinned { d["pinned"] = true }
    return d
  }
  func row(_ v: Any?) -> WFRow? {
    guard let d = v as? [String: Any], let it = item(d["item"]) else { return nil }
    return WFRow(title: str(d["title"]) ?? "", subtitle: str(d["subTitle"]), icon: str(d["icon"]) ?? "",
                 enabled: d["enabled"] as? Bool, pinned: flag(d["pinned"]), item: it)
  }
  func wrap(_ v: Any?) -> [String: Any] { v.map { ["value": $0] } ?? ["none": true] }
  func bytes(_ v: Any?) -> Data? {
    guard let v else { return nil }
    return try? JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let got: [String: Any]
    switch kind {
    case "constants":
      got = wrap(["SCAN_TIMEOUT": Int(WFModel.scanTimeout), "SCAN_FRESH": Int(WFModel.scanFresh), "SEEN_FOR": Int(WFModel.seenFor)])
    case "readable": got = wrap(WFModel.readable(str(i["name"])))
    case "associated": got = wrap(WFModel.associated(details(i["details"])))
    case "strength": got = wrap(WFModel.strength(int(i["rssi"])))
    case "security": got = wrap(WFModel.security((i["modes"] as? [String]) ?? []))
    case "reduce": got = wrap(WFModel.reduce(scanned(i["found"])).map(networkAny))
    case "sighting":
      got = wrap(network(i["entry"]).map { networkAny(WFModel.sighting(network(i["prior"]), $0, now: (i["now"] as? NSNumber)?.doubleValue ?? 0)) })
    case "fresh":
      got = wrap(network(i["sighting"]).map { WFModel.fresh($0, now: (i["now"] as? NSNumber)?.doubleValue ?? 0) })
    case "landed":
      let r = WFModel.landed(scanned(i["found"]), current: str(i["current"]))
      var d: [String: Any] = ["list": r.list.map(networkAny)]
      if let w = r.withheld { d["withheld"] = w }
      got = wrap(d)
    case "judge": got = wrap(WFModel.judge(flag(i["withheld"]), current: str(i["current"]), details: details(i["details"])))
    case "savedNames": got = wrap(savedAny(WFModel.savedNames(str(i["out"]))))
    case "stale":
      got = wrap(WFModel.stale(now: (i["now"] as? NSNumber)?.doubleValue ?? 0, scannedAt: (i["scannedAt"] as? NSNumber)?.doubleValue ?? 0))
    case "currentRow": got = wrap(rowAny(WFModel.currentRow(details(i["details"]), current: str(i["current"]))))
    case "networkRow":
      got = wrap(network(i["n"]).map { rowAny(WFModel.networkRow($0, saved: saved(i["saved"]), joining: str(i["joining"]))) })
    case "order": got = wrap(WFModel.order(networks(i["list"]), saved: saved(i["saved"])).map(networkAny))
    case "rows":
      let v = WFView(hardware: flag(i["hardware"]), details: details(i["details"]), current: str(i["current"]),
                     withheld: flag(i["withheld"]), nearby: networks(i["nearby"]), saved: saved(i["saved"]),
                     joining: str(i["joining"]), scanning: flag(i["scanning"]), scannedOnce: flag(i["scannedOnce"]),
                     app: str(i["app"]) ?? "")
      got = wrap(WFModel.rows(v).map(rowAny))
    case "scoped": got = wrap(WFModel.scoped(((i["rows"] as? [Any]) ?? []).compactMap(row)).map(rowAny))
    case "choice": got = wrap(WFModel.choice(item(i["item"]), saved: saved(i["saved"]), joining: str(i["joining"]))?.rawValue)
    case "joinArgs": got = wrap(WFModel.joinArgs(device: str(i["device"]) ?? "", name: str(i["name"]) ?? "", password: str(i["password"])))
    case "joinOutcome":
      let r = WFModel.joinOutcome(code: Int32(int(i["code"]) ?? 0), out: str(i["out"]), err: str(i["err"]),
                                  password: str(i["password"]), retried: flag(i["retried"]))
      got = wrap(["outcome": r.outcome.rawValue, "said": r.said])
    default:
      skippedKinds.insert("wifi " + kind)
      continue
    }
    if let g = bytes(got), g == bytes(c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// The VPN plugin's pure half, docs/DESIGN-APP-VPN.md, the twin of test/vpn-calls.lua. Each answer is
/// turned back into the shape the Lua answers, wrapped as { value } or { none: true }, and compared by
/// its JSON bytes.
func runVpn(_ file: String, _ doc: [String: Any]) {
  func str(_ v: Any?) -> String? { v as? String }
  func target(_ v: Any?) -> VPTarget? {
    guard let d = v as? [String: Any] else { return nil }
    return VPTarget(countryCode: str(d["countryCode"]), cityCode: str(d["cityCode"]), label: str(d["label"]))
  }
  func status(_ v: Any?) -> VPStatus? {
    guard let d = v as? [String: Any] else { return nil }
    return VPStatus(state: str(d["state"]) ?? "?", country: str(d["country"]), city: str(d["city"]), hostname: str(d["hostname"]))
  }
  func location(_ d: [String: Any]) -> VPLocation {
    VPLocation(id: str(d["id"]) ?? "", label: str(d["label"]) ?? "", country: str(d["country"]),
               countryCode: str(d["countryCode"]) ?? "", city: str(d["city"]), cityCode: str(d["cityCode"]) ?? "",
               detail: str(d["detail"]) ?? "", terms: (d["terms"] as? [String]) ?? [])
  }
  func cache(_ v: Any?) -> [VPLocation] { ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map(location) }
  func targetAny(_ t: VPTarget) -> [String: Any] {
    var d: [String: Any] = [:]
    if let v = t.countryCode { d["countryCode"] = v }
    if let v = t.cityCode { d["cityCode"] = v }
    if let v = t.label { d["label"] = v }
    return d
  }
  func statusAny(_ s: VPStatus) -> [String: Any] {
    var d: [String: Any] = ["state": s.state]
    if let v = s.country { d["country"] = v }
    if let v = s.city { d["city"] = v }
    if let v = s.hostname { d["hostname"] = v }
    return d
  }
  func rowAny(_ r: VPRow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle]
    switch r.icon {
    case .key(let k): d["icon"] = k
    case .emoji(let e): d["icon"] = ["emoji": e]
    case .none: break
    }
    switch r.item {
    case .connect(let t):
      var i: [String: Any] = ["id": "connect"]
      if let t { i["target"] = targetAny(t) }
      d["item"] = i
    case .disconnect: d["item"] = ["id": "disconnect"]
    case .unavailable: d["item"] = ["id": "unavailable"]
    case .waiting: d["item"] = ["id": "waiting"]
    case .refused: d["item"] = ["id": "refused"]
    case .location(let l):
      d["item"] = VPModel.foundation(l)
      d["filterText"] = l.label
    }
    if r.inert { d["enabled"] = false }
    if r.pinned { d["pinned"] = true }
    if let names = r.names { d["names"] = names }
    return d
  }
  // The Lua writes an empty table as [], so empty targets are written that way here.
  func stateAny(_ s: VPState) -> [String: Any] {
    var d: [String: Any] = [:]
    if let p = s.provider { d["provider"] = p }
    d["targets"] = s.targets.isEmpty ? [Any]() as Any : s.targets.mapValues(targetAny) as Any
    return d
  }
  func state(_ v: Any?) -> VPState { VPModel.stateFrom(v) ?? VPState() }
  func wrap(_ v: Any?) -> [String: Any] { v.map { ["value": $0] } ?? ["none": true] }
  func bytes(_ v: Any?) -> Data? {
    guard let v else { return nil }
    return try? JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let got: [String: Any]
    switch kind {
    case "mullvadStatus": got = wrap(statusAny(VPModel.mullvadStatus(i["data"])))
    case "mullvadSelected": got = wrap(VPModel.mullvadSelected(str(i["out"])).map(targetAny))
    case "mullvadRelays": got = wrap(VPModel.mullvadRelays(str(i["out"])).map(VPModel.foundation))
    case "mullvadConnect": got = wrap(VPModel.mullvadConnect(target(i["target"])))
    case "ivpnStatus":
      var byHost: [String: VPPlace] = [:]
      for (host, v) in (i["byHost"] as? [String: Any]) ?? [:] {
        let d = v as? [String: Any] ?? [:]
        byHost[host] = VPPlace(city: str(d["city"]), country: str(d["country"]))
      }
      got = wrap(statusAny(VPModel.ivpnStatus(str(i["out"]), ok: i["ok"] as? Bool ?? false, byHost: byHost)))
    case "ivpnFailure": got = wrap(VPModel.ivpnFailure(str(i["out"])))
    case "ivpnServers": got = wrap(VPModel.ivpnServers(str(i["out"])).map(VPModel.foundation))
    case "ivpnConnect": got = wrap(VPModel.ivpnConnect(target(i["target"])))
    case "validateLocations":
      let r = VPModel.validateLocations(i["list"])
      var d: [String: Any] = ["ok": r.ok]
      if let v = r.index { d["index"] = v }
      if let v = r.gap { d["gap"] = v }
      got = wrap(d)
    case "statusText": got = wrap(VPModel.statusText(str(i["name"]), status(i["status"])))
    case "connectedLabel": got = wrap(status(i["status"]).flatMap(VPModel.connectedLabel))
    case "targetLabel": got = wrap(VPModel.targetLabel(target(i["target"]), cache(i["cache"])))
    case "flag": got = wrap(VPModel.flag(str(i["cc"])))
    case "recentTarget": got = wrap(VPModel.recentTarget(cache(i["cache"]), order: i["order"] as? [String]).map(targetAny))
    case "targetFrom":
      got = wrap(VPModel.targetFrom(read: target(i["read"]), stored: target(i["stored"]), recent: target(i["recent"])).map(targetAny))
    case "actionRow":
      got = wrap(rowAny(VPModel.actionRow(status(i["current"]), target: target(i["target"]), cache: cache(i["cache"]),
                                          name: str(i["name"]))))
    case "providerChoices":
      let entries = ((i["entries"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map {
        VPEntry(id: str($0["id"]) ?? "", name: str($0["name"]), usable: $0["usable"] as? Bool ?? false)
      }
      got = wrap(VPModel.providerChoices(entries, activeId: str(i["activeId"])).map { ch -> [String: Any] in
        var d: [String: Any] = ["title": ch.title, "subtitle": ch.subtitle, "value": ch.value, "current": ch.current,
          "enabled": ch.enabled]
        if ch.warn { d["icon"] = "warn" }
        return d
      })
    case "stateFrom": got = wrap(VPModel.stateFrom(i["v"]).map(stateAny))
    case "seedState": got = wrap(stateAny(VPModel.seedState(provider: i["provider"], targets: i["targets"])))
    case "stateEmpty": got = wrap(VPModel.stateEmpty(state(i["state"])))
    case "storedTarget": got = wrap(VPModel.storedTarget(state(i["state"]), id: str(i["id"]) ?? "").map(targetAny))
    case "rememberTarget":
      got = wrap(stateAny(VPModel.rememberTarget(state(i["state"]), id: str(i["id"]) ?? "", loc: target(i["loc"]) ?? VPTarget())))
    case "withProvider": got = wrap(stateAny(VPModel.withProvider(state(i["state"]), id: str(i["id"]) ?? "")))
    case "unavailableRow": got = wrap(rowAny(VPModel.unavailableRow(str(i["name"]), note: str(i["note"]))))
    case "waitingRow": got = wrap(rowAny(VPModel.waitingRow))
    case "refusedRow": got = wrap(rowAny(VPModel.refusedRow(str(i["name"]))))
    case "rows":
      let v = VPView(available: i["available"] as? Bool ?? false, query: str(i["query"]) ?? "", current: status(i["current"]),
                     target: target(i["target"]), cache: cache(i["cache"]), refused: i["refused"] as? Bool ?? false,
                     name: str(i["name"]), note: str(i["note"]))
      got = wrap(VPModel.rows(v).map(rowAny))
    default:
      skippedKinds.insert("vpn " + kind)
      continue
    }
    if let g = bytes(got), g == bytes(c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

/// Display Profiles' pure half, docs/DESIGN-APP-DISPLAY-PROFILES.md, the twin of
/// test/displayprofiles-calls.lua. Answers are wrapped as the Lua wraps them, { value } or
/// { none: true }, and compared by their JSON bytes.
func runDisplayProfiles(_ file: String, _ doc: [String: Any]) {
  func profiles(_ v: Any?) -> [DPProfile] {
    ((v as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map {
      DPProfile(name: $0["name"] as? String ?? "?", command: $0["command"] as? String ?? "",
                editable: $0["editable"] as? Bool ?? false)
    }
  }
  func itemAny(_ i: DPItem) -> [String: Any] {
    switch i {
    case .back: return ["nav": true, "to": "back"]
    case .capture: return ["nav": true, "to": "capture"]
    case .profile(let name): return ["nav": true, "to": "profile", "name": name]
    case .noop: return ["noop": true]
    case .saveRename(let name, let newName): return ["act": "saveRename", "name": name, "newName": newName]
    case .captureAs(let newName): return ["act": "capture", "newName": newName]
    }
  }
  func rowAny(_ r: DPRow) -> [String: Any] {
    var d: [String: Any] = ["title": r.title, "subTitle": r.subtitle, "icon": r.icon, "item": itemAny(r.item),
      "enabled": r.enabled, "filterText": r.title]
    if r.pinned { d["pinned"] = true }
    if r.chosen { d["chosen"] = true }
    return d
  }
  func displayAny(_ d: DPDisplay) -> [String: Any] {
    var o: [String: Any] = ["id": d.id, "origin": d.origin, "main": d.main]
    if let res = d.res { o["res"] = res }
    if let hz = d.hz { o["hz"] = hz }
    return o
  }
  func wrap(_ v: Any?) -> [String: Any] { v.map { ["value": $0] } ?? ["none": true] }
  func bytes(_ v: Any?) -> Data? {
    guard let v else { return nil }
    return try? JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
  }
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let kind = c["kind"] as? String ?? "?"
    let name = kind + " " + (c["name"] as? String ?? "?")
    let i = c["input"] as? [String: Any] ?? [:]
    let got: [String: Any]
    switch kind {
    case "commandIds": got = wrap(DPModel.commandIds(i["command"] as? String))
    case "parseDisplays": got = wrap(DPModel.parseDisplays(i["command"] as? String).map(displayAny))
    case "args": got = wrap(DPModel.args(i["command"] as? String))
    case "signature": got = wrap(DPModel.signature(i["ids"] as? [String] ?? []))
    case "attached":
      let a = DPModel.attached(i["output"] as? String)
      got = wrap(["ids": a.ids, "count": a.count] as [String: Any])
    case "currentCommand": got = wrap(DPModel.currentCommand(i["output"] as? String))
    case "prepare":
      let p = DPModel.prepare(profiles(i["profiles"]))
      got = wrap(["prepared": p.prepared.map {
        ["name": $0.name, "command": $0.command, "ids": $0.ids, "count": $0.count, "signature": $0.signature] as [String: Any]
      }, "ignored": p.ignored] as [String: Any])
    case "match":
      // Lua counts from one.
      let index = DPModel.match(DPModel.prepare(profiles(i["profiles"])).prepared, ids: i["ids"] as? [String] ?? [],
                                count: i["count"] as? Int ?? 0)
      got = wrap(index.map { $0 + 1 })
    case "checkName":
      got = wrap(DPModel.checkName(i["newName"] as? String, names: i["names"] as? [String] ?? [],
                                   oldName: i["oldName"] as? String))
    case "trim": got = wrap(DPModel.trim(i["text"] as? String))
    case "topRows": got = wrap(DPModel.topRows(profiles(i["profiles"]), active: i["active"] as? String).map(rowAny))
    case "displaysRows":
      got = wrap(DPModel.displaysRows(profiles(i["profile"].map { [$0] }).first).map(rowAny))
    case "renameRows":
      got = wrap(DPModel.renameRows(name: i["name"] as? String ?? "", query: i["query"] as? String ?? "",
                                    profiles: profiles(i["profiles"])).map(rowAny))
    case "captureRows":
      got = wrap(DPModel.captureRows(query: i["query"] as? String ?? "", profiles: profiles(i["profiles"])).map(rowAny))
    case "backRow": got = wrap(rowAny(DPModel.backRow))
    default:
      skippedKinds.insert("displayprofiles " + kind)
      continue
    }
    if let g = bytes(got), g == bytes(c["expect"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["expect"]))")
    }
  }
}

// chooser.fielduses, what the swift chooser's field reads for every key code and set of modifiers,
// recorded by test/fielduses-record.lua, against FieldUses, step 8.6.
func runFieldUses(_ file: String, _ doc: [String: Any]) {
  for c in doc["cases"] as? [[String: Any]] ?? [] {
    let code = (c["code"] as? NSNumber)?.intValue ?? -1
    let mods = c["mods"] as? [String] ?? []
    let got = FieldUses.uses(code, mods)
    if got == c["uses"] as? String { passed += 1 } else {
      fail(file, "uses \(code) \(mods)", "answered \(got ?? "nil")\n        wanted   \(c["uses"] as? String ?? "nil")")
    }
  }
}

// surfaces.data, each list's owner and the icons its manifest declares, recorded by
// test/surfacedata.lua, against the copy Olm.app keeps in CoreSurfaces, step 8.6.
func runSurfaceData(_ file: String, _ doc: [String: Any]) {
  for c in doc["cases"] as? [[String: Any]] ?? [] {
    if canon(CoreSurfaces.owners) == canon(c["owners"]) { passed += 1 } else {
      fail(file, "owners", "CoreSurfaces differs from the manifests' owners, write it again from this file")
    }
    if canon(CoreSurfaces.icons) == canon(c["icons"]) { passed += 1 } else {
      fail(file, "icons", "CoreSurfaces differs from the manifests' icons, write it again from this file")
    }
  }
}

// sheets.model, each leader's sheet rows and the sections host/leadersheet builds from them,
// recorded by test/sheets-record.lua, against SheetModel, step 8.6d.
func sheetGroup(_ v: Any?) -> SheetModel.Group {
  if let w = v as? String { return .word(w) }
  guard let d = v as? [String: Any] else { return .none }
  if d.keys.contains("$live") { let answer = sheetGroup(d["$live"]); return .live({ answer }) }
  if let t = d["title"] as? String { return .titled(t, faded: d["faded"] as? Bool ?? false) }
  return .none
}
func runSheets(_ file: String, _ doc: [String: Any]) {
  // The rows, step 8.6d2: the app's sheets keymap over the same person's keymap and key table, each
  // leader's rows held to the sheetRows recorded, the app toggler's left out since the app keys stand
  // in for them.
  var sheetsBuilt: [Any]?
  if let pairs = doc["keycodes"] as? [[Any]], !pairs.isEmpty {
    let made = AppKeymap.buildForSheets(keymap: doc["keymap"], values: [:], keycodes: KeymapReader.Keycodes(pairs: pairs))
    sheetsBuilt = made.built["bound"] as? [Any] ?? []
  }
  let sheetPlan = SheetModel.Plan(doc["plan"] as? [String: Any])
  if doc["plan"] != nil {
    if canon(CoreSurfaces.sheetPlan) == canon(doc["plan"]) { passed += 1 } else {
      fail(file, "plan", "CoreSurfaces' sheetPlan differs from the recorded plan, write it again from this file")
    }
  }
  func rowSpelled(key: Any?, mods: Any?, action: Any?, description: Any?, when: Any?, app: Any?, owner: Any?) -> String {
    [key, (mods as? [String])?.joined(separator: "+"), action, description, when, app, owner]
      .map { ($0 as? String) ?? "-" }.joined(separator: "|")
  }
  // Which leaders have a sheet and each one's layout, from the same build.
  if let pairs = doc["keycodes"] as? [[Any]], !pairs.isEmpty {
    let made = AppKeymap.buildForSheets(keymap: doc["keymap"], values: [:], keycodes: KeymapReader.Keycodes(pairs: pairs))
    let got = SheetModel.leaders(made, plan: sheetPlan).map { canon(["name": $0.name, "layout": $0.layout]) }.sorted()
    let want = (doc["cases"] as? [[String: Any]] ?? []).filter { $0["name"] as? String != "built" }
      .map { canon(["name": $0["name"] as Any, "layout": $0["layout"] as Any]) }.sorted()
    if got == want { passed += 1 } else { fail(file, "leaders", "answered \(got)\n        wanted   \(want)") }
  }
  // The Olm Keys page, step 9.2c2: every entry lib/hints.lua's keyEntries answered over the same keymap,
  // and each plugin's name as KeyPage writes it out.
  if let page = doc["keyPage"] as? [String: Any], let pairs = doc["keycodes"] as? [[Any]], !pairs.isEmpty {
    let descriptors = (doc["plan"] as? [String: Any])?["descriptors"] as? [String: Any] ?? [:]
    let (made, contexts) = KeyPage.build(keymap: doc["keymap"], values: [:], keycodes: KeymapReader.Keycodes(pairs: pairs),
      descriptors: descriptors)
    let got = KeyPage.lines(KeyPage.entries(made, plan: sheetPlan, contexts: contexts))
    let want = (page["entries"] as? [[String: Any]] ?? []).map {
      [$0["chord"] as? String ?? "", $0["description"] as? String ?? "", $0["owner"] as? String ?? "",
        $0["list"] as? String ?? "-"].joined(separator: "\t")
    }
    if got == want { passed += 1 } else {
      let gotSet = Set(got), wantSet = Set(want)
      fail(file, "key page", "\(got.count) entries against \(want.count), only the app's \(got.filter { !wantSet.contains($0) })\n        only Hammerspoon's \(want.filter { !gotSet.contains($0) })\n        order same: \(got.filter(wantSet.contains) == want.filter(gotSet.contains))")
    }
    if canon(KeyPage.ownerNames) == canon(page["owners"]) { passed += 1 } else {
      fail(file, "key page owners", "KeyPage.ownerNames differs from the recorded names, write them out again")
    }
  }
  for c in doc["cases"] as? [[String: Any]] ?? [] where c["name"] as? String != "built" {
    guard let bound = sheetsBuilt, let name = c["name"] as? String else { continue }
    let got = SheetModel.rows(bound: bound, leader: name, plan: sheetPlan).map {
      rowSpelled(key: $0.key, mods: $0.mods, action: $0.action, description: $0.description, when: $0.when, app: $0.app, owner: $0.owner)
    }
    let want = (c["rows"] as? [[String: Any]] ?? []).filter { $0["owner"] as? String != "apptoggler" }.map {
      rowSpelled(key: $0["key"], mods: $0["mods"], action: $0["action"], description: $0["description"], when: $0["when"],
        app: $0["app"], owner: $0["owner"])
    }
    if got == want { passed += 1 } else {
      fail(file, name + " rows", "answered \(got)\n        wanted   \(want)")
    }
  }
  for c in doc["cases"] as? [[String: Any]] ?? [] {
    let name = c["name"] as? String ?? "?"
    let rows = (c["rows"] as? [[String: Any]] ?? []).map { r in
      SheetModel.Row(key: r["key"] as? String, mods: r["mods"] as? [String], action: r["action"] as? String,
        description: r["description"] as? String, when: r["when"] as? String, group: sheetGroup(r["group"]),
        app: r["app"] as? String, owner: r["owner"] as? String)
    }
    let orders = c["orders"] as? [String: Any] ?? [:]
    let missing = Set(c["missing"] as? [String] ?? [])
    let entries = SheetModel.ownSections(rows, layout: c["layout"] as? [String: Any] ?? [:],
      appInfo: { b in missing.contains(b) ? nil : (name: "App " + b, icon: b) },
      orderOf: { o in o.flatMap { (orders[$0] as? NSNumber).flatMap { CFGetTypeID($0) == CFBooleanGetTypeID() ? nil : $0.doubleValue } } },
      ownOrder: (c["ownOrder"] as? NSNumber)?.doubleValue)
    var got: [[String: Any]] = []
    for entry in entries {
      let live: Bool = { if case .live = entry { return true }; return false }()
      for s in SheetModel.asked(entry) {
        var d: [String: Any] = ["live": live, "title": s.title as Any, "alpha": s.alpha,
          "rows": s.rows.map { r -> [String: Any] in
            var e: [String: Any] = ["badge": kbdRec(r.badge) as Any, "label": r.label]
            e["icon"] = r.icon
            e["when"] = r.when
            return e
          }]
        d["titleAlpha"] = s.titleAlpha
        if s.icons { d["icons"] = true }
        d["columns"] = s.columns
        d["colWidth"] = s.colWidth
        d["iconSize"] = s.iconSize
        if s.title == nil { d["title"] = nil }
        got.append(d)
      }
    }
    if canon(got) == canon(c["sections"]) { passed += 1 } else {
      fail(file, name, "answered \(show(got))\n        wanted   \(show(c["sections"]))")
    }
  }
}

// Step 8.6e3, the held key's engine on the virtual clock test/chordclock.lua runs lib/chordkey.lua on,
// every case's timeline compared line by line.
final class VirtualClock: ChordClock {
  final class Timer: ChordTimer {
    var due: Double, live = true
    let seq: Int, every: Double?, fn: () -> Void
    init(due: Double, seq: Int, every: Double?, fn: @escaping () -> Void) {
      self.due = due; self.seq = seq; self.every = every; self.fn = fn
    }
    func stop() { live = false }
  }
  var now = 0.0
  var seq = 0
  var queue: [Timer] = []
  func make(_ wait: Double, _ every: Double?, _ fn: @escaping () -> Void) -> ChordTimer {
    seq += 1
    let t = Timer(due: now + wait, seq: seq, every: every, fn: fn)
    queue.append(t)
    return t
  }
  func after(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer { make(seconds, nil, fn) }
  func every(_ seconds: Double, _ fn: @escaping () -> Void) -> ChordTimer { make(seconds, seconds, fn) }
  func run(until t: Double) {
    while true {
      var best: Int?
      for (i, q) in queue.enumerated() where q.live && q.due <= t {
        if let b = best, !(q.due < queue[b].due || (q.due == queue[b].due && q.seq < queue[b].seq)) { continue }
        best = i
      }
      guard let b = best else { break }
      let timer = queue.remove(at: b)
      now = max(now, timer.due)
      if let every = timer.every {
        timer.due += every
        queue.append(timer)
      }
      timer.fn()
    }
    now = max(now, t)
  }
}

func chordTimeline(_ c: [String: Any]) -> [String] {
  let clock = VirtualClock()
  var lines: [String] = []
  func note(_ what: String) { lines.append("\(Int((clock.now * 1000 + 0.5).rounded(.down))) \(what)") }
  var secure = false, tapEnabled = true
  let os = c["osRepeat"] as? [String: Any] ?? [:]
  let osDelay = (os["delay"] as? NSNumber)?.doubleValue ?? 0.5
  let osInterval = (os["interval"] as? NSNumber)?.doubleValue ?? 0.083
  let engine = ChordEngine(clock: clock, world: ChordEngine.World(
    post: { code, down, mods in note("post \(code) \(down ? "down" : "up")" + (mods.isEmpty ? "" : " " + mods.joined(separator: "+"))) },
    secureInput: { secure }, tapEnabled: { tapEnabled }, restartTap: { tapEnabled = true },
    log: { note("lost " + $0) }, repeatDelay: { osDelay }, repeatInterval: { osInterval }))
  let settings = c["settings"] as? [String: Any] ?? [:]
  if let v = settings["holdDelay"] as? NSNumber { engine.holdDelay = v.doubleValue }
  if let v = settings["tapThreshold"] as? NSNumber { engine.tapThreshold = v.doubleValue }
  if let v = settings["passthrough"] as? Bool { engine.passthrough = v }
  if let v = settings["repeatMode"] as? String, let m = ChordEngine.RepeatMode(rawValue: v) { engine.repeatMode = m }
  let leader = (c["leader"] as? NSNumber)?.intValue ?? 79
  let cb = c["callbacks"] as? [String: Any] ?? ["onTap": true, "onHold": true, "onHoldEnd": true]
  let bound = c["bound"] as? [String: Any] ?? [:]
  var o = ChordEngine.Options()
  let timing = settings["repeatTiming"] as? [String: Any] ?? [:]
  o.repeatDelay = (timing["delay"] as? NSNumber)?.doubleValue
  o.repeatInterval = (timing["interval"] as? NSNumber)?.doubleValue
  if cb["onTap"] as? Bool == true { o.onTap = { note("tap") } }
  if cb["onHold"] as? Bool == true { o.onHold = { _ in note("hold") } }
  if cb["onHoldEnd"] as? Bool == true { o.onHoldEnd = { _ in note("holdEnd") } }
  o.onKey = { code, _ in
    guard let b = bound[String(code)] as? [String: Any] else { return nil }
    return ({ depth in note("run \(code) " + (depth.map(String.init) ?? "-")) }, b["repeats"] as? Bool == true)
  }
  engine.addKey(leader, o)
  var last = 0.0
  for case let step as [String: Any] in c["script"] as? [Any] ?? [] {
    let at = (step["at"] as? NSNumber)?.doubleValue ?? 0
    clock.run(until: at)
    last = at
    if let s = step["secure"] as? Bool { secure = s }
    if step["tapOff"] as? Bool == true { tapEnabled = false }
    for (field, down) in [("down", true), ("up", false)] {
      guard let which = step[field] else { continue }
      let code = (which as? String) == "leader" ? leader : ((which as? NSNumber)?.intValue ?? 0)
      guard tapEnabled, !secure else { continue }
      let auto = step["auto"] as? Bool == true
      let swallowed = engine.handle(down: down, code: code, flags: Set(step["flags"] as? [String] ?? []),
        autorepeat: auto, fromKeyboard: step["posted"] as? Bool != true)
      note((down ? "down " : "up ") + String(code) + (auto ? " auto" : "") + (swallowed ? " swallow" : " pass"))
    }
  }
  clock.run(until: (c["stop"] as? NSNumber)?.doubleValue ?? (last + 1))
  engine.stop()
  return lines
}

func runChord(_ file: String, _ doc: [String: Any]) {
  for case let c as [String: Any] in (doc["cases"] as? [Any]) ?? [] {
    let name = c["name"] as? String ?? "?"
    let want = c["timeline"] as? [String] ?? []
    let got = chordTimeline(c)
    if got == want { passed += 1; continue }
    let i = (0..<min(want.count, got.count)).first { want[$0] != got[$0] } ?? min(want.count, got.count)
    fail(file, name, "line \(i + 1) wanted \(i < want.count ? want[i] : "nothing"), got \(i < got.count ? got[i] : "nothing")")
  }
}

let runners: [String: (String, [String: Any]) -> Void] = [
  "keys.chord": runChord,
  "calls": runCalls,
  "sheets.model": runSheets,
  "surfaces.data": runSurfaceData,
  "chooser.fielduses": runFieldUses,
  "windowsize.rows": runWindowSize,
  "convert.parts": runConvertParts,
  "arithmetic.rows": runArithmetic,
  "launcher.typedgate": runTypedGate,
  "keepawake.rows": runKeepAwake,
  "menusearch.rows": runMenuSearch,
  "workspaces.model": runWorkspaces,
  "clipboard.model": runClipboard,
  "emoji.model": runEmoji,
  "inputsources.model": runInputSources,
  "textcase.model": runTextCase,
  "displayprofiles.model": runDisplayProfiles,
  "vpn.model": runVpn,
  "wifi.model": runWifi,
  "audio.model": runAudio,
  "volume.model": runVolume,
  "dockautohide.model": runDockModel,
  "capture.model": runCaptureModel,
  "settings.model": runSettingsModel,
  "look": runLook,
  "speedtest.model": runSpeedTestModel,
  "processes.model": runProcessesModel,
  "obsidian.model": runObsidianModel,
  "tmuxsessions.model": runTmuxModel,
  "browsertabs.model": runBrowserTabsModel,
  "config.toml": runConfigToml,
  "config.filesearch": runConfigFilesearch,
  "windows.plan": runWindowPlan,
  "stage.prefix": runPrefix,
  "filesearch.parse": runParse,
  "filesearch.narrows": runNarrows,
  "chooser.geometry": runGeometry,
  "chooser.pane": runPane,
  "sheets.grid": runSheetGrid,
  "toasts": runToasts,
  "rank.order": runOrder,
  "rank.corpus": runCorpus,
  "queryassoc": { runMemory($0, $1, launcher: false) },
  "launcher": { runMemory($0, $1, launcher: true) },
  "launcher.catalog": runCatalog,
  "launcher.memory": runMemory,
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
// WSStore over a scratch file, the file side the model's fixtures cannot reach: an empty start,
// a change keeping what this side does not know, a refusal writing nothing, and a file that will
// not read moved aside rather than written over. Olm Settings renames and deletes through it.
func runWorkspacesStore() {
  let file = "workspaces store"
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("olm-wsstore-\(getpid())")
  try? FileManager.default.removeItem(at: dir)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("layouts.json")
  let store = WSStore(url: url)
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  check("no file reads as an empty one", (try? store.read().get()) == WSModel.emptyFile())
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  let seeded: [String: Any] = ["version": 2, "mine": "kept", "layouts": [
    ["id": "a", "name": "Desk", "extra": 7, "topology": ["internal": true, "externals": 0], "apps": []],
    ["id": "b", "name": "Dev", "topology": ["internal": true, "externals": 1], "apps": []],
    "not a layout"]]
  try? JSONSerialization.data(withJSONObject: seeded).write(to: url)
  check("a rename saves", (try? store.rename(id: "a", to: "  Couch  ").get()) != nil)
  let after = (try? store.read().get()) ?? .null
  check("the name is trimmed", WSModel.get(after, "a")?["name"].string == "Couch", show(after.any))
  check("a field this side does not know is kept", after["mine"].string == "kept" && WSModel.get(after, "a")?["extra"].number == 7)
  check("an entry that is not a layout is kept", after["layouts"].array?.contains(.string("not a layout")) == true)
  if case .failure(.refused(let why)) = store.rename(id: "a", to: "Dev") {
    check("a used name is refused", why == "name already used", why)
  } else {
    check("a used name is refused", false, "it was not")
  }
  check("and nothing was written", WSModel.get((try? store.read().get()) ?? .null, "a")?["name"].string == "Couch")
  check("a delete saves", (try? store.remove(id: "b").get()) != nil && WSModel.get((try? store.read().get()) ?? .null, "b") == nil)
  try? Data("{ not json".utf8).write(to: url)
  if case .failure(.unreadable(let movedTo)) = store.read(), let movedTo {
    check("a file that will not read is moved aside", !FileManager.default.fileExists(atPath: url.path)
      && FileManager.default.fileExists(atPath: movedTo) && movedTo.contains(".corrupt."), movedTo)
  } else {
    check("a file that will not read is moved aside", false, "it was not")
  }
}
runWorkspacesStore()

// The app's Workspaces list over a scratch file, step 6.4b: its rows keyed by what choosing them
// does, a layout that cannot apply here dimmed with its actions pane still open, Delete behind a
// confirm with Cancel first, Rename and an app's Remove written through the store, each popping
// back. A snapshot and an apply touch real windows and are the trial's.
func runWorkspacesList() async {
  let file = "workspaces list"
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("olm-wslist-\(getpid())")
  try? FileManager.default.removeItem(at: dir)
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("layouts.json")
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let far: [String: Any] = ["title": "", "display": "external7", "unit": ["x": 0, "y": 0, "w": 0.5, "h": 1]]
  let seeded: [String: Any] = ["version": 2, "layouts": [
    ["id": "a", "name": "Desk", "taken": "2026-12-02 10:00", "topology": ["internal": true, "externals": 0],
     "apps": [["bundle": "com.apple.Safari", "name": "Safari", "excluded": false, "windows": [[String: Any]]()]]],
    ["id": "b", "name": "Wall", "taken": "2026-12-02 10:00", "topology": ["internal": false, "externals": 7],
     "apps": [["bundle": "com.apple.Notes", "name": "Notes", "excluded": false, "windows": [far]]]]]]
  try? JSONSerialization.data(withJSONObject: seeded).write(to: url)
  let ws = Workspaces(store: WSStore(url: url), log: { _ in })
  let top = (try? await ws.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("New snapshot leads, pinned", top.first?.key == "new" && top.first?.pinned == true, top.map(\.key).description)
  let desk = top.first { $0.key == "layout:a" }, wall = top.first { $0.key == "layout:b" }
  check("a layout that applies is a plain row", desk?.dimmed == false && desk?.inert == false)
  check("one that cannot apply here is dimmed, not inert", wall?.dimmed == true && wall?.inert == false,
    String(describing: wall))
  check("Return on it does nothing", (await ws.choose(Pick(key: "layout:b", query: ""))).isEmpty)
  check("its actions pane still opens", await ws.applies("isLayout", on: Pick(key: "layout:b", query: "")))
  check("New snapshot offers no action", !(await ws.applies("isLayout", on: Pick(key: "new", query: ""))))
  let used = (try? await ws.rows(Query(text: "Desk", generation: 2)))?.rows.first
  check("a used name says so, inert", used?.title == "Name already used" && used?.inert == true)
  let fresh = (try? await ws.rows(Query(text: "Fresh", generation: 3)))?.rows.first
  check("a new name saves under it, a fallback row", fresh?.key == "create:Fresh" && fresh?.fallback == true)
  check("New snapshot pushes its level", await ws.choose(Pick(key: "new", query: "")) == [.push("new")])
  let confirm = await ws.choices("deleteLayout", on: Pick(key: "layout:a", query: ""))
  check("Delete asks first, Cancel leading", confirm.first?.cancel == true && confirm.last?.title == "Delete this layout")
  _ = await ws.run("deleteLayout", on: Pick(key: "layout:b", query: ""), choice: "cancel")
  check("Cancel deletes nothing", (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "b") } != nil)
  if let rename = await ws.pushed("rename:a") {
    let level = await rename.open(query: "")
    check("Rename's field says what is renamed", level.placeholder == "New name for 'Desk'", level.placeholder)
    let row = (try? await rename.rows(Query(text: "Couch", generation: 1)))?.rows.first
    check("a typed name saves", row?.key == "rename:Couch")
    check("saving pops back", await rename.choose(Pick(key: "rename:Couch", query: "Couch")) == [.pop])
    check("and the layout is renamed", (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "a") }?["name"].string == "Couch")
  } else {
    check("Rename pushes its level", false)
  }
  if let apps = await ws.pushed("apps:a") {
    let rows = (try? await apps.rows(Query(text: "", generation: 1)))?.rows ?? []
    check("Apps leads with Back, then each app with its own icon", rows.first?.key == "back"
      && rows.last?.key == "app:com.apple.Safari" && rows.last?.icon == .app("com.apple.Safari"), rows.map(\.key).description)
    check("an app pushes its level", await apps.choose(Pick(key: "app:com.apple.Safari", query: "")) == [.push("com.apple.Safari")])
    if let one = await apps.pushed("com.apple.Safari") {
      let r = (try? await one.rows(Query(text: "", generation: 1)))?.rows ?? []
      check("an included app offers Remove", r.map(\.key) == ["back", "exclude"] && r.last?.title == "Remove 'Safari'")
      check("Remove pops back", await one.choose(Pick(key: "exclude", query: "")) == [.pop])
      let excluded = (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "a") }?["apps"].array?.first?["excluded"]
      check("and the app is excluded", excluded == .bool(true))
    }
  } else {
    check("Apps pushes its level", false)
  }
  _ = await ws.run("deleteLayout", on: Pick(key: "layout:b", query: ""), choice: "delete")
  check("Delete confirmed removes it", (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "b") } == nil)
  // Olm Settings' Remove on a layout's page leaves the app out, its windows kept, and Include takes
  // it back in, since 2026-12-04.
  func safari() -> WSValue? {
    ((try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "a") }?["apps"].array ?? [])
      .first { $0["bundle"].string == "com.apple.Safari" }
  }
  _ = WSStore(url: url).setExcluded(id: "a", bundle: "com.apple.Safari", excluded: false)
  let removed = WSStore(url: url).setExcluded(id: "a", bundle: "com.apple.Safari", excluded: true)
  check("Remove on the page leaves the app out and keeps its windows", (try? removed.get()) != nil
    && safari()?["excluded"] == .bool(true) && safari()?["windows"].array != nil, "\(String(describing: safari()))")
  _ = WSStore(url: url).setExcluded(id: "a", bundle: "com.apple.Safari", excluded: false)
  check("Include takes it back in", safari()?["excluded"] == .bool(false))
  check("an app not in the layout is refused",
    (try? WSStore(url: url).setExcluded(id: "a", bundle: "com.example.none", excluded: true).get()) == nil)
  // Step 6.4e, an app the apply opened.
  check("an opened app with no window yet says so",
    WSModel.status(WSCounts(running: true, live: 0, placed: 0, recorded: 2, opened: true)) == "openedNoWindow")
  check("an opened app placed in part says it was opened",
    WSModel.statusDetail(status: WSModel.status(WSCounts(running: true, live: 1, placed: 1, recorded: 3, opened: true)),
      placed: 1, recorded: 3) == "opened, 1 of 3 windows placed")
  check("an opened app placed in full reads as placed",
    WSModel.status(WSCounts(running: true, live: 2, placed: 2, recorded: 2, opened: true)) == "placed")
  check("an app not opened keeps the shipped words",
    WSModel.status(WSCounts(running: true, live: 0, placed: 0, recorded: 2)) == "noWindow")
  let before = (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "a") }
  check("a layout opens closed apps unless told not to", before.map(WSModel.opensClosed) == true)
  _ = WSStore(url: url).setOpensClosed(id: "a", on: false)
  let after = (try? WSStore(url: url).read().get()).flatMap { WSModel.get($0, "a") }
  check("and the switch is kept on the layout", after.map(WSModel.opensClosed) == false)
}
await runWorkspacesList()

// The clipboard's store and media over a scratch folder, step 6.5b: the history file read and
// written as the Lua store writes it, every field this side does not know kept, a bad file moved
// aside, the media stored where the Lua layer stores them with native previews, the count and the
// frozen bytes trimmed, nothing outside the store ever deleted, and a copy of the real history
// written back changing nothing. A video's frame is the trial's, since no video ships with macOS.
// The list, its preview pane and the paste, step 6.5d, over a scratch history and a pasteboard of
// the check's own, never the one a person copies to, and a stroke that only counts.
@MainActor func runClipboardList() async {
  let file = "clipboard list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-cblist-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  let pb = NSPasteboard(name: NSPasteboard.Name("local.olm.fixtures.paste.\(getpid())"))
  defer {
    pb.releaseGlobally()
    try? fm.removeItem(at: dir)
  }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }

  // The batch's ops, text runs joined, a file or a picture each its own.
  let ops = Paster.ops([.text("a"), .text("b"), .files(["/x"]), .text("c"), .image("/p"), .image("/q")])
  check("a batch joins each run of text", ops == [.text("a\nb"), .files(["/x"]), .text("c"), .image("/p"), .image("/q")], "\(ops)")

  // A paste writes, marks, strokes once a step and calls done, skipping what is gone.
  var strokes: [String] = []
  let paster = Paster(pasteboard: pb, stroke: { strokes.append(pb.string(forType: .string) ?? (pb.types?.first?.rawValue ?? "")) },
    log: { _ in })
  paster.pasteDelay = 0.01
  paster.settleDelay = 0.01
  var done = false
  paster.paste([.text("one"), .text("two"), .image(dir.appendingPathComponent("gone.png").path), .text("three")]) { done = true }
  let until = Date().addingTimeInterval(3)
  while !done, Date() < until { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a batch pastes each step in turn, the missing picture skipped", done && strokes == ["one\ntwo", "three"], "\(strokes)")
  check("every write carries the mark a clipboard manager skips", pb.types?.contains(Paster.mark) == true
    && CBReaders.skipTypes.contains(Paster.mark.rawValue))
  check("its change count is kept", paster.lastWrite == pb.changeCount && paster.ownPastes == 0)
  let a = dir.appendingPathComponent("a.txt")
  try? "a".write(to: a, atomically: true, encoding: .utf8)
  check("a copy of files writes them", paster.write(.files([a.path, "/nowhere/x"]))
    && (pb.readObjects(forClasses: [NSURL.self], options: nil) as? [URL])?.map(\.path) == [a.path])
  check("and none at all writes nothing", !paster.write(.files(["/nowhere/x"])))

  // A pasted file takes the name it was copied with, numbered where the folder already holds it.
  check("a free name counts up past what is taken", CBPasting.freeName("report.txt", ["report 2.txt"], []) == "report 3.txt"
    && CBPasting.freeName(".bashrc", [], []) == ".bashrc 2" && CBPasting.freeName("a.tar.gz", [], []) == "a.tar 2.gz"
    && CBPasting.freeName("name.", [], []) == "name. 2")
  let stage = dir.appendingPathComponent("stage")
  let into = dir.appendingPathComponent("into")
  try? fm.createDirectory(at: into, withIntermediateDirectories: true)
  check("a name the folder does not hold is pasted as it is",
    CBPasting.resolve([(a.path, "a.txt")], folder: into.path, stageDir: stage, maxCopy: 10) == [a.path])
  try? "x".write(to: into.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
  let staged = CBPasting.resolve([(a.path, "a.txt"), (a.path, "a.txt")], folder: into.path, stageDir: stage, maxCopy: 10)
  check("one the folder holds is staged under Finder's next name, twice in one paste counting on",
    staged.map(CBModel.basename) == ["a 2.txt", "a 3.txt"] && staged.allSatisfy { $0.hasPrefix(stage.path) && fm.fileExists(atPath: $0) },
    "\(staged)")
  let frozen = dir.appendingPathComponent("files/1/IMG.png")
  try? fm.createDirectory(at: frozen.deletingLastPathComponent(), withIntermediateDirectories: true)
  try? "p".write(to: frozen, atomically: true, encoding: .utf8)
  let renamed = CBPasting.resolve([(frozen.path, "Screenshot.png")], folder: nil, stageDir: stage, maxCopy: 10)
  check("a frozen copy is pasted under the name it was copied with", renamed.count == 1 && CBModel.basename(renamed[0]) == "Screenshot.png")
  for _ in 0..<(CBPasting.slots + 3) { _ = CBPasting.resolve([(a.path, "b.txt")], folder: nil, stageDir: stage, maxCopy: 10) }
  let slots = (try? fm.contentsOfDirectory(atPath: stage.path))?.count ?? 0
  check("staging keeps the newest slots and no more", slots <= CBPasting.slots + 1, "\(slots)")
  var fileEntry = CBModel.fileEntry([dir.appendingPathComponent("Screenshot.png").path], now: 1)!
  fileEntry.files = [CBFile(path: dir.appendingPathComponent("Screenshot.png").path, stored: frozen.path)]
  if case .files(let paths) = CBPasting.pasted(fileEntry, media: CBMedia(dataDir: dir), folder: nil) {
    check("a file whose original is gone pastes from its frozen copy", paths.count == 1 && CBModel.basename(paths[0]) == "Screenshot.png")
  } else {
    fail(file, "a file entry pastes its files", "nothing")
  }

  // The list over a history of its own.
  let home = CBStore(dir: dir.appendingPathComponent("history"))
  _ = await home.add(CBModel.textEntry("first text", now: 100), now: 100)
  _ = await home.add(CBModel.readText("https://example.com", now: 101)!, now: 101)
  _ = await home.add(CBModel.textEntry("#ff000080", now: 102), now: 102)
  _ = await home.add(CBModel.textEntry("newest words", now: 103), now: 103)
  final class Notes: @unchecked Sendable {
    let q = DispatchQueue(label: "notes")
    var list: [String] = []
  }
  let notes = Notes()
  let list = Clipboard(store: home, cache: dir.appendingPathComponent("cache"), notify: { text in
    notes.q.sync { notes.list.append(text) }
  }, folder: { nil })
  let level = await list.open(query: "")
  check("the list reads Search clipboard and keeps 200 rows", level.placeholder == "Search clipboard" && level.rowLimit == 200)
  var answer = try? await list.rows(Query(text: "", generation: 1))
  check("its rows are the history newest first", answer?.rows.map(\.title) == ["newest words", "#ff000080", "https://example.com", "first text"],
    "\(answer?.rows.map(\.title) ?? [])")
  check("a row names its kind, a url its link and a colour its chip",
    answer?.rows[2].icon == .symbol("link") && answer?.rows[0].icon == .symbol("doc.text")
    && { if case .picture(let p) = answer?.rows[1].icon { return fm.fileExists(atPath: p) } else { return false } }())
  answer = try? await list.rows(Query(text: "url exam", generation: 2))
  check("a kind word keeps one kind and ranks the rest", answer?.rows.map(\.title) == ["https://example.com"] && answer?.rankText == "exam",
    "\(answer?.rows.map(\.title) ?? []) \(answer?.rankText ?? "-")")
  answer = try? await list.rows(Query(text: "", generation: 3))
  let keys = answer?.rows.map(\.key) ?? []
  var effects = await list.choose(Pick(key: keys[3], query: ""))
  check("Return pastes the row once the list hides", effects == [.hide, .paste([.text("first text")])], "\(effects)")
  check("and floats it to the top", (try? home.read().get())?.first?.text == "first text")
  answer = try? await list.rows(Query(text: "", generation: 4))
  let now = answer?.rows.map(\.key) ?? []
  _ = await list.run("appendSelected", on: Pick(key: now[2], query: ""))
  _ = await list.run("appendSelected", on: Pick(key: now[0], query: ""))
  answer = try? await list.rows(Query(text: "", generation: 5))
  check("a row in the batch wears its place", answer?.rows[2].icon == .symbol("1.circle") && answer?.rows[0].icon == .symbol("2.circle"))
  let marked = await list.preview(Pick(key: now[2], query: ""))
  check("and the pane says it", marked?.sheet?.facts.contains("#1 APPENDED") == true, marked?.sheet?.facts ?? "-")
  effects = await list.choose(Pick(key: now[1], query: ""))
  check("Return pastes the batch in its order", effects == [.hide, .paste([.text("#ff000080"), .text("first text")])], "\(effects)")
  answer = try? await list.rows(Query(text: "", generation: 6))
  check("the batch is gone once pasted", answer?.rows.allSatisfy { if case .symbol(let s) = $0.icon { return !s.hasSuffix(".circle") } else { return true } } == true)
  effects = await list.run("copySelected", on: Pick(key: answer!.rows[3].key, query: ""))
  check("Copy writes and pastes nothing", effects == [.hide, .copy(.text(answer!.rows[3].title))], "\(effects)")
  let colour = answer!.rows.first { $0.title == "#ff000080" }!.key
  let sheet = await list.preview(Pick(key: colour, query: ""))?.sheet
  if let sheet, case .swatch(let r, _, _, let al) = sheet.blocks.last {
    check("a colour previews its forms over a swatch", r == 1 && abs(al - 128.0 / 255) < 0.01 && sheet.facts.hasPrefix("COLOR"), sheet.facts)
  } else {
    fail(file, "a colour previews a swatch", "\(String(describing: sheet))")
  }
  _ = await list.run("deleteSelected", on: Pick(key: colour, query: ""))
  check("Delete takes the row", (try? home.read().get())?.contains { $0.text == "#ff000080" } == false)

  // Manage History, pushed over the list.
  effects = await list.run("manageHistory", on: Pick(key: colour, query: ""))
  check("Manage History pushes its page", effects == [.push("prune")])
  guard let prune = await list.pushed("prune") else { return fail(file, "the page is a list", "nil") }
  let ranking = await prune.open(query: "").ranking
  check("its field is a duration in the source's order", ranking == .source)
  let none = Pick(key: "", query: "")
  let gateA = await prune.applies("clipboardHistoryList", on: none), word = await prune.label("insertSelected", on: none)
  let gateB = await list.applies("clipboardManagingHistory", on: none)
  check("its gates and its Return's word are the page's", !gateA && word == "Delete" && !gateB)
  let pruneRows = (try? await prune.rows(Query(text: "1", generation: 1)))?.rows ?? []
  let newest = pruneRows.first { $0.title.lowercased().contains("newest") && !$0.inert }
  check("a count offers its rows", newest != nil, "\(pruneRows.map(\.title))")
  if let newest {
    let before = (try? home.read().get())?.count ?? 0
    effects = await prune.choose(Pick(key: newest.key, query: "1"))
    let after = (try? home.read().get())?.count ?? 0
    check("choosing one deletes its slice and stays", effects == [.rows(hold: true), .refreshPreview] && after == before - 1,
      "\(before) \(after) \(effects)")
    let said = notes.q.sync { notes.list }
    check("and says what went", said.first?.hasPrefix("Deleted the 1 newest") == true, "\(said)")
    let pv = await prune.preview(Pick(key: newest.key, query: "1"))
    check("its pane says the slice", pv?.sheet?.facts.contains("1 OF") == true, pv?.sheet?.facts ?? "-")
  }
  let leave = await prune.run("leaveManageHistory", on: none), again = await prune.run("manageHistory", on: none)
  check("m and Back to History leave the page", leave == [.pop] && again == [.pop])

  // The sheet laid out with the recorded pane tokens, the facts flush right on the header line.
  if let data = try? Data(contentsOf: root.appendingPathComponent("chooser/pane.json")),
    let doc = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let T = PaneTokens((doc["tokens"] as? [String: Any])?["dark"]) {
    let preview = OlmKit.Preview(name: "x", sheet: .init(source: "Safari", facts: "Text  ·  2 chars  ·  now",
      blocks: [.text("hi"), .swatch(red: 1, green: 0, blue: 0, alpha: 0.5)]))
    let paint = PanePainter.paint(preview, frame: PaneFrame(w: 400, h: 300), tokens: T, measure: PaneMeasure())
    let texts = paint.items.compactMap { if case .text(let t) = $0 { return t } else { return nil } }
    let facts = texts.first { $0.string.hasPrefix("Text") }, name = texts.first { $0.string == "Safari" }
    check("the header has the app's name at the left and the facts flush right",
      facts?.align == "right" && name != nil && name!.frame.x < facts!.frame.x && abs(facts!.frame.y - name!.frame.y) < 1)
    let fills = paint.items.compactMap { if case .fill(let r, _, let c) = $0 { return (r, c) } else { return nil } }
    check("a translucent swatch stands on a checkerboard", fills.count > 2 && fills.last?.1 == PaneColor(red: 1, green: 0, blue: 0, alpha: 0.5))
    check("and fills the pane under the text", (fills.last.map { $0.0.y + $0.0.h } ?? 0) <= 300 && (fills.last?.0.h ?? 0) > 100,
      "\(fills.last.map { "\($0.0)" } ?? "-")")
  } else {
    fail(file, "the pane tokens", "chooser/pane.json has none")
  }
}

// Append Copy and Paste Next, step 6.5e, over a scratch history and a fake engine that records
// what it was asked to do, the clock and the app in front the check's own.
@MainActor final class FakeEngine: CBInserting {
  var written: [Pasted] = []
  var pasted: [Pasted] = []
  var inserted: [String] = []
  var takesText = true
  var selection: String?
  var copied: String?
  var restoredTo: [CBInserting.Snapshot] = []
  var isReading = false
  var ownPastes = 0
  var settle: [() -> Void] = []
  func write(_ item: Pasted) -> Bool { written.append(item); return true }
  func paste(_ item: Pasted, restoreTo: Snapshot?, quiet: Double?, settled: (@MainActor () -> Void)?) -> Bool {
    pasted.append(item)
    if let restoreTo { restoredTo.append(restoreTo) }
    if let settled { settle.append(settled) }
    return true
  }
  func insertText(_ text: String) -> Bool {
    guard takesText else { return false }
    inserted.append(text)
    return true
  }
  func readSelection() -> String? { selection }
  func copySelection(_ done: @escaping @MainActor (String?) -> Void) { done(copied) }
  func snapshot() -> Snapshot { [["public.utf8-plain-text": Data("before".utf8)]] }
}

@MainActor func runClipboardSession() async {
  let file = "clipboard session"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-cbsession-\(getpid())")
  try? fm.removeItem(at: dir)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let store = CBStore(dir: dir)
  let engine = FakeEngine()
  var said: [String] = []
  var front = "com.example.notes"
  var now = 1000.0
  let session = CBSession(store: store, engine: engine, notify: { said.append($0) }, frontmost: { front }, clock: { now })
  func texts() -> [String] { ((try? store.read().get()) ?? []).map { $0.text ?? "" } }
  func settleAll() {
    while !engine.settle.isEmpty { engine.settle.removeFirst()() }
  }

  // Append Copy.
  engine.selection = nil
  engine.copied = nil
  session.appendCopy()
  check("nothing selected says so and stores nothing", said.last == "Nothing selected" && texts().isEmpty, "\(said)")
  engine.selection = "alpha"
  session.appendCopy()
  for _ in 0..<50 where said.last != "Append started" { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a first append starts an entry as a copy would", said.last == "Append started" && texts() == ["alpha"]
    && engine.written.last == .text("alpha"), "\(said) \(texts())")
  check("stamped with the app in front", ((try? store.read().get()) ?? []).first?.sourceApp == front)
  engine.selection = nil
  engine.copied = "beta"
  session.appendCopy()
  check("the next glues on with a newline, read by Command and C where the field does not answer",
    said.last == "Appended, 2 pieces" && texts() == ["alpha\nbeta"] && engine.written.last == .text("alpha\nbeta"), "\(said) \(texts())")
  check("the list's row says its pieces", session.accumulator()?.pieces == 2)
  _ = await store.add(CBModel.textEntry("copied by hand", now: 1001), now: 1001)
  engine.copied = "gamma"
  let before = said.count
  session.appendCopy()
  for _ in 0..<50 where said.count == before { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("an entry the append did not make is never grown", texts().prefix(2) == ["gamma", "copied by hand"], "\(texts())")
  session.noteCapture(CBModel.key(CBModel.textEntry("copied by hand", now: 1)))
  check("a genuine copy ends the accumulation", session.accumulator() == nil)
  engine.copied = "delta"
  let heard = said.count
  session.appendCopy()
  for _ in 0..<50 where said.count == heard { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("and a copy that is no longer the newest gives a new entry", texts().first == "delta", "\(texts())")

  // Paste Next. History now delta, gamma, copied by hand, alpha beta.
  said = []
  session.pasteNext()
  session.pasteNext()
  check("each press inserts the next entry from the newest", engine.inserted == ["delta", "gamma"]
    && said == ["1 of 4, 5 chars", "2 of 4, 5 chars"], "\(engine.inserted) \(said)")
  check("and reorders nothing", texts().first == "delta")
  front = "com.example.other"
  session.pasteNext()
  check("another app in front starts over", engine.inserted.last == "delta", "\(engine.inserted)")
  now += 11
  session.pasteNext()
  check("so do ten idle seconds", engine.inserted.last == "delta")
  session.pasteNext()
  session.userPasted()
  session.pasteNext()
  check("and a plain Command and V", engine.inserted.suffix(2) == ["gamma", "delta"], "\(engine.inserted)")
  engine.ownPastes = 1
  session.pasteNext()
  session.userPasted()
  session.pasteNext()
  engine.ownPastes = 0
  check("but not one of the engine's own", engine.inserted.suffix(2) == ["gamma", "copied by hand"], "\(engine.inserted)")
  session.pasteNext()
  said = []
  session.pasteNext()
  check("the end of the history says so and stops", said == ["End of history"] && engine.inserted.last == "alpha\nbeta", "\(said)")

  // A field that refuses direct text is pasted into, the clipboard put back once quiet, and a
  // press inside an unsettled paste queued.
  engine.takesText = false
  session.resetSequence()
  session.pasteNext()
  session.pasteNext()
  check("a field refusing text is pasted into, putting back the clipboard the walk began with",
    engine.pasted == [.text("delta")] && engine.restoredTo.last == [["public.utf8-plain-text": Data("before".utf8)]],
    "\(engine.pasted)")
  settleAll()
  for _ in 0..<60 where engine.pasted.count < 2 { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("and the press heard while it settled pastes after it", engine.pasted == [.text("delta"), .text("gamma")], "\(engine.pasted)")
  settleAll()
  check("every step's message names what it handed over", CBSession.describe(CBModel.fileEntry(["/a/b.png"], now: 1)!) == "file b.png")

  // The real engine's restore, on a pasteboard of the check's own.
  let pb = NSPasteboard(name: NSPasteboard.Name("local.olm.fixtures.restore.\(getpid())"))
  defer { pb.releaseGlobally() }
  pb.clearContents()
  pb.setString("what was there", forType: .string)
  let paster = Paster(pasteboard: pb, stroke: {}, log: { _ in })
  paster.pasteDelay = 0.01
  paster.settleDelay = 0.01
  let snap = paster.snapshot()
  var settled = false
  _ = paster.paste(.text("pasted"), restoreTo: snap, quiet: 0.02) { settled = true }
  for _ in 0..<100 where !(settled && pb.string(forType: .string) == "what was there") {
    try? await Task.sleep(nanoseconds: 10_000_000)
  }
  check("a paste puts the clipboard back once quiet, marked so no manager records it",
    pb.string(forType: .string) == "what was there" && pb.types?.contains(Paster.mark) == true, pb.string(forType: .string) ?? "-")
  settled = false
  _ = paster.paste(.text("pasted"), restoreTo: snap, quiet: 0.05) { settled = true }
  for _ in 0..<100 where !settled { try? await Task.sleep(nanoseconds: 10_000_000) }
  pb.clearContents()
  pb.setString("a real copy", forType: .string)
  try? await Task.sleep(nanoseconds: 150_000_000)
  check("but never over a copy that landed first", pb.string(forType: .string) == "a real copy", pb.string(forType: .string) ?? "-")
}

// The readers, the monitor and the shadow's match, step 6.5c, over a pasteboard of the check's own,
// never the one a person copies to.
@MainActor func runClipboardReaders() {
  let file = "clipboard readers"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-cbread-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  let pb = NSPasteboard(name: NSPasteboard.Name("local.olm.fixtures.clipboard.\(getpid())"))
  defer {
    pb.releaseGlobally()
    try? fm.removeItem(at: dir)
  }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  func entry(_ c: CBCapture) -> CBEntry? {
    if case .entry(let e, _) = c { return e }
    return nil
  }
  func describe(_ c: CBCapture) -> String {
    switch c {
    case .skipped(let m): return "skipped \(m)"
    case .nothing(let k): return "nothing \(k ?? "-")"
    case .entry(let e, let img): return "\(e.kind) \(e.title ?? "") \(e.paths ?? []) image \(img?.count ?? 0)"
    }
  }
  func png(_ w: Int, _ h: Int) -> Data {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // look-exempt, the pixels of a test picture, never drawn on screen
    ctx.setFillColor(CGColor(red: 0.8, green: 0.4, blue: 0.2, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let out = NSMutableData()
    let d = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
    return out as Data
  }
  func read(_ canOpen: @escaping (String) -> Bool = CBReaders.openable) -> CBCapture {
    CBReaders.read(pb, now: 500, canOpen: canOpen)
  }

  // Text, and an address copied as text.
  pb.clearContents()
  pb.setString("hello  world", forType: .string)
  var c = read()
  check("text is a text entry", entry(c)?.kind == "text" && entry(c)?.text == "hello  world" && entry(c)?.ts == 500, describe(c))
  pb.clearContents()
  pb.setString("  https://example.com/a?b=1 \n", forType: .string)
  c = read()
  check("a bare address copied as text is a url", entry(c)?.kind == "url" && entry(c)?.text == "https://example.com/a?b=1", describe(c))
  pb.clearContents()
  pb.setString(" \n\t", forType: .string)
  c = read()
  if case .nothing("text") = c { passed += 1 } else { fail(file, "only whitespace is nothing", describe(c)) }

  // A url object.
  pb.clearContents()
  pb.writeObjects([URL(string: "https://example.org/x")! as NSURL])
  c = read()
  check("a url on the pasteboard is a url entry", entry(c)?.kind == "url" && entry(c)?.text == "https://example.org/x", describe(c))

  // Files, a folder, and several at once in their order.
  let a = dir.appendingPathComponent("a note.txt"), b = dir.appendingPathComponent("b.txt")
  let folder = dir.appendingPathComponent("folder")
  try? "a".write(to: a, atomically: true, encoding: .utf8)
  try? "b".write(to: b, atomically: true, encoding: .utf8)
  try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
  pb.clearContents()
  pb.writeObjects([a as NSURL, b as NSURL])
  c = read()
  check("a copy of two files is one file entry naming both", entry(c)?.kind == "file" && entry(c)?.paths == [a.path, b.path]
    && entry(c)?.title == "a note.txt  +1" && entry(c)?.preview == "2 files", describe(c))
  pb.clearContents()
  pb.writeObjects([URL(fileURLWithPath: folder.path, isDirectory: true) as NSURL])
  c = read()
  check("a folder is a file entry with no trailing slash", entry(c)?.paths == [folder.path], describe(c))

  // An image, with its bytes only when asked.
  pb.clearContents()
  pb.setData(png(6, 4), forType: .png)
  c = read()
  if case .entry(let e, let img) = c {
    check("an image is an image entry of its size", e.kind == "image" && e.w == 6 && e.h == 4 && e.title == "Image 6x4", describe(c))
    check("with its png bytes", img.flatMap { NSImage(data: $0) }?.size == NSSize(width: 6, height: 4))
  } else {
    fail(file, "an image is an image entry", describe(c))
  }
  if case .entry(_, let img) = CBReaders.read(pb, now: 500, withImage: false) {
    check("and none when not asked", img == nil)
  } else {
    fail(file, "an image read without its bytes", "no entry")
  }

  // A Universal Clipboard copy, a spool file this process may not open beside the image.
  let spool = dir.appendingPathComponent("IMG_0042.HEIC")
  try? png(3, 3).write(to: spool)
  pb.clearContents()
  pb.writeObjects([spool as NSURL])
  pb.addTypes([.png], owner: nil)
  pb.setData(png(3, 3), forType: .png)
  c = read { _ in false }
  check("a spool file that will not open steps aside for the image, keeping its name",
    entry(c)?.kind == "image" && entry(c)?.title == "IMG_0042.HEIC", describe(c))
  c = read()
  check("a file that opens stays a file beside an image", entry(c)?.kind == "file" && entry(c)?.paths == [spool.path], describe(c))
  let shared = dir.appendingPathComponent("Group Containers/group.com.apple.coreservices.useractivityd/shared-pasteboard/items/A/Shot.png")
  try? FileManager.default.createDirectory(at: shared.deletingLastPathComponent(), withIntermediateDirectories: true)
  try? png(3, 3).write(to: shared)
  pb.clearContents()
  pb.writeObjects([shared as NSURL])
  pb.addTypes([.png], owner: nil)
  pb.setData(png(3, 3), forType: .png)
  c = read()
  check("a file in Universal Clipboard's spool is its image even where this process opens it, as Hammerspoon records it",
    entry(c)?.kind == "image" && entry(c)?.title == "Shot.png", describe(c))

  // A concealed copy is refused before anything is read.
  for mark in CBReaders.skipTypes {
    pb.clearContents()
    pb.declareTypes([.string, NSPasteboard.PasteboardType(mark)], owner: nil)
    pb.setString("secret", forType: .string)
    c = read()
    if case .skipped(mark) = c { passed += 1 } else { fail(file, "\(mark) is skipped", describe(c)) }
  }
  pb.clearContents()
  c = read()
  if case .nothing(nil) = c { passed += 1 } else { fail(file, "an empty pasteboard is nothing", describe(c)) }

  // The monitor reads only a moved count, and not one it is told to leave.
  var heard: [(String, Int)] = []
  let monitor = CBMonitor(pasteboard: pb, withImage: false) { capture, _, count in
    heard.append((entry(capture)?.text ?? describe(capture), count))
  }
  monitor.start()
  monitor.poll()
  check("the monitor leaves what was there before it started", heard.isEmpty)
  pb.clearContents()
  pb.setString("copied", forType: .string)
  monitor.poll()
  monitor.poll()
  check("a change is read once, with its count", heard.count == 1 && heard.first?.0 == "copied" && heard.first?.1 == pb.changeCount,
    "\(heard)")
  monitor.ignore = { _ in true }
  pb.clearContents()
  pb.setString("ours", forType: .string)
  monitor.poll()
  check("a change it is told to ignore is not read", heard.count == 1)
  monitor.stop()
  check("stop stops", !monitor.running)

  // The shadow's match.
  func stored(_ e: CBEntry, ts: Int) -> CBEntry {
    var h = e
    h.ts = ts
    h.key = CBModel.key(e)
    return h
  }
  let t = CBModel.textEntry("copied text", now: 1000)
  let other = stored(CBModel.textEntry("else", now: 990), ts: 990)
  check("the entry stored by the copy is the same", CBShadow.match(t, in: [stored(t, ts: 1000), other]) == .same)
  check("one a second late is the same", CBShadow.match(t, in: [stored(t, ts: 1001)]) == .same)
  check("one not refreshed is stale", CBShadow.match(t, in: [other, stored(t, ts: 900)]) == .stale(900))
  check("none is missing", CBShadow.match(t, in: [other]) == .missing)
  var retitled = stored(t, ts: 1000)
  retitled.title = "other"
  check("a differing field is named with both values",
    CBShadow.match(t, in: [retitled]) == .differs(["title": ["copied text", "other"]]))
  let img = CBModel.imageEntry(w: 10, h: 20, name: nil, now: 1000)
  var storedImg = img
  storedImg.size = 4096
  storedImg.full = "/x/img-1.png"
  check("an image is matched by time and size, its stored bytes not compared", CBShadow.match(img, in: [storedImg]) == .same)
  var oldImg = storedImg
  oldImg.ts = 900
  check("an image from long before is missing", CBShadow.match(img, in: [oldImg]) == .missing)
  var files = stored(CBModel.fileEntry([a.path], now: 1000)!, ts: 1000)
  files.paths = nil
  files.files = [CBFile(path: a.path, size: 1)]
  check("a stored file entry is matched by the paths in its files", CBShadow.match(CBModel.fileEntry([a.path], now: 1000)!, in: [files]) == .same)
  let h = CBShadow.keyHash(t)
  check("the key is logged as a short hash", h?.count == 16 && h == CBShadow.keyHash(t) && h != CBShadow.keyHash(other) && CBShadow.keyHash(img) == nil)

  // The shadow reads the history and never moves it.
  let bad = CBStore(dir: dir.appendingPathComponent("bad"))
  try? fm.createDirectory(at: bad.dir, withIntermediateDirectories: true)
  try? Data("{ not json".utf8).write(to: bad.url)
  check("peek answers nil for a bad file and leaves it where it is", bad.peek() == nil && fm.fileExists(atPath: bad.url.path))
  check("and an empty history where there is no file", CBStore(dir: dir.appendingPathComponent("none")).peek()?.isEmpty == true)

  // The counts, the history read after a wait.
  let home = CBStore(dir: dir.appendingPathComponent("shadow"))
  try? fm.createDirectory(at: home.dir, withIntermediateDirectories: true)
  let doc: [String: Any] = ["schema": 2, "items": [stored(t, ts: 1000).json]]
  try? JSONSerialization.data(withJSONObject: doc).write(to: home.url)
  let shadow = CBShadow(log: nil, store: home, delays: [0, 0.05])
  shadow.copied(.entry(t, image: nil), sourceApp: "com.example", count: 7)
  shadow.copied(.entry(CBModel.textEntry("never stored", now: 1000), image: nil), sourceApp: nil, count: 8)
  shadow.copied(.skipped(CBReaders.skipTypes[0]), sourceApp: nil, count: 9)
  shadow.copied(.nothing("text"), sourceApp: nil, count: 10)
  let until = Date().addingTimeInterval(2)
  while Date() < until, shadow.current.same + shadow.current.missing < 2 { usleep(10_000) }
  let n = shadow.current
  check("the counts say what each copy came to", n.copies == 2 && n.same == 1 && n.differs == 0 && n.stale == 0 && n.missing == 1
    && n.skipped == 1 && n.nothing == 1, "\(n)")
}

func runClipboardStore() async {
  let file = "clipboard store"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-cbstore-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  func json(_ url: URL) -> [String: Any]? {
    (try? Data(contentsOf: url)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
  }
  func texts(_ store: CBStore) -> String {
    ((try? store.read().get()) ?? []).map { $0.text ?? $0.kind }.joined(separator: ",")
  }
  func pixels(_ path: String?) -> Int {
    guard let path, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] else { return 0 }
    return max((p[kCGImagePropertyPixelWidth] as? Int) ?? 0, (p[kCGImagePropertyPixelHeight] as? Int) ?? 0)
  }
  func png(_ w: Int, _ h: Int) -> Data {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // look-exempt, the pixels of a test picture, never drawn on screen
    ctx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let out = NSMutableData()
    let d = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
    return out as Data
  }

  // The file itself.
  let home = dir.appendingPathComponent("history")
  let store = CBStore(dir: home)
  check("no file reads as an empty history", (try? store.read().get())?.isEmpty == true)
  _ = await store.add(CBModel.textEntry("one", now: 100), now: 100)
  _ = await store.add(CBModel.textEntry("two", now: 101), now: 101)
  let again = try? await store.add(CBModel.textEntry("one", now: 102), now: 102).get()
  check("a copy already there moves to the front", texts(store) == "one,two", texts(store))
  check("with the new time", again?.ts == 102 && (try? store.read().get())?.first?.ts == 102)
  let top = json(store.url)
  check("the file is schema 2 with its items", (top?["schema"] as? Int) == 2 && (top?["items"] as? [Any])?.count == 2)
  check("each entry keeps its key", ((top?["items"] as? [[String: Any]])?.first?["_key"] as? String) == "text\u{1F}one")

  var seeded = json(store.url) ?? [:]
  seeded["mine"] = "kept"
  var items = seeded["items"] as? [[String: Any]] ?? []
  items[0]["custom"] = 7
  items.append(["kind": "file", "ts": 50, "title": "a.txt", "files": [["path": "/nowhere/a.txt", "size": 3, "later": true]]])
  seeded["items"] = items
  try? JSONSerialization.data(withJSONObject: seeded).write(to: store.url)
  _ = await store.add(CBModel.textEntry("three", now: 103), now: 103)
  let kept = json(store.url)
  let keptItems = kept?["items"] as? [[String: Any]] ?? []
  check("a field this side does not know is kept", kept?["mine"] as? String == "kept"
    && keptItems.first(where: { $0["text"] as? String == "one" })?["custom"] as? Int == 7)
  check("a file's field this side does not know is kept",
    ((keptItems.last?["files"] as? [[String: Any]])?.first?["later"] as? Bool) == true, "\(keptItems.last ?? [:])")

  seeded = json(store.url) ?? [:]
  items = seeded["items"] as? [[String: Any]] ?? []
  items.append(["kind": "text", "text": "three", "ts": 1, "_key": "stale"])
  seeded["items"] = items
  try? JSONSerialization.data(withJSONObject: seeded).write(to: store.url)
  check("a read drops the older copy sharing a key", texts(store) == "three,one,two,file", texts(store))
  check("and writes the file without it", (json(store.url)?["items"] as? [Any])?.count == 4)

  // An entry as the list holds it, its key on it.
  func held(_ text: String) -> CBEntry {
    var e = CBModel.textEntry(text, now: 0)
    e.key = CBModel.key(e)
    return e
  }
  _ = store.replaceText(held("two"), with: CBModel.textEntry("one", now: 104))
  check("text grown into another entry's drops that one", texts(store) == "three,one,file", texts(store))
  _ = store.remove(held("three"))
  check("Delete takes one entry", texts(store) == "one,file", texts(store))
  check("Manage History takes a slice in one write", (try? store.removeWhere { e, _ in e.kind == "file" }.get()) == 1
    && texts(store) == "one")

  try? Data("{ not json".utf8).write(to: store.url)
  if case .failure(.unreadable(let movedTo)) = store.read(), let movedTo {
    check("a file that will not read is moved aside", !fm.fileExists(atPath: store.url.path)
      && fm.fileExists(atPath: movedTo) && movedTo.contains(".corrupt."), movedTo)
    try? fm.removeItem(atPath: movedTo)
  } else {
    check("a file that will not read is moved aside", false, "it was not")
  }
  try? JSONSerialization.data(withJSONObject: ["schema": 1, "items": []]).write(to: store.url)
  if case .failure(.unreadable(let movedTo)) = store.read(), let movedTo {
    check("a file of another schema is moved aside too", (json(URL(fileURLWithPath: movedTo))?["schema"] as? Int) == 1)
    try? fm.removeItem(atPath: movedTo)
  } else {
    check("a file of another schema is moved aside too", false, "it was not")
  }
  check("and the next change starts a fresh file", (try? await store.add(CBModel.textEntry("fresh", now: 105), now: 105).get()) != nil
    && texts(store) == "fresh")

  // Media.
  let img = try? await store.add(CBModel.imageEntry(w: 800, h: 600, name: nil, now: 106), image: png(800, 600), now: 106).get()
  check("an image is kept as a png beside the history", img?.full.map { $0.hasPrefix(home.path + "/img-106-") && $0.hasSuffix(".png") } == true
    && pixels(img?.full) == 800, img?.full ?? "none")
  check("its thumbnail is 64 on its longer side, under thumbs", pixels(img?.thumb) == 64 && img?.thumb?.contains("/thumbs/thumb-106-") == true)
  check("its preview is 500 on its longer side", pixels(img?.prev) == 500 && img?.prev?.contains("/prev-106-") == true)
  check("its size is the full copy's", img?.size == (try? fm.attributesOfItem(atPath: img?.full ?? ""))?[.size] as? Int)

  let src = dir.appendingPathComponent("src")
  try? fm.createDirectory(at: src.appendingPathComponent("folder"), withIntermediateDirectories: true)
  try? Data("hello".utf8).write(to: src.appendingPathComponent("note.txt"))
  try? png(1200, 300).write(to: src.appendingPathComponent("shot.png"))
  let pdf = src.appendingPathComponent("doc.pdf")
  var box = CGRect(x: 0, y: 0, width: 612, height: 792)
  if let ctx = CGContext(pdf as CFURL, mediaBox: &box, nil) {
    ctx.beginPDFPage(nil)
    ctx.fill(CGRect(x: 100, y: 100, width: 200, height: 200))
    ctx.endPDFPage()
    ctx.closePDF()
  }
  let paths = ["note.txt", "shot.png", "doc.pdf", "folder"].map { src.appendingPathComponent($0).path }
  let filesEntry = try? await store.add(CBModel.fileEntry(paths, now: 107)!, now: 107).get()
  let els = filesEntry?.files ?? []
  check("a small file is frozen into a folder of its own, its name kept", els.first?.stored.map {
    $0.hasPrefix(home.path + "/files/107-") && $0.hasSuffix("/note.txt") && (try? String(contentsOfFile: $0, encoding: .utf8)) == "hello"
  } == true, els.first?.stored ?? "none")
  check("a text file gets no preview", els.first?.prev == nil && els.first?.size == 5)
  check("a picture's preview is drawn natively", pixels(els.count > 1 ? els[1].prev : nil) == 500
    && (els.count > 1 ? els[1].prev : nil)?.contains("/files/prev-107-") == true)
  check("a pdf's first page is drawn", pixels(els.count > 2 ? els[2].prev : nil) == 500)
  check("a folder is linked", els.count > 3 && els[3].isDir == true && els[3].stored == nil)
  check("the entry's size is its files'", filesEntry?.size == els.reduce(0) { $0 + ($1.size ?? 0) })
  check("a second copy of the same files stores nothing new",
    (try? await store.add(CBModel.fileEntry(paths, now: 108)!, now: 108).get())?.files?.first?.stored == els.first?.stored
    && ((try? fm.contentsOfDirectory(atPath: home.appendingPathComponent("files").path)) ?? []).filter { $0.hasPrefix("108-") }.isEmpty)

  var small = CBLimits()
  small.maxFileSnapshot = 4
  let linked = await CBMedia(dataDir: home, limits: small).ingest(CBModel.fileEntry(paths, now: 109)!, now: 109)
  check("a file over the limit is linked", linked.files?.first?.stored == nil && linked.files?.first?.size == 5)

  // Trimming.
  var three = CBLimits()
  three.maxEntries = 3
  let counted = CBStore(dir: dir.appendingPathComponent("counted"), limits: three)
  for i in 1...5 { _ = await counted.add(CBModel.textEntry("t\(i)", now: i), now: i) }
  check("the count keeps the newest", texts(counted) == "t5,t4,t3", texts(counted))

  var tight = CBLimits()
  tight.maxSnapshotBytes = 1
  let budget = CBStore(dir: dir.appendingPathComponent("budget"))
  let oldImage = try? await budget.add(CBModel.imageEntry(w: 10, h: 10, name: nil, now: 1), image: png(10, 10), now: 1).get()
  let oldFile = try? await budget.add(CBModel.fileEntry([paths[0]], now: 2)!, now: 2).get()
  let squeezed = CBStore(dir: budget.dir, limits: tight)
  _ = await squeezed.add(CBModel.textEntry("new", now: 3), now: 3)
  let after = (try? squeezed.read().get()) ?? []
  check("over the byte budget an image leaves whole", !after.contains { $0.kind == "image" }
    && !fm.fileExists(atPath: oldImage?.full ?? "/") && !fm.fileExists(atPath: oldImage?.thumb ?? "/"))
  let demoted = after.first { $0.kind == "file" }?.files?.first
  check("and a file demotes to a link, keeping its row", demoted?.stored == nil && demoted?.path == paths[0]
    && !fm.fileExists(atPath: oldFile?.files?.first?.stored ?? "/")
    && !fm.fileExists(atPath: URL(fileURLWithPath: oldFile?.files?.first?.stored ?? "/").deletingLastPathComponent().path))

  // Nothing outside the store is deleted.
  let outside = dir.appendingPathComponent("mine.png")
  try? png(4, 4).write(to: outside)
  var foreign = CBModel.imageEntry(w: 4, h: 4, name: nil, now: 9)
  foreign.full = outside.path
  CBMedia(dataDir: home).release(foreign)
  check("a path outside the store is never deleted", fm.fileExists(atPath: outside.path))
  check("Clear takes everything with its media", (try? store.clear().get()) ?? 0 > 0 && texts(store) == ""
    && !fm.fileExists(atPath: img?.full ?? "/") && !fm.fileExists(atPath: els.first?.stored ?? "/"))
  check("and leaves a person's own files where they were", fm.fileExists(atPath: paths[0]))

  // A copy of the real history, read and written back, changes nothing in it.
  let real = CBStore.defaultDir.appendingPathComponent("history.json")
  if let original = json(real) {
    let copy = CBStore(dir: dir.appendingPathComponent("real"))
    try? fm.createDirectory(at: copy.dir, withIntermediateDirectories: true)
    try? fm.copyItem(at: real, to: copy.url)
    let n = (try? copy.read().get())?.count ?? -1
    _ = copy.change { _ in [] }
    check("a copy of the real history, \(n) entries, written back changes nothing",
      (json(copy.url) as NSDictionary?)?.isEqual(to: original) == true)
  }
}
await runClipboardStore()
await runClipboardReaders()
await runClipboardList()
await runClipboardSession()

// The app's Emoji list, step 6.6c, docs/DESIGN-APP-EMOJI.md, over the spoon's own data.lua and a
// scratch pick memory: every glyph a row in the dataset's order, the recents leading, Return pasting
// and remembering, Copy a plain write remembering nothing, the memory read in the shapes the Lua side
// writes, an empty g as [] among them, and a file that will not read moved aside. The real memory is
// only read.
// The Input Sources list in the app, step 6.8c, docs/DESIGN-APP-INPUT-SOURCES.md, driven over a
// stand-in for Text Input Sources and a scratch order file: the rows and their order, the ring on the
// source in use, Return switching and remembering, Previous Input Source, and the order file read
// again when Hammerspoon's side replaced it, an unreadable one moved aside.
actor ISFakeSystem: ISSystem {
  var layouts: (ids: [String], names: [String])
  var methods: (ids: [String], names: [String])
  var current: String?
  var refused: Set<String> = []
  var selected: [String] = []
  init(layouts: (ids: [String], names: [String]), methods: (ids: [String], names: [String]), current: String?) {
    self.layouts = layouts
    self.methods = methods
    self.current = current
  }
  func enabled() async -> (layouts: (ids: [String], names: [String]), methods: (ids: [String], names: [String]), current: String?) {
    (layouts, methods, current)
  }
  func select(_ id: String) async -> Bool {
    guard !refused.contains(id) else { return false }
    selected.append(id)
    current = id
    return true
  }
  func refuse(_ id: String) { refused.insert(id) }
  func clear() {
    layouts = ([], [])
    methods = ([], [])
    current = nil
  }
}
actor ISSaid {
  var lines: [String] = []
  func add(_ s: String) { lines.append(s) }
}

func runInputSourcesList() async {
  let file = "input sources list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-inputsources-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let url = dir.appendingPathComponent("inputsources/recency.json")
  func onDisk() -> [String]? { (try? Data(contentsOf: url)).flatMap(RecencyFile.parse) }
  let sys = ISFakeSystem(layouts: (["abc", "sr-latn", "sr"], ["ABC", "Serbian - Latin", "Serbian"]),
    methods: (["pinyin"], ["Pinyin - Simplified"]), current: "sr")
  let said = ISSaid()
  let list = InputSources(system: sys, order: RecencyFile(url: url, label: "input sources"), notify: { await said.add($0) })
  let level = await list.open(query: "")
  check("the level", level.placeholder == "Search input sources" && level.fit)
  var rows = (try? await list.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("the source in use first, the rest as enabled", rows.map(\.key) == ["sr", "abc", "sr-latn", "pinyin"], "\(rows.map(\.key))")
  check("the source in use wears the ring and says In use", rows.first?.icon == .symbol("circle.inset.filled")
    && rows.first?.subtitle == "In use")
  check("a layout and a method wear their own symbols", rows[1].icon == .symbol("character.textbox")
    && rows[1].subtitle == "Keyboard layout" && rows[3].icon == .symbol("character.bubble") && rows[3].subtitle == "Input method")
  check("opening touched the source in use into the file", onDisk() == ["sr"], "\(String(describing: onDisk()))")
  check("Return switches and hides", await list.choose(Pick(key: "pinyin", query: "")) == [.hide])
  check("and remembers", onDisk() == ["pinyin", "sr"], "\(String(describing: onDisk()))")
  _ = await list.open(query: "")
  rows = (try? await list.rows(Query(text: "", generation: 2)))?.rows ?? []
  check("the order follows use", rows.map(\.key) == ["pinyin", "sr", "abc", "sr-latn"], "\(rows.map(\.key))")
  check("a key no row has does nothing", await list.choose(Pick(key: "elsewhere", query: "")) == [])
  await sys.refuse("abc")
  _ = await list.choose(Pick(key: "abc", query: ""))
  check("a switch the system refused is not remembered", onDisk()?.first == "pinyin")
  check("Previous Input Source switches to the one before", await list.previous())
  let lines = await said.lines
  check("and says its name", lines == ["Serbian"] && onDisk()?.prefix(2) == ["sr", "pinyin"], "\(lines)")
  // Hammerspoon's side replacing the file, atomically, a new inode.
  let other = dir.appendingPathComponent("other.json")
  try? JSONSerialization.data(withJSONObject: ["sr-latn", "abc"]).write(to: other)
  _ = try? fm.replaceItemAt(url, withItemAt: other)
  await sys.clear()
  let sys2 = ISFakeSystem(layouts: (["abc", "sr-latn", "sr"], ["ABC", "Serbian - Latin", "Serbian"]), methods: ([], []), current: nil)
  let list2 = InputSources(system: sys2, order: RecencyFile(url: url, label: "input sources"))
  _ = await list2.open(query: "")
  rows = (try? await list2.rows(Query(text: "", generation: 3)))?.rows ?? []
  check("the other side's order is read", rows.map(\.key) == ["sr-latn", "abc", "sr"], "\(rows.map(\.key))")
  check("with none in use none wears the ring", !rows.contains { $0.icon == .symbol("circle.inset.filled") })
  check("Previous with none in use goes to the second", await list2.previous() && onDisk()?.first == "abc")
  _ = await list.open(query: "")
  rows = (try? await list.rows(Query(text: "", generation: 4)))?.rows ?? []
  check("none enabled is one inert row", rows.count == 1 && rows[0].inert && rows[0].title == "No input sources")
  check("and Previous does nothing", !(await list.previous()))
  try? Data("{ not json".utf8).write(to: url)
  check("an unreadable file is an empty order", RecencyFile(url: url, label: "input sources").read() == [])
  let aside = ((try? fm.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)) ?? [])
    .filter { $0.hasPrefix("recency.json.corrupt.") }
  check("and is moved aside", aside.count == 1 && !fm.fileExists(atPath: url.path), "\(aside)")
  check("an empty object or list is an empty order", RecencyFile.parse(Data("{}".utf8)) == []
    && RecencyFile.parse(Data("[]".utf8)) == [] && RecencyFile.parse(Data("[1]".utf8)) == nil)
  // A plugin's file is where lib/services.lua puts it, storage.dataDir(<plugin>)/recency.json.
  check("a plugin's order is ~/.olm/data/<plugin>/recency.json",
    RecencyFile.url(plugin: "textCase").path == fm.homeDirectoryForCurrentUser.path + "/.olm/data/textCase/recency.json")
  // What the Lua side writes, hs.json's compact list, is read as it is.
  try? Data(#"["kebab","snake"]"#.utf8).write(to: url)
  let shared = RecencyFile(url: url, limit: 2, label: "text case")
  check("the Lua side's file is read", shared.read() == ["kebab", "snake"])
  check("and a touch keeps the limit", shared.touch("dot") == ["dot", "kebab"]
    && (try? Data(contentsOf: url)).flatMap(RecencyFile.parse) == ["dot", "kebab"])
}

func runEmojiList() async {
  let file = "emoji list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-emoji-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let data = root.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("plugins/emoji/data.lua")
  let entries = EMData.load(data)?.entries ?? []
  let mem = dir.appendingPathComponent("emoji/recency.json")
  let list = Emoji(dataset: data, memory: EMMemoryFile(url: mem))
  let level = await list.open(query: "")
  check("the level", level.placeholder == "Search by name or keyword" && level.rowLimit == 100)
  var rows = (try? await list.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("every glyph a row, in the dataset's order", rows.count == entries.count && rows.map(\.key) == entries.map(\.e),
    "\(rows.count) of \(entries.count)")
  if let first = rows.first, let e = entries.first {
    let r = EMModel.row(e)
    check("a row is the model's", first.title == r.title && first.subtitle == (r.subtitle ?? "") && first.icon == .emoji(e.e)
      && first.tier == Double(r.tier) && first.keywords == (r.keywords.isEmpty ? [] : [r.keywords]), first.title)
  }
  check("no memory writes no file", !fm.fileExists(atPath: mem.path))
  let pizza = "\u{1F355}", star = "\u{2B50}"
  check("Return hides, pastes and remembers", await list.choose(Pick(key: pizza, query: "")) == [.hide, .pasteText(pizza)]
    && EMMemoryFile.parse((try? Data(contentsOf: mem)) ?? Data())?.g[EMGlyph(pizza)] != nil)
  _ = await list.choose(Pick(key: star, query: ""))
  _ = await list.choose(Pick(key: star, query: ""))
  rows = (try? await list.rows(Query(text: "", generation: 2)))?.rows ?? []
  check("the recents lead, the most used first", rows.prefix(2).map(\.key) == [star, pizza], rows.prefix(3).map(\.key).description)
  check("a recent glyph is listed once", rows.filter { $0.key == star }.count == 1 && rows.count == entries.count)
  let before = try? Data(contentsOf: mem)
  check("Copy hides and writes plainly", await list.run("copySelected", on: Pick(key: pizza, query: "")) == [.hide, .copyText(pizza)])
  check("and remembers nothing", (try? Data(contentsOf: mem)) == before)
  check("a glyph the dataset lacks does nothing", await list.choose(Pick(key: "nope", query: "")) == [])
  // The other side writes, atomically, an empty g as hs.json writes it.
  try? Data(#"{"n":9,"g":[]}"#.utf8).write(to: mem, options: .atomic)
  rows = (try? await list.rows(Query(text: "", generation: 3)))?.rows ?? []
  check("a write by the other side is seen, [] read as none", rows.first?.key == entries.first?.e)
  _ = await list.choose(Pick(key: pizza, query: ""))
  let after = EMMemoryFile.parse((try? Data(contentsOf: mem)) ?? Data())
  check("a pick lands on top of it", after?.n == 10 && after?.g.count == 1, String(describing: after))
  // Å the letter and Å the Ångström sign, two picks the Lua side keeps apart, kept apart here.
  let pair = EMMemoryFile.parse(Data("{\"n\":3,\"g\":{\"\u{00C5}\":{\"v\":1,\"k\":1},\"\u{212B}\":{\"v\":1,\"k\":2}}}".utf8))
  var stepped = pair ?? EMMemory()
  EMModel.promote(&stepped, "\u{212B}")
  check("canonically equal glyphs stay two picks", pair?.g.count == 2 && stepped.g.count == 2
    && stepped.g[EMGlyph("\u{00C5}")]?.k == 1 && stepped.g[EMGlyph("\u{212B}")]?.k == 4, String(describing: stepped))
  let back = EMMemoryFile.encode(stepped).flatMap(EMMemoryFile.parse)
  check("and are written back as two", back?.g.count == 2 && back == stepped, String(describing: back))
  check("a pick missing its fields is kept so", EMMemoryFile.parse(Data(#"{"n":2,"g":{"x":{}}}"#.utf8))?.g["x"] == EMMemory.Pick(v: nil, k: nil))
  check("a wrong shape is refused", EMMemoryFile.parse(Data(#"{"n":"2"}"#.utf8)) == nil && EMMemoryFile.parse(Data(#"{"g":{"x":1}}"#.utf8)) == nil)
  try? Data("{ not json".utf8).write(to: mem)
  rows = (try? await list.rows(Query(text: "", generation: 4)))?.rows ?? []
  let aside = ((try? fm.contentsOfDirectory(atPath: mem.deletingLastPathComponent().path)) ?? []).filter { $0.contains(".corrupt.") }
  check("a file that will not read is moved aside", aside.count == 1 && !fm.fileExists(atPath: mem.path) && rows.first?.key == entries.first?.e)
  if let real = try? Data(contentsOf: EMMemoryFile.defaultURL) {
    check("the real memory reads", EMMemoryFile.parse(real) != nil)
  }
}
await runEmojiList()
await runInputSourcesList()

/// Text Case's selection, Command C and paste, a stand-in for the app's, step 6.9c.
actor TCFake {
  var selection: String?
  var copied: String?
  var reads = 0
  var pasted: [String] = []
  var clipboard: [String] = []
  func set(_ s: String?, copied c: String? = nil) { selection = s; copied = c }
  func read() -> String? { selection }
  func copy() -> String? { reads += 1; return copied }
  func paste(_ t: String) { pasted.append(t) }
  func clip(_ t: String) { clipboard.append(t) }
}

/// The Mac as System Settings' work sees it, step 6.11, every call recorded.
actor SSFake {
  var front = false
  var calls: [String] = []
  var fieldAfter = 0
  func set(front: Bool) { self.front = front }
  func set(fieldAfter n: Int) { fieldAfter = n }
  func note(_ s: String) { calls.append(s) }
  func field() -> Bool {
    calls.append("field")
    fieldAfter -= 1
    return fieldAfter < 0
  }
  func take() -> [String] { defer { calls = [] }; return calls }
}

/// The display reads in shadow, step 7.1b, docs/DESIGN-APP-DISPLAY-PROFILES.md: the comparison each
/// log line carries, and the app's own read and displayplacer's agreeing on this Mac where it is installed.
func runDisplayShadow() async {
  let file = "display shadow"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let a = DPAttached(ids: ["P1", "s1"], count: 1)
  let same = DPShadow.compare(native: a, placer: a)
  check("the same read is same", same["outcome"] as? String == "same" && same["onlyNative"] == nil, "\(same)")
  let other = DPShadow.compare(native: a, placer: DPAttached(ids: ["P1", "s2"], count: 1))
  check("a different serial differs, named on each side", other["outcome"] as? String == "differs"
    && other["onlyNative"] as? [String] == ["s1"] && other["onlyPlacer"] as? [String] == ["s2"], "\(other)")
  let count = DPShadow.compare(native: a, placer: DPAttached(ids: ["P1", "s1"], count: 2))
  check("a different count differs with no id named", count["outcome"] as? String == "differs"
    && (count["onlyNative"] as? [String])?.isEmpty == true, "\(count)")
  let none = DPShadow.compare(native: a, placer: nil)
  check("no answer from displayplacer", none["outcome"] as? String == "noAnswer" && none["placer"] == nil, "\(none)")
  let native = DPDisplays.attached()
  check("the app reads at least one display", native.count >= 1 && native.ids.count >= native.count, "\(native.count)")
  if let tool = DPDisplays.tool() {
    let out = await DPDisplays.run(tool, ["list"])
    let placer = out.map { DPModel.attached($0) }
    check("displayplacer answers the list", placer != nil)
    if let placer {
      let line = DPShadow.compare(native: native, placer: DPAttached(ids: placer.ids, count: placer.count))
      check("the app's read is displayplacer's", line["outcome"] as? String == "same",
        "only the app \(line["onlyNative"] ?? []), only displayplacer \(line["onlyPlacer"] ?? []), counts \(native.count) and \(placer.count)")
    }
  }
}

/// A Mac for Display Profiles' engine: the displays attached, what displayplacer list prints and
/// every apply asked, one failing when told to.
actor DPFake {
  var attached = DPAttached(ids: [], count: 0)
  var listed: String?
  var applied: [[String]] = []
  var failing: String?
  func set(_ a: DPAttached) { attached = a }
  func setListed(_ s: String?) { listed = s }
  func setFailing(_ s: String?) { failing = s }
  func apply(_ args: [String]) -> String? { applied.append(args); return failing }
  var system: DPSystem {
    DPSystem(attached: { await self.attached }, list: { await self.listed }, apply: { await self.apply($0) })
  }
}

/// Display Profiles in the app, step 7.1c, docs/DESIGN-APP-DISPLAY-PROFILES.md: the store over a
/// file of its own, the curated read, the engine over a stand-in Mac and the list's levels and verbs.
func runDisplayProfilesList() async {
  let file = "display profiles list"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("olm-dp-\(UUID().uuidString)")
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }

  // The store, written through a link as stow makes it, every other host kept.
  let target = dir.appendingPathComponent("tracked.json"), link = dir.appendingPathComponent("displayProfiles.json")
  try? Data(#"{"OtherMac":[{"name":"Theirs","command":"displayplacer \"id:s1\""}]}"#.utf8).write(to: target)
  try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
  let store = DPStore(url: link, host: "ThisMac")
  check("an empty host lists nothing", store.list().isEmpty)
  check("a capture is added", store.add(name: "  Desk  ", command: "displayplacer \"id:P1\"") == nil)
  check("the name is trimmed and the profile editable", store.list() == [DPProfile(name: "Desk", command: "displayplacer \"id:P1\"", editable: true)], "\(store.list())")
  check("a used name is refused", store.add(name: "Desk", command: "x") == .refused("name already used"))
  check("an empty name is refused", store.add(name: "  ", command: "x") == .refused("name is empty"))
  let linkKept = (try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != nil
  check("the link is kept, the write landing in the file it names", linkKept
    && ((try? String(contentsOf: target, encoding: .utf8)) ?? "").contains("Desk"))
  let theirs = (try? JSONSerialization.jsonObject(with: Data(contentsOf: target))) as? [String: Any]
  check("another host's profiles are kept", (theirs?["OtherMac"] as? [Any])?.count == 1)
  check("a rename", store.rename("Desk", to: "Home") == nil && store.list().map(\.name) == ["Home"])
  check("a rename to its own name is nothing", store.rename("Home", to: "Home") == nil)
  check("a rename of a profile not there", store.rename("Gone", to: "X") == .refused("profile not found"))
  check("a delete", store.remove("Home") == nil && store.list().isEmpty)
  try? Data("{ not json".utf8).write(to: target)
  check("an unreadable file is never written over", store.add(name: "New", command: "displayplacer \"id:P1\"") == .unreadable
    && (try? String(contentsOf: target, encoding: .utf8)) == "{ not json")
  try? Data("{}".utf8).write(to: target)

  // The curated profiles, displays.toml's list, and the host keyed table the Lua files had.
  let toml = dir.appendingPathComponent("displays.toml")
  try? Data("[[profiles]]\nname = \"Desk\"\ncommand = 'displayplacer \"id:P1 res:1x1 origin:(0,0)\" \"id:s2 res:2x2 origin:(1,0)\"'\n".utf8).write(to: toml)
  let curated = DPCurated.read(toml, host: "ThisMac")
  check("the curated list is read, none editable", curated.map(\.name) == ["Desk"] && curated.allSatisfy { !$0.editable })
  try? Data("[profiles]\nThisMac = [{ name = \"Here\", command = 'displayplacer \"id:P1\"' }]\n".utf8).write(to: toml)
  check("a table keyed by host gives this host's", DPCurated.read(toml, host: "ThisMac").map(\.name) == ["Here"])
  check("no file gives none", DPCurated.read(dir.appendingPathComponent("none.toml"), host: nil).isEmpty)

  // The engine over a stand-in Mac.
  let fake = DPFake()
  let desk = DPProfile(name: "Desk", command: "displayplacer \"id:P1 res:1x1 origin:(0,0)\" \"id:s2 res:2x2 origin:(1,0)\"")
  let bad = DPProfile(name: "Bad", command: "displayplacer \"id:P9 res:1x1\"; rm x")
  let say = Said()
  let engine = DPEngine(system: await fake.system, profiles: { [desk, bad] + store.list() }, log: { say.add($0) })
  await fake.set(DPAttached(ids: ["P1", "s2"], count: 2))
  let current = await engine.current()
  check("the match is current", current == "Desk")
  var outcome = await engine.reconcile(applying: false)
  var applied = await fake.applied
  check("held while the app does not serve the tool", outcome == .held("Desk") && applied.isEmpty)
  outcome = await engine.reconcile(applying: true)
  applied = await fake.applied
  check("applied with its arguments, never a shell", outcome == .applied("Desk")
    && applied == [["id:P1 res:1x1 origin:(0,0)", "id:s2 res:2x2 origin:(1,0)"]], "\(applied)")
  outcome = await engine.reconcile(applying: true)
  check("the same profile is not applied again", outcome == .unchanged("Desk"))
  outcome = await engine.reconcile(force: true, applying: true)
  applied = await fake.applied
  check("force applies it again", outcome == .applied("Desk") && applied.count == 2)
  await fake.set(DPAttached(ids: ["P1"], count: 1))
  outcome = await engine.reconcile(applying: true)
  check("no match names the attached ids", outcome == .noMatch(count: 1, signature: "P1")
    && say.lines.last == "no profile for 1 screens (P1)", "\(say.lines)")
  await fake.set(DPAttached(ids: ["P9"], count: 1))
  outcome = await engine.reconcile(applying: true)
  applied = await fake.applied
  check("a command a shell would read as more than one run is not applied",
    outcome == .failed("Bad", why: "its command is not one displayplacer run") && applied.count == 2)
  await fake.set(DPAttached(ids: ["P1", "s2"], count: 2))
  await fake.setFailing("displayplacer failed")
  outcome = await engine.reconcile(force: true, applying: true)
  check("a failed apply is said", outcome == .failed("Desk", why: "displayplacer failed"))
  await fake.setFailing(nil)
  outcome = await engine.reconcile(applying: true)
  check("and forgotten, so the next change applies it again", outcome == .applied("Desk"))
  outcome = await engine.reconcile(applying: false)
  check("held while Hammerspoon applies", outcome == .held("Desk"))
  outcome = await engine.reconcile(applying: true)
  check("serving again applies what matches rather than trusting what it applied before", outcome == .applied("Desk"))

  // The list, its levels and its verbs.
  let list = DisplayProfiles(engine: engine, store: store, curated: { [desk] }, log: { say.add($0) })
  let q = Query(text: "", generation: 1)
  let top = (try? await list.rows(q).rows) ?? []
  check("the profile in force is In use, with no capture row", top.map(\.key) == ["profile:Desk"]
    && top.first?.subtitle == "In use, 2 displays", "\(top.map(\.subtitle))")
  let before = (await fake.applied).count
  var effects = await list.choose(Pick(key: "profile:Desk", query: ""))
  applied = await fake.applied
  check("Return on the profile in force applies it again and hides", effects == [.hide] && applied.count == before + 1)
  await fake.set(DPAttached(ids: ["P7"], count: 1))
  let unmatched = (try? await list.rows(q).rows) ?? []
  check("nothing matching leads with a pinned capture row", unmatched.first?.key == "capture" && unmatched.first?.pinned == true)
  effects = await list.choose(Pick(key: "profile:Desk", query: ""))
  applied = await fake.applied
  check("Return on a profile not attached runs nothing", effects == [.hide] && applied.count == before + 1
    && say.lines.last == "'Desk' was not applied, its displays are not the ones attached", "\(say.lines.last ?? "")")
  effects = await list.choose(Pick(key: "capture", query: ""))
  check("capture pushes its name level", effects == [.push("capture")])
  await fake.setListed("Persistent screen id: P7\nSerial screen id: s7\n\ndisplayplacer \"id:P7 res:3x3 origin:(0,0)\"\n")
  guard let capture = await list.pushed("capture") else { return fail(file, "capture level", "none") }
  let typed = (try? await capture.rows(Query(text: "Away", generation: 2)).rows) ?? []
  check("a typed name offers its capture", typed.map(\.key) == ["capture:Away"])
  let used = (try? await capture.rows(Query(text: "Desk", generation: 3)).rows) ?? []
  check("a curated name is already used", used.first?.inert == true)
  effects = await capture.choose(Pick(key: "capture:Away", query: "Away"))
  check("the capture saves the arrangement attached and pops", effects == [.pop]
    && store.list() == [DPProfile(name: "Away", command: "displayplacer \"id:P7 res:3x3 origin:(0,0)\"", editable: true)], "\(store.list())")
  let now = await engine.current()
  check("the captured profile is now in force", now == "Away")
  let pickAway = Pick(key: "profile:Away", query: ""), pickDesk = Pick(key: "profile:Desk", query: "")
  let deskCaptured = await list.applies("isCaptured", on: pickDesk)
  let deskRename = await list.run("renameProfile", on: pickDesk)
  let deskDelete = await list.run("deleteProfile", on: pickDesk, choice: "delete")
  check("a curated profile cannot be renamed or deleted", !deskCaptured && deskRename.isEmpty && deskDelete.isEmpty)
  let awayCaptured = await list.applies("isCaptured", on: pickAway)
  let awayProfile = await list.applies("isProfile", on: pickAway)
  check("a captured one can", awayCaptured && awayProfile)
  let captureProfile = await list.applies("isProfile", on: Pick(key: "capture", query: ""))
  check("the capture row takes no profile verb", !captureProfile)
  effects = await list.run("showDisplays", on: pickDesk)
  check("Displays pushes its level", effects == [.push("displays:Desk")])
  if let displays = await list.pushed("displays:Desk") {
    let rows = (try? await displays.rows(q).rows) ?? []
    check("one inert row per monitor under Back", rows.map(\.title) == ["Back", "1x1   (main)", "2x2"]
      && rows.dropFirst().allSatisfy(\.inert), "\(rows.map(\.title))")
  }
  effects = await list.run("renameProfile", on: pickAway)
  check("Rename pushes its level", effects == [.push("rename:Away")])
  if let rename = await list.pushed("rename:Away") {
    let level = await rename.open(query: "")
    check("the rename placeholder names the profile", level.placeholder == "New name for 'Away'")
    effects = await rename.choose(Pick(key: "rename:Travel", query: "Travel"))
    check("the rename saves and pops", effects == [.pop] && store.list().map(\.name) == ["Travel"])
  }
  let choices = await list.choices("deleteProfile", on: pickAway)
  check("the delete confirm offers Cancel first", choices.map(\.ref) == ["cancel", "delete"])
  let pickTravel = Pick(key: "profile:Travel", query: "")
  effects = await list.run("deleteProfile", on: pickTravel, choice: nil)
  check("Delete without the confirm does nothing", effects.isEmpty && store.list().count == 1)
  effects = await list.run("deleteProfile", on: pickTravel, choice: "delete")
  check("Delete confirmed removes it", effects == [.rows(hold: false)] && store.list().isEmpty)
  let bare = DisplayProfiles(engine: engine, store: nil, curated: { [desk] }, log: { _ in })
  let bareRows = (try? await bare.rows(q).rows) ?? []
  check("no store, no capture row", !bareRows.contains { $0.key == "capture" }, "\(bareRows.map(\.key))")
}

/// Lines a stand-in log was told, in order.
final class Said: @unchecked Sendable {
  private let lock = NSLock()
  private var said: [String] = []
  func add(_ line: String) { lock.lock(); said.append(line); lock.unlock() }
  var lines: [String] { lock.lock(); defer { lock.unlock() }; return said }
}

func runSystemSettings() async {
  let file = "system settings"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let fake = SSFake()
  let settings = SystemSettings(system: SSSystem(frontWithWindow: { await fake.front },
    hide: { await fake.note("hide") }, open: { await fake.note("open " + $0.absoluteString) },
    activate: { await fake.note("activate") }, focusField: { await fake.field() },
    sleep: { await fake.note("sleep \($0)") }))
  let wifi = SystemSettings.pane("x-apple.systempreferences:com.apple.wifi-settings-extension")!
  let general = SystemSettings.pane("x-apple.systempreferences:com.apple.systempreferences.GeneralSettings")!

  // Only a pane's url is a pane.
  check("pane: another scheme", SystemSettings.pane("https://example.com") == nil)
  check("pane: the scheme alone", SystemSettings.pane("x-apple.systempreferences:") == nil)
  check("pane: a space", SystemSettings.pane("x-apple.systempreferences:a b") == nil)
  check("pane: none", SystemSettings.pane(nil) == nil)

  // A first press opens, whatever is in front.
  await fake.set(front: true)
  var calls: [String] = []
  var hid = await settings.toggle(wifi)
  calls = await fake.take()
  check("toggle: first press opens", !hid && calls == ["open " + wifi.absoluteString], "\(calls)")
  // The same pane's key again while System Settings is in front hides it.
  hid = await settings.toggle(wifi)
  calls = await fake.take()
  check("toggle: second press hides", hid && calls == ["hide"], "\(calls)")
  // Another pane's key goes to that pane.
  hid = await settings.toggle(general)
  calls = await fake.take()
  check("toggle: another pane goes", !hid && calls == ["open " + general.absoluteString], "\(calls)")
  // The same pane with System Settings not in front opens it again.
  await fake.set(front: false)
  hid = await settings.toggle(general)
  calls = await fake.take()
  check("toggle: behind opens", !hid && calls == ["open " + general.absoluteString], "\(calls)")
  // A row opens and never hides, and is remembered, so its pane's key then hides.
  await settings.open(wifi)
  calls = await fake.take()
  check("open: never hides", calls == ["open " + wifi.absoluteString], "\(calls)")
  await fake.set(front: true)
  hid = await settings.toggle(wifi)
  check("open: remembered for the key", hid)
  _ = await fake.take()

  // The search field found on the third try.
  await fake.set(fieldAfter: 2)
  await settings.search()
  await settings.searchDone()
  calls = await fake.take()
  check("search: forward, a beat, three tries", calls == ["activate", "sleep 0.25", "field", "sleep 0.15", "field",
    "sleep 0.15", "field"], "\(calls)")
  // Never found, 25 tries and no more.
  await fake.set(fieldAfter: 100)
  await settings.search()
  await settings.searchDone()
  let tries = await fake.take()
  check("search: 25 tries at most", tries.filter { $0 == "field" }.count == 25 && tries.last == "field", "\(tries)")
}

/// A machine for Obsidian's list, docs/DESIGN-APP-OBSIDIAN.md: an invented registry, vaults and notes,
/// whether Obsidian runs, and what was launched and opened.
final class OBFake: OBSystem, @unchecked Sendable {
  let lock = NSLock()
  var reg: Any?
  var apps: [String: Any] = [:]
  var dirs: Set<String> = []
  var tree: [String: [OBFile]] = [:]
  var isRunning = true
  var said: [String] = []
  func registry() -> Any? { lock.withLock { reg } }
  func appSettings(_ vault: String) -> Any? { lock.withLock { apps[vault] } }
  func isDirectory(_ path: String) -> Bool { lock.withLock { dirs.contains(path) } }
  func files(_ vault: String, walks: (String) -> Bool) -> [OBFile] {
    let all = lock.withLock { tree[vault] ?? [] }
    // The walk skips a dot entry at any depth, as the real one does.
    return all.filter { $0.rel.split(separator: "/").allSatisfy { walks(String($0)) } }
  }
  func running() -> Bool { lock.withLock { isRunning } }
  func launch() { lock.withLock { said.append("launch") } }
  func open(_ url: String) { lock.withLock { said.append(url) } }
  var log: [String] { lock.withLock { said } }
}

/// A stand-in machine for the Browser tabs list: two browsers, their scripts' answers, their
/// permissions and their windows, everything invented.
final class BTFake: BTSystem, @unchecked Sendable {
  let lock = NSLock()
  var installedSet: Set<String> = []
  var runningSet: Set<String> = []
  var answers: [String: BTRun] = [:]
  var perms: [String: Int] = [:]
  var askAnswer = 0
  var asked: [String] = []
  var ran: [(String, [String])] = []
  var windows: [String: [(id: String, title: String)]] = [:]
  var focused: [(String, Int)] = []
  var activated: [String] = []
  var front: String?
  /// Whether a focus brings the browser to the front, else the first raise is declined.
  var honoured = true
  func installed(_ b: String) -> Bool { lock.withLock { installedSet.contains(b) } }
  func running(_ b: String) -> Bool { lock.withLock { runningSet.contains(b) } }
  func script(_ name: String, _ args: [String]) async -> BTRun {
    lock.withLock {
      ran.append((name, args))
      return answers[name + " " + (args.first ?? "")] ?? BTRun(status: 1, out: "", err: "no answer")
    }
  }
  func permission(_ b: String, ask: Bool) async -> Int {
    lock.withLock {
      if ask { asked.append(b); perms[b] = askAnswer; return askAnswer }
      return perms[b] ?? 0
    }
  }
  func focusWindow(_ b: String, choose: @Sendable ([(id: String, title: String)]) -> Int?) -> Bool {
    let list = lock.withLock { windows[b] ?? [] }
    guard let i = choose(list) else { return false }
    lock.withLock {
      focused.append((b, i))
      if honoured || focused.count > 1 { front = b }
    }
    return true
  }
  func activate(_ b: String) { lock.withLock { activated.append(b); front = b } }
  func frontmost() -> String? { lock.withLock { front } }
}

func runBrowserTabsList() async {
  let file = "browsertabs list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-browsertabs-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let safari = "com.apple.Safari", chrome = "com.example.Chrome"
  let fake = BTFake()
  fake.installedSet = [safari, chrome]
  fake.runningSet = [safari, chrome]
  func listed(_ tabs: [[String: Any]]) -> BTRun {
    BTRun(status: 0, out: String(decoding: try! JSONSerialization.data(withJSONObject: tabs), as: UTF8.self), err: "")
  }
  fake.answers["safari-list.js " + safari] = listed([
    ["windowID": "206", "windowIndex": 1, "tabIndex": 1, "active": true, "title": "Beds", "url": "https://www.garden.example/beds"],
    ["windowID": "206", "windowIndex": 1, "tabIndex": 2, "active": false, "title": "Seeds", "url": "https://garden.example/seeds"],
  ])
  fake.answers["chromium-list.js " + chrome] = listed([
    ["windowID": "1200000001", "windowIndex": 1, "tabIndex": 1, "active": true, "title": "Ledger", "url": "https://ledger.example/q3"],
  ])
  fake.perms = [safari: 0, chrome: -1744]
  let recency = dir.appendingPathComponent("browserTabs/recency.json")
  let switchesURL = dir.appendingPathComponent("browserTabs/browsers.json")
  let list = BrowserTabs(browsers: [BTBrowser(name: "Safari", bundleID: safari, scripts: "safari"),
      BTBrowser(name: "Chrome", bundleID: chrome, scripts: "chromium")], defaults: [safari, chrome], system: fake,
    order: RecencyFile(url: recency, limit: 2000, label: "browserTabs"), switches: BTSwitches(url: switchesURL),
    raiseCheck: .milliseconds(5))
  func answer(_ g: Int) async -> RowsAnswer? { try? await list.rows(Query(text: "", generation: g)) }
  func pick(_ key: String) -> Pick { Pick(key: key, query: "") }

  let level = await list.open(query: "")
  check("the list says Search open tabs", level.placeholder == "Search open tabs")
  let first = await answer(1)
  check("the first open reads, Reading tabs pending", first?.rows.map(\.title) == ["Reading tabs"] && first?.pending == true,
    "\(String(describing: first?.rows.map(\.title)))")
  let landed = try? await list.rowsLanded(Query(text: "", generation: 1))
  let rows = landed?.rows ?? []
  check("the landing leads with Chrome's ask, then Safari's tabs along the bar, then Chrome's",
    rows.map(\.title) == ["Ask Chrome for permission", "Beds", "Seeds", "Ledger"], "\(rows.map(\.title))")
  check("a tab's subtitle is its browser and host, www. dropped", rows[1].subtitle == "Safari · garden.example", rows[1].subtitle)
  check("a tab wears its browser's icon and is searched by host and address",
    rows[1].icon == .app(safari) && rows[1].names == ["garden.example", "https://www.garden.example/beds"] && rows[1].keywords == ["Safari"])
  check("the ask row is pinned and in the app's voice", rows[0].pinned && rows[0].subtitle == "macOS will ask whether Olm may read Chrome")
  check("both browsers are listed at once", fake.ran.filter { $0.0.hasSuffix("-list.js") }.count == 2)
  let again = try? await list.rowsLanded(Query(text: "", generation: 2))
  check("a landing that says nothing new draws nothing", again == nil)

  // Choosing a tab.
  fake.windows[safari] = [(id: "77", title: "Other"), (id: "206", title: "Garden — Beds")]
  fake.front = "com.example.Elsewhere"
  let effects = await list.choose(pick(rows[1].key))
  check("choosing a tab closes the list", effects == [.hide])
  try? await Task.sleep(for: .milliseconds(200))
  check("its browser is asked to select it by window, place and address",
    fake.ran.contains { $0.0 == "safari-activate.js" && $0.1 == [safari, "206", "1", "https://www.garden.example/beds"] },
    "\(fake.ran.map(\.1))")
  check("it is remembered under the browser and the address",
    RecencyFile(url: recency, label: "t").read() == [BTModel.keyFor(safari, "https://www.garden.example/beds")])
  check("no select answer, no window focused", fake.focused.isEmpty)
  fake.answers["safari-activate.js " + safari] = BTRun(status: 0, out: "{\"ok\":true,\"name\":\"Beds\"}", err: "")
  _ = await list.choose(pick(rows[1].key))
  try? await Task.sleep(for: .milliseconds(200))
  check("the tab's own window is focused, found by its number", fake.focused.map(\.1) == [1], "\(fake.focused)")
  check("an honoured raise is not asked again", fake.activated.isEmpty && fake.focused.count == 1)
  fake.focused = []
  fake.honoured = false
  fake.front = "com.example.Elsewhere"
  _ = await list.choose(pick(rows[1].key))
  try? await Task.sleep(for: .milliseconds(200))
  check("a declined raise is asked once more", fake.focused.count == 2, "\(fake.focused)")
  fake.windows[safari] = []
  fake.focused = []
  fake.front = nil
  _ = await list.choose(pick(rows[1].key))
  try? await Task.sleep(for: .milliseconds(200))
  check("with no window to match, the browser itself is raised", fake.activated == [safari], "\(fake.activated)")
  _ = await answer(3)
  let ordered = (try? await list.rows(Query(text: "", generation: 4)))?.rows ?? []
  check("the tab opened here leads the tabs", ordered.map(\.title) == ["Ask Chrome for permission", "Beds", "Seeds", "Ledger"]
    && ordered[1].bonus == 1, "\(ordered.map(\.title)) \(ordered.map(\.bonus))")

  // Asking permission.
  fake.askAnswer = 0
  let asked = await list.choose(pick(rows[0].key))
  check("Ask asks macOS for that browser and stays", fake.asked == [chrome] && asked == [.rows(hold: true)], "\(asked)")
  await list.settled()
  let granted = (await answer(5))?.rows.map(\.title) ?? []
  check("a grant takes the ask row away", !granted.contains("Ask Chrome for permission"), "\(granted)")

  // The Browsers switches.
  let choices = await list.choices("toggleBrowser", on: pick(rows[1].key))
  check("the Browsers action offers a switch per browser saying its state",
    choices.map(\.title) == ["Safari", "Chrome"] && choices.allSatisfy { $0.on == true }
      && choices[0].subtitle == "On, open, allowed", "\(choices.map(\.subtitle))")
  let flipped = await list.run("toggleBrowser", on: pick(rows[1].key), choice: chrome)
  check("switching Chrome off writes the shared file and redraws", flipped == [.rows(hold: true)]
    && BTSwitches(url: switchesURL).read() == [chrome: false])
  await list.settled()
  let off = (await answer(6))?.rows.map(\.title) ?? []
  check("a browser switched off is not listed", off == ["Beds", "Seeds"], "\(off)")
  let before = fake.ran.filter { $0.0 == "chromium-list.js" }.count
  await list.settled()
  _ = await list.open(query: "")
  await list.settled()
  check("a browser switched off is never scripted", fake.ran.filter { $0.0 == "chromium-list.js" }.count == before)

  // What an empty list says.
  fake.runningSet = []
  _ = await list.open(query: "")
  await list.settled()
  let closed = (await answer(7))?.rows ?? []
  check("no browser open says so, pinned and inert", closed.map(\.title) == ["No browser is open"] && closed[0].inert,
    "\(closed.map(\.title))")
  fake.runningSet = [safari]
  fake.answers["safari-list.js " + safari] = BTRun(status: 1, out: "", err: "execution error: Not authorized to send Apple events to Safari. (-1743)")
  _ = await list.open(query: "")
  await list.settled()
  let refused = (await answer(8))?.rows.map(\.title) ?? []
  check("a refused browser is named in the app's voice", refused == ["Olm may not read Safari"], "\(refused)")
  fake.perms[safari] = -1743
  _ = await list.open(query: "")
  await list.settled()
  let denied = (await answer(9))?.rows ?? []
  check("a refused permission offers the Automation pane", denied.first?.title == "Open Automation settings for Safari")
  let settings = await list.choose(pick(denied[0].key))
  check("which opens the pane and closes the list", settings == [.openURL(BTModel.settingsURL), .hide])

  // A file that will not read.
  try? Data("{ broken".utf8).write(to: switchesURL)
  check("a switches file that will not read reads as none", BTSwitches(url: switchesURL).read().isEmpty)
  let aside = (try? fm.contentsOfDirectory(atPath: switchesURL.deletingLastPathComponent().path))?.contains { $0.hasPrefix("browsers.json.corrupt.") }
  check("and is moved aside rather than written over", aside == true)
}

/// A machine for Tmux Sessions, docs/DESIGN-APP-TMUX.md: what tmux answers, the terminals installed and
/// running, and everything run, raised, scripted and opened.
final class TMFake: TMSystem, @unchecked Sendable {
  var path: String? = "/stand/in/tmux"
  var answers: [String: String?] = [:]
  var installedSet: Set<String> = []
  var runningSet: Set<String> = []
  var scriptAnswer: String?
  var asked: [[String]] = [], raised: [String] = [], scripts: [String] = [], opened: [[String]] = []
  func tmux() -> String? { path }
  func run(_ tmux: String, _ args: [String]) async -> String? {
    asked.append(args)
    return answers[args[0]] ?? nil
  }
  func installed(_ bundle: String) -> Bool { installedSet.contains(bundle) }
  func running(_ bundle: String) -> Bool { runningSet.contains(bundle) }
  func activate(_ bundle: String) { raised.append(bundle) }
  func script(_ source: String) async -> String? { scripts.append(source); return scriptAnswer }
  func open(_ args: [String]) async -> String? { opened.append(args); return nil }
}

func runTmuxList() async {
  let file = "tmux list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-tmux-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  final class Said: @unchecked Sendable { var lines: [String] = [] }
  let said = Said()
  let fake = TMFake()
  fake.answers = ["list-sessions": "work|1\nnotes|0\n", "list-windows": "work|1|zsh|0\nwork|2|nvim|1\nnotes|1|zsh|1\n",
    "list-clients": "", "switch-client": ""]
  fake.installedSet = ["com.mitchellh.ghostty", "com.apple.Terminal"]
  let order = RecencyFile(url: dir.appendingPathComponent("recency.json"), label: "tmux")
  order.touch("gone:3")
  order.touch("notes:1")
  let terminal = TMTerminalFile(url: dir.appendingPathComponent("terminal.json"))
  let list = TmuxSessions(system: fake, order: order, terminal: terminal, notify: { said.lines.append($0) })

  let level = await list.open(query: "")
  check("the list says Search sessions and windows", level.placeholder == "Search sessions and windows")
  check("a gone window is forgotten on open", order.read() == ["notes:1"], "\(order.read())")
  var rows = (try? await list.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("the window jumped to last leads, each over its session", rows.map { $0.title + "/" + $0.subtitle } == ["zsh/notes", "zsh/work", "nvim/work"],
    "\(rows.map(\.title))")
  check("the window on screen wears the ring, the others the window", rows.map(\.icon) == [.symbol("macwindow"), .symbol("macwindow"),
    .symbol("circle.inset.filled")], "\(rows.map(\.icon))")

  // Nothing attached: Ghostty, the first installed, opens a fresh attach.
  let effects = await list.choose(Pick(key: "work:2", query: ""))
  check("choosing a window hides the list", effects == [.hide])
  for _ in 0..<50 where fake.scripts.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
  check("Ghostty opens a fresh attach", fake.scripts == [TMModel.script(TMModel.terminals[0], target: "work:2")!] && fake.raised == ["com.mitchellh.ghostty"],
    "\(fake.scripts) \(fake.raised)")
  for _ in 0..<50 where order.read().first != "work:2" { try? await Task.sleep(for: .milliseconds(10)) }
  check("the jump is remembered", order.read() == ["work:2", "notes:1"], "\(order.read())")

  // The Terminal action: its choices, and Terminal chosen.
  let choices = await list.choices("setTerminal", on: Pick(key: "work:2", query: ""))
  check("five terminals, Ghostty in force, the uninstalled dimmed", choices.map(\.ref) == ["Ghostty", "Terminal", "iTerm", "Alacritty", "WezTerm"]
    && choices.map(\.current) == [true, false, false, false, false] && choices.map(\.enabled) == [true, true, false, false, false])
  _ = await list.run("setTerminal", on: Pick(key: "work:2", query: ""), choice: "Terminal")
  check("the choice is kept", terminal.read() == "Terminal")

  // An attached client is retargeted and the one running terminal raised.
  fake.answers["list-clients"] = "/dev/ttys004\n"
  fake.runningSet = ["com.apple.Terminal"]
  fake.raised = []
  _ = await list.choose(Pick(key: "notes:1", query: ""))
  for _ in 0..<50 where fake.raised.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
  check("the attached client is switched", fake.asked.contains(["switch-client", "-c", "/dev/ttys004", "-t", "notes:1"]))
  check("the running terminal is raised", fake.raised == ["com.apple.Terminal"], "\(fake.raised)")

  // A refused switch is said.
  fake.answers["switch-client"] = .some(nil)
  _ = await list.choose(Pick(key: "work:1", query: ""))
  for _ in 0..<50 where said.lines.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
  check("a refused jump is said", said.lines == ["Could not reach zsh in work, tmux refused to switch that client"], "\(said.lines)")

  // No session at all, and no tmux.
  fake.answers["list-sessions"] = .some(nil)
  fake.answers["list-windows"] = .some(nil)
  _ = await list.open(query: "")
  rows = (try? await list.rows(Query(text: "", generation: 2)))?.rows ?? []
  check("no session says so", rows.map(\.title) == ["No tmux sessions"] && rows.first?.inert == true, "\(rows.map(\.title))")
  fake.path = nil
  _ = await list.open(query: "")
  rows = (try? await list.rows(Query(text: "", generation: 3)))?.rows ?? []
  check("no tmux says so", rows.map(\.title) == ["tmux is not installed"] && rows.first?.inert == true, "\(rows.map(\.title))")
}

func runObsidianList() async {
  let file = "obsidian list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-obsidian-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let fake = OBFake()
  fake.reg = ["vaults": ["aa11": ["path": "/v/Garden"], "bb22": ["path": "/v/Ledger", "open": true], "cc33": ["path": "/v/Gone"]]]
  fake.dirs = ["/v/Garden", "/v/Ledger"]
  fake.apps = ["/v/Garden": ["userIgnoreFilters": ["Templates/"]]]
  fake.tree = [
    "/v/Garden": [OBFile(rel: "Inbox.md", mtime: 100), OBFile(rel: "Projects/Fence.md", mtime: 300),
      OBFile(rel: "Templates/daily.md", mtime: 900), OBFile(rel: ".obsidian/workspace.md", mtime: 999),
      OBFile(rel: "photo.png", mtime: 999)],
    "/v/Ledger": [OBFile(rel: "Budget.md", mtime: 200)],
  ]
  final class Clock: @unchecked Sendable { var now = 1000.0 }
  let clock = Clock()
  let url = dir.appendingPathComponent("obsidian/recency.json")
  let list = Obsidian(system: fake, order: RecencyFile(url: url, label: "obsidian"), clock: { clock.now },
    launchWait: .milliseconds(10))
  func answer(_ text: String, _ g: Int) async -> RowsAnswer? { try? await list.rows(Query(text: text, generation: g)) }

  let level = await list.open(query: "")
  check("the list says Search notes and shows two hundred notes at most", level.placeholder == "Search notes" && level.rowLimit == 200)
  let firstScan = await list.scanned()
  check("the first open waits for the scan", firstScan == 4, "\(String(describing: firstScan))")
  var rows = (await answer("", 1))?.rows ?? []
  check("newest first, an excluded note last, no dot folder and no picture",
    rows.map(\.title) == ["Fence", "Budget", "Inbox", "daily"], "\(rows.map(\.title))")
  check("the vault before the folder with two vaults, the vault alone at the root",
    rows.first?.subtitle == "Garden  Projects" && rows[1].subtitle == "Ledger", "\(rows.map(\.subtitle))")
  check("an excluded note ranks at tier one", rows.last?.tier == 1 && rows.first?.tier == 0)
  check("every note wears the note symbol", rows.allSatisfy { $0.icon == .symbol("doc.text") })
  let quiet = await answer("", 2)
  check("nothing typed adds no action rows and nothing is pending", quiet?.pending == false
    && !rows.contains { $0.key == "new" })

  rows = (await answer("  gate hinge ", 3))?.rows ?? []
  check("words typed add New note and Search notes, pinned after the notes",
    Array(rows.suffix(2).map(\.title)) == ["New note \"gate hinge\"", "Search notes for \"gate hinge\""]
    && rows.suffix(2).allSatisfy(\.pinned), "\(rows.suffix(2).map(\.title))")
  check("New note lands in the open vault", rows.dropLast().last?.subtitle == "creates it in Ledger")
  let searched = await list.choose(Pick(key: "search", query: "gate hinge"))
  check("Search notes hides and hands the words to the first vault's search",
    searched == [.hide]
    && fake.log.last == "obsidian://search?vault=bb22&query=gate%20hinge", "\(fake.log)")
  let made = await list.choose(Pick(key: "new", query: ""))
  check("New note hides and asks for the note", made == [.hide]
    && fake.log.last == "obsidian://new?vault=bb22&name=gate%20hinge")

  _ = await answer("", 4)
  let opened = await list.choose(Pick(key: "aa11/Projects/Fence.md", query: ""))
  check("a note opens by vault id and path without .md", opened == [.hide]
    && fake.log.last == "obsidian://open?vault=aa11&file=Projects%2FFence", "\(fake.log)")
  check("the note opened is written to the shared order", ((try? Data(contentsOf: url)).flatMap(RecencyFile.parse)) == ["aa11/Projects/Fence.md"])
  _ = await answer("", 5)
  let second = await list.choose(Pick(key: "aa11/Inbox.md", query: ""))
  check("a second note opened", second == [.hide])
  rows = (await answer("", 6))?.rows ?? []
  check("the notes opened here lead, most recent first", rows.prefix(2).map(\.title) == ["Inbox", "Fence"]
    && rows.first?.bonus == 1 && rows[1].bonus == 0.5 && rows[2].bonus == 0, "\(rows.map(\.title)) \(rows.map(\.bonus))")

  fake.isRunning = false
  let before = fake.log.count
  _ = await list.choose(Pick(key: "aa11/Inbox.md", query: ""))
  check("with Obsidian not running it is launched first", fake.log.count == before + 1 && fake.log.last == "launch")
  try? await Task.sleep(nanoseconds: 100_000_000)
  check("and the note follows once it has had time", fake.log.last == "obsidian://open?vault=aa11&file=Inbox")
  fake.isRunning = true

  // Freshness.
  fake.tree["/v/Ledger"]?.append(OBFile(rel: "Taxes.md", mtime: 950))
  clock.now += 10
  _ = await list.open(query: "")
  let kept = await list.scanned(), busy = await list.rescanning()
  check("a scan within thirty seconds is kept", kept == 4 && !busy)
  clock.now += 25
  _ = await list.open(query: "")
  let stale = await answer("", 7)
  check("a stale scan shows the last one, pending", stale?.pending == true && stale?.rows.contains { $0.title == "Taxes" } == false)
  let landed = (try? await list.rowsLanded(Query(text: "", generation: 7))) ?? nil
  check("and lands the new scan in place", landed?.pending == false && landed?.rows.contains { $0.title == "Taxes" } == true,
    "\(String(describing: landed?.rows.map(\.title)))")
  check("with no scan on its way nothing more lands", ((try? await list.rowsLanded(Query(text: "", generation: 8))) ?? nil) == nil)

  // No vault.
  let bare = Obsidian(system: OBFake(), order: RecencyFile(url: dir.appendingPathComponent("bare.json"), label: "obsidian"))
  _ = await bare.open(query: "x")
  let none = (try? await bare.rows(Query(text: "x", generation: 1)))?.rows ?? []
  check("no vault is one inert row saying so, whatever is typed", none.count == 1 && none.first?.inert == true
    && none.first?.pinned == true && none.first?.title == "Obsidian knows no vaults yet")
  let nothing = await bare.choose(Pick(key: "none", query: "x"))
  check("and choosing it does nothing", nothing == [])
  check("the list is olm://obsidian", list.manifest.name == "obsidian" && list.manifest.title == "Obsidian")
}

func runTextCaseList() async {
  let file = "text case list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-textcase-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let url = dir.appendingPathComponent("textCase/recency.json")  // the folder Hammerspoon names
  func onDisk() -> [String]? { (try? Data(contentsOf: url)).flatMap(RecencyFile.parse) }
  let fake = TCFake()
  let list = TextCase(system: TCSystem(selection: { await fake.read() }, copySelection: { await fake.copy() },
    paste: { await fake.paste($0) }, copy: { await fake.clip($0) }), order: RecencyFile(url: url, label: "text case"))
  func rows(_ g: Int) async -> [Row] { (try? await list.rows(Query(text: "", generation: g)))?.rows ?? [] }
  func settle() async { for _ in 0..<50 { await Task.yield() }; try? await Task.sleep(nanoseconds: 20_000_000) }

  // A selection the app reports, every case of it in the catalog's order.
  await fake.set("hello world")
  _ = await list.open(query: "")
  var shown = await rows(1)
  check("twelve cases in the catalog's order", shown.map(\.key) == TCModel.transforms.map(\.id), "\(shown.map(\.key))")
  check("each titled in its case and previewing the selection", shown.first?.title == "UPPER CASE"
    && shown.first?.subtitle == "HELLO WORLD" && shown[6].subtitle == "helloWorld")
  check("each wearing its case's symbol", shown.first?.icon == .symbol("characters.uppercase") && shown[8].icon == .symbol("underline"))
  check("Return hides and pastes the case", await list.choose(Pick(key: "snake", query: "")) == [.hide, .pasteText("hello_world")])
  check("and remembers it", onDisk() == ["snake"], "\(String(describing: onDisk()))")
  check("Copy hides and copies the case", await list.run("copySelected", on: Pick(key: "kebab", query: "")) == [.hide, .copyText("hello-world")])
  check("and remembers it too", onDisk() == ["kebab", "snake"], "\(String(describing: onDisk()))")
  _ = await list.open(query: "")
  shown = await rows(2)
  check("the cases used lead, the latest first", Array(shown.map(\.key).prefix(3)) == ["kebab", "snake", "upper"], "\(shown.map(\.key))")
  check("a key no row has does nothing", await list.choose(Pick(key: "elsewhere", query: "")) == [])
  check("no other action runs", await list.run("reveal", on: Pick(key: "upper", query: "")) == [])

  // The app reports no selection, one inert row.
  await fake.set("  ")
  _ = await list.open(query: "")
  shown = await rows(3)
  check("nothing selected is one inert row", shown.count == 1 && shown[0].inert && shown[0].pinned
    && shown[0].title == TCModel.noSelectionTitle && shown[0].icon == .symbol("nosign"))
  check("which does nothing", await list.choose(Pick(key: "none", query: "")) == [])
  check("the launcher row says so", await list.launcherDetail() == TCModel.detailNoSelection)
  await fake.set("x")
  check("and says the ordinary words over a selection", await list.launcherDetail() == TCModel.detail)
  await fake.set(nil)
  check("and over an app that cannot say", await list.launcherDetail() == TCModel.detail)

  // An app that cannot say, handed over from the launcher: the sample, the read at the choice.
  await fake.set(nil, copied: "some text")
  _ = await list.open(query: "")
  shown = await rows(4)
  check("an unknown selection previews the sample", shown.count == 12 && shown.first(where: { $0.key == "upper" })?.subtitle == "THE QUICK BROWN FOX")
  var reads = await fake.reads
  check("and reads nothing yet", reads == 0)
  check("Return on a sample row only hides", await list.choose(Pick(key: "pascal", query: "")) == [.hide])
  await settle()
  reads = await fake.reads
  var pasted = await fake.pasted
  check("then reads by Command C, recases and pastes", reads == 1 && pasted == ["SomeText"], "\(reads) \(pasted)")
  check("and remembers the case", onDisk()?.first == "pascal")
  check("Copy on a sample row only hides", await list.run("copySelected", on: Pick(key: "constant", query: "")) == [.hide])
  await settle()
  let clipboard = await fake.clipboard
  check("then copies the case of what it read", clipboard == ["SOME_TEXT"], "\(clipboard)")
  await fake.set(nil, copied: nil)
  _ = await list.choose(Pick(key: "upper", query: ""))
  await settle()
  pasted = await fake.pasted
  check("a read that copies nothing pastes nothing", pasted.count == 1 && onDisk()?.first == "constant")

  // Opened by its own URL: read before the list shows, through accessibility first.
  await fake.set("ab cd", copied: "unused")
  let before = await fake.reads
  await list.enter()
  _ = await list.open(query: "")
  shown = await rows(5)
  reads = await fake.reads
  check("enter reads through accessibility when the app says", shown.first(where: { $0.key == "dot" })?.subtitle == "ab.cd"
    && reads == before)
  await fake.set(nil, copied: "Ef Gh")
  await list.enter()
  await fake.set("not this")
  _ = await list.open(query: "")
  shown = await rows(6)
  reads = await fake.reads
  check("else by Command C, the open taking what enter read", shown.first(where: { $0.key == "lower" })?.subtitle == "ef gh"
    && reads == before + 1, "\(shown.map(\.subtitle))")
  _ = await list.open(query: "")
  shown = await rows(7)
  check("a later open reads afresh", shown.first(where: { $0.key == "lower" })?.subtitle == "not this")
  await fake.set(nil, copied: nil)
  await list.enter()
  _ = await list.open(query: "")
  shown = await rows(8)
  check("enter with nothing copied is the inert row", shown.count == 1 && shown[0].inert)

  // The launcher row's live detail, put between the words the share carries around it.
  let share = CatalogShare.parse(Data("""
    {"version":1,"rows":[{"key":"special:textCase","title":"Text Case","subtitle":"Plugin · old words (tc, case)",
     "item":{"kind":"special","name":"textCase"},"live":{"prefix":"Plugin","hint":" (tc, case)"}},
     {"key":"special:other","title":"Other","subtitle":"Plugin · stays","item":{"kind":"special","name":"other"}}]}
    """.utf8))
  if let share {
    let live = Catalog.build(share, apps: [], gate: { _ in true }, icon: { _ in nil }, detail: { $0 == "textCase" ? "fresh" : "no" })
    check("a live row says the detail read now", live.rows.map(\.subtitle) == ["Plugin · fresh (tc, case)", "Plugin · stays"],
      "\(live.rows.map(\.subtitle))")
    let kept = Catalog.build(share, apps: [], gate: { _ in true }, icon: { _ in nil })
    check("and keeps the share's words with none read", kept.rows.first?.subtitle == "Plugin · old words (tc, case)")
  } else {
    fail(file, "the share with a live row parses", "")
  }
}
/// Lines the VPN list says, collected for a check.
final class VPLines: @unchecked Sendable {
  private let lock = NSLock()
  private var lines: [String] = []
  func add(_ l: String) { lock.lock(); lines.append(l); lock.unlock() }
  var all: [String] { lock.lock(); defer { lock.unlock() }; return lines }
}

/// The VPN list over stand-in CLIs, step 7.3c, docs/DESIGN-APP-VPN.md: shell scripts named mullvad and
/// ivpn that print the text each CLI prints, invented hosts and documentation addresses, and write
/// down every run, so the list's reads, connects and files are the ones the live list makes.
/// A stand-in Wi-Fi interface, set by the checks as they go.
final class FakeRadio: WFRadio, @unchecked Sendable {
  private let lock = NSLock()
  private var _device: String? = "en0"
  private var _details = WFDetails(power: true, transmitRate: 400, rssi: -52)
  private var _current: String? = "Harbor Lane"
  private var _found: [WFScanned] = []
  private var _cached: [WFScanned] = []
  var direct: [String: String] = [:]
  /// Passwords the stand-in refuses, as a router refuses a wrong one.
  var refused: Set<String> = []
  /// Seconds after a direct join lands before the interface names it, nil for never.
  var reportsAfter: Double?
  private var _calls: [String] = []
  func set(device: String?? = nil, details: WFDetails? = nil, current: String?? = nil, found: [WFScanned]? = nil,
           cached: [WFScanned]? = nil) {
    lock.lock(); defer { lock.unlock() }
    if let cached { _cached = cached }
    if let device { _device = device }
    if let details { _details = details }
    if let current { _current = current }
    if let found { _found = found }
  }
  var calls: [String] { lock.lock(); defer { lock.unlock() }; return _calls }
  func device() -> String? { lock.lock(); defer { lock.unlock() }; return _device }
  func details() -> WFDetails { lock.lock(); defer { lock.unlock() }; return _details }
  func current() -> String? { lock.lock(); defer { lock.unlock() }; return _current }
  func scan() -> [WFScanned] { lock.lock(); defer { lock.unlock() }; _calls.append("scan"); return _found }
  func associate(_ name: String, password: String?) -> WFRun? {
    lock.lock(); defer { lock.unlock() }
    guard let said = direct[name] else { return nil }
    _calls.append("associate \(name)" + (password.map { " " + $0 } ?? ""))
    if let password, refused.contains(password) { return WFRun(code: -3924, out: "", err: "-3924 wrong password") }
    // A join that lands names the network once macOS reports it, where a check asks for that.
    if said.isEmpty, let wait = reportsAfter {
      DispatchQueue.global().asyncAfter(deadline: .now() + wait) { self.set(current: .some(name)) }
    }
    return WFRun(code: said.isEmpty ? 0 : 1, out: "", err: said)
  }
  func cached() -> [WFScanned] { lock.lock(); defer { lock.unlock() }; _calls.append("cached"); return _cached }
  func setPower(_ on: Bool) { lock.lock(); defer { lock.unlock() }; _calls.append("power \(on)") }
  func disassociate() { lock.lock(); defer { lock.unlock() }; _calls.append("disassociate") }
}

/// The passwords the list keeps, in memory, standing in for the keychain.
final class FakeSecrets: WFSecrets, @unchecked Sendable {
  private let lock = NSLock()
  private var kept: [String: String] = [:]
  var all: [String: String] { lock.lock(); defer { lock.unlock() }; return kept }
  func password(_ network: String) -> String? { lock.lock(); defer { lock.unlock() }; return kept[network] }
  func keep(_ network: String, _ password: String) -> Bool { lock.lock(); kept[network] = password; lock.unlock(); return true }
  func forget(_ network: String) { lock.lock(); kept[network] = nil; lock.unlock() }
}

/// Things the list said or asked, kept for the checks.
final class WifiSaid: @unchecked Sendable {
  private let lock = NSLock()
  private var items: [String] = []
  var password: String? = "correct horse"
  var now: Double = 1000
  func add(_ s: String) { lock.lock(); items.append(s); lock.unlock() }
  var all: [String] { lock.lock(); defer { lock.unlock() }; return items }
  func clear() { lock.lock(); items = []; lock.unlock() }
}

/// What Olm keeps on this Mac, docs/DESIGN-APP-STORAGE.md: every core plugin that declares storage is
/// in the list Olm Settings is handed, each item has its own id and lies under ~/.olm, removing one
/// never removes another, and what no declaration claims is found under the roots.
func runStored() {
  let file = "stored"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  // The same list main.swift hands Olm Settings, kept in step by the count of declarations below.
  let all: [Stored] = Stored.olm + Clipboard.stored + Emoji.stored + FileSearchSource.stored + InputSources.stored
    + KeepAwake.stored + MenuSearch.stored + Vpn.stored + Wifi.stored + Workspaces.stored + SpeedTest.stored + TmuxSessions.stored
  let plugins = root.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("app/Plugins")
  var declaring = 0
  for case let f as URL in FileManager.default.enumerator(at: plugins, includingPropertiesForKeys: nil)?.allObjects ?? []
    where f.pathExtension == "swift" {
    if (try? String(contentsOf: f, encoding: .utf8))?.contains("public static let stored") == true { declaring += 1 }
  }
  check("every plugin that declares storage is in the list", declaring == 11, "\(declaring) declare, the list names 11")
  check("each item has an id of its own", Set(all.map(\.id)).count == all.count)
  let home = URL(fileURLWithPath: "/Users/someone")
  let paths = all.compactMap { $0.url(home: home)?.path }
  check("every file and folder is under ~/.olm", paths.allSatisfy { $0.hasPrefix("/Users/someone/.olm/") }, "\(paths)")
  let nested = paths.flatMap { a in paths.filter { b in b != a && b.hasPrefix(a + "/") }.map { a + " holds " + $0 } }
  check("removing one item never removes another", nested.isEmpty, "\(nested)")
  check("what is shared with Olm for Hammerspoon says so", all.filter(\.shared).map(\.id).sorted()
    == ["clipboard.history", "emoji.recent", "fileSearch.index", "inputsources.recent", "olm.logs", "olm.settingsHammerspoon",
        "speedtest.history", "vpn.state", "workspaces.layouts"], "\(all.filter(\.shared).map(\.id).sorted())")

  // What no declaration claims, over a made up home.
  let fm = FileManager.default
  let tmp = fm.temporaryDirectory.appendingPathComponent("olm-stored-\(getpid())")
  try? fm.removeItem(at: tmp)
  defer { try? fm.removeItem(at: tmp) }
  for d in [".olm/data/clipboard", ".olm/data/speedtest", ".olm/data/someplugin", ".olm/state/filesearch/menusearch", ".olm/cache/icons", ".olm/run"] {
    try? fm.createDirectory(at: tmp.appendingPathComponent(d), withIntermediateDirectories: true)
  }
  for f in [".olm/state/settings.json", ".olm/state/filesearch/frecency.json", ".olm/log/trace.log", ".olm/run/bridge.sock"] {
    fm.createFile(atPath: tmp.appendingPathComponent(f).path, contents: Data("x".utf8))
  }
  let left = Stored.unclaimed(all, home: tmp)
  check("what nothing declares is listed, and nothing declared or under run is",
    left.map(\.key) == ["~/.olm/data/someplugin", "~/.olm/cache/icons"], "\(left.map(\.key))")
  check("an item not declared is a folder or a file as it is on disk, and counts as shared",
    left.first?.place == .folder("~/.olm/data/someplugin") && left.allSatisfy(\.shared))
  let clip = all.first { $0.id == "clipboard.history" }!
  fm.createFile(atPath: tmp.appendingPathComponent(".olm/data/clipboard/history.json").path, contents: Data(count: 2048))
  let held = clip.amount(home: tmp)
  check("an item says how much it holds, and nothing once removed", held == "2 KB" && clip.remove(home: tmp)
    && clip.amount(home: tmp) == nil && !fm.fileExists(atPath: tmp.appendingPathComponent(".olm/data/clipboard").path),
    "\(String(describing: held))")
}

/// The Wi-Fi list, step 7.4c, docs/DESIGN-APP-WIFI.md, over a stand-in radio and a networksetup script
/// that prints what the checks put beside it and writes down every run.
/// A stand-in for CoreAudio, its calls recorded.
final class FakeAudio: AUSystem, @unchecked Sendable {
  let lock = NSLock()
  var outs: [AUDevice]
  var ins: [AUDevice]
  var curOut: String?
  var curIn: String?
  var state: VOState?
  var calls: [String] = []
  init(outs: [AUDevice], ins: [AUDevice], curOut: String?, curIn: String?, state: VOState?) {
    self.outs = outs; self.ins = ins; self.curOut = curOut; self.curIn = curIn; self.state = state
  }
  func outputs() -> [AUDevice] { lock.withLock { outs } }
  func inputs() -> [AUDevice] { lock.withLock { ins } }
  func current(output: Bool) -> String? { lock.withLock { output ? curOut : curIn } }
  func setDefault(_ uid: String, output: Bool) -> Bool {
    lock.withLock {
      calls.append("default \(output ? "output" : "input") \(uid)")
      guard (output ? outs : ins).contains(where: { $0.uid == uid }) else { return false }
      if output { curOut = uid } else { curIn = uid }
      return true
    }
  }
  func output() -> VOState? { lock.withLock { state } }
  func setVolume(_ level: Int) { lock.withLock { calls.append("volume \(level)"); state?.volume = Double(level) } }
  func setMuted(_ muted: Bool) { lock.withLock { calls.append("muted \(muted)"); state?.muted = muted } }
  var log: [String] { lock.withLock { calls } }
}

func runAudioList() async {
  let file = "audio list"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let sys = FakeAudio(outs: [AUDevice(uid: "spk", name: "MacBook Pro Speakers"), AUDevice(uid: "cans-o", name: "Studio Cans")],
    ins: [AUDevice(uid: "mic", name: "MacBook Pro Microphone"), AUDevice(uid: "cans-i", name: "Studio Cans")],
    curOut: "spk", curIn: "mic", state: nil)
  let audio = Audio(system: sys)
  let level = await audio.open(query: "")
  check("the placeholder", level.placeholder == "Search audio devices", level.placeholder)
  let rows = (try? await audio.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("outputs then inputs, the one in use first on each side", rows.map(\.key) == ["output:spk", "output:cans-o", "input:mic", "input:cans-i"],
    "\(rows.map(\.key))")
  check("the one in use wears the ring, the others their side", rows.map { $0.icon } == [.symbol("circle.inset.filled"), .symbol("speaker.wave.3"),
    .symbol("circle.inset.filled"), .symbol("mic")], "\(rows.map { $0.icon })")
  check("the side said and searched", rows[1].subtitle == "Output" && rows[1].filterText == "Studio Cans Output"
    && rows[0].subtitle == "Output, in use", "\(rows[1])")
  let effects = await audio.choose(Pick(key: "output:cans-o", query: ""))
  check("choosing a row switches that side and keeps the list up", sys.log == ["default output cans-o"] && effects == [.rows(hold: true)],
    "\(sys.log) \(effects)")
  let after = (try? await audio.rows(Query(text: "", generation: 2)))?.rows ?? []
  check("the ring moves at once", after.first?.key == "output:cans-o" && after.first?.subtitle == "Output, in use", "\(after.map(\.key))")
  check("an unknown row does nothing", (await audio.choose(Pick(key: "output:gone", query: ""))).isEmpty && sys.log.count == 1, "\(sys.log)")
  let empty = Audio(system: FakeAudio(outs: [], ins: [], curOut: nil, curIn: nil, state: nil))
  _ = await empty.open(query: "")
  let none = (try? await empty.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("no devices is one inert pinned row", none.count == 1 && none[0].inert && none[0].pinned && none[0].title == "No audio devices", "\(none)")
  check("the manifest", audio.manifest.name == "audio" && audio.manifest.title == "Audio Devices")
}

func runVolumeList() async {
  let file = "volume list"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let sys = FakeAudio(outs: [], ins: [], curOut: nil, curIn: nil, state: VOState(name: "Studio Cans", volume: 30, muted: true))
  let vol = Volume(system: sys)
  let level = await vol.open(query: "")
  check("a value field, one row tall", level.placeholder == "Volume" && level.ranking == .source && level.fit)
  func row(_ q: String) async -> Row? { (try? await vol.rows(Query(text: q, generation: 1)))?.rows.first }
  let empty = await row("")
  check("the empty field says the level", empty?.title == "Volume 30%, muted" && empty?.inert == true
    && empty?.icon == .symbol("speaker.slash"), "\(String(describing: empty))")
  let set = await row("55")
  check("a level is a row that acts", set?.title == "Set Volume to 55%" && set?.inert == false && set?.key == "set", "\(String(describing: set))")
  check("a bad value is inert", await row("140")?.inert == true)
  let effects = await vol.choose(Pick(key: "set", query: "55"))
  check("choosing a level sets it, unmutes and closes", sys.log == ["volume 55", "muted false"] && effects == [.hide], "\(sys.log) \(effects)")
  check("an inert row does nothing", (await vol.choose(Pick(key: "none", query: "140"))).isEmpty && sys.log.count == 2, "\(sys.log)")
  _ = await vol.choose(Pick(key: "mute", query: "mu"))
  check("mute", sys.log.last == "muted true", "\(sys.log)")
  let stale = await vol.choose(Pick(key: "set", query: "mu"))
  check("a pick whose key no longer matches its text does nothing", stale.isEmpty && sys.log.count == 3, "\(sys.log)")
  let fixed = Volume(system: FakeAudio(outs: [], ins: [], curOut: nil, curIn: nil, state: VOState(name: "Desk Display", volume: nil, muted: false)))
  let r = (try? await fixed.rows(Query(text: "40", generation: 1)))?.rows.first
  check("a device with no volume control", r?.title == "Desk Display has no volume control" && r?.inert == true, "\(String(describing: r))")
  check("the manifest", vol.manifest.name == "volume" && vol.manifest.title == "Volume")
}

/// A stand-in machine for Screen Capture, what it would do recorded.
final class FakeCapture: CPSystem, @unchecked Sendable {
  let lock = NSLock()
  var macshot = true, macshotRunning = true, schemeOwner: String? = CPModel.macshotBundleID
  var calls: [String] = []
  func installed(_ bundleID: String) -> Bool { lock.withLock { macshot } }
  func running(_ bundleID: String) -> Bool { lock.withLock { macshotRunning } }
  func handler(_ scheme: String) -> String? { lock.withLock { schemeOwner } }
  func canOpen() -> Bool { true }
  func openInBackground(_ url: String) -> Bool { lock.withLock { calls.append("open " + url) }; return true }
  func keystroke(_ chord: CPChord) -> Bool {
    lock.withLock { calls.append("key " + (chord.mods + [chord.key]).joined(separator: "+")) }; return true
  }
  var allowed = true, selected = true, lines: [String]? = ["first line", "second"]
  func screenAllowed() -> Bool { lock.withLock { allowed } }
  func askScreen() { lock.withLock { calls.append("ask screen") } }
  func selectArea() async -> URL? {
    lock.withLock { calls.append("select") }
    return lock.withLock { selected } ? URL(fileURLWithPath: "/nonexistent/olm-ocr-check.png") : nil
  }
  func wholeScreen() async -> URL? {
    lock.withLock { calls.append("whole screen") }
    return URL(fileURLWithPath: "/nonexistent/olm-ocr-check.png")
  }
  func keep(_ image: URL) { lock.withLock { calls.append("keep") } }
  func recognize(_ image: URL) -> [String]? { lock.withLock { lines } }
  func copy(_ text: String) { lock.withLock { calls.append("copy " + text) } }
  var log: [String] { lock.withLock { calls } }
}

/// Color Picker's run, step 7.12, docs/DESIGN-APP-EYEDROPPER.md, over a sampler that answers what
/// the check sets and holds its answer until released, so a second press while it is up is seen.
final class FakeSampler: EPSystem, @unchecked Sendable {
  let lock = NSLock()
  var answer: (Double, Double, Double)? = (1, 0.5, 0)
  var shown = 0
  var copied: [String] = []
  var pending: (@Sendable ((Double, Double, Double)?) -> Void)?
  func sample(_ done: @escaping @Sendable ((Double, Double, Double)?) -> Void) {
    lock.withLock { shown += 1; pending = done }
  }
  func release() {
    let (done, answer) = lock.withLock { (pending, self.answer) }
    lock.withLock { pending = nil }
    done?(answer)
  }
  func copy(_ text: String) { lock.withLock { copied.append(text) } }
}

func runColorPickerRun() {
  let file = "colorpicker run"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  check("hex of white", ColorPicker.hex(1, 1, 1) == "#FFFFFF")
  check("hex of black", ColorPicker.hex(0, 0, 0) == "#000000")
  check("hex rounds each channel", ColorPicker.hex(0.5, 0.2, 0.998) == "#8033FE", ColorPicker.hex(0.5, 0.2, 0.998))
  check("hex holds a channel past the ends", ColorPicker.hex(1.2, -0.1, 0.5) == "#FF0080", ColorPicker.hex(1.2, -0.1, 0.5))
  let sys = FakeSampler()
  nonisolated(unsafe) var logged: [String] = [], shown: [String] = []
  let picker = ColorPicker(system: sys, log: { logged.append($0) }, show: { shown.append($0) })
  picker.pick()
  check("the sampler shown and up", sys.shown == 1 && picker.isActive)
  picker.pick()
  check("a second press while it is up does nothing", sys.shown == 1 && logged.last?.contains("nothing done") == true, "\(logged)")
  sys.release()
  check("the colour copied as hex", sys.copied == ["#FF8000"], "\(sys.copied)")
  check("and shown", shown == ["#FF8000"] && !picker.isActive, "\(shown)")
  sys.answer = nil
  picker.pick(); sys.release()
  check("Escape copies nothing and shows nothing", sys.copied.count == 1 && shown.count == 1, "\(sys.copied) \(shown)")
  check("and is logged", logged.last == "sampler left, nothing copied", "\(logged)")
  picker.pick()
  check("it opens again after Escape", sys.shown == 3)
}

func runCaptureRun() async {
  let file = "capture run"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let sys = FakeCapture()
  nonisolated(unsafe) var order: [String]? = nil
  nonisolated(unsafe) var said: [String] = [], told: [String] = []
  let capture = Capture(system: sys, names: { order }, log: { said.append($0) }, say: { told.append($0) })
  check("a screenshot through macshot", capture.run("captureArea") == "macshot" && sys.log == ["open macshot://capture"], "\(sys.log)")
  check("to the clipboard", capture.run("captureAreaClipboard") == "macshot" && sys.log.last == "open macshot://quick-capture")
  check("recording", capture.run("recordArea") == "macshot" && sys.log.last == "open macshot://record")
  check("nothing said while every backend is up", said.isEmpty && told.isEmpty, "\(said) \(told)")
  // OCR, the app's own.
  check("OCR is the app's own", capture.run("ocrArea") == "macocr")
  await capture.ocrRuns?.value
  check("the area selected, its lines copied", Array(sys.log.suffix(3)) == ["select", "copy first line\nsecond", "keep"], "\(sys.log)")
  check("and said", told.last == "Text copied, 17 characters", "\(told)")
  sys.lines = ["one"]
  _ = capture.run("ocrArea"); await capture.ocrRuns?.value
  check("one line said by its characters", told.last == "Text copied, 3 characters", "\(told)")
  sys.lines = []
  _ = capture.run("ocrArea"); await capture.ocrRuns?.value
  check("no text said, nothing copied", told.last == "No text found in that area" && Array(sys.log.suffix(2)) == ["select", "keep"], "\(told) \(sys.log)")
  check("no text logged with the kept picture", said.last?.contains("no text in the area") == true, "\(said)")
  capture.check(); await capture.ocrRuns?.value
  check("the check reads the whole screen, logs and says nothing", Array(sys.log.suffix(2)) == ["whole screen", "keep"]
    && said.last == "check, 0 line(s) on the screen" && told.last == "No text found in that area", "\(said) \(told) \(sys.log)")
  sys.lines = nil
  _ = capture.run("ocrArea"); await capture.ocrRuns?.value
  check("an unreadable selection said", told.last == "OCR could not read that area", "\(told)")
  sys.lines = ["x"]
  sys.selected = false
  let before = told.count
  _ = capture.run("ocrArea"); await capture.ocrRuns?.value
  check("a cancelled selection says nothing", told.count == before && sys.log.last == "select", "\(told)")
  sys.selected = true
  sys.allowed = false
  _ = capture.run("ocrArea")
  check("no Screen Recording asks macOS and says where to turn it on",
    sys.log.last == "ask screen" && told.last == Capture.screenDenied, "\(sys.log) \(told)")
  sys.allowed = true
  // macshot standing aside.
  said.removeAll()
  sys.macshotRunning = false
  check("macshot quit falls to the shortcut", capture.run("captureArea") == "native" && sys.log.last == "key cmd+shift+4", "\(sys.log)")
  check("the clipboard shortcut", capture.run("captureAreaClipboard") == "native" && sys.log.last == "key cmd+ctrl+shift+4")
  check("the recording toolbar", capture.run("recordArea") == "native" && sys.log.last == "key cmd+shift+5")
  check("its reason said once", said == ["macshot unavailable, not running"], "\(said)")
  sys.macshotRunning = true
  _ = capture.run("captureArea")
  check("and its return said", said.last == "macshot available", "\(said)")
  sys.schemeOwner = "com.example.other"
  _ = capture.run("captureArea")
  check("another app owning the scheme", said.last == "macshot unavailable, the macshot:// scheme is handled by com.example.other, not macshot", "\(said)")
  sys.schemeOwner = CPModel.macshotBundleID
  order = ["native", "macshot", "screenshotter"]
  check("the person's order", capture.run("captureArea") == "native", "\(sys.log)")
  check("an unknown name said", said.contains("no capture provider answers to 'screenshotter'"), "\(said)")
  check("OCR gone with macocr left out, and said", capture.run("ocrArea") == nil
    && said.last == "no provider handled action 'ocrArea'" && told.last == "Nothing could run OCR, Olm's log says why", "\(said) \(told)")
  order = nil
  check("an unknown action", capture.run("nothing") == nil)
}

/// A stand-in Dock, its calls recorded.
final class FakeDock: DKSystem, @unchecked Sendable {
  let lock = NSLock()
  var hid = false, instant = false
  var calls: [String] = []
  func hiding() -> Bool { lock.withLock { hid } }
  func delayInstant() -> Bool { lock.withLock { instant } }
  func setHiding(_ on: Bool) async { lock.withLock { calls.append("hiding \(on)"); hid = on } }
  func setDelay(instant v: Bool) { lock.withLock { calls.append("delay \(v)"); instant = v } }
  var log: [String] { lock.withLock { calls } }
}

func runDockList() async {
  let file = "dock list"
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let sys = FakeDock()
  let dock = Dock(system: sys)
  _ = await dock.open(query: "")
  func titles() async -> [String] { ((try? await dock.rows(Query(text: "", generation: 1)))?.rows ?? []).map(\.title) }
  let first = await titles()
  check("hiding first, then delay, titled by the action", first == ["Turn Dock Hiding On", "Make the Dock Instant"], "\(first)")
  let e = await dock.choose(Pick(key: "hiding", query: ""))
  check("choosing hiding turns it on and keeps the page up", sys.log == ["hiding true"] && e == [.rows(hold: true)], "\(sys.log) \(e)")
  let second = await titles()
  check("the row reads the new state", second == ["Turn Dock Hiding Off", "Make the Dock Instant"], "\(second)")
  _ = await dock.choose(Pick(key: "delay", query: ""))
  let third = await titles()
  check("choosing delay makes it instant", sys.log.last == "delay true" && third[1] == "Restore the Default Dock Delay", "\(sys.log) \(third)")
  _ = await dock.choose(Pick(key: "delay", query: ""))
  _ = await dock.choose(Pick(key: "hiding", query: ""))
  check("and back", sys.log == ["hiding true", "delay true", "delay false", "hiding false"], "\(sys.log)")
  let none = await dock.choose(Pick(key: "none", query: ""))
  check("an unknown row does nothing", none.isEmpty && sys.log.count == 4)
  let rows = (try? await dock.rows(Query(text: "", generation: 1)))?.rows ?? []
  check("the icons", rows.map { $0.icon } == [.symbol("dock.rectangle"), .symbol("timer")])
  check("the manifest", dock.manifest.name == "dockAutoHide" && dock.manifest.title == "Dock")
}

/// A stand-in networkQuality, each run's callbacks held for the check to drive.
final class FakeSpeedTool: STTool, @unchecked Sendable {
  final class Handle: STRun, @unchecked Sendable {
    var stopped = false
    func stop() { stopped = true }
  }
  let lock = NSLock()
  var runs: [(settings: STSettings, out: String, output: @Sendable (String) -> Void, exit: @Sendable (Int32) -> Void, handle: Handle)] = []
  var available: Bool { true }
  var live: Bool { true }
  func start(_ settings: STSettings, outPath: String, onOutput: @escaping @Sendable (String) -> Void,
             onExit: @escaping @Sendable (Int32) -> Void) -> STRun? {
    let h = Handle()
    lock.withLock { runs.append((settings, outPath, onOutput, onExit, h)) }
    return h
  }
  var last: (settings: STSettings, out: String, output: @Sendable (String) -> Void, exit: @Sendable (Int32) -> Void, handle: Handle)? {
    lock.withLock { runs.last }
  }
}

struct FakeSpeedNet: STNetworkReader {
  func found() -> STFound? { STFound(iface: "en0", wifi: true, profile: "aaaa1111", ssid: "Hilltop Cafe") }
}

func runSpeedTestList() async {
  let file = "speedtest list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-speedtest-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  let history = STHistoryFile(url: dir.appendingPathComponent("history.json"))
  let tool = FakeSpeedTool()
  let st = SpeedTest(file: history, reader: FakeSpeedNet(), tool: tool, workDir: dir.appendingPathComponent("work"),
    log: { _ in })
  func rows(_ source: any ListSource = st, _ text: String = "") async -> [Row] {
    ((try? await source.rows(Query(text: text, generation: 1)))?.rows) ?? []
  }
  func settle(_ until: () async -> Bool) async {
    for _ in 0..<100 where !(await until()) { try? await Task.sleep(nanoseconds: 20_000_000) }
  }
  _ = await st.open(query: "")
  var r = await rows()
  check("a fresh history offers a run and says there are none yet",
    r.map(\.key) == ["start", "none"] && r[0].subtitle.hasSuffix("on Hilltop Cafe") && r[1].inert, "\(r.map(\.key))")
  let started = await st.choose(Pick(key: "start", query: ""))
  check("Run test starts a run and keeps the list up", started == [.rows(hold: true)] && tool.last != nil, "\(started)")
  check("the tool is handed the settings' flags", tool.last?.settings.maxSeconds == 10 && tool.last?.out.hasSuffix(".json") == true)
  let pending = try? await st.rows(Query(text: "", generation: 2))
  check("while a run is on, the rows are pending and Stop leads", pending?.pending == true && pending?.rows.first?.key == "stop",
    "\(String(describing: pending?.rows.map(\.key)))")
  tool.last?.output("Downlink: 52.5 Mbps, 310 RPM - Uplink: 21.0 Mbps, 300 RPM\r")
  await settle { await st.preview(Pick(key: "stop", query: ""))?.page?.sections.first?.count == 2 }
  let live = await st.preview(Pick(key: "stop", query: ""))
  check("the Stop row's pane draws the live figures, pending, with its progress",
    live?.pending == true && live?.progress != nil
      && live?.page?.sections.first?.last == .figures([.init(symbol: "arrow.down", number: "52.5", unit: "Mbps"),
        .init(symbol: "arrow.up", number: "21.0", unit: "Mbps")]), "\(String(describing: live))")
  r = await rows()
  check("the Stop row says the live figures", r.first?.subtitle.hasPrefix("52.5 down, 21.0 up, 310 RPM") == true,
    "\(String(describing: r.first?.subtitle))")
  // The tool writes its answer and exits.
  let answer = #"{"dl_throughput": 52500000, "ul_throughput": 21000000, "responsiveness": 310, "base_rtt": 18, "interface_name": "en0"}"#
  if let out = tool.last?.out { try? answer.write(toFile: out, atomically: true, encoding: .utf8) }
  tool.last?.exit(0)
  await settle { !(await st.isRunning()) }
  r = await rows()
  let runKey = r.first(where: { $0.key.hasPrefix("run:") })?.key ?? ""
  check("the finished run lands in the history and the list", r.first?.key == "start" && !runKey.isEmpty
    && history.read().runs.count == 1 && !fm.fileExists(atPath: tool.last?.out ?? "/"), "\(r.map(\.key))")
  check("its title reads the figures", r[1].title == "52.5 down   21.0 up   310 RPM", r[1].title)
  let copied = await st.choose(Pick(key: runKey, query: ""))
  if case .copyText(let line)? = copied.first {
    check("Return on a run copies its summary and closes", copied.count == 2 && copied[1] == .hide
      && line.hasPrefix("52.5 Mbps down, 21.0 Mbps up, 310 RPM, 194 ms under load, Hilltop Cafe, "), line)
  } else { check("Return on a run copies its summary", false, "\(copied)") }
  let result = await st.preview(Pick(key: runKey, query: ""))
  check("a run's pane is its page", result?.page?.sections.first == [.figures([.init(symbol: "arrow.down", number: "52.5", unit: "Mbps"),
    .init(symbol: "arrow.up", number: "21.0", unit: "Mbps")])], "\(String(describing: result?.page?.sections.first))")
  let trend = await st.preview(Pick(key: "start", query: ""))
  check("Run test's pane is the trend", trend?.page?.sections.first?.first == .heading("TREND", facts: "1 runs"),
    "\(String(describing: trend?.page?.sections.first))")
  // A run with no answer, and a run stopped.
  _ = await st.choose(Pick(key: "start", query: ""))
  tool.last?.exit(1)
  await settle { !(await st.isRunning()) }
  r = await rows()
  check("a run that wrote nothing says why", r.contains { $0.key == "failed" && $0.subtitle == "the run did not finish" },
    "\(r.map(\.key))")
  _ = await st.choose(Pick(key: "start", query: ""))
  _ = await st.choose(Pick(key: "stop", query: ""))
  r = await rows()
  let stillRunning = await st.isRunning()
  check("Stop ends the run, keeps nothing and says nothing", tool.last?.handle.stopped == true && !stillRunning
    && !r.contains { $0.key == "failed" } && history.read().runs.count == 1, "\(r.map(\.key))")
  // The actions pane.
  let choices = await st.choices("setRuntime", on: Pick(key: "start", query: ""))
  check("a setting's choices mark the one in force", choices.map(\.ref) == ["10", "20", "30"] && choices[0].current,
    "\(choices.map { ($0.ref, $0.current) })")
  _ = await st.run("setRuntime", on: Pick(key: "start", query: ""), choice: "30")
  _ = await st.run("setRelay", on: Pick(key: "start", query: ""), choice: "true")
  check("choosing one writes it into the shared file", history.read().settings.maxSeconds == 30
    && history.read().settings.privateRelay == true, "\(history.read().settings)")
  r = await rows()
  check("and the run's subtitle says it", r[0].subtitle.hasPrefix("both directions, one at a time, private relay, 30s"), r[0].subtitle)
  let hasRuns = await st.applies("hasRuns", on: Pick(key: "start", query: ""))
  let hasHistory = await st.applies("hasHistory", on: Pick(key: "start", query: ""))
  check("the gates", hasRuns && hasHistory)
  // Naming the network.
  guard let naming = await st.pushed("name") else { return check("Name This Network opens a level", false) }
  _ = await naming.open(query: "")
  let named = await rows(naming, "  Home  ")
  check("the naming level offers the typed name, trimmed", named.map(\.title) == ["Back", "Call it Home"], "\(named.map(\.title))")
  let popped = await naming.choose(Pick(key: "nameSet", query: "Home"))
  check("saving it steps back and keeps it", popped == [.pop] && history.read().names["wifi:aaaa1111"] == "Home",
    "\(popped) \(history.read().names)")
  r = await rows()
  check("the list says the given name", r[0].subtitle.hasSuffix("on Home"), r[0].subtitle)
  // Other networks.
  history.change { h in
    var other = STRecord()
    other.at = 1_700_000_000
    other.net = "iface:en7"
    other.label = "en7"
    other.kind = "wired"
    other.down = 900_000_000
    h.runs.append(other)
  }
  r = await rows()
  check("a second network with runs shows Other networks", r.last?.key == "networks", "\(r.map(\.key))")
  check("which opens its level", await st.choose(Pick(key: "networks", query: "")) == [.push("networks")])
  guard let nets = await st.pushed("networks") else { return check("the networks level", false) }
  let netRows = await rows(nets)
  check("Back, then each network newest first", netRows.map(\.key) == ["back", "net:wifi:aaaa1111", "net:iface:en7"]
    && netRows[1].subtitle.hasSuffix("connected now"), "\(netRows.map(\.key))")
  check("a network opens its runs", await nets.choose(Pick(key: "net:iface:en7", query: "")) == [.push("net:iface:en7")])
  guard let runsLevel = await nets.pushed("net:iface:en7") else { return check("the runs level", false) }
  check("its runs, Back first", await rows(runsLevel).map(\.key) == ["back", "run:1700000000"])
  check("Back pops", await runsLevel.choose(Pick(key: "back", query: "")) == [.pop])
  // Clearing.
  check("clearing asks first", await st.choices("clearNetwork", on: Pick(key: "start", query: "")).first?.cancel == true)
  _ = await st.run("clearNetwork", on: Pick(key: "start", query: ""), choice: "clear")
  let stillHasRuns = await st.applies("hasRuns", on: Pick(key: "start", query: ""))
  check("Clear This Network keeps every other network", history.read().runs.map(\.net) == ["iface:en7"] && !stillHasRuns)
  _ = await st.run("clearEverything", on: Pick(key: "start", query: ""), choice: "clear")
  check("Clear Every Network empties it, names and settings kept", history.read().runs.isEmpty
    && history.read().names["wifi:aaaa1111"] == "Home" && history.read().settings.maxSeconds == 30)
  // A page laid out with the recorded pane tokens: the curve a line, the bars filled, the arrows symbols,
  // every figure's number in a slot as wide as its widest digits.
  if let data = try? Data(contentsOf: root.appendingPathComponent("chooser/pane.json")),
    let tokens = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let T = PaneTokens((tokens["tokens"] as? [String: Any])?["dark"]) {
    let page = OlmKit.Preview(name: "", page: .init([
      [.figures([.init(symbol: "arrow.down", number: "52.5", unit: "Mbps"), .init(symbol: "arrow.up", number: "1.0", unit: "Mbps")])],
      [.heading("DOWNLOAD", facts: "Peak 60 Mbps"), .curve([10, 60, 30], color: "primary", height: 30)],
      [.bars([5, 10], color: "secondary", height: 30, mark: true), .paragraph("words")],
    ]))
    let paint = PanePainter.paint(page, frame: PaneFrame(w: 400, h: 300), tokens: T, measure: PaneMeasure())
    let strokes = paint.items.compactMap { if case .stroke(let p, let w, _, let round) = $0 { return (p, w, round) } else { return nil } }
    let symbols = paint.items.compactMap { if case .symbol(let n, _, _, _, _) = $0 { return n } else { return nil } }
    let fills = paint.items.compactMap { if case .fill(let r, _, let c) = $0 { return (r, c) } else { return nil } }
    let numbers = paint.items.compactMap { if case .text(let t) = $0, t.string.contains(".") { return t } else { return nil } }
    check("a page draws its arrows as symbols", symbols == ["arrow.down", "arrow.up"], "\(symbols)")
    check("a curve is a round line over a baseline, the bars two over another",
      strokes.count == 3 && strokes[1].0.count == 3 && strokes[1].2 && !strokes[0].2 && !strokes[2].2,
      "\(strokes.map { ($0.0.count, $0.2) })")
    check("the peak reaches the top of the graph", strokes.count == 3 && abs((strokes[0].0[0].y - strokes[1].0[1].y) - 29) < 0.01)
    check("two bars and the newest marked", fills.count == 3 && fills.allSatisfy { $0.1 == T.colors["secondary"] }, "\(fills.count)")
    check("each number right aligned in its slot, 1.0 as wide as 52.5's shape is for its own",
      numbers.count == 2 && numbers.allSatisfy { $0.align == "right" } && numbers[0].frame.w > numbers[1].frame.w,
      "\(numbers.map(\.frame))")
  } else {
    fail(file, "the pane tokens", "chooser/pane.json has none")
  }
  // The file is the Lua's shape.
  let doc = (try? JSONSerialization.jsonObject(with: Data(contentsOf: history.url))) as? [String: Any]
  check("the file holds runs, names and settings", doc?["runs"] is [Any] && doc?["names"] is [String: Any]
    && (doc?["settings"] as? [String: Any])?["maxSeconds"] as? Int == 30, "\(String(describing: doc))")
}

/// A stand-in system for Local Servers: invented processes, each tool's answer canned, every signal
/// and docker call written down, a clock that moves a second a reading.
final class FakeProcSystem: PRSystem, @unchecked Sendable {
  let lock = NSLock()
  var calls: [String] = []
  var signals: [String] = []
  var cpuTick = 0.0
  var clock = 100.0
  var guarded: [(pid: Int?, name: String)] = []
  let hasDocker = true
  let user: String? = "sam"
  let home = "/Users/sam"
  static let procs = """
     601     1   601  50000      05:00 node /Users/sam/Development/shop/node_modules/.bin/next dev
     602   601   601  20000      04:59 node /Users/sam/Development/shop/node_modules/next/dist/server/worker.js
     700     1   700  30000      10:00 python3 manage.py runserver
    """
  func run(_ tool: PRTool, _ a: [String], limit: Double) async -> (out: String?, err: String?) {
    lock.withLock { calls.append("\(tool) " + a.joined(separator: " ")) }
    switch tool {
    case .docker:
      if a.first == "ps" { return ("abc123def4567890|shop-web-1|nginx:1.25|0.0.0.0:8080->80/tcp|Up 5 minutes\n", nil) }
      return ("", nil)
    case .lsof:
      if a.contains("-sTCP:LISTEN") { return ("p601\ncnode\nn*:3000\nn[::1]:3000\n", nil) }
      return ("p601\nn/Users/sam/Development/shop\np602\nn/Users/sam/Development/shop\np700\nn/Users/sam/Development/blog\n", nil)
    case .ps:
      if a == PRModel.procsArgs { return (Self.procs, nil) }
      if a == PRModel.groupsArgs { return ("", nil) }
      if a == PRModel.sampleArgs {
        let t = lock.withLock { () -> Double in cpuTick += 1; return cpuTick }
        return (String(format: " 601 601 50000 0:%05.2f\n 602 601 20000 0:00.50\n 700 700 30000 0:%05.2f\n", t, t * 2), nil)
      }
      return (" 601 node\n 602 node\n 700 python3\n", nil)
    }
  }
  func signal(_ name: String, _ target: String) -> String? {
    lock.withLock { signals.append(name + " " + target) }
    return nil
  }
  func protected() -> [(pid: Int?, name: String)] { lock.withLock { guarded } }
  func monotonic() -> Double { lock.withLock { clock += 1; return clock } }
  func now() -> Int { 1790000000 }
}

func runProcessesList() async {
  let file = "processes list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-processes-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  func policy(_ confirmAbove: Int) {
    try? """
      devRoots = ["Development"]
      [stop]
      graceSeconds = 0
      confirmAbove = \(confirmAbove)
      [metrics]
      intervalSeconds = 0.1
      """.write(to: dir.appendingPathComponent("processes.toml"), atomically: true, encoding: .utf8)
  }
  func settle(_ until: @escaping () async -> Bool) async {
    for _ in 0..<50 where !(await until()) { try? await Task.sleep(nanoseconds: 20_000_000) }
  }
  policy(8)
  let sys = FakeProcSystem()
  let said = Said()
  let pr = Processes(system: sys, config: dir, notify: { said.add($0) }, log: { _ in })
  let q = Query(text: "", generation: 1)
  _ = await pr.open(query: "")
  let first = (try? await pr.rows(q)) ?? RowsAnswer(rows: [])
  check("the three sources merged, port holder, container, then the portless runtime",
    first.rows.map(\.key) == ["pid:601", "container:abc123def4567890", "pgid:700"], "\(first.rows.map(\.key))")
  check("titled by folder and ports, the container by name", first.rows.map(\.title) == ["shop   :3000", "shop-web-1   :8080", "blog"],
    "\(first.rows.map(\.title))")
  check("the claim drops the port holder's own group from the runtimes", !first.rows.contains { $0.key == "pgid:601" })
  let icons = first.rows.map(\.icon)
  if case .glyph(let next)? = icons[0], case .glyph(let whale)? = icons[1], case .glyph(let django)? = icons[2] {
    check("Next's triangle in the system font, its tint for each half",
      next.char == "\u{25b2}" && next.system && next.dark == "#EDEDED" && next.light == "#1A1A1A" && next.emoji == "▲")
    check("the container wears the whale, the runtime Django's mark", whale.char == "\u{e650}" && django.dark == "#44B78B"
      && django.light == "#44B78B")
  } else {
    check("every row wears a glyph", false, "\(icons)")
  }
  let samplingNow = await pr.sampling()
  check("the rows answer pending while the sampler runs", first.pending && samplingNow)
  // Two samples give a CPU figure.
  await settle { (await pr.latest())["pid:601"]?.cpu != nil }
  let live = (try? await pr.rowsLanded(q)) ?? nil
  check("a sample redraws the rows, the figures leading the subtitle", live?.rows.first?.subtitle.hasPrefix("") == true
    && (live?.rows.first?.subtitle.contains("%") ?? false), "\(live?.rows.first?.subtitle ?? "nil")")
  let readNow = await pr.latest()
  check("the container is not sampled", readNow["container:abc123def4567890"] == nil)
  // The pane.
  let pane = await pr.preview(Pick(key: "pid:601", query: ""))
  let headings = pane?.page?.sections.compactMap { s -> String? in if case .heading(let h, _)? = s.first { return h } else { return nil } }
  check("the pane: live blocks, the sections, the tree last", headings == ["CPU", "MEMORY", "PORTS", "DIRECTORY", "COMMAND", "TREE"]
    && pane?.live == true, "\(String(describing: headings))")
  if case .code(let d, _)? = pane?.page?.sections[3].last {
    check("the folder under home with ~", d == "~/Development/shop", d)
  } else { check("the folder section", false) }
  let box = await pr.preview(Pick(key: "container:abc123def4567890", query: ""))
  let boxHeadings = box?.page?.sections.compactMap { s -> String? in if case .heading(let h, _)? = s.first { return h } else { return nil } }
  check("a container's pane, no live block, its image and id", boxHeadings == ["PORTS", "IMAGE", "CONTAINER"] && box?.live == false,
    "\(String(describing: boxHeadings))")
  // Sort by Load, the busiest first.
  let sortEffect = await pr.run("sortByLoad", on: Pick(key: "pid:601", query: ""))
  check("Sort by Load reorders and lands on the top", sortEffect == [.rows(hold: false)])
  let sorted = (try? await pr.rows(q))?.rows.map(\.key) ?? []
  check("the runtime burning two seconds a second leads", sorted.first == "pgid:700", "\(sorted)")
  // A stop.
  let stop = await pr.choose(Pick(key: "pid:601", query: ""))
  check("Return on a small group hides the list", stop == [.hide], "\(stop)")
  await settle { !said.lines.isEmpty }
  check("TERM to the group, nothing survived, said on the toast", sys.signals == ["TERM -601"] && said.lines == ["stopped 2 processes"],
    "\(sys.signals) \(said.lines)")
  // Force Stop.
  let forced = await pr.run("stopForced", on: Pick(key: "pgid:700", query: ""))
  check("Force Stop hides at once", forced == [.hide])
  await settle { said.lines.count >= 2 }
  check("and kills with no grace", sys.signals.last == "KILL -700" && said.lines.last == "killed 1 process", "\(sys.signals) \(said.lines)")
  // A container.
  _ = await pr.choose(Pick(key: "container:abc123def4567890", query: ""))
  await settle { said.lines.count >= 3 }
  check("a container stops through docker with the grace", sys.calls.contains("docker stop --time 0 abc123def4567890")
    && said.lines.last == "stopped shop-web-1", "\(said.lines)")
  // Refused.
  sys.lock.withLock { sys.guarded = [(700, "Olm")] }
  _ = await pr.choose(Pick(key: "pgid:700", query: ""))
  await settle { said.lines.count >= 4 }
  check("a group holding Olm itself is refused", said.lines.last == "refusing, group contains Olm", "\(said.lines)")
  sys.lock.withLock { sys.guarded = [] }
  // Rescan.
  let scans = sys.calls.filter { $0.hasPrefix("docker ps") }.count
  let rescan = await pr.run("refresh", on: Pick(key: "pid:601", query: ""))
  check("Rescan scans again in place", rescan == [.rows(hold: true), .refreshPreview]
    && sys.calls.filter { $0.hasPrefix("docker ps") }.count == scans + 1)
  await pr.close()
  let stillSampling = await pr.sampling()
  let afterClose = (try? await pr.rowsLanded(q)) ?? nil
  check("closing stops the sampler", !stillSampling && afterClose == nil)
  // The confirm.
  policy(1)
  let big = Processes(system: sys, config: dir, notify: { said.add($0) }, log: { _ in })
  _ = await big.open(query: "")
  let asks = await big.choose(Pick(key: "pid:601", query: ""))
  check("a group past confirmAbove asks first", asks == [.push("confirm")])
  guard let level = await big.pushed("confirm") else { return check("the confirm level", false) }
  let asked = (try? await level.rows(q))?.rows ?? []
  check("Keep It Running first, Stop Anyway saying why", asked.map(\.title) == ["Keep It Running", "Stop Anyway"]
    && asked[1].subtitle == "2 processes, confirm to stop" && asked.allSatisfy(\.pinned), "\(asked.map(\.subtitle))")
  let askedPane = await level.preview(Pick(key: "keep", query: ""))
  check("the pane still describes the row asked about", askedPane?.page != nil)
  let kept = await level.choose(Pick(key: "keep", query: ""))
  check("Keep It Running steps back", kept == [.pop])
  _ = await big.choose(Pick(key: "pid:601", query: ""))
  let before = sys.signals.count
  let anyway = await level.choose(Pick(key: "stop", query: ""))
  check("Stop Anyway stops it", anyway == [.hide])
  await settle { sys.signals.count > before }
  check("as asked, TERM to the group", sys.signals.last == "TERM -601", "\(sys.signals)")
  await big.close()
  check("the manifest", big.manifest.name == "processes" && big.manifest.title == "Local Servers"
    && big.manifest.actions.map(\.id) == ["sortByLoad", "stopForced", "refresh"])
  // The page items Local Servers adds, laid out with the recorded tokens.
  if let data = try? Data(contentsOf: root.appendingPathComponent("chooser/pane.json")),
    let tokens = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let T = PaneTokens((tokens["tokens"] as? [String: Any])?["dark"]) {
    let tree = (1...40).map { "\($0) proc" }
    func paint(_ h: Double, _ tree: [String]) -> PanePaint {
      PanePainter.paint(OlmKit.Preview(name: "", page: .init([
        [.heading("CPU", facts: "3%"), .spark([1, 3, 2], color: "primary", lo: 0, hi: 5)],
        [.heading("COMMAND", facts: nil), .code("node server.js", color: "foreground")],
        [.heading("TREE", facts: "stops 40 processes"), .rest(tree)],
      ])), frame: PaneFrame(w: 400, h: h), tokens: T, measure: PaneMeasure())
    }
    let texts = paint(300, tree).items.compactMap { if case .text(let t) = $0 { return t.string } else { return nil } }
    check("a tree too long for the room is cut with a count", texts.last?.hasPrefix("… ") == true && texts.last?.hasSuffix(" more") == true
      && !texts.contains { $0.hasSuffix("\n40 proc") }, "\(texts.suffix(2))")
    let short = paint(300, ["1 a", "2 b"]).items.compactMap { if case .text(let t) = $0 { return t.string } else { return nil } }
    check("a tree that fits is drawn whole", short.contains("1 a\n2 b") && !short.contains { $0.hasPrefix("… ") }, "\(short)")
    let none = paint(110, tree).items.compactMap { if case .text(let t) = $0 { return t.string } else { return nil } }
    check("no room for one line leaves the section out", !none.contains("TREE"), "\(none)")
    let strokes = paint(300, tree).items.compactMap { if case .stroke(let p, _, _, let round) = $0 { return (p, round) } else { return nil } }
    check("a spark is a round line over its baseline, the newest at the right edge",
      strokes.count == 2 && strokes[1].1 && abs((strokes[1].0.last?.x ?? 0) - (strokes[0].0.last?.x ?? 1)) < 0.01
      && abs((strokes[1].0[1].x - strokes[1].0[0].x) - 7) < 0.01, "\(strokes.map { $0.0 })")
  } else {
    fail(file, "the pane tokens", "chooser/pane.json has none")
  }
}

func runWifiList() async {
  let file = "wifi list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-wifi-\(getpid())")
  try? fm.removeItem(at: dir)
  try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  func put(_ name: String, _ text: String) { try? text.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8) }
  func runs() -> [String] {
    ((try? String(contentsOf: dir.appendingPathComponent("calls"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
  }
  let tool = dir.appendingPathComponent("networksetup")
  try? """
    #!/bin/sh
    d="$(dirname "$0")"
    echo "$*" >> "$d/calls"
    case "$1" in
      -listpreferredwirelessnetworks) cat "$d/saved" ;;
      -setairportnetwork) if [ -n "$4" ]; then cat "$d/join.password"; else cat "$d/join.plain"; fi ;;
    esac
    exit 0

    """.write(to: tool, atomically: true, encoding: .utf8)
  _ = try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
  put("saved", "Preferred networks on en0:\n\tHarbor Lane\n\tGuest Hall\n")
  put("join.plain", "")
  put("join.password", "")

  let radio = FakeRadio()
  let said = WifiSaid()
  func list(_ secrets: FakeSecrets = FakeSecrets(), landing: TimeInterval = 0.2) -> Wifi {
    Wifi(radio: radio, networksetup: tool.path, clock: { said.now },
      askPassword: { name in said.add("ask " + name); return said.password },
      askLocation: { said.add("locate") }, secrets: secrets, notify: { said.add("notify " + $0) }, log: { _ in }, macOSJoinWait: 0.5,
      landingWait: landing)
  }
  func rows(_ w: Wifi) async -> [Row] { (try? await w.rows(Query(text: "", generation: 1)))?.rows ?? [] }
  func titles(_ r: [Row]) -> [String] { r.map(\.title) }
  func idle(_ w: Wifi) async {
    for _ in 0..<200 {
      if await w.joiningName() == nil, !said.all.isEmpty || runs().contains(where: { $0.hasPrefix("-setairportnetwork") })
        || radio.calls.last?.hasPrefix("associate") == true { break }
      try? await Task.sleep(nanoseconds: 10_000_000)
    }
    for _ in 0..<100 where await w.joiningName() != nil { try? await Task.sleep(nanoseconds: 10_000_000) }
  }

  // No interface.
  radio.set(device: .some(nil))
  var w = list()
  _ = await w.open(query: "")
  var r = await rows(w)
  check("no interface is one inert row", titles(r) == ["No Wi-Fi hardware"] && r[0].inert && r[0].pinned, "\(titles(r))")

  // Off, and turning it on.
  radio.set(device: .some("en0"), details: WFDetails(power: false))
  w = list()
  _ = await w.open(query: "")
  r = await rows(w)
  check("off is the turn on row alone", titles(r) == ["Wi-Fi is off"] && r[0].subtitle == "Turn it on"
    && r[0].icon == .symbol("wifi.slash"), "\(titles(r))")
  check("an off radio is not scanned", !radio.calls.contains("scan"))
  check("choosing it turns Wi-Fi on and hides", await w.choose(Pick(key: "power", query: "")) == [.hide]
    && radio.calls.contains("power true"))

  // Joined, a scan in flight, then landed.
  radio.set(details: WFDetails(power: true, transmitRate: 400, rssi: -52), current: .some("Harbor Lane"), found: [
    WFScanned(ssid: "Harbor Lane", rssi: -50, security: ["Personal"]),
    WFScanned(ssid: "Cedar 5G", rssi: -58, security: ["Personal"]),
    WFScanned(ssid: "Guest Hall", rssi: -75, security: ["Personal"]),
    WFScanned(ssid: "Library Free", rssi: -66, security: ["None"]),
    WFScanned(ssid: "Campus Wide", rssi: -62, security: ["Enterprise"]),
    WFScanned(ssid: "   ", rssi: -40, security: ["None"]),
  ])
  w = list()
  _ = await w.open(query: "")
  let first = (try? await w.rows(Query(text: "", generation: 1)))
  check("the first answer waits on the scan", first?.pending == true
    && titles(first?.rows ?? []) == ["Harbor Lane", "Looking for networks"], "\(titles(first?.rows ?? []))")
  let landed = (try? await w.rowsLanded(Query(text: "", generation: 1)))??.rows ?? []
  check("the landed rows, saved first, then by signal, the joined one and the nameless left out",
    titles(landed) == ["Harbor Lane", "Guest Hall", "Cedar 5G", "Campus Wide", "Library Free"], "\(titles(landed))")
  check("the joined row says its signal and disconnects", landed.first?.subtitle == "Connected, strong signal, choose to disconnect"
    && landed.first?.key == "disconnect")
  check("a saved network wears the star", landed[1].subtitle == "Saved, fair signal" && landed[1].icon == .symbol("star"))
  check("an enterprise network is inert and says where to join it", landed[3].inert
    && landed[3].subtitle == "Enterprise, join it in System Settings, good signal")
  check("the saved networks were read from the interface first", runs().first == "-listpreferredwirelessnetworks en0", "\(runs())")
  check("the scan ran once", radio.calls.filter { $0 == "scan" }.count == 1)
  check("the saved networks were read once on the first open", runs().filter { $0.hasPrefix("-listpreferred") }.count == 1, "\(runs())")

  // A cold open lists what macOS last saw at once, saved starred, while the scan is still to land.
  let coldFound = radio.calls.count
  radio.set(found: [], cached: [
    WFScanned(ssid: "Guest Hall", rssi: -70, security: ["Personal"]),
    WFScanned(ssid: "Quiet Room", rssi: -60, security: ["Personal"]),
    WFScanned(ssid: "  ", rssi: -50, security: ["None"]),
  ])
  let cold = list()
  _ = await cold.open(query: "")
  let coldRows = await rows(cold)
  check("a cold open lists the cache at once, saved first, the nameless left out",
    titles(coldRows) == ["Harbor Lane", "Guest Hall", "Quiet Room"] && coldRows[1].subtitle == "Saved, good signal",
    "\(titles(coldRows))")
  check("the cache was read once", radio.calls.dropFirst(coldFound).filter { $0 == "cached" }.count == 1)
  await cold.settle()
  radio.set(cached: [WFScanned(ssid: "Cedar 5G", rssi: -55, security: ["Personal"])])
  _ = await cold.open(query: "")
  let warmRows = await rows(cold)
  check("an open that has seen networks does not read the cache again",
    radio.calls.dropFirst(coldFound).filter { $0 == "cached" }.count == 1 && !titles(warmRows).contains("Cedar 5G"))
  radio.set(cached: [])

  // A nameless scan after it keeps the named list.
  radio.set(found: [WFScanned(ssid: " ", rssi: -60)])
  _ = await w.open(query: "")
  await w.settle()
  r = await rows(w)
  check("a nameless scan never replaces a named list", titles(r) == titles(landed), "\(titles(r))")

  // The sightings fade after two minutes, the joined one staying.
  said.now = 1000 + 121
  r = await rows(w)
  check("a network not seen for two minutes leaves the list", titles(r) == ["Harbor Lane", "No other networks in range"], "\(titles(r))")
  said.now = 1000

  // A drop of the joined network is held for three seconds, and shown once they pass.
  let connected = WFDetails(power: true, transmitRate: 400, rssi: -52)
  r = await rows(w)
  radio.set(details: WFDetails(power: true, transmitRate: 0, rssi: nil), current: .some(nil))
  said.now = 1000 + 2
  r = await rows(w)
  check("a drop is held as still joined for a moment", r.first?.key == "disconnect" && r.first?.title == "Harbor Lane",
    "\(titles(r))")
  said.now = 1000 + 4
  r = await rows(w)
  check("a drop is shown once the hold passes", r.first?.key != "disconnect", "\(titles(r))")
  said.now = 1000
  radio.set(details: connected, current: .some("Harbor Lane"))
  r = await rows(w)
  radio.set(details: WFDetails(power: false), current: .some(nil))
  r = await rows(w)
  check("Wi-Fi turned off is shown at once", r.first?.key != "disconnect", "\(titles(r))")
  radio.set(details: connected, current: .some("Harbor Lane"))
  r = await rows(w)

  // Disconnect.
  check("choosing the joined row disconnects", await w.choose(Pick(key: "disconnect", query: "")) == [.hide]
    && radio.calls.contains("disassociate"))
  radio.set(details: WFDetails(power: true, transmitRate: 0, rssi: nil), current: .some(nil))
  r = await rows(w)
  check("a disconnect is shown at once", r.first?.key != "disconnect", "\(titles(r))")
  radio.set(details: connected, current: .some("Harbor Lane"))

  // Joining a saved network, with no password.
  radio.set(found: [WFScanned(ssid: "Guest Hall", rssi: -75, security: ["Personal"]),
    WFScanned(ssid: "Cedar 5G", rssi: -58, security: ["Personal"]), WFScanned(ssid: "Library Free", rssi: -66, security: ["None"])])
  let early = FakeSecrets()
  w = list(early)
  _ = await w.open(query: "")
  await w.settle()
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  said.clear()
  check("a saved network joins with the list kept up, its rows asked again", await w.choose(Pick(key: "join:Guest Hall", query: "")) == [.rows(hold: true)])
  let turning = try? await w.rows(Query(text: "", generation: 0))
  check("the row being joined turns and says Joining, the answer pending",
    turning.map { a in a.pending && a.rows.contains { $0.key == "join:Guest Hall" && $0.busy && $0.subtitle == "Joining" }
      && a.rows.filter(\.busy).count == 1 } ?? false, "\(String(describing: turning?.rows.map { ($0.key, $0.busy, $0.subtitle) }))")
  await idle(w)
  check("with no password asked, no Joining toast over the open list, Joined once it lands", runs() == ["-setairportnetwork en0 Guest Hall"]
    && said.all.isEmpty, "\(runs()) \(said.all)")

  // An open one too.
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  said.clear()
  _ = await w.choose(Pick(key: "join:Library Free", query: ""))
  await idle(w)
  check("an open network joins with no password", runs() == ["-setairportnetwork en0 Library Free"]
    && said.all.isEmpty, "\(runs()) \(said.all)")

  // A secured one asks first.
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  said.clear()
  _ = await w.choose(Pick(key: "join:Cedar 5G", query: ""))
  await idle(w)
  check("a secured network asks for its password, then joins with it", said.all == ["ask Cedar 5G"]
    && runs() == ["-setairportnetwork en0 Cedar 5G correct horse"], "\(said.all) \(runs())")

  check("and keeps the password it joined with", early.all == ["Cedar 5G": "correct horse"], "\(early.all)")

  // A cancelled password joins nothing.
  early.forget("Cedar 5G")
  said.clear()
  said.password = nil
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  _ = await w.choose(Pick(key: "join:Cedar 5G", query: ""))
  try? await Task.sleep(nanoseconds: 400_000_000)
  check("a cancelled password joins nothing", said.all == ["ask Cedar 5G"] && runs().isEmpty, "\(said.all) \(runs())")
  said.password = "correct horse"

  // A saved network whose join failed asks once, and a second failure is said.
  said.clear()
  put("join.plain", "Could not find network Guest Hall.\n")
  put("join.password", "Failed to join network Guest Hall.\n")
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  for _ in 0..<300 where !said.all.contains(where: { $0.hasPrefix("notify Could not") }) { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a failed saved join asks once, then says it could not join", said.all == ["ask Guest Hall", "notify Could not join Guest Hall"]
    && runs() == ["-setairportnetwork en0 Guest Hall", "-setairportnetwork en0 Guest Hall correct horse"], "\(said.all) \(runs())")
  put("join.password", "")

  // A refused saved join that macOS's own auto-join completes asks nothing.
  said.clear()
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  radio.set(current: .some("Guest Hall"))
  for _ in 0..<100 where await w.joiningName() != nil { try? await Task.sleep(nanoseconds: 10_000_000) }
  try? await Task.sleep(nanoseconds: 200_000_000)
  check("a refused saved join that macOS completes asks for no password and says nothing over the list", said.all.isEmpty
    && runs() == ["-setairportnetwork en0 Guest Hall"], "\(said.all) \(runs())")
  radio.set(current: .some("Harbor Lane"))
  put("join.plain", "")

  // A network the scan kept joins through the radio, and networksetup is not run.
  said.clear()
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)
  radio.direct = ["Guest Hall": ""]
  let before = radio.calls.count
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  for _ in 0..<100 where await w.joiningName() != nil { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a scanned network joins through the radio, networksetup not run",
    radio.calls.dropFirst(before).contains("associate Guest Hall") && runs().isEmpty && said.all.isEmpty,
    "\(radio.calls.dropFirst(before)) \(runs()) \(said.all)")

  // The row turns until the interface names the joined network, then the list leads with it, with no
  // reopening, and no toast over the open list.
  radio.direct = ["Guest Hall": ""]
  radio.reportsAfter = 0.3
  let lands = list(landing: 3)
  _ = await lands.open(query: "")
  await lands.settle()
  said.clear()
  let chose = Date()
  _ = await lands.choose(Pick(key: "join:Guest Hall", query: ""))
  var landedAnswer = try? await lands.rowsLanded(Query(text: "", generation: 1))
  for _ in 0..<30 where landedAnswer?.pending == true { landedAnswer = try? await lands.rowsLanded(Query(text: "", generation: 1)) }
  let took = Date().timeIntervalSince(chose)
  check("the list leads with the joined network once macOS names it, the row still and nothing said",
    landedAnswer?.rows.first?.title == "Guest Hall" && landedAnswer?.rows.contains(where: \.busy) == false
      && landedAnswer?.pending == false && took > 0.25 && took < 2 && said.all.isEmpty,
    "\(String(describing: landedAnswer?.rows.map { ($0.title, $0.busy) })) \(took) \(said.all)")
  radio.reportsAfter = nil
  radio.set(current: .some("Harbor Lane"))
  radio.direct = ["Guest Hall": ""]

  // With the list closed, nothing on screen says it, so the toast does.
  said.clear()
  await w.close()
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  for _ in 0..<100 where await w.joiningName() != nil { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a join with the list closed says Joining on the toast", said.all == ["notify Joining Guest Hall", "notify Joined Guest Hall"], "\(said.all)")
  _ = await w.open(query: "")
  await w.settle()
  try? "".write(to: dir.appendingPathComponent("calls"), atomically: true, encoding: .utf8)

  // Refused, and macOS's auto-join lands on another network: the password is asked without the full wait.
  said.clear()
  radio.direct = ["Guest Hall": "-3900 tmpErr"]
  let asked = Date()
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  for _ in 0..<200 where !said.all.contains("ask Guest Hall") { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a refused join that lands elsewhere asks before the full wait", said.all.contains("ask Guest Hall")
    && Date().timeIntervalSince(asked) < 0.55 && runs().isEmpty, "\(said.all) \(Date().timeIntervalSince(asked))")
  for _ in 0..<100 where await w.joiningName() != nil { try? await Task.sleep(nanoseconds: 10_000_000) }
  radio.direct = [:]

  // Passwords Olm keeps: a typed one that joins is kept and used next time with no question, a kept one
  // refused asks again and the new one replaces it, a refused typed one is never kept, and Forget
  // Password removes one behind a confirm led by Cancel.
  let kept = FakeSecrets()
  w = list(kept)
  _ = await w.open(query: "")
  await w.settle()
  radio.direct = ["Cedar 5G": "", "Guest Hall": ""]
  said.clear()
  _ = await w.choose(Pick(key: "join:Cedar 5G", query: ""))
  await idle(w)
  check("a typed password that joins is kept", kept.all == ["Cedar 5G": "correct horse"]
    && said.all == ["ask Cedar 5G"], "\(kept.all) \(said.all)")
  said.clear()
  _ = await w.choose(Pick(key: "join:Cedar 5G", query: ""))
  await idle(w)
  check("a kept password joins with no question", said.all.isEmpty
    && radio.calls.last == "associate Cedar 5G correct horse", "\(said.all) \(radio.calls.suffix(2))")
  _ = kept.keep("Guest Hall", "stale")
  radio.refused = ["stale"]
  said.clear()
  _ = await w.choose(Pick(key: "join:Guest Hall", query: ""))
  for _ in 0..<200 where kept.all["Guest Hall"] != "correct horse" { try? await Task.sleep(nanoseconds: 10_000_000) }
  await idle(w)
  check("a kept password refused asks, and the new one replaces it", said.all == ["ask Guest Hall"]
    && kept.all["Guest Hall"] == "correct horse" && Array(radio.calls.suffix(2)) == ["associate Guest Hall stale", "associate Guest Hall correct horse"],
    "\(said.all) \(kept.all) \(radio.calls.suffix(2))")
  kept.forget("Cedar 5G")
  radio.refused = ["correct horse"]
  said.clear()
  _ = await w.choose(Pick(key: "join:Cedar 5G", query: ""))
  for _ in 0..<200 where !said.all.contains(where: { $0.hasPrefix("notify Could") }) { try? await Task.sleep(nanoseconds: 10_000_000) }
  check("a typed password refused is not kept", kept.all["Cedar 5G"] == nil
    && said.all == ["ask Cedar 5G", "notify Could not join Cedar 5G"], "\(said.all) \(kept.all)")
  radio.refused = []
  let offered = await w.actions(on: Pick(key: "join:Guest Hall", query: ""))
  let notOffered = await w.actions(on: Pick(key: "join:Cedar 5G", query: ""))
  check("Forget Password is offered on a network whose password Olm keeps, and on no other",
    offered == ["forgetPassword": "Forget Password"] && notOffered?.isEmpty == true, "\(String(describing: offered)) \(String(describing: notOffered))")
  let confirm = await w.choices("forgetPassword", on: Pick(key: "join:Guest Hall", query: ""))
  check("its confirm leads with Cancel", confirm.map(\.ref) == ["cancel", "forget"] && confirm[0].cancel)
  said.clear()
  let cancelled = await w.run("forgetPassword", on: Pick(key: "join:Guest Hall", query: ""), choice: "cancel")
  check("Cancel forgets nothing", cancelled.isEmpty && kept.all["Guest Hall"] == "correct horse")
  let forgot = await w.run("forgetPassword", on: Pick(key: "join:Guest Hall", query: ""), choice: "forget")
  check("forgetting removes it and says so", forgot == [.rows(hold: false)] && kept.all["Guest Hall"] == nil
    && said.all == ["notify Olm forgot the password for Guest Hall"], "\(said.all)")
  check("the list declares the keychain it keeps them in", Wifi.stored.map(\.place) == [.keychain(service: "Olm Wi-Fi")])
  radio.direct = [:]

  // Names withheld.
  radio.set(details: WFDetails(power: true, transmitRate: 400, rssi: -52), current: .some("     "),
    found: [WFScanned(ssid: " ", rssi: -60), WFScanned(ssid: "  ", rssi: -70)])
  w = list()
  _ = await w.open(query: "")
  await w.settle()
  r = await rows(w)
  check("joined with no name and a nameless scan asks for the grant",
    titles(r) == ["Connected", "Allow Location Services"] && r[1].icon == .symbol("hand.raised")
      && r[1].subtitle.contains("turn Olm on"), "\(titles(r))")
  said.clear()
  check("choosing Allow asks for the app's own grant", await w.choose(Pick(key: "locate", query: "")) == [.hide]
    && said.all == ["locate"])
  check("a state row does nothing", await w.choose(Pick(key: "none:Not connected", query: "")).isEmpty)
}

func runVpnList() async {
  let file = "vpn list"
  let fm = FileManager.default
  let dir = fm.temporaryDirectory.appendingPathComponent("olm-vpn-\(getpid())")
  try? fm.removeItem(at: dir)
  let bin = dir.appendingPathComponent("bin"), data = dir.appendingPathComponent("data")
  try? fm.createDirectory(at: bin, withIntermediateDirectories: true)
  try? fm.createDirectory(at: data, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: dir) }
  func check(_ name: String, _ ok: Bool, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { fail(file, name, detail()) }
  }
  func put(_ name: String, _ text: String) { try? text.write(to: bin.appendingPathComponent(name), atomically: true, encoding: .utf8) }
  func calls() -> [String] {
    ((try? String(contentsOf: bin.appendingPathComponent("calls"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
  }
  func script(_ name: String, _ body: String) {
    let url = bin.appendingPathComponent(name)
    try? ("#!/bin/sh\nd=\"$(dirname \"$0\")\"\necho \"\(name) $*\" >> \"$d/calls\"\n" + body).write(to: url, atomically: true, encoding: .utf8)
    _ = try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
  }
  let mullvadScript = """
    case "$*" in
      "status -j") cat "$d/mullvad.status" ;;
      "relay get") cat "$d/mullvad.get" ;;
      "relay list") cat "$d/mullvad.list" ;;
      "relay set location"*|connect|disconnect) exit 0 ;;
      *) exit 3 ;;
    esac

    """
  let ivpnScript = """
    case "$*" in
      status) cat "$d/ivpn.status" ;;
      servers) cat "$d/ivpn.servers" ;;
      connect*) [ -f "$d/ivpn.fail" ] && echo "Error: Not logged in"; exit 0 ;;
      disconnect) exit 0 ;;
      *) exit 3 ;;
    esac

    """
  put("mullvad.status", #"{"state":"disconnected","details":{"locked_down":false}}"#)
  put("mullvad.get", "Generic constraints\n    Location:               city chi, us\n    Provider(s):            any\n")
  put("mullvad.list", "Sweden (se)\n\tGothenburg (got) @ 57.70887°N, 11.97456°W\n\t\tse-got-wg-901 (192.0.2.3) - hosted by Example\n"
    + "United States (us)\n\tChicago, IL (chi) @ 41.87811°N, -87.62980°W\n\t\tus-chi-wg-901 (192.0.2.4) - hosted by Example\n")
  put("ivpn.status", "VPN         : CONNECTED\n    nl-ams.wg.example.net [192.0.2.20], Amsterdam (NL), Netherlands\n")
  put("ivpn.servers", "PROTOCOL   | LOCATION                 | CITY            | COUNTRY\n"
    + "WireGuard  | nl-ams.wg.example.net    | Amsterdam (NL)  | Netherlands\n"
    + "WireGuard  | us-ca-sjc.wg.example.net | San Jose (US)   | United States\n")
  let stateURL = data.appendingPathComponent("vpn/state.json"), orderURL = data.appendingPathComponent("vpn/recency.json")
  func stateOnDisk() -> VPState? { (try? Data(contentsOf: stateURL)).flatMap(VPStateFile.parse) }
  func orderOnDisk() -> [String]? { (try? Data(contentsOf: orderURL)).flatMap(RecencyFile.parse) }
  let said = VPLines()
  func list(_ dirs: [String]) -> Vpn {
    Vpn(state: VPStateFile(url: stateURL), order: RecencyFile(url: orderURL, label: "vpn"), dirs: dirs, log: { said.add($0) })
  }
  func rows(_ l: Vpn, _ text: String = "", landed: Bool = false) async -> RowsAnswer? {
    let q = Query(text: text, generation: 1)
    if landed { return try? await l.rowsLanded(q) }
    return try? await l.rows(q)
  }
  func settle(until: () -> Bool) async {
    for _ in 0..<200 where !until() { try? await Task.sleep(nanoseconds: 10_000_000) }
  }

  // No CLI on this Mac: one row naming what is missing, its actions pane still open for Provider.
  let none = list([bin.appendingPathComponent("nothing").path])
  let level = await none.open(query: "")
  check("the field says what it searches", level.placeholder == "Search locations")
  var answer = await rows(none)
  check("no CLI is one row naming it", answer?.rows.count == 1 && answer?.rows.first?.title == "Mullvad CLI not found"
    && answer?.rows.first?.subtitle == "The Mullvad VPN app provides the mullvad CLI.", "\(String(describing: answer?.rows.map(\.title)))")
  check("drawn dimmed, so Provider stays reachable from it", answer?.rows.first?.dimmed == true && answer?.rows.first?.inert == false
    && answer?.rows.first?.icon == .symbol("exclamationmark.triangle"))
  check("and nothing is read", answer?.pending == false && calls().isEmpty)
  check("choosing it does nothing", await none.choose(Pick(key: "unavailable", query: "")) == [])
  check("the console says it once", said.all.filter { $0.hasPrefix("Mullvad CLI not found") }.count == 1, "\(said.all)")
  var choices = await none.choices("switchProvider", on: Pick(key: "unavailable", query: ""))
  check("Provider lists both, neither installed, the one driving the list In use", choices.map(\.subtitle) == ["In use", "Not installed"]
    && choices.allSatisfy { !$0.enabled && $0.icon == .symbol("exclamationmark.triangle") } && choices.map(\.ref) == ["mullvad", "ivpn"])
  check("and switching to one not installed does nothing", await none.run("switchProvider", on: Pick(key: "unavailable", query: ""), choice: "ivpn") == [])

  // Mullvad: the rows answer at once, the waiting row standing, and again once the read landed.
  script("mullvad", mullvadScript)
  let vpn = list([bin.path])
  _ = await vpn.open(query: "")
  answer = await rows(vpn)
  check("the first rows answer before the read, waiting", answer?.pending == true
    && answer?.rows.map(\.key) == ["connect", "waiting"] && answer?.rows.last?.dimmed == true
    && answer?.rows.last?.icon == .symbol("clock"), "\(String(describing: answer?.rows.map(\.key)))")
  check("the action row says the backend is not answering yet", answer?.rows.first?.subtitle == "Mullvad is not responding")
  answer = await rows(vpn, landed: true)
  check("then the rows once all three answers landed", answer?.pending == false
    && answer?.rows.map(\.key) == ["connect", "loc:se/got", "loc:us/chi"], "\(String(describing: answer?.rows.map(\.key)))")
  check("Connect names the backend's own selection", answer?.rows.first?.title == "Connect to Chicago, IL, United States"
    && answer?.rows.first?.subtitle == "Disconnected (Mullvad)" && answer?.rows.first?.icon == .symbol("lock"),
    "\(String(describing: answer?.rows.first))")
  check("a place wears its flag and its codes", answer?.rows[1].icon == .emoji("🇸🇪") && answer?.rows[1].subtitle == "se got"
    && answer?.rows[1].names == ["got", "se"])
  check("the CLI ran with arguments, each answer once", Set(calls()) == ["mullvad status -j", "mullvad relay get", "mullvad relay list"]
    && calls().count == 3, "\(calls())")
  answer = await rows(vpn, "swe")
  check("a typed query drops the action row", answer?.rows.map(\.key) == ["loc:se/got", "loc:us/chi"])

  // Choosing a place: its order, its target and a connect that writes the location first.
  check("choosing a place hides the list", await vpn.choose(Pick(key: "loc:se/got", query: "swe")) == [.hide])
  await settle { calls().contains("mullvad connect") && calls().filter { $0 == "mullvad status -j" }.count == 2 }
  let ran = calls()
  check("the location is set and then connected to", ran.firstIndex(of: "mullvad relay set location se got").map { i in
    ran.firstIndex(of: "mullvad connect").map { $0 > i } ?? false } ?? false, "\(ran)")
  check("and the status read again", ran.filter { $0 == "mullvad status -j" }.count == 2)
  check("the place leads the order on disk", orderOnDisk() == ["se/got"], "\(String(describing: orderOnDisk()))")
  check("and is this backend's target in state.json", stateOnDisk()?.targets["mullvad"] == VPTarget(countryCode: "se", cityCode: "got",
    label: "Gothenburg, Sweden"), "\(String(describing: stateOnDisk()))")
  check("with no provider written, none was chosen", stateOnDisk()?.provider == nil)

  // The next open: the backend publishes no selection, so the place last connected to is named.
  put("mullvad.get", "Generic constraints\n    Location:               any\n")
  put("mullvad.list", "United States (us)\n\tChicago, IL (chi) @ 41.87811°N, -87.62980°W\n"
    + "Sweden (se)\n\tGothenburg (got) @ 57.70887°N, 11.97456°W\n")
  _ = await vpn.open(query: "")
  answer = await rows(vpn)
  check("an open shows the places the last read left", answer?.pending == true && answer?.rows.count == 3)
  answer = await rows(vpn, landed: true)
  check("the place chosen leads the listing's order", answer?.rows.map(\.key) == ["connect", "loc:se/got", "loc:us/chi"],
    "\(String(describing: answer?.rows.map(\.key)))")
  check("Connect names the place last connected to", answer?.rows.first?.title == "Connect to Gothenburg, Sweden")
  check("the action row connects there", await vpn.choose(Pick(key: "connect", query: "")) == [.hide])
  await settle { calls().filter { $0 == "mullvad connect" }.count == 2 }
  check("writing the location first", calls().filter { $0 == "mullvad relay set location se got" }.count == 2, "\(calls())")
  check("the action row is not a place, so the order is unmoved", orderOnDisk() == ["se/got"])

  // Up: Disconnect from where it exits.
  put("mullvad.status", #"{"state":"connected","details":{"location":{"country":"Sweden","city":"Gothenburg","hostname":"se-got-wg-901"}}}"#)
  _ = await vpn.open(query: "")
  answer = await rows(vpn, landed: true)
  check("while up the action row disconnects from where it exits", answer?.rows.first?.key == "disconnect"
    && answer?.rows.first?.title == "Disconnect from Gothenburg, Sweden" && answer?.rows.first?.subtitle == "Connected (Mullvad)"
    && answer?.rows.first?.icon == .symbol("lock.open"), "\(String(describing: answer?.rows.first))")
  check("choosing it disconnects", await vpn.choose(Pick(key: "disconnect", query: "")) == [.hide])
  await settle { calls().contains("mullvad disconnect") }
  check("through the CLI", calls().contains("mullvad disconnect"))
  check("a key no row has does nothing", await vpn.choose(Pick(key: "loc:xx/none", query: "")) == [])

  // Provider: IVPN installed, the switch remembered, a new read of the new backend.
  script("ivpn", ivpnScript)
  choices = await vpn.choices("switchProvider", on: Pick(key: "connect", query: ""))
  check("Provider says Mullvad In use and IVPN Installed", choices.map(\.subtitle) == ["In use", "Installed"]
    && choices.map(\.current) == [true, false] && choices.allSatisfy(\.enabled) && choices.allSatisfy { $0.icon == nil })
  check("the one in use wears the filled ring, the other the empty one, the Lua pane's marks",
    choices.map(\.marked) == [.symbol("circle.inset.filled"), .symbol("circle")], "\(choices.map(\.marked))")
  check("a choice with a picture of its own keeps it, a switch wears the checkbox pair",
    Choice(ref: "a", title: "A", icon: .symbol("xmark")).marked == .symbol("xmark")
    && Choice(ref: "b", title: "B", on: true).marked == .symbol("checkmark.square")
    && Choice(ref: "c", title: "C", current: true, on: false).marked == .symbol("square"))
  check("the one in use is no switch", await vpn.run("switchProvider", on: Pick(key: "connect", query: ""), choice: "mullvad") == [])
  check("another asks the rows again", await vpn.run("switchProvider", on: Pick(key: "connect", query: ""), choice: "ivpn")
    == [.rows(hold: false)])
  check("and is remembered in state.json beside the target", stateOnDisk()?.provider == "ivpn"
    && stateOnDisk()?.targets["mullvad"]?.cityCode == "got", "\(String(describing: stateOnDisk()))")
  answer = await rows(vpn)
  check("nothing of Mullvad's stands under IVPN", answer?.rows.map(\.key) == ["connect", "waiting"]
    && answer?.rows.first?.subtitle == "IVPN is not responding", "\(String(describing: answer?.rows.map(\.subtitle)))")
  answer = await rows(vpn, landed: true)
  check("IVPN's WireGuard places", answer?.rows.map(\.key) == ["disconnect", "loc:nl-ams.wg.example.net", "loc:us-ca-sjc.wg.example.net"],
    "\(String(describing: answer?.rows.map(\.key)))")
  _ = await vpn.open(query: "")
  answer = await rows(vpn, landed: true)
  check("its status names the place by the gateway its listing gave", answer?.rows.first?.title == "Disconnect from Amsterdam, Netherlands",
    "\(String(describing: answer?.rows.first?.title))")

  // A failure sentence with a zero exit is a failure, said in the console.
  put("ivpn.fail", "")
  check("choosing an IVPN place connects to its gateway", await vpn.choose(Pick(key: "loc:us-ca-sjc.wg.example.net", query: "")) == [.hide])
  await settle { said.all.contains { $0.hasPrefix("connect failed") } }
  check("with -l and the host", calls().contains("ivpn connect -l us-ca-sjc.wg.example.net"), "\(calls())")
  check("Not logged in, printed with a zero exit, reads as a failure", said.all.contains("connect failed, Not logged in"), "\(said.all)")
  check("both backends' targets kept", stateOnDisk()?.targets.keys.sorted() == ["ivpn", "mullvad"])

  // A fresh list on this Mac starts on the remembered provider.
  let again = list([bin.path])
  _ = await again.open(query: "")
  answer = await rows(again, landed: true)
  check("a new list opens on the provider state.json names", answer?.rows.first?.subtitle == "Connected (IVPN)",
    "\(String(describing: answer?.rows.first?.subtitle))")
  check("its order is its own file's", answer?.rows.dropFirst().first?.key == "loc:us-ca-sjc.wg.example.net")

  // The state file shared with the Lua side.
  try? fm.removeItem(at: stateURL)
  try? Data(#"{"provider":"ivpn","targets":[]}"#.utf8).write(to: stateURL)
  let shared = VPStateFile(url: stateURL)
  check("targets written by Lua as [] read as none", shared.read() == VPState(provider: "ivpn"))
  let tmp = stateURL.appendingPathExtension("other")
  try? Data(#"{"provider":"mullvad","targets":{"mullvad":{"countryCode":"us","cityCode":"chi","extra":1}}}"#.utf8).write(to: tmp)
  _ = try? fm.replaceItemAt(stateURL, withItemAt: tmp)
  check("a write by the other side is seen, each target its three fields", shared.read() == VPState(provider: "mullvad",
    targets: ["mullvad": VPTarget(countryCode: "us", cityCode: "chi")]), "\(shared.read())")
  shared.change { VPModel.withProvider($0, id: "ivpn") }
  check("a change lands on top of it", stateOnDisk() == VPState(provider: "ivpn", targets: ["mullvad": VPTarget(countryCode: "us", cityCode: "chi")]))
  for body in ["{ not json", #"{"provider":7}"#] {
    try? Data(body.utf8).write(to: stateURL)
    let bad = VPStateFile(url: stateURL)
    check("a bad file reads as the empty state, " + body, bad.read() == VPState())
    let aside = ((try? fm.contentsOfDirectory(atPath: stateURL.deletingLastPathComponent().path)) ?? [])
      .filter { $0.hasPrefix("state.json.corrupt.") }
    check("and is moved aside, never written over, " + body, aside.count == 1 && !fm.fileExists(atPath: stateURL.path), "\(aside)")
    for a in aside { try? fm.removeItem(at: stateURL.deletingLastPathComponent().appendingPathComponent(a)) }
  }
  check("no file reads as the empty state", VPStateFile(url: stateURL).read() == VPState())
  if let encoded = VPStateFile.encode(VPState()), let text = String(data: encoded, encoding: .utf8) {
    check("an empty state writes targets as an object", text.contains(#""targets" : {"#) && !text.contains("provider"), text)
  }

  // The time limit: a run past it is no answer, and soon.
  script("slow", "sleep 5\n")
  let t0 = Date()
  let slow = await VPCli.run(bin.appendingPathComponent("slow").path, [], limit: 0.3)
  check("a run past its limit answers nothing", slow == nil && Date().timeIntervalSince(t0) < 2)
  let missing = await VPCli.run(bin.appendingPathComponent("absent").path, [])
  check("a CLI that will not start is a failed run", missing?.ok == false)
  let big = String(repeating: "Sweden (se)\n\tGothenburg (got) @ 1°N\n", count: 4000)
  put("big.txt", big)
  script("big", "cat \"$d/big.txt\"; echo oops >&2\n")
  let read = await VPCli.run(bin.appendingPathComponent("big").path, [])
  check("an output past what a pipe holds is read whole, both streams", read?.ok == true && read?.out == big && read?.err == "oops\n")
}

await runTextCaseList()
await runSystemSettings()
await runDisplayShadow()
await runDisplayProfilesList()
await runVpnList()
await runWifiList()
await runAudioList()
await runVolumeList()
await runDockList()
await runCaptureRun()
runColorPickerRun()
await runSpeedTestList()
await runProcessesList()
await runObsidianList()
await runTmuxList()
await runBrowserTabsList()
runStored()

// Step 8.4d2, what Hammerspoon is owed after a change it missed.
do {
  func owedText(_ mine: [String: Any], _ theirs: [String: Any]) -> String {
    AppSettings.owed(mine: mine, theirs: theirs).map { "\($0.0)=\($0.1.map { "\($0)" } ?? "reset")" }.joined(separator: " ")
  }
  let cases: [(String, [String: Any], [String: Any], String)] = [
    ("equal stores owe nothing", ["cycleIdle": 0.9, "plugins.off": ["vpn"]], ["cycleIdle": 0.9, "plugins.off": ["vpn"]], ""),
    ("a value moved and one reset", ["cycleIdle": 0.9], ["cycleIdle": 0.8, "rowLimit": 60], "cycleIdle=0.9 rowLimit=reset"),
    ("switches told one by one", ["plugins.off": ["vpn", "emoji"]], ["plugins.off": ["emoji", "wifi"]],
      "plugin.vpn=false plugin.wifi=true"),
    ("Hammerspoon's own left alone", ["chooser": "swift", "plugins.off": ["olmtheme"]], ["theme": "aura"], ""),
  ]
  for (name, mine, theirs, want) in cases {
    let got = owedText(mine, theirs)
    if got == want { passed += 1 } else { fail("settings owed", name, "answered \(got), wanted \(want)") }
  }
}

// Every default the app holds is one some recorded build shipped.
for b in AppKeyDefaults.all {
  let k = defaultKey(b.owner, b.action, b.key, b.role, b.description, b.repeats, b.when)
  if defaultsSeen.contains(k) { passed += 1 } else { fail("AppKeyDefaults", b.id, "no recorded build ships " + k) }
}
for b in AppKeyDefaults.listed {
  let k = defaultKey(b.owner, b.action, b.key, b.role, b.description, b.repeats, b.when) + "|" + b.mods.joined(separator: "+")
  if listedSeen.contains(k) { passed += 1 } else { fail("AppKeyDefaults.listed", b.id, "no recorded build ships " + k) }
}

print("olm-fixtures, \(passed) passed, \(failures) failed, \(skipped) not ported yet (\(skippedKinds.sorted().joined(separator: ", ")))")
exit(failures == 0 ? 0 : 1)
