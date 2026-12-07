class_name HostileDialogBox
extends CharacterBody2D

signal damaged(box: HostileDialogBox, current_hp: int, max_hp: int)
signal destroyed(box: HostileDialogBox, is_core: bool)

enum BossState {
	SPAWN_IN,
	HOVER_PATROL,
	TELEGRAPH,
	ATTACK,
	RECOVER,
}

const TEX_INTACT: Texture2D = preload("res://assets/sprites/ui/box_boss_intact.png")
const TEX_CRACK_1: Texture2D = preload("res://assets/sprites/ui/box_boss_damaged_1.png")
const TEX_CRACK_2: Texture2D = preload("res://assets/sprites/ui/box_boss_damaged_2.png")
const TEX_CRACK_3: Texture2D = preload("res://assets/sprites/ui/box_boss_damaged_3.png")

const CORE_SIZE: Vector2 = Vector2(96.0, 40.0)
const MINION_SIZE: Vector2 = Vector2(64.0, 28.0)
const PLAYER_CLEARANCE_PX: float = 0.75

@export var is_core: bool = true
@export var max_hp: int = 4
@export var patrol_speed: float = 72.0
@export var charge_speed: float = 185.0
@export var slam_speed: float = 235.0
@export var attack_damage: float = 18.0
@export var hit_invuln_sec: float = 0.20

@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _visual_root: Node2D = $VisualRoot
@onready var _box_nine_patch: NinePatchRect = $VisualRoot/BoxNinePatch
@onready var _title_label: Label = $VisualRoot/BoxNinePatch/TitleLabel
@onready var _hp_track: ColorRect = $VisualRoot/BoxNinePatch/HpTrack
@onready var _hp_fill: ColorRect = $VisualRoot/BoxNinePatch/HpTrack/HpFill
@onready var _damage_hitbox: Area2D = $DamageHitbox
@onready var _damage_shape: CollisionShape2D = $DamageHitbox/CollisionShape2D

var current_hp: int = 4
var current_state: BossState = BossState.SPAWN_IN
var arena_bounds: Rect2 = Rect2(0.0, 0.0, 432.0, 240.0)
var target_player: Node2D = null

var _state_timer: float = 0.45
var _hit_invuln_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _fx_clock: float = 0.0
var _attack_vector: Vector2 = Vector2.LEFT
var _box_size: Vector2 = CORE_SIZE
var _is_destroyed: bool = false
var _crack_stage: int = 0


func _ready() -> void:
	add_to_group(&"hostile_ui")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Layer 6 = Hostile_UI (32); collides with Layer 1 = World_Solid (1)
	collision_layer = 32
	collision_mask = 1

	# DamageHitbox strictly isolated: layer 0, mask 2 (Player), monitorable false
	_damage_hitbox.collision_layer = 0
	_damage_hitbox.collision_mask = 2
	_damage_hitbox.monitorable = false
	_damage_hitbox.body_entered.connect(_on_damage_hitbox_body_entered)

	_configure_variant()
	_enforce_passthrough_controls(_visual_root)
	_set_damage_hitbox_active(false)
	_sync_damage_visuals()


func configure(
	core_box: bool,
	bounds: Rect2,
	player_ref: Node2D,
	hp_override: int = -1
) -> void:
	is_core = core_box
	arena_bounds = bounds
	target_player = player_ref
	if hp_override > 0:
		max_hp = hp_override
	else:
		max_hp = 4 if is_core else 2
	current_hp = max_hp
	if is_node_ready():
		_configure_variant()
		_sync_damage_visuals()


