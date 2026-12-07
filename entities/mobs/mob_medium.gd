class_name MobMedium
extends MobBase

enum AttackStyle {
	AUTO_BY_SEED,
	MELEE,
	RANGED,
	HYBRID,
}

enum State {
	IDLE,
	RETREAT,
	ATTACK_MELEE,
	ATTACK_RANGED,
}

const MEDIUM_HEAD_FRAMES: Array[SpriteFrames] = [
	preload("res://assets/sprites/mobs/mob_medium_head_01_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_head_02_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_head_03_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_head_04_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_head_05_frames.tres"),
]

const MEDIUM_BODY_FRAMES: Array[SpriteFrames] = [
	preload("res://assets/sprites/mobs/mob_medium_body_01_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_body_02_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_body_03_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_body_04_frames.tres"),
	preload("res://assets/sprites/mobs/mob_medium_body_05_frames.tres"),
]

const SCENE_MOB_PROJECTILE: PackedScene = preload("res://entities/hazards/mob_projectile.tscn")

@export_group("Medium Mob Combat")
@export var attack_style: AttackStyle = AttackStyle.AUTO_BY_SEED
@export var retreat_speed: float = 64.0
@export var approach_speed: float = 52.0
@export var aggro_radius: float = 160.0
@export var melee_range: float = 34.0
@export var ranged_min_range: float = 42.0
@export var ranged_max_range: float = 152.0
@export var melee_damage: float = 18.0
@export var melee_cooldown_sec: float = 1.15
@export var ranged_cooldown_sec: float = 1.65
@export var projectile_speed: float = 155.0

@onready var melee_hitbox: Area2D = $MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D

var resolved_attack_style: AttackStyle = AttackStyle.HYBRID
var state: State = State.IDLE

var _state_timer: float = 0.0
var _retreat_duration: float = 0.75
var _melee_cooldown: float = 0.0
var _ranged_cooldown: float = 0.0
var _melee_hit_landed: bool = false
var _projectile_fired: bool = false
var _ai_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _on_mob_ready() -> void:
	_ai_rng.seed = resolved_seed ^ 0x3ED10
	if attack_style == AttackStyle.AUTO_BY_SEED:
		var styles: Array[AttackStyle] = [AttackStyle.MELEE, AttackStyle.RANGED, AttackStyle.HYBRID]
		resolved_attack_style = styles[_ai_rng.randi_range(0, styles.size() - 1)]
	else:
		resolved_attack_style = attack_style

	# MeleeHitbox follows BeamHitbox safety pattern: layer=0, mask=2 (Player), monitorable=false, disabled outside active frame!
	melee_hitbox.collision_layer = 0
	melee_hitbox.collision_mask = 2
	melee_hitbox.monitorable = false
	melee_hitbox.monitoring = false
	melee_shape.disabled = true
	melee_hitbox.body_entered.connect(_on_melee_body_entered)

	body_sprite.animation_finished.connect(_on_body_animation_finished)
	_sync_melee_hitbox_position()
	_enter_state(State.IDLE)


func _on_converted() -> void:
	_disable_melee_hitbox()


func _get_head_frames_list() -> Array[SpriteFrames]:
	return MEDIUM_HEAD_FRAMES


func _get_body_frames_list() -> Array[SpriteFrames]:
	return MEDIUM_BODY_FRAMES


func _get_ramp_row_offset() -> int:
	# Rows 10..19 in mob_gradient_ramps.png (same 10 hue families, darker / less pastel)
	return 10


func _get_ray_probe_distance() -> float:
	return 14.0


func _get_ray_height_offset() -> float:
	return -14.0


