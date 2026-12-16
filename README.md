# Dream-Simulator

The Waves is a first-person dream about watching an enormous ocean wave from a protected place. This checkout runs the M00 foundation lab, a concrete platform overlooking a placeholder ocean.

## Launch on macOS

Double-click **Launch Dream Simulator.command** in Finder. Godot 4.8 is installed on the development Mac. On another Apple Silicon Mac, extract the standard Apple Silicon build and move `Godot.app` to Applications. [Godot 4.8 official download](https://godotengine.org/download/archive/4.8-stable/)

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
| R | Restore the starting position and view |
| Command-Q | Quit |

For development, run `./tools/test_foundation.sh` for headless checks or `./tools/test_foundation.sh --graphical` for a separate graphical smoke run. The launcher discovers Godot in the system or user Applications directory or on PATH. Set `GODOT_BIN` to an absolute executable path to select a particular install.

See [game design](docs/GAME_DESIGN.md), [roadmap](docs/ROADMAP.md) and [M00 foundation report](docs/reports/M00_FOUNDATION_REPORT.md).
