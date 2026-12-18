class_name OceanState
extends Node

## Metres and seconds. Position parameters use world X/Z; wave speed is deep-water dispersion.
signal settings_changed
signal time_changed
signal event_changed

enum WeatherMode { CLEAR = 0, RAINY = 1, WINDY = 2, SEVERE = 3 }

@export var sea_level: float = 0.0
@export var default_surge_height: float = 17.0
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
const OFFSHORE_WAVELENGTHS := Vector2(108.0, 176.0)
const OFFSHORE_AMPLITUDES := Vector2(0.38, 0.24)
const OFFSHORE_HEADINGS := [Vector2(0.342020, 0.939693), Vector2(-0.573576, 0.819152)]

var sim_time: float = 0.0
var paused: bool = false
var playback_speed: float = 1.0
var tsunami := TsunamiEvent.new()
var event_preset: Dictionary = {}
var default_wind: float = DEFAULT_WIND
var default_cloud: float = DEFAULT_CLOUD
var rain: float = 0.38
var wind: float = DEFAULT_WIND
var swell: float = DEFAULT_SWELL
var clarity: float = DEFAULT_CLARITY
var cloud: float = DEFAULT_CLOUD
var time_of_day: float = 18.25
var weather_mode: int = WeatherMode.RAINY
var sky_clarity: float = 0.65
var wind_strength: float = 0.45
var rain_intensity: float = 0.38
var siren_enabled: bool = true
var daylight_factor: float = 0.18
var lightning_flash: float = 0.0
var sheltered_swell := Vector4.ZERO
var directions: PackedVector2Array = []
var wave_numbers: Vector4
var frequencies: Vector4


func _ready() -> void:
	tsunami.surge_height = default_surge_height
	for index: int in range(4):
		directions.append(Vector2.from_angle(deg_to_rad(headings_degrees[index])))
		wave_numbers[index] = TAU / maxf(wavelengths[index], 0.05)
		frequencies[index] = sqrt(9.81 * wave_numbers[index])


func _physics_process(delta: float) -> void:
	if not paused:
		sim_time += delta * playback_speed
		time_changed.emit()


func trigger_tsunami() -> void:
	if not tsunami.active:
		tsunami.start_time = sim_time
		tsunami.active = true
		event_changed.emit()


func reset_event() -> void:
	tsunami.active = false
	tsunami.start_time = 0.0
	sim_time = 0.0
	paused = false
	playback_speed = 1.0
	event_changed.emit()
	time_changed.emit()


func set_event_preset(preset: Dictionary) -> void:
	event_preset = preset.duplicate()
	apply_event_defaults()


func apply_event_defaults() -> void:
	tsunami.reset_parameters()
	tsunami.surge_height = default_surge_height
	for property: String in event_preset:
		tsunami.set(property, event_preset[property])


func reset() -> void:
	apply_event_defaults()
	reset_event()
	wind = default_wind
	swell = DEFAULT_SWELL
	clarity = DEFAULT_CLARITY
	cloud = default_cloud
	lightning_flash = 0.0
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


## Returns absolute elevation, d(height)/dx and d(height)/dz.
## The event adds no horizontal current.
func surface_at(position_xz: Vector2, seconds: float) -> Vector3:
	var result: Vector4 = surface_and_velocity_at(position_xz, seconds)
	return Vector3(result.x, result.y, result.z)


func vertical_velocity_at(position_xz: Vector2, seconds: float) -> float:
	return surface_and_velocity_at(position_xz, seconds).w


func horizontal_flow_at(position_xz: Vector2, seconds: float) -> Vector2:
	if not tsunami.active:
		return Vector2.ZERO
	return tsunami.transport_at(position_xz, seconds, tsunami.sample(position_xz, seconds).x)


func surface_and_velocity_at(position_xz: Vector2, seconds: float) -> Vector4:
	var surface := Vector4(sea_level, 0.0, 0.0, 0.0)
	var radius: float = position_xz.length()
	var radial_direction: Vector2 = position_xz / maxf(radius, 0.001)
	var inlet_offset: Vector2 = position_xz - Vector2(sheltered_swell.x, sheltered_swell.y)
	var inlet_radius: float = inlet_offset.length()
	var inlet_blend: float = clampf((inlet_radius - 42.0) / 51.0, 0.0, 1.0)
	var inlet_weight: float = sheltered_swell.z * (1.0 - inlet_blend * inlet_blend * (3.0 - 2.0 * inlet_blend))
	var inlet_gradient: Vector2 = -6.0 * inlet_blend * (1.0 - inlet_blend) / 51.0 \
		* sheltered_swell.z * inlet_offset / maxf(inlet_radius, 0.001)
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
		weight += inlet_weight
		var gradient: Vector2 = amplitude * (weight * slope * wave_numbers[index] * directions[index]
			+ shape * (weight_slope * radial_direction + inlet_gradient))
		surface.x += amplitude * weight * shape
		surface.y += gradient.x
		surface.z += gradient.y
		surface.w -= amplitude * weight * slope * frequencies[index]
	if tsunami.river_profile.z > 0.0 and position_xz.y < tsunami.river_profile.y:
		var offshore: float = clampf((tsunami.river_profile.y - position_xz.y) / 325.0, 0.0, 1.0)
		var weight: float = offshore * offshore * (3.0 - 2.0 * offshore)
		var weight_gradient: float = -6.0 * offshore * (1.0 - offshore) / 325.0
		for index: int in range(2):
			var k: float = TAU / OFFSHORE_WAVELENGTHS[index]
			var angular_speed: float = sqrt(9.81 * k)
			var heading: Vector2 = OFFSHORE_HEADINGS[index]
			var phase: float = heading.dot(position_xz) * k - angular_speed * seconds + index * 2.3
			var amplitude: float = OFFSHORE_AMPLITUDES[index] * swell
			var lift: float = amplitude * sin(phase)
			var slope: float = amplitude * weight * cos(phase)
			surface += Vector4(lift * weight, slope * k * heading.x,
				slope * k * heading.y + lift * weight_gradient, -slope * angular_speed)
	return surface + tsunami.sample(position_xz, seconds)
