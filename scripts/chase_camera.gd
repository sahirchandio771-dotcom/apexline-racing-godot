class_name ChaseCamera
extends Camera3D
## Tight, heroic Forza-style camera (keeps the Red McLaren BIG on screen at all speeds!)
## + Full 360-degree FREE-LOOK ORBIT via mouse drag or touch drag anywhere on screen,
##   mouse-wheel zoom, wall-clip prevention, 4 switchable angles (C), and smooth recenter (V)!

var target: PlayerCar
var intro_active: bool = true
var intro_timer: float = 0.0
const INTRO_DURATION := 2.2

var _smooth_yaw: float = PI * 0.5

# Free-look 360 orbit state
var _orbit_yaw: float = 0.0     # offset relative to car heading (radians)
var _orbit_pitch: float = 0.24  # elevation angle above horizontal (radians)
var _orbit_zoom: float = 4.65   # distance from car (tight hero framing!)
var _dragging: bool = false
var _last_drag_time: float = -10.0
var _active_touch_id: int = -1
var _clock: float = 0.0

func setup(player: PlayerCar) -> void:
	target = player
	near = 0.12
	far = 3600.0
	fov = 52.0
	if target != null:
		_smooth_yaw = target.get_heading()
		var fwd := Vector3(-sin(_smooth_yaw), 0.0, -cos(_smooth_yaw))
		global_position = target.global_position - fwd * 4.65 + Vector3(0.0, 1.72, 0.0)

func cycle_mode() -> void:
	GameState.camera_mode = (GameState.camera_mode + 1) % 4
	_orbit_yaw = 0.0
	_orbit_pitch = 0.24
	_orbit_zoom = 4.65 if GameState.camera_mode == 0 else 3.65

func recenter() -> void:
	_orbit_yaw = 0.0
	_orbit_pitch = 0.24
	_last_drag_time = -10.0

func _unhandled_input(event: InputEvent) -> void:
	if target == null:
		return

	# Press V to snap camera right back behind the car
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		recenter()
		return

	# Mouse wheel zoom in/out (3.0m .. 8.5m)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_zoom = clampf(_orbit_zoom - 0.35, 3.0, 8.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_zoom = clampf(_orbit_zoom + 0.35, 3.0, 8.5)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_last_drag_time = _clock
				if intro_active:
					intro_active = false
					_smooth_yaw = target.get_heading()
			else:
				_dragging = false
				_last_drag_time = _clock

	# Mouse drag rotates camera 360° around every part of the car!
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.0085
		_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.0065, 0.06, 0.92)
		_last_drag_time = _clock

	# Single-finger touch drag on open screen (doesn't steal mobile control buttons!)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _active_touch_id == -1:
			_active_touch_id = st.index
			_dragging = true
			_last_drag_time = _clock
			if intro_active:
				intro_active = false
				_smooth_yaw = target.get_heading()
		elif not st.pressed and st.index == _active_touch_id:
			_active_touch_id = -1
			_dragging = false
			_last_drag_time = _clock

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _active_touch_id:
			_orbit_yaw -= sd.relative.x * 0.009
			_orbit_pitch = clampf(_orbit_pitch + sd.relative.y * 0.007, 0.06, 0.92)
			_last_drag_time = _clock

