class_name Player
extends CharacterBody2D

signal pulse_emitted(origin: Vector2, radius: float)
signal water_state_changed(in_water: bool)

const ICON_QUANTUM_KEY: Texture2D = preload("res://assets/sprites/ui/hud_icon_quantum_key.png")
const ICON_COMPLEMENTARY_KEY: Texture2D = preload("res://assets/sprites/ui/hud_icon_complementary_key.png")
const ICON_ACCESS_MODULE: Texture2D = preload("res://assets/sprites/ui/hud_icon_access_module.png")
const ICON_ROOT_CARD: Texture2D = preload("res://assets/sprites/ui/hud_icon_root_card.png")
const ICON_RESTORE_DRIVE: Texture2D = preload("res://assets/sprites/ui/hud_icon_restore_drive.png")
const ICON_PENDRIVE: Texture2D = preload("res://assets/sprites/ui/hud_icon_pendrive.png")
const ICON_RELIC_FALLBACK: Texture2D = preload("res://assets/sprites/ui/hud_icon_relic.png")
const TEX_FALSE_MEMORY_SHEET: Texture2D = preload("res://assets/sprites/collectibles/false_memory.png")

const SFX_STEP: AudioStream = preload("res://assets/audio/sfx/sfx_step.wav")
const SFX_JUMP: AudioStream = preload("res://assets/audio/sfx/sfx_jump.wav")
const SFX_LAND: AudioStream = preload("res://assets/audio/sfx/sfx_land.wav")
const SFX_PULSE_CAST: AudioStream = preload("res://assets/audio/sfx/sfx_pulse_cast.wav")
const SFX_PULSE_LOCKED: AudioStream = preload("res://assets/audio/sfx/sfx_pulse_locked.wav")
const SFX_WATER_SHOCK: AudioStream = preload("res://assets/audio/sfx/sfx_water_shock.wav")
const SFX_INTERACT: AudioStream = preload("res://assets/audio/sfx/sfx_interact.wav")
const SFX_ITEM_DROP: AudioStream = preload("res://assets/audio/sfx/sfx_item_drop.wav")

@export_group("Movement")
@export var walk_speed: float = 95.0
@export var sprint_speed: float = 175.0
@export var ground_acceleration: float = 720.0
@export var ground_friction: float = 880.0
@export var air_control: float = 0.65

@export_group("Jump & Gravity")
@export var rise_gravity: float = 880.0
@export var fall_gravity: float = 1188.0
@export var max_fall_speed: float = 540.0
@export var jump_velocity: float = -310.0
@export var jump_cut_multiplier: float = 0.5
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.1

@export_group("Sprint Stamina")
@export var max_stamina: float = 100.0
@export var stamina_drain_rate: float = 40.0
@export var stamina_regen_rate: float = 25.0
@export var stamina_regen_delay: float = 0.6
@export var min_stamina_to_sprint: float = 15.0

@export_group("Water & Integrity")
@export var max_health: float = 100.0
@export var water_damage_per_sec: float = 22.0
@export var rain_damage_per_sec: float = 10.0
@export var hurt_invuln_duration: float = 0.6
@export var water_speed_multiplier: float = 0.55
@export var water_acceleration_multiplier: float = 0.6
@export var water_jump_multiplier: float = 0.78
@export var max_water_fall_speed: float = 140.0
@export var dry_regen_delay_sec: float = 6.0
@export var health_regen_rate: float = 4.0

@export_group("Correction Pulse")
@export var pulse_radius: float = 48.0
@export var pulse_duration: float = 0.15
@export var pulse_cooldown: float = 0.45

@export_group("Pulse Energy")
@export var max_pulse_energy: float = 100.0
@export var pulse_energy_cost: float = 35.0
@export var pulse_energy_regen_rate: float = 18.0
@export var pulse_energy_cast_delay_sec: float = 0.8
@export var pulse_energy_damage_lock_sec: float = 3.0

@onready var _visual_pivot: Node2D = $VisualPivot
@onready var _sprite: AnimatedSprite2D = $VisualPivot/AnimatedSprite2D
@onready var _sparks_vfx: AnimatedSprite2D = $VisualPivot/ShockSparksVFX
@onready var _roof_check_ray: RayCast2D = $RoofCheckRay
@onready var _pulse_area: Area2D = $CorrectPulseArea
@onready var _pulse_shape: CollisionShape2D = $CorrectPulseArea/CollisionShape2D
@onready var _pulse_vfx: AnimatedSprite2D = $CorrectPulseArea/PulseVFX
@onready var _hazard_detector: Area2D = $HazardDetector
@onready var _interact_detector: Area2D = $InteractDetector
@onready var _interact_prompt: InteractPrompt = $InteractPrompt
@onready var _held_item_pivot: Node2D = $HeldItemPivot
@onready var _held_item_sprite: Sprite2D = $HeldItemPivot/HeldItemSprite

