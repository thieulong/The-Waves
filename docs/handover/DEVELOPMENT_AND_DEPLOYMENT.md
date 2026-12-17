# Development and deployment

**Applies to M10.2 (built on performance baseline `fc88679`).** [Start here](START_HERE.md) · [Validation](PERFORMANCE_AND_VALIDATION.md) · [Dependencies](../DEPENDENCIES.md)

## Start from a known checkout

```sh
git status --short --branch
git log -8 --oneline
git show --no-patch release/v1.0.0
git log -1 -- docs/handover
./tools/setup.sh
./tools/disk_usage.sh
```

Read [AGENTS.md](../../AGENTS.md), [progress](../PROGRESS.md) and specialist documents for the assigned scope. Preserve unrelated edits. Local integration is on `main`. `release/v1.0.0` points to `e7401a4`. The project was previously named Dream-Simulator and was officially renamed The Waves during M10.2 (including the local `The-Waves` directory and `thieulong/The-Waves` GitHub repository); scripts use repo-relative paths so the checkout can also be relocated to an external SSD later without breaking tooling. The `origin` remote is `git@github.com:thieulong/The-Waves.git` (`https://github.com/thieulong/The-Waves`). Do not change remotes without approval.

Setup validates or installs the signed `4.8.stable.official.6b1d9928d` Apple Silicon runtime under `.local/engine/Godot.app`, pinned by version and download SHA-256. The sibling `_sc_` marker scopes editor data to `.local/engine/editor_data/`. `--with-export-template` installs the verified 4.8 macOS template and removes its staged download. Tools set temporary/log paths with `local_paths.sh`. Imported shaders, GPU textures and QOA audio use `.godot/`. The game uses Godot's built-in asset imports. Existing shared FFmpeg and FFprobe were used for media QA. Keep new tooling local, get approval before installing Homebrew dependencies or buying assets, and install Blender only for an approved asset workflow.

## Run, validate and commit

```sh
./'Launch The Waves.command'
./'Launch The Waves.command' --apartment --resolution 1920x1080
./'Launch The Waves.command' --rooftop
./'Launch The Waves.command' --ship
./'Launch The Waves.command' --ocean
./'Launch The Waves.command' --tsunami
./'Launch The Waves.command' --foundation
./'Launch The Waves.command' --headless --import
./tools/test_unified.sh --graphical
```

The no-argument launcher opens the title. Location switches can also start from the pause menu or V. The foundation, ocean and tsunami launch modes are technical laboratories. Use the complete [suite commands](PERFORMANCE_AND_VALIDATION.md) before integrating, verify graphics on Metal and inspect an actual window during visual work.

Keep one production implementation. Coordinate overlapping changes sequentially or use separate Git branches/worktrees. For example, start authorized work using `git switch -c codex/roof-material-review`. Review and integrate bounded diffs, preserve accepted commits and record meaningful decisions and measured results. Commit only source and approved documentation/asset files by explicitly staging them. Check `git diff --check`, `git diff --cached --check`, `git diff --cached` and `git status --short`, then use `git commit -m 'Describe the validated change'`. Exports, imports, scratch data, credentials and raw evidence stay ignored. Do not push, force-push, change remotes or publish without authorization.

## Antigravity workflow

Paul assigns Antigravity a bounded visual change with named locations, editable paths and acceptance criteria. Examples include one façade kit, a material family or lighting within an existing viewpoint. ChatGPT plans the change, coordinates ownership of shared files and reviews the resulting evidence. Paul manually playtests major changes and provides creative approval. Codex owns core simulation work and is available for independent live Computer Use checks, advanced profiling or technical diagnosis. Routine visual iterations can be implemented and verified entirely by Antigravity.

