import Foundation
import Observation

/// UserDefaults-backed non-secret preferences for proximity tuning and vehicle configuration. The
/// 32-byte PSK is never stored here; see `KeychainPSKStore`.
@Observable
final class AppSettings {
  static let shared = AppSettings()

  static let unlockThresholdRange: ClosedRange<Double> = -90.0...(-40.0)
  static let lockThresholdRange: ClosedRange<Double> = -100.0...(-50.0)
  static let unlockDwellRange: ClosedRange<Double> = 1.0...15.0
  static let lockDwellRange: ClosedRange<Double> = 3.0...60.0
  static let cooldownRange: ClosedRange<Double> = 5.0...120.0
  static let driveTimeoutMinutesRange: ClosedRange<Int> = 1...120
  static let lvdMillivoltsRange: ClosedRange<Int> =
    Int(
      PacificaProtocol.lvdMillivoltsRange.lowerBound)...Int(
      PacificaProtocol.lvdMillivoltsRange.upperBound
    )

  private enum Keys {
    static let proximityEnabled = "proximity.enabled"
    static let unlockThresholdDbm = "proximity.unlockThresholdDbm"
    static let lockThresholdDbm = "proximity.lockThresholdDbm"
    static let unlockDwellSeconds = "proximity.unlockDwellSeconds"
    static let lockDwellSeconds = "proximity.lockDwellSeconds"
    static let cooldownSeconds = "proximity.cooldownSeconds"
    static let driveTimeoutMinutes = "vehicle.driveTimeoutMinutes"
    static let lvdMillivolts = "vehicle.lvdMillivolts"
    static let confirmRemoteStart = "ui.confirmRemoteStart"
    static let lastPeripheralUUID = "ble.lastPeripheralUUID"
  }

  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private var isLoading = true
  @ObservationIgnored private var isClamping = false
  @ObservationIgnored var onProximityConfigChanged: ((ProximityConfig) -> Void)?

  var proximityEnabled: Bool = false {
    didSet {
      guard !isLoading else { return }
      defaults.set(proximityEnabled, forKey: Keys.proximityEnabled)
      notifyProximityChanged()
    }
  }

  var unlockThresholdDbm: Double = -68.0 {
    didSet {
      guard !isLoading, !isClamping else { return }
      isClamping = true
      let clamped = min(
        max(unlockThresholdDbm, Self.unlockThresholdRange.lowerBound),
        Self.unlockThresholdRange.upperBound
      )
      if unlockThresholdDbm != clamped {
        unlockThresholdDbm = clamped
      }
      let maxLock = unlockThresholdDbm - ProximityConfig.minimumHysteresisDbm
      if lockThresholdDbm > maxLock {
        lockThresholdDbm = max(maxLock, Self.lockThresholdRange.lowerBound)
        defaults.set(lockThresholdDbm, forKey: Keys.lockThresholdDbm)
      }
      isClamping = false
      defaults.set(unlockThresholdDbm, forKey: Keys.unlockThresholdDbm)
      notifyProximityChanged()
    }
  }

  var lockThresholdDbm: Double = -84.0 {
    didSet {
      guard !isLoading, !isClamping else { return }
      isClamping = true
      let clamped = min(
        max(lockThresholdDbm, Self.lockThresholdRange.lowerBound),
        Self.lockThresholdRange.upperBound
      )
      if lockThresholdDbm != clamped {
        lockThresholdDbm = clamped
      }
      let minUnlock = lockThresholdDbm + ProximityConfig.minimumHysteresisDbm
      if unlockThresholdDbm < minUnlock {
        unlockThresholdDbm = min(minUnlock, Self.unlockThresholdRange.upperBound)
        defaults.set(unlockThresholdDbm, forKey: Keys.unlockThresholdDbm)
      }
      isClamping = false
      defaults.set(lockThresholdDbm, forKey: Keys.lockThresholdDbm)
      notifyProximityChanged()
    }
  }

