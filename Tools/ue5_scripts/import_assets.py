#!/usr/bin/env python3
"""
M14 - The Waves UE 5.9 Photorealistic Reconstruction
UE5 Editor Python batch importer (run via UnrealEditor-Cmd -ExecutePythonScript=...).

Imports:
1. All 18 2K Poly Haven CC0 PBR texture sets -> /Game/Materials/Textures/<set_id>/
2. Programmatic Wet-Weather PBR Master Material & Building Glass Material + 25 Material Instances -> /Game/Materials/
3. All 10 generated high-detail architectural .glb meshes -> /Game/Assets/Architecture/ (Nanite enabled + 2K PBR slots bound)
4. All 3 generated lofted vehicle .glb meshes -> /Game/Assets/Vehicles/ (Nanite enabled + emissive lights bound)
5. Curated CC0 Poly Haven glTF 2.0 models (ship_pinnace, interior, rooftop, urban, vegetation, vehicles) -> /Game/Assets/CC0/<cat>/ (Nanite enabled)

Writes a JSON summary report to RawAssets/import_assets_report.json.
"""

import json
import os
import traceback
import unreal

PROJECT_ROOT = os.path.abspath(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
RAW_ARCH_DIR = os.path.join(PROJECT_ROOT, "RawAssets/Architecture")
RAW_VEH_DIR = os.path.join(PROJECT_ROOT, "RawAssets/Vehicles")
STAGED_CC0_DIR = os.path.join(PROJECT_ROOT, "RawAssets/CC0_Staged")
RAW_ROOT = os.path.join(PROJECT_ROOT, "RawAssets")
LFS_OBJECTS_DIR = os.path.join(RAW_ROOT, ".git/lfs/objects")
CC0_ROOT = os.path.join(RAW_ROOT, "shared_assets")
SHELTER_ROOT = os.path.join(RAW_ROOT, "the_waves/assets/shelter_props")
CATALOG_PATH = os.path.join(CC0_ROOT, "M12_ASSET_CATALOG.json")
REPORT_PATH = os.path.join(RAW_ROOT, "import_assets_report.json")

# Clean modern apartment models from Godot's shelter_props/models/
SHELTER_PROP_IDS = [
    "ClassicNightstand_01",
    "alarm_clock_01",
    "book_encyclopedia_set_01",
    "classic_laptop",
    "desk_lamp_arm_01",
    "hanging_picture_frame_02",
    "mid_century_lounge_chair",
    "modern_ceiling_lamp_01",
    "modern_wooden_cabinet",
    "potted_plant_01",
    "potted_plant_04",
    "throw_pillows_01",
]

# Curated high-impact CC0 models to import (covers Ship, Apartment, Rooftop, Urban, Vegetation, Vehicles)
CURATED_CC0_IDS = {
    "maritime": [
        "ship_pinnace",
        "Lantern_01",
        "lifebuoy",
        "ocean_buoy",
        "wooden_barrels_01",
        "wooden_crate_02",
        "wooden_bucket_01",
        "wooden_stool_01",
        "wooden_ladder",
        "treasure_chest",
        "vintage_oil_lamp",
    ],
    "interior": [
        "old_bed_frame",
        "sofa_02",
        "vintage_day_bed",
        "chinese_tea_table",
        "dining_table",
        "dining_chair_02",
        "wooden_bookshelf_worn",
        "television_02",
        "ceiling_fan",
        "hanging_picture_frame_01",
        "ornate_mirror_01",
        "wall_clock",
        "tea_set_01",
        "vintage_electric_kettle",
        "pachira_aquatica_01",
        "vintage_suitcase",
        "rubber_boots",
    ],
    "rooftop": [
        "exterior_aircon_unit",
        "modular_airduct_circular_01",
        "modular_airduct_rectangular_01",
        "modular_industrial_pipes_01",
        "modular_metal_gutter",
        "flood_lights",
        "industrial_caged_sconce",
        "mounted_fluorescent_lights",
        "portable_generator",
        "propane_tank",
        "Barrel_01",
        "Barrel_02",
        "plastic_crate_01",
        "plastic_monobloc_chair_01",
        "steel_frame_shelves_01",
        "korean_fire_extinguisher_01",
        "metal_jerrycan",
        "wooden_crate_01",
    ],
    "urban": [
        "street_lamp_01",
        "street_lamp_02",
        "painted_wooden_bench",
        "modular_street_seating",
        "concrete_road_barrier",
        "concrete_road_barrier_02",
        "metal_trash_can",
        "trashbag",
        "fire_hydrant",
        "power_box_01",
        "utility_box_01",
        "modular_chainlink_fence",
        "modular_electricity_poles",
        "security_camera_01",
        "water_manhole_cover",
        "korean_public_payphone_01",
    ],
    "vegetation": [
        "island_tree_01",
        "island_tree_02",
        "island_tree_03",
        "jacaranda_tree",
        "fir_sapling",
        "pine_sapling_small",
        "shrub_01",
        "shrub_02",
        "shrub_03",
        "fern_02",
    ],
    "vehicles": [
        "covered_car",
    ],
}

asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary
sm_subsys = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)

report = {
    "textures_imported": [],
    "materials_created": [],
    "architecture_meshes": [],
    "vehicle_meshes": [],
    "cc0_meshes": [],
    "errors": [],
}


def log(msg: str):
    unreal.log(f"[TheWavesImport] {msg}")


def log_err(msg: str):
    unreal.log_error(f"[TheWavesImport] {msg}")
    report["errors"].append(msg)


def set_nanite_on_static_mesh(mesh: unreal.StaticMesh, enabled: bool) -> bool:
    """Enable or disable Nanite on a UStaticMesh and apply changes cleanly in UE 5.9."""
    try:
        nanite = mesh.get_editor_property("nanite_settings")
        if bool(nanite.enabled) != bool(enabled):
            nanite.enabled = bool(enabled)
            if sm_subsys is not None and hasattr(sm_subsys, "set_nanite_settings"):
                sm_subsys.set_nanite_settings(mesh, nanite, apply_changes=True)
            else:
                mesh.set_editor_property("nanite_settings", nanite)
            eal.save_loaded_asset(mesh, only_if_is_dirty=False)
        return bool(mesh.get_editor_property("nanite_settings").enabled)
    except Exception as e:
        log_err(f"Nanite set({enabled}) failed on {mesh.get_path_name()}: {e}")
        return False


def enable_nanite_on_static_mesh(mesh: unreal.StaticMesh) -> bool:
    return set_nanite_on_static_mesh(mesh, True)


