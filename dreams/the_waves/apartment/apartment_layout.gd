class_name ApartmentLayout
extends RefCounted

## Shared metres. The room origin is at the top of the carpet.
const FLOOR := 18.0
const HEIGHT := 3.0
const HALF_WIDTH := 3.0
const WINDOW_SILL := 0.08
const WINDOW_TOP := 2.92
const SURGE := FLOOR + 0.93
const SPAWN := Vector3(0.22, FLOOR + 0.91, -1.26)
const LOOK_FRONT := -PI / 2.0
const LOOK_OCEAN := 0.0
const LOOK_HIGHWAY := PI
const WALLS := [Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
const WINDOW_NAMES := ["FrontResidential", "LeftOcean", "RightHighway"]


static func world_to_room(point: Vector3) -> Vector3:
	return point - Vector3.UP * FLOOR


static func excludes_water(point: Vector3) -> bool:
	var local := world_to_room(point)
	return absf(local.x) < HALF_WIDTH and absf(local.z) < HALF_WIDTH \
		and local.y > -0.08 and local.y < HEIGHT + 0.08
