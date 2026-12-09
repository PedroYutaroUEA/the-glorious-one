class_name NarrativeRelic
extends CollectibleBase

@export var relic_id: StringName = &""
@export var relic_title: String = "Artefato de Alpha-5"
@export var guide_caption: String = "CLASSIFICAÇÃO GUIA_OS: Resíduo anômalo sem utilidade tática. Descarte com [G]."
@export var truth_caption: String = "Algo neste objeto contradiz o relatório oficial do Guia."
@export var icon_path: String = "res://assets/sprites/collectibles/relic_drawing_icon.png"
@export var art_path: String = "res://assets/sprites/ui/relic_art_drawing.png"
@export var frames_path: String = "res://assets/sprites/collectibles/relic_drawing_frames.tres"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	apply_relic_visuals()


func apply_relic_visuals() -> void:
	if _sprite == null:
		return
	if not frames_path.is_empty() and ResourceLoader.exists(frames_path):
		var loaded_frames: SpriteFrames = load(frames_path) as SpriteFrames
		if loaded_frames != null:
			_sprite.sprite_frames = loaded_frames
	_sprite.play(&"idle")


func get_relic_id() -> StringName:
	return relic_id if relic_id != &"" else get_persistent_id()


func get_interaction_prompt() -> String:
	return "[E] Coletar %s" % relic_title


func _is_already_collected() -> bool:
	var resolved_id: StringName = get_relic_id()
	return GameState.is_relic_collected(resolved_id) or GameState.is_item_dropped_in_world(resolved_id)


func _perform_collect(_actor: Node2D) -> void:
	var resolved_id: StringName = get_relic_id()
	var data: Dictionary = {
		"title": relic_title,
		"guide_caption": guide_caption,
		"truth_caption": truth_caption,
		"icon_path": icon_path,
		"art_path": art_path,
		"frames_path": frames_path,
	}
	# Open visual inspection card automatically on first discovery (not when re-picking up a dropped item).
	GameState.collect_relic(resolved_id, data, not is_dropped_instance)
	print("[NarrativeRelic] Collected: ", resolved_id, " | ", relic_title)
