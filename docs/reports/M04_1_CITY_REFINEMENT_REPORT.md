# M04.1 · Continuous coastal city

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

The level-11 studio now sits inside a continuous mainland, with the coast 910 m away along its existing −Z view. The ordinary sea no longer divides the roads and the host building from surrounding blocks. The river now cuts the western waterfront from z=−910 to −381. It connects directly to the harbour and keeps a future berth near (−271, −856). The east-facing front and +Z highway bearings stay in place. [World layout and diagram](../WORLD_LAYOUT.md)

## Implementation and validation

- The former parcels had inconsistent top heights and separated road endpoints. The mainland is three edge-matched volumes with a uniform y=1.75 top. This sits above the conservative maximum ordinary swell of 1.67 m. Opaque geometry hides ordinary water across the mainland. When the shared event rises above the terrain, the same continuous ocean surface becomes visible over roads and around buildings.
- Local roads are made of joined intersection squares and adjacent spans at y=1.87. Each block has a pavement perimeter. The raised six-lane highway extends toward the shore and joins transverse collectors on grade-matched ramps at either end. The tests sweep the principal streets for connectivity, check for overlapping asphalt, and sample the mainland and river.
- Varied residential blocks, an older storefront district, parks, benches, planted streets and lower coastal gardens fill the view. The distant skyline uses simpler roof silhouettes and window bands. Existing city materials and instancing were reused.
- The shared elevation sampler first exceeded street grade at 40.5 s at the coast, 59.0 s mid-city and 76.5 s at the apartment. Level 11 and the 40 m crest, 33.93 m surge, 65 s hold and 120 s recession are retained. Sustained glazing averaged 29.9% with a 12.4–50.8% sample range. Metal rendered carpet at all three dry-room sample heights. The wet highway emptied and reset restored its original traffic.

## Review evidence

| Evidence | Local files |
| --- | --- |
| Matched geography before and after | `reports-local/m04/03-front-window.png`, `04-highway-window.png`, `05-ocean-window.png` and the matching views in `reports-local/m04_1/` |
| Mainland, roads and parks | `m04_1/20-full-top-down.png`, `21-park-and-housing.png`, `22-commercial-street.png`, `27-dry-land-under-studio.png` |
| Harbour, coast and progression | `m04_1/23-river-and-harbour.png`, `24-ordinary-coast.png`, `25-coastal-arrival.png`, `26-progressive-urban-flooding.png`, `28-distant-coast-from-studio.png`, `29-wave-beyond-city.png` |
| Apartment and aftermath | `m04_1/08-initial-glass-impact.png`, `10-sustained-waterline.png`, `12-dry-interior-at-crest.png`, `14-empty-post-event-highway.png` |

In the native Metal playtest I captured the pointer, walked to the front-left glazing, triggered and paused the event, opened the water controls and reset the apartment. The full event, ground and other bearings were reviewed using graphical tests and authored camera poses. The matched apartment bearings, street, coastal and overhead views are deterministic development camera readbacks. The coast is a narrow strip through the left glazing. From other angles the intervening skyline hides parts of it. Ground zones are intentionally flat, the road network is a simplified grid and the wave height field approximates inundation without modelling horizontal flow or building-driven currents.

## Performance and storage

The M3 Pro ran High quality with Forward+ / Metal 4.0 at actual 1920 × 1080. The uncapped sample across ten cases measured 122.1–134.3 FPS, with a 9.38–9.84 ms frame p95 and 6.34–8.20 ms GPU medians. Compared with M04, the left ordinary view rose from 5.21 to 6.82 ms GPU median and the ordinary highway from 7.39 to 8.20 ms. Those are the largest visible changes among the principal dry window views. The V-Sync run remained close to the 120 Hz display mode. All four regression suites passed both headlessly and on Metal. The raw logs are in `reports-local/m04_1/`.

The complete measured footprint was about 226 MiB including the engine, imports, prior evidence and project-owned external runtime files. This stage reused existing assets and required no new dependency.

## Reproduction

```sh
./'Launch Dream Simulator.command'
./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/apartment_evidence.gd
./tools/test_foundation.sh --graphical
./tools/test_ocean.sh --graphical
./tools/test_tsunami.sh --graphical
./tools/test_apartment.sh --graphical
./tools/disk_usage.sh
```

M04.1 is a separate local commit above accepted M04. Run `git log -1 -- docs/reports/M04_1_CITY_REFINEMENT_REPORT.md` to identify the revision containing this report.
