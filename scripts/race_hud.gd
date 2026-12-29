class_name RaceHUD
extends CanvasLayer
## Exact Screenshot-1 style racing HUD with:
## - Top-left: POSITION X/6, LAP X/3, compact live leaderboard
## - Top-right: LAP TIME, LAST, BEST
## - Left side (MOVED HIGHER UP as requested!): real Monza circuit minimap with live car dots
## - Bottom-right: Circular RPM Tachometer/Speedometer, Gear, KM/H, throttle/nitro bar, ABS/TC badges
## - Full Mobile Touch Controls (auto on mobile/touch, or toggled in Settings!)
## - Starting countdown banner, Pause menu, and Race Finish overlay!

signal resume_requested
signal restart_requested
signal camera_requested
signal reset_car_requested

var _race_top_left: Control
var _race_top_right: Control
var _open_world_panel: Control
var _ow_km_val: Label
var _ow_zone_val: Label

var _pos_val: Label
var _lap_val: Label
var _lb_rows: Array[PanelContainer] = []
var _lb_texts: Array[Label] = []
var _lb_gaps: Array[Label] = []

var _lap_time_val: Label
var _last_time_val: Label
var _best_time_val: Label

var _countdown_lbl: Label
var _wrong_way_lbl: Label

var _tacho: _TachometerControl
var _minimap: _MinimapControl
var _touch_root: Control
var _pause_panel: Control
var _finish_panel: Control
var _finish_title: Label
var _finish_stats: Label

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_top_left_hud()
	_build_open_world_hud()
	_build_top_right_hud()
	_build_minimap()
	_build_tachometer()
	_build_center_banners()
	_build_mobile_controls()
	_build_pause_panel()
	_build_finish_panel()
	refresh_mobile_visibility()

func set_open_world_mode(enabled: bool) -> void:
	if _race_top_left != null:
		_race_top_left.visible = not enabled
	if _race_top_right != null:
		_race_top_right.visible = not enabled
	if _open_world_panel != null:
		_open_world_panel.visible = enabled

func refresh_mobile_visibility() -> void:
	if _touch_root != null:
		_touch_root.visible = GameState.should_show_mobile_controls()

func _toggle_mobile_controls() -> void:
	GameState.mobile_controls_mode = 2 if GameState.should_show_mobile_controls() else 1
	GameState.save_settings()
	refresh_mobile_visibility()

func _make_dark_panel(alpha: float = 0.78, accent_top: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, alpha)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	if accent_top:
		sb.border_width_top = 3
		sb.border_color = Color(0.95, 0.40, 0.08, 1.0)
	return sb

func _build_top_left_hud() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vbox.position = Vector2(22, 18)
	vbox.add_theme_constant_override("separation", 6)
	add_child(vbox)
	_race_top_left = vbox

	# Position + Lap header cards
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var pos_card := PanelContainer.new()
	pos_card.add_theme_stylebox_override("panel", _make_dark_panel(0.84, true))
	pos_card.custom_minimum_size = Vector2(124, 62)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", -2)
	var pt := Label.new()
	pt.text = "  POSITION"
	pt.add_theme_font_size_override("font_size", 11)
	pt.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	pvb.add_child(pt)
	_pos_val = Label.new()
	_pos_val.text = "  4 / 6"
	_pos_val.add_theme_font_size_override("font_size", 30)
	_pos_val.add_theme_color_override("font_color", Color.WHITE)
	pvb.add_child(_pos_val)
	pos_card.add_child(pvb)
	hdr.add_child(pos_card)

	var lap_card := PanelContainer.new()
	lap_card.add_theme_stylebox_override("panel", _make_dark_panel(0.84, false))
	lap_card.custom_minimum_size = Vector2(118, 62)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", -2)
	var lt := Label.new()
	lt.text = "  LAP"
	lt.add_theme_font_size_override("font_size", 11)
	lt.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	lvb.add_child(lt)
	_lap_val = Label.new()
	_lap_val.text = "  1 / %d" % GameState.total_laps
	_lap_val.add_theme_font_size_override("font_size", 30)
	_lap_val.add_theme_color_override("font_color", Color.WHITE)
	lvb.add_child(_lap_val)
	lap_card.add_child(lvb)
	hdr.add_child(lap_card)

	# 6-row live race leaderboard
	for i in range(6):
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(248, 24)
		row.add_theme_stylebox_override("panel", _make_dark_panel(0.70, false))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.text = "  %d  Driver" % (i + 1)
		var gap_lbl := Label.new()
		gap_lbl.add_theme_font_size_override("font_size", 12)
		gap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gap_lbl.text = "LEADER  " if i == 0 else "+0.5  "
		h.add_child(name_lbl)
		h.add_child(gap_lbl)
		row.add_child(h)
		vbox.add_child(row)
		_lb_rows.append(row)
		_lb_texts.append(name_lbl)
		_lb_gaps.append(gap_lbl)

