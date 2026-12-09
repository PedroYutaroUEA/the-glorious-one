class_name WakeCapsule
extends InteractableBase

enum CapsuleState {
	CLOSED,
	OPEN,
}

signal state_changed(new_state: CapsuleState)

@export var initial_state: CapsuleState = CapsuleState.OPEN
@export var inspection_evasion_id: StringName = &"capsule_origin"
@export var inspection_evasion_text: String = "Unidade Meowl #07: logs de origem indisponíveis. Prossiga com a correção da superfície."

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var current_state: CapsuleState = CapsuleState.OPEN


func _restore_persistent_state() -> void:
	var fallback_name: StringName = &"open" if initial_state == CapsuleState.OPEN else &"closed"
	var saved_name: StringName = GameState.get_capsule_state(get_persistent_id(), fallback_name)
	current_state = CapsuleState.OPEN if saved_name == &"open" else CapsuleState.CLOSED
	_sync_visuals()


func get_interaction_prompt() -> String:
	if current_state == CapsuleState.CLOSED:
		return "[E] Abrir Cápsula"
	return "[E] Inspecionar Cápsula"


func _on_interact(_actor: Node2D) -> void:
	if current_state == CapsuleState.CLOSED:
		current_state = CapsuleState.OPEN
		GameState.set_capsule_state(get_persistent_id(), &"open")
		_sync_visuals()
		state_changed.emit(current_state)
		GameState.notify_capsule_interacted(get_persistent_id(), &"open")
		print("[WakeCapsule] Opened: ", get_persistent_id())
		return

	GuideManager.trigger_evasion(inspection_evasion_id, inspection_evasion_text)
	GameState.notify_capsule_interacted(get_persistent_id(), &"open")
	print("[WakeCapsule] Inspected: ", get_persistent_id(), " -> ", inspection_evasion_text)


func _sync_visuals() -> void:
	if _sprite == null:
		return
	var anim_name: StringName = &"open" if current_state == CapsuleState.OPEN else &"closed"
	_sprite.play(anim_name)