var health: float = 100.0
var stamina: float = 100.0
var pulse_energy: float = 100.0
var facing_direction: int = 1
var is_exposed_to_rain: bool = false

var _is_dead: bool = false
var _abyss_shutdown_anim: bool = false
var _transition_frozen: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _stamina_regen_timer: float = 0.0
var _stamina_exhausted: bool = false

var _pulse_active_timer: float = 0.0
var _pulse_anim_timer: float = 0.0
var _pulse_cooldown_timer: float = 0.0
var _pulse_energy_regen_timer: float = 0.0
var _pulse_damage_lock_timer: float = 0.0
var _last_pulse_lock_state: bool = false
var _pulse_hit_targets: Array[Node] = []
var _is_sprinting_active: bool = false

var _active_hazard_shapes: Dictionary = {}
var _active_hazard_areas: Array[Area2D] = []
var _was_in_water: bool = false
var _dry_timer: float = 0.0
var _damage_flash_clock: float = 0.0
var _hurt_shock_timer: float = 0.0
var _invuln_timer: float = 0.0
var _last_damage_cause: StringName = &"water"

var _focused_interactable: Node2D = null
var _focused_prompt_text: String = ""
var _interact_anim_timer: float = 0.0
var _held_item_bob_clock: float = 0.0
var _memory_icon_atlas: AtlasTexture = null

var _action_sfx: AudioStreamPlayer2D = null
var _step_sfx: AudioStreamPlayer2D = null
var _shock_sfx: AudioStreamPlayer2D = null
var _was_on_floor_audio: bool = true
var _step_timer: float = 0.0
var _step_alt: bool = false
var _shock_sfx_cooldown: float = 0.0
var _pulse_locked_sfx_cooldown: float = 0.0


func _ready() -> void:
	health = max_health
	stamina = max_stamina
	pulse_energy = max_pulse_energy
	_configure_pulse_geometry()

	_pulse_area.monitoring = false
	_pulse_vfx.visible = false
	_pulse_vfx.animation_finished.connect(_on_pulse_vfx_finished)
	_sparks_vfx.visible = false
	_pulse_area.body_entered.connect(_on_pulse_target_entered)
	_pulse_area.area_entered.connect(_on_pulse_target_entered)

	_hazard_detector.body_shape_entered.connect(_on_hazard_body_shape_entered)
	_hazard_detector.body_shape_exited.connect(_on_hazard_body_shape_exited)
	_hazard_detector.area_entered.connect(_on_hazard_area_entered)
	_hazard_detector.area_exited.connect(_on_hazard_area_exited)

	_memory_icon_atlas = AtlasTexture.new()
	_memory_icon_atlas.atlas = TEX_FALSE_MEMORY_SHEET
	_memory_icon_atlas.region = Rect2(0.0, 0.0, 16.0, 16.0)

	if not GameState.selected_item_changed.is_connected(_on_selected_item_changed):
		GameState.selected_item_changed.connect(_on_selected_item_changed)
	if not GameState.inventory_changed.is_connected(_on_inventory_changed):
		GameState.inventory_changed.connect(_on_inventory_changed)
	if not GameState.item_dropped.is_connected(_on_item_dropped_sfx):
		GameState.item_dropped.connect(_on_item_dropped_sfx)

	_setup_audio_players()

	GameState.notify_player_health(health, max_health)
	GameState.notify_player_stamina(stamina, max_stamina)
	GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, false)
	_sync_held_item_visual()


func _physics_process(delta: float) -> void:
	if _abyss_shutdown_anim:
		_clear_interaction_focus()
		if _held_item_sprite != null:
			_held_item_sprite.visible = false
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		velocity.y = minf(velocity.y + 180.0 * delta, 68.0)
		move_and_slide()
		_damage_flash_clock += delta * 24.0
		var flash_toggle: bool = sin(_damage_flash_clock) > 0.0
		_visual_pivot.modulate = Color(0.55, 0.96, 1.0, 1.0) if flash_toggle else Color(1.0, 0.45, 0.45, 1.0)
		if _damage_flash_clock > 7.5:
			_play_anim(&"shutdown")
		else:
			_play_anim(&"hurt_shock")
		return

	if _is_dead or _transition_frozen:
		_clear_interaction_focus()
		if _is_dead and _held_item_sprite != null:
			_held_item_sprite.visible = false
		return

	var prev_x: float = global_position.x
	var was_on_floor: bool = _was_on_floor_audio
	_update_timers(delta)
	_handle_movement(delta)
	_handle_jump()
	move_and_slide()
	var now_on_floor: bool = is_on_floor()
	if not was_on_floor and now_on_floor:
		_play_action_sfx(SFX_LAND, 1.0, -3.0)
		_step_timer = 0.14
	_was_on_floor_audio = now_on_floor
	_update_footstep_audio(delta, global_position.x - prev_x)
	_update_stamina(delta, global_position.x - prev_x)

	_handle_pulse(delta)
	_handle_hazards_and_integrity(delta)
	_handle_interactions()
	_update_held_item_position(delta)
	_update_animation()