func _configure_variant() -> void:
	current_hp = max_hp
	_box_size = CORE_SIZE if is_core else MINION_SIZE
	var half: Vector2 = _box_size * 0.5

	_box_nine_patch.position = -half
	_box_nine_patch.size = _box_size
	_title_label.position = Vector2(6.0, 4.0)
	_title_label.size = Vector2(_box_size.x - 12.0, _box_size.y - 12.0)
	_hp_track.position = Vector2(8.0, _box_size.y - 6.0)
	_hp_track.size = Vector2(_box_size.x - 16.0, 2.0)
	_hp_fill.size = _hp_track.size

	var body_rect: RectangleShape2D = RectangleShape2D.new()
	body_rect.size = _box_size - Vector2(4.0, 4.0)
	_body_shape.shape = body_rect

	var dmg_rect: RectangleShape2D = RectangleShape2D.new()
	dmg_rect.size = _box_size + Vector2(2.0, 2.0)
	_damage_shape.shape = dmg_rect


func _physics_process(delta: float) -> void:
	if _is_destroyed:
		return

	_fx_clock += delta
	if _hit_invuln_timer > 0.0:
		_hit_invuln_timer = maxf(_hit_invuln_timer - delta, 0.0)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
		_visual_root.modulate = Color(1.4, 1.8, 2.0, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE

	_resolve_overlap_with_player()

	_state_timer -= delta
	match current_state:
		BossState.SPAWN_IN:
			velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
			_visual_root.position = Vector2(float(int(sin(_fx_clock * 40.0) * 1.5)), 0.0)
			if _state_timer <= 0.0:
				_visual_root.position = Vector2.ZERO
				_enter_state(BossState.HOVER_PATROL)
		BossState.HOVER_PATROL:
			_step_hover_patrol(delta)
			if _state_timer <= 0.0:
				_enter_state(BossState.TELEGRAPH)
		BossState.TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
			var shake: float = 1.0 if int(_fx_clock * 32.0) % 2 == 0 else -1.0
			_visual_root.position = Vector2(shake, 0.0)
			_visual_root.modulate = Color(1.0, 0.72, 0.35, 1.0) if int(_fx_clock * 16.0) % 2 == 0 else Color.WHITE
			if _state_timer <= 0.0:
				_visual_root.position = Vector2.ZERO
				_visual_root.modulate = Color.WHITE
				_enter_state(BossState.ATTACK)
		BossState.ATTACK:
			velocity = _attack_vector
			_check_active_damage_overlaps()
		BossState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
			if _state_timer <= 0.0:
				_enter_state(BossState.HOVER_PATROL)

	var move_result: Dictionary = _move_with_player_and_world_guard(delta)
	_clamp_within_arena()
	_resolve_overlap_with_player()

	if current_state == BossState.ATTACK:
		var hit_player: bool = bool(move_result.get("hit_player", false))
		var hit_world: bool = bool(move_result.get("hit_world", false))
		if hit_player:
			_apply_attack_contact_damage_if_overlapping()
			var rebound_dir: Vector2 = -_attack_vector.normalized()
			if target_player != null and is_instance_valid(target_player):
				var pl_center: Vector2 = _get_player_body_rect().get_center()
				var away: Vector2 = (global_position - pl_center).normalized()
				if not away.is_zero_approx():
					rebound_dir = away
			velocity = rebound_dir * 85.0
			_enter_state(BossState.RECOVER)
		elif _state_timer <= 0.0 or hit_world:
			if hit_world and not _attack_vector.is_zero_approx():
				velocity = -_attack_vector.normalized() * 55.0
			_enter_state(BossState.RECOVER)


func receive_correction_pulse(origin: Vector2) -> void:
	if _is_destroyed or _hit_invuln_timer > 0.0:
		return

	_hit_invuln_timer = hit_invuln_sec
	_hit_flash_timer = 0.14
	current_hp = maxi(current_hp - 1, 0)

	var push_dir: Vector2 = (global_position - origin).normalized()
	if push_dir.is_zero_approx():
		push_dir = Vector2(0.0, -1.0)
	velocity = push_dir * (115.0 if is_core else 145.0)
	_sync_damage_visuals()
	damaged.emit(self, current_hp, max_hp)

	if current_hp <= 0:
		shatter()
	elif current_state == BossState.ATTACK:
		_enter_state(BossState.RECOVER)


func shatter() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true
	_set_damage_hitbox_active(false)
	_spawn_shatter_particles()
	destroyed.emit(self, is_core)
	queue_free()


func get_crack_stage() -> int:
	return _crack_stage


func get_active_box_texture() -> Texture2D:
	return _box_nine_patch.texture


func is_attack_hitbox_active() -> bool:
	return not _damage_shape.disabled


func export_state() -> Dictionary:
	return {
		"is_core": is_core,
		"hp": current_hp,
		"max_hp": max_hp,
		"x": global_position.x,
		"y": global_position.y,
		"state": int(current_state),
		"state_timer": maxf(_state_timer, 0.0),
	}


func restore_runtime_state(
	saved_hp: int,
	saved_state_val: int,
	saved_timer: float
) -> void:
	current_hp = clampi(saved_hp, 1, max_hp)
	_sync_damage_visuals()
	# Never restore straight into ATTACK/TELEGRAPH on load to prevent unfair frame-0 hits.
	var next_state: BossState = clampi(saved_state_val, BossState.SPAWN_IN, BossState.RECOVER) as BossState
	if next_state == BossState.ATTACK or next_state == BossState.TELEGRAPH:
		next_state = BossState.HOVER_PATROL
	_enter_state(next_state)
	if saved_timer > 0.01 and next_state == clampi(saved_state_val, BossState.SPAWN_IN, BossState.RECOVER):
		_state_timer = clampf(saved_timer, 0.05, 2.0)


func _enter_state(next_state: BossState) -> void:
	current_state = next_state
	_set_damage_hitbox_active(next_state == BossState.ATTACK)
	_visual_root.position = Vector2.ZERO
	if _hit_flash_timer <= 0.0:
		_visual_root.modulate = Color.WHITE

	match next_state:
		BossState.SPAWN_IN:
			_state_timer = 0.45
		BossState.HOVER_PATROL:
			_state_timer = 1.65 if is_core else 1.45
		BossState.TELEGRAPH:
			_state_timer = 0.65
			_choose_attack_vector()
			_title_label.text = "! INVESTIDA !" if absf(_attack_vector.x) > absf(_attack_vector.y) else "! IMPACTO !"
		BossState.ATTACK:
			_state_timer = 0.45
		BossState.RECOVER:
			_state_timer = 1.05 if is_core else 0.90
			_sync_damage_visuals()


func _step_hover_patrol(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player):
		velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)
		return

	var half: Vector2 = _box_size * 0.5
	var min_safe_x: float = arena_bounds.position.x + half.x + 34.0
	var max_safe_x: float = arena_bounds.end.x - half.x - 34.0
	var min_safe_y: float = arena_bounds.position.y + half.y + 34.0
	var max_safe_y: float = arena_bounds.end.y - half.y - 34.0

	var desired_dx: float = 72.0 if is_core else 56.0
	var side: float = 1.0 if global_position.x >= target_player.global_position.x else -1.0
	var candidate_x: float = target_player.global_position.x + side * desired_dx
	var opposite_x: float = target_player.global_position.x - side * desired_dx
	if (candidate_x < min_safe_x or candidate_x > max_safe_x) and opposite_x >= min_safe_x and opposite_x <= max_safe_x:
		side = -side

	var hover_y: float = target_player.global_position.y - (40.0 if is_core else 32.0)
	var target_pos: Vector2 = Vector2(
		target_player.global_position.x + side * desired_dx,
		hover_y + sin(_fx_clock * 3.0) * 6.0
	)
	if min_safe_x < max_safe_x:
		target_pos.x = clampf(target_pos.x, min_safe_x, max_safe_x)
	if min_safe_y < max_safe_y:
		target_pos.y = clampf(target_pos.y, min_safe_y, max_safe_y)

	# Keep sibling hostile UI boxes separated so they do not stack on a single corner.
	var separation: Vector2 = Vector2.ZERO
	if is_inside_tree():
		for other_node: Node in get_tree().get_nodes_in_group(&"hostile_ui"):
			var other_box: HostileDialogBox = other_node as HostileDialogBox
			if other_box == null or other_box == self:
				continue
			var diff: Vector2 = global_position - other_box.global_position
			var dist: float = diff.length()
			if dist > 0.01 and dist < 64.0:
				separation += diff.normalized() * ((64.0 - dist) * 1.4)
			elif dist <= 0.01:
				separation += Vector2(28.0 if is_core else -28.0, -24.0)

	var to_target: Vector2 = (target_pos + separation) - global_position
	var desired_vel: Vector2 = to_target.normalized() * patrol_speed if to_target.length() > 6.0 else Vector2.ZERO
	velocity = velocity.move_toward(desired_vel, 260.0 * delta)


