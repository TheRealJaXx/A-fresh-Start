class_name BuildingBase
extends Node2D

signal construction_completed(building: BuildingBase)
signal income_generated(amount: int)

@export var building_type := "starter_house"
@export var display_name := "Starter Cottage"
@export var footprint_radius := 86.0
@export var hit_box_size := Vector2(184.0, 176.0)
@export var hit_box_offset := Vector2(0.0, -48.0)
@export_range(1.0, 7200.0, 1.0) var build_time_seconds := 10.0
@export var income_per_minute := 6.0
@export var build_cost := 0

var building_id := ""
var is_selected := false:
	set(value):
		is_selected = value
		queue_redraw()

var is_moving := false:
	set(value):
		is_moving = value
		_update_visual_state()
		queue_redraw()

var is_placement_valid := true:
	set(value):
		is_placement_valid = value
		_update_visual_state()
		queue_redraw()

var is_under_construction := false:
	set(value):
		is_under_construction = value
		_update_visual_state()
		queue_redraw()

var build_end_unix := 0.0

var _pulse_time := 0.0
var _base_sprite_pos := Vector2(0.0, -56.0)
var _income_accumulator := 0.0
var _coin_popups: Array[Dictionary] = []

@onready var _sprite: Sprite2D = $VisualRoot/Sprite2D
@onready var _visual_root: Node2D = $VisualRoot


func _ready() -> void:
	build_time_seconds = clampf(build_time_seconds, 1.0, WorldConfig.MAX_BUILD_TIME_SEC)
	if building_id.is_empty():
		building_id = "%s_%d" % [building_type, Time.get_ticks_usec()]
	if _sprite != null:
		_base_sprite_pos = _sprite.position
	_update_visual_state()


func _process(delta: float) -> void:
	var needs_redraw := false

	if is_selected or is_moving:
		_pulse_time += delta * 4.0
		needs_redraw = true

	if is_under_construction:
		var remaining := get_remaining_build_seconds()
		if remaining <= 0.0:
			_finish_construction()
		needs_redraw = true
	elif not is_moving and income_per_minute > 0.0:
		_income_accumulator += (income_per_minute / 60.0) * delta
		if _income_accumulator >= 1.0:
			var whole_coins := int(floor(_income_accumulator))
			_income_accumulator -= float(whole_coins)
			_spawn_coin_popup(whole_coins)
			income_generated.emit(whole_coins)

	if not _coin_popups.is_empty():
		for i in range(_coin_popups.size() - 1, -1, -1):
			var pop: Dictionary = _coin_popups[i]
			pop["age"] = float(pop["age"]) + delta
			if float(pop["age"]) >= 1.1:
				_coin_popups.remove_at(i)
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	if is_moving:
		var fill_col := Color(0.24, 0.85, 0.48, 0.28) if is_placement_valid else Color(0.95, 0.30, 0.28, 0.32)
		var ring_col := Color(0.14, 0.72, 0.36, 0.92) if is_placement_valid else Color(0.92, 0.22, 0.22, 0.95)
		var pulse_r := footprint_radius + sin(_pulse_time) * 3.0
		draw_circle(Vector2.ZERO, pulse_r, fill_col)
		draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 48, ring_col, 4.0, true)
		draw_arc(Vector2.ZERO, pulse_r + 8.0, 0.0, TAU, 48, Color(ring_col.r, ring_col.g, ring_col.b, 0.35), 2.5, true)
	elif is_selected:
		var pulse := 1.0 + sin(_pulse_time) * 0.03
		var r := (footprint_radius + 8.0) * pulse
		draw_circle(Vector2.ZERO, r, Color(0.22, 0.78, 0.45, 0.16))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.96, 0.72, 0.95), 4.5, true)
		draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 48, Color(0.16, 0.64, 0.36, 0.85), 2.5, true)

	if is_under_construction:
		_draw_construction_progress()

	for pop in _coin_popups:
		var age: float = pop["age"]
		var t := clampf(age / 1.1, 0.0, 1.0)
		var alpha := 1.0 - ease(t, 2.2)
		var y_off := -128.0 - t * 34.0
		var text := "+$%d" % int(pop["amount"])
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(-18.0, y_off + 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 18, Color(0.12, 0.18, 0.10, alpha * 0.65))
			draw_string(font, Vector2(-18.0, y_off), text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 18, Color(1.0, 0.89, 0.32, alpha))


func start_construction() -> void:
	var duration := clampf(build_time_seconds, 1.0, WorldConfig.MAX_BUILD_TIME_SEC)
	build_end_unix = Time.get_unix_time_from_system() + duration
	is_under_construction = true