func get_current_animation_name() -> StringName:
	return _sprite.animation


func is_in_water() -> bool:
	return not _active_hazard_shapes.is_empty() or not _active_hazard_areas.is_empty()


func is_under_roof() -> bool:
	if _roof_check_ray == null:
		return false
	_roof_check_ray.force_raycast_update()
	return _roof_check_ray.is_colliding()


func is_taking_rain_damage() -> bool:
	return is_exposed_to_rain and not is_under_roof()


func is_taking_hazard_damage() -> bool:
	return is_in_water() or is_taking_rain_damage()


func get_pulse_cooldown_remaining() -> float:
	return maxf(_pulse_cooldown_timer, 0.0)


func can_cast_pulse() -> bool:
	return not _is_dead and not _transition_frozen and _pulse_cooldown_timer <= 0.0 and pulse_energy >= pulse_energy_cost


func try_cast_pulse() -> bool:
	if not can_cast_pulse():
		if not _is_dead and not _transition_frozen and (is_pulse_regen_locked() or pulse_energy < pulse_energy_cost):
			if _pulse_locked_sfx_cooldown <= 0.0:
				_play_action_sfx(SFX_PULSE_LOCKED, 1.0, -2.0)
				_pulse_locked_sfx_cooldown = 0.22
		return false
	_set_pulse_energy(pulse_energy - pulse_energy_cost)
	_pulse_energy_regen_timer = maxf(_pulse_energy_regen_timer, pulse_energy_cast_delay_sec)
	_trigger_correction_pulse()
	return true


func is_pulse_regen_locked() -> bool:
	return _pulse_damage_lock_timer > 0.0


func drop_carried_item() -> Dictionary:
	if _is_dead or _transition_frozen:
		return {}
	if GameState.current_room_id == &"" or GameState.get_selected_carried_item().is_empty():
		return {}
	if GameState.is_drop_forbidden_at(global_position):
		return {}
	var drop_pos: Vector2 = global_position + Vector2(0.0, -12.0)
	return GameState.drop_selected_item(GameState.current_room_id, drop_pos)


func start_abyss_shutdown_visual() -> void:
	_is_dead = true
	_abyss_shutdown_anim = true
	_transition_frozen = false
	_clear_interaction_focus()
	if _held_item_sprite != null:
		_held_item_sprite.visible = false
	_damage_flash_clock = 0.0
	_sparks_vfx.visible = true
	_sparks_vfx.play(&"sparks")
	_play_anim(&"hurt_shock")


func select_next_carried_item() -> Dictionary:
	if _is_dead or _transition_frozen:
		return {}
	var chosen: Dictionary = GameState.cycle_selected_item(1)
	_sync_held_item_visual()
	return chosen


func inspect_selected_item() -> bool:
	if _is_dead or _transition_frozen:
		return false
	return GameState.request_inspect_selected_item()


func is_held_item_visible() -> bool:
	return _held_item_sprite != null and _held_item_sprite.visible and _held_item_sprite.texture != null


func get_held_item_local_pos() -> Vector2:
	return _held_item_pivot.position if _held_item_pivot != null else Vector2.ZERO


func set_transition_frozen(frozen: bool) -> void:
	_transition_frozen = frozen
	if frozen:
		_clear_interaction_focus()


func respawn_at(spawn_global_pos: Vector2) -> void:
	global_position = spawn_global_pos
	velocity = Vector2.ZERO
	_is_dead = false
	_abyss_shutdown_anim = false
	_transition_frozen = false
	health = max_health
	stamina = max_stamina
	pulse_energy = max_pulse_energy
	_stamina_exhausted = false
	_dry_timer = 0.0
	_damage_flash_clock = 0.0
	_hurt_shock_timer = 0.0
	_invuln_timer = 0.0
	_pulse_anim_timer = 0.0
	_pulse_energy_regen_timer = 0.0
	_pulse_damage_lock_timer = 0.0
	_last_pulse_lock_state = false
	_interact_anim_timer = 0.0
	_clear_interaction_focus()
	_is_sprinting_active = false
	_was_on_floor_audio = true
	_step_timer = 0.0
	_shock_sfx_cooldown = 0.0
	_visual_pivot.modulate = Color.WHITE
	_sparks_vfx.visible = false
	_sparks_vfx.stop()
	_sprite.flip_h = (facing_direction < 0)
	_sprite.play(&"idle_side")
	_active_hazard_shapes.clear()
	_active_hazard_areas.clear()
	_sync_water_state()
	GameState.notify_player_health(health, max_health)
	GameState.notify_player_stamina(stamina, max_stamina)
	GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, false)
	_sync_held_item_visual()