func _build_open_world_hud() -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2(22, 18)
	card.custom_minimum_size = Vector2(262, 86)
	card.add_theme_stylebox_override("panel", _make_dark_panel(0.84, true))
	card.visible = false
	add_child(card)
	_open_world_panel = card

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)

	var tag := Label.new()
	tag.text = "OPEN WORLD  •  FREE ROAM"
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.96, 0.44, 0.09))
	vb.add_child(tag)

	_ow_zone_val = Label.new()
	_ow_zone_val.text = "MAIN STRAIGHT"
	_ow_zone_val.add_theme_font_size_override("font_size", 22)
	_ow_zone_val.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_ow_zone_val)

	_ow_km_val = Label.new()
	_ow_km_val.text = "DRIVEN: 0.00 KM"
	_ow_km_val.add_theme_font_size_override("font_size", 13)
	_ow_km_val.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))
	vb.add_child(_ow_km_val)

	m.add_child(vb)
	card.add_child(m)

func _build_top_right_hud() -> void:
	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hbox.position = Vector2(-264, 18)
	hbox.add_theme_constant_override("separation", 8)
	add_child(hbox)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_dark_panel(0.84, false))
	card.custom_minimum_size = Vector2(204, 96)
	_race_top_right = card
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)

	var title := Label.new()
	title.text = "LAP TIME"
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	vb.add_child(title)

	_lap_time_val = Label.new()
	_lap_time_val.text = "0:00.000"
	_lap_time_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lap_time_val.add_theme_font_size_override("font_size", 28)
	_lap_time_val.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_lap_time_val)

	var last_row := HBoxContainer.new()
	var ll := Label.new()
	ll.text = "LAST"
	ll.add_theme_font_size_override("font_size", 11)
	ll.add_theme_color_override("font_color", Color(0.70, 0.73, 0.78))
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_last_time_val = Label.new()
	_last_time_val.text = "--:--.---"
	_last_time_val.add_theme_font_size_override("font_size", 12)
	last_row.add_child(ll)
	last_row.add_child(_last_time_val)
	vb.add_child(last_row)

	var best_row := HBoxContainer.new()
	var bl := Label.new()
	bl.text = "BEST"
	bl.add_theme_font_size_override("font_size", 11)
	bl.add_theme_color_override("font_color", Color(0.70, 0.73, 0.78))
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_best_time_val = Label.new()
	_best_time_val.text = GameState.format_time(GameState.best_lap_time)
	_best_time_val.add_theme_font_size_override("font_size", 12)
	_best_time_val.add_theme_color_override("font_color", Color(0.96, 0.70, 0.25))
	best_row.add_child(bl)
	best_row.add_child(_best_time_val)
	vb.add_child(best_row)

	m.add_child(vb)
	card.add_child(m)
	hbox.add_child(card)

	# Compact Pause button for both Laptop & Mobile
	var pbtn := Button.new()
	pbtn.text = "||"
	pbtn.custom_minimum_size = Vector2(36, 36)
	pbtn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pbtn.pressed.connect(func(): toggle_pause())
	hbox.add_child(pbtn)

