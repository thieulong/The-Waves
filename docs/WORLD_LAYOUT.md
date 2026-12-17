# The Waves world layout

World coordinates are metres, with +Y up and normal sea level at y=0. The studio faces +X at spawn. Its right window faces +Z inland along the highway. The left window faces −Z toward the ocean. The default wave travels from −Z toward +Z.

| Feature | Shared world location |
| --- | --- |
| Studio | X and Z each −3 to +3. Carpet y=33.00, ceiling y=36.00, glazing at +X, +Z and −Z. Clear glazing spans y=33.08 to 35.92 |
| Studio spawn | (0.22, 33.91, −1.26) body centre, eye about 1.60 m above carpet |
| Mainland | x≈−410 to +413, z=−910 to +508. Ground y=1.75 and local asphalt y=1.87. The river cuts the western waterfront only |
| Modern residential blocks | White towers across the road at (45, −13), (46, 10), (65, 39), and along the inland corridor. Near streets and parks surround the host building |
| Main highway | x=18, y=2.65, z=−351 to +452. Six lanes, median and barriers. Ramps reach transverse collectors at z=−370 and +470 |
| Secondary roads | Longitudinal grid roads flank the highway and share connected transverse collectors on either end. West collector x=−241 and the east collector x=+34 connect city to waterfront |
| Park and foreground | Planted blocks near XZ (−20, −6), smaller trees and planting at streets. Low residential blocks between the glazing and coastal skyline |
| Far city and coastline | Middle-distance residential and commercial blocks lead to port-side development at z≈−840 and the coast at −910. A low coastal park band west of the sight axis gives the sea a gap between taller groups |
| River and bridge | x=−297 to −267 from z=−910 to −381. Two crossings at z≈−766 and −575. The port and river mouth empty directly into the ocean |
| Ship and berth | Hull centre XZ (−281.2, −856), bow towards −Z. The east landing is near (−271, −856), 54 m inland from the river mouth. Floating guides sit between the starboard side and quay |
| Rooftop | XZ (127, 105), 1,015 m inland. Deck y=33.89, 16.4 × 20.0 m, spawn XZ (126.1, 105.4) facing about 11° west of −Z. Older buildings to the east and southeast include a roughly 45 m slab |

The studio shares a 40 m crest, 33.93 m surge, 65 s hold and 120 s recession. The configuration uses the same evaluator as the laboratory’s 24 m crest and 17 m surge. The shared event reaches the coast before the inland city. Ordinary swell stays below grade, and the visible water rises over the same opaque terrain during the event.

[Top-down rendered city](../reports-local/m04_1/20-full-top-down.png). +X is right and +Z is down. The development overhead pose suspends atmospheric haze.

```mermaid
flowchart TB
    Sea["−Z · Open ocean"]
    Shore["z=−910 · Coast and far skyline"]
    Berth["West river mouth · The Ship"]
    Districts["Middle-distance city · Parks and collectors"]
    Studio["Level-11 apartment · x=0"]
    Highway["Highway · x=18"]
    Roof["33.89 m rooftop · (127, 105)"]
    Sea --> Shore --> Districts --> Studio
    Shore --- Berth
    Studio --- Highway --- Roof
```

### Rooftop layout

Local −Z is the framed view towards the distant coast. The wave arrives at the ocean-facing parapet first under the default heading.

```text
                      −Z · ocean and city
             x=118.8                       x=135.2
z=95         ┌─ drains ───── observation ─────────┐
             │                                   │
             │     shallow wash at crest          │
             │                           vent    │
z=105        │          spawn ↖                  │
             │  AC units                ┌──────┐ │
             │  and service pipe        │stairs│ │
z=115        └─ drains ─────────────────┴──────┴─┘
                  +Z · housing and inland streets
```

The eye is approximately y=35.49 m. The sampled crest at the roof centre is 41.49 m near event age 83.73 s, and its measured sustained mean is 33.93 m. The 40 m value is the shared reference calibration at (0, 0). See the [roof and neighbours](../reports-local/m05/14-rooftop-site-and-taller-neighbours.png).

### M05.1 green corridors and roof access

The local longitudinal corridors at x=−10 and +34 now carry pedestrian paths, planted spaces and cottages between the z=−370 and +470 collectors. The end collectors, coastal grid and main highway retain their road geometry. A guarded ladder shaft is on the east side of the rooftop walking area beside the stairwell.

### M06 vessel and west river

The ship spans about 50.5 m along Z and 13.4 m across X. The hull keel is 7.95 m below the deck. The ordinary deck is about 4.63 m above the water. Pavilion cross-beams are about 4.9 m above the deck, with open sides and rails. The first-person berth spawn is about 1.60 m above deck, facing −Z. The bank-to-bank width is 30 m. The bow sits about 29 m from the river mouth at z=−910, and the closest road bridge is inland at z=−766.

```text
                              −Z · harbour and ocean
                                       ↑ bow
west bank x=−297      port channel     ╱ ╲     starboard channel      east bank x=−267
                                     ┌─────┐
                                     │open │ ═ floating guides ═ east landing
                                     │ deck│
                                     └─────┘
                                   x=−281.2
                               +Z · river and bridge
```

The rolling and pitching deck rises and falls on a fixed X/Z mooring. Two short arms join the hull to nearby floating guides, so all visible linkage moves vertically with it. Staged shore evidence is under `reports-local/m06/`.