func export_save_state() -> Dictionary:
	return {
		"x": global_position.x,
		"y": global_position.y,
		"facing": facing_direction,
		"health": max_health if _is_dead else clampf(health, 1.0, max_health),
		"stamina": clampf(stamina, 0.0, max_stamina),
		"stamina_exhausted": _stamina_exhausted,
		"stamina_regen_timer": maxf(_stamina_regen_timer, 0.0),
		"dry_timer": maxf(_dry_timer, 0.0),
		"hurt_shock_timer": 0.0 if _is_dead else maxf(_hurt_shock_timer, 0.0),
		"invuln_timer": 0.0 if _is_dead else maxf(_invuln_timer, 0.0),
		"pulse_energy": max_pulse_energy if _is_dead else clampf(pulse_energy, 0.0, max_pulse_energy),
		"pulse_energy_regen_timer": 0.0 if _is_dead else maxf(_pulse_energy_regen_timer, 0.0),
		"pulse_damage_lock_timer": 0.0 if _is_dead else maxf(_pulse_damage_lock_timer, 0.0),
	}


func restore_save_state(state: Dictionary, apply_position: bool = true) -> void:
	if apply_position and state.has("x") and state.has("y"):
		var sx: float = float(state["x"])
		var sy: float = float(state["y"])
		if is_finite(sx) and is_finite(sy):
			global_position = Vector2(sx, sy)
	velocity = Vector2.ZERO
	_is_dead = false
	_abyss_shutdown_anim = false
	_transition_frozen = false
	facing_direction = -1 if int(state.get("facing", 1)) < 0 else 1
	_sprite.flip_h = (facing_direction < 0)
	health = clampf(float(state.get("health", max_health)), 1.0, max_health)
	stamina = clampf(float(state.get("stamina", max_stamina)), 0.0, max_stamina)
	pulse_energy = clampf(float(state.get("pulse_energy", max_pulse_energy)), 0.0, max_pulse_energy)
	_stamina_exhausted = bool(state.get("stamina_exhausted", false))
	_stamina_regen_timer = maxf(float(state.get("stamina_regen_timer", 0.0)), 0.0)
	_pulse_energy_regen_timer = maxf(float(state.get("pulse_energy_regen_timer", 0.0)), 0.0)
	_pulse_damage_lock_timer = maxf(float(state.get("pulse_damage_lock_timer", 0.0)), 0.0)
	_last_pulse_lock_state = _pulse_damage_lock_timer > 0.0
	_dry_timer = maxf(float(state.get("dry_timer", 0.0)), 0.0)
	_hurt_shock_timer = maxf(float(state.get("hurt_shock_timer", 0.0)), 0.0)
	_invuln_timer = maxf(float(state.get("invuln_timer", 0.0)), 0.0)
	_damage_flash_clock = 0.0
	_pulse_anim_timer = 0.0
	_interact_anim_timer = 0.0
	_is_sprinting_active = false
	_was_on_floor_audio = true
	_step_timer = 0.0
	_shock_sfx_cooldown = 0.0
	_clear_interaction_focus()
	_visual_pivot.modulate = Color.WHITE
	_sparks_vfx.visible = false
	_sparks_vfx.stop()
	_sprite.play(&"idle_side")
	_active_hazard_shapes.clear()
	_active_hazard_areas.clear()
	_sync_water_state()
	GameState.notify_player_health(health, max_health)
	GameState.notify_player_stamina(stamina, max_stamina)
	GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, _last_pulse_lock_state)
	_sync_held_item_visual()


func apply_instant_damage(amount: float, cause: StringName = &"mob") -> void:
	if _is_dead or amount <= 0.0 or _invuln_timer > 0.0:
		return
	_last_damage_cause = cause
	_dry_timer = 0.0
	_invuln_timer = hurt_invuln_duration
	_hurt_shock_timer = 0.35
	_lock_pulse_energy_from_damage()
	_play_shock_sfx()
	_set_health(health - amount)
	if health <= 0.0:
		_trigger_death(cause)


func _update_timers(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _pulse_cooldown_timer > 0.0:
		_pulse_cooldown_timer = maxf(_pulse_cooldown_timer - delta, 0.0)

	if _pulse_anim_timer > 0.0:
		_pulse_anim_timer = maxf(_pulse_anim_timer - delta, 0.0)

	if _interact_anim_timer > 0.0:
		_interact_anim_timer = maxf(_interact_anim_timer - delta, 0.0)

	if _hurt_shock_timer > 0.0:
		_hurt_shock_timer = maxf(_hurt_shock_timer - delta, 0.0)

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - delta, 0.0)

	if _shock_sfx_cooldown > 0.0:
		_shock_sfx_cooldown = maxf(_shock_sfx_cooldown - delta, 0.0)

	if _pulse_locked_sfx_cooldown > 0.0:
		_pulse_locked_sfx_cooldown = maxf(_pulse_locked_sfx_cooldown - delta, 0.0)