1. Check `git status --short --branch`, the latest [progress](../PROGRESS.md) entry and whether any active assignment touches the same source paths. Use sequential changes or separate local branches/worktrees with disjoint edits. Resolve overlapping ownership before editing. Keep one canonical production implementation and preserve accepted Git history.
2. Capture the base revision using the same location, resolution and preset you will use for the revised comparison. Run the relevant suite and capture again after the visual edit.

   ```sh
   ./tools/visual_review.sh apartment --resolution 1920x1080 --quality high
   ./tools/test_apartment.sh --graphical
   ./tools/visual_review.sh apartment --resolution 1920x1080 --quality high --video
   ```

3. Review the PNGs and timing output from both printed directories. Use the moving gameplay profiler when testing input, movement or frame pacing. Report actual framebuffer and quality. Label any unverified result, including gameplay that could only be scripted.
4. In `docs/PROGRESS.md`, record the source revision, changed files and assets, commands and outputs, known defects or skipped checks, evidence paths and the exact next implementation step. Include a licence record for any external asset. Review the local diff before integration. Ask for approval before changing protected geometry, the authoritative water model or engine scope. A core replacement needs validated CPU/GPU behaviour, replay/reset, structure safety and performance. Only Paul can authorize a push or external publication.

The launcher and review script require a local graphical session with Forward+ Metal for render evidence. Terminal automation supplies poses and player inputs, so Antigravity needs no Computer Use permission. If no graphical session is available, run headless suites and mark graphical checks pending for Paul or Codex. The wrapper uses existing source scripts and Godot Movie Maker. FFmpeg is optional for compression and playback verification. [Arguments, evidence paths and test coverage](PERFORMANCE_AND_VALIDATION.md#automated-visual-review-without-computer-use)

## Native release

```sh
./tools/setup.sh --with-export-template
./tools/export_macos.sh
# Updating an existing local app
./tools/export_macos.sh --replace
codesign --verify --deep --strict --verbose=2 'exports/The Waves.app'
lipo -archs 'exports/The Waves.app/Contents/MacOS/The Waves'
open -n -W 'exports/The Waves.app' --args --quit-after 240 -- --ship
```

Open the application in Finder for interactive play. [Export configuration](../../export_presets.cfg) uses an arm64 release runtime, bundle identifier `com.thewaves.app` and ad-hoc signing. The script stages and verifies the bundle before publishing it locally. It includes the icon, PCK, asset register, Godot licence and third-party notices. Test scripts, profiling tools and the detached solver are excluded. Keep only the canonical standalone application. External distribution needs Developer ID signing and notarization. [Godot on macOS](https://docs.godotengine.org/en/4.8/tutorials/export/running_on_macos.html) · [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/)

Both source and app use the Godot macOS `user://` directory at `~/Library/Application Support/Godot/app_userdata/The Waves/`. User preferences live in `settings.cfg` and are atomically replaced. On first launch under the new name, if `user://settings.cfg` does not yet exist, the app performs a one-time validated migration from legacy `~/Library/Application Support/Godot/app_userdata/Dream-Simulator/settings.cfg` without deleting the legacy folder. The smoke and gameplay profiling paths use isolated filenames. Raw M10 metrics and motion evidence are under ignored `reports-local/m10/`, and `The-Waves-Handover.zip` is under `reports-local/m10_2/`.

## Removal and disk accounting

```sh
./tools/disk_usage.sh
./tools/clean.sh
./tools/uninstall.sh
./tools/uninstall.sh --include-runtime-data
```

Run the previews with Godot closed. Copy evidence or the ZIP to an approved place if you intend to clear the reports. Apply approved regenerable cleanup with `./tools/clean.sh --apply`. Remove project-owned dependencies and export with `./tools/uninstall.sh --apply`. When deliberately removing this game's settings and runtime cache too, preview and then use `./tools/uninstall.sh --include-runtime-data --apply`. The scripts verify checkout identity and refuse symlink escapes. They preserve other user files, shared parent directories, other apps and the Git repository. OS-managed historical records may persist. Keep total attributable project space below 10 GB.
