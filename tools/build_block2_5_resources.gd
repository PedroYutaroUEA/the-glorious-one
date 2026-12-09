extends SceneTree

const INTERACTABLES_DIR: String = "res://assets/sprites/interactables"
const COLLECTIBLES_DIR: String = "res://assets/sprites/collectibles"


func _init() -> void:
	call_deferred(&"_build_all")


func _build_all() -> void:
	_build_wake_capsule_frames()
	_build_bulkhead_door_frames()
	_build_rsa_terminal_frames()
	_build_two_state_frames(INTERACTABLES_DIR, "switch_lever", Vector2i(16, 16), &"off", &"on")
	_build_two_state_frames(INTERACTABLES_DIR, "pulse_sensor", Vector2i(16, 16), &"off", &"on")
	_build_loop_frames(INTERACTABLES_DIR, "warning_sign", Vector2i(16, 32), &"idle", 2, 2.0)
	_build_loop_frames(INTERACTABLES_DIR, "interact_prompt_e", Vector2i(16, 16), &"idle", 2, 3.0)

	_build_loop_frames(COLLECTIBLES_DIR, "false_memory", Vector2i(16, 16), &"idle", 2, 3.0)
	_build_loop_frames(COLLECTIBLES_DIR, "quantum_key", Vector2i(16, 16), &"idle", 2, 3.5)
	_build_loop_frames(COLLECTIBLES_DIR, "data_document", Vector2i(16, 16), &"idle", 2, 2.5)

	print("ALL_BLOCK2_5_RESOURCES_BUILT")
	quit(0)


func _build_wake_capsule_frames() -> void:
	var tex: Texture2D = _load_tex(INTERACTABLES_DIR + "/wake_capsule.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"closed", tex, Vector2i(32, 48), 0, 0, 1, 1.0, false)
	_add_frames(sf, &"open", tex, Vector2i(32, 48), 0, 1, 1, 1.0, false)
	_save_frames(sf, INTERACTABLES_DIR + "/wake_capsule_frames.tres")


func _build_bulkhead_door_frames() -> void:
	var tex: Texture2D = _load_tex(INTERACTABLES_DIR + "/bulkhead_door.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"locked", tex, Vector2i(32, 48), 0, 0, 1, 1.0, false)
	_add_frames(sf, &"opening", tex, Vector2i(32, 48), 0, 1, 3, 9.0, false)
	_add_frames(sf, &"open", tex, Vector2i(32, 48), 0, 3, 1, 1.0, false)
	sf.add_animation(&"closing")
	sf.set_animation_speed(&"closing", 9.0)
	sf.set_animation_loop(&"closing", false)
	for col: int in [2, 1, 0]:
		var atlas_tex: AtlasTexture = AtlasTexture.new()
		atlas_tex.atlas = tex
		atlas_tex.region = Rect2(float(col * 32), 0.0, 32.0, 48.0)
		atlas_tex.filter_clip = true
		sf.add_frame(&"closing", atlas_tex)
	_save_frames(sf, INTERACTABLES_DIR + "/bulkhead_door_frames.tres")
	_save_frames(sf, INTERACTABLES_DIR + "/bulkhead_door_frames.tres")


func _build_rsa_terminal_frames() -> void:
	var tex: Texture2D = _load_tex(INTERACTABLES_DIR + "/rsa_terminal.png")
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, &"off", tex, Vector2i(32, 32), 0, 0, 1, 1.0, false)
	_add_frames(sf, &"active", tex, Vector2i(32, 32), 0, 1, 1, 1.0, false)
	_add_frames(sf, &"decrypted", tex, Vector2i(32, 32), 0, 2, 1, 1.0, false)
	_save_frames(sf, INTERACTABLES_DIR + "/rsa_terminal_frames.tres")


func _build_two_state_frames(
	dir_path: String,
	base_name: String,
	cell_size: Vector2i,
	anim_a: StringName,
	anim_b: StringName
) -> void:
	var tex: Texture2D = _load_tex("%s/%s.png" % [dir_path, base_name])
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, anim_a, tex, cell_size, 0, 0, 1, 1.0, false)
	_add_frames(sf, anim_b, tex, cell_size, 0, 1, 1, 1.0, false)
	_save_frames(sf, "%s/%s_frames.tres" % [dir_path, base_name])


func _build_loop_frames(
	dir_path: String,
	base_name: String,
	cell_size: Vector2i,
	anim_name: StringName,
	frame_count: int,
	fps: float
) -> void:
	var tex: Texture2D = _load_tex("%s/%s.png" % [dir_path, base_name])
	var sf: SpriteFrames = _new_clean_frames()
	_add_frames(sf, anim_name, tex, cell_size, 0, 0, frame_count, fps, true)
	_save_frames(sf, "%s/%s_frames.tres" % [dir_path, base_name])


func _load_tex(png_path: String) -> Texture2D:
	var tex: Texture2D = ResourceLoader.load(png_path) as Texture2D
	assert(tex != null, "Missing texture: " + png_path)
	return tex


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