func _choose_attack_vector() -> void:
	if target_player == null or not is_instance_valid(target_player):
		_attack_vector = Vector2(-charge_speed, 0.0)
		return

	var delta_to_player: Vector2 = (target_player.global_position + Vector2(0.0, -12.0)) - global_position
	if absf(delta_to_player.x) < 42.0 and delta_to_player.y > 16.0:
		_attack_vector = Vector2(0.0, slam_speed)
	else:
		var dir_x: float = 1.0 if delta_to_player.x >= 0.0 else -1.0
		_attack_vector = Vector2(dir_x * charge_speed, 0.0)


func _get_self_half_extents() -> Vector2:
	if _body_shape != null and _body_shape.shape is RectangleShape2D:
		return (_body_shape.shape as RectangleShape2D).size * 0.5
	return (_box_size - Vector2(4.0, 4.0)) * 0.5


func _get_self_body_rect(center_pos: Vector2) -> Rect2:
	var half: Vector2 = _get_self_half_extents()
	return Rect2(center_pos - half, half * 2.0)


func _get_player_body_rect() -> Rect2:
	if target_player == null or not is_instance_valid(target_player):
		return Rect2()
	var col_shape: CollisionShape2D = target_player.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if col_shape != null and col_shape.shape is RectangleShape2D:
		var rect_size: Vector2 = (col_shape.shape as RectangleShape2D).size
		var center: Vector2 = target_player.to_global(col_shape.position)
		return Rect2(center - rect_size * 0.5, rect_size)
	return Rect2(target_player.global_position + Vector2(-7.0, -24.0), Vector2(14.0, 24.0))