func _handle_movement(delta: float) -> void:
	var input_axis: float = Input.get_axis(&"move_left", &"move_right")
	if input_axis > 0.0:
		facing_direction = 1
		_sprite.flip_h = false
	elif input_axis < 0.0:
		facing_direction = -1
		_sprite.flip_h = true

	var wants_sprint: bool = Input.is_action_pressed(&"sprint") and not is_zero_approx(input_axis)
	var is_sprinting: bool = wants_sprint and not _stamina_exhausted and stamina > 0.0
	_is_sprinting_active = is_sprinting

	var in_water: bool = is_in_water()
	var base_speed: float = sprint_speed if is_sprinting else walk_speed
	if in_water:
		base_speed *= water_speed_multiplier

	var target_vx: float = input_axis * base_speed
	var control_scale: float = 1.0 if is_on_floor() else air_control
	if in_water:
		control_scale *= water_acceleration_multiplier

	if not is_zero_approx(input_axis):
		velocity.x = move_toward(velocity.x, target_vx, ground_acceleration * control_scale * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * control_scale * delta)

	if not is_on_floor():
		var active_gravity: float = rise_gravity if velocity.y < 0.0 else fall_gravity
		if in_water:
			active_gravity *= water_speed_multiplier
		velocity.y += active_gravity * delta
		var terminal_vy: float = max_water_fall_speed if in_water else max_fall_speed
		velocity.y = minf(velocity.y, terminal_vy)


func _update_stamina(delta: float, horizontal_displacement: float) -> void:
	var moved_horizontally: bool = absf(horizontal_displacement) > 0.05
	if _is_sprinting_active and moved_horizontally:
		_set_stamina(stamina - stamina_drain_rate * delta)
		_stamina_regen_timer = stamina_regen_delay
		if stamina <= 0.0:
			_stamina_exhausted = true
	else:
		if not moved_horizontally:
			_is_sprinting_active = false
		if _stamina_regen_timer > 0.0:
			_stamina_regen_timer = maxf(_stamina_regen_timer - delta, 0.0)
		elif stamina < max_stamina:
			_set_stamina(stamina + stamina_regen_rate * delta)
			if _stamina_exhausted and stamina >= min_stamina_to_sprint:
				_stamina_exhausted = false


func _handle_jump() -> void:
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		var jump_scale: float = water_jump_multiplier if is_in_water() else 1.0
		velocity.y = jump_velocity * jump_scale
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_play_action_sfx(SFX_JUMP, 0.88 if is_in_water() else 1.0, -3.5)

	if Input.is_action_just_released(&"jump") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier


func _handle_pulse(delta: float) -> void:
	if _pulse_damage_lock_timer > 0.0:
		_pulse_damage_lock_timer = maxf(_pulse_damage_lock_timer - delta, 0.0)
	if _pulse_energy_regen_timer > 0.0:
		_pulse_energy_regen_timer = maxf(_pulse_energy_regen_timer - delta, 0.0)

	if Input.is_action_just_pressed(&"correct_pulse"):
		try_cast_pulse()
	elif _pulse_damage_lock_timer <= 0.0 and _pulse_energy_regen_timer <= 0.0 and pulse_energy < max_pulse_energy:
		_set_pulse_energy(pulse_energy + pulse_energy_regen_rate * delta)

	var locked_now: bool = _pulse_damage_lock_timer > 0.0
	if locked_now != _last_pulse_lock_state:
		_last_pulse_lock_state = locked_now
		GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, locked_now)

	if _pulse_active_timer > 0.0:
		_scan_pulse_overlaps()
		_pulse_active_timer -= delta
		if _pulse_active_timer <= 0.0:
			_pulse_area.monitoring = false
			_pulse_hit_targets.clear()


func _trigger_correction_pulse() -> void:
	_pulse_cooldown_timer = pulse_cooldown
	_pulse_active_timer = pulse_duration
	_pulse_anim_timer = 0.36
	_pulse_hit_targets.clear()
	_pulse_area.monitoring = true
	_play_pulse_visual()
	_play_action_sfx(SFX_PULSE_CAST, 1.0, -2.0)
	_play_anim(&"pulse_cast")
	pulse_emitted.emit(_pulse_area.global_position, pulse_radius)
	_scan_pulse_overlaps()


func _scan_pulse_overlaps() -> void:
	for body: Node2D in _pulse_area.get_overlapping_bodies():
		_apply_pulse_to_target(body)
	for area: Area2D in _pulse_area.get_overlapping_areas():
		_apply_pulse_to_target(area)


func _on_pulse_target_entered(target: Node2D) -> void:
	if _pulse_active_timer <= 0.0:
		return
	_apply_pulse_to_target(target)


