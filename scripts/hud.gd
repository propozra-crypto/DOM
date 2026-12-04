class_name CyberHud
extends CanvasLayer

signal joystick_changed(vec: Vector2)
signal look_dragged(relative: Vector2)
signal dash_requested
signal restart_requested

const JOY_RADIUS: float = 72.0
const KNOB_RADIUS: float = 30.0

var _root: Control
var _flash_rect: ColorRect

# Top HUD widgets
var _hp_bar: ProgressBar
var _hp_fill_style: StyleBoxFlat
var _hp_value_label: Label
var _wave_label: Label
var _enemies_label: Label
var _score_label: Label
var _restart_btn: Button

# Center crosshair & banner
var _reticle_ctrl: _ReticleControl
var _lock_label: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _banner_timer: float = 0.0

# Game Over modal
var _gameover_panel: PanelContainer
var _gameover_stats: Label
var _gameover_btn: Button

# Mobile controls: Virtual Joystick (left) & Dash Button (right)
var _joy_ring: Panel
var _joy_knob: Panel
var _joy_ring_style: StyleBoxFlat
var _joy_knob_style: StyleBoxFlat
var _joy_default_center: Vector2 = Vector2(156.0, 548.0)
var _joy_center: Vector2 = Vector2(156.0, 548.0)
var _joy_touch_id: int = -1

var _dash_panel: Panel
var _dash_style: StyleBoxFlat
var _dash_title: Label
var _dash_sub: Label

var _look_touch_id: int = -1
var _flash_alpha: float = 0.0
var _flash_color: Color = Color(1.0, 0.1, 0.25, 0.0)


func _ready() -> void:
	layer = 10

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Fullscreen damage / dash tint flash
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_root.add_child(_flash_rect)

	_build_top_hud()
	_build_crosshair_and_banners()
	_build_virtual_joystick()
	_build_dash_button()
	_build_gameover_modal()

	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func _make_glass_style(
	bg: Color,
	border: Color,
	radius: int = 12,
	border_w: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(border.r, border.g, border.b, 0.22)
	sb.shadow_size = 6
	return sb


func _build_top_hud() -> void:
	# 1. Top-Left HP Panel
	var hp_panel := PanelContainer.new()
	hp_panel.position = Vector2(22.0, 18.0)
	hp_panel.custom_minimum_size = Vector2(300.0, 68.0)
	hp_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.025, 0.05, 0.11, 0.74), Color(0.0, 0.92, 1.0, 0.88), 12, 2)
	)
	hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hp_panel)

	var hp_vbox := VBoxContainer.new()
	hp_vbox.add_theme_constant_override("separation", 6)
	hp_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.add_child(hp_vbox)

	var hp_header := HBoxContainer.new()
	hp_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_vbox.add_child(hp_header)

	var hp_title := Label.new()
	hp_title.text = "КИБЕР-БРОНЯ"
	hp_title.add_theme_font_size_override("font_size", 15)
	hp_title.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	hp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_header.add_child(hp_title)

	_hp_value_label = Label.new()
	_hp_value_label.text = "100 / 100"
	_hp_value_label.add_theme_font_size_override("font_size", 15)
	_hp_value_label.add_theme_color_override("font_color", Color(0.9, 1.0, 1.0))
	hp_header.add_child(_hp_value_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(268.0, 18.0)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.015, 0.025, 0.05, 0.9)
	bg_sb.set_corner_radius_all(7)
	bg_sb.set_border_width_all(1)
	bg_sb.border_color = Color(0.12, 0.32, 0.45, 0.7)

	_hp_fill_style = StyleBoxFlat.new()
	_hp_fill_style.bg_color = Color(0.0, 0.95, 0.82, 0.95)
	_hp_fill_style.set_corner_radius_all(6)

	_hp_bar.add_theme_stylebox_override("background", bg_sb)
	_hp_bar.add_theme_stylebox_override("fill", _hp_fill_style)
	hp_vbox.add_child(_hp_bar)

	# 2. Top-Center Wave & Score Panel
	var center_panel := PanelContainer.new()
	center_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center_panel.position = Vector2(0.0, 18.0)
	center_panel.custom_minimum_size = Vector2(360.0, 64.0)
	center_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.03, 0.045, 0.10, 0.74), Color(1.0, 0.18, 0.68, 0.86), 12, 2)
	)
	center_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center_panel)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_hbox.add_theme_constant_override("separation", 24)
	stats_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_panel.add_child(stats_hbox)

	_wave_label = Label.new()
	_wave_label.text = "ВОЛНА 1"
	_wave_label.add_theme_font_size_override("font_size", 22)
	_wave_label.add_theme_color_override("font_color", Color(0.15, 0.96, 1.0))
	stats_hbox.add_child(_wave_label)

	_enemies_label = Label.new()
	_enemies_label.text = "ДРОНЫ: 0"
	_enemies_label.add_theme_font_size_override("font_size", 17)
	_enemies_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.78))
	stats_hbox.add_child(_enemies_label)

	_score_label = Label.new()
	_score_label.text = "СЧЕТ: 0"
	_score_label.add_theme_font_size_override("font_size", 17)
	_score_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	stats_hbox.add_child(_score_label)

	# 3. Top-Right Restart Button
	_restart_btn = Button.new()
	_restart_btn.text = "↻ РЕСТАРТ"
	_restart_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_restart_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_restart_btn.position = Vector2(-22.0, 18.0)
	_restart_btn.custom_minimum_size = Vector2(154.0, 52.0)
	_restart_btn.focus_mode = Control.FOCUS_NONE
	_restart_btn.add_theme_font_size_override("font_size", 17)
	_restart_btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))

	var btn_norm := _make_glass_style(Color(0.06, 0.08, 0.16, 0.78), Color(0.0, 0.9, 1.0, 0.85), 10, 2)
	var btn_hover := _make_glass_style(Color(0.10, 0.16, 0.28, 0.88), Color(0.3, 0.98, 1.0, 1.0), 10, 2)
	var btn_press := _make_glass_style(Color(0.22, 0.06, 0.18, 0.92), Color(1.0, 0.2, 0.7, 1.0), 10, 2)
	_restart_btn.add_theme_stylebox_override("normal", btn_norm)
	_restart_btn.add_theme_stylebox_override("hover", btn_hover)
	_restart_btn.add_theme_stylebox_override("pressed", btn_press)
	_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	_root.add_child(_restart_btn)