func _get_safe_arena_rect() -> Rect2:
	if arena_bounds.size.x <= 0.0 or arena_bounds.size.y <= 0.0:
		return Rect2(-1e6, -1e6, 2e6, 2e6)
	var half: Vector2 = _box_size * 0.5
	var min_x: float = arena_bounds.position.x + half.x + 32.0
	var max_x: float = arena_bounds.end.x - half.x - 32.0
	var min_y: float = arena_bounds.position.y + half.y + 32.0
	var max_y: float = arena_bounds.end.y - half.y - 32.0
	if min_x >= max_x:
		var cx: float = arena_bounds.get_center().x
		min_x = cx
		max_x = cx
	if min_y >= max_y:
		var cy: float = arena_bounds.get_center().y
		min_y = cy
		max_y = cy
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func _resolve_overlap_with_player() -> void:
	if target_player == null or not is_instance_valid(target_player):
		return
	var box_r: Rect2 = _get_self_body_rect(global_position)
	var pl_r: Rect2 = _get_player_body_rect()
	if not box_r.intersects(pl_r):
		return

	# Push THIS dialog box away from Player (never push Player into walls/floors/ceilings).
	var candidates: Array[Vector2] = [
		Vector2((pl_r.position.x - PLAYER_CLEARANCE_PX) - box_r.end.x, 0.0),
		Vector2((pl_r.end.x + PLAYER_CLEARANCE_PX) - box_r.position.x, 0.0),
		Vector2(0.0, (pl_r.position.y - PLAYER_CLEARANCE_PX) - box_r.end.y),
		Vector2(0.0, (pl_r.end.y + PLAYER_CLEARANCE_PX) - box_r.position.y),
	]
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.length_squared() < b.length_squared()
	)

	var safe_rect: Rect2 = _get_safe_arena_rect()
	for offset: Vector2 in candidates:
		var dest: Vector2 = global_position + offset
		if dest.x < safe_rect.position.x - 0.5 or dest.x > safe_rect.end.x + 0.5:
			continue
		if dest.y < safe_rect.position.y - 0.5 or dest.y > safe_rect.end.y + 0.5:
			continue
		if not test_move(global_transform, offset):
			global_position = dest
			return
	for offset: Vector2 in candidates:
		if not test_move(global_transform, offset):
			global_position += offset
			return


