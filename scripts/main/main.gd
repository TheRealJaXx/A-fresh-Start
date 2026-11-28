class_name MainGame
extends Node2D

var _coins := 0
var _income_per_minute := 0.0

@onready var _environment: TownEnvironment = $TownEnvironment
@onready var _building_manager: BuildingManager = $BuildingManager
@onready var _camera: CameraController = $CameraController
@onready var _input_handler: InputHandler = $InputHandler
@onready var _save_manager: SaveManager = $SaveManager
@onready var _sound_manager: SoundManager = $SoundManager
@onready var _hud: HUD = $HUD


func _ready() -> void:
	_building_manager.setup(_environment)
	_input_handler.setup(_camera, _building_manager, _hud)

	_building_manager.selection_changed.connect(_on_selection_changed)
	_building_manager.move_mode_changed.connect(_on_move_mode_changed)
	_building_manager.move_validity_changed.connect(_on_move_validity_changed)
	_building_manager.town_changed.connect(_save_town_state)
	_building_manager.coins_earned.connect(_on_coins_earned)
	_building_manager.building_purchased.connect(_on_building_purchased)
	_building_manager.building_refunded.connect(_on_building_refunded)
	_building_manager.action_blocked.connect(_sound_manager.play_blocked)
	_building_manager.construction_finished_chime.connect(_sound_manager.play_complete_chime)
	_building_manager.income_rate_changed.connect(_on_income_rate_changed)
	_building_manager.feedback_message.connect(_hud.show_toast)

	_hud.build_selected.connect(_on_build_selected)
	_hud.move_requested.connect(func() -> void:
		_sound_manager.play_tap()
		_building_manager.start_moving_selected()
	)
	_hud.remove_requested.connect(func() -> void:
		_sound_manager.play_tap()
		_building_manager.remove_selected_building()
	)
	_hud.confirm_requested.connect(_on_confirm_requested)
	_hud.cancel_requested.connect(func() -> void:
		_sound_manager.play_tap()
		_building_manager.cancel_move()
	)
	_hud.sound_toggled.connect(_on_sound_toggled)
	_hud.zoom_in_requested.connect(func() -> void:
		_sound_manager.play_tap()
		_camera.step_zoom(1.18)
	)
	_hud.zoom_out_requested.connect(func() -> void:
		_sound_manager.play_tap()
		_camera.step_zoom(1.0 / 1.18)
	)
	_hud.recenter_requested.connect(_on_recenter_requested)

	_load_town_state()


func _process(_delta: float) -> void:
	var selected := _building_manager.get_selected_building()
	if selected != null and not _building_manager.is_in_move_mode():
		_hud.update_selected_building_info(selected)


func _notification(what: int) -> void:
	if what in [
		NOTIFICATION_WM_CLOSE_REQUEST,
		NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_APPLICATION_FOCUS_OUT,
	]:
		_save_town_state()


func _load_town_state() -> void:
	var saved := _save_manager.load_town()
	if saved.is_empty():
		_coins = WorldConfig.STARTING_COINS
		_building_manager.initialize_town([])
		_camera.restore_camera_state(WorldConfig.WORLD_CENTER, WorldConfig.DEFAULT_ZOOM)
		_income_per_minute = _building_manager.get_total_income_per_minute()
		_hud.set_money(_coins, _income_per_minute)
		_save_town_state()
		return

	_coins = int(saved.get("coins", WorldConfig.STARTING_COINS))
	var saved_buildings: Array = saved.get("buildings", [])
	_building_manager.initialize_town(saved_buildings)
	_income_per_minute = _building_manager.get_total_income_per_minute()

	var saved_unix := float(saved.get("saved_unix", 0.0))
	if saved_unix > 0.0 and _income_per_minute > 0.0:
		var elapsed := clampf(Time.get_unix_time_from_system() - saved_unix, 0.0, WorldConfig.MAX_BUILD_TIME_SEC)
		var offline_earned := int(floor(_income_per_minute * (elapsed / 60.0)))
		if offline_earned > 0:
			_coins += offline_earned
			_hud.show_toast("Welcome back! Earned +$%d while away" % offline_earned)

	_hud.set_money(_coins, _income_per_minute)

	var cam_data: Dictionary = saved.get("camera", {})
	if not cam_data.is_empty():
		var cam_pos := Vector2(
			float(cam_data.get("x", WorldConfig.WORLD_CENTER.x)),
			float(cam_data.get("y", WorldConfig.WORLD_CENTER.y))
		)
		var cam_zoom := float(cam_data.get("zoom", WorldConfig.DEFAULT_ZOOM))
		_camera.restore_camera_state(cam_pos, cam_zoom)
	else:
		var primary := _building_manager.get_primary_building()
		var target := primary.position if primary != null else WorldConfig.WORLD_CENTER
		_camera.restore_camera_state(target, WorldConfig.DEFAULT_ZOOM)


func _save_town_state() -> void:
	if _save_manager == null or _building_manager == null or _camera == null:
		return
	var buildings_data := _building_manager.serialize_buildings()
	_save_manager.save_town(
		buildings_data,
		_camera.get_target_position(),
		_camera.get_target_zoom(),
		_coins
	)


func _on_coins_earned(amount: int) -> void:
	if amount <= 0:
		return
	_coins += amount
	_sound_manager.play_coin()
	_hud.set_money(_coins, _income_per_minute)


func _on_building_purchased(cost: int) -> void:
	_coins = maxi(0, _coins - cost)
	_sound_manager.play_build_start()
	_hud.set_money(_coins, _income_per_minute)


func _on_building_refunded(refund: int) -> void:
	_coins += refund
	_sound_manager.play_coin()
	_hud.set_money(_coins, _income_per_minute)


func _on_income_rate_changed(total_per_minute: float) -> void:
	_income_per_minute = total_per_minute
	_hud.set_money(_coins, _income_per_minute)


func _on_selection_changed(building: BuildingBase) -> void:
	if building == null:
		_hud.show_idle()
	else:
		_sound_manager.play_tap()
		_hud.show_selected(building)


func _on_build_selected(building_type: String) -> void:
	var cost := _building_manager.get_building_cost(building_type)
	if _coins < cost:
		_sound_manager.play_blocked()
		_hud.shake_build_option(building_type)
		_hud.show_toast("Need $%d to build (you have $%d)" % [cost, _coins])
		return
	_sound_manager.play_tap()
	_hud.close_build_menu()
	_building_manager.start_placing_new(building_type, _camera.get_target_position())


func _on_confirm_requested() -> void:
	if _building_manager.confirm_move():
		if not _building_manager.is_placing_new():
			_sound_manager.play_tap()


func _on_move_mode_changed(is_moving: bool, building: BuildingBase, is_valid: bool) -> void:
	if is_moving and building != null:
		_hud.show_move_mode(building.display_name, is_valid, _building_manager.is_placing_new())
	elif building != null and building.is_selected:
		_hud.show_selected(building)
	else:
		_hud.show_idle()


func _on_move_validity_changed(is_valid: bool) -> void:
	_hud.update_move_validity(is_valid)


func _on_sound_toggled() -> void:
	var next_muted := not _sound_manager.is_muted()
	_sound_manager.set_muted(next_muted)
	_hud.set_sound_muted(next_muted)
	if not next_muted:
		_sound_manager.play_tap()


func _on_recenter_requested() -> void:
	_sound_manager.play_tap()
	var primary := _building_manager.get_primary_building()
	var focus_pos := primary.position if primary != null else WorldConfig.WORLD_CENTER
	_camera.focus_on_world_point(focus_pos, true)
