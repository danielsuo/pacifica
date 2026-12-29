# TestFlight CI Setup (5-Minute Guide)

The iOS & watchOS workflow ([`.github/workflows/ios-testflight.yml`](../.github/workflows/ios-testflight.yml)) runs two jobs on `macos-15` (selecting the newest stable Xcode 26+ for the iOS 26 / watchOS 26 SDKs):

1. **`build-and-test`** — runs on every push to `main`, `v*` tag, PR, and manual dispatch. Installs `xcodegen`, generates `ios/PacificaKey.xcodeproj`, validates both iOS and watchOS plists, privacy manifests, and opaque `1024×1024` `AppIcon`s, verifies `Embed Watch Content` and per-target Release provisioning-profile settings, runs `xcodebuild test` on the `iPhone 16` simulator, and builds `PacificaKeyWatch` on an auto-detected `Apple Watch` simulator. **Requires zero Apple Developer secrets.**
2. **`testflight`** — runs after `build-and-test` on `workflow_dispatch`, `v*` tags, and pushes to `main`. If `APP_STORE_CONNECT_API_KEY_ID` is unset, it exits cleanly with a skip notice. Once all 8 secrets below are configured, it imports your `.p12` into a temporary keychain, installs both your iOS and watchOS `.mobileprovision` profiles, sets `CFBundleVersion` to `github.run_number` on both targets, archives `PacificaKey` with the embedded `PacificaKeyWatch` companion app into a single bundle, uploads directly to TestFlight via `xcodebuild -exportArchive`, and deletes the temporary keychain and signing files in `if: always()`.

