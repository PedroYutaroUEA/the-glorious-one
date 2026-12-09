class_name BulkheadDoor
extends InteractableBase

enum DoorState {
	LOCKED,
	OPENING,
	OPEN,
	CLOSING,
}

signal state_changed(new_state: DoorState)

const SFX_DOOR_OPEN: AudioStream = preload("res://assets/audio/sfx/sfx_door_open.wav")

@export var required_mechanism_ids: Array[StringName] = []
@export var require_all_mechanisms: bool = true
@export var requires_quantum_key: bool = false
@export var requires_access_module: bool = false
@export var requires_root_card: bool = false
@export var requires_abyss_access: bool = false
@export var requires_upper_bunker_access: bool = false
@export var auto_open_on_unlock: bool = true
@export var locked_hint_text: String = "Comporta trancada — ative o mecanismo de destravamento."

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _solid_shape: CollisionShape2D = $SolidBlocker/CollisionShape2D

var current_state: DoorState = DoorState.LOCKED
var _door_sfx: AudioStreamPlayer2D = null


func _ready() -> void:
	_setup_audio_player()
	super._ready()
	_sprite.animation_finished.connect(_on_sprite_animation_finished)
	GameState.mechanism_state_changed.connect(_on_mechanism_state_changed)
	GameState.quantum_key_acquired.connect(_on_quantum_key_acquired)
	GameState.access_module_acquired.connect(_on_access_module_acquired)
	GameState.root_card_acquired.connect(_on_root_card_acquired)
	GameState.contingency_access_changed.connect(_on_contingency_access_changed)


func _restore_persistent_state() -> void:
	var should_be_open: bool = false
	if auto_open_on_unlock and _has_any_lock_condition():
		should_be_open = _are_requirements_met()
	else:
		should_be_open = GameState.is_door_opened(get_persistent_id())

	if should_be_open:
		current_state = DoorState.OPEN
		GameState.mark_door_opened(get_persistent_id())
		_apply_open_immediate()
	else:
		current_state = DoorState.LOCKED
		GameState.unmark_door_opened(get_persistent_id())
		_apply_locked_immediate()


func can_interact() -> bool:
	return interaction_enabled and current_state == DoorState.LOCKED


func get_interaction_prompt() -> String:
	if _are_requirements_met():
		return "[E] Abrir Comporta"
	if requires_abyss_access and not GameState.abyss_access_unlocked:
		return "[E] Acesso de Contingência Selado"
	if requires_upper_bunker_access and not GameState.upper_bunker_access_unlocked:
		return "[E] Acesso Superior Selado"
	if requires_root_card and not GameState.has_root_card:
		return "[E] Comporta (Requer Cartão de Acesso Root)"
	if requires_access_module and not GameState.has_access_module:
		return "[E] Comporta (Requer Cartão de Acesso)"
	if requires_quantum_key and not GameState.has_quantum_key:
		return "[E] Comporta (Requer Chave Quântica)"
	return "[E] Comporta Trancada"


func open_door() -> void:
	if current_state != DoorState.LOCKED:
		return
	current_state = DoorState.OPENING
	GameState.mark_door_opened(get_persistent_id())
	_sprite.play(&"opening")
	_play_door_sfx(1.0)
	state_changed.emit(current_state)
	GameState.notify_door_state(get_persistent_id(), &"opening")
	print("[BulkheadDoor] Opening: ", get_persistent_id())


func close_door() -> void:
	if current_state == DoorState.LOCKED or current_state == DoorState.CLOSING:
		return
	current_state = DoorState.CLOSING
	GameState.unmark_door_opened(get_persistent_id())
	if _solid_shape != null:
		_solid_shape.set_deferred(&"disabled", false)
	_sprite.play(&"closing")
	_play_door_sfx(0.82)
	state_changed.emit(current_state)
	GameState.notify_door_state(get_persistent_id(), &"closing")
	print("[BulkheadDoor] Closing: ", get_persistent_id())


