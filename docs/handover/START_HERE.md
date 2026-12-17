# Start here

**M10.2 rebranding on performance source baseline `fc88679`.** The accepted 1.0.0 functional baseline is `e7401a4`, tagged locally as `release/v1.0.0`. This is the M10.2 handover for **The Waves** with the Antigravity workflow supplement. Use `git log -1 -- docs/handover` for the documentation revision and `git log -1 -- tools/visual_review.sh` for the automated review workflow.

**The Waves** is Paul's standalone first-person coastal dream experience. It brings The Apartment, The Rooftop and The Ship into one fictional rainy coastal city, where the player watches a huge wave from protected locations and can change perspective during the same event. *The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2.*

## Run the existing game

The reference machine is an Apple M3 Pro with 36 GB unified memory. The latest validation used arm64 macOS 27.2.1 with Godot **4.8.stable.official.6b1d9928d**, Forward+ and Metal 4.0. The export declares macOS 13 as its minimum. Target performance and Mac compatibility have been measured on the reference machine.

```sh
git status --short --branch
git log -8 --oneline
git rev-parse release/v1.0.0
./tools/setup.sh
./'Launch The Waves.command'
./tools/test_unified.sh --graphical
```

Open `exports/The Waves.app` from Finder if the ignored bundle is present. Build the project-local standalone app with `./tools/setup.sh --with-export-template` followed by `./tools/export_macos.sh`. Use `--replace` when refreshing an existing export. The editor is unnecessary to run the bundle. The local ad-hoc signature works on the tested Mac. External distribution needs Developer ID signing and notarization. [Build and maintenance](DEVELOPMENT_AND_DEPLOYMENT.md)

| Control | Action |
| --- | --- |
| WASD, mouse, arrow keys | Walk and look. Click to capture the pointer. |
| T / P / V / R | Trigger, pause or resume the water clock, cycle location, explicitly reset. |
| Esc | Release the captured pointer, then open pause. During menus it navigates back or resumes. |
| F1 / Tab / H / C | Controls guide, development controls, development HUD, cinematic HUD toggle. |

Use High, 1920 × 1080 windowed, preset render scale, V-Sync on and Unlimited FPS on the reference 75 Hz monitor. Use an explicit software cap for 30 FPS Ultra if desired. [Measured settings](PERFORMANCE_AND_VALIDATION.md)

## Antigravity visual review

Google Antigravity is the primary implementation agent for bounded visual assignments. It can run the pinned Godot project and produce review evidence from the terminal, without driving the desktop UI. Start with one assigned view.

```sh
./tools/visual_review.sh apartment --resolution 1920x1080 --quality high
```

Use `rooftop` or `ship` as the first argument for another location. The command prints the unique output directory and records ordinary, approach, crest, surge and recession stills plus Metal timings. Add `--video` for five short normal-speed clips. Paul playtests major changes and makes creative approvals. ChatGPT plans, coordinates and reviews. Codex handles core systems and can independently check difficult rendering, live gameplay or performance issues when needed. [Automated verification](PERFORMANCE_AND_VALIDATION.md#automated-visual-review-without-computer-use) · [Assignment and integration workflow](DEVELOPMENT_AND_DEPLOYMENT.md#antigravity-workflow)

## Source map

| Path | Start here when changing |
| --- | --- |
| [project.godot](../../project.godot) | App entry, input, renderer and added asset import features |
| [Main scene](../../dreams/the_waves/scenes/the_waves.tscn) and [shared city scene](../../dreams/the_waves/apartment/apartment.tscn) | Playable composition and location nodes |
| [World controller](../../dreams/the_waves/apartment/apartment_scene.gd) and [menu](../../dreams/the_waves/ui/experience_menu.gd) | Perspective switching, options and gameplay controls |
| [dreams/the_waves](../../dreams/the_waves) | World, structures, water, shaders, weather, audio and assets |
| [core](../../core), [shared_assets](../../shared_assets) | Reusable observer and interface code, shared reusable assets |
| [laboratories](../../laboratories), [tests](../../tests), [tools](../../tools) | Development scenes, detached solver, regressions, profiling, setup and export |
| [docs](..) | Current design, project rules, attribution, progress, decisions and historical reports |

## Reading order

1. [Creative vision](CREATIVE_VISION.md) for Paul’s accepted intent.
2. [Development history](DEVELOPMENT_HISTORY.md) for decisions and checkpoints.
3. [System architecture](SYSTEM_ARCHITECTURE.md) for runtime boundaries and source.
4. [World and scenarios](WORLD_AND_SCENARIOS.md) for coordinates, viewpoints and asset constraints.
5. [Water physics and rendering](WATER_PHYSICS_AND_RENDERING.md) before touching timing, water or protection.
6. [Graphics, audio and assets](GRAPHICS_AUDIO_AND_ASSETS.md) for visual or sound work.
7. [Performance and validation](PERFORMANCE_AND_VALIDATION.md) for measurements and release gates.
8. [Development and deployment](DEVELOPMENT_AND_DEPLOYMENT.md) for actual commands.
9. [Current status and future roadmap](CURRENT_STATUS_AND_FUTURE_ROADMAP.md) for scope and delegation.

[AGENTS.md](../../AGENTS.md) governs implementation. [Game design](../GAME_DESIGN.md) and [world layout](../WORLD_LAYOUT.md) capture accepted specifications. [Asset register](../ASSETS.md) owns provenance and licences. [Progress](../PROGRESS.md) is the running checkpoint. The ten handover documents describe the checked-out M10 source. Earlier dated reports describe the checkpoint named in their heading. Some historical media were intentionally pruned. When a document and current code differ, verify the source and accepted design before changing either. Relative source links assume this package sits in `docs/handover/` of the corresponding Git checkout. The ZIP contains the ten documents alone.

## Joining the project

Start by inspecting Git status and the relevant scene and scripts. Preserve local changes, accepted commits, fixed geographic anchors, a single authoritative sea and clock and one production implementation. Work within Paul's approved task. Stay on the pinned engine, keep dependencies project-local and verify asset redistribution rights. Run relevant headless and Metal tests. Record meaningful decisions, actual performance and unverified checks. Seek approval before changing scope, bringing in paid assets, installing system dependencies, replacing the engine or publishing.

Copyable instruction for a new AI agent:

> You are the visual implementation agent for the bounded **The Waves** task I assign. Read START_HERE.md and the relevant specialist pages, then check the actual source and any overlapping work before editing. Preserve The Waves' three protected perspectives (The Apartment, The Rooftop, The Ship), shared simulation and Git history. Use the terminal review workflow to capture matched before-and-after images and relevant timings. Record what changed, what passed, remaining issues and the exact next step in PROGRESS.md. I will playtest major changes. Check with me before expanding scope, replacing core systems or publishing.