func _build_crosshair_and_banners() -> void:
	_reticle_ctrl = _ReticleControl.new()
	_reticle_ctrl.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_ctrl.size = Vector2(80.0, 80.0)
	_reticle_ctrl.position = Vector2(-40.0, -40.0)
	_reticle_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_reticle_ctrl)

	_lock_label = Label.new()
	_lock_label.text = "АВТООГОНЬ"
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_label.set_anchors_preset(Control.PRESET_CENTER)
	_lock_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lock_label.position = Vector2(-70.0, 28.0)
	_lock_label.custom_minimum_size = Vector2(140.0, 24.0)
	_lock_label.add_theme_font_size_override("font_size", 13)
	_lock_label.add_theme_color_override("font_color", Color(1.0, 0.24, 0.45))
	_lock_label.visible = false
	_lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lock_label)

	# Wave announcement banner
	_banner_panel = PanelContainer.new()
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_panel.position = Vector2(0.0, 98.0)
	_banner_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.03, 0.06, 0.14, 0.80), Color(0.0, 0.95, 1.0, 0.9), 10, 2)
	)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_root.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 20)
	_banner_label.add_theme_color_override("font_color", Color(0.75, 0.98, 1.0))
	_banner_panel.add_child(_banner_label)


func _build_virtual_joystick() -> void:
	_joy_ring = Panel.new()
	_joy_ring.size = Vector2(JOY_RADIUS * 2.0, JOY_RADIUS * 2.0)
	_joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_joy_ring_style = StyleBoxFlat.new()
	_joy_ring_style.bg_color = Color(0.03, 0.07, 0.14, 0.42)
	_joy_ring_style.border_color = Color(0.0, 0.90, 1.0, 0.68)
	_joy_ring_style.set_border_width_all(3)
	_joy_ring_style.set_corner_radius_all(999)
	_joy_ring_style.shadow_color = Color(0.0, 0.85, 1.0, 0.20)
	_joy_ring_style.shadow_size = 8
	_joy_ring.add_theme_stylebox_override("panel", _joy_ring_style)
	_root.add_child(_joy_ring)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(KNOB_RADIUS * 2.0, KNOB_RADIUS * 2.0)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_joy_knob_style = StyleBoxFlat.new()
	_joy_knob_style.bg_color = Color(0.0, 0.92, 1.0, 0.78)
	_joy_knob_style.border_color = Color(0.85, 1.0, 1.0, 0.95)
	_joy_knob_style.set_border_width_all(2)
	_joy_knob_style.set_corner_radius_all(999)
	_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style)
	_joy_ring.add_child(_joy_knob)

	_set_joystick_visual(_joy_default_center, Vector2.ZERO)


