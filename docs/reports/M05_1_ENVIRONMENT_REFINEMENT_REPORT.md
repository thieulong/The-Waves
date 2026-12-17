# M05.1 · Residential greenery and weathered roof

> M07 retention note. This report records its original capture paths. Selected comparison stills and logs are retained. Superseded local media can be regenerated using the milestone commit and commands recorded here. See [current evidence and retention](M07_UNIFIED_EXPERIENCE_REPORT.md#consolidation-and-storage).

The nearest untrafficked local roads flanking the apartment highway were x=−10 m and x=+34 m. Their local longitudinal asphalt and markings are now planted pedestrian corridors, with varying tree heights, shrubs, paths and small houses. The two end collectors and coastal approaches stay connected. The six-lane highway and its traffic use the original geometry and state.

The rooftop now has charcoal concrete, fine irregular cracks, damp stains, weathered parapets and faded equipment. The red steel ladder is bracketed against the stairwell side of an actual recessed access shaft. The shaft reaches 2.9 m below deck. Raised curbs and a collidable guard keep the landing outside the playable area. The roof film masks the opening. This is an architectural feature with an enclosed shaft, without climbing controls.

## Evidence and checks

| View | Before | After |
| --- | --- | --- |
| Highway and greenery | `reports-local/m04_1/04-highway-window.png` | `reports-local/m05_1/02-highway.png` |
| Left approach bearing | `m04_1/05-ocean-window.png` | `m05_1/03-ocean.png` |
| Near-district overhead | `m04_1/18-top-down-layout.png` | `m05_1/04-overhead.png` |
| Ordinary rooftop | `m05/01-ordinary-rooftop.png` | `m05_1/05-dark-roof.png` |
| Access and crest | Earlier roof had no shaft | `m05_1/06-red-access-ladder.png` and `07-roof-crest.png` |

The headless and Metal apartment and rooftop suites passed. They check the remaining road network, absence of the selected asphalt spans, retained moving traffic and reset, the new guard collider, shared perspective switching, and actual rendered crest protection. Sustained apartment coverage remains 29.9%. Desktop Computer Use reached the Godot application listing but its input call returned no available window. The visual comparison uses reproducible Metal viewport captures and automated in-game input.

Run `./tools/test_apartment.sh --graphical` and `./tools/test_rooftop.sh --graphical` from the checkout. Capture matched views with `./'Launch Dream Simulator.command' --resolution 1280x720 --script res://tools/refinement_evidence.gd`. The report’s local commit is available with `git log -1 -- docs/reports/M05_1_ENVIRONMENT_REFINEMENT_REPORT.md`.
