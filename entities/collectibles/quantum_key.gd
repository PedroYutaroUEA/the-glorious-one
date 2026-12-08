class_name QuantumKey
extends CollectibleBase

@export var pickup_warning_text: String = "ANOMALIA: Artefato criptográfico proibido detectado. Descarte imediatamente."

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Coletar Chave Quântica"


func _is_already_collected() -> bool:
	return GameState.has_quantum_key or GameState.has_dropped_quantum_key()


func _perform_collect(_actor: Node2D) -> void:
	GameState.acquire_quantum_key(get_persistent_id())
	GuideManager.push_warning(pickup_warning_text, 3.5)
	print("[QuantumKey] Acquired: ", get_persistent_id())
