class_name SwitchLever
extends InteractableBase

signal toggled(is_on: bool)

@export var mechanism_id: StringName = &""
@export var one_shot: bool = false
@export var initial_on: bool = false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_on: bool = false
var _resolved_mech_id: StringName = &""


func _restore_persistent_state() -> void:
	_resolved_mech_id = mechanism_id if mechanism_id != &"" else get_persistent_id()
	if GameState.mechanism_states.has(_resolved_mech_id):
		is_on = GameState.is_mechanism_active(_resolved_mech_id)
	else:
		is_on = initial_on
		if initial_on:
			GameState.set_mechanism_state(_resolved_mech_id, true, false)
	_sync_visuals()


func get_mechanism_id() -> StringName:
	if _resolved_mech_id == &"":
		_resolved_mech_id = mechanism_id if mechanism_id != &"" else get_persistent_id()
	return _resolved_mech_id


func can_interact() -> bool:
	return interaction_enabled and not (one_shot and is_on)


func get_interaction_prompt() -> String:
	if is_on:
		return "[E] Desativar Alavanca"
	return "[E] Acionar Alavanca"


func _on_interact(_actor: Node2D) -> void:
	is_on = true if one_shot else (not is_on)
	_sync_visuals()
	GameState.set_mechanism_state(get_mechanism_id(), is_on, true)
	toggled.emit(is_on)
	print("[SwitchLever] ", get_mechanism_id(), " -> ", "ON" if is_on else "OFF")


func _sync_visuals() -> void:
	if _sprite == null:
		return
	_sprite.play(&"on" if is_on else &"off")
