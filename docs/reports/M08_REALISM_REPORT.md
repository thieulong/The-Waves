# M08 realism report

M08 is in progress. M07 (`e75c96e`) is the accepted baseline. Capture comparisons and full play-through review are scheduled for M08.6.

## Geography

Checkpoint `13dff80` moved the existing ship to the west bank, increased the channel excursion from 65 to 103 m, added rooftop neighbours and clustered the 46–184 m coastal towers around a low approach corridor. It retained the apartment’s 910 m inland placement, six-lane highway and established weather and observation coordinates. The active wave is shared across perspectives. Its channel remapping estimates arc length and steering with an analytic field. [World geometry](../WORLD_LAYOUT.md)

Apartment, rooftop, ship and unified checks passed headlessly and in Forward+ on Metal. The routed GPU elevation passed the berth sampler check and measured hull crest age was 55.87 s. Rendered 1280 × 720 inspection confirmed the west-bank hull alignment, the approach gap and varied rooftop layers. The shoreline remains a piecewise planar mesh.

- [Coastal approach](../../reports-local/m08/27-wave-between-coastal-towers.png)
- [Rooftop neighbours](../../reports-local/m08/25-rooftop-neighbours.png)
- [River plan](../../reports-local/m08/24-curved-river-plan.png)
- [West-bank berth](../../reports-local/m08/01-wooden-ship-and-river.png)

## Environment assets

Thirteen verified CC0 maps are active across the apartment, city, roof and ship. The project retains precise source and imported sizes, colour space and map usage in the [asset register](../ASSETS.md). Curved hull panels and deck details preserve the established observer constraints. Fine bedding folds and instanced irregular foliage now contribute geometry and material response at the authored cameras. [Environment captures](../../reports-local/m08/environment/)
