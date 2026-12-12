---
description: Project guidelines for TubePlusV2 Flutter app (Android, iOS, and Web).
---

# TubePlusV2 Project Rules

- **Targets**: This project targets **Android**, **iOS**, and **Web** from a single Flutter codebase (`tube_plus_v2`, Dart SDK `^3.14.2`).
- **Cross-platform safety**: Keep `lib/` compatible with Web as well as mobile. Do not import `dart:io` directly in shared UI or business logic without conditional imports or `kIsWeb` guards.
- **Responsive UI**: Design screens and components to adapt across mobile portrait/landscape and wider Web/tablet viewports.
- **Code quality**: Run `flutter analyze` and `flutter test` after making code changes, and fix all analyzer warnings or test failures before finishing.
- **Platform assets**: When updating app branding or icons, keep Android (`android/app/src/main/res/`), iOS (`ios/Runner/Assets.xcassets/AppIcon.appiconset/`), and Web (`web/icons/`, `web/manifest.json`, `web/favicon.png`) in sync.
