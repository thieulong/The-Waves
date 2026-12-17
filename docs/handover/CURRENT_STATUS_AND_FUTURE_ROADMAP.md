# Current status and future roadmap

**Applies to M10.2 (built on performance baseline `fc88679`).** This is M10.2 after M00–M09, M10.0 and M10.1. The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2. The accepted functional baseline is 1.0.0 at `e7401a4` (`release/v1.0.0`). The rebuilt app at `exports/The Waves.app` retains bundle version 1.0.0 and incorporates the M10 performance recovery and M10.2 rebranding. Use `git log -1 -- docs/handover` for the documentation commit. Use `git status --short --branch` for live status. [Progress](../PROGRESS.md) · [Development history](DEVELOPMENT_HISTORY.md)

## Implemented and verified

One rainy coastal city and time base connect three protected first-person locations. The apartment stays dry with roughly 30% sustained glass coverage. The rooftop has shallow overflow, guarded access and drainage effects. The ship has sampled flotation, bounded pitch and roll, one platform carry and a lateral river encounter. Shared weather, manual or timed event controls, location switching, pause, reset, menu preferences and a spatial environmental mix are active. Tests protect gameplay and the native Apple Silicon app.

M10 addressed combined timing waits and high Retina pixel load, cut submitted geometry in the city and smoothed walking while preserving shared event timing. At actual 1920 × 1080 on this M3 Pro, the moving High cases were close to the 75 Hz display limit. The 184-second normal-speed trial measured 71.52 FPS with p95 14.34 ms and included two large timing gaps. [Measurements and evidence limits](PERFORMANCE_AND_VALIDATION.md)

The checkout at delivery occupies about 0.85 GiB. The complete attributable footprint including registered external runtime and temporary data is about 0.89 GiB. The app occupies approximately 158 MiB. Re-run `./tools/disk_usage.sh` for current storage. The working budget is 10 GB.

## Known issues and remaining proof

- Procedural, repetitive silhouettes, shallow façade geometry, synthetic foliage and stylised interiors/rigging still limit fidelity. The city can look blocky at close range.
- The analytic height field has limited curling and whitewater geometry, procedural foam movement, screen-space reflection limits and localized protection depression. The detached numerical solver misses the production coastal timing and drainage envelope.
- Objective audio output and mix transitions were verified. Human listening and final balance approval remain open.
- One M3 Pro and selected display modes were tested. Other hardware, longer thermal soak, hardware input-to-photon timing and external notarized distribution remain open. Raw measurements retain desktop interruptions rather than hiding them. Full Retina Ultra remains expensive.
- The production scene inherits the ocean lab's composition. This is deliberate reuse. A future refactor would need migration and fully matched behavioural testing.
- Repository and workspace transition: the local directory rename to `The-Waves` and GitHub repository rename from `thieulong/Dream-Simulator` to `thieulong/The-Waves` (`https://github.com/thieulong/The-Waves`) were completed in M10.2. Future relocation to an external SSD remains a planned post-M10.2 step. Any future Unreal Engine prototype will live in a separate `The-Waves-Unreal` workspace when separately authorized.

## Roadmap proposals, subject to Paul's approval

| Order | Next work | Suggested owner |
| --- | --- | --- |
| 1. High-fidelity environment assets | Pilot a recognisable high-quality façade group and one studio detail with licence evidence and same-camera review | Antigravity, with Paul’s creative review |
| 2. Blender workflow | Validate metres, origins, GLB export, LOD, shared materials and collision | Antigravity |
| 3. City architecture | Build compatible old residential, shophouse and modern white tower kits within fixed street and skyline anchors | Antigravity, with integration review |
| 4. Plants and interiors | Natural canopy variants, improved furnishings and restrained foreground detail | Antigravity |
| 5. Lighting and materials | Better depth, bounce, evening contrast and wet material behaviour within tier budgets | Antigravity, with renderer review as needed |
| 6. Water appearance | Dynamic foam and spray, clearer optics and edge detail while preserving authoritative height and protections | Antigravity for bounded shader work, Codex when core integration is needed |
| 7. Fluid experiment | Improve boundary and drainage calibration, convergence, replay and cost before proposing production coupling | Codex and architecture review |
| 8. Final audio | Human listening, positional review and restrained mix refinement | Paul and the assigned audio or visual agent |
| 9. Integrated optimisation | Native High and Ultra performance matrix, long run, stability and regression review | Codex |
| 10. Polished release | Integrated creative and functional acceptance, reproducible packaging and separately authorized signing/distribution | Paul, ChatGPT and Codex |

Google Antigravity is the primary implementation agent for bounded visual polishing and environmental realism. It can capture and test from the terminal using the pinned renderer. ChatGPT handles architecture, planning, review and coordination. Codex handles core simulation engineering, advanced profiling and independent Computer Use testing or verification when needed. Paul manually playtests major changes, owns creative approval and assigns the next scope. [Terminal review workflow](PERFORMANCE_AND_VALIDATION.md#automated-visual-review-without-computer-use) New agents should inspect the actual repository, read [START_HERE](START_HERE.md) and the relevant specialist pages, check assumptions against code, preserve accepted design and keep one canonical implementation. Avoid unrelated rewrites, document decisions, test before integration, and report limits. The authorized M10 scope ended before full visual redevelopment.