def import_file(src_path: str, dest_dir: str, dest_name: str = "") -> list:
    """Import a single asset file using UE5 AssetImportTask (Interchange-compatible)."""
    task = unreal.AssetImportTask()
    task.filename = src_path
    task.destination_path = dest_dir
    if dest_name:
        task.destination_name = dest_name
    task.replace_existing = True
    task.automated = True
    task.save = True
    asset_tools.import_asset_tasks([task])
    paths = list(task.get_editor_property("imported_object_paths") or [])
    return paths


# ---------------------------------------------------------------------------
# 1. Import all 18 2K PBR Texture Sets
# ---------------------------------------------------------------------------
def import_all_pbr_textures() -> dict:
    """Returns dict: set_id -> {'diff': tex, 'nor': tex, 'rough': tex, 'ao': tex}"""
    tex_roots = [
        os.path.join(CC0_ROOT, "materials"),
        os.path.join(SHELTER_ROOT, "textures"),
    ]
    sets = {}
    for mat_root in tex_roots:
        if not os.path.isdir(mat_root):
            log_err(f"Missing materials dir: {mat_root}")
            continue

        for set_id in sorted(os.listdir(mat_root)):
            set_dir = os.path.join(mat_root, set_id)
            if not os.path.isdir(set_dir):
                continue
            dest_dir = f"/Game/Materials/Textures/{set_id}"
            tex_map = {}
            for fname in sorted(os.listdir(set_dir)):
                if not fname.lower().endswith((".jpg", ".png", ".tga")):
                    continue
                src = os.path.join(set_dir, fname)
                base_name = os.path.splitext(fname)[0]
                pkg_path = f"{dest_dir}/{base_name}"

                if not eal.does_asset_exist(pkg_path):
                    import_file(src, dest_dir, base_name)

                tex = unreal.load_asset(pkg_path)
                if not isinstance(tex, unreal.Texture2D):
                    log_err(f"Failed to load imported texture: {pkg_path}")
                    continue

                lower = fname.lower()
                if "_nor_gl_" in lower or "_nor_" in lower:
                    tex.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
                    tex.set_editor_property("srgb", False)
                    if "_nor_gl_" in lower:
                        tex.set_editor_property("flip_green_channel", True)
                    tex_map["nor"] = tex
                elif "_rough_" in lower:
                    tex.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_GRAYSCALE)
                    tex.set_editor_property("srgb", False)
                    tex_map["rough"] = tex
                elif "_ao_" in lower:
                    tex.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_GRAYSCALE)
                    tex.set_editor_property("srgb", False)
                    tex_map["ao"] = tex
                elif "_diff_" in lower or "_col_" in lower:
                    tex.set_editor_property("srgb", True)
                    tex_map["diff"] = tex

                eal.save_loaded_asset(tex, only_if_is_dirty=False)
                report["textures_imported"].append(pkg_path)

            sets[set_id] = tex_map
            log(f"PBR set {set_id}: {list(tex_map.keys())}")
    return sets


