# BlueDot Mobile App 📱

The Flutter app (Android and iPhone) for the BlueDot environmental movement. Members scan trees with **Green Lens**, explore the **Eco Garden map**, join **drives**, browse the **tree directory**, donate, and earn points and certificates.

## 📖 Documentation

**Start with [documents/00_overview.md](documents/00_overview.md).** Every page begins with a plain-language summary, so you do not need to be a developer.

| Page | Topic |
|---|---|
| [00](documents/00_overview.md) | Start here: which page to read, points, word list |
| [01](documents/01_auth.md) | Sign-in and first-time profile |
| [02](documents/02_home.md) | Home screen |
| [03](documents/03_scanner_green_lens.md) | Green Lens tree scanner |
| [04](documents/04_eco_garden_map.md) | Eco Garden map |
| [05](documents/05_profile.md) | Profile and settings |
| [06](documents/06_leaderboard.md) | Leaderboard |
| [07](documents/07_action_hub_events.md) | Drives, volunteering, site suggestions, donations |
| [08](documents/08_directory.md) | Tree directory |
| [09](documents/09_navigation.md) | Navigation and screens |
| [10](documents/10_database_schema_trees.md) | How tree data is stored |
| [11](documents/11_app_architecture_and_directory.md) | App structure |
| [12](documents/12_legal_and_compliance.md) | Legal and privacy |
| [13](documents/13_cashfree_payment_gateway.md) | Payments |
| [14](documents/14_section_80g_statutory_compliance.md) | 80G receipts and Form 10BD |
| [15](documents/15_transactional_donation_alerts.md) | Donation alerts |

Server, deployment and security documents are in the private API repository: [API documentation](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/README.md). A "404" there means your GitHub account has not been given access.

> [!WARNING]
> This repository is **public**. Never commit passwords, keys, tokens, test codes or donor details.

---

## 🚀 Quick Start (Local Setup)

1. Ensure Flutter 3.x and Dart are installed on your machine (`flutter doctor`).
2. Fetch dependencies:
   ```bash
   flutter pub get
   ```
3. Run the app:
   ```bash
   flutter run
   ```

A normal `flutter run` connects to the production Cloud Run server. To use a local backend explicitly, run `flutter run --dart-define=ENV=local`. Android local builds use `127.0.0.1:8000`. With an Android phone connected over USB, run `adb reverse tcp:8000 tcp:8000` before launching Flutter. For the Android emulator without USB forwarding, pass `--dart-define=API_HOST=10.0.2.2`.

Local iPhone builds need your computer's Wi-Fi address. On either platform, pass `--dart-define=API_HOST=<your-machine-ip>`. Select a backend at build time with `--dart-define=ENV=local|staging|production`.

## 📦 Release builds

- **Play Store:** upload an App Bundle. Google Play then delivers only the code for each phone's CPU, so downloads are about a third of a universal APK.
  ```bash
  flutter build appbundle --release
  ```
- **Direct APK sharing (testers):** build one APK per CPU type and send the `arm64-v8a` one (almost every phone since 2017).
  ```bash
  flutter build apk --release --split-per-abi
  ```
  Avoid the plain `flutter build apk`: it packs all three CPU types into one file, roughly 3x the size.

Size notes: QR check-in uses ML Kit from Google Play services (`dev.steenbakker.mobile_scanner.useUnbundled` in `android/gradle.properties`), video uses the platform player (`video_player`), and launcher-icon sources live in `tool/launcher_icon/` so they are not bundled. Keep bundled images at the size they are displayed (about 3x their on-screen size in points).
