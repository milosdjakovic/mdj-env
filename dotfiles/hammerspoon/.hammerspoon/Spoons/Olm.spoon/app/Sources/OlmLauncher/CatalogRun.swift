// What choosing a catalog row does when the app runs it itself, step 9.2b3b of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md. Every row the app runs here is one Hammerspoon
// already hands back to the app today, by the same door: a served tool's list pushed in place as the
// bridge's native effect pushes it, a served tool's own URL as host/bridge's serves opener posts it, an
// inApp action as servesAction posts it, a System Settings pane as runInApp posts it, an app row as
// lib/appfocus.lua's forwarder sends it, and a window row as the app's own window key runs it. So
// running a row here changes who sends the work and never what is done. A row of anything the app
// does not run yet, Hammerspoon's own lists and lock and sleep among them, is still chosen by
// Hammerspoon. Pure, so olm-launcher-check drives it over the recorded catalog with no app.

import Foundation
import OlmBridge
import OlmKeys

public enum CatalogRun {
  public enum Plan: Sendable, Equatable {
    /// The app's own list for a served tool, pushed in place over the launcher, its native token's name.
    case list(String)
    /// An olm:// URL the app answers itself, run once the launcher has hidden.
    case url(String)
    /// A window manager action on the focused window, once the launcher has hidden.
    case window(String)
    /// An application focused, cycled or launched, as the launcher's app row does.
    case app(String)
    /// Olm.app quits, its own Quit Olm App row.
    case quit
    /// The text written into the launcher's field, the list staying up, the Olm Aliases row seeding
    /// the directory's word, step 9.2c3.
    case query(String)
    /// Hammerspoon chooses it, with why, for the run log.
    case hammerspoon(String)

    public var isList: Bool {
      if case .list = self { return true }
      return false
    }

    /// Whether the plan waits for the launcher to hide, everything but a list pushed in place.
    public var afterHide: Bool {
      if case .list = self { return false }
      if case .query = self { return false }
      if case .hammerspoon = self { return false }
      return true
    }
  }

  /// What the app may do now, read at the pick.
  public struct Here: Sendable {
    /// The tools migration.toml's serves names, lowercased.
    public var serves: Set<String>
    /// Whether the app shows its own list under this name, the bridged launcher's natives.
    public var lists: @Sendable (String) -> Bool
    /// Whether the app runs this window action now, windowsInApp on, Accessibility given, an action it knows.
    public var window: @Sendable (String) -> Bool
    /// Whether the app brings applications forward now, the appToggler switch on and Accessibility given.
    public var apps: Bool
    /// The text that enters a scope, its first live alias and the separator, nil for none, step 9.2c3.
    public var queryFor: @Sendable (String) -> String? = { _ in nil }
    public init(serves: Set<String>, lists: @escaping @Sendable (String) -> Bool,
                window: @escaping @Sendable (String) -> Bool, apps: Bool) {
      self.serves = serves
      self.lists = lists
      self.window = window
      self.apps = apps
    }
  }

  /// The actions a served plugin's descriptor marks inApp, sent to the app as olm://<owner>?do=<name>,
  /// host/bridge's servesAction: the clipboard's three, capture's four and the previous input source.
  public static let inApp: [String: Set<String>] = [
    "clipboard": ["appendCopy", "pasteNext", "manageHistory"],
    "capture": ["ocrArea", "captureArea", "captureAreaClipboard", "recordArea"],
    "inputsources": ["previous"],
    // The launcher's own two, step 9.2e2, host/launcher's actions, run by the app with no tool to serve.
    "launcher": ["lock", "sleep"],
  ]

  /// Owners whose actions the app always runs, the launcher being the app's own.
  public static let always: Set<String> = ["launcher"]

  /// The olm:// URL a key of the app's own keymap runs, step 9.2d2, the one Hammerspoon's key sent:
  /// an inApp action of a served tool as host/bridge's servesAction sends it, with Olm's placement,
  /// and a System Settings pane's action as its runInApp sends the toggle. nil for any other id.
  public static func keyURL(_ id: String, serves: Set<String>, screen: String?) -> String? {
    guard let dot = id.firstIndex(of: ".") else { return nil }
    let owner = String(id[..<dot]), action = String(id[id.index(after: dot)...])
    guard serves.contains(owner.lowercased()) || always.contains(owner), action.range(of: "^[A-Za-z][A-Za-z0-9]*$", options: .regularExpression) != nil
    else { return nil }
    if inApp[owner]?.contains(action) == true {
      let place = screen.flatMap { $0.range(of: "^[A-Za-z]+$", options: .regularExpression) != nil ? "&screen=\($0)" : nil } ?? ""
      return "olm://\(owner.lowercased())?do=\(action)" + place
    }
    // A cycle key, the Globe key's, as host/bridge's cycleInApp opens it, the app stepping the list on
    // each further press, step 9.2d3.
    if action == "cycle" {
      let place = screen.flatMap { $0.range(of: "^[A-Za-z]+$", options: .regularExpression) != nil ? "screen=\($0)&" : nil } ?? ""
      return "olm://tool?\(place)name=\(owner.lowercased())&query=&cycle=1"
    }
    if owner == "systemsettings", let url = paneURLs[action] {
      return "olm://systemsettings?do=toggle" + query("url", url)
    }
    return nil
  }

