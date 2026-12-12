---
name: flutter-build-android
description: >-
  Use this skill when building the TubePlusV2 Android APK or App Bundle, or
  installing and running the app on a connected Android or Samsung device.
---

# Build & Install Android App

## Prerequisites

1. Verify connected devices with `adb devices -l` (or `flutter devices`).
2. Ensure `flutter analyze` and `flutter test` pass before building a release artifact.

## Build Commands

- **Debug APK**:
  `flutter build apk --debug`
- **Release APK** (sideload / direct device install):
  `flutter build apk --release`
- **Release App Bundle** (Play Store):
  `flutter build appbundle --release`

Outputs are placed in `build/app/outputs/flutter-apk/` (`app-release.apk`, `app-debug.apk`) and `build/app/outputs/bundle/release/app-release.aab`.

## Install on Device

1. Confirm the target device serial from `adb devices -l`.
2. Install or update the APK:
   `adb -s <device-serial> install -r build/app/outputs/flutter-apk/app-release.apk`
3. Verify the install command outputs `Success` (or launch with `flutter run -d <device-serial>`).

## Notes

- Release builds currently use debug signing in `android/app/build.gradle.kts` until a release keystore is configured.
