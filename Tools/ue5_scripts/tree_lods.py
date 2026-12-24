"""Generate screen-size LODs only on the four imported coastal trees."""
import unreal as u
editor = u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
opt = u.StaticMeshReductionOptions()
opt.set_editor_property("auto_compute_lod_screen_size", False)
levels = []
for fraction, size in [(1.,1.), (.32,.42), (.07,.18), (.015,.065)]:
    level = u.StaticMeshReductionSettings()
    level.percent_triangles = fraction
    level.screen_size = size
    levels.append(level)
opt.reduction_settings = levels
for name in ['island_tree_02','island_tree_01','island_tree_03','jacaranda_tree']:
    mesh = u.load_asset(f'/Game/Assets/CC0/vegetation/{name}/{name}_1k/StaticMeshes/{name}')
    count = editor.get_lod_count(mesh)
    u.log(f'TreeLab {name} initial={count}')
    if count==1:
        assert editor.set_lods(mesh,opt)==4
        assert u.EditorAssetLibrary.save_loaded_asset(mesh,False)
    u.log(f'TreeLab {name} sizes={list(editor.get_lod_screen_sizes(mesh))}')
u.log('TreeLab complete')
