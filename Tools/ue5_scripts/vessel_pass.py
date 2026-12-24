"""Rebuild the pinnace and its two ocean materials without respawning the city."""
import unreal as u
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_world as w
import build_water_and_atmosphere as water

level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assert level.load_level('/Game/Maps/TheWaves_Main')
ship=[a for a in actors.get_all_level_actors() if a.get_class().get_name()=='TheWavesTallShipActor']
assert len(ship)==1
for a in ship[0].get_attached_actors():
    assert actors.destroy_actor(a)
assert actors.destroy_actor(ship[0])

mpc=u.load_asset('/Game/Water/MPC_TheWavesWater')
import pinnace_materials
pinnace_materials.rebuild(mpc)
w.build_vessel(w.ManifestCatalog())
water.build_ocean_material(mpc)
water.build_breaking_spray_material(mpc)
water.build_ship_deck_wash_material(mpc)
# Sailcloth sewn in vertical bolts. Hold the yard edge fixed and let the
# lower reef move in gusts, driven by the same weather clock as the sea.
mat=water.create_or_replace_asset('M_Topsail','/Game/Maritime',u.Material,u.MaterialFactoryNew())
mat.set_editor_property('two_sided',True)
mel=u.MaterialEditingLibrary
uv=mel.create_material_expression(mat,u.MaterialExpressionTextureCoordinate,-850,-100)
cloth=water.make_custom(mat,'Sewn flax',"""
float fold=sin(UV.x*63.+UV.y*.7);
float seam=smoothstep(.449,.50,abs(frac(UV.x*10.)-.5));
float hem=1.-smoothstep(.012,.023,min(UV.y,1.-UV.y));
return float3(.68,.583,.43)*(.89+.06*fold-.23*seam-.25*hem-.13*UV.y);
""",['UV'],u.CustomMaterialOutputType.CMOT_FLOAT3,-400,-160)
mel.connect_material_expressions(uv,"",cloth,"UV")
mel.connect_material_property(cloth,"",u.MaterialProperty.MP_BASE_COLOR)
move=water.make_custom(mat,'Canvas gust',"""
float billow=UV.y*sin(3.141593*UV.x);
float a=(3.+Wind*16.)*billow;
return float3(a*.25*sin(T*1.6),a*sin(T*1.41+UV.x*3.2+UV.y*2.),a*.35*sin(T*2.8+UV.x*9.));
""",['UV','T','Wind'],u.CustomMaterialOutputType.CMOT_FLOAT3,-320,240)
mel.connect_material_expressions(uv,"",move,"UV")
mel.connect_material_expressions(water.make_mpc_param(mat,mpc,"Time",-850,160),"",move,"T")
mel.connect_material_expressions(water.make_mpc_param(mat,mpc,"WindStrength",-850,320),"",move,"Wind")
mel.connect_material_property(move,"",u.MaterialProperty.MP_WORLD_POSITION_OFFSET)
pinnace_materials.linen_light(mat,cloth,mpc)
mel.recompile_material(mat)
water.save_asset('/Game/Maritime/M_Topsail')
assert level.save_current_level()
u.log('Vessel pass saved')