# ---------------------------------------------------------------------------
# 2. Build Master PBR Wet-Weather Material + Building Glass Material + MIs
# ---------------------------------------------------------------------------
def build_pbr_master_material(default_tex_set: dict = None) -> unreal.Material:
    pkg_dir = "/Game/Materials"
    mat_name = "M_TheWaves_PBR_Master"
    pkg_path = f"{pkg_dir}/{mat_name}"
    if eal.does_asset_exist(pkg_path):
        mat = unreal.load_asset(pkg_path)
        mel.delete_all_material_expressions(mat)
    else:
        factory = unreal.MaterialFactoryNew()
        mat = asset_tools.create_asset(mat_name, pkg_dir, unreal.Material, factory)

    try:
        mat.set_editor_property("used_with_instanced_static_meshes", True)
    except Exception:
        pass
    try:
        mat.set_editor_property("used_with_nanite", True)
    except Exception:
        pass

    # UV Tiling
    uv_coord = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -1100, 0)
    uv_tile = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -1100, 120)
    uv_tile.set_editor_property("parameter_name", "UVTiling")
    uv_tile.set_editor_property("default_value", 1.0)
    uv_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -900, 40)
    mel.connect_material_expressions(uv_coord, "", uv_mul, "A")
    mel.connect_material_expressions(uv_tile, "", uv_mul, "B")

    # Wetness parameter (per-material wetness susceptibility * MPC_TheWavesWater.Wetness!)
    # Interior materials set Wetness=0.0 (always dry); exterior roads/concrete set Wetness=0.8..1.0
    # so they stay DRY matte before rain/wave (MPC.Wetness=0) and turn glossy wet when wet!
    wetness_mask = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -900, 520)
    wetness_mask.set_editor_property("parameter_name", "Wetness")
    wetness_mask.set_editor_property("default_value", 0.5)

    mpc_water = unreal.load_asset("/Game/Water/MPC_TheWavesWater")
    if mpc_water is not None:
        mpc_wet = mel.create_material_expression(mat, unreal.MaterialExpressionCollectionParameter, -900, 620)
        mpc_wet.set_editor_property("collection", mpc_water)
        mpc_wet.set_editor_property("parameter_name", "Wetness")
        wetness = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -680, 540)
        mel.connect_material_expressions(wetness_mask, "", wetness, "A")
        mel.connect_material_expressions(mpc_wet, "", wetness, "B")
    else:
        wetness = wetness_mask

    # UseSolidColor (0.0 = PBR textures, 1.0 = pure smooth BaseColorTint with zero grime/plaid texture)
    use_solid = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -900, -40)
    use_solid.set_editor_property("parameter_name", "UseSolidColor")
    use_solid.set_editor_property("default_value", 0.0)

    # BaseColorTex * BaseColorTint -> lerp toward pure BaseColorTint when UseSolidColor=1 -> wet darkening
    tex_diff = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSampleParameter2D, -700, -320)
    tex_diff.set_editor_property("parameter_name", "BaseColorTex")
    if default_tex_set and "diff" in default_tex_set:
        tex_diff.set_editor_property("texture", default_tex_set["diff"])
    mel.connect_material_expressions(uv_mul, "", tex_diff, "UVs")

    tint = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -700, -120)
    tint.set_editor_property("parameter_name", "BaseColorTint")
    tint.set_editor_property("default_value", unreal.LinearColor(1.0, 1.0, 1.0, 1.0))

    col_tex_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -520, -260)
    mel.connect_material_expressions(tex_diff, "RGB", col_tex_mul, "A")
    mel.connect_material_expressions(tint, "", col_tex_mul, "B")

    col_mul = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -380, -240)
    mel.connect_material_expressions(col_tex_mul, "", col_mul, "A")
    mel.connect_material_expressions(tint, "", col_mul, "B")
    mel.connect_material_expressions(use_solid, "", col_mul, "Alpha")

    # Darken wet porous surfaces: lerp(1.0, 0.52, effectiveWetness)
    wet_dark = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -380, -80)
    wet_dark.set_editor_property("const_a", 1.0)
    wet_dark.set_editor_property("const_b", 0.52)
    mel.connect_material_expressions(wetness, "", wet_dark, "Alpha")

    col_wet = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, -200)
    mel.connect_material_expressions(col_mul, "", col_wet, "A")
    mel.connect_material_expressions(wet_dark, "", col_wet, "B")
    mel.connect_material_property(col_wet, "", unreal.MaterialProperty.MP_BASE_COLOR)

    # Metallic
    metallic = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -260, -20)
    metallic.set_editor_property("parameter_name", "Metallic")
    metallic.set_editor_property("default_value", 0.0)
    mel.connect_material_property(metallic, "", unreal.MaterialProperty.MP_METALLIC)

    # RoughnessTex * RoughnessScale -> lerp to pure RoughnessScale when UseSolidColor=1 -> lerp toward 0.08 by effectiveWetness
    tex_rough = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSampleParameter2D, -700, 120)
    tex_rough.set_editor_property("parameter_name", "RoughnessTex")
    if default_tex_set and "rough" in default_tex_set:
        tex_rough.set_editor_property("texture", default_tex_set["rough"])
    tex_rough.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_LINEAR_GRAYSCALE)
    mel.connect_material_expressions(uv_mul, "", tex_rough, "UVs")

    rough_scale = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -700, 320)
    rough_scale.set_editor_property("parameter_name", "RoughnessScale")
    rough_scale.set_editor_property("default_value", 0.85)

    rough_tex_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -520, 180)
    mel.connect_material_expressions(tex_rough, "R", rough_tex_mul, "A")
    mel.connect_material_expressions(rough_scale, "", rough_tex_mul, "B")

    rough_mul = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -380, 180)
    mel.connect_material_expressions(rough_tex_mul, "", rough_mul, "A")
    mel.connect_material_expressions(rough_scale, "", rough_mul, "B")
    mel.connect_material_expressions(use_solid, "", rough_mul, "Alpha")

    rough_wet = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -220, 220)
    rough_wet.set_editor_property("const_b", 0.08)
    mel.connect_material_expressions(rough_mul, "", rough_wet, "A")
    mel.connect_material_expressions(wetness, "", rough_wet, "Alpha")

    rough_clamp = mel.create_material_expression(mat, unreal.MaterialExpressionClamp, -60, 220)
    rough_clamp.set_editor_property("min_default", 0.05)
    rough_clamp.set_editor_property("max_default", 1.0)
    mel.connect_material_expressions(rough_wet, "", rough_clamp, "")
    mel.connect_material_property(rough_clamp, "", unreal.MaterialProperty.MP_ROUGHNESS)

    # NormalTex (blended flat when UseSolidColor=1 so clean plaster walls have zero rust/grime bumps)
    tex_nor = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSampleParameter2D, -700, 720)
    tex_nor.set_editor_property("parameter_name", "NormalTex")
    if default_tex_set and "nor" in default_tex_set:
        tex_nor.set_editor_property("texture", default_tex_set["nor"])
    tex_nor.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_expressions(uv_mul, "", tex_nor, "UVs")

    flat_nor = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -700, 920)
    flat_nor.set_editor_property("constant", unreal.LinearColor(0.0, 0.0, 1.0, 1.0))

    nor_blend = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -380, 760)
    mel.connect_material_expressions(tex_nor, "", nor_blend, "A")
    mel.connect_material_expressions(flat_nor, "", nor_blend, "B")
    mel.connect_material_expressions(use_solid, "", nor_blend, "Alpha")
    mel.connect_material_property(nor_blend, "", unreal.MaterialProperty.MP_NORMAL)

    # AOTex (1.0 when UseSolidColor=1)
    tex_ao = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSampleParameter2D, -700, 1080)
    tex_ao.set_editor_property("parameter_name", "AOTex")
    if default_tex_set and "ao" in default_tex_set:
        tex_ao.set_editor_property("texture", default_tex_set["ao"])
    tex_ao.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_LINEAR_GRAYSCALE)
    mel.connect_material_expressions(uv_mul, "", tex_ao, "UVs")

    ao_blend = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -380, 1080)
    ao_blend.set_editor_property("const_b", 1.0)
    mel.connect_material_expressions(tex_ao, "R", ao_blend, "A")
    mel.connect_material_expressions(use_solid, "", ao_blend, "Alpha")
    mel.connect_material_property(ao_blend, "", unreal.MaterialProperty.MP_AMBIENT_OCCLUSION)

    mel.recompile_material(mat)
    eal.save_loaded_asset(mat, only_if_is_dirty=False)
    report["materials_created"].append(pkg_path)
    return mat


