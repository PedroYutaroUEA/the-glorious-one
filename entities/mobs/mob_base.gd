class_name MobBase
extends CharacterBody2D

signal converted_to_clone(mob: MobBase)
signal state_changed(old_state: StringName, new_state: StringName)

const MOB_SHADER: Shader = preload("res://shaders/mob_appearance.gdshader")
const RAMP_LUT: Texture2D = preload("res://assets/sprites/mobs/mob_gradient_ramps.png")
const CLONE_FRAMES: SpriteFrames = preload("res://assets/sprites/player/meowl_clone_frames.tres")
const SFX_MOB_CONVERT: AudioStream = preload("res://assets/audio/sfx/sfx_mob_convert.wav")

@export_group("Appearance Permutation")
## 0 derives a deterministic seed from GameState.world_seed + node name + initial position.
@export var appearance_seed: int = 0
## -1 selects deterministically from seed; 0..4 forces a specific head variant.
@export_range(-1, 4) var head_variant_override: int = -1
## -1 selects deterministically from seed; 0..4 forces a specific body variant.
@export_range(-1, 4) var body_variant_override: int = -1
## -1 selects deterministically from seed; 0..9 forces one of the 10 gradient ramps.
@export_range(-1, 9) var head_ramp_override: int = -1
## -1 selects deterministically from seed; 0..9 forces one of the 10 gradient ramps.
@export_range(-1, 9) var body_ramp_override: int = -1
@export_enum("Left:-1", "Right:1") var initial_facing: int = -1
@export var persistent_id: StringName = &""

@export_group("Physics")
@export var gravity: float = 980.0
@export var max_fall_speed: float = 480.0

@onready var visual_pivot: Node2D = $VisualPivot
@onready var body_sprite: AnimatedSprite2D = $VisualPivot/BodySprite
@onready var head_sprite: AnimatedSprite2D = $VisualPivot/HeadSprite
@onready var clone_sprite: AnimatedSprite2D = $VisualPivot/CloneSprite
@onready var ledge_check_ray: RayCast2D = $LedgeCheckRay
@onready var wall_check_ray: RayCast2D = $WallCheckRay
@onready var hazard_check_ray: RayCast2D = $HazardCheckRay
@onready var los_ray: RayCast2D = $LOSRay

var resolved_seed: int = 0
var head_variant_index: int = 0
var body_variant_index: int = 0
var head_ramp_index: int = 0
var body_ramp_index: int = 0
var facing_direction: int = -1
var is_converted: bool = false
var current_state_name: StringName = &"idle"

var _head_material: ShaderMaterial = null
var _body_material: ShaderMaterial = null
var _seed_offset: float = 0.0
var _corruption_clock: float = 0.0
var _ending_three_active: bool = false
var _preview_climate_override: int = 0 # 0 = follow autoloads, 1 = Day, 2 = Night, 3 = Fim 3
var _hit_tween: Tween = null
var _resolved_id: StringName = &""
var _convert_sfx: AudioStreamPlayer2D = null


func _ready() -> void:
	add_to_group(&"mobs")
	# Layer 3 = Mobs (bit 4); collides only with Layer 1 = World_Solid (bit 1).
	collision_layer = 4
	collision_mask = 1

	_resolve_appearance_permutation()
	_apply_modular_visuals()
	_setup_clone_visual()
	set_facing(initial_facing)

	TimeManager.phase_changed.connect(_on_climate_changed)
	GuideManager.guide_mode_changed.connect(_on_guide_mode_changed)
	GuideManager.signal_integrity_changed.connect(_on_signal_integrity_changed)
	GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)
	GameState.ending_triggered.connect(_on_ending_triggered)

	_ending_three_active = (
		GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE
		or GuideManager.is_terminated
	)
	_sync_corruption_shader()
	_on_mob_ready()
	_resolved_id = resolve_persistent_id()
	_setup_audio_player()
	_restore_persistent_state()


