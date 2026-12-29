class_name PlayerCar
extends Node3D
## Forza-style arcade-sim supercar controller (McLaren 765LT!).
## Features 4-corner road raycast hugging, 6-speed gearbox, RPM, turbo boost,
## slip-angle drift feel, ABS/TC, suspension roll/pitch, tire smoke, and brake lights.

@export var driver_name: String = "You"

# Tuned Forza-feel supercar specs (controllable, punchy, realistic pace!)
const MAX_SPEED_KMH := 205.0
const MAX_SPEED_MS := MAX_SPEED_KMH / 3.6
const REVERSE_MAX_MS := 14.0
const ACCEL_BASE := 11.4
const BRAKE_FORCE := 24.5
const ENGINE_DRAG := 3.6
const MAX_STEER_ANGLE := 0.56 # radians
const GEAR_MAX_KMH := [0.0, 42.0, 74.0, 108.0, 142.0, 174.0, 215.0]

# Horizontal car collision hull radii (matches 4.60m x 1.98m McLaren 765LT)
const COL_HALF_LEN := 2.38
const COL_HALF_WID := 1.12
const COL_DIAG := 2.15

# Live telemetry read by HUD / camera / race manager / audio
var velocity: Vector3 = Vector3.ZERO
var speed_ms: float = 0.0
var speed_kmh: float = 0.0
var gear: int = 1
var rpm: float = 1150.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var handbrake_active: bool = false
var nitro_charge: float = 1.0
var nitro_active: bool = false
var drift_slip: float = 0.0
var controls_enabled: bool = false
var abs_triggered: bool = false
var tc_triggered: bool = false

# Track progression metrics (managed by RaceManager)
var current_lap: int = 1
var next_wp_index: int = 1
var track_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0

# Internal state
var _heading: float = PI * 0.5 # Facing -X by default (yaw=+PI/2 rotates -Z to -X)
var _visual_root: Node3D
var _body_tilt: Node3D
var _brake_mats: Array[StandardMaterial3D] = []
var _smoke_l: GPUParticles3D
var _smoke_r: GPUParticles3D
var _smoke_mat: ParticleProcessMaterial
var _smooth_pitch: float = 0.0
var _smooth_roll: float = 0.0
var _smooth_normal: Vector3 = Vector3.UP
var _last_safe_pos: Vector3 = Vector3.ZERO
var _last_safe_heading: float = PI * 0.5
var _stuck_timer: float = 0.0

func setup(spawn_pos: Vector3, spawn_heading: float, car_key: String = "mclaren", paint_color: Color = Color(0.86, 0.07, 0.06)) -> void:
	global_position = spawn_pos
	_heading = spawn_heading
	_last_safe_pos = spawn_pos
	_last_safe_heading = spawn_heading
	rotation = Vector3(0, _heading, 0)

	_body_tilt = Node3D.new()
	_body_tilt.name = "BodyTilt"
	add_child(_body_tilt)

	var built := CarVisualLoader.build_car_visual(car_key, paint_color, true)
	_visual_root = built["root"]
	_brake_mats = built["brake_mats"]
	_body_tilt.add_child(_visual_root)

	_setup_tire_smoke()

func set_safe_checkpoint(pos: Vector3, heading: float) -> void:
	_last_safe_pos = pos
	_last_safe_heading = heading

func reset_to_track() -> void:
	velocity = Vector3.ZERO
	global_position = _last_safe_pos + Vector3(0, 0.4, 0)
	_heading = _last_safe_heading
	rotation = Vector3(0, _heading, 0)
	speed_ms = 0.0
	speed_kmh = 0.0
	gear = 1
	rpm = 1200.0
	drift_slip = 0.0

func _physics_process(delta: float) -> void:
	_read_inputs(delta)
	if not controls_enabled:
		# Allow exciting pre-race engine revving on the starting grid!
		rpm = lerpf(rpm, 1150.0 + throttle_input * 7200.0, clampf(delta * 8.0, 0.0, 1.0))
		_update_brake_lights(brake_input > 0.1)
		_snap_to_road(delta)
		return

	_update_driving_physics(delta)
	_snap_to_road(delta)
	_update_gearbox_and_rpm(delta)
	_update_suspension_tilt(delta)
	_update_effects()

