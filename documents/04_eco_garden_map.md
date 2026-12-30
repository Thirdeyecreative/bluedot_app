# 04. Eco Garden Map

**Last checked against the code:** 2026-12-30

## In short

The map shows trees tagged by the BlueDot community around you. **Your own trees have a different colour.** Tap a tree to see its species, photo and details. Nobody can see who tagged a tree: the map never reveals another person's identity.

## 1. Using the map

| Control | What it does |
|---|---|
| Your location | Blue dot. The map opens around you if you allow location; otherwise it opens on Bengaluru |
| Move the map | Trees for the new area load shortly after you stop moving |
| Tap a tree | Shows a card; tap the card for full details |
| Trees button | Shows or hides all tree markers. There is **no** "only my trees" filter |
| Refresh, zoom in, zoom out, my location | Buttons on the map |
| Numbers at the bottom | Trees tagged on BlueDot, and your own trees |

## 2. Endpoint

`GET /api/v1/app/tags/map` works without signing in.

| Rule | Value |
|---|---|
| Required area | `min_lat`, `min_lng`, `max_lat`, `max_lng` |
| Largest area | 2° per side |
| Most trees returned | The newest 2,000 in the area |
| Area the app requests | 0.035° each way, roughly 3.5 km around the centre |
| Privacy | `user_id` and `is_mine` appear only on the signed-in caller's own trees |

## 3. For developers

- Screen: `lib/features/map/pages/eco_garden_page.dart`, route `/map`.
- Requests: `fetchMapTreesWithStats()` in `lib/features/scanner/data/scanner_repository.dart`.
- The page waits about 650 ms after a pan before it loads more trees and keeps loaded trees by ID, so markers do not flicker or repeat.
- Tiles come from OpenStreetMap through `flutter_map`. Zoom is limited to levels 4 to 20.
- Storage details are in [10 Tree data](10_database_schema_trees.md).
