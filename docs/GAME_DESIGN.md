# The Waves

## 2. Project identity

- Title: The Waves
- Repository: The-Waves (`https://github.com/thieulong/The-Waves`)
- Internal identifier: `the_waves`
- Genre: Immersive first-person coastal dream experience
- Primary platform: macOS on Apple Silicon
- Target hardware: Apple M3 Pro with 36 GB unified memory

The Waves is a standalone first-person experience built around three protected coastal perspectives: The Apartment, The Rooftop and The Ship. The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2.

The codebase remains modular under `dreams/the_waves/`, `core/` and `shared_assets/` to support clean maintenance and future expansion.

## 3. Creative vision

The Waves recreates three recurring childhood dreams involving enormous ocean waves approaching a coastal city.

The experience is not a disaster survival game. It is about observing an overwhelming natural phenomenon from a place of relative safety.

The player experiences anticipation, fear, fascination, comfort and tranquillity.

The defining sequence is:

1. An ordinary, windy evening with light rain.
2. A massive wave becomes visible far away.
3. The wave gradually approaches the city.
4. The wave reaches the player's location.
5. Water flows around the protected observation location.
6. The main crest passes.
7. The water gradually settles and recedes.

There are no enemies, survival objectives, health bars, death mechanics, forced escape sequences or horror elements.

The player remains protected throughout the experience.

## 4. World and artistic direction

All three scenarios occupy one continuous fictional coastal city and share the same simulation state.

The city combines older Singapore and Hong Kong architectural influences.

Visual requirements:

- A mixture of vintage and modern architecture.
- Older concrete residential apartment buildings.
- Tall buildings of varying heights.
- Traditional shops and restaurants.
- Neon signs and illuminated advertisements.
- Weathered facades, balconies and air-conditioning units.
- A six-lane highway with moving vehicles.
- Bridges, narrow streets and a river connected to the ocean.
- A nostalgic and lived-in atmosphere.
- Realistic proportions and physically motivated lighting.

Avoid futuristic cyberpunk architecture, excessively modern glass towers, abandoned-city aesthetics and cartoon-style rendering.

Default environmental conditions:

- Cloudy coastal evening around 6 PM.
- Strong wind.
- Soft, diffused natural lighting.
- Moving clouds.
- Cinematic, slightly desaturated colour grading.
- Light steady rain, wet exterior materials and reduced rain beneath shelter.

The water is dark blue-grey, with slate troughs and locally translucent blue water against the glass. Use white impact foam, irregular bubbles, sky reflections, depth-dependent absorption and refraction.

Do not use muddy brown floodwater, excessive debris or floating rubbish as default effects.

Physical motion should be convincing, although the wave's appearance and the survival of observation locations intentionally follow dream logic.

## 5. Dream scenarios

### Dream 01 — The Apartment

A small studio apartment on level 11, with its carpet 33 m above normal sea level.

Interior:

- Four walls, three of which consist of large floor-to-ceiling glass panels.
- Approximately 270-degree surrounding view.
- Large glass panels framed by black steel.
- Dark charcoal-grey carpet.
- A bed positioned near the centre of the room, with its headboard against the only solid wall.
- A slightly messy, lived-in interior.
- A television opposite the bed and scattered clothes, shoes, books, charging cable and other everyday belongings.

When standing near the bed and facing away from the solid wall:

- Front windows look across the six-lane highway towards modern white residential towers of varied heights.
- Right windows look inland along the highway between the host building and the opposite apartments.
- Left windows look over nearby rooftops, vegetation, waterfront blocks, the distant bridge and an open corridor for the incoming crest.

The apartment district is primarily inspired by older Singapore.

The wave approaches from the ocean visible through the left windows.

The reference crest is about 40 m. The default 33.93 m surge holds for about 65 simulation seconds, then recedes over roughly 120 seconds. These settings establish the dream’s scale and pacing.

As it reaches the apartment:

- Water strikes the exterior glass.
- White foam, turbulence, bubbles and moving water are visible in close detail.
- Approximately the lower 30% of the window becomes submerged.
- The player can see through portions of the blue water.
- Water continues flowing past and striking the building.
- The waterline gradually decreases after the wave passes.

The apartment remains dry and structurally intact.