> **Prerequisites:** An active [Apple Developer Program](https://developer.apple.com/programs/) membership ($99/yr) and a Mac (for exporting the `.p12` certificate once).

---

## 1. Register the App IDs & App Store Connect Record (~1 min)

1. Open **Apple Developer → Certificates, Identifiers & Profiles → Identifiers → `+`**.
2. Choose **App IDs → App** and register the **iOS** app:
   - **Description:** `PacificaKey`
   - **Bundle ID (Explicit):** `com.danielsuo.pacificakey`
   - No extra paid/special capabilities are required (CoreBluetooth, `bluetooth-central` background mode, Keychain, Camera, WatchConnectivity, and App Intents work with the standard App ID).
3. Click **`+` → App IDs → App** again and register the **watchOS companion** app:
   - **Description:** `PacificaKey Watch`
   - **Bundle ID (Explicit):** `com.danielsuo.pacificakey.watchkitapp`
   - No extra capabilities are required (CoreBluetooth, Keychain, WatchConnectivity, and Siri App Intents work with the standard App ID).
4. Note your 10-character **Team ID** shown at the top right (e.g. `ABCDE12345`) → `APPLE_TEAM_ID`.
5. Open **App Store Connect → Apps → `+` → New App** (one record covers both the iOS app and its embedded watchOS companion):
   - **Platform:** iOS
   - **Name:** `PacificaKey` (or any unique display name in your account)
   - **Primary Language:** English (U.S.)
   - **Bundle ID:** `com.danielsuo.pacificakey`
   - **SKU:** `pacificakey-ios`

---

## 2. Create an App Store Connect API Key (~1 min)

1. Open **App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → `+`**.
2. Set **Name** to `PacificaKey GitHub Actions` and **Access** to **App Manager** (or **Developer** with upload access).
3. Copy:
   - **Key ID** → `APP_STORE_CONNECT_API_KEY_ID`
   - **Issuer ID** (UUID at the top of the page) → `APP_STORE_CONNECT_ISSUER_ID`
4. Download `AuthKey_<KEY_ID>.p8` (**one-time download**; store it safely and never commit it).

---

## 3. Create & Export an Apple Distribution Certificate (`.p12`) (~1.5 min)

If you already have a valid **Apple Distribution** certificate in Keychain Access, skip to step 4.

1. On your Mac, open **Keychain Access → Certificate Assistant → Request a Certificate From a Certificate Authority…**, enter your email, select **Saved to disk**, and save the `.certSigningRequest`.
2. In **Apple Developer → Certificates → `+`**, choose **Apple Distribution**, upload the CSR, and download `distribution.cer`.
3. Double-click `distribution.cer` to install it into your **login** keychain.
4. In **Keychain Access → login → My Certificates**, select **Apple Distribution: \<Your Name\> (\<Team ID\>)** (with its expandable private key), right-click → **Export…**, choose **Personal Information Exchange (`.p12`)**, save as `dist.p12`, and set a strong non-empty export password → `IOS_DIST_CERT_PASSWORD`.

---

## 4. Create the App Store Provisioning Profiles (~45 s)

1. In **Apple Developer → Profiles → `+`**, under **Distribution**, select **App Store Connect**.
2. Choose App ID **`com.danielsuo.pacificakey`**.
3. Select the **Apple Distribution** certificate from Step 3.
4. Name it `PacificaKey App Store`, click **Generate**, and download `PacificaKey_App_Store.mobileprovision`.
5. Repeat steps 1–4 for App ID **`com.danielsuo.pacificakey.watchkitapp`** (using the same **Apple Distribution** certificate), name it `PacificaKey Watch App Store`, and download `PacificaKey_Watch_App_Store.mobileprovision`.

---

## 5. Add the 8 GitHub Actions Secrets (~1 min)

Add these under **GitHub → `danielsuo/pacifica` → Settings → Secrets and variables → Actions → New repository secret**:

| Secret Name | Value |
|---|---|
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `APP_STORE_CONNECT_API_KEY_ID` | API Key ID from Step 2 |
| `APP_STORE_CONNECT_ISSUER_ID` | API Issuer ID UUID from Step 2 |
| `APP_STORE_CONNECT_API_KEY_P8_BASE64` | Single-line base64 of `AuthKey_<KEY_ID>.p8` |
| `IOS_DIST_CERT_P12_BASE64` | Single-line base64 of `dist.p12` |
| `IOS_DIST_CERT_PASSWORD` | Non-empty password used when exporting `dist.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | Single-line base64 of `PacificaKey_App_Store.mobileprovision` |
| `WATCH_PROVISIONING_PROFILE_BASE64` | Single-line base64 of `PacificaKey_Watch_App_Store.mobileprovision` |

Using the GitHub CLI (`gh`) on macOS:

```bash
REPO="danielsuo/pacifica"

gh secret set APPLE_TEAM_ID --repo "$REPO"
gh secret set APP_STORE_CONNECT_API_KEY_ID --repo "$REPO"
gh secret set APP_STORE_CONNECT_ISSUER_ID --repo "$REPO"
gh secret set IOS_DIST_CERT_PASSWORD --repo "$REPO"

base64 -i AuthKey_XXXXXXXXXX.p8 | tr -d '\n' | gh secret set APP_STORE_CONNECT_API_KEY_P8_BASE64 --repo "$REPO"
base64 -i dist.p12 | tr -d '\n' | gh secret set IOS_DIST_CERT_P12_BASE64 --repo "$REPO"
base64 -i PacificaKey_App_Store.mobileprovision | tr -d '\n' | gh secret set IOS_PROVISIONING_PROFILE_BASE64 --repo "$REPO"
base64 -i PacificaKey_Watch_App_Store.mobileprovision | tr -d '\n' | gh secret set WATCH_PROVISIONING_PROFILE_BASE64 --repo "$REPO"
```

*(On Linux, replace `base64 -i <file> | tr -d '\n'` with `base64 -w 0 <file>`. Delete the local `dist.p12` and `.mobileprovision` copies after uploading, and keep `AuthKey_*.p8` in a password manager.)*

---

## 6. Trigger & Install Your First TestFlight Build

- **Manual run:** **Actions → iOS Build, Test & TestFlight → Run workflow** (optionally pass `marketing_version`, e.g. `0.2.0`), or:
  ```bash
  gh workflow run ios-testflight.yml --repo danielsuo/pacifica
  ```
- **Tagged release:** Pushing `v0.2.0` sets `CFBundleShortVersionString` to `0.2.0` and `CFBundleVersion` to `github.run_number`.
- **Automatic on `main`:** Every push to `main` builds, tests, and uploads a new build with an incremented `CFBundleVersion`.

Once uploaded (~5–10 min for Apple processing), open **App Store Connect → PacificaKey → TestFlight**, add yourself to an **Internal Testing** group, and install via the **TestFlight** app on your iPhone (and install the bundled **PacificaKeyWatch** companion onto your paired Apple Watch from TestFlight or the iPhone **Watch** app).

---

## Notes & Troubleshooting

- **No export-compliance stall:** Both `ios/PacificaKey/Info.plist` and `ios/PacificaKeyWatch/Info.plist` set `ITSAppUsesNonExemptEncryption = false` because the apps use only standard Apple `CryptoKit` HMAC-SHA256 message authentication and OS-provided Bluetooth Low Energy / `WatchConnectivity`.
- **Privacy manifests:** Both `ios/PacificaKey/PrivacyInfo.xcprivacy` and `ios/PacificaKeyWatch/PrivacyInfo.xcprivacy` declare `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`) for non-secret settings and sync timestamps (avoiding `ITMS-91053`). The 32-byte PSK lives in each device's local Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `kSecAttrSynchronizable = false`).
- **Partial secrets fail closed:** If `APP_STORE_CONNECT_API_KEY_ID` is set while any of the other 7 secrets is missing, the `testflight` job fails immediately and names the missing secret(s).
- **Provisioning profile mismatch:** The workflow verifies that the iOS and watchOS profiles' `application-identifier` values match `<APPLE_TEAM_ID>.com.danielsuo.pacificakey` and `<APPLE_TEAM_ID>.com.danielsuo.pacificakey.watchkitapp` before archiving, passes each profile to its own target via `IOS_PROVISIONING_PROFILE_SPECIFIER` / `WATCH_PROVISIONING_PROFILE_SPECIFIER`, injects both into `ExportOptions.plist`, and checks that the archived watchOS bundle matches the iOS `CFBundleShortVersionString` and `CFBundleVersion`.
- **Future iOS SDK requirement (`ITMS-90725`):** `macos-15` selects Xcode 26.x (iOS 26 SDK), satisfying App Store Connect's current requirement. Ahead of Apple's April 2027 iOS 27 SDK cutoff, bump `runs-on` to `xcode-27` (and update the simulator device name in `build-and-test` to a model shipped on that image, such as `iPhone 17`).
