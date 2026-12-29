import Foundation

/// Configuration for the hands-free RSSI walk-up / walk-away state machine.
struct ProximityConfig: Equatable, Sendable {
  /// Minimum gap between unlock and lock thresholds to prevent chatter.
  static let minimumHysteresisDbm: Double = 4.0

  var isEnabled: Bool = false
  var unlockThresholdDbm: Double = -68.0
  var lockThresholdDbm: Double = -84.0
  var unlockDwellSeconds: TimeInterval = 3.0
  var lockDwellSeconds: TimeInterval = 10.0
  var cooldownSeconds: TimeInterval = 30.0
  var medianWindowSize: Int = 5
  var emaAlpha: Double = 0.35

  /// Returns a copy with all invariants clamped to safe ranges.
  func sanitized() -> ProximityConfig {
    var copy = self
    copy.unlockThresholdDbm = min(max(copy.unlockThresholdDbm, -95.0), -30.0)
    let maxLock = copy.unlockThresholdDbm - Self.minimumHysteresisDbm
    copy.lockThresholdDbm = min(max(copy.lockThresholdDbm, -110.0), maxLock)
    copy.unlockDwellSeconds = max(copy.unlockDwellSeconds, 0.0)
    copy.lockDwellSeconds = max(copy.lockDwellSeconds, 0.0)
    copy.cooldownSeconds = max(copy.cooldownSeconds, 0.0)
    copy.medianWindowSize = min(max(copy.medianWindowSize, 1), 31)
    copy.emaAlpha = min(max(copy.emaAlpha, 0.01), 1.0)
    return copy
  }
}

/// Coarse proximity zone relative to the vehicle.
enum ProximityZone: String, Equatable, Sendable {
  case unknown
  case near
  case far
}

/// Automated action emitted when a proximity transition completes.
enum ProximityAction: String, Equatable, Sendable {
  case unlock
  case lock
}

/// In-flight dwell timer for a candidate transition.
struct ProximityPendingTransition: Equatable, Sendable {
  let action: ProximityAction
  let since: Date
}

/// Pure, deterministic RSSI proximity state machine.
///
/// Incoming RSSI samples pass through a sliding-window median filter (to reject single-sample
/// multipath spikes) followed by an exponential moving average. Separate unlock/lock hysteresis
/// thresholds, dwell timers, and a post-action cooldown prevent door flapping when walking past the
/// garage.
struct ProximityEngine: Sendable {
  /// CoreBluetooth sentinel indicating RSSI is unavailable.
  static let unavailableRSSI: Int = 127
  static let validRSSIRange: ClosedRange<Int> = -120...0

  private(set) var config: ProximityConfig
  private(set) var zone: ProximityZone = .unknown
  private(set) var smoothedRSSI: Double?
  private(set) var pending: ProximityPendingTransition?
  private(set) var lastActionAt: Date?

  private var recentSamples: [Double] = []

  init(config: ProximityConfig = ProximityConfig()) {
    self.config = config.sanitized()
  }

  /// Updates configuration, clearing any pending dwell if disabled or if thresholds change.
  mutating func updateConfig(_ newConfig: ProximityConfig) {
    let sanitized = newConfig.sanitized()
    let shouldClearPending =
      !sanitized.isEnabled
      || sanitized.unlockThresholdDbm != config.unlockThresholdDbm
      || sanitized.lockThresholdDbm != config.lockThresholdDbm
    config = sanitized
    if recentSamples.count > config.medianWindowSize {
      recentSamples.removeFirst(recentSamples.count - config.medianWindowSize)
    }
    if shouldClearPending {
      pending = nil
    }
  }

  /// Remaining cooldown seconds at `now`, or `0` when ready.
  func remainingCooldown(at now: Date) -> TimeInterval {
    guard let lastActionAt else { return 0 }
    return max(0, config.cooldownSeconds - now.timeIntervalSince(lastActionAt))
  }

  /// Ingests a raw RSSI measurement (in dBm) at timestamp `now`.
  ///
  /// Invalid readings (such as CoreBluetooth's `127` sentinel) are ignored. Returns `.unlock` or
  /// `.lock` at most once per completed transition.
  @discardableResult
  mutating func ingest(rssi: Int, at now: Date) -> ProximityAction? {
    guard rssi != Self.unavailableRSSI, Self.validRSSIRange.contains(rssi) else {
      return nil
    }

    recentSamples.append(Double(rssi))
    if recentSamples.count > config.medianWindowSize {
      recentSamples.removeFirst(recentSamples.count - config.medianWindowSize)
    }

    let median = Self.computeMedian(recentSamples)
    let smoothed: Double
    if let previous = smoothedRSSI {
      smoothed = config.emaAlpha * median + (1.0 - config.emaAlpha) * previous
    } else {
      smoothed = median
    }
    smoothedRSSI = smoothed

    guard config.isEnabled else {
      pending = nil
      return nil
    }

    let candidate: ProximityAction?
    let requiredDwell: TimeInterval

    if smoothed > config.unlockThresholdDbm {
      if zone != .near {
        candidate = .unlock
        requiredDwell = config.unlockDwellSeconds
      } else {
        candidate = nil
        requiredDwell = 0
      }
    } else if smoothed < config.lockThresholdDbm {
      switch zone {
      case .near:
        candidate = .lock
        requiredDwell = config.lockDwellSeconds
      case .unknown:
        // Do not emit an unsolicited lock simply because the app launched far
        // away; record `.far` silently and wait for a real walk-up first.
        zone = .far
        candidate = nil
        requiredDwell = 0
      case .far:
        candidate = nil
        requiredDwell = 0
      }
    } else {
      // Inside the hysteresis deadband: hold current zone and cancel dwell.
      candidate = nil
      requiredDwell = 0
    }

    guard let action = candidate else {
      pending = nil
      return nil
    }

    let dwellStart: Date
    if let existing = pending, existing.action == action, now >= existing.since {
      dwellStart = existing.since
    } else {
      dwellStart = now
      pending = ProximityPendingTransition(action: action, since: now)
    }

    guard now.timeIntervalSince(dwellStart) >= requiredDwell else {
      return nil
    }

    guard remainingCooldown(at: now) <= 0 else {
      return nil
    }

    pending = nil
    lastActionAt = now
    zone = (action == .unlock) ? .near : .far
    return action
  }

  /// Synchronizes zone and cooldown after a user-initiated lock or unlock so hands-free mode does
  /// not immediately fight a manual command.
  mutating func recordManualAction(_ action: ProximityAction, at now: Date) {
    zone = (action == .unlock) ? .near : .far
    pending = nil
    lastActionAt = now
  }

  /// Clears smoothed RSSI history and pending dwell after a BLE disconnect while keeping the active
  /// zone and cooldown intact.
  mutating func handleDisconnect() {
    recentSamples.removeAll(keepingCapacity: true)
    smoothedRSSI = nil
    pending = nil
  }

  /// Resets filter state, zone, and pending dwell.
  mutating func reset(preserveCooldown: Bool = true) {
    recentSamples.removeAll(keepingCapacity: true)
    smoothedRSSI = nil
    zone = .unknown
    pending = nil
    if !preserveCooldown {
      lastActionAt = nil
    }
  }

  private static func computeMedian(_ values: [Double]) -> Double {
    precondition(!values.isEmpty)
    let sorted = values.sorted()
    let mid = sorted.count / 2
    if sorted.count.isMultiple(of: 2) {
      return (sorted[mid - 1] + sorted[mid]) / 2.0
    }
    return sorted[mid]
  }
}
