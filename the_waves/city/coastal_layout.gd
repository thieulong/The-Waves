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
const ARTERIAL_NS_WEST := [-113.0, -54.0]
const ARTERIAL_NS_EAST := [79.0, 159.0]
const ARTERIAL_EW := [-842.0, -515.0, -370.0, 470.0]
const BRIDGE_ZS := [-515.0, -438.0]

# x, z, height above ground. The lower waterfront opening spans roughly x=-100 to +50.
const COASTAL_TOWERS := [
	# West harbour & waterfront CBD cluster
	Vector3(-232, -882, 92), Vector3(-216, -862, 68), Vector3(-196, -892, 134),
	Vector3(-174, -874, 156), Vector3(-156, -861, 88), Vector3(-133, -891, 178),
	Vector3(-114, -856, 112), Vector3(-206, -808, 124), Vector3(-164, -794, 146),
	Vector3(-132, -782, 104), Vector3(-188, -736, 118), Vector3(-142, -714, 132),
	# East financial & HK/SG waterfront skyline cluster
	Vector3(63, -866, 74), Vector3(88, -890, 136), Vector3(106, -864, 98),
	Vector3(153, -885, 188), Vector3(188, -853, 86), Vector3(211, -890, 126),
	Vector3(240, -868, 162), Vector3(268, -888, 118), Vector3(296, -866, 84),
	Vector3(326, -884, 68), Vector3(68, -792, 112), Vector3(104, -778, 154),
	Vector3(158, -796, 128), Vector3(184, -772, 168), Vector3(226, -786, 136),
	Vector3(96, -708, 142), Vector3(164, -694, 164), Vector3(198, -712, 122),
]


static func river_section(z: float) -> Vector2:
	var u: float = clampf((z - RIVER_PROFILE.y) / RIVER_PROFILE.z, 0.0, 1.0)
	return Vector2(RIVER_PROFILE.x - RIVER_PROFILE.w * sin(PI * u),
		15.0 + 13.0 * pow(sin(PI * u), 2.0))


static func river_bank(z: float, side: float) -> float:
	var section: Vector2 = river_section(z)
	return section.x + side * section.y
