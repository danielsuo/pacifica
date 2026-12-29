import SwiftUI

@main
struct PacificaKeyApp: App {
  @Environment(\.scenePhase) private var scenePhase
  @State private var ble = BLEKeyManager.shared
  @State private var settings = AppSettings.shared

  init() {
    BLEKeyManager.shared.start()
    WatchKeySync.shared.start()
  }

  var body: some Scene {
    WindowGroup {
      DashboardView(ble: ble, settings: settings)
    }
    .onChange(of: scenePhase) { _, newPhase in
      ble.setForeground(newPhase == .active)
    }
  }
}
