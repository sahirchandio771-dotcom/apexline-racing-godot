class_name TrackBuilder
extends Node3D
## Loads Monza 1998 GLB, builds exact static collision (excluding foliage/sky),
## and constructs the missing Grandstands (orange roof!), Start/Finish Gantry Arch
## with live starting lights & PINEWOOD RING banner, Sponsor Barriers, and Pine Trees!

const MONZA_PATH := "res://assets/models/monza_track.glb"
const PINE_PATH := "res://assets/models/pine_trees.glb"

# Skip sky backdrop & transparent foliage/tree planes from physics collision
const HIDE_NODES := ["Object_98", "Object_99"]
const NON_COLLIDABLE_KEYWORDS := ["object_18", "object_29", "object_30", "object_31", "object_33", "object_69", "object_45", "object_46", "object_47", "object_19", "object_20", "object_21", "object_98", "object_99"]

var start_light_mats: Array[StandardMaterial3D] = []
var track_loaded: bool = false

func build_track(for_menu: bool = false) -> void:
	_setup_sky_and_lighting()
	_load_monza_glb(not for_menu)
	_build_start_finish_gantry(GameState.start_pos, GameState.road_center_z)
	_build_grandstands(GameState.start_pos.x, GameState.road_center_z)
	_build_pit_wall_and_banners(GameState.start_pos.x, GameState.road_center_z)
	if not for_menu and GameState.game_mode == 0:
		_build_full_circuit_guardrails()
	_build_extra_pine_trees(for_menu)

func _setup_sky_and_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.20, 0.42, 0.78)
	smat.sky_horizon_color = Color(0.68, 0.79, 0.92)
	smat.ground_bottom_color = Color(0.18, 0.24, 0.14)
	smat.ground_horizon_color = Color(0.54, 0.62, 0.56)
	smat.sun_angle_max = 28.0
	smat.sun_curve = 0.08
	sky.sky_material = smat
	env.sky = sky

	# ACES Filmic Tonemapping + Crisp high-graphics sunlight bloom & subtle haze
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 4.5
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.77, 0.88)
	env.fog_density = 0.00048
	env.fog_sky_affect = 0.22
	env.fog_sun_scatter = 0.25

	if GameState.graphics_quality >= 2 and not OS.has_feature("mobile"):
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.4
		env.ssr_enabled = false # keep fast & crisp across GPUs

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm late-afternoon European circuit sun matching screenshots!
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.35
	sun.shadow_enabled = GameState.graphics_quality >= 1
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 180.0
	sun.rotation_degrees = Vector3(-34.0, -142.0, 0.0)
	add_child(sun)

func _load_monza_glb(add_collision: bool) -> void:
	var packed := load(MONZA_PATH) as PackedScene
	if packed == null:
		push_warning("Could not load Monza track GLB, building fallback straight!")
		_build_fallback_ground()
		return

	var track_inst := packed.instantiate()
	track_inst.name = "MonzaCircuit"
	add_child(track_inst)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(track_inst, meshes)

	for mi in meshes:
		var nm := mi.name
		var nml := nm.to_lower()
		if nm in HIDE_NODES:
			mi.visible = false
			continue

		# Make foliage alpha-scissor cleanly so trees look lush & crisp instead of black boxes
		if mi.mesh != null:
			for s_idx in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s_idx)
				if mat is BaseMaterial3D:
					var bmat := mat as BaseMaterial3D
					if bmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
						bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						bmat.alpha_scissor_threshold = 0.42
						bmat.cull_mode = BaseMaterial3D.CULL_DISABLED

		# Enable shadows on structures, barriers, road meshes
		var is_foliage := false
		for kw in NON_COLLIDABLE_KEYWORDS:
			if kw in nml:
				is_foliage = true
				break

		if add_collision and not is_foliage:
			# Only create trimesh collision on road/ground/barrier/building meshes
			mi.create_trimesh_collision()
			var body := _find_static_body(mi)
			if body != null:
				body.collision_layer = 1 # World layer
				body.collision_mask = 0

	track_loaded = true

