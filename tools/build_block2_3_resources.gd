extends SceneTree

const TILE_SIZE: Vector2i = Vector2i(16, 16)


func _init() -> void:
	call_deferred(&"_build_all")


func _build_all() -> void:
	_build_water_tileset()
	_build_laser_sentry_frames()
	_build_tracking_sentry_frames()
	_build_laser_impact_frames()
	_build_mob_projectile_frames()
	_build_correction_pulse_frames()
	_build_shock_sparks_frames()
	print("ALL_BLOCK2_3_RESOURCES_BUILT")
	quit(0)


func _build_water_tileset() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/hazards/water_tileset.png") as Texture2D
	assert(tex != null, "Missing water_tileset.png")

	var ts: TileSet = TileSet.new()
	ts.tile_size = TILE_SIZE
	# Physics Layer 0 -> Hazards (bit 8)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 8)
	ts.set_physics_layer_collision_mask(0, 0)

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
	var surface_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-8, -5),
		Vector2(8, -5),
		Vector2(8, 8),
		Vector2(-8, 8),
	])

	# (0,0) Animated surface water (2 horizontal frames at 3 FPS)
	var surface_coords: Vector2i = Vector2i(0, 0)
	atlas.create_tile(surface_coords)
	atlas.set_tile_animation_columns(surface_coords, 2)
	atlas.set_tile_animation_frames_count(surface_coords, 2)
	atlas.set_tile_animation_speed(surface_coords, 3.0)
	atlas.set_tile_animation_frame_duration(surface_coords, 0, 1.0)
	atlas.set_tile_animation_frame_duration(surface_coords, 1, 1.0)
	var sdata: TileData = atlas.get_tile_data(surface_coords, 0)
	sdata.add_collision_polygon(0)
	sdata.set_collision_polygon_points(0, 0, surface_poly)

	# (0,1) Animated deep water (2 horizontal frames at 3 FPS)
	var deep_coords: Vector2i = Vector2i(0, 1)
	atlas.create_tile(deep_coords)
	atlas.set_tile_animation_columns(deep_coords, 2)
	atlas.set_tile_animation_frames_count(deep_coords, 2)
	atlas.set_tile_animation_speed(deep_coords, 3.0)
	atlas.set_tile_animation_frame_duration(deep_coords, 0, 1.0)
	atlas.set_tile_animation_frame_duration(deep_coords, 1, 1.0)
	var ddata: TileData = atlas.get_tile_data(deep_coords, 0)
	ddata.add_collision_polygon(0)
	ddata.set_collision_polygon_points(0, 0, full_poly)

	var err: Error = ResourceSaver.save(ts, "res://world/water_tileset.tres")
	assert(err == OK, "Failed saving water_tileset.tres")
	print("Saved TileSet: res://world/water_tileset.tres")


func _build_laser_sentry_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/hazards/laser_sentry.png") as Texture2D
	assert(tex != null, "Missing laser_sentry.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"idle", tex, Vector2i(16, 16), 0, 0, 1, 4.0, true)
	_add_frames(sf, &"aim", tex, Vector2i(16, 16), 0, 1, 1, 6.0, true)
	_add_frames(sf, &"fire", tex, Vector2i(16, 16), 0, 2, 1, 8.0, true)
	_add_frames(sf, &"disabled", tex, Vector2i(16, 16), 0, 3, 1, 4.0, true)
	_save_frames(sf, "res://assets/sprites/hazards/laser_sentry_frames.tres")


func _build_tracking_sentry_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/hazards/tracking_sentry_head.png") as Texture2D
	assert(tex != null, "Missing tracking_sentry_head.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"idle", tex, Vector2i(24, 24), 0, 0, 1, 4.0, true)
	_add_frames(sf, &"aim", tex, Vector2i(24, 24), 0, 1, 1, 6.0, true)
	_add_frames(sf, &"fire", tex, Vector2i(24, 24), 0, 2, 1, 8.0, true)
	_add_frames(sf, &"disabled", tex, Vector2i(24, 24), 0, 3, 1, 4.0, true)
	_save_frames(sf, "res://assets/sprites/hazards/tracking_sentry_frames.tres")


func _build_laser_impact_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/hazards/laser_impact.png") as Texture2D
	assert(tex != null, "Missing laser_impact.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"impact", tex, Vector2i(16, 16), 0, 0, 2, 12.0, true)
	_save_frames(sf, "res://assets/sprites/hazards/laser_impact_frames.tres")


func _build_mob_projectile_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/hazards/mob_projectile.png") as Texture2D
	assert(tex != null, "Missing mob_projectile.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"fly", tex, Vector2i(16, 16), 0, 0, 2, 10.0, true)
	_save_frames(sf, "res://assets/sprites/hazards/mob_projectile_frames.tres")


func _build_correction_pulse_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/vfx/correction_pulse_vfx.png") as Texture2D
	assert(tex != null, "Missing correction_pulse_vfx.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"pulse", tex, Vector2i(96, 96), 0, 0, 4, 24.0, false)
	_save_frames(sf, "res://assets/sprites/vfx/correction_pulse_frames.tres")


func _build_shock_sparks_frames() -> void:
	var tex: Texture2D = ResourceLoader.load("res://assets/sprites/vfx/shock_sparks.png") as Texture2D
	assert(tex != null, "Missing shock_sparks.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"sparks", tex, Vector2i(16, 16), 0, 0, 3, 14.0, true)
	_save_frames(sf, "res://assets/sprites/vfx/shock_sparks_frames.tres")


func _new_clean_frames() -> SpriteFrames:
	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	return sf


func _add_frames(
	sf: SpriteFrames,
	anim_name: StringName,
	tex: Texture2D,
	cell_size: Vector2i,
	row: int,
	start_col: int,
	count: int,
	fps: float,
	loop: bool
) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for i: int in range(count):
		var atlas_tex: AtlasTexture = AtlasTexture.new()
		atlas_tex.atlas = tex
		atlas_tex.region = Rect2(
			float((start_col + i) * cell_size.x),
			float(row * cell_size.y),
			float(cell_size.x),
			float(cell_size.y)
		)
		atlas_tex.filter_clip = true
		sf.add_frame(anim_name, atlas_tex)


func _save_frames(sf: SpriteFrames, save_path: String) -> void:
	var err: Error = ResourceSaver.save(sf, save_path)
	assert(err == OK, "Failed saving SpriteFrames: " + save_path)
	print("Saved SpriteFrames: ", save_path)
