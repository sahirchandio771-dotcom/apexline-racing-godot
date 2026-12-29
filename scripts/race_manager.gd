extends Node3D
## Orchestrates the 6-car Monza GP race: builds track, spawns Red McLaren 765LT (P4) + 5 AI rivals,
## runs the 3-2-1-GO starting gantry light animation, tracks laps/positions/gaps, and drives HUD & audio!

const AI_ROSTER := [
	{"name": "T. Brandl",    "car": "ferrari",     "color": Color(0.95, 0.95, 0.97), "lane": -3.2, "skill": 0.92, "offset": -24.0},
	{"name": "S. Novak",     "car": "porsche",     "color": Color(0.92, 0.93, 0.95), "lane":  3.2, "skill": 0.84, "offset": -16.0},
	{"name": "R. Okafor",    "car": "lamborghini", "color": Color(0.95, 0.70, 0.08), "lane": -3.2, "skill": 0.74, "offset":  -8.0},
	# P4 = Player RED McLaren 765LT!
	{"name": "M. Lindqvist", "car": "ferrari",     "color": Color(0.14, 0.24, 0.56), "lane": -3.2, "skill": 0.60, "offset":   8.0},
	{"name": "J. Moreau",    "car": "porsche",     "color": Color(0.20, 0.22, 0.26), "lane":  3.2, "skill": 0.50, "offset":  16.0},
]

var _track: TrackBuilder
var _player: PlayerCar
var _ai_cars: Array[AICar] = []
var _camera: ChaseCamera
var _hud: RaceHUD
var _audio: EngineAudio

var _race_phase: int = 0 # 0=Intro/Countdown, 1=Racing, 2=Finished, 3=Open World Free Roam
var _open_world: bool = false
var _ow_distance_m: float = 0.0
var _ow_last_pos: Vector3 = Vector3.ZERO
var _countdown_timer: float = 0.0
var _last_beep_step: int = -1
var _race_time: float = 0.0
var _lap_start_time: float = 0.0
var _last_lap_time: float = 0.0
var _best_lap_time: float = 0.0
var _player_prev_x: float = 366.0

func _ready() -> void:
	_open_world = (GameState.game_mode == 1)

	_track = TrackBuilder.new()
	_track.name = "TrackBuilder"
	add_child(_track)
	_track.build_track(false)

	_spawn_cars()

	_camera = ChaseCamera.new()
	add_child(_camera)
	_camera.setup(_player)

	_audio = EngineAudio.new()
	add_child(_audio)

	_hud = RaceHUD.new()
	add_child(_hud)
	_hud.restart_requested.connect(Callable(self, "_restart_current_mode"))
	_hud.camera_requested.connect(func(): _camera.cycle_mode())
	_hud.reset_car_requested.connect(func(): _player.reset_to_track())

	_best_lap_time = GameState.best_lap_time
	_player_prev_x = _player.global_position.x
	_ow_last_pos = _player.global_position

	if _open_world:
		_race_phase = 3
		_player.controls_enabled = true
		_camera.intro_active = false
		_track.set_start_lights(5, true)
		_hud.set_open_world_mode(true)
		_hud.show_countdown("")
	else:
		_hud.set_open_world_mode(false)
	_update_progress_and_hud()

func _spawn_cars() -> void:
	var start_x := GameState.start_pos.x
	var center_z := GameState.road_center_z
	var heading := PI * 0.5 # Facing -X along Monza main straight!

	# Spawn player Red McLaren 765LT in P4 (or center of main straight in Open World!)
	_player = PlayerCar.new()
	_player.name = "PlayerMcLaren"
	add_child(_player)
	var px := start_x + (18.0 if _open_world else 36.0)
	var py := _road_y_approx(px)
	var pz := center_z if _open_world else center_z + 3.2
	_player.setup(Vector3(px, py, pz), heading, "mclaren", GameState.player_paint_color)

	if _open_world:
		return # Pure free roam — open roads & zero AI blocking!

	# Spawn 5 AI rival cars
	for i in range(AI_ROSTER.size()):
		var spec: Dictionary = AI_ROSTER[i]
		var ai := AICar.new()
		ai.name = "AI_%d" % i
		add_child(ai)
		var ax := px + float(spec["offset"])
		var ay := _road_y_approx(ax)
		ai.setup(
			Vector3(ax, ay, center_z + float(spec["lane"])),
			heading,
			spec["name"],
			spec["car"],
			spec["color"],
			clampf(float(spec["lane"]) * 0.7, -4.2, 4.2),
			float(spec["skill"]),
			_player
		)
		_ai_cars.append(ai)

