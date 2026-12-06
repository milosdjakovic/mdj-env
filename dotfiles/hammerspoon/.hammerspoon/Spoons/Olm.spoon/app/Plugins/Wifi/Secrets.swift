// The Wi-Fi passwords Olm keeps, step 7.4 of docs/PLAN-STANDALONE.md, docs/DESIGN-APP-STORAGE.md. On
// macOS 27 only macOS's own Wi-Fi menu can join with the password macOS saved, measured on 2026-12-06,
// so a password typed into Olm's dialog is kept by Olm in the login keychain once its join lands, one
// generic password per network, and used for that network's next join.

import Foundation
import OlmKit

/// Where the list keeps the passwords typed into it, the keychain in the app and a stand-in in the
/// fixtures.
public protocol WFSecrets: Sendable {
  func password(_ network: String) -> String?
  /// Keeps it in place of any kept before, true when kept.
  func keep(_ network: String, _ password: String) -> Bool
  func forget(_ network: String)
}

/// The login keychain, items named "Olm Wi-Fi: name" with a comment saying Olm saved them.
public struct WFKeychain: WFSecrets {
  public static let service = "Olm Wi-Fi"
  public init() {}
  public func password(_ network: String) -> String? { OlmKeychain.read(service: Self.service, account: network) }
  public func keep(_ network: String, _ password: String) -> Bool {
    OlmKeychain.save(service: Self.service, account: network, secret: password,
      comment: "Saved by Olm.app to join this Wi-Fi network. Delete it and Olm asks for the password again.")
  }
  public func forget(_ network: String) { OlmKeychain.remove(service: Self.service, account: network) }
}
