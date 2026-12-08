class_name RSATerminal
extends InteractableBase

enum TerminalState {
	OFF,
	ACTIVE,
	DECRYPTED,
}

signal state_changed(new_state: TerminalState)
signal decrypted(terminal_id: StringName, doi: String)

@export var initial_state: TerminalState = TerminalState.ACTIVE
@export var required_mechanism_ids: Array[StringName] = []
@export var require_all_mechanisms: bool = true
@export var dossier_title: String = "DOSSIÊ ALPHA-5 — PROTOCOLO MEOWL"
@export var dossier_doi: String = "10.48550/arXiv.2026.ALPHA5-MEOWL"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var current_state: TerminalState = TerminalState.ACTIVE


func _ready() -> void:
	super._ready()
	GameState.mechanism_state_changed.connect(_on_mechanism_state_changed)


func _restore_persistent_state() -> void:
	var fallback_name: StringName = _state_to_name(initial_state)
	var saved_name: StringName = GameState.get_terminal_state(get_persistent_id(), fallback_name)
	current_state = _name_to_state(saved_name)
	if current_state == TerminalState.OFF and not required_mechanism_ids.is_empty():
		if GameState.are_mechanisms_satisfied(required_mechanism_ids, require_all_mechanisms):
			current_state = TerminalState.ACTIVE
			GameState.set_terminal_state(get_persistent_id(), &"active")
	_sync_visuals()


func get_interaction_prompt() -> String:
	match current_state:
		TerminalState.OFF:
			return "[E] Terminal RSA (Desligado)"
		TerminalState.ACTIVE:
			if GameState.can_decrypt_rsa_terminal():
				return "[E] Decriptar Terminal RSA"
			if not GameState.has_quantum_key and GameState.get_collected_document_count() <= 0:
				return "[E] Terminal RSA (Requer Chave Quântica + Pendrive DOI)"
			if not GameState.has_quantum_key:
				return "[E] Terminal RSA (Requer Chave Quântica)"
			return "[E] Terminal RSA (Requer Pendrive DOI Principal)"
		TerminalState.DECRYPTED:
			return "[E] Ler Dossiê RSA"
	return super.get_interaction_prompt()


func _on_interact(_actor: Node2D) -> void:
	match current_state:
		TerminalState.OFF:
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"off")
			GuideManager.push_message("Terminal sem energia — restaure o circuito.", GuideManager.MessageType.HINT, 2.5)
			print("[RSATerminal] Offline: ", get_persistent_id())
		TerminalState.ACTIVE:
			if not GameState.can_decrypt_rsa_terminal():
				GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"active")
				var missing_msg: String = (
					"ACESSO NEGADO: Requer Chave Quântica (Ruínas) e Pendrive DOI (Galeria de Drenagem)."
					if not GameState.has_quantum_key and GameState.get_collected_document_count() <= 0
					else (
						"ACESSO NEGADO: Chave Quântica ausente (Ruínas Subterrâneas)."
						if not GameState.has_quantum_key
						else "ACESSO NEGADO: Pendrive DOI Principal ausente (Galeria de Drenagem)."
					)
				)
				GuideManager.push_warning(missing_msg, 3.5)
				print("[RSATerminal] Access denied (requirements unmet): ", get_persistent_id())
				return
			current_state = TerminalState.DECRYPTED
			GameState.set_terminal_state(get_persistent_id(), &"decrypted")
			GameState.mark_truth_discovered()
			_sync_visuals()
			state_changed.emit(current_state)
			decrypted.emit(get_persistent_id(), dossier_doi)
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"decrypted")
			print("[RSATerminal] DECRYPTED: ", dossier_title, " | DOI: ", dossier_doi)
		TerminalState.DECRYPTED:
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"decrypted")
			print("[RSATerminal] Reading decrypted dossier: ", dossier_title, " | DOI: ", dossier_doi)


func _on_mechanism_state_changed(mechanism_id: StringName, _is_active: bool) -> void:
	if current_state != TerminalState.OFF:
		return
	if not required_mechanism_ids.has(mechanism_id):
		return
	if GameState.are_mechanisms_satisfied(required_mechanism_ids, require_all_mechanisms):
		current_state = TerminalState.ACTIVE
		GameState.set_terminal_state(get_persistent_id(), &"active")
		_sync_visuals()
		state_changed.emit(current_state)
		print("[RSATerminal] Powered ON: ", get_persistent_id())


func _sync_visuals() -> void:
	if _sprite == null:
		return
	_sprite.play(_state_to_name(current_state))


func _state_to_name(state: TerminalState) -> StringName:
	match state:
		TerminalState.OFF:
			return &"off"
		TerminalState.ACTIVE:
			return &"active"
		TerminalState.DECRYPTED:
			return &"decrypted"
	return &"active"


func _name_to_state(state_name: StringName) -> TerminalState:
	match state_name:
		&"off":
			return TerminalState.OFF
		&"decrypted":
			return TerminalState.DECRYPTED
		_:
			return TerminalState.ACTIVE