func _build_minimap() -> void:
	# Raised cleanly above the BIG steering buttons — ZERO overlap on phone or PC!
	_minimap = _MinimapControl.new()
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_minimap.position = Vector2(22, -402)
	_minimap.size = Vector2(180, 126)
	add_child(_minimap)

func _build_tachometer() -> void:
	_tacho = _TachometerControl.new()
	_tacho.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tacho.position = Vector2(-208, -210)
	_tacho.size = Vector2(192, 192)
	add_child(_tacho)

func _build_center_banners() -> void:
	_countdown_lbl = Label.new()
	_countdown_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_lbl.position = Vector2(-220, -140)
	_countdown_lbl.size = Vector2(440, 120)
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 76)
	_countdown_lbl.add_theme_color_override("font_color", Color.WHITE)
	_countdown_lbl.add_theme_constant_override("outline_size", 8)
	_countdown_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.9))
	_countdown_lbl.text = ""
	add_child(_countdown_lbl)

	_wrong_way_lbl = Label.new()
	_wrong_way_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wrong_way_lbl.position = Vector2(-120, 120)
	_wrong_way_lbl.size = Vector2(240, 44)
	_wrong_way_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_way_lbl.add_theme_font_size_override("font_size", 28)
	_wrong_way_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.18))
	_wrong_way_lbl.text = ""
	add_child(_wrong_way_lbl)

func _build_mobile_controls() -> void:
	_touch_root = Control.new()
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_root)

	# BIG, thumb-friendly Left & Right Steering Buttons (148 x 132 each!)
	var left_btn := _make_steer_btn("◀", Vector2(22, -162), Vector2(148, 132))
	left_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left_btn.button_down.connect(func(): GameState.touch_steer = 1.0)
	left_btn.button_up.connect(func(): if GameState.touch_steer > 0.0: GameState.touch_steer = 0.0)
	_touch_root.add_child(left_btn)

	var right_btn := _make_steer_btn("▶", Vector2(186, -162), Vector2(148, 132))
	right_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	right_btn.button_down.connect(func(): GameState.touch_steer = -1.0)
	right_btn.button_up.connect(func(): if GameState.touch_steer < 0.0: GameState.touch_steer = 0.0)
	_touch_root.add_child(right_btn)

	# Clean 2-PEDAL layout ONLY (no nitro/drift clutter!):
	# BIG Accelerator (Race) Pedal + SMALLER Brake/Reverse Pedal
	var gas_pedal := _PedalButton.new(true)
	gas_pedal.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gas_pedal.position = Vector2(-334, -206)
	gas_pedal.custom_minimum_size = Vector2(114, 184)
	gas_pedal.size = Vector2(114, 184)
	gas_pedal.button_down.connect(func(): GameState.touch_throttle = 1.0; gas_pedal.pressed_visual = true; gas_pedal.queue_redraw())
	gas_pedal.button_up.connect(func(): GameState.touch_throttle = 0.0; gas_pedal.pressed_visual = false; gas_pedal.queue_redraw())
	_touch_root.add_child(gas_pedal)

	var brk_pedal := _PedalButton.new(false)
	brk_pedal.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brk_pedal.position = Vector2(-446, -148)
	brk_pedal.custom_minimum_size = Vector2(96, 126)
	brk_pedal.size = Vector2(96, 126)
	brk_pedal.button_down.connect(func(): GameState.touch_brake = 1.0; brk_pedal.pressed_visual = true; brk_pedal.queue_redraw())
	brk_pedal.button_up.connect(func(): GameState.touch_brake = 0.0; brk_pedal.pressed_visual = false; brk_pedal.queue_redraw())
	_touch_root.add_child(brk_pedal)

	# Subtle Camera & Reset pills at top-right (out of the way of driving thumbs!)
	var cam_btn := _make_touch_btn("CAM", Vector2(-110, 124), Vector2(68, 36), Color(0.12, 0.14, 0.18, 0.66))
	cam_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cam_btn.pressed.connect(func(): camera_requested.emit())
	_touch_root.add_child(cam_btn)

	var rst_btn := _make_touch_btn("RST", Vector2(-186, 124), Vector2(68, 36), Color(0.12, 0.14, 0.18, 0.66))
	rst_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rst_btn.pressed.connect(func(): reset_car_requested.emit())
	_touch_root.add_child(rst_btn)

