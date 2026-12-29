class_name PlayerCar
extends CharacterBody3D
## Solid CharacterBody3D supercar controller (McLaren 765LT) with:
## - Real BoxShape3D hull colliding natively with world/walls (layer 1) AND all cars (layer 2)!
## - PHYSICALLY IMPOSSIBLE to pass through walls, buildings, barriers, OR other cars!
## - ZERO invisible road-blocking clamps — drives EVERYWHERE there is road/ground!
## - Crisp, snappy Need-for-Speed / Forza Horizon-style handling & responsive steering!

@export var driver_name: String = "You"

# Crisp controllable supercar tuning
const MAX_SPEED_KMH := 196.0
const MAX_SPEED_MS := MAX_SPEED_KMH / 3.6
const REVERSE_MAX_MS := 14.0
const ACCEL_BASE := 14.5
const BRAKE_FORCE := 28.0
const COAST_DRAG := 2.4
const GRAVITY := 26.0
const GEAR_MAX_KMH := [0.0, 40.0, 72.0, 106.0, 138.0, 168.0, 206.0]

# Live telemetry read by HUD / camera / audio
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

# Race progress
var current_lap: int = 1
var next_wp_index: int = 1
var track_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0

var _heading: float = PI * 0.5
var _fwd_speed: float = 0.0
var _lat_speed: float = 0.0
var _body_tilt: Node3D
var _brake_mats: Array[StandardMaterial3D] = []
var _smoke_l: GPUParticles3D
var _smoke_r: GPUParticles3D
var _smooth_pitch: float = 0.0
var _smooth_roll: float = 0.0
var _last_safe_pos: Vector3 = Vector3.ZERO
var _last_safe_heading: float = PI * 0.5

func setup(spawn_pos: Vector3, spawn_heading: float, car_key: String = "mclaren", paint_color: Color = Color(0.86, 0.07, 0.06)) -> void:
	collision_layer = 2       # Cars layer
	collision_mask = 1 | 2    # Collide solidly with World/Walls (1) AND all other Cars (2)!
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.75
	wall_min_slide_angle = deg_to_rad(8.0)
	safe_margin = 0.04

	# 1. Rounded lower GLIDE CAPSULE — bottom is EXACTLY at y = 0.00m (tires NEVER sink into the road!)
	#    Glides effortlessly over slopes, asphalt seams & curbs with ZERO snagging or dead-stops!
	var glide_cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.50
	cap.height = 4.20
	glide_cs.shape = cap
	glide_cs.rotation.x = PI * 0.5 # align lengthwise along Z
	glide_cs.position = Vector3(0.0, 0.50, 0.0) # bottom = 0.50 - 0.50 = 0.00m FLUSH!
	add_child(glide_cs)

	# 2. Upper SOLID BODY BOX — stops walls, barriers, grandstands & other cars cleanly!
	var body_cs := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.94, 0.72, 4.44)
	body_cs.shape = hull
	body_cs.position = Vector3(0.0, 0.86, 0.0) # bottom at +0.50m (never catches road seams!)
	add_child(body_cs)

	global_position = spawn_pos + Vector3(0.0, 0.20, 0.0)
	_heading = spawn_heading
	_last_safe_pos = spawn_pos
	_last_safe_heading = spawn_heading
	rotation = Vector3(0.0, _heading, 0.0)

	_body_tilt = Node3D.new()
	_body_tilt.name = "BodyTilt"
	add_child(_body_tilt)

	var built := CarVisualLoader.build_car_visual(car_key, paint_color, true)
	_brake_mats = built["brake_mats"]
	_body_tilt.add_child(built["root"])

	_setup_tire_smoke()

func set_safe_checkpoint(pos: Vector3, heading: float) -> void:
	_last_safe_pos = pos
	_last_safe_heading = heading

func reset_to_track() -> void:
	velocity = Vector3.ZERO
	_fwd_speed = 0.0
	_lat_speed = 0.0
	global_position = _last_safe_pos + Vector3(0.0, 0.55, 0.0)
	_heading = _last_safe_heading
	rotation = Vector3(0.0, _heading, 0.0)
	speed_ms = 0.0
	speed_kmh = 0.0
	gear = 1
	rpm = 1200.0
	drift_slip = 0.0