func _process(delta: float) -> void:
	if is_converted:
		return
	if _is_night_oscillation_active():
		_corruption_clock += delta
		var wave: float = 0.44 + 0.30 * sin(_corruption_clock * 2.8 + _seed_offset * 6.2831)
		wave += 0.14 * sin(_corruption_clock * 7.4 + _seed_offset * 19.1)
		_set_shader_corruption(clampf(wave, 0.06, 0.85))


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	if is_converted:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return
	_mob_physics_process(delta)
	move_and_slide()


func receive_correction_pulse(_origin: Vector2) -> void:
	if not is_converted:
		_apply_converted_visuals()
		if _convert_sfx != null:
			_convert_sfx.play()
		GameState.mark_mob_converted(get_persistent_id(), global_position, facing_direction)
		converted_to_clone.emit(self)

	_play_conversion_feedback()


func _setup_audio_player() -> void:
	_convert_sfx = AudioStreamPlayer2D.new()
	_convert_sfx.name = "ConvertSfxPlayer"
	_convert_sfx.bus = &"SFX"
	_convert_sfx.stream = SFX_MOB_CONVERT
	_convert_sfx.volume_db = -2.5
	_convert_sfx.max_distance = 520.0
	add_child(_convert_sfx)


func resolve_persistent_id() -> StringName:
	if persistent_id != &"":
		return persistent_id
	var parent_cursor: Node = get_parent()
	while parent_cursor != null:
		if parent_cursor is BaseRoom:
			var room: BaseRoom = parent_cursor as BaseRoom
			if room.use_procedural_gen:
				return StringName("%s:%d:%s" % [String(room.room_id), GameState.get_room_seed(room.room_id), name])
			return StringName("%s:%s" % [String(room.room_id), name])
		parent_cursor = parent_cursor.get_parent()
	return StringName(name)


func get_persistent_id() -> StringName:
	if _resolved_id == &"":
		_resolved_id = resolve_persistent_id()
	return _resolved_id


func _restore_persistent_state() -> void:
	var mob_id: StringName = get_persistent_id()
	if not GameState.is_mob_converted(mob_id):
		return
	var saved: Dictionary = GameState.get_converted_mob_data(mob_id)
	if saved.has("x") and saved.has("y"):
		var sx: float = float(saved["x"])
		var sy: float = float(saved["y"])
		if is_finite(sx) and is_finite(sy):
			global_position = Vector2(sx, sy)
	if saved.has("facing"):
		set_facing(int(saved["facing"]))
	_apply_converted_visuals()


func _apply_converted_visuals() -> void:
	is_converted = true
	velocity.x = 0.0
	_set_state(&"converted")
	_on_converted()

	body_sprite.visible = false
	head_sprite.visible = false
	clone_sprite.visible = true
	clone_sprite.flip_h = (facing_direction < 0)
	clone_sprite.play(&"clone_side")
	_set_shader_corruption(0.0)


func set_preview_climate(mode: int) -> void:
	_preview_climate_override = mode
	_ending_three_active = (mode == 3)
	_sync_corruption_shader()


func set_facing(dir: int) -> void:
	var clamped_dir: int = 1 if dir >= 0 else -1
	facing_direction = clamped_dir
	var flip: bool = (facing_direction < 0)
	if body_sprite != null:
		body_sprite.flip_h = flip
	if head_sprite != null:
		head_sprite.flip_h = flip
	if clone_sprite != null:
		clone_sprite.flip_h = flip
	_update_directional_rays()


func play_synced_animation(anim_name: StringName) -> void:
	if is_converted:
		return
	if body_sprite != null and body_sprite.sprite_frames != null and body_sprite.sprite_frames.has_animation(anim_name):
		if body_sprite.animation != anim_name:
			body_sprite.play(anim_name)
	if head_sprite != null and head_sprite.sprite_frames != null and head_sprite.sprite_frames.has_animation(anim_name):
		if head_sprite.animation != anim_name:
			head_sprite.play(anim_name)
			head_sprite.frame = body_sprite.frame


func get_current_corruption_strength() -> float:
	if _body_material == null:
		return 0.0
	return float(_body_material.get_shader_parameter(&"corruption_strength"))


# --- Virtual hooks for subclasses ---

func _on_mob_ready() -> void:
	pass