  /// Each System Settings pane's url by its action's name, the pane's name with every character
  /// that is not an ASCII letter or digit taken out, as plugins/systemsettings/init.lua's actionName.
  public static let paneURLs: [String: String] = {
    var out: [String: String] = [:]
    for row in CatalogDeclarations.suppliers.joined() {
      guard let item = row["item"] as? [String: Any], item["kind"] as? String == "settingsPane",
        let title = row["title"] as? String, let url = (item["url"] ?? item["key"]) as? String else { continue }
      let name = String(String.UnicodeScalarView(title.unicodeScalars.filter { $0.isASCII && CharacterSet.alphanumerics.contains($0) }))
      if out[name] == nil { out[name] = url }
    }
    return out
  }()

  static func query(_ name: String, _ value: String) -> String {
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-._~")
    return "&\(name)=" + (value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")
  }

  public static func plan(_ item: JSON, here: Here) -> Plan {
    let kind = item["kind"].string ?? ""
    let name = item["name"].string ?? ""
    let owner = item["owner"].string
    switch (kind, owner) {
    case ("app", _):
      guard let bundle = item["bundleID"].string, !bundle.isEmpty else { return .hammerspoon("an app row with no bundle") }
      return here.apps ? .app(bundle) : .hammerspoon("apps are not brought forward by the app now")
    case ("special", nil) where name == AliasDirectory.name:
      // The Olm Aliases row, which writes the directory's own word into the field, as Lua's
      // rowIntercept seeds it, step 9.2c3.
      guard let text = here.queryFor(AliasDirectory.name) else { return .hammerspoon("the directory has no word") }
      return .query(text)
    case ("special", nil) where name == "keys":
      // The Olm Keys row, the launcher's own page, which the app shows as Hammerspoon's root pushes
      // lib/keypage.lua's, step 9.2c2b.
      return here.lists("keys") ? .list("keys") : .hammerspoon("the app has no Olm Keys page")
    case ("special", nil):
      // A registered tool's row. A list the app shows replaces the launcher in place, as Lua's
      // bridgeChoose presents it and the bridge turns it native, and a served tool with no list of
      // the app's, Color Picker, opens by its URL as its served key does.
      let id = name.lowercased()
      guard here.serves.contains(id) else { return .hammerspoon("\(name) is not served by the app") }
      if here.lists(id) { return .list(id) }
      guard id.range(of: "^[a-z][a-z0-9]*$", options: .regularExpression) != nil else { return .hammerspoon("\(name) has no URL") }
      return .url("olm://\(id)")
    case ("window", "windowmanager"):
      return here.window(name) ? .window(name) : .hammerspoon("the app does not run \(name) now")
    case ("settingsPane", "systemsettings"):
      guard here.serves.contains("systemsettings"), let url = item["key"].string ?? item["url"].string else {
        return .hammerspoon("System Settings is not served by the app")
      }
      return .url("olm://systemsettings?do=open" + query("url", url))
    case ("special", "systemsettings") where name == "searchSettings":
      return here.serves.contains("systemsettings") ? .url("olm://systemsettings?do=search")
        : .hammerspoon("System Settings is not served by the app")
    case (AppOwn.identity, AppOwn.identity):
      if name == "quit" { return .quit }
      if name == "settings" { return .url("olm://settings") }
      return .hammerspoon("Olm.app's own \(name)")
    case (_, let owner?) where inApp[owner]?.contains(name) == true:
      return here.serves.contains(owner) || always.contains(owner) ? .url("olm://\(owner)?do=\(name)")
        : .hammerspoon("\(owner) is not served by the app")
    default:
      return .hammerspoon("\(kind) \(owner ?? "") \(name) is Hammerspoon's")
    }
  }

  /// Whether what Hammerspoon answered for a pick agrees with the plan, for the run shadow before the
  /// switch: a list pushed by the same name, a run that hid the launcher, or anything for a row left
  /// to Hammerspoon. nil when they agree, else why not.
  public static func disagreement(_ plan: Plan, effects: [String]) -> String? {
    switch plan {
    case .hammerspoon: return nil
    case .query:
      return effects == ["setQuery"] ? nil : "planned \(plan), Hammerspoon answered \(effects)"
    case .list(let name):
      // Hammerspoon pushes its own Olm Keys page, a level of the launcher and no list of the app's.
      if name == "keys", effects.contains(where: { $0.hasPrefix("push:") }) { return nil }
      return effects.contains("push:native:" + name) ? nil : "planned the list \(name), Hammerspoon answered \(effects)"
    default:
      return effects == ["hide"] ? nil : "planned \(plan) once hidden, Hammerspoon answered \(effects)"
    }
  }
}