func _on_interact(_actor: Node2D) -> void:
	if _are_requirements_met():
		open_door()
		return
	GuideManager.push_message(locked_hint_text, GuideManager.MessageType.HINT, 2.5)
	GameState.notify_interaction_prompt(true, locked_hint_text)
	print("[BulkheadDoor] Locked: ", get_persistent_id(), " -> ", locked_hint_text)


func _on_mechanism_state_changed(mechanism_id: StringName, _is_active: bool) -> void:
	if not required_mechanism_ids.has(mechanism_id):
		return
	if _are_requirements_met():
		if auto_open_on_unlock and current_state == DoorState.LOCKED:
			open_door()
	elif current_state != DoorState.LOCKED:
		close_door()


func _on_quantum_key_acquired() -> void:
	if current_state != DoorState.LOCKED or not requires_quantum_key:
		return
	if auto_open_on_unlock and _are_requirements_met():
		open_door()


func _on_access_module_acquired() -> void:
	if current_state != DoorState.LOCKED or not requires_access_module:
		return
	if auto_open_on_unlock and _are_requirements_met():
		open_door()


func _on_root_card_acquired() -> void:
	if current_state != DoorState.LOCKED or not requires_root_card:
		return
	if auto_open_on_unlock and _are_requirements_met():
		open_door()


func _on_contingency_access_changed(_access_id: StringName, _unlocked: bool) -> void:
	if current_state != DoorState.LOCKED:
		return
	if not (requires_abyss_access or requires_upper_bunker_access):
		return
	if auto_open_on_unlock and _are_requirements_met():
		open_door()


func _on_sprite_animation_finished() -> void:
	if current_state == DoorState.OPENING and _sprite.animation == &"opening":
		current_state = DoorState.OPEN
		_apply_open_immediate()
		state_changed.emit(current_state)
		GameState.notify_door_state(get_persistent_id(), &"open")
		print("[BulkheadDoor] Open: ", get_persistent_id())
	elif current_state == DoorState.CLOSING and _sprite.animation == &"closing":
		current_state = DoorState.LOCKED
		_apply_locked_immediate()
		state_changed.emit(current_state)
		GameState.notify_door_state(get_persistent_id(), &"locked")
		print("[BulkheadDoor] Locked: ", get_persistent_id())


func _has_any_lock_condition() -> bool:
	return (
		not required_mechanism_ids.is_empty()
		or requires_quantum_key
		or requires_access_module
		or requires_root_card
		or requires_abyss_access
		or requires_upper_bunker_access
	)


func _are_requirements_met() -> bool:
	if requires_abyss_access and not GameState.abyss_access_unlocked:
		return false
	if requires_upper_bunker_access and not GameState.upper_bunker_access_unlocked:
		return false
	if requires_quantum_key and not GameState.has_quantum_key:
		return false
	if requires_access_module and not GameState.has_access_module:
		return false
	if requires_root_card and not GameState.has_root_card:
		return false
	return GameState.are_mechanisms_satisfied(required_mechanism_ids, require_all_mechanisms)


func _apply_locked_immediate() -> void:
	if _sprite != null:
		_sprite.play(&"locked")
	if _solid_shape != null:
		_solid_shape.set_deferred(&"disabled", false)


func _apply_open_immediate() -> void:
	if _sprite != null:
		_sprite.play(&"open")
	if _solid_shape != null:
		_solid_shape.set_deferred(&"disabled", true)


func _setup_audio_player() -> void:
	_door_sfx = AudioStreamPlayer2D.new()
	_door_sfx.name = "DoorSfxPlayer"
	_door_sfx.bus = &"SFX"
	_door_sfx.stream = SFX_DOOR_OPEN
	_door_sfx.volume_db = -3.0
	_door_sfx.max_distance = 520.0
	add_child(_door_sfx)


func _play_door_sfx(pitch: float) -> void:
	if _door_sfx == null:
		return
	_door_sfx.pitch_scale = pitch
	_door_sfx.play()
