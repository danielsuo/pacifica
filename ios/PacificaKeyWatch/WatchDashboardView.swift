import SwiftUI
import WatchKit

/// Wrist-ergonomic watchOS companion dashboard for standalone BLE control of `PacificaKey`.
struct WatchDashboardView: View {
  var ble: BLEKeyManager
  var settings: AppSettings
  var watchSync: WatchKeySync

  @State private var showingRemoteStartConfirm = false
  @State private var recentlyConfirmed: PacificaCommand?

  private let twoColumns = [
    GridItem(.flexible(), spacing: 6),
    GridItem(.flexible(), spacing: 6),
  ]

  private static let cardFill = Color.white.opacity(0.11)

  private var secondaryButtons: [WatchButtonSpec] {
    [
      WatchButtonSpec(
        command: .leftSlide,
        title: "Left Slide",
        systemImage: "door.sliding.left.hand.open",
        tint: .teal
      ),
      WatchButtonSpec(
        command: .rightSlide,
        title: "Right Slide",
        systemImage: "door.sliding.right.hand.open",
        tint: .teal
      ),
      WatchButtonSpec(
        command: .liftgate,
        title: "Liftgate",
        systemImage: "car.rear.fill",
        tint: .cyan
      ),
      WatchButtonSpec(
        command: .remoteStart,
        title: "Remote Start",
        systemImage: "arrow.clockwise.circle.fill",
        tint: .orange
      ),
    ]
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 8) {
          statusStrip

          if !ble.hasPSK {
            onboardingCard
          } else {
            if ble.status?.isLVDActive == true {
              lvdWarningBanner
            }

            if let error = ble.lastErrorMessage {
              errorBanner(error)
            }

            primaryButtonsRow
            secondaryButtonsGrid
            driveModeCard

            if let feedback = ble.lastFeedback, feedback.succeeded {
              feedbackFooter(feedback)
            }

            if let fingerprint = ble.pskFingerprint {
              Text("Key \(fingerprint)")
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }
          }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 8)
      }
      .navigationTitle("Pacifica")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            WKInterfaceDevice.current().play(.click)
            if ble.hasPSK {
              ble.reconnect()
            } else {
              watchSync.requestSyncFromPhone()
            }
          } label: {
            Image(systemName: "arrow.clockwise")
          }
          .accessibilityLabel(ble.hasPSK ? "Reconnect Bluetooth" : "Refresh pairing key")
        }
      }
      .confirmationDialog(
        "Remote Start Pacifica?",
        isPresented: $showingRemoteStartConfirm,
        titleVisibility: .visible
      ) {
        Button("Send Remote Start") {
          trigger(.remoteStart)
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("Confirm the vehicle is parked in a well-ventilated area before starting the engine.")
      }
    }
  }

  // MARK: - Status Strip

  private var statusStrip: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 5) {
        Circle()
          .fill(connectionDotColor)
          .frame(width: 7, height: 7)
        Text(shortConnectionLabel)
          .font(.caption2.weight(.semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Spacer(minLength: 4)
        batteryPill
      }

      HStack(spacing: 5) {
        driveStatusRow
        Spacer(minLength: 0)
        if ble.status?.isBusy == true {
          Text("Pulsing")
            .font(.caption2.weight(.medium))
            .foregroundStyle(Color.accentColor)
        }
      }
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(Self.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private var shortConnectionLabel: String {
    switch ble.connectionState {
    case .initializing: return "Starting"
    case .poweredOff: return "BT Off"
    case .unauthorized: return "BT Denied"
    case .unsupported: return "No BLE"
    case .scanning: return "Scanning"
    case .connecting: return "Connecting"
    case .discovering: return "Syncing"
    case .ready: return "Connected"
    }
  }

  private var connectionDotColor: Color {
    switch ble.connectionState {
    case .ready:
      return .green
    case .scanning, .connecting, .discovering, .initializing:
      return .orange
    case .poweredOff, .unauthorized, .unsupported:
      return .red
    }
  }

  private var batteryPill: some View {
    let vbat = ble.status?.vbatMillivolts ?? 0
    let isLVD = ble.status?.isLVDActive ?? false
    let health = BatteryHealth.classify(
      vbatMillivolts: vbat,
      isLVDActive: isLVD,
      lvdThresholdMillivolts: settings.lvdMillivoltsUInt16
    )
    let tint: Color
    let icon: String
    switch health {
    case .healthy:
      tint = .green
      icon = "bolt.fill"
    case .warning:
      tint = .orange
      icon = "exclamationmark.triangle.fill"
    case .critical:
      tint = .red
      icon = "exclamationmark.triangle.fill"
    case .unknown:
      tint = .secondary
      icon = "bolt.fill"
    }
    let text: String
    if let volts = ble.status?.batteryVolts {
      text = isLVD ? String(format: "%.1f V LVD", volts) : String(format: "%.1f V", volts)
    } else {
      text = isLVD ? "LVD" : "--.- V"
    }

    return HStack(spacing: 3) {
      Image(systemName: icon)
        .font(.system(size: 9, weight: .bold))
      Text(text)
        .font(.caption2.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
    }
    .foregroundStyle(tint)
    .padding(.horizontal, 6)
    .padding(.vertical, 2)
    .background(tint.opacity(0.18), in: Capsule())
    .accessibilityLabel("12 volt battery \(text)")
  }

  @ViewBuilder
  private var driveStatusRow: some View {
    if let status = ble.status, status.isFobPowered {
      TimelineView(.periodic(from: .now, by: 1.0)) { context in
        let remaining = ble.estimatedFobRemainingSeconds(at: context.date)
        HStack(spacing: 4) {
          Image(systemName: "power")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.green)
          Text(status.isDriveActive ? "Drive On" : "Fob On")
            .font(.caption2.weight(.semibold))
          Text(Self.formatDuration(remaining))
            .font(.caption2.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
      }
    } else {
      HStack(spacing: 4) {
        Image(systemName: "power")
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(.secondary)
        Text("Drive Off")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
    }
  }

  // MARK: - Onboarding & Banners

  private var onboardingCard: some View {
    VStack(spacing: 8) {
      Image(systemName: "key.fill")
        .font(.title3)
        .foregroundStyle(Color.accentColor)

      Text("Open PacificaKey on iPhone to sync your key")
        .font(.footnote.weight(.semibold))
        .multilineTextAlignment(.center)

      if let message = watchSync.statusMessage {
        Text(message)
          .font(.caption2)
          .foregroundStyle(watchSync.statusIsError ? Color.red : Color.secondary)
          .multilineTextAlignment(.center)
      }

      Button {
        WKInterfaceDevice.current().play(.click)
        watchSync.requestSyncFromPhone()
      } label: {
        if watchSync.isSyncing {
          ProgressView()
        } else {
          Label("Refresh", systemImage: "arrow.clockwise")
        }
      }
      .buttonStyle(.borderedProminent)
      .disabled(watchSync.isSyncing)
    }
    .frame(maxWidth: .infinity)
    .padding(12)
    .background(Self.cardFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
  }

  private var lvdWarningBanner: some View {
    HStack(spacing: 6) {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.red)
      Text("12V LVD lockout active. Fob power forced off.")
        .font(.caption2.weight(.medium))
        .foregroundStyle(.red)
      Spacer(minLength: 0)
    }
    .padding(8)
    .background(Color.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
  }

  private func errorBanner(_ message: String) -> some View {
    Button {
      ble.clearError()
    } label: {
      HStack(alignment: .top, spacing: 6) {
        Image(systemName: "xmark.circle.fill")
          .font(.caption)
          .foregroundStyle(.red)
        Text(message)
          .font(.caption2)
          .foregroundStyle(.primary)
          .multilineTextAlignment(.leading)
        Spacer(minLength: 0)
      }
      .padding(8)
      .background(
        Color.red.opacity(0.18),
        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
      )
    }
    .buttonStyle(.plain)
    .accessibilityHint("Tap to dismiss error")
  }

  // MARK: - Command Controls

  private var primaryButtonsRow: some View {
    HStack(spacing: 6) {
      commandButton(
        WatchButtonSpec(
          command: .unlock,
          title: "Unlock",
          systemImage: "lock.open.fill",
          tint: .blue
        ),
        isPrimary: true
      )
      commandButton(
        WatchButtonSpec(
          command: .lock,
          title: "Lock",
          systemImage: "lock.fill",
          tint: .indigo
        ),
        isPrimary: true
      )
    }
  }

  private var secondaryButtonsGrid: some View {
    LazyVGrid(columns: twoColumns, spacing: 6) {
      ForEach(secondaryButtons) { spec in
        commandButton(spec, isPrimary: false)
      }
    }
  }

  private func commandButton(_ spec: WatchButtonSpec, isPrimary: Bool) -> some View {
    let isRunning = ble.activeCommand == spec.command
    let isConfirmed = recentlyConfirmed == spec.command
    let isEnabled = ble.canSend(spec.command)

    return Button {
      if spec.command == .remoteStart {
        WKInterfaceDevice.current().play(.click)
        showingRemoteStartConfirm = true
      } else {
        trigger(spec.command)
      }
    } label: {
      VStack(spacing: isPrimary ? 5 : 3) {
        ZStack {
          if isRunning {
            ProgressView()
              .scaleEffect(isPrimary ? 0.9 : 0.75)
          } else if isConfirmed {
            Image(systemName: "checkmark.circle.fill")
              .font(isPrimary ? .title3.weight(.semibold) : .body.weight(.semibold))
              .foregroundStyle(.green)
          } else {
            Image(systemName: spec.systemImage)
              .font(isPrimary ? .title3.weight(.semibold) : .body.weight(.semibold))
              .foregroundStyle(isEnabled ? (isPrimary ? Color.white : spec.tint) : Color.secondary)
          }
        }
        .frame(height: isPrimary ? 24 : 18)

        Text(isConfirmed ? "Sent" : spec.title)
          .font(isPrimary ? .footnote.weight(.bold) : .caption2.weight(.semibold))
          .foregroundStyle(isEnabled || isRunning ? Color.primary : Color.secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      .frame(maxWidth: .infinity, minHeight: isPrimary ? 62 : 46)
      .padding(.horizontal, 4)
      .padding(.vertical, isPrimary ? 6 : 4)
      .background(
        isPrimary ? spec.tint.opacity(isEnabled || isRunning ? 0.82 : 0.25) : Self.cardFill,
        in: RoundedRectangle(cornerRadius: isPrimary ? 16 : 13, style: .continuous)
      )
      .overlay(
        RoundedRectangle(cornerRadius: isPrimary ? 16 : 13, style: .continuous)
          .strokeBorder(
            isConfirmed
              ? Color.green.opacity(0.8) : (isRunning ? spec.tint.opacity(0.8) : Color.clear),
            lineWidth: 1.5
          )
      )
      .opacity(isEnabled || isRunning ? 1.0 : 0.55)
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled)
    .accessibilityLabel(spec.title)
  }

  private var driveModeCard: some View {
    let isPowered = ble.status?.isFobPowered ?? false
    let targetCommand = PacificaCommand.fobPower(enabled: !isPowered)
    let isKilling = ble.activeCommand == .fobPower(enabled: false)
    let isEnabling = ble.activeCommand == .fobPower(enabled: true)
    let toggleEnabled =
      ble.canSend(targetCommand) && (isPowered ? !isKilling : !isEnabling && !isKilling)
    let canEmergencyKill = ble.canSend(.fobPower(enabled: false)) && !isKilling

    return VStack(spacing: 6) {
      Toggle(
        isOn: Binding(
          get: { isPowered },
          set: { enabled in trigger(.fobPower(enabled: enabled)) }
        )
      ) {
        VStack(alignment: .leading, spacing: 1) {
          Text("Drive Mode")
            .font(.footnote.weight(.semibold))
          Text(isPowered ? "Fob powered" : "Fob power off")
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
      }
      .disabled(!toggleEnabled)

      if isPowered || isEnabling || isKilling || ble.status == nil || ble.status?.isBusy == true
        || ble.status?.isLVDActive == true
      {
        Button(role: .destructive) {
          trigger(.fobPower(enabled: false))
        } label: {
          if isKilling {
            ProgressView()
          } else {
            Label("Cut Fob Power", systemImage: "power")
              .font(.caption2.weight(.semibold))
          }
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .disabled(!canEmergencyKill)
      }
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(Self.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private func feedbackFooter(_ feedback: CommandFeedback) -> some View {
    HStack(spacing: 4) {
      Image(systemName: "checkmark.circle.fill")
        .foregroundStyle(.green)
      Text(feedback.message)
        .lineLimit(1)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }

  // MARK: - Actions & Formatting

  private func trigger(_ command: PacificaCommand) {
    WKInterfaceDevice.current().play(.click)
    Task { @MainActor in
      do {
        _ = try await ble.send(command)
        WKInterfaceDevice.current().play(.success)
        recentlyConfirmed = command
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if recentlyConfirmed == command {
          recentlyConfirmed = nil
        }
      } catch {
        WKInterfaceDevice.current().play(.failure)
      }
    }
  }

  static func formatDuration(_ totalSeconds: Int) -> String {
    let clamped = max(0, totalSeconds)
    let minutes = clamped / 60
    let seconds = clamped % 60
    return String(format: "%d:%02d", minutes, seconds)
  }
}

private struct WatchButtonSpec: Identifiable {
  let command: PacificaCommand
  let title: String
  let systemImage: String
  let tint: Color

  var id: UInt8 { command.opcode.rawValue }
}
