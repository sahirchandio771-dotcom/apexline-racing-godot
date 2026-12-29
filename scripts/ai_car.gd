class_name AICar
extends Node3D
## Smart AI rival supercar following the 180 real Monza GP waypoints
## with racing line offset, corner braking, gentle rubber-banding, and road hugging.

var driver_name: String = "Rival"
var racing_line_offset: float = 0.0
var skill_factor: float = 1.0
var base_top_speed_ms: float = 72.0

var speed_ms: float = 0.0
var current_lap: int = 1
var next_wp_index: int = 1
var track_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0
var active: bool = false

var _heading: float = PI * 0.5
var _target_wp: int = 1
var _smooth_normal: Vector3 = Vector3.UP
var _brake_mats: Array[StandardMaterial3D] = []
var _player_ref: PlayerCar

func setup(spawn_pos: Vector3, spawn_heading: float, dname: String, car_key: String, color: Color, lane_offset: float, skill: float, player: PlayerCar) -> void:
	global_position = spawn_pos
	_heading = spawn_heading
	driver_name = dname
	racing_line_offset = lane_offset
	skill_factor = skill
	_player_ref = player

	var diff_mult := 0.88 if GameState.ai_difficulty == 0 else (1.0 if GameState.ai_difficulty == 1 else 1.12)
	base_top_speed_ms = (66.0 + skill * 15.0) * diff_mult

	var built := CarVisualLoader.build_car_visual(car_key, color, false)
	add_child(built["root"])
	_brake_mats = built["brake_mats"]

	_find_initial_waypoint()
	rotation = Vector3(0, _heading, 0)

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
		_snap_to_road(delta)
		return

	var tgt := wps[_target_wp]
	var next_tgt := wps[(_target_wp + 2) % wps.size()]
	var seg_dir := (next_tgt - tgt).normalized()
	var perp := Vector3(-seg_dir.z, 0.0, seg_dir.x)
	var aim_pt := tgt + perp * racing_line_offset

	var to_aim := aim_pt - global_position
	to_aim.y = 0.0
	if to_aim.length() < 24.0:
		_target_wp = (_target_wp + 1) % wps.size()
		aim_pt = wps[_target_wp] + perp * racing_line_offset
		to_aim = aim_pt - global_position
		to_aim.y = 0.0

	var desired_yaw := atan2(-to_aim.x, -to_aim.z)
	var yaw_diff := wrapf(desired_yaw - _heading, -PI, PI)

	# Anticipate sharp corner curvature for realistic GT3 braking
	var far_tgt := wps[(_target_wp + 5) % wps.size()]
	var v1 := (next_tgt - tgt)
	v1.y = 0.0
	var v2 := (far_tgt - next_tgt)
	v2.y = 0.0
	var turn_angle := 0.0
	if v1.length() > 0.1 and v2.length() > 0.1:
		turn_angle = absf(v1.normalized().angle_to(v2.normalized()))

	var target_spd := base_top_speed_ms
	if turn_angle > 0.22:
		target_spd *= clampf(1.0 - (turn_angle - 0.15) * 0.92, 0.42, 1.0)
	if absf(yaw_diff) > 0.28:
		target_spd *= 0.72

	# Gentle Forza-style rubber-banding keeps pack exciting without feeling unfair
	if _player_ref != null and not finished:
		var prog_gap := track_progress - _player_ref.track_progress
		if prog_gap > 160.0:
			target_spd *= 0.89
		elif prog_gap < -180.0:
			target_spd *= 1.12

	var braking := speed_ms > target_spd + 2.5
	var accel := 15.5 if not braking else -22.0
	speed_ms = clampf(speed_ms + accel * delta, 10.0, maxf(18.0, target_spd))

	# Smooth steering turn toward next waypoint
	var max_turn := 2.35 * delta
	_heading += clampf(yaw_diff, -max_turn, max_turn)

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	global_position += fwd * speed_ms * delta

	for mat in _brake_mats:
		mat.emission_energy_multiplier = 6.5 if braking else 1.2

	_snap_to_road(delta)

func _snap_to_road(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 6, 0), global_position + Vector3(0, -14, 0), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			global_position.y = lerpf(global_position.y, hit.position.y, clampf(delta * 16.0, 0.0, 1.0))
			if hit.normal.y > 0.65:
				_smooth_normal = _smooth_normal.lerp(hit.normal, clampf(delta * 10.0, 0.0, 1.0)).normalized()

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var right := fwd.cross(_smooth_normal).normalized()
	var afwd := _smooth_normal.cross(right).normalized()
	global_transform.basis = Basis(right, _smooth_normal, -afwd)
