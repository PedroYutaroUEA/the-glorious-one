class_name ComplementaryKey
extends CollectibleBase

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Coletar Chave Quântica Complementar"


func _is_already_collected() -> bool:
	return GameState.has_complementary_key or GameState.has_dropped_complementary_key()


func _perform_collect(_actor: Node2D) -> void:
	GameState.acquire_complementary_key(get_persistent_id())
	print("[ComplementaryKey] Acquired: ", get_persistent_id())
