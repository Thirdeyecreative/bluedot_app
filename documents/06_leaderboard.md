# 06. Leaderboard

**Last checked against the code:** 2026-12-30

## In short

The leaderboard ranks active members by total impact points. People with equal points share a rank. The list can be **up to 5 minutes old**, so new points may take a moment to show. It displays name, city, photo, points, tree count and level. It never displays phone numbers, emails or donation details.

## 1. Levels shown here

| XP | Title |
|---|---|
| 0–499 | Seedling |
| 500–999 | Sapling |
| 1,000–1,999 | Ranger |
| 2,000 and above | Guardian |

The profile page uses a slightly different scale. See [05 Profile](05_profile.md#1-points-and-levels).

## 2. On the screen

- The top three appear on a podium, with everyone else in a list that loads more as you scroll.
- Your own position stays at the bottom, with the XP needed to pass the person above you.
- Tap a person to open their impact profile: name, photo, points, level, trees, species, badges and drives attended.

## 3. Endpoints

| Method | Endpoint | Notes |
|---|---|---|
| `GET` | `/api/v1/app/leaderboard` | `limit` 1–500 (default 100), `offset` from 0. Signing in is optional; it marks your own row |
| `GET` | `/api/v1/app/leaderboard/profiles/{reference}` | Another member's impact profile. Sign-in required |

```json
[
  {
    "rank": 1,
    "name": "Sample Member",
    "city": "Mumbai",
    "points": 4280,
    "trees": 63,
    "level": "Guardian",
    "avatar_url": null,
    "is_current_user": false,
    "profile_ref": "…"
  }
]
```

`profile_ref` is a reference made for impact profiles. Database user IDs are not returned.

## 4. For developers

- Screens: `leaderboard_page.dart` and `impact_profile_page.dart` in `lib/features/profile/pages/`.
- State: `lib/features/profile/providers/leaderboard_provider.dart`. The app loads 30 people at a time and starts the next page 400 px before the end.
- Server: the top 500 are ranked with PostgreSQL `RANK()` and kept in Redis for 5 minutes.
