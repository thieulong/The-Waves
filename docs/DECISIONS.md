# Technical decisions

| Milestone | Decision | Basis and open items |
| --- | --- | --- |
| M00 | Use official standard Godot 4.8 arm64 with Forward+ and native Metal | Fits the GDScript toolchain and M3 Pro hardware. Review compatibility if a different Mac or editor version joins development. [Release](https://godotengine.org/download/archive/4.8-stable/) · [Renderer documentation](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) |
| M00 | Use a 1280 × 720 logical window and opt-in mouse capture | Provides a convenient developer window and lets the owner open the lab without locking the cursor. Retina backing resolution depends on macOS display configuration |
| M00 | Keep the foundation as a lab scene with a static blue ocean mesh, simple overcast sky and fog | Gives an isolated place to verify the viewpoint and renderer. M01 will evaluate ocean shading, displacement and distance scaling |
| M00 | Use a capsule and matching static deck and parapet colliders | The scene defines a small physical test area without location-specific constraints in the reusable observer |
| Future | Keep the four-layer water plan and defer the flood solver and shared runtime design | Quantify the renderer and water state needs in M01 and M02. Flood fidelity, simulation domain sizing, and local interactions remain open |
| M00.1 | Pin Godot to the official 4.8 arm64 build. Keep the signed app intact in `.local/engine/` and put the editor marker beside the bundle | Checked the pinned release SHA-256 on clean install, then code signature, publisher identity, Gatekeeper and executable version. The macOS runtime data path is registered separately. [Godot source](https://github.com/godotengine/godot/blob/4.8-stable/platform/macos/os_macos.mm) |
