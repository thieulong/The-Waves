"""
The Waves (UE 5.9) — Procedural World Assembly Script (M14)
Assembles /Game/Maps/TheWaves_Main using:
  - C++ actors from ue5-core (TheWavesGameMode, TheWavesTallShipActor, TheWavesTrafficManager)
  - Water & atmosphere actors/materials from ue5-water (TheWavesOceanActor, TheWavesWeatherActor, M_TheWaves_*)
  - Exact Nanite architecture, vehicle & CC0 Poly Haven assets from import_assets_report.json

Coordinate mapping (ue5-core contract #107):
  UE5_X = Godot_X * 100.0 (East = +X)
  UE5_Y = Godot_Z * 100.0 (South/Inland = +Y, Coast/Ocean = -Y at -91000 cm; tsunami travels along +Y)
  UE5_Z = Godot_Y * 100.0 (Up = +Z, SeaLevel = 0 cm, Apartment floor = 3300 cm, Rooftop deck = 3389 cm)
"""

import json
import math
import os
import random
from collections import defaultdict
import unreal

REPORT_PATH = os.path.join(unreal.Paths.project_dir(), "RawAssets", "import_assets_report.json")
M_TO_CM = 100.0


def g2u_loc(gx: float, gy: float, gz: float) -> unreal.Vector:
    return unreal.Vector(gx * M_TO_CM, gz * M_TO_CM, gy * M_TO_CM)


def g2u_scale(sx: float, sy_up: float, sz: float) -> unreal.Vector:
    return unreal.Vector(sx, sz, sy_up)


def g2u_yaw_deg(godot_yaw_rad: float) -> float:
    return math.degrees(-godot_yaw_rad)


# Shared Coastal Geography Constants (Godot coastal_layout.gd & WORLD_LAYOUT.md)
GROUND_Y = 1.75
STREET_Y = 1.87
HIGHWAY_X = 18.0
ROAD_HEIGHT = 2.65
HIGHWAY_START = -351.0
HIGHWAY_END = 452.0
HIGHWAY_WIDTH = 22.0
COAST_Z = -910.0
RIVER_INLAND_Z = -381.0
RIVER_PROFILE = (-337.0, COAST_Z, RIVER_INLAND_Z - COAST_Z, 44.0)
BRIDGE_ZS = (-714.0, -438.0)

APARTMENT_FLOOR_Y = 33.0
APARTMENT_SPAWN = (0.22, APARTMENT_FLOOR_Y + 0.90, -1.26)

ROOFTOP_SITE = (127.0, 105.0)
ROOFTOP_DECK_Y = 33.89

SHIP_CENTER = (-293.0, -510.0)
SHIP_FREEBOARD = 4.63
SHIP_YAW_RAD = -0.27  # ~15.5 deg oblique broadside to tsunami wave

# 30 Coastal Waterfront Skyline Towers: (x, z, height_m)
COASTAL_TOWERS = [
    (-232, -882, 92), (-216, -862, 68), (-196, -892, 134),
    (-174, -874, 156), (-156, -861, 88), (-133, -891, 178),
    (-114, -856, 112), (-206, -808, 124), (-164, -794, 146),
    (-132, -782, 104), (-188, -736, 118), (-142, -714, 132),
    (63, -866, 74), (88, -890, 136), (106, -864, 98),
    (153, -885, 188), (188, -853, 86), (211, -890, 126),
    (240, -868, 162), (268, -888, 118), (296, -866, 84),
    (326, -884, 68), (68, -792, 112), (104, -778, 154),
    (158, -796, 128), (184, -772, 168), (226, -786, 136),
    (96, -708, 142), (164, -694, 164), (198, -712, 122),
]

# Foreground & Midground HK/SG Skyscrapers: (x, z, wx, wz, floors, archetype_idx, yaw_rad)
CBD_SKYSCRAPERS = [
    (-32, -88, 18, 20, 7, 3, -0.05),
    (54, -46, 19, 21, 8, 3, 0.05),
    (54, -14, 18, 20, 22, 0, 0.05),
    (55, 16, 17, 18, 9, 3, -0.04),
    (56, 48, 18, 20, 26, 2, 0.07),
    (56, -92, 18, 22, 34, 1, 0.04),
    (55, -138, 19, 20, 24, 2, -0.08),
    (57, -186, 20, 22, 38, 0, 0.05),
    (56, -238, 18, 20, 30, 1, -0.05),
    (58, -296, 20, 22, 42, 2, 0.06),
    (56, 86, 17, 19, 20, 1, -0.05),
    (57, 126, 18, 20, 24, 0, 0.04),
    (98, -8, 19, 20, 32, 2, -0.06),
    (99, 28, 18, 19, 24, 0, 0.05),
    (97, -48, 20, 22, 40, 1, 0.08),
    (100, -96, 19, 21, 36, 0, -0.05),
    (98, -148, 20, 22, 46, 2, 0.06),
    (101, -206, 19, 20, 34, 1, -0.07),
    (99, -268, 21, 22, 48, 0, 0.04),
    (100, -326, 18, 20, 38, 2, -0.05),
    (184, -36, 22, 24, 44, 0, 0.09),
    (188, -104, 20, 22, 52, 2, -0.07),
    (182, -176, 22, 22, 40, 1, 0.06),
    (190, -248, 22, 24, 56, 0, -0.08),
    (186, -314, 20, 22, 44, 2, 0.05),
    (228, -72, 24, 24, 48, 1, -0.10),
    (232, -162, 22, 24, 54, 0, 0.08),
    (226, -264, 24, 22, 46, 2, -0.06),
    (-76, -18, 19, 20, 26, 1, -0.06),
    (-78, 24, 18, 20, 22, 0, 0.05),
    (-76, -62, 20, 22, 36, 2, 0.07),
    (-79, -112, 19, 21, 42, 0, -0.05),
    (-75, -164, 20, 22, 32, 1, 0.08),
    (-78, -218, 21, 22, 48, 2, -0.06),
    (-76, -276, 19, 21, 38, 0, 0.04),
    (-79, -328, 20, 22, 44, 1, -0.07),
    (-136, -34, 21, 22, 40, 2, 0.08),
    (-140, -96, 22, 24, 52, 0, -0.09),
    (-135, -168, 20, 22, 44, 1, 0.06),
    (-142, -242, 22, 24, 56, 2, -0.05),
    (-138, -312, 21, 22, 46, 0, 0.07),
    (-186, -124, 22, 24, 48, 1, -0.11),
    (-190, -220, 24, 24, 54, 0, 0.09),
]

# Dense Kowloon Tenements closely surrounding Rooftop (127, 105)
KOWLOON_TENEMENTS = [
    # Immediate north rooftop sea (5-8 floors so player looks OVER them toward sea)
    (126.5, 85.0, 14.5, 12.2, 7, 2, 0.02),
    (128.0, 68.5, 15.2, 13.0, 6, 1, -0.03),
    (124.5, 51.0, 14.8, 12.6, 7, 2, 0.04),
    (129.0, 34.0, 15.4, 13.2, 5, 2, -0.02),
    (125.0, 16.5, 14.2, 12.8, 7, 1, 0.03),
    (127.5, -2.0, 15.0, 13.5, 6, 2, -0.04),
    (126.0, -21.0, 15.6, 14.0, 8, 0, 0.02),
    # Tight east flank right beside the rooftop (rises to frame the view)
    (144.5, 109.0, 11.4, 15.0, 13, 0, -0.02),
    (145.0, 91.0, 11.2, 13.4, 11, 1, 0.03),
    (144.0, 74.0, 11.8, 13.8, 9, 0, -0.03),
    (145.5, 56.5, 11.4, 14.2, 10, 1, 0.02),
    (144.5, 39.0, 11.6, 13.5, 9, 0, -0.04),
    (145.0, 21.0, 11.5, 14.0, 11, 1, 0.03),
    # Tight west flank
    (107.0, 106.0, 11.5, 14.0, 12, 0, 0.03),
    (107.5, 88.0, 11.4, 13.5, 11, 1, -0.02),
    (106.8, 70.0, 11.2, 13.8, 10, 0, 0.02),
    (107.2, 53.0, 11.4, 13.2, 9, 1, -0.03),
    (107.0, 36.0, 11.2, 13.4, 9, 0, 0.04),
    (106.5, 125.0, 11.5, 14.2, 12, 1, -0.02),
    (107.5, 144.0, 11.6, 13.8, 10, 0, 0.03),
    (92.5, 102.0, 10.2, 14.5, 10, 1, -0.03),
    (93.0, 83.0, 10.4, 13.8, 11, 0, 0.02),
    (92.5, 64.0, 10.2, 14.2, 12, 1, -0.02),
    (93.0, 122.0, 10.5, 14.0, 13, 0, 0.03),
    # Rear/south dense tenements immediately behind rooftop
    (127.0, 126.0, 16.0, 13.5, 13, 1, -0.02),
    (144.5, 127.0, 12.0, 14.0, 14, 0, 0.02),
    (126.5, 145.0, 15.8, 13.8, 12, 1, 0.03),
]


