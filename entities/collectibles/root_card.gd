class_name RootCard
extends CollectibleBase

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Coletar Cartão de Acesso Root"


func _is_already_collected() -> bool:
	return GameState.has_root_card or GameState.has_dropped_root_card()


func _perform_collect(_actor: Node2D) -> void:
	GameState.acquire_root_card(get_persistent_id())
	print("[RootCard] Acquired: ", get_persistent_id())