func _apply_pulse_to_target(target: Node) -> void:
	if target == null or target == self or _pulse_hit_targets.has(target):
		return

	var receiver: Node = target
	if not receiver.has_method(&"receive_correction_pulse"):
		var parent_node: Node = receiver.get_parent()
		if parent_node != null and parent_node.has_method(&"receive_correction_pulse"):
			receiver = parent_node
		else:
			return

	if _pulse_hit_targets.has(receiver):
		return
	_pulse_hit_targets.append(target)
	if receiver != target:
		_pulse_hit_targets.append(receiver)
	receiver.call(&"receive_correction_pulse", _pulse_area.global_position)


func _play_pulse_visual() -> void:
	_pulse_vfx.visible = true
	_pulse_vfx.frame = 0
	_pulse_vfx.play(&"pulse")


func _on_pulse_vfx_finished() -> void:
	_pulse_vfx.visible = false


func _configure_pulse_geometry() -> void:
	var circle: CircleShape2D = _pulse_shape.shape as CircleShape2D
	if circle != null:
		circle.radius = pulse_radius


func _handle_hazards_and_integrity(delta: float) -> void:
	var taking_env_damage: bool = is_taking_hazard_damage()
	var is_shocking: bool = taking_env_damage or _hurt_shock_timer > 0.0

	if taking_env_damage:
		_dry_timer = 0.0
		_lock_pulse_energy_from_damage()
		_play_shock_sfx()
		var in_water_now: bool = is_in_water()
		_last_damage_cause = &"water" if in_water_now else &"rain"
		var dmg_rate: float = water_damage_per_sec if in_water_now else rain_damage_per_sec
		_set_health(health - dmg_rate * delta)

		if health <= 0.0:
			_trigger_death(_last_damage_cause)
			return
	elif _hurt_shock_timer <= 0.0 and health < max_health:
		_dry_timer += delta
		if _dry_timer >= dry_regen_delay_sec:
			_set_health(health + health_regen_rate * delta)

	if is_shocking:
		_damage_flash_clock += delta * 18.0
		var flash_toggle: bool = sin(_damage_flash_clock) > 0.0
		_visual_pivot.modulate = Color(0.55, 0.96, 1.0, 1.0) if flash_toggle else Color(1.0, 0.55, 0.45, 1.0)
		if not _sparks_vfx.visible:
			_sparks_vfx.visible = true
			_sparks_vfx.play(&"sparks")
	else:
		_damage_flash_clock = 0.0
		if _visual_pivot.modulate != Color.WHITE:
			_visual_pivot.modulate = Color.WHITE
		if _sparks_vfx.visible:
			_sparks_vfx.visible = false
			_sparks_vfx.stop()


func _handle_interactions() -> void:
	var best_target: Node2D = _find_closest_interactable()
	if best_target != _focused_interactable:
		if _focused_interactable != null and is_instance_valid(_focused_interactable):
			if _focused_interactable.has_method(&"set_focused"):
				_focused_interactable.call(&"set_focused", false)
		_focused_interactable = best_target
		if _focused_interactable != null:
			if _focused_interactable.has_method(&"set_focused"):
				_focused_interactable.call(&"set_focused", true)
			_focused_prompt_text = _read_prompt_text(_focused_interactable)
			if _interact_prompt != null:
				_interact_prompt.attach_to(_focused_interactable)
			GameState.notify_interaction_prompt(true, _focused_prompt_text)
		else:
			_focused_prompt_text = ""
			if _interact_prompt != null:
				_interact_prompt.detach()
			GameState.notify_interaction_prompt(false, "")
	elif _focused_interactable != null:
		var updated_prompt: String = _read_prompt_text(_focused_interactable)
		if updated_prompt != _focused_prompt_text:
			_focused_prompt_text = updated_prompt
			GameState.notify_interaction_prompt(true, _focused_prompt_text)

	if Input.is_action_just_pressed(&"select_item"):
		select_next_carried_item()

	if Input.is_action_just_pressed(&"inspect_item"):
		inspect_selected_item()

	if Input.is_action_just_pressed(&"drop_item"):
		drop_carried_item()

	if _focused_interactable != null and Input.is_action_just_pressed(&"interact"):
		var target_to_use: Node2D = _focused_interactable
		var is_collectible_target: bool = target_to_use is CollectibleBase
		if target_to_use.has_method(&"interact"):
			target_to_use.call(&"interact", self)
			if not is_collectible_target:
				_play_action_sfx(SFX_INTERACT, 1.0, -3.5)
			if is_on_floor() and absf(velocity.x) < 12.0:
				_interact_anim_timer = 0.22
		# Re-evaluate immediately in case target became ineligible (e.g. collected).
		if not is_instance_valid(_focused_interactable) or not _is_interactable_eligible(_focused_interactable):
			_clear_interaction_focus()


func _clear_interaction_focus() -> void:
	if _focused_interactable != null and is_instance_valid(_focused_interactable):
		if _focused_interactable.has_method(&"set_focused"):
			_focused_interactable.call(&"set_focused", false)
	if _focused_interactable != null or not _focused_prompt_text.is_empty():
		_focused_interactable = null
		_focused_prompt_text = ""
		if _interact_prompt != null:
			_interact_prompt.detach()
		GameState.notify_interaction_prompt(false, "")


