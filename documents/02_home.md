# 02. Home Screen

**Last checked against the code:** 2026-12-30

## In short

Home shows local weather and air quality, shortcuts, and the latest banners, drives, campaigns and stories. The BlueDot team controls the content from the admin panel. Published changes normally appear at the next refresh. If something looks old, pull down to refresh; the server's saved copy never lasts longer than 15 minutes.

## 1. What is on the screen, top to bottom

| Section | What it shows |
|---|---|
| Top bar and greeting | Your greeting and the notification bell. A dot means something new has arrived |
| Eco vitals | Air quality, UV, temperature and similar readings. Tap one for details |
| Direct access | Shortcuts: **Instant Flora Scanner**, **Eco Spots** (suggest a site), **Leaderboard**, **Map View** |
| Home hero | One large feature card. Hidden if none is published |
| Banners | Sliding promotions. Hidden if there are none |
| Upcoming Drives | Up to 3 events chosen by display order, then date. A past event can appear if no newer one is listed first |
| Active Campaigns | Up to 3 fundraising campaigns with progress bars |
| Stories & Eco Updates | Articles and updates |

Pull down to refresh.

**Eco vitals privacy:** the app sends your location if you allowed it, otherwise your profile city. If neither is known, Bengaluru is used. Readings are saved for 45 minutes per area. The noise reading is measured by your phone's microphone on the device.

## 2. To publish something on Home

| To show | Do this in the admin panel |
|---|---|
| Home hero | Content → Banners: choose **Home hero** placement, add media **and** a destination. The first eligible one by display order is used. A linked campaign must be Active |
| Banner | Content → Banners: add media and publish |
| Drive or campaign | Operations: create it, set it live and adjust its display order |
| Story | Blogs: publish it |

## 3. Notifications

Notifications are stored on the server, so they stay after the app closes and can be read, deleted or marked all read. Opening the inbox clears the bell dot. Individual messages stay unread until you open them.

The yellow dot on the **Action** tab appears for 48 hours after a new event or campaign is first published.

## 4. Endpoints

| Method | Endpoint | Sign-in needed | Purpose |
|---|---|---|---|
| `GET` | `/api/v1/app/home-feed` | No | Hero, banners, 3 campaigns, 3 events, 5 blogs, and `new_action_until` |
| `GET` | `/api/v1/app/eco-vitals` | See the API reference | Weather and air quality |
| `GET` | `/api/v1/app/blogs`, `/blogs/{slug}` | No | Article list (`page`, `limit`, `search`) and one article |
| `GET` | `/api/v1/app/campaigns` | No | Campaign list |
| `GET` | `/api/v1/app/notifications` | Yes | Inbox, unread count and `has_new` |

Shape of the home feed:

```json
{
  "new_action_until": "2026-12-31T09:00:00+00:00",
  "hero": null,
  "banners": [],
  "campaigns": [{ "id": "…", "title": "…", "target_amount": 500000, "current_amount_raised": 320000, "campaign_status": "Active", "media_urls": [] }],
  "events": [{ "id": "…", "title": "…", "event_date": "…", "event_end_time": "…", "site_name": "…", "is_plantation_drive": true, "media_urls": [] }],
  "blogs": [{ "id": "…", "slug": "…", "title": "…", "excerpt": "…", "author": "…", "media_urls": [] }]
}
```

## 5. For developers

- Screens: `lib/features/home/pages/` (`home_page`, `all_blogs_page`, `blog_detail_page`, `story_feed_page`, `notifications_page`).
- Data: `providers/home_provider.dart`, `data/home_repository.dart`, `data/notifications_repository.dart`.
- Main providers: `homeFeedProvider`, `blogsProvider`, `campaignsProvider`, `blogDetailProvider`, `notificationsProvider`, `hasNewNotificationsProvider`, `hasNewActionProvider`.
- If the feed request fails, Home offers **Retry**. Empty lists show a message instead of a blank space.