func _read_inputs(delta: float) -> void:
	var kb_t := Input.get_action_strength("throttle")
	var kb_b := Input.get_action_strength("brake")
	var kb_s := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var kb_hb := Input.is_action_pressed("handbrake")
	var kb_n := Input.is_action_pressed("nitro")

	var raw_t := clampf(maxf(kb_t, GameState.touch_throttle), 0.0, 1.0)
	var raw_b := clampf(maxf(kb_b, GameState.touch_brake), 0.0, 1.0)
	var raw_s := clampf(kb_s + GameState.touch_steer, -1.0, 1.0) * GameState.steer_sensitivity
	raw_s = clampf(raw_s, -1.0, 1.0)

	throttle_input = lerpf(throttle_input, raw_t, clampf(delta * 10.0, 0.0, 1.0))
	brake_input = lerpf(brake_input, raw_b, clampf(delta * 12.0, 0.0, 1.0))
	steer_input = lerpf(steer_input, raw_s, clampf(delta * (7.5 if absf(raw_s) > 0.05 else 10.5), 0.0, 1.0))
	handbrake_active = kb_hb or GameState.touch_handbrake
	nitro_active = (kb_n or GameState.touch_nitro) and nitro_charge > 0.04 and throttle_input > 0.1

func _update_driving_physics(delta: float) -> void:
	var forward := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var right := Vector3(cos(_heading), 0.0, -sin(_heading))

	var fwd_speed := velocity.dot(forward)
	var lat_speed := velocity.dot(right)

	# Nitro boost management
	if nitro_active:
		nitro_charge = maxf(0.0, nitro_charge - delta * 0.28)
	else:
		nitro_charge = minf(1.0, nitro_charge + delta * 0.08 + absf(drift_slip) * delta * 0.12)

	# Progressive controllable acceleration curve
	var speed_ratio := clampf(absf(fwd_speed) / MAX_SPEED_MS, 0.0, 1.0)
	var torque_curve := lerpf(1.22, 0.34, pow(speed_ratio, 0.82))
	var accel := ACCEL_BASE * torque_curve * throttle_input
	if nitro_active:
		accel *= 1.32

	# Traction Control light smoothing when cornering hard
	tc_triggered = false
	if GameState.tc_enabled and absf(steer_input) > 0.45 and throttle_input > 0.65 and fwd_speed > 14.0:
		accel *= 0.88
		tc_triggered = true

	abs_triggered = false
	if brake_input > 0.05:
		if fwd_speed > 1.0:
			var bforce := BRAKE_FORCE * brake_input
			if GameState.abs_enabled and fwd_speed > 10.0:
				bforce *= 1.08
				abs_triggered = true
			accel -= bforce
		else:
			accel -= 9.5 * brake_input # smooth reverse

	if handbrake_active:
		accel -= signf(fwd_speed) * 13.0 * clampf(absf(fwd_speed) / 4.5, 0.0, 1.0)

	# Aerodynamic + rolling drag
	var drag := ENGINE_DRAG * (0.35 + speed_ratio * 1.85)
	if throttle_input < 0.05 and brake_input < 0.05:
		drag *= 1.9

	fwd_speed += accel * delta
	if absf(fwd_speed) > 0.01:
		fwd_speed -= signf(fwd_speed) * minf(absf(fwd_speed), drag * delta)
	var cap := MAX_SPEED_MS * (1.14 if nitro_active else 1.0)
	fwd_speed = clampf(fwd_speed, -REVERSE_MAX_MS, cap)

	# Speed-sensitive Forza steering feel
	var steer_power := lerpf(1.08, 0.52, pow(speed_ratio, 0.72))
	var turn_factor := clampf(absf(fwd_speed) / 6.5, 0.0, 1.0)
	var reverse_sign := 1.0 if fwd_speed >= -0.3 else -1.0
	var yaw_rate := steer_input * 2.15 * steer_power * turn_factor * reverse_sign
	if handbrake_active and absf(fwd_speed) > 7.0:
		yaw_rate *= 1.50
	_heading += yaw_rate * delta

	# Recompute basis with new heading & apply controlled Forza-style lateral grip (fun drift!)
	var new_fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var new_right := Vector3(cos(_heading), 0.0, -sin(_heading))

	var grip := 3.0 if handbrake_active else (8.0 if GameState.tc_enabled else 6.0)
	if absf(lat_speed) > 4.0:
		grip *= 0.85
	lat_speed = lerpf(lat_speed, 0.0, clampf(grip * delta, 0.0, 1.0))

	velocity = new_fwd * fwd_speed + new_right * lat_speed

	# Sub-stepped movement + 8-direction solid wall collision (ZERO clipping through walls/barriers!)
	var move_vec := Vector3(velocity.x, 0.0, velocity.z) * delta
	var move_dist := move_vec.length()
	var steps := maxi(1, int(ceil(move_dist / 0.65)))
	var step_delta := move_vec / float(steps)
	for _s in range(steps):
		global_position += step_delta
		if _resolve_world_collisions():
			step_delta = Vector3(velocity.x, 0.0, velocity.z) * (delta / float(steps))

	# Soft invisible track corridor nudge near extreme outer edge so car never falls into void
	if global_position.length() > 1950.0:
		reset_to_track()

	speed_ms = velocity.length()
	speed_kmh = speed_ms * 3.6
	drift_slip = clampf(absf(lat_speed) / 11.0, 0.0, 1.0)

	# Keep safe from long stalls
	if absf(fwd_speed) < 0.5 and throttle_input > 0.5:
		_stuck_timer += delta
	else:
		_stuck_timer = 0.0