func _read_prompt_text(target: Node2D) -> String:
	if target != null and target.has_method(&"get_interaction_prompt"):
		return String(target.call(&"get_interaction_prompt"))
	return "[E] Interagir"


func _is_interactable_eligible(node: Node2D) -> bool:
	if node == null or not is_instance_valid(node) or not node.is_in_group(&"interactable"):
		return false
	if node.has_method(&"can_interact"):
		return bool(node.call(&"can_interact"))
	return true


func _find_closest_interactable() -> Node2D:
	var closest: Node2D = null
	var closest_dist_sq: float = INF
	var origin: Vector2 = _interact_detector.global_position

	for area: Area2D in _interact_detector.get_overlapping_areas():
		if not _is_interactable_eligible(area):
			continue
		var dist_sq: float = origin.distance_squared_to(area.global_position)
		if dist_sq < closest_dist_sq or (
			is_equal_approx(dist_sq, closest_dist_sq)
			and closest != null
			and area.get_instance_id() < closest.get_instance_id()
		):
			closest_dist_sq = dist_sq
			closest = area

	for body: Node2D in _interact_detector.get_overlapping_bodies():
		if not _is_interactable_eligible(body):
			continue
		var dist_sq: float = origin.distance_squared_to(body.global_position)
		if dist_sq < closest_dist_sq or (
			is_equal_approx(dist_sq, closest_dist_sq)
			and closest != null
			and body.get_instance_id() < closest.get_instance_id()
		):
			closest_dist_sq = dist_sq
			closest = body

	return closest


func _on_hazard_body_shape_entered(
	body_rid: RID,
	_body: Node2D,
	body_shape_index: int,
	_local_shape_index: int
) -> void:
	var key: String = "%d:%d" % [body_rid.get_id(), body_shape_index]
	_active_hazard_shapes[key] = true
	_sync_water_state()


func _on_hazard_body_shape_exited(
	body_rid: RID,
	_body: Node2D,
	body_shape_index: int,
	_local_shape_index: int
) -> void:
	var key: String = "%d:%d" % [body_rid.get_id(), body_shape_index]
	_active_hazard_shapes.erase(key)
	_sync_water_state()


func _on_hazard_area_entered(area: Area2D) -> void:
	if not area.is_in_group(&"water_hazard"):
		return
	if not _active_hazard_areas.has(area):
		_active_hazard_areas.append(area)
	_sync_water_state()


func _on_hazard_area_exited(area: Area2D) -> void:
	_active_hazard_areas.erase(area)
	_sync_water_state()


func _sync_water_state() -> void:
	var now_in_water: bool = is_in_water()
	if now_in_water != _was_in_water:
		_was_in_water = now_in_water
		water_state_changed.emit(now_in_water)


func _set_health(new_value: float) -> void:
	var clamped: float = clampf(new_value, 0.0, max_health)
	if is_equal_approx(clamped, health):
		return
	health = clamped
	GameState.notify_player_health(health, max_health)


func _set_stamina(new_value: float) -> void:
	var clamped: float = clampf(new_value, 0.0, max_stamina)
	if is_equal_approx(clamped, stamina):
		return
	stamina = clamped
	GameState.notify_player_stamina(stamina, max_stamina)


func _set_pulse_energy(new_value: float) -> void:
	var clamped: float = clampf(new_value, 0.0, max_pulse_energy)
	if is_equal_approx(clamped, pulse_energy):
		return
	pulse_energy = clamped
	GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, _pulse_damage_lock_timer > 0.0)


func _lock_pulse_energy_from_damage() -> void:
	_pulse_damage_lock_timer = maxf(_pulse_damage_lock_timer, pulse_energy_damage_lock_sec)
	_pulse_energy_regen_timer = maxf(_pulse_energy_regen_timer, pulse_energy_damage_lock_sec)
	if not _last_pulse_lock_state:
		_last_pulse_lock_state = true
		GameState.notify_player_pulse_energy(pulse_energy, max_pulse_energy, true)


func _trigger_death(cause: StringName) -> void:
	if _is_dead:
		return
	_is_dead = true
	velocity = Vector2.ZERO
	_visual_pivot.modulate = Color(1.0, 0.65, 0.65, 1.0)
	_play_anim(&"shutdown")
	GameState.report_player_death(cause)


func _update_animation() -> void:
	if _is_dead:
		_play_anim(&"shutdown")
		return
	if _pulse_anim_timer > 0.0:
		_play_anim(&"pulse_cast")
		return
	if _hurt_shock_timer > 0.0 or is_taking_hazard_damage():
		_play_anim(&"hurt_shock")
		return
	if _interact_anim_timer > 0.0 and is_on_floor() and absf(velocity.x) < 12.0:
		_play_anim(&"interact_back")
		return
	if not is_on_floor():
		_play_anim(&"jump" if velocity.y < 0.0 else &"fall")
		return
	var move_input: float = Input.get_axis(&"move_left", &"move_right")
	if absf(velocity.x) > 8.0 or not is_zero_approx(move_input):
		_play_anim(&"run_side" if _is_sprinting_active else &"walk_side")
	else:
		_play_anim(&"idle_side")


