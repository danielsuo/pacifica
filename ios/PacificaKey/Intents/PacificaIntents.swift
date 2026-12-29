import AppIntents
import Foundation

private enum PacificaIntentRunner {
  static let connectionWaitSeconds: TimeInterval = 8.0

  @MainActor
  static func run(_ command: PacificaCommand, successMessage: String) async throws -> IntentDialog {
    #if os(watchOS)
      if !BLEKeyManager.shared.hasPSK {
        WatchKeySync.shared.start()
        WatchKeySync.shared.refreshFromReceivedContext()
      }
    #endif
    _ = try await BLEKeyManager.shared.send(
      command,
      waitForConnection: connectionWaitSeconds
    )
    return IntentDialog(stringLiteral: successMessage)
  }
}

struct UnlockPacificaIntent: AppIntent {
  static var title: LocalizedStringResource = "Unlock Pacifica"
  static var description = IntentDescription(
    "Unlocks the Pacifica and starts a Drive Mode fob-power session over BLE."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(.unlock, successMessage: "Unlocked Pacifica.")
    return .result(dialog: dialog)
  }
}

struct LockPacificaIntent: AppIntent {
  static var title: LocalizedStringResource = "Lock Pacifica"
  static var description = IntentDescription(
    "Locks the Pacifica and powers down the donor fob after 1.5 seconds."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(.lock, successMessage: "Locked Pacifica.")
    return .result(dialog: dialog)
  }
}

struct OpenLeftSlidingDoorIntent: AppIntent {
  static var title: LocalizedStringResource = "Open Left Sliding Door"
  static var description = IntentDescription(
    "Toggles the Pacifica driver-side (left) power sliding door."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(
      .leftSlide,
      successMessage: "Triggered left sliding door."
    )
    return .result(dialog: dialog)
  }
}

struct OpenRightSlidingDoorIntent: AppIntent {
  static var title: LocalizedStringResource = "Open Right Sliding Door"
  static var description = IntentDescription(
    "Toggles the Pacifica passenger-side (right) power sliding door."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(
      .rightSlide,
      successMessage: "Triggered right sliding door."
    )
    return .result(dialog: dialog)
  }
}

struct OpenLiftgateIntent: AppIntent {
  static var title: LocalizedStringResource = "Open Liftgate"
  static var description = IntentDescription(
    "Toggles the Pacifica power liftgate."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(
      .liftgate,
      successMessage: "Triggered liftgate."
    )
    return .result(dialog: dialog)
  }
}

struct RemoteStartPacificaIntent: AppIntent {
  static var title: LocalizedStringResource = "Remote Start Pacifica"
  static var description = IntentDescription(
    "Sends the double-press remote start command to the Pacifica. Use only in a well-ventilated area."
  )
  static var openAppWhenRun: Bool = false
  static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let dialog = try await PacificaIntentRunner.run(
      .remoteStart,
      successMessage: "Sent remote start to Pacifica."
    )
    return .result(dialog: dialog)
  }
}

struct PacificaShortcutsProvider: AppShortcutsProvider {
  @AppShortcutsBuilder
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: UnlockPacificaIntent(),
      phrases: [
        "Unlock my van with \(.applicationName)",
        "Unlock Pacifica with \(.applicationName)",
      ],
      shortTitle: "Unlock",
      systemImageName: "lock.open.fill"
    )
    AppShortcut(
      intent: LockPacificaIntent(),
      phrases: [
        "Lock my van with \(.applicationName)",
        "Lock Pacifica with \(.applicationName)",
      ],
      shortTitle: "Lock",
      systemImageName: "lock.fill"
    )
    AppShortcut(
      intent: OpenLeftSlidingDoorIntent(),
      phrases: [
        "Open left sliding door with \(.applicationName)",
        "Left door with \(.applicationName)",
      ],
      shortTitle: "Left Slide",
      systemImageName: "door.sliding.left.hand.open"
    )
    AppShortcut(
      intent: OpenRightSlidingDoorIntent(),
      phrases: [
        "Open right sliding door with \(.applicationName)",
        "Right door with \(.applicationName)",
      ],
      shortTitle: "Right Slide",
      systemImageName: "door.sliding.right.hand.open"
    )
    AppShortcut(
      intent: OpenLiftgateIntent(),
      phrases: [
        "Open liftgate with \(.applicationName)",
        "Open trunk with \(.applicationName)",
      ],
      shortTitle: "Liftgate",
      systemImageName: "car.rear.fill"
    )
    AppShortcut(
      intent: RemoteStartPacificaIntent(),
      phrases: [
        "Remote start my van with \(.applicationName)",
        "Remote start Pacifica with \(.applicationName)",
      ],
      shortTitle: "Remote Start",
      systemImageName: "arrow.clockwise.circle.fill"
    )
  }
}
