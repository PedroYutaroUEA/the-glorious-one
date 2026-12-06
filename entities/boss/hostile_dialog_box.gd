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
			if _state_timer <= 0.0 or is_on_wall() or is_on_floor():
				_enter_state(BossState.RECOVER)
		BossState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
			if _state_timer <= 0.0:
				_enter_state(BossState.HOVER_PATROL)

	move_and_slide()
	_clamp_within_arena()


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

	var desired_dx: float = 68.0 if is_core else 52.0
	var side: float = 1.0 if global_position.x >= target_player.global_position.x else -1.0
	var hover_y: float = target_player.global_position.y - (32.0 if is_core else 22.0)
	var target_pos: Vector2 = Vector2(
		target_player.global_position.x + side * desired_dx,
		hover_y + sin(_fx_clock * 3.0) * 6.0
	)
	target_pos.x = clampf(target_pos.x, arena_bounds.position.x + 56.0, arena_bounds.end.x - 56.0)
	target_pos.y = clampf(target_pos.y, arena_bounds.position.y + 52.0, arena_bounds.end.y - 48.0)

	var to_target: Vector2 = target_pos - global_position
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
	var margin_x: float = _box_size.x * 0.5 + 32.0
	var min_x: float = arena_bounds.position.x + margin_x
	var max_x: float = arena_bounds.end.x - margin_x
	var min_y: float = arena_bounds.position.y + _box_size.y * 0.5 + 32.0
	var max_y: float = arena_bounds.end.y - _box_size.y * 0.5 - 32.0
	if min_x < max_x:
		global_position.x = clampf(global_position.x, min_x, max_x)
	if min_y < max_y:
		global_position.y = clampf(global_position.y, min_y, max_y)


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
