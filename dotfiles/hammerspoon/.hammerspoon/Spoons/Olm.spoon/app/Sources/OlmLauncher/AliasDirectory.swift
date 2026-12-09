// The alias directory in the app, step 9.2c3 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-ALONE.md.
// lib/registrar.lua's aliasDirectory over host/queryscope's catalog: every scope that can be entered,
// its title, its live words in brackets and its icon, sorted by title, and the word that enters a
// scope, its first live alias and the separator. The launcher's Olm Aliases row seeds the directory's
// own word, and a row of the directory seeds its scope's, so the list stays up and the word is in the
// field. Held to the directory test/launcher-catalog-record.lua writes into
// test/fixtures/launcher/catalog.json.

import Foundation
import OlmKeys

public enum AliasDirectory {
  /// The directory's own scope, which it does not list.
  public static let name = "aliasDirectory"
  /// The scope's title, root/compose.lua's aliasDirectory policy, which the No match line names.
  public static let title = "Aliases"
  /// A row of the directory's key, the scope it seeds after it.
  public static let prefix = "alias:"

  public struct Live: Sendable, Equatable {
    public var scope: CatalogScopes.Scope
    /// The aliases it holds, lowercased, in the order written, those another scope claimed first left out.
    public var aliases: [String]
  }

  /// host/queryscope's catalog: every scope by its first registration, with the person's aliases in
  /// place of its shipped ones, each alias lowercased and held by the first scope to claim it, a word
  /// with a space or none refused, and a scope left with none left out.
  public static func live(scopes: [CatalogScopes.Scope] = CatalogScopes.declared,
                          aliases person: [String: [String]]) -> [Live] {
    var claimed: Set<String> = []
    var seen: Set<String> = []
    var out: [Live] = []
    for scope in scopes where seen.insert(scope.name).inserted {
      var mine: [String] = []
      for raw in person[scope.name] ?? scope.aliases {
        let alias = raw.lowercased()
        guard !alias.isEmpty, !alias.contains(where: \.isWhitespace), claimed.insert(alias).inserted else { continue }
        mine.append(alias)
      }
      if !mine.isEmpty { out.append(Live(scope: scope, aliases: mine)) }
    }
    return out
  }

  /// QueryScope:queryFor, the first live alias and the separator, nil for a scope with none.
  public static func queryFor(_ name: String, in live: [Live]) -> String? {
    live.first { $0.scope.name == name }.flatMap { $0.aliases.first.map { $0 + " " } }
  }

  /// The scope a typed word enters, nil for a word that enters none.
  public static func scope(of word: String, in live: [Live]) -> String? {
    live.first { $0.aliases.contains(word.lowercased()) }?.scope.name
  }

  public struct Entry: Sendable, Equatable {
    public var title: String
    /// lib/labels.lua's aliasLabel, the words in brackets.
    public var subtitle: String
    public var icon: String?
    public var iconOwner: String
    /// The scope the row seeds.
    public var item: String
  }

  /// The directory's rows, every other scope sorted by title in byte order, as Lua's < sorts them.
  public static func entries(_ live: [Live]) -> [Entry] {
    live.filter { $0.scope.name != name }.map {
      Entry(title: $0.scope.title, subtitle: "(" + $0.aliases.joined(separator: ", ") + ")", icon: $0.scope.icon,
        iconOwner: $0.scope.iconOwner, item: $0.scope.name)
    }.sorted { KeymapReader.byteLess($0.title, $1.title) }
  }
}
