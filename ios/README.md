# PacificaKey iOS Companion App

Native SwiftUI (iOS 17+) companion app for the Pacifica OBD-II BLE key module, implementing [`protocol/PROTOCOL.md`](../protocol/PROTOCOL.md) (v1).

## Features

- **Authenticated BLE protocol (`PacificaKey/Protocol/`):** Byte-exact v1 GATT framing with Apple `CryptoKit` `HMAC<SHA256>` (16-byte truncated tag), 16-byte `Status` and 12-byte `Challenge` little-endian decoders, all 9 opcodes (`0x01`–`0x09`), and all `last_status` codes (`0x00`–`0x0A`).
- **Keychain PSK storage:** 32-byte pre-shared key stored with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` (never synced to iCloud). Provision via raw 64-character hex paste or QR scan (`pacificakey://psk?v=1&key=<64-hex>`).
- **Background CoreBluetooth (`PacificaKey/BLE/`):** `bluetooth-central` state restoration, auto-scan/reconnect, serialized challenge-response command queue with timeout and single retry on `ERR_BAD_MAC` / `ERR_REPLAY`, live RSSI polling, and 90 s `PING` keepalives while Drive Mode is active.
- **Hands-free proximity (`PacificaKey/Proximity/`):** Pure `ProximityEngine` combining a 5-sample sliding-window median and EMA filter with separate unlock/lock hysteresis thresholds (default `> -68 dBm` / `< -84 dBm`), dwell timers (`3 s` / `10 s`), cooldown (`30 s`), and a master toggle (off by default).
- **Dashboard & App Intents (`PacificaKey/Views/`, `PacificaKey/Intents/`):** Live connection status, 12 V battery pill with amber/red LVD warning, Drive Mode countdown timer and toggle (with `FOB_POWER(0)` emergency kill always enabled), tactile 6-button minivan grid with haptics and Remote Start confirmation, plus 6 Siri / Shortcuts / Action Button intents.

## Local Build & Test

The Xcode project is generated from [`project.yml`](project.yml) with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (not checked in):

```bash
brew install xcodegen
xcodegen generate --spec ios/project.yml
xcodebuild test \
  -project ios/PacificaKey.xcodeproj \
  -scheme PacificaKey \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO
```

`PacificaKeyTests` bundles [`../protocol/test_vectors.json`](../protocol/test_vectors.json) directly so firmware and iOS always verify the exact same golden vectors.

For automated TestFlight signing and upload, see [`docs/TESTFLIGHT_SETUP.md`](../docs/TESTFLIGHT_SETUP.md).
