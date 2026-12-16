# Dream-Simulator implementation rules

Paul owns the project and has final creative and scope authority. ChatGPT handles technical architecture, game design, planning and implementation review. Codex implements, tests, debugs, maintains and optimises the game. Make minor implementation choices independently and record meaningful architectural changes in `docs/DECISIONS.md`. Seek approval for scope expansions and engine replacements.

- Follow `docs/GAME_DESIGN.md` for the creative requirements and `docs/ROADMAP.md` for milestone boundaries. Finish each authorised milestone with a runnable build, reproducible checks and a documented review checkpoint. Wait for authorisation before beginning the next milestone.
- Keep the three The Waves locations protected and ultimately connected to one world, water state and clock. Keep perspective changes independent of explicit reset.
- Use stable Godot 4, GDScript and GPU shaders on Apple Silicon. Verify renderer and API support against the installed engine. Keep scenario resources under their dream and put reusable components in `core/` or `shared_assets/` as needed.
- Keep the four water layers described in `docs/ARCHITECTURE.md`. Prioritise convincing water, shared state and lightweight local effects. Avoid premature abstractions or a city-scale 3D CFD solver.
- Keep setup and launch simple. Prefer free, lightweight tools and reusable assets. Record licences, origins, attribution and sizes. Track performance and storage against `docs/PERFORMANCE.md`.
- Run headless import, script and scene validation, and relevant smoke tests. Attempt a graphical launch for rendering work when available. Record what was rendered, visually inspected, automated or left unverified.
- Preserve user files. Review Git changes and exclude caches, exports, temporary files, machine-local data and secrets. Never force-push, change remote settings or push without approval.
- Prefer project-local dependencies and a pinned, verified setup. Avoid global package installs, require approval for new Homebrew dependencies, and install Blender only when needed. Create a project-local Python environment only if Python packages are required.
- Register identifiable project-owned tools and artifacts in `docs/DEPENDENCIES.md`. Keep local dependencies, generated downloads, imports, runtime caches and exports ignored. Measure the complete attributable footprint. Maintain preview-based cleaning and uninstall, verify destructive behavior in disposable fixtures, and preserve shared installations. OS-managed historical records can persist.
