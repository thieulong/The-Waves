"""Stage 6 map and water pass. Apply after rebuilding the Stage 5B city."""
import unreal as u
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_world as w
import build_water_and_atmosphere as water

level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assert level.load_level('/Game/Maps/TheWaves_Main')
import math
items={a.get_actor_label():a for a in actors.get_all_level_actors()}
for name,a in items.items():
    if name.startswith('Mainland_'):
        a.static_mesh_component.set_material(0,u.load_asset('/Game/Materials/MI_Facade_WarmConcrete'))
    elif name.startswith(('UrbanTree_', 'UrbanShrub_')):
        i=int(name.split('_')[1])
        if 16<=i<27 or i>=33:
            actors.destroy_actor(a)
    elif name.startswith(('Lawn_', 'Kowloon_Neon', 'Roof_ACMount_', 'ParkBench_')):
        actors.destroy_actor(a)
    elif name.startswith('Arterial_NS_'):
        p=a.get_actor_location()
        p.y=-60000
        a.set_actor_location(p,False,False)
        s=a.get_actor_scale3d()
        s.y=460
        a.set_actor_scale3d(s)
    elif name.startswith('KowloonTenement_'):
        i=int(name.split('_')[1])
        x=(-173,-125,-63,94,159,221,278,324,368)[i%9]
        y=-328+87*(i//9)+14*math.sin(i*4.6)
        p=a.get_actor_location()
        p.x=x*100
        p.y=y*100
        a.set_actor_location(p,False,False)
        a.set_actor_rotation(u.Rotator(roll=0,pitch=0,yaw=math.sin(i*3.7)*18),False)
    elif name.startswith(('CoastalTower_', 'CBD_Skyscraper_')):
        comp=a.static_mesh_component
        for k,slot in enumerate(comp.static_mesh.get_editor_property('static_materials')):
            n=str(slot.material_slot_name).lower()
            if 'lit' in n or 'emissive' in n:
                comp.set_material(k,u.load_asset('/Game/Materials/MI_LitInterior'+('Warm' if k%2 else 'Cool')))
# Match the plinth to actual mesh bounds, including the imported offset pivot.
plinth=items['Roof_AC_Plinth']
p=plinth.get_actor_location()
p.y=10700
p.z=3380
plinth.set_actor_location(p,False,False)
plinth.set_actor_scale3d(u.Vector(1.25,3.42,.44))
for i,y in enumerate((10622,10778)):
    unit=items['Roof_AC_0'+str(i+1)]
    unit.set_actor_rotation(u.Rotator(roll=0,pitch=0,yaw=-90),False)
    c,e=unit.get_actor_bounds(False)
    unit.set_actor_location(unit.get_actor_location()+u.Vector(12035-c.x,y-c.y,3411-c.z+e.z),False,False)
    for j,off in enumerate((-.35,.35)):
        w.spawn_box(f'Roof_ACMount_Post_{i}_{j}',(120.35,34.37,y*.01+off),(.44,.54,.13),
            u.load_asset('/Game/Materials/MI_ConcretePavement'),folder='Hero/Rooftop/Props',collision=False)
        w.spawn_box(f'Roof_ACMount_Tray_{i}_{j}',(120.35,34.57,y*.01+off),(.67,.085,.29),
            u.load_asset('/Game/Materials/MI_DarkMetalMullion'),folder='Hero/Rooftop/Props',collision=False)
        w.spawn_box(f'Roof_ACMount_{i}_{j}',(120.35,34.065,y*.01+off),(.84,.09,.15),
            u.load_asset('/Game/Materials/MI_DarkMetalMullion'),folder='Hero/Rooftop/Props',collision=False)
    c,e=unit.get_actor_bounds(False)
    u.log('Condenser base cm '+str(c.z-e.z))
    assert abs(c.z-e.z-3411)<.1 and abs(c.y-10700)+e.y<171
for key in ['CurtainWallGlass','Facade_BlueSteel','Facade_TealGlass','Facade_SilverOffice','LitInteriorWarm','LitInteriorCool']:
    m=u.load_asset('/Game/Materials/MI_'+key)
    lit=key.startswith('Lit')
    u.MaterialEditingLibrary.set_material_instance_scalar_parameter_value(m,'EmissiveStrength' if lit else 'WindowGridGlow',.085 if lit else .038)
    assert u.EditorAssetLibrary.save_loaded_asset(m,False)
water.build_ocean_material(u.load_asset('/Game/Water/MPC_TheWavesWater'))
assert level.save_current_level()
u.log('Street pass saved')
