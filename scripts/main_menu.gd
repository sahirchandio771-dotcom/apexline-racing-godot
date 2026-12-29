extends Node3D
## Exact Screenshot-2 style live 3D Main Menu:
## - Hero RED McLaren 765LT parked at front-3/4 angle on Monza asphalt
## - Rival supercar positioned behind it + orange-roof grandstands + pine trees
## - Subtle animated camera breathing + smooth zoom-in launch animation on RACE
## - Left overlay: orange bar, bold APEXLINE title, PINEWOOD RING subtitle,
##   RACE (orange highlight), GARAGE, SETTINGS, CONTROLS, QUIT
## - Interactive bottom buttons & keyboard/touch navigation!

var _track: TrackBuilder
var _cam: Camera3D
var _hero_car: Node3D
var _rival_car: Node3D
var _time: float = 0.0
var _launching: bool = false
var _launch_t: float = 0.0
var _target_mode: int = 0 # 0=RACE, 1=OPEN WORLD

var _menu_buttons: Array[Button] = []
var _selected_idx: int = 0
var _settings_panel: Control
var _controls_panel: Control
var _fade_rect: ColorRect

var _base_cam_pos: Vector3
var _look_pt: Vector3

func _ready() -> void:
	_track = TrackBuilder.new()
	add_child(_track)
	_track.build_track(true)
	_track.set_start_lights(0, false)

	_setup_showcase_cars()
	_setup_camera()
	_build_ui()
	_highlight_button(0)

func _setup_showcase_cars() -> void:
	var sx := GameState.start_pos.x
	var cz := GameState.road_center_z

	# Player hero car: Signature RED McLaren 765LT angled heroically toward camera!
	var hx := sx + 22.0
	var hy := _road_y(hx)
	var hero_built := CarVisualLoader.build_car_visual("mclaren", GameState.player_paint_color, true)
	_hero_car = hero_built["root"]
	_hero_car.position = Vector3(hx, hy, cz + 2.8)
	_hero_car.rotation.y = PI * 0.56 # angled cleanly toward camera like Screenshot 2!
	add_child(_hero_car)

	# Dark rival Ferrari behind on left side of asphalt (4.5x fewer triangles = instant load!)
	var rx := sx + 40.0
	var ry := _road_y(rx)
	var rival_built := CarVisualLoader.build_car_visual("ferrari", Color(0.14, 0.16, 0.20, 1.0), false)
	_rival_car = rival_built["root"]
	_rival_car.position = Vector3(rx, ry, cz - 3.6)
	_rival_car.rotation.y = PI * 0.50
	add_child(_rival_car)

func _road_y(x: float) -> float:
	var t := clampf((x - 280.0) / 200.0, 0.0, 1.0)
	return lerpf(3.52, 2.45, t)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.near = 0.15
	_cam.far = 3000.0
	add_child(_cam)
	_cam.make_current()

	var hp := _hero_car.position
	_base_cam_pos = hp + Vector3(-5.8, 1.38, 4.9)
	_look_pt = hp + Vector3(0.4, 0.72, -1.6)
	_cam.position = _base_cam_pos
	_cam.look_at(_look_pt, Vector3.UP)