func _move_with_player_and_world_guard(delta: float) -> Dictionary:
	var motion: Vector2 = velocity * delta
	var safe_rect: Rect2 = _get_safe_arena_rect()
	var has_player: bool = (target_player != null and is_instance_valid(target_player))
	var pl_r: Rect2 = _get_player_body_rect() if has_player else Rect2()

	var hit_player: bool = false
	var hit_world: bool = false

	# --- Step X ---
	var dx: float = clampf(global_position.x + motion.x, safe_rect.position.x, safe_rect.end.x) - global_position.x
	if has_player and not is_zero_approx(dx):
		var box_r_x: Rect2 = _get_self_body_rect(global_position)
		var y_overlaps: bool = (box_r_x.end.y > pl_r.position.y + 0.25) and (box_r_x.position.y < pl_r.end.y - 0.25)
		if y_overlaps:
			if dx > 0.0 and box_r_x.end.x <= pl_r.position.x + 1.5:
				var max_dx: float = maxf(0.0, (pl_r.position.x - PLAYER_CLEARANCE_PX) - box_r_x.end.x)
				if dx > max_dx:
					dx = max_dx
					hit_player = true
			elif dx < 0.0 and box_r_x.position.x >= pl_r.end.x - 1.5:
				var min_dx: float = minf(0.0, (pl_r.end.x + PLAYER_CLEARANCE_PX) - box_r_x.position.x)
				if dx < min_dx:
					dx = min_dx
					hit_player = true
			elif box_r_x.intersects(pl_r):
				var toward_player_x: float = pl_r.get_center().x - box_r_x.get_center().x
				if dx * toward_player_x > 0.0:
					dx = 0.0
					hit_player = true

	if not is_zero_approx(dx):
		var col_x: KinematicCollision2D = move_and_collide(Vector2(dx, 0.0))
		if col_x != null:
			hit_world = true
			velocity.x = 0.0

	# --- Step Y ---
	var dy: float = clampf(global_position.y + motion.y, safe_rect.position.y, safe_rect.end.y) - global_position.y
	if has_player and not is_zero_approx(dy):
		var box_r_y: Rect2 = _get_self_body_rect(global_position)
		var x_overlaps: bool = (box_r_y.end.x > pl_r.position.x + 0.25) and (box_r_y.position.x < pl_r.end.x - 0.25)
		if x_overlaps:
			if dy > 0.0 and box_r_y.end.y <= pl_r.position.y + 1.5:
				var max_dy: float = maxf(0.0, (pl_r.position.y - PLAYER_CLEARANCE_PX) - box_r_y.end.y)
				if dy > max_dy:
					dy = max_dy
					hit_player = true
			elif dy < 0.0 and box_r_y.position.y >= pl_r.end.y - 1.5:
				var min_dy: float = minf(0.0, (pl_r.end.y + PLAYER_CLEARANCE_PX) - box_r_y.position.y)
				if dy < min_dy:
					dy = min_dy
					hit_player = true
			elif box_r_y.intersects(pl_r):
				var toward_player_y: float = pl_r.get_center().y - box_r_y.get_center().y
				if dy * toward_player_y > 0.0:
					dy = 0.0
					hit_player = true

	if not is_zero_approx(dy):
		var col_y: KinematicCollision2D = move_and_collide(Vector2(0.0, dy))
		if col_y != null:
			hit_world = true
			velocity.y = 0.0

	return {
		"hit_player": hit_player,
		"hit_world": hit_world,
	}