func _mob_physics_process(_delta: float) -> void:
	pass


func _on_converted() -> void:
	pass


func _get_head_frames_list() -> Array[SpriteFrames]:
	return []


func _get_body_frames_list() -> Array[SpriteFrames]:
	return []


func _get_ramp_row_offset() -> int:
	return 0


func _get_ray_probe_distance() -> float:
	return 12.0


func _get_ray_height_offset() -> float:
	return -8.0


# --- Helpers ---

func _set_state(new_state: StringName) -> void:
	if new_state == current_state_name:
		return
	var old_state: StringName = current_state_name
	current_state_name = new_state
	state_changed.emit(old_state, new_state)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)


func _find_player() -> Node2D:
	return get_tree().get_first_node_in_group(&"player") as Node2D


func _has_line_of_sight(target_global_pos: Vector2) -> bool:
	if los_ray == null:
		return true
	var local_target: Vector2 = to_local(target_global_pos) - los_ray.position
	los_ray.target_position = local_target
	los_ray.force_raycast_update()
	return not los_ray.is_colliding()


func _is_path_safe(dir_x: int) -> bool:
	var sign_x: float = 1.0 if dir_x >= 0 else -1.0
	var probe_dist: float = _get_ray_probe_distance()
	var probe_y: float = _get_ray_height_offset()

	if wall_check_ray != null:
		wall_check_ray.position = Vector2(0.0, probe_y)
		wall_check_ray.target_position = Vector2(sign_x * probe_dist, 0.0)
		wall_check_ray.force_raycast_update()
		if wall_check_ray.is_colliding():
			return false

	if ledge_check_ray != null:
		ledge_check_ray.position = Vector2(sign_x * probe_dist, -2.0)
		ledge_check_ray.target_position = Vector2(0.0, 20.0)
		ledge_check_ray.force_raycast_update()
		if not ledge_check_ray.is_colliding():
			return false

	if hazard_check_ray != null:
		hazard_check_ray.position = Vector2(sign_x * probe_dist, -4.0)
		hazard_check_ray.target_position = Vector2(0.0, 22.0)
		hazard_check_ray.force_raycast_update()
		if hazard_check_ray.is_colliding():
			return false

	return true


func _update_directional_rays() -> void:
	var sign_x: float = float(facing_direction)
	var probe_dist: float = _get_ray_probe_distance()
	var probe_y: float = _get_ray_height_offset()
	if wall_check_ray != null:
		wall_check_ray.position = Vector2(0.0, probe_y)
		wall_check_ray.target_position = Vector2(sign_x * probe_dist, 0.0)
	if ledge_check_ray != null:
		ledge_check_ray.position = Vector2(sign_x * probe_dist, -2.0)
		ledge_check_ray.target_position = Vector2(0.0, 20.0)
	if hazard_check_ray != null:
		hazard_check_ray.position = Vector2(sign_x * probe_dist, -4.0)
		hazard_check_ray.target_position = Vector2(0.0, 22.0)


func _resolve_appearance_permutation() -> void:
	if appearance_seed != 0:
		resolved_seed = appearance_seed
	else:
		var sig: String = "%s:%d:%d" % [name, int(round(position.x)), int(round(position.y))]
		resolved_seed = _hash_deterministic(GameState.world_seed, sig)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = resolved_seed

	head_variant_index = head_variant_override if head_variant_override >= 0 else rng.randi_range(0, 4)
	body_variant_index = body_variant_override if body_variant_override >= 0 else rng.randi_range(0, 4)

	var ramp_offset: int = _get_ramp_row_offset()
	var local_head_ramp: int = head_ramp_override if head_ramp_override >= 0 else rng.randi_range(0, 9)
	var local_body_ramp: int = body_ramp_override if body_ramp_override >= 0 else rng.randi_range(0, 9)
	head_ramp_index = ramp_offset + local_head_ramp
	body_ramp_index = ramp_offset + local_body_ramp
	_seed_offset = rng.randf()