func _build_fallback_ground() -> void:
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 2000)
	plane.mesh = pm
	plane.position = Vector3(0, 3.0, 260)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.34, 0.16)
	plane.material_override = mat
	add_child(plane)
	plane.create_trimesh_collision()

func _build_start_finish_gantry(spos: Vector3, center_z: float) -> void:
	var gantry := Node3D.new()
	gantry.name = "StartFinishGantry"
	gantry.position = Vector3(spos.x, spos.y, center_z)
	add_child(gantry)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.84, 0.86, 0.89)
	steel.metallic = 0.65
	steel.roughness = 0.35

	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.11, 0.12, 0.14)
	dark_metal.metallic = 0.35
	dark_metal.roughness = 0.55

	var span := 25.0 # straddles Z=250..275 cleanly
	var height := 8.8
	var truss_h := 1.65

	# Two side steel support towers (with solid BoxShape3D collision!)
	for side: float in [-1.0, 1.0]:
		var tower_z: float = side * (span * 0.5)
		for dx in [-0.65, 0.65]:
			var post := _make_box(Vector3(0.32, height, 0.32), steel, Vector3(dx, height * 0.5, tower_z))
			gantry.add_child(post)
		gantry.add_child(_make_box_collider(Vector3(1.8, height, 0.9), Vector3(0.0, height * 0.5, tower_z)))
		for hy in [2.2, 4.4, 6.6, 8.6]:
			gantry.add_child(_make_box(Vector3(1.5, 0.18, 0.22), steel, Vector3(0, hy, tower_z)))

	# Horizontal overhead steel truss beams
	for dx in [-0.68, 0.68]:
		gantry.add_child(_make_box(Vector3(0.26, 0.26, span + 1.0), steel, Vector3(dx, height, 0)))
		gantry.add_child(_make_box(Vector3(0.26, 0.26, span + 1.0), steel, Vector3(dx, height - truss_h, 0)))

	# Truss cross struts
	for i in range(-6, 7):
		var tz := float(i) * (span / 12.0)
		for dx in [-0.68, 0.68]:
			gantry.add_child(_make_box(Vector3(0.16, truss_h, 0.16), steel, Vector3(dx, height - truss_h * 0.5, tz)))
		gantry.add_child(_make_box(Vector3(1.4, 0.16, 0.16), steel, Vector3(0, height - truss_h, tz)))

	# Giant dark overhead banner displaying PINEWOOD RING + Track Map (both sides!)
	var banner_tex := _make_gantry_banner_texture()
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_texture = banner_tex
	banner_mat.roughness = 0.45
	banner_mat.metallic = 0.1

	for face in [-1.0, 1.0]:
		var plate := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(18.5, 2.2)
		plate.mesh = qm
		plate.material_override = banner_mat
		plate.position = Vector3(face * 0.86, height - 0.85, 0)
		plate.rotation.y = PI * 0.5 if face > 0.0 else -PI * 0.5
		gantry.add_child(plate)

		var lbl := Label3D.new()
		lbl.text = GameState.TRACK_NAME
		lbl.font_size = 76
		lbl.pixel_size = 0.0115
		lbl.modulate = Color(0.98, 0.98, 0.99)
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.05, 0.06, 0.08)
		lbl.position = Vector3(face * 0.90, height - 0.72, -2.55 * face)
		lbl.rotation.y = PI * 0.5 if face > 0.0 else -PI * 0.5
		gantry.add_child(lbl)

		var sub_lbl := Label3D.new()
		sub_lbl.text = "%.2f km  |  %s" % [GameState.track_length_m / 1000.0, GameState.GAME_NAME]
		sub_lbl.font_size = 34
		sub_lbl.pixel_size = 0.01
		sub_lbl.modulate = Color(0.96, 0.44, 0.10)
		sub_lbl.position = Vector3(face * 0.90, height - 1.38, -2.55 * face)
		sub_lbl.rotation.y = PI * 0.5 if face > 0.0 else -PI * 0.5
		gantry.add_child(sub_lbl)

	# Solid banner backing block
	gantry.add_child(_make_box(Vector3(1.68, 2.25, 18.6), dark_metal, Vector3(0, height - 0.85, 0)))

	# 5 Hanging F1/GT3 Starting Light Pods!
	start_light_mats.clear()
	for i in range(5):
		var lz := (float(i) - 2.0) * 1.95
		var pod := _make_box(Vector3(0.45, 0.95, 0.72), dark_metal, Vector3(0, height - truss_h - 0.82, lz))
		gantry.add_child(pod)
		gantry.add_child(_make_box(Vector3(0.18, 0.55, 0.18), steel, Vector3(0, height - truss_h - 0.25, lz)))

		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.18, 0.05, 0.05)
		lmat.emission_enabled = true
		lmat.emission = Color(0.95, 0.1, 0.05)
		lmat.emission_energy_multiplier = 0.0
		start_light_mats.append(lmat)

		for face in [-1.0, 1.0]:
			var bulb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.44
			bulb.mesh = sm
			bulb.material_override = lmat
			bulb.position = Vector3(face * 0.23, height - truss_h - 0.86, lz)
			gantry.add_child(bulb)

	# Painted white start/finish line decal right beneath gantry
	var line_tex := _make_checkered_line_texture()
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_texture = line_tex
	line_mat.roughness = 0.7
	var line_mesh := MeshInstance3D.new()
	var lp := PlaneMesh.new()
	lp.size = Vector2(2.6, 20.4)
	line_mesh.mesh = lp
	line_mesh.material_override = line_mat
	line_mesh.position = Vector3(0, 0.05, 0)
	line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gantry.add_child(line_mesh)

