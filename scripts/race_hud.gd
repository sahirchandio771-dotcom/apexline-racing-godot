class_name RaceHUD
extends CanvasLayer
## Ultra-clean NFS / Screenshot-1 racing HUD with:
## - True MULTI-TOUCH + THUMB-SLIDE steering & 2-pedal layout (BIG Gas + SMALL Brake!)
## - Raised Monza minimap cleanly above big steering pads (zero overlap!)
## - Sleek glass top-left Position/Lap/Leaderboard OR Open World Free Roam card
## - Crisp top-right Lap Timer + minimal Pause/Cam/Reset pills
## - Clean circular RPM Tachometer/Speedometer/Gear/ABS/TC dial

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
var _tacho: _TachometerControl
var _minimap: _MinimapControl
var _touch_overlay: _MultiTouchOverlay
var _touch_top_btns: Control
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
	var vis := GameState.should_show_mobile_controls()
	if _touch_overlay != null:
		_touch_overlay.visible = vis
	if _touch_top_btns != null:
		_touch_top_btns.visible = vis

func _toggle_mobile_controls() -> void:
	GameState.mobile_controls_mode = 2 if GameState.should_show_mobile_controls() else 1
	GameState.save_settings()
	refresh_mobile_visibility()

func _glass_box(alpha: float = 0.72, accent_top: bool = false, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, alpha)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = 3 if accent_top else 1
	sb.border_color = Color(0.96, 0.42, 0.09, 0.95) if accent_top else Color(1.0, 1.0, 1.0, 0.14)
	return sb

func _sleek_btn_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = border
	return sb

func _build_top_left_hud() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vbox.position = Vector2(22, 18)
	vbox.add_theme_constant_override("separation", 5)
	add_child(vbox)
	_race_top_left = vbox

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var pos_card := PanelContainer.new()
	pos_card.add_theme_stylebox_override("panel", _glass_box(0.80, true, 6))
	pos_card.custom_minimum_size = Vector2(118, 58)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", -4)
	var pt := Label.new()
	pt.text = "   POS"
	pt.add_theme_font_size_override("font_size", 10)
	pt.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	pvb.add_child(pt)
	_pos_val = Label.new()
	_pos_val.text = "  4 / 6"
	_pos_val.add_theme_font_size_override("font_size", 28)
	_pos_val.add_theme_color_override("font_color", Color.WHITE)
	pvb.add_child(_pos_val)
	pos_card.add_child(pvb)
	hdr.add_child(pos_card)

	var lap_card := PanelContainer.new()
	lap_card.add_theme_stylebox_override("panel", _glass_box(0.80, false, 6))
	lap_card.custom_minimum_size = Vector2(114, 58)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", -4)
	var lt := Label.new()
	lt.text = "   LAP"
	lt.add_theme_font_size_override("font_size", 10)
	lt.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	lvb.add_child(lt)
	_lap_val = Label.new()
	_lap_val.text = "  1 / %d" % GameState.total_laps
	_lap_val.add_theme_font_size_override("font_size", 28)
	_lap_val.add_theme_color_override("font_color", Color.WHITE)
	lvb.add_child(_lap_val)
	lap_card.add_child(lvb)
	hdr.add_child(lap_card)

	for i in range(6):
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(238, 22)
		var h := HBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 12)
		var gap_lbl := Label.new()
		gap_lbl.add_theme_font_size_override("font_size", 11)
		gap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	card.custom_minimum_size = Vector2(246, 78)
	card.add_theme_stylebox_override("panel", _glass_box(0.80, true, 8))
	card.visible = false
	add_child(card)
	_open_world_panel = card

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)

	var tag := Label.new()
	tag.text = "FREE ROAM  •  OPEN WORLD"
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(0.96, 0.44, 0.09))
	vb.add_child(tag)

	_ow_zone_val = Label.new()
	_ow_zone_val.text = "MAIN STRAIGHT"
	_ow_zone_val.add_theme_font_size_override("font_size", 21)
	_ow_zone_val.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_ow_zone_val)

	_ow_km_val = Label.new()
	_ow_km_val.text = "0.00 KM DRIVEN"
	_ow_km_val.add_theme_font_size_override("font_size", 12)
	_ow_km_val.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
	vb.add_child(_ow_km_val)

	m.add_child(vb)
	card.add_child(m)

