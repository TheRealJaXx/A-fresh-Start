class_name CameraController
extends Camera2D

signal zoom_changed(new_zoom: float)

@export var smoothing_speed := 14.0
@export var keyboard_pan_speed := 780.0

var _target_position := WorldConfig.WORLD_CENTER
var _target_zoom := WorldConfig.DEFAULT_ZOOM


func _ready() -> void:
	position_smoothing_enabled = false
	_target_position = WorldConfig.WORLD_CENTER
	_target_zoom = WorldConfig.DEFAULT_ZOOM
	position = _target_position
	zoom = Vector2.ONE * _target_zoom


func _process(delta: float) -> void:
	var key_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		key_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		key_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		key_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		key_dir.y += 1.0

	if key_dir != Vector2.ZERO:
		_target_position += key_dir.normalized() * (keyboard_pan_speed / maxf(_target_zoom, 0.25)) * delta
		_clamp_target_position()

	var lerp_weight := 1.0 - exp(-smoothing_speed * delta)
	position = position.lerp(_target_position, lerp_weight)

	var next_zoom := lerpf(zoom.x, _target_zoom, lerp_weight)
	if not is_equal_approx(next_zoom, zoom.x):
		zoom = Vector2.ONE * next_zoom
		zoom_changed.emit(next_zoom)


func pan_by_screen_delta(screen_delta: Vector2) -> void:
	var canvas_scale := get_viewport().get_canvas_transform().get_scale()
	var effective_scale := Vector2(
		maxf(canvas_scale.x, 0.01),
		maxf(canvas_scale.y, 0.01)
	)
	_target_position -= screen_delta / effective_scale
	_clamp_target_position()


func zoom_around_screen_point(zoom_multiplier: float, screen_point: Vector2) -> void:
	var old_zoom := _target_zoom
	var new_zoom := clampf(old_zoom * zoom_multiplier, WorldConfig.MIN_ZOOM, WorldConfig.MAX_ZOOM)
	if is_equal_approx(new_zoom, old_zoom):
		return

	var world_before := screen_to_target_world(screen_point)
	_target_zoom = new_zoom
	var world_after := screen_to_target_world(screen_point)
	_target_position += (world_before - world_after)
	_clamp_target_position()


func step_zoom(multiplier: float) -> void:
	var viewport_center := get_viewport_rect().size * 0.5
	zoom_around_screen_point(multiplier, viewport_center)


func focus_on_world_point(world_pos: Vector2, animate: bool = true) -> void:
	_target_position = world_pos
	_clamp_target_position()
	if not animate:
		position = _target_position


func restore_camera_state(saved_pos: Vector2, saved_zoom: float) -> void:
	_target_zoom = clampf(saved_zoom, WorldConfig.MIN_ZOOM, WorldConfig.MAX_ZOOM)
	_target_position = saved_pos
	_clamp_target_position()
	position = _target_position
	zoom = Vector2.ONE * _target_zoom


func get_target_position() -> Vector2:
	return _target_position


func get_target_zoom() -> float:
	return _target_zoom


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func screen_to_target_world(screen_pos: Vector2) -> Vector2:
	var viewport_size := get_viewport().get_visible_rect().size
	var offset_from_center := screen_pos - viewport_size * 0.5
	return _target_position + offset_from_center / _target_zoom


func _clamp_target_position() -> void:
	var margin := 80.0
	_target_position.x = clampf(_target_position.x, margin, WorldConfig.WORLD_SIZE.x - margin)
	_target_position.y = clampf(_target_position.y, margin, WorldConfig.WORLD_SIZE.y - margin)