func set_start_lights(active_count: int, green_go: bool = false) -> void:
	for i in range(start_light_mats.size()):
		var mat := start_light_mats[i]
		if green_go:
			mat.albedo_color = Color(0.12, 0.95, 0.25)
			mat.emission = Color(0.15, 1.0, 0.30)
			mat.emission_energy_multiplier = 5.5
		elif i < active_count:
			mat.albedo_color = Color(1.0, 0.12, 0.08)
			mat.emission = Color(1.0, 0.08, 0.05)
			mat.emission_energy_multiplier = 6.0
		else:
			mat.albedo_color = Color(0.16, 0.05, 0.05)
			mat.emission_energy_multiplier = 0.0

func _build_grandstands(start_x: float, center_z: float) -> void:
	# Left side (+Z) along straight — orange roof trim + tiered crowd stands matching Screenshot 1 & 2!
	var stands_root := Node3D.new()
	stands_root.name = "ProceduralGrandstands"
	add_child(stands_root)

	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.76, 0.77, 0.78)
	concrete.roughness = 0.85

	var orange_roof := StandardMaterial3D.new()
	orange_roof.albedo_color = Color(0.95, 0.39, 0.08) # Signature Forza/LONGTAIL orange accent!
	orange_roof.metallic = 0.25
	orange_roof.roughness = 0.42

	var roof_white := StandardMaterial3D.new()
	roof_white.albedo_color = Color(0.90, 0.91, 0.93)
	roof_white.roughness = 0.5

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.28, 0.30, 0.33)
	steel.metallic = 0.7
	steel.roughness = 0.4

	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.albedo_texture = _make_crowd_texture()
	crowd_mat.roughness = 0.9

	# Build 3 connected grandstand blocks stretching along the LEFT side (+Z)
	var stand_xs := [start_x - 36.0, start_x + 12.0, start_x + 60.0]
	var base_z := center_z + 18.0 # sits cleanly beside the 21m road edge!

	for sx: float in stand_xs:
		var t_slope: float = (sx - 280.0) / 200.0
		var sy: float = lerpf(3.52, 2.45, clampf(t_slope, 0.0, 1.0))
		var grp := Node3D.new()
		grp.position = Vector3(sx, sy, base_z)
		stands_root.add_child(grp)

		var w := 45.0
		# Concrete lower wall + solid collider
		grp.add_child(_make_box(Vector3(w, 2.1, 1.2), concrete, Vector3(0, 1.05, 0.6)))
		grp.add_child(_make_box_collider(Vector3(w, 12.0, 14.0), Vector3(0, 6.0, 6.5)))
		# 7 tiered seating steps rising backwards (+Z)
		for row in range(7):
			var rz := 1.8 + float(row) * 1.45
			var ry := 1.8 + float(row) * 1.08
			grp.add_child(_make_box(Vector3(w, 0.72, 1.55), crowd_mat, Vector3(0, ry, rz)))
		# Back concrete wall
		grp.add_child(_make_box(Vector3(w, 11.4, 0.8), concrete, Vector3(0, 5.7, 12.6)))
		# Steel roof support columns
		for c_i in range(5):
			var cx := -w * 0.45 + float(c_i) * (w * 0.225)
			grp.add_child(_make_box(Vector3(0.45, 11.8, 0.45), steel, Vector3(cx, 6.2, 12.0)))
			grp.add_child(_make_box(Vector3(0.32, 0.35, 14.5), steel, Vector3(cx, 12.2, 5.6)))
		# Cantilevered roof deck + vibrant orange front fascia!
		var roof := _make_box(Vector3(w + 0.6, 0.38, 15.8), roof_white, Vector3(0, 12.45, 5.4))
		roof.rotation_degrees.x = -7.0
		grp.add_child(roof)
		var fascia := _make_box(Vector3(w + 0.65, 0.92, 0.35), orange_roof, Vector3(0, 13.35, -2.35))
		grp.add_child(fascia)

