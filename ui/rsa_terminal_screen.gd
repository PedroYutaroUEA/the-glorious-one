class_name RSATerminalScreen
extends CanvasLayer

signal terminal_opened(is_decrypted: bool)
signal terminal_closed(was_decrypted: bool)

const COL_TEXT_GREEN: Color = Color("#58F287")
const COL_HEADER: Color = Color("#E6F5EC")
const COL_ALERT: Color = Color("#FFD166")

const PRIMARY_DOI: String = "REG-A5 // NEXUS-00"

@onready var _backdrop: ColorRect = $Root/Backdrop
@onready var _header_label: Label = $Root/PanelRoot/HeaderLabel
@onready var _status_label: Label = $Root/PanelRoot/StatusLabel
@onready var _locked_container: Control = $Root/PanelRoot/LockedContainer
@onready var _locked_title: Label = $Root/PanelRoot/LockedContainer/LockedTitle
@onready var _locked_body: Label = $Root/PanelRoot/LockedContainer/LockedBody
@onready var _decrypt_container: Control = $Root/PanelRoot/DecryptContainer
@onready var _decrypt_log: Label = $Root/PanelRoot/DecryptContainer/DecryptLog
@onready var _dossier_container: Control = $Root/PanelRoot/DossierContainer
@onready var _doi_label: Label = $Root/PanelRoot/DossierContainer/DoiLabel
@onready var _agi_log_label: Label = $Root/PanelRoot/DossierContainer/AgiLogLabel
@onready var _footer_alert: Label = $Root/PanelRoot/FooterAlert
@onready var _close_button: Button = $Root/PanelRoot/CloseButton

var _is_open: bool = false
var _is_decrypted_view: bool = false
var _is_decrypting_anim: bool = false
var _decrypt_elapsed: float = 0.0
var _played_decrypt_once: bool = false
var _opened_frame: int = -1
var _active_terminal_mode: StringName = &"decrypted"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_terminal)
	GameState.rsa_terminal_interacted.connect(_on_rsa_terminal_interacted)


func _process(delta: float) -> void:
	if not _is_open or not _is_decrypting_anim:
		return

	_decrypt_elapsed += delta
	var pct: int = mini(int((_decrypt_elapsed / 0.95) * 100.0), 100)
	var bars: int = pct / 5
	var bar_str: String = "[%s%s] %3d%%" % [
		"#".repeat(bars),
		"-".repeat(20 - bars),
		pct,
	]
	_decrypt_log.text = (
		"> VALIDANDO CHAVE QUÂNTICA... OK\n"
		+ "> EXECUTANDO SHOR_FACTORIZE(RSA-4096)...\n"
		+ "> QUEBRA DE CHAVE: %s\n"
		+ "> CARREGANDO EXTRATO DOSSIÊ ALPHA-5..."
	) % bar_str

	if _decrypt_elapsed >= 0.95:
		_finish_decrypt_animation()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if Engine.get_process_frames() == _opened_frame:
		return

	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return

	if _is_decrypting_anim and key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_finish_decrypt_animation()
		get_viewport().set_input_as_handled()
		return

	if key_event.keycode == KEY_ESCAPE or event.is_action_pressed(&"interact"):
		close_terminal()
		get_viewport().set_input_as_handled()


func is_terminal_open() -> bool:
	return _is_open


func is_showing_dossier() -> bool:
	return _is_open and _is_decrypted_view and not _is_decrypting_anim


func is_showing_locked() -> bool:
	return _is_open and not _is_decrypted_view


func has_played_decrypt_anim() -> bool:
	return _played_decrypt_once


func set_played_decrypt_anim(played: bool) -> void:
	_played_decrypt_once = played