func _build_dash_button() -> void:
	_dash_panel = Panel.new()
	_dash_panel.size = Vector2(128.0, 128.0)
	_dash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_dash_style = StyleBoxFlat.new()
	_dash_style.bg_color = Color(0.08, 0.04, 0.16, 0.68)
	_dash_style.border_color = Color(1.0, 0.18, 0.68, 0.92)
	_dash_style.set_border_width_all(3)
	_dash_style.set_corner_radius_all(999)
	_dash_style.shadow_color = Color(1.0, 0.15, 0.65, 0.32)
	_dash_style.shadow_size = 10
	_dash_panel.add_theme_stylebox_override("panel", _dash_style)
	_root.add_child(_dash_panel)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_panel.add_child(vbox)

	_dash_title = Label.new()
	_dash_title.text = "РЫВОК"
	_dash_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dash_title.add_theme_font_size_override("font_size", 20)
	_dash_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.98))
	vbox.add_child(_dash_title)

	_dash_sub = Label.new()
	_dash_sub.text = "ГОТОВ"
	_dash_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dash_sub.add_theme_font_size_override("font_size", 13)
	_dash_sub.add_theme_color_override("font_color", Color(0.2, 0.98, 1.0))
	vbox.add_child(_dash_sub)


func _build_gameover_modal() -> void:
	_gameover_panel = PanelContainer.new()
	_gameover_panel.set_anchors_preset(Control.PRESET_CENTER)
	_gameover_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gameover_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_gameover_panel.custom_minimum_size = Vector2(420.0, 230.0)
	_gameover_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.04, 0.03, 0.09, 0.92), Color(1.0, 0.18, 0.45, 0.95), 16, 3)
	)
	_gameover_panel.visible = false
	_root.add_child(_gameover_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	_gameover_panel.add_child(vbox)

	var title := Label.new()
	title.text = "СИСТЕМА ОТКЛЮЧЕНА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.24, 0.48))
	vbox.add_child(title)

	_gameover_stats = Label.new()
	_gameover_stats.text = "ВОЛНА: 1   |   СЧЕТ: 0"
	_gameover_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_stats.add_theme_font_size_override("font_size", 19)
	_gameover_stats.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0))
	vbox.add_child(_gameover_stats)

	_gameover_btn = Button.new()
	_gameover_btn.text = "↻ ЗАПУСТИТЬ ЗАНОВО"
	_gameover_btn.custom_minimum_size = Vector2(260.0, 54.0)
	_gameover_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gameover_btn.focus_mode = Control.FOCUS_NONE
	_gameover_btn.add_theme_font_size_override("font_size", 19)
	_gameover_btn.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0))
	_gameover_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.0, 0.36, 0.48, 0.88), Color(0.0, 0.96, 1.0, 1.0), 12, 2)
	)
	_gameover_btn.add_theme_stylebox_override(
		"hover",
		_make_glass_style(Color(0.0, 0.48, 0.62, 0.95), Color(0.5, 1.0, 1.0, 1.0), 12, 2)
	)
	_gameover_btn.add_theme_stylebox_override(
		"pressed",
		_make_glass_style(Color(0.35, 0.08, 0.28, 0.95), Color(1.0, 0.3, 0.8, 1.0), 12, 2)
	)
	_gameover_btn.pressed.connect(func() -> void: restart_requested.emit())
	vbox.add_child(_gameover_btn)


