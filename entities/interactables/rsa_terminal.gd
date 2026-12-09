class_name RSATerminal
extends InteractableBase

enum TerminalState {
	OFF,
	ACTIVE,
	DECRYPTED,
}

enum TerminalMode {
	RSA_DECRYPT,
	TRUTH_SANCTUARY,
	CONSOLIDATION_AUDIT,
	NEXUS_RESTORE,
}

signal state_changed(new_state: TerminalState)
signal decrypted(terminal_id: StringName, doi: String)

@export var terminal_mode: TerminalMode = TerminalMode.RSA_DECRYPT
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
	GameState.nexus_restoration_changed.connect(_on_nexus_restoration_changed)


func _restore_persistent_state() -> void:
	var fallback_name: StringName = _state_to_name(initial_state)
	var saved_name: StringName = GameState.get_terminal_state(get_persistent_id(), fallback_name)
	current_state = _name_to_state(saved_name)
	if terminal_mode == TerminalMode.CONSOLIDATION_AUDIT and GameState.consolidation_completed:
		current_state = TerminalState.DECRYPTED
		GameState.set_terminal_state(get_persistent_id(), &"consolidated")
	elif terminal_mode == TerminalMode.NEXUS_RESTORE:
		if GameState.nexus_restoration_percent >= 100:
			current_state = TerminalState.DECRYPTED
			GameState.set_terminal_state(get_persistent_id(), &"completed_100")
		elif current_state != TerminalState.OFF:
			current_state = TerminalState.ACTIVE
	if current_state == TerminalState.OFF and not required_mechanism_ids.is_empty():
		if GameState.are_mechanisms_satisfied(required_mechanism_ids, require_all_mechanisms):
			current_state = TerminalState.ACTIVE
			GameState.set_terminal_state(get_persistent_id(), &"active")
	_sync_visuals()


func get_interaction_prompt() -> String:
	if terminal_mode == TerminalMode.TRUTH_SANCTUARY:
		match current_state:
			TerminalState.OFF:
				return "[E] Terminal de Arquivo (Desligado)"
			TerminalState.DECRYPTED:
				if GameState.has_quantum_key and not GameState.get_undecrypted_collected_document_ids().is_empty():
					return "[E] Ler Arquivo & Decriptar Mídia"
				return "[E] Ler Registro de Arquivo"
			_:
				var sanct_eval: Dictionary = GameState.evaluate_sanctuary_requirements()
				if bool(sanct_eval.get("all_met", false)) or GameState.truth_discovered:
					if GameState.has_quantum_key and not GameState.get_undecrypted_collected_document_ids().is_empty():
						return "[E] Autenticar & Ler Arquivo"
					return "[E] Autenticar & Ler Registro"
				return "[E] Terminal de Arquivo (Credenciais Pendentes)"

	if terminal_mode == TerminalMode.CONSOLIDATION_AUDIT:
		if current_state == TerminalState.OFF:
			return "[E] Terminal de Consolidação (Desligado)"
		if GameState.consolidation_completed or current_state == TerminalState.DECRYPTED:
			return "[E] Consultar Registro de Consolidação"
		var eval: Dictionary = GameState.evaluate_consolidation_requirements()
		if bool(eval.get("all_met", false)):
			return "[E] Depositar Dossiê de Auditoria"
		return "[E] Terminal de Consolidação (Dossiê Incompleto)"

	if terminal_mode == TerminalMode.NEXUS_RESTORE:
		if current_state == TerminalState.OFF:
			return "[E] Terminal do Nexus (Desligado)"
		if GameState.nexus_restoration_percent >= 100:
			return "[E] Consultar Núcleo do Nexus (Restaurado)"
		if not GameState.has_restore_drive:
			return "[E] Terminal do Nexus (Requer Módulo PURGE.IMG)"
		if GameState.nexus_restoration_percent >= 50 and GuideManager.is_terminated:
			return "[E] Retomar Restauração do Nexus (50%)"
		return "[E] Acoplar Módulo de Restauração no Nexus"

	match current_state:
		TerminalState.OFF:
			return "[E] Estação RSA (Desligada)"
		TerminalState.ACTIVE:
			if GameState.can_decrypt_rsa_terminal():
				return "[E] Decriptar Mídia RSA"
			if not GameState.has_quantum_key and GameState.get_collected_document_count() <= 0:
				return "[E] Estação RSA (Requer Chave Quântica + Mídia DOI)"
			if not GameState.has_quantum_key:
				return "[E] Estação RSA (Requer Chave Quântica)"
			return "[E] Estação RSA (Requer Mídia DOI)"
		TerminalState.DECRYPTED:
			if GameState.has_quantum_key and not GameState.get_undecrypted_collected_document_ids().is_empty():
				return "[E] Decriptar Nova Mídia DOI"
			return "[E] Ler Estação RSA"
	return super.get_interaction_prompt()


