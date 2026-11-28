class_name HUD
extends CanvasLayer

signal build_selected(building_type: String)
signal move_requested
signal remove_requested
signal confirm_requested
signal cancel_requested
signal sound_toggled
signal zoom_in_requested
signal zoom_out_requested
signal recenter_requested

const BASE_PADDING := 18.0
const MENU_DRAG_SLOP_PX := 14.0
const MENU_SCROLL_STEP_PX := 210.0

@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _top_left_card: PanelContainer = $SafeMargin/RootControl/TopLeftRow/TopLeftCard
@onready var _hint_label: Label = $SafeMargin/RootControl/TopLeftRow/TopLeftCard/VBox/HintLabel
@onready var _coin_card: PanelContainer = $SafeMargin/RootControl/TopLeftRow/CoinCard
@onready var _coin_amount_label: Label = $SafeMargin/RootControl/TopLeftRow/CoinCard/CoinVBox/CoinAmountLabel
@onready var _income_rate_label: Label = $SafeMargin/RootControl/TopLeftRow/CoinCard/CoinVBox/IncomeRateLabel
@onready var _top_right_controls: HBoxContainer = $SafeMargin/RootControl/TopRightControls
@onready var _build_menu_panel: PanelContainer = $SafeMargin/RootControl/BottomDock/BuildMenuPanel
@onready var _scroll_left_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/ScrollLeftButton
@onready var _build_menu_viewport: Control = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport
@onready var _build_menu_items: HBoxContainer = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems
@onready var _scroll_right_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/ScrollRightButton
@onready var _scroll_track: ColorRect = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/ScrollTrack
@onready var _scroll_thumb: ColorRect = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/ScrollTrack/ScrollThumb
@onready var _gazebo_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems/GazeboButton
@onready var _bakery_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems/BakeryButton
@onready var _market_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems/MarketButton
@onready var _cafe_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems/CafeButton
@onready var _clocktower_button: Button = $SafeMargin/RootControl/BottomDock/BuildMenuPanel/BuildMenuVBox/BuildMenuRow/BuildMenuViewport/BuildMenuItems/ClocktowerButton
@onready var _build_bar: PanelContainer = $SafeMargin/RootControl/BottomDock/BottomActionRow/BuildBar
@onready var _build_button: Button = $SafeMargin/RootControl/BottomDock/BottomActionRow/BuildBar/BuildButton
@onready var _selection_bar: PanelContainer = $SafeMargin/RootControl/BottomDock/BottomActionRow/SelectionBar
@onready var _building_name_label: Label = $SafeMargin/RootControl/BottomDock/BottomActionRow/SelectionBar/HBox/BuildingNameLabel
@onready var _move_button: Button = $SafeMargin/RootControl/BottomDock/BottomActionRow/SelectionBar/HBox/MoveButton
@onready var _remove_button: Button = $SafeMargin/RootControl/BottomDock/BottomActionRow/SelectionBar/HBox/RemoveButton
@onready var _placement_bar: PanelContainer = $SafeMargin/RootControl/BottomDock/BottomActionRow/PlacementBar
@onready var _placement_status_label: Label = $SafeMargin/RootControl/BottomDock/BottomActionRow/PlacementBar/HBox/StatusLabel
@onready var _cancel_button: Button = $SafeMargin/RootControl/BottomDock/BottomActionRow/PlacementBar/HBox/CancelButton
@onready var _confirm_button: Button = $SafeMargin/RootControl/BottomDock/BottomActionRow/PlacementBar/HBox/ConfirmButton
@onready var _toast_panel: PanelContainer = $SafeMargin/RootControl/ToastPanel
@onready var _toast_label: Label = $SafeMargin/RootControl/ToastPanel/ToastLabel
@onready var _sound_button: Button = $SafeMargin/RootControl/TopRightControls/SoundButton
@onready var _zoom_in_button: Button = $SafeMargin/RootControl/TopRightControls/ZoomInButton
@onready var _zoom_out_button: Button = $SafeMargin/RootControl/TopRightControls/ZoomOutButton
@onready var _center_button: Button = $SafeMargin/RootControl/TopRightControls/CenterButton