func _road_y_approx(x: float) -> float:
	var t := clampf((x - 280.0) / 200.0, 0.0, 1.0)
	return lerpf(3.52, 2.45, t)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_hud.toggle_pause()
	elif event.is_action_pressed("camera_switch"):
		_camera.cycle_mode()
	elif event.is_action_pressed("reset_car") and (_race_phase == 1 or _race_phase == 3):
		_player.reset_to_track()

func _physics_process(delta: float) -> void:
	if _audio != null and _player != null:
		_audio.target_rpm = _player.rpm
		_audio.target_throttle = _player.throttle_input
		_audio.target_slip = _player.drift_slip if (_race_phase == 1 or _race_phase == 3) else 0.0

	if _race_phase == 0:
		_process_countdown(delta)
	elif _race_phase == 1:
		_race_time += delta
		_resolve_car_bumps()
		_check_laps()
	elif _race_phase == 3:
		var moved := Vector3(_player.global_position.x - _ow_last_pos.x, 0.0, _player.global_position.z - _ow_last_pos.z).length()
		if moved < 25.0:
			_ow_distance_m += moved
		_ow_last_pos = _player.global_position
		var best_idx := _nearest_wp(_player.global_position)
		if GameState.waypoints.size() > 0:
			_player.set_safe_checkpoint(GameState.waypoints[best_idx], _wp_heading(best_idx))

	_update_progress_and_hud()

func _process_countdown(delta: float) -> void:
	_countdown_timer += delta
	# 0.0..1.2 intro pan, then 1.2..5.2 = 5 red gantry lights one-by-one, then GO!
	if _countdown_timer < 1.2:
		_track.set_start_lights(0, false)
		_hud.show_countdown("")
	elif _countdown_timer < 5.0:
		var lit := clampi(int((_countdown_timer - 1.2) / 0.72) + 1, 1, 5)
		_track.set_start_lights(lit, false)
		var display_n := 6 - lit
		_hud.show_countdown(str(mini(display_n, 3)) if lit >= 3 else "GET READY", Color(1.0, 0.96, 0.90) if lit >= 3 else Color(0.96, 0.44, 0.09))
		if lit != _last_beep_step and lit >= 3:
			_last_beep_step = lit
			_audio.play_countdown_beep(false)
	else:
		_track.set_start_lights(5, true)
		_audio.play_countdown_beep(true)
		_hud.show_countdown("GO!", Color(0.22, 0.96, 0.36))
		_race_phase = 1
		_player.controls_enabled = true
		for ai in _ai_cars:
			ai.active = true
		_lap_start_time = 0.0
		get_tree().create_timer(1.1).timeout.connect(func():
			if is_instance_valid(_hud):
				_hud.show_countdown("")
			if is_instance_valid(_track):
				_track.set_start_lights(0, false)
		)

func _resolve_car_bumps() -> void:
	var all_cars: Array[Node3D] = [_player]
	for ai in _ai_cars:
		all_cars.append(ai)
	for i in range(all_cars.size()):
		for j in range(i + 1, all_cars.size()):
			var a := all_cars[i]
			var b := all_cars[j]
			var diff := a.global_position - b.global_position
			diff.y = 0.0
			if diff.length_squared() > 26.0 or diff.length_squared() < 0.0001:
				continue
			# Express separation in car A's local frame (2.25m wide x 4.8m long hull)
			var right_a := a.global_transform.basis.x
			right_a.y = 0.0
			right_a = right_a.normalized()
			var fwd_a := -a.global_transform.basis.z
			fwd_a.y = 0.0
			fwd_a = fwd_a.normalized()
			var lx := diff.dot(right_a)
			var lz := diff.dot(fwd_a)
			var half_w := 2.25
			var half_l := 4.75
			if absf(lx) < half_w and absf(lz) < half_l:
				var pen_x := half_w - absf(lx)
				var pen_z := half_l - absf(lz)
				var push_dir: Vector3
				var pen: float
				if pen_x < pen_z:
					push_dir = right_a * (1.0 if lx >= 0.0 else -1.0)
					pen = pen_x
				else:
					push_dir = fwd_a * (1.0 if lz >= 0.0 else -1.0)
					pen = pen_z
				a.global_position += push_dir * (pen * 0.55)
				b.global_position -= push_dir * (pen * 0.45)
				if a == _player:
					_player.apply_bump(push_dir * 6.5)
				elif b == _player:
					_player.apply_bump(-push_dir * 6.5)

