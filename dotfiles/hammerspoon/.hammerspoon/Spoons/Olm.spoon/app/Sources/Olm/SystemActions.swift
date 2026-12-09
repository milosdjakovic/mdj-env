// The launcher's two system actions, Lock Screen and Sleep, step 9.2e2 of docs/PLAN-STANDALONE.md,
// run by the app as host/launcher's actions run them through hs.caffeinate: the lock is the login
// framework's SACLockScreenImmediate, which hs.caffeinate.lockScreen calls, and sleep is IOKit's
// IOPMSleepSystem, which hs.caffeinate.systemSleep calls. Neither asks anything of the person. A
// failure is said on a toast, never dropped.

import Foundation
import IOKit.pwr_mgt

enum SystemActions {
  static func lockScreen() {
    let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
    guard let handle = dlopen(path, RTLD_NOW), let symbol = dlsym(handle, "SACLockScreenImmediate") else {
      Messages.say("Lock Screen could not reach macOS's lock")
      return
    }
    typealias Lock = @convention(c) () -> Int32
    let result = unsafeBitCast(symbol, to: Lock.self)()
    if result != 0 { Messages.say("Lock Screen was refused by macOS, \(result)") }
  }

  static func sleep() {
    let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
    guard port != 0 else { return Messages.say("Sleep could not reach macOS's power management") }
    let result = IOPMSleepSystem(port)
    IOServiceClose(port)
    if result != kIOReturnSuccess { Messages.say("Sleep was refused by macOS, \(result)") }
  }
}
