class_name TownEnvironment
extends Node2D

const TEX_OAK := preload("res://assets/environment/tree_oak.svg")
const TEX_PINE := preload("res://assets/environment/tree_pine.svg")
const TEX_BUSH := preload("res://assets/environment/bush_flowers.svg")
const TEX_ROCK := preload("res://assets/environment/rock_cluster.svg")

const COLOR_GRASS_BASE := Color(0.427, 0.761, 0.357, 1.0)
const COLOR_GRASS_PATCH_LIGHT := Color(0.494, 0.816, 0.404, 0.55)
const COLOR_GRASS_PATCH_WARM := Color(0.545, 0.835, 0.392, 0.35)
const COLOR_GRASS_BORDER := Color(0.322, 0.627, 0.286, 1.0)
const COLOR_PATH_OUTLINE := Color(0.706, 0.569, 0.404, 1.0)
const COLOR_PATH_FILL := Color(0.898, 0.808, 0.635, 1.0)
const COLOR_PATH_HIGHLIGHT := Color(0.953, 0.882, 0.729, 0.75)
const POND_CENTER := Vector2(2360.0, 1220.0)
const POND_RADIUS := 165.0

var _obstacles: Array[Dictionary] = []
var _sway_props: Array[Dictionary] = []
var _grass_patches: Array[Dictionary] = []
var _grass_tufts: Array[Vector2] = []
var _wildflowers: Array[Dictionary] = []
var _path_polylines: Array[PackedVector2Array] = []
var _stepping_stones: Array[Dictionary] = []
var _sway_time := 0.0

@onready var _props_container: Node2D = $PropsContainer


func _ready() -> void:
	_build_meadow_details()
	_build_paths()
	_register_pond_obstacle()
	_spawn_natural_decorations()
	_add_ambience_overlay()
	queue_redraw()


func _process(delta: float) -> void:
	_sway_time += delta * 1.4
	for prop in _sway_props:
		var sprite: Sprite2D = prop["sprite"]
		var phase: float = prop["phase"]
		var amp: float = prop["amp"]
		sprite.rotation = sin(_sway_time + phase) * amp


func _draw() -> void:
	var world_rect := Rect2(Vector2.ZERO, WorldConfig.WORLD_SIZE)

	# Deep meadow perimeter backdrop
	draw_rect(world_rect.grow(360.0), COLOR_GRASS_BORDER)

	# Main sunlit grass field
	draw_rect(world_rect, COLOR_GRASS_BASE)

	# Soft organic grass patches
	for patch in _grass_patches:
		draw_circle(patch["pos"], patch["radius"], patch["color"])

	# Central welcoming lawn highlight
	draw_circle(WorldConfig.WORLD_CENTER, 320.0, Color(0.533, 0.839, 0.427, 0.42))

	# Paths (outline pass, main sandy/cobble pass, soft inner highlight)
	for path_points in _path_polylines:
		if path_points.size() >= 2:
			draw_polyline(path_points, COLOR_PATH_OUTLINE, 64.0, true)
			draw_polyline(path_points, COLOR_PATH_FILL, 50.0, true)
			draw_polyline(path_points, COLOR_PATH_HIGHLIGHT, 24.0, true)

	# Rounded path caps and central plaza pad
	draw_circle(WorldConfig.WORLD_CENTER + Vector2(0.0, 96.0), 54.0, COLOR_PATH_OUTLINE)
	draw_circle(WorldConfig.WORLD_CENTER + Vector2(0.0, 96.0), 46.0, COLOR_PATH_FILL)

	for stone in _stepping_stones:
		draw_circle(stone["pos"], stone["radius"], stone["color"])

	_draw_meadow_pond()

	# Tiny meadow grass tufts
	for tuft_pos in _grass_tufts:
		var p1 := tuft_pos + Vector2(-5.0, 2.0)
		var p2 := tuft_pos + Vector2(0.0, -6.0)
		var p3 := tuft_pos + Vector2(5.0, 2.0)
		draw_line(tuft_pos, p1, Color(0.32, 0.64, 0.27, 0.55), 2.0, true)
		draw_line(tuft_pos, p2, Color(0.35, 0.69, 0.29, 0.65), 2.0, true)
		draw_line(tuft_pos, p3, Color(0.32, 0.64, 0.27, 0.55), 2.0, true)

	# Wildflower dots
	for flower in _wildflowers:
		draw_circle(flower["pos"], flower["size"], flower["color"])
		draw_circle(flower["pos"], flower["size"] * 0.42, Color(1.0, 0.92, 0.45, 0.95))

	# Playable valley border posts / soft boundary outline
	var playable := Rect2(
		Vector2(WorldConfig.PLAYABLE_MARGIN, WorldConfig.PLAYABLE_MARGIN),
		WorldConfig.WORLD_SIZE - Vector2(WorldConfig.PLAYABLE_MARGIN * 2.0, WorldConfig.PLAYABLE_MARGIN * 2.0)
	)
	draw_rect(playable, Color(0.28, 0.54, 0.24, 0.25), false, 4.0)


