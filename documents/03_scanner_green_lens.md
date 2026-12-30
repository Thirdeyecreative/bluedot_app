# 03. Green Lens: the Tree Scanner

**Last checked against the code:** 2026-12-30

## In short

Take 1 to 5 clear photos of a **tree**. AI identifies the species, saves the tree to the map and gives you points.

| Result | Points | Saved on the map? |
|---|---|---|
| Species already in the tree directory | **50 XP** | Yes |
| Species new to the directory | **25 XP** | Yes. Very confident matches (70% or more) publish at once; others wait for a team review |
| Same species already tagged within 8 metres | **0 XP** | No. You see the existing tree instead |
| Not a tree, or the AI is less than 50% sure | **0 XP** | No. Try again with clearer photos |

**Tips:** stand close to the tree, turn on precise location, and photograph the leaves, bark and whole tree.

## 1. What happens during a scan

1. The camera opens and collects up to 5 photos.
2. The app gets your GPS position. A missing or mock (fake) location is rejected.
3. Photos and position go to the server. This can take a while; the app waits up to 75 seconds.
4. The server identifies the plant and checks that it is a tree.
5. It looks for the same species within 8 metres. The allowance exists because phone GPS is not exact.
6. A new tree is saved, points are added and the result sheet opens. The tree is **already saved** at this point, even if you close the sheet.

If you are checked in to a GPS-verified drive, an on-site scan during the drive also counts towards your volunteer certificate. See [07 Action Hub](07_action_hub_events.md).

## 2. Endpoints

Both need a signed-in user.

### `POST /api/v1/app/tags/scan`

Multipart form: `lat`, `lng`, `images` (1 to 5 files, up to 10 MB each), plus location evidence such as capture time and accuracy.

```json
{
  "status": "new_tag",
  "message": "Tree tagged successfully! 50 points awarded.",
  "tree_id": "…",
  "volunteer_event_id": null,
  "species_matched": "Azadirachta indica",
  "is_new_species": false,
  "points_awarded": 50,
  "total_points": 1370,
  "plantnet_data": { "score": 0.89 },
  "species": {
    "scientific_name": "Azadirachta indica",
    "local_name": "Neem",
    "co2_offset_factor": 21.77,
    "co2_estimate_status": "estimated",
    "co2_unit": "kg_co2_per_year",
    "fun_facts": ["…"],
    "is_pending_review": false
  },
  "asset_url": "https://…"
}
```

`status` is one of:

| Value | Meaning |
|---|---|
| `new_tag` | A new tree was saved |
| `verified` | This tree was already tagged here; no points |
| `not_identified` | Not confidently identified as a tree; nothing saved |

CO₂ values are estimates. `co2_estimate_status` is `estimated`, `pending_review` or `unavailable`.

### `GET /api/v1/app/tags/history`

Your own scans, newest first. `skip` starts at 0 and `limit` is at most 10. `has_more` tells you if there is another page.

## 3. For developers

| File | Role |
|---|---|
| `lib/features/scanner/pages/green_lens_page.dart` | Scan flow |
| `lib/core/widgets/in_app_camera_page.dart` | Shared camera (also used for site suggestions) |
| `lib/features/scanner/data/scanner_repository.dart` | Server calls |
| `lib/features/scanner/providers/scanner_provider.dart` | Scan state and history |
| `lib/features/scanner/widgets/` | Analysing overlay, result sheet, tree detail sheet |

Tag `status` in the database: `1` approved, `2` waiting for review. The identification services and their order are described in the private [API reference](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/Documentation/Backend_API.md).