def build_vehicle_palette(mat, seed):
    node = mel.create_material_expression(mat, unreal.MaterialExpressionCustom, -560, -500)
    node.set_editor_property("output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT3)
    value = unreal.CustomInput()
    value.set_editor_property("input_name", "Seed")
    node.set_editor_property("inputs", [value])
    node.set_editor_property("code", """
return Seed < 0.18 ? float3(0.34,0.025,0.018) :
       Seed < 0.36 ? float3(0.018,0.052,0.11) :
       Seed < 0.55 ? float3(0.036,0.046,0.051) :
       Seed < 0.76 ? float3(0.29,0.34,0.38) : float3(0.78,0.79,0.75);
""")
    mel.connect_material_expressions(seed, "", node, "Seed")
    return node


def build_building_glass_master_material() -> unreal.Material:
    pkg_dir = "/Game/Materials"
    mat_name = "M_TheWaves_BuildingGlass"
    pkg_path = f"{pkg_dir}/{mat_name}"
    if eal.does_asset_exist(pkg_path):
        mat = unreal.load_asset(pkg_path)
        mel.delete_all_material_expressions(mat)
    else:
        factory = unreal.MaterialFactoryNew()
        mat = asset_tools.create_asset(mat_name, pkg_dir, unreal.Material, factory)

    try:
        mat.set_editor_property("used_with_instanced_static_meshes", True)
    except Exception:
        pass
    try:
        mat.set_editor_property("used_with_nanite", True)
    except Exception:
        pass

    base_col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -400, -200)
    base_col.set_editor_property("parameter_name", "BaseColor")
    base_col.set_editor_property("default_value", unreal.LinearColor(0.06, 0.10, 0.13, 1.0))
    # Stable paint colour per vehicle instance, independent of travel and sweep.
    paint = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -800, -430)
    paint.set_editor_property("parameter_name", "PaintVariation")
    paint.set_editor_property("default_value", 0.0)
    seed = mel.create_material_expression(mat, unreal.MaterialExpressionPerInstanceRandom, -800, -570)
    palette = build_vehicle_palette(mat, seed)
    blend = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -180, -300)
    mel.connect_material_expressions(base_col, "", blend, "A")
    mel.connect_material_expressions(palette, "", blend, "B")
    mel.connect_material_expressions(paint, "", blend, "Alpha")
    mel.connect_material_property(blend, "", unreal.MaterialProperty.MP_BASE_COLOR)

    met = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -400, 0)
    met.set_editor_property("parameter_name", "Metallic")
    met.set_editor_property("default_value", 0.18)
    mel.connect_material_property(met, "", unreal.MaterialProperty.MP_METALLIC)

    rough = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -400, 120)
    rough.set_editor_property("parameter_name", "Roughness")
    rough.set_editor_property("default_value", 0.06)
    mel.connect_material_property(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)

    em_col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -400, 260)
    em_col.set_editor_property("parameter_name", "EmissiveColor")
    em_col.set_editor_property("default_value", unreal.LinearColor(0.0, 0.0, 0.0, 1.0))

    em_str = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -400, 440)
    em_str.set_editor_property("parameter_name", "EmissiveStrength")
    em_str.set_editor_property("default_value", 0.0)

    em_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 320)
    mel.connect_material_expressions(em_col, "", em_mul, "A")
    mel.connect_material_expressions(em_str, "", em_mul, "B")

    # Procedural world-space sparkling skyscraper window grid (enabled via WindowGridGlow > 0 on MI_CurtainWallGlass)
    wp_node = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -720, 620)
    wn_node = mel.create_material_expression(mat, unreal.MaterialExpressionVertexNormalWS, -720, 740)
    grid_glow = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -400, 820)
    grid_glow.set_editor_property("parameter_name", "WindowGridGlow")
    grid_glow.set_editor_property("default_value", 0.0)

    win_custom = mel.create_material_expression(mat, unreal.MaterialExpressionCustom, -420, 640)
    win_custom.set_editor_property("output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT3)
    win_custom.set_editor_property("description", "SkylineWindowGrid")
    win_custom.set_editor_property(
        "code",
        """
float3 wp = WorldPos;
float wallMask = step(550.0, wp.z) * (1.0 - step(0.45, abs(WorldNormal.z)));
float horiz = (abs(WorldNormal.x) > abs(WorldNormal.y)) ? wp.y : wp.x;
float2 uv = float2(horiz / 240.0, wp.z / 340.0);
float2 cell = floor(uv);
float2 f = frac(uv);
float pane = step(0.14, f.x) * step(f.x, 0.86) * step(0.18, f.y) * step(f.y, 0.80);
float bldgSeed = floor((wp.x + wp.y) / 1600.0);
float h1 = frac(sin(dot(cell + bldgSeed * 19.3, float2(127.1, 311.7))) * 43758.5453);
float h2 = frac(sin(dot(floor(cell * float2(0.30, 1.0)), float2(269.5, 183.3))) * 24634.6345);
float lit = smoothstep(0.50, 0.67, h1 * 0.32 + h2 * 0.68);
float blinds = smoothstep(0.08, 0.18, f.y) * (1.0 - smoothstep(0.55 + h1 * 0.21, 0.81, f.y));
float partition = 0.42 + 0.58 * smoothstep(0.015,0.047,abs(f.x - 0.5));
pane *= blinds * partition * (1.0 - 0.94 * saturate(Daylight));
float isCool = step(0.62, frac(h1 * 13.7));
float3 warmCol = float3(1.0, 0.78, 0.42);
float3 coolCol = float3(0.64, 0.86, 1.0);
float bright = 0.55 + 0.45 * frac(h1 * 7.3);
return lerp(warmCol, coolCol, isCool) * (pane * lit * wallMask * bright);
""".strip(),
    )
    in_wp = unreal.CustomInput()
    in_wp.set_editor_property("input_name", "WorldPos")
    in_wn = unreal.CustomInput()
    in_wn.set_editor_property("input_name", "WorldNormal")
    daylight = unreal.CustomInput()
    daylight.set_editor_property("input_name", "Daylight")
    win_custom.set_editor_property("inputs", [in_wp, in_wn, daylight])
    sun = mel.create_material_expression(mat, unreal.MaterialExpressionCollectionParameter, -800, 970)
    sun.set_editor_property("collection", unreal.load_asset("/Game/Water/MPC_TheWavesWater"))
    sun.set_editor_property("parameter_name", "DaylightFactor")
    mel.connect_material_expressions(sun, "", win_custom, "Daylight")
    mel.connect_material_expressions(wp_node, "", win_custom, "WorldPos")
    mel.connect_material_expressions(wn_node, "", win_custom, "WorldNormal")

    grid_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 680)
    mel.connect_material_expressions(win_custom, "", grid_mul, "A")
    mel.connect_material_expressions(grid_glow, "", grid_mul, "B")

    em_add = mel.create_material_expression(mat, unreal.MaterialExpressionAdd, -20, 460)
    mel.connect_material_expressions(em_mul, "", em_add, "A")
    mel.connect_material_expressions(grid_mul, "", em_add, "B")
    mel.connect_material_property(em_add, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    mel.recompile_material(mat)
    eal.save_loaded_asset(mat, only_if_is_dirty=False)
    report["materials_created"].append(pkg_path)
    return mat


def create_mi(
    name: str,
    parent: unreal.MaterialInterface,
    tex_set: dict = None,
    scalars: dict = None,
    vectors: dict = None,
) -> unreal.MaterialInstanceConstant:
    pkg_dir = "/Game/Materials"
    pkg_path = f"{pkg_dir}/{name}"
    if eal.does_asset_exist(pkg_path):
        mi = unreal.load_asset(pkg_path)
    else:
        factory = unreal.MaterialInstanceConstantFactoryNew()
        mi = asset_tools.create_asset(name, pkg_dir, unreal.MaterialInstanceConstant, factory)
    mel.set_material_instance_parent(mi, parent)

    if tex_set:
        if "diff" in tex_set:
            mel.set_material_instance_texture_parameter_value(mi, "BaseColorTex", tex_set["diff"])
        if "nor" in tex_set:
            mel.set_material_instance_texture_parameter_value(mi, "NormalTex", tex_set["nor"])
        if "rough" in tex_set:
            mel.set_material_instance_texture_parameter_value(mi, "RoughnessTex", tex_set["rough"])
        if "ao" in tex_set:
            mel.set_material_instance_texture_parameter_value(mi, "AOTex", tex_set["ao"])

    if scalars:
        for k, v in scalars.items():
            mel.set_material_instance_scalar_parameter_value(mi, k, float(v))

    if vectors:
        for k, v in vectors.items():
            mel.set_material_instance_vector_parameter_value(mi, k, unreal.LinearColor(*v))

    mel.update_material_instance(mi)
    eal.save_loaded_asset(mi, only_if_is_dirty=False)
    report["materials_created"].append(pkg_path)
    return mi


def create_all_material_instances(master_pbr, master_glass, tex_sets: dict) -> dict:
    mis = {}
    pbr_specs = [
        # Roads & pavements: DRY matte asphalt (RoughnessScale=0.86) when MPC.Wetness=0, glossy wet when MPC.Wetness->1
        ("MI_WetAsphalt", "asphalt_04", {"Wetness": 0.95, "RoughnessScale": 0.86, "UVTiling": 1.0}, {"BaseColorTint": (0.28, 0.30, 0.33, 1.0)}),
        ("MI_WetRoadDamaged", "road_damaged", {"Wetness": 0.90, "RoughnessScale": 0.84, "UVTiling": 1.0}, {"BaseColorTint": (0.30, 0.32, 0.35, 1.0)}),
        ("MI_WeatheredConcrete", "concrete_wall_006", {"Wetness": 0.72, "RoughnessScale": 0.78, "UVTiling": 1.0}, {"BaseColorTint": (0.38, 0.40, 0.43, 1.0)}),
        ("MI_DamagedConcreteFloor", "concrete_floor_damaged_01", {"Wetness": 0.78, "RoughnessScale": 0.80, "UVTiling": 1.0}, {"BaseColorTint": (0.34, 0.36, 0.39, 1.0)}),
        ("MI_ConcretePavement", "concrete_pavement_02", {"Wetness": 0.82, "RoughnessScale": 0.82, "UVTiling": 1.0}, {"BaseColorTint": (0.34, 0.36, 0.39, 1.0)}),
        ("MI_ConcretePavers", "concrete_pavers_02", {"Wetness": 0.78, "RoughnessScale": 0.80, "UVTiling": 1.0}, {"BaseColorTint": (0.34, 0.36, 0.39, 1.0)}),
        ("MI_HKTileFacade", "concrete_tile_facade", {"Wetness": 0.60, "RoughnessScale": 0.65, "UVTiling": 1.0}, {"BaseColorTint": (0.42, 0.45, 0.48, 1.0)}),
        ("MI_KowloonPlaster", "damaged_plaster", {"Wetness": 0.58, "RoughnessScale": 0.76, "UVTiling": 1.0}, {"BaseColorTint": (0.40, 0.40, 0.39, 1.0)}),
        ("MI_RedBrickPlaster", "red_brick_plaster_patch_02", {"Wetness": 0.58, "RoughnessScale": 0.72, "UVTiling": 1.0}, {"BaseColorTint": (0.48, 0.40, 0.38, 1.0)}),
        ("MI_BrickWall", "brick_wall_02", {"Wetness": 0.58, "RoughnessScale": 0.72, "UVTiling": 1.0}, {"BaseColorTint": (0.48, 0.40, 0.38, 1.0)}),
        ("MI_CorrugatedIron", "corrugated_iron_02", {"Metallic": 0.72, "Wetness": 0.62, "RoughnessScale": 0.52, "UVTiling": 1.0}, {"BaseColorTint": (0.42, 0.45, 0.48, 1.0)}),
        ("MI_RustyCorrugatedIron", "rusty_corrugated_iron", {"Metallic": 0.58, "Wetness": 0.62, "RoughnessScale": 0.58, "UVTiling": 1.0}, {"BaseColorTint": (0.48, 0.45, 0.42, 1.0)}),
        ("MI_RustyMetalSheet", "rusty_metal_sheet", {"Metallic": 0.64, "Wetness": 0.60, "RoughnessScale": 0.56, "UVTiling": 1.0}, {"BaseColorTint": (0.46, 0.46, 0.47, 1.0)}),
        # Rich aged dark oak planks for Tall Ship (satin-matte wood, never shiny plastic!)
        ("MI_OakShipPlanks", "dark_wooden_planks", {"Wetness": 0.35, "RoughnessScale": 0.74, "UVTiling": 3.0}, {"BaseColorTint": (0.56, 0.40, 0.27, 1.0)}),
        ("MI_BrownWoodPlanks", "brown_planks_07", {"Wetness": 0.35, "RoughnessScale": 0.72, "UVTiling": 1.0}, None),
        # Diverse skyscraper warm concrete residential high-rise facade
        ("MI_FacadeCladding", "concrete_wall_006", {"Metallic": 0.20, "Wetness": 0.55, "RoughnessScale": 0.58, "UVTiling": 1.0}, {"BaseColorTint": (0.44, 0.48, 0.54, 1.0)}),
        ("MI_Facade_WarmConcrete", "concrete_wall_006", {"Metallic": 0.05, "Wetness": 0.45, "RoughnessScale": 0.68, "UVTiling": 1.0}, {"BaseColorTint": (0.64, 0.60, 0.54, 1.0)}),
        ("MI_BitumenRoof", "bitumen", {"Wetness": 0.78, "RoughnessScale": 0.78, "UVTiling": 1.0}, {"BaseColorTint": (0.28, 0.30, 0.33, 1.0)}),
        # Clean modern Apartment interior finishes (UseSolidColor=1.0 -> ZERO rust/grime/plaid!)
        ("MI_InteriorWallPlaster", "plastered_wall_04", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.72, "UVTiling": 2.0}, {"BaseColorTint": (0.88, 0.87, 0.85, 1.0)}),
        ("MI_CeilingPlaster", "plastered_wall_04", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.80, "UVTiling": 2.0}, {"BaseColorTint": (0.95, 0.95, 0.94, 1.0)}),
        ("MI_ApartmentCarpet", "wool_boucle", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.95, "UVTiling": 3.5}, {"BaseColorTint": (0.018, 0.020, 0.024, 1.0)}),
        ("MI_DarkWalnutConsole", "mocha_oak_veneer", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.42, "UVTiling": 1.0}, {"BaseColorTint": (0.045, 0.032, 0.024, 1.0)}),
        ("MI_WarmInteriorFabric", "fabric_pattern_05", {"Wetness": 0.0, "RoughnessScale": 0.88, "UVTiling": 2.0}, None),
        ("MI_ModernOakWood", "mocha_oak_veneer", {"Wetness": 0.0, "RoughnessScale": 0.50, "UVTiling": 1.5}, {"BaseColorTint": (0.84, 0.72, 0.58, 1.0)}),
        ("MI_WindowSillStone", "concrete_pavement_02", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.55, "UVTiling": 1.0}, {"BaseColorTint": (0.82, 0.82, 0.80, 1.0)}),
        ("MI_CurtainLinen", "rough_linen", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.90, "UVTiling": 2.5}, {"BaseColorTint": (0.86, 0.85, 0.82, 1.0)}),
        ("MI_SailCanvas", "rough_linen", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.88, "UVTiling": 2.0}, {"BaseColorTint": (0.85, 0.81, 0.73, 1.0)}),
        ("MI_BedLinen", "rough_linen", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.92, "UVTiling": 2.0}, {"BaseColorTint": (0.92, 0.92, 0.90, 1.0)}),
        ("MI_BedBlanket", "fabric_pattern_05", {"UseSolidColor": 1.0, "Wetness": 0.0, "RoughnessScale": 0.90, "UVTiling": 2.0}, {"BaseColorTint": (0.28, 0.34, 0.40, 1.0)}),
    ]
    for mi_name, set_id, scalars, vectors in pbr_specs:
        ts = tex_sets.get(set_id)
        if not ts:
            log_err(f"Missing texture set {set_id} for {mi_name}")
            continue
        mis[mi_name] = create_mi(mi_name, master_pbr, ts, scalars, vectors)

    # Glass, metal, emissive, glossy cars, neon billboards & diverse skyline facade instances (all ISM+Nanite enabled!)
    glass_specs = [
        ("MI_CurtainWallGlass", {"Metallic": 0.28, "Roughness": 0.08, "EmissiveStrength": 0.0, "WindowGridGlow": 7.2}, {"BaseColor": (0.08, 0.14, 0.22, 1.0)}),
        ("MI_Facade_BlueSteel", {"Metallic": 0.48, "Roughness": 0.14, "EmissiveStrength": 0.0, "WindowGridGlow": 7.5}, {"BaseColor": (0.10, 0.18, 0.28, 1.0)}),
        ("MI_Facade_SilverOffice", {"Metallic": 0.58, "Roughness": 0.22, "EmissiveStrength": 0.0, "WindowGridGlow": 6.8}, {"BaseColor": (0.34, 0.38, 0.44, 1.0)}),
        ("MI_Facade_TealGlass", {"Metallic": 0.36, "Roughness": 0.10, "EmissiveStrength": 0.0, "WindowGridGlow": 7.2}, {"BaseColor": (0.08, 0.22, 0.24, 1.0)}),
        ("MI_LitInteriorWarm", {"Metallic": 0.05, "Roughness": 0.10, "EmissiveStrength": 4.8, "WindowGridGlow": 0.0}, {"BaseColor": (1.0, 0.80, 0.46, 1.0), "EmissiveColor": (1.0, 0.76, 0.38, 1.0)}),
        ("MI_LitInteriorCool", {"Metallic": 0.05, "Roughness": 0.10, "EmissiveStrength": 3.6, "WindowGridGlow": 0.0}, {"BaseColor": (0.70, 0.86, 1.0, 1.0), "EmissiveColor": (0.64, 0.85, 1.0, 1.0)}),
        ("MI_DarkMetalMullion", {"Metallic": 0.82, "Roughness": 0.30, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.12, 0.13, 0.15, 1.0)}),
        ("MI_DarkRedSteel", {"Metallic": 0.65, "Roughness": 0.42, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.28, 0.07, 0.06, 1.0)}),
        ("MI_HeadlightEmissive", {"Metallic": 0.0, "Roughness": 0.08, "EmissiveStrength": 16.0, "WindowGridGlow": 0.0}, {"BaseColor": (1.0, 0.96, 0.86, 1.0), "EmissiveColor": (1.0, 0.94, 0.80, 1.0)}),
        ("MI_TaillightEmissive", {"Metallic": 0.0, "Roughness": 0.10, "EmissiveStrength": 12.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.95, 0.08, 0.05, 1.0), "EmissiveColor": (1.0, 0.06, 0.04, 1.0)}),
        ("MI_LampEmissive", {"Metallic": 0.0, "Roughness": 0.12, "EmissiveStrength": 10.0, "WindowGridGlow": 0.0}, {"BaseColor": (1.0, 0.96, 0.90, 1.0), "EmissiveColor": (1.0, 0.94, 0.86, 1.0)}),
        ("MI_TVScreenDark", {"Metallic": 0.12, "Roughness": 0.08, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.008, 0.010, 0.014, 1.0), "EmissiveColor": (0.0, 0.0, 0.0, 1.0)}),
        # Glossy Painted Car Materials (ISM-compatible so highway traffic bodies are 100% solid & visible!)
        ("MI_CarPaint_Silver", {"Metallic": 0.85, "Roughness": 0.14, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.74, 0.77, 0.80, 1.0)}),
        ("MI_CarPaint_Red", {"Metallic": 0.78, "Roughness": 0.14, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.68, 0.08, 0.07, 1.0)}),
        ("MI_CarPaint_White", {"Metallic": 0.30, "Roughness": 0.16, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.90, 0.91, 0.93, 1.0)}),
        ("MI_CarPaint_Navy", {"Metallic": 0.82, "Roughness": 0.14, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.07, 0.14, 0.32, 1.0)}),
        ("MI_VehicleTrim", {"Metallic": 0.25, "Roughness": 0.45, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.08, 0.09, 0.10, 1.0)}),
        ("MI_VehicleGlass", {"Metallic": 0.22, "Roughness": 0.06, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.04, 0.07, 0.11, 1.0)}),
        ("MI_TireRubber", {"Metallic": 0.0, "Roughness": 0.82, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.05, 0.05, 0.06, 1.0)}),
        ("MI_WheelAlloy", {"Metallic": 0.90, "Roughness": 0.22, "EmissiveStrength": 0.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.72, 0.74, 0.78, 1.0)}),
        # GTA-5-style Glowing Neon/LED Commercial Billboards & Rooftop Business Signs
        ("MI_Neon_Cyan", {"Metallic": 0.0, "Roughness": 0.12, "EmissiveStrength": 14.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.15, 0.92, 1.0, 1.0), "EmissiveColor": (0.10, 0.88, 1.0, 1.0)}),
        ("MI_Neon_Magenta", {"Metallic": 0.0, "Roughness": 0.12, "EmissiveStrength": 14.0, "WindowGridGlow": 0.0}, {"BaseColor": (1.0, 0.18, 0.62, 1.0), "EmissiveColor": (1.0, 0.14, 0.58, 1.0)}),
        ("MI_Neon_Amber", {"Metallic": 0.0, "Roughness": 0.12, "EmissiveStrength": 13.0, "WindowGridGlow": 0.0}, {"BaseColor": (1.0, 0.74, 0.16, 1.0), "EmissiveColor": (1.0, 0.68, 0.12, 1.0)}),
        ("MI_Neon_White", {"Metallic": 0.0, "Roughness": 0.12, "EmissiveStrength": 12.0, "WindowGridGlow": 0.0}, {"BaseColor": (0.95, 0.97, 1.0, 1.0), "EmissiveColor": (0.92, 0.96, 1.0, 1.0)}),
    ]
    for mi_name, scalars, vectors in glass_specs:
        mis[mi_name] = create_mi(mi_name, master_glass, None, scalars, vectors)

    return mis