func _make_steer_btn(txt: String, pos: Vector2, sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 48)
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99, 0.94))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.14, 0.68)
	normal.corner_radius_top_left = 20
	normal.corner_radius_top_right = 20
	normal.corner_radius_bottom_left = 20
	normal.corner_radius_bottom_right = 20
	normal.border_width_left = 3
	normal.border_width_right = 3
	normal.border_width_top = 3
	normal.border_width_bottom = 3
	normal.border_color = Color(0.95, 0.96, 0.98, 0.42)

	var active := normal.duplicate() as StyleBoxFlat
	active.bg_color = Color(0.95, 0.40, 0.08, 0.85)
	active.border_color = Color(1.0, 1.0, 1.0, 0.92)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", active)
	return btn

func _make_touch_btn(txt: String, pos: Vector2, sz: Vector2, col: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.35)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn

func _build_pause_panel() -> void:
	_pause_panel = ColorRect.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_pause_panel as ColorRect).color = Color(0.03, 0.04, 0.06, 0.72)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-170, -155)
	card.custom_minimum_size = Vector2(340, 310)
	card.add_theme_stylebox_override("panel", _make_dark_panel(0.95, true))
	_pause_panel.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	var t := Label.new()
	t.text = "PAUSED"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 34)
	vb.add_child(t)

	for entry in [
		["RESUME", func(): toggle_pause(false); resume_requested.emit()],
		["RESTART RACE", func(): restart_requested.emit()],
		["TOGGLE MOBILE TOUCH", Callable(self, "_toggle_mobile_controls")],
		["MAIN MENU", func(): GameState.go_to_menu()],
	]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(entry[1])
		vb.add_child(b)

	m.add_child(vb)
	card.add_child(m)

func _build_finish_panel() -> void:
	_finish_panel = ColorRect.new()
	_finish_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_finish_panel as ColorRect).color = Color(0.03, 0.04, 0.06, 0.78)
	_finish_panel.visible = false
	add_child(_finish_panel)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-210, -170)
	card.custom_minimum_size = Vector2(420, 340)
	card.add_theme_stylebox_override("panel", _make_dark_panel(0.95, true))
	_finish_panel.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 26)
	m.add_theme_constant_override("margin_right", 26)
	m.add_theme_constant_override("margin_top", 22)
	m.add_theme_constant_override("margin_bottom", 22)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)

	_finish_title = Label.new()
	_finish_title.text = "FINISH!"
	_finish_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_title.add_theme_font_size_override("font_size", 42)
	_finish_title.add_theme_color_override("font_color", Color(0.96, 0.44, 0.09))
	vb.add_child(_finish_title)

	_finish_stats = Label.new()
	_finish_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_stats.add_theme_font_size_override("font_size", 18)
	vb.add_child(_finish_stats)

	var b1 := Button.new()
	b1.text = "RACE AGAIN"
	b1.custom_minimum_size = Vector2(0, 48)
	b1.pressed.connect(func(): restart_requested.emit())
	vb.add_child(b1)

	var b2 := Button.new()
	b2.text = "MAIN MENU"
	b2.custom_minimum_size = Vector2(0, 46)
	b2.pressed.connect(func(): GameState.go_to_menu())
	vb.add_child(b2)

	m.add_child(vb)
	card.add_child(m)

func toggle_pause(force_state: Variant = null) -> void:
	if _finish_panel.visible:
		return
	var next_p := (not get_tree().paused) if force_state == null else bool(force_state)
	get_tree().paused = next_p
	_pause_panel.visible = next_p

func show_countdown(txt: String, col: Color = Color.WHITE) -> void:
	_countdown_lbl.text = txt
	_countdown_lbl.add_theme_color_override("font_color", col)

