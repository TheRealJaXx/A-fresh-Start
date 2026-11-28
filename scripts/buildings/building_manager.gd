class_name BuildingManager
extends Node2D

signal selection_changed(building: BuildingBase)
signal move_mode_changed(is_moving: bool, building: BuildingBase, is_valid: bool)
signal move_validity_changed(is_valid: bool)
signal town_changed
signal coins_earned(amount: int)
signal building_purchased(cost: int)
signal building_refunded(refund: int)
signal action_blocked
signal construction_finished_chime
signal income_rate_changed(total_per_minute: float)
signal feedback_message(message: String)

const BUILDING_SCENES := {
	"starter_house": preload("res://scenes/buildings/starter_house.tscn"),
	"gazebo": preload("res://scenes/buildings/gazebo.tscn"),
	"bakery": preload("res://scenes/buildings/bakery.tscn"),
	"market": preload("res://scenes/buildings/market.tscn"),
	"cafe": preload("res://scenes/buildings/cafe.tscn"),
	"clocktower": preload("res://scenes/buildings/clocktower.tscn"),
}

const BUILDING_COSTS := {
	"starter_house": 0,
	"gazebo": 15,
	"bakery": 45,
	"market": 120,
	"cafe": 280,
	"clocktower": 950,
}

var _environment: TownEnvironment
var _buildings: Array[BuildingBase] = []
var _selected_building: BuildingBase = null
var _moving_building: BuildingBase = null
var _move_original_position := Vector2.ZERO
var _is_move_valid := true
var _is_placing_new := false

@onready var _buildings_container: Node2D = $BuildingsContainer


func setup(environment: TownEnvironment) -> void:
	_environment = environment


func initialize_town(saved_buildings: Array) -> void:
	for child in _buildings_container.get_children():
		child.queue_free()
	_buildings.clear()
	_selected_building = null
	_moving_building = null

	if saved_buildings.is_empty():
		spawn_building("starter_house", WorldConfig.WORLD_CENTER, "starter_house_1")
		income_rate_changed.emit(get_total_income_per_minute())
		return

	var spawned_any := false
	for entry in saved_buildings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var dict: Dictionary = entry
		var b_type := str(dict.get("type", "starter_house"))
		var b_id := str(dict.get("id", ""))
		var pos := Vector2(
			float(dict.get("x", WorldConfig.WORLD_CENTER.x)),
			float(dict.get("y", WorldConfig.WORLD_CENTER.y))
		)
		if _environment != null:
			pos = _environment.clamp_to_playable_bounds(pos, 86.0)
		var b := spawn_building(b_type, pos, b_id)
		if b != null:
			b.restore_construction_state(
				bool(dict.get("is_under_construction", false)),
				float(dict.get("build_end_unix", 0.0))
			)
			spawned_any = true

	if not spawned_any:
		spawn_building("starter_house", WorldConfig.WORLD_CENTER, "starter_house_1")

	income_rate_changed.emit(get_total_income_per_minute())


func spawn_building(building_type: String, world_pos: Vector2, custom_id: String = "") -> BuildingBase:
	if not BUILDING_SCENES.has(building_type):
		push_warning("BuildingManager: Unknown building type '%s'" % building_type)
		return null

	var scene: PackedScene = BUILDING_SCENES[building_type]
	var instance := scene.instantiate() as BuildingBase
	if instance == null:
		return null

	if not custom_id.is_empty():
		instance.building_id = custom_id
	_buildings_container.add_child(instance)
	instance.set_world_position(world_pos)
	_connect_building_signals(instance)
	_buildings.append(instance)
	return instance


func get_building_cost(building_type: String) -> int:
	return int(BUILDING_COSTS.get(building_type, 0))


func get_total_income_per_minute() -> float:
	var total := 0.0
	for building in _buildings:
		if is_instance_valid(building) and not building.is_under_construction:
			total += building.income_per_minute
	return total


func get_primary_building() -> BuildingBase:
	if _buildings.is_empty():
		return null
	return _buildings[0]


func get_selected_building() -> BuildingBase:
	return _selected_building


func get_moving_building() -> BuildingBase:
	return _moving_building


func is_in_move_mode() -> bool:
	return _moving_building != null


func is_placing_new() -> bool:
	return _moving_building != null and _is_placing_new


func get_building_at_world_pos(world_pos: Vector2) -> BuildingBase:
	var best: BuildingBase = null
	var best_z := -999999
	for building in _buildings:
		if is_instance_valid(building) and building.contains_world_point(world_pos):
			if building.z_index >= best_z:
				best = building
				best_z = building.z_index
	return best


func select_building(building: BuildingBase) -> void:
	if is_in_move_mode():
		return
	if _selected_building == building:
		if building != null:
			building.play_select_bounce()
		return

	if _selected_building != null and is_instance_valid(_selected_building):
		_selected_building.is_selected = false

	_selected_building = building
	if _selected_building != null:
		_selected_building.is_selected = true
		_selected_building.play_select_bounce()

	selection_changed.emit(_selected_building)


func deselect_all() -> void:
	if is_in_move_mode():
		return
	if _selected_building == null:
		return
	_selected_building.is_selected = false
	_selected_building = null
	selection_changed.emit(null)


func start_moving_selected() -> void:
	if _selected_building == null or is_in_move_mode():
		return
	_is_placing_new = false
	_moving_building = _selected_building
	_move_original_position = _moving_building.position
	_moving_building.is_moving = true
	_evaluate_move_validity()
	move_mode_changed.emit(true, _moving_building, _is_move_valid)