func is_circle_clear(world_pos: Vector2, radius: float) -> bool:
	var min_x := WorldConfig.PLAYABLE_MARGIN + radius * 0.5
	var max_x := WorldConfig.WORLD_SIZE.x - WorldConfig.PLAYABLE_MARGIN - radius * 0.5
	var min_y := WorldConfig.PLAYABLE_MARGIN + radius * 0.5
	var max_y := WorldConfig.WORLD_SIZE.y - WorldConfig.PLAYABLE_MARGIN - radius * 0.5
	if world_pos.x < min_x or world_pos.x > max_x or world_pos.y < min_y or world_pos.y > max_y:
		return false

	for obs in _obstacles:
		var obs_pos: Vector2 = obs["position"]
		var obs_radius: float = obs["radius"]
		if world_pos.distance_to(obs_pos) < (radius + obs_radius):
			return false

	return true


func clamp_to_playable_bounds(world_pos: Vector2, radius: float) -> Vector2:
	var min_x := WorldConfig.PLAYABLE_MARGIN + radius * 0.5
	var max_x := WorldConfig.WORLD_SIZE.x - WorldConfig.PLAYABLE_MARGIN - radius * 0.5
	var min_y := WorldConfig.PLAYABLE_MARGIN + radius * 0.5
	var max_y := WorldConfig.WORLD_SIZE.y - WorldConfig.PLAYABLE_MARGIN - radius * 0.5
	return Vector2(
		clampf(world_pos.x, min_x, max_x),
		clampf(world_pos.y, min_y, max_y)
	)


func _build_meadow_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201

	for i in range(55):
		var pos := Vector2(
			rng.randf_range(120.0, WorldConfig.WORLD_SIZE.x - 120.0),
			rng.randf_range(120.0, WorldConfig.WORLD_SIZE.y - 120.0)
		)
		var col := COLOR_GRASS_PATCH_LIGHT if i % 2 == 0 else COLOR_GRASS_PATCH_WARM
		_grass_patches.append({
			"pos": pos,
			"radius": rng.randf_range(70.0, 175.0),
			"color": col,
		})

	for i in range(180):
		_grass_tufts.append(Vector2(
			rng.randf_range(80.0, WorldConfig.WORLD_SIZE.x - 80.0),
			rng.randf_range(80.0, WorldConfig.WORLD_SIZE.y - 80.0)
		))

	var flower_colors := [
		Color(1.0, 0.98, 0.92, 0.9),
		Color(1.0, 0.62, 0.72, 0.9),
		Color(0.64, 0.87, 1.0, 0.9),
		Color(1.0, 0.85, 0.42, 0.9),
	]
	for i in range(120):
		_wildflowers.append({
			"pos": Vector2(
				rng.randf_range(120.0, WorldConfig.WORLD_SIZE.x - 120.0),
				rng.randf_range(120.0, WorldConfig.WORLD_SIZE.y - 120.0)
			),
			"size": rng.randf_range(4.0, 6.5),
			"color": flower_colors[i % flower_colors.size()],
		})


