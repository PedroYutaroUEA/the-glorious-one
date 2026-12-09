class_name AccessModule
extends CollectibleBase

@export var pickup_warning_text: String = "ALERTA: Cartão de acesso do setor restrito detectado. Pressione [G] para descartá-lo imediatamente."

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Coletar Cartão de Acesso"


func _is_already_collected() -> bool:
	return GameState.has_access_module or GameState.has_dropped_access_module()


func _perform_collect(_actor: Node2D) -> void:
	GameState.acquire_access_module(get_persistent_id())
	GuideManager.push_warning(pickup_warning_text, 4.0)
	print("[AccessModule] Acquired: ", get_persistent_id())