func start_placing_new(building_type: String, world_pos: Vector2) -> void:
	if is_in_move_mode():
		cancel_move()
	deselect_all()

	if not BUILDING_SCENES.has(building_type):
		push_warning("BuildingManager: Unknown building type '%s'" % building_type)
		return

	var scene: PackedScene = BUILDING_SCENES[building_type]
	var preview := scene.instantiate() as BuildingBase
	if preview == null:
		return

	_is_placing_new = true
	_moving_building = preview
	_buildings_container.add_child(preview)

	var spawn_pos := _find_best_spawn_position(world_pos, preview.footprint_radius)
	preview.set_world_position(spawn_pos)
	preview.is_moving = true

	_evaluate_move_validity()
	move_mode_changed.emit(true, _moving_building, _is_move_valid)


func move_preview_to(world_pos: Vector2) -> void:
	if _moving_building == null:
		return
	var clamped := world_pos
	if _environment != null:
		clamped = _environment.clamp_to_playable_bounds(world_pos, _moving_building.footprint_radius)
	_moving_building.set_world_position(clamped)
	_evaluate_move_validity()


func remove_selected_building() -> void:
	if _selected_building == null or is_in_move_mode():
		return
	if _selected_building.building_type == "starter_house":
		action_blocked.emit()
		feedback_message.emit("Your Starter Cottage cannot be removed.")
		return

	var target := _selected_building
	var refund := maxi(1, int(target.build_cost / 2))
	var b_name := target.display_name
	_selected_building = null
	_buildings.erase(target)
	target.queue_free()

	selection_changed.emit(null)
	income_rate_changed.emit(get_total_income_per_minute())
	building_refunded.emit(refund)
	town_changed.emit()
	feedback_message.emit("Removed %s (+$%d refund)" % [b_name, refund])


func confirm_move() -> bool:
	if _moving_building == null:
		return false

	_evaluate_move_validity()
	if not _is_move_valid:
		_moving_building.play_blocked_shake()
		action_blocked.emit()
		feedback_message.emit("Space blocked — move to open grass away from buildings & scenery.")
		return false

	var placed_building := _moving_building
	var was_new := _is_placing_new
	_moving_building.is_moving = false
	_moving_building.is_placement_valid = true
	_moving_building = null
	_is_placing_new = false

	if was_new:
		_connect_building_signals(placed_building)
		_buildings.append(placed_building)
		placed_building.start_construction()
		_selected_building = placed_building
		placed_building.is_selected = true
		building_purchased.emit(placed_building.build_cost)
		selection_changed.emit(placed_building)

	placed_building.play_confirm_bounce()
	move_mode_changed.emit(false, placed_building, true)
	income_rate_changed.emit(get_total_income_per_minute())
	town_changed.emit()

	if was_new:
		var dur_text := WorldConfig.format_duration(placed_building.build_time_seconds)
		feedback_message.emit("Building %s (%s)!" % [placed_building.display_name, dur_text])
	else:
		feedback_message.emit("Town saved!")
	return true


func cancel_move() -> void:
	if _moving_building == null:
		return
	var active_building := _moving_building
	var was_new := _is_placing_new
	_moving_building = null
	_is_placing_new = false

	if was_new:
		active_building.queue_free()
		move_mode_changed.emit(false, null, true)
		feedback_message.emit("Placement cancelled.")
	else:
		active_building.set_world_position(_move_original_position)
		active_building.is_moving = false
		active_building.is_placement_valid = true
		move_mode_changed.emit(false, active_building, true)
		feedback_message.emit("Move cancelled.")


func serialize_buildings() -> Array:
	var result: Array = []
	for building in _buildings:
		if is_instance_valid(building):
			result.append(building.to_save_dict())
	return result


func _connect_building_signals(building: BuildingBase) -> void:
	if not building.construction_completed.is_connected(_on_building_construction_completed):
		building.construction_completed.connect(_on_building_construction_completed)
	if not building.income_generated.is_connected(_on_building_income_generated):
		building.income_generated.connect(_on_building_income_generated)


func _on_building_construction_completed(building: BuildingBase) -> void:
	income_rate_changed.emit(get_total_income_per_minute())
	construction_finished_chime.emit()
	town_changed.emit()
	feedback_message.emit("%s built! (+$%d/min)" % [building.display_name, int(round(building.income_per_minute))])


func _on_building_income_generated(amount: int) -> void:
	coins_earned.emit(amount)


func _find_best_spawn_position(preferred: Vector2, radius: float) -> Vector2:
	var base := preferred
	if _environment != null:
		base = _environment.clamp_to_playable_bounds(preferred, radius)
	if _is_position_valid_for_building(base, radius, _moving_building):
		return base

	for ring in [190.0, 260.0, 340.0, 430.0]:
		for step in range(12):
			var angle := (TAU * float(step)) / 12.0
			var candidate := preferred + Vector2(cos(angle), sin(angle)) * ring
			if _environment != null:
				candidate = _environment.clamp_to_playable_bounds(candidate, radius)
			if _is_position_valid_for_building(candidate, radius, _moving_building):
				return candidate

	return base


func _is_position_valid_for_building(pos: Vector2, radius: float, ignored: BuildingBase) -> bool:
	if _environment != null and not _environment.is_circle_clear(pos, radius):
		return false
	for other in _buildings:
		if other == ignored or not is_instance_valid(other):
			continue
		if pos.distance_to(other.position) < (radius + other.footprint_radius):
			return false
	return true


func _evaluate_move_validity() -> void:
	if _moving_building == null:
		return
	var valid := _is_position_valid_for_building(
		_moving_building.position,
		_moving_building.footprint_radius,
		_moving_building
	)
	var changed := (valid != _is_move_valid)
	_is_move_valid = valid
	_moving_building.is_placement_valid = valid
	if changed:
		move_validity_changed.emit(_is_move_valid)
