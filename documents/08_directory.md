# 08. Tree Directory

**Last checked against the code:** 2026-12-30

## In short

The directory is BlueDot's tree encyclopedia. Browse or search by common name, scientific name, family or native region. Each page shows photos, facts and an estimate of the CO₂ the tree absorbs. Trees native to India are listed first, then others, both in alphabetical order.

Only approved species appear. A species found through a scan appears straight away if the AI was at least 70% sure; otherwise the team reviews it first.

## 1. Endpoints

Neither needs sign-in.

| Method | Endpoint | Notes |
|---|---|---|
| `GET` | `/api/v1/app/directory` | `limit` (default 30), `offset`, `search`, `location` (`Indian` or `Others`) |
| `GET` | `/api/v1/app/directory/{species_id}` | One species |

When `search` is used, the server returns up to 500 matches in one response, with names that start with your text first.

```json
{
  "data": [
    {
      "id": "…",
      "scientific_name": "Azadirachta indica",
      "local_name": "Neem",
      "co2_offset_factor": 21.77,
      "growth_time_years": 15,
      "fun_facts": ["…"],
      "image_urls": ["https://…"],
      "description": "…",
      "family": "Meliaceae",
      "native_region": "Indian Subcontinent",
      "location": "Indian"
    }
  ],
  "pagination": { "total": 142, "limit": 30, "offset": 0, "is_search": false, "location": null }
}
```

`co2_offset_factor` is an estimate in kilograms of CO₂ per year.

## 2. For developers

- Screens: `directory_page.dart` and `species_detail_page.dart` in `lib/features/directory/pages/`.
- State: `providers/directory_provider.dart` (`searchQueryProvider`, `speciesListProvider`, `speciesDetailProvider`, `isFetchingMoreProvider`).
- Admins add, edit and hide species in the admin panel under Operations. Hidden species stay linked to trees already tagged.
