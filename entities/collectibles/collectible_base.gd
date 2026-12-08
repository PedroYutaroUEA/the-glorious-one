class_name CollectibleBase
extends InteractableBase

signal collected(collectible_id: StringName)

var is_dropped_instance: bool = false
var _is_collected: bool = false


func _ready() -> void:
	collision_mask = 0
	super._ready()


func _restore_persistent_state() -> void:
	if is_dropped_instance:
		return
	if _is_already_collected():
		_is_collected = true
		interaction_enabled = false
		visible = false
		set_deferred(&"monitorable", false)
		set_deferred(&"monitoring", false)
		queue_free()


func can_interact() -> bool:
	return interaction_enabled and not _is_collected


func _on_interact(actor: Node2D) -> void:
	if _is_collected:
		return
	_is_collected = true
	interaction_enabled = false
	visible = false
	set_deferred(&"monitorable", false)
	set_deferred(&"monitoring", false)
	_perform_collect(actor)
	collected.emit(get_persistent_id())
	queue_free()


func _is_already_collected() -> bool:
	return false


func _perform_collect(_actor: Node2D) -> void:
	pass
