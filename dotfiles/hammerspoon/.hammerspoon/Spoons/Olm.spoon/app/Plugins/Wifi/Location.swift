// Olm.app's own Location Services grant, step 7.4b of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-WIFI.md.
// macOS hands a Wi-Fi network's name only to an app holding it, and answers blanks otherwise, so the
// app's Wi-Fi list needs a grant of its own, Hammerspoon's doing nothing for it. Nothing here wants a
// location. Asking starts location updates, which is what raises macOS's prompt, and stops them a
// minute later, the Lua row's way, and the grant stays.
//
// Whether it is held is read from Core Location in this process, which the setup's grants-probe
// cannot do, so whoever holds this hands each change on, to ~/.olm/state/app/grants.json.

import CoreLocation
import Foundation

@MainActor
public final class WFLocation: NSObject, CLLocationManagerDelegate {
  public static let shared = WFLocation()

  /// System Settings' Location Services list.
  public static let settingsURL = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"

  private let manager = CLLocationManager()
  private var stop: DispatchWorkItem?
  private var told: [(Bool) -> Void] = []

  override private init() {
    super.init()
    manager.delegate = self
  }

  /// What macOS answers now: granted, denied, which it never asks again after, or notDetermined.
  public var status: String {
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse: return "granted"
    case .denied, .restricted: return "denied"
    default: return "notDetermined"
    }
  }

  public var allowed: Bool { status == "granted" }

  /// Told whether it is held, at once and on every change.
  public func onChange(_ tell: @escaping (Bool) -> Void) {
    told.append(tell)
    tell(allowed)
  }

  /// Raises macOS's prompt where it has not been answered, and stops the updates a minute later.
  public func ask() {
    manager.requestWhenInUseAuthorization()
    manager.startUpdatingLocation()
    stop?.cancel()
    let item = DispatchWorkItem { [weak self] in self?.manager.stopUpdatingLocation() }
    stop = item
    DispatchQueue.main.asyncAfter(deadline: .now() + 60, execute: item)
  }

  nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    Task { @MainActor in
      let now = self.allowed
      for tell in self.told { tell(now) }
    }
  }

  nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}

  nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
