class_name MobSmall
extends MobBase

enum State {
	IDLE,
	FLEE,
	HIDE,
}

const SMALL_HEAD_FRAMES: Array[SpriteFrames] = [
	preload("res://assets/sprites/mobs/mob_small_head_01_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_head_02_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_head_03_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_head_04_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_head_05_frames.tres"),
]

const SMALL_BODY_FRAMES: Array[SpriteFrames] = [
	preload("res://assets/sprites/mobs/mob_small_body_01_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_body_02_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_body_03_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_body_04_frames.tres"),
	preload("res://assets/sprites/mobs/mob_small_body_05_frames.tres"),
]

@export_group("Small Mob AI")
@export var wander_speed: float = 28.0
@export var flee_speed: float = 88.0
@export var detect_radius: float = 104.0
@export var hide_panic_radius: float = 38.0
@export var safe_radius: float = 152.0
@export var unhide_radius: float = 120.0
@export var hide_min_duration: float = 1.35

var state: State = State.IDLE
var _state_timer: float = 0.0
var _wander_dir: int = 0
var _wander_timer: float = 1.2
var _ai_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _on_mob_ready() -> void:
	_ai_rng.seed = resolved_seed ^ 0x51A11
	_wander_timer = _ai_rng.randf_range(0.8, 2.0)
	_enter_state(State.IDLE)


func _get_head_frames_list() -> Array[SpriteFrames]:
	return SMALL_HEAD_FRAMES


func _get_body_frames_list() -> Array[SpriteFrames]:
	return SMALL_BODY_FRAMES


func _get_ramp_row_offset() -> int:
	# Rows 0..9 in mob_gradient_ramps.png (10 pastel/vibrant gradient ramps)
	return 0


func _get_ray_probe_distance() -> float:
	return 10.0


func _get_ray_height_offset() -> float:
	return -6.0


func _mob_physics_process(delta: float) -> void:
	_state_timer += delta
	var player: Node2D = _find_player()
	var has_player: bool = (player != null)
	var dist_to_player: float = INF
	var can_see_player: bool = false
	var player_dx: float = 0.0

	if has_player:
		var player_center: Vector2 = player.global_position + Vector2(0.0, -12.0)
		dist_to_player = global_position.distance_to(player.global_position)
		player_dx = player.global_position.x - global_position.x
		if dist_to_player <= safe_radius + 24.0:
			can_see_player = _has_line_of_sight(player_center)

	match state:
		State.IDLE:
			_process_idle(delta, has_player, dist_to_player, can_see_player)
		State.FLEE:
			_process_flee(delta, has_player, dist_to_player, player_dx, can_see_player)
		State.HIDE:
			_process_hide(delta, has_player, dist_to_player)


func _enter_state(next_state: State) -> void:
	state = next_state
	_state_timer = 0.0
	match state:
		State.IDLE:
			_set_state(&"idle")
			play_synced_animation(&"idle")
		State.FLEE:
			_set_state(&"flee")
			play_synced_animation(&"flee")
		State.HIDE:
			_set_state(&"hide")
			play_synced_animation(&"hide")


func _process_idle(delta: float, has_player: bool, dist_to_player: float, can_see: bool) -> void:
	if has_player and dist_to_player <= detect_radius and can_see:
		_enter_state(State.FLEE)
		return

	_wander_timer -= delta
	if _wander_timer <= 0.0:
		if _wander_dir == 0:
			_wander_dir = -1 if _ai_rng.randf() < 0.5 else 1
			_wander_timer = _ai_rng.randf_range(0.65, 1.35)
		else:
			_wander_dir = 0
			_wander_timer = _ai_rng.randf_range(1.1, 2.4)

	if _wander_dir != 0:
		if _is_path_safe(_wander_dir):
			set_facing(_wander_dir)
			velocity.x = move_toward(velocity.x, float(_wander_dir) * wander_speed, 420.0 * delta)
		else:
			_wander_dir = -_wander_dir
			velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)

	play_synced_animation(&"idle")


func _process_flee(
	delta: float,
	has_player: bool,
	dist_to_player: float,
	player_dx: float,
	can_see: bool
) -> void:
	if not has_player or (dist_to_player >= safe_radius and _state_timer >= 0.85):
		_enter_state(State.IDLE)
		return

	var away_dir: int = -1 if player_dx >= 0.0 else 1
	if dist_to_player <= hide_panic_radius and not _is_path_safe(away_dir):
		_enter_state(State.HIDE)
		return

	if _is_path_safe(away_dir):
		set_facing(away_dir)
		velocity.x = move_toward(velocity.x, float(away_dir) * flee_speed, 620.0 * delta)
		play_synced_animation(&"flee")
	else:
		# Cornered by wall, ledge, or water -> curl up and hide!
		_enter_state(State.HIDE)
		return

	if not can_see and dist_to_player > detect_radius and _state_timer > 1.2:
		_enter_state(State.IDLE)


func _process_hide(delta: float, has_player: bool, dist_to_player: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 680.0 * delta)
	play_synced_animation(&"hide")
	if _state_timer < hide_min_duration:
		return
	if not has_player or dist_to_player >= unhide_radius:
		_enter_state(State.IDLE)
