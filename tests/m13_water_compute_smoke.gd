extends SceneTree

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var ocean_state := OceanState.new()
	root.add_child(ocean_state)

	var fft := FFTOceanCompute.new()
	var foam := FoamAdvectionCompute.new()

	var city_img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	city_img.fill(Color(0.0, 0.0, 0.0))
	for y: int in range(20, 44):
		for x: int in range(20, 44):
			city_img.set_pixel(x, y, Color(0.85, 0.0, 0.0))

	if DisplayServer.get_name() == "headless":
		var fft_ok: bool = fft.configure(ocean_state)
		check(not fft_ok and not fft.available, "headless FFTOceanCompute falls back gracefully")
		fft.update(1.0, 0.55, 1.0, OceanState.WeatherMode.RAINY)
		fft.reset()
		fft.cleanup()
		fft.cleanup()

		var foam_ok: bool = foam.configure(ocean_state, city_img)
		check(not foam_ok and not foam.available, "headless FoamAdvectionCompute falls back gracefully")
		foam.update(1.0, 0.016, false, Vector3.ZERO, 0.0, 0.5)
		foam.reset()
		foam.cleanup()
		foam.cleanup()

		if failures == 0:
			print("PASS: m13 water compute smoke test (headless fallback)")
		quit(1 if failures > 0 else 0)
		return

	print("Graphics: %s / %s / %s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(),
	])

	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	check(rd != null, "main RenderingDevice is available in graphical mode")
	if rd == null:
		quit(1)
		return

	# 1. Configure FFT & Foam
	var fft_ok: bool = fft.configure(ocean_state)
	check(fft_ok and fft.available, "FFTOceanCompute configures on main RD")
	check(fft.displacement_texture != null and fft.displacement_texture.texture_rd_rid.is_valid(),
		"FFTOceanCompute exposes valid Texture2DRD displacement_texture")
	check(fft.normal_texture != null and fft.normal_texture.texture_rd_rid.is_valid(),
		"FFTOceanCompute exposes valid Texture2DRD normal_texture")

	var foam_ok: bool = foam.configure(ocean_state, city_img)
	check(foam_ok and foam.available, "FoamAdvectionCompute configures on main RD")
	check(foam.foam_texture != null and foam.foam_texture.texture_rd_rid.is_valid(),
		"FoamAdvectionCompute exposes valid Texture2DRD foam_texture")

	# Bind all three Texture2DRDs to a live canvas ShaderMaterial to verify zero-copy GPU sampling
	var preview_mat := ShaderMaterial.new()
	var preview_shader := Shader.new()
	preview_shader.code = """
shader_type canvas_item;
uniform sampler2D disp_tex;
uniform sampler2D norm_tex;
uniform sampler2D foam_tex;
void fragment() {
	vec4 d = texture(disp_tex, UV);
	vec4 n = texture(norm_tex, UV);
	vec4 f = texture(foam_tex, UV);
	COLOR = vec4(clamp(abs(d.g) + f.r, 0.0, 1.0), clamp(n.g, 0.0, 1.0), clamp(f.b + d.a, 0.0, 1.0), 1.0);
}
"""
	preview_mat.shader = preview_shader
	preview_mat.set_shader_parameter(&"disp_tex", fft.displacement_texture)
	preview_mat.set_shader_parameter(&"norm_tex", fft.normal_texture)
	preview_mat.set_shader_parameter(&"foam_tex", foam.foam_texture)
	var rect := ColorRect.new()
	rect.size = Vector2(256, 256)
	rect.material = preview_mat
	root.add_child(rect)

	# 2. Verify FFT displacement, normals, Jacobian foam, and time evolution
	fft.update(2.5, 0.75, 1.1, OceanState.WeatherMode.WINDY)
	await _wait_frames(2)
	var disp_t1: Image = _readback_rgbah(rd, fft.get_displacement_rid(), 256)
	var norm_t1: Image = _readback_rgbah(rd, fft.get_normal_rid(), 256)

	var stats_t1: Dictionary = _analyze_fft(disp_t1, norm_t1)
	print("FFT t=2.5 (WINDY): rms_dy=%.4f max_dy=%.4f max_dx=%.4f max_dz=%.4f max_jfoam=%.4f max_steep=%.4f min_ny=%.4f max_nlen_err=%.4f" % [
		stats_t1.rms_dy, stats_t1.max_dy, stats_t1.max_dx, stats_t1.max_dz,
		stats_t1.max_jfoam, stats_t1.max_steep, stats_t1.min_ny, stats_t1.max_nlen_err,
	])
	check(stats_t1.all_finite, "FFT displacement and normal textures are 100% finite")
	check(stats_t1.max_dy > 0.05 and stats_t1.max_dy < 8.0, "FFT vertical displacement is non-zero and physically bounded")
	check(stats_t1.max_dx > 0.02 and stats_t1.max_dz > 0.02, "FFT horizontal choppy displacement is non-zero")
	check(stats_t1.max_jfoam > 0.01 and stats_t1.max_jfoam <= 1.001, "FFT Jacobian whitecap foam is non-zero and in [0..1]")
	check(stats_t1.min_ny > 0.04 and stats_t1.max_nlen_err < 0.03, "FFT normals are upward-pointing and unit-length")
	check(stats_t1.max_steep > 0.02 and stats_t1.max_steep <= 1.001, "FFT steepness is non-zero and in [0..1]")

	fft.update(6.2, 0.75, 1.1, OceanState.WeatherMode.WINDY)
	await _wait_frames(2)
	var disp_t2: Image = _readback_rgbah(rd, fft.get_displacement_rid(), 256)
	var time_diff: float = _max_image_diff(disp_t1, disp_t2)
	check(time_diff > 0.05, "FFT displacement evolves cleanly over sim_time (diff=%.4f)" % time_diff)

	# 3. Verify wind / weather scaling
	fft.update(4.0, 0.25, 0.8, OceanState.WeatherMode.CLEAR)
	await _wait_frames(2)
	var stats_calm: Dictionary = _analyze_fft(
		_readback_rgbah(rd, fft.get_displacement_rid(), 256),
		_readback_rgbah(rd, fft.get_normal_rid(), 256)
	)
	fft.update(4.0, 1.25, 1.2, OceanState.WeatherMode.SEVERE)
	await _wait_frames(2)
	var stats_storm: Dictionary = _analyze_fft(
		_readback_rgbah(rd, fft.get_displacement_rid(), 256),
		_readback_rgbah(rd, fft.get_normal_rid(), 256)
	)
	print("FFT weather scaling: CLEAR rms_dy=%.4f vs SEVERE rms_dy=%.4f" % [stats_calm.rms_dy, stats_storm.rms_dy])
	check(stats_storm.rms_dy > stats_calm.rms_dy * 1.4, "FFT amplitude scales up cleanly with wind/swell/weather_mode")

	# 4. Verify deterministic FFT reset
	ocean_state.wind = OceanState.DEFAULT_WIND
	ocean_state.swell = OceanState.DEFAULT_SWELL
	ocean_state.weather_mode = OceanState.WeatherMode.RAINY
	fft.reset()
	await _wait_frames(2)
	var reset_a: Image = _readback_rgbah(rd, fft.get_displacement_rid(), 256)
	fft.update(12.3, 1.1, 1.3, OceanState.WeatherMode.SEVERE)
	await _wait_frames(1)
	fft.reset()
	await _wait_frames(2)
	var reset_b: Image = _readback_rgbah(rd, fft.get_displacement_rid(), 256)
	var reset_diff: float = _max_image_diff(reset_a, reset_b)
	check(reset_diff < 0.001, "FFTOceanCompute reset() is deterministic (diff=%.6f)" % reset_diff)

	# 5. Verify FoamAdvectionCompute injection (tsunami front + city + ship hull)
	ocean_state.sim_time = 0.0
	ocean_state.trigger_tsunami()
	# Place tsunami crest right over the harbor / city (-200..0 Z)
	var sim_t: float = (ocean_state.tsunami.start_distance - 200.0) / ocean_state.tsunami.speed
	for step: int in range(12):
		var vessel_pos := Vector3(-80.0 + float(step) * 1.8, 0.0, -160.0 + float(step) * 2.4)
		foam.update(sim_t + float(step) * 0.05, 0.05, false, vessel_pos, 0.35, 0.85)
		await process_frame
	await _wait_frames(1)
	var foam_active: Image = _readback_rgbah(rd, foam.get_active_foam_rid(), 512)
	var fstats: Dictionary = _analyze_foam(foam_active)
	print("Foam active: max_r=%.4f max_g=%.4f max_b=%.4f nonzero_r=%d nonzero_g=%d nonzero_b=%d" % [
		fstats.max_r, fstats.max_g, fstats.max_b, fstats.nonzero_r, fstats.nonzero_g, fstats.nonzero_b
	])
	check(fstats.all_finite and fstats.in_bounds, "FoamAdvectionCompute buffer is finite and bounded in [0..1]")
	check(fstats.max_r > 0.25 and fstats.nonzero_r > 100, "FoamAdvectionCompute injects non-zero surface foam (R)")
	check(fstats.max_g > 0.25 and fstats.nonzero_g > 100, "FoamAdvectionCompute injects non-zero turbulence/boil (G)")
	check(fstats.max_b > 0.20 and fstats.nonzero_b > 20, "FoamAdvectionCompute injects non-zero vessel wake trail (B)")

	# 6. Verify pause freeze
	for _i: int in range(5):
		foam.update(sim_t + 2.0, 0.1, true, Vector3(-50.0, 0.0, -100.0), 0.35, 1.0)
		await process_frame
	await _wait_frames(1)
	var foam_paused: Image = _readback_rgbah(rd, foam.get_active_foam_rid(), 512)
	var pause_diff: float = _max_image_diff(foam_active, foam_paused)
	check(pause_diff == 0.0, "FoamAdvectionCompute freezes completely when paused (diff=%.6f)" % pause_diff)

	# 7. Verify 8x playback large dt clamp stability
	foam.update(sim_t + 3.0, 0.40, false, Vector3(-40.0, 0.0, -90.0), 0.35, 0.9)
	await _wait_frames(2)
	var foam_8x: Image = _readback_rgbah(rd, foam.get_active_foam_rid(), 512)
	var fstats_8x: Dictionary = _analyze_foam(foam_8x)
	check(fstats_8x.all_finite and fstats_8x.in_bounds, "FoamAdvectionCompute stays finite and bounded under 8x dt")

	# 8. Verify foam reset clears to zero
	foam.reset()
	await _wait_frames(2)
	var foam_cleared: Image = _readback_rgbah(rd, foam.get_active_foam_rid(), 512)
	var fstats_clear: Dictionary = _analyze_foam(foam_cleared)
	check(fstats_clear.max_r == 0.0 and fstats_clear.max_g == 0.0 and fstats_clear.max_b == 0.0,
		"FoamAdvectionCompute reset() clears foam texture cleanly to 0")

	# 9. Measure per-frame dispatch timing (60 frames)
	var bench_frames: int = 60
	var total_dispatch_us: int = 0
	for frame_i: int in range(bench_frames):
		var t_frame: float = sim_t + float(frame_i) * 0.016
		var t0: int = Time.get_ticks_usec()
		fft.update(t_frame, 0.75, 1.0, OceanState.WeatherMode.RAINY)
		foam.update(t_frame, 0.016, false, Vector3(-60.0, 0.0, -140.0), 0.25, 0.4)
		total_dispatch_us += Time.get_ticks_usec() - t0
		await process_frame
	var avg_dispatch_ms: float = float(total_dispatch_us) / float(bench_frames) / 1000.0
	print("Compute dispatch timing (%d frames): avg=%.3f ms/frame" % [bench_frames, avg_dispatch_ms])
	check(avg_dispatch_ms < 1.5, "Combined FFT + Foam per-frame dispatch < 1.5 ms (actual=%.3f ms)" % avg_dispatch_ms)

	# 10. Clean teardown (including double-cleanup guard)
	rect.queue_free()
	await process_frame
	fft.cleanup()
	fft.cleanup()
	foam.cleanup()
	foam.cleanup()
	check(not fft.available and not foam.available, "cleanup() releases resources cleanly and guards double-free")

	if failures == 0:
		print("PASS: m13 water compute smoke test (Metal GPU)")
	quit(1 if failures > 0 else 0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _readback_rgbah(rd: RenderingDevice, tex_rid: RID, size: int) -> Image:
	var raw: PackedByteArray = rd.texture_get_data(tex_rid, 0)
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBAH, raw)


