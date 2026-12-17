class_name TsunamiEvent
extends RefCounted

## Distances and elevations in metres, time in simulated seconds, and heading
## in degrees clockwise from +Z towards +X. The lab reference is world XZ (0, 0).
const BIRTH_SECONDS := 3.0
const DEFAULTS := {
	"crest_height": 24.0, "surge_height": 17.0, "start_distance": 2000.0,
	"speed": 25.0, "width": 150.0, "leading_fraction": 0.53,
	"surge_duration": 28.0, "recession_duration": 90.0, "heading_degrees": 0.0,
}

var crest_height: float = DEFAULTS.crest_height
var surge_height: float = DEFAULTS.surge_height
var start_distance: float = DEFAULTS.start_distance
var speed: float = DEFAULTS.speed
var width: float = DEFAULTS.width
var leading_fraction: float = DEFAULTS.leading_fraction
var surge_duration: float = DEFAULTS.surge_duration
var recession_duration: float = DEFAULTS.recession_duration
var heading_degrees: float = DEFAULTS.heading_degrees
var start_time: float = 0.0
var active: bool = false
var river_profile := Vector4.ZERO


func reset_parameters() -> void:
	for property: String in DEFAULTS:
		set(property, DEFAULTS[property])


func direction() -> Vector2:
	var angle: float = deg_to_rad(heading_degrees)
	return Vector2(sin(angle), cos(angle))


func shape_parameters() -> Vector4:
	return Vector4(crest_height, surge_height, width * leading_fraction, width * (1.0 - leading_fraction))


func timing_parameters() -> Vector4:
	return Vector4(start_time, start_distance, speed, surge_duration)


func routed_point(point: Vector2) -> Vector2:
	if river_profile.z <= 0.0 or point.y <= river_profile.y or point.y >= river_profile.y + river_profile.z:
		return point
	var reach: float = point.y - river_profile.y
	var phase: float = PI * reach / river_profile.z
	var s: float = sin(phase)
	var across: float = point.x - (river_profile.x - river_profile.w * s)
	var width: float = 15.0 + 13.0 * s * s
	var influence: float = (1.0 - smoothstep(width - 5.0, width + 52.0, absf(across))) \
		* smoothstep(0.0, 65.0, reach) * (1.0 - smoothstep(river_profile.z - 63.0, river_profile.z, reach))
	# Second-order arc length of the sinusoidal channel. The cross-channel
	# offset leaves an oblique arrival across the moored hull.
	var grade: float = PI * river_profile.w / river_profile.z
	var path: float = reach + grade * grade * 0.25 * (
		reach + river_profile.z * sin(2.0 * phase) / TAU)
	var cross_grade: float = 0.42 + grade * cos(phase)
	return point.lerp(Vector2(river_profile.x, river_profile.y + path + across * cross_grade), influence)


func signed_distance(position_xz: Vector2, seconds: float) -> float:
	position_xz = routed_point(position_xz)
	var forward: Vector2 = direction()
	var cross: Vector2 = Vector2(forward.y, -forward.x)
	var lateral: float = cross.dot(position_xz)
	var bend: float = 16.0 * sin(lateral * 0.012) + 6.0 * sin(lateral * 0.031)
	return forward.dot(position_xz) - bend + start_distance - speed * (seconds - start_time)


func phase_at(position_xz: Vector2, seconds: float) -> String:
	if not active or seconds < start_time:
		return "Ordinary ocean"
	var distance: float = signed_distance(position_xz, seconds)
	var shape: Vector4 = shape_parameters()
	if distance > shape.z:
		return "Approach"
	if distance > 0.0:
		return "Leading rise"
	var wake: float = -distance - shape.w
	if wake < 0.0:
		return "Crest passing"
	if wake < speed * surge_duration:
		return "Sustained surge"
	if wake < speed * (surge_duration + recession_duration):
		return "Recession"
	return "Ordinary ocean restored"


## Returns displacement, X/Z gradients, and Eulerian vertical velocity.
func sample(position_xz: Vector2, seconds: float) -> Vector4:
	var routed: Vector2 = routed_point(position_xz)
	var value: Vector4 = sample_profile(routed, seconds)
	if routed != position_xz:
		var across: Vector2 = (routed_point(position_xz + Vector2(0.125, 0.0))
			- routed_point(position_xz - Vector2(0.125, 0.0))) * 4.0
		var along: Vector2 = (routed_point(position_xz + Vector2(0.0, 0.125))
			- routed_point(position_xz - Vector2(0.0, 0.125))) * 4.0
		var gradient := Vector2(value.y, value.z)
		value.y = gradient.dot(across)
		value.z = gradient.dot(along)
	return value


