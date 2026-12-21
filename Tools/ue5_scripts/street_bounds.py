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
for a in actors.get_all_level_actors():
    n=a.get_actor_label()
    if n.startswith(('Roof','Kowloon','UrbanTree','Arterial','CBD_Skyscraper','Street','Lawn','CoastalTower','Tenement')) or 'Rooftop' in str(a.get_folder_path()):
        p,e=a.get_actor_bounds(False)
        u.log('S6BOX '+n+' '+' '.join(str(round(x,1)) for x in (p.x,p.y,p.z,e.x,e.y,e.z)))
