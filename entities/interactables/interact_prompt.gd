class_name InteractPrompt
extends Node2D

@export var default_offset: Vector2 = Vector2(0.0, -24.0)

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _target: Node2D = null


func _ready() -> void:
	top_level = true
	visible = false
	_sprite.play(&"idle")


func _process(_delta: float) -> void:
	if _target == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		detach()
		return
	_sync_position()


func attach_to(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		detach()
		return
	_target = target
	visible = true
	_sprite.play(&"idle")
	_sync_position()


func detach() -> void:
	_target = null
	visible = false


func _sync_position() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var target_pos: Vector2 = _target.global_position + default_offset
	if _target.has_method(&"get_prompt_world_position"):
		target_pos = _target.call(&"get_prompt_world_position")
	global_position = target_pos.round()
