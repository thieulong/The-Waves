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
const MOORING_RESERVATION := Vector2(-319.0, -603.0)
const SHIP_CENTER := Vector2(-332.0, -603.0)

const SHIP_YAW := -0.22
const RIVER_PROFILE := Vector4(-282.0, COAST_Z, RIVER_INLAND_Z - COAST_Z, 65.0)


static func river_section(z: float) -> Vector2:
	var u: float = clampf((z - RIVER_PROFILE.y) / RIVER_PROFILE.z, 0.0, 1.0)
	return Vector2(RIVER_PROFILE.x - RIVER_PROFILE.w * sin(PI * u),
		15.0 + 13.0 * pow(sin(PI * u), 2.0))