func _analyze_fft(disp: Image, norm: Image) -> Dictionary:
	var all_finite: bool = true
	var sum_sq_dy: float = 0.0
	var max_dy: float = 0.0
	var max_dx: float = 0.0
	var max_dz: float = 0.0
	var max_jfoam: float = 0.0
	var max_steep: float = 0.0
	var min_ny: float = 1.0
	var max_nlen_err: float = 0.0
	var w: int = disp.get_width()
	var h: int = disp.get_height()
	var samples: int = 0
	for y: int in range(0, h, 2):
		for x: int in range(0, w, 2):
			var d: Color = disp.get_pixel(x, y)
			var n: Color = norm.get_pixel(x, y)
			if not (is_finite(d.r) and is_finite(d.g) and is_finite(d.b) and is_finite(d.a)
					and is_finite(n.r) and is_finite(n.g) and is_finite(n.b) and is_finite(n.a)):
				all_finite = false
				continue
			sum_sq_dy += d.g * d.g
			max_dx = maxf(max_dx, absf(d.r))
			max_dy = maxf(max_dy, absf(d.g))
			max_dz = maxf(max_dz, absf(d.b))
			max_jfoam = maxf(max_jfoam, d.a)
			max_steep = maxf(max_steep, n.a)
			min_ny = minf(min_ny, n.g)
			var nlen: float = Vector3(n.r, n.g, n.b).length()
			max_nlen_err = maxf(max_nlen_err, absf(nlen - 1.0))
			samples += 1
	return {
		"all_finite": all_finite,
		"rms_dy": sqrt(sum_sq_dy / maxf(float(samples), 1.0)),
		"max_dx": max_dx,
		"max_dy": max_dy,
		"max_dz": max_dz,
		"max_jfoam": max_jfoam,
		"max_steep": max_steep,
		"min_ny": min_ny,
		"max_nlen_err": max_nlen_err,
	}


