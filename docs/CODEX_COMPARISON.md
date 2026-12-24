# The Waves engine comparison and UE5 review build (historical notes)

Use [the current setup guide](README_UE5_SETUP.md) for Stage 9 and later. Older installation and backup paths below have been retired.

## References

I inspected the accepted Godot project at commit `9f611e6` (M13), the original Antigravity UE 5.9 project and native Mac app on the SSD, and Antigravity’s `docs/CODEX_UE5_HANDOVER.md`. The original Antigravity stills use editor SceneCapture cameras. They are useful for evaluating assets but cannot establish what a player sees or whether the player can move. The original package booted through its Metal game executable. Its startup log showed vehicle material fallbacks for instanced meshes. The review also exposed a shared surface shader falling back to Unreal’s checkerboard. The rebuild now preserves material collection parameter IDs so the existing road, carpet, wood and plaster shaders keep their wetness binding.

This review is an isolated copy of the UE project. Keep the accepted Godot project and the original Antigravity package available for comparison. Use the verified Development Mac app at `Builds/Polished/Mac/TheWaves.app` in this copy. The original UE project has no Git metadata, so there is no branch or revision to merge from this copy.

## What changed

| Area | Review changes | Remaining scope |
| --- | --- | --- |
| Apartment | Consolidated the visible flooring on dark carpet, revised the spawn and walking clearances, removed the lounge chair and boots, reduced bright emitters, and kept the bed and TV cabinet as the room’s focal points. A few small books, clothing and shoes add lived-in detail. | The finish still reads brighter and flatter than the Godot room. Lighting and furniture are the most visible remaining differences. |
| Rooftop | The ladder terminates at the shaft opening, two full-size AC units sit together on a plinth, and the service equipment occupies one zone. Perimeter collision contains the player near the parapet. | The rooftop safety footprint visually attenuates extreme crest height locally. It is an artistic treatment around the protected play area. |
| Ship | Moved the imported render hull relative to the walkable deck, hid intrusive interior pieces, revised the starting view, and added an open timber shelter and rail details. Character movement uses the heaving deck as its floor. | The ordinary foredeck view shows the horizon and rigging. The leading surge can still fill the camera with water even when the player remains grounded. The vessel has its own silhouette and rigging. |
| Wave | Reduced displaced-surface folding and excessive cyan glow, tightened the crest foam band, and kept spray and mist on the existing lightweight effects path. The traffic and vessel still sample the original simulated water. | The rendered surface is driven by a height field with procedural distortion and particles. The roof capture shows a continuous crest, but its foam still reads like a pattern painted on the surface. The port needs a dedicated breaking crest and wind-driven spray pass to approximate a curling, aerated body of water. There is no volumetric fluid solver. |
| City | Repaired body triangle winding on the three traffic meshes and rebound the vehicle materials for instancing. Added lane markings and reduced emissive glare. Road wetness follows sampled inundation near the main road. Existing tree placements are retained. Clear daylight scene captures show vehicle bodies and trees. The package still reports one SUV material fallback. The sedan and van each resolve all seven instanced material slots. | Wetness is a shared material response keyed from one road sample, so side streets cannot independently dry or flood. Lighting and asset variation remain limited. The city still needs authored commercial frontage, street trees, signage, and a broader building kit for the realism target. |
| Movement | Replaced duplicate movement and frequent position writes with Unreal CharacterMovement floor handling. Updated the apartment spawn, roof containment, and moving deck attachment. | The scripted run covers representative forward walking and staged crest conditions. Full routes, sprint, jump, mouse look, and creative feel require manual play. |

## Reproduce on this Mac

Run from the root of this review project. Rebuilding the source assets overwrites this copy’s generated assets and map. Keep the copied `Saved/Logs/import_assets_report.json` with the project because the world builder uses it to locate the imported assets.