func _resolve_world_collisions() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var right := Vector3(cos(_heading), 0.0, -sin(_heading))

	# 8 horizontal probe directions covering full supercar footprint
	var probes := [
		[fwd, COL_HALF_LEN],
		[-fwd, COL_HALF_LEN],
		[right, COL_HALF_WID],
		[-right, COL_HALF_WID],
		[(fwd + right * 0.58).normalized(), COL_DIAG],
		[(fwd - right * 0.58).normalized(), COL_DIAG],
		[(-fwd + right * 0.58).normalized(), COL_DIAG],
		[(-fwd - right * 0.58).normalized(), COL_DIAG],
	]

	var hit_any := false
	for h_off in [0.34, 0.72, 1.18]: # low curbs/small props + bumper + mid-body/barrier height!
		var origin := global_position + Vector3(0.0, h_off, 0.0)
		for p in probes:
			var dir: Vector3 = p[0]
			var max_len: float = p[1]
			var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_len, 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var n: Vector3 = hit.normal
			# Ignore flat road / driveable slopes; catch even angled barriers, curbs & small props!
			if absf(n.y) > 0.56:
				continue
			var hn := Vector3(n.x, 0.0, n.z)
			if hn.length_squared() < 0.001:
				continue
			hn = hn.normalized()
			var dist := origin.distance_to(hit.position)
			var pen := max_len - dist
			if pen > 0.0:
				hit_any = true
				# Push car solidly OUT of the wall/barrier/small object
				global_position += hn * (pen + 0.04)
				origin = global_position + Vector3(0.0, h_off, 0.0)
				# Slide velocity along wall tangent + crisp bump & speed loss
				var vn := velocity.dot(hn)
				if vn < 0.0:
					velocity -= hn * (vn * 1.22)
					velocity *= 0.80

	# In RACE mode only, enforce strict stay-on-road containment matching the visible guardrails!
	if GameState.game_mode == 0 and GameState.waypoints.size() > 8:
		var wps := GameState.waypoints
		var wn := wps.size()
		var best_d2 := 1e12
		var nearest_pt := global_position
		for i in range(wn):
			var a := wps[i]
			var b := wps[(i + 1) % wn]
			var abx := b.x - a.x
			var abz := b.z - a.z
			var ab2 := abx * abx + abz * abz
			var t := 0.0
			if ab2 > 0.001:
				t = clampf(((global_position.x - a.x) * abx + (global_position.z - a.z) * abz) / ab2, 0.0, 1.0)
			var cx := a.x + abx * t
			var cz := a.z + abz * t
			var dx := global_position.x - cx
			var dz := global_position.z - cz
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				nearest_pt = Vector3(cx, global_position.y, cz)
		var max_from_center := 10.6
		var flat_off := Vector3(global_position.x - nearest_pt.x, 0.0, global_position.z - nearest_pt.z)
		var off_dist := flat_off.length()
		if off_dist > max_from_center:
			var inward := -flat_off / off_dist
			global_position.x = nearest_pt.x + flat_off.x / off_dist * max_from_center
			global_position.z = nearest_pt.z + flat_off.z / off_dist * max_from_center
			var v_out := velocity.dot(-inward)
			if v_out > 0.0:
				velocity += inward * (v_out * 1.25)
				velocity *= 0.82
			hit_any = true
	return hit_any

