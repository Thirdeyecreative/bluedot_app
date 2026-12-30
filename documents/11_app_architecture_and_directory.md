# 11. App Structure for Developers

**Last checked against the code:** 2026-12-30 (version 1.0.0+3)

## In short

The app is built with Flutter, so one codebase makes the Android and iPhone apps. Code is grouped by feature: everything about the scanner is in the `scanner` folder, and so on.

## 1. Main libraries

| Purpose | Library | Version |
|---|---|---|
| Language | Dart SDK | ^3.10.8 |
| State | `flutter_riverpod` | 3.3.1 |
| Navigation | `go_router` | 17.2.3 |
| Sign-in | `supabase_flutter` | 2.17.2 |
| Map | `flutter_map` (OpenStreetMap) | 7.0.2 |
| Camera, QR | `camera`, `mobile_scanner` | 0.11.4, 5.2.3 |
| Push | `firebase_core`, `firebase_messaging` | 5.1.0, 17.0.1 |
| Payments | `flutter_cashfree_pg_sdk` | 2.6.0+54 |
| Video | `video_player` | 2.11.1 |

Exact versions are in `pubspec.lock`. Crash reports use Firebase Crashlytics.

## 2. Folders

```text
lib/
├── main.dart          Start of the app
├── core/              Shared code
│   ├── config/        Server addresses and environments (api_config.dart)
│   ├── constants/     Colours and asset names
│   ├── router/        Routes and access rules
│   ├── services/      API client, payments, push, location, connectivity, updates
│   ├── theme/         App theme
│   ├── utils/         Image and route helpers
│   └── widgets/       Shared buttons, camera, video, loading placeholders
└── features/
    ├── action_hub/    Drives, campaigns, check-in, site suggestions
    ├── auth/          Sign-in and profile completion
    ├── directory/     Tree encyclopedia
    ├── home/          Home, stories, blogs, notifications
    ├── legal/         Consent and policy updates
    ├── map/           Eco Garden map
    ├── navigation/    Bottom bar and tab shell
    ├── profile/       Profile, leaderboard, badges, certificates, settings, tax vault
    └── scanner/       Tree scanner
```

Most features use the same subfolders: `models` (data shapes), `data` (server calls), `providers` (state), `pages` (screens) and `widgets` (parts of screens).

## 3. Brand colours

Defined in `lib/core/constants/app_colors.dart`.

| Name | Colour | Name | Colour |
|---|---|---|---|
| `primaryBlue` | `#3B54A6` | `forestGreen` | `#384E40` |
| `primaryYellow` | `#E8B84B` | `terracotta` | `#DE977B` |
| `primaryGreen` | `#2E5A36` | `slateBlue` | `#6F7DA2` |
| `backgroundCream` | `#F7FAF7` | `sageGreen` | `#8EA8A7` |
| `textDark` | `#1B2B20` | | |

## 4. Choosing a server

> **Careful:** a plain `flutter run` uses the **production** server and real data.

| Goal | Command |
|---|---|
| Production (default) | `flutter run` |
| Staging | `flutter run --dart-define=ENV=staging` |
| Your computer | `flutter run --dart-define=ENV=local` |
| Your computer, over Wi-Fi | add `--dart-define=API_HOST=<your-computer-ip>` |
| A specific address | `--dart-define=BASE_URL=https://…` |

For a USB-connected Android phone, first run `adb reverse tcp:8000 tcp:8000`. For the Android emulator, use `--dart-define=API_HOST=10.0.2.2`.

Debug and profile builds can also switch server inside Settings. Store builds always use the server chosen when they were built, and they block unencrypted HTTP.

## 5. How the app talks to the server

- `ApiClient` adds the session, refreshes it when needed, uploads files and turns server errors into readable messages.
- `401` means sign in again, `409` a conflict, `422` invalid input and `429` too many requests.
- Loading states use grey placeholders. Failures show a retry option, and a lost connection opens the offline page.

## 6. iPhone

The project is set up for iPhone only (not iPad), iOS 15 or later. Building and testing needs a Mac with Xcode.
