class_name InteractableBase
extends Area2D

signal interacted(actor: Node2D)
signal focus_changed(is_focused: bool)

@export var persistent_id: StringName = &""
@export var prompt_label: String = "Interagir"
@export var prompt_offset: Vector2 = Vector2(0.0, -24.0)
@export var interaction_enabled: bool = true

var _resolved_id: StringName = &""
var _is_focused: bool = false


func _ready() -> void:
	if z_index < 1:
		z_index = 1
	collision_layer = 16
	monitorable = true
	if interaction_enabled:
		add_to_group(&"interactable")
	_resolved_id = resolve_persistent_id()
	_restore_persistent_state()


func resolve_persistent_id() -> StringName:
	if persistent_id != &"":
		return persistent_id
	var parent_cursor: Node = get_parent()
	while parent_cursor != null:
		if parent_cursor is BaseRoom:
			var room: BaseRoom = parent_cursor as BaseRoom
			return StringName("%s:%s" % [String(room.room_id), name])
		parent_cursor = parent_cursor.get_parent()
	return StringName(name)


func get_persistent_id() -> StringName:
	if _resolved_id == &"":
		_resolved_id = resolve_persistent_id()
	return _resolved_id


func can_interact() -> bool:
	return interaction_enabled


func get_interaction_prompt() -> String:
	return "[E] %s" % prompt_label


func get_prompt_world_position() -> Vector2:
	return global_position + prompt_offset


func is_focused() -> bool:
	return _is_focused


func set_focused(focused: bool) -> void:
	if _is_focused == focused:
		return
	_is_focused = focused
	focus_changed.emit(_is_focused)
	_on_focus_changed(_is_focused)


func interact(actor: Node2D) -> void:
	if not can_interact():
		return
	_on_interact(actor)
	interacted.emit(actor)


func _restore_persistent_state() -> void:
	pass


func _on_focus_changed(_focused: bool) -> void:
	pass


func _on_interact(_actor: Node2D) -> void:
	pass
