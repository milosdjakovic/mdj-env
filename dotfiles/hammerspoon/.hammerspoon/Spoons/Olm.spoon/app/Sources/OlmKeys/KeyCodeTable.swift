// The key names the app reads a keymap with, step 8.3c of docs/PLAN-STANDALONE.md. Hammerspoon's
// keymap reads every key against hs.keycodes.map, the keys that type a character named by what the
// current layout types for them and the rest by fixed names, with the Globe key added by
// lib/keycodes.lua. This builds the same table in the app, so a key is spelled the same on both
// sides without Hammerspoon. test/fixtures/keys/keycodes.lua is that table read on an ABC layout,
// and olm-keys-check holds this one to it on such a layout.

import Carbon
import Foundation

public enum KeyCodeTable {
  /// The keys named by the character the layout types for them, in the order they are named: the
  /// ANSI character keys, the ISO section key and the JIS kana key.
  public static let relocatable: [Int] = Array(0...35) + Array(37...47) + [50, 104]

  /// The keys with fixed names, each named after every layout key, so a fixed name wins its code.
  public static let fixed: [(String, Int)] = [
    ("f1", 122), ("f2", 120), ("f3", 99), ("f4", 118), ("f5", 96), ("f6", 97), ("f7", 98), ("f8", 100),
    ("f9", 101), ("f10", 109), ("f11", 103), ("f12", 111), ("f13", 105), ("f14", 107), ("f15", 113),
    ("f16", 106), ("f17", 64), ("f18", 79), ("f19", 80), ("f20", 90),
    ("pad.", 65), ("pad*", 67), ("pad+", 69), ("pad/", 75), ("pad-", 78), ("pad=", 81),
    ("pad0", 82), ("pad1", 83), ("pad2", 84), ("pad3", 85), ("pad4", 86), ("pad5", 87), ("pad6", 88),
    ("pad7", 89), ("pad8", 91), ("pad9", 92), ("padclear", 71), ("padenter", 76),
    ("return", 36), ("tab", 48), ("space", 49), ("delete", 51), ("escape", 53), ("help", 114),
    ("home", 115), ("pageup", 116), ("forwarddelete", 117), ("end", 119), ("pagedown", 121),
    ("left", 123), ("right", 124), ("down", 125), ("up", 126),
    ("shift", 56), ("rightshift", 60), ("cmd", 55), ("rightcmd", 54), ("alt", 58), ("rightalt", 61),
    ("ctrl", 59), ("rightctrl", 62), ("capslock", 57), ("fn", 63),
    ("yen", 93), ("underscore", 94), ("pad,", 95), ("eisu", 102), ("kana", 104),
  ]

  /// What each relocatable key types on the US layout. A name the layout in use does not type is
  /// found at its US key, so `;` on Serbian Latin is the key that types č there, as Hammerspoon's map
  /// still answers it, found 2026-12-09. The key is still spelled by what the layout types.
  public static let usNames: [(String, Int)] = [
    ("a", 0), ("s", 1), ("d", 2), ("f", 3), ("h", 4), ("g", 5), ("z", 6), ("x", 7), ("c", 8), ("v", 9),
    ("b", 11), ("q", 12), ("w", 13), ("e", 14), ("r", 15), ("y", 16), ("t", 17), ("1", 18), ("2", 19),
    ("3", 20), ("4", 21), ("6", 22), ("5", 23), ("=", 24), ("9", 25), ("7", 26), ("-", 27), ("8", 28),
    ("0", 29), ("]", 30), ("o", 31), ("u", 32), ("[", 33), ("i", 34), ("p", 35), ("l", 37), ("j", 38),
    ("'", 39), ("k", 40), (";", 41), ("\\", 42), (",", 43), ("/", 44), ("n", 45), ("m", 46), (".", 47),
    ("`", 50),
  ]

  /// The keys Hammerspoon does not name, lib/keycodes.lua's EXTRA, each also standalone.
  public static let extra: [String: Int] = ["globe": 179]

  /// The table over a translation of a key code to what the layout types for it.
  public static func make(translate: (Int) -> String?) -> KeymapReader.Keycodes {
    var byName: [String: Int] = [:], byCode: [Int: String] = [:]
    for code in relocatable {
      guard let typed = translate(code), !typed.isEmpty else { continue }
      byName[typed] = code
      byCode[code] = typed
    }
    for (name, code) in usNames where byName[name] == nil {
      byName[name] = code
      if byCode[code] == nil { byCode[code] = name }
    }
    for (name, code) in fixed {
      byName[name] = code
      byCode[code] = name
    }
    for (name, code) in extra {
      byName[name] = code
      byCode[code] = name
    }
    return KeymapReader.Keycodes(byName: byName, byCode: byCode)
  }

  /// lib/keycodes.lua's standalone, a key by name or code no app reads as typing.
  public static func standalone(_ key: Any?) -> Bool {
    if let name = key as? String { return extra[name.lowercased()] != nil }
    if let code = (key as? NSNumber)?.intValue { return extra.values.contains(code) }
    return false
  }

  /// The id of the layout in use, com.apple.keylayout.ABC.
  public static func layoutID() -> String? {
    guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
      let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
    return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
  }

  /// The table for the layout in use, what each key types with no modifier held. The layout is asked
  /// of Text Input Sources, which macOS 27 answers on the main thread alone and traps on any other,
  /// found 2026-12-08 when the bars shadow run from a background queue crashed Olm.app. On the main
  /// thread it is asked afresh and kept, off it the kept table is answered, and with none kept yet
  /// the main thread is asked with a bounded wait, since a caller may hold a lock the main thread
  /// waits on, and an empty table answers when it does not reply.
  public static func live() -> KeymapReader.Keycodes {
    if Thread.isMainThread {
      let table = fresh()
      keptLock.lock(); kept = table; keptLock.unlock()
      return table
    }
    keptLock.lock(); let have = kept; keptLock.unlock()
    if let have { return have }
    let done = DispatchSemaphore(value: 0)
    DispatchQueue.main.async { _ = live(); done.signal() }
    if done.wait(timeout: .now() + 2) == .timedOut { NSLog("Olm: the key table was not ready off the main thread") }
    keptLock.lock(); defer { keptLock.unlock() }
    return kept ?? make { _ in nil }
  }

  private static let keptLock = NSLock()
  nonisolated(unsafe) private static var kept: KeymapReader.Keycodes?
  nonisolated(unsafe) private static var watching = false

  /// Keeps the table on the main thread from now on, asked at once and again whenever the
  /// keyboard layout in use changes. Called once at launch, on the main thread.
  public static func keepFresh() {
    _ = live()
    guard !watching else { return }
    watching = true
    DistributedNotificationCenter.default().addObserver(forName:
      NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main) { _ in
      _ = live()
    }
  }

  private static func fresh() -> KeymapReader.Keycodes {
    let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue()
      ?? TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
    guard let source, let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
      return make { _ in nil }
    }
    let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
    return data.withUnsafeBytes { raw -> KeymapReader.Keycodes in
      guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return make { _ in nil } }
      return make { code in
        var dead: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
          OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, chars.count, &length, &chars)
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
      }
    }
  }
}