def river_section(z: float):
    u = max(0.0, min(1.0, (z - RIVER_PROFILE[1]) / RIVER_PROFILE[2]))
    cx = RIVER_PROFILE[0] - RIVER_PROFILE[3] * math.sin(2 * math.pi * u)
    hw = 25.0 + 10.0 * (math.sin(2 * math.pi * u) ** 2)
    return cx, hw


class ManifestCatalog:
    """Loads exact asset paths from ue5-assets' import_assets_report.json."""

    def __init__(self):
        with open(REPORT_PATH, "r", encoding="utf-8") as f:
            self.report = json.load(f)

        self.arch = {}
        for item in self.report.get("architecture_meshes", []):
            p = item["path"]
            name = p.split(".")[-1]
            self.arch[name] = p

        self.vehicles = {}
        for item in self.report.get("vehicle_meshes", []):
            p = item["path"]
            name = p.split(".")[-1]
            self.vehicles[name] = p

        self.cc0 = defaultdict(list)
        for item in self.report.get("cc0_meshes", []):
            self.cc0[item["id"]].append(item["path"])

        self._cache = {}
        unreal.log(
            f"[build_world] Manifest loaded: {len(self.arch)} arch, "
            f"{len(self.vehicles)} vehicles, {len(self.cc0)} CC0 models"
        )

    def load(self, path: str):
        if not path:
            return None
        if path not in self._cache:
            self._cache[path] = unreal.EditorAssetLibrary.load_asset(path)
        return self._cache[path]

    def arch_mesh(self, name: str):
        return self.load(self.arch.get(name, ""))

    def vehicle_mesh(self, name: str):
        return self.load(self.vehicles.get(name, ""))

    def cc0_meshes(self, model_id: str):
        return [m for m in (self.load(p) for p in self.cc0.get(model_id, [])) if m is not None]

    def mat(self, path: str):
        return self.load(path)


def get_cube_mesh():
    return unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube.Cube")


def get_plane_mesh():
    return unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Plane.Plane")


def get_sphere_mesh():
    return unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Sphere.Sphere")


def set_actor_collision(actor: unreal.Actor, enabled: bool):
    if actor is None or not hasattr(actor, "static_mesh_component"):
        return
    smc = actor.static_mesh_component
    if smc is None:
        return
    if enabled:
        smc.set_collision_enabled(unreal.CollisionEnabled.QUERY_AND_PHYSICS)
        smc.set_collision_profile_name("BlockAll")
    else:
        smc.set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)
        smc.set_collision_profile_name("NoCollision")


def spawn_mesh_actor(
    label: str,
    mesh: unreal.StaticMesh,
    location: unreal.Vector,
    rotation: unreal.Rotator = None,
    scale: unreal.Vector = None,
    material: unreal.MaterialInterface = None,
    folder: str = "",
    cast_shadow: bool = True,
    movable: bool = False,
    collision: bool = True,
):
    if mesh is None:
        return None
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    rot = rotation or unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    actor = actor_sub.spawn_actor_from_class(unreal.StaticMeshActor, location, rot)
    actor.set_actor_label(label)
    if folder:
        actor.set_folder_path(folder)
    smc = actor.static_mesh_component
    if movable:
        smc.set_mobility(unreal.ComponentMobility.MOVABLE)
    smc.set_static_mesh(mesh)
    if scale is not None:
        actor.set_actor_scale3d(scale)
    if material is not None:
        smc.set_material(0, material)
    smc.set_editor_property("cast_shadow", cast_shadow)
    set_actor_collision(actor, collision)
    return actor


def measure_meshes_bbox(meshes: list):
    """Returns combined (min_vec, max_vec, size_vec) in UE cm for a list of StaticMeshes."""
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    valid = False
    for m in meshes:
        if m is None:
            continue
        bb = m.get_bounding_box()
        min_x = min(min_x, bb.min.x)
        min_y = min(min_y, bb.min.y)
        min_z = min(min_z, bb.min.z)
        max_x = max(max_x, bb.max.x)
        max_y = max(max_y, bb.max.y)
        max_z = max(max_z, bb.max.z)
        valid = True
    if not valid:
        return None
    bmin = unreal.Vector(min_x, min_y, min_z)
    bmax = unreal.Vector(max_x, max_y, max_z)
    bsize = unreal.Vector(max_x - min_x, max_y - min_y, max_z - min_z)
    return bmin, bmax, bsize


def spawn_cc0_grounded(
    catalog: ManifestCatalog,
    label: str,
    model_id: str,
    xy_g: tuple,
    surface_y_g: float,
    yaw_deg: float = 0.0,
    target_height_cm: float = None,
    uniform_scale: float = None,
    folder: str = "",
    cast_shadow: bool = True,
    attach_to: unreal.Actor = None,
    max_parts: int = 12,
    collision: bool = False,
    exclude_substrings: tuple = (),
):
    """Measures actual CC0 mesh bounding box, scales to true real-world cm height, and seats bottom flush on surface_y_g.
    Returns (spawned_actors, top_z_ue_cm).
    """
    all_meshes = catalog.cc0_meshes(model_id)
    if exclude_substrings:
        meshes = [m for m in all_meshes if not any(ex.lower() in m.get_name().lower() for ex in exclude_substrings)]
        if not meshes:
            meshes = all_meshes
    else:
        meshes = all_meshes
    meshes = meshes[:max_parts]
    if not meshes:
        unreal.log_warning(f"[build_world] Missing CC0 model: {model_id}")
        return [], surface_y_g * M_TO_CM

    bb_info = measure_meshes_bbox(meshes)
    if bb_info is None:
        return [], surface_y_g * M_TO_CM
    bmin, bmax, bsize = bb_info
    raw_h = max(1.0, bsize.z)
    if target_height_cm is not None and target_height_cm > 0.0:
        sc = target_height_cm / raw_h
    elif uniform_scale is not None:
        sc = uniform_scale
    else:
        sc = 1.0

    surface_z_cm = surface_y_g * M_TO_CM
    # Seat mesh bottom (bmin.z * sc) flush onto surface_z_cm!
    spawn_z_cm = surface_z_cm - (bmin.z * sc)
    top_z_cm = surface_z_cm + (bsize.z * sc)
    loc = unreal.Vector(xy_g[0] * M_TO_CM, xy_g[1] * M_TO_CM, spawn_z_cm)
    rot = unreal.Rotator(roll=0.0, pitch=0.0, yaw=yaw_deg)
    scl = unreal.Vector(sc, sc, sc)

    unreal.log(
        f"[build_world] Grounded {label} ({model_id}): raw_size=({bsize.x:.1f},{bsize.y:.1f},{bsize.z:.1f})cm "
        f"minZ={bmin.z:.1f} -> scale={sc:.3f}, placed_h={bsize.z * sc:.1f}cm, topZ={top_z_cm:.1f}cm"
    )

    spawned = []
    for idx, mesh in enumerate(meshes):
        part_label = label if len(meshes) == 1 else f"{label}_p{idx:02d}"
        a = spawn_mesh_actor(
            part_label, mesh, loc, rot, scl, None, folder, cast_shadow,
            movable=(attach_to is not None),
            collision=collision,
        )
        if a:
            if attach_to is not None:
                a.attach_to_actor(
                    attach_to,
                    "",
                    unreal.AttachmentRule.KEEP_WORLD,
                    unreal.AttachmentRule.KEEP_WORLD,
                    unreal.AttachmentRule.KEEP_WORLD,
                    False,
                )
            spawned.append(a)
    return spawned, top_z_cm


def spawn_cc0_model(
    catalog: ManifestCatalog,
    label: str,
    model_id: str,
    location: unreal.Vector,
    rotation: unreal.Rotator = None,
    scale: unreal.Vector = None,
    folder: str = "",
    cast_shadow: bool = True,
    attach_to: unreal.Actor = None,
    max_parts: int = 12,
    collision: bool = False,
):
    """Spawns all StaticMesh sub-parts of an imported CC0 glTF model at the exact same transform."""
    meshes = catalog.cc0_meshes(model_id)
    if not meshes:
        unreal.log_warning(f"[build_world] Missing CC0 model: {model_id}")
        return []
    spawned = []
    for idx, mesh in enumerate(meshes[:max_parts]):
        part_label = label if len(meshes) == 1 else f"{label}_p{idx:02d}"
        a = spawn_mesh_actor(
            part_label, mesh, location, rotation, scale, None, folder, cast_shadow,
            movable=(attach_to is not None),
            collision=collision,
        )
        if a:
            if attach_to is not None:
                a.attach_to_actor(
                    attach_to,
                    "",
                    unreal.AttachmentRule.KEEP_WORLD,
                    unreal.AttachmentRule.KEEP_WORLD,
                    unreal.AttachmentRule.KEEP_WORLD,
                    False,
                )
            spawned.append(a)
    return spawned


