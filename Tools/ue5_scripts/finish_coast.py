from pathlib import Path
import sys
import unreal

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rebuild_review_assets as review

review.import_assets.build_building_glass_master_material()
review.set_material_parameters()
review.build_world.main()
unreal.log("Coastal detail complete")
