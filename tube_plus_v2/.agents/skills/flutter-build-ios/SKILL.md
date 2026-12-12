---
name: flutter-build-ios
description: >-
  Use this skill when preparing, building, or troubleshooting the TubePlusV2
  iOS application or IPA archive.
---

# Build iOS App

## Prerequisites

- Building and signing iOS binaries requires **macOS with Xcode** and CocoaPods installed.
- If running on Windows, you can still run `flutter analyze`, `flutter test`, and verify `ios/Runner/Info.plist` and `ios/Runner/Assets.xcassets/AppIcon.appiconset/` changes, then hand off the build to macOS/CI.

## Steps (on macOS)

1. Run `flutter pub get` and `cd ios && pod install && cd ..`.
2. Verify `flutter analyze` and `flutter test` pass.
3. Build for iOS:
   - **No-codesign build (CI / verification)**:
     `flutter build ios --release --no-codesign`
   - **Signed IPA (TestFlight / App Store / Ad Hoc)**:
     `flutter build ipa --release`
4. Open `ios/Runner.xcworkspace` in Xcode if provisioning profiles or signing certificates need configuration.