func _process(delta: float) -> void:
	_time += delta
	if _launching:
		_launch_t += delta
		var p := clampf(_launch_t / 0.85, 0.0, 1.0)
		var ease_p := p * p
		_cam.position = _base_cam_pos.lerp(_hero_car.position + Vector3(-2.4, 1.15, 2.0), ease_p)
		_cam.look_at(_look_pt, Vector3.UP)
		_cam.fov = lerpf(42.0, 52.0, ease_p)
		_fade_rect.color.a = clampf((p - 0.35) / 0.65, 0.0, 1.0)
		if p >= 1.0:
			if _target_mode == 1:
				GameState.go_to_open_world()
			else:
				GameState.go_to_race()
		return

	# Subtle cinematic camera breathing drift (exact AAA showroom feel)
	var drift := Vector3(sin(_time * 0.32) * 0.28, sin(_time * 0.45) * 0.08, cos(_time * 0.28) * 0.22)
	_cam.position = _base_cam_pos + drift
	_cam.look_at(_look_pt, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if _launching:
		return
	if _settings_panel.visible or _controls_panel.visible:
		if event.is_action_pressed("pause"):
			_settings_panel.visible = false
			_controls_panel.visible = false
		return

	if event.is_action_pressed("throttle") or event.is_action_pressed("ui_up"):
		_highlight_button((_selected_idx - 1 + _menu_buttons.size()) % _menu_buttons.size())
	elif event.is_action_pressed("brake") or event.is_action_pressed("ui_down"):
		_highlight_button((_selected_idx + 1) % _menu_buttons.size())
	elif event.is_action_pressed("ui_accept"):
		_menu_buttons[_selected_idx].pressed.emit()

func _start_race_animation(mode: int = 0) -> void:
	if _launching:
		return
	_target_mode = mode
	_launching = true
	_launch_t = 0.0

func _toggle_touch_mode() -> void:
	GameState.mobile_controls_mode = 1 if GameState.mobile_controls_mode != 1 else 2
	GameState.save_settings()
	GameState.go_to_menu()

func _highlight_button(idx: int) -> void:
	_selected_idx = idx
	for i in range(_menu_buttons.size()):
		var b := _menu_buttons[i]
		var sb := StyleBoxFlat.new()
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		if i == idx:
			sb.bg_color = Color(0.95, 0.39, 0.08, 0.98) # Exact solid orange bar from Screenshot 2!
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			sb.bg_color = Color(0.06, 0.07, 0.09, 0.38)
			b.add_theme_color_override("font_color", Color(0.92, 0.93, 0.95))
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_stylebox_override("focus", sb)

func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	# Subtle left vignette gradient for crisp title readability against bright sky/asphalt
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.03, 0.04, 0.06, 0.68), Color(0.03, 0.04, 0.06, 0.0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(0.55, 0.5)
	var vignette := TextureRect.new()
	vignette.texture = gtex
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(vignette)

	# Left Title & Navigation Stack (exact Screenshot 2 placement!)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	vbox.position = Vector2(74, -220)
	vbox.add_theme_constant_override("separation", 6)
	cl.add_child(vbox)

	# Signature orange accent bar above game logo
	var bar := ColorRect.new()
	bar.color = Color(0.95, 0.39, 0.08)
	bar.custom_minimum_size = Vector2(48, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vbox.add_child(bar)

	var title := Label.new()
	title.text = GameState.GAME_NAME
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = GameState.TRACK_NAME
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.96, 0.42, 0.09))
	vbox.add_child(sub)

	var meta := Label.new()
	meta.text = "%.2f km  |  %d laps  |  6 cars" % [GameState.track_length_m / 1000.0, GameState.total_laps]
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	vbox.add_child(meta)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vbox.add_child(spacer)

	var items := [
		["RACE", func(): _start_race_animation(0)],
		["OPEN WORLD", func(): _start_race_animation(1)],
		["GARAGE", func(): GameState.go_to_garage()],
		["SETTINGS", func(): _settings_panel.visible = true; _controls_panel.visible = false],
		["CONTROLS", func(): _controls_panel.visible = true; _settings_panel.visible = false],
		["QUIT", func(): get_tree().quit()],
	]

	for i in range(items.size()):
		var b := Button.new()
		b.text = items[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(280, 46)
		b.add_theme_font_size_override("font_size", 22)
		var idx := i
		b.mouse_entered.connect(func(): _highlight_button(idx))
		b.pressed.connect(items[i][1])
		vbox.add_child(b)
		_menu_buttons.append(b)

	# Bottom action & hint bar (both laptop hint + clickable quick buttons as requested!)
	var bottom_bar := HBoxContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_bar.position = Vector2(74, -56)
	bottom_bar.add_theme_constant_override("separation", 18)
	cl.add_child(bottom_bar)

	var hint := Label.new()
	hint.text = "Arrows / WASD  Move     Enter  Select     Drag Screen  360° Cam"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94, 0.88))
	bottom_bar.add_child(hint)

	# Quick bottom pill buttons on bottom-right for fast mobile/desktop taps
	var quick_row := HBoxContainer.new()
	quick_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	quick_row.position = Vector2(-468, -64)
	quick_row.add_theme_constant_override("separation", 10)
	cl.add_child(quick_row)

	for q in [
		["RACE", func(): _start_race_animation(0)],
		["FREE ROAM", func(): _start_race_animation(1)],
		["GARAGE", func(): GameState.go_to_garage()],
		["TOUCH: %s" % ("ON" if GameState.should_show_mobile_controls() else "AUTO"), Callable(self, "_toggle_touch_mode")],
	]:
		var qb := Button.new()
		qb.text = q[0]
		qb.custom_minimum_size = Vector2(104, 34)
		qb.add_theme_font_size_override("font_size", 12)
		qb.pressed.connect(q[1])
		quick_row.add_child(qb)

	_build_settings_panel(cl)
	_build_controls_panel(cl)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.02, 0.03, 0.04, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade_rect)