func _build_paths() -> void:
	var c := WorldConfig.WORLD_CENTER

	# Main gentle lane from south meadow up to the starter house doorstep
	var south_lane := PackedVector2Array([
		c + Vector2(0.0, 96.0),
		c + Vector2(18.0, 260.0),
		c + Vector2(-36.0, 460.0),
		c + Vector2(20.0, 690.0),
		c + Vector2(-10.0, 950.0),
	])
	_path_polylines.append(south_lane)

	# East scenic fork for future town expansion
	var east_lane := PackedVector2Array([
		c + Vector2(12.0, 235.0),
		c + Vector2(240.0, 220.0),
		c + Vector2(490.0, 270.0),
		c + Vector2(760.0, 210.0),
		c + Vector2(1020.0, 260.0),
	])
	_path_polylines.append(east_lane)

	# West scenic fork
	var west_lane := PackedVector2Array([
		c + Vector2(-8.0, 240.0),
		c + Vector2(-240.0, 265.0),
		c + Vector2(-500.0, 210.0),
		c + Vector2(-780.0, 250.0),
	])
	_path_polylines.append(west_lane)

	# Subtle stepping stones along the central path
	var rng := RandomNumberGenerator.new()
	rng.seed = 7712
	for path in _path_polylines:
		for i in range(path.size() - 1):
			var a := path[i]
			var b := path[i + 1]
			var steps := 5
			for s in range(1, steps):
				var t := float(s) / float(steps)
				var pt := a.lerp(b, t) + Vector2(rng.randf_range(-11.0, 11.0), rng.randf_range(-11.0, 11.0))
				_stepping_stones.append({
					"pos": pt,
					"radius": rng.randf_range(5.0, 9.0),
					"color": Color(0.81, 0.75, 0.64, 0.55),
				})


func _spawn_natural_decorations() -> void:
	# Hand-curated scenic spots + procedural outer meadow scatter
	var curated_props := [
		# Cozy framing near central clearing (keeps center clear!)
		{"type": "oak", "pos": Vector2(1210, 970), "scale": 0.95},
		{"type": "bush", "pos": Vector2(1310, 1020), "scale": 0.85},
		{"type": "pine", "pos": Vector2(1980, 950), "scale": 0.95},
		{"type": "bush", "pos": Vector2(1910, 1040), "scale": 0.8},
		{"type": "rock", "pos": Vector2(1260, 1360), "scale": 0.85},
		{"type": "oak", "pos": Vector2(1990, 1340), "scale": 0.92},
		{"type": "bush", "pos": Vector2(1470, 920), "scale": 0.78},
		{"type": "bush", "pos": Vector2(1745, 925), "scale": 0.8},

		# Mid-ring groves
		{"type": "oak", "pos": Vector2(880, 820), "scale": 1.05},
		{"type": "pine", "pos": Vector2(760, 900), "scale": 1.0},
		{"type": "bush", "pos": Vector2(850, 950), "scale": 0.9},
		{"type": "rock", "pos": Vector2(1010, 1620), "scale": 0.95},
		{"type": "oak", "pos": Vector2(860, 1660), "scale": 1.05},
		{"type": "pine", "pos": Vector2(2280, 820), "scale": 1.08},
		{"type": "oak", "pos": Vector2(2410, 910), "scale": 1.0},
		{"type": "bush", "pos": Vector2(2260, 960), "scale": 0.88},
		{"type": "rock", "pos": Vector2(2200, 1660), "scale": 0.95},
		{"type": "pine", "pos": Vector2(2360, 1700), "scale": 1.05},
		{"type": "oak", "pos": Vector2(1410, 1790), "scale": 1.0},
		{"type": "bush", "pos": Vector2(1810, 1760), "scale": 0.9},
		{"type": "oak", "pos": Vector2(1590, 620), "scale": 1.05},
		{"type": "pine", "pos": Vector2(1730, 580), "scale": 0.95},
		{"type": "rock", "pos": Vector2(1440, 640), "scale": 0.85},
	]

	for item in curated_props:
		_add_prop(item["type"], item["pos"], item["scale"])

	# Outer forest rim & distant meadow clusters
	var rng := RandomNumberGenerator.new()
	rng.seed = 9051
	var types := ["oak", "pine", "oak", "bush", "rock"]
	for i in range(44):
		var pos := Vector2(
			rng.randf_range(160.0, WorldConfig.WORLD_SIZE.x - 160.0),
			rng.randf_range(160.0, WorldConfig.WORLD_SIZE.y - 160.0)
		)
		# Keep central development zone & main paths clear
		if pos.distance_to(WorldConfig.WORLD_CENTER) < 520.0:
			continue
		if _is_near_path(pos, 105.0):
			continue
		if not is_circle_clear(pos, 95.0):
			continue
		var t: String = types[i % types.size()]
		_add_prop(t, pos, rng.randf_range(0.82, 1.12))


