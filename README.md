# Dream-Simulator

The Waves is a first-person dream about watching an enormous ocean wave from a protected place. This checkout opens the M01 Ocean Laboratory. You can watch the same moving ocean from a platform just above the water or an elevated deck.

## Launch on macOS

Double-click **Launch Dream Simulator.command** in Finder. The development Mac has a project-local copy of Godot 4.8. On a fresh Apple Silicon checkout, first run `./tools/setup.sh` in Terminal to install the verified engine beside the project.

From the repository folder in Terminal, the equivalent command is:

```sh
./'Launch Dream Simulator.command'
```

| Input | Action |
| --- | --- |
| Click inside the game | Capture the mouse |
| Mouse | Look around |
| W / A / S / D | Walk while the mouse is captured |
| Escape | Release the mouse |
| Tab | Show or hide the ocean controls |
| V | Switch observation decks while preserving the ocean clock |
| P | Pause or resume the water and clouds |
| R | Reset the view, clock and ocean settings to defaults |
| Command-Q | Quit |

The panel adjusts wind, swell, clarity, cloud cover and graphics quality. Medium is the default. For an uninterrupted view, close the panel with Tab.

To launch the original foundation from Terminal, run:

```sh
./'Launch Dream Simulator.command' res://laboratories/foundation/foundation.tscn
```

For development, run `./tools/test_ocean.sh --graphical` for the ocean and `./tools/test_foundation.sh --graphical` for the foundation regression. Omit `--graphical` for headless checks. Set `GODOT_BIN` to an absolute executable path for a deliberate override. See the [dependency register](docs/DEPENDENCIES.md) for footprint, cleanup and uninstall commands.

See [game design](docs/GAME_DESIGN.md), [roadmap](docs/ROADMAP.md) and [M01 ocean report](docs/reports/M01_OCEAN_REPORT.md).
