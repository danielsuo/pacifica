import SwiftUI

@main
struct PacificaKeyWatchApp: App {
  @Environment(\.scenePhase) private var scenePhase
  @State private var ble = BLEKeyManager.shared
  @State private var settings = AppSettings.shared
  @State private var watchSync = WatchKeySync.shared

  init() {
    WatchKeySync.shared.onPSKChanged = {
      BLEKeyManager.shared.reloadPSK()
    }
    WatchKeySync.shared.start()
    BLEKeyManager.shared.start()
  }

  var body: some Scene {
    WindowGroup {
      WatchDashboardView(ble: ble, settings: settings, watchSync: watchSync)
    }
    .onChange(of: scenePhase) { _, newPhase in
      let isActive = newPhase == .active
      if isActive {
        watchSync.refreshFromReceivedContext()
      }
      ble.setForeground(isActive)
    }
  }
}
