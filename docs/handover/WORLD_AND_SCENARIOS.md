# World and scenarios

**Applies to source commit `fc88679`.** World units are metres. X runs across the coast, Y is up, Z grows inland. Normal sea level is y=0 and the default crest moves from −Z toward +Z. The studio faces +X. [Accepted geography](../WORLD_LAYOUT.md) · [Layout constants](../../dreams/the_waves/city/coastal_layout.gd) · [Creative direction](CREATIVE_VISION.md)

```mermaid
flowchart TB
  Ocean["Open ocean · −Z"] --> Shore["Coast z=−910 · tall tower groups"]
  Shore --> Lower["Low opening near x=−100 to +50"]
  Shore --> River["Western mouth (−282,−910)"]
  River --> Ship["Ship on west bank (−396,−624)"]
  Ship --> Bridges["Bridges at z=−515 and −438"]
  Lower --> District["Middle city, parks, frontage and streets"]
  Bridges --> District
  District --> Studio["Studio near (0,0) · level 11"]
  Studio --- Road["Raised six-lane highway x=18"]
  Road --- Roof["Roof (127,105) · y=33.89"]
  Road --> Inland["Collectors, corridors and inland housing"]
```

## Geography

| Feature | Implemented geometry and direction |
| --- | --- |
| Mainland | Approximately x=−450 to +413 and z=−910 to +508. Ground top y=1.75 and local road surface y=1.87. Contiguous opaque ground creates the ordinary shoreline, opens the western channel and supports continuous flood rendering above it. |
| Coastal skyline | Fourteen tower anchors at z=−891 to −850. Bodies stand 46–184 m above grade, with individual roof structures above. A lower x≈−100 to +50 foreground opening protects the long crest sightline. Mix towers with older lower city blocks and waterfront promenades. |
| Harbour and river | The open ocean feeds the western mouth at (−282,−910). For normalized reach `u=(z+910)/529`, the centre is `−282−103 sin(πu)` and the half-width is `15+13 sin²(πu)`. The bend reaches x≈−385 around z=−646. The channel narrows and returns east toward its head at z=−381. Sloped banks, quay, cross streets and bridges at z=−515 and −438 read as one coastline. |
| Highway | x=18, y=2.65, z=−351 to +452. Six traffic lanes in a 22 m cross section with median and barriers. End ramps meet the z=−370 and +470 transverse collectors, which preserve city connectivity. Highway traffic stops and disappears as shared water rises, then stays absent until reset. |
| Secondary routes | Connected longitudinal and transverse streets flank the highway. The western collector x=−241 and eastern axis x=34 lead toward the waterfront. Portions between the central end collectors on x=−10 and +34 are planted pedestrian corridors, while their end links remain. |
| Districts | White modern towers across the highway near (45,−13), (46,10) and (65,39), older concrete and shopfront modules toward the waterfront, gardens and park near (−20,−6), planted paths and the adjacent rooftop neighbourhood. Eight authored roof neighbours occupy both flanks, with tops approximately 16–56 m above sea level. |

[coastal_blockout.gd](../../dreams/the_waves/city/coastal_blockout.gd) instantiates the base highway, towers, material batches and traffic. [living_districts.gd](../../dreams/the_waves/city/living_districts.gd) builds green corridors, riverbanks, local streets and bridges, shopfronts and coastal towers. Small modules use reusable procedural shapes. Tall or distant density favors silhouettes and aggregate façade detail. The shoreline and city extent do not translate when the camera changes. The river's Z arc-length approximation and cross-channel term turn the apparent water front without creating a second wave.

## Apartment

The square walkable interior spans x/z ±3, with carpet y=33.0, ceiling y=36.0 and glazing y=33.08–35.92. Spawn is body centre (0.22, 33.91, −1.26), with eye near y=34.61 and a slight downward pitch. The bed extends from the solid west wall toward the room centre. The opposite furniture and everyday articles frame views without changing safety. Floor, walls and glazing boundaries contain the capsule. The front +X windows face white towers across the highway. The right +Z follows the highway inland. The left −Z sees roofs, vegetation, bridge and the distant crest corridor.

The dark carpet, folded duvet, timber furniture and dark metal frames use authored meshes and PBR detail. The closed room uses exterior rain marks, reduced filtered wind and rain, distant city beds and local window drama. Exterior water passes the glass while an ocean mask protects the interior. Broadly 29.9% mean sustained coverage was verified at the default hold. See [ApartmentLayout](../../dreams/the_waves/apartment/apartment_layout.gd), [room geometry](../../dreams/the_waves/apartment/studio_geometry.gd) and [glass effects](../../dreams/the_waves/apartment/glass_interaction.gd).

## Rooftop

Basis centre XZ (127,105), deck y=33.89, deck footprint 16.4 × 20 m. Spawn body XZ (126.1,105.4) and y=34.80. Eye is near y=35.50. The view starts roughly 11° west of −Z. Parapets protect the deck perimeter. Vents, weathered concrete, service pipes, drains and a stairwell compose the walking zone. Near the middle beside the stairwell, a 1.60 × 2.24 m opening contains a dark-red ladder with low coping and a guarded shaft about 2.9 m deep. The guard is fixed collision. View alignment leaves the seaward approach between tall neighbours, with flooded streets visible all around.

The roof is exposed to rain, wind and close wash audio. The shared crest reaches the roof's vicinity at about 84 s. A shallow film and retained damp response communicate overflow and recession. Exterior angles can reveal a depression where the local water surface is capped. See [roof geometry and wash](../../dreams/the_waves/rooftop/roof_observation.gd).

## Ship

Centre XZ (−396,−624), yaw −0.27 rad with bow about 15.5° east of directly seaward. The hull is approximately 60.1 × 15.0 m with a bowsprit extending beyond the hull, a raised stern and an open central pavilion. The three masts are at local Z −18.2, −0.65 and +15.5, with tops at about 21.0, 26.5 and 19.2 m above deck. The normal deck is about y=4.63 above water, plus ordinary swell. Guide arms and floats meet the segmented quay on the west side. The spawn uses deck-local (0.40,0.97,−1.15), with an upright camera looking roughly toward −Z and a slight downward tilt.

The playable portion spans the sheltered deck and open foredeck inside rail, end and column collision. Some finer bow and stern features are visible beyond the safe walking bounds. The wave moves under and around the vessel, with lateral impact at the bend, deck wash, contact foam and directional spray. The mast, hull and platform respond even when the player is elsewhere. The open deck and pavilion vary the visible rain and environmental filtering. Rigging, timber and hull sounds are distinct. Stylised repeating planks, simplified rigging and limited deck film remain. See [ship build](../../dreams/the_waves/ship/ship_geometry.gd) and [ship physics](../../dreams/the_waves/ship/ship_observation.gd).

Before refining an environment, confirm north/south bearings, highway and river coordinates, collision edges and sightline openings. Preserve the exact structural masks or update and revalidate their paired CPU and GPU consumers. Test ordinary, arrival, surge, recession and reset with the same camera landmarks. Additional scene detail should remain modular and viewpoint-aware. [Verification](PERFORMANCE_AND_VALIDATION.md)