func _physics_process(delta: float) -> void:
	_clock += delta
	if target == null:
		return

	if intro_active:
		intro_timer += delta
		var t := clampf(intro_timer / INTRO_DURATION, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var fwd := Vector3(-sin(target.get_heading()), 0.0, -cos(target.get_heading()))
		var right := Vector3(cos(target.get_heading()), 0.0, -sin(target.get_heading()))

		# Tight low side-front intro sweeping cleanly into our big-car chase angle!
		var start_cam := target.global_position + fwd * 3.8 + right * 5.2 + Vector3(0.0, 1.65, 0.0)
		var end_cam := target.global_position - fwd * 4.65 + Vector3(0.0, 1.72, 0.0)
		global_position = start_cam.lerp(end_cam, ease_t)
		look_at(target.global_position + fwd * lerpf(1.2, 6.5, ease_t) + Vector3(0.0, 0.92, 0.0), Vector3.UP)
		fov = lerpf(48.0, 52.0, ease_t)
		if t >= 1.0:
			intro_active = false
			_smooth_yaw = target.get_heading()
		return

	var heading := target.get_heading()
	_smooth_yaw = lerp_angle(_smooth_yaw, heading, clampf(delta * 8.5, 0.0, 1.0))
	var cfwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var speed_ratio := clampf(target.speed_kmh / 210.0, 0.0, 1.0)

	# Auto-recenter gently ONLY when driving steadily forward for > 4s after releasing drag
	if not _dragging and (_clock - _last_drag_time) > 4.0 and target.speed_kmh > 38.0:
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, clampf(delta * 2.2, 0.0, 1.0))
		_orbit_pitch = lerpf(_orbit_pitch, 0.24, clampf(delta * 2.2, 0.0, 1.0))

	var orbit_active := absf(_orbit_yaw) > 0.02 or absf(_orbit_pitch - 0.24) > 0.02 or _dragging

	var desired_pos: Vector3
	var look_target: Vector3
	var target_fov: float
	var pivot := target.global_position + Vector3(0.0, 0.95, 0.0)

	match GameState.camera_mode:
		0, 1:
			# CLOSE, HEROIC BIG-CAR FRAMING (barely moves back at top speed — car stays BIG!)
			var base_dist := _orbit_zoom if GameState.camera_mode == 0 else minf(_orbit_zoom, 3.65)
			var cam_dist := base_dist + (0.22 * speed_ratio if not orbit_active else 0.0)
			var total_yaw := _smooth_yaw + _orbit_yaw
			var back_dir := Vector3(sin(total_yaw), 0.0, cos(total_yaw))
			var horiz := cos(_orbit_pitch) * cam_dist
			var vert := sin(_orbit_pitch) * cam_dist + 0.65
			desired_pos = target.global_position + back_dir * horiz + Vector3(0.0, vert, 0.0)
			if orbit_active:
				look_target = target.global_position + Vector3(0.0, 0.78, 0.0)
				target_fov = 50.0
			else:
				look_target = target.global_position + cfwd * 5.8 + Vector3(0.0, 0.88, 0.0)
				target_fov = lerpf(51.0 if GameState.camera_mode == 0 else 53.0, 56.0, speed_ratio)
		2: # Hood Camera
			desired_pos = target.global_position + cfwd * 0.9 + Vector3(0.0, 1.18, 0.0)
			look_target = target.global_position + cfwd * 22.0 + Vector3(0.0, 1.02, 0.0)
			target_fov = lerpf(64.0, 72.0, speed_ratio)
		_: # Bumper Low Cam
			desired_pos = target.global_position + cfwd * 2.15 + Vector3(0.0, 0.62, 0.0)
			look_target = target.global_position + cfwd * 24.0 + Vector3(0.0, 0.64, 0.0)
			target_fov = lerpf(66.0, 74.0, speed_ratio)

	if target.nitro_active and not orbit_active:
		target_fov += 3.0

	# Prevent camera from clipping inside walls, grandstands, or track barriers!
	if GameState.camera_mode <= 1:
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(pivot, desired_pos, 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit.position
				var dir_to_cam := (desired_pos - pivot).normalized()
				desired_pos = hp - dir_to_cam * 0.45
			desired_pos.y = maxf(desired_pos.y, target.global_position.y + 0.55)

	var follow_rate := 28.0 if GameState.camera_mode >= 2 else (20.0 if _dragging else 15.0)
	global_position = global_position.lerp(desired_pos, clampf(delta * follow_rate, 0.0, 1.0))
	look_at(look_target, Vector3.UP)
	fov = lerpf(fov, target_fov, clampf(delta * 6.0, 0.0, 1.0))