def spawn_box(
    label: str,
    center_g: tuple,
    size_g: tuple,
    material: unreal.MaterialInterface = None,
    yaw_rad: float = 0.0,
    folder: str = "World/Geometry",
    cast_shadow: bool = True,
    collision: bool = True,
):
    loc = g2u_loc(*center_g)
    scl = g2u_scale(size_g[0], size_g[1], size_g[2])
    rot = unreal.Rotator(roll=0.0, pitch=0.0, yaw=g2u_yaw_deg(yaw_rad))
    return spawn_mesh_actor(label, get_cube_mesh(), loc, rot, scl, material, folder, cast_shadow, collision=collision)


def spawn_collider_box(
    label: str,
    location_ue: unreal.Vector,
    size_m: tuple,
    rotation: unreal.Rotator = None,
    folder: str = "World/Colliders",
    attach_to: unreal.Actor = None,
):
    """Spawns an invisible, non-shadow-casting BlockAll box collider (size_m in UE X, Y, Z meters)."""
    scl = unreal.Vector(size_m[0], size_m[1], size_m[2])
    actor = spawn_mesh_actor(
        label,
        get_cube_mesh(),
        location_ue,
        rotation,
        scl,
        None,
        folder,
        cast_shadow=False,
        movable=(attach_to is not None),
        collision=True,
    )
    if actor:
        actor.set_actor_hidden_in_game(True)
        actor.static_mesh_component.set_visibility(False)
        if attach_to is not None:
            actor.attach_to_actor(
                attach_to,
                "",
                unreal.AttachmentRule.KEEP_WORLD,
                unreal.AttachmentRule.KEEP_WORLD,
                unreal.AttachmentRule.KEEP_WORLD,
                False,
            )
    return actor


def spawn_native_actor(class_path: str, label: str, location: unreal.Vector, rotation: unreal.Rotator = None, folder: str = "Core"):
    cls = unreal.load_class(None, class_path)
    if cls is None:
        unreal.log_warning(f"[build_world] Native C++ class not found: {class_path}")
        return None
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    rot = rotation or unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    actor = actor_sub.spawn_actor_from_class(cls, location, rot)
    if actor:
        actor.set_actor_label(label)
        actor.set_folder_path(folder)
    return actor