func _on_viewport_resized() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	_joy_default_center = Vector2(154.0, vp_size.y - 148.0)
	if _joy_touch_id == -1:
		_joy_center = _joy_default_center
		_set_joystick_visual(_joy_center, Vector2.ZERO)
	if _dash_panel != null:
		_dash_panel.position = Vector2(vp_size.x - 168.0, vp_size.y - 166.0)


func _set_joystick_visual(center_pos: Vector2, knob_offset: Vector2) -> void:
	if _joy_ring == null or _joy_knob == null:
		return
	_joy_ring.position = center_pos - Vector2(JOY_RADIUS, JOY_RADIUS)
	_joy_knob.position = Vector2(JOY_RADIUS - KNOB_RADIUS, JOY_RADIUS - KNOB_RADIUS) + knob_offset


func _input(event: InputEvent) -> void:
	if _gameover_panel != null and _gameover_panel.visible:
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var pos: Vector2 = st.position

		if st.pressed:
			# Ignore touches on the top-right Restart button
			if _restart_btn.get_global_rect().grow(8.0).has_point(pos):
				return

			# Check bottom-right Dash button first for zero-latency dash!
			if _dash_panel.get_global_rect().grow(14.0).has_point(pos):
				dash_requested.emit()
				return

			# Left side -> Virtual movement joystick
			if pos.x < vp_size.x * 0.46 and pos.y > 96.0 and _joy_touch_id == -1:
				_joy_touch_id = st.index
				# Anchor joystick where the thumb lands (clamped comfortably)
				_joy_center = Vector2(
					clampf(pos.x, JOY_RADIUS + 20.0, vp_size.x * 0.42),
					clampf(pos.y, 180.0, vp_size.y - JOY_RADIUS - 20.0)
				)
				_joy_ring_style.border_color = Color(0.3, 1.0, 1.0, 0.95)
				_update_joystick_from_pos(pos)
				return

			# Right side -> Swipe camera rotation
			if pos.x >= vp_size.x * 0.46 and _look_touch_id == -1:
				_look_touch_id = st.index
		else:
			if st.index == _joy_touch_id:
				_joy_touch_id = -1
				_joy_center = _joy_default_center
				_joy_ring_style.border_color = Color(0.0, 0.90, 1.0, 0.68)
				_set_joystick_visual(_joy_center, Vector2.ZERO)
				joystick_changed.emit(Vector2.ZERO)
			elif st.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joystick_from_pos(sd.position)
		elif sd.index == _look_touch_id:
			look_dragged.emit(sd.relative)


func _update_joystick_from_pos(touch_pos: Vector2) -> void:
	var delta_vec: Vector2 = touch_pos - _joy_center
	var clamped: Vector2 = delta_vec.limit_length(JOY_RADIUS)
	_set_joystick_visual(_joy_center, clamped)
	var norm: Vector2 = clamped / JOY_RADIUS
	if norm.length() < 0.10:
		norm = Vector2.ZERO
	joystick_changed.emit(norm)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_panel != null:
			_banner_panel.visible = false

	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.8)
		_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)


func update_hp(current_hp: float, max_hp: float) -> void:
	var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_bar.max_value = max_hp
	_hp_bar.value = current_hp
	_hp_value_label.text = "%d / %d" % [ceili(current_hp), int(max_hp)]
	if ratio > 0.55:
		_hp_fill_style.bg_color = Color(0.0, 0.95, 0.82, 0.95)
	elif ratio > 0.28:
		_hp_fill_style.bg_color = Color(1.0, 0.72, 0.12, 0.95)
	else:
		_hp_fill_style.bg_color = Color(1.0, 0.16, 0.34, 0.95)


