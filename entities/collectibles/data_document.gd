class_name DataDocument
extends CollectibleBase

@export var document_id: StringName = &""
@export var document_title: String = "Pendrive de Log #01 — Registro Biológico de Alpha-5"
@export var document_doi: String = "10.48550/arXiv.2026.ALPHA5-DOC01"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_sprite.play(&"idle")


func get_document_id() -> StringName:
	return document_id if document_id != &"" else get_persistent_id()


func get_interaction_prompt() -> String:
	return "[E] Coletar Documento"


func _is_already_collected() -> bool:
	var resolved_doc_id: StringName = get_document_id()
	return GameState.is_document_collected(resolved_doc_id) or GameState.is_item_dropped_in_world(resolved_doc_id)


func _perform_collect(_actor: Node2D) -> void:
	var resolved_doc_id: StringName = get_document_id()
	GameState.collect_document(resolved_doc_id, document_title, document_doi)
	print("[DataDocument] Collected: ", resolved_doc_id, " | ", document_title, " | DOI: ", document_doi)
