class_name CarVisualLoader
extends RefCounted
## Fast, clean GLB car loader with material caching (eliminates spawn lag on high-poly cars!)
## Auto-scales, centers, grounds tires at y=0, orients forward to -Z, and applies glossy clearcoat paint.

const CAR_CONFIGS := {
	"mclaren": {
		"path": "res://assets/models/mclaren_765lt.glb",
		"length": 4.60,
		"forward_yaw": PI,
		"paint_keywords": ["paint", "carpaint", "body_paint"],
		"default_color": Color(0.86, 0.07, 0.06, 1.0),
	},
	"ferrari": {
		"path": "res://assets/models/ferrari_488_gt3.glb",
		"length": 4.58,
		"forward_yaw": PI,
		"paint_keywords": ["phong4", "phong8", "phong13", "paint", "body"],
		"default_color": Color(0.92, 0.92, 0.94, 1.0),
	},
	"lamborghini": {
		"path": "res://assets/models/lamborghini_huracan.glb",
		"length": 4.52,
		"forward_yaw": 0.0,
		"paint_keywords": ["paint1mtl", "paint"],
		"default_color": Color(0.95, 0.68, 0.08, 1.0),
	},
	"porsche": {
		"path": "res://assets/models/porsche_911_gt3.glb",
		"length": 4.55,
		"forward_yaw": PI,
		"paint_keywords": ["ext_carpaint", "int_carpaint", "carpaint"],
		"default_color": Color(0.18, 0.22, 0.28, 1.0),
	}
}

static func build_car_visual(car_key: String, override_color: Color = Color(-1, -1, -1, 1), is_player: bool = false) -> Dictionary:
	var cfg: Dictionary = CAR_CONFIGS.get(car_key, CAR_CONFIGS["mclaren"])
	var model_path: String = cfg["path"]
	var target_len: float = float(cfg["length"])
	var fwd_yaw: float = float(cfg["forward_yaw"])

	var root := Node3D.new()
	root.name = "CarVisualRoot"

	var orient_pivot := Node3D.new()
	orient_pivot.name = "OrientPivot"
	orient_pivot.rotation.y = fwd_yaw
	root.add_child(orient_pivot)

	var packed: PackedScene = load(model_path) as PackedScene
	var brake_mats: Array[StandardMaterial3D] = []
	var paint_mats: Array[StandardMaterial3D] = []
	var mat_cache: Dictionary = {} # duplicate each source material ONCE instead of 600+ times!

	if packed != null:
		var inst := packed.instantiate()
		orient_pivot.add_child(inst)

		var bounds := _compute_local_aabb(inst, Transform3D.IDENTITY)
		if bounds.size.length() > 0.0001:
			var horizontal_len := maxf(bounds.size.x, bounds.size.z)
			var uniform_scale := target_len / horizontal_len
			inst.scale = Vector3.ONE * uniform_scale
			var center := bounds.position + bounds.size * 0.5
			# Place car centered in X/Z with bottom of tires seated cleanly ON TOP of road (+0.025m)!
			inst.position = Vector3(
				-center.x * uniform_scale,
				-bounds.position.y * uniform_scale + 0.025,
				-center.z * uniform_scale
			)

		var paint_col: Color = override_color if override_color.r >= 0.0 else cfg["default_color"]
		var kws: Array = cfg["paint_keywords"]
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(inst, meshes)

		for mi in meshes:
			if mi.mesh == null:
				continue
			# Cast crisp real shadows from the entire player car (never disable on fenders/wheels/spoilers!)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_player else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			for s_idx in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s_idx)
				if mat == null:
					continue
				var mname := mat.resource_name.to_lower()
				var should_paint := false
				for kw in kws:
					if String(kw) in mname:
						should_paint = true
						break
				if should_paint and mat is BaseMaterial3D:
					var key_id := mat.get_instance_id()
					var new_mat: StandardMaterial3D
					if mat_cache.has(key_id):
						new_mat = mat_cache[key_id]
					else:
						new_mat = mat.duplicate() as StandardMaterial3D
						if new_mat != null:
							if car_key != "ferrari" and (override_color.r >= 0.0 or car_key == "mclaren"):
								new_mat.albedo_color = paint_col
								new_mat.albedo_texture = null
							new_mat.metallic = 0.72
							new_mat.roughness = 0.20
							new_mat.clearcoat_enabled = true
							new_mat.clearcoat = 0.95
							new_mat.clearcoat_roughness = 0.06
							mat_cache[key_id] = new_mat
							paint_mats.append(new_mat)
					if new_mat != null:
						mi.set_surface_override_material(s_idx, new_mat)
	else:
		root.add_child(_build_fallback_supercar(override_color if override_color.r >= 0.0 else cfg["default_color"]))

	# Crisp grounded contact shadow sitting cleanly right ON the road beneath the tires!
	var shadow_mesh := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.48, 5.25)
	shadow_mesh.mesh = quad
	shadow_mesh.position = Vector3(0.0, 0.055, 0.0)
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = _make_soft_shadow_texture()
	smat.albedo_color = Color(0.0, 0.0, 0.0, 0.74)
	smat.render_priority = 2
	shadow_mesh.material_override = smat
	root.add_child(shadow_mesh)

	# LED taillights / dynamic brake lights at rear (+Z)
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.85, 0.04, 0.02)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.08, 0.04)
	tail_mat.emission_energy_multiplier = 1.6
	brake_mats.append(tail_mat)

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.92)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.96, 0.88)
	head_mat.emission_energy_multiplier = 2.6 if is_player else 1.8

	for side: float in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.46, 0.06, 0.06)
		tail.mesh = tbox
		tail.material_override = tail_mat
		tail.position = Vector3(0.58 * side, 0.72, 2.23)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tail)

		var head := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(0.38, 0.055, 0.06)
		head.mesh = hbox
		head.material_override = head_mat
		head.position = Vector3(0.62 * side, 0.62, -2.14)
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(head)

	return {
		"root": root,
		"brake_mats": brake_mats,
		"paint_mats": paint_mats,
	}

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)