func _build_settings_panel(cl: CanvasLayer) -> void:
	_settings_panel = ColorRect.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_settings_panel as ColorRect).color = Color(0.02, 0.03, 0.05, 0.72)
	_settings_panel.visible = false
	cl.add_child(_settings_panel)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-230, -210)
	card.custom_minimum_size = Vector2(460, 420)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	sb.border_width_top = 4
	sb.border_color = Color(0.95, 0.39, 0.08)
	card.add_theme_stylebox_override("panel", sb)
	_settings_panel.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(0.96, 0.42, 0.09))
	vb.add_child(hdr)

	# Graphics Quality toggle
	var gfx_names := ["LOW", "MEDIUM", "HIGH"]
	var gfx_btn := Button.new()
	gfx_btn.text = "GRAPHICS:  %s" % gfx_names[GameState.graphics_quality]
	gfx_btn.pressed.connect(func():
		GameState.graphics_quality = (GameState.graphics_quality + 1) % 3
		gfx_btn.text = "GRAPHICS:  %s" % gfx_names[GameState.graphics_quality]
		GameState.save_settings()
	)
	vb.add_child(gfx_btn)

	# Laps toggle
	var laps_btn := Button.new()
	laps_btn.text = "RACE LAPS:  %d" % GameState.total_laps
	laps_btn.pressed.connect(func():
		GameState.total_laps = 1 if GameState.total_laps >= 5 else GameState.total_laps + 2
		laps_btn.text = "RACE LAPS:  %d" % GameState.total_laps
		GameState.save_settings()
	)
	vb.add_child(laps_btn)

	# AI Difficulty
	var diff_names := ["EASY", "NORMAL", "PRO"]
	var diff_btn := Button.new()
	diff_btn.text = "AI DIFFICULTY:  %s" % diff_names[GameState.ai_difficulty]
	diff_btn.pressed.connect(func():
		GameState.ai_difficulty = (GameState.ai_difficulty + 1) % 3
		diff_btn.text = "AI DIFFICULTY:  %s" % diff_names[GameState.ai_difficulty]
		GameState.save_settings()
	)
	vb.add_child(diff_btn)

	# Mobile Touch Controls mode
	var mob_names := ["AUTO", "ALWAYS ON", "OFF"]
	var mob_btn := Button.new()
	mob_btn.text = "MOBILE TOUCH:  %s" % mob_names[GameState.mobile_controls_mode]
	mob_btn.pressed.connect(func():
		GameState.mobile_controls_mode = (GameState.mobile_controls_mode + 1) % 3
		mob_btn.text = "MOBILE TOUCH:  %s" % mob_names[GameState.mobile_controls_mode]
		GameState.save_settings()
	)
	vb.add_child(mob_btn)

	# ABS & TC toggles
	var abs_btn := Button.new()
	abs_btn.text = "ABS ASSIST:  %s" % ("ON" if GameState.abs_enabled else "OFF")
	abs_btn.pressed.connect(func():
		GameState.abs_enabled = not GameState.abs_enabled
		abs_btn.text = "ABS ASSIST:  %s" % ("ON" if GameState.abs_enabled else "OFF")
		GameState.save_settings()
	)
	vb.add_child(abs_btn)

	var tc_btn := Button.new()
	tc_btn.text = "TRACTION CONTROL (TC):  %s" % ("ON" if GameState.tc_enabled else "OFF")
	tc_btn.pressed.connect(func():
		GameState.tc_enabled = not GameState.tc_enabled
		tc_btn.text = "TRACTION CONTROL (TC):  %s" % ("ON" if GameState.tc_enabled else "OFF")
		GameState.save_settings()
	)
	vb.add_child(tc_btn)

	var close_btn := Button.new()
	close_btn.text = "DONE"
	close_btn.custom_minimum_size = Vector2(0, 42)
	close_btn.pressed.connect(func(): _settings_panel.visible = false)
	vb.add_child(close_btn)

	m.add_child(vb)
	card.add_child(m)

func _build_controls_panel(cl: CanvasLayer) -> void:
	_controls_panel = ColorRect.new()
	_controls_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_controls_panel as ColorRect).color = Color(0.02, 0.03, 0.05, 0.72)
	_controls_panel.visible = false
	cl.add_child(_controls_panel)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-240, -185)
	card.custom_minimum_size = Vector2(480, 370)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	sb.border_width_top = 4
	sb.border_color = Color(0.95, 0.39, 0.08)
	card.add_theme_stylebox_override("panel", sb)
	_controls_panel.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)

	var hdr := Label.new()
	hdr.text = "CONTROLS"
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(0.96, 0.42, 0.09))
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "LAPTOP / KEYBOARD:\n  W / Up Arrow       Accelerate\n  S / Down Arrow     Brake / Reverse\n  A / D or Arrows    Steer Left / Right\n  Space              Handbrake / Drift\n  Mouse Drag / Wheel Move Camera 360° & Zoom\n  V                  Recenter Camera Behind Car\n  C                  Switch Camera Angle\n  R                  Reset Car to Track\n  Esc                Pause Menu\n\nMOBILE TOUCH:\n  Swipe Screen       Move Camera 360° Around Car\n  ◀  ▶               BIG Steering Buttons (Bottom-Left)\n  GAS / BRAKE        Big Race Pedal + Small Brake Pedal"
	body.add_theme_font_size_override("font_size", 15)
	vb.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(func(): _controls_panel.visible = false)
	vb.add_child(close_btn)

	m.add_child(vb)
	card.add_child(m)
