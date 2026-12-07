# BlueDot Flutter Mobile Client 📱

This repository contains the Flutter mobile application codebase for the BlueDot Foundation environmental movement. It features **The Green Lens** (AI-powered botanical identifier), the **Eco Garden Map** (geospatial markers), **Boarding Pass Event Tickets**, **Botanical Encyclopedia**, and the **80G Tax Vault**.

---

## 📖 Feature & Technical Documentation

The mobile client maintains a comprehensive documentation suite inside the **[`documents/`](documents/)** directory:

| Document | Feature Scope |
|---|---|
| [00_overview.md](documents/00_overview.md) | **Master Index & Architecture Overview** |
| [01_auth.md](documents/01_auth.md) | **Supabase OTP Authentication, MSG91 DLT Hook & Complete Profile Flow** |
| [02_home.md](documents/02_home.md) | **Home Feed Dashboard, Promo Banners & Educational Blogs** |
| [03_scanner_green_lens.md](documents/03_scanner_green_lens.md) | **The Green Lens: Vertex AI Plant ID & 5m PostGIS Proximity Deduplication** |
| [04_eco_garden_map.md](documents/04_eco_garden_map.md) | **Eco Garden Map, GPS Live "Blue Dot" & Bangalore Bounding-Box Viewport** |
| [05_profile.md](documents/05_profile.md) | **User Account, Impact Stats, Settings, Notification Toggles & 80G Tax Vault** |
| [06_leaderboard.md](documents/06_leaderboard.md) | **Leaderboard: Redis Caching, PostgreSQL RANK() & Infinite Scroll Pagination** |
| [07_action_hub_events.md](documents/07_action_hub_events.md) | **Action Hub: Drives, RSVPs, Volunteering, QR Check-ins & Crowdsourced Sites** |
| [08_directory.md](documents/08_directory.md) | **Botanical Directory: Multi-Field Search & Species Encyclopedia** |
| [09_navigation.md](documents/09_navigation.md) | **Navigation: StatefulShellRoute, Custom CurvedNavBar & GoRouter Guards** |
| [10_database_schema_trees.md](documents/10_database_schema_trees.md) | **Database Schema: PostGIS Spatial Queries, Allocations & Species Relations** |
| [11_app_architecture_and_directory.md](documents/11_app_architecture_and_directory.md) | **Architecture Blueprint: Modular Feature-First Structure & Networking** |
| [12_legal_and_compliance.md](documents/12_legal_and_compliance.md) | **Legal & DPDP Compliance: Document Caching, Affirmative Consent & Privacy** |

> [!TIP]
> For backend API specifications and database triggers, also check the backend **[Documentation Hub](../bluedot_apis/Documentation/README.md)**.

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

Local iOS builds use the API server's current Wi-Fi address (`192.168.1.11:8000`). To use another Wi-Fi address on either platform, pass `--dart-define=API_HOST=<your-machine-ip>`. Select a backend at build time with `--dart-define=ENV=local|staging|production`.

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