# ---------------------------------------------------------------------------
# 3. Import Generated Architecture & Vehicle .glb Meshes + Bind 2K PBR MIs
# ---------------------------------------------------------------------------
SLOT_TO_MI = {
    "Concrete": "MI_WeatheredConcrete",
    "ConcreteWeathered": "MI_DamagedConcreteFloor",
    "ExteriorConcrete": "MI_WeatheredConcrete",
    "HelipadConcrete": "MI_BitumenRoof",
    "FacadeCladding": "MI_FacadeCladding",
    "KowloonPlaster": "MI_KowloonPlaster",
    "KowloonTile": "MI_HKTileFacade",
    "GlassWindow": "MI_CurtainWallGlass",
    "GlassBalcony": "MI_CurtainWallGlass",
    "DarkMetalMullion": "MI_DarkMetalMullion",
    "SteelCable": "MI_DarkMetalMullion",
    "CorrugatedMetal": "MI_RustyCorrugatedIron",
    "DarkRedSteel": "MI_DarkRedSteel",
    "LitInteriorWarm": "MI_LitInteriorWarm",
    "LitInteriorCool": "MI_LitInteriorCool",
    "AsphaltRoad": "MI_WetAsphalt",
    "ApartmentCarpet": "MI_ApartmentCarpet",
    "InteriorWallPlaster": "MI_InteriorWallPlaster",
    "CeilingPlaster": "MI_CeilingPlaster",
    "BaseboardWood": "MI_ModernOakWood",
    "WindowSillStone": "MI_WindowSillStone",
    "HeadlightEmissive": "MI_HeadlightEmissive",
    "TaillightEmissive": "MI_TaillightEmissive",
    "LampEmissive": "MI_LampEmissive",
    "VehiclePaintWhite": "MI_CarPaint_White",
    "VehiclePaint": "MI_CarPaint_Silver",
    "VehicleTrim": "MI_VehicleTrim",
    "VehicleGlass": "MI_VehicleGlass",
    "TireRubber": "MI_TireRubber",
    "WheelAlloy": "MI_WheelAlloy",
}


