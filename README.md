# Dream-Simulator

The Waves is a first-person dream about watching an enormous ocean wave from a protected place. This checkout opens the M02 Tsunami Laboratory. Start with the ordinary ocean and trigger a travelling crest from either of two fixed first-person decks.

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
| Tab | Show or hide the Ocean and Tsunami controls |
| T | Trigger the tsunami |
| V | Switch observation decks while preserving the ocean clock |
| P | Pause or resume the water and clouds |
| R | Reset the view, clock, ocean settings and tsunami parameters to defaults |
| Command-Q | Quit |

The default crest reaches the world-centre reference about 80 simulation seconds after triggering. Press **V** for the elevated view. Set the speed to **8×** in the Tsunami tab to preview the approach, then return to **1×** for the crest. Local water elevation and the ETA to the reference are displayed separately. Both viewpoints can be temporarily submerged and remain safe.

The Ocean tab adjusts wind, swell, clarity, cloud cover and graphics quality. The Tsunami tab adjusts wave parameters before triggering, and simulation speed and pause during the event. **Reset event** keeps the wave parameters so you can replay the same setup. **R** restores defaults.

To launch the original foundation from Terminal, run:

```sh
./'Launch Dream Simulator.command' res://laboratories/foundation/foundation.tscn
```

For development, run `./tools/test_tsunami.sh --graphical` for the event, `./tools/test_ocean.sh --graphical` for the ocean and `./tools/test_foundation.sh --graphical` for the foundation regression. Omit `--graphical` for headless checks. Set `GODOT_BIN` to an absolute executable path for a deliberate override. See the [dependency register](docs/DEPENDENCIES.md) for footprint, cleanup and uninstall commands.

See [game design](docs/GAME_DESIGN.md), [roadmap](docs/ROADMAP.md) and [M02 tsunami report](docs/reports/M02_TSUNAMI_REPORT.md).