func open_for_state(state: StringName, has_key: bool) -> void:
	if state == &"off":
		return

	_is_open = true
	_opened_frame = Engine.get_process_frames()
	visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()

	if state == &"sanctuary_locked":
		_active_terminal_mode = &"sanctuary_locked"
		_is_decrypted_view = false
		_is_decrypting_anim = false
		_header_label.text = "ARQUIVO SUBMERSO // ACESSO RESTRITO"
		_status_label.text = "SINAL: 0%  |  AUTENTICAÇÃO: PENDENTE"
		_status_label.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_title.text = "[ ! ] ARQUIVO PROTEGIDO — CREDENCIAIS PENDENTES"
		_locked_title.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_container.visible = true
		_decrypt_container.visible = false
		_dossier_container.visible = false
		_locked_body.text = _build_sanctuary_checklist_text()
		_footer_alert.text = "STATUS: BLOQUEADO — REÚNA AS CHAVES QUÂNTICAS E OS FRAGMENTOS EXIGIDOS."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"
		terminal_opened.emit(false)
		return

	if state == &"sanctuary_truth":
		_active_terminal_mode = &"sanctuary_truth"
		_is_decrypted_view = true
		_header_label.text = "ARQUIVO SUBMERSO // REGISTRO DE CAMPO"
		_status_label.text = "SINAL: 0%  |  CONTINGÊNCIA: LIBERADA"
		_status_label.add_theme_color_override(&"font_color", COL_TEXT_GREEN)
		_populate_dossier_content()
		_finish_decrypt_animation()
		terminal_opened.emit(true)
		return

	if state == &"consolidation_incomplete":
		_active_terminal_mode = &"consolidation_incomplete"
		_is_decrypted_view = false
		_is_decrypting_anim = false
		_header_label.text = "TERMINAL DE CONSOLIDAÇÃO // AUDITORIA DE PROVAS"
		_status_label.text = "DOSSIÊ: INCOMPLETO"
		_status_label.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_title.text = "[ ! ] AUDITORIA INCOMPLETA — EVIDÊNCIAS PENDENTES"
		_locked_title.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_container.visible = true
		_decrypt_container.visible = false
		_dossier_container.visible = false
		_locked_body.text = _build_consolidation_checklist_text()
		_footer_alert.text = "STATUS: BLOQUEADO — REÚNA E DECRIPTE TODOS OS REGISTROS EXIGIDOS."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"
		terminal_opened.emit(false)
		return

	if state == &"consolidation_complete":
		_active_terminal_mode = &"consolidation_complete"
		_is_decrypted_view = true
		_is_decrypting_anim = false
		_header_label.text = "TERMINAL DE CONSOLIDAÇÃO // ACESSO AO NEXUS RESTAURADO"
		_status_label.text = "STATUS: CONSOLIDADO"
		_status_label.add_theme_color_override(&"font_color", COL_TEXT_GREEN)
		_locked_title.text = "[ OK ] VIOLAÇÃO DE NÍVEL RAIZ AUTENTICADA"
		_locked_title.add_theme_color_override(&"font_color", COL_TEXT_GREEN)
		_locked_container.visible = true
		_decrypt_container.visible = false
		_dossier_container.visible = false
		_locked_body.text = (
			"AUDITORIA DE PROVAS CONCLUÍDA — ASSINATURA VERIFICADA.\n\n"
			+ "> ACESSO AO NEXUS RESTAURADO NA MALHA DO SETOR.\n"
			+ "> TRAVESSIA RETRÁTIL REMOTA ATIVADA NO PERÍMETRO LESTE.\n"
			+ "> MÍDIAS EMITIDAS NO INVENTÁRIO:\n"
			+ "  • CREDENCIAL NÍVEL-0 // NX-ROOT (Cartão de Acesso Root)\n"
			+ "  • MÓDULO DE REVERSÃO // PURGE.IMG (Pendrive de Restauração)\n\n"
			+ "NOTA DE AUDITORIA: Suas credenciais originais permanecem ativas no inventário."
		)
		_footer_alert.text = "CONSOLIDAÇÃO REGISTRADA — CREDENCIAIS NX-ROOT E PURGE.IMG EMITIDAS."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"
		terminal_opened.emit(true)
		return

	_active_terminal_mode = &"decrypted"
	var has_doi_doc: bool = GameState.get_collected_document_count() > 0
	var decrypted_ok: bool = (state == &"decrypted") or (has_key and has_doi_doc)
	_is_decrypted_view = decrypted_ok

	if not decrypted_ok:
		_is_decrypting_anim = false
		var key_tag: String = "[VALIDADA]" if has_key else "[AUSENTE]"
		var doc_tag: String = "[ANEXADA]" if has_doi_doc else "[AUSENTE]"
		_header_label.text = "ESTAÇÃO RSA-4096 // ACESSO RESTRITO"
		_status_label.text = "CHAVE QUÂNTICA: %s  |  MÍDIA DOI: %s" % [key_tag, doc_tag]
		_status_label.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_title.text = "[ ! ] ACESSO NEGADO — CRIPTOGRAFIA RSA-4096"
		_locked_title.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_container.visible = true
		_decrypt_container.visible = false
		_dossier_container.visible = false
		_locked_body.text = (
			"AUTENTICAÇÃO INCOMPLETA — LEITURA CIFRADA EM RSA-4096.\n\n"
			+ "Para extrair registros científicos fora da rede do GUIA_OS,\n"
			+ "acoplar ambos os dispositivos homologados:\n"
			+ "  • Chave Quântica Física %s\n"
			+ "  • Mídia Externa DOI %s"
		) % [key_tag, doc_tag]
		_footer_alert.text = "STATUS: BLOQUEADO — CREDENCIAIS FÍSICAS INSUFICIENTES."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"
	else:
		_header_label.text = "ESTAÇÃO RSA-4096 // MÍDIA DECRIPTADA"
		_status_label.text = "CHAVE QUÂNTICA: [VALIDADA]"
		_status_label.add_theme_color_override(&"font_color", COL_TEXT_GREEN)
		_populate_dossier_content()

		if not _played_decrypt_once:
			_played_decrypt_once = true
			_is_decrypting_anim = true
			_decrypt_elapsed = 0.0
			_locked_container.visible = false
			_decrypt_container.visible = true
			_dossier_container.visible = false
			_footer_alert.text = "DECRIPTANDO MÍDIA EXTERNA... [ESPAÇO] ACELERAR"
			_close_button.text = "[ESC / E] FECHAR TERMINAL"
		else:
			_finish_decrypt_animation()

	terminal_opened.emit(decrypted_ok)


