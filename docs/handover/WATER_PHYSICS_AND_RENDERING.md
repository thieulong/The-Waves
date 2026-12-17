# Water physics and rendering

**Applies to source commit `fc88679`.** [Architecture](SYSTEM_ARCHITECTURE.md) · [World and structures](WORLD_AND_SCENARIOS.md) · [Original M08 numerical and visual evidence](../reports/M08_REALISM_REPORT.md)

**Production water is an authored, mathematically evaluated height field with local visual and protected-geometry treatments. It is not a scientifically validated city-scale hydrodynamic solver.** The separate laboratory solves a limited numerical system in test grids and supplies no production state.

## Four layers and data flow

| Layer | Implemented method |
| --- | --- |
| A · Ordinary ocean | Dispersion-derived angular frequencies, vertical harmonics, their slopes, two low-frequency offshore swells, and shader-only optical detail. |
| B · Large wave | Analytic leading rise, crest shoulder, sustained plateau and recession, plus explicit direction, curvature and channel remap. Produces absolute elevation and derivatives when added to the ordinary field. |
| C · Flooded city | Shared water above opaque terrain and mapped streets/buildings. Transport estimates guide detail and contacts. There is no time-integrated flood mass, building-induced reflection or sewer flow in production. |
| D · Local interactions | Protected dry volume, local raised-deck deformations, glass contact, shaded films, foam, bubbles, splash geometry, buoyancy approximations and spatial audio cues. |

```mermaid
flowchart LR
  Idle["Ordinary ocean"] -->|"T or timer"| Approach["Remote travelling front"]
  Approach --> Rise["Leading rise"]
  Rise --> Crest["Crest and descending shoulder"]
  Crest --> Hold["Sustained surge"]
  Hold --> Fall["Smooth recession"]
  Fall --> Normal["Ordinary levels and wet traces"]
  Normal -->|Reset| Idle
```

`OceanState` advances the one simulation clock on a physics tick. `TsunamiEvent.start_time` anchors the event. P and the in-game overlay hold time. Playback speed scales time advancement. Reset clears active state/time and restores the preset. V changes the observer only. Movement and render interpolation never advance the clock. The CPU queries `elevation_at`, `surface_at`, `normal_at`, `vertical_velocity_at`, `surface_and_velocity_at` or `horizontal_flow_at` with explicit world X/Z and seconds. The GPU receives the same wave arrays, river profile, clock and event parameters through `ocean_surface.gd`. `ocean_waves.gdshaderinc` and `tsunami_profile.gdshaderinc` reconstruct the matching field. Mesh interpolation means rasterised pixels can differ slightly from exact evaluation. The lab and protected scene probes measure that distinction.

## Ordinary swell and onset

For each primary component, `k=2π/λ`, `ω=sqrt(9.81 k)`, phase `φ=k d·p−ωt+phase_offset`. Height adds `a × swell × w(p) × (sin φ−0.25 s cos 2φ)` with steepness `s`. The model is vertical, with no horizontal inversion for sampling. It differentiates the harmonic and taper to obtain X/Z gradients and vertical velocity. Wavelengths are 48/27/15/8.5 m, amplitudes 0.39/0.23/0.13/0.07 m, bearings 57/104/29/144° in the ordinary components' X/Z angle convention, phases 0.72/2.6/4.2/1.6 and steepness 0.72/0.42/0.34/0.18. Radial fades are 170–370, 135–280, 90–190 and 56–125 m. A sheltered berth adds a 0.48 regular-wave weight near the ship, fading between 42 and 93 m. The two long offshore wavelengths are 108 and 176 m, at 0.38 and 0.24 m amplitude, phased with the same dispersion and tapered over 325 m outside the shore. M10 skips shader harmonic work only where its weight and slope are zero.

