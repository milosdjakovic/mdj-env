// When the launcher still asks Hammerspoon for the rows made from what was typed, the first step of
// the typed rows in the app, docs/PLAN-STANDALONE.md stage 6. Hammerspoon's query sources answer a
// typed word and its space, the query scope, a conversion, convert, and a size, window size, and the
// calculator, which the app answers itself. So the app asks only when the query has the shape one of
// the other three answers, each test a little wider than the Lua one, never narrower, since asking
// for nothing costs a round trip and not asking for something loses a row.
// test/fixtures/launcher/typedgate.json, recorded from the Lua sources' own tests, holds it there.

import Foundation

public struct TypedGate: Sendable {
  /// Every live alias of the query scope, lowercased.
  public var scopeWords: Set<String>
  /// The query sources Hammerspoon wired besides the scope, by identity.
  public var sources: Set<String>
  /// Window size's smallest edge as Hammerspoon configured it, nil where the share says none.
  public var smallestEdge: Double?
  /// Each lowercased word whose list the app shows itself, by that list's name, step 6.10d.
  public var handOvers: [String: String] = [:]

  /// The word, the text up to and with its whitespace, and the rest, by the scope's
  /// "^(%S+)%s+(.*)$", nil where the query has no word followed by whitespace.
  public static func word(_ query: String) -> (word: String, prefix: String, rest: String)? {
    let b = Array(query.utf8)
    var i = 0
    while i < b.count, !isSpace(b[i]) { i += 1 }
    guard i > 0, i < b.count else { return nil }
    var j = i
    while j < b.count, isSpace(b[j]) { j += 1 }
    let word = String(decoding: b[0..<i].map { ($0 >= 65 && $0 <= 90) ? $0 + 32 : $0 }, as: UTF8.self)
    return (word, String(decoding: b[0..<j], as: UTF8.self), String(decoding: b[j...], as: UTF8.self))
  }

  public init(scopeWords: Set<String>, sources: Set<String>) {
    self.scopeWords = scopeWords
    self.sources = sources
  }

  /// The app's own gate, step 9.2c1, as root/compose.lua builds the share's typed table: every scope's
  /// live aliases lowercased, the first scope to claim a word keeping it and a word with a space or
  /// none refused, as host/queryscope's configure does, each word handed over where the app serves the
  /// list its scope leads to. The person's aliases replace a scope's shipped ones by its name.
  public static func own(scopes: [CatalogScopes.Scope] = CatalogScopes.declared, aliases person: [String: [String]],
                         serves: Set<String>, sources: Set<String> = known, smallestEdge: Double? = 200,
                         refused: (String) -> Void = { _ in }) -> TypedGate {
    var claimed: [String: String] = [:]
    var words: [String] = []
    var handOvers: [String: String] = [:]
    var seen: Set<String> = []
    // A tool's name as either side spells it, the app's switches holding it lowercased.
    let served = Set(serves.map { $0.lowercased() })
    for scope in scopes where seen.insert(scope.name).inserted {
      let to = scope.handsTo ?? scope.name
      for raw in person[scope.name] ?? scope.aliases {
        let alias = raw.lowercased()
        if alias.isEmpty || alias.contains(where: \.isWhitespace) {
          refused("\(scope.name) cannot use the alias \(raw), an alias is one word")
        } else if let holder = claimed[alias] {
          refused("\(scope.name) cannot use the alias \(alias), \(holder) already has it")
        } else {
          claimed[alias] = scope.name
          words.append(alias)
          if served.contains(to.lowercased()) { handOvers[alias] = to.lowercased() }
        }
      }
    }
    var gate = TypedGate(scopeWords: Set(words), sources: sources)
    gate.smallestEdge = smallestEdge
    gate.handOvers = handOvers
    return gate
  }

  /// Where two gates differ, one line a part, empty when none does.
  public static func differences(own: TypedGate, shared: TypedGate) -> [String] {
    var out: [String] = []
    let onlyOwn = own.scopeWords.subtracting(shared.scopeWords).sorted()
    let onlyShared = shared.scopeWords.subtracting(own.scopeWords).sorted()
    if !onlyOwn.isEmpty { out.append("words only the app's: \(onlyOwn.joined(separator: " "))") }
    if !onlyShared.isEmpty { out.append("words only Hammerspoon's: \(onlyShared.joined(separator: " "))") }
    for word in Set(own.handOvers.keys).union(shared.handOvers.keys).sorted() where own.handOvers[word] != shared.handOvers[word] {
      out.append("\(word) hands over to \(own.handOvers[word] ?? "nothing") in the app, \(shared.handOvers[word] ?? "nothing") in Hammerspoon")
    }
    if own.sources != shared.sources { out.append("sources \(own.sources.sorted()) | \(shared.sources.sorted())") }
    if own.smallestEdge != shared.smallestEdge { out.append("smallest edge \(own.smallestEdge.map { "\($0)" } ?? "none") | \(shared.smallestEdge.map { "\($0)" } ?? "none")") }
    return out
  }

  /// The sources this gate knows the shape of.
  public static let known: Set<String> = ["arithmetic", "convert", "windowsize"]

  static func isSpace(_ c: UInt8) -> Bool { c == 32 || (c >= 9 && c <= 13) }

  /// Whether Hammerspoon may answer this query with a row.
  public func asks(_ query: String) -> Bool {
    let b = Array(query.utf8)
    if b.isEmpty { return false }
    // A source this gate does not know may answer anything.
    if !sources.isSubset(of: Self.known) { return true }
    // The scope's "^(%S+)%s+(.*)$", the first word lowercased as Lua's lower does, ASCII alone.
    var i = 0
    while i < b.count, !Self.isSpace(b[i]) { i += 1 }
    if i > 0, i < b.count {
      let word = String(decoding: b[0..<i].map { ($0 >= 65 && $0 <= 90) ? $0 + 32 : $0 }, as: UTF8.self)
      if scopeWords.contains(word) { return true }
    }
    let digit = b.contains { $0 >= 48 && $0 <= 57 }
    guard digit else { return false }
    if sources.contains("convert") {
      let low = String(decoding: b.map { ($0 >= 65 && $0 <= 90) ? $0 + 32 : $0 }, as: UTF8.self)
      if low.contains(" to ") || low.contains("->") { return true }
    }
    if sources.contains("windowsize") {
      if query.contains("x") || query.contains("X") || query.contains("×") { return true }
    }
    return false
  }
}