func _build_top_right_hud() -> void:
	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hbox.position = Vector2(-262, 18)
	hbox.add_theme_constant_override("separation", 8)
	add_child(hbox)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _glass_box(0.80, false, 8))
	card.custom_minimum_size = Vector2(198, 86)
	_race_top_right = card
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)

	var title := Label.new()
	title.text = "LAP TIME"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	vb.add_child(title)

	_lap_time_val = Label.new()
	_lap_time_val.text = "0:00.000"
	_lap_time_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lap_time_val.add_theme_font_size_override("font_size", 26)
	_lap_time_val.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_lap_time_val)

	var lr := HBoxContainer.new()
	var ll := Label.new()
	ll.text = "LAST"
	ll.add_theme_font_size_override("font_size", 10)
	ll.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80))
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_last_time_val = Label.new()
	_last_time_val.text = "--:--.---"
	_last_time_val.add_theme_font_size_override("font_size", 11)
	lr.add_child(ll); lr.add_child(_last_time_val)
	vb.add_child(lr)

	var br := HBoxContainer.new()
	var bl := Label.new()
	bl.text = "BEST"
	bl.add_theme_font_size_override("font_size", 10)
	bl.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80))
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_best_time_val = Label.new()
	_best_time_val.text = GameState.format_time(GameState.best_lap_time)
	_best_time_val.add_theme_font_size_override("font_size", 11)
	_best_time_val.add_theme_color_override("font_color", Color(0.96, 0.70, 0.25))
	br.add_child(bl); br.add_child(_best_time_val)
	vb.add_child(br)

	m.add_child(vb)
	card.add_child(m)
	hbox.add_child(card)

	var pbtn := _make_pill_btn("II", Vector2(40, 40))
	pbtn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pbtn.pressed.connect(func(): toggle_pause())
	hbox.add_child(pbtn)

func _build_minimap() -> void:
	_minimap = _MinimapControl.new()
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_minimap.position = Vector2(22, -330)
	_minimap.size = Vector2(172, 118)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_minimap)

func _build_tachometer() -> void:
	_tacho = _TachometerControl.new()
	_tacho.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tacho.position = Vector2(-202, -206)
	_tacho.size = Vector2(186, 186)
	_tacho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tacho)

func _build_center_banners() -> void:
	_countdown_lbl = Label.new()
	_countdown_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_lbl.position = Vector2(-220, -135)
	_countdown_lbl.size = Vector2(440, 110)
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 74)
	_countdown_lbl.add_theme_color_override("font_color", Color.WHITE)
	_countdown_lbl.add_theme_constant_override("outline_size", 8)
	_countdown_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.92))
	_countdown_lbl.text = ""
	add_child(_countdown_lbl)

func _build_mobile_controls() -> void:
	# Custom multi-touch overlay: supports holding STEER + GAS simultaneously AND sliding Left <-> Right!
	_touch_overlay = _MultiTouchOverlay.new()
	_touch_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_overlay)

	# Small minimal CAM & RST pills under top-right timer
	_touch_top_btns = HBoxContainer.new()
	_touch_top_btns.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_touch_top_btns.position = Vector2(-178, 114)
	(_touch_top_btns as HBoxContainer).add_theme_constant_override("separation", 8)
	add_child(_touch_top_btns)

	var cam_b := _make_pill_btn("CAM", Vector2(58, 32))
	cam_b.pressed.connect(func(): camera_requested.emit())
	_touch_top_btns.add_child(cam_b)

	var rst_b := _make_pill_btn("RST", Vector2(58, 32))
	rst_b.pressed.connect(func(): reset_car_requested.emit())
	_touch_top_btns.add_child(rst_b)

