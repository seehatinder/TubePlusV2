---
name: flutter-build-web
description: >-
  Use this skill when building, testing, or previewing the TubePlusV2 Flutter
  Web application.
---

# Build & Preview Web App

## Steps

1. Run `flutter analyze` and `flutter test` to verify there are no errors.
2. Build the production web bundle:
   `flutter build web --release`
   (If deploying under a subpath, pass `--base-href /<subpath>/`.)
3. Verify the output directory `build/web/` contains `index.html`, `manifest.json`, `favicon.png`, and compiled JS/Wasm assets.

## Local Preview

- Run `flutter run -d chrome` for development with hot reload, or serve `build/web/` with a local HTTP server to test the production bundle.
- Verify `web/manifest.json` theme/background colors and `web/icons/` match the app branding.
