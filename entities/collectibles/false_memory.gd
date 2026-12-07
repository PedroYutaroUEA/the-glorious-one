class_name FalseMemory
extends CollectibleBase

@export var memory_id: StringName = &""
@export var memory_text: String = "Fragmento de Memória: 'A anomalia da superfície ameaça a colônia. Normalize todos os habitantes.'"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_memory_id() -> StringName:
	return memory_id if memory_id != &"" else get_persistent_id()


func get_interaction_prompt() -> String:
	return "[E] Coletar Memória Falsa"


func _is_already_collected() -> bool:
	return GameState.is_false_memory_collected(get_memory_id())


func _perform_collect(_actor: Node2D) -> void:
	var resolved_memory_id: StringName = get_memory_id()
	GameState.collect_false_memory(resolved_memory_id)
	GuideManager.push_message(memory_text, GuideManager.MessageType.DIALOG, 4.0)
	print("[FalseMemory] Collected: ", resolved_memory_id, " | Total: ", GameState.collected_memories.size(), " -> ", memory_text)