func _make_pill_btn(txt: String, sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var n := _sleek_btn_style(Color(0.06, 0.08, 0.11, 0.72), Color(1.0, 1.0, 1.0, 0.25), 8)
	var p := _sleek_btn_style(Color(0.95, 0.40, 0.08, 0.88), Color(1.0, 1.0, 1.0, 0.85), 8)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", n)
	btn.add_theme_stylebox_override("pressed", p)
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
	card.add_theme_stylebox_override("panel", _glass_box(0.95, true, 10))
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
	t.add_theme_font_size_override("font_size", 32)
	vb.add_child(t)

	for entry in [
		["RESUME", func(): toggle_pause(false); resume_requested.emit()],
		["RESTART", func(): restart_requested.emit()],
		["TOGGLE MOBILE TOUCH", Callable(self, "_toggle_mobile_controls")],
		["MAIN MENU", func(): GameState.go_to_menu()],
	]:
		var b := _make_pill_btn(entry[0], Vector2(0, 44))
		b.add_theme_font_size_override("font_size", 15)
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
	card.position = Vector2(-210, -165)
	card.custom_minimum_size = Vector2(420, 330)
	card.add_theme_stylebox_override("panel", _glass_box(0.95, true, 10))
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
	_finish_stats.add_theme_font_size_override("font_size", 17)
	vb.add_child(_finish_stats)

	var b1 := _make_pill_btn("RACE AGAIN", Vector2(0, 46))
	b1.add_theme_font_size_override("font_size", 16)
	b1.pressed.connect(func(): restart_requested.emit())
	vb.add_child(b1)

	var b2 := _make_pill_btn("MAIN MENU", Vector2(0, 44))
	b2.add_theme_font_size_override("font_size", 15)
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
			sb.bg_color = Color(0.96, 0.97, 0.99, 0.94) if is_you else Color(0.05, 0.06, 0.09, 0.68)
			sb.border_width_left = 4
			sb.border_color = Color(0.96, 0.42, 0.09) if is_you else Color(0.48, 0.52, 0.58, 0.45)
			sb.corner_radius_top_right = 4
			sb.corner_radius_bottom_right = 4
			_lb_rows[i].add_theme_stylebox_override("panel", sb)
			_lb_texts[i].text = " %d  %s" % [i + 1, entry["name"]]
			_lb_texts[i].add_theme_color_override("font_color", Color(0.08, 0.09, 0.12) if is_you else Color(0.94, 0.95, 0.97))
			_lb_gaps[i].text = ("LEAD  " if i == 0 else "+%.1f  " % entry["gap"])
			_lb_gaps[i].add_theme_color_override("font_color", Color(0.18, 0.20, 0.24) if is_you else Color(0.75, 0.78, 0.82))

	_pos_val.text = "  %d / %d" % [p_rank, standings.size()]
	_lap_val.text = "  %d / %d" % [clampi(player.current_lap, 1, GameState.total_laps), GameState.total_laps]
	_lap_time_val.text = GameState.format_time(lap_time)
	_last_time_val.text = GameState.format_time(last_lap)
	_best_time_val.text = GameState.format_time(best_lap)
	_sync_gauges(player, minimap_cars)

func update_open_world_hud(player: PlayerCar, km_driven: float, zone_name: String, minimap_cars: Array) -> void:
	if _ow_zone_val != null:
		_ow_zone_val.text = zone_name
	if _ow_km_val != null:
		_ow_km_val.text = "%.2f KM DRIVEN" % km_driven
	_sync_gauges(player, minimap_cars)

func _sync_gauges(player: PlayerCar, minimap_cars: Array) -> void:
	_tacho.rpm = player.rpm
	_tacho.speed_kmh = player.speed_kmh
	_tacho.gear = player.gear
	_tacho.throttle = player.throttle_input
	_tacho.abs_on = GameState.abs_enabled
	_tacho.tc_on = GameState.tc_enabled
	_tacho.abs_active = player.abs_triggered
	_tacho.tc_active = player.tc_triggered
	_tacho.queue_redraw()
	_minimap.car_markers = minimap_cars
	_minimap.queue_redraw()


# ── TRUE MULTI-TOUCH + THUMB-SLIDE MOBILE CONTROLS ──
class _MultiTouchOverlay extends Control:
	var _fingers: Dictionary = {} # finger_index -> "left" | "right" | "gas" | "brake"
	var _mouse_down_action: String = ""

	func _left_rect() -> Rect2:
		return Rect2(22.0, size.y - 160.0, 150.0, 134.0)

	func _right_rect() -> Rect2:
		return Rect2(186.0, size.y - 160.0, 150.0, 134.0)

	func _gas_rect() -> Rect2:
		return Rect2(size.x - 332.0, size.y - 208.0, 114.0, 184.0)

	func _brake_rect() -> Rect2:
		return Rect2(size.x - 446.0, size.y - 150.0, 96.0, 126.0)

	func _hit_action(pos: Vector2) -> String:
		if _left_rect().has_point(pos): return "left"
		if _right_rect().has_point(pos): return "right"
		if _gas_rect().has_point(pos): return "gas"
		if _brake_rect().has_point(pos): return "brake"
		return ""

	func _apply_state() -> void:
		var l := false; var r := false; var g := false; var b := false
		for act in _fingers.values():
			if act == "left": l = true
			elif act == "right": r = true
			elif act == "gas": g = true
			elif act == "brake": b = true
		if _mouse_down_action == "left": l = true
		elif _mouse_down_action == "right": r = true
		elif _mouse_down_action == "gas": g = true
		elif _mouse_down_action == "brake": b = true
		GameState.touch_steer = (1.0 if l else 0.0) - (1.0 if r else 0.0)
		GameState.touch_throttle = 1.0 if g else 0.0
		GameState.touch_brake = 1.0 if b else 0.0
		queue_redraw()

	func _input(event: InputEvent) -> void:
		if not visible or get_tree().paused:
			return
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				var act := _hit_action(st.position)
				if act != "":
					_fingers[st.index] = act
					_apply_state()
					get_viewport().set_input_as_handled()
			else:
				if _fingers.has(st.index):
					_fingers.erase(st.index)
					_apply_state()
					get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if _fingers.has(sd.index):
				# Smooth thumb-slide Left <-> Right and Gas <-> Brake!
				var new_act := _hit_action(sd.position)
				if new_act != "":
					_fingers[sd.index] = new_act
				_apply_state()
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var act := _hit_action(event.position)
				if act != "":
					_mouse_down_action = act
					_apply_state()
					get_viewport().set_input_as_handled()
			elif _mouse_down_action != "":
				_mouse_down_action = ""
				_apply_state()
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion and _mouse_down_action != "":
			var act := _hit_action(event.position)
			if act != "":
				_mouse_down_action = act
				_apply_state()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var l_on := GameState.touch_steer > 0.1
		var r_on := GameState.touch_steer < -0.1
		var g_on := GameState.touch_throttle > 0.1
		var b_on := GameState.touch_brake > 0.1

		_draw_steer_pad(_left_rect(), "◀", l_on, font)
		_draw_steer_pad(_right_rect(), "▶", r_on, font)
		_draw_pedal(_gas_rect(), true, g_on, font)
		_draw_pedal(_brake_rect(), false, b_on, font)

	func _draw_steer_pad(rect: Rect2, glyph: String, active: bool, font: Font) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.95, 0.40, 0.08, 0.78) if active else Color(0.05, 0.07, 0.10, 0.56)
		sb.corner_radius_top_left = 22
		sb.corner_radius_top_right = 22
		sb.corner_radius_bottom_left = 22
		sb.corner_radius_bottom_right = 22
		sb.border_width_left = 2; sb.border_width_right = 2; sb.border_width_top = 2; sb.border_width_bottom = 2
		sb.border_color = Color(1.0, 1.0, 1.0, 0.90 if active else 0.34)
		sb.draw(get_canvas_item(), rect)
		draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.62), glyph, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 48, Color(1, 1, 1, 0.96 if active else 0.88))

	func _draw_pedal(rect: Rect2, is_gas: bool, active: bool, font: Font) -> void:
		var inset := 6.0 if active else 0.0
		var r := Rect2(rect.position + Vector2(inset * 0.4, inset), rect.size - Vector2(inset * 0.8, inset))
		var accent := Color(0.18, 0.90, 0.34, 0.96) if is_gas else Color(0.95, 0.22, 0.18, 0.96)
		var sb := StyleBoxFlat.new()
		sb.bg_color = (Color(0.12, 0.36, 0.18, 0.88) if is_gas else Color(0.42, 0.12, 0.12, 0.88)) if active else Color(0.08, 0.10, 0.14, 0.72)
		sb.corner_radius_top_left = 14; sb.corner_radius_top_right = 14
		sb.corner_radius_bottom_left = 10; sb.corner_radius_bottom_right = 10
		sb.border_width_left = 2; sb.border_width_right = 2; sb.border_width_top = 2; sb.border_width_bottom = 5
		sb.border_color = accent if active else Color(1.0, 1.0, 1.0, 0.38)
		sb.draw(get_canvas_item(), r)
		var ribs := 6 if is_gas else 4
		for i in range(ribs):
			var ry := r.position.y + 22.0 + (r.size.y - 64.0) * (float(i) / maxf(1.0, float(ribs - 1)))
			draw_rect(Rect2(r.position.x + 16.0, ry, r.size.x - 32.0, 6.0), Color(0.88, 0.90, 0.94, 0.46 if active else 0.24))
		draw_rect(Rect2(r.position.x + 12.0, r.end.y - 34.0, r.size.x - 24.0, 4.5), accent)
		draw_string(font, Vector2(r.position.x, r.end.y - 12.0), "GAS" if is_gas else "BRAKE", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, 0.92))


