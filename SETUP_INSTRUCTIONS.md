# ULVENIK — Dependency Reinstallation & Flutter Setup Guide

This repository branch (`clean-handoff`) contains the clean **ULVENIK** Flutter frontend source code (`lib/`, `test/`, `assets/`), native platform runners (`android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/`), organized specification PDFs (`docs/`), and technical onboarding documentation.

All reinstallable packages, compiled build outputs, machine-local generated files, IDE metadata, `.dart_tool/`, `build/`, Figma export SVGs, and temporary scratch scripts have been excluded so the repository stays lean and clean.

---

## 1. Repository Layout

```text
ULVENIK/
├── SETUP_INSTRUCTIONS.md          # This guide (how to restore libs & run/build the Flutter app)
├── BACKEND_DEVELOPMENT_GUIDE.md   # Complete backend architecture & implementation guide from PDFs
├── pubspec.yaml                   # Flutter package manifest (Dart ^3.10.4)
├── pubspec.lock                   # Locked dependency versions for reproducible installs
├── analysis_options.yaml          # Dart/Flutter lint configuration (flutter_lints ^6.0.0)
├── lib/                           # Flutter application source (screens, data stores, theme, widgets)
├── test/                          # Automated widget & app crawler tests
├── assets/                        # App runtime images, backgrounds & SVG icons declared in pubspec.yaml
├── android/ ios/ web/ windows/ macos/ linux/
├── .github/workflows/             # Android APK & iOS IPA CI build workflows
└── docs/
    ├── ulvenik-specs/             # 155 core specification, feature, backend & handover PDFs
    └── ulvenik-changes/           # 14 frontend review & change-request PDFs
```

---

## 2. Prerequisites & Toolchain

1. **Flutter SDK (`stable` channel)** including **Dart SDK `^3.10.4`**
   - Verified baseline in `.metadata`: `stable` channel (`f6ff1529fd6d8af5f706051d9251ac9231c83407`), Dart `3.10.4`.
2. Verify your toolchain before installing packages:
   ```bash
   flutter doctor -v
   ```
3. Install platform-specific build tools for your target(s):
   - **Android:** Android Studio / Android SDK + **Java 17** (`android/app/build.gradle.kts` compiles with `JavaVersion.VERSION_17`, Android Gradle Plugin `8.11.1`, Kotlin `2.2.20` in `android/settings.gradle.kts`).
   - **iOS / macOS (macOS host only):** Xcode + CocoaPods (`brew install cocoapods` or `sudo gem install cocoapods`).
   - **Windows Desktop:** Visual Studio Build Tools with *Desktop development with C++*.
   - **Linux Desktop:** `clang`, `cmake`, `ninja-build`, `pkg-config`, and GTK 3 development headers.
   - **Web:** Google Chrome or Microsoft Edge.

---

## 3. Reinstall All Dependencies (`flutter pub get`)

Run inside the cloned/extracted `ULVENIK` root directory:

### Step 1 — Restore Dart & Flutter packages
```bash
flutter pub get
```
This restores all dependencies locked in `pubspec.lock` and automatically regenerates:
- `.dart_tool/`
- `.flutter-plugins-dependencies`
- Platform plugin registrants (`GeneratedPluginRegistrant.java`, `GeneratedPluginRegistrant.h/.m`, `GeneratedPluginRegistrant.swift`)
- `android/`, `ios/`, `macos/`, `linux/`, and `windows/` ephemeral Flutter build bridges

### Step 2 — *(iOS / macOS only)* Install CocoaPods dependencies
```bash
cd ios
pod install
cd ..
```
If targeting macOS desktop as well:
```bash
cd macos
pod install
cd ..
```

### Step 3 — Verify analysis & tests
```bash
flutter analyze
flutter test
```

### Step 4 — Run or Build the App
- **Run in debug/dev mode:**
  ```bash
  flutter devices
  flutter run
  # Examples:
  flutter run -d chrome
  flutter run -d windows
  ```
- **Create release builds:**
  ```bash
  # Android (Gradle downloads wrapper/cache into android/.gradle & writes android/local.properties automatically)
  flutter build apk --release
  flutter build appbundle --release

  # Web
  flutter build web --release

  # Desktop / Apple
  flutter build windows --release
  flutter build ios --release
  flutter build macos --release
  ```
- *(Optional — if app icon assets are ever modified)* Regenerate launcher icons:
  ```bash
  dart run generate_icon.dart
  dart run flutter_launcher_icons
  ```

---

## 4. Restored Dependencies Overview (`pubspec.yaml`)

| Package | Version Constraint | Role |
|---|---|---|
| `cupertino_icons` | `^1.0.8` | Apple/Cupertino UI iconography |
| `google_fonts` | `^8.2.1` | Typography (Barlow Condensed / Inter design tokens) |
| `flutter_svg` | `^2.3.0` | Ulvenik custom minimalist SVG icon rendering |
| `fl_chart` | `^1.2.0` | Health, S&C, Sport & Timeline analytics charts |
| `image_picker` | `^1.2.3` | Camera & gallery photo/video capture |
| `file_picker` | `^13.3.3` | Documents, certificates & file attachment selection |
| `video_player` | `^2.11.1` | Training & competition video playback |
| `pdfrx` | `^2.2.24` | In-app PDF certificate & document viewing |
| `share_plus` | `^13.3.1` | Native sharing for exports & reports |
| `pdf` | `^3.12.0` | Client-side PDF report generation |
| `shared_preferences` | `^2.5.5` | Local settings & JSON prototype store persistence (`lib/data/persist.dart`) |
| `package_info_plus` | `^10.2.2` | App version / build info display |
| `timezone` | `^0.11.2` | Timezone-aware timestamps, scheduling & reminders |
| `local_auth` | `^3.0.2` | Device biometrics (Face ID / Touch ID / device PIN lock) |
| `flutter_lints` *(dev)* | `^6.0.0` | Lint rules (`analysis_options.yaml`) |
| `flutter_launcher_icons` *(dev)* | `^0.14.3` | Multi-platform launcher icon generation |
| `image` *(dev)* | `^4.10.1` | PNG icon compositing (`generate_icon.dart`) |

---

## 5. Excluded Artifacts (Why They Are Not in Git)

The following items are intentionally omitted because they are either rebuilt automatically or unnecessary non-runtime files:
- **Reinstallable/generated build outputs:** `build/`, `.dart_tool/`, `.flutter-plugins-dependencies`, `android/.gradle/`, `android/.kotlin/`, `android/local.properties`, `GeneratedPluginRegistrant.*`, `*/flutter/ephemeral/`, `ios/Flutter/Generated.xcconfig`, `ios/Flutter/flutter_export_environment.sh`, `ios/Pods/`.
- **Non-app bloat removed from repo:** `ULVENIK-Figma/` reference SVGs, `assets/ui-images/screen.png`, WhatsApp screenshots, `scratch/` scripts, IDE configs (`.idea/`, `*.iml`), `.agents/`, `.claude/`, `.github/modernize/`, and old dev audit `.md` notes.
