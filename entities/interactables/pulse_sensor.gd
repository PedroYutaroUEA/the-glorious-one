class_name PulseSensor
extends InteractableBase

signal activated(mechanism_id: StringName)
signal reset_to_off(mechanism_id: StringName)

@export var mechanism_id: StringName = &""
@export var latched: bool = true
@export var reset_delay_sec: float = 4.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_on: bool = false
var _resolved_mech_id: StringName = &""
var _reset_timer: float = 0.0


func _ready() -> void:
	interaction_enabled = false
	super._ready()
	if is_in_group(&"interactable"):
		remove_from_group(&"interactable")


func _physics_process(delta: float) -> void:
	if is_on and not latched and _reset_timer > 0.0:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			is_on = false
			_sync_visuals()
			GameState.set_mechanism_state(get_mechanism_id(), false, true)
			reset_to_off.emit(get_mechanism_id())


func _restore_persistent_state() -> void:
	_resolved_mech_id = mechanism_id if mechanism_id != &"" else get_persistent_id()
	is_on = GameState.is_mechanism_active(_resolved_mech_id)
	_sync_visuals()


func get_mechanism_id() -> StringName:
	if _resolved_mech_id == &"":
		_resolved_mech_id = mechanism_id if mechanism_id != &"" else get_persistent_id()
	return _resolved_mech_id


func can_interact() -> bool:
	return false


func receive_correction_pulse(_origin: Vector2) -> void:
	if is_on and latched:
		return
	var was_off: bool = not is_on
	is_on = true
	if not latched:
		_reset_timer = reset_delay_sec
	_sync_visuals()
	if was_off:
		GameState.set_mechanism_state(get_mechanism_id(), true, true)
		activated.emit(get_mechanism_id())
		print("[PulseSensor] Activated by pulse_cast: ", get_mechanism_id())


func _sync_visuals() -> void:
	if _sprite == null:
		return
	_sprite.play(&"on" if is_on else &"off")
