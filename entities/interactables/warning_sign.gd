class_name WarningSign
extends InteractableBase

@export var warning_title: String = "ÁREA CONTAMINADA — NÃO ENTRE"
@export var guide_warning_text: String = "ALERTA DO GUIA: Desvio da rota autorizada detectado. Retorne imediatamente."
@export var trigger_on_pass: bool = true

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super._ready()
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)
	_sprite.play(&"idle")


func get_interaction_prompt() -> String:
	return "[E] Ler Placa de Alerta"


func _on_body_entered(body: Node2D) -> void:
	if not trigger_on_pass or body == null or not body.is_in_group(&"player"):
		return
	if GameState.truth_discovered or GuideManager.is_terminated:
		return
	var sign_id: StringName = get_persistent_id()
	if GameState.is_warning_sign_triggered(sign_id):
		return
	GameState.mark_warning_sign_triggered(sign_id)
	GuideManager.push_warning(guide_warning_text, 3.5)
	GameState.notify_warning_sign(sign_id, guide_warning_text, false)
	print("[WarningSign] Passive warning: ", sign_id, " -> ", guide_warning_text)


func _on_interact(_actor: Node2D) -> void:
	var sign_id: StringName = get_persistent_id()
	var full_text: String = "%s | %s" % [warning_title, guide_warning_text]
	GameState.mark_warning_sign_triggered(sign_id)
	GuideManager.push_warning(full_text, 3.5)
	GameState.notify_warning_sign(sign_id, warning_title, true)
	print("[WarningSign] Read [E]: ", sign_id, " -> ", warning_title)
