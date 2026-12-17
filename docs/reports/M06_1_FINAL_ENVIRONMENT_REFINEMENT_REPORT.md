# M06.1 · Final environment refinement

The canonical city, roof, weather and vessel replace their earlier active arrangements. Accepted M06 remains available at `143da8b` for comparison.

- Removed approximately 25% of modelled secondary-road length in the apartment district by dropping redundant longitudinal axes and combining transverse blocks. Offset the eastern and western cross streets. The six-lane highway, two end collectors, planted corridors and 910 m dry urban separation remain. Larger plots add denser groups of buildings and planted areas.
- Moved the roof opening closer to centre. The dark red rails project 0.33 m instead of 0.77 m. The fixed physical boundary is concealed by the retained low access surround. The ladder remains attached into the lower recess. The dark concrete and film mask remain active.
- Added a cloudy 6 PM preset with dimmer sun, stronger default wind, synchronized reflection and restrained procedural rain. The apartment uses exterior pane droplets and no direct rain veil. The roof is exposed, while the ship camera receives reduced rain under its shelter. Rain wetness is independent of tsunami wash. A single generated rain loop changes level and tone for each location.
- Curved the river westwards with a 30 m entrance and approximately 54–56 m around the relocated berth. The bow looks across low riverside buildings towards the bend. The timber hull now spans about 60.1 × 15.0 m, with three masts, secured canvas, rigging, raised stern and traditional windows. The lower safe deck is the playable area. The staircase and cabin details establish the raised stern visually.
- Routed the shared crest near the channel with a smooth remap of its spatial sample. This varies arrival and local direction without summing two waves. The shape and clock stay shared. The outlying city uses the original field and the elevated surge transitions across the banks. This is a procedural propagation approximation without solved currents or conservation. An isolated guided front can still be difficult to distinguish after the city floods.

Paul’s referenced photograph was not present among the supplied files for this turn. The vessel follows the written historical tall-ship specification.

## Validation

The numerical ship crest is 56.90 s, and the default sweep reached 43.70 m deck elevation. Metal sampled 39.27 m in the bend against the CPU’s 39.29 m. At 8× the protected observer rose about 34.11 m with 0.028 m drift in deck coordinates. The apartment suite retained 29.9% sustained window coverage and the rooftop suite retained its existing location, dry observation and rise envelope. Headless and native Metal tests cover all six existing suites, the curved river, weather shelter and terrain, and the changed deck.
 
[Current city, ladder, shelter and river captures](../../reports-local/m06_1). Compare the matched window images with `reports-local/m04_1/03-front-window.png`, `04-highway-window.png` and `05-ocean-window.png`. The M05.1 ladder comparison is `reports-local/m05_1/06-red-access-ladder.png`. The M06.1 captures use deterministic poses. See the M07 report for direct play, timings and consolidated evidence.

```sh
./'Launch Dream Simulator.command' --ship
./tools/test_ship.sh --graphical
./'Launch Dream Simulator.command' --resolution 1152x648 --script res://tools/ship_evidence.gd
```
