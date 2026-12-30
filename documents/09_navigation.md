# 09. Navigation and Screens

**Last checked against the code:** 2026-12-30

## In short

The bottom bar has **Home, Action, Scan, Directory and Profile**. Scan is the button in the centre and opens the camera. The other four are tabs, and each remembers where you were. On Android, the Back button returns to Home before it closes the app.

## 1. Bottom bar

| Position | Label | Opens |
|---|---|---|
| 1 | Home | `/home` |
| 2 | Action | `/action-hub` |
| Centre | Scan | `/scanner` (full screen, not a tab) |
| 4 | Directory | `/directory` |
| 5 | Profile | `/profile` |

The bar is blue (`#3B54A6`). A yellow dot on Action means a new event or campaign was published in the last 48 hours.

## 2. Full-screen pages

| Address | Screen |
|---|---|
| `/splash` | Launch screen |
| `/login`, `/otp`, `/complete-profile` | Sign-in steps |
| `/terms`, `/privacy` | Legal pages |
| `/no-internet` | Offline page |
| `/scanner` | Tree scanner |
| `/map` | Eco Garden map |
| `/recent-scans` | Your scans |
| `/notifications` | Notification inbox |
| `/impact/:reference` | A member's impact profile |
| `/about-bluedot` | About page |

## 3. Pages inside the tabs

| Tab | Addresses |
|---|---|
| Home | `/home`, `/home/stories`, `/home/blogs`, `/home/blog/:slug` |
| Action | `/action-hub`, `/action-hub/campaign/:id`, `/action-hub/event/:id`, `/action-hub/event/:id/checkin`, `/action-hub/suggest-site` |
| Directory | `/directory`, `/directory/species/:id` |
| Profile | `/profile`, `/profile/badges`, `/profile/leaderboard`, `/profile/edit`, `/profile/certificates`, `/profile/settings` |
| Settings | `/profile/settings/tax-vault`, `/edit`, `/terms`, `/privacy`, `/certificates` (each under `/profile/settings`) |

## 4. Who can open what

| Situation | Result |
|---|---|
| Not signed in | Sent to `/login`. Splash, Terms, Privacy and the offline page stay available |
| Signed in, name missing | Sent to `/complete-profile` |
| Signed in, profile complete | Login pages redirect to `/home` |

## 5. For developers

| File | Role |
|---|---|
| `lib/core/router/app_router.dart` | All routes and redirect rules |
| `lib/features/navigation/main_navigation.dart` | Tab shell and Android Back handling |
| `lib/features/navigation/capsule_nav_bar.dart` | The bottom bar in use |
| `lib/core/utils/route_dispatcher.dart` | Opens the correct page from banners and notifications |

`curved_nav_bar.dart` is still in the repository but the app shell does not use it.

The four tabs use `StatefulShellRoute`, which keeps each tab's scroll position. The router re-checks its rules whenever `authStateProvider` or `currentUserProvider` changes.
