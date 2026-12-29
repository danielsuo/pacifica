import SwiftUI
import UIKit

/// Onboarding and configuration sheet for PSK provisioning, hands-free RSSI proximity tuning,
/// vehicle firmware config (`SET_CONFIG`), and diagnostics.
struct SettingsView: View {
  var ble: BLEKeyManager
  @Bindable var settings: AppSettings
  var watchSync: WatchKeySync = .shared

  @Environment(\.dismiss) private var dismiss
  @State private var hexInput = ""
  @State private var revealKeyInput = false
  @State private var showingQRScanner = false
  @State private var showingDeleteKeyConfirm = false
  @State private var keyStatusMessage: String?
  @State private var keyStatusIsError = false
  @State private var configStatusMessage: String?
  @State private var configStatusIsError = false
  @State private var isPushingConfig = false

  var body: some View {
    NavigationStack {
      Form {
        pairingKeySection
        if watchSync.isSupported {
          appleWatchSection
        }
        proximitySection
        vehicleConfigSection
        safetySection
        diagnosticsSection
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
      .sheet(isPresented: $showingQRScanner) {
        QRScannerView { scanned in
          saveKey(scanned)
        }
      }
      .confirmationDialog(
        "Remove Pairing Key?",
        isPresented: $showingDeleteKeyConfirm,
        titleVisibility: .visible
      ) {
        Button("Remove from Keychain", role: .destructive) {
          deleteKey()
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("You will need to paste or scan the 32-byte PSK again before sending commands.")
      }
    }
  }

  // MARK: - Pairing Key

  private var pairingKeySection: some View {
    Section {
      if ble.hasPSK {
        LabeledContent("Status") {
          Label("Stored in Keychain", systemImage: "checkmark.circle.fill")
            .foregroundStyle(.green)
            .font(.subheadline)
        }
        if let fingerprint = ble.pskFingerprint {
          LabeledContent("SHA-256 Fingerprint") {
            Text(fingerprint)
              .font(.footnote.monospaced())
              .foregroundStyle(.secondary)
          }
        }
      } else {
        Label("No pairing key stored", systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(.orange)
          .font(.subheadline)
      }

      HStack {
        Group {
          if revealKeyInput {
            TextField("64-char hex PSK or pacificakey:// URI", text: $hexInput)
          } else {
            SecureField("64-char hex PSK or pacificakey:// URI", text: $hexInput)
          }
        }
        .font(.footnote.monospaced())
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()

        Button {
          revealKeyInput.toggle()
        } label: {
          Image(systemName: revealKeyInput ? "eye.slash" : "eye")
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(revealKeyInput ? "Hide key input" : "Show key input")
      }

      HStack(spacing: 12) {
        Button {
          if let pasted = UIPasteboard.general.string {
            hexInput = pasted
            keyStatusMessage = nil
          } else {
            keyStatusMessage = "Clipboard does not contain text."
            keyStatusIsError = true
          }
        } label: {
          Label("Paste", systemImage: "doc.on.clipboard")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)

        Button {
          showingQRScanner = true
        } label: {
          Label("Scan QR", systemImage: "qrcode.viewfinder")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
      }

      Button(ble.hasPSK ? "Replace Pairing Key" : "Save Pairing Key") {
        saveKey(hexInput)
      }
      .disabled(hexInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

      if let message = keyStatusMessage {
        Text(message)
          .font(.caption)
          .foregroundStyle(keyStatusIsError ? Color.red : Color.green)
      }

      if ble.hasPSK {
        Button(role: .destructive) {
          showingDeleteKeyConfirm = true
        } label: {
          Label("Remove Pairing Key", systemImage: "trash")
        }
      }
    } header: {
      Text("Pairing Key (32-Byte PSK)")
    } footer: {
      Text(
        "Stored locally in the iOS Keychain (this device only, never synced to iCloud) and copied directly to a paired Apple Watch running PacificaKey. Accepts raw 64-character hex or pacificakey://psk?v=1&key=<hex>."
      )
    }
  }

  // MARK: - Apple Watch

  private var appleWatchSection: some View {
    Section {
      LabeledContent("Watch Status", value: watchSync.companionStatusLabel)

      Button {
        watchSync.syncCurrentKey(userInitiated: true)
      } label: {
        Label("Sync Key to Watch", systemImage: "applewatch.radiowaves.left.and.right")
      }
      .disabled(!ble.hasPSK || !watchSync.canSyncToWatch)

      if let message = watchSync.statusMessage {
        Text(message)
          .font(.caption)
          .foregroundStyle(watchSync.statusIsError ? Color.red : Color.secondary)
      }
    } header: {
      Text("Apple Watch")
    } footer: {
      Text(
        "Saving or removing the pairing key syncs automatically over WatchConnectivity so your Apple Watch can connect directly over BLE and run Siri shortcuts without your iPhone nearby."
      )
    }
  }

  // MARK: - Proximity

  private var proximitySection: some View {
    Section {
      Toggle("Enable Hands-Free Mode", isOn: $settings.proximityEnabled)

      VStack(alignment: .leading, spacing: 4) {
        LabeledContent("Walk-Up Unlock") {
          Text("> \(Int(settings.unlockThresholdDbm)) dBm").monospacedDigit()
        }
        Slider(
          value: $settings.unlockThresholdDbm,
          in: AppSettings.unlockThresholdRange,
          step: 1
        )
      }

      VStack(alignment: .leading, spacing: 4) {
        LabeledContent("Walk-Away Lock") {
          Text("< \(Int(settings.lockThresholdDbm)) dBm").monospacedDigit()
        }
        Slider(
          value: $settings.lockThresholdDbm,
          in: AppSettings.lockThresholdRange,
          step: 1
        )
      }

      Stepper(
        value: $settings.unlockDwellSeconds,
        in: AppSettings.unlockDwellRange,
        step: 1
      ) {
        LabeledContent("Unlock Dwell") {
          Text("\(Int(settings.unlockDwellSeconds)) s").monospacedDigit()
        }
      }

      Stepper(
        value: $settings.lockDwellSeconds,
        in: AppSettings.lockDwellRange,
        step: 1
      ) {
        LabeledContent("Lock Dwell") {
          Text("\(Int(settings.lockDwellSeconds)) s").monospacedDigit()
        }
      }

      Stepper(
        value: $settings.cooldownSeconds,
        in: AppSettings.cooldownRange,
        step: 5
      ) {
        LabeledContent("Cooldown") {
          Text("\(Int(settings.cooldownSeconds)) s").monospacedDigit()
        }
      }
    } header: {
      Text("Walk-Up / Walk-Away Proximity")
    } footer: {
      Text(
        "RSSI is smoothed with a 5-sample median and EMA filter. At least \(Int(ProximityConfig.minimumHysteresisDbm)) dB of hysteresis is kept between unlock and lock thresholds."
      )
    }
  }

  // MARK: - Vehicle Config (SET_CONFIG)

  private var vehicleConfigSection: some View {
    let lvdVolts = Double(settings.lvdMillivolts) / 1000.0
    let clearVolts =
      Double(
        settings.lvdMillivolts + Int(PacificaProtocol.lvdHysteresisMillivolts)
      ) / 1000.0

    return Section {
      Stepper(
        value: $settings.driveTimeoutMinutes,
        in: AppSettings.driveTimeoutMinutesRange,
        step: 1
      ) {
        LabeledContent("Drive Mode Timeout") {
          Text("\(settings.driveTimeoutMinutes) min").monospacedDigit()
        }
      }

      VStack(alignment: .leading, spacing: 4) {
        LabeledContent("12V LVD Cutoff") {
          Text(String(format: "%.1f V (%d mV)", lvdVolts, settings.lvdMillivolts))
            .monospacedDigit()
        }
        Slider(
          value: Binding(
            get: { Double(settings.lvdMillivolts) },
            set: { settings.lvdMillivolts = Int(($0 / 100.0).rounded()) * 100 }
          ),
          in: Double(
            AppSettings.lvdMillivoltsRange.lowerBound)...Double(
              AppSettings.lvdMillivoltsRange.upperBound
            ),
          step: 100
        )
      }

      Button {
        pushConfig()
      } label: {
        HStack {
          Text("Apply to PacificaKey")
          Spacer()
          if isPushingConfig {
            ProgressView()
          }
        }
      }
      .disabled(!ble.connectionState.isReady || !ble.hasPSK || isPushingConfig)

      if let message = configStatusMessage {
        Text(message)
          .font(.caption)
          .foregroundStyle(configStatusIsError ? Color.red : Color.green)
      }
    } header: {
      Text("Vehicle Module Configuration")
    } footer: {
      Text(
        String(
          format:
            "Sends SET_CONFIG (0x08) to the module. LVD triggers below %.1f V for 3 consecutive samples and clears above %.1f V.",
          lvdVolts,
          clearVolts
        )
      )
    }
  }

  // MARK: - Safety

  private var safetySection: some View {
    Section("Safety") {
      Toggle("Confirm Before Remote Start", isOn: $settings.confirmRemoteStart)
    }
  }

  // MARK: - Diagnostics

  private var diagnosticsSection: some View {
    Section("Module Diagnostics") {
      LabeledContent("Connection", value: ble.connectionState.label)
      if let status = ble.status {
        LabeledContent("Firmware", value: "v\(status.firmwareVersionString)")
        LabeledContent("Battery (Raw)") {
          Text(status.vbatMillivolts == 0 ? "Pending sample" : "\(status.vbatMillivolts) mV")
            .monospacedDigit()
        }
        LabeledContent("Peripheral RSSI") {
          Text(status.lastRSSIDbm.map { "\($0) dBm" } ?? "Unavailable")
            .monospacedDigit()
        }
        LabeledContent("Last Status", value: status.lastStatus.message)
        LabeledContent("Uptime") {
          Text(Self.formatUptime(status.uptimeSeconds)).monospacedDigit()
        }
      }

      Button("Send Ping (Keepalive)") {
        Task { @MainActor in
          _ = try? await ble.send(.ping)
        }
      }
      .disabled(!ble.connectionState.isReady || !ble.hasPSK)

      Button("Forget Saved Module & Rescan", role: .destructive) {
        ble.forgetSavedPeripheral()
      }
    }
  }

  // MARK: - Helpers

  private func saveKey(_ rawInput: String) {
    do {
      try ble.savePSK(fromRawInput: rawInput)
      hexInput = ""
      revealKeyInput = false
      keyStatusMessage = "Pairing key saved to Keychain."
      keyStatusIsError = false
      watchSync.syncCurrentKey(userInitiated: false)
    } catch {
      keyStatusMessage = error.localizedDescription
      keyStatusIsError = true
    }
  }

  private func deleteKey() {
    do {
      try ble.deletePSK()
      keyStatusMessage = "Pairing key removed."
      keyStatusIsError = false
      watchSync.syncCurrentKey(userInitiated: false)
    } catch {
      keyStatusMessage = error.localizedDescription
      keyStatusIsError = true
    }
  }

  private func pushConfig() {
    isPushingConfig = true
    configStatusMessage = nil
    Task { @MainActor in
      defer { isPushingConfig = false }
      do {
        _ = try await ble.pushVehicleConfig()
        configStatusMessage = "Configuration applied to PacificaKey."
        configStatusIsError = false
      } catch {
        configStatusMessage = error.localizedDescription
        configStatusIsError = true
      }
    }
  }

  private static func formatUptime(_ seconds: UInt32) -> String {
    let days = seconds / 86_400
    let hours = (seconds % 86_400) / 3_600
    let minutes = (seconds % 3_600) / 60
    if days > 0 {
      return "\(days)d \(hours)h \(minutes)m"
    }
    if hours > 0 {
      return "\(hours)h \(minutes)m"
    }
    return "\(minutes)m \(seconds % 60)s"
  }
}