func _physics_process(delta: float) -> void:
	_read_inputs(delta)
	if not controls_enabled:
		rpm = lerpf(rpm, 1150.0 + throttle_input * 6800.0, clampf(delta * 9.0, 0.0, 1.0))
		_update_brake_lights(brake_input > 0.1)
		velocity = Vector3(0.0, velocity.y - GRAVITY * delta, 0.0)
		move_and_slide()
		return

	_update_driving_physics(delta)
	_update_gearbox_and_rpm(delta)
	_update_suspension_tilt(delta)
	_update_effects()

func _read_inputs(delta: float) -> void:
	var kb_t := Input.get_action_strength("throttle")
	var kb_b := Input.get_action_strength("brake")
	var kb_s := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var kb_hb := Input.is_action_pressed("handbrake")

	var raw_t := clampf(maxf(kb_t, GameState.touch_throttle), 0.0, 1.0)
	var raw_b := clampf(maxf(kb_b, GameState.touch_brake), 0.0, 1.0)
	var raw_s := clampf(kb_s + GameState.touch_steer, -1.0, 1.0) * GameState.steer_sensitivity
	raw_s = clampf(raw_s, -1.0, 1.0)

	# Snappy NFS-style input response (instant turn-in, fast return-to-center!)
	throttle_input = lerpf(throttle_input, raw_t, clampf(delta * 14.0, 0.0, 1.0))
	brake_input = lerpf(brake_input, raw_b, clampf(delta * 16.0, 0.0, 1.0))
	var steer_rate := 13.5 if absf(raw_s) > 0.05 else 18.0
	steer_input = lerpf(steer_input, raw_s, clampf(delta * steer_rate, 0.0, 1.0))
	handbrake_active = kb_hb

func _update_driving_physics(delta: float) -> void:
	var speed_ratio := clampf(absf(_fwd_speed) / MAX_SPEED_MS, 0.0, 1.0)
	var torque := lerpf(1.32, 0.36, pow(speed_ratio, 0.78))
	var accel := ACCEL_BASE * torque * throttle_input

	tc_triggered = false
	if GameState.tc_enabled and absf(steer_input) > 0.55 and throttle_input > 0.7 and _fwd_speed > 16.0:
		accel *= 0.92
		tc_triggered = true

	abs_triggered = false
	if brake_input > 0.05:
		if _fwd_speed > 1.2:
			var bf := BRAKE_FORCE * brake_input
			if GameState.abs_enabled and _fwd_speed > 8.0:
				bf *= 1.08
				abs_triggered = true
			accel -= bf
		elif throttle_input < 0.05:
			accel -= 10.5 * brake_input # smooth reverse only when gas not held

	if handbrake_active and absf(_fwd_speed) > 1.5:
		accel -= signf(_fwd_speed) * 16.0

	_fwd_speed += accel * delta

	# Natural realistic rolling drag when coasting (NOT slamming the brakes!)
	var drag := COAST_DRAG * (0.45 + speed_ratio * 1.45)
	if throttle_input < 0.05 and brake_input < 0.05:
		drag *= 1.25
	if absf(_fwd_speed) > 0.01:
		_fwd_speed -= signf(_fwd_speed) * minf(absf(_fwd_speed), drag * delta)
	_fwd_speed = clampf(_fwd_speed, -REVERSE_MAX_MS, MAX_SPEED_MS)

	# Crisp Need-for-Speed steering feel
	var turn_authority := clampf(absf(_fwd_speed) / 4.2, 0.0, 1.0)
	var speed_damping := lerpf(1.0, 0.62, pow(speed_ratio, 0.75))
	var rev_sign := 1.0 if _fwd_speed >= -0.25 else -1.0
	var yaw_rate := steer_input * 2.25 * speed_damping * turn_authority * rev_sign
	if handbrake_active and absf(_fwd_speed) > 6.0:
		yaw_rate *= 1.45
	_heading += yaw_rate * delta
	rotation.y = _heading

	# Tight grip so car stays planted and follows steering cleanly
	var grip := 3.6 if handbrake_active else (14.0 if GameState.tc_enabled else 10.5)
	_lat_speed = lerpf(_lat_speed, 0.0, clampf(grip * delta, 0.0, 1.0))

	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var right := Vector3(cos(_heading), 0.0, -sin(_heading))
	var h_vel := fwd * _fwd_speed + right * _lat_speed

	var vy := velocity.y - GRAVITY * delta
	if is_on_floor():
		vy = -0.8
	velocity = Vector3(h_vel.x, vy, h_vel.z)

	move_and_slide()

	# Sync speeds cleanly with post-collision velocity
	var post_h := Vector3(velocity.x, 0.0, velocity.z)
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var n := col.get_normal()
		# Only scrub speed on genuine vertical walls/cars (NOT road slopes!)
		if absf(n.y) < 0.45 and n.dot(fwd) < -0.45:
			post_h *= 0.90
			break
	_fwd_speed = post_h.dot(fwd)
	_lat_speed = post_h.dot(right)

	# Safety only if car ever fell completely off Monza world
	if global_position.y < -28.0:
		reset_to_track()

	speed_ms = post_h.length()
	speed_kmh = speed_ms * 3.6
	drift_slip = clampf(absf(_lat_speed) / 9.5, 0.0, 1.0)

