class_name RoomPortal
extends InteractableBase

const GROUND_HATCH_FRAMES: SpriteFrames = preload("res://assets/sprites/interactables/ground_hatch_frames.tres")
const BULKHEAD_DOOR_FRAMES: SpriteFrames = preload("res://assets/sprites/interactables/bulkhead_door_frames.tres")

@export var target_room_id: StringName = &""
@export var target_spawn_id: StringName = &"default"
@export var portal_prompt_text: String = "[E] Entrar"
@export var is_ground_hatch: bool = false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	super._ready()
	_sync_portal_style()


func _sync_portal_style() -> void:
	if is_ground_hatch:
		prompt_offset = Vector2(0.0, -28.0)
		if _sprite != null:
			_sprite.sprite_frames = GROUND_HATCH_FRAMES
			_sprite.offset = Vector2(0.0, -8.0)
			_sprite.z_index = -1
			_sprite.play(&"open")
		if _shape != null:
			var rect: RectangleShape2D = RectangleShape2D.new()
			rect.size = Vector2(34.0, 20.0)
			_shape.shape = rect
			_shape.position = Vector2(0.0, -10.0)
	else:
		if _sprite != null:
			_sprite.sprite_frames = BULKHEAD_DOOR_FRAMES
			_sprite.offset = Vector2(0.0, -24.0)
			_sprite.play(&"open")


func can_interact() -> bool:
	return interaction_enabled and target_room_id != &""


func get_interaction_prompt() -> String:
	return portal_prompt_text


func _on_interact(_actor: Node2D) -> void:
	if target_room_id == &"":
		return
	GameState.request_room_portal(target_room_id, target_spawn_id)
