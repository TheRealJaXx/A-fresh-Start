class_name SaveManager
extends Node

const SAVE_VERSION := 2


func has_save() -> bool:
	return FileAccess.file_exists(WorldConfig.SAVE_PATH)


func save_town(buildings_data: Array, camera_pos: Vector2, camera_zoom: float, coins: int = 0) -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"coins": coins,
		"saved_unix": Time.get_unix_time_from_system(),
		"buildings": buildings_data,
		"camera": {
			"x": camera_pos.x,
			"y": camera_pos.y,
			"zoom": camera_zoom,
		},
	}
	var json_text := JSON.stringify(payload, "\t")
	var file := FileAccess.open(WorldConfig.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: Could not open save file for writing.")
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_town() -> Dictionary:
	if not FileAccess.file_exists(WorldConfig.SAVE_PATH):
		return {}

	var file := FileAccess.open(WorldConfig.SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("SaveManager: Could not open save file for reading.")
		return {}

	var raw_text := file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return {}

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: Save file root is not a Dictionary.")
		return {}

	var data: Dictionary = parsed
	if not data.has("buildings") or typeof(data["buildings"]) != TYPE_ARRAY:
		return {}
	return data
