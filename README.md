# The Waves

The Waves is a first-person coastal experience about watching an enormous wave from a protected place. Choose The Apartment, The Rooftop or The Ship from the title menu. All three share a rainy coastal city inspired by Singapore and Hong Kong, with dynamic 24-hour time-of-day lighting (real Sun, Moon and stars), four weather modes (`Clear`, `Rainy`, `Windy`, `Severe`), and a configurable coastal warning siren.

## Screenshots

| Level 11 Apartment Studio (PBR Interior & Skyline) | Approaching Wave at Dusk (Random Skyline Lights) |
| :---: | :---: |
| ![The Apartment interior looking out over the coastal skyline](docs/screenshots/01-apartment-interior.jpg) | ![Approaching tsunami wave rolling down the glowing skyscraper boulevard](docs/screenshots/02-apartment-approach-dusk.jpg) |

| Breaking Wave Crest & Refracting Glass | Kowloon Rooftop Observation Deck |
| :---: | :---: |
| ![Backlit emerald-teal breaking wave crest against the apartment glazing](docs/screenshots/03-apartment-crest.jpg) | ![Kowloon rooftop deck with water tank, chain-link fence and dense skyline](docs/screenshots/04-rooftop-kowloon.jpg) |

| Clear High Noon (Dynamic 24-Hour Sun & Sky) | Historic Three-Masted Tall Sailing Ship |
| :---: | :---: |
| ![Clear High Noon rooftop view with real Sun disc and sunlit skyline](docs/screenshots/05-rooftop-clear-noon.jpg) | ![Three-masted wooden tall sailing ship deck with billowing square sails and rigging](docs/screenshots/06-tall-ship.jpg) |

## Play on Apple Silicon

Open [The Waves.app](exports/The%20Waves.app) in Finder. Choose **Enter** and select a location. The local build is ad-hoc signed and is intended for this Mac. Distribution of downloaded copies requires separate Developer ID signing and notarization. [Godot macOS running guide](https://docs.godotengine.org/en/4.8/tutorials/export/running_on_macos.html)

For the source build, double-click **Launch The Waves.command** or run:

```sh
./'Launch The Waves.command'
```

A fresh Apple Silicon checkout needs `./tools/setup.sh` once to install the verified, project-local Godot 4.8.

| Input | Action |
| --- | --- |
| Click inside the game | Capture the mouse |
| Mouse or arrow keys | Look while the pointer is captured |
| WASD | Walk while the pointer is captured |
| V | Cycle The Apartment → The Rooftop → The Ship on the same timeline |
| Escape | Close advanced controls or release the mouse. Press again to open Pause |
| C | Toggle cinematic view |
| T | Trigger the tsunami |
| P | Pause or resume the water and clouds |
| R | Restore the selected location’s spawn, clock and default settings |
| Tab | Show or hide the Ocean and Tsunami development controls |
| H | Show or hide the status HUD |
| F1 | Open the control guide |
| Command-Q | Quit |

From the spawn beside the bed, the front windows face the residential blocks. The highway runs between the host building and the opposite towers and continues inland to the right. Turn left for the layered harbour skyline, bridge and incoming wave. The western river runs through the older shophouse district into the harbour. The default crest reaches the reference point roughly 80 simulation seconds after triggering. Use the Tsunami tab's **8×** setting to preview the approach and **1×** for glass or rooftop contact. **Reset event** keeps your parameters. **R** restores the shared defaults and respawns at the selected location.

The rooftop is a 33.89 m residential deck. The tall ship is moored to the west bank around the bend in the western river. Press **V**, use the Pause menu or select **Observation point** under **Tab** to switch during the event. The Settings menu keeps graphics, audio and interface preferences between launches. Use **Start the wave** to select an automatic delay if desired. Manual triggering is the default.

To bypass the title menu in the source build, use:

```sh
./'Launch The Waves.command' --apartment
./'Launch The Waves.command' --rooftop
./'Launch The Waves.command' --ship
```

Use `./tools/test_ship.sh --graphical` to check the moving deck and all three perspectives, and `./tools/test_rooftop.sh --graphical` to check the protected roof and access shaft.

## Development laboratories

The near-water and elevated platforms are development viewpoints for the shared ocean and event.

```sh
./'Launch The Waves.command' --tsunami
./'Launch The Waves.command' --ocean
./'Launch The Waves.command' --foundation
```

The positional Godot scene launch remains available, including `res://laboratories/ocean/ocean_lab.tscn` and `res://laboratories/foundation/foundation.tscn`. Use `./tools/test_apartment.sh --graphical` for The Apartment. The separate `test_tsunami.sh`, `test_ocean.sh` and `test_foundation.sh` runners retain their graphical and headless suites.

## Build or remove the local release

```sh
./tools/setup.sh --with-export-template
./tools/export_macos.sh
./tools/disk_usage.sh
./tools/clean.sh
./tools/uninstall.sh --include-runtime-data
```

Use `./tools/export_macos.sh --replace` to rebuild an existing local app. Clean and uninstall default to previews. Apply explicitly after closing the game and keeping any desired local captures. The source launcher and exported application use the same project-specific preference directory.

For the tested M3 Pro, start with High, 1920 × 1080, V-Sync enabled and FPS limit Unlimited. On macOS, a fixed FPS limit controls pacing by itself. [Display and performance details](docs/PERFORMANCE.md)

[M09 final release report](docs/reports/M09_FINAL_RELEASE_REPORT.md) · [M08 realism and matched renders](docs/reports/M08_REALISM_REPORT.md) · [Shared world layout](docs/WORLD_LAYOUT.md) · [Game design](docs/GAME_DESIGN.md) · [Dependency register](docs/DEPENDENCIES.md)

[M10 project handover](docs/handover/START_HERE.md) · [M10 performance and validation](docs/handover/PERFORMANCE_AND_VALIDATION.md)