var _toast_tween: Tween
var _menu_scroll_tween: Tween
var _menu_scroll_x := 0.0
var _menu_pointer_down := false
var _menu_pointer_index := -99
var _menu_pointer_start := Vector2.ZERO
var _menu_pointer_last := Vector2.ZERO
var _menu_did_scroll := false
var _suppress_menu_press_until_msec := 0


func _ready() -> void:
	_apply_styles()
	_update_safe_area_margins()
	get_viewport().size_changed.connect(_update_safe_area_margins)

	_build_button.pressed.connect(_on_build_toggle_pressed)
	_scroll_left_button.pressed.connect(func() -> void: _nudge_menu_scroll(-MENU_SCROLL_STEP_PX))
	_scroll_right_button.pressed.connect(func() -> void: _nudge_menu_scroll(MENU_SCROLL_STEP_PX))
	_gazebo_button.pressed.connect(func() -> void: _on_build_option_pressed("gazebo"))
	_bakery_button.pressed.connect(func() -> void: _on_build_option_pressed("bakery"))
	_market_button.pressed.connect(func() -> void: _on_build_option_pressed("market"))
	_cafe_button.pressed.connect(func() -> void: _on_build_option_pressed("cafe"))
	_clocktower_button.pressed.connect(func() -> void: _on_build_option_pressed("clocktower"))
	_move_button.pressed.connect(func() -> void: move_requested.emit())
	_remove_button.pressed.connect(func() -> void: remove_requested.emit())
	_confirm_button.pressed.connect(func() -> void: confirm_requested.emit())
	_cancel_button.pressed.connect(func() -> void: cancel_requested.emit())
	_sound_button.pressed.connect(func() -> void: sound_toggled.emit())
	_zoom_in_button.pressed.connect(func() -> void: zoom_in_requested.emit())
	_zoom_out_button.pressed.connect(func() -> void: zoom_out_requested.emit())
	_center_button.pressed.connect(func() -> void: recenter_requested.emit())

	_build_menu_panel.visible = false
	_build_bar.visible = true
	_selection_bar.visible = false
	_placement_bar.visible = false
	_toast_panel.visible = false
	_hint_label.text = "Drag to explore • Tap a building or Build"
	call_deferred("_update_scroll_indicators")


func _input(event: InputEvent) -> void:
	if not _build_menu_panel.is_visible_in_tree():
		_menu_pointer_down = false
		_menu_did_scroll = false
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _build_menu_viewport.get_global_rect().has_point(st.position):
				_begin_menu_pointer(st.index, st.position)
		elif _menu_pointer_down and st.index == _menu_pointer_index:
			if _end_menu_pointer():
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _menu_pointer_down and sd.index == _menu_pointer_index:
			if _drag_menu_pointer(sd.position):
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == -1:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _build_menu_viewport.get_global_rect().has_point(mb.position):
				_nudge_menu_scroll(-120.0)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _build_menu_viewport.get_global_rect().has_point(mb.position):
				_nudge_menu_scroll(120.0)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _build_menu_viewport.get_global_rect().has_point(mb.position):
					_begin_menu_pointer(-1, mb.position)
			elif _menu_pointer_down and _menu_pointer_index == -1:
				if _end_menu_pointer():
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == -1:
			return
		if _menu_pointer_down and _menu_pointer_index == -1:
			if _drag_menu_pointer(mm.position):
				get_viewport().set_input_as_handled()


func is_screen_point_over_ui(screen_pos: Vector2) -> bool:
	if _menu_pointer_down or _menu_did_scroll:
		return true
	var panels: Array[Control] = [
		_top_left_card,
		_coin_card,
		_top_right_controls,
		_build_menu_panel,
		_build_bar,
		_selection_bar,
		_placement_bar,
	]
	for ctrl in panels:
		if ctrl != null and ctrl.is_visible_in_tree() and ctrl.get_global_rect().has_point(screen_pos):
			return true
	return false