  var unlockDwellSeconds: Double = 3.0 {
    didSet {
      guard !isLoading else { return }
      defaults.set(unlockDwellSeconds, forKey: Keys.unlockDwellSeconds)
      notifyProximityChanged()
    }
  }

  var lockDwellSeconds: Double = 10.0 {
    didSet {
      guard !isLoading else { return }
      defaults.set(lockDwellSeconds, forKey: Keys.lockDwellSeconds)
      notifyProximityChanged()
    }
  }

  var cooldownSeconds: Double = 30.0 {
    didSet {
      guard !isLoading else { return }
      defaults.set(cooldownSeconds, forKey: Keys.cooldownSeconds)
      notifyProximityChanged()
    }
  }

  var driveTimeoutMinutes: Int = 15 {
    didSet {
      guard !isLoading else { return }
      defaults.set(driveTimeoutMinutes, forKey: Keys.driveTimeoutMinutes)
    }
  }

  var lvdMillivolts: Int = Int(PacificaProtocol.defaultLVDMillivolts) {
    didSet {
      guard !isLoading else { return }
      defaults.set(lvdMillivolts, forKey: Keys.lvdMillivolts)
    }
  }

  var confirmRemoteStart: Bool = true {
    didSet {
      guard !isLoading else { return }
      defaults.set(confirmRemoteStart, forKey: Keys.confirmRemoteStart)
    }
  }

  var lastPeripheralUUID: UUID? {
    didSet {
      guard !isLoading else { return }
      defaults.set(lastPeripheralUUID?.uuidString, forKey: Keys.lastPeripheralUUID)
    }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    self.proximityEnabled = defaults.object(forKey: Keys.proximityEnabled) as? Bool ?? false
    self.unlockThresholdDbm =
      defaults.object(forKey: Keys.unlockThresholdDbm) as? Double ?? -68.0
    self.lockThresholdDbm =
      defaults.object(forKey: Keys.lockThresholdDbm) as? Double ?? -84.0
    self.unlockDwellSeconds =
      defaults.object(forKey: Keys.unlockDwellSeconds) as? Double ?? 3.0
    self.lockDwellSeconds =
      defaults.object(forKey: Keys.lockDwellSeconds) as? Double ?? 10.0
    self.cooldownSeconds =
      defaults.object(forKey: Keys.cooldownSeconds) as? Double ?? 30.0
    self.driveTimeoutMinutes =
      defaults.object(forKey: Keys.driveTimeoutMinutes) as? Int ?? 15
    self.lvdMillivolts =
      defaults.object(forKey: Keys.lvdMillivolts) as? Int
      ?? Int(PacificaProtocol.defaultLVDMillivolts)
    self.confirmRemoteStart =
      defaults.object(forKey: Keys.confirmRemoteStart) as? Bool ?? true
    if let rawUUID = defaults.string(forKey: Keys.lastPeripheralUUID) {
      self.lastPeripheralUUID = UUID(uuidString: rawUUID)
    } else {
      self.lastPeripheralUUID = nil
    }
    self.isLoading = false
  }

  var proximityConfig: ProximityConfig {
    ProximityConfig(
      isEnabled: proximityEnabled,
      unlockThresholdDbm: unlockThresholdDbm,
      lockThresholdDbm: lockThresholdDbm,
      unlockDwellSeconds: unlockDwellSeconds,
      lockDwellSeconds: lockDwellSeconds,
      cooldownSeconds: cooldownSeconds
    ).sanitized()
  }

  var driveTimeoutSeconds: UInt16 {
    let clamped = min(
      max(driveTimeoutMinutes, Self.driveTimeoutMinutesRange.lowerBound),
      Self.driveTimeoutMinutesRange.upperBound
    )
    return UInt16(clamped * 60)
  }

  var lvdMillivoltsUInt16: UInt16 {
    let clamped = min(
      max(lvdMillivolts, Self.lvdMillivoltsRange.lowerBound),
      Self.lvdMillivoltsRange.upperBound
    )
    return UInt16(clamped)
  }

  private func notifyProximityChanged() {
    onProximityConfigChanged?(proximityConfig)
  }
}