func _on_selected_item_changed(_selected_entry: Dictionary, _selected_index: int, _total_items: int) -> void:
	_sync_held_item_visual()


func _on_inventory_changed() -> void:
	_sync_held_item_visual()


func _sync_held_item_visual() -> void:
	if _held_item_sprite == null:
		return
	if _is_dead:
		_held_item_sprite.visible = false
		return
	var selected: Dictionary = GameState.get_selected_carried_item()
	if selected.is_empty():
		_held_item_sprite.visible = false
		_held_item_sprite.texture = null
		return
	var item_type: StringName = StringName(String(selected.get("type", "")))
	var meta: Dictionary = selected.get("meta", {}) as Dictionary
	var tex: Texture2D = null
	match item_type:
		&"quantum_key":
			tex = ICON_QUANTUM_KEY
		&"complementary_key":
			tex = ICON_COMPLEMENTARY_KEY
		&"access_module":
			tex = ICON_ACCESS_MODULE
		&"root_card":
			tex = ICON_ROOT_CARD
		&"restore_drive":
			tex = ICON_RESTORE_DRIVE
		&"data_document":
			tex = ICON_PENDRIVE
		&"false_memory":
			tex = _memory_icon_atlas
		&"narrative_relic":
			var icon_p: String = String(meta.get("icon_path", ""))
			if not icon_p.is_empty() and ResourceLoader.exists(icon_p):
				tex = load(icon_p) as Texture2D
			if tex == null:
				tex = ICON_RELIC_FALLBACK
	_held_item_sprite.texture = tex
	_held_item_sprite.visible = (tex != null)
	_update_held_item_position(0.0)


func _update_held_item_position(delta: float) -> void:
	if _held_item_pivot == null or _held_item_sprite == null or not _held_item_sprite.visible:
		return
	_held_item_bob_clock += delta * 4.2
	var bob_y: float = sin(_held_item_bob_clock) * 1.6
	_held_item_pivot.position = Vector2(float(facing_direction) * 11.0, -34.0 + bob_y)


func _play_anim(anim_name: StringName) -> void:
	if _sprite.animation != anim_name:
		_sprite.play(anim_name)


func _setup_audio_players() -> void:
	_action_sfx = AudioStreamPlayer2D.new()
	_action_sfx.name = "ActionSfxPlayer"
	_action_sfx.bus = &"SFX"
	_action_sfx.max_distance = 640.0
	add_child(_action_sfx)

	_step_sfx = AudioStreamPlayer2D.new()
	_step_sfx.name = "StepSfxPlayer"
	_step_sfx.bus = &"SFX"
	_step_sfx.stream = SFX_STEP
	_step_sfx.volume_db = -7.0
	_step_sfx.max_distance = 480.0
	add_child(_step_sfx)

	_shock_sfx = AudioStreamPlayer2D.new()
	_shock_sfx.name = "ShockSfxPlayer"
	_shock_sfx.bus = &"SFX"
	_shock_sfx.stream = SFX_WATER_SHOCK
	_shock_sfx.volume_db = -3.0
	_shock_sfx.max_distance = 560.0
	add_child(_shock_sfx)


func _play_action_sfx(stream: AudioStream, pitch: float = 1.0, vol_db: float = -2.0) -> void:
	if _action_sfx == null or stream == null:
		return
	_action_sfx.stream = stream
	_action_sfx.pitch_scale = pitch
	_action_sfx.volume_db = vol_db
	_action_sfx.play()


func _play_shock_sfx() -> void:
	if _shock_sfx == null or _shock_sfx_cooldown > 0.0:
		return
	_shock_sfx.pitch_scale = 0.94 if is_in_water() else 1.06
	_shock_sfx.play()
	_shock_sfx_cooldown = 0.45


func _update_footstep_audio(delta: float, horizontal_displacement: float) -> void:
	if _step_sfx == null:
		return
	if not is_on_floor() or absf(horizontal_displacement) < 0.2:
		_step_timer = minf(_step_timer, 0.06)
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_alt = not _step_alt
		var base_pitch: float = 1.12 if _is_sprinting_active else 0.96
		if is_in_water():
			base_pitch *= 0.78
		_step_sfx.pitch_scale = base_pitch + (0.04 if _step_alt else -0.04)
		_step_sfx.play()
		_step_timer = 0.22 if _is_sprinting_active else 0.34


func _on_item_dropped_sfx(_entry: Dictionary) -> void:
	_play_action_sfx(SFX_ITEM_DROP, 1.0, -3.0)
