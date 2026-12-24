"""Migrate the Stage 4 map to the waterfront layout. Run once on the original map."""
import unreal as u
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_world as w
import build_water_and_atmosphere as water

level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assert level.load_level('/Game/Maps/TheWaves_Main')
import re
for a in actors.get_all_level_actors():
    name=a.get_actor_label()
    if name.startswith(('RiverWestLand_', 'RiverEastLand_', 'QuayWest_', 'QuayEast_', 'CoastalCrownSign_', 'CBD_Billboard_', 'CBD_RoofSign_')):
        assert actors.destroy_actor(a)
    elif name.startswith(('Landing_', 'Bollard_')):
        if int(name.split('_')[2]) not in (10,28,49,55):
            assert actors.destroy_actor(a)
    elif name.startswith(('CBD_Skyscraper_', 'CoastalTower_')):
        i=int(name.split('_')[-1])
        pos=a.get_actor_location()
        if name.startswith('CBD'):
            pos.y=100*(-806+46*(i//11))
        else:
            pos.x=100*(-201+41*(i%15))
            pos.y=100*(-890+39*(i//15))
        a.set_actor_location(pos,False,False)
    elif name=='Arterial_EW_-515':
        pos=a.get_actor_location()
        pos.x=7000
        a.set_actor_location(pos,False,False)
        s=a.get_actor_scale3d()
        s.x*=560/620
        a.set_actor_scale3d(s)

mel=u.MaterialEditingLibrary
lib=u.EditorAssetLibrary
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
for path in (root/'RawAssets/harbour_materials.txt').read_text().split():
    m=u.load_asset(path)
    if isinstance(m,u.Material):
        m.set_editor_property('used_with_nanite',True)
        mel.recompile_material(m)
        assert lib.save_loaded_asset(m,False)
    else:
        u.log('Harbour inspect '+str(m))
mat=water.create_or_replace_asset('M_Estuary','/Game/Maritime',u.Material,u.MaterialFactoryNew())
mat.set_editor_property('two_sided',True)
rgb=mel.create_material_expression(mat,u.MaterialExpressionVertexColor,-850,-100)
wp=mel.create_material_expression(mat,u.MaterialExpressionWorldPosition,-850,210)
base=water.make_custom(mat,'Shore grain',"""
float3 p=P.xyz*.01;
float3 a=frac(floor(p*14.)*.1031);
a+=dot(a,a.yzx+33.33);
float grain=frac((a.x+a.y)*a.z);
float streak=sin(p.x*3.+sin(p.y*4.))*cos(p.y*6.+p.z*2.);
return Tint.rgb*(.81+.34*grain+.09*streak)*lerp(.48,1.,smoothstep(.08,.9,p.z));
""",['Tint','P'],u.CustomMaterialOutputType.CMOT_FLOAT3,-400,-160)
mel.connect_material_expressions(rgb,"",base,"Tint")
mel.connect_material_expressions(wp,"",base,"P")
mel.connect_material_property(base,"",u.MaterialProperty.MP_BASE_COLOR)
rough=mel.create_material_expression(mat,u.MaterialExpressionConstant,-400,240)
rough.set_editor_property('r',.84)
mel.connect_material_property(rough,'',u.MaterialProperty.MP_ROUGHNESS)
mel.recompile_material(mat)
water.save_asset('/Game/Maritime/M_Estuary')
assert level.save_current_level()
u.log('Harbour saved')
