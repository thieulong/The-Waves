extends RefCounted

## Helper for extracting meshes/materials from CC0 Poly Haven glTF scenes under
## `shared_assets/` and batching them into spatially partitioned MultiMeshInstance3D
## nodes (preserving Godot's auto-generated mesh LODs for high 1080p Metal FPS).

const WIND_FOLIAGE_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_tex = false;
uniform bool use_orm_tex = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.45;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float base_roughness = 0.78;
uniform float sway_scale = 1.0;

uniform float simulation_time = 0.0;
uniform float wetness = 0.0;
uniform float wind_strength = 0.55;
uniform float gust_turbulence = 0.35;
uniform vec2 wind_dir = vec2(0.0, 1.0);
uniform float tsunami_active = 0.0;
uniform float wave_advance = -3000.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_weight = clamp(max(VERTEX.y, 0.0) * 0.22, 0.0, 1.0);
	float local_wind = wind_strength;
	float turb = gust_turbulence;
	if (tsunami_active > 0.5) {
		float dist_ahead = dot(wind_dir, wp.xz) - wave_advance;
		float squall = 1.0 - smoothstep(-60.0, 480.0, dist_ahead);
		local_wind += squall * 1.6;
		turb += squall * 0.75;
	}
	float phase = wp.x * 0.21 + wp.z * 0.17;
	float gust = sin(phase - simulation_time * (1.25 + local_wind * 1.15));
	float cross_gust = cos(wp.x * 0.29 - wp.z * 0.23 + simulation_time * (0.85 + local_wind * 0.75));
	float flutter = sin(wp.x * 4.1 + wp.y * 5.2 + wp.z * 3.7 + simulation_time * (3.6 + local_wind * 2.4));
	float bend = h_weight * h_weight * (0.045 + 0.085 * local_wind) * sway_scale;
	float env = 0.45 + 0.55 * gust;
	VERTEX.x += (wind_dir.x * env + cross_gust * (0.28 + 0.18 * turb)) * bend + flutter * 0.012 * h_weight * local_wind * sway_scale;
	VERTEX.z += (wind_dir.y * env - cross_gust * (0.22 + 0.16 * turb)) * bend + flutter * 0.012 * h_weight * local_wind * sway_scale;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}
	vec3 col = tex.rgb * albedo_tint.rgb * 1.32;
	float wet = clamp(wetness, 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.82, wet);
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.80;
	}
	float rough = base_roughness;
	if (use_orm_tex) {
		vec3 orm = texture(orm_tex, UV).rgb;
		AO = mix(1.0, orm.r, 0.65);
		rough = orm.g;
	}
	ROUGHNESS = mix(rough, max(0.32, rough * 0.62), wet);
	SPECULAR = mix(0.22, 0.42, wet);
	BACKLIGHT = col * 0.34;
}
"""

var _mesh_cache: Dictionary[String, Mesh] = {}
var _local_xf_cache: Dictionary[String, Transform3D] = {}
var _records: Dictionary[String, Array] = {}
var _configs: Dictionary[String, Dictionary] = {}
var _wind_shader: Shader
var wind_materials: Array[ShaderMaterial] = []


func register_single(key: String, gltf_path: String, mesh_name: String = "",
		config: Dictionary = {}) -> void:
	if _configs.has(key):
		return
	var cfg: Dictionary = {
		"path": gltf_path,
		"mode": "single",
		"mesh_name": mesh_name,
		"vis_end": float(config.get("vis_end", 520.0)),
		"vis_margin": float(config.get("vis_margin", 35.0)),
		"lod_bias": float(config.get("lod_bias", 0.75)),
		"cast_shadow": bool(config.get("cast_shadow", false)),
		"cell_size": float(config.get("cell_size", 320.0)),
		"wind_sway": bool(config.get("wind_sway", false)),
		"sway_scale": float(config.get("sway_scale", 1.0)),
		"cull_margin": float(config.get("cull_margin", 1.5)),
		"recenter_xz": bool(config.get("recenter_xz", true)),
		"ground_y": bool(config.get("ground_y", true)),
		"emissive_surfaces": config.get("emissive_surfaces", []),
		"emissive_color": config.get("emissive_color", Color("#ffd898")),
		"emissive_energy": float(config.get("emissive_energy", 4.0)),
	}
	_configs[key] = cfg
	_records[key] = []


func register_merged(key: String, gltf_path: String, name_prefixes: Array = [],
		config: Dictionary = {}) -> void:
	if _configs.has(key):
		return
	var cfg: Dictionary = {
		"path": gltf_path,
		"mode": "merged",
		"prefixes": name_prefixes,
		"vis_end": float(config.get("vis_end", 420.0)),
		"vis_margin": float(config.get("vis_margin", 30.0)),
		"lod_bias": float(config.get("lod_bias", 0.85)),
		"cast_shadow": bool(config.get("cast_shadow", false)),
		"cell_size": float(config.get("cell_size", 320.0)),
		"wind_sway": false,
		"cull_margin": float(config.get("cull_margin", 0.5)),
		"recenter_xz": bool(config.get("recenter_xz", true)),
		"ground_y": bool(config.get("ground_y", true)),
	}
	_configs[key] = cfg
	_records[key] = []


func add_instance(key: String, xform: Transform3D) -> void:
	if not _records.has(key):
		return
	_records[key].append(xform)


func _collect_mesh_nodes(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append([mi, xf])
	for child: Node in node.get_children():
		_collect_mesh_nodes(child, xf, out)


func _ensure_wind_shader() -> Shader:
	if _wind_shader == null:
		_wind_shader = Shader.new()
		_wind_shader.code = WIND_FOLIAGE_SHADER_CODE
	return _wind_shader


func _convert_foliage_surface(mat: Material, sway_scale: float) -> Material:
	if not (mat is StandardMaterial3D):
		return mat
	var std := mat as StandardMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = _ensure_wind_shader()
	if std.albedo_texture != null:
		sm.set_shader_parameter("albedo_tex", std.albedo_texture)
	sm.set_shader_parameter("albedo_tint", std.albedo_color)
	if std.normal_texture != null:
		sm.set_shader_parameter("normal_tex", std.normal_texture)
		sm.set_shader_parameter("use_normal_tex", true)
	if std.roughness_texture != null:
		sm.set_shader_parameter("orm_tex", std.roughness_texture)
		sm.set_shader_parameter("use_orm_tex", true)
	sm.set_shader_parameter("base_roughness", clampf(std.roughness, 0.35, 0.95))
	var uses_alpha: bool = std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR \
		or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
		or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	sm.set_shader_parameter("use_alpha_scissor", uses_alpha)
	sm.set_shader_parameter("alpha_cutoff", 0.16 if uses_alpha else 0.45)
	sm.set_shader_parameter("sway_scale", sway_scale)
	sm.set_shader_parameter("simulation_time", 0.0)
	sm.set_shader_parameter("wetness", 0.0)
	sm.set_shader_parameter("wind_strength", 0.55)
	sm.set_shader_parameter("gust_turbulence", 0.35)
	sm.set_shader_parameter("wind_dir", Vector2(0.0, 1.0))
	sm.set_shader_parameter("tsunami_active", 0.0)
	sm.set_shader_parameter("wave_advance", -3000.0)
	wind_materials.append(sm)
	return sm


func _load_mesh(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var cfg: Dictionary = _configs[key]
	var packed: PackedScene = load(cfg.path)
	if packed == null:
		push_warning("AssetKit: failed to load %s" % cfg.path)
		return null
	var root: Node = packed.instantiate()
	var items: Array = []
	_collect_mesh_nodes(root, Transform3D.IDENTITY, items)
	var result_mesh: Mesh = null
	var local_xf := Transform3D.IDENTITY

	if cfg.mode == "single":
		var target_name: String = cfg.mesh_name
		var chosen_mi: MeshInstance3D = null
		var chosen_xf := Transform3D.IDENTITY
		for item: Array in items:
			var mi: MeshInstance3D = item[0]
			if target_name.is_empty() or mi.name == target_name:
				chosen_mi = mi
				chosen_xf = item[1]
				break
		if chosen_mi == null and not items.is_empty():
			chosen_mi = items[0][0]
			chosen_xf = items[0][1]
		if chosen_mi != null and chosen_mi.mesh != null:
			# Duplicate the imported ArrayMesh resource so Godot's auto-generated
			# mesh LODs remain 100% intact while allowing per-kit material tweaks.
			result_mesh = chosen_mi.mesh.duplicate(false)
			var node_basis: Basis = chosen_xf.basis
			var scaled_aabb: AABB = Transform3D(node_basis, Vector3.ZERO) * result_mesh.get_aabb()
			var cx: float = scaled_aabb.position.x + scaled_aabb.size.x * 0.5 if cfg.recenter_xz else 0.0
			var cy: float = scaled_aabb.position.y if cfg.ground_y else 0.0
			var cz: float = scaled_aabb.position.z + scaled_aabb.size.z * 0.5 if cfg.recenter_xz else 0.0
			local_xf = Transform3D(node_basis, Vector3(-cx, -cy, -cz))
			if result_mesh is ArrayMesh:
				var am := result_mesh as ArrayMesh
				var emissive_list: Array = cfg.get("emissive_surfaces", [])
				for s: int in range(am.get_surface_count()):
					var mat: Material = am.surface_get_material(s)
					if mat == null:
						continue
					var mname: String = mat.resource_name.to_lower()
					if cfg.wind_sway:
						var is_bark: bool = mname.contains("trunk") or (mname.contains("island_tree") and not mname.contains("leaves") and not mname.contains("branches"))
						var surf_sway: float = float(cfg.sway_scale) * (0.28 if is_bark else 1.0)
						am.surface_set_material(s, _convert_foliage_surface(mat, surf_sway))
					elif not emissive_list.is_empty():
						for kw: String in emissive_list:
							if mname.contains(kw):
								var dup_mat: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() if mat is StandardMaterial3D else StandardMaterial3D.new()
								dup_mat.emission_enabled = true
								dup_mat.emission = cfg.emissive_color
								dup_mat.emission_energy_multiplier = float(cfg.emissive_energy)
								am.surface_set_material(s, dup_mat)
								break
	else:
		# Merged multi-part small prop (e.g. covered_car, wooden_crate, fire_hydrant, metal_trash_can)
		var prefixes: Array = cfg.prefixes
		var selected: Array = []
		var has_aabb := false
		var merged_aabb := AABB()
		for item: Array in items:
			var mi: MeshInstance3D = item[0]
			var xf: Transform3D = item[1]
			var keep: bool = prefixes.is_empty()
			if not keep:
				for pfx: String in prefixes:
					if mi.name == pfx:
						keep = true
						break
			if not keep:
				continue
			selected.append([mi, xf])
			var local_aabb: AABB = xf * mi.mesh.get_aabb()
			if not has_aabb:
				merged_aabb = local_aabb
				has_aabb = true
			else:
				merged_aabb = merged_aabb.merge(local_aabb)

		if not selected.is_empty():
			var recenter := Vector3(
				-(merged_aabb.position.x + merged_aabb.size.x * 0.5) if cfg.recenter_xz else 0.0,
				-merged_aabb.position.y if cfg.ground_y else 0.0,
				-(merged_aabb.position.z + merged_aabb.size.z * 0.5) if cfg.recenter_xz else 0.0
			)
			var mat_groups: Dictionary = {}
			for item: Array in selected:
				var mi: MeshInstance3D = item[0]
				var xf: Transform3D = Transform3D(Basis.IDENTITY, recenter) * (item[1] as Transform3D)
				var m: Mesh = mi.mesh
				for s: int in range(m.get_surface_count()):
					var mat: Material = m.surface_get_material(s)
					var mkey: int = mat.get_instance_id() if mat != null else 0
					if not mat_groups.has(mkey):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						mat_groups[mkey] = [st, mat]
					var st: SurfaceTool = mat_groups[mkey][0]
					st.append_from(m, s, xf)
			var out_mesh := ArrayMesh.new()
			for mkey: Variant in mat_groups:
				var st: SurfaceTool = mat_groups[mkey][0]
				var mat: Material = mat_groups[mkey][1]
				var surf_idx: int = out_mesh.get_surface_count()
				st.commit(out_mesh)
				if mat != null and surf_idx < out_mesh.get_surface_count():
					out_mesh.surface_set_material(surf_idx, mat)
			result_mesh = out_mesh
			local_xf = Transform3D.IDENTITY

	root.free()
	if result_mesh != null:
		_mesh_cache[key] = result_mesh
		_local_xf_cache[key] = local_xf
	return result_mesh


func flush(parent: Node3D) -> void:
	for key: String in _records:
		var xforms: Array = _records[key]
		if xforms.is_empty():
			continue
		var mesh: Mesh = _load_mesh(key)
		if mesh == null:
			continue
		var cfg: Dictionary = _configs[key]
		var local_xf: Transform3D = _local_xf_cache.get(key, Transform3D.IDENTITY)
		var cell_size: float = float(cfg.cell_size)
		var cells: Dictionary[Vector2i, Array] = {}
		for xf: Transform3D in xforms:
			var final_xf: Transform3D = xf * local_xf
			var cell := Vector2i.ZERO
			if xforms.size() >= 8 or cell_size <= 96.0:
				cell = Vector2i((Vector2(final_xf.origin.x, final_xf.origin.z) / cell_size).floor())
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(final_xf)

		for cell: Vector2i in cells:
			var bucket: Array = cells[cell]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = bucket.size()
			for i: int in range(bucket.size()):
				mm.set_instance_transform(i, bucket[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "CC0_%s_%d_%d" % [key, cell.x, cell.y] if cells.size() > 1 else "CC0_%s" % key
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cfg.cast_shadow \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.lod_bias = float(cfg.lod_bias)
			mmi.visibility_range_end = float(cfg.vis_end)
			mmi.visibility_range_end_margin = float(cfg.vis_margin)
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mmi.extra_cull_margin = float(cfg.cull_margin)
			parent.add_child(mmi)
		xforms.clear()


func update_wind(seconds: float, wetness: float, wind_val: float, gust_turb: float,
		wave_dir: Vector2, tsunami_active: bool, wave_advance: float) -> void:
	for sm: ShaderMaterial in wind_materials:
		sm.set_shader_parameter("simulation_time", seconds)
		sm.set_shader_parameter("wetness", wetness)
		sm.set_shader_parameter("wind_strength", maxf(0.14, wind_val))
		sm.set_shader_parameter("gust_turbulence", gust_turb)
		sm.set_shader_parameter("wind_dir", wave_dir)
		sm.set_shader_parameter("tsunami_active", 1.0 if tsunami_active else 0.0)
		sm.set_shader_parameter("wave_advance", wave_advance)
