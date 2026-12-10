// What a held leader's press says under secure input, step 8.6e4 of docs/PLAN-STANDALONE.md, ported from
// lib/securenotice.lua. While any application holds macOS secure input every event tap is blind, so a
// held key pressed over a password field would do nothing and read as Olm being broken. A hotkey still
// fires, so while secure input is on the app claims each held key it serves as one, and its press names
// the holder. The holder is the window server's kCGSSessionSecureInputPID, recorded per console session
// in the IORegistry's IOConsoleUsers, the first that names an application this session can see.
//
// Pure, the sessions in and the words out. The app reads the registry and shows the message.

import Foundation

public enum SecureNotice {
  /// How often secure input is asked about, lib/securenotice.lua's POLL_SECONDS.
  public static let poll = 0.25

  /// Every session's holder, in the registry's order.
  public static func holders(_ consoleUsers: [[String: Any]]) -> [Int32] {
    consoleUsers.compactMap { ($0["kCGSSessionSecureInputPID"] as? NSNumber)?.int32Value }
  }

  /// The words a press says, with the holder's name when one is known.
  public static func message(holder: String?, leader: String) -> String {
    // Short, what is happening and nothing more, Milos's call of 2026-12-10. The leader is not named,
    // since every held leader is silent alike while a password field has focus.
    _ = leader
    if let holder { return holder + " holds secure input" }
    return "Secure input is on"
  }

  /// A leader as a person reads it, its symbol and its word, ✦ Hyper.
  public static func spelled(_ name: String) -> String {
    let key = Kbd.leader(name)
    let word = name.prefix(1).uppercased() + name.dropFirst().lowercased()
    return key.glyph.lowercased() == name.lowercased() || key.glyph.isEmpty ? word : key.glyph + "\u{2009}" + word
  }
}
