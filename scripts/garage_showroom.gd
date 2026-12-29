extends Node3D
## Bonus Showroom using the user's garage_showroom.glb (Asphalt 8 pre-race garage!)
## Lets players orbit their McLaren 765LT and switch custom clearcoat paint colors.

const PAINTS := [
	["FORZA RED",     Color(0.86, 0.07, 0.06, 1.0)],
	["PAPAYA ORANGE", Color(0.95, 0.39, 0.07, 1.0)],
	["PEARL WHITE",   Color(0.94, 0.94, 0.96, 1.0)],
	["MIDNIGHT BLUE", Color(0.10, 0.32, 0.80, 1.0)],
	["STEALTH BLACK", Color(0.08, 0.09, 0.11, 1.0)],
	["NEON GOLD",     Color(0.94, 0.68, 0.08, 1.0)],
]

var _cam: Camera3D
var _car_root: Node3D
var _paint_mats: Array[StandardMaterial3D] = []
var _angle: float = 0.72

func _ready() -> void:
	_setup_env()
	_load_garage()
	_spawn_hero_car()
	_setup_camera()
	_build_ui()

func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.10)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.35, 0.42)
	env.ambient_light_energy = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.96, 0.90)
	key.light_energy = 2.0
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.shadow_enabled = true
	add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-5.0, 3.8, -4.5)
	rim.light_color = Color(0.96, 0.44, 0.14)
	rim.light_energy = 6.0
	rim.omni_range = 18.0
	add_child(rim)

func _load_garage() -> void:
	var packed := load("res://assets/models/garage_showroom.glb") as PackedScene
	if packed != null:
		var g := packed.instantiate()
		g.position = Vector3(0.0, -0.05, 0.0)
		add_child(g)

	# Clean reflective showroom floor under the car so it always sits flush
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(26, 26)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.11, 0.12, 0.14)
	fmat.metallic = 0.35
	fmat.roughness = 0.22
	floor_mi.material_override = fmat
	add_child(floor_mi)

func _spawn_hero_car() -> void:
	var built := CarVisualLoader.build_car_visual("mclaren", GameState.player_paint_color, true)
	_car_root = built["root"]
	_paint_mats = built["paint_mats"]
	add_child(_car_root)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()

var _pitch: float = 0.28
var _zoom: float = 5.4
var _dragging: bool = false
var _active_touch: int = -1

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom = clampf(_zoom - 0.35, 3.2, 9.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom = clampf(_zoom + 0.35, 3.2, 9.5)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_angle -= mm.relative.x * 0.009
		_pitch = clampf(_pitch + mm.relative.y * 0.007, 0.08, 0.95)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _active_touch == -1:
			_active_touch = st.index
			_dragging = true
		elif not st.pressed and st.index == _active_touch:
			_active_touch = -1
			_dragging = false
	elif event is InputEventScreenDrag and event.index == _active_touch:
		_angle -= event.relative.x * 0.0095
		_pitch = clampf(_pitch + event.relative.y * 0.0075, 0.08, 0.95)

func _process(delta: float) -> void:
	if not _dragging:
		_angle += delta * 0.16
	var h := cos(_pitch) * _zoom
	var v := sin(_pitch) * _zoom + 0.45
	_cam.position = Vector3(sin(_angle) * h, v, cos(_angle) * h)
	_cam.look_at(Vector3(0.0, 0.68, 0.0), Vector3.UP)

func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	var title := Label.new()
	title.text = "GARAGE SHOWROOM  —  McLAREN 765LT"
	title.position = Vector2(36, 28)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color.WHITE)
	cl.add_child(title)

	var paint_row := HBoxContainer.new()
	paint_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	paint_row.position = Vector2(36, -84)
	paint_row.add_theme_constant_override("separation", 10)
	cl.add_child(paint_row)

	for p in PAINTS:
		var pname: String = p[0]
		var col: Color = p[1]
		var b := Button.new()
		b.text = pname
		b.custom_minimum_size = Vector2(126, 42)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.darkened(0.15)
		sb.border_width_bottom = 4
		sb.border_color = Color.WHITE
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.pressed.connect(func():
			GameState.player_paint_color = col
			GameState.save_settings()
			for m in _paint_mats:
				m.albedo_color = col
		)
		paint_row.add_child(b)

	var nav_row := HBoxContainer.new()
	nav_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nav_row.position = Vector2(-310, -84)
	nav_row.add_theme_constant_override("separation", 12)
	cl.add_child(nav_row)

	var race_b := Button.new()
	race_b.text = "RACE NOW"
	race_b.custom_minimum_size = Vector2(140, 44)
	race_b.pressed.connect(func(): GameState.go_to_race())
	nav_row.add_child(race_b)

	var back_b := Button.new()
	back_b.text = "BACK"
	back_b.custom_minimum_size = Vector2(110, 44)
	back_b.pressed.connect(func(): GameState.go_to_menu())
	nav_row.add_child(back_b)