func _build_pit_wall_and_banners(start_x: float, center_z: float) -> void:
	var barriers := Node3D.new()
	barriers.name = "SponsorBarriers"
	add_child(barriers)

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_texture = _make_sponsor_barrier_texture()
	banner_mat.roughness = 0.65

	# Line both edges of the main straight cleanly with SOLID racing sponsor walls!
	for i in range(-8, 10):
		var bx := start_x + float(i) * 14.5
		var t_slope := (bx - 280.0) / 200.0
		var by := lerpf(3.52, 2.45, clampf(t_slope, 0.0, 1.0))

		# Left track wall (+Z = center + 12.8)
		barriers.add_child(_make_box(Vector3(14.3, 1.28, 0.55), banner_mat, Vector3(bx, by + 0.64, center_z + 12.8)))
		barriers.add_child(_make_box_collider(Vector3(14.5, 2.6, 0.9), Vector3(bx, by + 1.3, center_z + 12.8)))
		# Right pit wall (-Z = center - 11.4)
		barriers.add_child(_make_box(Vector3(14.3, 1.15, 0.45), banner_mat, Vector3(bx, by + 0.58, center_z - 11.4)))
		barriers.add_child(_make_box_collider(Vector3(14.5, 2.6, 0.9), Vector3(bx, by + 1.3, center_z - 11.4)))

func _build_full_circuit_guardrails() -> void:
	# Visible solid racing walls lining BOTH edges of the entire 5.88 km Monza circuit!
	# Uses a single SurfaceTool mesh + StaticBody3D trimesh collider for ultra-fast mobile FPS.
	var wps := GameState.waypoints
	if wps.size() < 10:
		return

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_texture = _make_sponsor_barrier_texture()
	rail_mat.roughness = 0.62
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var half_width := 11.6 # sits visibly right along the asphalt track edges!
	var wall_h := 1.45
	var n := wps.size()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(n):
		var p0 := wps[i]
		var p1 := wps[(i + 1) % n]
		# Skip the main straight where our crisp SponsorBarriers already line both sides!
		if p0.x >= 210.0 and p0.x <= 468.0 and absf(p0.z - GameState.road_center_z) < 20.0:
			continue

		var d0 := (p1 - wps[(i - 1 + n) % n])
		d0.y = 0.0
		if d0.length_squared() < 0.001:
			continue
		d0 = d0.normalized()
		var n0 := Vector3(-d0.z, 0.0, d0.x)

		var d1 := (wps[(i + 2) % n] - p0)
		d1.y = 0.0
		if d1.length_squared() < 0.001:
			d1 = d0
		else:
			d1 = d1.normalized()
		var n1 := Vector3(-d1.z, 0.0, d1.x)

		for side: float in [-1.0, 1.0]:
			var a_bot := p0 + n0 * (side * half_width) + Vector3(0.0, -0.35, 0.0)
			var a_top := a_bot + Vector3(0.0, wall_h + 0.35, 0.0)
			var b_bot := p1 + n1 * (side * half_width) + Vector3(0.0, -0.35, 0.0)
			var b_top := b_bot + Vector3(0.0, wall_h + 0.35, 0.0)

			var norm := -n0 * side
			var u0 := float(i) * 1.0
			var u1 := float(i + 1) * 1.0

			st.set_normal(norm); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(a_bot)
			st.set_normal(norm); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b_bot)
			st.set_normal(norm); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(b_top)

			st.set_normal(norm); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(a_bot)
			st.set_normal(norm); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(b_top)
			st.set_normal(norm); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(a_top)

	var rail_mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "CircuitGuardrails"
	mi.mesh = rail_mesh
	mi.material_override = rail_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	mi.create_trimesh_collision()
	var body := _find_static_body(mi)
	if body != null:
		body.collision_layer = 1
		body.collision_mask = 0