func show_finish(position_rank: int, total_time: float, best_lap: float) -> void:
	_finish_title.text = "P%d FINISH!" % position_rank
	_finish_stats.text = "RACE TIME:  %s\nBEST LAP:  %s\nTRACK:  %s" % [
		GameState.format_time(total_time),
		GameState.format_time(best_lap),
		GameState.TRACK_NAME
	]
	_finish_panel.visible = true

func update_hud(player: PlayerCar, standings: Array, lap_time: float, last_lap: float, best_lap: float, minimap_cars: Array) -> void:
	var p_rank := 1
	for i in range(standings.size()):
		var entry: Dictionary = standings[i]
		var is_you: bool = entry["is_player"]
		if is_you:
			p_rank = i + 1
		if i < _lb_rows.size():
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.95, 0.96, 0.98, 0.94) if is_you else Color(0.06, 0.07, 0.09, 0.72)
			sb.border_width_left = 4
			sb.border_color = Color(0.95, 0.40, 0.08) if is_you else Color(0.45, 0.48, 0.52, 0.55)
			_lb_rows[i].add_theme_stylebox_override("panel", sb)
			_lb_texts[i].text = " %d  %s" % [i + 1, entry["name"]]
			_lb_texts[i].add_theme_color_override("font_color", Color(0.08, 0.09, 0.12) if is_you else Color(0.93, 0.94, 0.96))
			_lb_gaps[i].text = ("LEADER  " if i == 0 else "+%.1f  " % entry["gap"])
			_lb_gaps[i].add_theme_color_override("font_color", Color(0.18, 0.20, 0.24) if is_you else Color(0.75, 0.78, 0.82))

	_pos_val.text = "  %d / %d" % [p_rank, standings.size()]
	_lap_val.text = "  %d / %d" % [clampi(player.current_lap, 1, GameState.total_laps), GameState.total_laps]
	_lap_time_val.text = GameState.format_time(lap_time)
	_last_time_val.text = GameState.format_time(last_lap)
	_best_time_val.text = GameState.format_time(best_lap)

	_tacho.rpm = player.rpm
	_tacho.speed_kmh = player.speed_kmh
	_tacho.gear = player.gear
	_tacho.throttle = player.throttle_input
	_tacho.nitro = player.nitro_charge
	_tacho.abs_on = GameState.abs_enabled
	_tacho.tc_on = GameState.tc_enabled
	_tacho.abs_active = player.abs_triggered
	_tacho.tc_active = player.tc_triggered
	_tacho.queue_redraw()

	_minimap.car_markers = minimap_cars
	_minimap.queue_redraw()

func update_open_world_hud(player: PlayerCar, km_driven: float, zone_name: String, minimap_cars: Array) -> void:
	if _ow_zone_val != null:
		_ow_zone_val.text = zone_name
	if _ow_km_val != null:
		_ow_km_val.text = "DRIVEN: %.2f KM" % km_driven
	_tacho.rpm = player.rpm
	_tacho.speed_kmh = player.speed_kmh
	_tacho.gear = player.gear
	_tacho.throttle = player.throttle_input
	_tacho.nitro = player.nitro_charge
	_tacho.abs_on = GameState.abs_enabled
	_tacho.tc_on = GameState.tc_enabled
	_tacho.abs_active = player.abs_triggered
	_tacho.tc_active = player.tc_triggered
	_tacho.queue_redraw()
	_minimap.car_markers = minimap_cars
	_minimap.queue_redraw()