# ── Custom Vector Minimap Control ──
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
		var sf := minf((size.x - pad * 2.0) / maxf(1.0, mxx - mnx), (size.y - pad * 2.0) / maxf(1.0, mxz - mnz))
		var ox := (size.x - (mxx - mnx) * sf) * 0.5
		var oy := (size.y - (mxz - mnz) * sf) * 0.5
		var pts := PackedVector2Array()
		for wp in wps:
			pts.append(Vector2(ox + (wp.x - mnx) * sf, oy + (wp.z - mnz) * sf))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.04, 0.05, 0.07, 0.72), 6.0, true)
		draw_polyline(pts, Color(0.96, 0.97, 0.99, 0.92), 2.5, true)
		for m in car_markers:
			if not m["is_player"]:
				var p: Vector3 = m["pos"]
				draw_circle(Vector2(ox + (p.x - mnx) * sf, oy + (p.z - mnz) * sf), 3.4, Color(0.86, 0.90, 0.94, 0.90))
		for m in car_markers:
			if m["is_player"]:
				var p: Vector3 = m["pos"]
				var pt := Vector2(ox + (p.x - mnx) * sf, oy + (p.z - mnz) * sf)
				draw_circle(pt, 5.8, Color(0.05, 0.06, 0.08, 0.95))
				draw_circle(pt, 4.2, Color(0.96, 0.42, 0.09, 1.0))