The glass-water interaction is a signature feature. Exterior water covers and then exposes the lower city. After recession the highway stays empty, wet and quieter until reset. The buildings remain intact.

### Dream 02 — The Rooftop

A rooftop on a moderately tall building within a dense Hong Kong-inspired district.

It sits below neighbouring taller buildings. The deck is dark weathered concrete, with a red steel ladder in a guarded access recess.

The initial rooftop is a 33.89 m weathered concrete deck near XZ (127, 105) in an older residential neighbourhood. It has parapets, ventilation, drains and a stairwell structure. The player can switch to it from the apartment on the same timeline.

The player watches the enormous wave approach from far away.

As the wave reaches the building:

- Water rises approximately to the rooftop elevation.
- Some water spills across the rooftop.
- The player remains standing safely.
- The main surge passes around the building.
- Surrounding streets and lower buildings become submerged.
- After the main crest passes, the remaining water temporarily settles around rooftop level.

The player can observe the flooded city in all directions.

The building remains structurally intact.

### Dream 03 — The Ship

A three-masted historical wooden ship moored to the west bank beyond a bend in the western river at XZ (−396, −624). Its 60 m hull has a raised stern, secured canvas and a sheltered first-person deck. The bow view leads into the curved urban channel.

The ship is not travelling offshore.

Its appearance resembles a large traditional wooden ark or old passenger vessel.

Key characteristics:

- Large, tall wooden hull.
- Spacious open deck.
- High permanent roof supported by wooden columns.
- Open sides without doors or enclosed passenger rooms.
- Weathered wooden materials.
- Bow facing toward the ocean.
- Moored along the riverbank.

The player stands beneath the open-sided wooden pavilion and looks toward the bow and ocean.

The incoming wave enters the river aggressively.

The primary water flow passes around the sides of the ship rather than directly overwhelming the bow.

Water strikes the hull, producing visible side impacts, splashes and foam. Some water may spill onto the deck.

The vessel responds to shared local water samples with controlled heave, pitch and roll. Short arms connect it to floating guides, and the mooring keeps its world X/Z position as the surge rises. The player can move on the protected deck and switch to the other viewpoints during the event.

It must not capsize, break apart or be swept away.

## 6. Shared simulation requirements

The three scenarios share:

- The same world coordinates.
- The same simulation clock.
- The same ocean and tsunami event.
- The same environmental conditions.
- Consistent water elevations and propagation.
- Consistent reset behaviour.

Switching between perspectives must not restart the simulation unless the player explicitly requests a reset.

The initial release will focus on first-person observation from the three predefined locations. Extensive exploration and free-camera modes are outside the initial scope.

## Installation and storage

Keep the development toolchain local and removable. Manage source, original assets, generated rendering data, dependency storage and exports as distinct parts of the 10 GB active project budget. Keep launch accessible from Finder throughout development.

## Late-afternoon visual reference

The default The Waves atmosphere evokes a windy coastal evening around 6 PM. Use an overcast grey-blue sky, dark cloud undersides, a soft low directional light and restrained warm highlights. The water should stay clean and translucent in shallow areas, with slate crests, darker troughs and sparse wind-driven whitecaps.

## Laboratory surge reference

For the first full event, use a 24 m main crest and a distinct 17 m sustained surge at the reference point. The player sees the wave approach, rise, pass and recede continuously. The laboratory camera may temporarily move below the simulated water surface while the observer remains safe. The final locations will depict protection through their own structures and detailed local water interactions.

## The Apartment prototype

The first actual dream perspective is a modest level-11 studio with three steel-framed glass faces, a charcoal carpet and a bed against the solid wall. Standing by the bed and facing the residential blocks, the six-lane highway lies between the host and the white residential towers, then extends inland through the right-hand view. The harbour and bridge are to the left. The left windows are the main crest sightline. The exterior surge typically reaches about the lower third of the glazing. The brief crest can cover every pane before it settles and recedes. The room stays dry and the player remains protected.

The level-11 apartment preset uses a 40 m crest, a 33.93 m surge held for 65 s behind the crest, and a 120 s recession. The TV faces the bed. Afternoon light remains overcast and windy. City composition layers nearby roofs, street trees and neighbourhoods with a more varied distant skyline. The user-supplied photograph guided composition only.
