class_name ChaseCamera
extends Camera3D
## Dynamic Forza-style camera with speed FOV, drift lag, 4 switchable angles (C),
## and a smooth cinematic intro sweep across the starting grid before the lights go out!

var target: PlayerCar
var intro_active: bool = true
var intro_timer: float = 0.0
const INTRO_DURATION := 2.6

var _smooth_yaw: float = PI * 0.5
var _smooth_pos: Vector3 = Vector3.ZERO

func setup(player: PlayerCar) -> void:
	target = player
	near = 0.15
	far = 3600.0
	fov = 64.0
	if target != null:
		_smooth_yaw = target.get_heading()
		_smooth_pos = target.global_position + Vector3(14.0, 4.2, 6.0)
		global_position = _smooth_pos

func cycle_mode() -> void:
	GameState.camera_mode = (GameState.camera_mode + 1) % 4

func _physics_process(delta: float) -> void:
	if target == null:
		return

	if intro_active:
		intro_timer += delta
		var t := clampf(intro_timer / INTRO_DURATION, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0) # smooth ease-out cubic
		var fwd := Vector3(-sin(target.get_heading()), 0.0, -cos(target.get_heading()))
		var right := Vector3(cos(target.get_heading()), 0.0, -sin(target.get_heading()))

		# Hero starting pan: low side-front sweeping smoothly behind the red McLaren!
		var start_cam := target.global_position + fwd * 4.5 + right * 7.8 + Vector3(0.0, 2.0, 0.0)
		var end_cam := target.global_position - fwd * 7.4 + Vector3(0.0, 2.75, 0.0)
		global_position = start_cam.lerp(end_cam, ease_t)
		look_at(target.global_position + fwd * lerpf(2.0, 10.0, ease_t) + Vector3(0.0, 1.05, 0.0), Vector3.UP)
		fov = lerpf(54.0, 65.0, ease_t)
		if t >= 1.0:
			intro_active = false
			_smooth_yaw = target.get_heading()
		return

	var heading := target.get_heading()
	_smooth_yaw = lerp_angle(_smooth_yaw, heading, clampf(delta * 6.2, 0.0, 1.0))
	var sfwd := Vector3(-sin(_smooth_yaw), 0.0, -cos(_smooth_yaw))
	var cfwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var speed_ratio := clampf(target.speed_kmh / 320.0, 0.0, 1.0)

	var desired_pos: Vector3
	var look_target: Vector3
	var target_fov: float

	match GameState.camera_mode:
		0: # Chase Far (exact Screenshot 1 framing!)
			desired_pos = target.global_position - sfwd * (7.3 + speed_ratio * 0.9) + Vector3(0.0, 2.65 + speed_ratio * 0.15, 0.0)
			look_target = target.global_position + cfwd * 10.5 + Vector3(0.0, 1.12, 0.0)
			target_fov = lerpf(64.0, 79.0, speed_ratio)
		1: # Chase Close
			desired_pos = target.global_position - sfwd * 5.2 + Vector3(0.0, 1.92, 0.0)
			look_target = target.global_position + cfwd * 12.0 + Vector3(0.0, 0.98, 0.0)
			target_fov = lerpf(66.0, 82.0, speed_ratio)
		2: # Hood Camera
			desired_pos = target.global_position + cfwd * 0.9 + Vector3(0.0, 1.18, 0.0)
			look_target = target.global_position + cfwd * 24.0 + Vector3(0.0, 1.05, 0.0)
			target_fov = lerpf(72.0, 86.0, speed_ratio)
		_: # Bumper Low Cam
			desired_pos = target.global_position + cfwd * 2.15 + Vector3(0.0, 0.62, 0.0)
			look_target = target.global_position + cfwd * 25.0 + Vector3(0.0, 0.65, 0.0)
			target_fov = lerpf(74.0, 88.0, speed_ratio)

	if target.nitro_active:
		target_fov += 5.5

	var follow_rate := 28.0 if GameState.camera_mode >= 2 else 11.5
	global_position = global_position.lerp(desired_pos, clampf(delta * follow_rate, 0.0, 1.0))
	look_at(look_target, Vector3.UP)
	fov = lerpf(fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))
