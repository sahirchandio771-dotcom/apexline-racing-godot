class_name AICar
extends CharacterBody3D
## Solid CharacterBody3D AI rival car — uses real Godot move_and_slide() collision so
## rivals PHYSICALLY CANNOT pass through walls, buildings, barriers, OR inside other cars!

const GRAVITY := 26.0

var driver_name: String = "Rival"
var racing_line_offset: float = 0.0
var skill_factor: float = 1.0
var base_top_speed_ms: float = 42.0

var speed_ms: float = 0.0
var current_lap: int = 1
var next_wp_index: int = 1
var track_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0
var active: bool = false

var _heading: float = PI * 0.5
var _target_wp: int = 1
var _brake_mats: Array[StandardMaterial3D] = []
var _player_ref: PlayerCar

func setup(spawn_pos: Vector3, spawn_heading: float, dname: String, car_key: String, color: Color, lane_offset: float, skill: float, player: PlayerCar) -> void:
	collision_layer = 2       # Cars layer
	collision_mask = 1 | 2    # Collide solidly with World/Walls (1) AND all Cars (2)!
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.75
	safe_margin = 0.04

	# Rounded lower glide capsule flush at y = 0.00m (AI tires NEVER sink into the road!)
	var glide_cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.50
	cap.height = 4.20
	glide_cs.shape = cap
	glide_cs.rotation.x = PI * 0.5
	glide_cs.position = Vector3(0.0, 0.50, 0.0)
	add_child(glide_cs)

	var body_cs := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.94, 0.72, 4.44)
	body_cs.shape = hull
	body_cs.position = Vector3(0.0, 0.86, 0.0)
	add_child(body_cs)

	global_position = spawn_pos + Vector3(0.0, 0.20, 0.0)
	_heading = spawn_heading
	rotation = Vector3(0.0, _heading, 0.0)
	driver_name = dname
	racing_line_offset = clampf(lane_offset, -3.5, 3.5)
	skill_factor = skill
	_player_ref = player

	var diff_mult := 0.86 if GameState.ai_difficulty == 0 else (1.0 if GameState.ai_difficulty == 1 else 1.14)
	base_top_speed_ms = (34.0 + skill * 11.0) * diff_mult

	var built := CarVisualLoader.build_car_visual(car_key, color, false)
	add_child(built["root"])
	_brake_mats = built["brake_mats"]
	_find_initial_waypoint()

func _find_initial_waypoint() -> void:
	var wps := GameState.waypoints
	if wps.is_empty():
		return
	var best_i := 0
	var best_d2 := 1e12
	for i in range(wps.size()):
		var dx := wps[i].x - global_position.x
		var dz := wps[i].z - global_position.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	_target_wp = (best_i + 2) % wps.size()
	next_wp_index = _target_wp

func _physics_process(delta: float) -> void:
	var wps := GameState.waypoints
	if wps.size() < 4:
		return
	if not active:
		velocity = Vector3(0.0, velocity.y - GRAVITY * delta, 0.0)
		move_and_slide()
		return

	var tgt := wps[_target_wp]
	var next_tgt := wps[(_target_wp + 2) % wps.size()]
	var seg_dir := (next_tgt - tgt)
	seg_dir.y = 0.0
	if seg_dir.length_squared() > 0.01:
		seg_dir = seg_dir.normalized()
	else:
		seg_dir = Vector3(-1, 0, 0)
	var perp := Vector3(-seg_dir.z, 0.0, seg_dir.x)
	var aim_pt := tgt + perp * racing_line_offset

	var to_aim := aim_pt - global_position
	to_aim.y = 0.0
	if to_aim.length() < 16.0:
		_target_wp = (_target_wp + 1) % wps.size()
		aim_pt = wps[_target_wp] + perp * racing_line_offset
		to_aim = aim_pt - global_position
		to_aim.y = 0.0

	var desired_yaw := atan2(-to_aim.x, -to_aim.z)
	var yaw_diff := wrapf(desired_yaw - _heading, -PI, PI)

	# Anticipate corners for realistic braking
	var far_tgt := wps[(_target_wp + 5) % wps.size()]
	var v1 := Vector3(next_tgt.x - tgt.x, 0.0, next_tgt.z - tgt.z)
	var v2 := Vector3(far_tgt.x - next_tgt.x, 0.0, far_tgt.z - next_tgt.z)
	var turn_angle := 0.0
	if v1.length() > 0.1 and v2.length() > 0.1:
		turn_angle = absf(v1.normalized().angle_to(v2.normalized()))

	var target_spd := base_top_speed_ms
	if turn_angle > 0.22:
		target_spd *= clampf(1.0 - (turn_angle - 0.15) * 0.90, 0.42, 1.0)
	if absf(yaw_diff) > 0.30:
		target_spd *= 0.72

	if _player_ref != null and not finished:
		var prog_gap := track_progress - _player_ref.track_progress
		if prog_gap > 160.0:
			target_spd *= 0.89
		elif prog_gap < -180.0:
			target_spd *= 1.12

	var braking := speed_ms > target_spd + 2.0
	var accel := 9.8 if not braking else -18.0
	speed_ms = clampf(speed_ms + accel * delta, 6.0, maxf(16.0, target_spd))

	_heading += clampf(yaw_diff, -2.5 * delta, 2.5 * delta)
	rotation.y = _heading

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var vy := velocity.y - GRAVITY * delta
	if is_on_floor():
		vy = minf(vy, -1.5)
	velocity = Vector3(fwd.x * speed_ms, vy, fwd.z * speed_ms)

	# Native Godot solid physics collision with walls, buildings, player, and other AI cars!
	move_and_slide()

	if get_slide_collision_count() > 0:
		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			if absf(col.get_normal().y) < 0.60:
				speed_ms = maxf(6.0, Vector3(velocity.x, 0.0, velocity.z).length() * 0.92)
				break

	for mat in _brake_mats:
		mat.emission_energy_multiplier = 6.5 if braking else 1.2