# ── Custom Vector Minimap Control (exact Monza circuit loop + dots!) ──
class _MinimapControl extends Control:
	var car_markers: Array = []

	func _draw() -> void:
		var wps := GameState.waypoints
		if wps.size() < 4:
			return
		var mnx := 1e9; var mxx := -1e9; var mnz := 1e9; var mxz := -1e9
		for wp in wps:
			mnx = minf(mnx, wp.x); mxx = maxf(mxx, wp.x)
			mnz = minf(mnz, wp.z); mxz = maxf(mxz, wp.z)
		var pad := 10.0
		var uw := size.x - pad * 2.0
		var uh := size.y - pad * 2.0
		var scale_f := minf(uw / maxf(1.0, mxx - mnx), uh / maxf(1.0, mxz - mnz))
		var ox := (size.x - (mxx - mnx) * scale_f) * 0.5
		var oy := (size.y - (mxz - mnz) * scale_f) * 0.5

		var pts := PackedVector2Array()
		for wp in wps:
			pts.append(Vector2(ox + (wp.x - mnx) * scale_f, oy + (wp.z - mnz) * scale_f))
		pts.append(pts[0])

		draw_polyline(pts, Color(0.05, 0.06, 0.08, 0.72), 6.5, true)
		draw_polyline(pts, Color(0.96, 0.96, 0.98, 0.92), 2.8, true)

		# Start line dot
		draw_circle(pts[0], 3.8, Color(1.0, 1.0, 1.0))

		# AI cars first, player orange dot on top!
		for m in car_markers:
			var wp_pos: Vector3 = m["pos"]
			var is_p: bool = m["is_player"]
			var pt := Vector2(ox + (wp_pos.x - mnx) * scale_f, oy + (wp_pos.z - mnz) * scale_f)
			if not is_p:
				draw_circle(pt, 3.6, Color(0.85, 0.88, 0.92, 0.92))
		for m in car_markers:
			if m["is_player"]:
				var wp_pos: Vector3 = m["pos"]
				var pt := Vector2(ox + (wp_pos.x - mnx) * scale_f, oy + (wp_pos.z - mnz) * scale_f)
				draw_circle(pt, 6.2, Color(0.05, 0.06, 0.08, 0.95))
				draw_circle(pt, 4.6, Color(0.96, 0.40, 0.08, 1.0))


