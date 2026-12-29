# PacificaKey iOS & watchOS Companion Apps

Native SwiftUI **iOS 17+** (`PacificaKey`) and embedded **watchOS 10+** (`PacificaKeyWatch`) companion apps for the Pacifica OBD-II BLE key module, implementing [`protocol/PROTOCOL.md`](../protocol/PROTOCOL.md) (v1).

## Features

- **Authenticated BLE protocol (`PacificaKey/Protocol/`):** Byte-exact v1 GATT framing with Apple `CryptoKit` `HMAC<SHA256>` (16-byte truncated tag), 16-byte `Status` and 12-byte `Challenge` little-endian decoders, all 9 opcodes (`0x01`–`0x09`), and all `last_status` codes (`0x00`–`0x0A`), shared directly between iOS and watchOS.
- **Keychain PSK storage & Watch sync (`KeychainPSKStore.swift`, `WatchKeySync.swift`):** 32-byte pre-shared key stored in each device's local Keychain with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` and `kSecAttrSynchronizable = false` (never synced to iCloud). Provision on iPhone via raw 64-character hex paste or QR scan (`pacificakey://psk?v=1&key=<64-hex>`); `WatchKeySync` automatically pushes saves and deletions to a paired Apple Watch over Apple's encrypted `WatchConnectivity` transport (`updateApplicationContext` + `transferUserInfo`, with a manual **Sync Key to Watch** button in iOS Settings and a **Refresh** button on the Watch).
- **CoreBluetooth (`PacificaKey/BLE/`):** Shared `BLEKeyManager` with auto-scan/reconnect, serialized challenge-response command queue with timeout and single retry on `ERR_BAD_MAC` / `ERR_REPLAY`, live RSSI polling, and 90 s `PING` keepalives while Drive Mode is active (plus iOS-only `bluetooth-central` state restoration).
- **Hands-free proximity (`PacificaKey/Proximity/`):** Pure `ProximityEngine` combining a 5-sample sliding-window median and EMA filter with separate unlock/lock hysteresis thresholds (default `> -68 dBm` / `< -84 dBm`), dwell timers (`3 s` / `10 s`), cooldown (`30 s`), and a master toggle on iOS (off by default).
- **iOS Dashboard (`PacificaKey/Views/`):** Live connection status, 12 V battery pill with amber/red LVD warning, Drive Mode countdown timer and toggle (with `FOB_POWER(0)` emergency kill always enabled), and tactile 6-button minivan grid with haptics and Remote Start confirmation.
- **watchOS 10+ Companion (`PacificaKeyWatch/`):** Embedded standalone-BLE watch app (`com.danielsuo.pacificakey.watchkitapp`) that connects directly to `PacificaKey` over CoreBluetooth once the PSK is synced — even when your iPhone is off or out of range. Includes a compact status strip (BLE dot, 12 V battery/LVD pill, Drive Mode countdown), large **Unlock** & **Lock** buttons, compact **Left Slide**, **Right Slide**, **Liftgate**, and **Remote Start** (with confirmation dialog), Drive Mode toggle with always-available `FOB_POWER(0)` **Cut Fob Power** kill, `WKInterfaceDevice` haptics, and a no-key onboarding prompt with **Refresh**. *(The `pacifica-xiao` firmware supports `conn_count: 4` simultaneous BLE connections with independent per-connection challenge nonces, so up to four centrals — e.g., 2 iPhones and 2 Apple Watches — can stay connected at the same time.)*
- **Shared Siri / Shortcuts / Action Button `AppIntents` (`PacificaKey/Intents/`):** Compiled into **both** `PacificaKey` and `PacificaKeyWatch` so all 6 intents work from iPhone and directly from the wrist: **Unlock Pacifica**, **Lock Pacifica**, **Open Left Sliding Door**, **Open Right Sliding Door**, **Open Liftgate**, and **Remote Start Pacifica** (e.g., *"Hey Siri, unlock Pacifica with PacificaKey"*).

## Local Build & Test

The Xcode project is generated from [`project.yml`](project.yml) with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (not checked in):

```bash
brew install xcodegen
xcodegen generate --spec ios/project.yml

# Run iOS unit tests (32 XCTests)
xcodebuild test \
  -project ios/PacificaKey.xcodeproj \
  -scheme PacificaKey \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO

# Build the watchOS companion app (pick any available device from `xcrun simctl list devices available`)
xcodebuild build \
  -project ios/PacificaKey.xcodeproj \
  -scheme PacificaKeyWatch \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO
```

`PacificaKeyTests` bundles [`../protocol/test_vectors.json`](../protocol/test_vectors.json) directly so firmware and iOS always verify the exact same golden vectors, and covers `ProximityEngine` and `WatchKeySync` payload validation/ordering.

For automated TestFlight signing and upload (8 GitHub Actions secrets, including `WATCH_PROVISIONING_PROFILE_BASE64`), see [`docs/TESTFLIGHT_SETUP.md`](../docs/TESTFLIGHT_SETUP.md).