func _mob_physics_process(delta: float) -> void:
	_state_timer += delta
	if _melee_cooldown > 0.0:
		_melee_cooldown = maxf(_melee_cooldown - delta, 0.0)
	if _ranged_cooldown > 0.0:
		_ranged_cooldown = maxf(_ranged_cooldown - delta, 0.0)

	var player: Node2D = _find_player()
	var has_player: bool = (player != null)
	var dist_to_player: float = INF
	var can_see_player: bool = false
	var player_dx: float = 0.0

	if has_player:
		var player_center: Vector2 = player.global_position + Vector2(0.0, -12.0)
		dist_to_player = global_position.distance_to(player.global_position)
		player_dx = player.global_position.x - global_position.x
		if dist_to_player <= aggro_radius + 24.0:
			can_see_player = _has_line_of_sight(player_center)

	match state:
		State.IDLE:
			_process_idle(delta, has_player, dist_to_player, player_dx, can_see_player)
		State.RETREAT:
			_process_retreat(delta, has_player, dist_to_player, player_dx, can_see_player)
		State.ATTACK_MELEE:
			_process_attack_melee(delta)
		State.ATTACK_RANGED:
			_process_attack_ranged(delta, player)


func _enter_state(next_state: State) -> void:
	_disable_melee_hitbox()
	state = next_state
	_state_timer = 0.0

	match state:
		State.IDLE:
			_set_state(&"idle")
			play_synced_animation(&"idle")
		State.RETREAT:
			_retreat_duration = _ai_rng.randf_range(0.55, 0.95)
			_set_state(&"retreat")
			play_synced_animation(&"retreat")
		State.ATTACK_MELEE:
			_melee_hit_landed = false
			_set_state(&"attack_melee")
			_sync_melee_hitbox_position()
			body_sprite.frame = 0
			head_sprite.frame = 0
			play_synced_animation(&"attack_melee")
		State.ATTACK_RANGED:
			_projectile_fired = false
			_set_state(&"attack_ranged")
			body_sprite.frame = 0
			head_sprite.frame = 0
			play_synced_animation(&"attack_ranged")


func _can_melee() -> bool:
	return resolved_attack_style == AttackStyle.MELEE or resolved_attack_style == AttackStyle.HYBRID


func _can_ranged() -> bool:
	return resolved_attack_style == AttackStyle.RANGED or resolved_attack_style == AttackStyle.HYBRID


func _process_idle(
	delta: float,
	has_player: bool,
	dist_to_player: float,
	player_dx: float,
	can_see: bool
) -> void:
	if not has_player or dist_to_player > aggro_radius or not can_see:
		velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
		play_synced_animation(&"idle")
		return

	var toward_dir: int = 1 if player_dx >= 0.0 else -1
	set_facing(toward_dir)

	# 1. Close-range melee defense
	if _can_melee() and dist_to_player <= melee_range and _melee_cooldown <= 0.0:
		_enter_state(State.ATTACK_MELEE)
		return

	# 2. Mid-range projectile defense
	if _can_ranged() and dist_to_player >= ranged_min_range and dist_to_player <= ranged_max_range and _ranged_cooldown <= 0.0:
		_enter_state(State.ATTACK_RANGED)
		return

	# 3. Retreat if player crowds a ranged mob or while melee is cooling down
	var wants_space: bool = (
		(resolved_attack_style == AttackStyle.RANGED and dist_to_player < ranged_min_range + 22.0)
		or (dist_to_player < melee_range + 10.0 and _melee_cooldown > 0.0)
	)
	if wants_space and _is_path_safe(-toward_dir):
		_enter_state(State.RETREAT)
		return

	# 4. Melee-only mob cautiously steps into strike range if ready
	if resolved_attack_style == AttackStyle.MELEE and dist_to_player > melee_range and _melee_cooldown <= 0.0 and _is_path_safe(toward_dir):
		velocity.x = move_toward(velocity.x, float(toward_dir) * approach_speed, 440.0 * delta)
		play_synced_animation(&"retreat")
		return

	velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
	play_synced_animation(&"idle")