def build_core_and_ship(catalog: ManifestCatalog):
    """Spawn Ocean, Weather, Traffic (with Nanite vehicles), TallShip (with all 7 ship_pinnace parts), PPV, PlayerStart."""
    ocean = spawn_native_actor("/Script/TheWaves.TheWavesOceanActor", "TheWavesOcean", unreal.Vector(0, 0, 0), folder="Core")
    weather = spawn_native_actor("/Script/TheWaves.TheWavesWeatherActor", "TheWavesWeather", unreal.Vector(0, 0, 0), folder="Core")

    # Traffic manager + assign Nanite vehicle meshes to SedanISM, SuvISM, VanISM
    traffic = spawn_native_actor("/Script/TheWaves.TheWavesTrafficManager", "TheWavesTraffic", unreal.Vector(0, 0, 0), folder="Core")
    if traffic:
        sedan_m = catalog.vehicle_mesh("SM_Vehicle_Sedan")
        suv_m = catalog.vehicle_mesh("SM_Vehicle_SUV")
        van_m = catalog.vehicle_mesh("SM_Vehicle_DeliveryVan")
        if sedan_m:
            traffic.get_editor_property("sedan_ism").set_static_mesh(sedan_m)
        if suv_m:
            traffic.get_editor_property("suv_ism").set_static_mesh(suv_m)
        if van_m:
            traffic.get_editor_property("van_ism").set_static_mesh(van_m)
        traffic.ensure_vehicle_materials()
        traffic.rebuild_traffic()

    build_vessel(catalog)

    # PlayerStart at Apartment spawn
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    ps = actor_sub.spawn_actor_from_class(unreal.PlayerStart, g2u_loc(*APARTMENT_SPAWN), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
    ps.set_actor_label("PlayerStart_Apartment")
    ps.set_folder_path("Core")

    # Cinematic PostProcessVolume (Lumen GI, Lumen Reflections, ACES Filmic, Dusk Exposure)
    ppv = actor_sub.spawn_actor_from_class(unreal.PostProcessVolume, unreal.Vector(0, 0, 0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
    ppv.set_actor_label("PPV_TheWaves_Cinematic")
    ppv.set_folder_path("Core")
    ppv.set_editor_property("unbound", True)
    settings = ppv.get_editor_property("settings")
    settings.set_editor_property("override_auto_exposure_method", True)
    settings.set_editor_property("auto_exposure_method", unreal.AutoExposureMethod.AEM_HISTOGRAM)
    settings.set_editor_property("override_auto_exposure_bias", True)
    settings.set_editor_property("auto_exposure_bias", -0.25)
    settings.set_editor_property("override_bloom_intensity", True)
    settings.set_editor_property("bloom_intensity", 0.35)
    settings.set_editor_property("override_vignette_intensity", True)
    settings.set_editor_property("vignette_intensity", 0.25)
    ppv.set_editor_property("settings", settings)

    # Force initial ocean & weather update in editor so viewport is immediately lit & watery
    if weather and hasattr(weather, "force_update_weather"):
        weather.force_update_weather()
    if ocean and hasattr(ocean, "force_update_ocean"):
        ocean.force_update_ocean()


def build_vessel(catalog):
    # Moor the bow toward the incoming surge.
    # Place ShipRoot at exact runtime freeboard Z=463 cm so WalkableDeckCollider top is at Local Z=0 (World Z=463 cm)
    ship_loc = g2u_loc(SHIP_CENTER[0], SHIP_FREEBOARD, SHIP_CENTER[1])
    ship_rot = unreal.Rotator(roll=0.0, pitch=0.0, yaw=math.degrees(SHIP_YAW_RAD))
    ship_actor = spawn_native_actor("/Script/TheWaves.TheWavesTallShipActor", "TheWavesTallShip", ship_loc, ship_rot, folder="Hero/Ship")

    # Attach all 7 ship_pinnace parts to ATheWavesTallShipActor with open waist weather deck flush at Local Z=0!
    pinnace_parts = catalog.cc0_meshes("ship_pinnace")
    if pinnace_parts and ship_actor:
        ship_xf = ship_actor.get_actor_transform()
        ship_scale_val = 1.35  # 44.8m length, 12.2m beam, waist-high ~105 cm gunwales
        pinnace_scale = unreal.Vector(ship_scale_val, ship_scale_val, ship_scale_val)
        extra_yaw = 0.0

        # Log exact bounding box of ALL 7 ship_pinnace parts for full verification
        for pm in pinnace_parts:
            pbb = pm.get_bounding_box()
            unreal.log(
                f"[build_world] ship_pinnace part {pm.get_name()}: "
                f"min=({pbb.min.x:.1f},{pbb.min.y:.1f},{pbb.min.z:.1f}) "
                f"max=({pbb.max.x:.1f},{pbb.max.y:.1f},{pbb.max.z:.1f}) cm"
            )

        hull_mesh = catalog.load("/Game/Assets/CC0/maritime/ship_pinnace/ship_pinnace_2k/StaticMeshes/ship_pinnace_hull.ship_pinnace_hull")
        if hull_mesh:
            bb = hull_mesh.get_bounding_box()
            bx = bb.max.x - bb.min.x
            by = bb.max.y - bb.min.y
            # Align hull long axis with WalkableDeckCollider Local Y axis (36m length x 11m beam)
            if bx > by:
                extra_yaw = 90.0
            unreal.log(
                f"[build_world] ship_pinnace_hull bbox X={bx:.1f} Y={by:.1f} Z={bb.max.z - bb.min.z:.1f} cm "
                f"-> scale={ship_scale_val:.2f}, extra_yaw={extra_yaw:.1f}"
            )

        # The shared glTF origin is at the keel datum. The stern is -Y in the
        # file, while bow and the approaching wave are at local -Y in gameplay.
        # Retain each authored material, including masked two-sided canvas.
        deck_offset_cm = -485.0 * ship_scale_val
        parts = spawn_cc0_model(
            catalog, "Hero_Ship_Pinnace", "ship_pinnace",
            ship_xf.transform_location(unreal.Vector(0, 0, deck_offset_cm)),
            unreal.Rotator(roll=0, pitch=0, yaw=ship_rot.yaw+180+extra_yaw),
            pinnace_scale, folder="Hero/Ship", attach_to=ship_actor, collision=False)
        if len(parts) != 7:
            raise RuntimeError("Incomplete pinnace import")
        for part in parts:
            smc = part.static_mesh_component
            name = smc.static_mesh.get_name()
            material = catalog.load("/Game/Maritime/M_" + name) or smc.static_mesh.get_material(0)
            if not material:
                raise RuntimeError("Missing authored material " + name)
            smc.set_material(0, material)
            set_actor_collision(part, False)

        # Bridge the original open cargo hold with planks within the hull.
        oak = catalog.mat("/Game/Materials/MI_OakShipPlanks")
        for i in range(-19,20):
            plank = spawn_mesh_actor(
                f"DeckPlank_{i}", get_cube_mesh(),
                ship_xf.transform_location(unreal.Vector(i*21, -180, -5.5)),
                ship_rot, unreal.Vector(.209, 24.8, .12), oak,
                folder="Hero/Ship", movable=True, collision=False)
            plank.attach_to_actor(ship_actor, "", unreal.AttachmentRule.KEEP_WORLD,
                                  unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, False)

        # Clean invisible gunwale & bow/stern perimeter railing colliders (220 cm tall) so player can walk bow-to-stern safely
        gunwale_specs = [
            ("Ship_Mainmast", unreal.Vector(0, 232, 125), (.72, .72, 2.5)),
            ("Ship_Foremast", unreal.Vector(0, -1200, 125), (.68, .68, 2.5)),
            ("Ship_Collider_Port", unreal.Vector(-420.0, 0.0, 110.0), (0.5, 34.0, 2.2)),
            ("Ship_Collider_Stbd", unreal.Vector(420.0, 0.0, 110.0), (0.5, 34.0, 2.2)),
            ("Ship_Collider_Bow", unreal.Vector(0.0, -1430.0, 110.0), (9.0, 0.5, 2.2)),
            ("Ship_Collider_Stern", unreal.Vector(0.0, 1020.0, 110.0), (9.0, 0.5, 2.2)),
        ]
        for glabel, glocal, gsize in gunwale_specs:
            spawn_collider_box(
                glabel,
                ship_xf.transform_location(glocal),
                gsize,
                ship_rot,
                folder="Hero/Ship/Colliders",
                attach_to=ship_actor,
            )

        # Deck wash plane using /Game/Water/M_TheWaves_ShipDeckWash flush just above weather deck (Local Z=+3 cm)
        mat_deck_wash = catalog.mat("/Game/Water/M_TheWaves_ShipDeckWash")
        if mat_deck_wash:
            dw = spawn_mesh_actor(
                "Ship_DeckWash_Plane",
                get_plane_mesh(),
                ship_xf.transform_location(unreal.Vector(0.0, -180.0, 3.0)),
                ship_rot,
                unreal.Vector(7.9, 23.5, 1.0),
                mat_deck_wash,
                folder="Hero/Ship",
                cast_shadow=False,
                movable=True,
                collision=False,
            )
            if dw:
                dw.attach_to_actor(ship_actor, "", unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, False)

        # Grounded perimeter CC0 Deck Props resting directly on oak deck (Z=0, clear of bow-to-stern walkway!)
        deck_props = [
            ("Ship_Barrels_01", "wooden_barrels_01", (-310.0, 380.0, 0.0), 25.0, 0.95),
            ("Ship_Crate_01", "wooden_crate_02", (300.0, 460.0, 0.0), -15.0, 0.95),
            ("Ship_Bucket_01", "wooden_bucket_01", (-342.0, -270.0, 0.0), 40.0, 1.0),
        ]
        # A matching pair of quarterdeck guns. The CC0 import is a rig split
        # into skeletal parts with a common rest-pose origin, not static props.
        sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        for side in (-1, 1):
            loc = ship_xf.transform_location(unreal.Vector(side*345, 705, 8))
            rot = unreal.Rotator(roll=0, pitch=0, yaw=ship_rot.yaw-side*90)
            for part in ("frame","barrel","pusherblock","wheel_01","wheel_02","wheel_03","wheel_04"):
                mesh = catalog.load("/Game/Assets/CC0/maritime/cannon_01/cannon_01_2k/SkeletalMeshes/cannon_01_"+part)
                gun = sub.spawn_actor_from_class(unreal.SkeletalMeshActor, loc, rot)
                gun.set_actor_label(f"QuarterdeckGun_{side}_{part}")
                gun.set_folder_path("Hero/Ship/Guns")
                gun.skeletal_mesh_component.set_skeletal_mesh(mesh)
                gun.skeletal_mesh_component.set_mobility(unreal.ComponentMobility.MOVABLE)
                gun.set_actor_enable_collision(False)
                gun.attach_to_actor(ship_actor, "", unreal.AttachmentRule.KEEP_WORLD,
                                    unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, False)
            spawn_collider_box(f"GunCarriage_{side}", loc+unreal.Vector(0,0,45),
                               (1.5,1.0,1.0), ship_rot, folder="Hero/Ship/Colliders",attach_to=ship_actor)
        for plabel, mid, (lx, ly, lz), pyaw, psc in deck_props:
            spawn_cc0_model(
                catalog,
                plabel,
                mid,
                ship_xf.transform_location(unreal.Vector(lx, ly, lz)),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=ship_rot.yaw + pyaw),
                unreal.Vector(psc, psc, psc),
                folder="Hero/Ship/Props",
                attach_to=ship_actor,
                max_parts=4,
                collision=False,
            )



def build_terrain_and_roads(catalog: ManifestCatalog):
    mat_pavement = catalog.mat("/Game/Materials/MI_ConcretePavement")
    mat_asphalt = catalog.mat("/Game/Materials/MI_WetAsphalt")
    mat_road_dmg = catalog.mat("/Game/Materials/MI_WetRoadDamaged")
    mat_seawall = catalog.mat("/Game/Materials/MI_WeatheredConcrete")

    # Mainland east of river (x=-230..+420, z=-910..+510)
    spawn_box("Mainland_East", (95.0, GROUND_Y - 2.0, -200.0), (650.0, 4.0, 1420.0), mat_pavement, folder="World/Terrain")
    # Mainland south of river head (x=-460..-230, z=-381..+510)
    spawn_box("Mainland_SouthWest", (-345.0, GROUND_Y - 2.0, 64.5), (230.0, 4.0, 891.0), mat_pavement, folder="World/Terrain")
    # Coastal seawall lip along z=-910
    spawn_box("Coastal_Seawall", (95.0, GROUND_Y + 0.35, COAST_Z + 1.5), (650.0, 1.4, 3.0), mat_seawall, folder="World/Terrain")

    # HarbourLandscape.cpp generates continuous banks and waterfront paths.
    for i in range(64):
        z0 = COAST_Z + i * (RIVER_INLAND_Z - COAST_Z) / 64.0
        z1 = COAST_Z + (i + 1) * (RIVER_INLAND_Z - COAST_Z) / 64.0
        zm = 0.5 * (z0 + z1)
        cx, hw = river_section(zm)
        if i % 3 == 1:
            for side in (-1, 1):
                x = cx + side * (hw + 9)
                spawn_cc0_grounded(catalog, f"BankTree_{side}_{i}", "island_tree_02",
                                   (x, zm), GROUND_Y, yaw_deg=i * 37, target_height_cm=940,
                                   folder="World/River", collision=False)
                if i not in (10,28,49,55): continue
                spawn_box(f"Landing_{side}_{i}", (cx + side*(hw-2), 1.42, zm),
                          (7, 0.34, 3), catalog.mat("/Game/Materials/MI_BrownWoodPlanks"), folder="World/River")
                for offset in (-1, 1):
                    spawn_box(f"Bollard_{side}_{i}_{offset}", (cx+side*(hw-5), 0.5, zm+offset),
                              (0.32, 4, 0.32), mat_seawall, folder="World/River")

    # Main 6-lane wet coastal highway (x=18, z=-351..+452)
    hw_len = HIGHWAY_END - HIGHWAY_START
    hw_mid_z = 0.5 * (HIGHWAY_START + HIGHWAY_END)
    spawn_box("Coastal_Highway_Deck", (HIGHWAY_X, ROAD_HEIGHT - 0.4, hw_mid_z), (HIGHWAY_WIDTH, 0.8, hw_len), mat_asphalt, folder="World/Roads")
    spawn_box("Highway_Median", (HIGHWAY_X, ROAD_HEIGHT + 0.42, hw_mid_z), (0.8, 0.85, hw_len), mat_seawall, folder="World/Roads")
    for side in (-1.0, 1.0):
        spawn_box(
            f"Highway_Barrier_{'W' if side < 0 else 'E'}",
            (HIGHWAY_X + side * (HIGHWAY_WIDTH * 0.5 - 0.35), ROAD_HEIGHT + 0.48, hw_mid_z),
            (0.6, 0.96, hw_len),
            mat_seawall,
            folder="World/Roads",
        )

    # Readable scale cues and lane separation along the elevated road.
    markings = catalog.mat("/Game/Materials/MI_CeilingPlaster")
    for line_x in (HIGHWAY_X - 5.65, HIGHWAY_X + 5.65):
        for z in range(-338, 443, 16):
            spawn_box(f"Highway_Dash_{line_x}_{z}", (line_x, ROAD_HEIGHT + 0.013, z),
                      (0.14, 0.022, 3.4), markings, folder="World/Roads", cast_shadow=False, collision=False)

    # Secondary N-S & E-W arterial roads
    for ax in (-113.0, -54.0, 79.0, 159.0):
        spawn_box(f"Arterial_NS_{int(ax)}", (ax, STREET_Y - 0.1, -180.0), (14.0, 0.25, 1300.0), mat_road_dmg, folder="World/Roads")
    for az in (-842.0, -515.0, -370.0, 470.0):
        spawn_box(f"Arterial_EW_{int(az)}", (70.0 if az==-515 else 40.0, STREET_Y - 0.1, az), (560.0 if az==-515 else 620.0, 0.25, 15.0), mat_road_dmg, folder="World/Roads")

    # Cable-stayed river bridges at z=-515 and z=-438
    bridge_mesh = catalog.arch_mesh("SM_Bridge_CableStayed")
    for idx, bz in enumerate(BRIDGE_ZS):
        cx, hw = river_section(bz)
        if bridge_mesh:
            spawn_mesh_actor(
                f"RiverBridge_{idx}",
                bridge_mesh,
                g2u_loc(cx, GROUND_Y + 0.6, bz),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
                unreal.Vector(1.0, 1.0, 1.0),
                folder="World/River",
            )


def _scale_to_target(mesh: unreal.StaticMesh, target_wx_m: float, target_wy_m: float, target_h_m: float) -> unreal.Vector:
    bb = mesh.get_bounding_box()
    bx = max(100.0, bb.max.x - bb.min.x)
    by = max(100.0, bb.max.y - bb.min.y)
    bz = max(100.0, bb.max.z - bb.min.z)
    return unreal.Vector(
        (target_wx_m * M_TO_CM) / bx,
        (target_wy_m * M_TO_CM) / by,
        (target_h_m * M_TO_CM) / bz,
    )


def _apply_tower_facade_variety(actor: unreal.Actor, idx: int, facade_mats: list, glass_mats: list):
    """Diversifies skyscraper facades (reflective blue-steel, silver office, teal glass, warm concrete) for GTA-5-style skyline."""
    if actor is None or not hasattr(actor, "static_mesh_component"):
        return
    smc = actor.static_mesh_component
    mesh = smc.static_mesh if smc else None
    if not mesh:
        return
    fmat = facade_mats[idx % len(facade_mats)] if facade_mats else None
    gmat = glass_mats[idx % len(glass_mats)] if glass_mats else None
    static_mats = mesh.get_editor_property("static_materials")
    for sidx, smat in enumerate(static_mats):
        sname = str(smat.material_slot_name).lower()
        if ("glasswindow" in sname or "glassbalcony" in sname) and gmat is not None:
            smc.set_material(sidx, gmat)
        elif ("facadecladding" in sname or "concrete" in sname) and "weathered" not in sname and "helipad" not in sname and fmat is not None:
            smc.set_material(sidx, fmat)


def build_city_skyline_and_kowloon(catalog: ManifestCatalog):
    skyscrapers = [
        catalog.arch_mesh("SM_Skyscraper_HK_Stepped"),
        catalog.arch_mesh("SM_Skyscraper_SG_Cantilever"),
        catalog.arch_mesh("SM_Skyscraper_Coastal_TwinBlade"),
        catalog.arch_mesh("SM_Skyscraper_MidRise_Modern"),
    ]
    skyscrapers = [m for m in skyscrapers if m is not None]

    tenements = [
        catalog.arch_mesh("SM_Kowloon_Tenement_Corner"),
        catalog.arch_mesh("SM_Kowloon_Tenement_MidBlock"),
        catalog.arch_mesh("SM_Kowloon_Shophouse_Low"),
    ]
    tenements = [m for m in tenements if m is not None]

    # Diverse GTA-5-style coastal Asian skyscraper facade & curtain-wall palettes
    facade_mats = [
        catalog.mat("/Game/Materials/MI_Facade_BlueSteel"),
        catalog.mat("/Game/Materials/MI_Facade_SilverOffice"),
        catalog.mat("/Game/Materials/MI_Facade_WarmConcrete"),
        catalog.mat("/Game/Materials/MI_Facade_TealGlass"),
    ]
    facade_mats = [m for m in facade_mats if m is not None]
    glass_mats = [
        catalog.mat("/Game/Materials/MI_Facade_BlueSteel"),
        catalog.mat("/Game/Materials/MI_CurtainWallGlass"),
        catalog.mat("/Game/Materials/MI_Facade_TealGlass"),
        catalog.mat("/Game/Materials/MI_Facade_SilverOffice"),
    ]
    glass_mats = [m for m in glass_mats if m is not None]
    neon_mats = [
        catalog.mat("/Game/Materials/MI_Neon_Cyan"),
        catalog.mat("/Game/Materials/MI_Neon_Magenta"),
        catalog.mat("/Game/Materials/MI_Neon_Amber"),
        catalog.mat("/Game/Materials/MI_Neon_White"),
    ]
    neon_mats = [m for m in neon_mats if m is not None]
    mat_dark_metal = catalog.mat("/Game/Materials/MI_DarkMetalMullion")

    # 1. Distant coastal skyline towers (30) + rooftop crown neon business signs
    for i, (tx, tz, th) in enumerate(COASTAL_TOWERS):
        tx, tz = -201+41*(i%15), -890+39*(i//15)
        th *= 1.44
        mesh = skyscrapers[i % len(skyscrapers)]
        scl = _scale_to_target(mesh, 26.0, 26.0, float(th))
        a = spawn_mesh_actor(
            f"CoastalTower_{i:02d}",
            mesh,
            g2u_loc(tx, GROUND_Y, tz),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=(i * 27.0) % 360.0),
            scl,
            folder="City/CoastalSkyline",
        )
        _apply_tower_facade_variety(a, i, facade_mats, glass_mats)

    # 2. Coastal commercial district. Match UrbanObstacles and tsunami flow.
    for i, (bx, bz, wx, wz, floors, arch_idx, yaw_rad) in enumerate(CBD_SKYSCRAPERS):
        bx = -195 + 54 * (i % 11)
        bz = -806 + 46 * (i // 11)
        height_m = 62 + (i * 47) % 122
        mesh = skyscrapers[arch_idx % len(skyscrapers)]
        scl = _scale_to_target(mesh, float(wx), float(wz), height_m)
        a = spawn_mesh_actor(
            f"CBD_Skyscraper_{i:02d}",
            mesh,
            g2u_loc(bx, GROUND_Y, bz),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=g2u_yaw_deg(yaw_rad)),
            scl,
            folder="City/CBD",
        )
        _apply_tower_facade_variety(a, i + arch_idx, facade_mats, glass_mats)

    # 3. Dense Kowloon Tenements closely surrounding Rooftop (27) + signature Hong Kong vertical neon street signs
    for i, (tx, tz, wx, wz, floors, arch_idx, yaw_rad) in enumerate(KOWLOON_TENEMENTS):
        tx = -190 + 62 * (i % 9)
        tz = -322 + 85 * (i // 9)
        height_m = 9 + (i * 7) % 15
        mesh = tenements[arch_idx % len(tenements)]
        scl = _scale_to_target(mesh, float(wx), float(wz), height_m)
        spawn_mesh_actor(
            f"KowloonTenement_{i:02d}",
            mesh,
            g2u_loc(tx, GROUND_Y, tz),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=g2u_yaw_deg(yaw_rad)),
            scl,
            folder="City/Kowloon",
        )
        if neon_mats and (i % 7 == 0):
            nmat = neon_mats[(i + 1) % len(neon_mats)]
            sign_y = GROUND_Y + min(height_m * 0.72, 26.0)
            # Projecting Hong Kong vertical neon signboard on Kowloon shophouse facade
            spawn_box(
                f"Kowloon_NeonSign_{i:02d}",
                (tx - wx * 0.5 - 1.1, sign_y, tz),
                (2.1, 6.2, 0.35),
                nmat,
                yaw_rad=yaw_rad,
                folder="City/NeonSigns",
                cast_shadow=False,
                collision=False,
            )
            if mat_dark_metal:
                spawn_box(
                    f"Kowloon_NeonBracket_{i:02d}",
                    (tx - wx * 0.5 - 0.5, sign_y + 2.6, tz),
                    (1.2, 0.14, 0.14),
                    mat_dark_metal,
                    yaw_rad=yaw_rad,
                    folder="City/NeonSigns",
                    cast_shadow=False,
                    collision=False,
                )


def build_urban_parks_and_props(catalog: ManifestCatalog):
    tree_ids = ["island_tree_01", "island_tree_02", "island_tree_03", "jacaranda_tree"]
    shrub_ids = ["shrub_01", "shrub_02", "shrub_03", "fern_02"]
    rng = random.Random(4214)

    # Log exact bounding boxes of all vegetation meshes so we verify real 7m-12m tree heights!
    for vid in tree_ids + ["shrub_01"]:
        vmeshes = catalog.cc0_meshes(vid)
        vbb = measure_meshes_bbox(vmeshes)
        if vbb:
            unreal.log(f"[build_world] Vegetation {vid}: raw_size=({vbb[2].x:.1f},{vbb[2].y:.1f},{vbb[2].z:.1f})cm minZ={vbb[0].z:.1f}")

    # Lush 7m-12m coastal avenue & park trees clearly visible from Apartment, Highway & Rooftop!
    tree_spots = [
        # West & East coastal avenue lining the highway (x=18, road edge at x=7 & x=29)
        (4.2, -95), (4.2, -65), (4.2, -35), (4.2, -10), (4.2, 18), (4.2, 48), (4.2, 80), (4.2, 115),
        (32.0, -90), (32.0, -58), (32.0, -26), (32.0, 6), (32.0, 38), (32.0, 72), (32.0, 108),
        # Apartment & CBD foreground green park clusters
        (-16, -24), (-22, -8), (-14, 14), (-26, 28), (-18, -52), (-24, -84),
        (-36, -42), (-36, -110), (-36, -175), (40, -78), (40, -142),
        # Coastal promenade & waterfront boulevard trees
        (-85, -860), (-45, -860), (5, -860), (48, -860), (92, -860), (140, -860),
    ]
    lawn = catalog.mat("/Game/Materials/MI_ParkLawn")
    for x in (-32, 54, 116):
        for z in (-65, -15, 35):
            spawn_box(f"Lawn_{x}_{z}", (x, GROUND_Y + 0.05, z), (34, 0.1, 44), lawn, folder="World/Parks")
            tree_spots.extend((x + rng.uniform(-14,14), z + rng.uniform(-18,18)) for _ in range(6))
    for i, (tx, tz) in enumerate(tree_spots):
        tid = tree_ids[i % len(tree_ids)]
        target_tree_h_cm = rng.uniform(750.0, 1180.0)  # True 7.5m - 11.8m urban trees!
        spawn_cc0_grounded(
            catalog,
            f"UrbanTree_{i:02d}",
            tid,
            (tx, tz),
            GROUND_Y,
            yaw_deg=rng.uniform(0.0, 360.0),
            target_height_cm=target_tree_h_cm,
            folder="City/Vegetation",
            cast_shadow=True,
            max_parts=2,
            collision=False,
        )
        if i % 2 == 0:
            spawn_cc0_grounded(
                catalog,
                f"UrbanShrub_{i:02d}",
                shrub_ids[i % len(shrub_ids)],
                (tx + rng.uniform(-2.4, 2.4), tz + rng.uniform(-2.4, 2.4)),
                GROUND_Y,
                yaw_deg=rng.uniform(0.0, 360.0),
                target_height_cm=rng.uniform(110.0, 170.0),
                folder="City/Vegetation",
                cast_shadow=False,
                max_parts=2,
                collision=False,
            )

    # Streetlights along highway edges
    for i, lz in enumerate(range(-240, 260, 40)):
        for side, sx in (("W", HIGHWAY_X - 11.8), ("E", HIGHWAY_X + 11.8)):
            spawn_cc0_model(
                catalog,
                f"StreetLamp_{side}_{i:02d}",
                "street_lamp_01" if i % 2 == 0 else "street_lamp_02",
                g2u_loc(sx, ROAD_HEIGHT, float(lz)),
                unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0 if side == "W" else 180.0),
                unreal.Vector(1.0, 1.0, 1.0),
                folder="City/StreetFurniture",
                cast_shadow=False,
            )

    # Benches along parks
    for i, (bx, bz) in enumerate([(-10, -25), (-10, 5), (-20, -10), (34, -10), (34, 25)]):
        spawn_cc0_grounded(
            catalog, f"ParkBench_{i:02d}", "painted_wooden_bench",
            (bx, bz), GROUND_Y, yaw_deg=90.0, target_height_cm=117.0,
            folder="City/StreetFurniture", cast_shadow=False,
        )


def build_hero_apartment(catalog: ManifestCatalog):
    """Hero Apartment (~33m floor) — Clean Modern Room matching Godot (ZERO horror vibe, ZERO rust, ZERO random clutter!).
    - Pure clean off-white matte plaster walls (0.88, 0.87, 0.85), pure white ceiling, dark charcoal carpet (0.11, 0.12, 0.14)
    - Clean neutral white interior lighting (0.98, 0.98, 1.0) — bright & welcoming!
    - Master Bed cleanly centered against west/back (-X) wall, TV Cabinet opposite (+X) with flat-screen TV ON TOP
    - NO bookshelf, NO couch, NO stools, NO ceiling fan, NO coffee table!
    - Flat walkable floor collider at Z=3300 cm + perimeter wall colliders so player spawns cleanly and walks freely!
    """
    mat_concrete = catalog.mat("/Game/Materials/MI_WeatheredConcrete")
    mat_carpet = catalog.mat("/Game/Materials/MI_ApartmentCarpet")
    mat_wall = catalog.mat("/Game/Materials/MI_InteriorWallPlaster")
    mat_ceiling = catalog.mat("/Game/Materials/MI_CeilingPlaster")
    mat_oak = catalog.mat("/Game/Materials/MI_ModernOakWood")
    mat_curtain = catalog.mat("/Game/Materials/MI_CurtainLinen")
    mat_bed_linen = catalog.mat("/Game/Materials/MI_BedLinen")
    mat_blanket = catalog.mat("/Game/Materials/MI_BedBlanket")
    mat_metal = catalog.mat("/Game/Materials/MI_DarkMetalMullion")
    mat_tv_screen = catalog.mat("/Game/Materials/MI_TVScreenDark")
    mat_lamp = catalog.mat("/Game/Materials/MI_LampEmissive")
    mat_glass = catalog.mat("/Game/Water/M_TheWaves_ApartmentGlass")
    fy = APARTMENT_FLOOR_Y

    # Host building beneath the apartment
    spawn_box("Apartment_HostTower", (0.0, (GROUND_Y + fy - .04) * 0.5, 0.0), (6.4, fy - GROUND_Y - .04, 6.4), mat_concrete, folder="Hero/Apartment", collision=True)

    # Hero Apartment Shell (visual only — NoCollision so player is never trapped in convex hull!)
    apt_shell = catalog.arch_mesh("SM_Hero_Apartment_Shell")
    if apt_shell:
        shell_actor = spawn_mesh_actor("Hero_Apartment_Shell", apt_shell, g2u_loc(0.0, fy, 0.0), folder="Hero/Apartment", collision=False)
        # Ensure clean off-white plaster walls, pure white ceiling & dark charcoal carpet on shell slots
        if shell_actor and shell_actor.static_mesh_component:
            smc = shell_actor.static_mesh_component
            for sidx, smat in enumerate(apt_shell.get_editor_property("static_materials")):
                sname = str(smat.material_slot_name).lower()
                if "interiorwallplaster" in sname and mat_wall:
                    smc.set_material(sidx, mat_wall)
                elif "ceilingplaster" in sname and mat_ceiling:
                    smc.set_material(sidx, mat_ceiling)
                elif "apartmentcarpet" in sname and mat_carpet:
                    smc.set_material(sidx, mat_carpet)

    # Clean flat walkable dark charcoal carpet floor collider (top surface at exact Z = 3300 cm)
    if apt_shell:
        spawn_collider_box("Apt_CarpetCollider", g2u_loc(0.0, fy - 0.12, 0.0),
                           (6.02, 6.02, 0.24), folder="Hero/Apartment/Colliders")
    else:
        spawn_box("Apt_CarpetFloor", (0.0, fy - 0.12, 0.0), (6.02, 0.24, 6.02), mat_carpet, folder="Hero/Apartment")

    # Explicit perimeter room wall colliders (interior walkable [-2.82..+2.82] m)
    spawn_collider_box("Apt_WallCollider_Back", g2u_loc(-3.09, fy + 1.5, 0.0), (0.20, 6.2, 3.2), folder="Hero/Apartment/Colliders")
    spawn_collider_box("Apt_WallCollider_Front", g2u_loc(3.04, fy + 1.5, 0.0), (0.14, 6.2, 3.2), folder="Hero/Apartment/Colliders")
    spawn_collider_box("Apt_WallCollider_Ocean", g2u_loc(0.0, fy + 1.5, -3.04), (6.2, 0.14, 3.2), folder="Hero/Apartment/Colliders")
    spawn_collider_box("Apt_WallCollider_Highway", g2u_loc(0.0, fy + 1.5, 3.04), (6.2, 0.14, 3.2), folder="Hero/Apartment/Colliders")

    # 3-Bay Wet/Submerged Window Glazing (+X Front, -Z Ocean, +Z Highway) — NoCollision
    plane = get_plane_mesh()
    if mat_glass and plane:
        glass_panes = [
            ("Apt_Glass_Ocean", (0.0, fy + 1.50, -2.98), unreal.Rotator(roll=90.0, pitch=0.0, yaw=0.0), unreal.Vector(5.96, 2.84, 1.0)),
            ("Apt_Glass_Highway", (0.0, fy + 1.50, 2.98), unreal.Rotator(roll=90.0, pitch=0.0, yaw=180.0), unreal.Vector(5.96, 2.84, 1.0)),
            ("Apt_Glass_Front", (2.98, fy + 1.50, 0.0), unreal.Rotator(roll=90.0, pitch=0.0, yaw=90.0), unreal.Vector(5.96, 2.84, 1.0)),
        ]
        for label, pos_g, rot, scl in glass_panes:
            spawn_mesh_actor(label, plane, g2u_loc(*pos_g), rot, scl, mat_glass, folder="Hero/Apartment", cast_shadow=False, collision=False)

    # Clean modern oak entry door on rear -X wall + neat light linen curtains framing the side windows
    spawn_box("Apt_DoorPanel", (-2.96, fy + 1.05, -2.15), (0.06, 2.10, 0.86), mat_oak, folder="Hero/Apartment/Architecture", collision=False)
    spawn_box("Apt_DoorFrameTop", (-2.94, fy + 2.13, -2.15), (0.08, 0.08, 0.96), mat_oak, folder="Hero/Apartment/Architecture", collision=False)
    spawn_box("Apt_DoorHandle", (-2.88, fy + 1.04, -1.85), (0.06, 0.03, 0.12), mat_metal, folder="Hero/Apartment/Architecture", collision=False)
    for cname, cz in (("Ocean", -2.78), ("Highway", 2.78)):
        spawn_box(f"Apt_Curtain_{cname}", (-2.56, fy + 1.46, cz), (0.56, 2.78, 0.10), mat_curtain, folder="Hero/Apartment/Architecture", collision=False)

    # Master Bed cleanly centered against the west/back (-X) wall with clear margin from walls (ZERO wall clipping!)
    bed_cx, bed_cz = -1.69, 0.0
    spawn_box("Apt_BedBase", (bed_cx, fy + 0.16, bed_cz), (2.10, 0.32, 1.52), mat_oak, folder="Hero/Apartment/Bed", collision=False)
    spawn_box("Apt_BedHeadboard", (-2.82, fy + 0.62, bed_cz), (0.10, 1.08, 1.56), mat_oak, folder="Hero/Apartment/Bed", collision=False)
    spawn_box("Apt_BedMattress", (bed_cx + 0.02, fy + 0.43, bed_cz), (2.00, 0.22, 1.42), mat_bed_linen, folder="Hero/Apartment/Bed", collision=False)
    spawn_box("Apt_BedBlanket", (bed_cx + 0.34, fy + 0.56, bed_cz), (1.34, 0.06, 1.46), mat_blanket, folder="Hero/Apartment/Bed", collision=False)
    spawn_box("Apt_BedPillow_L", (-2.44, fy + 0.61, bed_cz - 0.36), (0.42, 0.14, 0.58), mat_bed_linen, folder="Hero/Apartment/Bed", collision=False)
    spawn_box("Apt_BedPillow_R", (-2.44, fy + 0.61, bed_cz + 0.36), (0.42, 0.14, 0.58), mat_bed_linen, folder="Hero/Apartment/Bed", collision=False)
    spawn_collider_box("Apt_BedCollider", g2u_loc(bed_cx, fy + 0.34, bed_cz), (2.14, 1.56, 0.68), folder="Hero/Apartment/Colliders")

    # TV Cabinet directly opposite the bed (+X wall, clear of window glazing):
    # Clean solid sleek dark-walnut/charcoal modern media console (zero glitchy slats!) with flat-screen TV ON TOP
    mat_console = catalog.mat("/Game/Materials/MI_DarkWalnutConsole") or mat_oak
    spawn_box("Apt_TVConsole_Plinth", (2.56, fy + 0.04, 0.0), (0.44, 0.08, 1.62), mat_metal, folder="Hero/Apartment/TV", collision=False)
    spawn_box("Apt_TVConsole_Body", (2.56, fy + 0.32, 0.0), (0.48, 0.48, 1.72), mat_console, folder="Hero/Apartment/TV", collision=False)
    spawn_box("Apt_TVConsole_Top", (2.56, fy + 0.58, 0.0), (0.50, 0.04, 1.76), mat_console, folder="Hero/Apartment/TV", collision=False)
    cab_top_m = fy + 0.60
    # Sleek modern 55" flat-screen TV resting cleanly on top of TV Cabinet (TV_Z = Cabinet_Top_Z!)
    spawn_box("Apt_TV_StandBase", (2.56, cab_top_m + 0.02, 0.0), (0.24, 0.04, 0.56), mat_metal, folder="Hero/Apartment/TV", collision=False)
    spawn_box("Apt_TV_StandNeck", (2.58, cab_top_m + 0.09, 0.0), (0.06, 0.12, 0.10), mat_metal, folder="Hero/Apartment/TV", collision=False)
    spawn_box("Apt_TV_Bezel", (2.56, cab_top_m + 0.48, 0.0), (0.05, 0.72, 1.24), mat_metal, folder="Hero/Apartment/TV", collision=False)
    spawn_box("Apt_TV_Screen", (2.53, cab_top_m + 0.48, 0.0), (0.015, 0.66, 1.18), mat_tv_screen, folder="Hero/Apartment/TV", cast_shadow=False, collision=False)

    # Clean Neutral White Interior Lighting (Color=(0.98, 0.98, 1.0), bright & welcoming — NOT horror dim orange!)
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    light_specs = [
        ("Apt_CeilingNeutralLight", (0, fy + 2.7, 0), 360.0, 540.0, unreal.LinearColor(1, 0.82, 0.63, 1)),
    ]
    for lname, lpos, intensity, radius, color in light_specs:
        pl = actor_sub.spawn_actor_from_class(unreal.PointLight, g2u_loc(*lpos), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
        pl.set_actor_label(lname)
        pl.set_folder_path("Hero/Apartment/Lights")
        plc = pl.point_light_component
        plc.set_intensity_units(unreal.LightUnits.LUMENS)
        plc.set_intensity(intensity)
        plc.set_attenuation_radius(radius)
        plc.set_light_color(color)
        plc.set_editor_property("specular_scale", 0.0)
        plc.set_source_radius(40.0)

    # Clean Minimal Modern Props ONLY (NO bookshelf, NO couch, NO stools, NO ceiling fan, NO coffee table!)
    # 1. Clean bedside nightstand + neat book stack by west wall
    _, ns_top_cm = spawn_cc0_grounded(
        catalog, "Apt_Nightstand", "ClassicNightstand_01", (-2.60, -1.20), fy,
        yaw_deg=90.0, target_height_cm=62.0, folder="Hero/Apartment/Props", max_parts=2, collision=False,
    )
    spawn_cc0_grounded(
        catalog, "Apt_BookStack", "book_encyclopedia_set_01", (-2.56, -1.18), ns_top_cm / M_TO_CM,
        yaw_deg=90.0, target_height_cm=22.0, folder="Hero/Apartment/Props", max_parts=5, collision=False,
    )
    # A few familiar low-profile belongings, clear of the playable centre aisle.
    for index, (x, z, angle) in enumerate(((0.42, 1.65, 0.33), (0.57, 1.80, -0.24))):
        spawn_box(f"Apt_FloorBook_{index}", (x, fy + 0.021, z), (0.20, 0.038, 0.28),
                  mat_console, yaw_rad=angle, folder="Hero/Apartment/Props", collision=False)
    spawn_box("Apt_FoldedClothing", (1.36, fy + 0.036, 1.48), (0.38, 0.07, 0.33),
              mat_blanket, yaw_rad=0.27, folder="Hero/Apartment/Props", collision=False)
    for index, z in enumerate((2.13, 2.31)):
        spawn_box(f"Apt_ShallowShoe_{index}", (-2.22, fy + 0.057, z), (0.29, 0.11, 0.11),
                  mat_metal, yaw_rad=0.15, folder="Hero/Apartment/Props", collision=False)
    # Clean framed wall art centered above bed headboard
    spawn_cc0_grounded(
        catalog, "Apt_PictureFrame", "hanging_picture_frame_02", (-2.94, 0.0), fy + 1.45,
        yaw_deg=90.0, target_height_cm=68.0, folder="Hero/Apartment/Props", max_parts=2, collision=False,
    )
    spawn_cc0_grounded(catalog, "CornerFern", "potted_plant_01", (2.45, 2.42), fy,
                       yaw_deg=30, target_height_cm=112, folder="Hero/Apartment/Props", collision=False)
    # Flush modern white ceiling light fixture (NO ceiling fan!)
    spawn_box("Apt_CeilingLightFixture", (0.0, fy + 2.95, 0.0), (0.48, 0.06, 0.48), mat_lamp, folder="Hero/Apartment/Architecture", cast_shadow=False, collision=False)
    unreal.log("[build_world] Built clean modern Hero Apartment (pure off-white walls, charcoal carpet, neutral lighting, zero clutter)")


def build_hero_rooftop(catalog: ManifestCatalog):
    """Hero Kowloon Rooftop at (127, 33.89, 105) with true real-world cm prop scales (human 168cm POV),
    clean ordered perimeter utilities (ZERO stray bookshelf / excess clutter), and 240 cm tall invisible
    perimeter safety walls so the player can NEVER walk off onto adjacent buildings!
    """
    rx, rz = ROOFTOP_SITE
    ry = ROOFTOP_DECK_Y
    mat_concrete = catalog.mat("/Game/Materials/MI_DamagedConcreteFloor")
    mat_wall = catalog.mat("/Game/Materials/MI_KowloonPlaster")

    # Host tenement body beneath the rooftop
    spawn_box("Rooftop_HostBuilding", (rx, (GROUND_Y + ry - 0.35) * 0.5, rz), (16.4, ry - 0.35 - GROUND_Y, 20.0), mat_wall, folder="Hero/Rooftop", collision=True)

    # Hero Kowloon Rooftop structure (visual only — NoCollision eliminates convex-hull invisible ramps!)
    roof_mesh = catalog.arch_mesh("SM_Hero_Kowloon_Rooftop")
    if roof_mesh:
        spawn_mesh_actor("Hero_Kowloon_Rooftop", roof_mesh, g2u_loc(rx, ry, rz), folder="Hero/Rooftop", collision=False)

    # Clean flat walkable deck collider slab (top surface at exact Z = 3389 cm)
    if roof_mesh:
        spawn_collider_box("Rooftop_DeckCollider", g2u_loc(rx, ry - 0.15, rz),
                           (16.2, 19.8, 0.30), folder="Hero/Rooftop/Colliders")
        spawn_collider_box("Rooftop_LadderGuard", g2u_loc(rx + 0.95, ry + 0.52, rz + 2.225),
                           (1.60, 2.26, 1.04), folder="Hero/Rooftop/Colliders")
    else:
        spawn_box("Rooftop_Deck", (rx, ry - 0.15, rz), (16.2, 0.30, 19.8), mat_concrete, folder="Hero/Rooftop")

    # 240 cm tall invisible perimeter safety walls along ALL 4 parapet edges so player can NEVER walk off onto adjacent buildings!
    spawn_collider_box("Rooftop_Parapet_N", g2u_loc(rx, ry + 1.20, rz - 9.80), (16.4, 0.45, 2.40), folder="Hero/Rooftop/Colliders")
    spawn_collider_box("Rooftop_Parapet_S", g2u_loc(rx, ry + 1.20, rz + 9.80), (16.4, 0.45, 2.40), folder="Hero/Rooftop/Colliders")
    spawn_collider_box("Rooftop_Parapet_W", g2u_loc(rx - 7.98, ry + 1.20, rz), (0.45, 20.0, 2.40), folder="Hero/Rooftop/Colliders")
    spawn_collider_box("Rooftop_Parapet_E", g2u_loc(rx + 7.98, ry + 1.20, rz), (0.45, 20.0, 2.40), folder="Hero/Rooftop/Colliders")
    # Stairwell bulkhead (x=3.0..7.7, z=3.8..9.5) and water tank (x=-6.8..-4.2, z=5.2..8.0)
    spawn_collider_box("Rooftop_Bulkhead_Collider", g2u_loc(rx + 5.35, ry + 1.50, rz + 6.65), (4.8, 5.8, 3.0), folder="Hero/Rooftop/Colliders")
    spawn_collider_box("Rooftop_WaterTank_Collider", g2u_loc(rx - 5.50, ry + 1.80, rz + 6.60), (2.7, 2.9, 3.6), folder="Hero/Rooftop/Colliders")

    # Readable evening Kowloon rooftop lighting (bulkhead sconce + soft deck fill)
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    roof_lights = [
        ("Rooftop_BulkheadLamp", (rx + 4.8, ry + 2.45, rz + 3.3), 2800.0, 1800.0, unreal.LinearColor(1.0, 0.80, 0.54, 1.0)),
        ("Rooftop_DeckFill", (rx - 1.5, ry + 3.40, rz - 1.5), 1400.0, 2400.0, unreal.LinearColor(0.88, 0.92, 1.0, 1.0)),
    ]
    for lname, lpos, lint, lrad, lcol in roof_lights:
        rl = actor_sub.spawn_actor_from_class(unreal.PointLight, g2u_loc(*lpos), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0))
        rl.set_actor_label(lname)
        rl.set_folder_path("Hero/Rooftop/Lights")
        rlc = rl.point_light_component
        rlc.set_intensity_units(unreal.LightUnits.LUMENS)
        rlc.set_intensity(lint)
        rlc.set_attenuation_radius(lrad)
        rlc.set_light_color(lcol)
        rlc.set_source_radius(35.0)

    # Clean, logical, ordered perimeter rooftop utilities measured & scaled to TRUE real-world cm sizes!
    # (NO stray bookshelf, NO bright toy barrels, NO sunken props!)
    # 1. 3 neatly aligned AC units (~85 cm tall x ~95 cm wide) resting flush on west concrete plinth (y=0.22m)
    spawn_box("Roof_AC_Plinth", (rx - 6.65, ry + 0.11, rz + 2.6), (1.4, 0.22, 3.15),
              mat_concrete, folder="Hero/Rooftop/Props")
    for idx, dz in enumerate((1.75, 3.35)):
        spawn_cc0_grounded(
            catalog,
            f"Roof_AC_{idx + 1:02d}",
            "exterior_aircon_unit",
            (rx - 6.65, rz + dz),
            ry + 0.22,
            yaw_deg=90.0,
            target_height_cm=117.0,
            folder="Hero/Rooftop/Props",
            max_parts=1,
            collision=False,
            exclude_substrings=("rusted",),
        )
    # 3. 1 neat utility box along north-west parapet (~90 cm tall)
    spawn_cc0_grounded(
        catalog,
        "Roof_UtilityBox",
        "utility_box_01",
        (rx - 4.20, rz - 8.75),
        ry,
        yaw_deg=0.0,
        target_height_cm=95.0,
        folder="Hero/Rooftop/Props",
        max_parts=2,
        collision=False,
    )
    # 4. Fire extinguisher (~68 cm tall) cleanly mounted beside stairwell door
    spawn_cc0_grounded(
        catalog,
        "Roof_Extinguisher",
        "korean_fire_extinguisher_01",
        (rx + 3.55, rz + 3.35),
        ry,
        yaw_deg=0.0,
        target_height_cm=68.0,
        folder="Hero/Rooftop/Props",
        max_parts=1,
        collision=False,
    )
    unreal.log("[build_world] Built Hero Kowloon Rooftop with true real-world cm prop scales & 240cm perimeter safety walls")


def main():
    unreal.log("[build_world] Rebuilding /Game/Maps/TheWaves_Main cleanly...")
    level_sub = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    level_path = "/Game/Maps/TheWaves_Main"

    if unreal.EditorAssetLibrary.does_asset_exist(level_path):
        level_sub.load_level(level_path)
        existing = list(actor_sub.get_all_level_actors())
        destroyed = 0
        for a in existing:
            cn = a.get_class().get_name()
            if cn not in ("WorldSettings", "Brush", "DefaultPhysicsVolume", "GameplayDebuggerCategoryReplicator"):
                try:
                    actor_sub.destroy_actor(a)
                    destroyed += 1
                except Exception:
                    pass
        unreal.log(f"[build_world] Cleared {destroyed} existing actors from {level_path}")
    else:
        level_sub.new_level(level_path)

    catalog = ManifestCatalog()
    build_core_and_ship(catalog)
    build_terrain_and_roads(catalog)
    build_city_skyline_and_kowloon(catalog)
    build_urban_parks_and_props(catalog)
    build_hero_apartment(catalog)
    build_hero_rooftop(catalog)

    # Set WorldSettings DefaultGameMode to TheWavesGameMode
    ue_sub = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    world = ue_sub.get_editor_world()
    if world:
        ws = world.get_world_settings()
        gm_cls = unreal.load_class(None, "/Script/TheWaves.TheWavesGameMode")
        if ws and gm_cls:
            ws.set_editor_property("default_game_mode", gm_cls)

    level_sub.save_current_level()
    unreal.log("[build_world] Saved /Game/Maps/TheWaves_Main successfully!")


if __name__ == "__main__":
    main()
