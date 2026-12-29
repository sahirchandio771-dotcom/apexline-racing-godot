extends Node
## Global game state, persistent settings, and Monza track metadata loader.

const GAME_NAME := "APEXLINE"
const TRACK_NAME := "PINEWOOD RING"
const WAYPOINTS_PATH := "res://data/track_waypoints.json"

const SAVE_PATH := "user://apexline_settings.cfg"

# Player customizable settings
var total_laps: int = 3
var abs_enabled: bool = true
var tc_enabled: bool = true
var mobile_controls_mode: int = 0 # 0=Auto, 1=Always On, 2=Off
var graphics_quality: int = 2     # 0=Low, 1=Medium, 2=High
var ai_difficulty: int = 1        # 0=Easy, 1=Normal, 2=Pro
var master_volume: float = 0.85
var engine_volume: float = 0.75
var steer_sensitivity: float = 1.0
var camera_mode: int = 0          # 0=Chase Far, 1=Chase Near, 2=Hood, 3=Bumper
var game_mode: int = 0            # 0=RACE, 1=OPEN WORLD (Free Roam)

# Player car paint selection (default = Signature Forza Red McLaren 765LT)
var player_paint_color: Color = Color(0.84, 0.08, 0.07, 1.0)
var best_lap_time: float = 0.0

# Loaded track metadata
var track_data: Dictionary = {}
var waypoints: PackedVector3Array = PackedVector3Array()
var track_length_m: float = 5876.7
var start_pos: Vector3 = Vector3(330.0, 3.25, 262.5)
var road_center_z: float = 262.5
var road_width_m: float = 21.0

# Shared mobile touch input state (set by RaceHUD buttons)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0
var touch_handbrake: bool = false
var touch_nitro: bool = false

func _ready() -> void:
	load_settings()
	load_track_data()
	apply_audio_settings()

func load_track_data() -> void:
	waypoints.clear()
	if not FileAccess.file_exists(WAYPOINTS_PATH):
		push_warning("Track waypoints file missing: " + WAYPOINTS_PATH)
		return
	var file := FileAccess.open(WAYPOINTS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	track_data = parsed
	track_length_m = float(track_data.get("length_m", 5876.7))
	road_center_z = float(track_data.get("road_center_z", 262.5))
	road_width_m = float(track_data.get("road_width_m", 21.0))
	var sp: Array = track_data.get("start_pos", [330.0, 3.25, 262.5])
	if sp.size() >= 3:
		start_pos = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	var raw_wps: Array = track_data.get("waypoints", [])
	for pt in raw_wps:
		if pt is Array and pt.size() >= 3:
			waypoints.append(Vector3(float(pt[0]), float(pt[1]), float(pt[2])))

func should_show_mobile_controls() -> bool:
	if mobile_controls_mode == 1:
		return true
	if mobile_controls_mode == 2:
		return false
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()

func apply_audio_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(master_volume, 0.001, 1.0)))

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "total_laps", total_laps)
	cfg.set_value("game", "abs_enabled", abs_enabled)
	cfg.set_value("game", "tc_enabled", tc_enabled)
	cfg.set_value("game", "mobile_controls_mode", mobile_controls_mode)
	cfg.set_value("game", "graphics_quality", graphics_quality)
	cfg.set_value("game", "ai_difficulty", ai_difficulty)
	cfg.set_value("game", "master_volume", master_volume)
	cfg.set_value("game", "engine_volume", engine_volume)
	cfg.set_value("game", "steer_sensitivity", steer_sensitivity)
	cfg.set_value("game", "best_lap_time", best_lap_time)
	cfg.set_value("game", "player_paint_r", player_paint_color.r)
	cfg.set_value("game", "player_paint_g", player_paint_color.g)
	cfg.set_value("game", "player_paint_b", player_paint_color.b)
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	total_laps = int(cfg.get_value("game", "total_laps", total_laps))
	abs_enabled = bool(cfg.get_value("game", "abs_enabled", abs_enabled))
	tc_enabled = bool(cfg.get_value("game", "tc_enabled", tc_enabled))
	mobile_controls_mode = int(cfg.get_value("game", "mobile_controls_mode", mobile_controls_mode))
	graphics_quality = int(cfg.get_value("game", "graphics_quality", graphics_quality))
	ai_difficulty = int(cfg.get_value("game", "ai_difficulty", ai_difficulty))
	master_volume = float(cfg.get_value("game", "master_volume", master_volume))
	engine_volume = float(cfg.get_value("game", "engine_volume", engine_volume))
	steer_sensitivity = float(cfg.get_value("game", "steer_sensitivity", steer_sensitivity))
	best_lap_time = float(cfg.get_value("game", "best_lap_time", best_lap_time))
	player_paint_color = Color(
		float(cfg.get_value("game", "player_paint_r", player_paint_color.r)),
		float(cfg.get_value("game", "player_paint_g", player_paint_color.g)),
		float(cfg.get_value("game", "player_paint_b", player_paint_color.b)),
		1.0
	)

func clear_touch_inputs() -> void:
	touch_throttle = 0.0
	touch_brake = 0.0
	touch_steer = 0.0
	touch_handbrake = false
	touch_nitro = false

func go_to_race() -> void:
	game_mode = 0
	clear_touch_inputs()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/RaceWorld.tscn")

func go_to_open_world() -> void:
	game_mode = 1
	clear_touch_inputs()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/RaceWorld.tscn")

func go_to_menu() -> void:
	clear_touch_inputs()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func go_to_garage() -> void:
	clear_touch_inputs()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/GarageShowroom.tscn")

func format_time(sec: float) -> String:
	if sec <= 0.001:
		return "--:--.---"
	var mins := int(sec / 60.0)
	var rem := sec - mins * 60.0
	var whole := int(rem)
	var ms := int((rem - whole) * 1000.0)
	return "%d:%02d.%03d" % [mins, whole, ms]
