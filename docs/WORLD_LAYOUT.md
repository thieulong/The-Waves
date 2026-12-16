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
| Future ship berth | Near XZ (−271, −856), at the east bank about 54 m inland from the river mouth |
| Rooftop reservation | XZ (127, 105), about 1,015 m inland from the coast, near the older commercial neighbourhood |

The studio shares a 40 m crest, 33.93 m surge, 65 s hold and 120 s recession. The configuration uses the same evaluator as the laboratory’s 24 m crest and 17 m surge. The shared event reaches the coast before the inland city. Ordinary swell stays below grade, and the visible water rises over the same opaque terrain during the event.

[Top-down rendered city](../reports-local/m04_1/20-full-top-down.png). +X is right and +Z is down. The development overhead pose suspends atmospheric haze.

```mermaid
flowchart TB
    Sea["−Z · Open ocean"]
    Shore["z=−910 · Coast and far skyline"]
    Berth["West river mouth · Future berth"]
    Districts["Middle-distance city · Parks and collectors"]
    Studio["Level-11 apartment · x=0"]
    Highway["Highway · x=18"]
    Roof["Rooftop reservation · (127, 105)"]
    Sea --> Shore --> Districts --> Studio
    Shore --- Berth
    Studio --- Highway --- Roof
```
