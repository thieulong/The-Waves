"""Import the three new vehicle bodies without replacing the level."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import unreal as u
import rebuild_review_assets as review
review.CHANGED_MESHES.pop('Architecture')
review.reimport_changed_meshes()
for suffix in ['Navy','Silver','White']:
    mat=u.load_asset('/Game/Materials/MI_CarPaint_'+suffix)
    for key,value in [('PaintVariation',.35),('Metallic',.41),('Roughness',.235)]:
        assert u.MaterialEditingLibrary.set_material_instance_scalar_parameter_value(mat,key,value)
    assert u.EditorAssetLibrary.save_loaded_asset(mat,False)
editor=u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
opt=u.StaticMeshReductionOptions()
opt.set_editor_property("auto_compute_lod_screen_size",False)
levels=[]
for ratio,size in [(1.,1.),(.38,.16),(.12,.068),(.045,.028)]:
    level=u.StaticMeshReductionSettings()
    level.percent_triangles=ratio
    level.screen_size=size
    levels.append(level)
opt.reduction_settings=levels
for name in review.CHANGED_MESHES['Vehicles']:
    mesh=u.load_asset(review.build_world.ManifestCatalog().vehicles[name])
    assert editor.set_lods(mesh,opt)==4
    assert u.EditorAssetLibrary.save_loaded_asset(mesh,False)
    u.log(f'Fleet {name} LODs {list(editor.get_lod_screen_sizes(mesh))}')
u.log('Fleet reimport complete')
import district_pass
