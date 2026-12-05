extends SceneTree

const TILE_SIZE: Vector2i = Vector2i(16, 16)


func _init() -> void:
	call_deferred(&"_build_all")


func _build_all() -> void:
	_build_tileset(
		"res://assets/tilesets/tileset_sector1_underground.png",
		"res://world/tileset_sector1.tres"
	)
	_build_tileset(
		"res://assets/tilesets/tileset_sector2_ruins.png",
		"res://world/tileset_sector2.tres"
	)
	_build_tileset(
		"res://assets/tilesets/tileset_sector3_bunker.png",
		"res://world/tileset_sector3.tres"
	)
	_build_meowl_sprite_frames()
	_build_meowl_clone_sprite_frames()
	print("ALL_BLOCK2_NATIVE_RESOURCES_BUILT")
	quit(0)


func _build_tileset(texture_path: String, save_path: String) -> void:
	var tex: Texture2D = ResourceLoader.load(texture_path) as Texture2D
	assert(tex != null, "Missing tileset texture: " + texture_path)

	var ts: TileSet = TileSet.new()
	ts.tile_size = TILE_SIZE

	# Physics Layer 0 -> World_Solid (bit 1)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	# Terrain Set 0 -> Match Corners and Sides, Terrain 0 -> "Solid"
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Solid")
	ts.set_terrain_color(0, 0, Color(0.28, 0.78, 0.92, 1.0))

	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.texture = tex
	atlas.texture_region_size = TILE_SIZE
	ts.add_source(atlas, 0)

	var full_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-8, -8),
		Vector2(8, -8),
		Vector2(8, 8),
		Vector2(-8, 8),
	])
	var one_way_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-8, -8),
		Vector2(8, -8),
		Vector2(8, -4),
		Vector2(-8, -4),
	])

	# 1. Create and configure 3x3 Autotile solid block (0,0)..(2,2)
	for row: int in range(3):
		for col: int in range(3):
			var coords: Vector2i = Vector2i(col, row)
			atlas.create_tile(coords)
			var tile_data: TileData = atlas.get_tile_data(coords, 0)
			tile_data.add_collision_polygon(0)
			tile_data.set_collision_polygon_points(0, 0, full_poly)

			tile_data.terrain_set = 0
			tile_data.terrain = 0
			_apply_3x3_peering_bits(tile_data, col, row)

	# 2. Create and configure One-Way platform row (0,3)..(2,3)
	for col: int in range(3):
		var coords: Vector2i = Vector2i(col, 3)
		atlas.create_tile(coords)
		var tile_data: TileData = atlas.get_tile_data(coords, 0)
		tile_data.add_collision_polygon(0)
		tile_data.set_collision_polygon_points(0, 0, one_way_poly)
		tile_data.set_collision_polygon_one_way(0, 0, true)
		tile_data.set_collision_polygon_one_way_margin(0, 0, 1.0)

	# 3. Create 3 decorative tiles (3,0)..(3,2) WITHOUT physics collision
	for row: int in range(3):
		var coords: Vector2i = Vector2i(3, row)
		atlas.create_tile(coords)

	var err: Error = ResourceSaver.save(ts, save_path)
	assert(err == OK, "Failed saving TileSet: " + save_path)
	print("Saved TileSet: ", save_path)


func _apply_3x3_peering_bits(tile_data: TileData, col: int, row: int) -> void:
	var has_left: bool = col > 0
	var has_right: bool = col < 2
	var has_top: bool = row > 0
	var has_bottom: bool = row < 2

	if has_left:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, 0)
	if has_right:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, 0)
	if has_top:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE, 0)
	if has_bottom:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, 0)

	if has_top and has_left:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, 0)
	if has_top and has_right:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, 0)
	if has_bottom and has_left:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, 0)
	if has_bottom and has_right:
		tile_data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, 0)


func _build_meowl_sprite_frames() -> void:
	var loco_tex: Texture2D = ResourceLoader.load("res://assets/sprites/player/meowl_locomotion.png") as Texture2D
	var act_tex: Texture2D = ResourceLoader.load("res://assets/sprites/player/meowl_actions.png") as Texture2D
	assert(loco_tex != null and act_tex != null, "Missing Meowl player spritesheets")

	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")

	_add_grid_animation(sf, &"idle_side", loco_tex, 0, 0, 4, 4.0, true)
	_add_grid_animation(sf, &"walk_side", loco_tex, 1, 0, 4, 7.0, true)
	_add_grid_animation(sf, &"run_side", loco_tex, 2, 0, 4, 11.0, true)
	_add_grid_animation(sf, &"jump", loco_tex, 3, 0, 2, 8.0, false)
	_add_grid_animation(sf, &"fall", loco_tex, 3, 2, 2, 8.0, true)

	_add_grid_animation(sf, &"pulse_cast", act_tex, 0, 0, 4, 10.0, false)
	_add_grid_animation(sf, &"hurt_shock", act_tex, 1, 0, 4, 12.0, true)
	_add_grid_animation(sf, &"shutdown", act_tex, 2, 0, 4, 6.0, false)
	_add_grid_animation(sf, &"idle_front", act_tex, 3, 0, 2, 4.0, true)
	_add_grid_animation(sf, &"interact_back", act_tex, 3, 2, 2, 4.0, true)

	var save_path: String = "res://assets/sprites/player/meowl_frames.tres"
	var err: Error = ResourceSaver.save(sf, save_path)
	assert(err == OK, "Failed saving meowl_frames.tres")
	print("Saved SpriteFrames: ", save_path)


func _build_meowl_clone_sprite_frames() -> void:
	var clone_tex: Texture2D = ResourceLoader.load("res://assets/sprites/player/meowl_clone_static.png") as Texture2D
	assert(clone_tex != null, "Missing meowl_clone_static.png")

	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")

	_add_grid_animation(sf, &"clone_side", clone_tex, 0, 0, 2, 2.0, true)
	_add_grid_animation(sf, &"clone_front", clone_tex, 1, 0, 2, 2.0, true)

	var save_path: String = "res://assets/sprites/player/meowl_clone_frames.tres"
	var err: Error = ResourceSaver.save(sf, save_path)
	assert(err == OK, "Failed saving meowl_clone_frames.tres")
	print("Saved SpriteFrames: ", save_path)


func _add_grid_animation(
	sf: SpriteFrames,
	anim_name: StringName,
	sheet_tex: Texture2D,
	row: int,
	start_col: int,
	frame_count: int,
	fps: float,
	loop: bool
) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for offset_col: int in range(frame_count):
		var atlas_frame: AtlasTexture = AtlasTexture.new()
		atlas_frame.atlas = sheet_tex
		atlas_frame.region = Rect2(
			float((start_col + offset_col) * 32),
			float(row * 32),
			32.0,
			32.0
		)
		atlas_frame.filter_clip = true
		sf.add_frame(anim_name, atlas_frame)