func _analyze_foam(img: Image) -> Dictionary:
	var all_finite: bool = true
	var in_bounds: bool = true
	var max_r: float = 0.0
	var max_g: float = 0.0
	var max_b: float = 0.0
	var nonzero_r: int = 0
	var nonzero_g: int = 0
	var nonzero_b: int = 0
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(0, h, 2):
		for x: int in range(0, w, 2):
			var c: Color = img.get_pixel(x, y)
			if not (is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)):
				all_finite = false
				continue
			if c.r < -0.001 or c.r > 1.001 or c.g < -0.001 or c.g > 1.001 or c.b < -0.001 or c.b > 1.001:
				in_bounds = false
			max_r = maxf(max_r, c.r)
			max_g = maxf(max_g, c.g)
			max_b = maxf(max_b, c.b)
			if c.r > 0.02:
				nonzero_r += 1
			if c.g > 0.02:
				nonzero_g += 1
			if c.b > 0.02:
				nonzero_b += 1
	return {
		"all_finite": all_finite,
		"in_bounds": in_bounds,
		"max_r": max_r,
		"max_g": max_g,
		"max_b": max_b,
		"nonzero_r": nonzero_r,
		"nonzero_g": nonzero_g,
		"nonzero_b": nonzero_b,
	}


func _max_image_diff(a: Image, b: Image) -> float:
	var max_d: float = 0.0
	var w: int = mini(a.get_width(), b.get_width())
	var h: int = mini(a.get_height(), b.get_height())
	for y: int in range(0, h, 4):
		for x: int in range(0, w, 4):
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			max_d = maxf(max_d, absf(ca.r - cb.r))
			max_d = maxf(max_d, absf(ca.g - cb.g))
			max_d = maxf(max_d, absf(ca.b - cb.b))
			max_d = maxf(max_d, absf(ca.a - cb.a))
	return max_d


func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: %s" % label)