```bash
engine=/Volumes/SSD-250GB/UnrealEngine/UE_5.9
export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC

python3 Tools/arch_gen/generate_arch_meshes.py
"$engine/Engine/Binaries/Mac/UnrealEditor-Cmd" "$PWD/TheWaves.uproject" \
  "-ExecutePythonScript=$PWD/Tools/ue5_scripts/rebuild_review_assets.py" \
  -stdout -unattended -nop4 -nosplash -NoSound

"$engine/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun \
  "-project=$PWD/TheWaves.uproject" -noP4 -platform=Mac -clientconfig=Development \
  -cook -allmaps -build -stage -pak -utf8output

codesign --verify --deep --strict Saved/StagedBuilds/Mac/TheWaves.app
./Saved/StagedBuilds/Mac/TheWaves.app/Contents/MacOS/TheWaves \
  -windowed -ResX=1280 -ResY=720 -NoSplash -stdout -FullStdOutLogOutput \
  -WavesPlayabilityReview > Saved/Logs/Codex-polished-playability.txt 2>&1
rg '\[WavesReview\] RESULT PASS' Saved/Logs/Codex-polished-playability.txt
```

The opt-in Development test in `Source/TheWaves/Player/TheWavesPlayerController.cpp` asks the actual viewport for PNGs and routes synthetic W input through the player controller. It logs one `[WavesReview]` line per scenario and prints `[WavesReview] RESULT PASS` only when all checks succeed. Read that marker for CI because the Mac platform’s graceful exit does not propagate a test failure as a shell status. Ship walking distance is measured in deck coordinates to distinguish input from vessel motion. The runner reports its PNG directory on startup. On this signed Mac build, the sandbox restricts writes to its own user data paths. The normal game starts without the test flag. In the normal game, **1**, **2** and **3** switch perspectives, **WASD** moves, **T** triggers the tsunami, and **R** resets.

The Godot reference uses the original visual tool.

```bash
cd /Users/thieulong/Personal/The-Waves
for perspective in apartment rooftop ship; do
  ./tools/visual_review.sh "$perspective" --resolution 1280x720 --quality high --stills-only
done
```

The Godot tool writes five phase stills per location under `reports-local/visual-review/`. Selected comparison images are under `Saved/Comparison/Godot/` in this UE review copy.

The first packaging pass in this review preserved an existing `Binaries/Mac/TheWaves.app` from the cloned project. The archive step produced that app with a new executable and the previous game data. The staged app had the newly cooked container. I verified the staged bundle and copied it to `Builds/Polished/Mac`. The updated container begins with SHA-256 `450a4b357a4b` and the original begins with `9bb6ca5f90d5`.

The editor-only `Tools/ue5_scripts/capture_review.py` also rendered ten 1920×1080 composition checks to `Saved/ReviewCaptures/`, including the ordinary highway and sustained surge. Those fixed views do not advance traffic through the event. The live movement check uses a different capture path.

## Verification

The signed arm64 Mac package ran the five forward-movement cases at 1280×720 using Metal and the High preset. The test logs the initial collision floor and unobstructed capsule sweeps, checks that the pawn moves while still grounded, and measures ship movement in local deck coordinates. The rooftop crest case ends within the protected roof perimeter after input reaches the barrier. Measured travel was 2.12 m in the apartment, 2.02 m on the ordinary rooftop, 2.47 m aboard the ship in ordinary conditions, 10.01 m on the roof during the crest before the barrier held, and 5.62 m along the heaving deck during the event. All five screenshots are in `Saved/Comparison/Packaged/`.

The Mac Computer Use helper failed to start. Gameplay coverage came from scripted input in the signed app and ordinary native launches. There was no manual playthrough, continuous traffic-sweep video or new comparative performance benchmark. The traffic sweep solver was preserved. Its runtime vehicle transforms were outside the movement suite.

## Release decision

Keep Godot as the primary game. It is the accepted experience and provides the stronger visual reference for the port. Keep the UE project available as a separate candidate. Reconsider the migration when a packaged UE build makes the wave feel more convincing from all three viewpoints, meets the desired city art direction, and performs acceptably on the target Mac. Antigravity’s historical M14.3 report measured 29.8 FPS at High and 22.6 FPS at Ultra at 1920×1080 on an M3 Pro. Those figures describe its build, before this review.
