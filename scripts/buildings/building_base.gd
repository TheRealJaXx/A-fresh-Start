class_name BuildingBase
extends Node2D

@export var building_type := "starter_house"
@export var display_name := "Starter Cottage"
@export var footprint_radius := 86.0
@export var hit_box_size := Vector2(184.0, 176.0)
@export var hit_box_offset := Vector2(0.0, -48.0)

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

var _pulse_time := 0.0
var _base_sprite_pos := Vector2(0.0, -56.0)

@onready var _sprite: Sprite2D = $VisualRoot/Sprite2D
@onready var _visual_root: Node2D = $VisualRoot


func _ready() -> void:
	if building_id.is_empty():
		building_id = "%s_%d" % [building_type, Time.get_ticks_usec()]
	if _sprite != null:
		_base_sprite_pos = _sprite.position
	_update_z_index()


func _process(delta: float) -> void:
	if is_selected or is_moving:
		_pulse_time += delta * 4.0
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
	}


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
	else:
		_sprite.position = _base_sprite_pos
		_sprite.modulate = Color.WHITE
	_update_z_index()
