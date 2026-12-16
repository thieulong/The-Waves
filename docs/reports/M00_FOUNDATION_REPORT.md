# M00 foundation report

## 1. Executive summary

M00 is ready for Paul's review. A native Godot project opens directly into a playable first-person lab on the target Mac. The platform, blue ocean plane, overcast sky and distant horizon were observed in a rendered frame. The foundation is limited to the approved M00 scope.

## 2. Environment and engine configuration

- macOS 27.2.1 (26B131), arm64 Apple M3 Pro, 36 GB unified memory, 14-core GPU and Metal 4 support.
- Repository volume had 106 GiB available during inspection. The repository started with an empty worktree and an unborn `main` branch tracking `origin/main`.
- Git 2.54.0, Xcode Command Line Tools, Homebrew 7.0.20 and Python 3.12.12 were available. Blender was absent from PATH and the standard Applications locations and was unnecessary for M00.
- Installed the official, standard arm64 Godot 4.8 build at `/Applications/Godot.app`. The signature passed strict verification, Gatekeeper reported a notarised Developer ID, and the executable reported `4.8.stable.official.6b1d9928d`. Graphical runs reported Forward+ on Metal 4.0 using the Apple M3 Pro. The install contains no export templates. [Godot release archive](https://godotengine.org/download/archive/4.8-stable/) · [Godot renderer documentation](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)

## 3. Completed implementation

- Main scene with scene-authored geometry and colliders, a flat blue ocean and haze against a procedural overcast sky.
- First-person mouse look and WASD walking. Click to capture, Escape or focus loss to release, R to restore the starting pose, and configurable speed, sensitivity and pitch limit.
- Live FPS and control hints, a 1280 × 720 default logical window, and a macOS launcher requiring no editor configuration.
- Reserved modular folders for future dreams and shared resources. Full creative handover requirements are retained in the game design.

## 4. Files created

| Area | Files |
| --- | --- |
| Root | `AGENTS.md`, `README.md`, `.gitignore`, `project.godot`, `Launch Dream Simulator.command` |
| Documentation | `GAME_DESIGN.md`, `ARCHITECTURE.md`, `ROADMAP.md`, `PROGRESS.md`, `ASSETS.md`, `PERFORMANCE.md`, `DECISIONS.md` and this report, all under `docs/` |
| Runtime | `core/player/first_person_observer.gd`, `core/ui/lab_display.gd`, `laboratories/foundation/foundation.tscn` and `overcast_sky.gdshader`, with generated Godot resource UID sidecars tracked |
| Automation | `tools/find_godot.sh`, `tools/test_foundation.sh` and `tests/foundation_smoke.gd` |
| Directory scaffolding | Empty `.gitkeep` files under the reserved dream, core and shared asset folders |

## 5. Tests and actual results

| Check | Result |
| --- | --- |
| Headless project import and main scene launch | Passed with no final script or resource errors |
| Headless scripted smoke | Passed. Verified bindings, active camera, gravity and floor contact, enabled ocean mesh, FPS text and R reset |
| Graphical scripted smoke | Passed with the Apple M3 Pro Metal renderer. Injected mouse and keyboard/action inputs exercised capture, yaw, pitch, forward travel, parapet collision, reset and Escape |
| Normal graphical launcher | Passed from Terminal and exited after 600 rendered frames |
| Visual inspection | Reviewed the game viewport captured during an actual graphical run. Visible deck and parapets, blue ocean, ocean horizon, overcast sky and FPS display |
| Repository hygiene | Verified ignore patterns for Godot caches, exports, build and temp folders, macOS metadata and local environment files. Reviewed staged changes and found no source files above 1 MiB |

Reproduce with `./tools/test_foundation.sh --graphical --screenshot=/tmp/dream-simulator-m00.png`. The graphical smoke test briefly captures the mouse.

## 6. Known limitations and unverified checks

The water is a static surface and the overcast sky is stationary. The first-person controls were verified with injected events. Physical input feel, focus-loss handling with an actual app switch, and the Finder double-click path remain unverified. The launcher itself was executed successfully from Terminal. There is no standalone app export to measure.

## 7. Storage and runtime

About 112 KiB for the source tree and 24 KiB for the local cache when measured, excluding Git metadata. Godot occupies about 127 MiB externally. The normal graphical launcher reported 75 FPS in five samples with a requested 1920 × 1080 window and V-Sync enabled. Peak resident memory was about 272 MiB, with a separate macOS peak memory footprint of about 673 MiB. See [performance](../PERFORMANCE.md) for commands, units and measurement limits.

## 8. Architecture decisions and deviations

The main scene lives in a foundation laboratory, leaving the dream folders available for implementation milestones. Physical parapets restrict walking through collision. A lightweight static sky shader and a flat ocean plane satisfy the M00 visibility test. The default window is 1280 × 720 with click-to-capture, while the launcher accepts Godot CLI arguments for diagnostics. See [decisions](../DECISIONS.md).

## 9. Launch instructions

Double-click **Launch Dream Simulator.command** in Finder, or open Terminal in the repository and run:

```sh
./'Launch Dream Simulator.command'
```

Click the game window to capture the mouse. Use WASD and the mouse to move and look. Press Escape to release the cursor, R to reset or Command-Q to quit.

## 10. Git status

The M00 work is recorded in the initial local `main` commit, `Complete M00 project foundation`, which contains this report. The worktree was checked after committing. No push was performed and the existing remote configuration was preserved.

## 11. M01 recommendations

Once authorised, build the ocean lab around a fixed reference view and the reusable observer. Start by evaluating displacement, foam-free small-wave motion, blue absorption, reflection and horizon continuity together. Compare a near-surface view against an elevated view, then profile both before committing to the first water settings. Keep the shared time and elevation needs of M02 in mind when choosing the surface parameter interface.
