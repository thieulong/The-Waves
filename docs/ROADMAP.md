# Roadmap

Each milestone ends with a runnable implementation, documented test evidence and a review checkpoint. Paul authorises the next milestone.

| Milestone | Deliverable | Acceptance criteria |
| --- | --- | --- |
| M00 · Foundation | Native project, macOS launcher, basic observation lab and engineering documentation | Record environment and engine status. Load the project, render the platform and horizon, verify observer controls and report tests, storage and open items |
| M00.1 · Isolation | Pinned project-local toolchain, dependency register and lifecycle scripts | Verify isolated launch, clean setup, storage accounting, safe preview and tested removal in disposable fixtures |
| M01 · Ocean laboratory | Clean blue ocean, procedural surface motion, cloudy-afternoon lighting and atmosphere | Assess convincing motion at near and far distances, blue/turquoise material response and horizon continuity. Record reference-camera timings and graphics settings |
| M01.1 · Visual refinement | Deeper ocean tones, variable ripples and coastal late-afternoon lighting | Compare matched captures, inspect the live simulator and validate Metal performance at 1080p |
| M02 · Tsunami laboratory | Parametric approaching crest, sustained water body and recession | Observe arrival, crest, trailing surge and recession in one continuous event. Verify sampled heights and predictable reset |
| M03 · Apartment | Level-six studio, three window views, signature glass interaction | Verify city/highway/bridge-ocean sightlines and exterior depth, foam, bubbles and partial blue transparency. The interior stays dry |
| M03.1 · Apartment refinement | Level 11, charcoal carpet, TV, corrected road, and taller event | Verify sustained window coverage, dry room, exterior foam, empty post-event roads and deterministic reset |
| M04 · Coastal city | Vintage Asian streets, residential blocks, moving six-lane highway, bridge and river | Demonstrate the continuous city layout, convincing scale, traffic and river-ocean connection. Measure performance at representative viewpoints |
| M04.1 · Continuous city | Mainland, distant coastline, connected secondary roads and denser planted blocks | Verify dry streets, coherent coast-to-apartment flood timing, glass coverage and reset |
| M05 · Rooftop | Protected deck, bounded crest deflection, local overflow and live apartment/roof selector | Verify controlled access, crest, hold and drainage. Switching preserves the shared state |
| M06 · Ship | Moored timber vessel, open pavilion and sampled buoyancy in the same city | Verify controlled heave and tilt, live first-person collision, lateral interaction and shared three-location switching |
| M06.1 · Final environments | Rainy coastal evening, organic blocks, central ladder, inland tall ship and curved river | Validate shared weather, guided crest and protected perspectives |
| M07 · Unified experience | Title, pause, cinematic view and persistent ordinary settings | Test the three perspectives on one clock, menu navigation, preference round-trip and evidence retention |
| M08 · Immersion and polish | Audio, atmospheric polish, quality controls and profiling | Review the protected observation experience and measure frame rate and memory across viewpoints and water effects |
| M09 · macOS release | Standalone macOS application | Run the release on target hardware without the editor. Verify launch, controls, export size and runtime performance |

M00 through M03 are accepted. M03.1 is delivered in `f23e062`. M04 was accepted at `536ba2d`. The M04.1 geography correction landed in `c59021b`. M05 was accepted at `2f49bb8`. M05.1 environmental work landed in `8ba8e09`. M06 is accepted at `143da8b`. M06.1 landed in `29f665b`, and M07 is ready for review. M08 requires separate authorisation.
