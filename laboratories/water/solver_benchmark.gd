extends SceneTree

const KERNEL: RDShaderFile = preload("res://laboratories/water/shallow_water.glsl")
const CITY := preload("res://dreams/the_waves/city/coastal_blockout.gd")
const DOMAIN_ORIGIN := Vector2(-461.0, -972.0)
const DOMAIN_WIDTH := 640.0
const GRAVITY := 9.81
const WALL := 1000.0
const GROUP_WIDTH := 8
const BATCH_STEPS := 96

var device: RenderingDevice
var shader: RID
var pipeline: RID
var failures: int
var boundaries: PackedFloat32Array
var coastal_obstacles: Array[Rect2] = []
var event := TsunamiEvent.new()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	device = RenderingServer.create_local_rendering_device()
	if device == null:
		printerr("A graphical RenderingDevice is required for this benchmark.")
		quit(1)
		return
	shader = device.shader_create_from_spirv(KERNEL.get_spirv())
	pipeline = device.compute_pipeline_create(shader)
	if not pipeline.is_valid():
		printerr("Compute shader did not create a Metal pipeline.")
		quit(1)
		return
	print("Driver %s, adapter %s" % [RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name()])
	for field: String in ApartmentLayout.event_preset():
		event.set(field, ApartmentLayout.event_preset()[field])
	event.active = true
	rasterize_city()
	verify_still_water()
	verify_bore()
	verify_obstacle()
	verify_boundary()
	exercise_coast(512, 218.0)
	exercise_coast(1024, 35.0)
	device.free_rid(pipeline)
	device.free_rid(shader)
	device.free()
	print("Shallow-water verification: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(1 if failures > 0 else 0)


func rasterize_city() -> void:
	var city := Node3D.new()
	city.set_script(CITY)
	root.add_child(city)
	for group: String in ["Concrete", "Distant"]:
		var models: MultiMesh = city.get_node(group).multimesh
		for index: int in range(models.instance_count):
			var frame: Transform3D = models.get_instance_transform(index)
			var dimensions: Vector3 = frame.basis.get_scale().abs()
			if dimensions.x < 4.0 or dimensions.z < 4.0 or dimensions.y < 5.0:
				continue
			var center := Vector2(frame.origin.x, frame.origin.z)
			var extent := Vector2(dimensions.x, dimensions.z)
			var footprint := Rect2(center - extent * 0.5, extent)
			if footprint.intersects(Rect2(DOMAIN_ORIGIN, Vector2.ONE * DOMAIN_WIDTH)):
				coastal_obstacles.append(footprint)
	city.free()
	print("Coastal domain overlays %d building footprints on the authored terrain and river." % coastal_obstacles.size())


func make_initial_grid(size: int, dx: float, shape: String) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(size * size * 4)
	for z: int in range(size):
		for x: int in range(size):
			var index: int = 4 * (size * z + x)
			var bed: float = 0.0
			var depth: float = 0.0
			match shape:
				"lake":
					bed = 0.9 * sin(x * 0.13) * cos(z * 0.16) + 0.8 * sin(z * 0.053)
					depth = maxf(0.0, 0.82 - bed)
				"bore", "obstacle":
					depth = 4.0 if z < size / 3 else 0.0
					if shape == "obstacle" and x in range(50, 78) and z in range(56, 62):
						bed = WALL
				"open":
					depth = 2.0
				"coast":
					var world: Vector2 = DOMAIN_ORIGIN + (Vector2(x, z) + Vector2(0.5, 0.5)) * dx
					if world.y < CoastalLayout.COAST_Z or world.x < -450.0:
						bed = -7.5
					elif world.y < CoastalLayout.RIVER_INLAND_Z and absf(
							world.x - CoastalLayout.river_section(world.y).x) < CoastalLayout.river_section(world.y).y:
						bed = -7.5
					else:
						bed = CoastalLayout.GROUND_Y
					depth = maxf(0.0, -bed)
			grid[index] = depth
			grid[index + 3] = bed
	if shape == "coast":
		for building: Rect2 in coastal_obstacles:
			var first := Vector2i(((building.position - DOMAIN_ORIGIN) / dx).floor()).max(Vector2i.ZERO)
			var last := Vector2i(((building.end - DOMAIN_ORIGIN) / dx).ceil()).min(Vector2i(size, size))
			for z: int in range(first.y, last.y):
				for x: int in range(first.x, last.x):
					var index: int = (size * z + x) * 4
					grid[index] = 0.0
					grid[index + 3] = WALL
	return grid


func uniform(storage: RID, binding: int) -> RDUniform:
	var result := RDUniform.new()
	result.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	result.binding = binding
	result.add_id(storage)
	return result


func integrate(initial: PackedFloat32Array, size: int, dx: float, dt: float,
		steps: int, condition: String, start_time: float = 0.0) -> Dictionary:
	var bytes := initial.to_byte_array()
	var first: RID = device.storage_buffer_create(bytes.size(), bytes)
	var second: RID = device.storage_buffer_create(bytes.size())
	var all_flux := PackedByteArray()
	all_flux.resize(size * 8)
	var flux: RID = device.storage_buffer_create(all_flux.size(), all_flux)
	var forward: RID = device.uniform_set_create([uniform(first, 0), uniform(second, 1), uniform(flux, 2)], shader, 0)
	var reverse: RID = device.uniform_set_create([uniform(second, 0), uniform(first, 1), uniform(flux, 2)], shader, 0)
	var params := PackedByteArray()
	params.resize(32)
	params.encode_s32(0, size)
	params.encode_s32(4, int(condition in ["open", "coast"]))
	params.encode_float(8, dt)
	params.encode_float(12, dx)
	params.encode_float(28, 0.027 if condition == "coast" else 0.0)
	var groups: int = ceili(float(size) / GROUP_WIDTH)
	var checkpoints: Array[Vector3] = []
	var checkpoint_period: int = maxi(BATCH_STEPS, roundi(1.0 / dt))
	var next_checkpoint: int = checkpoint_period
	var berth_cell := Vector2i(((CoastalLayout.SHIP_CENTER - DOMAIN_ORIGIN) / dx).floor())
	var berth_offset: int = (berth_cell.y * size + berth_cell.x) * 16
	var start: int = Time.get_ticks_usec()
	for block: int in range(0, steps, BATCH_STEPS):
		var pass_id: int = device.compute_list_begin()
		device.compute_list_bind_compute_pipeline(pass_id, pipeline)
		for step: int in range(block, mini(steps, block + BATCH_STEPS)):
			var age: float = start_time + step * dt
			var level: float = 0.0
			var speed: float = 0.0
			if condition == "open":
				level = 2.0 + 0.85 * smoothstep(0.0, 1.2, age)
				speed = 1.2 * smoothstep(0.0, 1.2, age)
			elif condition == "coast":
				level = event.sample_profile(Vector2(-282.0, DOMAIN_ORIGIN.y), age).x
				speed = 2.0 * (sqrt(GRAVITY * (7.5 + level)) - sqrt(GRAVITY * 7.5))
			params.encode_float(16, level)
			params.encode_float(20, speed)
			params.encode_float(24, 2.0 if condition == "open" else 0.0)
			device.compute_list_bind_uniform_set(pass_id, forward if step % 2 == 0 else reverse, 0)
			device.compute_list_set_push_constant(pass_id, params, params.size())
			device.compute_list_dispatch(pass_id, groups, groups, 1)
			device.compute_list_add_barrier(pass_id)
		device.compute_list_end()
		device.submit()
		device.sync()
		var completed: int = mini(steps, block + BATCH_STEPS)
		if condition == "coast" and completed >= next_checkpoint:
			var sample: PackedFloat32Array = device.buffer_get_data(
				first if completed % 2 == 0 else second, berth_offset, 16).to_float32_array()
			var level: float = sample[0] + sample[3]
			var speed: float = Vector2(sample[1], sample[2]).length() / maxf(sample[0], 0.001)
			checkpoints.append(Vector3(start_time + completed * dt, level, speed))
			next_checkpoint += checkpoint_period
	var compute_ms: float = (Time.get_ticks_usec() - start) / 1000.0
	var readback: int = Time.get_ticks_usec()
	var data: PackedFloat32Array = device.buffer_get_data(first if steps % 2 == 0 else second).to_float32_array()
	boundaries = device.buffer_get_data(flux).to_float32_array()
	var readback_ms: float = (Time.get_ticks_usec() - readback) / 1000.0
	for resource: RID in [forward, reverse, flux, first, second]:
		device.free_rid(resource)
	return {"water": data, "ms": compute_ms, "readback_ms": readback_ms,
		"bytes": bytes.size() * 2 + all_flux.size(), "checkpoints": checkpoints}


func statistics(initial: PackedFloat32Array, final: PackedFloat32Array, dx: float, dt: float) -> Dictionary:
	var mass_initial: float = 0.0
	var mass_final: float = 0.0
	var max_cfl: float = 0.0
	var max_speed: float = 0.0
	var valid: bool = true
	for index: int in range(0, final.size(), 4):
		var h: float = final[index]
		valid = valid and h >= 0.0 and is_finite(h) and is_finite(final[index + 1]) and is_finite(final[index + 2])
		mass_initial += initial[index]
		mass_final += h
		if h > 0.00004:
			var u: float = absf(final[index + 1]) / h
			var v: float = absf(final[index + 2]) / h
			max_cfl = maxf(max_cfl, (u + v + 2.0 * sqrt(GRAVITY * h)) * dt / dx)
			max_speed = maxf(max_speed, Vector2(u, v).length())
	var inflow: float = 0.0
	var outflow: float = 0.0
	for index: int in range(boundaries.size() / 2):
		inflow += boundaries[index]
		outflow += boundaries[index + boundaries.size() / 2]
	var delta: float = (mass_final - mass_initial) * dx * dx
	return {"mass_error": absf(delta - inflow - outflow) / maxf(1.0, absf(inflow) + absf(outflow) + mass_initial * dx * dx),
		"delta": delta, "in": inflow, "out": outflow, "cfl": max_cfl, "valid": valid, "speed": max_speed}


func verify_still_water() -> void:
	var initial: PackedFloat32Array = make_initial_grid(128, 1.25, "lake")
	var solved: Dictionary = integrate(initial, 128, 1.25, 0.025, 240, "closed")
	var final: PackedFloat32Array = solved.water
	var stats: Dictionary = statistics(initial, final, 1.25, 0.025)
	var drift: float = 0.0
	for index: int in range(0, final.size(), 4):
		drift = maxf(drift, absf(final[index] - initial[index]))
	check(stats.valid and drift < 0.0002 and stats.speed < 0.002,
		"lake at rest with dry banks, maximum depth drift %.7f m, speed %.7f m/s" % [drift, stats.speed])


func verify_bore() -> void:
	var previous_l1: float = INF
	for size: int in [128, 256]:
		var dx: float = 160.0 / size
		var dt: float = 0.017 * dx / 1.25
		var steps: int = roundi(4.25 / dt)
		var initial: PackedFloat32Array = make_initial_grid(size, dx, "bore")
		var solved: Dictionary = integrate(initial, size, dx, dt, steps, "closed")
		var final: PackedFloat32Array = solved.water
		var stats: Dictionary = statistics(initial, final, dx, dt)
		var front: float = 0.0
		var gate: float = floorf(size / 3.0) * dx
		var l1: float = 0.0
		for z: int in range(size):
			var depth: float = final[(z * size + size / 2) * 4]
			var at: float = (z + 0.5) * dx
			if depth > 0.04:
				front = at - gate
			var local: float = (at - gate) / (dt * steps)
			var analytic: float = pow(clampf((2.0 * sqrt(GRAVITY * 4.0) - local) / 3.0, 0.0, sqrt(GRAVITY * 4.0)), 2.0) / GRAVITY
			l1 += absf(depth - analytic) * dx
		var dry_tip: float = 2.0 * sqrt(GRAVITY * 4.0) * dt * steps
		var contour: float = dry_tip - 3.0 * sqrt(GRAVITY * 0.04) * dt * steps
		check(stats.valid and stats.mass_error < 0.0003 and absf(front - contour) < 12.0
				and stats.cfl < 0.5 and l1 < previous_l1,
			"dry-bed dam break %d², 4 cm contour %.2f m vs analytic %.2f m (dry tip %.2f m), depth L1 %.3f m², mass error %.6f, final CFL %.3f"
			% [size, front, contour, dry_tip, l1, stats.mass_error, stats.cfl])
		previous_l1 = l1


func verify_obstacle() -> void:
	var initial: PackedFloat32Array = make_initial_grid(128, 1.25, "obstacle")
	var result: Dictionary = integrate(initial, 128, 1.25, 0.017, 330, "closed")
	var water: PackedFloat32Array = result.water
	var stats: Dictionary = statistics(initial, water, 1.25, 0.017)
	var center: float = water[(68 * 128 + 64) * 4]
	var bypass: float = water[(68 * 128 + 37) * 4]
	var wall_depth: float = water[(58 * 128 + 64) * 4]
	check(stats.valid and stats.mass_error < 0.0003 and wall_depth == 0.0 and bypass > center + 0.10,
		"reflective obstacle, downstream depth %.3f m behind structure vs %.3f m on bypass" % [center, bypass])


func verify_boundary() -> void:
	var initial: PackedFloat32Array = make_initial_grid(48, 1.25, "open")
	var result: Dictionary = integrate(initial, 48, 1.25, 0.021, 540, "open")
	var stats: Dictionary = statistics(initial, result.water, 1.25, 0.021)
	check(stats.valid and stats.mass_error < 0.0003 and stats.in > 0.0 and stats.out < 0.0,
		"open boundaries, inflow %.2f m³, outflow %.2f m³, storage change %.2f m³, error %.7f"
		% [stats.in, -stats.out, stats.delta, stats.mass_error])


func exercise_coast(size: int, duration: float) -> void:
	var dx: float = DOMAIN_WIDTH / size
	var dt: float = dx * 0.0048
	var steps: int = roundi(duration / dt)
	var before: float = event.signed_distance(Vector2(-282.0, DOMAIN_ORIGIN.y), 0.0) / event.speed - 7.0
	var initial: PackedFloat32Array = make_initial_grid(size, dx, "coast")
	var result: Dictionary = integrate(initial, size, dx, dt, steps, "coast", before)
	var water: PackedFloat32Array = result.water
	var stats: Dictionary = statistics(initial, water, dx, dt)
	var cell := Vector2i(((CoastalLayout.SHIP_CENTER - DOMAIN_ORIGIN) / dx).floor())
	var at: int = (cell.y * size + cell.x) * 4
	var free_surface: float = water[at] + water[at + 3]
	var berth_flow := Vector2(water[at + 1], water[at + 2]) / maxf(water[at], 0.001)
	var signed_time: float = before + steps * dt
	var analytic: float = event.sample(CoastalLayout.SHIP_CENTER, signed_time).x
	var amortized: float = result.ms / steps
	var realtime: float = amortized / dt
	var peak := Vector3.ZERO
	var early: Vector3 = result.checkpoints[0]
	for reading: Vector3 in result.checkpoints:
		if reading.y > peak.y:
			peak = reading
		if reading.x < before + 35.0:
			early = reading
	check(stats.valid and stats.mass_error < 0.0005 and stats.cfl < 0.48 and peak.y > 10.0,
		"%d² coastal bend, dx %.3f m, dt %.4f s, final CFL %.3f, mass error %.7f, final berth %.2f m vs %.2f m analytic, flow %s m/s"
		% [size, dx, dt, stats.cfl, stats.mass_error, free_surface, analytic, berth_flow])
	print("Berth peak %.2f m at %.2f s; comparison sample %.2f m and %.2f m/s at %.2f s."
		% [peak.y, peak.x, early.y, early.z, early.x])
	print("Coast %d²: %.3f ms per step including submission/sync, %.1f ms per simulated second, readback %.2f ms, %.2f MiB buffers."
		% [size, amortized, realtime, result.readback_ms, result.bytes / 1048576.0])


func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1