# ── Custom Clean Circular Tachometer/Speedometer ──
class _TachometerControl extends Control:
	var rpm: float = 1200.0
	var speed_kmh: float = 0.0
	var gear: int = 1
	var throttle: float = 0.0
	var abs_on: bool = true
	var tc_on: bool = true
	var abs_active: bool = false
	var tc_active: bool = false

	func _draw() -> void:
		var c := size * 0.5 + Vector2(4.0, 2.0)
		var r := minf(size.x, size.y) * 0.43
		draw_circle(c, r, Color(0.05, 0.06, 0.09, 0.80))
		draw_arc(c, r, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.16), 2.0, true)

		var sa := deg_to_rad(145.0)
		var sw := deg_to_rad(250.0)
		var red_a := sa + sw * 0.78
		var rr := clampf(rpm / 9000.0, 0.0, 1.0)
		draw_arc(c, r - 9.0, sa, red_a, 32, Color(0.90, 0.92, 0.95, 0.42), 4.5, true)
		draw_arc(c, r - 9.0, red_a, sa + sw, 14, Color(0.94, 0.16, 0.12, 0.92), 5.5, true)
		draw_arc(c, r - 9.0, sa, sa + sw * rr, 32, Color(0.96, 0.42, 0.09) if rr > 0.78 else Color.WHITE, 5.5, true)

		var font := ThemeDB.fallback_font
		for i in range(10):
			var a := sa + sw * (float(i) / 9.0)
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * (r - 16.0), c + dir * (r - 5.0), Color(0.95, 0.22, 0.16) if i >= 7 else Color.WHITE, 2.0)
			var tp := c + dir * (r - 27.0) + Vector2(-4, 4)
			draw_string(font, tp, str(i), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(0.96, 0.26, 0.18) if i >= 7 else Color(0.90, 0.92, 0.96))

		var na := sa + sw * rr
		draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 14.0), Color(0.96, 0.42, 0.09), 2.8, true)

		# Clean throttle bar
		var bx := c.x - r - 11.0
		var bh := 78.0
		var by := c.y - bh * 0.5
		draw_rect(Rect2(bx, by, 6.0, bh), Color(0.08, 0.09, 0.12, 0.76))
		draw_rect(Rect2(bx, by + bh * (1.0 - throttle), 6.0, bh * throttle), Color(0.20, 0.90, 0.34, 0.95))

		draw_string(font, c + Vector2(-20, 10), str(gear), HORIZONTAL_ALIGNMENT_CENTER, 40, 44, Color.WHITE)
		draw_string(font, c + Vector2(-34, 36), "%d" % int(round(speed_kmh)), HORIZONTAL_ALIGNMENT_CENTER, 68, 22, Color.WHITE)
		draw_string(font, c + Vector2(-22, 50), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 44, 10, Color(0.76, 0.80, 0.85))
		draw_string(font, c + Vector2(-30, 68), "ABS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.98, 0.76, 0.14) if abs_active else (Color(0.86, 0.90, 0.94) if abs_on else Color(0.35, 0.38, 0.42)))
		draw_string(font, c + Vector2(12, 68), "TC", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.98, 0.76, 0.14) if tc_active else (Color(0.96, 0.72, 0.18) if tc_on else Color(0.35, 0.38, 0.42)))