def bind_pbr_materials_to_mesh(mesh: unreal.StaticMesh, mis: dict):
    static_mats = mesh.get_editor_property("static_materials")
    mesh_name = mesh.get_name()
    changed = False
    for idx, smat in enumerate(static_mats):
        slot_name = str(smat.material_slot_name)
        mi_key = SLOT_TO_MI.get(slot_name)
        if not mi_key:
            # Handle possible Interchange prefix/suffix on slot names (longer keys first so VehiclePaintWhite beats VehiclePaint)
            for k in sorted(SLOT_TO_MI.keys(), key=len, reverse=True):
                if k.lower() in slot_name.lower():
                    mi_key = SLOT_TO_MI[k]
                    break
        # Distinct glossy car paint colors per vehicle class so traffic looks realistic & solid!
        if "SUV" in mesh_name and mi_key == "MI_CarPaint_Silver":
            mi_key = "MI_CarPaint_Navy"
        elif "DeliveryVan" in mesh_name and mi_key in ("MI_CarPaint_Silver", "MI_CarPaint_White"):
            mi_key = "MI_CarPaint_White"
        if mi_key and mi_key in mis:
            mesh.set_material(idx, mis[mi_key])
            changed = True
    if changed:
        eal.save_loaded_asset(mesh, only_if_is_dirty=False)