static func _compute_local_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	var has_aabb := false
	var total := AABB()
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var transformed := _transform_aabb(mi.mesh.get_aabb(), xform)
			if not has_aabb:
				total = transformed
				has_aabb = true
			else:
				total = total.merge(transformed)
	for child in node.get_children():
		var cb := _compute_local_aabb(child, xform)
		if cb.size.length() > 0.0:
			if not has_aabb:
				total = cb
				has_aabb = true
			else:
				total = total.merge(cb)
	return total

static func _transform_aabb(box: AABB, xform: Transform3D) -> AABB:
	var corners := [
		box.position,
		box.position + Vector3(box.size.x, 0, 0),
		box.position + Vector3(0, box.size.y, 0),
		box.position + Vector3(0, 0, box.size.z),
		box.position + Vector3(box.size.x, box.size.y, 0),
		box.position + Vector3(box.size.x, 0, box.size.z),
		box.position + Vector3(0, box.size.y, box.size.z),
		box.position + box.size,
	]
	var min_v: Vector3 = xform * corners[0]
	var max_v: Vector3 = min_v
	for i in range(1, 8):
		var p: Vector3 = xform * corners[i]
		min_v.x = minf(min_v.x, p.x)
		min_v.y = minf(min_v.y, p.y)
		min_v.z = minf(min_v.z, p.z)
		max_v.x = maxf(max_v.x, p.x)
		max_v.y = maxf(max_v.y, p.y)
		max_v.z = maxf(max_v.z, p.z)
	return AABB(min_v, max_v - min_v)

static var _cached_shadow_tex: ImageTexture = null
static func _make_soft_shadow_texture() -> ImageTexture:
	if _cached_shadow_tex != null:
		return _cached_shadow_tex
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(64):
			var nx := (float(x) / 63.0 - 0.5) * 2.0
			var ny := (float(y) / 127.0 - 0.5) * 2.0
			var d := sqrt(nx * nx * 1.15 + ny * ny * 1.05)
			var a := clampf(1.0 - smoothstep(0.32, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a))
	_cached_shadow_tex = ImageTexture.create_from_image(img)
	return _cached_shadow_tex

static func _build_fallback_supercar(color: Color) -> Node3D:
	var grp := Node3D.new()
	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.98, 0.72, 4.5)
	body.mesh = bmesh
	body.position = Vector3(0, 0.62, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.75
	mat.roughness = 0.2
	mat.clearcoat_enabled = true
	body.material_override = mat
	grp.add_child(body)
	return grp
