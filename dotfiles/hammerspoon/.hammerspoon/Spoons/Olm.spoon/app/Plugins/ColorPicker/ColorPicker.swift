// Color Picker run by Olm.app, step 7.12 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-EYEDROPPER.md,
// sent by Hammerspoon as olm://colorpicker by its open key and its launcher row while
// migration.toml's serves names colorPicker. macOS's own colour sampler shown by the app itself, so
// it needs no compiler and no helper, and the colour picked copied as #RRGGBB and shown on Olm's
// colour toast. Escape copies nothing and says nothing.

import AppKit

/// What the picker asks of the machine, the sampler and the clipboard, so the checks run it with no
/// screen.
public protocol EPSystem: Sendable {
  /// Shows the sampler and calls done with the colour's sRGB channels, 0 to 1, nil when left.
  func sample(_ done: @escaping @Sendable ((Double, Double, Double)?) -> Void)
  func copy(_ text: String)
}

public struct EPLiveSystem: EPSystem {
  public init() {}

  public func sample(_ done: @escaping @Sendable ((Double, Double, Double)?) -> Void) {
    DispatchQueue.main.async {
      // surface-exempt, macOS draws its own loupe and it is the only way to read a pixel off the screen
      NSColorSampler().show { picked in
        guard let c = picked?.usingColorSpace(.sRGB) else { return done(nil) }
        done((Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent)))
      }
    }
  }

  public func copy(_ text: String) {
    DispatchQueue.main.async {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
  }
}

public final class ColorPicker: @unchecked Sendable {
  public static let id = "colorpicker"

  let system: EPSystem
  let log: (String) -> Void
  /// The colour picked, on Olm's colour toast.
  let show: (String) -> Void
  private var active = false
  private let lock = NSLock()

  public init(system: EPSystem = EPLiveSystem(), log: @escaping (String) -> Void = { NSLog("Olm colorpicker: %@", $0) },
              show: @escaping (String) -> Void = { _ in }) {
    self.system = system
    self.log = log
    self.show = show
  }

  /// #RRGGBB for sRGB channels 0 to 1, each rounded and held to 0 to 255, as the Lua sampler printed.
  public static func hex(_ r: Double, _ g: Double, _ b: Double) -> String {
    func byte(_ v: Double) -> Int { min(255, max(0, Int((v * 255).rounded()))) }
    return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
  }

  /// Whether the sampler is up now.
  public var isActive: Bool { lock.withLock { active } }

  /// Shows the sampler, a no op while it is up. A colour picked is copied, shown and logged.
  public func pick() {
    let started: Bool = lock.withLock {
      if active { return false }
      active = true
      return true
    }
    guard started else { log("a pick while the sampler is up, nothing done"); return }
    log("sampler shown")
    system.sample { [self] channels in
      lock.withLock { active = false }
      guard let (r, g, b) = channels else { log("sampler left, nothing copied"); return }
      let hex = Self.hex(r, g, b)
      system.copy(hex)
      log("\(hex) copied")
      show(hex)
    }
  }
}