In [TsunamiEvent](../../dreams/the_waves/water/tsunami_event.gd), route the world point first. Project it onto the event direction and perpendicular. The along-front variable is `l`. Bend is `16 sin(0.012l)+6 sin(0.031l)`. Signed crest distance is `dot(d,p)−bend+start_distance−speed×event_age`, positive ahead. The crest peak is the configured height plus a lateral modulation proportional to crest minus surge. The profile uses cubic smoothstep `S(u)=u²(3−2u)` on clamped intervals. Leading height goes 0→peak over width × leading fraction. The shoulder transitions peak→surge over the remaining width. The plateau holds for `speed×surge_duration` in spatial coordinates. The fall uses `speed×recession_duration`. Multiply by a three-second event birth ramp and differentiate the same profile to get flow-independent elevation slopes and vertical velocity.

The production preset in [ApartmentLayout](../../dreams/the_waves/apartment/apartment_layout.gd) overrides crest/hold to 40/33.93 m, width to 195 m, hold and recession to 65/120 s. Defaults retained from the event include a 2,000 m starting distance, 25 m/s propagation, heading 0° toward +Z and leading fraction 0.53. The origin reference receives the crest near 80 s. Arrival is earlier on the coast and varies in the river. The lab's 24/17 m, 150 m width and 28/90 s hold/fall apply to its separate fixture.

## Curved channel and transport

`routed_point()` lerps world X/Z to an offset point along the channel, with influence fading near the banks, river mouth and head. The transformed Z blends in a second-order arc length of the sinusoid and an oblique cross-channel term `across × (0.42 + grade cos phase)`, where `grade = π×103/529`. The gradient uses a finite-difference Jacobian with ±0.125 m samples in the routed region. The exact same mapping and gradient convention appear in the GPU include. The model delays the berth and produces apparent sideways arrival without an independent river clock.

`transport_at()` returns a bounded horizontal vector for visuals and contacts. It blends the crest-normal direction toward the channel tangent up to 0.82 of the river weight, reduces magnitude at the banks and aims from a nominal 12 m deep region toward 7.5 m in the channel. Speed before direction and phase weights is `1.25×(sqrt(9.81×(depth+event_height))−sqrt(9.81×depth))`. Phase scales approximately 1 at rise, 0.57 at hold and −0.30 in recession. It returns zero for a negligible or inactive event. Samples at the river include the M08 Metal comparison of about (−1.19,15.25) m/s GPU versus (−1.15,15.26) CPU. The transport does not feed back to the calibrated height.

## Mesh, optics and local effects

The shared [mesh builder](../../dreams/the_waves/water/ocean_surface.gd) uses 256 sectors × 310 rings, about 5.5 km nominal radius. Close rings use 0.72 m spacing, widening with distance. Radial spacing caps at 18 m through the near/far approach region and 38 m beyond 2.8 km. Coast, roof and berth get eight-way local subdivisions with seam-matched boundary fans. Preserve the local refinement when retuning geometry. Separate draw calls or alternate LODs would need protected-edge raster probes and evidence of continuous seams.

[Ocean optics](../../dreams/the_waves/shaders/ocean_surface.gdshader) combine derivatives and ripples for normals, Schlick Fresnel, sky and haze blends, and reverse-Z scene depth for bounded refraction and Beer–Lambert extinction. Ultra can trace up to nine short screen-space reflection steps on nearby flatter pixels. A 2 m raster encodes building adjacency and street direction. Channel crests, floodplain roughness and whitewater differ by position and event transport. Procedural foam ranges from wind breakup to crest and structure masks. There is no accumulated foam advection or ray-traced scene reflection. Glass bubbles, surface foam and roof puddles are analytic shader detail. Six possible shared-time [spray emitters](../../dreams/the_waves/water/impact_droplets.gd) use GPU-instanced meshes with 84/260/620/1,200 instances per active emitter by tier. Rain material wetness is independent of event wash.

