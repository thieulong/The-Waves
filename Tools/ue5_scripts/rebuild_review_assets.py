"""Rebuild the changed M14 review assets and map using the local UE editor."""
import sys
from pathlib import Path

import unreal

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_water_and_atmosphere
import build_world
import import_assets

ROOT = Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
CHANGED_MESHES = {
    "Architecture": ("SM_Hero_Kowloon_Rooftop", "SM_Hero_Apartment_Shell"),
    "Vehicles": ("SM_Vehicle_Sedan", "SM_Vehicle_SUV", "SM_Vehicle_DeliveryVan"),
}


def set_material_parameters():
    lawn = "/Game/Materials/MI_ParkLawn"
    if not unreal.EditorAssetLibrary.does_asset_exist(lawn):
        unreal.EditorAssetLibrary.duplicate_asset("/Game/Materials/MI_ApartmentCarpet", lawn)
    grass = unreal.load_asset(lawn)
    unreal.MaterialEditingLibrary.set_material_instance_vector_parameter_value(grass, "BaseColorTint", unreal.LinearColor(0.056, 0.125, 0.038, 1))
    unreal.EditorAssetLibrary.save_loaded_asset(grass, False)
    edits = {
        "MI_CurtainWallGlass": {"WindowGridGlow": 0.255},
        "MI_Facade_BlueSteel": {"WindowGridGlow": 0.262},
        "MI_Facade_SilverOffice": {"WindowGridGlow": 0.246},
        "MI_Facade_TealGlass": {"WindowGridGlow": 0.254},
        "MI_LitInteriorCool": {"EmissiveStrength": 0.44},
        "MI_LitInteriorWarm": {"EmissiveStrength": 0.62},
        "MI_Neon_Cyan": {"EmissiveStrength": 2.0},
        "MI_Neon_Magenta": {"EmissiveStrength": 2.2},
        "MI_Neon_Amber": {"EmissiveStrength": 1.9},
        "MI_Neon_White": {"EmissiveStrength": 1.7},
        "MI_CarPaint_Navy": {"PaintVariation": 0.82, "Metallic": 0.18, "Roughness": 0.32},
        "MI_CarPaint_Silver": {"PaintVariation": 0.82, "Metallic": 0.24, "Roughness": 0.32},
        "MI_CarPaint_White": {"PaintVariation": 0.82, "Metallic": 0.20, "Roughness": 0.33},
        "MI_HeadlightEmissive": {"EmissiveStrength": 3.8},
        "MI_TaillightEmissive": {"EmissiveStrength": 2.4},
    }
    for name, parameters in edits.items():
        mi = unreal.load_asset(f"/Game/Materials/{name}")
        if not mi:
            raise RuntimeError(f"Missing material {name}")
        for parameter, value in parameters.items():
            if not unreal.MaterialEditingLibrary.set_material_instance_scalar_parameter_value(mi, parameter, value):
                raise RuntimeError(f"{name} has no scalar parameter {parameter}")
        unreal.EditorAssetLibrary.save_loaded_asset(mi, False)


def reimport_changed_meshes():
    catalog = build_world.ManifestCatalog()
    mis = {name: unreal.load_asset(f"/Game/Materials/{name}")
           for name in set(import_assets.SLOT_TO_MI.values())}
    for group, names in CHANGED_MESHES.items():
        for name in names:
            glb = ROOT / "RawAssets" / group / f"{name}.glb"
            dest = f"/Game/Assets/{group}/{name}"
            paths = import_assets.import_file(str(glb), dest, name)
            asset_path = (catalog.arch if group == "Architecture" else catalog.vehicles)[name]
            mesh = unreal.load_asset(asset_path)
            if not paths or not isinstance(mesh, unreal.StaticMesh):
                raise RuntimeError(f"No reimported mesh for {name} at {asset_path}: {paths}")
            import_assets.bind_pbr_materials_to_mesh(mesh, mis)
            if group == "Vehicles":
                settings = mesh.get_editor_property("nanite_settings")
                settings.set_editor_property("enabled", False)
                mesh.set_editor_property("nanite_settings", settings)
            unreal.EditorAssetLibrary.save_loaded_asset(mesh, False)
            unreal.log(f"[CodexReview] Reimported {name} ({len(paths)} import paths) at {mesh.get_path_name()}")


if __name__ == "__main__":
    build_water_and_atmosphere.main()
    import_assets.build_building_glass_master_material()
    set_material_parameters()
    reimport_changed_meshes()
    build_world.main()
    unreal.log("[CodexReview] Source assets and review map rebuilt")