func restore_construction_state(saved_under_construction: bool, saved_end_unix: float) -> void:
	if not saved_under_construction:
		is_under_construction = false
		build_end_unix = 0.0
		return
	var now := Time.get_unix_time_from_system()
	if now >= saved_end_unix:
		is_under_construction = false
		build_end_unix = 0.0
	else:
		build_end_unix = saved_end_unix
		is_under_construction = true


func get_remaining_build_seconds() -> float:
	if not is_under_construction:
		return 0.0
	return maxf(0.0, build_end_unix - Time.get_unix_time_from_system())


func get_build_progress() -> float:
	if not is_under_construction:
		return 1.0
	var duration := maxf(1.0, clampf(build_time_seconds, 1.0, WorldConfig.MAX_BUILD_TIME_SEC))
	var remaining := get_remaining_build_seconds()
	return clampf(1.0 - (remaining / duration), 0.0, 1.0)


func set_world_position(world_pos: Vector2) -> void:
	position = world_pos
	_update_z_index()


func contains_world_point(world_pos: Vector2) -> bool:
	var local := world_pos - position
	var rect := Rect2(hit_box_offset - hit_box_size * 0.5, hit_box_size)
	return rect.has_point(local)


func play_select_bounce() -> void:
	if _visual_root == null:
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_visual_root.scale = Vector2(0.92, 1.08)
	tween.tween_property(_visual_root, "scale", Vector2.ONE, 0.22)


func play_confirm_bounce() -> void:
	if _visual_root == null:
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_visual_root.scale = Vector2(1.12, 0.88)
	tween.tween_property(_visual_root, "scale", Vector2.ONE, 0.35)


func play_blocked_shake() -> void:
	if _visual_root == null:
		return
	var tween := create_tween()
	tween.tween_property(_visual_root, "position:x", -10.0, 0.045)
	tween.tween_property(_visual_root, "position:x", 10.0, 0.045)
	tween.tween_property(_visual_root, "position:x", -6.0, 0.04)
	tween.tween_property(_visual_root, "position:x", 0.0, 0.04)


func to_save_dict() -> Dictionary:
	return {
		"id": building_id,
		"type": building_type,
		"scene_path": scene_file_path,
		"x": position.x,
		"y": position.y,
		"is_under_construction": is_under_construction,
		"build_end_unix": build_end_unix,
	}


func _finish_construction() -> void:
	is_under_construction = false
	build_end_unix = 0.0
	play_confirm_bounce()
	construction_completed.emit(self)


func _spawn_coin_popup(amount: int) -> void:
	_coin_popups.append({
		"amount": amount,
		"age": 0.0,
	})


func _draw_construction_progress() -> void:
	var bar_w := 104.0
	var bar_h := 16.0
	var bar_pos := Vector2(-bar_w * 0.5, -138.0)
	var bg_rect := Rect2(bar_pos - Vector2(4.0, 4.0), Vector2(bar_w + 8.0, bar_h + 8.0))
	draw_rect(bg_rect, Color(0.996, 0.984, 0.949, 0.94), true)
	draw_rect(bg_rect, Color(0.65, 0.57, 0.43, 1.0), false, 2.5)

	var track_rect := Rect2(bar_pos, Vector2(bar_w, bar_h))
	draw_rect(track_rect, Color(0.86, 0.83, 0.74, 1.0), true)

	var progress := get_build_progress()
	if progress > 0.01:
		var fill_rect := Rect2(bar_pos, Vector2(bar_w * progress, bar_h))
		draw_rect(fill_rect, Color(0.22, 0.72, 0.43, 1.0), true)

	var label_text := WorldConfig.format_duration(get_remaining_build_seconds())
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, bar_pos + Vector2(0.0, -7.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 15, Color(0.16, 0.25, 0.18, 1.0))


func _update_z_index() -> void:
	if is_moving:
		z_index = 9000
	else:
		z_index = int(position.y)


func _update_visual_state() -> void:
	if _sprite == null:
		return
	if is_moving:
		_sprite.position = _base_sprite_pos + Vector2(0.0, -12.0)
		_sprite.modulate = Color(0.86, 1.0, 0.90, 0.72) if is_placement_valid else Color(1.0, 0.58, 0.56, 0.72)
	elif is_under_construction:
		_sprite.position = _base_sprite_pos
		_sprite.modulate = Color(0.90, 0.86, 0.76, 0.68)
	else:
		_sprite.position = _base_sprite_pos
		_sprite.modulate = Color.WHITE
	_update_z_index()
