extends Node
func _ready() -> void:
	await get_tree().process_frame
	GameState.game_mode = 0
	var rw := (load("res://scenes/RaceWorld.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(rw)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var tb = rw.get_node("TrackBuilder")
	var road_sb = tb.get_node_or_null("MonzaRoadCollision")
	var wall_sb = tb.get_node_or_null("MonzaWallCollision")
	var pl: CharacterBody3D = rw.get_node("PlayerMcLaren")
	print("CHECK road_sb=", road_sb != null, " wall_sb=", wall_sb != null)
	if road_sb:
		var rsh = road_sb.get_child(0).shape as ConcavePolygonShape3D
		print("CHECK road_tris=", rsh.get_faces().size() / 3, " backface=", rsh.backface_collision)
	if wall_sb:
		var wsh = wall_sb.get_child(0).shape as ConcavePolygonShape3D
		print("CHECK wall_tris=", wsh.get_faces().size() / 3, " backface=", wsh.backface_collision)

	# Direct downward raycast onto REAL Monza GLB!
	var space := rw.get_world_3d().direct_space_state
	for x in [366.0, 350.0, 330.0, 310.0, 290.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 12.0, 265.7), Vector3(x, -10.0, 265.7), 1)
		var h := space.intersect_ray(q)
		print("CHECK RAY x=", x, " hit=", not h.is_empty(), " pos=", h.get("position", "NONE"), " nrm=", h.get("normal", "NONE"))

	# Wait 60 frames with NO fake floor — watch PlayerCar & AI_0..4 settle on REAL Monza asphalt!
	for _i in range(60):
		await get_tree().physics_frame
	print("CHECK SETTLED player pos=", pl.global_position, " on_floor=", pl.is_on_floor())
	for i in range(5):
		var a: CharacterBody3D = rw.get_node("AI_%d" % i)
		print("CHECK SETTLED AI_", i, " pos=", a.global_position, " on_floor=", a.is_on_floor())

	# Press GAS for 120 frames (2 full seconds) down Monza main straight!
	pl.controls_enabled = true
	GameState.touch_throttle = 1.0
	for _i in range(120):
		await get_tree().physics_frame
	GameState.touch_throttle = 0.0
	print("CHECK AFTER_2S_GAS player pos=", pl.global_position, " speed_kmh=", pl.speed_kmh, " on_floor=", pl.is_on_floor())
	get_tree().quit()