# ── Custom Vector Circular Tachometer/Speedometer (exact Screenshot 1 style!) ──
class _TachometerControl extends Control:
	var rpm: float = 1200.0
	var speed_kmh: float = 0.0
	var gear: int = 1
	var throttle: float = 0.0
	var nitro: float = 1.0
	var abs_on: bool = true
	var tc_on: bool = true
	var abs_active: bool = false
	var tc_active: bool = false

	func _draw() -> void:
		var c := size * 0.5 + Vector2(6.0, 2.0)
		var r := minf(size.x, size.y) * 0.42

		# Dark circular dial background
		draw_circle(c, r, Color(0.07, 0.08, 0.10, 0.84))
		draw_arc(c, r, 0.0, TAU, 64, Color(0.32, 0.35, 0.40, 0.8), 2.5, true)

		# RPM sweep arc (-215 deg to +35 deg = 250 deg sweep)
		var start_a := deg_to_rad(145.0)
		var sweep := deg_to_rad(250.0)
		var red_start := start_a + sweep * 0.78
		var rpm_ratio := clampf(rpm / 9000.0, 0.0, 1.0)
		draw_arc(c, r - 9.0, start_a, red_start, 36, Color(0.88, 0.90, 0.93, 0.55), 5.0, true)
		draw_arc(c, r - 9.0, red_start, start_a + sweep, 16, Color(0.92, 0.14, 0.10, 0.92), 6.0, true)
		draw_arc(c, r - 9.0, start_a, start_a + sweep * rpm_ratio, 36, Color(0.98, 0.44, 0.09) if rpm_ratio > 0.78 else Color.WHITE, 6.0, true)

		# Tick marks 0..9
		var font := ThemeDB.fallback_font
		for i in range(10):
			var a := start_a + sweep * (float(i) / 9.0)
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * (r - 17.0), c + dir * (r - 5.0), Color(0.95, 0.2, 0.15) if i >= 7 else Color.WHITE, 2.0)
			var tp := c + dir * (r - 29.0) + Vector2(-4, 4)
			draw_string(font, tp, str(i), HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(0.95, 0.25, 0.18) if i >= 7 else Color(0.9, 0.9, 0.94))

		# Needle
		var na := start_a + sweep * rpm_ratio
		draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 14.0), Color(0.96, 0.40, 0.09), 3.0, true)

		# Vertical green throttle bar on left edge (exact Screenshot 1!)
		var bar_x := c.x - r - 12.0
		var bar_h := 88.0
		var bar_y := c.y - bar_h * 0.5
		draw_rect(Rect2(bar_x, bar_y, 7.0, bar_h), Color(0.08, 0.09, 0.12, 0.78))
		draw_rect(Rect2(bar_x, bar_y + bar_h * (1.0 - throttle), 7.0, bar_h * throttle), Color(0.22, 0.90, 0.34, 0.96))

		# Center Gear & Speed
		draw_string(font, c + Vector2(-22, 10), str(gear), HORIZONTAL_ALIGNMENT_CENTER, 44, 48, Color.WHITE)
		draw_string(font, c + Vector2(-36, 39), "%d" % int(round(speed_kmh)), HORIZONTAL_ALIGNMENT_CENTER, 72, 24, Color.WHITE)
		draw_string(font, c + Vector2(-24, 54), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(0.75, 0.78, 0.82))

		# ABS / TC badges
		var abs_col := Color(0.98, 0.75, 0.14) if abs_active else (Color(0.85, 0.88, 0.92) if abs_on else Color(0.35, 0.38, 0.42))
		var tc_col := Color(0.98, 0.75, 0.14) if tc_active else (Color(0.95, 0.72, 0.18) if tc_on else Color(0.35, 0.38, 0.42))
		draw_string(font, c + Vector2(-32, 72), "ABS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, abs_col)
		draw_string(font, c + Vector2(12, 72), "TC", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tc_col)


# ── Realistic Car Pedal Control (BIG Accelerator + SMALLER Brake!) ──
class _PedalButton extends Button:
	var is_gas: bool = true
	var pressed_visual: bool = false

	func _init(p_is_gas: bool = true) -> void:
		is_gas = p_is_gas
		text = ""
		flat = true
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var inset := 6.0 if pressed_visual else 0.0
		var body_rect := Rect2(r.position + Vector2(inset * 0.4, inset), r.size - Vector2(inset * 0.8, inset))

		var accent := Color(0.18, 0.88, 0.34, 0.95) if is_gas else Color(0.92, 0.20, 0.16, 0.95)
		var base_col := Color(0.14, 0.16, 0.20, 0.86) if not pressed_visual else (Color(0.14, 0.36, 0.20, 0.92) if is_gas else Color(0.42, 0.12, 0.12, 0.92))
		var border_col := accent if pressed_visual else Color(0.88, 0.90, 0.94, 0.50)

		# Pedal housing & border
		var sb := StyleBoxFlat.new()
		sb.bg_color = base_col
		sb.corner_radius_top_left = 14
		sb.corner_radius_top_right = 14
		sb.corner_radius_bottom_left = 10
		sb.corner_radius_bottom_right = 10
		sb.border_width_left = 3
		sb.border_width_right = 3
		sb.border_width_top = 3
		sb.border_width_bottom = 6 if is_gas else 5
		sb.border_color = border_col
		sb.draw(get_canvas_item(), body_rect)

		# Metallic rubber grip ribs across the pedal face
		var rib_count := 6 if is_gas else 4
		var top_pad := body_rect.position.y + 22.0
		var span_h := body_rect.size.y - 62.0
		for i in range(rib_count):
			var ry := top_pad + span_h * (float(i) / maxf(1.0, float(rib_count - 1)))
			var rib := Rect2(body_rect.position.x + 16.0, ry, body_rect.size.x - 32.0, 7.0)
			draw_rect(rib, Color(0.82, 0.85, 0.90, 0.32 if not pressed_visual else 0.52))

		# Colored indicator bar at bottom
		draw_rect(Rect2(body_rect.position.x + 12.0, body_rect.end.y - 34.0, body_rect.size.x - 24.0, 5.0), accent)

		# Clean label
		var font := ThemeDB.fallback_font
		var lbl := "GAS" if is_gas else "BRAKE"
		draw_string(font, Vector2(body_rect.position.x, body_rect.end.y - 12.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, body_rect.size.x, 14 if is_gas else 13, Color(0.95, 0.96, 0.98, 0.92))