func local_direction(position_xz: Vector2, seconds: float) -> Vector2:
	var x: float = signed_distance(position_xz + Vector2.RIGHT, seconds) - signed_distance(position_xz - Vector2.RIGHT, seconds)
	var z: float = signed_distance(position_xz + Vector2.DOWN, seconds) - signed_distance(position_xz - Vector2.DOWN, seconds)
	return Vector2(x, z).normalized()


## Bounded transport estimate for local interaction and shading. Metres per
## second, with no feedback into the calibrated height field.
func transport_at(point: Vector2, seconds: float, event_height: float) -> Vector2:
	if not active or event_height < 0.004:
		return Vector2.ZERO
	var forward: Vector2 = direction()
	var cross := Vector2(forward.y, -forward.x)
	var lateral: float = cross.dot(point)
	var crest_grade: float = 0.192 * cos(lateral * 0.012) + 0.186 * cos(lateral * 0.031)
	var heading: Vector2 = (forward - cross * crest_grade).normalized()
	var river: float = 0.0
	var center_flow: float = 1.0
	var rest_depth: float = 12.0
	if river_profile.z > 0.0:
		var reach: float = point.y - river_profile.y
		var phase: float = PI * clampf(reach / river_profile.z, 0.0, 1.0)
		var s: float = sin(phase)
		var width: float = 15.0 + 13.0 * s * s
		var across: float = absf(point.x - river_profile.x + river_profile.w * s)
		river = (1.0 - smoothstep(width - 3.0, width + 6.0, across)) \
			* smoothstep(0.0, 38.0, reach) * (1.0 - smoothstep(river_profile.z - 35.0, river_profile.z, reach))
		var tangent := Vector2(-PI * river_profile.w / river_profile.z * cos(phase), 1.0)
		heading = heading.lerp(tangent.normalized(), river * 0.82).normalized()
		center_flow = 1.0 - smoothstep(width * 0.36, width, across) * river * 0.58
		rest_depth = lerpf(12.0, 7.5, river)
	var elapsed: float = -signed_distance(point, seconds) / speed
	var shoulder_time: float = shape_parameters().w / speed
	var hold_end: float = shoulder_time + surge_duration
	var transport: float = lerpf(1.0, 0.57, smoothstep(-0.7, shoulder_time + 3.0, elapsed))
	transport = lerpf(transport, -0.30, smoothstep(hold_end - 4.0, hold_end + 22.0, elapsed))
	var velocity: float = 1.25 * (sqrt(9.81 * (rest_depth + event_height)) - sqrt(9.81 * rest_depth))
	return heading * velocity * transport * center_flow


func sample_profile(position_xz: Vector2, seconds: float) -> Vector4:
	var age: float = seconds - start_time
	if not active or age <= 0.0:
		return Vector4.ZERO
	var shape: Vector4 = shape_parameters()
	var forward: Vector2 = direction()
	var cross: Vector2 = Vector2(forward.y, -forward.x)
	var lateral: float = cross.dot(position_xz)
	var peak: float = shape.x + (shape.x - shape.y) * (0.17 * sin(lateral * 0.009)
		+ 0.08 * sin(lateral * 0.021))
	var peak_slope: float = (shape.x - shape.y) * (0.00153 * cos(lateral * 0.009)
		+ 0.00168 * cos(lateral * 0.021))
	var bend: float = 16.0 * sin(lateral * 0.012) + 6.0 * sin(lateral * 0.031)
	var behind: float = bend - forward.dot(position_xz) - start_distance + speed * age
	var hold_end: float = shape.w + speed * surge_duration
	var height: float
	var derivative: float
	var lateral_derivative: float = 0.0
	if behind < 0.0:
		var rise: Vector2 = ramp(-behind, shape.z)
		height = peak * (1.0 - rise.x)
		derivative = peak * rise.y
		lateral_derivative = peak_slope * (1.0 - rise.x)
	elif behind < shape.w:
		var shoulder: Vector2 = ramp(behind, shape.w)
		height = lerpf(peak, shape.y, shoulder.x)
		derivative = (shape.y - peak) * shoulder.y
		lateral_derivative = peak_slope * (1.0 - shoulder.x)
	else:
		var fall: Vector2 = ramp(behind - hold_end, speed * recession_duration)
		height = shape.y * (1.0 - fall.x)
		derivative = -shape.y * fall.y

	var birth: Vector2 = ramp(age, BIRTH_SECONDS)
	var bend_slope: float = 0.192 * cos(lateral * 0.012) + 0.186 * cos(lateral * 0.031)
	var gradient: Vector2 = birth.x * (derivative * (bend_slope * cross - forward) + lateral_derivative * cross)
	return Vector4(height * birth.x, gradient.x, gradient.y,
		derivative * birth.x * speed + height * birth.y)


func ramp(distance: float, span: float) -> Vector2:
	var u: float = clampf(distance / span, 0.0, 1.0)
	return Vector2(u * u * (3.0 - 2.0 * u), 6.0 * u * (1.0 - u) / span)