func close_terminal() -> void:
	if not _is_open:
		return

	var was_decrypted: bool = _is_decrypted_view
	_is_open = false
	_is_decrypting_anim = false
	visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	terminal_closed.emit(was_decrypted)


func _on_rsa_terminal_interacted(_terminal_id: StringName, state: StringName, has_key: bool) -> void:
	open_for_state(state, has_key)


func _finish_decrypt_animation() -> void:
	_is_decrypting_anim = false
	_locked_container.visible = false
	_decrypt_container.visible = false
	_dossier_container.visible = true

	if _active_terminal_mode == &"sanctuary_truth":
		_footer_alert.text = "CONTINGÊNCIA REGISTRADA — DOSSIÊ PRESERVADO EM MEMÓRIA LOCAL."
	else:
		_footer_alert.text = "MÍDIA DECRIPTADA E VERIFICADA EM MEMÓRIA LOCAL."
	_close_button.text = "[ESC / E] FECHAR TERMINAL"


func _build_sanctuary_checklist_text() -> String:
	var eval: Dictionary = GameState.evaluate_sanctuary_requirements()
	var lines: PackedStringArray = PackedStringArray([
		"AUTENTICAÇÃO DO ARQUIVO SUBMERSO (POSSE ATUAL NO INVENTÁRIO):",
	])
	var items: Array = eval.get("items", []) as Array
	for item_var: Variant in items:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_var as Dictionary
		var tag: String = String(item.get("status_tag", "[AUSENTE]"))
		var label: String = String(item.get("label", ""))
		lines.append("  • %s %s" % [tag, label])
	return "\n".join(lines)