func _snap_to_road(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var origin := global_position + Vector3(0.0, 6.0, 0.0)
	var target := global_position + Vector3(0.0, -14.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, target, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hy: float = hit.position.y
		global_position.y = lerpf(global_position.y, hy, clampf(delta * 18.0, 0.0, 1.0))
		var hn: Vector3 = hit.normal
		if hn.y > 0.65:
			_smooth_normal = _smooth_normal.lerp(hn, clampf(delta * 10.0, 0.0, 1.0)).normalized()
	elif GameState.waypoints.size() > 0:
		# Nearest waypoint height fallback
		var best_y := global_position.y
		var best_d2 := 1e12
		for wp in GameState.waypoints:
			var dx := wp.x - global_position.x
			var dz := wp.z - global_position.z
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_y = wp.y
		global_position.y = lerpf(global_position.y, best_y, clampf(delta * 8.0, 0.0, 1.0))

	# Align car pitch/roll smoothly with track slope
	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var right := fwd.cross(_smooth_normal).normalized()
	var aligned_fwd := _smooth_normal.cross(right).normalized()
	global_transform.basis = Basis(right, _smooth_normal, -aligned_fwd)

func _update_gearbox_and_rpm(delta: float) -> void:
	var g := 1
	for i in range(1, GEAR_MAX_KMH.size()):
		if speed_kmh >= GEAR_MAX_KMH[i - 1] * 0.96:
			g = i
	gear = clampi(g, 1, 6)
	var lo: float = GEAR_MAX_KMH[gear - 1] * 0.68
	var hi: float = GEAR_MAX_KMH[gear]
	var ratio := clampf((speed_kmh - lo) / maxf(10.0, hi - lo), 0.0, 1.0)
	var target_rpm := 1450.0 + ratio * 7150.0
	if throttle_input < 0.05 and speed_kmh < 5.0:
		target_rpm = 1150.0
	rpm = lerpf(rpm, clampf(target_rpm, 1100.0, 8850.0), clampf(delta * 10.0, 0.0, 1.0))

func _update_suspension_tilt(delta: float) -> void:
	if _body_tilt == null:
		return
	var target_pitch := -throttle_input * 0.025 + brake_input * 0.042
	if nitro_active:
		target_pitch -= 0.018
	var target_roll := steer_input * clampf(speed_kmh / 120.0, 0.0, 1.0) * 0.068
	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 9.0, 0.0, 1.0))
	_smooth_roll = lerpf(_smooth_roll, target_roll, clampf(delta * 9.0, 0.0, 1.0))
	_body_tilt.rotation = Vector3(_smooth_pitch, 0.0, _smooth_roll)

func _update_effects() -> void:
	var braking := brake_input > 0.1 or handbrake_active
	_update_brake_lights(braking)
	if _smoke_l != null and _smoke_r != null:
		var emit := (drift_slip > 0.24 or (handbrake_active and speed_kmh > 20.0)) and controls_enabled
		_smoke_l.emitting = emit
		_smoke_r.emitting = emit

func _update_brake_lights(braking: bool) -> void:
	var energy := 7.2 if braking else 1.4
	for mat in _brake_mats:
		mat.emission_energy_multiplier = energy

func _setup_tire_smoke() -> void:
	_smoke_mat = ParticleProcessMaterial.new()
	_smoke_mat.direction = Vector3(0, 0.35, 1)
	_smoke_mat.spread = 32.0
	_smoke_mat.initial_velocity_min = 1.5
	_smoke_mat.initial_velocity_max = 4.2
	_smoke_mat.gravity = Vector3(0, 1.6, 0)
	_smoke_mat.scale_min = 0.35
	_smoke_mat.scale_max = 1.15
	_smoke_mat.color = Color(0.92, 0.92, 0.92, 0.36)

	var smesh := SphereMesh.new()
	smesh.radius = 0.35
	smesh.height = 0.55
	var draw_mat := StandardMaterial3D.new()
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.albedo_color = Color(0.92, 0.92, 0.94, 0.28)
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = draw_mat

	for side in [-1.0, 1.0]:
		var p := GPUParticles3D.new()
		p.amount = 22
		p.lifetime = 0.55
		p.emitting = false
		p.process_material = _smoke_mat
		p.draw_pass_1 = smesh
		p.position = Vector3(0.82 * side, 0.22, 1.45)
		add_child(p)
		if side < 0.0:
			_smoke_l = p
		else:
			_smoke_r = p

func get_heading() -> float:
	return _heading

func apply_bump(push: Vector3) -> void:
	velocity += push * 0.45
	global_position += Vector3(push.x, 0.0, push.z) * 0.08
