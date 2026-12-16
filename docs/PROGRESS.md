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

## M01 · Ocean Laboratory

The ocean lab is the default. It includes moving directional swells, wind-driven ripples, depth-dependent transmission and refraction, a moving cloudy sky, and two protected observation decks. Panel, clock, state sampling and shader regression checks passed. Rendered screenshots and a motion clip are stored locally. See [the M01 ocean report](reports/M01_OCEAN_REPORT.md). Aesthetic review is pending and M02 requires authorisation.

## M01.1 · Ocean and atmosphere refinement

M01 received technical acceptance and Paul confirmed that movement, scale and first-person handling were satisfactory. The visual refinement deepened ocean colour, varied the ripple field and established a cloudy late-afternoon light. Metal regressions, desktop interaction and matched captures are documented in the [refinement report](reports/M01_1_VISUAL_REFINEMENT_REPORT.md).

## M02 · Tsunami Laboratory

The default laboratory starts in the ordinary ocean and supports one replayable travelling tsunami, with time and reference arrival status, editable pre-trigger parameters, playback controls, and protected viewing from two fixed decks. The full phase sequence, motion clip, quantitative tests, and per-phase Metal measurements are documented in the [M02 report](reports/M02_TSUNAMI_REPORT.md). Final visual review is pending. M03 requires separate authorisation.

## M03 · The Apartment

Paul accepted M01.1 and M02. The apartment is now the first actual dream perspective and the default launch. The two existing platforms are development viewpoints. The studio, coastal sightlines, dry-interior water exclusion, exterior glass interaction and local audio are implemented. Review the [M03 report](reports/M03_APARTMENT_REPORT.md) and the [shared world layout](WORLD_LAYOUT.md). M04 requires separate authorisation.