| Structure | Active protection and contact |
| --- | --- |
| Apartment | [GlassInteraction](../../dreams/the_waves/apartment/glass_interaction.gd) evaluates 13 exterior samples across each pane. [Pane shading](../../dreams/the_waves/shaders/apartment_glass.gdshader) blends local surface height, gradient, vertical velocity, bubbles, foam, transport direction and wet marks decaying after exposure. Transparent panes render after the global water. Ocean fragments are discarded within the room footprint and y=32.92–36.08. Separate wall/floor collision contains the player. M08 verified 29.9% average clear-glass coverage in the sustained hold. |
| Roof | [roof_observation.gd](../../dreams/the_waves/rooftop/roof_observation.gd) samples the local surface and leading lip. The global ocean deforms below the walking area by about 0.08 m when necessary, with a 0.88 m margin and 9.2 m blend limit beyond the footprint. [Overflow film](../../dreams/the_waves/shaders/rooftop_film.gdshader) provides thin moving water and excludes the shaft. Contact, drainage and retained wetness derive from the shared sample and local phase. A visible depression remains possible where the fit rises sharply away from the structure. |
| Vessel | [ship_observation.gd](../../dreams/the_waves/ship/ship_observation.gd) samples centre and four supports at ±18 m and ±5.6 m. Damping weights 0.58/0.29/0.13 at current/−0.19/−0.42 s. Pitch/roll cap near 8°/5°. Deck height is max of damped mean +4.63 m and centre +2.78 m. X/Z and yaw are constrained. Mesh deformation follows a blended deck plane and hull width. [Ship film](../../dreams/the_waves/shaders/ship_film.gdshader), foam and spray use side incidence and strength. The ship emits one transform delta for the observer; the deck uses layer 2 and automatic platform carry excludes it. The upright capsule follows deck collision and keeps bounded deck-local height. |

## Detached shallow-water experiment

[solver_benchmark.gd](../../laboratories/water/solver_benchmark.gd) and [shallow_water.glsl](../../laboratories/water/shallow_water.glsl) form the Metal RenderingDevice laboratory. The first-order finite-volume update evolves depth and x/z depth-integrated momenta with bed elevation, Rusanov flux and well-balanced hydrostatic reconstruction. Storage buffers ping-pong on the GPU. Solid masks have reflective faces. Open ghost faces supply the authored incident height at the coast and account for inlet/outlet flux. The 640 m square stamps 149 actual footprints, bathymetry and the curved channel. It omits fine drainage, incident momentum calibration, under-bridge detail and moving hull dynamics. The explicit step must satisfy CFL constraints based on wave speed, velocity and cell width. This implementation was only checked on its tested fixture/grid regimes.

| Detached result | Evidence |
| --- | --- |
| Still water and dry areas | Sub-micrometre depth drift, maximum residual speed ≈1.6×10⁻⁶ m/s. |
| Dry-bed dam break | The 4 cm contour reached 36.88 m at 128² and 37.81 m at 256² versus 45.26 m analytically. Integrated depth error dropped from 9.053 to 6.069 m². |
| Reflective obstacle and open run | Obstacle interior stayed dry while the bypass reached 0.577 m. Across an open-run fixture 2554.87 m³ entered, 128.68 m³ exited, 2426.18 m³ remained and relative budget residual was about 10⁻⁶. |
| 512² coast | 1.25 m cells, timestep 0.006 s, 8.00 MiB buffers, final CFL 0.165, 0.052 ms/step and 1.91 ms readback. Over 218 s the berth peaked at 46.26 m at 133.77 s, substantially late, and ended with 13.05 m residual after the target reached zero. |
| 1024² coast | 0.625 m cells, timestep 0.003 s, 32.01 MiB buffers, final CFL 0.345, 0.281 ms/step and 7.99 ms readback. At 35 s the berth was 27.14 m versus the 33.93 m target. At 8× and 60 FPS the step cost alone projects to about 12.5 ms/frame. |

The laboratory is excluded from the standalone pack. Future possibilities include region-masked foam advection, whitewater breakup, improved steep geometry and depth/optics, narrower visual interaction grids, hybrid/offline effects and numerical validation of a separate calibrated domain. A production change needs Paul's authorization and demonstrated arrival/hold/drainage fit, convergence, wet/dry stability, CPU/GPU agreement, seeking/reset and accelerated timing, coupled protected structures and sustained render cost. Passing the toy fixtures alone is insufficient. [Validation workflow](PERFORMANCE_AND_VALIDATION.md)
