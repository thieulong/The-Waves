class_name CoastalLayout
extends RefCounted

## Shared world-space layout. Northbound is +Z for the initial event.
const HIGHWAY_X := 18.0
const ROAD_HEIGHT := 2.65
const HIGHWAY_START := -351.0
const HIGHWAY_END := 452.0
const HIGHWAY_LENGTH := HIGHWAY_END - HIGHWAY_START
const HIGHWAY_WIDTH := 22.0
const GROUND_Y := 1.75
const STREET_Y := 1.87
const COAST_Z := -910.0
const RIVER_WEST := -297.0
const RIVER_EAST := -267.0
const RIVER_MOUTH_Z := COAST_Z
const RIVER_INLAND_Z := -381.0
const RESIDENTIAL_GREENS := [-10.0, 34.0]
const ROOF_ACCESS := Rect2(0.18, 1.28, 1.60, 2.24)
const ROOFTOP_DECK_Y := 33.89
const ROOFTOP_RESERVATION := Vector2(127.0, 105.0)
const SHIP_CENTER := Vector2(-396.0, -624.0)
const SHIP_YAW := -0.27
const MOORING_SIDE := -1.0
const RIVER_PROFILE := Vector4(-282.0, COAST_Z, RIVER_INLAND_Z - COAST_Z, 103.0)

# x, z, height above ground. The lower waterfront opening spans roughly x=-100 to +50.
const COASTAL_TOWERS := [
	Vector3(-216, -862, 53), Vector3(-190, -890, 108), Vector3(-156, -861, 62),
	Vector3(-133, -891, 171), Vector3(-111, -850, 86),
	Vector3(63, -866, 52), Vector3(88, -890, 119), Vector3(119, -864, 77),
	Vector3(153, -885, 184), Vector3(188, -853, 55), Vector3(211, -890, 96),
	Vector3(258, -869, 112), Vector3(291, -891, 68), Vector3(323, -862, 46),
]


static func river_section(z: float) -> Vector2:
	var u: float = clampf((z - RIVER_PROFILE.y) / RIVER_PROFILE.z, 0.0, 1.0)
	return Vector2(RIVER_PROFILE.x - RIVER_PROFILE.w * sin(PI * u),
		15.0 + 13.0 * pow(sin(PI * u), 2.0))


static func river_bank(z: float, side: float) -> float:
	var section: Vector2 = river_section(z)
	return section.x + side * section.y