func set_money(coins: int, income_per_minute: float) -> void:
	_coin_amount_label.text = "$%d" % coins
	_income_rate_label.text = "+$%d/min" % int(round(income_per_minute))
	_refresh_build_menu_affordability(coins)


func set_sound_muted(muted: bool) -> void:
	_sound_button.text = "Muted" if muted else "SFX On"


func close_build_menu() -> void:
	_build_menu_panel.visible = false
	_menu_pointer_down = false
	_menu_did_scroll = false


func shake_build_option(building_type: String) -> void:
	var btn := _get_button_for_type(building_type)
	if btn == null:
		return
	var tween := create_tween()
	tween.tween_property(btn, "modulate", Color(1.0, 0.72, 0.70, 0.95), 0.08)
	tween.tween_property(btn, "modulate", Color(0.88, 0.86, 0.80, 0.72), 0.16)


func show_idle() -> void:
	_build_bar.visible = true
	_selection_bar.visible = false
	_placement_bar.visible = false
	close_build_menu()
	_hint_label.text = "Drag to explore • Tap a building or Build"


func show_selected(building: BuildingBase) -> void:
	update_selected_building_info(building)
	_remove_button.visible = building.building_type != "starter_house"
	_build_bar.visible = true
	_selection_bar.visible = true
	_placement_bar.visible = false
	close_build_menu()
	_hint_label.text = "Selected %s • Tap Move to relocate" % building.display_name


func update_selected_building_info(building: BuildingBase) -> void:
	if building == null:
		return
	if building.is_under_construction:
		var rem_text := WorldConfig.format_duration(building.get_remaining_build_seconds())
		_building_name_label.text = "%s • %s left" % [building.display_name, rem_text]
	else:
		_building_name_label.text = "%s • +$%d/min" % [building.display_name, int(round(building.income_per_minute))]


func show_move_mode(building_name: String, is_valid: bool, is_new_placement: bool = false) -> void:
	close_build_menu()
	_build_bar.visible = false
	_selection_bar.visible = false
	_placement_bar.visible = true
	if is_new_placement:
		_hint_label.text = "Drag %s or tap open grass to place" % building_name
	else:
		_hint_label.text = "Drag %s or tap open grass to move" % building_name
	update_move_validity(is_valid)


func update_move_validity(is_valid: bool) -> void:
	if is_valid:
		_placement_status_label.text = "Ready to place"
		_placement_status_label.add_theme_color_override("font_color", Color(0.14, 0.50, 0.25))
		_confirm_button.disabled = false
		_confirm_button.modulate = Color.WHITE
	else:
		_placement_status_label.text = "Space blocked"
		_placement_status_label.add_theme_color_override("font_color", Color(0.76, 0.18, 0.18))
		_confirm_button.disabled = true
		_confirm_button.modulate = Color(1.0, 1.0, 1.0, 0.65)


