# The Waves

A tsunami crosses a coastal city in real time. Watch it reach the streets from an apartment, step onto the rooftop, or ride out the surge on a ship. Switch viewpoints while the same wave continues across the city.

![A breaking wave overtakes the city in late afternoon](docs/screenshots/sunset.jpg)

## Play on Mac

**[Download The Waves for Apple silicon](https://github.com/thieulong/The-Waves/releases/download/v2.0.0/The-Waves-Mac-arm64.zip)** · [Release notes and checksum](https://github.com/thieulong/The-Waves/releases/tag/v2.0.0)

The ZIP is about 1.37 GB. Use a Mac with Apple silicon and Metal. The app targets macOS 14 or later and was tested on macOS 27.2.1. Allow at least 4 GB of free space for the ZIP and extracted app. No editor, Terminal commands or additional launcher are required.

1. Download the Mac ZIP under **Releases**. GitHub’s source archives contain development files only.
2. Double-click the ZIP in Finder. Read [PLAY.txt](docs/PLAY.txt) and move **TheWaves.app** to Applications.
3. Open the app and choose **Start**. Pick **Apartment**, **Rooftop** or **Ship**.
4. Choose your settings and select **Enter world**. Press **T** when you are ready, or set a delay before entering.

This is a locally signed development build. It has no Apple Developer ID signature or notarization. macOS may block first launch. If that happens, check the publisher and checksum before deciding whether to proceed. See [Apple’s guidance for downloaded apps](https://support.apple.com/en-us/102445).

**First run** · Try Rooftop at 17:00 with clear skies, Balanced graphics and a 40 m crest. Press T, then switch to Ship with 3 to see the surge reach the river. Use 2 to return to the rooftop. Severe weather includes flashing lightning. Some viewpoints briefly go underwater.

## Controls

| Action | Input |
| --- | --- |
| Walk and look | WASD or arrows, mouse or IJKL |
| Recapture the mouse | F |
| Apartment, Rooftop, Ship | 1, 2, 3 |
| Deck or exterior camera | V |
| Trigger or reset the wave | T or R |
| Pause or resume | P |
| Slow down or speed up | [ or ] |
| Toggle the warning siren or statistics | M or H |
| Cycle weather, time or graphics | F1, F2, G |
| Open settings or resume | Esc or Tab |

**Quit** in settings returns to the title. **Quit** on the title closes the game. Reset an active event before adjusting its height, speed or breaking force.

## In the game

| Apartment | Rooftop |
| --- | --- |
| ![City through the apartment window](docs/screenshots/apartment.jpg) | ![The wave seen from the roof](docs/screenshots/rooftop.jpg) |
| **Ship** | **Street detail** |
| ![The ship at its berth](docs/screenshots/ship.jpg) | ![Overhead wires and shops](docs/screenshots/street.jpg) |

[See the in-game controls](docs/screenshots/controls.jpg)

## About this build

The wave uses a moving surface with local responses around buildings, buoyancy and debris transport. It is a fictional experience for entertainment. Water opacity adjusts apparent murkiness. No physical flood predictions are intended.

The Mac build averaged 51.98 FPS in the scripted Balanced run at 1600 × 900 and 80% internal resolution. Performance varies with the Mac, scene and settings.

This branch contains the Unreal Engine 5.9 C++ implementation, configuration, interface assets and development tools. The large editor content and raw asset library are kept separately. A source checkout alone cannot rebuild the full map. The playable ZIP includes its cooked assets. [Development notes](docs/README_UE5_SETUP.md) · [Earlier Godot project](https://github.com/thieulong/The-Waves/tree/3488572a4384d77b0908f0b2f54c978240290eb2)

The Waves uses Unreal Engine by Epic Games. Environment assets include [Poly Haven](https://polyhaven.com/) models and materials. The interface uses [Caveat Brush](Content/Slate/caveatbrush-OFL.txt) and [Alegreya Sans](Content/Slate/alegreyasans-OFL.txt). See [play terms and credits](docs/PLAY.txt).