func _hash_deterministic(base_seed: int, key: String) -> int:
	var hash_val: int = 2166136261 ^ (base_seed & 0xFFFFFFFF)
	var bytes: PackedByteArray = key.to_utf8_buffer()
	for byte_val: int in bytes:
		hash_val = ((hash_val ^ byte_val) * 16777619) & 0xFFFFFFFF
	return hash_val if hash_val != 0 else 1337


func _apply_modular_visuals() -> void:
	var head_frames_list: Array[SpriteFrames] = _get_head_frames_list()
	var body_frames_list: Array[SpriteFrames] = _get_body_frames_list()

	if not body_frames_list.is_empty():
		body_sprite.sprite_frames = body_frames_list[clampi(body_variant_index, 0, body_frames_list.size() - 1)]
	if not head_frames_list.is_empty():
		head_sprite.sprite_frames = head_frames_list[clampi(head_variant_index, 0, head_frames_list.size() - 1)]

	_body_material = ShaderMaterial.new()
	_body_material.shader = MOB_SHADER
	_body_material.set_shader_parameter(&"ramp_lut", RAMP_LUT)
	_body_material.set_shader_parameter(&"ramp_index", body_ramp_index)
	_body_material.set_shader_parameter(&"seed_offset", _seed_offset)
	body_sprite.material = _body_material

	_head_material = ShaderMaterial.new()
	_head_material.shader = MOB_SHADER
	_head_material.set_shader_parameter(&"ramp_lut", RAMP_LUT)
	_head_material.set_shader_parameter(&"ramp_index", head_ramp_index)
	_head_material.set_shader_parameter(&"seed_offset", _seed_offset)
	head_sprite.material = _head_material

	play_synced_animation(&"idle")


func _setup_clone_visual() -> void:
	clone_sprite.sprite_frames = CLONE_FRAMES
	clone_sprite.animation = &"clone_side"
	clone_sprite.offset = Vector2(0.0, -16.0)
	clone_sprite.visible = false


func _is_night_oscillation_active() -> bool:
	if _ending_three_active or is_converted:
		return false
	if _preview_climate_override == 1:
		return false
	if _preview_climate_override == 2:
		return true
	if _preview_climate_override == 3:
		return false
	if GuideManager.is_offline:
		return false
	return TimeManager.is_night() or GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE


func _sync_corruption_shader() -> void:
	if is_converted or _ending_three_active or _preview_climate_override == 3:
		_set_shader_corruption(0.0)
		return
	if _preview_climate_override == 1:
		_set_shader_corruption(1.0)
		return
	if _preview_climate_override == 2:
		_set_shader_corruption(0.45)
		return
	if GuideManager.is_offline:
		_set_shader_corruption(0.0)
		return
	if TimeManager.is_night() or GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE:
		_set_shader_corruption(0.45)
		return
	_set_shader_corruption(1.0)


func _set_shader_corruption(strength: float) -> void:
	var clamped: float = clampf(strength, 0.0, 1.0)
	if _body_material != null:
		_body_material.set_shader_parameter(&"corruption_strength", clamped)
	if _head_material != null:
		_head_material.set_shader_parameter(&"corruption_strength", clamped)


func _play_conversion_feedback() -> void:
	if clone_sprite == null:
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	clone_sprite.modulate = Color(0.45, 0.98, 1.0, 1.0)
	clone_sprite.scale = Vector2(1.2, 1.2)
	_hit_tween = create_tween()
	_hit_tween.set_parallel(true)
	_hit_tween.tween_property(clone_sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(clone_sprite, "modulate", Color.WHITE, 0.22)


func _on_climate_changed(_phase: TimeManager.Phase) -> void:
	_preview_climate_override = 0
	_sync_corruption_shader()


func _on_guide_mode_changed(_new_mode: GuideManager.GuideMode) -> void:
	_sync_corruption_shader()


func _on_signal_integrity_changed(_integrity: float) -> void:
	_sync_corruption_shader()


func _on_guide_os_terminated() -> void:
	_ending_three_active = true
	_preview_climate_override = 0
	_sync_corruption_shader()


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.PROTOCOL_RUPTURE:
		_ending_three_active = true
		_preview_climate_override = 0
		_sync_corruption_shader()