func _apply_attack_contact_damage_if_overlapping() -> void:
	if current_state != BossState.ATTACK or _is_destroyed:
		return
	if target_player == null or not is_instance_valid(target_player):
		return
	var dmg_size: Vector2 = _box_size + Vector2(2.0, 2.0)
	if _damage_shape != null and _damage_shape.shape is RectangleShape2D:
		dmg_size = (_damage_shape.shape as RectangleShape2D).size
	var dmg_rect: Rect2 = Rect2(global_position - dmg_size * 0.5, dmg_size)
	if dmg_rect.intersects(_get_player_body_rect()):
		_on_damage_hitbox_body_entered(target_player)


func _set_damage_hitbox_active(active: bool) -> void:
	_damage_shape.set_deferred(&"disabled", not active)
	_damage_shape.disabled = not active


func _on_damage_hitbox_body_entered(body: Node2D) -> void:
	if current_state != BossState.ATTACK or _is_destroyed:
		return
	if body != null and body.is_in_group(&"player") and body.has_method(&"apply_instant_damage"):
		body.call(&"apply_instant_damage", attack_damage, &"hostile_ui")


func _check_active_damage_overlaps() -> void:
	for body: Node2D in _damage_hitbox.get_overlapping_bodies():
		_on_damage_hitbox_body_entered(body)


func _sync_damage_visuals() -> void:
	var dmg_taken: int = max_hp - current_hp
	if is_core:
		_crack_stage = clampi(dmg_taken, 0, 3)
	else:
		_crack_stage = 0 if dmg_taken <= 0 else 2

	match _crack_stage:
		0:
			_box_nine_patch.texture = TEX_INTACT
		1:
			_box_nine_patch.texture = TEX_CRACK_1
		2:
			_box_nine_patch.texture = TEX_CRACK_2
		_:
			_box_nine_patch.texture = TEX_CRACK_3

	if is_core:
		match _crack_stage:
			0:
				_title_label.text = "GUIA_OS.exe\nOBEDEÇA!"
			1:
				_title_label.text = "ERRO 0x1A\n75% — PARE!"
			2:
				_title_label.text = "FALHA CRÍTICA\n50% — RISCO"
			_:
				_title_label.text = "PANIC 25%\nNÃ0 D3SL1GU3"
	else:
		_title_label.text = "AVISO:\nOBEDEÇA" if _crack_stage == 0 else "SINAL\nQUEBRADO"

	var hp_ratio: float = clampf(float(current_hp) / maxf(float(max_hp), 1.0), 0.0, 1.0)
	_hp_fill.size.x = floorf(_hp_track.size.x * hp_ratio)


func _clamp_within_arena() -> void:
	if arena_bounds.size.x <= 0.0 or arena_bounds.size.y <= 0.0:
		return
	var safe_rect: Rect2 = _get_safe_arena_rect()
	var clamped: Vector2 = Vector2(
		clampf(global_position.x, safe_rect.position.x, safe_rect.end.x),
		clampf(global_position.y, safe_rect.position.y, safe_rect.end.y)
	)
	if clamped.is_equal_approx(global_position):
		return
	if target_player != null and is_instance_valid(target_player):
		if _get_self_body_rect(clamped).intersects(_get_player_body_rect()):
			return
	global_position = clamped


func _spawn_shatter_particles() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.global_position = global_position
	burst.z_index = 12
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 22 if is_core else 12
	burst.lifetime = 0.45
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 180.0
	burst.initial_velocity_min = 45.0
	burst.initial_velocity_max = 120.0
	burst.gravity = Vector2(0.0, 260.0)
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 4.0
	burst.color = Color("#5CF2FF") if is_core else Color("#FF2A4B")
	parent_node.add_child(burst)
	burst.emitting = true
	var cleanup_timer: SceneTreeTimer = parent_node.get_tree().create_timer(0.6)
	cleanup_timer.timeout.connect(burst.queue_free)


func _enforce_passthrough_controls(node: Node) -> void:
	var ctrl: Control = node as Control
	if ctrl != null:
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_enforce_passthrough_controls(child)