func _build_extra_pine_trees(for_menu: bool) -> void:
	var packed := load(PINE_PATH) as PackedScene
	if packed == null:
		return
	var temp := packed.instantiate()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(temp, meshes)
	if meshes.is_empty():
		temp.queue_free()
		return

	var tree_mesh := meshes[0].mesh
	var tree_mat := meshes[0].get_active_material(0)
	temp.queue_free()
	if tree_mesh == null:
		return

	if tree_mat is BaseMaterial3D:
		var bm := tree_mat.duplicate() as BaseMaterial3D
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bm.alpha_scissor_threshold = 0.4
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		tree_mat = bm

	var rng := RandomNumberGenerator.new()
	rng.seed = 42077
	var transforms: Array[Transform3D] = []
	var wps := GameState.waypoints
	var count := 65 if for_menu else 140

	# Place lush pine trees framing the track perimeter & behind grandstands
	var sx := GameState.start_pos.x
	var cz := GameState.road_center_z
	for i in range(count):
		var tx: float
		var ty: float
		var tz: float
		if i < 40:
			# Scenic dense pine backdrop directly behind main straight grandstands (visible in Menu & Race!)
			tx = sx + rng.randf_range(-140.0, 140.0)
			tz = cz + rng.randf_range(36.0, 92.0)
			ty = 3.0 + rng.randf_range(-0.3, 1.2)
		elif wps.size() > 10:
			var wp := wps[rng.randi_range(0, wps.size() - 1)]
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(34.0, 88.0)
			tx = wp.x + cos(ang) * dist
			tz = wp.z + sin(ang) * dist
			ty = wp.y - 0.5
			# Keep clear of asphalt road
			if _too_close_to_track(Vector3(tx, ty, tz), 26.0):
				continue
		else:
			continue

		var sc := rng.randf_range(0.95, 1.55)
		var basis := Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc)
		transforms.append(Transform3D(basis, Vector3(tx, ty, tz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tree_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PineForestMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = tree_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)

func _too_close_to_track(pos: Vector3, min_dist: float) -> bool:
	var md2 := min_dist * min_dist
	for wp in GameState.waypoints:
		var dx := wp.x - pos.x
		var dz := wp.z - pos.z
		if dx * dx + dz * dz < md2:
			return true
	return false

func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

func _make_box_collider(size: Vector3, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	return sb

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)

func _find_static_body(node: Node) -> StaticBody3D:
	for c in node.get_children():
		if c is StaticBody3D:
			return c
	return null

# ── Procedural crisp textures (zero external PNG dependencies!) ──

func _make_gantry_banner_texture() -> ImageTexture:
	var W := 1024
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.09, 0.11, 1.0))
	# Top & bottom orange racing stripes
	for x in range(W):
		for y in range(10):
			img.set_pixel(x, y, Color(0.95, 0.40, 0.08))
			img.set_pixel(x, H - 1 - y, Color(0.95, 0.40, 0.08))
	# Draw crisp geometric orange mini track loop on right side
	var wps := GameState.waypoints
	if wps.size() > 8:
		var mnx := 1e9; var mxx := -1e9; var mnz := 1e9; var mxz := -1e9
		for wp in wps:
			mnx = minf(mnx, wp.x); mxx = maxf(mxx, wp.x)
			mnz = minf(mnz, wp.z); mxz = maxf(mxz, wp.z)
		var ox := 660.0; var oy := 22.0; var bw := 175.0; var bh := 84.0
		for i in range(wps.size()):
			var a := wps[i]
			var b := wps[(i + 1) % wps.size()]
			var ax := int(ox + (a.x - mnx) / maxf(1.0, mxx - mnx) * bw)
			var ay := int(oy + (a.z - mnz) / maxf(1.0, mxz - mnz) * bh)
			var bx2 := int(ox + (b.x - mnx) / maxf(1.0, mxx - mnx) * bw)
			var by2 := int(oy + (b.z - mnz) / maxf(1.0, mxz - mnz) * bh)
			_draw_thick_line(img, Vector2i(ax, ay), Vector2i(bx2, by2), Color(0.96, 0.44, 0.09), 3)
	# Draw bold geometric "APEXLINE" / "PINEWOOD RING" block bars on left side
	for k in range(14):
		var sx := 92 + k * 34
		var bar_col := Color(0.96, 0.96, 0.98) if k < 8 else Color(0.95, 0.42, 0.09)
		if k == 8:
			continue
		for y in range(44, 84):
			for x in range(sx, sx + 22):
				var slant := int((84 - y) * 0.25)
				if x + slant < W:
					img.set_pixel(x + slant, y, bar_col)
	return ImageTexture.create_from_image(img)

