# M09 final release

Dream-Simulator 1.0.0 contains The Waves, one continuous rainy coastal world with The Apartment, The Rooftop and The Ship. Choose **Enter a dream** to start a fresh observation. **T** starts the wave, **V** changes perspectives on the current timeline and **R** restarts the selected session. The optional start delay is off by default.

## Apple Silicon application

Open [Dream-Simulator.app](../../exports/Dream-Simulator.app) from Finder. The local bundle is Apple Silicon arm64, with a custom icon, bundle identifier `com.dreamsimulator.thewaves` and version 1.0.0. The pinned Godot release template runs independently of the editor. An ad-hoc signature passed strict local code-sign verification. Gatekeeper's distribution assessment rejected the local ad-hoc build. Developer ID signing and notarization are pending for any external distribution. The app was kept local. [Godot macOS guidance](https://docs.godotengine.org/en/4.8/tutorials/export/running_on_macos.html) · [Apple notarization guidance](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/)

The app was opened through the project’s Finder window and loaded the title and all three perspectives. Desktop Computer Use triggered and paused the shared wave, then observed the same frozen time on the ship, in the apartment and on the rooftop. The packaged app saved Ultra and a 60 FPS cap, and both were visible after relaunch. The existing preference file was restored and its original checksum verified. The local 75 Hz display delivered approximately 37 FPS when the 60 FPS cap and V-Sync were both enabled. The recommended review setting uses V-Sync on and the FPS limit set to Unlimited. Scripted source tests additionally verified reset, controls, timed start, restored defaults, shared soundscape transitions and isolated preference round-tripping.

Audited app resources include the ship, roof and glass shaders, Godot bus layout, active audio streams, latest menu imagery and notices. Finder showed the custom app icon. The three packaged direct observation arguments started and exited in logged headless checks. Actual player selection and switching were also exercised in the packaged graphical build. The final rebuilt bundle launched and exited on Metal through macOS Launch Services. [Preference test](../../reports-local/m09/finder-settings.txt) · [Final launch](../../reports-local/m09/final-launchservices.log) · [Export log](../../reports-local/m09/export.txt)

## Presentation and controls

The rebuilt title has separate dream selection, settings, controls and about pages. The location cards and title use current game renders. The optional first-session prompt can be dismissed and opened again through the controls page. Ordinary settings support four quality tiers, resolution, fullscreen, V-Sync, FPS limit, rendering scale, reflections, sensitivity, field of view, reduced motion, rain and separate volume controls. The developer event panel remains available through **Tab**.

| Player screen | Evidence |
| --- | --- |
| Startup and dream selection | [Title](../../reports-local/m09/title.png) · [Locations](../../reports-local/m09/dream-selection.png) |
| Controls and first session | [Controls](../../reports-local/m09/controls.png) · [Optional first-session guide](../../reports-local/m09/first-session.png) |
| Preferences | [Display settings](../../reports-local/m09/settings-display.png) · [Sound and observation settings](../../reports-local/m09/settings-observation.png) |
| Pause and project information | [Pause and continue](../../reports-local/m09/pause.png) · [About](../../reports-local/m09/about.png) |

The matched interface comparisons place M07 on the left and 1.0.0 on the right. [Title](../../reports-local/m09/comparisons/title.jpg) · [Settings](../../reports-local/m09/comparisons/settings-display.jpg) · [Pause](../../reports-local/m09/comparisons/pause.jpg)

## Gameplay recording

The 61.93-second walkthrough follows one continuous event. Godot Movie Maker captured at 1280 × 720 and 30 FPS. The H.264 video and 48 kHz stereo AAC audio decoded end to end. The ship's impact, apartment glass rise and rooftop overflow play at 1×. At approximately 0:09–0:15, 0:27–0:29, 0:41–0:44 and 0:49–0:56, the game clock runs at 8×. [Gameplay video](../../reports-local/m09/the-waves-gameplay.mp4) · [Capture timeline](../../reports-local/m09/walkthrough-capture.txt)

Actual game audio peaks at −12.9 dBFS in the walkthrough. A separate Metal capture made from the standalone app produced 48 kHz stereo audio with a −31.3 dBFS peak in quiet ship ambience. Subjective listening was unavailable to the reviewing model. [Walkthrough levels](../../reports-local/m09/walkthrough-audio-levels.txt) · [Standalone capture](../../reports-local/m09/standalone-metal.txt) · [Standalone levels](../../reports-local/m09/standalone-audio-levels.txt) · [Recordings and licences](../ASSETS.md)

## Validation and performance

All seven source regression suites passed in headless mode and on Forward+ Metal after the release changes. These cover laboratory controls, shared water, city layout, apartment protection, rooftop overflow, ship motion and unified playback. The final GPU tests validated 29.9% mean sustained glazing coverage, the protected roof and moving foredeck, and CPU/GPU river transport parity. The detached solver passed its numerical fixtures and remained outside production because it missed the authored coastal arrival and drainage targets. The production water uses one analytic height model and a bounded transport estimate. [Numerical results and 17 matched environment pairs](M08_REALISM_REPORT.md)

The M08 endurance profile used the final world and water with default reflections at actual 1920 × 1080. High averaged 72.6 FPS and Ultra 62.9 FPS, with 15.62 and 18.86 ms p95 frame times respectively. The 1080p short matrix covered all three locations and the key event stages. Its unrestricted setting still sometimes ran near display cadence. At 1600 × 900 both presets were typically near the 75 Hz display cap. The endurance runs measured about 597 MiB peak resident memory and zero swapouts. [Performance and reproduction](../PERFORMANCE.md)

## Build and removal

```sh
./tools/setup.sh --with-export-template
./tools/export_macos.sh
./tools/disk_usage.sh
./tools/clean.sh
./tools/uninstall.sh --include-runtime-data
```

Use `./tools/export_macos.sh --replace` to refresh a previously built local bundle. The source launcher remains available as `./'Launch Dream Simulator.command'`. Preview and destructive fixture tests verified regenerable cleanup, refusal of an external symlink and project-owned dependency removal. Clean and uninstall both list the local app. Uninstall explicitly lists the shared source and release preference directory only when requested. The fixture testing preserved the active checkout and live Application Support data. [Maintenance and runtime inventory](../DEPENDENCIES.md)

The checkout uses about 0.84 GiB, including the 158 MiB standalone app, local toolchain, Git history, imports and evidence. Cleanup reclaimed 42.1 MiB across 50 verified redundant files and retained the matched screenshots and playable final video. [Final storage inventory](../../reports-local/m09/disk-usage.txt) · [Removed files and checksums](../../reports-local/m09/obsolete-media-removed.tsv)

## Known limits

- The city and vessel remain stylised, with some repeated facades and foliage forms.
- Steep water remains a height field. The foam, thin overflow, sky response and partial screen-space reflections have bounded optical approximations.
- Subjective audio review and external macOS distribution verification are pending.
- M08.6 is recorded in local commit `d6acdc6`. Find the M09 local release commit with `git log -1 -- docs/reports/M09_FINAL_RELEASE_REPORT.md`.