func _update_gearbox_and_rpm(delta: float) -> void:
	var g := 1
	for i in range(1, GEAR_MAX_KMH.size()):
		if speed_kmh >= GEAR_MAX_KMH[i - 1] * 0.94:
			g = i
	gear = clampi(g, 1, 6)
	var lo: float = GEAR_MAX_KMH[gear - 1] * 0.66
	var hi: float = GEAR_MAX_KMH[gear]
	var ratio := clampf((speed_kmh - lo) / maxf(10.0, hi - lo), 0.0, 1.0)
	var tgt_rpm := 1450.0 + ratio * 7100.0
	if throttle_input < 0.05 and speed_kmh < 4.0:
		tgt_rpm = 1150.0
	rpm = lerpf(rpm, clampf(tgt_rpm, 1100.0, 8800.0), clampf(delta * 10.0, 0.0, 1.0))

func _update_suspension_tilt(delta: float) -> void:
	if _body_tilt == null:
		return
	var target_pitch := -throttle_input * 0.02 + brake_input * 0.036
	var target_roll := steer_input * clampf(speed_kmh / 110.0, 0.0, 1.0) * 0.058
	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 11.0, 0.0, 1.0))
	_smooth_roll = lerpf(_smooth_roll, target_roll, clampf(delta * 11.0, 0.0, 1.0))
	_body_tilt.rotation = Vector3(_smooth_pitch, 0.0, _smooth_roll)

func _update_effects() -> void:
	_update_brake_lights(brake_input > 0.1 or handbrake_active)
	if _smoke_l != null and _smoke_r != null:
		var emit := (drift_slip > 0.30 or (handbrake_active and speed_kmh > 18.0)) and controls_enabled
		_smoke_l.emitting = emit
		_smoke_r.emitting = emit

func _update_brake_lights(braking: bool) -> void:
	var energy := 6.8 if braking else 1.4
	for mat in _brake_mats:
		mat.emission_energy_multiplier = energy

func _setup_tire_smoke() -> void:
	var smat := ParticleProcessMaterial.new()
	smat.direction = Vector3(0, 0.35, 1)
	smat.spread = 28.0
	smat.initial_velocity_min = 1.4
	smat.initial_velocity_max = 3.5
	smat.gravity = Vector3(0, 1.4, 0)
	smat.scale_min = 0.32
	smat.scale_max = 0.95
	smat.color = Color(0.92, 0.92, 0.92, 0.32)

	var smesh := SphereMesh.new()
	smesh.radius = 0.30
	smesh.height = 0.48
	var draw_mat := StandardMaterial3D.new()
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.albedo_color = Color(0.92, 0.92, 0.94, 0.25)
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = draw_mat

	for side: float in [-1.0, 1.0]:
		var p := GPUParticles3D.new()
		p.amount = 14
		p.lifetime = 0.45
		p.emitting = false
		p.process_material = smat
		p.draw_pass_1 = smesh
		p.position = Vector3(0.82 * side, 0.22, 1.45)
		add_child(p)
		if side < 0.0:
			_smoke_l = p
		else:
			_smoke_r = p

func get_heading() -> float:
	return _heading