def import_generated_glb_folder(src_dir: str, dest_root: str, mis: dict, report_list: list):
    if not os.path.isdir(src_dir):
        log_err(f"Missing raw asset folder: {src_dir}")
        return
    for fname in sorted(os.listdir(src_dir)):
        if not fname.lower().endswith(".glb"):
            continue
        asset_name = os.path.splitext(fname)[0]
        src_path = os.path.join(src_dir, fname)
        sub_dest = f"{dest_root}/{asset_name}"

        existing_meshes = []
        if eal.does_directory_exist(sub_dest):
            for ap in eal.list_assets(sub_dest, recursive=True, include_folder=False):
                obj = unreal.load_asset(ap)
                if isinstance(obj, unreal.StaticMesh):
                    existing_meshes.append(obj)

        if not existing_meshes:
            log(f"Importing generated GLB: {asset_name} -> {sub_dest}")
            import_file(src_path, sub_dest, asset_name)
            if eal.does_directory_exist(sub_dest):
                for ap in eal.list_assets(sub_dest, recursive=True, include_folder=False):
                    obj = unreal.load_asset(ap)
                    if isinstance(obj, unreal.StaticMesh):
                        existing_meshes.append(obj)

        found_meshes = []
        for obj in existing_meshes:
            nanite_ok = enable_nanite_on_static_mesh(obj)
            bind_pbr_materials_to_mesh(obj, mis)
            found_meshes.append({"path": obj.get_path_name(), "nanite": nanite_ok})
        if not found_meshes:
            log_err(f"No StaticMesh produced for {src_path}")
        else:
            report_list.extend(found_meshes)


def stage_gltf_with_lfs(src_gltf: str, cat: str, asset_id: str) -> str:
    """
    Stage a read-only symlinked copy of a CC0 glTF folder where any Git LFS pointer .bin
    is resolved directly to .git/lfs/objects/<oid> without modifying the read-only Godot repo.
    """
    src_dir = os.path.dirname(src_gltf)
    stage_dir = os.path.join(STAGED_CC0_DIR, cat, asset_id)
    os.makedirs(stage_dir, exist_ok=True)

    with open(src_gltf, "r") as f:
        gltf_json = json.load(f)

    # Link textures directory if present
    tex_src = os.path.join(src_dir, "textures")
    tex_dst = os.path.join(stage_dir, "textures")
    if os.path.isdir(tex_src) and not os.path.exists(tex_dst):
        os.symlink(tex_src, tex_dst)

    # Link .gltf file
    gltf_dst = os.path.join(stage_dir, os.path.basename(src_gltf))
    if not os.path.exists(gltf_dst):
        os.symlink(src_gltf, gltf_dst)

    # Link each buffer .bin, resolving Git LFS pointers transparently
    for buf in gltf_json.get("buffers", []):
        uri = buf.get("uri", "")
        if not uri or uri.startswith("data:"):
            continue
        bin_src = os.path.join(src_dir, uri)
        bin_dst = os.path.join(stage_dir, uri)
        os.makedirs(os.path.dirname(bin_dst), exist_ok=True)
        if os.path.lexists(bin_dst):
            os.unlink(bin_dst)
        target = bin_src
        if os.path.isfile(bin_src) and os.path.getsize(bin_src) < 512:
            with open(bin_src, "r", errors="ignore") as bf:
                txt = bf.read()
            if "git-lfs.github.com/spec/v1" in txt:
                for line in txt.splitlines():
                    if line.startswith("oid sha256:"):
                        oid = line.split(":", 1)[1].strip()
                        lfs_obj = os.path.join(LFS_OBJECTS_DIR, oid[:2], oid[2:4], oid)
                        if os.path.isfile(lfs_obj):
                            target = lfs_obj
                        break
        os.symlink(target, bin_dst)

    return gltf_dst


