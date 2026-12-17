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
const ROOF_ACCESS := Rect2(0.78, 4.05, 1.60, 2.24)
const ROOFTOP_DECK_Y := 33.89
const ROOFTOP_RESERVATION := Vector2(127.0, 105.0)
const MOORING_RESERVATION := Vector2(-271.0, -856.0)
const SHIP_CENTER := Vector2(-281.2, -856.0)