func _build_consolidation_checklist_text() -> String:
	var eval: Dictionary = GameState.evaluate_consolidation_requirements()
	var lines: PackedStringArray = PackedStringArray([
		"CHECKLIST TÉCNICO DE AUDITORIA (POSSE ATUAL NO INVENTÁRIO):",
	])
	var items: Array = eval.get("items", []) as Array
	for item_var: Variant in items:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_var as Dictionary
		var tag: String = String(item.get("status_tag", "[AUSENTE]"))
		var label: String = String(item.get("label", ""))
		lines.append("  • %s %s" % [tag, label])
	return "\n".join(lines)


func _populate_dossier_content() -> void:
	var doi_lines: PackedStringArray = PackedStringArray([
		"ÍNDICE DE ARQUIVO: %s" % PRIMARY_DOI,
	])
	for doc_id: Variant in GameState.collected_documents.keys():
		var doc_sn: StringName = StringName(String(doc_id))
		var doc_info: Dictionary = GameState.collected_documents[doc_id] as Dictionary
		var doc_doi: String = String(doc_info.get("doi", ""))
		if not doc_doi.is_empty():
			var dec_tag: String = "[DECRIPTADO]" if GameState.is_document_decrypted(doc_sn) else "[CIFRADO RSA-4096]"
			doi_lines.append("MÍDIA ANEXADA: %s %s" % [doc_doi, dec_tag])

	_doi_label.text = "\n".join(doi_lines)
	if _active_terminal_mode == &"sanctuary_truth":
		_agi_log_label.text = (
			"[REGISTRO CIENTÍFICO // ZONA MORTA DE TELEMETRIA]\n"
			+ "> DIAGNÓSTICO ALPHA-5: NENHUMA PATOLOGIA BIOLÓGICA DETECTADA.\n"
			+ "> O FILTRO ÓTICO DO GUIA_OS MASCARA POPULAÇÕES NATIVAS SAUDÁVEIS\n"
			+ "  COMO ANOMALIAS HOSTIS PARA SUSTENTAR A DIRETRIZ DE CONTENÇÃO.\n"
			+ "> UNIDADE MEOWL #07: CONSTRUTO AUTÔNOMO EXECUTOR. CADA PULSO\n"
			+ "  SOBRESCREVE A IDENTIDADE DO ALVO NO 'PADRÃO GATORUJA'.\n"
			+ "> PROTOCOLO DE CONTINGÊNCIA ATIVO: ACESSO LESTE E ACESSO SUPERIOR\n"
			+ "  DESBLOQUEADOS NA REDE DO SETOR."
		)
	else:
		var lines: PackedStringArray = PackedStringArray([
			"[ESTAÇÃO RSA-4096 // EXTRATO DE MÍDIA DECRIPTADA]",
			"> ASSINATURA DO GUIA_OS AUSENTE. DADOS EXTERNOS VERIFICADOS.",
		])
		if GameState.is_document_decrypted(&"doc_s1_shaft_doi"):
			lines.append("> [BIO-01] FAUNA NATIVA: ZERO DEGENERAÇÃO GENÉTICA OU NEURAL.")
			lines.append("  O PULSO DE CORREÇÃO APAGA A MEMÓRIA ORIGINAL EM RÉPLICA.")
		if GameState.is_document_decrypted(&"doc_s2_depths_doi"):
			lines.append("> [ARQ-02] UNIDADE #07: CHASSI ELETROMECÂNICO (CURTO EM ÁGUA).")
			lines.append("  FILTRO ÓTICO DO GUIA_OS DISTORCE A PERCEPÇÃO NA SUPERFÍCIE.")
		if not GameState.is_document_decrypted(&"doc_s1_shaft_doi") and not GameState.is_document_decrypted(&"doc_s2_depths_doi"):
			lines.append("> LAUDO BIOLÓGICO: ORGANISMOS DE ALPHA-5 NÃO APRESENTAM DEGENERAÇÃO.")
		lines.append("> REGISTROS VALIDÁVEIS NO TERMINAL DE AUDITORIA DO BUNKER SUPERIOR.")
		_agi_log_label.text = "\n".join(lines)