func _make_checkered_line_texture() -> ImageTexture:
	var W := 64; var H := 256
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		for x in range(W):
			var cx := (x / 16) % 2
			var cy := (y / 16) % 2
			img.set_pixel(x, y, Color(0.92, 0.92, 0.94) if (cx ^ cy) == 0 else Color(0.10, 0.10, 0.12))
	return ImageTexture.create_from_image(img)

func _make_sponsor_barrier_texture() -> ImageTexture:
	var W := 512; var H := 64
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		for x in range(W):
			var seg := (x / 128) % 2
			if y < 10 or y > 54:
				img.set_pixel(x, y, Color(0.94, 0.36, 0.07) if seg == 0 else Color(0.95, 0.95, 0.96))
			elif seg == 0:
				var stripe := (x % 128 > 22 and x % 128 < 106 and y > 22 and y < 42)
				img.set_pixel(x, y, Color(0.96, 0.96, 0.96) if stripe else Color(0.68, 0.10, 0.09))
			else:
				var stripe2 := (x % 128 > 18 and x % 128 < 110 and y > 24 and y < 40)
				img.set_pixel(x, y, Color(0.95, 0.42, 0.08) if stripe2 else Color(0.10, 0.11, 0.14))
	return ImageTexture.create_from_image(img)

func _make_crowd_texture() -> ImageTexture:
	var W := 256; var H := 32
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var palette := [
		Color(0.28, 0.30, 0.34), Color(0.82, 0.22, 0.16), Color(0.92, 0.45, 0.12),
		Color(0.88, 0.88, 0.90), Color(0.20, 0.38, 0.68), Color(0.22, 0.22, 0.25),
		Color(0.75, 0.68, 0.56), Color(0.32, 0.52, 0.30)
	]
	img.fill(Color(0.30, 0.31, 0.33))
	for y in range(0, H, 4):
		for x in range(0, W, 4):
			var c: Color = palette[rng.randi_range(0, palette.size() - 1)]
			for dy in range(4):
				for dx in range(4):
					if x + dx < W and y + dy < H:
						img.set_pixel(x + dx, y + dy, c)
	return ImageTexture.create_from_image(img)

func _draw_thick_line(img: Image, p0: Vector2i, p1: Vector2i, col: Color, r: int) -> void:
	var steps := maxi(absi(p1.x - p0.x), absi(p1.y - p0.y))
	if steps == 0:
		return
	var w := img.get_width(); var h := img.get_height()
	for s in range(steps + 1):
		var t := float(s) / float(steps)
		var px := int(lerpf(float(p0.x), float(p1.x), t))
		var py := int(lerpf(float(p0.y), float(p1.y), t))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var nx := px + dx; var ny := py + dy
				if nx >= 0 and nx < w and ny >= 0 and ny < h:
					img.set_pixel(nx, ny, col)