func _is_near_path(pos: Vector2, min_dist: float) -> bool:
	for path in _path_polylines:
		for i in range(path.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(pos, path[i], path[i + 1])
			if pos.distance_to(closest) < min_dist:
				return true
	return false


func _add_prop(prop_type: String, world_pos: Vector2, prop_scale: float) -> void:
	var sprite := Sprite2D.new()
	var radius := 42.0
	var offset_y := -55.0
	var sway_amp := 0.016

	match prop_type:
		"oak":
			sprite.texture = TEX_OAK
			radius = 48.0 * prop_scale
			offset_y = -68.0
			sway_amp = 0.018
		"pine":
			sprite.texture = TEX_PINE
			radius = 42.0 * prop_scale
			offset_y = -72.0
			sway_amp = 0.02
		"bush":
			sprite.texture = TEX_BUSH
			radius = 28.0 * prop_scale
			offset_y = -24.0
			sway_amp = 0.012
		"rock":
			sprite.texture = TEX_ROCK
			radius = 34.0 * prop_scale
			offset_y = -20.0
			sway_amp = 0.0

	sprite.position = world_pos
	sprite.offset = Vector2(0.0, offset_y)
	sprite.scale = Vector2.ONE * prop_scale
	sprite.z_index = int(world_pos.y)
	_props_container.add_child(sprite)

	_obstacles.append({
		"position": world_pos,
		"radius": radius,
	})

	if sway_amp > 0.0:
		_sway_props.append({
			"sprite": sprite,
			"phase": world_pos.x * 0.01 + world_pos.y * 0.007,
			"amp": sway_amp,
		})


func _register_pond_obstacle() -> void:
	_obstacles.append({
		"position": POND_CENTER,
		"radius": POND_RADIUS,
	})


func _add_ambience_overlay() -> void:
	var ambience := MeadowAmbience.new()
	ambience.pond_center = POND_CENTER
	add_child(ambience)


func _draw_meadow_pond() -> void:
	# Soft sandy/stone shore bank
	draw_circle(POND_CENTER, 152.0, Color(0.84, 0.77, 0.62, 1.0))
	draw_circle(POND_CENTER + Vector2(68.0, 26.0), 96.0, Color(0.84, 0.77, 0.62, 1.0))
	# Deep pond rim
	draw_circle(POND_CENTER, 136.0, Color(0.24, 0.63, 0.76, 1.0))
	draw_circle(POND_CENTER + Vector2(68.0, 26.0), 82.0, Color(0.24, 0.63, 0.76, 1.0))
	# Main sunlit turquoise water
	draw_circle(POND_CENTER, 126.0, Color(0.36, 0.78, 0.90, 1.0))
	draw_circle(POND_CENTER + Vector2(68.0, 26.0), 74.0, Color(0.36, 0.78, 0.90, 1.0))
	# Sunlit reflection
	draw_circle(POND_CENTER + Vector2(-24.0, -28.0), 58.0, Color(0.56, 0.89, 0.97, 0.45))

	# Lily pads & lotus blossoms
	var pads := [
		POND_CENTER + Vector2(-58.0, 32.0),
		POND_CENTER + Vector2(36.0, -48.0),
		POND_CENTER + Vector2(88.0, 38.0),
	]
	for i in range(pads.size()):
		var p: Vector2 = pads[i]
		draw_circle(p, 16.0, Color(0.34, 0.72, 0.36, 1.0))
		draw_arc(p, 16.0, 0.0, TAU, 24, Color(0.20, 0.48, 0.24, 1.0), 2.5, true)
		if i != 1:
			draw_circle(p + Vector2(2.0, -2.0), 6.0, Color(1.0, 0.64, 0.78, 1.0))
			draw_circle(p + Vector2(2.0, -2.0), 2.5, Color(1.0, 0.88, 0.42, 1.0))