func show_toast(message: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func _begin_menu_pointer(index: int, pos: Vector2) -> void:
	if _menu_scroll_tween != null and _menu_scroll_tween.is_valid():
		_menu_scroll_tween.kill()
	_menu_pointer_down = true
	_menu_pointer_index = index
	_menu_pointer_start = pos
	_menu_pointer_last = pos
	_menu_did_scroll = false


func _drag_menu_pointer(pos: Vector2) -> bool:
	var dx := pos.x - _menu_pointer_last.x
	_menu_pointer_last = pos
	if not _menu_did_scroll and absf(pos.x - _menu_pointer_start.x) > MENU_DRAG_SLOP_PX:
		_menu_did_scroll = true
		_cancel_menu_button_presses()
	if _menu_did_scroll:
		_set_menu_scroll_x(_menu_scroll_x - dx)
		return true
	return false


func _end_menu_pointer() -> bool:
	var did_scroll := _menu_did_scroll
	_menu_pointer_down = false
	_menu_pointer_index = -99
	_menu_did_scroll = false
	if did_scroll:
		_suppress_menu_press_until_msec = Time.get_ticks_msec() + 220
		return true
	return false


func _cancel_menu_button_presses() -> void:
	for btn in _get_menu_buttons():
		if not btn.disabled:
			btn.disabled = true
			btn.disabled = false


func _get_menu_buttons() -> Array[Button]:
	return [_gazebo_button, _bakery_button, _market_button, _cafe_button, _clocktower_button]


func _get_button_for_type(building_type: String) -> Button:
	match building_type:
		"gazebo":
			return _gazebo_button
		"bakery":
			return _bakery_button
		"market":
			return _market_button
		"cafe":
			return _cafe_button
		"clocktower":
			return _clocktower_button
	return null


func _get_max_menu_scroll() -> float:
	var content_w := maxf(_build_menu_items.size.x, _build_menu_items.get_combined_minimum_size().x)
	var view_w := maxf(_build_menu_viewport.size.x, _build_menu_viewport.custom_minimum_size.x)
	return maxf(0.0, content_w - view_w)


func _set_menu_scroll_x(value: float) -> void:
	var max_scroll := _get_max_menu_scroll()
	_menu_scroll_x = clampf(value, 0.0, max_scroll)
	_build_menu_items.position.x = -_menu_scroll_x
	_update_scroll_indicators()


func _nudge_menu_scroll(delta_x: float) -> void:
	if _menu_scroll_tween != null and _menu_scroll_tween.is_valid():
		_menu_scroll_tween.kill()
	var target := clampf(_menu_scroll_x + delta_x, 0.0, _get_max_menu_scroll())
	_menu_scroll_tween = create_tween()
	_menu_scroll_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_menu_scroll_tween.tween_method(_set_menu_scroll_x, _menu_scroll_x, target, 0.18)


func _update_scroll_indicators() -> void:
	var max_scroll := _get_max_menu_scroll()
	var content_w := maxf(_build_menu_items.size.x, _build_menu_items.get_combined_minimum_size().x)
	var view_w := maxf(_build_menu_viewport.size.x, _build_menu_viewport.custom_minimum_size.x)
	var track_w := maxf(_scroll_track.size.x, _scroll_track.custom_minimum_size.x)

	if max_scroll <= 1.0:
		_scroll_thumb.position.x = 0.0
		_scroll_thumb.size.x = track_w
	else:
		var thumb_w := clampf(track_w * (view_w / content_w), 72.0, track_w)
		var ratio := _menu_scroll_x / max_scroll
		_scroll_thumb.size.x = thumb_w
		_scroll_thumb.position.x = (track_w - thumb_w) * ratio

	_scroll_left_button.disabled = _menu_scroll_x <= 2.0
	_scroll_right_button.disabled = _menu_scroll_x >= max_scroll - 2.0


func _refresh_build_menu_affordability(coins: int) -> void:
	var checks := [
		[_gazebo_button, 15],
		[_bakery_button, 45],
		[_market_button, 120],
		[_cafe_button, 280],
		[_clocktower_button, 950],
	]
	for pair in checks:
		var btn: Button = pair[0]
		var cost: int = pair[1]
		btn.modulate = Color.WHITE if coins >= cost else Color(0.88, 0.86, 0.80, 0.72)


func _on_build_toggle_pressed() -> void:
	_build_menu_panel.visible = not _build_menu_panel.visible
	if _build_menu_panel.visible:
		call_deferred("_update_scroll_indicators")


func _on_build_option_pressed(building_type: String) -> void:
	if _menu_did_scroll or Time.get_ticks_msec() < _suppress_menu_press_until_msec:
		return
	build_selected.emit(building_type)


func _update_safe_area_margins() -> void:
	var win_size := Vector2(DisplayServer.window_get_size())
	var vp_size := get_viewport().get_visible_rect().size
	var left_pad := BASE_PADDING
	var top_pad := BASE_PADDING
	var right_pad := BASE_PADDING
	var bottom_pad := BASE_PADDING

	if win_size.x > 0.0 and win_size.y > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.size.x > 0.0 and safe.size.y > 0.0:
			var sx := vp_size.x / win_size.x
			var sy := vp_size.y / win_size.y
			left_pad = maxf(BASE_PADDING, safe.position.x * sx + 12.0)
			top_pad = maxf(BASE_PADDING, safe.position.y * sy + 12.0)
			right_pad = maxf(BASE_PADDING, (win_size.x - (safe.position.x + safe.size.x)) * sx + 12.0)
			bottom_pad = maxf(BASE_PADDING, (win_size.y - (safe.position.y + safe.size.y)) * sy + 12.0)

	_safe_margin.add_theme_constant_override("margin_left", int(left_pad))
	_safe_margin.add_theme_constant_override("margin_top", int(top_pad))
	_safe_margin.add_theme_constant_override("margin_right", int(right_pad))
	_safe_margin.add_theme_constant_override("margin_bottom", int(bottom_pad))


func _apply_styles() -> void:
	var card_style := _make_panel_style(Color(0.996, 0.984, 0.949, 0.96), Color(0.847, 0.788, 0.651, 1.0), 22)
	_top_left_card.add_theme_stylebox_override("panel", card_style)
	_coin_card.add_theme_stylebox_override("panel", card_style)
	_build_menu_panel.add_theme_stylebox_override("panel", card_style)
	_build_bar.add_theme_stylebox_override("panel", card_style)
	_selection_bar.add_theme_stylebox_override("panel", card_style)
	_placement_bar.add_theme_stylebox_override("panel", card_style)

	var toast_style := _make_panel_style(Color(0.165, 0.243, 0.184, 0.94), Color(0.32, 0.56, 0.36, 0.9), 18)
	_toast_panel.add_theme_stylebox_override("panel", toast_style)

	_style_button(_build_button, Color(0.18, 0.62, 0.42), Color(0.22, 0.70, 0.48), Color(0.14, 0.50, 0.33), Color.WHITE)
	_style_button(_move_button, Color(0.18, 0.62, 0.42), Color(0.22, 0.70, 0.48), Color(0.14, 0.50, 0.33), Color.WHITE)
	_style_button(_remove_button, Color(0.88, 0.34, 0.30), Color(0.94, 0.40, 0.36), Color(0.75, 0.25, 0.22), Color.WHITE)
	_style_button(_confirm_button, Color(0.20, 0.67, 0.37), Color(0.24, 0.75, 0.43), Color(0.15, 0.54, 0.29), Color.WHITE)
	_style_button(_cancel_button, Color(0.93, 0.89, 0.82), Color(0.89, 0.84, 0.76), Color(0.83, 0.77, 0.68), Color(0.22, 0.24, 0.20))

	for card_btn in _get_menu_buttons():
		_style_button(
			card_btn,
			Color(0.985, 0.968, 0.915),
			Color(0.93, 0.96, 0.89),
			Color(0.84, 0.91, 0.79),
			Color(0.16, 0.25, 0.18)
		)

	for arrow_btn in [_scroll_left_button, _scroll_right_button]:
		_style_button(
			arrow_btn,
			Color(0.95, 0.92, 0.84),
			Color(0.89, 0.93, 0.84),
			Color(0.80, 0.88, 0.74),
			Color(0.16, 0.25, 0.18)
		)

	for utility_btn in [_sound_button, _zoom_in_button, _zoom_out_button, _center_button]:
		_style_button(
			utility_btn,
			Color(0.996, 0.984, 0.949, 0.96),
			Color(0.95, 0.92, 0.84, 1.0),
			Color(0.88, 0.84, 0.74, 1.0),
			Color(0.19, 0.27, 0.21)
		)


func _make_panel_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.08, 0.16, 0.08, 0.18)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _style_button(btn: Button, normal_col: Color, hover_col: Color, pressed_col: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = normal_col
	normal.set_corner_radius_all(16)
	normal.border_color = normal_col.darkened(0.2)
	normal.set_border_width_all(2)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_col

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed_col

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.75, 0.76, 0.72, 0.65)
	disabled.border_color = Color(0.60, 0.61, 0.57, 0.65)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.57, 0.52, 0.75))
