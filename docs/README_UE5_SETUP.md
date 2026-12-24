# The Waves on Mac

Open **TheWaves.app** at the top level of SSD-250GB. The default Balanced preset lowers TSR history, fog and translucency costs. Opening the app directly uses the game's window settings. The default menu preset is Balanced.

Choose Start, then Apartment, Rooftop or Ship. Select Wave, Weather or Playback & graphics to adjust the settings and click Enter world. The active option is gold. Hover changes the lettering to sea green. During play, Escape opens settings. Quit resets the event and returns to the main menu. Quit on the title screen closes the game. Manual triggering is the left endpoint of Trigger after. A delay counts simulation seconds from entry or reset. Speed ranges from 12.5 to 37.5 m/s. Breaking force changes how sharply the front rises and curls. Height ranges from 10 to 100 m and sustained surge scales with height. Above 40 m the apartment can flood. Small crests may stay below the roof. Reset re-arms the delay and preserves the chosen parameters. During an active event reset before changing wave geometry. Water opacity controls apparent murkiness through absorption colour and crest lighting. The surface stays opaque.

WASD moves, mouse looks, F recaptures after switching windows, I/J/K/L gives keyboard look. Tab or Escape opens settings in play. H toggles statistics, P pauses simulation, T triggers and R resets. 1, 2 and 3 switch places. V toggles the ship camera. Open Controls on the title screen for the remaining keys.

The keyboard route is Enter, then 1/2/3, then Enter. C opens the tutorial from the title screen and Q quits there. During setup use Z/X for height, A/S for speed, D to advance the delay by five seconds, V/B for more or less murkiness, G for graphics and F1/F2 for weather and time. These shortcuts only apply inside settings.

## Development

The canonical project is `/Volumes/SSD-250GB/The Waves/TheWaves.uproject`. UE 5.9 and UnrealDDC remain shared siblings. No Godot checkout is needed. Keep RawAssets including the imported asset manifest and harbour material list. Generated caches in Saved and Intermediate are disposable while the editor is closed. The one-off content migration scripts are historical tools. Do not rerun them during normal packaging.

From this folder's parent project root run the following commands.

```bash
cd "/Volumes/SSD-250GB/The Waves"
engine=../UnrealEngine/UE_5.9/Engine/Build/BatchFiles
"$engine/Mac/Build.sh" TheWavesEditor Mac Development -Project="$PWD/TheWaves.uproject"
"$engine/RunUAT.sh" BuildCookRun -project="$PWD/TheWaves.uproject" -noP4 -platform=Mac -clientconfig=Development -cook -allmaps -nocompileeditor -build -stage -pak -utf8output
```

After BUILD SUCCESSFUL, run the installer below. It checks the package and signature, moves the previous game and Xcode compiler bundle to Trash, and promotes the staged app to the single playable location. Run it only after packaging finishes and the game has closed.

```bash
Tools/install_mac.sh
codesign --verify --deep --strict ../TheWaves.app
Tools/review_coast.sh
BENCH_X=1600 BENCH_Y=900 BENCH_SCALE=80 BENCH_BALANCED=1 BENCH_PLAY=1 TREE_VIEWS=1 STREET_VIEWS=1 DISTRICT_VIEWS=1 FLEET_VIEWS=1 Tools/render_bench.sh full
Tools/vessel_review.sh
```

The movement suite and benchmark use automated input or time stepping. Confirm mouse capture separately in the actual game. Historical paths in COAST.md and CODEX_COMPARISON.md refer to retired packages.


## Stage 13 presentation checks

The packaged review opens Controls, returns with Back and exercises real Slate button callbacks with SimulateClick and saves the scenario picker, three setup tabs, in-game settings and return to title under Saved/Comparison/Coast. Run with RENDER_APP=Saved/StagedBuilds/Mac/TheWaves.app to check a staged build after signing. The mouse pointer and OS focus still require a separate manual check.

The full benchmark captures the 17:00 clear 64 m title pose at view 13. Views 24–27 repeat one downward camera angle to catch any recurrence of overlapping floor surfaces. Keep the concrete host below the carpet and the independent walkable collider at 33 m. The runtime correction only applies to the original cooked tower dimensions.

Content/Slate includes the gameplay still, Caveat Brush and Alegreya Sans with their SIL Open Font Licenses. Keep all five files staged. Icons/The-Waves.png is the supplied artwork. The macOS asset catalogue contains the transparent framed adaptation.
