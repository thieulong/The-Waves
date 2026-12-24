"""
The Waves (UE 5.9) — 10-View 1920x1080 Metal SM6 Visual QA Capture Script (M14.3)
Uses ASceneCapture2D + UTextureRenderTarget2D (1920x1080, SCS_FINAL_COLOR_LDR, Metal SM6)
to capture all 8 required M14.3 verification views deterministically in one clean pass:
  1. 01_apt_interior_room.png   — Looking INSIDE the Apartment (ceiling, walls, carpet, bed, TV)
  2. 02_apt_window_dusk.png     — Looking OUT the Apartment window at dusk (cars, trees, neon, skyline)
  3. 03_apt_wave_crest.png      — Incoming smooth curling foaming tsunami wave + visible mist/spray
  4. 04_rooftop_pov.png         — Human-scale Kowloon rooftop props, ladder, containment
  5. 05_rooftop_crest.png       — Dramatic incoming curling wave over Kowloon tenements
  6. 06_ship_open_deck_pov.png  — Exact player eye position on open oak tall ship deck
  7. 07_ship_broadside_crest.png— Foaming curling broadside wave towering over open ship deck
  8. 08_apt_day_clear.png       — 12:00 Clear daylight verifying DRY matte asphalt + cars + trees
"""

import os
import subprocess
import unreal

OUTPUT_DIR = unreal.Paths.convert_relative_path_to_full(os.path.join(unreal.Paths.project_saved_dir(), "ReviewCaptures"))
M_TO_CM = 100.0
EYE_OFFSET_FROM_CAPSULE_CENTER_CM = 78.0  # Matches ATheWavesCharacter::FirstPersonCamera Z=78cm (88+78+2=168cm eye height)


def g2u_loc(gx: float, gy: float, gz: float) -> unreal.Vector:
    return unreal.Vector(gx * M_TO_CM, gz * M_TO_CM, gy * M_TO_CM)


