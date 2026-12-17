# Dream-Simulator

The Waves is a first-person dream about watching an enormous wave from a protected place. Choose The Apartment, The Rooftop or The Ship from the title menu. All three share a rainy coastal city inspired by Singapore and Hong Kong.

## Launch on macOS

Double-click **Launch Dream Simulator.command** in Finder. From the repository folder in Terminal:

```sh
./'Launch Dream Simulator.command'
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
| Command-Q | Quit |

From the spawn beside the bed, the front windows face the residential blocks. The highway runs between the host building and the opposite towers and continues inland to the right. Turn left for the layered harbour skyline, bridge and incoming wave. The western river runs through the older shophouse district into the harbour. The default crest reaches the reference point roughly 80 simulation seconds after triggering. Use the Tsunami tab's **8×** setting to preview the approach and **1×** for glass or rooftop contact. **Reset event** keeps your parameters. **R** restores the shared defaults and respawns at the selected location.

The rooftop is a 33.89 m residential deck. The tall ship is moored around the bend in the western river. Press **V**, use the Pause menu or select **Observation point** under **Tab** to switch during the event. To bypass the title menu, use:

```sh
./'Launch Dream Simulator.command' --apartment
./'Launch Dream Simulator.command' --rooftop
./'Launch Dream Simulator.command' --ship
```

Use `./tools/test_ship.sh --graphical` to check the moving deck and all three perspectives, and `./tools/test_rooftop.sh --graphical` to check the protected roof and access shaft.

## Development laboratories

The near-water and elevated platforms are development viewpoints for the shared ocean and event.

```sh
./'Launch Dream Simulator.command' --tsunami
./'Launch Dream Simulator.command' --ocean
./'Launch Dream Simulator.command' --foundation
```

The positional Godot scene launch remains available, including `res://laboratories/ocean/ocean_lab.tscn` and `res://laboratories/foundation/foundation.tscn`. Use `./tools/test_apartment.sh --graphical` for The Apartment. The separate `test_tsunami.sh`, `test_ocean.sh` and `test_foundation.sh` runners retain their graphical and headless suites.

[M07 unified experience](docs/reports/M07_UNIFIED_EXPERIENCE_REPORT.md) · [M06.1 final environment](docs/reports/M06_1_FINAL_ENVIRONMENT_REFINEMENT_REPORT.md) · [M06 ship report](docs/reports/M06_SHIP_REPORT.md) · [M05.1 environment report](docs/reports/M05_1_ENVIRONMENT_REFINEMENT_REPORT.md) · [M05 rooftop report](docs/reports/M05_ROOFTOP_REPORT.md) · [M04.1 city correction](docs/reports/M04_1_CITY_REFINEMENT_REPORT.md) · [M04 city report](docs/reports/M04_CITY_REPORT.md) · [M03.1 apartment refinement](docs/reports/M03_1_APARTMENT_REFINEMENT_REPORT.md) · [Shared world layout](docs/WORLD_LAYOUT.md) · [Game design](docs/GAME_DESIGN.md) · [Dependency register](docs/DEPENDENCIES.md)
