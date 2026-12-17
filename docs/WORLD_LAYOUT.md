# The Waves world layout

World coordinates are metres, with +Y up and normal sea level at y=0. The studio faces +X at spawn. Its right window faces +Z inland along the highway. The left window faces −Z toward the ocean. The default wave travels from −Z toward +Z.

| Feature | Shared world location |
| --- | --- |
| Studio | X and Z each −3 to +3. Carpet y=33.00, ceiling y=36.00, glazing at +X, +Z and −Z. Clear glazing spans y=33.08 to 35.92 |
| Studio spawn | (0.22, 33.91, −1.26) body centre, eye about 1.60 m above carpet |
| Mainland | x=−450 to +413, z=−910 to +508. Ground y=1.75 and local asphalt y=1.87. The river cuts the western waterfront only |
| Modern residential blocks | White towers across the road at (45, −13), (46, 10), (65, 39), and along the inland corridor. Near streets and parks surround the host building |
| Main highway | x=18, y=2.65, z=−351 to +452. Six lanes, median and barriers. Ramps reach transverse collectors at z=−370 and +470 |
| Secondary roads | Longitudinal grid roads flank the highway and share connected transverse collectors on either end. West collector x=−241 and the east collector x=+34 connect city to waterfront |
| Park and foreground | Planted blocks near XZ (−20, −6), smaller trees and planting at streets. Low residential blocks between the glazing and coastal skyline |
| Far city and coastline | Middle-distance blocks lead to 14 coastal towers at z=−891 to −850. Tower bodies are 46–184 m above grade, with mast tips reaching roughly 197 m. Two clusters frame a lower strip from approximately x=−100 to +50 |
| River and bridge | Curves west between z=−910 and −381. The two crossings are at z=−515 and −438 |
| Ship and berth | Hull centre XZ (−396, −624), moored alongside the west bank with an oblique bearing |
| Rooftop | XZ (127, 105), 1,015 m inland. Deck y=33.89, 16.4 × 20.0 m, spawn XZ (126.1, 105.4) facing about 11° west of −Z. Eight authored neighbours on both sides range from roughly 16 to 56 m above sea level. The front lane stays low to preserve the approach view |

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

### Curved western river and vessel

The 30 m mouth at (−282, −910) connects directly to the ocean. The western curve reaches x=−385 at z≈−646, where the channel is 56 m wide, then returns east before the head at z=−381. Bridges and landward road connections cross at z=−515 and −438. The berth is 286 m inland along Z. A segmented quay and floating guides follow the west bank. At the berth the ship is about 14 m from the bank and the bow points about 15.5° east of seaward. The sheltered spawn looks out towards the bend.

The hull is 60.1 × 15.0 m, with three masts, a raised stern and a weathered sheltered deck about 4.63 m above ordinary water. CPU and GPU use the same channel remap with approximate arc length and oblique cross-channel arrival. The remap blends back into the original field at the mouth, inland head and margins.

The oldest studio bearings, highway and inland ground remain fixed. Offset cross streets serve larger blocks on the coast-facing side. The roof access is recessed near the middle of the deck and has low coping.
