# Progress

## M00 · Project foundation · 17 December 2026

Implementation and engineering validation complete. Awaiting Paul's review and separate authorisation for M01.

- Godot 4.8 stable installed for Apple Silicon. The graphical lab runs on Forward+ with Metal.
- The native entry scene provides a concrete platform, provisional ocean and overcast horizon. The Finder launcher opens it without editor setup.
- Headless import and scene loading passed. Graphical smoke tests exercised input, collision and reset. A GPU-rendered frame was visually inspected.
- Physical keyboard and mouse feel, Finder double-click behaviour and standalone export are unverified.

See the [M00 foundation report](reports/M00_FOUNDATION_REPORT.md) for results, measurements and review notes.

## M00.1 · Installation and lifecycle

Paul verified physical launch and movement in M00. The maintenance checkpoint is complete. Project-local Godot and the lifecycle scripts are verified, with the original external app retained pending removal authorisation. See [installation isolation](reports/M00_1_ISOLATION_REPORT.md).
