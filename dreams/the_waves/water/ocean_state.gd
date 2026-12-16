class_name OceanState
extends Node

## Metres and seconds. Position parameters use world X/Z; wave speed is deep-water dispersion.
signal settings_changed
signal time_changed

@export var sea_level: float = 0.0
@export var wavelengths := Vector4(48.0, 27.0, 15.0, 8.5)
@export var amplitudes := Vector4(0.39, 0.23, 0.13, 0.07)
@export var headings_degrees := Vector4(57.0, 104.0, 29.0, 144.0)
@export var steepness := Vector4(0.72, 0.42, 0.34, 0.18)

const DETAIL_FADE_START := Vector4(170.0, 135.0, 90.0, 56.0)
const DETAIL_FADE_END := Vector4(370.0, 280.0, 190.0, 125.0)
const PHASES := Vector4(0.72, 2.6, 4.2, 1.6)
const DEFAULT_WIND := 0.55
const DEFAULT_SWELL := 1.0
const DEFAULT_CLARITY := 0.72
const DEFAULT_CLOUD := 0.72

var sim_time: float = 0.0
var paused: bool = false
var wind: float = DEFAULT_WIND
var swell: float = DEFAULT_SWELL
var clarity: float = DEFAULT_CLARITY
var cloud: float = DEFAULT_CLOUD
var directions: PackedVector2Array = []
var wave_numbers: Vector4
var frequencies: Vector4


func _ready() -> void:
	for index: int in range(4):
		directions.append(Vector2.from_angle(deg_to_rad(headings_degrees[index])))
		wave_numbers[index] = TAU / maxf(wavelengths[index], 0.05)
		frequencies[index] = sqrt(9.81 * wave_numbers[index])


func _physics_process(delta: float) -> void:
	if not paused:
		sim_time += delta
		time_changed.emit()


func reset() -> void:
	sim_time = 0.0
	paused = false
	wind = DEFAULT_WIND
	swell = DEFAULT_SWELL
	clarity = DEFAULT_CLARITY
	cloud = DEFAULT_CLOUD
	settings_changed.emit()
	time_changed.emit()


## Displacement is vertical, so no horizontal inversion is needed.
func displacement_at(position_xz: Vector2, seconds: float) -> Vector3:
	return Vector3(0.0, surface_at(position_xz, seconds).x - sea_level, 0.0)


func elevation_at(position_xz: Vector2, seconds: float) -> float:
	return surface_at(position_xz, seconds).x


func normal_at(position_xz: Vector2, seconds: float) -> Vector3:
	var surface := surface_at(position_xz, seconds)
	return Vector3(-surface.y, 1.0, -surface.z).normalized()


## Returns elevation, d(height)/dx and d(height)/dz. A future velocity query
## can differentiate the same phases in time; this surface has no horizontal current.
func surface_at(position_xz: Vector2, seconds: float) -> Vector3:
	var surface := Vector3(sea_level, 0.0, 0.0)
	var radius: float = position_xz.length()
	var radial_direction: Vector2 = position_xz / maxf(radius, 0.001)
	for index: int in range(4):
		var phase: float = wave_numbers[index] * directions[index].dot(position_xz) \
			- frequencies[index] * seconds + PHASES[index]
		var amplitude: float = amplitudes[index] * swell
		var shape: float = sin(phase) - 0.25 * steepness[index] * cos(2.0 * phase)
		var slope: float = cos(phase) + 0.5 * steepness[index] * sin(2.0 * phase)
		var span: float = DETAIL_FADE_END[index] - DETAIL_FADE_START[index]
		var blend: float = clampf((radius - DETAIL_FADE_START[index]) / span, 0.0, 1.0)
		var weight: float = 1.0 - blend * blend * (3.0 - 2.0 * blend)
		var weight_slope: float = -6.0 * blend * (1.0 - blend) / span
		var gradient: Vector2 = amplitude * (weight * slope * wave_numbers[index] * directions[index]
			+ weight_slope * shape * radial_direction)
		surface.x += amplitude * weight * shape
		surface.y += gradient.x
		surface.z += gradient.y
	return surface
