# Release Checklist (mobile + desktop)

> How to produce a release build of the Flutter app. App identity and signing rules: D-050. Store listings and installers are **[POST-V1]**.

## 1. Identity

- Application ID / bundle ID: `com.santiyami.nyrex` on every platform (Android `applicationId` + `namespace`, iOS/macOS `PRODUCT_BUNDLE_IDENTIFIER`, Linux `APPLICATION_ID`).
- Display name: `Nyrex`.
- Version: `pubspec.yaml` `version: X.Y.Z+N`. Bump `X.Y.Z` for users, `N` (build number) on every upload. The app shows it in the Gateway footer and the rail (D-019).

## 2. Android

1. Create the upload keystore **outside the repo** (once):
   `keytool -genkey -v -keystore <path>/nyrex-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nyrex`
2. Create `apps/flutter/android/key.properties` (git-ignored, never committed):
   ```
   storePassword=…
   keyPassword=…
   keyAlias=nyrex
   storeFile=<absolute path to nyrex-upload.jks>
   ```
3. Build: `fvm flutter build apk --release` (or `appbundle` for a store).
4. Without `key.properties` the release build is signed with the **debug key**. Such a build is for testing only and must not be published.
5. Checks before publishing:
   - `minSdk 28` (biometric storage, D-048).
   - The main manifest declares `INTERNET` (Account sync; debug builds get it automatically, release builds do not) and `RECEIVE_BOOT_COMPLETED` (reminders, D-047). `USE_BIOMETRIC` and `POST_NOTIFICATIONS` come from the plugins.
   - `MainActivity` extends `FlutterFragmentActivity` (required by `local_auth`).
   - Smoke test on a device or emulator: Start Blank → Home → Settings (drawer ⚙) → enable biometrics → lock → `Use biometric`.

## 3. iOS / macOS

- Signing team and provisioning are set in Xcode. Nothing is stored in the repo.
- `Info.plist` has `NSFaceIDUsageDescription`. The macOS entitlements include the network client (D-044).
- Not built in this environment (Windows). Verify Face ID on a real device before the first release.

## 4. Windows / Linux

- `fvm flutter build windows --release` / `build linux --release`.
- Windows needs the VS components **C++ ATL** (`flutter_secure_storage_windows`). With MSVC 14.5x, `windows/CMakeLists.txt` defines `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` for `local_auth_windows`.

## 5. Before tagging

- [ ] `cargo fmt --check`, `cargo clippy --all-targets --all-features -- -D warnings`, `cargo test`
- [ ] `fvm dart run build_runner build`, `fvm flutter analyze`, `fvm flutter test`, `fvm dart format .`
- [ ] Windows integration driver: `fvm flutter test integration_test/app_flow_test.dart -d windows` (0 collected errors)
- [ ] Android release smoke test (§2.5)
- [ ] Secrets scan of the diff (`key.properties`, `*.jks`, `.env` must not appear)

*Last updated: 2026-12-09*
