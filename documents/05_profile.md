# 05. Profile and Settings

**Last checked against the code:** 2026-12-30

## In short

Profile shows your points, level, trees, donations, badges, certificates and recent scans. Settings controls your details, notifications, tax receipts and account.

## 1. Points and levels

Points are listed in the [overview](00_overview.md#2-points-at-a-glance). On the profile, every 500 XP is one level:

| XP | Level | Title |
|---|---|---|
| 0–499 | 1 | Seedling |
| 500–999 | 2 | Sapling |
| 1,000–1,499 | 3 | Ranger |
| 1,500–1,999 | 4 | Guardian |
| 2,000 and above | 5 and up | Elder |

> **Known difference:** the [leaderboard](06_leaderboard.md) uses other limits for Ranger and Guardian and has no Elder. Someone with 1,600 XP is a Guardian on their profile and a Ranger on the leaderboard. The points are the same.

The ring around your photo shows progress inside the current level. At 750 XP it is half full.

## 2. Badges, certificates and scans

- **Badges** (`/profile/badges`): progress is worked out from your real activity each time you open the page: approved trees, scans, events attended, donations, volunteer hours or XP.
- **Certificates** (`/profile/certificates`): for drives where you qualified as a volunteer. View, download or share the PDF. The rules are in [07 Action Hub](07_action_hub_events.md#4-volunteer-certificates).
- **Recent scans**: 10 per page, with Previous and Next.

## 3. Settings

| Option | What it does |
|---|---|
| Edit Profile | Name, email, city |
| PAN Management | Verify or replace your PAN through DigiLocker. You cannot type a PAN in |
| 80G Tax Vault | Past donations, their status, and **Download 80G PDF** when a receipt exists. A pending payment has **Verify Bank Settlement** |
| My Certificates | Volunteer certificates |
| Push Notifications | Master switch for phone alerts |
| Drive & Event Updates | Reminders, RSVPs and check-ins |
| Badges & Tree Milestones | Tree tags and badges |
| Donation & 80G Alerts | Payment and receipt alerts |
| Announcements | Community messages |
| Email Notifications | Permission for BlueDot to email you |
| Terms, Privacy Policy, About Bluedot | Information pages |
| App Update | Appears only when the store has a newer version |
| Export My Data (DPDP Act) | Sends a request for a copy of your personal data |
| Sign Out | Ends the session on this phone |
| Delete Account | Type `DELETE` to confirm. Personal details are anonymised. Donation records, including the donor details needed for receipts and tax reporting, are kept |

A **Backend Server** option appears only in developer builds, never in the store version.

## 4. Endpoints

All need a signed-in user, except certificate verification.

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` `PUT` `DELETE` | `/api/v1/app/profile` | Read, change or delete the profile |
| `POST` | `/api/v1/app/profile/avatar` | Upload a photo |
| `GET` | `/api/v1/app/profile/badges` | Badges and progress |
| `GET` | `/api/v1/app/profile/certificates` | Certificate list |
| `GET` | `/api/v1/app/profile/certificates/{id}/download` | Certificate PDF |
| `GET` | `/api/v1/app/profile/certificates/{id}/verify` | Public check that a certificate is real |
| `POST` | `/api/v1/app/profile/pan/verification/start`, `/finish` | PAN verification |
| `GET` `PUT` | `/api/v1/app/notifications/preferences` | Notification choices |

## 5. For developers

- Screens: `lib/features/profile/pages/`. The Tax Vault screen is inside `settings_page.dart`.
- The server sends `level`, `level_title`, `level_start_xp` and `next_level_xp`. The app displays them and does not calculate levels itself.
- **Testing app updates.** Android: install the older build through Google Play internal app sharing, then publish a higher version for the same account ([Google guide](https://developer.android.com/guide/playcore/in-app-updates/test)). iPhone: use a real device and a higher version already on the App Store. Increase `version` in `pubspec.yaml` for every release.
