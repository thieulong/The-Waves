# The Waves on Mac

Open **Play The Waves.command** in the project root for a 1600 × 900 window. The only installed game is `Builds/Mac/TheWaves.app`. The default Balanced preset lowers TSR history, fog and translucency costs. Opening the app directly uses the game's window settings. The default menu preset is Balanced.

Choose Start, then Apartment, Rooftop or Tall ship. Adjust the settings, scroll for graphics and click Enter world. Manual triggering is the left endpoint of Trigger after. A delay counts simulation seconds from entry or reset. Intensity controls propagation speed from 12.5 to 37.5 m/s. Height scales the sustained surge with the crest. Reset re-arms the delay and preserves the chosen parameters. During an active event reset before changing wave geometry. Water clarity adjusts absorption colours and crest lighting on the opaque ocean.

WASD moves, mouse looks, F recaptures after switching windows, I/J/K/L gives keyboard look. Tab or Escape opens settings in play. H toggles statistics, P pauses simulation, T triggers and R resets. 1, 2 and 3 switch places. V toggles the ship camera. Open Controls on the title screen for the remaining keys.

The keyboard route is Enter, then 1/2/3, then Enter. C opens the tutorial from the title screen and Q quits there. During setup use Z/X for height, A/S for intensity, D to advance the delay by five seconds, V/B for water clarity, G for graphics and F1/F2 for weather and time. These shortcuts only apply inside settings.

## Development

The canonical project is `/Volumes/SSD-250GB/The Waves/TheWaves.uproject`. UE 5.9 and UnrealDDC remain shared siblings. No Godot checkout is needed. Keep RawAssets including the imported asset manifest and harbour material list. Generated caches in Saved and Intermediate are disposable while the editor is closed. The one-off content migration scripts are historical tools. Do not rerun them during normal packaging.

From this folder's parent project root run the following commands.

```bash
cd "/Volumes/SSD-250GB/The Waves"
engine=../UnrealEngine/UE_5.9/Engine/Build/BatchFiles
"$engine/Mac/Build.sh" TheWavesEditor Mac Development -Project="$PWD/TheWaves.uproject"
"$engine/RunUAT.sh" BuildCookRun -project="$PWD/TheWaves.uproject" -noP4 -platform=Mac -clientconfig=Development -cook -allmaps -nocompileeditor -build -stage -pak -utf8output
```

Check for BUILD SUCCESSFUL and verify the signed app in Saved/StagedBuilds/Mac before replacing the bundle under Builds/Mac. Move the entire bundle to avoid mixing pak files across builds. Never archive a second copy under a stage name.

```bash
codesign --verify --deep --strict Builds/Mac/TheWaves.app
Tools/review_coast.sh
BENCH_X=1600 BENCH_Y=900 BENCH_SCALE=80 BENCH_BALANCED=1 BENCH_PLAY=1 TREE_VIEWS=1 STREET_VIEWS=1 DISTRICT_VIEWS=1 FLEET_VIEWS=1 Tools/render_bench.sh full
Tools/vessel_review.sh
```

The movement suite and benchmark use automated input or time stepping. Confirm mouse capture separately in the actual game. Historical paths in COAST.md and CODEX_COMPARISON.md refer to retired packages.
