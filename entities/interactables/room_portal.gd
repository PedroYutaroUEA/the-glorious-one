class_name RoomPortal
extends InteractableBase

const GROUND_HATCH_FRAMES: SpriteFrames = preload("res://assets/sprites/interactables/ground_hatch_frames.tres")
const BULKHEAD_DOOR_FRAMES: SpriteFrames = preload("res://assets/sprites/interactables/bulkhead_door_frames.tres")

@export var target_room_id: StringName = &""
@export var target_spawn_id: StringName = &"default"
@export var portal_prompt_text: String = "[E] Entrar"
@export var is_ground_hatch: bool = false
@export var requires_upper_bunker_access: bool = false
@export var allow_stub_interaction: bool = false
@export var locked_prompt_text: String = "[E] Escotilha de Contingência Selada"
@export var locked_message_text: String = "Escotilha selada por protocolo de contenção."
@export var stub_message_text: String = "Escotilha de contingência destravada — rota para o Bunker Superior pronta para o setor seguinte."

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	super._ready()
	if not GameState.contingency_access_changed.is_connected(_on_contingency_access_changed):
		GameState.contingency_access_changed.connect(_on_contingency_access_changed)
	_sync_portal_style()


func _sync_portal_style() -> void:
	var is_locked: bool = _is_contingency_locked()
	if is_ground_hatch:
		prompt_offset = Vector2(0.0, -28.0)
		if _sprite != null:
			_sprite.sprite_frames = GROUND_HATCH_FRAMES
			_sprite.offset = Vector2(0.0, -8.0)
			_sprite.z_index = 0
			if is_locked:
				_sprite.stop()
				_sprite.animation = &"open"
				_sprite.frame = 0
				_sprite.modulate = Color(0.62, 0.65, 0.72, 1.0)
			else:
				_sprite.modulate = Color.WHITE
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
			if is_locked:
				_sprite.play(&"locked")
				_sprite.modulate = Color(0.75, 0.78, 0.85, 1.0)
			else:
				_sprite.modulate = Color.WHITE
				_sprite.play(&"open")


func can_interact() -> bool:
	return interaction_enabled and (target_room_id != &"" or requires_upper_bunker_access or allow_stub_interaction)


func get_interaction_prompt() -> String:
	if _is_contingency_locked():
		return locked_prompt_text
	return portal_prompt_text


func _is_contingency_locked() -> bool:
	return requires_upper_bunker_access and not GameState.upper_bunker_access_unlocked


func _on_contingency_access_changed(_access_id: StringName, _unlocked: bool) -> void:
	_sync_portal_style()


func _on_interact(_actor: Node2D) -> void:
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		GameState.notify_interaction_prompt(true, "ACESSO BLOQUEADO — CONTENÇÃO DO GUIA_OS ATIVA.")
		return
	if _is_contingency_locked():
		GuideManager.push_message(locked_message_text, GuideManager.MessageType.HINT, 3.0)
		GameState.notify_interaction_prompt(true, locked_message_text)
		return
	if target_room_id == &"":
		GuideManager.push_message(stub_message_text, GuideManager.MessageType.HINT, 3.5)
		GameState.notify_interaction_prompt(true, stub_message_text)
		return
	GameState.request_room_portal(target_room_id, target_spawn_id)
