"""Make local Nanite-compatible parents for the imported waterfront props."""
import unreal as u
import re
from pathlib import Path
lib=u.EditorAssetLibrary
mel=u.MaterialEditingLibrary
copies={}
def compatible(src):
    key=src.get_path_name()
    if key in copies:
        return copies[key]
    if key.startswith('/Game/Maritime/Harbour_'):
        return src
    target='/Game/Maritime/Harbour_'+src.get_name()
    dst=lib.load_asset(target) if lib.does_asset_exist(target) else lib.duplicate_asset(key,target)
    assert dst,key
    if isinstance(src,u.Material):
        dst.set_editor_property('used_with_nanite',True)
        mel.recompile_material(dst)
    else:
        mel.set_material_instance_parent(dst,compatible(src.get_editor_property('parent')))
    assert lib.save_loaded_asset(dst,False)
    copies[key]=dst
    u.log('Harbour parent '+key+' to '+target)
    return dst
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
for path in (root/'RawAssets/harbour_materials.txt').read_text().split():
    m=u.load_asset(path)
    if isinstance(m,u.MaterialInstanceConstant):
        mel.set_material_instance_parent(m,compatible(m.get_editor_property('parent')))
        assert lib.save_loaded_asset(m,False)
u.log('Harbour materials saved')