def find_crest_time(sim, target_ue: unreal.Vector, t_min: float = 15.0, t_max: float = 115.0) -> tuple:
    """Scan simulation clock to find the exact peak wave crest timestamp at target_ue."""
    sim.reset_simulation()
    sim.trigger_tsunami()
    sim.set_paused(True)
    best_t, best_h = t_min, -999.0
    t = t_min
    while t <= t_max:
        sim.set_editor_property("sim_time", float(t))
        h = sim.get_wave_elevation_meters_at_ue(target_ue)
        if h > best_h:
            best_h = h
            best_t = t
        t += 1.0
    return best_t, best_h


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    level_sub = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    level_sub.load_level("/Game/Maps/TheWaves_Main")

    ue_sub = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    world = ue_sub.get_editor_world()

    ocean = weather = ship = traffic = None
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    for a in actor_sub.get_all_level_actors():
        cn = a.get_class().get_name()
        if cn == "TheWavesOceanActor":
            ocean = a
        elif cn == "TheWavesWeatherActor":
            weather = a
        elif cn == "TheWavesTallShipActor":
            ship = a
        elif cn == "TheWavesTrafficManager":
            traffic = a

    sim = None
    for cand in ("TheWavesSimulationSubsystem", "TheWavesSimulationSubsystem_0", "TheWavesSimulationSubsystem_1"):
        obj = unreal.find_object(world, cand)
        if obj is not None:
            sim = obj
            break

    unreal.log(
        f"[capture_review] Loaded world; ocean={ocean is not None}, weather={weather is not None}, "
        f"ship={ship is not None}, traffic={traffic is not None}, sim={sim is not None}"
    )

    if traffic:
        traffic.ensure_vehicle_materials()
        traffic.rebuild_traffic()
        unreal.log("[capture_review] Traffic materials ensured & traffic instances rebuilt for editor capture.")

    if sim:
        sim.set_scalability_tier(1)

    # Auto-calibrate exact crest timestamps for Apartment, Rooftop, and Ship
    apt_t, apt_h = find_crest_time(sim, g2u_loc(0.0, 0.0, 0.0)) if sim else (84.0, 40.0)
    roof_t, roof_h = find_crest_time(sim, g2u_loc(127.0, 0.0, 105.0)) if sim else (92.0, 41.0)
    ship_t, ship_h = find_crest_time(sim, g2u_loc(-293.0, 0.0, -510.0)) if sim else (48.0, 32.0)
    unreal.log(
        f"[capture_review] Calibrated crests: Apt t={apt_t:.1f}s ({apt_h:.1f}m), "
        f"Roof t={roof_t:.1f}s ({roof_h:.1f}m), Ship t={ship_t:.1f}s ({ship_h:.1f}m)"
    )

    # (filename, persp_idx, triggered, sim_time, time_of_day_h, weather_enum, pos_g_or_None_for_ship, (pitch, yaw, roll), fov)
    shots = [
        # 1. Looking INSIDE the Apartment from near the ocean window looking back across the whole room (bed on -X, TV on +X, ceiling, charcoal carpet)
        ("01_apt_interior_room.png", 0, False, 12.0, 18.0, unreal.TheWavesWeatherMode.CLEAR, (0.25, 34.68, -2.55), (-12.0, 90.0, 0.0), 94.0),
        # 2. Looking OUT the Apartment window at dusk onto the coastal avenue (painted cars, lush trees, neon signs, skyscrapers)
        ("02_apt_window_dusk.png", 0, False, 12.0, 18.0, unreal.TheWavesWeatherMode.CLEAR, (0.40, 34.68, -1.20), (-16.0, -42.0, 0.0), 76.0),
        # 3. Incoming smooth curling foaming tsunami wave + visible mist/spray from Apartment window
        ("03_apt_wave_crest.png", 0, True, max(10.0, apt_t - 5.2), 18.0, unreal.TheWavesWeatherMode.RAINY, (0.40, 34.68, -1.20), (-5.0, -78.0, 0.0), 76.0),
        # 4. Kowloon Rooftop POV at exact spawn eye height looking across human-scale AC units, utility box and access shaft
        ("04_rooftop_pov.png", 1, False, 12.0, 18.0, unreal.TheWavesWeatherMode.CLEAR, (126.10, 35.59, 105.40), (-14.0, -142.0, 0.0), 80.0),
        # 5. Kowloon Rooftop Crest — dramatic incoming curling wave over Kowloon tenements
        ("05_rooftop_crest.png", 1, True, roof_t - 4.0, 18.0, unreal.TheWavesWeatherMode.RAINY, (126.10, 35.59, 105.40), (-7.0, -100.0, 0.0), 76.0),
        # 6. Tall Ship Open Deck POV from EXACT player eye position (GetDeckSpawnTransformUE() + EyeHeight)
        ("06_ship_open_deck_pov.png", 2, False, 12.0, 18.0, unreal.TheWavesWeatherMode.CLEAR, None, (-6.0, -82.0, 0.0), 78.0),
        # 7. Tall Ship Broadside Crest from EXACT player eye position
        ("07_ship_broadside_crest.png", 2, True, max(10.0, ship_t - 4.0), 18.0, unreal.TheWavesWeatherMode.SEVERE, None, (-3.0, -78.0, 0.0), 78.0),
        # 8. 12:00 Clear Daylight from Apartment window verifying bright daylight + DRY matte asphalt street + cars + trees
        ("08_apt_day_clear.png", 0, False, 12.0, 12.0, unreal.TheWavesWeatherMode.CLEAR, (0.40, 34.68, -1.20), (-18.0, -42.0, 0.0), 76.0),
        # The same road camera before and during inundation makes the traffic and surface response easier to inspect.
        ("09_highway_clear.png", 0, False, 12.0, 12.0, unreal.TheWavesWeatherMode.CLEAR, (27.4, 5.2, 68.0), (-7.0, -109.0, 0.0), 76.0),
        ("10_highway_surge.png", 0, True, 91.0, 12.0, unreal.TheWavesWeatherMode.CLEAR, (27.4, 5.2, 68.0), (-7.0, -109.0, 0.0), 76.0),
    ]

    rt = unreal.RenderingLibrary.create_render_target2d(
        world, 1920, 1080, unreal.TextureRenderTargetFormat.RTF_RGBA8_SRGB
    )
    cap_actor = actor_sub.spawn_actor_from_class(unreal.SceneCapture2D, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
    cap_actor.set_actor_label("QA_SceneCapture2D")
    scc = cap_actor.capture_component2d
    scc.set_editor_property("texture_target", rt)
    scc.set_editor_property("capture_source", unreal.SceneCaptureSource.SCS_FINAL_COLOR_LDR)
    scc.set_editor_property("capture_every_frame", False)
    scc.set_editor_property("capture_on_movement", False)
    scc.set_editor_property("always_persist_rendering_state", True)

    for idx, (filename, persp_idx, triggered, sim_time, tod_h, weather_mode, pos_g, (pitch, yaw, roll), fov_deg) in enumerate(shots):
        scc.set_editor_property("fov_angle", float(fov_deg))

        if sim:
            sim.reset_simulation()
            if triggered:
                sim.trigger_tsunami()
            sim.set_paused(True)
            sim.set_editor_property("sim_time", float(sim_time))
            sim.set_time_of_day_hours(float(tod_h))
            sim.set_weather_mode(weather_mode)
            persp_enum = [
                unreal.TheWavesPerspective.APARTMENT,
                unreal.TheWavesPerspective.ROOFTOP,
                unreal.TheWavesPerspective.SHIP,
            ][persp_idx]
            sim.set_perspective(persp_enum)

        if ship and hasattr(ship, "sync_ship_motion"):
            for _ in range(6):
                ship.sync_ship_motion(0.05)
        if ocean and hasattr(ocean, "force_update_ocean"):
            ocean.force_update_ocean()
        if weather and hasattr(weather, "force_update_weather"):
            weather.force_update_weather()

        if pos_g is not None:
            cam_loc = g2u_loc(*pos_g)
        elif ship:
            # EXACT player eye position: GetDeckSpawnTransformUE() capsule center + FirstPersonCamera Z offset (78 cm)
            spawn_tf = ship.get_deck_spawn_transform_ue()
            cam_loc = spawn_tf.translation + unreal.Vector(0.0, 0.0, EYE_OFFSET_FROM_CAPSULE_CENTER_CM)
            unreal.log(f"[capture_review] Ship exact spawn_tf={spawn_tf.translation}, eye_cam_loc={cam_loc}")
        else:
            cam_loc = g2u_loc(-293.0, 6.3, -510.0)

        cam_rot = unreal.Rotator(roll=roll, pitch=pitch, yaw=yaw)
        cap_actor.set_actor_location_and_rotation(cam_loc, cam_rot, False, True)

        if sim:
            elev_m = sim.get_wave_elevation_meters_at_ue(cam_loc)
            phase_str = sim.get_current_phase_string()
            unreal.log(
                f"[capture_review] Shot {idx + 1}: {filename} tod={tod_h:.1f}h weather={weather_mode} "
                f"phase='{phase_str}', local_wave_elev={elev_m:.2f}m, cam={cam_loc}"
            )

        for _ in range(4):
            scc.capture_scene()

        base_name = os.path.splitext(filename)[0]
        unreal.RenderingLibrary.export_render_target(world, rt, OUTPUT_DIR, base_name)
        raw_path = os.path.join(OUTPUT_DIR, base_name)
        png_path = os.path.join(OUTPUT_DIR, filename)

        if os.path.exists(raw_path):
            subprocess.run(["sips", "-s", "format", "png", raw_path, "--out", png_path], check=False, capture_output=True)
            os.remove(raw_path)
        elif os.path.exists(raw_path + ".hdr"):
            subprocess.run(["sips", "-s", "format", "png", raw_path + ".hdr", "--out", png_path], check=False, capture_output=True)
            os.remove(raw_path + ".hdr")

        size_kb = os.path.getsize(png_path) // 1024 if os.path.exists(png_path) else 0
        unreal.log(f"[capture_review] Shot {idx + 1}/{len(shots)} saved: {png_path} ({size_kb} KB)")

    cap_actor.destroy_actor()
    unreal.log(f"[capture_review] All {len(shots)} shots complete")


if __name__ == "__main__":
    main()
