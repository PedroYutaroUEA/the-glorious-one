class_name RestoreDrive
extends CollectibleBase

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Coletar Pendrive de Restauração"


func _is_already_collected() -> bool:
	return GameState.has_restore_drive or GameState.has_dropped_restore_drive()


func _perform_collect(_actor: Node2D) -> void:
	GameState.acquire_restore_drive(get_persistent_id())
	print("[RestoreDrive] Acquired: ", get_persistent_id())