func _check_laps() -> void:
	var wps := GameState.waypoints
	if wps.is_empty():
		return
	# Advance player checkpoint progress around Monza
	var best_idx := _nearest_wp(_player.global_position)
	_player.set_safe_checkpoint(wps[best_idx], _wp_heading(best_idx))

	# Crossing start/finish line heading -X near X=330, Z=262.5 after passing halfway around!
	var sx := GameState.start_pos.x
	var cz := GameState.road_center_z
	if _player_prev_x > sx and _player.global_position.x <= sx and absf(_player.global_position.z - cz) < 18.0:
		if _player.next_wp_index >= wps.size() * 0.65:
			var lap_t := _race_time - _lap_start_time
			_last_lap_time = lap_t
			_lap_start_time = _race_time
			if _best_lap_time <= 0.001 or lap_t < _best_lap_time:
				_best_lap_time = lap_t
				GameState.best_lap_time = lap_t
				GameState.save_settings()
			_player.current_lap += 1
			_player.next_wp_index = 1
			if _player.current_lap > GameState.total_laps:
				_finish_race()

	# Only allow forward progress index increment when legitimately advancing
	if best_idx > _player.next_wp_index and best_idx - _player.next_wp_index < 30:
		_player.next_wp_index = best_idx
	_player.track_progress = float(_player.current_lap - 1) * float(wps.size()) + float(best_idx)
	_player_prev_x = _player.global_position.x

	for ai in _ai_cars:
		var ai_wp := _nearest_wp(ai.global_position)
		if ai.next_wp_index > wps.size() * 0.75 and ai_wp < 15:
			ai.current_lap += 1
		ai.next_wp_index = ai_wp
		ai.track_progress = float(ai.current_lap - 1) * float(wps.size()) + float(ai_wp)

func _finish_race() -> void:
	_race_phase = 2
	_player.controls_enabled = false
	_player.finished = true
	_player.finish_time = _race_time
	var rank := 1
	for ai in _ai_cars:
		if ai.track_progress > _player.track_progress:
			rank += 1
	_hud.show_finish(rank, _race_time, _best_lap_time)

func _restart_current_mode() -> void:
	if _open_world:
		GameState.go_to_open_world()
	else:
		GameState.go_to_race()

func _get_zone_name(pos: Vector3) -> String:
	var wps := GameState.waypoints
	if wps.is_empty():
		return "MONZA PARK"
	if pos.x > 200.0 and pos.x < 480.0 and pos.z < 252.0 and pos.z > 234.0:
		return "PIT LANE"
	var idx := _nearest_wp(pos)
	var dist_to_road := Vector2(pos.x - wps[idx].x, pos.z - wps[idx].z).length()
	if dist_to_road > 24.0:
		return "PARK INFIELD"
	var frac := float(idx) / float(wps.size())
	if frac < 0.08 or frac > 0.92:
		return "MAIN STRAIGHT"
	elif frac < 0.22:
		return "CURVA GRANDE"
	elif frac < 0.36:
		return "ROGGIA CHICANE"
	elif frac < 0.50:
		return "LESMO FOREST"
	elif frac < 0.68:
		return "SERRAGLIO"
	elif frac < 0.80:
		return "VARIANTE ASCARI"
	return "PARABOLICA"

func _update_progress_and_hud() -> void:
	var markers: Array = [{"pos": _player.global_position, "is_player": true}]
	for ai in _ai_cars:
		markers.append({"pos": ai.global_position, "is_player": false})

	if _open_world:
		_hud.update_open_world_hud(_player, _ow_distance_m / 1000.0, _get_zone_name(_player.global_position), markers)
		return

	var standings: Array = []
	standings.append({"name": _player.driver_name, "prog": _player.track_progress, "is_player": true, "gap": 0.0})
	for ai in _ai_cars:
		standings.append({"name": ai.driver_name, "prog": ai.track_progress, "is_player": false, "gap": 0.0})
	standings.sort_custom(func(a, b): return a["prog"] > b["prog"])
	var lead_prog: float = standings[0]["prog"]
	for e in standings:
		e["gap"] = maxf(0.0, (lead_prog - float(e["prog"])) * 0.45)

	var cur_lap_t := maxf(0.0, _race_time - _lap_start_time) if _race_phase == 1 else 0.0
	_hud.update_hud(_player, standings, cur_lap_t, _last_lap_time, _best_lap_time, markers)

func _nearest_wp(pos: Vector3) -> int:
	var wps := GameState.waypoints
	var best_i := 0
	var best_d2 := 1e12
	for i in range(wps.size()):
		var dx := wps[i].x - pos.x
		var dz := wps[i].z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	return best_i

func _wp_heading(idx: int) -> float:
	var wps := GameState.waypoints
	var a := wps[idx]
	var b := wps[(idx + 1) % wps.size()]
	var d := b - a
	return atan2(-d.x, -d.z)
