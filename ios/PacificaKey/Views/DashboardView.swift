import SwiftUI

/// Primary companion dashboard for the Pacifica OBD-II BLE key module.
struct DashboardView: View {
  var ble: BLEKeyManager
  @Bindable var settings: AppSettings

  @State private var showingSettings = false
  @State private var showingRemoteStartConfirm = false
  @State private var recentlyConfirmed: PacificaCommand?
  @State private var tapHapticCount = 0
  @State private var successHapticCount = 0
  @State private var errorHapticCount = 0

  private let gridColumns = [
    GridItem(.flexible(), spacing: 12),
    GridItem(.flexible(), spacing: 12),
  ]

  private var keyButtons: [KeyButtonSpec] {
    [
      KeyButtonSpec(
        command: .unlock,
        title: "Unlock",
        subtitle: "1× · Starts Drive",
        systemImage: "lock.open.fill",
        tint: .accentColor
      ),
      KeyButtonSpec(
        command: .lock,
        title: "Lock",
        subtitle: "1× · Cuts Fob",
        systemImage: "lock.fill",
        tint: .indigo
      ),
      KeyButtonSpec(
        command: .leftSlide,
        title: "Left Slide",
        subtitle: "2× · Driver",
        systemImage: "door.sliding.left.hand.open",
        tint: .teal
      ),
      KeyButtonSpec(
        command: .rightSlide,
        title: "Right Slide",
        subtitle: "2× · Passenger",
        systemImage: "door.sliding.right.hand.open",
        tint: .teal
      ),
      KeyButtonSpec(
        command: .liftgate,
        title: "Liftgate",
        subtitle: "2× · Rear",
        systemImage: "car.rear.fill",
        tint: .cyan
      ),
      KeyButtonSpec(
        command: .remoteStart,
        title: "Remote Start",
        subtitle: "2× · Engine",
        systemImage: "arrow.clockwise.circle.fill",
        tint: .orange
      ),
    ]
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 16) {
          if !ble.hasPSK {
            onboardingBanner
          }

          statusHeaderCard

          if ble.status?.isLVDActive == true {
            lvdWarningBanner
          }

          if let error = ble.lastErrorMessage {
            errorBanner(error)
          }

          commandGrid

          driveModeCard

          proximityQuickCard

          if let feedback = ble.lastFeedback, feedback.succeeded {
            feedbackFooter(feedback)
          }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
      }
      .background(Color(.systemGroupedBackground))
      .navigationTitle("PacificaKey")
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button {
            ble.reconnect()
          } label: {
            Image(systemName: "arrow.clockwise")
          }
          .accessibilityLabel("Reconnect Bluetooth")
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            showingSettings = true
          } label: {
            Image(systemName: "gearshape.fill")
          }
          .accessibilityLabel("Settings")
        }
      }
      .sheet(isPresented: $showingSettings) {
        SettingsView(ble: ble, settings: settings)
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
      .sensoryFeedback(.impact(weight: .medium), trigger: tapHapticCount)
      .sensoryFeedback(.success, trigger: successHapticCount)
      .sensoryFeedback(.error, trigger: errorHapticCount)
    }
  }

  // MARK: - Banners

  private var onboardingBanner: some View {
    Button {
      showingSettings = true
    } label: {
      HStack(spacing: 12) {
        Image(systemName: "key.fill")
          .font(.title3)
          .foregroundStyle(.white)
          .frame(width: 40, height: 40)
          .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        VStack(alignment: .leading, spacing: 2) {
          Text("Add Pairing Key to Begin")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
          Text("Paste your 32-byte hex PSK or scan a QR code.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }

        Spacer()
        Image(systemName: "chevron.right")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
      }
      .padding(14)
      .background(
        Color(.secondarySystemGroupedBackground),
        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
  }

  private var lvdWarningBanner: some View {
    let clearVolts =
      Double(
        Int(settings.lvdMillivoltsUInt16) + Int(PacificaProtocol.lvdHysteresisMillivolts)
      ) / 1000.0
    return HStack(alignment: .top, spacing: 10) {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(.red)
      VStack(alignment: .leading, spacing: 2) {
        Text("12V Low-Voltage Lockout Active")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.red)
        Text(
          String(
            format: "Fob power is forced off to protect the battery. Clears above %.1f V.",
            clearVolts
          )
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(12)
    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private func errorBanner(_ message: String) -> some View {
    HStack(spacing: 10) {
      Image(systemName: "xmark.circle.fill")
        .foregroundStyle(.red)
      Text(message)
        .font(.footnote)
        .foregroundStyle(.primary)
      Spacer(minLength: 0)
      Button {
        ble.clearError()
      } label: {
        Image(systemName: "xmark")
          .font(.caption.weight(.bold))
          .foregroundStyle(.secondary)
      }
      .accessibilityLabel("Dismiss error")
    }
    .padding(12)
    .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  // MARK: - Status Header

  private var statusHeaderCard: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .center, spacing: 12) {
        Image(systemName: "car.side.fill")
          .font(.system(size: 28, weight: .medium))
          .foregroundStyle(ble.connectionState.isReady ? Color.accentColor : Color.secondary)
          .frame(width: 50, height: 42)
          .background(
            (ble.connectionState.isReady ? Color.accentColor : Color.secondary).opacity(0.12),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
          )

        VStack(alignment: .leading, spacing: 3) {
          Text(ble.peripheralName ?? "2017 Pacifica")
            .font(.headline)
          HStack(spacing: 6) {
            Circle()
              .fill(connectionDotColor)
              .frame(width: 8, height: 8)
            Text(ble.connectionState.label)
              .font(.subheadline)
              .foregroundStyle(.secondary)
            if ble.status?.isBusy == true {
              Text("· Pulsing")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.accentColor)
            }
          }
        }

        Spacer()

        batteryPill
      }

      Divider()

      HStack(spacing: 12) {
        fobStatusSummary
        Spacer()
        rssiPill
      }
    }
    .padding(16)
    .background(
      Color(.secondarySystemGroupedBackground),
      in: RoundedRectangle(cornerRadius: 20, style: .continuous)
    )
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
      text = isLVD ? String(format: "%.1f V · LVD", volts) : String(format: "%.1f V", volts)
    } else {
      text = isLVD ? "LVD" : "--.- V"
    }

    return HStack(spacing: 5) {
      Image(systemName: icon)
        .font(.caption.weight(.bold))
      Text(text)
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
    }
    .foregroundStyle(tint)
    .padding(.horizontal, 10)
    .padding(.vertical, 6)
    .background(tint.opacity(0.14), in: Capsule())
    .accessibilityLabel("12 volt battery \(text)")
  }

  @ViewBuilder
  private var fobStatusSummary: some View {
    if let status = ble.status, status.isFobPowered {
      TimelineView(.periodic(from: .now, by: 1.0)) { context in
        let remaining = ble.estimatedFobRemainingSeconds(at: context.date)
        HStack(spacing: 6) {
          Image(systemName: "power")
            .font(.caption.weight(.bold))
            .foregroundStyle(.green)
          Text(status.isDriveActive ? "Drive Mode" : "Fob Powered")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.primary)
          Text(Self.formatDuration(remaining))
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
      }
    } else {
      HStack(spacing: 6) {
        Image(systemName: "power")
          .font(.caption.weight(.bold))
          .foregroundStyle(.secondary)
        Text("Fob Power Off")
          .font(.caption.weight(.medium))
          .foregroundStyle(.secondary)
      }
    }
  }

  private var rssiPill: some View {
    let displayed = ble.liveRSSI ?? ble.status?.lastRSSIDbm
    let bars = Self.signalBars(for: displayed)
    return HStack(spacing: 5) {
      Image(systemName: "antenna.radiowaves.left.and.right")
        .font(.caption.weight(.semibold))
        .foregroundStyle(bars >= 3 ? Color.green : (bars == 2 ? Color.orange : Color.secondary))
      if let rssi = displayed {
        Text("\(rssi) dBm")
          .font(.caption.weight(.medium))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      } else {
        Text("-- dBm")
          .font(.caption.weight(.medium))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
    }
    .accessibilityLabel(
      displayed.map { "Signal strength \($0) dBm" } ?? "Signal strength unavailable")
  }

  // MARK: - 6-Button Minivan Grid

  private var commandGrid: some View {
    LazyVGrid(columns: gridColumns, spacing: 12) {
      ForEach(keyButtons) { spec in
        let isRunning = ble.activeCommand == spec.command
        let isConfirmed = recentlyConfirmed == spec.command
        let isEnabled = canSend(spec.command)

        Button {
          if spec.command == .remoteStart && settings.confirmRemoteStart {
            tapHapticCount += 1
            showingRemoteStartConfirm = true
          } else {
            trigger(spec.command)
          }
        } label: {
          VStack(alignment: .leading, spacing: 10) {
            HStack {
              ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                  .fill(spec.tint.opacity(isEnabled ? 0.16 : 0.08))
                  .frame(width: 44, height: 44)
                if isRunning {
                  ProgressView()
                    .tint(spec.tint)
                } else if isConfirmed {
                  Image(systemName: "checkmark.circle.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.green)
                } else {
                  Image(systemName: spec.systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isEnabled ? spec.tint : .secondary)
                }
              }
              Spacer()
            }

            VStack(alignment: .leading, spacing: 2) {
              Text(spec.title)
                .font(.headline)
                .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
              Text(isRunning ? "Sending..." : (isConfirmed ? "Sent" : spec.subtitle))
                .font(.caption)
                .foregroundStyle(isConfirmed ? Color.green : Color.secondary)
            }
          }
          .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
          .padding(14)
          .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
              .strokeBorder(
                isConfirmed
                  ? Color.green.opacity(0.6) : (isRunning ? spec.tint.opacity(0.6) : Color.clear),
                lineWidth: 1.5
              )
          )
          .opacity(isEnabled || isRunning ? 1.0 : 0.55)
        }
        .buttonStyle(TactileKeyButtonStyle())
        .disabled(!isEnabled)
      }
    }
  }

  // MARK: - Drive Mode & Proximity Cards

  private var driveModeCard: some View {
    let isPowered = ble.status?.isFobPowered ?? false
    let targetCommand = PacificaCommand.fobPower(enabled: !isPowered)
    let isBusyToggling =
      ble.activeCommand == .fobPower(enabled: true)
      || ble.activeCommand == .fobPower(enabled: false)
    let toggleEnabled = canSend(targetCommand) && !isBusyToggling

    return HStack(spacing: 12) {
      Image(systemName: "power")
        .font(.headline)
        .foregroundStyle(isPowered ? Color.green : Color.secondary)
        .frame(width: 38, height: 38)
        .background(
          (isPowered ? Color.green : Color.secondary).opacity(0.14),
          in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )

      VStack(alignment: .leading, spacing: 2) {
        Text("Drive Mode (Fob Power)")
          .font(.subheadline.weight(.semibold))
        Text(
          isPowered
            ? "Donor fob powered for push-button start. Tap off to cut immediately."
            : "Keeps donor fob on for \(settings.driveTimeoutMinutes) min with keepalive."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }

      Spacer(minLength: 8)

      if isBusyToggling {
        ProgressView()
      } else {
        Toggle(
          "Drive Mode",
          isOn: Binding(
            get: { isPowered },
            set: { enabled in trigger(.fobPower(enabled: enabled)) }
          )
        )
        .labelsHidden()
        .disabled(!toggleEnabled)
      }
    }
    .padding(14)
    .background(
      Color(.secondarySystemGroupedBackground),
      in: RoundedRectangle(cornerRadius: 16, style: .continuous)
    )
  }

  private var proximityQuickCard: some View {
    HStack(spacing: 12) {
      Image(systemName: "figure.walk")
        .font(.headline)
        .foregroundStyle(settings.proximityEnabled ? Color.accentColor : .secondary)
        .frame(width: 38, height: 38)
        .background(
          (settings.proximityEnabled ? Color.accentColor : Color.secondary).opacity(0.14),
          in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )

      VStack(alignment: .leading, spacing: 2) {
        Text("Hands-Free Proximity")
          .font(.subheadline.weight(.semibold))
        Text(proximitySubtitle)
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 8)

      Toggle("Hands-Free Proximity", isOn: $settings.proximityEnabled)
        .labelsHidden()
    }
    .padding(14)
    .background(
      Color(.secondarySystemGroupedBackground),
      in: RoundedRectangle(cornerRadius: 16, style: .continuous)
    )
  }

  private var proximitySubtitle: String {
    guard settings.proximityEnabled else {
      return
        "Off · Unlock > \(Int(settings.unlockThresholdDbm)) / Lock < \(Int(settings.lockThresholdDbm)) dBm"
    }
    if let pending = ble.proximityPending {
      return pending.action == .unlock
        ? "Approaching · confirming unlock..." : "Walking away · confirming lock..."
    }
    if let smoothed = ble.smoothedRSSI {
      return String(
        format: "Zone: %@ · %.0f dBm smoothed",
        ble.proximityZone.rawValue.capitalized,
        smoothed
      )
    }
    return
      "Active · Unlock > \(Int(settings.unlockThresholdDbm)) / Lock < \(Int(settings.lockThresholdDbm)) dBm"
  }

  private func feedbackFooter(_ feedback: CommandFeedback) -> some View {
    HStack(spacing: 6) {
      Image(systemName: "checkmark.circle.fill")
        .foregroundStyle(.green)
      Text(feedback.message)
      Text("·")
      Text(feedback.timestamp, style: .time)
    }
    .font(.caption)
    .foregroundStyle(.secondary)
    .padding(.top, 2)
  }

  // MARK: - Actions & Formatting

  private func canSend(_ command: PacificaCommand) -> Bool {
    guard ble.connectionState.isReady, ble.hasPSK else { return false }
    if command == .fobPower(enabled: false) {
      // Safe emergency kill is always honored, even while busy or in LVD lockout.
      return true
    }
    if ble.status?.isLVDActive == true, command.isBlockedByLVD {
      return false
    }
    if ble.status?.isBusy == true || ble.activeCommand != nil {
      return false
    }
    return true
  }

  private func trigger(_ command: PacificaCommand) {
    tapHapticCount += 1
    Task { @MainActor in
      do {
        _ = try await ble.send(command)
        successHapticCount += 1
        recentlyConfirmed = command
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if recentlyConfirmed == command {
          recentlyConfirmed = nil
        }
      } catch {
        errorHapticCount += 1
      }
    }
  }

  static func formatDuration(_ totalSeconds: Int) -> String {
    let clamped = max(0, totalSeconds)
    let minutes = clamped / 60
    let seconds = clamped % 60
    return String(format: "%d:%02d", minutes, seconds)
  }

  static func signalBars(for rssi: Int?) -> Int {
    guard let rssi else { return 0 }
    if rssi >= -60 { return 4 }
    if rssi >= -70 { return 3 }
    if rssi >= -82 { return 2 }
    return 1
  }
}

private struct KeyButtonSpec: Identifiable {
  let command: PacificaCommand
  let title: String
  let subtitle: String
  let systemImage: String
  let tint: Color

  var id: UInt8 { command.opcode.rawValue }
}

private struct TactileKeyButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
      .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
  }
}
