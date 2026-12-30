# 10. How Tree Data Is Stored

**Last checked against the code:** 2026-12-30

## In short

- Every **species** is stored once, like an entry in an encyclopedia.
- Every **scan** is a separate record that points to a species and a place.
- So a thousand Neem scans share one Neem entry.
- The same species within 8 metres is treated as the same tree, so it is not saved twice.

## 1. Tables

```mermaid
erDiagram
    app_users ||--o{ tagged_trees : "scans"
    tree_species ||--o{ tagged_trees : "is the species of"
    events ||--o{ tagged_trees : "may be credited with"
    app_users ||--o{ user_tree_allocations : "receives"
    plantation_sites ||--o{ user_tree_allocations : "contains"
    tree_species ||--o{ user_tree_allocations : "is the species of"
    plantation_sites ||--o{ events : "hosts"
```

### `tree_species`: the encyclopedia

| Column | Meaning |
|---|---|
| `scientific_name`, `local_name` | Names |
| `family`, `native_region`, `description` | Botanical details |
| `location` | `Indian` or `Others`. Controls directory order |
| `co2_offset_factor` | Estimated kg of CO₂ per year |
| `growth_time_years` | Estimated years to maturity |
| `image_urls`, `fun_facts` | Photos, and facts stored as `{"facts": ["…"]}` |
| `status` | `1` published, `2` waiting for review, `0` removed |

### `tagged_trees`: scans

| Column | Meaning |
|---|---|
| `user_id` | Who scanned it. Never shown to other people on the map |
| `species_id` | Link to the species |
| `volunteer_event_id` | Set when the scan counts for a GPS-verified drive |
| `location_coords` | Map point (longitude, latitude) |
| `image_url`, `image_urls` | First photo and all photos |
| `plantnet_data` | Full identification result. The name is historical; it holds results from any AI provider |
| `tagged_at` | Scan time |
| `status` | `1` approved, `2` waiting for review |

### `plantation_sites` and `user_tree_allocations`

`plantation_sites` stores places with a boundary and a tree total. The API recalculates that total from the site's active events; it does not come from scans. `user_tree_allocations` links people to trees at a site.

## 2. What happens to a scan

| Situation | Saved? | XP |
|---|---|---|
| Not a tree, or below 50% confidence | No | 0 |
| Same species within 8 m | No, the existing tree is returned | 0 |
| Published species, new spot | Yes, approved | 50 |
| New or unpublished species, 70% or more | Yes, species and tag published | 25 |
| New or unpublished species, below 70% | Yes, waiting for review | 25 |

A different species at the same spot is a separate tree.

The distance check runs in PostGIS, the map extension for PostgreSQL:

```python
func.ST_DWithin(
    func.Geography(TaggedTree.location_coords),
    func.Geography(func.ST_GeomFromText(point_wkt, 4326)),
    8,  # metres
)
```

## 3. New species

When a scan finds an unknown species, the server creates the entry with the AI's name, family and facts, fills gaps from open botanical data when it answers quickly, and adds a starting CO₂ estimate. Admins can correct it under Operations.

## 4. Changing the database

The database is changed only through Alembic migrations in the private API repository, never by editing tables by hand. See the [API README](https://github.com/Thirdeyecreative/bluedot_apis/blob/main/README.md).
