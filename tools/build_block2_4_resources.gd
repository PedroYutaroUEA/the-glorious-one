extends SceneTree

const MOBS_DIR: String = "res://assets/sprites/mobs"


func _init() -> void:
	call_deferred(&"_build_all")


func _build_all() -> void:
	for v: int in range(1, 6):
		_build_small_frames("mob_small_head_0%d" % v)
		_build_small_frames("mob_small_body_0%d" % v)
		_build_medium_frames("mob_medium_head_0%d" % v)
		_build_medium_frames("mob_medium_body_0%d" % v)
	print("ALL_BLOCK2_4_RESOURCES_BUILT")
	quit(0)


func _build_small_frames(base_name: String) -> void:
	var png_path: String = "%s/%s.png" % [MOBS_DIR, base_name]
	var tex: Texture2D = ResourceLoader.load(png_path) as Texture2D
	assert(tex != null, "Missing texture: " + png_path)
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"idle", tex, Vector2i(16, 16), 0, 0, 4, 5.0, true)
	_add_frames(sf, &"flee", tex, Vector2i(16, 16), 1, 0, 4, 10.0, true)
	_add_frames(sf, &"hide", tex, Vector2i(16, 16), 2, 0, 4, 4.0, true)
	_save_frames(sf, "%s/%s_frames.tres" % [MOBS_DIR, base_name])


func _build_medium_frames(base_name: String) -> void:
	var png_path: String = "%s/%s.png" % [MOBS_DIR, base_name]
	var tex: Texture2D = ResourceLoader.load(png_path) as Texture2D
	assert(tex != null, "Missing texture: " + png_path)
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"idle", tex, Vector2i(32, 32), 0, 0, 4, 5.0, true)
	_add_frames(sf, &"retreat", tex, Vector2i(32, 32), 1, 0, 4, 9.0, true)
	_add_frames(sf, &"attack_melee", tex, Vector2i(32, 32), 2, 0, 4, 11.0, false)
	_add_frames(sf, &"attack_ranged", tex, Vector2i(32, 32), 3, 0, 4, 10.0, false)
	_save_frames(sf, "%s/%s_frames.tres" % [MOBS_DIR, base_name])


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
