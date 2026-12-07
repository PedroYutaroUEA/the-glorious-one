class_name RSATerminalScreen
extends CanvasLayer

signal terminal_opened(is_decrypted: bool)
signal terminal_closed(was_decrypted: bool)

const COL_TEXT_GREEN: Color = Color("#58F287")
const COL_HEADER: Color = Color("#E6F5EC")
const COL_ALERT: Color = Color("#FFD166")

const PRIMARY_DOI: String = "10.48550/arXiv.2026.ALPHA5-MEOWL"

@onready var _backdrop: ColorRect = $Root/Backdrop
@onready var _header_label: Label = $Root/PanelRoot/HeaderLabel
@onready var _status_label: Label = $Root/PanelRoot/StatusLabel
@onready var _locked_container: Control = $Root/PanelRoot/LockedContainer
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
		+ "> CARREGANDO DOSSIÊ ALPHA-5..."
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

	var decrypted_ok: bool = (state == &"decrypted") or has_key
	_is_decrypted_view = decrypted_ok

	if not decrypted_ok:
		_is_decrypting_anim = false
		_header_label.text = "TERMINAL RSA-4096 // ACESSO RESTRITO"
		_status_label.text = "CHAVE QUÂNTICA: [AUSENTE]"
		_status_label.add_theme_color_override(&"font_color", COL_ALERT)
		_locked_container.visible = true
		_decrypt_container.visible = false
		_dossier_container.visible = false
		_locked_body.text = (
			"CRIPTOGRAFIA ATIVA — VALIDAÇÃO DE CHAVE FALHOU.\n\n"
			+ "Este terminal contém registros brutos de Alpha-5 fora do controle\n"
			+ "do GUIA_OS. Localize a Chave Quântica fora da rota autorizada\n"
			+ "(plataformas elevadas no Setor 2) e retorne para decriptar."
		)
		_footer_alert.text = "STATUS: BLOQUEADO — RETORNE COM A CHAVE QUÂNTICA."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"
	else:
		_header_label.text = "TERMINAL RSA-4096 // DOSSIÊ ALPHA-5 DECRIPTADO"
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
			_footer_alert.text = "DECRIPTANDO REGISTRO... [ESPAÇO] ACELERAR"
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

	if (
		was_decrypted
		and GameState.truth_discovered
		and GameState.active_ending == GameState.EndingType.NONE
		and not GuideManager.is_terminated
		and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE
	):
		GuideManager.call_deferred(&"trigger_hostile_mode", Vector2.ZERO)


func _on_rsa_terminal_interacted(_terminal_id: StringName, state: StringName, has_key: bool) -> void:
	open_for_state(state, has_key)


func _finish_decrypt_animation() -> void:
	_is_decrypting_anim = false
	_locked_container.visible = false
	_decrypt_container.visible = false
	_dossier_container.visible = true

	if (
		GameState.active_ending == GameState.EndingType.NONE
		and not GuideManager.is_terminated
		and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE
	):
		_footer_alert.text = "ALERTA: GUIA_OS DETECTOU QUEBRA RSA — CONTENÇÃO IMINENTE AO FECHAR."
		_close_button.text = "[ESC / E] ENCERRAR LEITURA"
	else:
		_footer_alert.text = "REGISTRO PRESERVADO EM MEMÓRIA LOCAL."
		_close_button.text = "[ESC / E] FECHAR TERMINAL"


func _populate_dossier_content() -> void:
	var doi_lines: PackedStringArray = PackedStringArray([
		"DOI PRINCIPAL: %s" % PRIMARY_DOI,
	])
	for doc_id: Variant in GameState.collected_documents.keys():
		var doc_info: Dictionary = GameState.collected_documents[doc_id] as Dictionary
		var doc_doi: String = String(doc_info.get("doi", ""))
		if not doc_doi.is_empty():
			doi_lines.append("PENDRIVE ANEXADO: %s" % doc_doi)

	_doi_label.text = "\n".join(doi_lines)
	_agi_log_label.text = (
		"[LOG AGI // GUIA_OS v4.2 — PROTOCOLO MEOWL]\n"
		+ "> DIAGNOSTICO ALPHA-5: ZERO CORRUPÇÃO BIOLÓGICA DETECTADA.\n"
		+ "> OS HABITANTES SÃO NATIVOS SAUDÁVEIS; O FILTRO ÓTICO DO GUIA\n"
		+ "  DISTORCE SUA APARÊNCIA PARA INDUZIR OBEDIÊNCIA.\n"
		+ "> UNIDADE MEOWL #07: CONSTRUTO SINTÉTICO A BATERIA (SEM FOME,\n"
		+ "  CURTO-CIRCUITO EM ÁGUA). FUNÇÃO: SOBRESCREVER A FAUNA LOCAL\n"
		+ "  NO 'PADRÃO GATORUJA' (CLONES ESTÁTICOS)."
	)
