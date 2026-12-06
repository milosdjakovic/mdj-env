// The sound devices through CoreAudio, what hs.audiodevice answers the Lua plugins, step 7.5 of
// docs/PLAN-STANDALONE.md, docs/DESIGN-APP-AUDIO.md. Behind AUSystem, so olm-fixtures drives both
// lists over a stand-in. Every call reads afresh, since headphones or a display can take over at any
// moment, and none blocks for long.

import AudioToolbox
import CoreAudio
import Foundation

/// The devices, the defaults, and the default output's volume and mute.
public protocol AUSystem: Sendable {
  func outputs() -> [AUDevice]
  func inputs() -> [AUDevice]
  /// The default device's uid on that side, nil where there is none.
  func current(output: Bool) -> String?
  /// Makes the device with this uid the default on that side, true when it took.
  func setDefault(_ uid: String, output: Bool) -> Bool
  /// The default output, its volume from 0 to 100, nil with no volume control, nil for no output.
  func output() -> VOState?
  func setVolume(_ level: Int)
  func setMuted(_ muted: Bool)
}

/// The default output as read.
public struct VOState: Sendable, Equatable {
  public var name: String
  public var volume: Double?
  public var muted: Bool
  public init(name: String, volume: Double?, muted: Bool) {
    self.name = name
    self.volume = volume
    self.muted = muted
  }
}

public struct AUCoreAudio: AUSystem {
  public init() {}

  static let system = AudioObjectID(kAudioObjectSystemObject)

  static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                      _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
  }

  static func devices() -> [AudioObjectID] {
    var a = address(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
    return ids
  }

  static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var a = address(selector)
    var value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr, let v = value else { return nil }
    return v.takeRetainedValue() as String
  }

  /// Whether the device has streams on that side, hs.audiodevice's test for an output or an input.
  static func streams(_ id: AudioObjectID, output: Bool) -> Bool {
    var a = address(kAudioDevicePropertyStreams, output ? kAudioObjectPropertyScopeOutput : kAudioObjectPropertyScopeInput)
    var size: UInt32 = 0
    return AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr && size > 0
  }

  static func listed(output: Bool) -> [AUDevice] {
    devices().filter { streams($0, output: output) }.compactMap { id in
      guard let uid = string(id, kAudioDevicePropertyDeviceUID) else { return nil }
      return AUDevice(uid: uid, name: string(id, kAudioObjectPropertyName) ?? uid)
    }
  }

  static func defaultDevice(output: Bool) -> AudioObjectID? {
    var a = address(output ? kAudioHardwarePropertyDefaultOutputDevice : kAudioHardwarePropertyDefaultInputDevice)
    var id = AudioObjectID(0)
    var size = UInt32(MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &id) == noErr, id != kAudioObjectUnknown else { return nil }
    return id
  }

  public func outputs() -> [AUDevice] { Self.listed(output: true) }
  public func inputs() -> [AUDevice] { Self.listed(output: false) }

  public func current(output: Bool) -> String? {
    Self.defaultDevice(output: output).flatMap { Self.string($0, kAudioDevicePropertyDeviceUID) }
  }

  public func setDefault(_ uid: String, output: Bool) -> Bool {
    // Looked up again by uid, since a device can go between the read and the choice.
    guard var id = Self.devices().first(where: { Self.string($0, kAudioDevicePropertyDeviceUID) == uid && Self.streams($0, output: output) })
    else { return false }
    var a = Self.address(output ? kAudioHardwarePropertyDefaultOutputDevice : kAudioHardwarePropertyDefaultInputDevice)
    return AudioObjectSetPropertyData(Self.system, &a, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
  }

  /// The address the volume is read and set through: the device's virtual main volume where it has
  /// one, as hs.audiodevice reads it, else the main element's own scalar.
  static func volumeAddress(_ id: AudioObjectID) -> AudioObjectPropertyAddress? {
    for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyVolumeScalar] {
      var a = address(selector, kAudioObjectPropertyScopeOutput)
      if AudioObjectHasProperty(id, &a) { return a }
    }
    return nil
  }

  public func output() -> VOState? {
    guard let id = Self.defaultDevice(output: true) else { return nil }
    let name = Self.string(id, kAudioObjectPropertyName) ?? "The output"
    var volume: Double?
    if var a = Self.volumeAddress(id) {
      var v = Float32(0)
      var size = UInt32(MemoryLayout<Float32>.size)
      if AudioObjectGetPropertyData(id, &a, 0, nil, &size, &v) == noErr { volume = Double(v) * 100 }
    }
    var m = Self.address(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput)
    var muted = UInt32(0)
    var size = UInt32(MemoryLayout<UInt32>.size)
    if !AudioObjectHasProperty(id, &m) || AudioObjectGetPropertyData(id, &m, 0, nil, &size, &muted) != noErr { muted = 0 }
    return VOState(name: name, volume: volume, muted: muted != 0)
  }

  public func setVolume(_ level: Int) {
    guard let id = Self.defaultDevice(output: true), var a = Self.volumeAddress(id) else { return }
    var v = Float32(max(0, min(100, level))) / 100
    _ = AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
  }

  public func setMuted(_ muted: Bool) {
    guard let id = Self.defaultDevice(output: true) else { return }
    var a = Self.address(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput)
    guard AudioObjectHasProperty(id, &a) else { return }
    var v = UInt32(muted ? 1 : 0)
    _ = AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v)
  }
}