func update_wave_and_score(wave_num: int, drones_alive: int, score: int) -> void:
	_wave_label.text = "ВОЛНА %d" % wave_num
	_enemies_label.text = "ДРОНЫ: %d" % drones_alive
	_score_label.text = "СЧЕТ: %d" % score


func update_dash_cooldown(cd_ratio: float) -> void:
	if cd_ratio <= 0.001:
		_dash_sub.text = "ГОТОВ"
		_dash_sub.add_theme_color_override("font_color", Color(0.2, 0.98, 1.0))
		_dash_style.border_color = Color(1.0, 0.18, 0.68, 0.92)
		_dash_style.bg_color = Color(0.08, 0.04, 0.16, 0.68)
	else:
		var pct: int = int((1.0 - cd_ratio) * 100.0)
		_dash_sub.text = "%d%%" % pct
		_dash_sub.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_dash_style.border_color = Color(0.35, 0.42, 0.56, 0.75)
		_dash_style.bg_color = Color(0.03, 0.04, 0.08, 0.55)


func set_target_locked(locked: bool) -> void:
	_lock_label.visible = locked
	_reticle_ctrl.set_locked(locked)


func show_hitmarker() -> void:
	_reticle_ctrl.trigger_hitmarker()


func flash_damage() -> void:
	_flash_color = Color(1.0, 0.08, 0.22)
	_flash_alpha = 0.34
	_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)


func flash_dash() -> void:
	_flash_color = Color(0.0, 0.92, 1.0)
	_flash_alpha = 0.20
	_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)


func show_wave_banner(text_msg: String, duration: float = 2.2) -> void:
	_banner_label.text = text_msg
	_banner_panel.visible = true
	_banner_timer = duration


func show_game_over(wave_num: int, score: int) -> void:
	_joy_touch_id = -1
	_look_touch_id = -1
	_set_joystick_visual(_joy_default_center, Vector2.ZERO)
	joystick_changed.emit(Vector2.ZERO)
	_gameover_stats.text = "ДОСТИГНУТА ВОЛНА: %d   |   СЧЕТ: %d" % [wave_num, score]
	_gameover_panel.visible = true


func hide_game_over() -> void:
	_gameover_panel.visible = false


class _ReticleControl extends Control:
	var _locked: bool = false
	var _hit_timer: float = 0.0

	func set_locked(v: bool) -> void:
		_locked = v
		queue_redraw()

	func trigger_hitmarker() -> void:
		_hit_timer = 0.12
		queue_redraw()

	func _process(delta: float) -> void:
		if _hit_timer > 0.0:
			_hit_timer = maxf(0.0, _hit_timer - delta)
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var main_col: Color = Color(1.0, 0.18, 0.42, 0.96) if _locked else Color(0.0, 0.95, 1.0, 0.90)
		var gap: float = 9.0 if _locked else 6.0
		var arm: float = 11.0 if _locked else 8.5

		# Center dot
		draw_circle(c, 2.4, main_col)

		# Outer tactical ring when locked onto drone
		if _locked:
			draw_arc(c, 16.0, 0.0, TAU, 28, Color(1.0, 0.18, 0.42, 0.65), 2.0)

		# Four reticle brackets
		draw_line(c + Vector2(-gap - arm, 0.0), c + Vector2(-gap, 0.0), main_col, 2.2)
		draw_line(c + Vector2(gap, 0.0), c + Vector2(gap + arm, 0.0), main_col, 2.2)
		draw_line(c + Vector2(0.0, -gap - arm), c + Vector2(0.0, -gap), main_col, 2.2)
		draw_line(c + Vector2(0.0, gap), c + Vector2(0.0, gap + arm), main_col, 2.2)

		# Diagonal hitmarker X flash
		if _hit_timer > 0.0:
			var hcol := Color(1.0, 0.95, 0.45, clampf(_hit_timer / 0.12, 0.0, 1.0))
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					draw_line(c + Vector2(sx * 5.0, sy * 5.0), c + Vector2(sx * 12.0, sy * 12.0), hcol, 2.2)
