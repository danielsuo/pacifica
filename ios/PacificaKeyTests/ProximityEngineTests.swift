import XCTest

@testable import PacificaKey

final class ProximityEngineTests: XCTestCase {
  private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

  private func makeConfig(
    enabled: Bool = true,
    unlock: Double = -68,
    lock: Double = -84,
    unlockDwell: TimeInterval = 3,
    lockDwell: TimeInterval = 10,
    cooldown: TimeInterval = 30,
    medianWindow: Int = 5,
    emaAlpha: Double = 0.35
  ) -> ProximityConfig {
    ProximityConfig(
      isEnabled: enabled,
      unlockThresholdDbm: unlock,
      lockThresholdDbm: lock,
      unlockDwellSeconds: unlockDwell,
      lockDwellSeconds: lockDwell,
      cooldownSeconds: cooldown,
      medianWindowSize: medianWindow,
      emaAlpha: emaAlpha
    )
  }

  func testWalkUpTriggersUnlockAfterDwellOnce() {
    var engine = ProximityEngine(config: makeConfig())

    XCTAssertNil(engine.ingest(rssi: -60, at: t0))
    XCTAssertEqual(engine.pending?.action, .unlock)
    XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(1)))
    XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(2.9)))
    XCTAssertEqual(engine.zone, .unknown)

    XCTAssertEqual(engine.ingest(rssi: -60, at: t0.addingTimeInterval(3.0)), .unlock)
    XCTAssertEqual(engine.zone, .near)
    XCTAssertNil(engine.pending)

    // Remaining near does not re-trigger unlock, even well past cooldown.
    XCTAssertNil(engine.ingest(rssi: -58, at: t0.addingTimeInterval(60)))
    XCTAssertEqual(engine.zone, .near)
  }

  func testStartingFarDoesNotEmitUnsolicitedLock() {
    var engine = ProximityEngine(config: makeConfig())

    for sec in stride(from: 0.0, through: 30.0, by: 2.0) {
      XCTAssertNil(engine.ingest(rssi: -92, at: t0.addingTimeInterval(sec)))
    }
    XCTAssertEqual(engine.zone, .far)
    XCTAssertNil(engine.pending)
  }

  func testHysteresisDeadbandHoldsZoneAndCancelsDwell() {
    var engine = ProximityEngine(config: makeConfig(medianWindow: 1, emaAlpha: 1.0))

    // Walk up and unlock at t=3.
    XCTAssertNil(engine.ingest(rssi: -62, at: t0))
    XCTAssertEqual(engine.ingest(rssi: -62, at: t0.addingTimeInterval(3)), .unlock)
    XCTAssertEqual(engine.zone, .near)

    // Hover inside [-84, -68] (including exact boundary values) after cooldown.
    for (offset, rssi) in [(40.0, -68), (50.0, -76), (60.0, -84), (75.0, -80)] {
      XCTAssertNil(engine.ingest(rssi: rssi, at: t0.addingTimeInterval(offset)))
      XCTAssertEqual(engine.zone, .near)
      XCTAssertNil(engine.pending)
    }

    // Briefly dip below -84 for 8s (< 10s dwell), then return into deadband.
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(80)))
    XCTAssertEqual(engine.pending?.action, .lock)
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(88)))
    XCTAssertNil(engine.ingest(rssi: -78, at: t0.addingTimeInterval(89)))
    XCTAssertNil(engine.pending)
    XCTAssertEqual(engine.zone, .near)

    // Dipping again must restart the full 10s dwell timer.
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(90)))
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(99.5)))
    XCTAssertEqual(engine.ingest(rssi: -90, at: t0.addingTimeInterval(100)), .lock)
    XCTAssertEqual(engine.zone, .far)

    // Returning to deadband stays `.far`.
    XCTAssertNil(engine.ingest(rssi: -72, at: t0.addingTimeInterval(150)))
    XCTAssertNil(engine.ingest(rssi: -68, at: t0.addingTimeInterval(160)))
    XCTAssertEqual(engine.zone, .far)
  }

  func testWalkAwayLocksWithDefaultSmoothing() {
    var engine = ProximityEngine(config: makeConfig())

    // Establish `.near` at t=3.
    for sec in 0...2 {
      XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(Double(sec))))
    }
    XCTAssertEqual(engine.ingest(rssi: -60, at: t0.addingTimeInterval(3)), .unlock)

    // Wait past cooldown, then walk away to -95 dBm at 1 Hz.
    var emitted: [(Int, ProximityAction)] = []
    for sec in 40...70 {
      if let action = engine.ingest(rssi: -95, at: t0.addingTimeInterval(Double(sec))) {
        emitted.append((sec, action))
      }
    }

    XCTAssertEqual(emitted.count, 1)
    XCTAssertEqual(emitted.first?.1, .lock)
    // Must take at least the 10s dwell plus median/EMA convergence after t=40.
    if let lockSec = emitted.first?.0 {
      XCTAssertGreaterThan(lockSec, 50)
    }
    XCTAssertEqual(engine.zone, .far)
  }

  func testMedianFilterRejectsSingleAndDoubleRSSISpikes() {
    var engine = ProximityEngine(config: makeConfig(medianWindow: 5, emaAlpha: 0.5))

    // Steady far baseline at -90 dBm.
    for sec in 0..<5 {
      XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(Double(sec))))
    }
    XCTAssertEqual(engine.smoothedRSSI ?? 0, -90.0, accuracy: 0.001)

    // Two wild -35 dBm multipath spikes inside a 5-sample window leave median at -90.
    XCTAssertNil(engine.ingest(rssi: -35, at: t0.addingTimeInterval(5)))
    XCTAssertNil(engine.ingest(rssi: -35, at: t0.addingTimeInterval(6)))
    XCTAssertEqual(engine.smoothedRSSI ?? 0, -90.0, accuracy: 0.001)
    XCTAssertNil(engine.pending)
    XCTAssertEqual(engine.zone, .far)

    // Back to -90 dBm: still no unlock.
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(7)))
    XCTAssertNil(engine.ingest(rssi: -90, at: t0.addingTimeInterval(10)))
    XCTAssertEqual(engine.zone, .far)
  }

  func testCooldownSuppressesRapidFlapping() {
    var engine = ProximityEngine(
      config: makeConfig(
        unlockDwell: 3,
        lockDwell: 10,
        cooldown: 30,
        medianWindow: 1,
        emaAlpha: 1.0
      )
    )

    // Unlock at t=3 -> cooldown expires at t=33.
    XCTAssertNil(engine.ingest(rssi: -60, at: t0))
    XCTAssertEqual(engine.ingest(rssi: -60, at: t0.addingTimeInterval(3)), .unlock)
    XCTAssertEqual(engine.remainingCooldown(at: t0.addingTimeInterval(10)), 23, accuracy: 0.001)

    // Immediately walk away at t=5; dwell finishes at t=15, but cooldown blocks until t=33.
    XCTAssertNil(engine.ingest(rssi: -92, at: t0.addingTimeInterval(5)))
    XCTAssertNil(engine.ingest(rssi: -92, at: t0.addingTimeInterval(15)))
    XCTAssertNil(engine.ingest(rssi: -92, at: t0.addingTimeInterval(32.9)))
    XCTAssertEqual(engine.zone, .near)

    // At t=33 both dwell and cooldown are satisfied.
    XCTAssertEqual(engine.ingest(rssi: -92, at: t0.addingTimeInterval(33)), .lock)
    XCTAssertEqual(engine.zone, .far)

    // Immediately walking back at t=35 is blocked until t=63.
    XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(35)))
    XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(40)))
    XCTAssertNil(engine.ingest(rssi: -60, at: t0.addingTimeInterval(62.9)))
    XCTAssertEqual(engine.ingest(rssi: -60, at: t0.addingTimeInterval(63)), .unlock)
  }

  func testDisabledToggleSuppressesActionsAndClearsPendingDwell() {
    var config = makeConfig(enabled: false, medianWindow: 1, emaAlpha: 1.0)
    var engine = ProximityEngine(config: config)

    // While disabled, smoothed RSSI updates for display, but no action fires.
    XCTAssertNil(engine.ingest(rssi: -55, at: t0))
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(10)))
    XCTAssertEqual(engine.smoothedRSSI, -55)
    XCTAssertNil(engine.pending)
    XCTAssertEqual(engine.zone, .unknown)

    // Enabling requires a fresh dwell window.
    config.isEnabled = true
    engine.updateConfig(config)
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(11)))
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(13)))

    // Disabling mid-dwell cancels pending transition.
    config.isEnabled = false
    engine.updateConfig(config)
    XCTAssertNil(engine.pending)
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(20)))
  }

  func testInvalidRSSIReadingsAreIgnored() {
    var engine = ProximityEngine(config: makeConfig(medianWindow: 1, emaAlpha: 1.0))

    XCTAssertNil(engine.ingest(rssi: 127, at: t0))
    XCTAssertNil(engine.ingest(rssi: 5, at: t0.addingTimeInterval(1)))
    XCTAssertNil(engine.ingest(rssi: -121, at: t0.addingTimeInterval(2)))
    XCTAssertNil(engine.smoothedRSSI)
    XCTAssertNil(engine.pending)
  }

  func testManualActionAndDisconnectPreserveCooldown() {
    var engine = ProximityEngine(config: makeConfig(medianWindow: 1, emaAlpha: 1.0))

    engine.recordManualAction(.lock, at: t0)
    XCTAssertEqual(engine.zone, .far)
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(1)))
    XCTAssertNil(engine.ingest(rssi: -55, at: t0.addingTimeInterval(10)))

    engine.handleDisconnect()
    XCTAssertNil(engine.smoothedRSSI)
    XCTAssertNil(engine.pending)
    XCTAssertEqual(engine.zone, .far)
    XCTAssertEqual(engine.remainingCooldown(at: t0.addingTimeInterval(15)), 15, accuracy: 0.001)

    engine.reset(preserveCooldown: false)
    XCTAssertEqual(engine.zone, .unknown)
    XCTAssertEqual(engine.remainingCooldown(at: t0.addingTimeInterval(15)), 0)
  }

  func testConfigSanitizationEnforcesMinimumHysteresis() {
    let raw = ProximityConfig(
      isEnabled: true,
      unlockThresholdDbm: -70,
      lockThresholdDbm: -68,
      unlockDwellSeconds: -2,
      lockDwellSeconds: -5,
      cooldownSeconds: -1,
      medianWindowSize: 0,
      emaAlpha: 2.5
    )
    let clean = raw.sanitized()
    XCTAssertEqual(clean.unlockThresholdDbm, -70)
    XCTAssertEqual(clean.lockThresholdDbm, -74)
    XCTAssertEqual(clean.unlockDwellSeconds, 0)
    XCTAssertEqual(clean.lockDwellSeconds, 0)
    XCTAssertEqual(clean.cooldownSeconds, 0)
    XCTAssertEqual(clean.medianWindowSize, 1)
    XCTAssertEqual(clean.emaAlpha, 1.0)
  }
}
