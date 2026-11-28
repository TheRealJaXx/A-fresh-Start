class_name InputHandler
extends Node

var _camera: CameraController
var _building_manager: BuildingManager
var _hud: HUD

# Active touch tracking (touch_index -> screen_pos)
var _touches: Dictionary = {}
var _touch_started_on_ui: Dictionary = {}
var _touch_start_pos := Vector2.ZERO
var _touch_moved := false
var _dragging_building := false
var _drag_world_offset := Vector2.ZERO

# Pinch state
var _pinching := false
var _last_pinch_dist := 0.0
var _last_pinch_mid := Vector2.ZERO

# Desktop mouse state
var _mouse_left_down := false
var _mouse_pan_down := false
var _mouse_started_on_ui := false
var _mouse_start_pos := Vector2.ZERO
var _mouse_moved := false


func setup(camera: CameraController, building_manager: BuildingManager, hud: HUD = null) -> void:
	_camera = camera
	_building_manager = building_manager
	_hud = hud


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null or _building_manager == null:
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == -1:
			return
		_handle_mouse_button(mb)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == -1:
			return
		_handle_mouse_motion(mm)


func _is_over_hud(screen_pos: Vector2) -> bool:
	return _hud != null and _hud.is_screen_point_over_ui(screen_pos)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _is_over_hud(event.position):
			_touch_started_on_ui[event.index] = true
			return
		_touch_started_on_ui.erase(event.index)
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_pinching = false
			_touch_start_pos = event.position
			_touch_moved = false
			_try_begin_building_drag(event.position)
		elif _touches.size() >= 2:
			_dragging_building = false
			_pinching = true
			_init_pinch_metrics()
	else:
		if _touch_started_on_ui.has(event.index):
			_touch_started_on_ui.erase(event.index)
			return
		_touches.erase(event.index)
		if _touches.size() == 1:
			_pinching = false
			var remaining_index: int = _touches.keys()[0]
			_touch_start_pos = _touches[remaining_index]
			_touch_moved = true
			_dragging_building = false
		elif _touches.is_empty():
			if not _pinching and not _touch_moved and not _dragging_building:
				_handle_world_tap(event.position)
			_pinching = false
			_dragging_building = false
			_touch_moved = false


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if _touch_started_on_ui.has(event.index):
		return
	if not _touches.has(event.index):
		if _is_over_hud(event.position):
			_touch_started_on_ui[event.index] = true
			return
		_touches[event.index] = event.position
	else:
		_touches[event.index] = event.position

	if _touches.size() >= 2:
		_dragging_building = false
		_process_pinch()
		return

	if not _touch_moved and event.position.distance_to(_touch_start_pos) > WorldConfig.TAP_SLOP_PX:
		_touch_moved = true

	if _dragging_building and _building_manager.is_in_move_mode():
		var world_pos := _camera.screen_to_world(event.position) + _drag_world_offset
		_building_manager.move_preview_to(world_pos)
	elif _touch_moved:
		_camera.pan_by_screen_delta(event.relative)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if _touches.size() > 0:
		return

	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed and not _is_over_hud(event.position):
				_camera.zoom_around_screen_point(1.12, event.position)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and not _is_over_hud(event.position):
				_camera.zoom_around_screen_point(1.0 / 1.12, event.position)
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			if event.pressed and _is_over_hud(event.position):
				return
			_mouse_pan_down = event.pressed
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _is_over_hud(event.position):
					_mouse_started_on_ui = true
					_mouse_left_down = false
					return
				_mouse_started_on_ui = false
				_mouse_left_down = true
				_mouse_start_pos = event.position
				_mouse_moved = false
				_try_begin_building_drag(event.position)
			else:
				if _mouse_started_on_ui:
					_mouse_started_on_ui = false
					_mouse_left_down = false
					return
				var was_tap := _mouse_left_down and not _mouse_moved and not _dragging_building
				_mouse_left_down = false
				_dragging_building = false
				_mouse_moved = false
				if was_tap:
					_handle_world_tap(event.position)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _touches.size() > 0 or _mouse_started_on_ui:
		return

	if _mouse_pan_down:
		_camera.pan_by_screen_delta(event.relative)
		return

	if _mouse_left_down:
		if not _mouse_moved and event.position.distance_to(_mouse_start_pos) > WorldConfig.TAP_SLOP_PX * 0.65:
			_mouse_moved = true

		if _dragging_building and _building_manager.is_in_move_mode():
			var world_pos := _camera.screen_to_world(event.position) + _drag_world_offset
			_building_manager.move_preview_to(world_pos)
		elif _mouse_moved:
			_camera.pan_by_screen_delta(event.relative)


func _try_begin_building_drag(screen_pos: Vector2) -> void:
	_dragging_building = false
	if not _building_manager.is_in_move_mode():
		return
	var moving := _building_manager.get_moving_building()
	if moving == null:
		return
	var world_pos := _camera.screen_to_world(screen_pos)
	if moving.contains_world_point(world_pos):
		_dragging_building = true
		_drag_world_offset = moving.position - world_pos


func _handle_world_tap(screen_pos: Vector2) -> void:
	var world_pos := _camera.screen_to_world(screen_pos)
	if _building_manager.is_in_move_mode():
		_building_manager.move_preview_to(world_pos)
		return

	var tapped := _building_manager.get_building_at_world_pos(world_pos)
	if tapped != null:
		_building_manager.select_building(tapped)
	else:
		_building_manager.deselect_all()


func _init_pinch_metrics() -> void:
	var keys := _touches.keys()
	if keys.size() < 2:
		return
	var p1: Vector2 = _touches[keys[0]]
	var p2: Vector2 = _touches[keys[1]]
	_last_pinch_dist = maxf(p1.distance_to(p2), 1.0)
	_last_pinch_mid = (p1 + p2) * 0.5


func _process_pinch() -> void:
	var keys := _touches.keys()
	if keys.size() < 2:
		return
	var p1: Vector2 = _touches[keys[0]]
	var p2: Vector2 = _touches[keys[1]]
	var current_dist := maxf(p1.distance_to(p2), 1.0)
	var current_mid := (p1 + p2) * 0.5

	var mid_delta := current_mid - _last_pinch_mid
	if mid_delta.length_squared() > 0.01:
		_camera.pan_by_screen_delta(mid_delta)

	if _last_pinch_dist > 1.0:
		var factor := current_dist / _last_pinch_dist
		if absf(factor - 1.0) > 0.002:
			_camera.zoom_around_screen_point(factor, current_mid)

	_last_pinch_dist = current_dist
	_last_pinch_mid = current_mid