# ---------------------------------------------------------------------------
# 4. Import Curated CC0 Poly Haven glTF Models with Nanite
# ---------------------------------------------------------------------------
def import_curated_cc0_models():
    if not os.path.isfile(CATALOG_PATH):
        log_err(f"Missing CC0 catalog: {CATALOG_PATH}")
        return
    with open(CATALOG_PATH, "r") as f:
        catalog = json.load(f)

    # Map name -> asset entry
    by_name = {a["name"]: a for a in catalog.get("assets", [])}

    for cat, ids in CURATED_CC0_IDS.items():
        for asset_id in ids:
            entry = by_name.get(asset_id)
            if not entry:
                log_err(f"CC0 asset not found in catalog: {asset_id}")
                continue
            src_path = os.path.join(RAW_ROOT, entry["path"])
            if not os.path.isfile(src_path):
                log_err(f"CC0 source file missing: {src_path}")
                continue

            sub_dest = f"/Game/Assets/CC0/{cat}/{asset_id}"
            existing = [
                ap for ap in (eal.list_assets(sub_dest, recursive=True, include_folder=False) if eal.does_directory_exist(sub_dest) else [])
                if isinstance(unreal.load_asset(ap), unreal.StaticMesh)
            ]
            if not existing:
                staged_gltf = stage_gltf_with_lfs(src_path, cat, asset_id)
                log(f"Importing CC0 [{cat}] {asset_id} -> {sub_dest}")
                import_file(staged_gltf, sub_dest, asset_id)

            found = []
            if eal.does_directory_exist(sub_dest):
                # Keep vegetation as standard non-Nanite StaticMeshes so masked foliage cards stay 100% lush & visible!
                use_nanite = (cat != "vegetation")
                for ap in eal.list_assets(sub_dest, recursive=True, include_folder=False):
                    obj = unreal.load_asset(ap)
                    if isinstance(obj, unreal.StaticMesh):
                        nanite_ok = set_nanite_on_static_mesh(obj, use_nanite)
                        found.append({"category": cat, "id": asset_id, "path": obj.get_path_name(), "nanite": nanite_ok})
            if not found:
                log_err(f"No StaticMesh imported for CC0 {asset_id} ({src_path})")
            else:
                report["cc0_meshes"].extend(found)

    # Also import clean modern Apartment shelter_props models from Godot repo
    shelter_models_root = os.path.join(SHELTER_ROOT, "models")
    for asset_id in SHELTER_PROP_IDS:
        src_path = os.path.join(shelter_models_root, asset_id, f"{asset_id}_2k.gltf")
        if not os.path.isfile(src_path):
            log_err(f"Shelter prop source file missing: {src_path}")
            continue
        sub_dest = f"/Game/Assets/CC0/shelter/{asset_id}"
        existing = [
            ap for ap in (eal.list_assets(sub_dest, recursive=True, include_folder=False) if eal.does_directory_exist(sub_dest) else [])
            if isinstance(unreal.load_asset(ap), unreal.StaticMesh)
        ]
        if not existing:
            staged_gltf = stage_gltf_with_lfs(src_path, "shelter", asset_id)
            log(f"Importing Shelter CC0 {asset_id} -> {sub_dest}")
            import_file(staged_gltf, sub_dest, asset_id)

        found = []
        if eal.does_directory_exist(sub_dest):
            for ap in eal.list_assets(sub_dest, recursive=True, include_folder=False):
                obj = unreal.load_asset(ap)
                if isinstance(obj, unreal.StaticMesh):
                    nanite_ok = enable_nanite_on_static_mesh(obj)
                    found.append({"category": "shelter", "id": asset_id, "path": obj.get_path_name(), "nanite": nanite_ok})
        if not found:
            log_err(f"No StaticMesh imported for Shelter CC0 {asset_id} ({src_path})")
        else:
            report["cc0_meshes"].extend(found)


def main():
    log("=== Starting M14 UE 5.9 Asset & PBR Material Import ===")
    materials_only = os.environ.get("THEWAVES_MATERIALS_ONLY", "0") == "1"
    try:
        tex_sets = import_all_pbr_textures()
        default_set = tex_sets.get("asphalt_04") or next(iter(tex_sets.values()), None)
        master_pbr = build_pbr_master_material(default_set)
        master_glass = build_building_glass_master_material()
        mis = create_all_material_instances(master_pbr, master_glass, tex_sets)

        if not materials_only:
            import_generated_glb_folder(RAW_ARCH_DIR, "/Game/Assets/Architecture", mis, report["architecture_meshes"])
            import_generated_glb_folder(RAW_VEH_DIR, "/Game/Assets/Vehicles", mis, report["vehicle_meshes"])
            import_curated_cc0_models()
        else:
            log("THEWAVES_MATERIALS_ONLY=1: skipped mesh scan, updated all 30 materials/MIs in-place.")
    except Exception as e:
        log_err(f"Unhandled exception: {e}\n{traceback.format_exc()}")

    if not materials_only:
        os.makedirs(os.path.dirname(REPORT_PATH), exist_ok=True)
        with open(REPORT_PATH, "w") as f:
            json.dump(report, f, indent=2)

    log(
        f"=== Import Complete: {len(report['textures_imported'])} textures, "
        f"{len(report['materials_created'])} materials, "
        f"{len(report['architecture_meshes'])} arch meshes, "
        f"{len(report['vehicle_meshes'])} vehicle meshes, "
        f"{len(report['cc0_meshes'])} CC0 meshes, "
        f"{len(report['errors'])} errors ==="
    )
    log(f"Report saved to {REPORT_PATH}")


if __name__ == "__main__":
    main()