func _process_retreat(
	delta: float,
	has_player: bool,
	dist_to_player: float,
	player_dx: float,
	can_see: bool
) -> void:
	if not has_player or dist_to_player > aggro_radius * 1.15:
		_enter_state(State.IDLE)
		return

	var toward_dir: int = 1 if player_dx >= 0.0 else -1
	var away_dir: int = -toward_dir
	set_facing(toward_dir)

	if _state_timer >= _retreat_duration or not _is_path_safe(away_dir):
		if can_see and _can_melee() and dist_to_player <= melee_range and _melee_cooldown <= 0.0:
			_enter_state(State.ATTACK_MELEE)
		elif can_see and _can_ranged() and dist_to_player <= ranged_max_range and _ranged_cooldown <= 0.0:
			_enter_state(State.ATTACK_RANGED)
		else:
			_enter_state(State.IDLE)
		return

	velocity.x = move_toward(velocity.x, float(away_dir) * retreat_speed, 540.0 * delta)
	play_synced_animation(&"retreat")


func _process_attack_melee(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 680.0 * delta)
	var active_slash: bool = (body_sprite.animation == &"attack_melee" and body_sprite.frame == 2)
	if active_slash and not _melee_hit_landed:
		_enable_melee_hitbox()
		for body: Node2D in melee_hitbox.get_overlapping_bodies():
			_try_apply_melee_damage(body)
	else:
		_disable_melee_hitbox()

	if _state_timer > 0.65:
		_finish_melee_attack()


func _process_attack_ranged(delta: float, player: Node2D) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 680.0 * delta)
	if not _projectile_fired and body_sprite.animation == &"attack_ranged" and body_sprite.frame >= 2:
		_projectile_fired = true
		_fire_projectile(player)

	if _state_timer > 0.70:
		_finish_ranged_attack()


func _fire_projectile(player: Node2D) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var proj: MobProjectile = SCENE_MOB_PROJECTILE.instantiate() as MobProjectile
	if proj == null:
		return
	parent_node.add_child(proj)

	var spawn_pos: Vector2 = global_position + Vector2(float(facing_direction) * 12.0, -14.0)
	var aim_dir: Vector2 = Vector2(float(facing_direction), 0.0)
	if player != null:
		var delta_vec: Vector2 = (player.global_position + Vector2(0.0, -12.0)) - spawn_pos
		if not delta_vec.is_zero_approx():
			var raw_dir: Vector2 = delta_vec.normalized()
			# Keep projectiles fair by clamping vertical pitch to +-25 deg
			var max_y: float = sin(deg_to_rad(25.0))
			aim_dir = Vector2(float(facing_direction) * maxf(absf(raw_dir.x), 0.7), clampf(raw_dir.y, -max_y, max_y)).normalized()

	proj.launch(spawn_pos, aim_dir, projectile_speed)


func _on_body_animation_finished() -> void:
	if is_converted:
		return
	if state == State.ATTACK_MELEE:
		_finish_melee_attack()
	elif state == State.ATTACK_RANGED:
		_finish_ranged_attack()


func _finish_melee_attack() -> void:
	_disable_melee_hitbox()
	_melee_cooldown = melee_cooldown_sec
	_enter_state(State.RETREAT)


func _finish_ranged_attack() -> void:
	_ranged_cooldown = ranged_cooldown_sec
	_enter_state(State.RETREAT)


func _sync_melee_hitbox_position() -> void:
	if melee_hitbox != null:
		melee_hitbox.position = Vector2(float(facing_direction) * 16.0, -12.0)


func _enable_melee_hitbox() -> void:
	_sync_melee_hitbox_position()
	if melee_shape.disabled:
		melee_shape.disabled = false
	if not melee_hitbox.monitoring:
		melee_hitbox.monitoring = true


func _disable_melee_hitbox() -> void:
	if melee_hitbox != null and melee_hitbox.monitoring:
		melee_hitbox.monitoring = false
	if melee_shape != null and not melee_shape.disabled:
		melee_shape.disabled = true


func _on_melee_body_entered(body: Node2D) -> void:
	_try_apply_melee_damage(body)


func _try_apply_melee_damage(body: Node2D) -> void:
	if _melee_hit_landed or is_converted or body == null:
		return
	if body.has_method(&"apply_instant_damage"):
		_melee_hit_landed = true
		body.call(&"apply_instant_damage", melee_damage, &"mob_melee")
