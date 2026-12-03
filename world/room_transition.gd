class_name RoomTransition
extends Area2D

signal triggered(transition: RoomTransition, player_body: Node2D)

@export var target_room_id: StringName = &""
@export var target_spawn_id: StringName = &""
@export var exit_direction: Vector2 = Vector2.RIGHT
@export var entry_inset_px: float = 24.0
@export var enabled: bool = false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	_sync_monitoring()


func set_enabled(value: bool) -> void:
	enabled = value
	_sync_monitoring()


func _sync_monitoring() -> void:
	set_deferred(&"monitoring", enabled and target_room_id != &"")


func _on_body_entered(body: Node2D) -> void:
	if not enabled or target_room_id == &"":
		return
	if not body.is_in_group(&"player"):
		return
	triggered.emit(self, body)