func _on_interact(_actor: Node2D) -> void:
	if terminal_mode == TerminalMode.TRUTH_SANCTUARY:
		_interact_truth_sanctuary()
		return
	if terminal_mode == TerminalMode.CONSOLIDATION_AUDIT:
		_interact_consolidation_audit()
		return
	if terminal_mode == TerminalMode.NEXUS_RESTORE:
		_interact_nexus_restore()
		return

	match current_state:
		TerminalState.OFF:
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"off")
			GuideManager.push_message("Estação sem energia — restaure o circuito.", GuideManager.MessageType.HINT, 2.5)
		TerminalState.ACTIVE:
			if not GameState.can_decrypt_rsa_terminal():
				GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"active")
				return
			current_state = TerminalState.DECRYPTED
			GameState.set_terminal_state(get_persistent_id(), &"decrypted")
			GameState.decrypt_collected_documents()
			_sync_visuals()
			state_changed.emit(current_state)
			decrypted.emit(get_persistent_id(), dossier_doi)
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"decrypted")
		TerminalState.DECRYPTED:
			if GameState.can_decrypt_rsa_terminal() and not GameState.get_undecrypted_collected_document_ids().is_empty():
				GameState.decrypt_collected_documents()
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"decrypted")


func _interact_truth_sanctuary() -> void:
	if current_state == TerminalState.OFF:
		GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"off")
		return
	if current_state != TerminalState.DECRYPTED and not GameState.truth_discovered:
		var sanct_eval: Dictionary = GameState.evaluate_sanctuary_requirements()
		if not bool(sanct_eval.get("all_met", false)):
			GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"sanctuary_locked")
			return
	var newly_decrypted: bool = (current_state != TerminalState.DECRYPTED)
	current_state = TerminalState.DECRYPTED
	GameState.set_terminal_state(get_persistent_id(), &"decrypted")
	if GameState.can_decrypt_rsa_terminal():
		GameState.decrypt_collected_documents()
	GameState.mark_truth_discovered()
	_sync_visuals()
	if newly_decrypted:
		state_changed.emit(current_state)
		decrypted.emit(get_persistent_id(), dossier_doi)
	GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"sanctuary_truth")


func _interact_consolidation_audit() -> void:
	if current_state == TerminalState.OFF:
		GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"off")
		return
	if GameState.consolidation_completed or current_state == TerminalState.DECRYPTED:
		current_state = TerminalState.DECRYPTED
		_sync_visuals()
		GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"consolidation_complete")
		return
	var eval: Dictionary = GameState.evaluate_consolidation_requirements()
	if not bool(eval.get("all_met", false)):
		GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"consolidation_incomplete")
		return
	GameState.complete_consolidation_deposit()
	current_state = TerminalState.DECRYPTED
	GameState.set_terminal_state(get_persistent_id(), &"consolidated")
	_sync_visuals()
	state_changed.emit(current_state)
	decrypted.emit(get_persistent_id(), dossier_doi)
	GameState.notify_rsa_terminal_interacted(get_persistent_id(), &"consolidation_complete")


func _interact_nexus_restore() -> void:
	if current_state == TerminalState.OFF:
		GuideManager.push_message("Núcleo do Nexus sem alimentação.", GuideManager.MessageType.HINT, 2.5)
		return
	GameState.notify_nexus_terminal_interacted(get_persistent_id())


func _on_nexus_restoration_changed(percent: int, _interrupted_once: bool) -> void:
	if terminal_mode != TerminalMode.NEXUS_RESTORE:
		return
	if percent >= 100:
		current_state = TerminalState.DECRYPTED
		_sync_visuals()
		state_changed.emit(current_state)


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
		&"decrypted", &"consolidated", &"completed_100":
			return TerminalState.DECRYPTED
		_:
			return TerminalState.ACTIVE
